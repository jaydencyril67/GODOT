extends Node3D

const StatusBarAssetLibrary = preload("res://scripts/status_bar_asset_library.gd")
const ProceduralWallpaperLibrary = preload("res://scripts/os/procedural_wallpaper_library.gd")

signal back_requested
signal setup_progress(message: String, progress: float)
signal setup_completed
signal setup_failed(message: String)

const STEP_NAMES := [
	"OS SETUP",
	"LOCKSCREEN CLOCK",
	"LOCK-SCREEN",
	"APP ICONS",
	"WIDGETS",
	"WALLPAPERS",
	"STATUS BAR",
	"QUICK SETTINGS",
	"NOTIFICATIONS",
	"NAVIGATION",
	"RECENT APPS"
]

const STEP_ASSET_PATHS := {
	3: "res://assets/app_icons",
	4: "res://assets/system-ui/Widgets",
	6: "res://assets/system-ui/android-systemui/Status-Bar",
	7: "res://assets/system-ui/Quick-Settings",
	8: "res://assets/system-ui/Notifications",
	9: "res://assets/system-ui/android-systemui/Navigation",
	10: "res://assets/system-ui/Recent-Apps"
}

const BACKGROUND := Color("#292B2D")
const PANEL := Color("#202325")
const ACCENT := Color("#C58A3A")
const TEXT := Color("#EEE9DF")
const MUTED := Color("#A6A096")

@export_storage var boot_display_order: Array[String] = ["logo", "phone_name", "phone_model"]
@export_storage var current_step := 0
@export_storage var root_control: Control
@export_storage var worksite_body: HBoxContainer
@export_storage var preview_region: Control
@export_storage var controls_scroll: ScrollContainer
@export_storage var controls_stack: VBoxContainer
@export_storage var heading_label: Label
@export_storage var clock_enabled_toggle: Button
@export_storage var clock_type_row: HBoxContainer
@export_storage var clock_type_value_label: Label
@export_storage var clock_type_decrease_button: Button
@export_storage var clock_type_increase_button: Button
@export_storage var clock_style_row: HBoxContainer
@export_storage var clock_style_value_label: Label
@export_storage var clock_style_decrease_button: Button
@export_storage var clock_style_increase_button: Button
@export_storage var clock_position_flex_button: Button
@export_storage var clock_position_fixed_button: Button
@export_storage var clock_position_description: Label
@export_storage var progress_label: Label
@export_storage var progress_bar: ProgressBar
@export_storage var content_column: VBoxContainer
@export_storage var _step_content_host: VBoxContainer
@export_storage var _step_content_panels: Dictionary = {}
@export_storage var _step_content_panels_built := false
@export_storage var selection_status_label: Label
@export_storage var phone_frame: SubViewportContainer
@export_storage var phone_screen_interface_viewport: SubViewport
@export_storage var phone_screen: ColorRect
@export_storage var power_button: Button
@export_storage var previous_button: Button
@export_storage var next_button: Button
@export_storage var boot_logo_toggle: Button
@export_storage var boot_phone_name_toggle: Button
@export_storage var boot_phone_model_toggle: Button
@export_storage var show_company_logo_on_boot := true
@export_storage var show_phone_name_on_boot := true
@export_storage var show_phone_model_on_boot := true
@export_storage var selected_asset_path := ""
@export_storage var screen_powered := false
@export_storage var company_logo_preview: TextureRect
@export_storage var company_logo_texture: Texture2D
@export_storage var phone_name_label: Label
@export_storage var phone_model_label: Label
@export_storage var lock_screen_designer: Control
@export_storage var home_screen_designer: Control
@export_storage var _home_screen_unlocked := false
@export_storage var selected_status_bar_style_id := "one_ui_balanced"
@export_storage var boot_sequence_complete := false
@export_storage var boot_sequence_id := 0
@export_storage var _phone_pointer_active := false
@export_storage var _phone_pointer_start := Vector2.ZERO
@export_storage var _phone_pointer_pin_mode := false
@export_storage var _phone_pointer_home_mode := false
@export_storage var _phone_pointer_clock_mode := false
@export_storage var setup_complete := false
@export_storage var preparing_for_first_load := false
@export_storage var phone_model: Node3D
@export_storage var phone_screen_texture: Texture2D
@export_storage var _asset_file_cache: Dictionary = {}

func set_preparing_for_first_load(value: bool) -> void:
	preparing_for_first_load = value


func _ready() -> void:
	await _initialize_worksite()


func _initialize_worksite() -> void:
	setup_complete = false
	_asset_file_cache.clear()
	if not _bind_authored_interface():
		setup_failed.emit("The authored OS worksite interface is incomplete.")
		return
	if not is_instance_valid(phone_model) or not is_instance_valid(phone_screen_texture):
		setup_failed.emit("The handset preview could not be initialized.")
		return
	await phone_model.call(
		"build_for_loading",
		phone_screen_texture,
		Callable(self, "_emit_setup_progress")
	)
	for step_index_value in STEP_ASSET_PATHS.keys():
		var step_index := int(step_index_value)
		var category_name: String = str(STEP_NAMES[step_index])
		_emit_setup_progress("Indexing %s assets" % category_name.to_lower(), 0.0)
		await get_tree().process_frame
		var files: Array[String] = []
		await _collect_files_batched(str(STEP_ASSET_PATHS[step_index]), files, category_name.to_lower())
		files.sort()
		_asset_file_cache[step_index] = files
		_emit_setup_progress("Indexing %s assets" % category_name.to_lower(), 100.0)
		await get_tree().create_timer(0.18).timeout

	_emit_setup_progress("Generating the default lock screen", 0.0)
	await get_tree().process_frame
	var initial_design: Dictionary = lock_screen_designer.call("generate_new_design")
	if initial_design.is_empty():
		setup_failed.emit("The default lock-screen design could not be generated.")
		return
	_update_lock_screen_status(initial_design)
	_emit_setup_progress("Generating the default lock screen", 100.0)

	var clocks_ready: bool = await lock_screen_designer.call(
		"prepare_clock_styles_for_loading",
		Callable(self, "_emit_setup_progress")
	)
	if not clocks_ready:
		setup_failed.emit("The lock-screen clock styles could not be prepared.")
		return

	var home_ready: bool = await home_screen_designer.call(
		"configure_for_loading",
		initial_design,
		str(lock_screen_designer.call("get_status_bar_style_id")),
		Callable(self, "_emit_setup_progress")
	)
	if not home_ready:
		setup_failed.emit("The homepage or 200-app drawer could not be built.")
		return

	await _build_all_step_content_panels_batched()
	_show_step(0)
	_update_phone_preview_mode()
	setup_complete = true
	setup_completed.emit()

