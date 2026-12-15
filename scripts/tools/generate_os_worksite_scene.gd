extends SceneTree

const SOURCE_SCENE_PATH := "res://scenes/os_creation_worksite.tscn"
const OUTPUT_SCENE_PATH := "res://scenes/os_creation_worksite.tscn"
const PHONE_MODEL_SCRIPT := preload("res://scripts/os_worksite_phone_model.gd")
const LOCK_SCREEN_SCRIPT := preload("res://scripts/lock_screen_designer.gd")
const HOME_SCREEN_SCRIPT := preload("res://scripts/home_screen_designer.gd")
const BOOT_ORDER_DRAG_SCRIPT := preload("res://scripts/os_boot_order_drag_handle.gd")
const STATUS_BAR_ASSET_LIBRARY := preload("res://scripts/status_bar_asset_library.gd")


func _initialize() -> void:
	call_deferred("_generate_scene")


func _generate_scene() -> void:
	var source_scene := ResourceLoader.load(SOURCE_SCENE_PATH, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
	if source_scene == null:
		_fail("Could not load the OS Worksite root scene.")
		return

	# Build while the root is outside the SceneTree. Its runtime _ready() setup
	# must never run during scene authoring or generate interface nodes at launch.
	var worksite := source_scene.instantiate() as Node3D
	if worksite == null:
		_fail("Could not instantiate the OS Worksite root.")
		return

	_build_authored_interface(worksite)
	_set_scene_owners(worksite, worksite)

	var packed_scene := PackedScene.new()
	var pack_error := packed_scene.pack(worksite)
	if pack_error != OK:
		_fail("PackedScene.pack failed with error %d." % pack_error)
		return

	var save_error := ResourceSaver.save(packed_scene, OUTPUT_SCENE_PATH)
	if save_error != OK:
		_fail("Could not save the authored OS Worksite TSCN. Error %d." % save_error)
		return

	print("OS_WORKSITE_TSCN_GENERATED: PASS")
	print("OS_WORKSITE_AUTHORED_NODE_COUNT: %d" % _count_nodes(worksite))
	print("OS_WORKSITE_AUTHORED_STEP_COUNT: 11")
	print("OS_WORKSITE_AUTHORED_STATUS_PRESET_COUNT: %d" % STATUS_BAR_ASSET_LIBRARY.get_styles().size())
	quit(0)


func _build_authored_interface(worksite: Node3D) -> void:
	var layer := CanvasLayer.new()
	layer.name = "OSCreationWorksiteInterface"
	layer.layer = 40
	worksite.add_child(layer)

	var root := Control.new()
	root.name = "WorksiteRoot"
	_set_full_rect(root)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	layer.add_child(root)

	var backdrop := ColorRect.new()
	backdrop.name = "WorksiteBackdrop"
	_set_full_rect(backdrop)
	backdrop.color = Color("#292B2D")
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(backdrop)

	var body := HBoxContainer.new()
	body.name = "WorksiteMainContent"
	_set_full_rect(body)
	body.offset_left = 20.0
	body.offset_right = -20.0
	body.offset_top = 4.0
	body.offset_bottom = -12.0
	body.add_theme_constant_override("separation", 0)
	root.add_child(body)

	var preview_region := Control.new()
	preview_region.name = "OSPhonePreviewRegion"
	preview_region.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_region.size_flags_stretch_ratio = 1.08
	preview_region.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(preview_region)
	_build_phone_preview(preview_region)

	var controls_scroll := ScrollContainer.new()
	controls_scroll.name = "OSControlsScroll"
	controls_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls_scroll.size_flags_stretch_ratio = 0.92
	controls_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	controls_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	controls_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	body.add_child(controls_scroll)

	var margin := MarginContainer.new()
	margin.name = "OSControlsMargin"
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 66)
	margin.add_theme_constant_override("margin_bottom", 20)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	controls_scroll.add_child(margin)

	var stack := VBoxContainer.new()
	stack.name = "OSControlsStack"
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 18)
	margin.add_child(stack)

	var heading_row := HBoxContainer.new()
	heading_row.name = "WorksiteStepHeroRow"
	heading_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_row.add_theme_constant_override("separation", 10)
	stack.add_child(heading_row)

	var heading := _add_label(heading_row, "WorksiteStepHero", "OS SETUP", 22, Color("#D3AA6B"))
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var clock_toggle := _add_button(heading_row, "LockScreenClockEnabled", "✓  ENABLE", Vector2(112.0, 38.0))
	clock_toggle.visible = false
	clock_toggle.toggle_mode = true
	clock_toggle.size_flags_horizontal = Control.SIZE_SHRINK_END

	var step_host := VBoxContainer.new()
	step_host.name = "OSStepControls"
	step_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	step_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	step_host.alignment = BoxContainer.ALIGNMENT_CENTER
	step_host.add_theme_constant_override("separation", 28)
	stack.add_child(step_host)

	for step_index in range(11):
		var panel := VBoxContainer.new()
		panel.name = "OSStepControls_%02d" % step_index
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.alignment = BoxContainer.ALIGNMENT_CENTER
		panel.add_theme_constant_override("separation", 18)
		panel.visible = false
		step_host.add_child(panel)
		match step_index:
			0:
				_build_boot_display_step(panel)
			1:
				_build_clock_step(panel)
			2:
				_build_lock_screen_step(panel)
			3:
				_build_asset_step(panel, "res://assets/app_icons")
			4:
				_build_asset_step(panel, "res://assets/system-ui/Widgets")
			5:
				_build_wallpaper_step(panel)
			6:
				_build_status_bar_step(panel)
			7:
				_build_asset_step(panel, "res://assets/system-ui/Quick-Settings")
			8:
				_build_asset_step(panel, "res://assets/system-ui/Notifications")
			9:
				_build_asset_step(panel, "res://assets/system-ui/android-systemui/Navigation")
			10:
				_build_asset_step(panel, "res://assets/system-ui/Recent-Apps")

	var selection_status := _add_label(stack, "SelectionStatus", "NO ASSET SELECTED", 10, Color("#A6A096"))
	selection_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	selection_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var back := _add_button(root, "WorksiteBackButton", "BACK", Vector2(84.0, 46.0))
	back.anchor_left = 0.0
	back.anchor_top = 0.0
	back.anchor_right = 0.0
	back.anchor_bottom = 0.0
	back.offset_left = 20.0
	back.offset_top = 12.0
	back.offset_right = 104.0
	back.offset_bottom = 58.0

	var progress := VBoxContainer.new()
	progress.name = "WorksiteProgress"
	progress.anchor_left = 1.0
	progress.anchor_right = 1.0
	progress.anchor_top = 0.0
	progress.anchor_bottom = 0.0
	progress.offset_left = -180.0
	progress.offset_top = 12.0
	progress.offset_right = -20.0
	progress.offset_bottom = 52.0
	progress.add_theme_constant_override("separation", 4)
	root.add_child(progress)

	var progress_label := _add_label(progress, "WorksiteProgressStep", "STEP 01 / 11", 11, Color("#EEE9DF"))
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var progress_bar := ProgressBar.new()
	progress_bar.name = "WorksiteProgressBar"
	progress_bar.custom_minimum_size = Vector2(0.0, 7.0)
	progress_bar.min_value = 0.0
	progress_bar.max_value = 11.0
	progress_bar.show_percentage = false
	progress_bar.add_theme_stylebox_override("fill", _make_panel_style(Color("#C58A3A"), Color("#C58A3A"), 0, 4))
	progress_bar.add_theme_stylebox_override("background", _make_panel_style(Color("#17191B"), Color("#17191B"), 0, 4))
	progress.add_child(progress_bar)

	var previous := _add_button(root, "WorksitePreviousArrow", "‹", Vector2(56.0, 56.0))
	previous.anchor_left = 0.0
	previous.anchor_right = 0.0
	previous.anchor_top = 1.0
	previous.anchor_bottom = 1.0
	previous.offset_left = 20.0
	previous.offset_top = -70.0
	previous.offset_right = 76.0
	previous.offset_bottom = -14.0
	previous.add_theme_font_size_override("font_size", 28)

	var next := _add_button(root, "WorksiteNextArrow", "›", Vector2(56.0, 56.0))
	next.anchor_left = 1.0
	next.anchor_right = 1.0
	next.anchor_top = 1.0
	next.anchor_bottom = 1.0
	next.offset_left = -76.0
	next.offset_top = -70.0
	next.offset_right = -20.0
	next.offset_bottom = -14.0
	next.add_theme_font_size_override("font_size", 28)


