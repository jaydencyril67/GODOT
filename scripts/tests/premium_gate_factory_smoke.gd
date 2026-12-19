extends SceneTree

const PremiumGateScene: PackedScene = preload("res://scenes/gates/premium_gate.tscn")
const GateMaterialLibraryScript = preload("res://scripts/world/gate_material_library.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var gate := PremiumGateScene.instantiate() as StaticBody3D
	if not is_instance_valid(gate):
		_fail("The authored Project Factory Premium Gate scene could not instantiate.")
		return
	root.add_child(gate)
	var model := gate.get_node_or_null("GateModel_premium") as Node3D
	if model == null or gate.scene_file_path != "res://scenes/gates/premium_gate.tscn":
		_fail("The Premium Gate must retain its exact authored Project Factory scene and model root.")
		return
	if not gate.has_method("configure_gate_operation") or not bool(gate.call("configure_gate_operation")):
		_fail("The Premium Gate's own double-leaf controller could not initialize.")
		return
	var textured_surface_count := GateMaterialLibraryScript.apply_project_factory_finish(model)
	if textured_surface_count <= 0 or not bool(model.get_meta("gate_factory_surface_finish_applied", false)):
		_fail("The Premium Gate did not receive the shared Project Factory PBR and roughness finish.")
		return
	if int(gate.get_meta("gate_leaf_count", 0)) != 2:
		_fail("The Premium Gate must retain its two independent hinged leaves.")
		return
	var left_pivot := model.get_node_or_null("GateLeafPivot_Left") as Node3D
	var right_pivot := model.get_node_or_null("GateLeafPivot_Right") as Node3D
	if left_pivot == null or right_pivot == null:
		_fail("The Premium Gate is missing its two authored hinge pivots.")
		return
	for node_name in ["GateLeafCollision_Left", "GateLeafCollision_Right", "GateInteractionFront", "GateInteractionRear"]:
		if gate.get_node_or_null(node_name) == null:
			_fail("The Premium Gate is missing its authored collider or interaction target: " + node_name)
			return
	var mesh_nodes := model.find_children("*", "MeshInstance3D", true, false)
	if mesh_nodes.size() < 55:
		_fail("The transferred Premium Gate must keep its complete layered architectural geometry.")
		return
	for mesh_value in mesh_nodes:
		var mesh_node := mesh_value as MeshInstance3D
		var material := mesh_node.material_override as StandardMaterial3D
		if material == null or not bool(material.get_meta("gate_factory_surface_material", false)) or material.roughness_texture == null:
			_fail("Every visible Premium Gate surface must use the shared textured Project Factory finish.")
			return
	if str(gate.get_meta("gate_state", "")) != "closed" or not bool(gate.get_meta("gate_interaction_enabled", false)):
		_fail("The Premium Gate must initialize closed and interactive.")
		return
	if not bool(gate.call("toggle_gate")):
		_fail("The Premium Gate controller rejected its opening request.")
		return
	await create_timer(1.55).timeout
	if str(gate.get_meta("gate_state", "")) != "open" or not bool(gate.get_meta("gate_passage_clear", false)):
		_fail("The Premium Gate did not complete its opening transition.")
		return
	if not is_equal_approx(left_pivot.rotation.y, PI * 0.5) or not is_equal_approx(right_pivot.rotation.y, -PI * 0.5):
		_fail("The Premium Gate's two leaves must swing clear in opposite directions.")
		return
	for side in ["Left", "Right"]:
		var collision := gate.get_node("GateLeafCollision_" + side) as CollisionShape3D
		if not bool(collision.get_meta("physics_shape_owner_synced", false)):
			_fail("The Premium Gate's " + side + " collision did not follow its moving hinge.")
			return
	if str(gate.get_node("GateInteractionFront").get_meta("interaction_action", "")) != "Close":
		_fail("The Premium Gate's front interaction target did not switch to Close.")
		return
	if not bool(gate.call("toggle_gate")):
		_fail("The Premium Gate controller rejected its closing request.")
		return
	await create_timer(1.55).timeout
	if str(gate.get_meta("gate_state", "")) != "closed" or bool(gate.get_meta("gate_passage_clear", true)):
		_fail("The Premium Gate did not return to its closed state.")
		return
	print("PREMIUM_GATE_FACTORY_SMOKE_TEST: PASS")
	gate.queue_free()
	await process_frame
	quit(0)


func _fail(message: String) -> void:
	push_error("[Premium Gate Factory Smoke] " + message)
	quit(1)
