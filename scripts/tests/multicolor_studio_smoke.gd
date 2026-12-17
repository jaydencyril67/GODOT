extends SceneTree

const MulticolorStudioScene: PackedScene = preload("res://scenes/multicolor_studio.tscn")
const GAME_SCRIPT_PATH := "res://scripts/digitalworld_game.gd"


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var studio := MulticolorStudioScene.instantiate() as Node3D
	if studio == null:
		_fail("The authored Multicolor Studio scene could not be instantiated.")
		return
	root.add_child(studio)
	await process_frame

	if bool(studio.get_meta("multicolor_studio_requires_account", true)):
		_fail("The Multicolor Studio must remain accessible without authentication.")
		return
	if str(studio.get_meta("multicolor_studio_view", "")) != "campus_first_person_room":
		_fail("The studio must use the campus-style first-person room view.")
		return
	if int(studio.get_meta("multicolor_studio_texture_dependency_count", -1)) != 0:
		_fail("The Multicolor Studio base room must not depend on image textures.")
		return
	if int(studio.get_meta("multicolor_studio_furniture_count", 0)) != 2:
		_fail("The studio must contain only the requested table and chair furniture.")
		return

	var player := studio.get_node_or_null("PlayerCharacter") as CharacterBody3D
	var camera := studio.get_node_or_null("PlayerCharacter/PlayerCamera") as Camera3D
	var collision_root := studio.get_node_or_null("StudioCollision") as StaticBody3D
	if player == null or camera == null or not camera.current or collision_root == null:
		_fail("The studio is missing its campus-style player, active camera or static room collision.")
		return
	if player.physics_interpolation_mode != Node.PHYSICS_INTERPOLATION_MODE_ON:
		_fail("The studio player must use physics interpolation.")
		return
	if int(studio.get_meta("studio_static_collision_shape_count", 0)) < 15:
		_fail("The room, table and chair must have static collision shapes.")

	for required_node in ["StudioTable", "StudioChair", "StudioFloor", "StudioFrontWall", "StudioBackWall"]:
		if studio.find_child(required_node, true, false) == null:
			_fail("The Multicolor Studio is missing required room furniture or geometry: " + required_node)
			return

	var hud := studio.get_node_or_null("StudioControlsLayer/MulticolorStudioHUD")
	if hud == null:
		_fail("The studio HUD is missing.")
		return
	for control_name in ["MovementJoystick", "SprintButton", "JumpButton", "BendButton", "BackButton", "StudioTitle"]:
		if hud.find_child(control_name, true, false) == null:
			_fail("A campus-style movement or navigation control is missing: " + control_name)
			return

	if not bool(ProjectSettings.get_setting("physics/common/physics_interpolation", false)):
		_fail("Project-wide physics interpolation must remain enabled.")
		return

	var player_start := player.global_position
	var joystick := hud.find_child("MovementJoystick", true, false) as Control
	joystick.call("_update_from_point", joystick.size * 0.5 + Vector2(0.0, -100.0))
	for _frame in range(42):
		await physics_frame
		await process_frame
	joystick.call("reset_input")
	if player.global_position.distance_to(player_start) < 0.2:
		_fail("The Multicolor Studio joystick does not move the campus-style player.")
		return

	var game_source := FileAccess.get_file_as_string(GAME_SCRIPT_PATH)
	if not game_source.contains('var multicolor_studio_button := _add_action_button(menu, "MULTICOLOR STUDIO"'):
		_fail("The landing page is missing the direct Multicolor Studio entry.")
		return
	if not game_source.contains('multicolor_studio_button.set_meta("requires_account", false)'):
		_fail("The Multicolor Studio landing-page entry must not require authentication.")
		return
	var opener_start := game_source.find("func _open_multicolor_studio() -> void:")
	var opener_end := game_source.find("\nfunc ", opener_start + 1)
	var opener_source := game_source.substr(opener_start, opener_end - opener_start) if opener_start >= 0 and opener_end > opener_start else ""
	if opener_source.is_empty() or opener_source.contains("is_authenticated") or opener_source.contains("_ensure_account_for_landing_action"):
		_fail("Opening the Multicolor Studio must bypass career and authentication checks.")
		return

	print("MULTICOLOR_STUDIO_SMOKE_TEST: PASS | scene=verified | campus_player_controls=verified | table_and_chair=verified | room_collision=verified | no_image_textures=verified | no_auth_landing_entry=verified")
	quit(0)


func _fail(message: String) -> void:
	push_error("[MulticolorStudioSmoke] " + message)
	print("MULTICOLOR_STUDIO_SMOKE_TEST: FAIL")
	quit(1)
