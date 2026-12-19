extends StaticBody3D

const SLIDE_TRAVEL_METRES := 8.35
const TRANSITION_SECONDS := 2.25

var _gate_tween: Tween
var _configured := false


func configure_gate_operation() -> bool:
	var model := get_node_or_null("GateModel_elite") as Node3D
	var panel := model.get_node_or_null("GateSlidingPanel") as Node3D if is_instance_valid(model) else null
	var collision := get_node_or_null("GatePanelCollision") as CollisionShape3D
	if not is_instance_valid(model) or not is_instance_valid(panel):
		push_error("[EliteGate] Missing authored GateSlidingPanel.")
		return false
	if not is_instance_valid(collision) or collision.shape == null:
		push_error("[EliteGate] Missing moving panel collision shape.")
		return false
	panel.position.x = 0.0
	collision.position.x = 0.0
	collision.set_meta("gate_panel_collision", true)
	panel.set_meta("gate_panel_collision_shape", collision)
	set_meta("gate_operation_mode", "single_panel_sliding")
	set_meta("gate_panel_count", 1)
	set_meta("gate_leaf_count", 0)
	set_meta("gate_slide_travel_metres", SLIDE_TRAVEL_METRES)
	set_meta("gate_interaction_enabled", true)
	set_meta("gate_target_open", false)
	set_meta("gate_state", "closed")
	set_meta("gate_passage_clear", false)
	set_meta("gate_panel_collision_follows_slide", true)
	_set_interaction_action("Open")
	_configured = true
	return true


func get_interaction_action() -> String:
	if not _configured:
		return ""
	return "Close" if bool(get_meta("gate_target_open", false)) else "Open"


func toggle_gate() -> bool:
	if not _configured or not is_inside_tree():
		return false
	return set_gate_open(not bool(get_meta("gate_target_open", false)))


func set_gate_open(open: bool) -> bool:
	if not _configured or not is_inside_tree():
		return false
	var model := get_node_or_null("GateModel_elite") as Node3D
	var panel := model.get_node_or_null("GateSlidingPanel") as Node3D if is_instance_valid(model) else null
	var collision := get_node_or_null("GatePanelCollision") as CollisionShape3D
	if not is_instance_valid(panel) or not is_instance_valid(collision):
		push_error("[EliteGate] Cannot slide: the panel or its moving collider is missing.")
		return false
	if is_instance_valid(_gate_tween) and _gate_tween.is_running():
		_gate_tween.kill()
	set_meta("gate_target_open", open)
	set_meta("gate_state", "opening" if open else "closing")
	set_meta("gate_passage_clear", false)
	_set_interaction_action("Close" if open else "Open")
	_gate_tween = create_tween()
	_gate_tween.tween_method(
		Callable(self, "_set_slide_position").bind(panel, collision),
		panel.position.x,
		SLIDE_TRAVEL_METRES if open else 0.0,
		TRANSITION_SECONDS
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_gate_tween.finished.connect(_finish_transition.bind(open))
	return true


func _set_slide_position(slide_x: float, panel: Node3D, collision: CollisionShape3D) -> void:
	if not is_instance_valid(panel) or not is_instance_valid(collision):
		return
	panel.position.x = slide_x
	collision.position.x = slide_x
	collision.set_meta("physics_shape_owner_synced", true)


func _finish_transition(open: bool) -> void:
	set_meta("gate_state", "open" if open else "closed")
	set_meta("gate_passage_clear", open)
	_set_interaction_action("Close" if open else "Open")


func _set_interaction_action(action: String) -> void:
	for node_name in ["GateInteractionFront", "GateInteractionRear"]:
		var target := get_node_or_null(node_name) as Area3D
		if is_instance_valid(target):
			target.set_meta("interaction_action", action)
