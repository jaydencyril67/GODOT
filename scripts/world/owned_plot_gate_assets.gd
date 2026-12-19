extends RefCounted

## The Project Factory is the single source of truth for campus gate geometry.
## Catalogue IDs are stable saved-purchase keys; player-facing tier names stay explicit below.
const GateMaterialLibraryScript = preload("res://scripts/world/gate_material_library.gd")
const CAMPUS_GATE_VISIBILITY_END := 180.0
static var _packed_gate_scenes: Dictionary = {}

static var _campus_standard_gate_visual_cache: Array[Dictionary] = []
static var _campus_standard_gate_fallback_material: StandardMaterial3D
static var _campus_wooden_gate_visual_cache: Array[Dictionary] = []
static var _campus_wooden_gate_fallback_material: StandardMaterial3D

const DESIGNS := [
	{"id":"standard","model_id":"standard","name":"Standard","descriptor":"COMMERCIAL STEEL ENTRANCE","description":"The Project Factory's layered graphite-and-silver double-leaf entrance.","price":5000,"duration_days":15,"scene_path":"res://scenes/gates/standard_gate.tscn","operation_mode":"hinged_double_leaf","panel_node":""},
	{"id":"premium","model_id":"premium","name":"Premium","descriptor":"BLACK AND EMERALD ARCHITECTURAL ENTRANCE","description":"The Project Factory's sculpted black-and-emerald double-leaf entrance.","price":8000,"duration_days":20,"scene_path":"res://scenes/gates/premium_gate.tscn","operation_mode":"hinged_double_leaf","panel_node":""},
	{"id":"luxury","model_id":"luxury","name":"Luxury","descriptor":"LUXURY SLIDING ARCHITECTURAL ENTRANCE","description":"The Project Factory's rich crimson architectural gate with a powered sliding panel.","price":12000,"duration_days":25,"scene_path":"res://scenes/gates/luxury_gate.tscn","operation_mode":"single_panel_sliding","panel_node":"GateSlidePanel"},
	{"id":"elite","model_id":"elite","name":"Elite","descriptor":"ELITE GOLD AND SAPPHIRE SLIDING ENTRANCE","description":"The Project Factory's detailed obsidian, gold and sapphire sliding entrance.","price":15000,"duration_days":30,"scene_path":"res://scenes/gates/elite_gate.tscn","operation_mode":"single_panel_sliding","panel_node":"GateSlidingPanel"}
]

static func get_designs() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for design in DESIGNS:
		result.append(design.duplicate(true))
	return result


static func get_design(design_id: String) -> Dictionary:
	for design in DESIGNS:
		if str(design.get("id", "")) == design_id:
			return design.duplicate(true)
	return {}


static func get_model_id(design_id: String) -> String:
	var design := get_design(design_id)
	if design.is_empty():
		return ""
	return str(design.get("model_id", design_id))


## Instantiate a fresh node tree from one shared authored PackedScene resource.
## Mesh resources remain shared across repeated campus entrances, while node
## transforms, collision shapes, controller state and material overrides remain per instance.
static func instantiate_gate_body(design_id: String) -> StaticBody3D:
	var design := get_design(design_id)
	var scene_path := str(design.get("scene_path", ""))
	if design.is_empty() or scene_path.is_empty():
		return null
	var packed_scene := _packed_gate_scenes.get(scene_path) as PackedScene
	if not is_instance_valid(packed_scene):
		packed_scene = ResourceLoader.load(
			scene_path,
			"PackedScene",
			ResourceLoader.CACHE_MODE_REUSE
		) as PackedScene
		if not is_instance_valid(packed_scene):
			push_error("[GateAssets] Could not load Project Factory gate scene: " + scene_path)
			return null
		_packed_gate_scenes[scene_path] = packed_scene
	return packed_scene.instantiate() as StaticBody3D


