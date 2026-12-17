extends SceneTree

const FactoryScene: PackedScene = preload("res://scenes/worker_model_factory.tscn")
const GAME_SCRIPT_PATH := "res://scripts/digitalworld_game.gd"


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var factory := FactoryScene.instantiate() as Node3D
	if not is_instance_valid(factory):
		_fail("The authored Worker Model Factory scene could not be instantiated.")
		return
	root.add_child(factory)
	await process_frame

	if bool(factory.get_meta("worker_model_factory_requires_account", true)):
		_fail("The local Worker Model Factory must not require account authentication.")
		return
	if str(factory.get_meta("worker_model_factory_view", "")) != "campus_style_first_person":
		_fail("The factory must use the campus-style first-person character view.")
		return

	var player := factory.get_node_or_null("PlayerCharacter") as CharacterBody3D
	var camera := factory.get_node_or_null("PlayerCharacter/PlayerCamera") as Camera3D
	var joystick := factory.get_node_or_null("FactoryControlsLayer/WorkerFactoryHUD/MovementJoystick")
	if player == null or camera == null or not camera.current or joystick == null:
		_fail("The factory is missing its first-person player, active camera or movement joystick.")
		return
	for control_name in ["SprintButton", "JumpButton", "BendButton"]:
		if factory.find_child(control_name, true, false) == null:
			_fail("The campus-style movement control is missing: " + control_name)
			return

	var worker_actor: CharacterBody3D
	for _frame in range(240):
		await process_frame
		await physics_frame
		worker_actor = factory.find_child("WorkerFactoryPreviewActor", true, false) as CharacterBody3D
		if is_instance_valid(worker_actor):
			break
	if not is_instance_valid(worker_actor):
		_fail("The factory did not place the local human worker model in the practice area.")
		return

	var visual := worker_actor.get_node_or_null("VisualRoot/Rigged_Digital_World_Worker") as Node3D
	var motion_layer := worker_actor.get_node_or_null("HumanMotionLayer")
	if visual == null or not visual.visible or motion_layer == null:
		_fail("The preview worker must retain its visible rig and project-owned HumanMotionLayer.")
		return
	if bool(worker_actor.get_meta("worker_builtin_animation_playback_enabled", true)):
		_fail("The preview worker must not play imported GLB animation clips.")
		return
	var action_catalog: PackedStringArray = motion_layer.call("get_action_catalog")
	if action_catalog.size() < 50:
		_fail("The project-owned procedural worker motion library is not fully bound.")
		return
	if not bool(motion_layer.call("request_action", "work_measure", 0.7)):
		_fail("The worker could not accept a direct procedural action request.")
		return
	for _frame in range(45):
		await process_frame
	if int(motion_layer.call("get_motion_update_count")) <= 0:
		_fail("The worker's procedural motion layer did not update.")
		return

	var game_source := FileAccess.get_file_as_string(GAME_SCRIPT_PATH)
	if not game_source.contains('var worker_factory := _add_action_button(menu, "WORKER MODEL FACTORY"'):
		_fail("The landing page does not contain a direct Worker Model Factory button.")
		return
	if not game_source.contains('worker_factory.set_meta("requires_account", false)'):
		_fail("The landing-page Worker Model Factory button must be available before login.")
		return
	var opener_start := game_source.find("func _open_worker_model_factory() -> void:")
	var opener_end := game_source.find("\nfunc ", opener_start + 1)
	var opener_source := game_source.substr(opener_start, opener_end - opener_start) if opener_start >= 0 and opener_end > opener_start else ""
	if opener_source.is_empty() or opener_source.contains("is_authenticated") or opener_source.contains("_ensure_account_for_landing_action"):
		_fail("Opening the Worker Model Factory must not pass through account authentication.")
		return

	print("WORKER_MODEL_FACTORY_SMOKE_TEST: PASS | unauthenticated_landing_entry=verified | local_71_bone_worker=visible | procedural_motion=verified | campus_first_person_controls=verified")
	quit(0)


func _fail(message: String) -> void:
	push_error("[WorkerModelFactorySmoke] " + message)
	print("WORKER_MODEL_FACTORY_SMOKE_TEST: FAIL")
	quit(1)
