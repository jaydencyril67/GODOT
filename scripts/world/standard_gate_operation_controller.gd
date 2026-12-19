extends StaticBody3D
const TRANSITION_SECONDS := 1.35
var _gate_tween: Tween
var _configured := false

func configure_gate_operation() -> bool:
	var model := get_node_or_null("GateModel_standard") as Node3D
	if not is_instance_valid(model):
		push_error("[StandardGate] Missing GateModel_standard.")
		return false
	if not _restore_x_cross_brace_transforms(model):
		return false
	for side in ["Left", "Right"]:
		var pivot := model.get_node_or_null("GateLeafPivot_" + side) as Node3D
		var collision := get_node_or_null("GateLeafCollision_" + side) as CollisionShape3D
		if not is_instance_valid(pivot) or not is_instance_valid(collision) or collision.shape == null:
			push_error("[StandardGate] Missing " + side + " leaf hinge or collider.")
			return false
		collision.set_meta("gate_leaf_collision", true)
		collision.set_meta("gate_leaf_pivot", pivot)
		collision.set_meta("gate_leaf_centre_offset", Vector3(1.675 if side == "Left" else -1.675, 1.05, 0.0))
		pivot.set_meta("gate_leaf_collision_shape", collision)
		pivot.rotation.y = 0.0
		_update_leaf_collision(collision)
	set_meta("gate_leaf_count", 2)
	set_meta("gate_interaction_enabled", true)
	set_meta("gate_target_open", false)
	set_meta("gate_state", "closed")
	set_meta("gate_passage_clear", false)
	set_meta("gate_leaf_collision_follows_hinge_animation", true)
	_set_interaction_action("Open")
	_configured = true
	return true


func _restore_x_cross_brace_transforms(model: Node3D) -> bool:
	var transforms: Array[Transform3D] = [
		Transform3D(
			Basis(Vector3(-0.0411, 0.0912, 0.0), Vector3(3.06, 1.38, 0.0), Vector3(0.0, 0.0, 0.10)),
			Vector3(1.675, 1.17, 0.172)
		),
		Transform3D(
			Basis(Vector3(0.0411, 0.0912, 0.0), Vector3(3.06, -1.38, 0.0), Vector3(0.0, 0.0, 0.10)),
			Vector3(1.675, 1.17, 0.172)
		),
		Transform3D(
			Basis(Vector3(-0.0411, 0.0912, 0.0), Vector3(3.06, 1.38, 0.0), Vector3(0.0, 0.0, 0.10)),
			Vector3(1.675, 1.17, -0.172)
		),
		Transform3D(
			Basis(Vector3(0.0411, 0.0912, 0.0), Vector3(3.06, -1.38, 0.0), Vector3(0.0, 0.0, 0.10)),
			Vector3(1.675, 1.17, -0.172)
		)
	]
	for side in ["Left", "Right"]:
		var batch := model.get_node_or_null("GateLeafPivot_" + side + "/Standard_Gate_Leaf/" + side + "_X_Cross_Braces_Batch") as MultiMeshInstance3D
		if batch == null or batch.multimesh == null or batch.multimesh.instance_count != transforms.size():
			push_error("[StandardGate] Missing authored " + side + " X-brace MultiMesh batch.")
			return false
		for instance_index in range(transforms.size()):
			batch.multimesh.set_instance_transform(instance_index, transforms[instance_index])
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
	var model := get_node_or_null("GateModel_standard") as Node3D
	var left := model.get_node_or_null("GateLeafPivot_Left") as Node3D
	var right := model.get_node_or_null("GateLeafPivot_Right") as Node3D
	var left_collision := left.get_meta("gate_leaf_collision_shape") as CollisionShape3D
	var right_collision := right.get_meta("gate_leaf_collision_shape") as CollisionShape3D
	if not is_instance_valid(left_collision) or not is_instance_valid(right_collision):
		push_error("[StandardGate] Cannot move both leaves: a hinge collider is missing.")
		return false
	if is_instance_valid(_gate_tween) and _gate_tween.is_running():
		_gate_tween.kill()
	set_meta("gate_target_open", open)
	set_meta("gate_state", "opening" if open else "closing")
	set_meta("gate_passage_clear", false)
	_set_interaction_action("Close" if open else "Open")
	_gate_tween = create_tween()
	_gate_tween.set_parallel(true)
	_gate_tween.tween_method(Callable(self, "_set_leaf_rotation").bind(left, left_collision), left.rotation.y, PI * 0.5 if open else 0.0, TRANSITION_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_gate_tween.tween_method(Callable(self, "_set_leaf_rotation").bind(right, right_collision), right.rotation.y, -PI * 0.5 if open else 0.0, TRANSITION_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_gate_tween.finished.connect(_finish_transition.bind(open))
	return true

func _set_leaf_rotation(rotation_y: float, pivot: Node3D, collision: CollisionShape3D) -> void:
	if not is_instance_valid(pivot) or not is_instance_valid(collision):
		return
	pivot.rotation.y = rotation_y
	_update_leaf_collision(collision)

func _update_leaf_collision(collision: CollisionShape3D) -> void:
	var pivot := collision.get_meta("gate_leaf_pivot") as Node3D
	var model := pivot.get_parent() as Node3D if is_instance_valid(pivot) else null
	if not is_instance_valid(model):
		return
	var offset: Vector3 = collision.get_meta("gate_leaf_centre_offset", Vector3.ZERO)
	collision.transform = model.transform * pivot.transform * Transform3D(Basis.IDENTITY, offset)
	var owner_id := -1
	for candidate in get_shape_owners():
		if shape_owner_get_owner(candidate) == collision:
			owner_id = candidate
			break
	if owner_id >= 0:
		shape_owner_set_transform(owner_id, collision.transform)
		collision.set_meta("physics_shape_owner_synced", true)
		if is_inside_tree():
			var shape_index := 0
			for candidate in get_shape_owners():
				var count := shape_owner_get_shape_count(candidate)
				if candidate == owner_id:
					for _i in range(count):
						PhysicsServer3D.body_set_shape_transform(get_rid(), shape_index, collision.transform)
						shape_index += 1
					break
				shape_index += count

func _finish_transition(open: bool) -> void:
	set_meta("gate_state", "open" if open else "closed")
	set_meta("gate_passage_clear", open)
	_set_interaction_action("Close" if open else "Open")

func _set_interaction_action(action: String) -> void:
	for node_name in ["GateInteractionFront", "GateInteractionRear"]:
		var target := get_node_or_null(node_name) as Area3D
		if is_instance_valid(target):
			target.set_meta("interaction_action", action)