## Configure the exact authored Project Factory scene, apply its factory finish,
## and place the moving geometry in a deterministic open or closed pose.
## The gate root remains in the scene so its own operation controller owns runtime motion.
static func configure_gate_body(
	gate_body: StaticBody3D,
	design_id: String,
	open_state: bool = false,
	apply_factory_finish: bool = true
) -> Node3D:
	if not is_instance_valid(gate_body):
		return null
	var design := get_design(design_id)
	var model_id := str(design.get("model_id", ""))
	var scene_path := str(design.get("scene_path", ""))
	if design.is_empty() or scene_path.is_empty():
		return null
	var model := gate_body.get_node_or_null("GateModel_" + model_id) as Node3D
	if not is_instance_valid(model):
		push_error("[GateAssets] Project Factory gate is missing GateModel_" + model_id + ".")
		return null
	if not gate_body.has_method("configure_gate_operation") or not bool(gate_body.call("configure_gate_operation")):
		push_error("[GateAssets] The " + design_id + " Project Factory gate controller could not initialize.")
		return null
	if apply_factory_finish:
		GateMaterialLibraryScript.apply_project_factory_finish(model)

	var operation_mode := str(gate_body.get_meta("gate_operation_mode", design.get("operation_mode", "hinged_double_leaf")))
	if operation_mode == "single_panel_sliding":
		var panel_name := str(design.get("panel_node", ""))
		var panel := model.get_node_or_null(panel_name) as Node3D
		var collision := gate_body.get_node_or_null("GatePanelCollision") as CollisionShape3D
		if not is_instance_valid(panel) or not is_instance_valid(collision):
			push_error("[GateAssets] The " + design_id + " sliding gate is missing its moving panel or collider.")
			return null
		var travel := float(gate_body.get_meta("gate_slide_travel_metres", 0.0))
		panel.position.x = travel if open_state else 0.0
		collision.position.x = travel if open_state else 0.0
		gate_body.set_meta("gate_panel_collision_follows_slide", true)
		gate_body.set_meta("gate_panel_collision_shape_count", 1)
		gate_body.set_meta("gate_leaf_collision_shape_count", 0)
	else:
		for side in ["Left", "Right"]:
			var pivot := model.get_node_or_null("GateLeafPivot_" + side) as Node3D
			var collision := gate_body.get_node_or_null("GateLeafCollision_" + side) as CollisionShape3D
			if not is_instance_valid(pivot) or not is_instance_valid(collision):
				push_error("[GateAssets] The " + design_id + " hinged gate is missing its " + side + " leaf or collider.")
				return null
			pivot.rotation.y = (PI * 0.5 if side == "Left" else -PI * 0.5) if open_state else 0.0
			var offset: Vector3 = collision.get_meta("gate_leaf_centre_offset", Vector3(1.675 if side == "Left" else -1.675, 1.05, 0.0))
			collision.transform = model.transform * pivot.transform * Transform3D(Basis.IDENTITY, offset)
			_sync_collision_shape_owner(gate_body, collision)
		gate_body.set_meta("gate_leaf_collision_shape_count", 2)
		gate_body.set_meta("gate_panel_collision_shape_count", 0)
		gate_body.set_meta("gate_leaf_collision_follows_hinge_animation", true)

	gate_body.set_meta("gate_design_id", design_id)
	gate_body.set_meta("gate_model_id", model_id)
	gate_body.set_meta("gate_operation_mode", operation_mode)
	gate_body.set_meta("gate_leaf_count", int(gate_body.get_meta("gate_leaf_count", 2 if operation_mode == "hinged_double_leaf" else 0)))
	gate_body.set_meta("gate_passage_clear_when_open", true)
	gate_body.set_meta("gate_target_open", open_state)
	gate_body.set_meta("gate_state", "open" if open_state else "closed")
	gate_body.set_meta("gate_passage_clear", open_state)
	gate_body.set_meta("gate_interaction_enabled", true)
	gate_body.set_meta("gate_interaction_target_count", 2)
	gate_body.set_meta("gate_interaction_mode", "shared_camera_aimed_open_close")
	gate_body.set_meta("gate_factory_finish_applied", bool(model.get_meta("gate_factory_surface_finish_applied", false)))
	gate_body.set_meta("gate_factory_textured_surface_count", int(model.get_meta("gate_factory_textured_surface_count", 0)))
	model.set_meta("gate_design_id", design_id)
	model.set_meta("gate_model_id", model_id)
	model.set_meta("gate_operation_mode", operation_mode)
	model.set_meta("gate_passage_clear_when_open", true)
	_set_interaction_action(gate_body, "Close" if open_state else "Open")
	return model