func _emit_setup_progress(message: String, progress: float) -> void:
	setup_progress.emit(message, clampf(progress, 0.0, 100.0))

func _bind_authored_interface() -> bool:
	_emit_setup_progress("Connecting authored OS worksite interface", 0.0)
	var interface_layer := get_node_or_null("OSCreationWorksiteInterface") as CanvasLayer
	if interface_layer == null:
		push_error("[OSWorksite] Missing authored CanvasLayer OSCreationWorksiteInterface.")
		return false
	interface_layer.layer = 40
	interface_layer.visible = not preparing_for_first_load

	root_control = interface_layer.get_node_or_null("WorksiteRoot") as Control
	if root_control == null:
		return false
	worksite_body = root_control.get_node_or_null("WorksiteMainContent") as HBoxContainer
	if worksite_body == null:
		return false
	preview_region = worksite_body.get_node_or_null("OSPhonePreviewRegion") as Control
	controls_scroll = worksite_body.get_node_or_null("OSControlsScroll") as ScrollContainer
	if preview_region == null or controls_scroll == null:
		return false
	controls_stack = controls_scroll.find_child("OSControlsStack", true, false) as VBoxContainer
	if controls_stack == null:
		return false

	phone_frame = find_child("OSPhone3DPreview", true, false) as SubViewportContainer
	phone_screen_interface_viewport = find_child("PhoneScreenInterfaceViewport", true, false) as SubViewport
	phone_screen = find_child("PhoneDisplay", true, false) as ColorRect
	phone_model = find_child("OSWorksiteHandsetModel", true, false) as Node3D
	company_logo_preview = find_child("CompanyLogoBootImage", true, false) as TextureRect
	phone_name_label = find_child("PhoneNameBootLabel", true, false) as Label
	phone_model_label = find_child("PhoneModelBootLabel", true, false) as Label
	lock_screen_designer = find_child("AutonomousLockScreenDesignerPreview", true, false) as Control
	home_screen_designer = find_child("OneUIHomeScreenPreview", true, false) as Control
	power_button = find_child("SeparateRoundPowerButton", true, false) as Button
	heading_label = find_child("WorksiteStepHero", true, false) as Label
	clock_enabled_toggle = find_child("LockScreenClockEnabled", true, false) as Button
	content_column = find_child("OSStepControls", true, false) as VBoxContainer
	_step_content_host = content_column
	selection_status_label = find_child("SelectionStatus", true, false) as Label
	progress_label = find_child("WorksiteProgressStep", true, false) as Label
	progress_bar = find_child("WorksiteProgressBar", true, false) as ProgressBar
	previous_button = find_child("WorksitePreviousArrow", true, false) as Button
	next_button = find_child("WorksiteNextArrow", true, false) as Button
	if phone_frame == null or phone_screen_interface_viewport == null or phone_screen == null:
		push_error("[OSWorksite] The authored handset preview hierarchy is incomplete.")
		return false
	if phone_model == null or lock_screen_designer == null or home_screen_designer == null:
		push_error("[OSWorksite] The authored handset, lock-screen, or home-screen node is missing.")
		return false
	if company_logo_preview == null or phone_name_label == null or phone_model_label == null:
		return false
	if power_button == null or heading_label == null or clock_enabled_toggle == null:
		return false
	if content_column == null or selection_status_label == null or progress_label == null or progress_bar == null:
		return false
	if previous_button == null or next_button == null:
		return false

	phone_screen_texture = phone_screen_interface_viewport.get_texture()
	company_logo_preview.texture = company_logo_texture
	phone_name_label.text = "Digital World"
	phone_model_label.text = "Test Mobile"
	_apply_boot_font_weight(phone_name_label, 900)
	_apply_boot_font_weight(phone_model_label, 900)

	var scrollbar := controls_scroll.get_v_scroll_bar()
	if scrollbar != null:
		scrollbar.modulate = Color(1.0, 1.0, 1.0, 0.0)
		scrollbar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var back_button := find_child("WorksiteBackButton", true, false) as Button
	if back_button == null:
		return false
	back_button.pressed.connect(func() -> void: back_requested.emit())
	_apply_standard_button_style(back_button)
	power_button.pressed.connect(_on_power_pressed)
	power_button.custom_minimum_size = Vector2(58.0, 58.0)
	power_button.focus_mode = Control.FOCUS_NONE
	power_button.tooltip_text = "Power on / off"
	power_button.z_index = 20
	power_button.add_theme_font_size_override("font_size", 30)
	power_button.add_theme_stylebox_override("normal", _make_panel_style(Color("#343638"), Color("#8A8175"), 1, 30))
	power_button.add_theme_stylebox_override("hover", _make_panel_style(Color("#40382D"), ACCENT, 1, 30))
	power_button.add_theme_stylebox_override("pressed", _make_panel_style(Color("#17191B"), ACCENT, 1, 30))
	power_button.add_theme_color_override("font_color", TEXT)

	phone_frame.gui_input.connect(_on_phone_preview_gui_input)
	previous_button.pressed.connect(_previous_step)
	next_button.pressed.connect(_next_step)
	_style_arrow_button(previous_button)
	_style_arrow_button(next_button)

	clock_enabled_toggle.toggle_mode = true
	clock_enabled_toggle.custom_minimum_size = Vector2(112.0, 38.0)
	clock_enabled_toggle.focus_mode = Control.FOCUS_NONE
	clock_enabled_toggle.toggled.connect(_on_clock_enabled_toggled)
	# Seed the authored toggle without emitting its signal. The lock-screen
	# designer has not generated its initial design yet, so a signal here would
	# call set_display_option() too early and incorrectly reset the default ON state.
	clock_enabled_toggle.set_pressed_no_signal(
		bool(lock_screen_designer.call("get_display_option", "clock"))
	)
	_style_clock_enable_toggle(clock_enabled_toggle, clock_enabled_toggle.button_pressed)

	clock_type_row = find_child("ClockTypeSelector", true, false) as HBoxContainer
	clock_type_value_label = find_child("ClockTypeValueLabel", true, false) as Label
	clock_type_decrease_button = find_child("ClockTypeDecreaseButton", true, false) as Button
	clock_type_increase_button = find_child("ClockTypeIncreaseButton", true, false) as Button
	clock_style_row = find_child("ClockStyleSelector", true, false) as HBoxContainer
	clock_style_value_label = find_child("ClockStyleValueLabel", true, false) as Label
	clock_style_decrease_button = find_child("ClockStyleDecreaseButton", true, false) as Button
	clock_style_increase_button = find_child("ClockStyleIncreaseButton", true, false) as Button
	clock_position_flex_button = find_child("ClockPositionFlexButton", true, false) as Button
	clock_position_fixed_button = find_child("ClockPositionFixedButton", true, false) as Button
	clock_position_description = find_child("ClockPositionDescription", true, false) as Label
	if clock_type_row == null or clock_type_value_label == null or clock_type_decrease_button == null or clock_type_increase_button == null:
		return false
	if clock_style_row == null or clock_style_value_label == null or clock_style_decrease_button == null or clock_style_increase_button == null:
		return false
	if clock_position_flex_button == null or clock_position_fixed_button == null or clock_position_description == null:
		return false
	clock_type_decrease_button.pressed.connect(_select_lock_screen_clock_type.bind("analog"))
	clock_type_increase_button.pressed.connect(_select_lock_screen_clock_type.bind("digital"))
	clock_style_decrease_button.pressed.connect(_on_clock_style_decrease_pressed)
	clock_style_increase_button.pressed.connect(_on_clock_style_increase_pressed)
	clock_position_flex_button.pressed.connect(_on_clock_position_mode_selected.bind("flex"))
	clock_position_fixed_button.pressed.connect(_on_clock_position_mode_selected.bind("fixed"))
	for selector_button in [clock_type_decrease_button, clock_type_increase_button, clock_style_decrease_button, clock_style_increase_button, clock_position_flex_button, clock_position_fixed_button]:
		_apply_standard_button_style(selector_button)

	var generate_button := find_child("GenerateNewLockScreenDesign", true, false) as Button
	if generate_button == null:
		return false
	generate_button.pressed.connect(_generate_lock_screen_design)
	_apply_standard_button_style(generate_button)
	var lock_options := ["notification", "shortcut", "details", "widget", "unlock"]
	for option in lock_options:
		var option_toggle := find_child("LockScreenOption_" + option, true, false) as CheckBox
		if option_toggle == null:
			return false
		option_toggle.toggled.connect(_on_lock_screen_display_toggled.bind(option, option_toggle))

	var boot_labels := {
		"logo": "Show Company Logo",
		"phone_name": "Show Phone Name",
		"phone_model": "Show Phone Model"
	}
	for option in ["logo", "phone_name", "phone_model"]:
		var row := find_child("BootOrderRow_" + option, true, false) as HBoxContainer
		var drag_handle := find_child("BootOrderDragHandle_" + option, true, false)
		var toggle := find_child("BootDisplayToggle_" + option, true, false) as Button
		if row == null or drag_handle == null or toggle == null:
			return false
		if drag_handle.has_signal("reorder_requested"):
			drag_handle.set("item_index", boot_display_order.find(option))
			drag_handle.connect("reorder_requested", Callable(self, "_on_boot_order_drop"))
		toggle.toggle_mode = true
		toggle.focus_mode = Control.FOCUS_NONE
		toggle.toggled.connect(_on_boot_display_toggled.bind(option, toggle, str(boot_labels[option])))
		match option:
			"logo":
				boot_logo_toggle = toggle
			"phone_name":
				boot_phone_name_toggle = toggle
			"phone_model":
				boot_phone_model_toggle = toggle

	if not lock_screen_designer.pin_unlocked.is_connected(_on_pin_unlocked):
		lock_screen_designer.pin_unlocked.connect(_on_pin_unlocked)

	_step_content_panels.clear()
	for step_index in range(STEP_NAMES.size()):
		var panel_name := "OSStepControls_%02d" % step_index
		var step_panel := find_child(panel_name, true, false) as VBoxContainer
		if step_panel == null:
			push_error("[OSWorksite] Missing authored step panel: " + panel_name)
			return false
		step_panel.visible = false
		_step_content_panels[step_index] = step_panel
	_step_content_panels_built = false

	var status_bar_panel := _step_content_panels.get(6) as VBoxContainer
	if status_bar_panel == null:
		push_error("[OSWorksite] Missing authored status-bar step panel.")
		return false
	var authored_status_button_count := 0
	for status_child in status_bar_panel.get_children():
		if status_child is Button and (status_child as Button).name.begins_with("StatusBarStyle_"):
			authored_status_button_count += 1
	if authored_status_button_count != StatusBarAssetLibrary.get_styles().size():
		push_error("[OSWorksite] The authored scene does not contain exactly one button per status-bar style.")
		return false
	for style in StatusBarAssetLibrary.get_styles():
		var style_id := str(style.get("id", ""))
		if status_bar_panel.get_node_or_null("StatusBarStyle_" + style_id) as Button == null:
			push_error("[OSWorksite] Missing authored status-bar preset button: " + style_id)
			return false

	if not root_control.resized.is_connected(_apply_responsive_layout):
		root_control.resized.connect(_apply_responsive_layout)
	if not preview_region.resized.is_connected(_apply_responsive_layout):
		preview_region.resized.connect(_apply_responsive_layout)
	call_deferred("_apply_responsive_layout")
	_emit_setup_progress("Authored OS worksite interface connected", 100.0)
	return true


