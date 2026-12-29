extends Node3D
## One imported double-leaf assembly with independently animated, physics-synced pivots.

const BASE_OPENING_WIDTH_METRES := 1.5
const BASE_OPENING_HEIGHT_METRES := 2.1
const DOOR_WALL_DEPTH_METRES := 0.24
const SOURCE_FRAME_WIDTH_METRES := 2.435
const SOURCE_FRAME_HEIGHT_METRES := 3.08
const SOURCE_FRAME_DEPTH_METRES := 0.586
const SOURCE_HINGE_OFFSET_X_METRES := 1.09
const SOURCE_LEAF_WIDTH_METRES := 1.075
const SOURCE_LEAF_HEIGHT_METRES := 2.78
const DOOR_ANIMATION_SECONDS := 0.65
const DOOR_VISIBILITY_RANGE_END_METRES := 180.0
const DOOR_WOOD_MATERIAL: StandardMaterial3D = preload("res://scenes/world/world_wood_gate_material.tres")
const DOOR_METAL_MATERIAL: StandardMaterial3D = preload("res://scenes/world/world_metal_fence_material.tres")
const DOOR_GLASS_MATERIAL: StandardMaterial3D = preload("res://scenes/world/world_glass_fence_material.tres")

const LEFT_REAR_GEOMETRY_NAMES: Array[String] = [
	"Rear_LeftDoor_Hardware_Geometry",
	"Rear_LeftDoor_Recessed_Panels_Geometry",
	"Rear_LeftDoor_Raised_Moulding_Geometry",
	"Rear_LeftDoor_Wood_Geometry",
]
const RIGHT_REAR_GEOMETRY_NAMES: Array[String] = [
	"Rear_Lock_And_Keyhole_Geometry",
	"Rear_RightDoor_Hardware_Geometry",
	"Rear_RightDoor_Recessed_Panels_Geometry",
	"Rear_RightDoor_Raised_Moulding_Geometry",
	"Rear_RightDoor_Wood_Geometry",
]

@onready var _door_model: Node3D = $DoorModel
@onready var _left_leaf: AnimatableBody3D = $LeftLeaf
@onready var _right_leaf: AnimatableBody3D = $RightLeaf
@onready var _outside_interaction_target: Area3D = $OutsideInteractionTarget
@onready var _inside_interaction_target: Area3D = $InsideInteractionTarget

var _left_hinge: Node3D
var _right_hinge: Node3D
var _left_source_transform := Transform3D.IDENTITY
var _right_source_transform := Transform3D.IDENTITY
var _door_design := "WOOD"
var _door_type := "SWING"
var _door_open := false
var _door_enabled := true
var _door_animating := false
var _door_rig_ready := false
var _animation_elapsed := 0.0
var _animation_left_start_position := Vector3.ZERO
var _animation_right_start_position := Vector3.ZERO
var _animation_left_target_position := Vector3.ZERO
var _animation_right_target_position := Vector3.ZERO
var _animation_left_start_rotation := Quaternion(Vector3.UP, 0.0)
var _animation_right_start_rotation := Quaternion(Vector3.UP, 0.0)
var _animation_left_target_rotation := Quaternion(Vector3.UP, 0.0)
var _animation_right_target_rotation := Quaternion(Vector3.UP, 0.0)
var _left_closed_position := Vector3(-SOURCE_HINGE_OFFSET_X_METRES, 0.0, 0.0)
var _right_closed_position := Vector3(SOURCE_HINGE_OFFSET_X_METRES, 0.0, 0.0)
var _left_closed_rotation := Quaternion(Vector3.UP, 0.0)
var _right_closed_rotation := Quaternion(Vector3.UP, 0.0)
var _last_open_side_sign := -1


