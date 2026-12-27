extends Control
## Displays the exact world-scene asset selected in the Plot Worksite.
## The SubViewport converts the 3D scene-authored component into a live 2D preview.

const FENCE_SCENES: Dictionary = {
	"Wood": "res://scenes/world/world_plot_fence_geometry.tscn",
	"Bricks": "res://scenes/world/brick_fence_step_1.tscn",
	"Metal": "res://scenes/world/world_plot_metal_fence_geometry.tscn",
	"Glass": "res://scenes/world/world_plot_glass_fence_geometry.tscn"
}
const GATE_SCENES: Dictionary = {
	"Wood": "res://scenes/world/wood_gate_step_1.tscn",
	"Standard": "res://scenes/world/standard_gate_step_1.tscn",
	"Premium": "res://scenes/world/premium_gate_step_1.tscn",
	"Elite": "res://scenes/world/elite_gate_step_1.tscn"
}
const FLOOR_MATERIALS: Dictionary = {
	"GRASS": preload("res://scenes/world/world_grass_material.tres"),
	"CONCRETE": preload("res://scenes/world/world_concrete_plot_material.tres"),
	"INTERLOCK": preload("res://scenes/world/world_interlock_plot_material.tres")
}
const FLOOR_MATERIAL_PATHS: Dictionary = {
	"GRASS": "res://scenes/world/world_grass_material.tres",
	"CONCRETE": "res://scenes/world/world_concrete_plot_material.tres",
	"INTERLOCK": "res://scenes/world/world_interlock_plot_material.tres"
}
const WORLD_PLOT_SURFACE_SCENE := "res://scenes/world/world_plot_surface.tscn"
const FENCE_GATE_PREVIEW_FRAME_WIDTH := 8.9
const FLOOR_PREVIEW_FRAME_WIDTH := 136.0

# The preview uses one representative north-side panel, framed to the same
# opening width and presentation footprint as the gate previews.
const FENCE_PREVIEW_SIDE := "North"
const FENCE_PREVIEW_CENTER := -14.0
const FENCE_PREVIEW_LENGTH := 7.64
const FENCE_PREVIEW_HALF_LENGTH := FENCE_PREVIEW_LENGTH * 0.5
const FENCE_PREVIEW_NORTH_Z := 55.05

@onready var _viewport_container: SubViewportContainer = $PreviewViewportContainer
@onready var _viewport: SubViewport = $PreviewViewportContainer/PreviewViewport
@onready var _camera: Camera3D = $PreviewViewportContainer/PreviewViewport/PreviewWorld/PreviewCamera
@onready var _ground_full_plot: Node3D = $PreviewViewportContainer/PreviewViewport/PreviewWorld/PreviewGroundFullPlot
@onready var _ground_full_plot_surface: MeshInstance3D = $PreviewViewportContainer/PreviewViewport/PreviewWorld/PreviewGroundFullPlot/PlotGround
@onready var _ground_gate_pad: MeshInstance3D = $PreviewViewportContainer/PreviewViewport/PreviewWorld/PreviewGroundGatePad
@onready var _model_root: Node3D = $PreviewViewportContainer/PreviewViewport/PreviewWorld/PreviewModelRoot
@onready var _component_label: Label = $PreviewComponentLabel
@onready var _status_label: Label = $PreviewStatusLabel
@onready var _footnote: Label = $PreviewFootnote

var _active_section := ""
var _active_signature := ""
var _loaded_floor_material_path := ""


func _ready() -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_camera.current = true
	_viewport_container.resized.connect(_on_preview_resized)
	set_meta("preview_renderer", "authored_subviewport_2d")
	set_meta("preview_uses_world_scene_assets", true)
	set_meta("preview_ground_scene_path", WORLD_PLOT_SURFACE_SCENE)
	set_meta("preview_ground_scale_matches_world_plot", true)
	set_meta("preview_uses_shared_worksite_background", true)
	set_meta("preview_uses_authored_world_assets", true)
	show_component_preview("FENCE", "Wood", "GRASS")


