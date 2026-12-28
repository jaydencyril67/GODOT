extends Node3D
## Reusable dark-aluminium, two-panel sliding glass window.
## The panel closest to the player's horizontal position is the one that slides
## across the other panel. Both panels are physics-synchronised so their
## collision surfaces travel with the visible glass and frame.

const BASE_OPENING_WIDTH_METRES := 2.0
const BASE_OPENING_HEIGHT_METRES := 1.7
const PANEL_TRAVEL_BASE_METRES := 1.0
const WINDOW_ANIMATION_SECONDS := 0.58
const WINDOW_VISIBILITY_RANGE_END_METRES := 180.0

@onready var _left_panel: AnimatableBody3D = $LeftPanel
@onready var _right_panel: AnimatableBody3D = $RightPanel
@onready var _outside_interaction_target: Area3D = $OutsideInteractionTarget
@onready var _inside_interaction_target: Area3D = $InsideInteractionTarget

var _left_closed_x := -0.5
var _right_closed_x := 0.5
var _window_open := false
var _window_enabled := true
var _active_sliding_panel_side := ""
var _window_tween: Tween


func _ready() -> void:
	_left_panel.sync_to_physics = true
	_right_panel.sync_to_physics = true
	_left_closed_x = _left_panel.position.x
	_right_closed_x = _right_panel.position.x
	_window_open = false
	_active_sliding_panel_side = ""
	set_meta("window_model", "two_panel_sliding_dark_charcoal_aluminium_tinted_glass")
	set_meta("window_panel_motion", "nearest_side_panel_slides_across_the_other_panel")
	set_meta("window_physics_mode", "one_physics_synced_animatable_body_per_glass_panel")
	_configure_window_rendering()
	set_meta("window_open", false)
	set_meta("window_enabled", true)
	set_meta("window_active_sliding_panel_side", "")
	set_window_enabled(visible)


func _configure_window_rendering() -> void:
	var optimized_mesh_count := 0
	for visual_node in find_children("*", "MeshInstance3D", true, false):
		var visual := visual_node as MeshInstance3D
		if visual == null or visual.mesh == null:
			continue
		# Every frame/glass/handle mesh keeps its own bounds for view-frustum
		# culling and is dropped from rendering beyond the interaction skyline.
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		visual.visibility_range_begin = 0.0
		visual.visibility_range_end = WINDOW_VISIBILITY_RANGE_END_METRES
		visual.set_meta("building_window_visual", true)
		visual.set_meta("distance_cull_metres", WINDOW_VISIBILITY_RANGE_END_METRES)
		optimized_mesh_count += 1
	set_meta("window_render_mesh_count", optimized_mesh_count)
	set_meta("window_render_distance_cull_metres", WINDOW_VISIBILITY_RANGE_END_METRES)
	set_meta("window_render_culling", "individual_mesh_frustum_plus_distance_culling")


func configure_dimensions(opening_width_metres: float, opening_height_metres: float) -> bool:
	if opening_width_metres < 0.2 or opening_height_metres < 0.2:
		return false
	scale = Vector3(
		opening_width_metres / BASE_OPENING_WIDTH_METRES,
		opening_height_metres / BASE_OPENING_HEIGHT_METRES,
		1.0
	)
	set_meta("window_opening_dimensions_metres", Vector2(opening_width_metres, opening_height_metres))
	set_meta("window_opening_width_metres", opening_width_metres)
	set_meta("window_opening_height_metres", opening_height_metres)
	return true


func get_interaction_action() -> String:
	if not _window_enabled:
		return ""
	return "Close" if _window_open else "Open"


func is_window_open() -> bool:
	return _window_open


func is_window_enabled() -> bool:
	return _window_enabled


func get_active_sliding_panel_side() -> String:
	return _active_sliding_panel_side


func toggle_window(player_world_position: Vector3, animate: bool = true) -> bool:
	if not _window_enabled:
		return false

	if _window_open:
		_window_open = false
		set_meta("window_open", false)
		_move_active_panel_to_home(animate)
		return true

	# Compare the player's projected position to both panel centres on the
	# window plane. This works from either side of square or curved shells.
	var local_player_position := to_local(player_world_position)
	var left_distance_squared := Vector2(local_player_position.x - _left_closed_x, local_player_position.y).length_squared()
	var right_distance_squared := Vector2(local_player_position.x - _right_closed_x, local_player_position.y).length_squared()
	_active_sliding_panel_side = "LEFT" if left_distance_squared <= right_distance_squared else "RIGHT"
	set_meta("window_active_sliding_panel_side", _active_sliding_panel_side)

	_window_open = true
	set_meta("window_open", true)
	var selected_panel := _left_panel if _active_sliding_panel_side == "LEFT" else _right_panel
	var selected_home_x := _left_closed_x if _active_sliding_panel_side == "LEFT" else _right_closed_x
	var travel_direction := 1.0 if _active_sliding_panel_side == "LEFT" else -1.0
	_animate_panel_to_x(selected_panel, selected_home_x + travel_direction * PANEL_TRAVEL_BASE_METRES, animate)
	return true


func set_window_enabled(should_enable: bool) -> void:
	_window_enabled = should_enable
	for panel in [_left_panel, _right_panel]:
		panel.collision_layer = 1 if should_enable else 0
		panel.collision_mask = 0
		var panel_collision := panel.get_node_or_null("PanelCollision") as CollisionShape3D
		if panel_collision != null:
			panel_collision.set_deferred("disabled", not should_enable)
	for target in [_outside_interaction_target, _inside_interaction_target]:
		target.collision_layer = 8 if should_enable else 0
		target.collision_mask = 0
		for target_collision in target.get_children():
			if target_collision is CollisionShape3D:
				(target_collision as CollisionShape3D).set_deferred("disabled", not should_enable)
	set_meta("window_enabled", _window_enabled)
	if not should_enable and _window_open:
		_window_open = false
		set_meta("window_open", false)
		_move_active_panel_to_home(false)


func _move_active_panel_to_home(animate: bool) -> void:
	var panel := _left_panel if _active_sliding_panel_side == "LEFT" else _right_panel
	var home_x := _left_closed_x if _active_sliding_panel_side == "LEFT" else _right_closed_x
	_animate_panel_to_x(panel, home_x, animate)


func _animate_panel_to_x(panel: AnimatableBody3D, target_x: float, animate: bool) -> void:
	if is_instance_valid(_window_tween) and _window_tween.is_running():
		_window_tween.kill()
	if not is_inside_tree():
		var immediate_position := panel.position
		immediate_position.x = target_x
		panel.position = immediate_position
		panel.force_update_transform()
		return

	# AnimatableBody3D with sync_to_physics enabled can have an out-of-band
	# transform write replaced by its last physics-server pose. Even an
	# immediate move must therefore be applied from the physics callback.
	# A 1 ms physics tween keeps the no-animation path effectively instant
	# without detaching the visual panel from its synchronized collider.
	_window_tween = create_tween()
	_window_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	if animate:
		_window_tween.set_trans(Tween.TRANS_SINE)
		_window_tween.set_ease(Tween.EASE_IN_OUT)
		_window_tween.tween_property(panel, "position:x", target_x, WINDOW_ANIMATION_SECONDS)
	else:
		_window_tween.tween_property(panel, "position:x", target_x, 0.001)