func _ready() -> void:
	# Size the imported frame to the generated wall opening before the GLB
	# pivots are transferred to their physics owners.
	scale = _get_default_door_scale()
	_left_leaf.sync_to_physics = true
	_right_leaf.sync_to_physics = true
	_left_leaf.position = Vector3(-SOURCE_HINGE_OFFSET_X_METRES, 0.0, 0.0)
	_right_leaf.position = Vector3(SOURCE_HINGE_OFFSET_X_METRES, 0.0, 0.0)
	_left_leaf.quaternion = Quaternion(Vector3.UP, 0.0)
	_right_leaf.quaternion = Quaternion(Vector3.UP, 0.0)
	if not _configure_imported_door_rig():
		set_door_enabled(false)
		return

	# AnimatableBody3D synchronises its initial transform with physics on
	# its first physics tick. Apply the imported pivot poses after that handoff
	# so Godot cannot restore the prefab's placeholder body positions over them.
	await get_tree().physics_frame
	_left_leaf.transform = _left_source_transform
	_right_leaf.transform = _right_source_transform
	_left_hinge.transform = Transform3D.IDENTITY
	_right_hinge.transform = Transform3D.IDENTITY
	_left_closed_position = _left_leaf.position
	_right_closed_position = _right_leaf.position
	_left_closed_rotation = _left_leaf.quaternion
	_right_closed_rotation = _right_leaf.quaternion
	_door_open = false
	set_meta("door_model", "single_imported_double_leaf_glb_with_separate_hinged_physics_owners")
	set_meta("door_geometry_source", "res://Accessories/Doorss.glb")
	set_meta("door_geometry_has_baked_texture", false)
	set_meta("door_geometry_uv_mapping", "authored_glb_texcoord_0")
	set_meta("door_geometry_dimensions_metres", Vector3(SOURCE_FRAME_WIDTH_METRES, SOURCE_FRAME_HEIGHT_METRES, SOURCE_FRAME_DEPTH_METRES))
	set_meta("door_physics_mode", "one_physics_synced_animatable_body_per_imported_glb_hinge_pivot")
	set_meta("door_leaf_count", 2)
	set_meta("door_open", false)
	set_meta("door_enabled", true)
	_configure_door_rendering()
	_apply_door_materials()
	set_door_enabled(visible)
	_door_rig_ready = true


func _physics_process(delta: float) -> void:
	if not _door_animating:
		return
	_animation_elapsed += delta
	var progress := clampf(_animation_elapsed / DOOR_ANIMATION_SECONDS, 0.0, 1.0)
	var eased_progress := 0.5 - 0.5 * cos(progress * PI)
	if _door_type == "SLIDE":
		_left_leaf.position = _animation_left_start_position.lerp(_animation_left_target_position, eased_progress)
		_right_leaf.position = _animation_right_start_position.lerp(_animation_right_target_position, eased_progress)
	else:
		_left_leaf.quaternion = _animation_left_start_rotation.slerp(_animation_left_target_rotation, eased_progress)
		_right_leaf.quaternion = _animation_right_start_rotation.slerp(_animation_right_target_rotation, eased_progress)
	if progress >= 1.0:
		_left_leaf.position = _animation_left_target_position
		_right_leaf.position = _animation_right_target_position
		_left_leaf.quaternion = _animation_left_target_rotation
		_right_leaf.quaternion = _animation_right_target_rotation
		_door_animating = false


func _get_default_door_scale() -> Vector3:
	return Vector3(
		BASE_OPENING_WIDTH_METRES / SOURCE_FRAME_WIDTH_METRES,
		BASE_OPENING_HEIGHT_METRES / SOURCE_FRAME_HEIGHT_METRES,
		DOOR_WALL_DEPTH_METRES / SOURCE_FRAME_DEPTH_METRES
	)