func show_component_preview(section_name: String, component_name: String, floor_surface_name: String) -> void:
	var safe_section := section_name.to_upper()
	var safe_component := component_name.strip_edges()
	var safe_floor := floor_surface_name.to_upper()
	var scene_path := ""
	match safe_section:
		"FENCE":
			scene_path = str(FENCE_SCENES.get(safe_component, ""))
		"GATE":
			scene_path = str(GATE_SCENES.get(safe_component, ""))

	var signature := "%s|%s|%s" % [safe_section, safe_component, safe_floor]
	if signature == _active_signature:
		return

	_active_section = safe_section
	_active_signature = signature

	_status_label.visible = false
	_status_label.text = ""
	_apply_floor_material(safe_floor)
	_ground_full_plot.visible = safe_section == "FLOOR"
	_ground_gate_pad.visible = safe_section in ["GATE", "FENCE"]
	_clear_preview_model()
	if not scene_path.is_empty():
		var packed_scene := load(scene_path) as PackedScene
		if packed_scene == null:
			_show_preview_error("Component preview unavailable")
		else:
			var preview_instance := packed_scene.instantiate()
			if not (preview_instance is Node3D):
				preview_instance.free()
				_show_preview_error("This component has no 3D scene root")
			else:
				_prepare_preview_tree(preview_instance)
				if safe_section == "FENCE":
					_prepare_fence_preview(preview_instance as Node3D, safe_component)
				elif safe_section == "GATE":
					_apply_closed_gate_pose(preview_instance as Node3D, safe_component)
				_model_root.add_child(preview_instance)

	_component_label.text = safe_component.to_upper()
	_footnote.text = _get_preview_caption(safe_section, safe_component)
	_configure_camera(safe_section)
	set_meta("preview_section", safe_section)
	set_meta("preview_component", safe_component)
	set_meta("preview_floor_surface", safe_floor)
	set_meta("preview_scene_path", scene_path)
	set_meta("preview_fence_isolated", safe_section == "FENCE" and _model_root.get_child_count() == 1)
	set_meta("preview_fence_side", FENCE_PREVIEW_SIDE if safe_section == "FENCE" else "")
	set_meta("preview_fence_segment_length", FENCE_PREVIEW_LENGTH if safe_section == "FENCE" else 0.0)
	set_meta("preview_fence_far_lod_hidden", safe_section == "FENCE" and not _has_visible_far_fence_lod())
	set_meta("preview_fence_ground_visible", _ground_gate_pad.visible if safe_section == "FENCE" else false)
	set_meta("preview_presentation_style", "gate_component" if safe_section in ["FENCE", "GATE"] else "full_plot")
	var required_material_path := str(FLOOR_MATERIAL_PATHS.get(safe_floor, FLOOR_MATERIAL_PATHS["GRASS"]))
	set_meta("preview_ground_material_path", required_material_path)
	var component_loaded := scene_path.is_empty() or _model_root.get_child_count() > 0
	var ground_loaded := not required_material_path.is_empty() and _loaded_floor_material_path == required_material_path
	set_meta("preview_model_loaded", component_loaded and ground_loaded)

func _apply_closed_gate_pose(gate_root: Node3D, gate_type: String) -> void:
	# Match the closed transform configured by each live gate controller.
	# Controllers are deliberately removed from this read-only preview.
	match gate_type:
		"Wood", "Standard":
			var left_leaf := gate_root.get_node_or_null("LeftLeaf") as Node3D
			var right_leaf := gate_root.get_node_or_null("RightLeaf") as Node3D
			if left_leaf != null:
				left_leaf.rotation = Vector3.ZERO
			if right_leaf != null:
				right_leaf.rotation = Vector3(0.0, PI, 0.0)
		"Premium":
			var single_panel := gate_root.get_node_or_null("RollingAssembly/GatePanel") as Node3D
			if single_panel != null:
				single_panel.rotation = Vector3.ZERO
		"Elite":
			var elite_left_leaf := gate_root.get_node_or_null("RollingAssembly/LeftLeaf") as Node3D
			var elite_right_leaf := gate_root.get_node_or_null("RollingAssembly/RightLeaf") as Node3D
			if elite_left_leaf != null:
				elite_left_leaf.rotation = Vector3.ZERO
			if elite_right_leaf != null:
				elite_right_leaf.rotation = Vector3(0.0, PI, 0.0)


