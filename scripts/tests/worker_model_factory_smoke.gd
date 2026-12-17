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
		_fail("The landing-page Worker Model Factory must remain available without authentication.")
		return
	if str(factory.get_meta("worker_model_factory_view", "")) != "static_studio_preview":
		_fail("The factory must open as a simple static studio preview.")
		return
	if bool(factory.get_meta("worker_model_factory_animated", true)) or not bool(factory.get_meta("worker_model_factory_procedural_motion_disabled", false)):
		_fail("The worker factory must explicitly disable all worker animation.")
		return

	var camera := factory.get_node_or_null("StudioCamera") as Camera3D
	if camera == null or not camera.current:
		_fail("The studio must use its fixed preview camera.")
		return
	for retired_node in ["PlayerCharacter", "MovementJoystick", "WorkerDisplayRing", "FactoryBackWallGoldTrim"]:
		if factory.find_child(retired_node, true, false) != null:
			_fail("The simplified studio still contains a retired practice-room element: " + retired_node)
			return
	for studio_item in ["StudioTable", "StudioChair", "TinyNotebook", "TinyPaper", "TinyPen", "TinyMug"]:
		if factory.find_child(studio_item, true, false) == null:
			_fail("The simple studio is missing a required furniture or small-item node: " + studio_item)
			return

	var worker_model: Node3D
	for _frame in range(240):
		await process_frame
		worker_model = factory.get_node_or_null("WorkerDisplay/StaticWorkerPreview") as Node3D
		if is_instance_valid(worker_model):
			break
	if not is_instance_valid(worker_model) or not worker_model.visible:
		_fail("The local human worker model did not load visibly into the studio.")
		return
	if worker_model.process_mode != Node.PROCESS_MODE_DISABLED:
		_fail("The worker model's processing must be disabled for a completely static preview.")
		return
	if not bool(worker_model.get_meta("worker_factory_static_preview", false)):
		_fail("The loaded worker rig is not marked as the static factory preview.")
		return
	if bool(worker_model.get_meta("worker_animation_playback_enabled", true)) or bool(worker_model.get_meta("worker_procedural_motion_disabled", false)) != true:
		_fail("The preview worker still advertises an animation or procedural-motion path.")
		return
	if worker_model.find_child("HumanMotionLayer", true, false) != null:
		_fail("A procedural HumanMotionLayer must not be attached to the static worker preview.")
		return
	if factory.find_child("WorkerFactoryPreviewActor", true, false) != null:
		_fail("The static preview must not use the roaming CharacterBody worker actor.")
		return

	var skeleton := _find_skeleton(worker_model)
	if skeleton == null or skeleton.get_bone_count() != 71:
		_fail("The static worker must retain the imported 71-bone humanoid rig.")
		return

	var animation_players: Array[AnimationPlayer] = []
	_collect_animation_players(worker_model, animation_players)
	for animation_player in animation_players:
		if animation_player.active or animation_player.is_playing() or animation_player.process_mode != Node.PROCESS_MODE_DISABLED:
			_fail("An imported AnimationPlayer remains enabled in the worker preview.")
			return

	var original_worker_transform := worker_model.transform
	var original_bone_poses: Array[Transform3D] = []
	for bone_index in range(skeleton.get_bone_count()):
		original_bone_poses.append(skeleton.get_bone_pose(bone_index))

	for _frame in range(90):
		await process_frame

	if not original_worker_transform.is_equal_approx(worker_model.transform):
		_fail("The worker model's transform changed during the static-preview observation window.")
		return
	for bone_index in range(skeleton.get_bone_count()):
		if not original_bone_poses[bone_index].is_equal_approx(skeleton.get_bone_pose(bone_index)):
			_fail("The worker skeleton changed pose while animation was disabled.")
			return

	var game_source := FileAccess.get_file_as_string(GAME_SCRIPT_PATH)
	if not game_source.contains('var worker_factory := _add_action_button(menu, "WORKER MODEL FACTORY"'):
		_fail("The landing page does not contain a direct Worker Model Factory button.")
		return
	if not game_source.contains('worker_factory.set_meta("requires_account", false)'):
		_fail("The landing-page Worker Model Factory button must remain available before login.")
		return
	var opener_start := game_source.find("func _open_worker_model_factory() -> void:")
	var opener_end := game_source.find("\nfunc ", opener_start + 1)
	var opener_source := game_source.substr(opener_start, opener_end - opener_start) if opener_start >= 0 and opener_end > opener_start else ""
	if opener_source.is_empty() or opener_source.contains("is_authenticated") or opener_source.contains("_ensure_account_for_landing_action"):
		_fail("Opening the Worker Model Factory must not pass through account authentication.")
		return

	print("WORKER_MODEL_FACTORY_SMOKE_TEST: PASS | direct_landing_entry=verified | no_auth=verified | simple_studio=verified | 71_bone_worker_static=verified | animation_disabled=verified")
	quit(0)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _collect_animation_players(node: Node, output: Array[AnimationPlayer]) -> void:
	if node is AnimationPlayer:
		output.append(node as AnimationPlayer)
	for child in node.get_children():
		_collect_animation_players(child, output)


func _fail(message: String) -> void:
	push_error("[WorkerModelFactorySmoke] " + message)
	print("WORKER_MODEL_FACTORY_SMOKE_TEST: FAIL")
	quit(1)
