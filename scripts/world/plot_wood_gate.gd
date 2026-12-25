extends Node3D
## Reusable all-wood double-swing plot gate.
## Each leaf is its own AnimatableBody3D so the collision shape rotates with its timber.

const GATE_ANIMATION_SECONDS := 0.65
const GATE_OPEN_ANGLE := PI * 0.5

@onready var _left_leaf: AnimatableBody3D = $LeftLeaf
@onready var _right_leaf: AnimatableBody3D = $RightLeaf
@onready var _gate_pillar_physics: StaticBody3D = $GatePillarPhysics

var _gate_open := false
var _gate_enabled := true
var _gate_tween: Tween


func _ready() -> void:
	# Keep each leaf's closed orientation explicit. The right leaf begins at
	# 180 degrees so its timber faces inward, but its opening motion is only a
	# 90-degree swing from this orientation.
	_left_leaf.quaternion = Quaternion(Vector3.UP, 0.0)
	_right_leaf.quaternion = Quaternion(Vector3.UP, PI)
	_left_leaf.sync_to_physics = true
	_right_leaf.sync_to_physics = true
	_gate_open = false
	set_meta("gate_type", "wood")
	set_meta("gate_model", "framed_timber_double_swing_braced")
	set_meta("gate_opening_width_metres", 7.639228)
	set_meta("gate_default_for_plot_openings", true)
	set_meta("gate_hardware", "none_all_wooden")
	set_meta("gate_physics_mode", "one_physics_synced_animatable_body_per_leaf")
	set_meta("gate_animation_interpolation", "shortest_arc_quaternion_slerp")
	set_meta("gate_open", false)
	set_gate_enabled(visible)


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
	_gate_open = should_open
	set_meta("gate_open", _gate_open)

	if is_instance_valid(_gate_tween) and _gate_tween.is_running():
		_gate_tween.kill()

	# The leaves use opposite swing directions. Quaternion slerp guarantees
	# that both travel the shortest 90-degree arc, including when a new request
	# reverses an animation that is already in progress.
	var left_target := Quaternion(Vector3.UP, -GATE_OPEN_ANGLE if should_open else 0.0)
	var right_target := Quaternion(Vector3.UP, PI + GATE_OPEN_ANGLE if should_open else PI)
	if not animate or not is_inside_tree():
		_left_leaf.quaternion = left_target
		_right_leaf.quaternion = right_target
		return

	# Run the swing in the physics tick. Each leaf is itself an AnimatableBody3D
	# with sync_to_physics enabled, so the visible timber and its collider share
	# the exact same transform throughout the complete open/close animation.
	_gate_tween = create_tween()
	_gate_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_gate_tween.set_parallel(true)
	_gate_tween.set_trans(Tween.TRANS_SINE)
	_gate_tween.set_ease(Tween.EASE_IN_OUT)
	_gate_tween.tween_property(_left_leaf, "quaternion", left_target, GATE_ANIMATION_SECONDS)
	_gate_tween.tween_property(_right_leaf, "quaternion", right_target, GATE_ANIMATION_SECONDS)
