extends SceneTree

const PhoneWorksiteScene: PackedScene = preload("res://scenes/phone_creation_worksite.tscn")
const PhoneWorksiteFeaturePanelScene: PackedScene = preload("res://scenes/phone_worksite_feature_panel.tscn")
const PhoneWorksiteFrontCameraImportControlsScene: PackedScene = preload("res://scenes/phone_worksite_front_camera_import_controls.tscn")
const PhoneWorksiteRearCameraImportControlsScene: PackedScene = preload("res://scenes/phone_worksite_rear_camera_import_controls.tscn")
const PhoneWorksiteOptionSelectionPanelScene: PackedScene = preload("res://scenes/phone_worksite_option_selection_panel.tscn")
const PhoneWorksiteLevelSelectorScene: PackedScene = preload("res://scenes/phone_worksite_level_selector.tscn")
const PhoneWorksiteEnablementRowScene: PackedScene = preload("res://scenes/phone_worksite_enablement_row.tscn")
const PhoneWorksiteSliderRowScene: PackedScene = preload("res://scenes/phone_worksite_slider_row.tscn")
const PhoneWorksiteScreenSizeSlidersScene: PackedScene = preload("res://scenes/phone_worksite_screen_size_sliders.tscn")
const PhoneWorksiteScreenSizeControlsScene: PackedScene = preload("res://scenes/phone_worksite_screen_size_controls.tscn")
const PhoneWorksiteCenteredSliderScene: PackedScene = preload("res://scenes/phone_worksite_centered_slider.tscn")
const PhoneWorksiteBackHeaderScene: PackedScene = preload("res://scenes/phone_worksite_back_header.tscn")
const PhoneWorksiteControlPadScene: PackedScene = preload("res://scenes/phone_worksite_control_pad.tscn")
const PhoneWorksitePowerVolumeLayoutScene: PackedScene = preload("res://scenes/phone_worksite_power_volume_layout.tscn")
const PhoneWorksiteSideButtonLayoutScene: PackedScene = preload("res://scenes/phone_worksite_side_button_layout.tscn")
const PhoneWorksiteCenteredActionButtonScene: PackedScene = preload("res://scenes/phone_worksite_centered_action_button.tscn")
const PhoneWorksiteTextureToggleRowScene: PackedScene = preload("res://scenes/phone_worksite_texture_toggle_row.tscn")
const PhoneWorksiteValueSliderSectionScene: PackedScene = preload("res://scenes/phone_worksite_value_slider_section.tscn")
const PhoneWorksiteModeSwitcherRowScene: PackedScene = preload("res://scenes/phone_worksite_mode_switcher_row.tscn")
const PhoneWorksiteSensorLayoutScene: PackedScene = preload("res://scenes/phone_worksite_sensor_layout.tscn")
const PhoneWorksiteColorPickerPanelScene: PackedScene = preload("res://scenes/phone_worksite_color_picker_panel.tscn")
const PhoneWorksiteSoftwareSummaryContentScene: PackedScene = preload("res://scenes/phone_worksite_software_summary_content.tscn")
const PhoneWorksiteSoftwareSpecificationEntryScene: PackedScene = preload("res://scenes/phone_worksite_software_specification_entry.tscn")
const PhoneWorksiteSideButtonConfigurationScene: PackedScene = preload("res://scenes/phone_worksite_side_button_configuration.tscn")
const PhoneWorksiteCameraMPSliderCardScene: PackedScene = preload("res://scenes/phone_worksite_camera_mp_slider_card.tscn")
const PhoneWorksiteBackDesignControlsScene: PackedScene = preload("res://scenes/phone_worksite_back_design_controls.tscn")
const PhoneWorksiteChargerPageHeaderScene: PackedScene = preload("res://scenes/phone_worksite_charger_page_header.tscn")
const PhoneWorksiteChargerPowerSliderRowScene: PackedScene = preload("res://scenes/phone_worksite_charger_power_slider_row.tscn")
const PhoneWorksiteChargerOptionButtonScene: PackedScene = preload("res://scenes/phone_worksite_charger_option_button.tscn")
const PhoneWorksitePowerBankControlsScene: PackedScene = preload("res://scenes/phone_worksite_power_bank_controls.tscn")
const PhoneWorksiteAccessoryControlsScene: PackedScene = preload("res://scenes/phone_worksite_accessory_controls.tscn")
const PhoneWorksiteSpeakerControlsScene: PackedScene = preload("res://scenes/phone_worksite_speaker_controls.tscn")
const PhoneWorksiteWirelessChargeControlsScene: PackedScene = preload("res://scenes/phone_worksite_wireless_charge_controls.tscn")
const PhoneWorksiteProtectionGlassControlsScene: PackedScene = preload("res://scenes/phone_worksite_protection_glass_controls.tscn")
const PhoneWorksitePhoneCaseControlsScene: PackedScene = preload("res://scenes/phone_worksite_phone_case_controls.tscn")
const PhoneWorksiteBoxPackageControlsScene: PackedScene = preload("res://scenes/phone_worksite_box_package_controls.tscn")
const PhoneWorksiteRearHardwareControlsScene: PackedScene = preload("res://scenes/phone_worksite_rear_hardware_controls.tscn")
const PhoneWorksiteGradientOptionsScene: PackedScene = preload("res://scenes/phone_worksite_gradient_options.tscn")
const PhoneWorksiteColorPickerColumnsScene: PackedScene = preload("res://scenes/phone_worksite_color_picker_columns.tscn")
const PhoneWorksiteBuildShimmerScene: PackedScene = preload("res://scenes/phone_worksite_build_shimmer.tscn")
const PhoneWorksiteRuntimeButtonScene: PackedScene = preload("res://scenes/phone_worksite_runtime_button.tscn")
const PhoneWorksiteRuntimeHBoxScene: PackedScene = preload("res://scenes/phone_worksite_runtime_hbox.tscn")
const PhoneWorksiteRuntimeVBoxScene: PackedScene = preload("res://scenes/phone_worksite_runtime_vbox.tscn")
const PhoneWorksiteRuntimeControlScene: PackedScene = preload("res://scenes/phone_worksite_runtime_control.tscn")
const PhoneWorksiteRuntimeColorRectScene: PackedScene = preload("res://scenes/phone_worksite_runtime_color_rect.tscn")
const PhoneWorksiteRuntimePanelScene: PackedScene = preload("res://scenes/phone_worksite_runtime_panel.tscn")
const PhoneWorksiteRuntimeLabelScene: PackedScene = preload("res://scenes/phone_worksite_runtime_label.tscn")
const PhoneWorksiteRuntimeTextureRectScene: PackedScene = preload("res://scenes/phone_worksite_runtime_texture_rect.tscn")
const PhoneWorksiteRuntimeGridScene: PackedScene = preload("res://scenes/phone_worksite_runtime_grid.tscn")
const PhoneWorksiteRuntimeTextureButtonScene: PackedScene = preload("res://scenes/phone_worksite_runtime_texture_button.tscn")
const PhoneWorksiteRuntimeCenterScene: PackedScene = preload("res://scenes/phone_worksite_runtime_center.tscn")
const PhoneWorksiteRuntimeScrollScene: PackedScene = preload("res://scenes/phone_worksite_runtime_scroll.tscn")
const PhoneWorksiteGlassButtonReflectionScene: PackedScene = preload("res://scenes/phone_worksite_glass_button_reflection.tscn")
const PhoneWorksiteScreenTechGlassReflectionScene: PackedScene = preload("res://scenes/phone_worksite_screen_tech_glass_reflection.tscn")
const PhoneWorksiteDeviceColorSpectrumScene: PackedScene = preload("res://scenes/phone_worksite_device_color_spectrum.tscn")
const PhoneWorksiteDeviceHueBarScene: PackedScene = preload("res://scenes/phone_worksite_device_hue_bar.tscn")
const PhoneWorksitePreviewWorldScene: PackedScene = preload("res://scenes/phone_worksite_preview_world.tscn")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	# The Worksite's reusable visual components and fixed 3D preview hierarchy
	# must be authored scenes. Runtime data may populate them, but must not
	# rebuild their static Control/preview-rig node structures in GDScript.
	var worksite_source := FileAccess.get_file_as_string("res://scripts/phone_creation_worksite.gd")
	if worksite_source.contains("step_panels") or worksite_source.contains("navigation_panel_cache"):
		_fail("Phone Worksite still retains a runtime cache of authored navigation panels.")
		return
	if worksite_source.contains("PackedScene.new(") or worksite_source.contains("ResourceSaver.save(") or worksite_source.contains("save_generated_scene_snapshot"):
		_fail("Phone Worksite must not pack or save runtime nodes as generated TSCN snapshots.")
		return

	var game_source := FileAccess.get_file_as_string("res://scripts/digitalworld_game.gd")
	if game_source.contains("HUMAN_FACTORY_SCENE_PATH") or game_source.contains("_open_human_factory") or game_source.contains("LandingHumanFactoryButton"):
		_fail("The removed Human Factory must not remain in landing-screen navigation.")
		return
	var feature_loader_start := game_source.find("func _load_feature_scene(")
	var feature_loader_end := game_source.find("\nfunc _generated_scene_cache_key", feature_loader_start)
	if feature_loader_start < 0 or feature_loader_end <= feature_loader_start:
		_fail("The authored feature-scene loader could not be located.")
		return
	var feature_loader_source := game_source.substr(feature_loader_start, feature_loader_end - feature_loader_start)
	if not feature_loader_source.contains("ResourceLoader.load(scene_path") or feature_loader_source.contains("load_packed_scene"):
		_fail("Authored TSCN files must load directly instead of passing through the generated-scene cache.")
		return
	if not feature_loader_source.contains("ResourceLoader.CACHE_MODE_IGNORE") or feature_loader_source.contains("CACHE_MODE_REUSE"):
		_fail("Authored TSCN resources must bypass the ResourceLoader reuse cache.")
		return
	var research_landing_source := FileAccess.get_file_as_string("res://scripts/research_landing_screen.gd")
	var research_dashboard_source := FileAccess.get_file_as_string("res://scripts/research_allocation_dashboard.gd")
	var research_landing_scene_source := FileAccess.get_file_as_string("res://scenes/phone_research.tscn")
	var research_dashboard_scene_source := FileAccess.get_file_as_string("res://scenes/phone_research_dashboard.tscn")
	if not game_source.contains("PHONE_RESEARCH_LANDING_SCENE_PATH") or game_source.contains("PhoneResearchLandingScene: PackedScene"):
		_fail("Phone Research must use the shared direct authored-scene loader, not a retained PackedScene cache reference.")
		return
	for research_source in [research_landing_source, research_dashboard_source]:
		if research_source.contains("PackedScene.new(") or research_source.contains("ResourceSaver.save(") or research_source.contains("save_generated_scene_snapshot"):
			_fail("Phone Research scripts must not generate or serialize TSCN/PackedScene resources at runtime.")
			return
	if not research_landing_scene_source.contains('[node name="ResearchCategoryGrid"') or not research_dashboard_scene_source.contains('[node name="ResearchManagementBody"'):
		_fail("Phone Research authored scenes must own their fixed interface hierarchy.")
		return
	var cache_source := FileAccess.get_file_as_string("res://scripts/core/digital_world_cache.gd")
	if cache_source.contains("func load_packed_scene("):
		_fail("The custom PackedScene resource cache must not be retained for authored TSCN files.")
		return

	var phone_prepare_start := game_source.find("func _prepare_phone_creation_worksite()")
	var phone_prepare_end := game_source.find("\nfunc _show_phone_creation_worksite()", phone_prepare_start)
	if phone_prepare_start < 0 or phone_prepare_end <= phone_prepare_start:
		_fail("The Phone Worksite preparation path could not be located.")
		return
	var phone_prepare_source := game_source.substr(phone_prepare_start, phone_prepare_end - phone_prepare_start)
	if not phone_prepare_source.contains("_load_feature_scene(PHONE_CREATION_WORKSITE_SCENE_PATH") or phone_prepare_source.contains("_load_generated_scene_snapshot") or phone_prepare_source.contains("_save_generated_scene_snapshot"):
		_fail("Phone Creation must load its authored TSCN and must not restore or save a generated-scene snapshot.")
		return

	var continue_start := game_source.find("func _show_city()")
	var continue_end := game_source.find("\nfunc _load_game_pressed()", continue_start)
	if continue_start < 0 or continue_end <= continue_start:
		_fail("The Continue-to-loading-screen flow could not be located.")
		return
	var continue_source := game_source.substr(continue_start, continue_end - continue_start)
	if not continue_source.contains("_show_campus_loading_screen()") or not continue_source.contains("await _show_home_scene()"):
		_fail("Continue must keep the loading screen active while career startup preparation is awaited.")
		return
	if game_source.contains("\n\t_show_city()"):
		_fail("New Game and Continue must await the initial career loading sequence.")
		return

	var startup_start := game_source.find("func _show_home_scene()")
	var startup_end := game_source.find("\nfunc ", startup_start + 1)
	if startup_start < 0 or startup_end <= startup_start:
		_fail("The career startup preparation flow could not be located.")
		return
	var startup_source := game_source.substr(startup_start, startup_end - startup_start)
	if not startup_source.contains("_prepare_phone_creation_worksite()") or not startup_source.contains("prepare_for_initial_load"):
		_fail("Career startup must instantiate the authored Phone Worksite scene and prepare only its live preview/runtime data.")
		return
	var runtime_node_constructor := RegEx.new()
	if runtime_node_constructor.compile("\\b(?:Control|Button|Label|HBoxContainer|VBoxContainer|GridContainer|PanelContainer|ColorRect|TextureRect|TextureButton|CenterContainer|ScrollContainer|SubViewport|WorldEnvironment|Camera3D|DirectionalLight3D|OmniLight3D)\\.new\\(") != OK:
		_fail("Phone Worksite scene-architecture guard could not compile.")
		return
	if runtime_node_constructor.search(worksite_source) != null:
		_fail("Phone Worksite still constructs fixed UI or preview-rig nodes directly in GDScript.")
		return

	var reusable_component_scenes: Array[PackedScene] = [
		PhoneWorksiteRuntimeButtonScene,
		PhoneWorksiteRuntimeHBoxScene,
		PhoneWorksiteRuntimeVBoxScene,
		PhoneWorksiteRuntimeControlScene,
		PhoneWorksiteRuntimeColorRectScene,
		PhoneWorksiteRuntimePanelScene,
		PhoneWorksiteRuntimeLabelScene,
		PhoneWorksiteRuntimeTextureRectScene,
		PhoneWorksiteRuntimeGridScene,
		PhoneWorksiteRuntimeTextureButtonScene,
		PhoneWorksiteRuntimeCenterScene,
		PhoneWorksiteRuntimeScrollScene,
		PhoneWorksiteGlassButtonReflectionScene,
		PhoneWorksiteScreenTechGlassReflectionScene,
		PhoneWorksiteDeviceColorSpectrumScene,
		PhoneWorksiteDeviceHueBarScene,
	]
	for component_scene in reusable_component_scenes:
		var component_instance := component_scene.instantiate()
		if component_instance == null:
			_fail("A reusable Phone Worksite component scene failed to instantiate.")
			return
		component_instance.free()

	var preview_rig := PhoneWorksitePreviewWorldScene.instantiate() as SubViewport
	if preview_rig == null:
		_fail("Phone Worksite authored preview-rig scene did not instantiate as a SubViewport.")
		return
	for preview_path in [
		"PhonePreviewWorld/WorldEnvironment",
		"PhonePreviewWorld/Plain_Phone_Body",
		"PhonePreviewWorld/ChargerAccessoryPreview",
		"PhonePreviewWorld/SmartwatchAccessoryPreview",
		"PhonePreviewWorld/PowerBankAccessoryPreview",
		"PhonePreviewWorld/WirelessEarbudsAccessoryPreview",
		"PhonePreviewWorld/KeyLight",
		"PhonePreviewWorld/RimLight",
		"PhonePreviewWorld/FillLight",
		"PhonePreviewWorld/PreviewCamera",
	]:
		if preview_rig.get_node_or_null(preview_path) == null:
			_fail("Phone Worksite preview-rig scene is missing: " + preview_path)
			preview_rig.free()
			return
	preview_rig.free()

	var worksite := PhoneWorksiteScene.instantiate() as Node3D
	if worksite == null:
		_fail("Phone Creation Worksite could not be instantiated.")
		return

	var authored_preview := worksite.get_node_or_null("PhoneCreationWorksiteInterface/WorksiteRoot/WorksiteMainContent/PhonePreviewRegion/RotatablePhonePreview") as SubViewportContainer
	if authored_preview == null:
		_fail("Phone Creation Worksite is missing its scene-authored preview container.")
		worksite.free()
		return
	var authored_preview_viewport := authored_preview.get_node_or_null("PhonePreviewViewport") as SubViewport
	if authored_preview_viewport == null:
		_fail("Phone Creation Worksite main TSCN must own the PhonePreviewViewport child.")
		worksite.free()
		return

	# Match production: defer the initial build while the campus loading
	# overlay is displayed, with the 3D root hidden and processing disabled.
	worksite.call("set_defer_initial_setup", true)
	worksite.process_mode = Node.PROCESS_MODE_DISABLED
	worksite.hide()
	root.add_child(worksite)

	var setup_succeeded: bool = await worksite.call("prepare_for_initial_load")
	if not setup_succeeded or not bool(worksite.get("startup_setup_complete")):
		_fail("Phone Creation Worksite did not finish its deferred startup preparation.")
		worksite.free()
		return

	if worksite.get("preview_container") != authored_preview:
		_fail("Phone Creation Worksite did not reuse its scene-authored preview container.")
		worksite.free()
		return
	var live_preview_viewport := authored_preview.get_node_or_null("PhonePreviewViewport") as SubViewport
	if live_preview_viewport == null or live_preview_viewport != authored_preview_viewport:
		_fail("Phone Creation Worksite replaced or lost its scene-authored preview viewport.")
		worksite.free()
		return

	var interface_layer := worksite.get_node_or_null("PhoneCreationWorksiteInterface") as CanvasLayer
	if interface_layer == null or interface_layer.visible:
		_fail("Phone Creation Worksite CanvasLayer leaked through the hidden startup scene.")
		worksite.free()
		return
	var back_arrow := interface_layer.get_node("WorksiteRoot/WizardBackIconButton") as Button
	var next_arrow := interface_layer.get_node("WorksiteRoot/NextStepIconButton") as Button
	if back_arrow == null or next_arrow == null:
		_fail("Phone Creation Worksite wizard navigation arrows are not valid Button nodes.")
		worksite.free()
		return
	if back_arrow.get_script() == null or next_arrow.get_script() == null:
		_fail("Phone Creation Worksite wizard arrows are missing their reusable draw script.")
		worksite.free()
		return
	if bool(back_arrow.get("points_right")) or not bool(next_arrow.get("points_right")):
		_fail("Phone Creation Worksite wizard arrow directions are incorrect.")
		worksite.free()
		return

	var feature_panel := PhoneWorksiteFeaturePanelScene.instantiate() as VBoxContainer
	if feature_panel == null:
		_fail("Reusable Phone Worksite feature panel scene did not instantiate as a VBoxContainer.")
		worksite.free()
		return
	feature_panel.free()

	var camera_import_scene_cases := [
		{"scene": PhoneWorksiteFrontCameraImportControlsScene, "heading": "FRONT CAMERA"},
		{"scene": PhoneWorksiteRearCameraImportControlsScene, "heading": "REAR CAMERA"},
	]
	for camera_case in camera_import_scene_cases:
		var camera_panel := (camera_case["scene"] as PackedScene).instantiate() as VBoxContainer
		if camera_panel == null:
			_fail("Phone Worksite camera import panel did not instantiate as a VBoxContainer.")
			worksite.free()
			return
		var camera_heading := camera_panel.get_node_or_null("Heading") as Label
		var import_button := camera_panel.get_node_or_null("ImportButtonCenter/ImportButton") as Button
		if camera_heading == null or camera_heading.text != camera_case["heading"]:
			_fail("Phone Worksite camera import scene has a missing or incorrect authored heading.")
			camera_panel.free()
			worksite.free()
			return
		if import_button == null or import_button.text != "IMPORT" or import_button.custom_minimum_size != Vector2(176, 52):
			_fail("Phone Worksite camera import scene has an incomplete authored import button.")
			camera_panel.free()
			worksite.free()
			return
		camera_panel.free()

	var option_selection_panel := PhoneWorksiteOptionSelectionPanelScene.instantiate() as VBoxContainer
	if option_selection_panel == null:
		_fail("Reusable Phone Worksite option-selection scene did not instantiate as a VBoxContainer.")
		worksite.free()
		return
	for template_path in ["Header", "Header/BackButton", "Header/Title", "Options"]:
		if option_selection_panel.get_node_or_null(template_path) == null:
			_fail("Reusable Phone Worksite option-selection scene is missing: " + template_path)
			option_selection_panel.free()
			worksite.free()
			return
	option_selection_panel.free()

	var level_selector := PhoneWorksiteLevelSelectorScene.instantiate() as CenterContainer
	if level_selector == null or level_selector.get_node_or_null("Controls/DecreaseButton") == null or level_selector.get_node_or_null("Controls/ValueLabel") == null or level_selector.get_node_or_null("Controls/IncreaseButton") == null:
		_fail("Phone Worksite level-selector template is incomplete.")
		worksite.free()
		return
	level_selector.free()

	var enablement_row := PhoneWorksiteEnablementRowScene.instantiate() as CenterContainer
	if enablement_row == null or enablement_row.get_node_or_null("Row/Caption") == null or enablement_row.get_node_or_null("Row/Toggle") == null:
		_fail("Phone Worksite enablement-row template is incomplete.")
		worksite.free()
		return
	enablement_row.free()

	var slider_row := PhoneWorksiteSliderRowScene.instantiate() as HBoxContainer
	if slider_row == null or slider_row.get_node_or_null("MinimumLabel") == null or slider_row.get_node_or_null("Slider") == null or slider_row.get_node_or_null("MaximumLabel") == null:
		_fail("Phone Worksite slider-row template is incomplete.")
		worksite.free()
		return
	slider_row.free()

	var screen_size_layout := PhoneWorksiteScreenSizeSlidersScene.instantiate() as HBoxContainer
	if screen_size_layout == null or screen_size_layout.get_node_or_null("WidthColumn/Slider") == null or screen_size_layout.get_node_or_null("HeightColumn/Slider") == null:
		_fail("Phone Worksite screen-size template is incomplete.")
		worksite.free()
		return
	screen_size_layout.free()
	var screen_size_panel := PhoneWorksiteScreenSizeControlsScene.instantiate() as VBoxContainer
	if screen_size_panel == null or screen_size_panel.get_node_or_null("Title") == null or screen_size_panel.get_node_or_null("Explanation") == null or screen_size_panel.get_node_or_null("ScreenSizeSliders/WidthColumn/Slider") == null or screen_size_panel.get_node_or_null("ScreenSizeSliders/HeightColumn/Slider") == null:
		_fail("Phone Worksite complete screen-size panel scene is incomplete.")
		worksite.free()
		return
	screen_size_panel.free()

	var centered_slider := PhoneWorksiteCenteredSliderScene.instantiate() as CenterContainer
	if centered_slider == null or centered_slider.get_node_or_null("Slider") == null:
		_fail("Phone Worksite centered-slider template is incomplete.")
		worksite.free()
		return
	centered_slider.free()

	var back_header := PhoneWorksiteBackHeaderScene.instantiate() as HBoxContainer
	if back_header == null or back_header.get_node_or_null("BackButton") == null or back_header.get_node_or_null("Title") == null:
		_fail("Phone Worksite back-header template is incomplete.")
		worksite.free()
		return
	back_header.free()

	var direction_pad := PhoneWorksiteControlPadScene.instantiate() as HBoxContainer
	if direction_pad == null or direction_pad.get_node_or_null("PadCenter/PadShell/PadGrid") == null:
		_fail("Phone Worksite direction-pad template is incomplete.")
		worksite.free()
		return
	direction_pad.free()

	var power_layout := PhoneWorksitePowerVolumeLayoutScene.instantiate() as VBoxContainer
	if power_layout == null or power_layout.get_node_or_null("ModeSwitchers/PowerButton") == null or power_layout.get_node_or_null("EnableRow/EnableToggle") == null or power_layout.get_node_or_null("PositionRow/PreviousButton") == null or power_layout.get_node_or_null("FinePositionRow/IncreasePositionButton") == null or power_layout.get_node_or_null("LengthSlider") == null:
		_fail("Phone Worksite power/volume template is incomplete.")
		worksite.free()
		return
	power_layout.free()
	if worksite_source.contains("active_feature_panel = PhoneWorksiteFeaturePanelScene.instantiate() as VBoxContainer\n\tactive_feature_panel.name = \"PowerVolumeControls\""):
		_fail("Power/Volume panel still wraps its authored layout in a generic runtime feature-panel scene.")
		worksite.free()
		return

	var side_layout := PhoneWorksiteSideButtonLayoutScene.instantiate() as VBoxContainer
	if side_layout == null or side_layout.get_node_or_null("EnableRow/EnableToggle") == null or side_layout.get_node_or_null("NavigationCenter/Navigation/SelectedFeature") == null or side_layout.get_node_or_null("PositionControls/PositionRow/IncreasePositionButton") == null:
		_fail("Phone Worksite side-button template is incomplete.")
		worksite.free()
		return
	side_layout.free()

	var action_button_layout := PhoneWorksiteCenteredActionButtonScene.instantiate() as CenterContainer
	if action_button_layout == null or action_button_layout.get_node_or_null("ActionButton") == null:
		_fail("Phone Worksite centered action-button template is incomplete.")
		worksite.free()
		return
	action_button_layout.free()

	var texture_toggle_layout := PhoneWorksiteTextureToggleRowScene.instantiate() as HBoxContainer
	if texture_toggle_layout == null or texture_toggle_layout.get_node_or_null("Caption") == null or texture_toggle_layout.get_node_or_null("Toggle") == null:
		_fail("Phone Worksite texture-toggle row template is incomplete.")
		worksite.free()
		return
	texture_toggle_layout.free()

	var value_slider_layout := PhoneWorksiteValueSliderSectionScene.instantiate() as VBoxContainer
	if value_slider_layout == null or value_slider_layout.get_node_or_null("Header/Heading") == null or value_slider_layout.get_node_or_null("Header/ValueLabel") == null or value_slider_layout.get_node_or_null("Slider") == null:
		_fail("Phone Worksite value-slider section template is incomplete.")
		worksite.free()
		return
	value_slider_layout.free()

	var mode_switcher_layout := PhoneWorksiteModeSwitcherRowScene.instantiate() as HBoxContainer
	if mode_switcher_layout == null or mode_switcher_layout.get_node_or_null("CameraButton") == null or mode_switcher_layout.get_node_or_null("FlashButton") == null:
		_fail("Phone Worksite mode-switcher row template is incomplete.")
		worksite.free()
		return
	mode_switcher_layout.free()

	var sensor_layout := PhoneWorksiteSensorLayoutScene.instantiate() as VBoxContainer
	if sensor_layout == null or sensor_layout.get_node_or_null("Heading") == null or sensor_layout.get_node_or_null("EnableRow/EnableToggle") == null or sensor_layout.get_node_or_null("NavigationCenter/Navigation/SelectedSensor") == null:
		_fail("Phone Worksite sensor layout template is incomplete.")
		worksite.free()
		return

	var color_picker_layout := PhoneWorksiteColorPickerPanelScene.instantiate() as VBoxContainer
	if color_picker_layout == null or color_picker_layout.get_node_or_null("SpectrumHost") == null or color_picker_layout.get_node_or_null("HueHost") == null or color_picker_layout.get_node_or_null("HexEntry/DeviceColorHexInput") == null or color_picker_layout.get_node_or_null("HexEntry/ApplyDeviceHex") == null:
		_fail("Phone Worksite colour-picker scene is missing its fixed layout or dynamic widget hosts.")
		worksite.free()
		return
	color_picker_layout.free()

	var software_summary_layout := PhoneWorksiteSoftwareSummaryContentScene.instantiate() as ScrollContainer
	if software_summary_layout == null or software_summary_layout.get_node_or_null("Content/SpecificationEntries") == null or software_summary_layout.get_node_or_null("Content/Heading") == null:
		_fail("Phone Worksite software-summary scene is incomplete.")
		worksite.free()
		return
	software_summary_layout.free()

	var software_entry_layout := PhoneWorksiteSoftwareSpecificationEntryScene.instantiate() as HBoxContainer
	if software_entry_layout == null or software_entry_layout.get_node_or_null("Name") == null or software_entry_layout.get_node_or_null("Value") == null:
		_fail("Phone Worksite software specification-entry scene is incomplete.")
		worksite.free()
		return
	software_entry_layout.free()

	var side_button_layout := PhoneWorksiteSideButtonConfigurationScene.instantiate() as PanelContainer
	if side_button_layout == null or side_button_layout.get_node_or_null("Content/HeadingRow/Toggle") == null or side_button_layout.get_node_or_null("Content/ButtonEdgeChoices/Edge_Left") == null or side_button_layout.get_node_or_null("Content/PositionRow/PositionValue") == null:
		_fail("Phone Worksite side-button configuration scene is incomplete.")
		worksite.free()
		return
	side_button_layout.free()

	var camera_mp_layout := PhoneWorksiteCameraMPSliderCardScene.instantiate() as VBoxContainer
	if camera_mp_layout == null or camera_mp_layout.get_node_or_null("Title") == null or camera_mp_layout.get_node_or_null("Slider") == null or camera_mp_layout.get_node_or_null("Minimum") == null or camera_mp_layout.get_node_or_null("Maximum") == null:
		_fail("Phone Worksite camera megapixel slider-card scene is incomplete.")
		worksite.free()
		return
	var back_design_layout := PhoneWorksiteBackDesignControlsScene.instantiate() as VBoxContainer
	if back_design_layout == null or back_design_layout.get_node_or_null("EditorLayout/BackDesignTopControls/BackDesignModeSize") == null or back_design_layout.get_node_or_null("EditorLayout/BackDesignRoundingSection/Slider") == null or back_design_layout.get_node_or_null("EditorLayout/BackDesignPadWithManagement/PadCenter/PadShell/PadGrid") == null:
		_fail("Phone Worksite back-design scene is missing its authored editor hierarchy.")
		worksite.free()
		return
	back_design_layout.free()

	var charger_header := PhoneWorksiteChargerPageHeaderScene.instantiate() as HBoxContainer
	if charger_header == null or charger_header.get_node_or_null("BackButton") == null or charger_header.get_node_or_null("Title") == null:
		_fail("Phone Worksite charger settings header scene is incomplete.")
		worksite.free()
		return
	charger_header.free()

	var charger_power_row := PhoneWorksiteChargerPowerSliderRowScene.instantiate() as HBoxContainer
	if charger_power_row == null or charger_power_row.get_node_or_null("Minimum") == null or charger_power_row.get_node_or_null("Slider") == null or charger_power_row.get_node_or_null("Maximum") == null:
		_fail("Phone Worksite charger power-slider row scene is incomplete.")
		worksite.free()
		return
	charger_power_row.free()

	var charger_option := PhoneWorksiteChargerOptionButtonScene.instantiate() as Button
	if charger_option == null or charger_option.custom_minimum_size.y < 48.0:
		_fail("Phone Worksite charger option-button scene is incomplete.")
		worksite.free()
		return
	var power_bank_layout := PhoneWorksitePowerBankControlsScene.instantiate() as VBoxContainer
	if power_bank_layout == null or power_bank_layout.get_node_or_null("EnableRow/Toggle") == null or power_bank_layout.get_node_or_null("CapacitySection/Slider") == null or power_bank_layout.get_node_or_null("CapacitySection/Range/Maximum") == null:
		_fail("Phone Worksite power-bank controls scene is incomplete.")
		worksite.free()
		return
	power_bank_layout.free()

	var accessory_layout := PhoneWorksiteAccessoryControlsScene.instantiate() as VBoxContainer
	if accessory_layout == null or accessory_layout.get_node_or_null("EnableRow/Toggle") == null or accessory_layout.get_node_or_null("ColorButton") == null or accessory_layout.get_node_or_null("DisabledNote") == null:
		_fail("Phone Worksite accessory controls scene is incomplete.")
		worksite.free()
		return
	accessory_layout.free()

	var speaker_layout_legacy_check := PhoneWorksiteSpeakerControlsScene.instantiate() as VBoxContainer
	if speaker_layout_legacy_check == null or speaker_layout_legacy_check.get_node_or_null("ContentCenter/Content/QualitySeparator") == null or speaker_layout_legacy_check.get_node_or_null("ContentCenter/Content/SpeakerQualityValueLabel") == null:
		_fail("Phone Worksite speaker controls scene is incomplete.")
		worksite.free()
		return
	speaker_layout_legacy_check.free()

	var box_package_layout_legacy_check := PhoneWorksiteBoxPackageControlsScene.instantiate() as VBoxContainer
	if box_package_layout_legacy_check == null or box_package_layout_legacy_check.get_node_or_null("EditorLayout/TopControls/PositionTargetLogo") == null or box_package_layout_legacy_check.get_node_or_null("EditorLayout/LogoSizeSection/Slider") == null or box_package_layout_legacy_check.get_node_or_null("EditorLayout/PositionPadLayout/PadCenter/PadShell/PadGrid/ResetPositionButton") == null:
		_fail("Phone Worksite box-package controls scene is incomplete.")
		worksite.free()
		return
	box_package_layout_legacy_check.free()

	var rear_hardware_layout_legacy_check := PhoneWorksiteRearHardwareControlsScene.instantiate() as VBoxContainer
	if rear_hardware_layout_legacy_check == null or rear_hardware_layout_legacy_check.get_node_or_null("ModeSwitchers/CameraButton") == null or rear_hardware_layout_legacy_check.get_node_or_null("ManagementStrip/ItemSelector") == null or rear_hardware_layout_legacy_check.get_node_or_null("SizeSection/Slider") == null or rear_hardware_layout_legacy_check.get_node_or_null("PadControlRow/PadCenter/PadShell/PadGrid") == null:
		_fail("Phone Worksite rear-hardware controls scene is incomplete.")
		worksite.free()
		return
	rear_hardware_layout_legacy_check.free()

	var gradient_options_layout := PhoneWorksiteGradientOptionsScene.instantiate() as VBoxContainer
	if gradient_options_layout == null or gradient_options_layout.get_node_or_null("GradientDirection") == null:
		_fail("Phone Worksite gradient-options scene is incomplete.")
		worksite.free()
		return
	gradient_options_layout.free()

	var picker_columns_layout := PhoneWorksiteColorPickerColumnsScene.instantiate() as HBoxContainer
	if picker_columns_layout == null:
		_fail("Phone Worksite colour-picker column scene is incomplete.")
		worksite.free()
		return
	picker_columns_layout.free()

	var shimmer_layout := PhoneWorksiteBuildShimmerScene.instantiate() as ColorRect
	if shimmer_layout == null or shimmer_layout.custom_minimum_size.y < 12.0:
		_fail("Phone Worksite build-shimmer scene is incomplete.")
		worksite.free()
		return
	shimmer_layout.free()

	charger_option.free()

	camera_mp_layout.free()
	sensor_layout.free()

	# The summary is data-driven: fresh selections populate scene-authored
	# rows with current values instead of fixed text stored in the TSCN.
	worksite.call("_update_ram_selection_display", "LPDDR5", "16 GB", "512 GB")
	var dynamic_ram_entry: VBoxContainer = null
	var dynamic_storage_entry: VBoxContainer = null
	for column_path in [
		"WorksiteRoot/WorksiteMainContent/PhonePreviewRegion/SpecificationReadoutScroll/ProgressiveSpecificationReadout/SpecificationReadoutLeftColumn",
		"WorksiteRoot/WorksiteMainContent/PhonePreviewRegion/SpecificationReadoutScroll/ProgressiveSpecificationReadout/SpecificationReadoutRightColumn"
	]:
		var column := interface_layer.get_node(column_path) as VBoxContainer
		var ram_candidate := column.get_node_or_null("SpecificationEntry_RAM") as VBoxContainer
		var storage_candidate := column.get_node_or_null("SpecificationEntry_INTERNAL_STORAGE") as VBoxContainer
		if ram_candidate != null:
			dynamic_ram_entry = ram_candidate
		if storage_candidate != null:
			dynamic_storage_entry = storage_candidate
	if dynamic_ram_entry == null or dynamic_storage_entry == null:
		_fail("Phone Worksite did not create data-driven scene-backed specification rows.")
		worksite.free()
		return
	var dynamic_ram_caption := dynamic_ram_entry.get_node("Caption") as Label
	var dynamic_ram_value := dynamic_ram_entry.get_node("Value") as Label
	var dynamic_storage_value := dynamic_storage_entry.get_node("Value") as Label
	if dynamic_ram_caption.text != "RAM" or dynamic_ram_value.text != "16 GB" or dynamic_storage_value.text != "512 GB":
		_fail("Phone Worksite specification rows did not receive the current dynamic selection values.")
		worksite.free()
		return

	for required_path in [
		"WorksiteRoot/WorksiteBackdrop",
		"WorksiteRoot/WorksiteMainContent/PhonePreviewRegion",
		"WorksiteRoot/WorksiteMainContent/PhonePreviewRegion/RotatablePhonePreview",
		"WorksiteRoot/WorksiteBackButton",
		"WorksiteRoot/WorksiteProgress/ProgressNumber",
		"WorksiteRoot/WorksiteProgress/WizardProgressBar",
		"WorksiteRoot/WizardBackIconButton",
		"WorksiteRoot/NextStepIconButton",
		"WorksiteRoot/WorksiteMainContent/PhonePreviewRegion/SpecificationReadoutScroll/ProgressiveSpecificationReadout/SpecificationReadoutLeftColumn",
		"WorksiteRoot/WorksiteMainContent/PhonePreviewRegion/SpecificationReadoutScroll/ProgressiveSpecificationReadout/SpecificationReadoutRightColumn",
		"WorksiteRoot/WorksiteMainContent/PhoneCreationRightPanel/PhoneTypeSelectionScroll/PhoneTypeSelectionRegion/PhoneTypeSelectionStack/WorksiteFeatureBuilderHost",
		"WorksiteRoot/WorksiteMainContent/PhoneCreationRightPanel/PhoneTypeSelectionScroll/PhoneTypeSelectionRegion/PhoneTypeSelectionStack/PhoneTypeStepContent/PhoneTypeLevelControlsCenter/PhoneTypeLevelControls/DecreasePhoneTypeButton",
		"WorksiteRoot/WorksiteMainContent/PhoneCreationRightPanel/PhoneTypeSelectionScroll/PhoneTypeSelectionRegion/PhoneTypeSelectionStack/PhoneTypeStepContent/PhoneTypeLevelControlsCenter/PhoneTypeLevelControls/PhoneTypeValueLabel",
		"WorksiteRoot/WorksiteMainContent/PhoneCreationRightPanel/PhoneTypeSelectionScroll/PhoneTypeSelectionRegion/PhoneTypeSelectionStack/PhoneTypeStepContent/PhoneTypeLevelControlsCenter/PhoneTypeLevelControls/IncreasePhoneTypeButton",
		"WorksiteRoot/WorksiteMainContent/PhoneCreationRightPanel/TechnologyLevelSafeArea/TechnologyLevelPanel/TechnologyLevelRow/TechnologyLevelValue",
	]:
		if interface_layer.get_node_or_null(required_path) == null:
			_fail("Phone Creation Worksite scene shell is missing: " + required_path)
			worksite.free()
			return


	var phone_case_layout_complete := PhoneWorksitePhoneCaseControlsScene.instantiate() as VBoxContainer
	if phone_case_layout_complete == null or phone_case_layout_complete.get_node_or_null("EnableRow/Toggle") == null or phone_case_layout_complete.get_node_or_null("BuildingProgress/Shimmer") == null or phone_case_layout_complete.get_node_or_null("ReadyGroup/DesignButton") == null:
		_fail("Phone Worksite phone-case composite scene is incomplete.")
		worksite.free()
		return
	phone_case_layout_complete.free()

	var protection_glass_layout_complete := PhoneWorksiteProtectionGlassControlsScene.instantiate() as VBoxContainer
	if protection_glass_layout_complete == null or protection_glass_layout_complete.get_node_or_null("ResearchCenter/ResearchButton") == null or protection_glass_layout_complete.get_node_or_null("EnableRow/Toggle") == null or protection_glass_layout_complete.get_node_or_null("GlassTypeSection/TypeOptions/PrivacyGlassButton") == null or protection_glass_layout_complete.get_node_or_null("BuildPanel/BuildContent/Shimmer") == null:
		_fail("Phone Worksite protection-glass composite scene is incomplete.")
		worksite.free()
		return
	protection_glass_layout_complete.free()

	var wireless_charge_layout_complete := PhoneWorksiteWirelessChargeControlsScene.instantiate() as VBoxContainer
	if wireless_charge_layout_complete == null or wireless_charge_layout_complete.get_node_or_null("ResearchCenter/ResearchButton") == null or wireless_charge_layout_complete.get_node_or_null("SpeedValue") == null or wireless_charge_layout_complete.get_node_or_null("SliderRow/Slider") == null:
		_fail("Phone Worksite wireless-charging composite scene is incomplete.")
		worksite.free()
		return
	wireless_charge_layout_complete.free()

	var box_package_layout_complete := PhoneWorksiteBoxPackageControlsScene.instantiate() as VBoxContainer
	if box_package_layout_complete == null or box_package_layout_complete.get_node_or_null("EditorLayout/TopControls/PositionTargetLogo") == null or box_package_layout_complete.get_node_or_null("EditorLayout/PositionPadLayout/PadCenter/PadShell/PadGrid/MoveUpButton") == null or box_package_layout_complete.get_node_or_null("EditorLayout/PositionPadLayout/PadCenter/PadShell/PadGrid/ResetPositionButton") == null:
		_fail("Phone Worksite box-package scene is missing its authored D-pad.")
		worksite.free()
		return
	box_package_layout_complete.free()

	var rear_hardware_layout_complete := PhoneWorksiteRearHardwareControlsScene.instantiate() as VBoxContainer
	if rear_hardware_layout_complete == null or rear_hardware_layout_complete.get_node_or_null("ModeSwitchers/CameraButton") == null or rear_hardware_layout_complete.get_node_or_null("ManagementStrip/ItemSelector") == null or rear_hardware_layout_complete.get_node_or_null("PadControlRow/AddButton") == null or rear_hardware_layout_complete.get_node_or_null("PadControlRow/PadCenter/PadShell/PadGrid/MoveUpButton") == null or rear_hardware_layout_complete.get_node_or_null("PadControlRow/RemoveButton") == null:
		_fail("Phone Worksite rear-hardware scene is missing its authored D-pad and management buttons.")
		worksite.free()
		return
	rear_hardware_layout_complete.free()

	var speaker_layout_complete := PhoneWorksiteSpeakerControlsScene.instantiate() as VBoxContainer
	if speaker_layout_complete == null or speaker_layout_complete.get_node_or_null("ContentCenter/Content/SpeakerCountSelectorHost") == null or speaker_layout_complete.get_node_or_null("ContentCenter/Content/SpeakerQualitySelectorHost") == null:
		_fail("Phone Worksite speaker scene is missing selector hosts in the correct order.")
		worksite.free()
		return
	speaker_layout_complete.free()

	worksite.process_mode = Node.PROCESS_MODE_INHERIT
	worksite.show()
	interface_layer.show()
	await process_frame
	if not interface_layer.visible or not worksite.visible:
		_fail("Phone Creation Worksite interface did not reveal after startup preparation.")
		worksite.free()
		return

	# Navigation must instantiate an authored panel for the current step,
	# then release it when leaving. Returning to the same step must not reuse
	# the previous panel instance from a navigation cache.
	worksite.call("_show_thickness_step")
	var first_thickness_panel := worksite.get("active_feature_panel") as Control
	if first_thickness_panel == null:
		_fail("Phone Worksite could not instantiate its authored thickness panel.")
		worksite.free()
		return
	var first_thickness_panel_id := first_thickness_panel.get_instance_id()
	worksite.call("_show_border_radius_step")
	await process_frame
	if is_instance_valid(first_thickness_panel):
		_fail("Phone Worksite retained a previous step panel after navigation.")
		worksite.free()
		return
	worksite.call("_on_wizard_back_pressed")
	var second_thickness_panel := worksite.get("active_feature_panel") as Control
	if second_thickness_panel == null or second_thickness_panel.get_instance_id() == first_thickness_panel_id:
		_fail("Returning to a Phone Worksite step reused a cached panel instance.")
		worksite.free()
		return

	worksite.queue_free()
	await process_frame
	print("PHONE_WORKSITE_STARTUP_VISIBILITY_SMOKE_TEST: PASS")
	quit()


func _fail(message: String) -> void:
	push_error(message)
	print("PHONE_WORKSITE_STARTUP_VISIBILITY_SMOKE_TEST: FAIL: " + message)
	quit(1)