func _apply_standard_button_style(button: Button) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_stylebox_override("normal", _make_panel_style(PANEL, Color("#6E5B42"), 1, 9))
	button.add_theme_stylebox_override("hover", _make_panel_style(Color("#30291F"), ACCENT, 1, 9))
	button.add_theme_stylebox_override("pressed", _make_panel_style(Color("#211B14"), ACCENT, 1, 9))
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_hover_color", Color("#F2EDE4"))


func _style_arrow_button(button: Button) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(56.0, 56.0)
	button.add_theme_font_size_override("font_size", 28)
	button.add_theme_stylebox_override("normal", _make_panel_style(Color("#17191B"), Color("#6E5B42"), 1, 28))
	button.add_theme_stylebox_override("hover", _make_panel_style(Color("#30291F"), ACCENT, 1, 28))
	button.add_theme_stylebox_override("pressed", _make_panel_style(Color("#211B14"), ACCENT, 1, 28))
	button.add_theme_color_override("font_color", TEXT)

func _apply_responsive_layout() -> void:
	if not is_instance_valid(phone_frame) or not is_instance_valid(preview_region):
		return
	var available := preview_region.size
	# Keep the rendered 3D handset tall while preserving its real-world silhouette.
	var target_height := maxf(available.y + 6.0, 220.0)
	var aspect := 250.0 / 500.0
	var target_width := target_height * aspect
	var max_width := maxf(available.x - 84.0, 125.0)
	if target_width > max_width:
		target_width = max_width
		target_height = target_width / aspect
	phone_frame.custom_minimum_size = Vector2(target_width, target_height)




