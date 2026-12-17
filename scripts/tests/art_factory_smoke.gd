extends SceneTree
const ArtFactoryScene: PackedScene = preload("res://scenes/art_factory.tscn")
const GAME_SCRIPT_PATH := "res://scripts/digitalworld_game.gd"
const MODEL_PATH := "res://assets/test.glb"

# Keep this smoke test coupled to the geometry-only model's single-surface paint workflow.

var back_signal_received := false

func _initialize() -> void:
	call_deferred("_run_test")

func _run_test() -> void:
	var factory := ArtFactoryScene.instantiate() as Node3D
	if not is_instance_valid(factory):
		_fail("The Art Factory scene could not be instantiated.")
		return
	root.add_child(factory)
	await process_frame
	await process_frame

	if bool(factory.get_meta("art_factory_requires_account", true)):
		_fail("The Art Factory must be accessible without authentication.")
		return
	if str(factory.get_meta("art_factory_model_resource_path", "")) != MODEL_PATH:
		_fail("The factory is not wired to assets/test.glb.")
		return
	if not bool(factory.get_meta("art_factory_geometry_only_input", false)) or not bool(factory.get_meta("art_factory_model_loaded", false)):
		_fail("The geometry-only chair did not load.")
		return
	if not bool(factory.get_meta("art_factory_painter_material_applied", false)):
		_fail("The procedural painter material was not applied.")
		return
	if int(factory.get_meta("art_factory_mesh_instance_count", 0)) != 1 or int(factory.get_meta("art_factory_surface_count", 0)) != 1:
		_fail("test.glb should load as one mesh and one paintable surface.")
		return
	if int(factory.get_meta("art_factory_ui_palette_count", 0)) != 6:
		_fail("The six paint palettes are missing.")
		return
	if not bool(factory.get_meta("art_factory_touch_orbit_enabled", false)):
		_fail("Touch-drag model orbit is not enabled.")
		return
	if bool(factory.get_meta("art_factory_building_geometry_modified", true)):
		_fail("Existing campus building geometry must remain untouched.")
		return

	var camera := factory.get_node_or_null("StudioCamera") as Camera3D
	if camera == null or not camera.current:
		_fail("The factory camera is missing or inactive.")
		return
	var chair_root := factory.get_node_or_null("ModelAnchor/ChairAsset")
	if chair_root == null:
		_fail("The imported chair is missing from the preview stand.")
		return
	var mesh_instance := _find_mesh_instance(chair_root)
	if mesh_instance == null:
		_fail("test.glb contains no MeshInstance3D.")
		return
	var material := mesh_instance.material_override as ShaderMaterial
	if material == null or material.shader == null:
		_fail("The procedural painter shader is not assigned.")
		return

	var initial_tone: Color = material.get_shader_parameter("base_tone")
	var walnut := factory.find_child("Palette_Walnut", true, false) as Button
	if walnut == null:
		_fail("The Walnut palette button is missing.")
		return
	walnut.pressed.emit()
	await process_frame
	var walnut_tone: Color = material.get_shader_parameter("base_tone")
	if walnut_tone.is_equal_approx(initial_tone):
		_fail("Palette selection did not update the material.")
		return

	var variation := factory.find_child("VariationSlider", true, false) as HSlider
	if variation == null:
		_fail("The color-variation slider is missing.")
		return
	variation.value = 0.62
	await process_frame
	if absf(float(material.get_shader_parameter("color_variation")) - 0.62) > 0.001:
		_fail("The variation slider did not reach the shader.")
		return

	var back := factory.find_child("BackButton", true, false) as Button
	if back == null:
		_fail("The Back button is missing.")
		return
	back_signal_received = false
	factory.back_requested.connect(_on_factory_back_requested)
	back.pressed.emit()
	if not back_signal_received:
		_fail("Back did not request landing-page navigation.")
		return

	var game_source := FileAccess.get_file_as_string(GAME_SCRIPT_PATH)
	if not game_source.contains('var art_factory_button := _add_action_button(menu, "ART FACTORY", false, _open_art_factory)'):
		_fail("The landing page has no direct Art Factory button.")
		return
	if not game_source.contains('art_factory_button.set_meta("requires_account", false)'):
		_fail("The landing Art Factory button must be account-free.")
		return
	if not game_source.contains("func _open_local_world_tool("):
		_fail("The local studios do not use the shared scene lifecycle.")
		return
	print("ART_FACTORY_SMOKE_TEST: PASS | geometry_only_chair=verified | direct_landing_entry=verified | no_auth=verified | six_paint_palettes=verified | procedural_multicolor_shader=verified | live_controls=verified | touch_orbit=verified")
	quit(0)

func _on_factory_back_requested() -> void:
	back_signal_received = true


func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_mesh_instance(child)
		if found != null:
			return found
	return null

func _fail(message: String) -> void:
	push_error("[ArtFactorySmoke] " + message)
	print("ART_FACTORY_SMOKE_TEST: FAIL")
	quit(1)