func _apply_floor_material(floor_surface_name: String) -> void:
	var safe_floor := floor_surface_name.to_upper()
	var floor_material := FLOOR_MATERIALS.get(safe_floor, FLOOR_MATERIALS["GRASS"]) as StandardMaterial3D
	var material_path := str(FLOOR_MATERIAL_PATHS.get(safe_floor, FLOOR_MATERIAL_PATHS["GRASS"]))
	if (
		floor_material == null
		or floor_material.albedo_texture == null
		or floor_material.normal_texture == null
		or floor_material.roughness_texture == null
		or floor_material.ao_texture == null
	):
		_loaded_floor_material_path = ""
		_show_preview_error("Ground PBR textures unavailable")
		return

	# Reassign the shared World material explicitly for every selected finish.
	# This keeps Grass, Concrete and Interlock previews tied to their real
	# in-world PBR resources rather than a preview-only approximation.
	if _ground_full_plot_surface.material_override != floor_material:
		_ground_full_plot_surface.material_override = floor_material
	_loaded_floor_material_path = material_path
	set_meta("preview_ground_material_path", material_path)
	set_meta("preview_ground_texture_paths", [
		floor_material.albedo_texture.resource_path,
		floor_material.normal_texture.resource_path,
		floor_material.roughness_texture.resource_path,
		floor_material.ao_texture.resource_path
	])


func _clear_preview_model() -> void:
	for existing_child in _model_root.get_children():
		_model_root.remove_child(existing_child)
		existing_child.free()


func _prepare_preview_tree(node: Node) -> void:
	# Gate scripts own animation, player interaction and live-world state. They
	# must not execute in this read-only display, but all authored meshes remain.
	if node.get_script() != null:
		node.set_script(null)
	node.process_mode = Node.PROCESS_MODE_DISABLED
	if node is CollisionObject3D:
		node.collision_layer = 0
		node.collision_mask = 0
	if node is CollisionShape3D:
		node.disabled = true
	if node is Area3D:
		node.monitoring = false
		node.monitorable = false
	for child in node.get_children():
		_prepare_preview_tree(child)


func _prepare_fence_preview(fence_root: Node3D, fence_type: String) -> void:
	# The authored World assets describe a complete plot perimeter. For the
	# worksite card, keep one representative north-side run only, so the preview
	# shows the fence itself rather than a top-down/full-plot composition.
	for node in _get_descendants(fence_root):
		if node is MultiMeshInstance3D:
			var side_instance := node as MultiMeshInstance3D
			if side_instance.name.ends_with("BoardsFar"):
				# The detached preview has no live-world LOD controller. Keep only
				# the detailed near batch so both LODs do not overlap and muddy the mesh.
				side_instance.visible = false
			elif side_instance.name.begins_with(FENCE_PREVIEW_SIDE):
				_trim_fence_multimesh(side_instance)
				if fence_type != "Glass" and side_instance.visible:
					# Turn on preview-only shadows for a clearer, sculpted material read.
					side_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			elif fence_type == "Glass" and side_instance.name == "ConcretePavement":
				_trim_glass_pavement_preview(side_instance)
			else:
				side_instance.visible = false
		elif node is MeshInstance3D:
			var mesh_instance := node as MeshInstance3D
			var is_brick_run := fence_type == "Bricks" and mesh_instance.name in ["NorthWallLeft", "NorthBeltLeft", "NorthCopingLeft"]
			mesh_instance.visible = is_brick_run
			if is_brick_run:
				_shorten_brick_preview_piece(mesh_instance)
				mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		elif node is StaticBody3D:
			node.visible = false
		elif node.name == "DesignNotes":
			node.visible = false

	# Move the selected World-side run to the preview origin without changing
	# its authored scale, materials, spacing or component proportions.
	fence_root.position += Vector3(-FENCE_PREVIEW_CENTER, 0.0, FENCE_PREVIEW_NORTH_Z)