func _get_phone_screen_input_rect() -> Rect2:
	if not is_instance_valid(phone_frame):
		return Rect2()
	# Bounds account for the handset's 1.41 x 2.88 display projected
	# through the fixed 38-degree preview camera into its 700 x 1400 viewport.
	return Rect2(
		Vector2(phone_frame.size.x * 0.043, phone_frame.size.y * 0.0335),
		Vector2(phone_frame.size.x * 0.914, phone_frame.size.y * 0.933)
	)


func _get_phone_preview_event_position(event: InputEvent) -> Vector2:
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).position
	if event is InputEventScreenDrag:
		return (event as InputEventScreenDrag).position
	if event is InputEventMouse:
		return (event as InputEventMouse).position
	return Vector2(-1.0, -1.0)


func _is_phone_preview_press_event(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).pressed
	if event is InputEventMouseButton:
		var button_event := event as InputEventMouseButton
		return button_event.button_index == MOUSE_BUTTON_LEFT and button_event.pressed
	return false


func _is_phone_preview_release_event(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return not (event as InputEventScreenTouch).pressed
	if event is InputEventMouseButton:
		var button_event := event as InputEventMouseButton
		return button_event.button_index == MOUSE_BUTTON_LEFT and not button_event.pressed
	return false


func _map_phone_preview_position_to_screen(frame_position: Vector2) -> Vector2:
	var display_rect := _get_phone_screen_input_rect()
	if display_rect.size.x <= 0.0 or display_rect.size.y <= 0.0:
		return Vector2.ZERO
	var target_size := Vector2(680.0, 1360.0)
	if is_instance_valid(phone_screen_interface_viewport):
		target_size = Vector2(phone_screen_interface_viewport.size)
	return (frame_position - display_rect.position) / display_rect.size * target_size


func _forward_phone_screen_input(event: InputEvent, frame_position: Vector2) -> void:
	if not is_instance_valid(phone_screen_interface_viewport):
		return
	var display_rect := _get_phone_screen_input_rect()
	if display_rect.size.x <= 0.0 or display_rect.size.y <= 0.0:
		return
	var target_size := Vector2(phone_screen_interface_viewport.size)
	var input_scale := Vector2(target_size.x / display_rect.size.x, target_size.y / display_rect.size.y)
	var mapped_position := (frame_position - display_rect.position) * input_scale
	var mapped_event := event.duplicate() as InputEvent
	if mapped_event is InputEventScreenTouch:
		(mapped_event as InputEventScreenTouch).position = mapped_position
	elif mapped_event is InputEventScreenDrag:
		var drag_event := mapped_event as InputEventScreenDrag
		var source_drag := event as InputEventScreenDrag
		drag_event.position = mapped_position
		drag_event.relative = source_drag.relative * input_scale
	elif mapped_event is InputEventMouseButton:
		(mapped_event as InputEventMouseButton).position = mapped_position
	elif mapped_event is InputEventMouseMotion:
		var motion_event := mapped_event as InputEventMouseMotion
		var source_motion := event as InputEventMouseMotion
		motion_event.position = mapped_position
		motion_event.relative = source_motion.relative * input_scale
	phone_screen_interface_viewport.push_input(mapped_event, true)


func _on_phone_preview_gui_input(event: InputEvent) -> void:
	if not screen_powered or not boot_sequence_complete or not is_instance_valid(lock_screen_designer):
		return
	var pointer_position := _get_phone_preview_event_position(event)
	if pointer_position.x < 0.0:
		return

	if _is_phone_preview_press_event(event):
		if not _get_phone_screen_input_rect().has_point(pointer_position):
			return
		_phone_pointer_active = true
		_phone_pointer_start = pointer_position
		_phone_pointer_pin_mode = bool(lock_screen_designer.call("is_pin_entry_visible"))
		_phone_pointer_home_mode = is_instance_valid(home_screen_designer) and home_screen_designer.visible
		_phone_pointer_clock_mode = false
		if current_step == 1 and not _phone_pointer_pin_mode and not _phone_pointer_home_mode:
			var clock_screen_position := _map_phone_preview_position_to_screen(pointer_position)
			_phone_pointer_clock_mode = bool(lock_screen_designer.call("begin_clock_drag", clock_screen_position))
		if _phone_pointer_pin_mode or _phone_pointer_home_mode:
			_forward_phone_screen_input(event, pointer_position)
		return

	if not _phone_pointer_active:
		return

	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		if _phone_pointer_clock_mode:
			lock_screen_designer.call("drag_clock_to", _map_phone_preview_position_to_screen(pointer_position))
		elif _phone_pointer_pin_mode or _phone_pointer_home_mode:
			_forward_phone_screen_input(event, pointer_position)
		return

	if _is_phone_preview_release_event(event):
		if _phone_pointer_clock_mode:
			lock_screen_designer.call("end_clock_drag")
			_phone_pointer_active = false
			_phone_pointer_clock_mode = false
			_phone_pointer_pin_mode = false
			_phone_pointer_home_mode = false
			return
		var delta := pointer_position - _phone_pointer_start
		var swipe_threshold := maxf(32.0, phone_frame.size.y * 0.075)
		var is_vertical_swipe := absf(delta.y) >= swipe_threshold and absf(delta.y) >= absf(delta.x) * 1.15
		var is_horizontal_swipe := absf(delta.x) >= swipe_threshold and absf(delta.x) >= absf(delta.y) * 1.15
		if _phone_pointer_pin_mode:
			_forward_phone_screen_input(event, pointer_position)
			if is_vertical_swipe and delta.y > 0.0:
				lock_screen_designer.call("hide_pin_entry")
		elif _phone_pointer_home_mode:
			_forward_phone_screen_input(event, pointer_position)
			if is_instance_valid(home_screen_designer):
				if not bool(home_screen_designer.call("is_app_drawer_visible")):
					if is_vertical_swipe and delta.y < 0.0:
						home_screen_designer.call("open_app_drawer")
					elif is_horizontal_swipe:
						home_screen_designer.call("move_page", -1 if delta.x > 0.0 else 1)
				elif is_vertical_swipe and delta.y > 0.0 and _phone_pointer_start.y < phone_frame.size.y * 0.32:
					home_screen_designer.call("close_app_drawer")
		elif is_vertical_swipe and delta.y < 0.0:
			lock_screen_designer.call("show_pin_entry")
		_phone_pointer_active = false
		_phone_pointer_pin_mode = false
		_phone_pointer_home_mode = false
		_phone_pointer_clock_mode = false


func _build_all_step_content_panels_batched() -> void:
	if _step_content_panels_built or not is_instance_valid(_step_content_host):
		return
	for step_index in range(STEP_NAMES.size()):
		var panel := _step_content_panels.get(step_index) as VBoxContainer
		if panel == null:
			setup_failed.emit("The authored OS step panel %02d is missing." % (step_index + 1))
			return
		panel.visible = false

	var total_steps := maxi(1, STEP_NAMES.size())
	for step_index in range(STEP_NAMES.size()):
		content_column = _step_content_panels[step_index] as VBoxContainer
		var panel_progress_start := 20.0 + 80.0 * float(step_index) / float(total_steps)
		var panel_progress_end := 20.0 + 80.0 * float(step_index + 1) / float(total_steps)
		match step_index:
			0:
				_show_boot_display_controls()
			1:
				_show_lock_screen_clock_controls()
			2:
				_show_lock_screen_designer_controls()
			5:
				_show_procedural_wallpaper_browser()
			6:
				_show_status_bar_style_controls()
			_:
				await _show_asset_browser_batched(step_index, panel_progress_start, panel_progress_end)
		_emit_setup_progress("Connecting OS worksite step data", panel_progress_end)
		await get_tree().process_frame

	_step_content_panels_built = true
	content_column = _step_content_panels[0] as VBoxContainer
	_emit_setup_progress("Connecting OS worksite step data", 100.0)

func _refresh_boot_order_rows() -> void:
	if not _step_content_panels.has(0):
		return
	var panel := _step_content_panels[0] as VBoxContainer
	for index in range(boot_display_order.size()):
		var option := boot_display_order[index]
		var row := panel.get_node_or_null("BootOrderRow_" + option) as HBoxContainer
		if row == null:
			continue
		panel.move_child(row, 2 + index)
		if row.get_child_count() > 0 and row.get_child(0) is Label:
			(row.get_child(0) as Label).text = "%02d" % (index + 1)
		var drag_handle := row.get_node_or_null("BootOrderDragHandle_" + option)
		if drag_handle != null:
			drag_handle.set("item_index", index)


func _show_step(step_index: int) -> void:
	current_step = clampi(step_index, 0, STEP_NAMES.size() - 1)
	heading_label.text = STEP_NAMES[current_step]
	selection_status_label.visible = current_step not in [1, 2]
	clock_enabled_toggle.visible = current_step == 1
	progress_label.text = "STEP %02d / %02d" % [current_step + 1, STEP_NAMES.size()]
	progress_bar.value = current_step + 1
	previous_button.disabled = current_step == 0
	next_button.text = "✓" if current_step == STEP_NAMES.size() - 1 else "›"
	selection_status_label.text = "NO ASSET SELECTED" if selected_asset_path.is_empty() else selected_asset_path.replace("res://", "")
	if _step_content_panels_built:
		for panel_value in _step_content_panels.values():
			var panel := panel_value as Control
			if is_instance_valid(panel):
				panel.visible = false
		content_column = _step_content_panels[current_step] as VBoxContainer
		content_column.visible = true
	_update_phone_preview_mode()

func _show_status_bar_style_controls() -> void:
	selected_status_bar_style_id = str(lock_screen_designer.call("get_status_bar_style_id"))
	for style in StatusBarAssetLibrary.get_styles():
		var style_id := str(style.get("id", ""))
		var style_button := content_column.get_node_or_null("StatusBarStyle_" + style_id) as Button
		if style_button == null:
			push_error("[OSWorksite] Missing authored status-bar preset button: " + style_id)
			continue
		style_button.set_meta("status_style_id", style_id)
		style_button.custom_minimum_size = Vector2(0.0, 48.0)
		style_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		style_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if not style_button.pressed.is_connected(_on_status_bar_style_selected.bind(style_id)):
			style_button.pressed.connect(_on_status_bar_style_selected.bind(style_id))
		_apply_standard_button_style(style_button)
		_update_status_bar_style_button(style_button)
func _on_status_bar_style_selected(style_id: String) -> void:
	if not lock_screen_designer.call("set_status_bar_style", style_id):
		return
	if is_instance_valid(home_screen_designer):
		home_screen_designer.call("set_status_bar_style", style_id)
	selected_status_bar_style_id = style_id
	for style in StatusBarAssetLibrary.get_styles():
		var button := find_child("StatusBarStyle_" + str(style.get("id", "")), true, false) as Button
		if button != null:
			_update_status_bar_style_button(button)
	selection_status_label.text = "STATUS BAR  ·  " + str(StatusBarAssetLibrary.get_style(style_id).get("name", style_id))

func _update_status_bar_style_button(style_button: Button) -> void:
	var fallback_id := style_button.name.trim_prefix("StatusBarStyle_")
	var style_id := str(style_button.get_meta("status_style_id", fallback_id))
	var style_name := str(StatusBarAssetLibrary.get_style(style_id).get("name", style_id))
	var selected := style_id == selected_status_bar_style_id
	style_button.text = style_name + ("     SELECTED" if selected else "")
	style_button.add_theme_stylebox_override("normal", _make_panel_style(Color("#30291F") if selected else PANEL, ACCENT if selected else Color("#6E5B42"), 1, 9))
	style_button.add_theme_color_override("font_color", TEXT if selected else MUTED)

func _show_boot_display_controls() -> void:
	var labels := {
		"logo": "Show Company Logo",
		"phone_name": "Show Phone Name",
		"phone_model": "Show Phone Model"
	}
	for option in boot_display_order:
		var row := find_child("BootOrderRow_" + option, true, false) as HBoxContainer
		var toggle := find_child("BootDisplayToggle_" + option, true, false) as Button
		if row == null or toggle == null:
			continue
		var enabled := _is_boot_display_enabled(option)
		toggle.set_pressed_no_signal(enabled)
		_style_boot_display_toggle(toggle, enabled, str(labels[option]))
	_refresh_boot_order_rows()

func _is_boot_display_enabled(option: String) -> bool:
	match option:
		"logo":
			return show_company_logo_on_boot
		"phone_name":
			return show_phone_name_on_boot
		"phone_model":
			return show_phone_model_on_boot
	return false

func _on_boot_order_drop(source_index: int, target_index: int) -> void:
	if source_index < 0 or source_index >= boot_display_order.size():
		return
	if target_index < 0 or target_index >= boot_display_order.size() or source_index == target_index:
		return
	var moved_option: String = boot_display_order.pop_at(source_index)
	boot_display_order.insert(target_index, moved_option)
	_refresh_boot_order_rows()

func _on_boot_display_toggled(enabled: bool, option: String, toggle: Button, label: String) -> void:
	_set_boot_display_option(option, enabled)
	if not enabled and not _has_enabled_boot_display():
		toggle.set_pressed_no_signal(true)
		enabled = true
		_set_boot_display_option(option, true)
	_style_boot_display_toggle(toggle, enabled, label)
	_update_phone_preview_mode()

func _set_boot_display_option(option: String, enabled: bool) -> void:
	match option:
		"logo":
			show_company_logo_on_boot = enabled
		"phone_name":
			show_phone_name_on_boot = enabled
		"phone_model":
			show_phone_model_on_boot = enabled

func _has_enabled_boot_display() -> bool:
	return show_company_logo_on_boot or show_phone_name_on_boot or show_phone_model_on_boot

func _style_boot_display_toggle(toggle: Button, enabled: bool, label: String) -> void:
	toggle.text = "%s     %s" % [label, "ON" if enabled else "OFF"]
	var fill := Color("#30291F") if enabled else PANEL
	var border := ACCENT if enabled else Color("#6E5B42")
	toggle.add_theme_stylebox_override("normal", _make_panel_style(fill, border, 1, 9))
	toggle.add_theme_stylebox_override("hover", _make_panel_style(Color("#40382D") if enabled else Color("#292B2D"), ACCENT, 1, 9))
	toggle.add_theme_stylebox_override("pressed", _make_panel_style(Color("#30291F"), ACCENT, 1, 9))
	toggle.add_theme_color_override("font_color", TEXT if enabled else MUTED)

func _style_clock_enable_toggle(toggle: Button, enabled: bool) -> void:
	toggle.text = "✓  ENABLE" if enabled else "□  ENABLE"
	var fill := Color("#30291F") if enabled else Color("#17191B")
	var border := ACCENT if enabled else Color("#62513D")
	toggle.add_theme_stylebox_override("normal", _make_panel_style(fill, border, 1, 8))
	toggle.add_theme_stylebox_override("hover", _make_panel_style(Color("#40382D"), ACCENT, 1, 8))
	toggle.add_theme_stylebox_override("pressed", _make_panel_style(Color("#30291F"), ACCENT, 1, 8))
	toggle.add_theme_color_override("font_color", TEXT if enabled else MUTED)
	toggle.add_theme_font_size_override("font_size", 12)

func _on_clock_enabled_toggled(enabled: bool) -> void:
	if not is_instance_valid(lock_screen_designer):
		return
	_style_clock_enable_toggle(clock_enabled_toggle, enabled)
	if not bool(lock_screen_designer.call("set_display_option", "clock", enabled)):
		clock_enabled_toggle.set_pressed_no_signal(not enabled)
		_style_clock_enable_toggle(clock_enabled_toggle, not enabled)


func _show_lock_screen_clock_controls() -> void:
	_refresh_clock_type_selector()
	_refresh_clock_style_selector()
	_refresh_clock_position_controls()

func _on_clock_position_mode_selected(mode: String) -> void:
	if not is_instance_valid(lock_screen_designer):
		return
	if not bool(lock_screen_designer.call("set_clock_position_mode", mode)):
		return
	_refresh_clock_position_controls()


func _refresh_clock_position_controls() -> void:
	if not is_instance_valid(clock_position_flex_button) or not is_instance_valid(clock_position_fixed_button) or not is_instance_valid(lock_screen_designer):
		return
	var selected_mode := str(lock_screen_designer.call("get_clock_position_mode"))
	var is_flex := selected_mode == "flex"
	clock_position_flex_button.disabled = is_flex
	clock_position_fixed_button.disabled = not is_flex
	clock_position_flex_button.add_theme_stylebox_override("normal", _make_panel_style(Color("#30291F") if is_flex else PANEL, ACCENT if is_flex else Color("#6E5B42"), 1, 9))
	clock_position_fixed_button.add_theme_stylebox_override("normal", _make_panel_style(PANEL if is_flex else Color("#30291F"), Color("#6E5B42") if is_flex else ACCENT, 1, 9))
	clock_position_description.text = "Drag the clock anywhere on the phone preview, then choose FIXED to lock its position." if is_flex else "The clock is fixed in place. Choose FLEX to reposition it on the phone preview."

func _refresh_clock_type_selector() -> void:
	if not is_instance_valid(clock_type_row) or not is_instance_valid(lock_screen_designer):
		return
	var selected_type := str(lock_screen_designer.call("get_clock_type"))
	if is_instance_valid(clock_type_value_label):
		clock_type_value_label.text = selected_type.to_upper()
	if is_instance_valid(clock_type_decrease_button):
		clock_type_decrease_button.disabled = selected_type == "analog"
	if is_instance_valid(clock_type_increase_button):
		clock_type_increase_button.disabled = selected_type == "digital"


func _select_lock_screen_clock_type(clock_type: String) -> void:
	if not is_instance_valid(lock_screen_designer):
		return
	if not bool(lock_screen_designer.call("set_clock_type", clock_type)):
		return
	_refresh_clock_type_selector()


func _on_clock_style_decrease_pressed() -> void:
	if not is_instance_valid(lock_screen_designer):
		return
	var previous_style := int(lock_screen_designer.call("get_clock_style_index")) - 1
	if previous_style < 1:
		return
	if bool(lock_screen_designer.call("set_clock_style_index", previous_style)):
		_refresh_clock_style_selector()


func _on_clock_style_increase_pressed() -> void:
	if not is_instance_valid(lock_screen_designer):
		return
	var next_style := int(lock_screen_designer.call("get_clock_style_index")) + 1
	if next_style > int(lock_screen_designer.call("get_clock_style_count")):
		return
	if bool(lock_screen_designer.call("set_clock_style_index", next_style)):
		_refresh_clock_style_selector()


func _refresh_clock_style_selector() -> void:
	if not is_instance_valid(clock_style_row) or not is_instance_valid(lock_screen_designer):
		return
	var selected_style := int(lock_screen_designer.call("get_clock_style_index"))
	var style_count := int(lock_screen_designer.call("get_clock_style_count"))
	if is_instance_valid(clock_style_value_label):
		clock_style_value_label.text = "STYLE %02d" % selected_style
		var active_clock_type := str(lock_screen_designer.call("get_clock_type"))
		if active_clock_type == "digital":
			var style_name := str(lock_screen_designer.call("get_clock_style_name"))
			clock_style_value_label.tooltip_text = "XMorph digital face: " + style_name
		else:
			clock_style_value_label.tooltip_text = "Analog clock artwork %02d" % selected_style
	if is_instance_valid(clock_style_decrease_button):
		clock_style_decrease_button.disabled = selected_style <= 1
	if is_instance_valid(clock_style_increase_button):
		clock_style_increase_button.disabled = selected_style >= style_count


func _show_lock_screen_designer_controls() -> void:
	if int(lock_screen_designer.call("get_generation_count")) == 0:
		_generate_lock_screen_design()
	else:
		_update_lock_screen_status(lock_screen_designer.call("get_last_design"))

	var display_options := ["notification", "shortcut", "details", "widget", "unlock"]
	for option in display_options:
		var toggle := find_child("LockScreenOption_" + option, true, false) as CheckBox
		if toggle != null:
			toggle.set_pressed_no_signal(bool(lock_screen_designer.call("get_display_option", option)))

func _on_lock_screen_display_toggled(enabled: bool, option: String, toggle: CheckBox) -> void:
	if not bool(lock_screen_designer.call("set_display_option", option, enabled)):
		toggle.set_pressed_no_signal(not enabled)


func _generate_lock_screen_design() -> void:
	if not is_instance_valid(lock_screen_designer):
		return
	var generated: Dictionary = lock_screen_designer.call("generate_new_design")
	if generated.is_empty():
		selection_status_label.text = "DESIGN VALIDATION FAILED — GENERATE AGAIN"
		return
	_update_lock_screen_status(generated)
	_configure_home_screen()
	_update_phone_preview_mode()


func _update_lock_screen_status(generated: Dictionary) -> void:
	var generation := int(lock_screen_designer.call("get_generation_count"))
	var layout_name := str(generated.get("layout_name", "AUTONOMOUS"))
	var wallpaper_number := int(generated.get("wallpaper_index", 0))
	var wallpaper_total := int(lock_screen_designer.call("get_available_wallpaper_count"))
	selection_status_label.text = "DESIGN %03d  •  %s\nWALLPAPER %02d / %02d" % [
		generation,
		layout_name,
		wallpaper_number,
		wallpaper_total
	]

func _configure_home_screen() -> void:
	if not is_instance_valid(home_screen_designer) or not is_instance_valid(lock_screen_designer):
		return
	var design: Dictionary = lock_screen_designer.call("get_last_design")
	if design.is_empty():
		return
	home_screen_designer.call("configure", design, str(lock_screen_designer.call("get_status_bar_style_id")))


func _on_pin_unlocked() -> void:
	if not screen_powered or not boot_sequence_complete:
		return
	_home_screen_unlocked = true
	lock_screen_designer.visible = false
	lock_screen_designer.call("hide_pin_entry")
	home_screen_designer.visible = true
	_update_phone_preview_mode()


func _update_phone_preview_mode() -> void:
	if not is_instance_valid(lock_screen_designer):
		return
	if not screen_powered:
		lock_screen_designer.call("hide_pin_entry")
		lock_screen_designer.visible = false
		if is_instance_valid(home_screen_designer):
			home_screen_designer.visible = false
		return
	if not boot_sequence_complete:
		lock_screen_designer.call("hide_pin_entry")
		lock_screen_designer.visible = false
		if is_instance_valid(home_screen_designer):
			home_screen_designer.visible = false
		return
	company_logo_preview.visible = false
	phone_name_label.visible = false
	phone_model_label.visible = false
	var has_lock_screen := int(lock_screen_designer.call("get_generation_count")) > 0
	lock_screen_designer.visible = has_lock_screen and not _home_screen_unlocked
	if is_instance_valid(home_screen_designer):
		if _home_screen_unlocked:
			if not bool(home_screen_designer.call("get_loaded_app_count") > 0):
				_configure_home_screen()
			home_screen_designer.visible = true
		else:
			home_screen_designer.visible = false

func _show_asset_browser_batched(step_index: int, progress_start: float, progress_end: float) -> void:
	if step_index == 5:
		_show_procedural_wallpaper_browser()
		_emit_setup_progress("Connecting procedural wallpaper gallery", progress_end)
		await get_tree().process_frame
		return
	var path := str(STEP_ASSET_PATHS.get(step_index, ""))
	var path_label := content_column.get_node_or_null("AssetPathLabel") as Label
	if path_label == null:
		push_error("[OSWorksite] Missing authored AssetPathLabel for step %02d." % (step_index + 1))
		return
	path_label.text = path.replace("res://", "")

	var files: Array[String] = []
	var cached_files: Variant = _asset_file_cache.get(step_index, null)
	if cached_files is Array:
		for cached_path in cached_files:
			files.append(str(cached_path))
	else:
		await _collect_files_batched(path, files, STEP_NAMES[step_index].to_lower())
		files.sort()

	if files.is_empty():
		_add_note("No collected files are present in this category yet. This category is ready for its assets.")
		_emit_setup_progress("Connecting OS worksite step data", progress_end)
		await get_tree().process_frame
		return

	var total_files := files.size()
	for file_index in range(total_files):
		var file_path := files[file_index]
		var item := _make_button(file_path.trim_prefix(path + "/"))
		item.name = "AssetEntry_%04d" % file_index
		item.custom_minimum_size.y = 48
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.pressed.connect(_select_asset.bind(file_path))
		content_column.add_child(item)
		if (file_index + 1) % 16 == 0 or file_index + 1 == total_files:
			var ratio := float(file_index + 1) / float(total_files)
			_emit_setup_progress("Connecting OS worksite step data", lerpf(progress_start, progress_end, ratio))
			await get_tree().process_frame

func _show_procedural_wallpaper_browser() -> void:
	var grid := content_column.get_node_or_null("ProceduralWallpaperGrid") as GridContainer
	if grid == null:
		push_error("[OSWorksite] Missing authored ProceduralWallpaperGrid.")
		return
	for preset in ProceduralWallpaperLibrary.get_wallpapers():
		var wallpaper_id := str(preset.get("id", ""))
		var tile := Button.new()
		tile.name = "WallpaperPreset_" + wallpaper_id.trim_prefix("procwall://")
		tile.custom_minimum_size = Vector2(0.0, 142.0)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.focus_mode = Control.FOCUS_NONE
		tile.clip_contents = true
		tile.add_theme_stylebox_override("normal", _make_panel_style(Color("#202325"), Color("#74634C"), 1, 10))
		tile.add_theme_stylebox_override("hover", _make_panel_style(Color("#30291F"), ACCENT, 2, 10))
		tile.add_theme_stylebox_override("pressed", _make_panel_style(Color("#17191B"), ACCENT, 2, 10))
		var preview := ProceduralWallpaperLibrary.create_wallpaper_control(wallpaper_id, 0, "WallpaperArtworkPreview")
		preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		preview.offset_left = 3.0
		preview.offset_top = 3.0
		preview.offset_right = -3.0
		preview.offset_bottom = -3.0
		tile.add_child(preview)
		var shade := ColorRect.new()
		shade.color = Color(0.015, 0.02, 0.035, 0.58)
		shade.anchor_top = 0.72
		shade.anchor_right = 1.0
		shade.anchor_bottom = 1.0
		shade.offset_left = 3.0
		shade.offset_right = -3.0
		shade.offset_bottom = -3.0
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(shade)
		var label := Label.new()
		label.name = "WallpaperPresetName"
		label.text = str(preset.get("name", "ARTWORK"))
		label.anchor_top = 0.72
		label.anchor_right = 1.0
		label.anchor_bottom = 1.0
		label.offset_left = 7.0
		label.offset_top = 2.0
		label.offset_right = -7.0
		label.offset_bottom = -5.0
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 12)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(label)
		tile.pressed.connect(_select_asset.bind(wallpaper_id))
		grid.add_child(tile)

