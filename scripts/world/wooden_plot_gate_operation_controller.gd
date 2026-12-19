extends StaticBody3D

const TRANSITION_SECONDS := 1.20
const FenceMaterialLibraryScript = preload("res://scripts/world/fence_material_library.gd")

var _gate_tween: Tween
var _configured := false


func configure_gate_operation(initially_open: bool = false) -> bool:
	var model := get_node_or_null("GateModel_wooden") as Node3D
	if not is_instance_valid(model):
		push_error("[WoodenPlotGate] Missing GateModel_wooden.")
		return false

	for side in ["Left", "Right"]:
		var pivot := model.get_node_or_null("GateLeafPivot_" + side) as Node3D
		var collision := get_node_or_null("GateLeafCollision_" + side) as CollisionShape3D
		if not is_instance_valid(pivot) or not is_instance_valid(collision) or collision.shape == null:
			push_error("[WoodenPlotGate] Missing " + side + " timber leaf hinge or collider.")
			return false
		collision.set_meta("gate_leaf_collision", true)
		collision.set_meta("gate_leaf_pivot", pivot)
		collision.set_meta("gate_leaf_centre_offset", Vector3(1.96 if side == "Left" else -1.96, 1.39, 0.0))
		pivot.set_meta("gate_leaf_collision_shape", collision)
		pivot.rotation.y = (PI * 0.5 if side == "Left" else -PI * 0.5) if initially_open else 0.0
		_update_leaf_collision(collision)

	_apply_wood_finish(model)
	set_meta("gate_design_id", "wooden")
	set_meta("gate_model_id", "wooden")
	set_meta("gate_operation_mode", "hinged_double_leaf")
	set_meta("gate_leaf_count", 2)
	set_meta("gate_leaf_collision_shape_count", 2)
	set_meta("gate_panel_collision_shape_count", 0)
	set_meta("gate_interaction_enabled", true)
	set_meta("gate_target_open", initially_open)
	set_meta("gate_state", "open" if initially_open else "closed")
	set_meta("gate_passage_clear", initially_open)
	set_meta("gate_passage_clear_when_open", true)
	set_meta("gate_leaf_collision_follows_hinge_animation", true)
	set_meta("gate_asset_source", "authored_wooden_plot_gate_scene")
	set_meta("gate_factory_finish_applied", true)
	_set_interaction_action("Close" if initially_open else "Open")
	_configured = true
	return true


func _apply_wood_finish(model: Node3D) -> void:
	var timber_material := FenceMaterialLibraryScript.create_material(1, "pickets", true)
	var post_material := FenceMaterialLibraryScript.create_material(1, "posts", true)
	for value in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := value as MeshInstance3D
		if not is_instance_valid(mesh_instance):
			continue
		if mesh_instance.name.begins_with("GatePost") or mesh_instance.name.contains("Stile"):
			mesh_instance.material_override = post_material
		elif mesh_instance.name.begins_with("GateHardware"):
			continue
		else:
			mesh_instance.material_override = timber_material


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
	var model := get_node_or_null("GateModel_wooden") as Node3D
	var left := model.get_node_or_null("GateLeafPivot_Left") as Node3D if is_instance_valid(model) else null
	var right := model.get_node_or_null("GateLeafPivot_Right") as Node3D if is_instance_valid(model) else null
	var left_collision := get_node_or_null("GateLeafCollision_Left") as CollisionShape3D
	var right_collision := get_node_or_null("GateLeafCollision_Right") as CollisionShape3D
	if not is_instance_valid(left) or not is_instance_valid(right) or not is_instance_valid(left_collision) or not is_instance_valid(right_collision):
		push_error("[WoodenPlotGate] Cannot move both timber leaves: a hinge collider is missing.")
		return false
	if is_instance_valid(_gate_tween) and _gate_tween.is_running():
		_gate_tween.kill()
	set_meta("gate_target_open", open)
	set_meta("gate_state", "opening" if open else "closing")
	set_meta("gate_passage_clear", false)
	_set_interaction_action("Close" if open else "Open")
	_gate_tween = create_tween()
	_gate_tween.set_parallel(true)
	_gate_tween.tween_method(
		Callable(self, "_set_leaf_rotation").bind(left, left_collision),
		left.rotation.y,
		PI * 0.5 if open else 0.0,
		TRANSITION_SECONDS
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_gate_tween.tween_method(
		Callable(self, "_set_leaf_rotation").bind(right, right_collision),
		right.rotation.y,
		-PI * 0.5 if open else 0.0,
		TRANSITION_SECONDS
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_gate_tween.finished.connect(_finish_transition.bind(open))
	return true


func _set_leaf_rotation(rotation_y: float, pivot: Node3D, collision: CollisionShape3D) -> void:
	if not is_instance_valid(pivot) or not is_instance_valid(collision):
		return
	pivot.rotation.y = rotation_y
	_update_leaf_collision(collision)


func _update_leaf_collision(collision: CollisionShape3D) -> void:
	if not is_instance_valid(collision):
		return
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
	if owner_id < 0:
		collision.set_meta("physics_shape_owner_synced", false)
		return
	shape_owner_set_transform(owner_id, collision.transform)
	collision.set_meta("physics_shape_owner_synced", true)
	if is_inside_tree():
		var shape_index := 0
		for candidate in get_shape_owners():
			var shape_count := shape_owner_get_shape_count(candidate)
			if candidate == owner_id:
				for _index in range(shape_count):
					PhysicsServer3D.body_set_shape_transform(get_rid(), shape_index, collision.transform)
					shape_index += 1
				break
			shape_index += shape_count


func _finish_transition(open: bool) -> void:
	set_meta("gate_state", "open" if open else "closed")
	set_meta("gate_target_open", open)
	set_meta("gate_passage_clear", open)
	_set_interaction_action("Close" if open else "Open")


func _set_interaction_action(action: String) -> void:
	for node_name in ["GateInteractionFront", "GateInteractionRear"]:
		var target := get_node_or_null(node_name) as Area3D
		if is_instance_valid(target):
			target.set_meta("interaction_action", action)