func _has_visible_far_fence_lod() -> bool:
	for node in _get_descendants(_model_root):
		if node is MultiMeshInstance3D and node.name.ends_with("BoardsFar") and node.visible:
			return true
	return false


func _get_descendants(root: Node) -> Array[Node]:
	var descendants: Array[Node] = []
	var pending: Array[Node] = root.get_children()
	while not pending.is_empty():
		var current: Node = pending.pop_back()
		descendants.append(current)
		pending.append_array(current.get_children())
	return descendants

func _trim_fence_multimesh(fence_instance: MultiMeshInstance3D) -> void:
	var source_multimesh := fence_instance.multimesh
	if source_multimesh == null:
		fence_instance.visible = false
		return

	# MultiMesh exposes transforms as a row-major 3x4 buffer. Read the
	# translation column explicitly so the preview crop uses the authored
	# per-instance positions without depending on renderer-side transform access.
	var source_buffer := source_multimesh.buffer
	var transform_stride := 12
	if source_multimesh.use_colors:
		transform_stride += 4
	if source_multimesh.use_custom_data:
		transform_stride += 4
	if source_buffer.size() < source_multimesh.instance_count * transform_stride:
		fence_instance.visible = false
		return

	var selected_transforms: Array[Transform3D] = []
	for instance_index in range(source_multimesh.instance_count):
		var buffer_offset := instance_index * transform_stride
		var instance_origin := Vector3(
			source_buffer[buffer_offset + 3],
			source_buffer[buffer_offset + 7],
			source_buffer[buffer_offset + 11]
		)
		if absf(instance_origin.x - FENCE_PREVIEW_CENTER) > FENCE_PREVIEW_HALF_LENGTH:
			continue
		var instance_basis := Basis(
			Vector3(source_buffer[buffer_offset], source_buffer[buffer_offset + 4], source_buffer[buffer_offset + 8]),
			Vector3(source_buffer[buffer_offset + 1], source_buffer[buffer_offset + 5], source_buffer[buffer_offset + 9]),
			Vector3(source_buffer[buffer_offset + 2], source_buffer[buffer_offset + 6], source_buffer[buffer_offset + 10])
		)
		selected_transforms.append(Transform3D(instance_basis, instance_origin))

	if selected_transforms.is_empty():
		fence_instance.visible = false
		return

	# Duplicate the resource before reducing its instance count. The live World
	# scene keeps its complete perimeter MultiMesh untouched.
	var preview_multimesh := source_multimesh.duplicate(true) as MultiMesh
	preview_multimesh.instance_count = selected_transforms.size()
	preview_multimesh.visible_instance_count = selected_transforms.size()
	for index in range(selected_transforms.size()):
		preview_multimesh.set_instance_transform(index, selected_transforms[index])
	fence_instance.multimesh = preview_multimesh
	fence_instance.visible = true


func _trim_glass_pavement_preview(pavement_instance: MultiMeshInstance3D) -> void:
	var source_multimesh := pavement_instance.multimesh
	if source_multimesh == null:
		pavement_instance.visible = false
		return

	# The glass fence owns a narrow concrete footing beneath each side. Keep
	# only the north-west footing slab, resized to the same 15m preview span.
	var source_buffer := source_multimesh.buffer
	var transform_stride := 12
	if source_multimesh.use_colors:
		transform_stride += 4
	if source_multimesh.use_custom_data:
		transform_stride += 4
	if source_buffer.size() < source_multimesh.instance_count * transform_stride:
		pavement_instance.visible = false
		return
	for instance_index in range(source_multimesh.instance_count):
		var buffer_offset := instance_index * transform_stride
		var source_origin := Vector3(
			source_buffer[buffer_offset + 3],
			source_buffer[buffer_offset + 7],
			source_buffer[buffer_offset + 11]
		)
		if source_origin.z >= 0.0 or source_origin.x > 0.0:
			continue
		var source_basis := Basis(
			Vector3(source_buffer[buffer_offset], source_buffer[buffer_offset + 4], source_buffer[buffer_offset + 8]),
			Vector3(source_buffer[buffer_offset + 1], source_buffer[buffer_offset + 5], source_buffer[buffer_offset + 9]),
			Vector3(source_buffer[buffer_offset + 2], source_buffer[buffer_offset + 6], source_buffer[buffer_offset + 10])
		)
		var source_transform := Transform3D(source_basis, source_origin)
		var preview_multimesh := source_multimesh.duplicate(true) as MultiMesh
		var preview_transform := source_transform
		var preview_basis := preview_transform.basis
		preview_basis.x = Vector3(FENCE_PREVIEW_LENGTH, 0.0, 0.0)
		preview_transform.basis = preview_basis
		preview_transform.origin.x = FENCE_PREVIEW_CENTER
		preview_multimesh.instance_count = 1
		preview_multimesh.visible_instance_count = 1
		preview_multimesh.set_instance_transform(0, preview_transform)
		pavement_instance.multimesh = preview_multimesh
		pavement_instance.visible = true
		return

	pavement_instance.visible = false


