extends Node
## Shared contextual interaction controller for first-person world components.
## A target is eligible only when the camera-centre ray hits it inside the configured
## range and no world geometry meaningfully blocks the line of sight.

const DEFAULT_REFRESH_INTERVAL := 1.0 / 30.0
const OCCLUSION_SURFACE_TOLERANCE := 0.18

var _camera: Camera3D
var _player: CharacterBody3D
var _action_button: Button
var _get_action_label: Callable
var _interaction_handler: Callable
var _interaction_radius := 2.8
var _target_collision_mask := 8
var _occlusion_collision_mask := 1
var _refresh_interval := DEFAULT_REFRESH_INTERVAL
var _refresh_elapsed := 0.0
var _current_target: Node
var _current_shape_index := -1
var _current_action := ""
var _forced_action_label := ""
var _forced_action_target: Node
var _interaction_suppressed := false


func configure(
	camera: Camera3D,
	player: CharacterBody3D,
	action_button: Button,
	get_action_label: Callable,
	interaction_handler: Callable,
	interaction_radius: float = 2.8,
	target_collision_mask: int = 8,
	occlusion_collision_mask: int = 1
) -> void:
	_camera = camera
	_player = player
	_action_button = action_button
	_get_action_label = get_action_label
	_interaction_handler = interaction_handler
	_interaction_radius = maxf(interaction_radius, 0.1)
	_target_collision_mask = target_collision_mask
	_occlusion_collision_mask = occlusion_collision_mask
	_refresh_elapsed = _refresh_interval
	_forced_action_label = ""
	_forced_action_target = null

	set_meta("interaction_profile", "shared_camera_aimed_contextual_interaction")
	set_meta("selection_rule", "camera_center_ray_with_proximity_and_world_line_of_sight")
	set_meta("interaction_radius_metres", _interaction_radius)
	set_meta("target_collision_mask", _target_collision_mask)
	set_meta("occlusion_collision_mask", _occlusion_collision_mask)
	set_meta("single_context_action_button", true)
	set_meta("direct_world_tap_interaction", false)
	set_meta("last_target_resolution", "waiting_for_first_view_query")

	if is_instance_valid(_action_button):
		_action_button.visible = false
		_action_button.text = ""
		_action_button.set_meta("contextual_interaction_button", true)
		if not _action_button.pressed.is_connected(_on_action_button_pressed):
			_action_button.pressed.connect(_on_action_button_pressed)

	set_process(true)


func _process(delta: float) -> void:
	_refresh_elapsed += delta
	if _refresh_elapsed < _refresh_interval:
		return
	_refresh_elapsed = 0.0
	refresh_target()


func set_interaction_suppressed(should_suppress: bool) -> void:
	_interaction_suppressed = should_suppress
	set_meta("interaction_suppressed", _interaction_suppressed)
	if _interaction_suppressed:
		_clear_target("interaction_suppressed")
	else:
		refresh_target()


func refresh_target() -> void:
	if _interaction_suppressed:
		_clear_target("interaction_suppressed")
		return
	if not is_instance_valid(_camera) or not is_instance_valid(_action_button):
		_clear_target("missing_camera_or_button")
		return
	if not _forced_action_label.is_empty() and is_instance_valid(_forced_action_target):
		_set_target(_forced_action_target, -1, _forced_action_label, 0.0)
		return
	var viewport := _camera.get_viewport()
	if viewport == null:
		_clear_target("viewport_unavailable")
		return

	var viewport_size := viewport.get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		_clear_target("empty_viewport")
		return

	var view_center := viewport_size * 0.5
	var ray_origin := _camera.project_ray_origin(view_center)
	var ray_direction := _camera.project_ray_normal(view_center).normalized()
	var ray_end := ray_origin + ray_direction * _interaction_radius
	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	query.collision_mask = _target_collision_mask
	query.collide_with_areas = true
	query.collide_with_bodies = true
	query.hit_from_inside = true
	query.exclude = _get_excluded_rids()

	var world := _camera.get_world_3d()
	if world == null:
		_clear_target("world_unavailable")
		return
	var result := world.direct_space_state.intersect_ray(query)
	if result.is_empty():
		_clear_target("no_interaction_target_on_view_ray")
		return

	var collider: Object = result.get("collider")
	if not (collider is Node):
		_clear_target("ray_target_is_not_a_node")
		return
	var target := collider as Node
	if not target.has_meta("interaction_type"):
		_clear_target("ray_hit_non_interactable:" + target.name)
		return

	var hit_position: Vector3 = result.get("position", ray_end)
	var hit_distance := ray_origin.distance_to(hit_position)
	if hit_distance > _interaction_radius + 0.001:
		_clear_target("target_out_of_range")
		return
	if _is_occluded(world, ray_origin, hit_position):
		_clear_target("blocked_by_world_geometry")
		return

	var shape_index := int(result.get("shape", -1))
	var action_label := ""
	if _get_action_label.is_valid():
		action_label = str(_get_action_label.call(target, shape_index)).strip_edges()
	if action_label.is_empty() and not bool(target.get_meta("interaction_overlay_only", false)):
		_clear_target("target_has_no_action_label:" + str(target.get_meta("interaction_type", "")))
		return

	_set_target(target, shape_index, action_label, hit_distance)


