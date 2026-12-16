extends RefCounted
## Shared grounded step-up solver for the controllable humanoid player.
## It raises the character only when the complete raised path is clear and
## the destination is supported by a walkable surface.

const MAX_STEP_HEIGHT_METRES := 0.24
const MIN_STEP_HEIGHT_METRES := 0.02
const FLOOR_SNAP_PADDING_METRES := 0.08
const LANDING_PROBE_PADDING_METRES := 0.06
const STEP_QUERY_MARGIN_METRES := 0.005
const MIN_HORIZONTAL_MOTION_METRES := 0.001


static func try_step_up(body: CharacterBody3D, requested_motion: Vector3) -> bool:
	if not is_instance_valid(body) or not body.is_inside_tree():
		return false
	if not body.is_on_floor():
		return false

	var up_direction := body.up_direction.normalized()
	if up_direction.length_squared() <= 0.000001:
		return false
	if body.velocity.dot(up_direction) > 0.05:
		return false

	var horizontal_motion := requested_motion - up_direction * requested_motion.dot(up_direction)
	if horizontal_motion.length() < MIN_HORIZONTAL_MOTION_METRES:
		return false

	var source_transform := body.global_transform
	var initial_collision := KinematicCollision3D.new()
	if not body.test_move(
		source_transform,
		horizontal_motion,
		initial_collision,
		STEP_QUERY_MARGIN_METRES,
		false,
		1
	):
		return false

	var floor_normal_limit := cos(body.floor_max_angle)
	var obstruction_normal := initial_collision.get_normal()
	if (
		initial_collision.get_collider() == null
		or obstruction_normal.dot(up_direction) >= floor_normal_limit
		or obstruction_normal.dot(horizontal_motion.normalized()) > -0.05
	):
		return false

	var maximum_lift := up_direction * MAX_STEP_HEIGHT_METRES
	if body.test_move(source_transform, maximum_lift, null, STEP_QUERY_MARGIN_METRES, false, 1):
		return false

	var raised_transform := source_transform
	raised_transform.origin += maximum_lift
	if body.test_move(raised_transform, horizontal_motion, null, STEP_QUERY_MARGIN_METRES, false, 1):
		return false

	var landing_transform := raised_transform
	landing_transform.origin += horizontal_motion
	var landing_collision := KinematicCollision3D.new()
	var landing_probe := -up_direction * (
		MAX_STEP_HEIGHT_METRES + LANDING_PROBE_PADDING_METRES
	)
	if not body.test_move(
		landing_transform,
		landing_probe,
		landing_collision,
		STEP_QUERY_MARGIN_METRES,
		false,
		1
	):
		return false

	if (
		landing_collision.get_collider() == null
		or landing_collision.get_normal().dot(up_direction) < floor_normal_limit
	):
		return false

	var step_height := MAX_STEP_HEIGHT_METRES + landing_collision.get_travel().dot(up_direction)
	if step_height < MIN_STEP_HEIGHT_METRES or step_height > MAX_STEP_HEIGHT_METRES + 0.001:
		return false

	body.global_position += up_direction * step_height
	body.set_meta("last_automatic_step_up_height_metres", step_height)
	return true