static func _sync_collision_shape_owner(gate_body: StaticBody3D, collision: CollisionShape3D) -> void:
	var physics_shape_index := 0
	for owner_id in gate_body.get_shape_owners():
		var owner_shape_count := gate_body.shape_owner_get_shape_count(owner_id)
		if gate_body.shape_owner_get_owner(owner_id) == collision:
			gate_body.shape_owner_set_transform(owner_id, collision.transform)
			if gate_body.is_inside_tree():
				PhysicsServer3D.body_set_shape_transform(gate_body.get_rid(), physics_shape_index, collision.transform)
			collision.set_meta("physics_shape_owner_synced", true)
			collision.set_meta("physics_server_shape_index", physics_shape_index)
			return
		physics_shape_index += owner_shape_count


static func _set_interaction_action(gate_body: StaticBody3D, action: String) -> void:
	for node_name in ["GateInteractionFront", "GateInteractionRear"]:
		var target := gate_body.get_node_or_null(node_name) as Area3D
		if is_instance_valid(target):
			target.set_meta("interaction_action", action)


static func create_gate_model(design_id: String, leaves_open: bool = false) -> Node3D:
	var design := get_design(design_id)
	if design.is_empty():
		return null
	var gate_body := instantiate_gate_body(design_id)
	if not is_instance_valid(gate_body):
		return null
	var model := configure_gate_body(gate_body, design_id, leaves_open, true)
	if not is_instance_valid(model):
		gate_body.free()
		return null
	gate_body.remove_child(model)
	apply_gate_render_budget(model)
	gate_body.free()
	return model


## Make a compact static campus visual from the exact authored Standard Gate model.
## Campus plot barriers never animate; merge same-material meshes once and reuse the
## cached ArrayMesh/MultiMesh resources across all parcel gates to keep mobile draw calls low.
static func create_campus_standard_gate_visual(source_model: Node3D = null) -> Node3D:
	var template_body: StaticBody3D
	var model_source := source_model
	if _campus_standard_gate_visual_cache.is_empty() and not is_instance_valid(model_source):
		template_body = instantiate_gate_body("standard")
		if not is_instance_valid(template_body):
			return null
		model_source = configure_gate_body(template_body, "standard", false, true)
	if _campus_standard_gate_visual_cache.is_empty():
		if not is_instance_valid(model_source):
			if is_instance_valid(template_body):
				template_body.free()
			return null
		_build_campus_standard_gate_visual_cache(model_source)
	if is_instance_valid(template_body):
		template_body.free()
	if _campus_standard_gate_visual_cache.is_empty():
		push_error("[GateAssets] Could not build the shared compact Project Factory campus gate visual.")
		return null
	var visual := Node3D.new()
	visual.name = "GateModel_standard"
	for entry in _campus_standard_gate_visual_cache:
		if str(entry.get("kind", "")) == "multimesh":
			var multi_visual := MultiMeshInstance3D.new()
			multi_visual.multimesh = entry.get("multimesh") as MultiMesh
			multi_visual.material_override = entry.get("material") as Material
			multi_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			multi_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			visual.add_child(multi_visual)
		else:
			var mesh_visual := MeshInstance3D.new()
			mesh_visual.mesh = entry.get("mesh") as Mesh
			mesh_visual.material_override = entry.get("material") as Material
			mesh_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			visual.add_child(mesh_visual)
	visual.set_meta("gate_model_id", "standard")
	visual.set_meta("gate_asset_source", "project_factory_standard_gate")
	visual.set_meta("gate_mobile_merged_mesh_batches", visual.get_child_count())
	visual.set_meta("gate_mobile_shared_geometry_resources", true)
	visual.set_meta("gate_factory_surface_finish_applied", true)
	visual.set_meta("gate_roughness_detail_enabled", true)
	visual.set_meta("gate_material_pipeline", GateMaterialLibraryScript.FACTORY_SURFACE_PIPELINE)
	apply_gate_render_budget(visual)
	return visual


