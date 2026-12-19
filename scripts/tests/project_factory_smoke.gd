extends SceneTree

const FactoryScene: PackedScene = preload("res://scenes/project_factory.tscn")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var factory := FactoryScene.instantiate() as Node3D
	if not is_instance_valid(factory):
		_fail("The empty Project Factory work scene could not instantiate.")
		return
	root.add_child(factory)

	var ready := false
	for _frame in range(360):
		if bool(factory.get_meta("project_factory_ready", false)):
			ready = true
			break
		await process_frame
	if not ready:
		_fail("The Project Factory did not finish its staged work-area setup.")
		return

	if str(factory.get_meta("project_factory_loading_stage", "")) != "complete":
		_fail("The Project Factory must finish loading before becoming the empty work scene.")
		return
	if not bool(factory.get_meta("project_factory_empty_workspace", false)):
		_fail("The Project Factory must declare itself an empty work area ready for new assets.")
		return
	if int(factory.get_meta("project_factory_gate_count", -1)) != 0 or not bool(factory.get_meta("project_factory_gate_previews_removed", false)):
		_fail("No transferred gate preview may remain inside the Project Factory.")
		return

	for removed_node_name in [
		"Standard_Gate_Preview",
		"Premium_Gate_Preview",
		"Luxury_Gate_Preview",
		"Elite_Gate_Preview",
		"StandardGateOpenCloseButton",
		"PremiumGateOpenCloseButton",
		"LuxuryGateOpenCloseButton",
		"EliteGateOpenCloseButton"
	]:
		if factory.find_child(removed_node_name, true, false) != null:
			_fail("The transferred gate asset or its Open/Close control still exists in the Project Factory: " + removed_node_name)
			return

	var gate_nodes := 0
	var pending: Array[Node] = [factory]
	while not pending.is_empty():
		var current := pending.pop_back()
		if current.name.to_lower().contains("gate") or current.has_meta("gate_design_id"):
			gate_nodes += 1
		for child in current.get_children():
			pending.append(child)
	if gate_nodes > 0:
		_fail("The Project Factory must contain no gate models, gate controls or gate-specific nodes.")
		return

	if factory.get_node_or_null("Campus_Matched_Natural_Grass_Ground") == null:
		_fail("The empty Project Factory must retain its reusable grass work surface.")
		return
	if factory.get_node_or_null("PlayerCharacter") == null:
		_fail("The Project Factory must retain its walkable first-person work-scene controller.")
		return
	var hud := factory.find_child("ProjectFactoryHUD", true, false) as Control
	var joystick := factory.find_child("MovementJoystick", true, false) as Control
	if hud == null or joystick == null:
		_fail("The empty Project Factory must retain its navigation and movement controls.")
		return
	if factory.get_node_or_null("Campus_Matched_World_Environment") == null:
		_fail("The Project Factory must keep the shared campus environment while remaining empty.")
		return
	if str(factory.get_meta("project_factory_view", "")) != "walkable_empty_project_work_area":
		_fail("The Project Factory must identify itself as the empty work area, not a gate showroom.")
		return

	print("PROJECT_FACTORY_SMOKE_TEST: PASS")
	factory.queue_free()
	await process_frame
	quit(0)


func _fail(message: String) -> void:
	push_error("[Project Factory Smoke] " + message)
	quit(1)