func _configure_imported_door_rig() -> bool:
	var left_hinge := _door_model.find_child("LeftDoor_HingePivot", true, false) as Node3D
	var right_hinge := _door_model.find_child("RightDoor_HingePivot", true, false) as Node3D
	if left_hinge == null or right_hinge == null:
		push_error("[BuildingDoor] Doorss.glb is missing its authored left/right hinge pivots.")
		return false

	# The asset contains both faces in the same assembly. Move each rear detail
	# below its matching front hinge before handing the hinge to its physics body.
	for geometry_name in LEFT_REAR_GEOMETRY_NAMES:
		var left_rear_geometry := _door_model.find_child(geometry_name, true, false) as Node3D
		if left_rear_geometry == null:
			push_error("[BuildingDoor] Doorss.glb is missing rear geometry: " + geometry_name)
			return false
		left_rear_geometry.reparent(left_hinge, true)

	for geometry_name in RIGHT_REAR_GEOMETRY_NAMES:
		var right_rear_geometry := _door_model.find_child(geometry_name, true, false) as Node3D
		if right_rear_geometry == null:
			push_error("[BuildingDoor] Doorss.glb is missing rear geometry: " + geometry_name)
			return false
		right_rear_geometry.reparent(right_hinge, true)

	# Preserve the actual authored pivot poses relative to the door assembly.
	# GLB import can introduce a wrapper node, so do not assume the pivot offset
	# is identical to the placeholder physics-body position in the TSCN.
	var door_world_inverse := global_transform.affine_inverse()
	_left_source_transform = door_world_inverse * left_hinge.global_transform
	_right_source_transform = door_world_inverse * right_hinge.global_transform
	left_hinge.reparent(_left_leaf, true)
	right_hinge.reparent(_right_leaf, true)
	# Each physics owner receives the saved source transform after its first
	# physics sync; the child hinge then sits exactly at the body rotation origin.
	left_hinge.transform = Transform3D.IDENTITY
	right_hinge.transform = Transform3D.IDENTITY
	_left_hinge = left_hinge
	_right_hinge = right_hinge
	_left_hinge.set_meta("door_hinge_side", "LEFT")
	_right_hinge.set_meta("door_hinge_side", "RIGHT")
	_door_model.set_meta("source_asset", "res://Accessories/Doorss.glb")
	_door_model.set_meta("door_assembly_instanced_once", true)
	set_meta("door_imported_rig_configured", true)
	return true


func configure_dimensions(opening_width_metres: float, opening_height_metres: float, door_design: String = "WOOD", door_type: String = "SWING") -> bool:
	var normalized_design := door_design.strip_edges().to_upper()
	var normalized_type := door_type.strip_edges().to_upper()
	if opening_width_metres < 0.2 or opening_height_metres < 0.2:
		return false
	if normalized_design not in ["WOOD", "METAL", "GLASS"] or normalized_type not in ["SWING", "SLIDE"]:
		return false
	if _left_hinge == null or _right_hinge == null:
		return false

	# The complete frame and both leaves are authored in the GLB's metres.
	# Scale that single assembly to the actual wall opening and wall thickness.
	scale = Vector3(
		opening_width_metres / SOURCE_FRAME_WIDTH_METRES,
		opening_height_metres / SOURCE_FRAME_HEIGHT_METRES,
		DOOR_WALL_DEPTH_METRES / SOURCE_FRAME_DEPTH_METRES
	)
	_door_design = normalized_design
	_door_type = normalized_type
	set_meta("door_design", _door_design)
	set_meta("door_type", _door_type)
	set_meta("door_opening_dimensions_metres", Vector2(opening_width_metres, opening_height_metres))
	set_meta("door_opening_width_metres", opening_width_metres)
	set_meta("door_opening_height_metres", opening_height_metres)
	set_meta("door_motion", "opposing_two_leaf_slide" if _door_type == "SLIDE" else "opposing_double_leaf_swing")
	set_meta("door_model_scale", scale)
	_apply_door_materials()
	return true


func _configure_door_rendering() -> void:
	var optimized_mesh_count := 0
	for visual_node in find_children("*", "MeshInstance3D", true, false):
		var visual := visual_node as MeshInstance3D
		if visual == null or visual.mesh == null:
			continue
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		visual.visibility_range_begin = 0.0
		visual.visibility_range_end = DOOR_VISIBILITY_RANGE_END_METRES
		visual.set_meta("building_door_visual", true)
		visual.set_meta("distance_cull_metres", DOOR_VISIBILITY_RANGE_END_METRES)
		optimized_mesh_count += 1
	set_meta("door_render_mesh_count", optimized_mesh_count)
	set_meta("door_render_distance_cull_metres", DOOR_VISIBILITY_RANGE_END_METRES)
	set_meta("door_render_culling", "per_mesh_frustum_and_distance_culling")


func _apply_door_materials() -> void:
	# Keep the user's finish choice consistent across the complete assembly,
	# including the detailed surround, both leaf faces, hardware and lockwork.
	var selected_finish: StandardMaterial3D = DOOR_WOOD_MATERIAL
	match _door_design:
		"METAL":
			selected_finish = DOOR_METAL_MATERIAL
		"GLASS":
			selected_finish = DOOR_GLASS_MATERIAL

	var assigned_mesh_count := 0
	for visual_node in find_children("*", "MeshInstance3D", true, false):
		var visual := visual_node as MeshInstance3D
		if visual == null or visual.mesh == null:
			continue
		visual.material_override = selected_finish
		visual.visible = true
		visual.set_meta("door_finish_material", _door_design)
		assigned_mesh_count += 1

	set_meta("door_material_policy", "selected_worksite_finish_applied_to_single_full_double_leaf_glb")
	set_meta("door_material_mesh_count", assigned_mesh_count)