func _is_occluded(world: World3D, ray_origin: Vector3, target_position: Vector3) -> bool:
	if _occlusion_collision_mask == 0:
		return false
	var distance_to_target := ray_origin.distance_to(target_position)
	if distance_to_target <= 0.02:
		return false

	var query := PhysicsRayQueryParameters3D.create(ray_origin, target_position)
	query.collision_mask = _occlusion_collision_mask
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.hit_from_inside = true
	query.exclude = _get_excluded_rids()
	var blocker := world.direct_space_state.intersect_ray(query)
	if blocker.is_empty():
		return false

	var blocker_position: Vector3 = blocker.get("position", target_position)
	var blocker_distance := ray_origin.distance_to(blocker_position)
	# Wall-mounted controls and glazed windows have a shallow physical backing
	# surface directly behind their dedicated interaction hit shape. Only that
	# small mounting tolerance is ignored; a wall farther along the view blocks it.
	return blocker_distance + OCCLUSION_SURFACE_TOLERANCE < distance_to_target


func _get_excluded_rids() -> Array[RID]:
	var excluded: Array[RID] = []
	if is_instance_valid(_player):
		excluded.append(_player.get_rid())
	return excluded


func _set_target(target: Node, shape_index: int, action_label: String, hit_distance: float) -> void:
	set_meta("last_target_resolution", "resolved:" + target.name)
	_current_target = target
	_current_shape_index = shape_index
	_current_action = action_label
	_action_button.text = action_label
	_action_button.disabled = false
	_action_button.visible = not action_label.is_empty()
	set_meta("current_target_name", target.name)
	set_meta("current_interaction_type", str(target.get_meta("interaction_type", "")))
	set_meta("current_shape_index", shape_index)
	set_meta("current_action", action_label)
	set_meta("current_target_distance_metres", hit_distance)


func _clear_target(reason: String = "no_target") -> void:
	set_meta("last_target_resolution", reason)
	_current_target = null
	_current_shape_index = -1
	_current_action = ""
	if is_instance_valid(_action_button):
		_action_button.visible = false
		_action_button.text = ""
		_action_button.disabled = false
	set_meta("current_target_name", "")
	set_meta("current_interaction_type", "")
	set_meta("current_shape_index", -1)
	set_meta("current_action", "")
	set_meta("current_target_distance_metres", -1.0)


func _on_action_button_pressed() -> void:
	activate_current_target()


func activate_current_target() -> bool:
	# Re-check at the moment of activation so a stale prompt cannot operate a
	# component after the player has looked away, moved out of range, or lost LOS.
	refresh_target()
	if not is_instance_valid(_current_target) or _current_action.is_empty():
		return false
	if not _interaction_handler.is_valid():
		return false

	var target := _current_target
	var shape_index := _current_shape_index
	var handled := bool(_interaction_handler.call(target, shape_index))
	refresh_target()
	return handled


func set_forced_action(label: String, target: Node) -> void:
	_forced_action_label = label.strip_edges()
	_forced_action_target = target
	refresh_target()


func clear_forced_action() -> void:
	_forced_action_label = ""
	_forced_action_target = null
	refresh_target()


func has_forced_action() -> bool:
	return not _forced_action_label.is_empty() and is_instance_valid(_forced_action_target)

func get_current_target() -> Node:
	return _current_target


func get_current_shape_index() -> int:
	return _current_shape_index


func get_current_action() -> String:
	return _current_action
