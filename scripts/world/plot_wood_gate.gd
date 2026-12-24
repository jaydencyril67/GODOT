extends Node3D
## Reusable all-wood double-swing plot gate.
## Each leaf is its own AnimatableBody3D so the collision shape rotates with its timber.

const GATE_ANIMATION_SECONDS := 0.65
const GATE_OPEN_ANGLE := PI * 0.5

@onready var _left_leaf: AnimatableBody3D = $LeftLeaf
@onready var _right_leaf: AnimatableBody3D = $RightLeaf

var _gate_open := false
var _gate_tween: Tween


func _ready() -> void:
	_left_leaf.rotation = Vector3.ZERO
	_right_leaf.rotation = Vector3(0.0, PI, 0.0)
	_left_leaf.sync_to_physics = true
	_right_leaf.sync_to_physics = true
	_gate_open = false
	set_meta("gate_type", "wood")
	set_meta("gate_model", "framed_timber_double_swing_braced")
	set_meta("gate_opening_width_metres", 7.639228)
	set_meta("gate_default_for_plot_openings", true)
	set_meta("gate_hardware", "none_all_wooden")
	set_meta("gate_physics_mode", "one_physics_synced_animatable_body_per_leaf")
	set_meta("gate_open", false)


func is_gate_open() -> bool:
	return _gate_open


func toggle_gate() -> bool:
	set_gate_open(not _gate_open)
	return true


func set_gate_open(should_open: bool, animate: bool = true) -> void:
	_gate_open = should_open
	set_meta("gate_open", _gate_open)

	if is_instance_valid(_gate_tween) and _gate_tween.is_running():
		_gate_tween.kill()

	var left_target := -GATE_OPEN_ANGLE if should_open else 0.0
	var right_target := PI + GATE_OPEN_ANGLE if should_open else PI
	if not animate or not is_inside_tree():
		_left_leaf.rotation.y = left_target
		_right_leaf.rotation.y = right_target
		return

	# Run the swing in the physics tick. Each leaf is itself an AnimatableBody3D
	# with sync_to_physics enabled, so the visible timber and its collider share
	# the exact same transform throughout the complete open/close animation.
	_gate_tween = create_tween()
	_gate_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_gate_tween.set_parallel(true)
	_gate_tween.set_trans(Tween.TRANS_SINE)
	_gate_tween.set_ease(Tween.EASE_IN_OUT)
	_gate_tween.tween_property(_left_leaf, "rotation:y", left_target, GATE_ANIMATION_SECONDS)
	_gate_tween.tween_property(_right_leaf, "rotation:y", right_target, GATE_ANIMATION_SECONDS)