func get_interaction_action() -> String:
	if not _door_enabled:
		return ""
	return "Close" if _door_open else "Open"


func is_door_open() -> bool:
	return _door_open

func is_door_animating() -> bool:
	return _door_animating

func is_door_rig_ready() -> bool:
	return _door_rig_ready


func is_door_enabled() -> bool:
	return _door_enabled


func get_door_type() -> String:
	return _door_type


func get_door_design() -> String:
	return _door_design


func toggle_door(player_world_position: Vector3, animate: bool = true) -> bool:
	if not _door_enabled:
		return false
	if not _door_open:
		var local_player_position := to_local(player_world_position)
		_last_open_side_sign = 1 if local_player_position.z >= 0.0 else -1
	set_door_open(not _door_open, animate, _last_open_side_sign)
	return true


func set_door_enabled(should_enable: bool) -> void:
	_door_enabled = should_enable
	for leaf in [_left_leaf, _right_leaf]:
		leaf.collision_layer = 1 if should_enable else 0
		leaf.collision_mask = 1 if should_enable else 0
		var leaf_collision := leaf.get_node_or_null("LeafCollision") as CollisionShape3D
		if leaf_collision != null:
			leaf_collision.set_deferred("disabled", not should_enable)
	for target in [_outside_interaction_target, _inside_interaction_target]:
		target.collision_layer = 8 if should_enable else 0
		target.collision_mask = 0
		for target_collision in target.get_children():
			if target_collision is CollisionShape3D:
				(target_collision as CollisionShape3D).set_deferred("disabled", not should_enable)
	set_meta("door_enabled", _door_enabled)
	if not should_enable and (_door_open or _door_animating):
		set_door_open(false, false, _last_open_side_sign)


func set_door_open(should_open: bool, animate: bool = true, swing_side_sign: int = -1) -> void:
	if should_open and not _door_enabled:
		return
	# Capture the real closed pose only when a fully closed door starts opening.
	# Worksite placement and the first physics sync can adjust prefab transforms;
	# storing the live pose here guarantees close returns to the visible closed state.
	if should_open and not _door_open and not _door_animating:
		_left_closed_position = _left_leaf.position
		_right_closed_position = _right_leaf.position
		_left_closed_rotation = _left_leaf.quaternion
		_right_closed_rotation = _right_leaf.quaternion
	_door_open = should_open
	if should_open:
		_last_open_side_sign = 1 if swing_side_sign >= 0 else -1
	set_meta("door_open", _door_open)

	_animation_left_target_position = _left_closed_position
	_animation_right_target_position = _right_closed_position
	_animation_left_target_rotation = _left_closed_rotation
	_animation_right_target_rotation = _right_closed_rotation
	if should_open and _door_type == "SLIDE":
		_animation_left_target_position.x -= SOURCE_LEAF_WIDTH_METRES
		_animation_right_target_position.x += SOURCE_LEAF_WIDTH_METRES
	elif should_open:
		# Opposed signed rotations swing both leaves toward the selected side.
		var opening_angle := PI * 0.5
		_animation_left_target_rotation = Quaternion(Vector3.UP, -float(_last_open_side_sign) * opening_angle)
		_animation_right_target_rotation = Quaternion(Vector3.UP, float(_last_open_side_sign) * opening_angle)

	if not animate or not is_inside_tree():
		_door_animating = false
		_left_leaf.position = _animation_left_target_position
		_right_leaf.position = _animation_right_target_position
		_left_leaf.quaternion = _animation_left_target_rotation
		_right_leaf.quaternion = _animation_right_target_rotation
		return

	# Drive the physics-synchronised bodies directly from the physics tick.
	# This makes both leaves move together and avoids Tween/physics hand-off drift.
	_animation_elapsed = 0.0
	_animation_left_start_position = _left_leaf.position
	_animation_right_start_position = _right_leaf.position
	_animation_left_start_rotation = _left_leaf.quaternion
	_animation_right_start_rotation = _right_leaf.quaternion
	_door_animating = true
