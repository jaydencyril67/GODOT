extends Node3D
## Premium gate: one continuous solid panel follows a scripted curved lead-in,
## then slides parallel behind the fence with no visible guide or track rails.

const GATE_ANIMATION_SECONDS := 1.12
const GATE_SLIDE_DISTANCE := 7.639228
const GATE_STANDOFF_METRES := 0.50
const GATE_ENTRY_BLEND_DISTANCE := 0.60
const ROLLER_RADIUS_METRES := 0.085

@onready var _rolling_assembly: Node3D = $RollingAssembly
@onready var _gate_panel: AnimatableBody3D = $RollingAssembly/GatePanel
@onready var _gate_pillar_physics: StaticBody3D = $GatePillarPhysics

var _closed_position := Vector3.ZERO
var _roller_pivots: Array[Node3D] = []
var _gate_open := false
var _gate_enabled := true
var _gate_tween: Tween


func _ready() -> void:
	_closed_position = _gate_panel.position
	_gate_panel.rotation = Vector3.ZERO
	_gate_panel.sync_to_physics = true
	_roller_pivots = _collect_roller_pivots(_gate_panel)
	_gate_open = false
	set_meta("gate_type", "premium")
	set_meta("gate_model", "single_solid_full_width_metal_panel_twin_scrollwork_diamond_medallion")
	set_meta("gate_opening_width_metres", 7.639228)
	set_meta("gate_panel_count", 1)
	set_meta("textures_applied", true)
	set_meta("geometry_only", false)
	set_meta("textureless", false)
	set_meta("gate_material", "premium_metal_pbr_bright_tinted_scene_materials")
	set_meta("pbr_maps", "albedo_metallic_normal_scalar_roughness_ambient_occlusion_no_displacement")
	set_meta("phase", "step_2_textured_geometry")
	set_meta("gate_default_for_plot", false)
	set_meta("gate_geometry_stage", "step_2_textured_geometry")
	set_meta("gate_motion_mode", "single_panel_horizontal_rolling_slide_with_curved_entry")
	set_meta("gate_motion_direction", "positive_x_single_direction")
	set_meta("gate_track_mode", "scripted_curved_entry_to_parallel_clearance_lane_no_visible_rails")
	set_meta("gate_track_standoff_metres", GATE_STANDOFF_METRES)
	set_meta("gate_track_entry_blend_metres", GATE_ENTRY_BLEND_DISTANCE)
	set_meta("gate_track_plane", "plot_facing_parallel_clearance_plane")
	set_meta("gate_fence_boundary_anchor", "gate_root")
	set_meta("gate_travel_axis", "local_x_with_curved_local_z_entry")
	set_meta("gate_physics_mode", "one_physics_synced_animatable_body_for_entire_solid_panel")
	set_meta("gate_animation_interpolation", "smooth_scripted_curved_entry_then_parallel_horizontal_slide_without_visible_rails")
	set_meta("gate_open", false)
	set_gate_enabled(visible)


func _collect_roller_pivots(panel: Node3D) -> Array[Node3D]:
	var pivots: Array[Node3D] = []
	for child in panel.find_children("RollerPivot_*", "Node3D", true, false):
		if child is Node3D:
			pivots.append(child as Node3D)
	return pivots


func _set_roller_roll(angle: float) -> void:
	for pivot in _roller_pivots:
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
	_gate_panel.position = _closed_position + Vector3(distance, 0.0, inward_offset)
	_set_roller_roll(distance / ROLLER_RADIUS_METRES)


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
	_gate_panel.collision_layer = 1 if should_enable else 0
	_gate_panel.collision_mask = 1 if should_enable else 0
	var panel_collision := _gate_panel.get_node_or_null("PanelCollision") as CollisionShape3D
	if panel_collision != null:
		panel_collision.disabled = not should_enable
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

	var current_distance := clampf(_gate_panel.position.x - _closed_position.x, 0.0, GATE_SLIDE_DISTANCE)
	var target_distance := GATE_SLIDE_DISTANCE if should_open else 0.0
	if not animate or not is_inside_tree():
		_apply_gate_travel_distance(target_distance)
		return

	_gate_tween = create_tween()
	_gate_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_gate_tween.set_trans(Tween.TRANS_CUBIC)
	_gate_tween.set_ease(Tween.EASE_IN_OUT)
	_gate_tween.tween_method(Callable(self, "_apply_gate_travel_distance"), current_distance, target_distance, GATE_ANIMATION_SECONDS)