func _build_phone_preview(parent: Control) -> void:
	var center := CenterContainer.new()
	center.name = "PhoneDisplayCenter"
	_set_full_rect(center)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(center)

	var row := HBoxContainer.new()
	row.name = "PhoneAndSeparatePowerButton"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	center.add_child(row)

	var power_center := CenterContainer.new()
	power_center.name = "PowerButtonCenter"
	power_center.custom_minimum_size = Vector2(58.0, 58.0)
	power_center.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	power_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(power_center)

	var power := _add_button(power_center, "SeparateRoundPowerButton", "⏻", Vector2(58.0, 58.0))
	power.tooltip_text = "Power on / off"
	power.z_index = 20
	power.add_theme_font_size_override("font_size", 30)
	power.add_theme_stylebox_override("normal", _make_panel_style(Color("#343638"), Color("#8A8175"), 1, 30))
	power.add_theme_stylebox_override("hover", _make_panel_style(Color("#40382D"), Color("#C58A3A"), 1, 30))
	power.add_theme_stylebox_override("pressed", _make_panel_style(Color("#17191B"), Color("#C58A3A"), 1, 30))

	var frame := SubViewportContainer.new()
	frame.name = "OSPhone3DPreview"
	frame.custom_minimum_size = Vector2(250.0, 500.0)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.stretch = true
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(frame)

	var phone_viewport := SubViewport.new()
	phone_viewport.name = "FixedPhone3DViewport"
	phone_viewport.size = Vector2i(700, 1400)
	phone_viewport.msaa_3d = Viewport.MSAA_DISABLED
	phone_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	phone_viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	phone_viewport.scaling_3d_scale = 1.25
	phone_viewport.own_world_3d = true
	phone_viewport.transparent_bg = true
	phone_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	frame.add_child(phone_viewport)

	var phone_world := Node3D.new()
	phone_world.name = "FixedPhonePreviewWorld"
	phone_viewport.add_child(phone_world)

	var phone_model := Node3D.new()
	phone_model.name = "OSWorksiteHandsetModel"
	phone_model.set_script(PHONE_MODEL_SCRIPT)
	phone_world.add_child(phone_model)

	var screen_viewport := SubViewport.new()
	screen_viewport.name = "PhoneScreenInterfaceViewport"
	screen_viewport.size = Vector2i(680, 1360)
	screen_viewport.transparent_bg = false
	screen_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	phone_viewport.add_child(screen_viewport)

	var screen_root := Control.new()
	screen_root.name = "PhoneScreenInterface"
	_set_full_rect(screen_root)
	screen_viewport.add_child(screen_root)

	var phone_screen := ColorRect.new()
	phone_screen.name = "PhoneDisplay"
	_set_full_rect(phone_screen)
	phone_screen.color = Color("#000000")
	phone_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_root.add_child(phone_screen)

	var boot_content := VBoxContainer.new()
	boot_content.name = "BootScreenContent"
	_set_full_rect(boot_content)
	boot_content.alignment = BoxContainer.ALIGNMENT_CENTER
	boot_content.add_theme_constant_override("separation", 28)
	boot_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	phone_screen.add_child(boot_content)

	var logo := TextureRect.new()
	logo.name = "CompanyLogoBootImage"
	logo.custom_minimum_size = Vector2(190.0, 190.0)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.visible = false
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boot_content.add_child(logo)

	var phone_name := _add_label(boot_content, "PhoneNameBootLabel", "Digital World", 60, Color("#EEE9DF"))
	phone_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	phone_name.visible = false

	var phone_model_label := _add_label(boot_content, "PhoneModelBootLabel", "Test Mobile", 55, Color("#D0CBC2"))
	phone_model_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	phone_model_label.visible = false

	var lock_screen := Control.new()
	lock_screen.name = "AutonomousLockScreenDesignerPreview"
	_set_full_rect(lock_screen)
	lock_screen.set_script(LOCK_SCREEN_SCRIPT)
	lock_screen.visible = false
	phone_screen.add_child(lock_screen)

	var home_screen := Control.new()
	home_screen.name = "OneUIHomeScreenPreview"
	_set_full_rect(home_screen)
	home_screen.set_script(HOME_SCREEN_SCRIPT)
	home_screen.visible = false
	phone_screen.add_child(home_screen)


