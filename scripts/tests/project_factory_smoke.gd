extends SceneTree
# Confirm Project Factory loads its environment and controls with no legacy gate.
const FactoryScene: PackedScene = preload("res://scenes/project_factory.tscn")

func _initialize() -> void:
	call_deferred("_run_test")

func _run_test() -> void:
	var factory := FactoryScene.instantiate() as Node3D
	if factory == null:
		_fail("Project Factory scene could not instantiate.")
		return
	root.add_child(factory)
	var ready := false
	for _frame in range(360):
		if bool(factory.get_meta("project_factory_ready", false)):
			ready = true
			break
		await process_frame
	if not ready:
		_fail("Factory did not finish creating the clean ground, environment and controls.")
		return
	if str(factory.get_meta("project_factory_build_mode", "")) != "frame_budgeted_staged_loading" or int(factory.get_meta("project_factory_build_batches_completed", 0)) < 5:
		_fail("Project Factory must complete its staged, frame-budgeted startup sequence.")
		return
	if bool(factory.get_meta("project_factory_requires_account", true)) or not bool(factory.get_meta("project_factory_campus_grass_material_applied", false)):
		_fail("Factory authentication or campus grass setup is incorrect.")
		return
	if not bool(factory.get_meta("project_factory_has_campus_joystick", false)) or not bool(factory.get_meta("project_factory_has_run_jump_bend", false)):
		_fail("Campus character controls are incomplete.")
		return
	if not bool(factory.get_meta("project_factory_studio_geometry_removed", false)) or not bool(factory.get_meta("project_factory_world_labels_removed", false)):
		_fail("Project Factory must remain free of the removed studio structures and world-space labels.")
		return
	if factory.get_node_or_null("Campus_Matched_Natural_Grass_Ground") == null:
		_fail("The campus-matched grass ground must remain.")
		return
	if factory.find_child("Standard_Gate_Leaf", true, false) != null or factory.find_child("GateModel_standard", true, false) != null:
		_fail("The old Standard Gate must be completely absent from Project Factory during the clean rebuild stage.")
		return
	if bool(factory.get_meta("project_factory_standard_gate_present", false)):
		_fail("Project Factory must not advertise the retired Standard Gate as present.")
		return
	if factory.find_children("*", "Label3D", true, false).size() != 0:
		_fail("World-space factory labels must be removed.")
		return
	for obsolete_name in ["Studio_Canopy_Roof", "Project_Factory_Welcome_Sign", "FactoryTitle", "Project_Bay_01_Title", "Bench_01_Top_-2.2"]:
		if factory.find_child(obsolete_name, true, false) != null:
			_fail("Obsolete Project Factory scenery or label remains: " + obsolete_name)
			return
	var player := factory.get_node_or_null("PlayerCharacter") as CharacterBody3D
	var camera := factory.get_node_or_null("PlayerCamera") as Camera3D
	if player == null or camera == null or not camera.current or player.physics_interpolation_mode != Node.PHYSICS_INTERPOLATION_MODE_ON:
		_fail("First-person player or camera setup is invalid.")
		return
	for name in ["MovementJoystick", "SprintButton", "JumpButton", "BendButton", "BackButton"]:
		if factory.find_child(name, true, false) == null:
			_fail("Missing required control: " + name)
			return
	var world := factory.get_node_or_null("Campus_Matched_World_Environment") as WorldEnvironment
	if world == null or world.environment == null or not world.environment.fog_enabled:
		_fail("Campus environment is missing.")
		return
	var main_script := FileAccess.get_file_as_string("res://scripts/digitalworld_game.gd")
	if not main_script.contains("PROJECT_FACTORY_SCENE_PATH") or not main_script.contains("_open_project_factory") or not main_script.contains("PROJECT FACTORY"):
		_fail("Landing page access is missing.")
		return
	print("PROJECT_FACTORY_SMOKE_TEST: PASS")
	factory.queue_free()
	await process_frame
	quit(0)

func _fail(message: String) -> void:
	push_error("[Project Factory Smoke] " + message)
	quit(1)

func _collect_gate_descendants(parent: Node, output: Array[Node]) -> void:
	for child in parent.get_children():
		output.append(child)
		_collect_gate_descendants(child, output)
