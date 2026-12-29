extends Node3D
## Double-leaf architectural door. Each panel owns a physics-synchronised collider.

const BASE_OPENING_WIDTH_METRES := 1.5
const BASE_OPENING_HEIGHT_METRES := 2.1
const BASE_LEAF_WIDTH_METRES := 0.75
const DOOR_ANIMATION_SECONDS := 0.65
const DOOR_VISIBILITY_RANGE_END_METRES := 180.0
const DOOR_WOOD_MATERIAL: StandardMaterial3D = preload("res://scenes/world/world_wood_gate_material.tres")
const DOOR_METAL_MATERIAL: StandardMaterial3D = preload("res://scenes/world/world_metal_fence_material.tres")
const DOOR_GLASS_MATERIAL: StandardMaterial3D = preload("res://scenes/world/world_glass_fence_material.tres")

@onready var _left_leaf: AnimatableBody3D = $LeftLeaf
@onready var _right_leaf: AnimatableBody3D = $RightLeaf
@onready var _outside_interaction_target: Area3D = $OutsideInteractionTarget
@onready var _inside_interaction_target: Area3D = $InsideInteractionTarget

var _door_design := "WOOD"
var _door_type := "SWING"
var _door_open := false
var _door_enabled := true
var _door_tween: Tween
var _left_closed_position := Vector3(-BASE_LEAF_WIDTH_METRES, 0.0, 0.0)
var _right_closed_position := Vector3(BASE_LEAF_WIDTH_METRES, 0.0, 0.0)
var _left_closed_rotation := Quaternion(Vector3.UP, 0.0)
var _right_closed_rotation := Quaternion(Vector3.UP, PI)
var _last_open_side_sign := -1


func _ready() -> void:
	_left_leaf.sync_to_physics = true
	_right_leaf.sync_to_physics = true
	_left_closed_position = _left_leaf.position
	_right_closed_position = _right_leaf.position
	_left_closed_rotation = Quaternion(Vector3.UP, 0.0)
	_right_closed_rotation = Quaternion(Vector3.UP, PI)
	_left_leaf.quaternion = _left_closed_rotation
	_right_leaf.quaternion = _right_closed_rotation
	_door_open = false
	set_meta("door_model", "shared_imported_glb_double_leaf_geometry")
	set_meta("door_geometry_source", "res://Accessories/Doors-v1.glb")
	set_meta("door_uv_mapping", "dominant_axis_box_projection_metre_scaled")
	set_meta("door_geometry_dimensions_metres", Vector3(0.77, 2.10, 0.0458))
	set_meta("door_physics_mode", "one_physics_synced_animatable_body_and_collision_shape_per_leaf")
	set_meta("door_leaf_count", 2)
	set_meta("door_open", false)
	set_meta("door_enabled", true)
	_configure_door_rendering()
	_apply_door_materials()
	set_door_enabled(visible)


func configure_dimensions(opening_width_metres: float, opening_height_metres: float, door_design: String = "WOOD", door_type: String = "SWING") -> bool:
	var normalized_design := door_design.strip_edges().to_upper()
	var normalized_type := door_type.strip_edges().to_upper()
	if opening_width_metres < 0.2 or opening_height_metres < 0.2:
		return false
	if normalized_design not in ["WOOD", "METAL", "GLASS"] or normalized_type not in ["SWING", "SLIDE"]:
		return false
	scale = Vector3(opening_width_metres / BASE_OPENING_WIDTH_METRES, opening_height_metres / BASE_OPENING_HEIGHT_METRES, 1.0)
	_door_design = normalized_design
	_door_type = normalized_type
	set_meta("door_design", _door_design)
	set_meta("door_type", _door_type)
	set_meta("door_opening_dimensions_metres", Vector2(opening_width_metres, opening_height_metres))
	set_meta("door_opening_width_metres", opening_width_metres)
	set_meta("door_opening_height_metres", opening_height_metres)
	set_meta("door_motion", "opposing_two_leaf_slide" if _door_type == "SLIDE" else "opposing_double_leaf_swing")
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
	# A selected door finish owns every visible part of the assembly. This keeps
	# wood doors entirely wood-textured, metal doors entirely metal-textured,
	# and glass doors entirely glass-textured, including the frame and details.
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

	set_meta("door_material_policy", "shared_glb_geometry_with_selected_finish_texture_set")
	set_meta("door_material_mesh_count", assigned_mesh_count)


func get_interaction_action() -> String:
	if not _door_enabled:
		return ""
	return "Close" if _door_open else "Open"


func is_door_open() -> bool:
	return _door_open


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
	if not should_enable and _door_open:
		set_door_open(false, false, _last_open_side_sign)


func set_door_open(should_open: bool, animate: bool = true, swing_side_sign: int = -1) -> void:
	if should_open and not _door_enabled:
		return
	_door_open = should_open
	if should_open:
		_last_open_side_sign = 1 if swing_side_sign >= 0 else -1
	set_meta("door_open", _door_open)
	if is_instance_valid(_door_tween) and _door_tween.is_running():
		_door_tween.kill()
	var left_target_position := _left_closed_position
	var right_target_position := _right_closed_position
	var left_target_rotation := _left_closed_rotation
	var right_target_rotation := _right_closed_rotation
	if should_open and _door_type == "SLIDE":
		left_target_position.x -= BASE_LEAF_WIDTH_METRES
		right_target_position.x += BASE_LEAF_WIDTH_METRES
	elif should_open:
		var opening_angle := PI * 0.5
		left_target_rotation = Quaternion(Vector3.UP, -float(_last_open_side_sign) * opening_angle)
		right_target_rotation = Quaternion(Vector3.UP, PI + float(_last_open_side_sign) * opening_angle)
	if not animate or not is_inside_tree():
		_left_leaf.position = left_target_position
		_right_leaf.position = right_target_position
		# Match the proven gate path: assign the leaf transforms directly.
		# AnimatableBody3D with sync_to_physics propagates this pose to physics.
		_left_leaf.quaternion = left_target_rotation
		_right_leaf.quaternion = right_target_rotation
		return
	_door_tween = create_tween()
	_door_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_door_tween.set_parallel(true)
	_door_tween.set_trans(Tween.TRANS_SINE)
	_door_tween.set_ease(Tween.EASE_IN_OUT)
	if _door_type == "SLIDE":
		_door_tween.tween_property(_left_leaf, "position", left_target_position, DOOR_ANIMATION_SECONDS)
		_door_tween.tween_property(_right_leaf, "position", right_target_position, DOOR_ANIMATION_SECONDS)
	else:
		_door_tween.tween_property(_left_leaf, "quaternion", left_target_rotation, DOOR_ANIMATION_SECONDS)
		_door_tween.tween_property(_right_leaf, "quaternion", right_target_rotation, DOOR_ANIMATION_SECONDS)