## Apply the same lightweight render policy to every gate family. Godot performs
## frustum culling from each GeometryInstance3D AABB automatically; the explicit
## range limit prevents distant gates from reaching the renderer at all. Physics,
## colliders, interaction areas and gate controllers are intentionally untouched.
static func apply_gate_render_budget(gate_root: Node) -> int:
	if not is_instance_valid(gate_root):
		return 0
	var geometry_nodes: Array[Node] = []
	if gate_root is GeometryInstance3D:
		geometry_nodes.append(gate_root)
	for geometry_value in gate_root.find_children("*", "GeometryInstance3D", true, false):
		geometry_nodes.append(geometry_value as Node)
	var optimized_count := 0
	for geometry_value in geometry_nodes:
		var geometry := geometry_value as GeometryInstance3D
		if not is_instance_valid(geometry):
			continue
		geometry.visibility_range_begin = 0.0
		geometry.visibility_range_end = CAMPUS_GATE_VISIBILITY_END
		geometry.visibility_range_end_margin = 12.0
		geometry.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		geometry.ignore_occlusion_culling = false
		geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geometry.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		geometry.set_meta("gate_render_budget_applied", true)
		geometry.set_meta("gate_render_visibility_end", CAMPUS_GATE_VISIBILITY_END)
		optimized_count += 1
	gate_root.set_meta("gate_render_budget_applied", true)
	gate_root.set_meta("gate_render_visibility_end", CAMPUS_GATE_VISIBILITY_END)
	gate_root.set_meta("gate_render_visibility_end_margin", 12.0)
	gate_root.set_meta("gate_render_fade_mode", "disabled")
	gate_root.set_meta("gate_frustum_culling", "godot_geometry_instance_bounds")
	gate_root.set_meta("gate_occlusion_culling_allowed", true)
	gate_root.set_meta("gate_shadow_casting_disabled", true)
	gate_root.set_meta("gate_physics_left_untouched", true)
	gate_root.set_meta("gate_render_geometry_count", optimized_count)
	return optimized_count


## Build one compact, shared Wooden Gate visual for locked plots.
## The authored timber scene is finished once, merged by material, then its meshes
## are reused by every static property barrier. Interactive owned gates still use
## their own scene instances and independent leaf controllers.
static func create_campus_wooden_gate_visual(source_model: Node3D = null) -> Node3D:
	var template_body: StaticBody3D
	var model_source := source_model
	if _campus_wooden_gate_visual_cache.is_empty() and not is_instance_valid(model_source):
		var packed_scene := ResourceLoader.load(
			"res://scenes/gates/wooden_plot_gate.tscn",
			"PackedScene",
			ResourceLoader.CACHE_MODE_REUSE
		) as PackedScene
		if not is_instance_valid(packed_scene):
			push_error("[GateAssets] Could not load the authored campus Wooden Gate scene.")
			return null
		template_body = packed_scene.instantiate() as StaticBody3D
		if not is_instance_valid(template_body) or not template_body.has_method("configure_gate_operation") or not bool(template_body.call("configure_gate_operation", false)):
			if is_instance_valid(template_body):
				template_body.free()
			push_error("[GateAssets] The authored campus Wooden Gate could not apply its timber finish.")
			return null
		model_source = template_body.get_node_or_null("GateModel_wooden") as Node3D
	if _campus_wooden_gate_visual_cache.is_empty():
		if not is_instance_valid(model_source):
			if is_instance_valid(template_body):
				template_body.free()
			return null
		_build_campus_wooden_gate_visual_cache(model_source)
	if is_instance_valid(template_body):
		template_body.free()
	if _campus_wooden_gate_visual_cache.is_empty():
		push_error("[GateAssets] Could not build the shared compact campus Wooden Gate visual.")
		return null
	var visual := Node3D.new()
	visual.name = "GateModel_wooden"
	for entry in _campus_wooden_gate_visual_cache:
		var mesh_visual := MeshInstance3D.new()
		mesh_visual.mesh = entry.get("mesh") as Mesh
		mesh_visual.material_override = entry.get("material") as Material
		mesh_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mesh_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		visual.add_child(mesh_visual)
	visual.set_meta("gate_design_id", "wooden")
	visual.set_meta("gate_model_id", "wooden")
	visual.set_meta("gate_asset_source", "authored_wooden_plot_gate_scene")
	visual.set_meta("gate_wooden_finish_applied", true)
	visual.set_meta("gate_mobile_merged_mesh_batches", visual.get_child_count())
	visual.set_meta("gate_mobile_shared_geometry_resources", true)
	apply_gate_render_budget(visual)
	return visual


