extends Node3D
## Elite gate: two solid glass leaves follow matched scripted curved lead-ins,
## then slide outward in parallel with no visible guide or track rails.

const GATE_ANIMATION_SECONDS := 1.12
const GATE_SLIDE_DISTANCE := 3.82
const GATE_STANDOFF_METRES := 0.50
const GATE_ENTRY_BLEND_DISTANCE := 0.60
const ROLLER_RADIUS_METRES := 0.085

@onready var _rolling_assembly: Node3D = $RollingAssembly
@onready var _left_leaf: AnimatableBody3D = $RollingAssembly/LeftLeaf
@onready var _right_leaf: AnimatableBody3D = $RollingAssembly/RightLeaf
@onready var _gate_pillar_physics: StaticBody3D = $GatePillarPhysics

var _left_closed_position := Vector3.ZERO
var _right_closed_position := Vector3.ZERO
var _left_roller_pivots: Array[Node3D] = []
var _right_roller_pivots: Array[Node3D] = []
var _gate_open := false
var _gate_enabled := true
var _gate_tween: Tween


func _ready() -> void:
	_left_closed_position = _left_leaf.position
	_right_closed_position = _right_leaf.position
	_left_leaf.rotation = Vector3.ZERO
	_right_leaf.rotation = Vector3(0.0, PI, 0.0)
	_left_leaf.sync_to_physics = true
	_right_leaf.sync_to_physics = true
	_left_roller_pivots = _collect_roller_pivots(_left_leaf)
	_right_roller_pivots = _collect_roller_pivots(_right_leaf)
	_gate_open = false
	set_meta("gate_type", "elite")
	set_meta("gate_model", "solid_dual_leaf_black_metal_sliding_gate_with_fixed_matching_end_pillars_gold_insets_three_horizontal_bands_and_central_diamonds")
	set_meta("gate_opening_width_metres", 7.639228)
	set_meta("textures_applied", true)
	set_meta("geometry_only", false)
	set_meta("textureless", false)
	set_meta("gate_material", "elite_gate_pbr_black_metal_with_champagne_gold_details")
	set_meta("gate_primary_material", "metal")
	set_meta("gate_accent_material", "gold_metal")
	set_meta("pbr_maps", "elite_gate_albedo_metallic_normal_roughness_ao_no_displacement")
	set_meta("phase", "step_2_textured_geometry")
	set_meta("gate_default_for_plot", false)
	set_meta("gate_end_columns", "two_fixed_pbr_textured_columns_outside_independent_sliding_leaf_assembly")
	set_meta("gate_geometry_stage", "step_2_textured_geometry")
	set_meta("gate_motion_mode", "dual_leaf_horizontal_rolling_slide_with_curved_entry")
	set_meta("gate_track_mode", "scripted_curved_entry_to_parallel_clearance_lane_no_visible_rails")
	set_meta("gate_track_standoff_metres", GATE_STANDOFF_METRES)
	set_meta("gate_track_entry_blend_metres", GATE_ENTRY_BLEND_DISTANCE)
	set_meta("gate_track_plane", "plot_facing_parallel_clearance_plane")
	set_meta("gate_fence_boundary_anchor", "gate_root")
	set_meta("gate_travel_axis", "local_x_with_curved_local_z_entry")
	set_meta("gate_physics_mode", "one_physics_synced_animatable_body_per_sliding_leaf")
	set_meta("gate_animation_interpolation", "smooth_scripted_curved_entry_then_parallel_horizontal_slide_without_visible_rails")
	set_meta("gate_open", false)
	set_gate_enabled(visible)


func _collect_roller_pivots(leaf: AnimatableBody3D) -> Array[Node3D]:
	var pivots: Array[Node3D] = []
	for child in leaf.get_children():
		if child is Node3D and String(child.name).begins_with("RollerPivot_"):
			pivots.append(child as Node3D)
	return pivots