func _collect_files_batched(folder_path: String, output: Array[String], category_name: String) -> void:
	var pending_directories: Array[String] = [folder_path]
	var processed_entries := 0
	var reported_batches := 0
	while not pending_directories.is_empty():
		var current_folder: String = pending_directories.pop_back()
		var directory := DirAccess.open(current_folder)
		if directory == null:
			continue
		directory.list_dir_begin()
		var entry := directory.get_next()
		while not entry.is_empty():
			if entry != "." and entry != "..":
				var full_path: String = current_folder.path_join(entry)
				if directory.current_is_dir():
					pending_directories.append(full_path)
				else:
					output.append(full_path)
			processed_entries += 1
			if processed_entries % 48 == 0:
				reported_batches += 1
				_emit_setup_progress(
					"Indexing %s assets" % category_name,
					minf(95.0, float(reported_batches) * 2.5)
				)
				await get_tree().process_frame
			entry = directory.get_next()
		directory.list_dir_end()
	_emit_setup_progress("Indexing %s assets" % category_name, 100.0)
	await get_tree().process_frame


func _collect_files(folder_path: String, output: Array[String]) -> void:
	var directory := DirAccess.open(folder_path)
	if directory == null:
		return
	directory.list_dir_begin()
	var entry := directory.get_next()
	while not entry.is_empty():
		if entry != "." and entry != "..":
			var full_path := folder_path.path_join(entry)
			if directory.current_is_dir():
				_collect_files(full_path, output)
			else:
				output.append(full_path)
		entry = directory.get_next()
	directory.list_dir_end()