func _build_boot_display_step(panel: VBoxContainer) -> void:
	var title := _add_label(panel, "BootDisplayOrderTitle", "BOOT DISPLAY ORDER", 17, Color("#D3AA6B"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var description := _add_label(panel, "BootDisplayOrderDescription", "Drag the grip to change the sequence. Switch each item ON or OFF independently.", 12, Color("#E5E0D6"))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var entries := [
		{"id": "logo", "label": "Show Company Logo"},
		{"id": "phone_name", "label": "Show Phone Name"},
		{"id": "phone_model", "label": "Show Phone Model"}
	]
	for index in range(entries.size()):
		var entry: Dictionary = entries[index]
		var option := str(entry["id"])
		var row := HBoxContainer.new()
		row.name = "BootOrderRow_" + option
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 8)
		panel.add_child(row)

		var position := _add_label(row, "BootOrderPosition_" + option, "%02d" % (index + 1), 12, Color("#A6A096"))
		position.custom_minimum_size = Vector2(24.0, 0.0)
		position.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

		var drag_handle := Control.new()
		drag_handle.name = "BootOrderDragHandle_" + option
		drag_handle.set_script(BOOT_ORDER_DRAG_SCRIPT)
		drag_handle.custom_minimum_size = Vector2(38.0, 54.0)
		drag_handle.tooltip_text = "Drag to change boot order"
		drag_handle.mouse_filter = Control.MOUSE_FILTER_STOP
		var grip := _add_label(drag_handle, "BootOrderGrip_" + option, "☰", 22, Color("#D3AA6B"))
		_set_full_rect(grip)
		grip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		grip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(drag_handle)

		var toggle := _add_button(row, "BootDisplayToggle_" + option, str(entry["label"]) + "     ON", Vector2(0.0, 54.0))
		toggle.toggle_mode = true
		toggle.button_pressed = true
		toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
		toggle.add_theme_font_size_override("font_size", 14)


func _build_clock_step(panel: VBoxContainer) -> void:
	var feature_panel := VBoxContainer.new()
	feature_panel.name = "LockScreenClockFeaturePanel"
	feature_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feature_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	feature_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	feature_panel.add_theme_constant_override("separation", 28)
	panel.add_child(feature_panel)

	_build_clock_selector_section(
		feature_panel,
		"ClockTypeFeatureSection",
		"CLOCK TYPE",
		"ClockTypeControlsCenter",
		"ClockTypeSelector",
		"ClockTypeDecreaseButton",
		"−",
		"ClockTypeValueLabel",
		"ANALOG",
		"ClockTypeIncreaseButton",
		"+",
		"ClockTypeDescription",
		"Choose between an analog clock face and the 41 digital clock designs."
	)
	_build_clock_selector_section(
		feature_panel,
		"ClockStyleFeatureSection",
		"CLOCK STYLE",
		"ClockStyleControlsCenter",
		"ClockStyleSelector",
		"ClockStyleDecreaseButton",
		"−",
		"ClockStyleValueLabel",
		"STYLE 01",
		"ClockStyleIncreaseButton",
		"+",
		"ClockStyleDescription",
		"Choose one of the 41 available clock designs for the live phone preview."
	)

	var position_section := VBoxContainer.new()
	position_section.name = "ClockPositionFeatureSection"
	position_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	position_section.add_theme_constant_override("separation", 6)
	feature_panel.add_child(position_section)
	var position_title := _add_label(position_section, "ClockPositionTitle", "CLOCK POSITION", 19, Color("#D3AA6B"))
	position_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	position_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var position_center := CenterContainer.new()
	position_center.name = "ClockPositionControlsCenter"
	position_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	position_section.add_child(position_center)

	var position_row := HBoxContainer.new()
	position_row.name = "ClockPositionSelector"
	position_row.alignment = BoxContainer.ALIGNMENT_CENTER
	position_row.add_theme_constant_override("separation", 10)
	position_center.add_child(position_row)

	var flex := _add_button(position_row, "ClockPositionFlexButton", "FLEX", Vector2(132.0, 48.0))
	flex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fixed := _add_button(position_row, "ClockPositionFixedButton", "FIXED", Vector2(132.0, 48.0))
	fixed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fixed.disabled = true

	var position_description := _add_label(position_section, "ClockPositionDescription", "The clock is fixed in place. Choose FLEX to reposition it on the phone preview.", 12, Color("#E5E0D6"))
	position_description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	position_description.autowrap_mode = TextServer.AUTOWRAP_WORD
	position_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _build_clock_selector_section(
	parent: VBoxContainer,
	section_name: String,
	heading_text: String,
	center_name: String,
	row_name: String,
	decrease_name: String,
	decrease_text: String,
	value_name: String,
	value_text: String,
	increase_name: String,
	increase_text: String,
	description_name: String,
	description_text: String
) -> void:
	var section := VBoxContainer.new()
	section.name = section_name
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.add_theme_constant_override("separation", 6)
	parent.add_child(section)

	var heading := _add_label(section, section_name + "Heading", heading_text, 19, Color("#D3AA6B"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var center := CenterContainer.new()
	center.name = center_name
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.add_child(center)

	var row := HBoxContainer.new()
	row.name = row_name
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	center.add_child(row)

	var decrease := _add_button(row, decrease_name, decrease_text, Vector2(56.0, 48.0))
	decrease.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	decrease.alignment = HORIZONTAL_ALIGNMENT_CENTER
	decrease.add_theme_font_size_override("font_size", 22)

	var value := _add_label(row, value_name, value_text, 16, Color("#EEE9DF"))
	value.custom_minimum_size = Vector2(118.0, 48.0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var increase := _add_button(row, increase_name, increase_text, Vector2(56.0, 48.0))
	increase.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	increase.alignment = HORIZONTAL_ALIGNMENT_CENTER
	increase.add_theme_font_size_override("font_size", 22)
	decrease.disabled = true

	var description := _add_label(section, description_name, description_text, 12, Color("#E5E0D6"))
	description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	description.autowrap_mode = TextServer.AUTOWRAP_WORD
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _build_lock_screen_step(panel: VBoxContainer) -> void:
	var title := _add_label(panel, "LockScreenOptionsTitle", "LOCK-SCREEN ELEMENTS", 17, Color("#D3AA6B"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var description := _add_label(panel, "LockScreenOptionsDescription", "Choose which elements appear on the generated lock screen.", 12, Color("#E5E0D6"))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var options := [
		{"id": "notification", "label": "Notifications", "enabled": false},
		{"id": "shortcut", "label": "Shortcuts", "enabled": false},
		{"id": "details", "label": "Clock and date details", "enabled": true},
		{"id": "widget", "label": "Widgets", "enabled": false},
		{"id": "unlock", "label": "Unlock prompt", "enabled": false}
	]
	for option_value in options:
		var option: Dictionary = option_value
		var name := str(option["id"])
		var row := HBoxContainer.new()
		row.name = "LockScreenOptionRow_" + name
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 10)
		panel.add_child(row)

		var toggle := CheckBox.new()
		toggle.name = "LockScreenOption_" + name
		toggle.text = str(option["label"])
		toggle.button_pressed = bool(option["enabled"])
		toggle.focus_mode = Control.FOCUS_NONE
		toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		toggle.add_theme_color_override("font_color", Color("#EEE9DF"))
		row.add_child(toggle)


func _build_asset_step(panel: VBoxContainer, asset_path: String) -> void:
	var path_label := _add_label(panel, "AssetPathLabel", asset_path.replace("res://", ""), 11, Color("#A6A096"))
	path_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	path_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _build_wallpaper_step(panel: VBoxContainer) -> void:
	var title := _add_label(panel, "ProceduralWallpaperTitle", "PROCEDURAL WALLPAPERS", 16, Color("#D3AA6B"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var description := _add_label(panel, "ProceduralWallpaperDescription", "Choose a live procedural artwork for the lock screen and home screen.", 12, Color("#E5E0D6"))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var grid := GridContainer.new()
	grid.name = "ProceduralWallpaperGrid"
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	panel.add_child(grid)


func _build_status_bar_step(panel: VBoxContainer) -> void:
	var title := _add_label(panel, "StatusBarPresetsTitle", "STATUS BAR SYSTEMS", 16, Color("#D3AA6B"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var description := _add_label(panel, "StatusBarPresetsDescription", "Select a status-bar system. The live phone preview updates immediately.", 12, Color("#E5E0D6"))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	for style_value in STATUS_BAR_ASSET_LIBRARY.get_styles():
		var style: Dictionary = style_value
		var style_id := str(style.get("id", ""))
		var style_name := str(style.get("name", style_id))
		var button := _add_button(panel, "StatusBarStyle_" + style_id, style_name, Vector2(0.0, 48.0))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT


func _add_label(parent: Node, node_name: String, value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _add_button(parent: Node, node_name: String, value: String, minimum_size: Vector2) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = value
	button.custom_minimum_size = minimum_size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_stylebox_override("normal", _make_panel_style(Color("#202325"), Color("#6E5B42"), 1, 9))
	button.add_theme_stylebox_override("hover", _make_panel_style(Color("#30291F"), Color("#C58A3A"), 1, 9))
	button.add_theme_stylebox_override("pressed", _make_panel_style(Color("#211B14"), Color("#C58A3A"), 1, 9))
	button.add_theme_color_override("font_color", Color("#EEE9DF"))
	button.add_theme_color_override("font_hover_color", Color("#F2EDE4"))
	parent.add_child(button)
	return button


func _make_panel_style(fill: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


func _set_full_rect(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _set_scene_owners(node: Node, scene_root: Node) -> void:
	for child in node.get_children():
		child.owner = scene_root
		_set_scene_owners(child, scene_root)


func _count_nodes(node: Node) -> int:
	var total := 1
	for child in node.get_children():
		total += _count_nodes(child)
	return total


func _fail(message: String) -> void:
	push_error(message)
	print("OS_WORKSITE_TSCN_GENERATED: FAIL — " + message)
	quit(1)