static func _build_campus_wooden_gate_visual_cache(source_model: Node3D) -> void:
	var tools: Dictionary = {}
	var tool_materials: Dictionary = {}
	for mesh_value in source_model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_value as MeshInstance3D
		if not is_instance_valid(mesh_instance) or not mesh_instance.visible or mesh_instance.mesh == null:
			continue
		var local_transform := _get_transform_relative_to_model(source_model, mesh_instance)
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var material := mesh_instance.get_active_material(surface_index)
			if material == null:
				if _campus_wooden_gate_fallback_material == null:
					_campus_wooden_gate_fallback_material = StandardMaterial3D.new()
					_campus_wooden_gate_fallback_material.albedo_color = Color("#9B6A43")
					_campus_wooden_gate_fallback_material.roughness = 0.82
				material = _campus_wooden_gate_fallback_material
			var primitive: int = Mesh.PRIMITIVE_TRIANGLES
			if mesh_instance.mesh is ArrayMesh:
				primitive = (mesh_instance.mesh as ArrayMesh).surface_get_primitive_type(surface_index)
			if primitive != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var material_key := str(material.get_instance_id()) + "_triangles"
			if not tools.has(material_key):
				var surface_tool := SurfaceTool.new()
				surface_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
				surface_tool.set_material(material)
				tools[material_key] = surface_tool
				tool_materials[material_key] = material
			var tool := tools[material_key] as SurfaceTool
			tool.append_from(mesh_instance.mesh, surface_index, local_transform)
	for material_key in tools.keys():
		var built_surface_tool := tools[material_key] as SurfaceTool
		var combined_mesh := built_surface_tool.commit()
		if combined_mesh == null or combined_mesh.get_surface_count() == 0:
			continue
		_campus_wooden_gate_visual_cache.append({
			"mesh": combined_mesh,
			"material": tool_materials[material_key]
		})