func _select_asset(path: String) -> void:
	selected_asset_path = path
	if current_step == 5 and is_instance_valid(lock_screen_designer):
		var wallpaper_id := ProceduralWallpaperLibrary.resolve_wallpaper_id(path)
		if not bool(lock_screen_designer.call("set_wallpaper", wallpaper_id)):
			selection_status_label.text = "WALLPAPER COULD NOT BE APPLIED"
			return
		if is_instance_valid(home_screen_designer):
			home_screen_designer.call("set_wallpaper", wallpaper_id)
		selected_asset_path = wallpaper_id
		selection_status_label.text = "WALLPAPER SELECTED  •  " + ProceduralWallpaperLibrary.get_wallpaper_name(wallpaper_id)
		return
	selection_status_label.text = path.replace("res://", "")

func set_company_logo_texture(texture: Texture2D) -> void:
	company_logo_texture = texture
	if is_instance_valid(company_logo_preview):
		company_logo_preview.texture = texture

func _on_power_pressed() -> void:
	boot_sequence_id += 1
	if screen_powered:
		if is_instance_valid(lock_screen_designer):
			lock_screen_designer.call("hide_pin_entry")
		_phone_pointer_active = false
		_phone_pointer_pin_mode = false
		_phone_pointer_home_mode = false
		_home_screen_unlocked = false
		if is_instance_valid(home_screen_designer):
			home_screen_designer.visible = false
		screen_powered = false
		boot_sequence_complete = false
		lock_screen_designer.visible = false
		company_logo_preview.visible = false
		phone_name_label.visible = false
		phone_model_label.visible = false
		phone_screen.color = Color("#000000")
		return

	_home_screen_unlocked = false
	if is_instance_valid(home_screen_designer):
		home_screen_designer.visible = false
	screen_powered = true
	boot_sequence_complete = false
	lock_screen_designer.visible = false
	phone_screen.color = Color("#050607")
	company_logo_preview.visible = false
	phone_name_label.visible = false
	phone_model_label.visible = false
	_show_phone_boot_sequence(boot_sequence_id)