func _shorten_brick_preview_piece(mesh_instance: MeshInstance3D) -> void:
	# The brick perimeter uses long BoxMesh wall/coping runs. Resize only the
	# preview's duplicated meshes to the same section length as the other fences.
	var source_box := mesh_instance.mesh as BoxMesh
	if source_box == null:
		mesh_instance.visible = false
		return
	var preview_box := source_box.duplicate(true) as BoxMesh
	preview_box.size.x = FENCE_PREVIEW_LENGTH
	# Brick materials use world-space triplanar projection. Keep the exact shared
	# World material and UV scale so the shortened preview has identical brick
	# size, PBR maps and texel density instead of stretching the pattern.
	preview_box.material = source_box.material
	mesh_instance.mesh = preview_box
	mesh_instance.position.x = FENCE_PREVIEW_CENTER


func _configure_camera(section_name: String) -> void:
	var preview_size := _viewport_container.size
	var aspect := 1.0
	if preview_size.y > 1.0:
		aspect = clampf(preview_size.x / preview_size.y, 0.24, 1.8)
	else:
		aspect = clampf(float(_viewport.size.x) / maxf(float(_viewport.size.y), 1.0), 0.24, 1.8)

	var target := Vector3.ZERO
	var direction := Vector3(0.72, 0.62, 1.0).normalized()
	var camera_distance := 75.0
	var horizontal_frame_width := FENCE_GATE_PREVIEW_FRAME_WIDTH
	match section_name:
		"FENCE", "GATE":
			# Preserve the actual World component proportions while framing it
			# tightly enough to read clearly in the narrow left preview column.
			target = Vector3(0.0, 0.96, 0.0)
			direction = Vector3(0.14, 0.31, 1.0).normalized()
			camera_distance = 18.0
			_camera.size = horizontal_frame_width / aspect
		"FLOOR":
			target = Vector3.ZERO
			direction = Vector3(0.08, 1.0, 0.10).normalized()
			camera_distance = 165.0
			horizontal_frame_width = FLOOR_PREVIEW_FRAME_WIDTH
			_camera.size = horizontal_frame_width / aspect

	_camera.global_position = target + direction * camera_distance
	_camera.look_at(target, Vector3.UP)
	set_meta("preview_camera_horizontal_frame_width", horizontal_frame_width)
	set_meta("preview_camera_aspect", aspect)


func _on_preview_resized() -> void:
	# SubViewportContainer.stretch keeps the SubViewport at this exact size and
	# aspect ratio; only camera framing needs recalculation after a resize.
	if not _active_section.is_empty():
		_configure_camera(_active_section)


func _get_preview_caption(section_name: String, component_name: String) -> String:
	match section_name:
		"FENCE":
			return "FENCE OPENING DETAIL  •  %s" % component_name.to_upper()
		"GATE":
			return "GATE OPENING DETAIL  •  %s" % component_name.to_upper()
		"FLOOR":
			return "FULL PLOT SURFACE  •  %s" % component_name.to_upper()
	return "WORLD-SCENE ASSET PREVIEW"


func _show_preview_error(message: String) -> void:
	_status_label.text = message
	_status_label.visible = true
	set_meta("preview_model_loaded", false)
