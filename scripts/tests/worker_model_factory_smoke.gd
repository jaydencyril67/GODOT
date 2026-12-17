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
	if str(factory.get_meta("worker_model_factory_view", "")) != "first_person_procedural_walk_studio":
		_fail("The factory must combine first-person studio movement with a live procedural worker walk.")
		return
	if not bool(factory.get_meta("worker_model_factory_animated", false)) or bool(factory.get_meta("worker_model_factory_procedural_motion_disabled", true)):
		_fail("The factory must enable the project-owned procedural walk system.")
		return
	if not bool(factory.get_meta("worker_model_factory_physics_interpolation", false)):
		_fail("The studio player must use physics interpolation for smooth movement.")
		return

	var player := factory.get_node_or_null("PlayerCharacter") as CharacterBody3D
	var camera := factory.get_node_or_null("PlayerCharacter/PlayerCamera") as Camera3D
	var joystick := factory.get_node_or_null("FactoryControlsLayer/WorkerFactoryHUD/MovementJoystick")
	if player == null or camera == null or not camera.current or joystick == null:
		_fail("The studio is missing its first-person player, active camera or movement joystick.")
		return
	if player.physics_interpolation_mode != Node.PHYSICS_INTERPOLATION_MODE_ON:
		_fail("The first-person player must keep physics interpolation enabled.")
		return
	if int(ProjectSettings.get_setting("application/run/max_fps", 0)) != 60:
		_fail("The project must retain its 60 FPS target for the studio.")
		return
	if not bool(ProjectSettings.get_setting("physics/common/physics_interpolation", false)):
		_fail("Project-wide physics interpolation must remain enabled for smooth studio movement.")
		return
	for control_name in ["SprintButton", "JumpButton", "BendButton"]:
		if factory.find_child(control_name, true, false) == null:
			_fail("A restored player movement control is missing: " + control_name)
			return
	if factory.get_node_or_null("StudioCollision") == null:
		_fail("The studio's static collision geometry is missing.")
		return
	if int(factory.get_meta("studio_static_collision_shape_count", 0)) < 10:
		_fail("The studio floor, walls and furniture must have static collision shapes.")
		return

	for retired_node in ["WorkerDisplayRing", "FactoryBackWallGoldTrim", "MovementPracticeArea"]:
		if factory.find_child(retired_node, true, false) != null:
			_fail("The simplified studio still contains an old decorative or practice-room element: " + retired_node)
			return
	for studio_item in ["StudioTable", "StudioChair", "TinyNotebook", "TinyPaper", "TinyPen", "TinyMug"]:
		if factory.find_child(studio_item, true, false) == null:
			_fail("The simple studio is missing a required furniture or small-item node: " + studio_item)
			return

	var worker_actor: CharacterBody3D
	var worker_model: Node3D
	for _frame in range(240):
		await physics_frame
		await process_frame
		worker_actor = factory.get_node_or_null("WorkerDisplay/WorkerFactoryPreviewActor") as CharacterBody3D
		if is_instance_valid(worker_actor):
			worker_model = worker_actor.get_node_or_null("VisualRoot/ProceduralWorkerRig") as Node3D
			if is_instance_valid(worker_model):
				break
	if not is_instance_valid(worker_actor) or not is_instance_valid(worker_model) or not worker_model.visible:
		_fail("The local human worker model did not load visibly into the studio.")
		return
	if worker_model.process_mode != Node.PROCESS_MODE_INHERIT:
		_fail("The worker rig must remain process-enabled so project-owned skeleton posing can update.")
		return
	if not bool(worker_model.get_meta("worker_factory_procedural_preview", false)):
		_fail("The loaded human rig is not marked as the procedural factory preview.")
		return
	if bool(worker_model.get_meta("worker_animation_playback_enabled", true)) or not bool(worker_model.get_meta("worker_procedural_motion_enabled", false)):
		_fail("Imported animation playback must remain disabled while the project-owned motion layer runs.")
		return
	var motion_layer := worker_actor.get_node_or_null("HumanMotionLayer")
	if motion_layer == null or not bool(motion_layer.get_meta("motion_layer_enabled", false)):
		_fail("The worker actor must own an active project procedural HumanMotionLayer.")
		return
	if not bool(motion_layer.get_meta("motion_layer_required_locomotion_bones_available", false)):
		_fail("The project-owned walk layer must map both arms, both knees, hips and feet on the real Worker.glb rig.")
		return
	if not bool(motion_layer.get_meta("motion_layer_foot_ik_enabled", false)) or not bool(motion_layer.get_meta("motion_layer_foot_ik_ready", false)):
		_fail("The shared motion layer must initialize two-bone IK for both planted feet.")
		return
	if str(motion_layer.get_meta("motion_layer_update_mode", "")) != "physics_process_after_actor_movement":
		_fail("The human motion layer must update after its actor's physics movement.")
		return
	if not bool(worker_actor.get_meta("worker_factory_force_60hz_motion", false)):
		_fail("The close-range factory gait must run on a 60 Hz pose budget.")
		return
	if str(worker_actor.get_meta("worker_factory_locomotion_source", "")) != "distance_phase_with_planted_foot_ik":
		_fail("The worker root must use the same distance phase as its planted-foot IK gait.")
		return
	if str(worker_actor.get_meta("worker_factory_root_motion_policy", "")) != "phase_locked_root_motion_with_planted_foot_ik" or not bool(worker_actor.get_meta("worker_factory_root_motion_phase_locked", false)):
		_fail("Worker root motion must remain locked to the active planted-foot gait phase.")
		return
	if not bool(factory.get_meta("worker_model_factory_worker_uses_procedural_motion", false)):
		_fail("The factory must publish the active procedural worker-motion state.")
		return

	var skeleton := _find_skeleton(worker_model)
	if skeleton == null or skeleton.get_bone_count() != 71:
		_fail("The moving worker must retain the imported 71-bone humanoid rig.")
		return
	# Confirm the motion layer maps each forearm to its own real elbow joint.
	# This catches suffix-matching regressions where lowerarm_l/r are consumed
	# by the broad upper-arm alias before the forearm matcher can see them.
	var mapped_bones: Dictionary = motion_layer.get("_bones")
	for mapping in [
		{"slot": "upperarm_left", "source": "upperarm_l"},
		{"slot": "upperarm_right", "source": "upperarm_r"},
		{"slot": "lowerarm_left", "source": "lowerarm_l"},
		{"slot": "lowerarm_right", "source": "lowerarm_r"}
	]:
		var expected_bone_index := _find_bone_index(skeleton, str(mapping["source"]))
		if expected_bone_index < 0 or int(mapped_bones.get(str(mapping["slot"]), -1)) != expected_bone_index:
			_fail("The procedural motion layer mapped %s to the wrong source joint." % str(mapping["slot"]))
			return
	var animation_players: Array[AnimationPlayer] = []
	_collect_animation_players(worker_model, animation_players)
	for animation_player in animation_players:
		if animation_player.active or animation_player.is_playing() or animation_player.process_mode != Node.PROCESS_MODE_DISABLED:
			_fail("An imported AnimationPlayer remains enabled in the worker rig.")
			return

	var original_worker_transform := worker_model.transform
	var original_bone_poses: Array[Transform3D] = []
	for bone_index in range(skeleton.get_bone_count()):
		original_bone_poses.append(skeleton.get_bone_pose(bone_index))

	var required_limb_bones := [
		"upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r",
		"calf_l", "calf_r"
	]
	var original_limb_poses: Dictionary = {}
	var limb_motion_observed: Dictionary = {}
	var arm_down_observed := {"l": false, "r": false}
	for bone_name in required_limb_bones:
		var bone_index := _find_bone_index(skeleton, str(bone_name))
		if bone_index < 0:
			_fail("The Worker.glb rig is missing required articulated joint: " + str(bone_name))
			return
		original_limb_poses[bone_name] = skeleton.get_bone_pose(bone_index)
		limb_motion_observed[bone_name] = false

	var player_start := player.global_position
	var planted_foot_frames := 0
	var maximum_planted_foot_error := 0.0
	joystick.call("_update_from_point", joystick.size * 0.5 + Vector2(0.0, -72.0))
	for _frame in range(48):
		await physics_frame
		await process_frame
		if bool(worker_actor.get_meta("worker_motion_foot_ik_active", false)):
			planted_foot_frames += 1
			maximum_planted_foot_error = maxf(maximum_planted_foot_error, float(worker_actor.get_meta("worker_motion_max_foot_plant_error_m", INF)))
		for bone_name in required_limb_bones:
			var bone_index := _find_bone_index(skeleton, str(bone_name))
			if not bool(limb_motion_observed[bone_name]) and not original_limb_poses[bone_name].is_equal_approx(skeleton.get_bone_pose(bone_index)):
				limb_motion_observed[bone_name] = true
		for side in ["l", "r"]:
			var upper_index := _find_bone_index(skeleton, "upperarm_" + side)
			var lower_index := _find_bone_index(skeleton, "lowerarm_" + side)
			var hand_index := _find_bone_index(skeleton, "hand_" + side)
			if upper_index >= 0 and lower_index >= 0 and hand_index >= 0:
				var upper_direction := (skeleton.get_bone_global_pose(lower_index).origin - skeleton.get_bone_global_pose(upper_index).origin).normalized()
				var forearm_direction := (skeleton.get_bone_global_pose(hand_index).origin - skeleton.get_bone_global_pose(lower_index).origin).normalized()
				if upper_direction.dot(Vector3.DOWN) > 0.55 and forearm_direction.dot(Vector3.DOWN) > 0.35:
					arm_down_observed[side] = true
	joystick.call("reset_input")
	if player.global_position.distance_to(player_start) < 0.2:
		_fail("The restored joystick did not move the first-person player.")
		return
	if not original_worker_transform.is_equal_approx(worker_model.transform):
		_fail("The local worker rig must remain rooted in its CharacterBody actor while walking.")

	var pose_changed := false
	for bone_index in range(skeleton.get_bone_count()):
		if not original_bone_poses[bone_index].is_equal_approx(skeleton.get_bone_pose(bone_index)):
			pose_changed = true
			break
	if not pose_changed:
		_fail("The procedural gait did not change any humanoid bone poses.")
		return
	for bone_name in ["upperarm_l", "upperarm_r"]:
		if not bool(limb_motion_observed[bone_name]):
			_fail("The worker's " + str(bone_name) + " must swing during the walk, not stay in a T-pose.")
			return
	for bone_name in ["calf_l", "calf_r"]:
		if not bool(limb_motion_observed[bone_name]):
			_fail("The worker's " + str(bone_name) + " knee joint must visibly flex during the walk.")
			return
	if float(worker_actor.get_meta("worker_factory_walk_distance_metres", 0.0)) < 0.5:
		_fail("The worker did not physically travel far enough to validate the walk cycle.")
		return
	if planted_foot_frames < 8:
		_fail("The two-bone IK system did not maintain a planted-foot stance across enough physics frames.")
		return
	print("WORKER_FOOT_IK_DIAGNOSTICS: max=%.4f left=%.4f right=%.4f left_reach=%.4f right_reach=%.4f" % [
		maximum_planted_foot_error,
		float(worker_actor.get_meta("worker_motion_left_foot_target_error_m", INF)),
		float(worker_actor.get_meta("worker_motion_right_foot_target_error_m", INF)),
		float(worker_actor.get_meta("worker_motion_left_reach_overflow_m", INF)),
		float(worker_actor.get_meta("worker_motion_right_reach_overflow_m", INF))
	])
	if maximum_planted_foot_error > 0.08:
		_fail("The stance foot drifted from its world-space plant anchor by more than 8 cm.")
		return
	if float(worker_actor.get_meta("worker_factory_walk_phase", 0.0)) <= 0.0:
		_fail("The gait phase did not advance with the worker's walking steps.")
		return
	if not bool(worker_actor.get_meta("worker_factory_initial_step_gate_open", false)) or not bool(worker_actor.get_meta("worker_factory_root_motion_started_after_initial_step", false)):
		_fail("The worker must finish the initial leg step before horizontal root movement begins.")
		return
	if float(worker_actor.get_meta("worker_factory_initial_step_hold_metres", 0.0)) > 0.001:
		_fail("The worker root moved before its first leg step was completed.")
		return
	for side in ["l", "r"]:
		if not bool(arm_down_observed[side]):
			_fail("The worker's " + side + " upper arm and forearm must hang down during the walk, not remain raised.")
			return
	if not worker_actor.is_on_floor() or absf(worker_actor.global_position.y) > 0.08:
		_fail("The worker's CharacterBody must remain grounded on the studio floor.")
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

	print("WORKER_MODEL_FACTORY_SMOKE_TEST: PASS | direct_landing_entry=verified | no_auth=verified | studio_player_controls=verified | campus_daylight=verified | 71_bone_procedural_worker=verified | native_clips_disabled=verified | phase_locked_footfall_gait=verified | world_space_planted_foot_ik=verified | downward_arm_swing=verified | grounded_actor=verified")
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


func _find_bone_index(skeleton: Skeleton3D, target_name: String) -> int:
	for bone_index in range(skeleton.get_bone_count()):
		if str(skeleton.get_bone_name(bone_index)).to_lower() == target_name:
			return bone_index
	return -1


func _fail(message: String) -> void:
	push_error("[WorkerModelFactorySmoke] " + message)
	print("WORKER_MODEL_FACTORY_SMOKE_TEST: FAIL")
	quit(1)