func get_boot_sequence_duration_seconds() -> float:
	return 10.0

func _get_boot_presentation_plan() -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	var enabled_options: Array[String] = []
	for option in boot_display_order:
		if _is_boot_display_enabled(option):
			enabled_options.append(option)
	if enabled_options.is_empty():
		return plan

	var stage_duration := get_boot_sequence_duration_seconds() / float(enabled_options.size())
	for option in enabled_options:
		plan.append({"kind": option, "duration": stage_duration})
	return plan

func _show_phone_boot_sequence(sequence_id: int, duration_scale: float = 1.0) -> void:
	for stage in _get_boot_presentation_plan():
		if not _is_boot_sequence_active(sequence_id):
			return
		var stage_kind := str(stage.get("kind", "logo"))
		company_logo_preview.visible = stage_kind == "logo"
		phone_name_label.visible = stage_kind == "phone_name"
		phone_model_label.visible = stage_kind == "phone_model"
		await get_tree().create_timer(float(stage.get("duration", 10.0)) * duration_scale, true, false, true).timeout
		if not _is_boot_sequence_active(sequence_id):
			return

	company_logo_preview.visible = false
	phone_name_label.visible = false
	phone_model_label.visible = false
	boot_sequence_complete = true
	_update_phone_preview_mode()

