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
	if str(studio.get_meta("multicolor_studio_view", "")) != "open_campus_plot_field":
		_fail("The Multicolor Studio must be an open campus-style field, not a room.")
		return
	if int(studio.get_meta("multicolor_studio_texture_dependency_count", -1)) != 0:
		_fail("The studio must generate textures locally without external image files.")
		return
	if int(studio.get_meta("multicolor_studio_generated_texture_count", 0)) != 4:
		_fail("The field and furniture must use four compact generated textures.")
		return
	if studio.get_meta("multicolor_studio_field_dimensions_metres", Vector2.ZERO) != Vector2(94.0, 138.0):
		_fail("The outdoor field must match the campus plot footprint.")
		return
	if int(studio.get_meta("multicolor_studio_furniture_count", 0)) != 2:
		_fail("The studio must retain only the requested table and chair.")

	var player := studio.get_node_or_null("PlayerCharacter") as CharacterBody3D
	var camera := studio.get_node_or_null("PlayerCharacter/PlayerCamera") as Camera3D
	var collision_root := studio.get_node_or_null("StudioCollision") as StaticBody3D
	if player == null or camera == null or not camera.current or collision_root == null:
		_fail("The studio is missing its campus-style player, active camera or field collision.")
		return
	if player.physics_interpolation_mode != Node.PHYSICS_INTERPOLATION_MODE_ON:
		_fail("The studio player must use physics interpolation.")
		return
	if int(studio.get_meta("studio_static_collision_shape_count", 0)) < 12:
		_fail("The open field, table and chair must have static collision shapes.")
		return

	for required_node in ["StudioTable", "StudioChair", "StudioField"]:
		if studio.find_child(required_node, true, false) == null:
			_fail("The studio is missing its field or requested furniture: " + required_node)
			return
	for retired_wall in ["StudioBackWall", "StudioFrontWall", "StudioLeftWall", "StudioRightWall"]:
		if studio.find_child(retired_wall, true, false) != null:
			_fail("The studio still contains enclosing room geometry: " + retired_wall)
			return

	if int(studio.get_meta("multicolor_studio_detail_mesh_count", 0)) != 21:
		_fail("The multicolor material upgrade must retain its 21 lightweight furniture detail meshes.")
		return
	for detail_node in [
		"TableApronFront", "TableApronBack", "TableApronLeft", "TableApronRight",
		"TableLowerStretcher", "TableFootFrontLeft", "TableFootFrontRight",
		"TableFootBackLeft", "TableFootBackRight", "ChairSeatCushion",
		"ChairBackCushionPanel", "ChairSeatFrontPiping", "ChairSeatBackPiping",
		"ChairBackStitchLeft", "ChairBackStitchRight", "ChairArmSupportFrontLeft",
		"ChairArmSupportFrontRight", "ChairArmSupportBackLeft", "ChairArmSupportBackRight",
		"ChairArmrestLeft", "ChairArmrestRight"
	]:
		if studio.find_child(detail_node, true, false) == null:
			_fail("The upgraded table or chair is missing a realism detail: " + detail_node)
			return

	var field := studio.get_node("StudioField") as MeshInstance3D
	var field_mesh := field.mesh as PlaneMesh
	var field_material := field.material_override as StandardMaterial3D
	if field_mesh == null or field_mesh.size != Vector2(94.0, 138.0):
		_fail("The field mesh must match the campus plot footprint.")
		return
	if field_material == null or field_material.albedo_texture == null:
		_fail("The open field must use the campus-style natural grass texture.")
		return
	if field_material.albedo_texture.get_image().get_size() != Vector2i(128, 128):
		_fail("The grass texture must stay at a lightweight 128 by 128 resolution.")
		return
	if not str(field.get_meta("multicolor_surface", "")).contains("multicolor"):
		_fail("The field must use the upgraded multicolor grass material.")
		return

	var tabletop := studio.get_node("StudioTable/TableTop") as MeshInstance3D
	var chair_seat := studio.get_node("StudioChair/ChairSeat") as MeshInstance3D
	var chair_frame := studio.get_node("StudioChair/ChairLegFrontLeft") as MeshInstance3D
	var wood_material := tabletop.material_override as StandardMaterial3D
	var upholstery_material := chair_seat.material_override as StandardMaterial3D
	var frame_material := chair_frame.material_override as StandardMaterial3D
	if wood_material == null or wood_material.albedo_texture == null:
		_fail("The table top must use the generated wood-grain texture.")
		return
	if upholstery_material == null or upholstery_material.albedo_texture == null:
		_fail("The chair must use the generated upholstery texture.")
		return
	if frame_material == null or frame_material.albedo_texture == null:
		_fail("The table and chair frames must use the generated powder-coat texture.")
		return
	if not tabletop.mesh is ArrayMesh:
		_fail("The table top must use the rounded, softened geometry rather than a sharp box.")
		return
	if not chair_seat.mesh is ArrayMesh:
		_fail("The chair seat must use rounded cushion geometry rather than a sharp box.")
		return
	if wood_material.roughness < 0.78 or frame_material.roughness < 0.85 or frame_material.metallic > 0.08:
		_fail("Furniture materials must remain matte with restrained reflections.")
		return
	var world := studio.get_node("StudioWorldEnvironment") as WorldEnvironment
	var key_light := studio.get_node("StudioKeyLight") as DirectionalLight3D
	if world == null or world.environment == null or key_light == null:
		_fail("The studio is missing its controlled soft-lighting setup.")
		return
	if world.environment.ambient_light_energy > 0.55 or key_light.light_energy > 0.65:
		_fail("The studio lighting is still too intense.")
		return
	if world.environment.ssr_enabled or world.environment.glow_enabled or world.environment.volumetric_fog_enabled:
		_fail("Strong reflections, glow or volumetric light rays must remain disabled.")
		return
	if wood_material.albedo_texture.get_image().get_size() != Vector2i(64, 64):
		_fail("The table wood texture must be 64 by 64 pixels.")
		return
	if upholstery_material.albedo_texture.get_image().get_size() != Vector2i(32, 32):
		_fail("The chair upholstery texture must be 32 by 32 pixels.")
		return
	if frame_material.albedo_texture.get_image().get_size() != Vector2i(32, 32):
		_fail("The furniture frame texture must be 32 by 32 pixels.")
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

	print("MULTICOLOR_STUDIO_SMOKE_TEST: PASS | open_campus_field=verified | multicolor_grass=verified | upgraded_wood_fabric_and_powder_coat=verified | table_and_chair_details=verified | lightweight_texture_sizes=verified | campus_player_controls=verified | furniture_collision=verified | no_auth_landing_entry=verified")
	quit(0)


func _fail(message: String) -> void:
	push_error("[MulticolorStudioSmoke] " + message)
	print("MULTICOLOR_STUDIO_SMOKE_TEST: FAIL")
	quit(1)
