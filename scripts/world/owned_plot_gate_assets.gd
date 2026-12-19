extends RefCounted

## The Project Factory is the single source of truth for campus gate geometry.
## Legacy catalogue IDs are retained so existing saved purchases remain valid.
const GateMaterialLibraryScript = preload("res://scripts/world/gate_material_library.gd")
const StandardGateScene: PackedScene = preload("res://scenes/gates/standard_gate.tscn")
const PremiumGateScene: PackedScene = preload("res://scenes/gates/premium_gate.tscn")
const LuxuryGateScene: PackedScene = preload("res://scenes/gates/luxury_gate.tscn")
const EliteGateScene: PackedScene = preload("res://scenes/gates/elite_gate.tscn")

const DESIGNS := [
	{"id":"standard","model_id":"standard","name":"Standard Gate","descriptor":"COMMERCIAL STEEL ENTRANCE","description":"The Project Factory's layered graphite-and-silver double-leaf entrance.","price":5000,"duration_days":15,"scene_path":"res://scenes/gates/standard_gate.tscn","operation_mode":"hinged_double_leaf","panel_node":""},
	{"id":"modern","model_id":"premium","name":"Premium Gate","descriptor":"BLACK AND EMERALD ARCHITECTURAL ENTRANCE","description":"The Project Factory's sculpted black-and-emerald double-leaf entrance.","price":8000,"duration_days":20,"scene_path":"res://scenes/gates/premium_gate.tscn","operation_mode":"hinged_double_leaf","panel_node":""},
	{"id":"premium","model_id":"luxury","name":"Luxury Gate","descriptor":"LUXURY SLIDING ARCHITECTURAL ENTRANCE","description":"The Project Factory's rich crimson architectural gate with a powered sliding panel.","price":12000,"duration_days":25,"scene_path":"res://scenes/gates/luxury_gate.tscn","operation_mode":"single_panel_sliding","panel_node":"GateSlidePanel"},
	{"id":"high_security","model_id":"elite","name":"Elite Gate","descriptor":"ELITE GOLD AND SAPPHIRE SLIDING ENTRANCE","description":"The Project Factory's detailed obsidian, gold and sapphire sliding entrance.","price":15000,"duration_days":30,"scene_path":"res://scenes/gates/elite_gate.tscn","operation_mode":"single_panel_sliding","panel_node":"GateSlidingPanel"}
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
	var model_id := get_model_id(design_id)
	var packed_scene: PackedScene
	match model_id:
		"standard":
			packed_scene = StandardGateScene
		"premium":
			packed_scene = PremiumGateScene
		"luxury":
			packed_scene = LuxuryGateScene
		"elite":
			packed_scene = EliteGateScene
		_:
			return null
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
	gate_body.free()
	return model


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