func _is_boot_sequence_active(sequence_id: int) -> bool:
	return screen_powered and sequence_id == boot_sequence_id

func _add_note(message: String) -> void:
	var note := _make_label(message, 11, MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content_column.add_child(note)

func _previous_step() -> void:
	if current_step > 0:
		_show_step(current_step - 1)

func _next_step() -> void:
	if current_step < STEP_NAMES.size() - 1:
		_show_step(current_step + 1)
	else:
		back_requested.emit()

func _make_label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _apply_boot_font_weight(label: Label, weight: int) -> void:
	var base_font := label.get_theme_font("font")
	if base_font == null:
		return
	var weighted_font := FontVariation.new()
	weighted_font.base_font = base_font
	weighted_font.variation_opentype = {"wght": weight}
	label.add_theme_font_override("font", weighted_font)

func _make_panel_style(fill: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func _make_button(value: String) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size = Vector2(0, 48)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_stylebox_override("normal", _make_panel_style(PANEL, Color("#6E5B42"), 1, 9))
	button.add_theme_stylebox_override("hover", _make_panel_style(Color("#30291F"), ACCENT, 1, 9))
	button.add_theme_stylebox_override("pressed", _make_panel_style(Color("#211B14"), ACCENT, 1, 9))
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_hover_color", Color("#F2EDE4"))
	return button

