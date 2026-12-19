extends SceneTree

const LuxuryGateScene: PackedScene = preload("res://scenes/gates/luxury_gate.tscn")
const GateMaterialLibraryScript = preload("res://scripts/world/gate_material_library.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var gate := LuxuryGateScene.instantiate() as StaticBody3D
	if not is_instance_valid(gate):
		_fail("The authored Project Factory Luxury Gate scene could not instantiate.")
		return
	root.add_child(gate)
	var model := gate.get_node_or_null("GateModel_luxury") as Node3D
	if model == null or gate.scene_file_path != "res://scenes/gates/luxury_gate.tscn":
		_fail("The Luxury Gate must retain its exact authored Project Factory scene and model root.")
		return
	var textured_surface_count := GateMaterialLibraryScript.apply_project_factory_finish(model)
	if textured_surface_count <= 0 or not bool(model.get_meta("gate_factory_surface_finish_applied", false)):
		_fail("The Luxury Gate did not receive the shared Project Factory PBR and roughness finish.")
		return
	if not gate.has_method("configure_gate_operation") or not bool(gate.call("configure_gate_operation")):
		_fail("The Luxury Gate's own sliding controller could not initialize.")
		return
	if str(gate.get_meta("gate_operation_mode", "")) != "single_panel_sliding" or int(gate.get_meta("gate_panel_count", 0)) != 1 or int(gate.get_meta("gate_leaf_count", -1)) != 0:
		_fail("The Luxury Gate must operate as one sliding panel rather than hinged leaves.")
		return
	var panel := model.get_node_or_null("GateSlidePanel") as Node3D
	var collision := gate.get_node_or_null("GatePanelCollision") as CollisionShape3D
	if panel == null or collision == null or collision.shape == null:
		_fail("The Luxury Gate is missing its authored sliding panel or moving collider.")
		return
	if model.get_node_or_null("GateLeafPivot_Left") != null or model.get_node_or_null("GateLeafPivot_Right") != null:
		_fail("The Luxury Gate must not contain swing-gate leaf pivots.")
		return
	if model.find_children("*", "MeshInstance3D", true, false).size() < 100:
		_fail("The transferred Luxury Gate must retain its complete detailed geometry.")
		return
	if not model.find_children("*", "Light3D", true, false).is_empty():
		_fail("The Luxury Gate must reuse shared lighting rather than adding gate-specific real-time lights.")
		return
	for node_name in ["GateInteractionFront", "GateInteractionRear"]:
		if gate.get_node_or_null(node_name) == null:
			_fail("The Luxury Gate is missing an authored two-sided interaction target.")
			return
	if str(gate.get_meta("gate_state", "")) != "closed" or not bool(gate.get_meta("gate_interaction_enabled", false)):
		_fail("The Luxury Gate must initialize closed and interactive.")
		return
	if not bool(gate.call("toggle_gate")):
		_fail("The Luxury Gate controller rejected its sliding-open request.")
		return
	await create_timer(2.40).timeout
	if str(gate.get_meta("gate_state", "")) != "open" or not bool(gate.get_meta("gate_passage_clear", false)) or not is_equal_approx(panel.position.x, 8.55):
		_fail("The Luxury Gate did not complete its full 8.55-metre sliding-open movement.")
		return
	if not is_equal_approx(collision.position.x, panel.position.x) or not bool(collision.get_meta("physics_shape_owner_synced", false)):
		_fail("The Luxury Gate's collider did not follow its moving panel.")
		return
	for node_name in ["GateInteractionFront", "GateInteractionRear"]:
		if str(gate.get_node(node_name).get_meta("interaction_action", "")) != "Close":
			_fail("The Luxury Gate interaction did not switch to Close while open.")
			return
	if not bool(gate.call("toggle_gate")):
		_fail("The Luxury Gate controller rejected its sliding-close request.")
		return
	await create_timer(2.40).timeout
	if str(gate.get_meta("gate_state", "")) != "closed" or bool(gate.get_meta("gate_passage_clear", true)) or not is_zero_approx(panel.position.x) or not is_zero_approx(collision.position.x):
		_fail("The Luxury Gate did not return to its closed position with collision restored.")
		return
	for node_name in ["GateInteractionFront", "GateInteractionRear"]:
		if str(gate.get_node(node_name).get_meta("interaction_action", "")) != "Open":
			_fail("The Luxury Gate interaction did not return to Open while closed.")
			return
	print("LUXURY_GATE_FACTORY_SMOKE_TEST: PASS")
	gate.queue_free()
	await process_frame
	quit(0)


func _fail(message: String) -> void:
	push_error("[Luxury Gate Factory Smoke] " + message)
	quit(1)