static func _build_campus_standard_gate_visual_cache(source_model: Node3D) -> void:
	var tools: Dictionary = {}
	var tool_materials: Dictionary = {}
	for mesh_value in source_model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_value as MeshInstance3D
		if not is_instance_valid(mesh_instance) or not mesh_instance.visible or mesh_instance.mesh == null:
			continue
		var local_transform := _get_transform_relative_to_model(source_model, mesh_instance)
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var material := mesh_instance.get_active_material(surface_index)
			if material == null:
				if _campus_standard_gate_fallback_material == null:
					_campus_standard_gate_fallback_material = StandardMaterial3D.new()
					_campus_standard_gate_fallback_material.vertex_color_use_as_albedo = true
					_campus_standard_gate_fallback_material.roughness = 0.56
				material = _campus_standard_gate_fallback_material
			# Built-in PrimitiveMesh resources (BoxMesh, CylinderMesh, etc.) expose
			# triangle surfaces but do not implement ArrayMesh surface query methods.
			# Query the primitive type only for ArrayMesh; treat other Mesh surfaces
			# as triangles so authored factory geometry remains compatible.
			var primitive: int = Mesh.PRIMITIVE_TRIANGLES
			if mesh_instance.mesh is ArrayMesh:
				primitive = (mesh_instance.mesh as ArrayMesh).surface_get_primitive_type(surface_index)
			if primitive != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var material_key := str(material.get_instance_id()) + "_triangles"
			if not tools.has(material_key):
				var new_surface_tool := SurfaceTool.new()
				new_surface_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
				new_surface_tool.set_material(material)
				tools[material_key] = new_surface_tool
				tool_materials[material_key] = material
			var tool := tools[material_key] as SurfaceTool
			tool.append_from(mesh_instance.mesh, surface_index, local_transform)

	for multi_value in source_model.find_children("*", "MultiMeshInstance3D", true, false):
		var multi_instance := multi_value as MultiMeshInstance3D
		if not is_instance_valid(multi_instance) or not multi_instance.visible or multi_instance.multimesh == null:
			continue
		var source_multi := multi_instance.multimesh
		if source_multi.mesh == null or source_multi.instance_count <= 0:
			continue
		var relative_transform := _get_transform_relative_to_model(source_model, multi_instance)
		var compact_multi := MultiMesh.new()
		compact_multi.transform_format = MultiMesh.TRANSFORM_3D
		compact_multi.use_colors = source_multi.use_colors
		compact_multi.use_custom_data = source_multi.use_custom_data
		compact_multi.mesh = source_multi.mesh
		compact_multi.instance_count = source_multi.instance_count
		for instance_index in range(source_multi.instance_count):
			compact_multi.set_instance_transform(
				instance_index,
				relative_transform * source_multi.get_instance_transform(instance_index)
			)
			if source_multi.use_colors:
				compact_multi.set_instance_color(instance_index, source_multi.get_instance_color(instance_index))
			if source_multi.use_custom_data:
				compact_multi.set_instance_custom_data(instance_index, source_multi.get_instance_custom_data(instance_index))
		var multi_material: Material = multi_instance.material_override
		if multi_material == null and source_multi.mesh.get_surface_count() == 1:
			multi_material = source_multi.mesh.surface_get_material(0)
		_campus_standard_gate_visual_cache.append({
			"kind":"multimesh",
			"multimesh":compact_multi,
			"material":multi_material
		})

	for material_key in tools.keys():
		var built_surface_tool := tools[material_key] as SurfaceTool
		var combined_mesh := built_surface_tool.commit()
		if combined_mesh == null or combined_mesh.get_surface_count() == 0:
			continue
		_campus_standard_gate_visual_cache.append({
			"kind":"mesh",
			"mesh":combined_mesh,
			"material":tool_materials[material_key]
		})


static func _get_transform_relative_to_model(model: Node3D, node: Node3D) -> Transform3D:
	var result := node.transform
	var parent := node.get_parent() as Node3D
	while is_instance_valid(parent) and parent != model:
		result = parent.transform * result
		parent = parent.get_parent() as Node3D
	if parent != model:
		return Transform3D.IDENTITY
	return result


static func get_assembly_stage(progress_ratio: float) -> int:
	var progress := clampf(progress_ratio, 0.0, 1.0)
	var stage := 0
	for threshold in [0.06, 0.18, 0.34, 0.52, 0.72, 0.92, 0.98]:
		if progress >= float(threshold):
			stage += 1
	return stage


static func apply_assembly_stage(model: Node3D, stage: int) -> void:
	if not is_instance_valid(model):
		return
	var safe_stage := clampi(stage, 0, 7)
	model.set_meta("gate_assembly_stage", safe_stage)
	model.set_meta("gate_assembly_is_complete", safe_stage >= 7)
	_apply_component_visibility(model, safe_stage)


static func _apply_component_visibility(node: Node, stage: int) -> void:
	var component_stage := int(node.get_meta("gate_assembly_stage", 4))
	if node is MeshInstance3D or node is MultiMeshInstance3D:
		node.visible = component_stage <= stage
	elif node is CollisionShape3D:
		node.disabled = component_stage > stage
	elif node is Node3D and (node.name.begins_with("GateLeafPivot_") or node.name.begins_with("GateLeaf_")):
		node.visible = stage >= 4
	for child in node.get_children():
		_apply_component_visibility(child, stage)