func _set_roller_roll(pivots: Array[Node3D], angle: float) -> void:
	for pivot in pivots:
		var pivot_rotation := pivot.rotation
		pivot_rotation.z = angle
		pivot.rotation = pivot_rotation


func _ease_out_cubic01(value: float) -> float:
	var inverse := 1.0 - clampf(value, 0.0, 1.0)
	return 1.0 - inverse * inverse * inverse


func _apply_gate_travel_distance(travel_distance: float) -> void:
	var distance := clampf(travel_distance, 0.0, GATE_SLIDE_DISTANCE)
	var entry_ratio := minf(distance / GATE_ENTRY_BLEND_DISTANCE, 1.0)
	var inward_offset := GATE_STANDOFF_METRES * _ease_out_cubic01(entry_ratio)
	_left_leaf.position = _left_closed_position + Vector3(-distance, 0.0, inward_offset)
	_right_leaf.position = _right_closed_position + Vector3(distance, 0.0, inward_offset)
	var roller_target_angle := distance / ROLLER_RADIUS_METRES
	_set_roller_roll(_left_roller_pivots, roller_target_angle)
	_set_roller_roll(_right_roller_pivots, roller_target_angle)


func is_gate_open() -> bool:
	return _gate_open


func is_gate_enabled() -> bool:
	return _gate_enabled


func get_interaction_action() -> String:
	if not _gate_enabled:
		return ""
	return "Close" if _gate_open else "Open"


func toggle_gate() -> bool:
	if not _gate_enabled:
		return false
	set_gate_open(not _gate_open)
	return true


func set_gate_enabled(should_enable: bool) -> void:
	_gate_enabled = should_enable
	_gate_pillar_physics.collision_layer = 1 if should_enable else 0
	_gate_pillar_physics.collision_mask = 1 if should_enable else 0
	for pillar_collision in _gate_pillar_physics.get_children():
		if pillar_collision is CollisionShape3D:
			(pillar_collision as CollisionShape3D).disabled = not should_enable
	for leaf in [_left_leaf, _right_leaf]:
		leaf.collision_layer = 1 if should_enable else 0
		leaf.collision_mask = 1 if should_enable else 0
		var leaf_collision := leaf.get_node_or_null("LeafCollision") as CollisionShape3D
		if leaf_collision != null:
			leaf_collision.disabled = not should_enable
	for target_name in ["OutsideInteractionTarget", "InsideInteractionTarget"]:
		var target := get_node_or_null(target_name) as Area3D
		if target == null:
			continue
		target.collision_layer = 8 if should_enable else 0
		for child in target.get_children():
			if child is CollisionShape3D:
				(child as CollisionShape3D).disabled = not should_enable
	set_meta("gate_pillar_ownership", "gate_root_fixed_assembly")
	set_meta("gate_pillar_inner_face_x_metres", 3.82)
	set_meta("gate_enabled", _gate_enabled)
	if not should_enable and _gate_open:
		set_gate_open(false, false)


func set_gate_open(should_open: bool, animate: bool = true) -> void:
	if not _gate_enabled and should_open:
		return
	_gate_open = should_open
	set_meta("gate_open", _gate_open)
	if is_instance_valid(_gate_tween) and _gate_tween.is_running():
		_gate_tween.kill()

	var current_distance := clampf(_right_leaf.position.x - _right_closed_position.x, 0.0, GATE_SLIDE_DISTANCE)
	var target_distance := GATE_SLIDE_DISTANCE if should_open else 0.0
	if not animate or not is_inside_tree():
		_apply_gate_travel_distance(target_distance)
		return

	_gate_tween = create_tween()
	_gate_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_gate_tween.set_trans(Tween.TRANS_CUBIC)
	_gate_tween.set_ease(Tween.EASE_IN_OUT)
	_gate_tween.tween_method(Callable(self, "_apply_gate_travel_distance"), current_distance, target_distance, GATE_ANIMATION_SECONDS)
