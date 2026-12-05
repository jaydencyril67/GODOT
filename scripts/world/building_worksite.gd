extends CanvasLayer

signal back_requested
signal create_building_requested(configuration: Dictionary)

const TEXT_MAIN := Color("#EEE9DF")
const TEXT_MUTED := Color("#AAA49A")
const ACCENT := Color("#C58A3A")

var screen_root: Control
var frame_container: MarginContainer
var page_root: VBoxContainer
var top_bar: GridContainer
var back_button: Button
var title_label: Label
var create_building_button: Button
var workspace: Control
var configuration_stack: VBoxContainer
var floor_count_button: Button
var floor_selection_row: HBoxContainer
var floor_selection_title: Label
var rooms_per_floor_button: Button
var rooms_selection_row: HBoxContainer
var rooms_selection_title: Label
var door_type_button: Button
var door_type_selection_row: HBoxContainer
var door_type_selection_title: Label
var confirm_modal: CanvasLayer
var selected_floor_count := 10
var floor_selection_draft := 10
var selected_rooms_per_floor := 12
var rooms_selection_draft := 12
var selected_door_type := "Push/Pull"
var door_type_selection_draft := "Push/Pull"
var ui_scale := 1.0
var creation_pending := false


func configure(
	alert_modal: CanvasLayer,
	initial_floor_count: int,
	initial_rooms_per_floor: int = 12,
	initial_door_type: String = "Push/Pull"
) -> void:
	confirm_modal = alert_modal
	selected_floor_count = clampi(initial_floor_count, 1, 30)
	floor_selection_draft = selected_floor_count
	selected_rooms_per_floor = clampi(initial_rooms_per_floor, 2, 12)
	rooms_selection_draft = selected_rooms_per_floor
	selected_door_type = _normalise_door_type(initial_door_type)
	door_type_selection_draft = selected_door_type


func _ready() -> void:
	layer = 40
	set_meta("building_worksite_empty_state", false)
	set_meta("configuration_controls_added", true)
	set_meta("floor_count_configuration_available", true)
	set_meta("door_type_configuration_available", true)
	ui_scale = _calculate_ui_scale()
	_build_shell()
	_build_configuration_controls()
	_apply_shell_layout()
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	_update_floor_count_display()


func _calculate_ui_scale() -> float:
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return 1.0
	return clampf(minf(viewport_size.x / 1152.0, viewport_size.y / 648.0), 0.68, 1.0)


func _is_narrow_layout() -> bool:
	var viewport_size := get_viewport().get_visible_rect().size
	return viewport_size.x < viewport_size.y * 1.25


func _scaled(value: float) -> float:
	return maxf(1.0, value * ui_scale)


func _scaled_font(value: int) -> int:
	return maxi(9, roundi(float(value) * ui_scale))


func _format_floor_count(value: int) -> String:
	return "1 FLOOR" if value == 1 else "%d FLOORS" % value


func _format_rooms_per_floor(value: int) -> String:
	return "1 ROOM" if value == 1 else "%d ROOMS" % value


func _normalise_door_type(value: String) -> String:
	return "Sliding" if value == "Sliding" else "Push/Pull"


func _build_shell() -> void:
	screen_root = Control.new()
	screen_root.name = "BuildingWorksiteScreen"
	screen_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(screen_root)

	var background := ColorRect.new()
	background.name = "BuildingWorksiteBackground"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = Color("#111315")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_root.add_child(background)

	var atmosphere := ColorRect.new()
	atmosphere.name = "BuildingWorksiteAtmosphere"
	atmosphere.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	atmosphere.color = Color(0.075, 0.065, 0.052, 0.28)
	atmosphere.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_root.add_child(atmosphere)

	frame_container = MarginContainer.new()
	frame_container.name = "BuildingWorksiteFrame"
	frame_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_root.add_child(frame_container)

	page_root = VBoxContainer.new()
	page_root.name = "BuildingWorksitePage"
	page_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame_container.add_child(page_root)

	top_bar = GridContainer.new()
	top_bar.name = "BuildingWorksiteTopBar"
	top_bar.columns = 3
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top_bar.add_theme_constant_override("h_separation", roundi(_scaled(18.0)))
	top_bar.add_theme_constant_override("v_separation", roundi(_scaled(8.0)))
	page_root.add_child(top_bar)

	back_button = _button("‹  BACK", false, TEXT_MUTED)
	back_button.name = "BuildingWorksiteBackButton"
	back_button.custom_minimum_size = Vector2(_scaled(116.0), _scaled(48.0))
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_button.pressed.connect(func(): back_requested.emit())
	top_bar.add_child(back_button)

	var title_stack := VBoxContainer.new()
	title_stack.name = "BuildingWorksiteTitleStack"
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	title_stack.add_theme_constant_override("separation", 1)
	top_bar.add_child(title_stack)

	title_label = Label.new()
	title_label.name = "BuildingWorksiteTitle"
	title_label.text = "BUILDING WORKSITE"
	title_label.add_theme_font_size_override("font_size", _scaled_font(20))
	title_label.add_theme_color_override("font_color", TEXT_MAIN)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.add_child(title_label)

	create_building_button = _button("CREATE BUILDING", true, ACCENT)
	create_building_button.name = "CreateBuildingButton"
	create_building_button.custom_minimum_size = Vector2(_scaled(170.0), _scaled(48.0))
	create_building_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	create_building_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	create_building_button.set_meta("creates_test_factory_preview", true)
	create_building_button.pressed.connect(_on_create_building_pressed)
	top_bar.add_child(create_building_button)

	var separator := ColorRect.new()
	separator.name = "BuildingWorksiteHeaderSeparator"
	separator.color = Color("#3B3832")
	separator.custom_minimum_size.y = 1.0
	separator.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_root.add_child(separator)

	workspace = Control.new()
	workspace.name = "BuildingWorksiteWorkspace"
	workspace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	workspace.set_meta("configuration_controls_added", true)
	page_root.add_child(workspace)


func _build_configuration_controls() -> void:
	var placement := CenterContainer.new()
	placement.name = "BuildingConfigurationControls"
	placement.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	placement.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	placement.size_flags_vertical = Control.SIZE_EXPAND_FILL
	placement.set_meta("compact_component_stack", true)
	workspace.add_child(placement)

	configuration_stack = VBoxContainer.new()
	configuration_stack.name = "BuildingConfigurationStack"
	configuration_stack.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	configuration_stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	configuration_stack.add_theme_constant_override("separation", roundi(_scaled(14.0)))
	placement.add_child(configuration_stack)

	floor_selection_row = _create_configuration_row(
		"BuildingFloorCountRow", "BuildingFloorCountTitle", "NUMBER OF FLOORS",
		"BuildingFloorCountButton", "10 FLOORS", _open_floor_count_picker
	)
	configuration_stack.add_child(floor_selection_row)
	floor_selection_title = floor_selection_row.get_node("BuildingFloorCountTitle") as Label
	floor_count_button = floor_selection_row.get_node("BuildingFloorCountButton") as Button

	rooms_selection_row = _create_configuration_row(
		"BuildingRoomsPerFloorRow", "BuildingRoomsPerFloorTitle", "ROOMS PER FLOOR",
		"BuildingRoomsPerFloorButton", "12 ROOMS", _open_rooms_per_floor_picker
	)
	configuration_stack.add_child(rooms_selection_row)
	rooms_selection_title = rooms_selection_row.get_node("BuildingRoomsPerFloorTitle") as Label
	rooms_per_floor_button = rooms_selection_row.get_node("BuildingRoomsPerFloorButton") as Button

	door_type_selection_row = _create_configuration_row(
		"BuildingDoorTypeRow", "BuildingDoorTypeTitle", "DOOR TYPE",
		"BuildingDoorTypeButton", selected_door_type.to_upper(), _open_door_type_picker
	)
	configuration_stack.add_child(door_type_selection_row)
	door_type_selection_title = door_type_selection_row.get_node("BuildingDoorTypeTitle") as Label
	door_type_button = door_type_selection_row.get_node("BuildingDoorTypeButton") as Button


func _create_configuration_row(
	row_name: String,
	title_name: String,
	title_text: String,
	button_name: String,
	button_text: String,
	open_picker: Callable
) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = row_name
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_theme_constant_override("separation", roundi(_scaled(12.0)))
	row.set_meta("single_setting_component", true)

	var title := Label.new()
	title.name = title_name
	title.text = title_text
	title.custom_minimum_size.x = _scaled(138.0)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _scaled_font(14))
	title.add_theme_color_override("font_color", TEXT_MUTED)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(title)

	var selector := _button(button_text, false, ACCENT)
	selector.name = button_name
	selector.custom_minimum_size = Vector2(_scaled(132.0), _scaled(46.0))
	selector.pressed.connect(open_picker)
	row.add_child(selector)
	return row


func _apply_shell_layout() -> void:
	var narrow := _is_narrow_layout()
	if is_instance_valid(frame_container):
		var horizontal_margin := roundi(_scaled(12.0 if narrow else 22.0))
		var vertical_margin := roundi(_scaled(10.0 if narrow else 16.0))
		frame_container.add_theme_constant_override("margin_left", horizontal_margin)
		frame_container.add_theme_constant_override("margin_right", horizontal_margin)
		frame_container.add_theme_constant_override("margin_top", vertical_margin)
		frame_container.add_theme_constant_override("margin_bottom", vertical_margin)
	if is_instance_valid(top_bar):
		top_bar.columns = 1 if narrow else 3
		top_bar.add_theme_constant_override("h_separation", roundi(_scaled(7.0 if narrow else 18.0)))
		top_bar.add_theme_constant_override("v_separation", roundi(_scaled(8.0)))
	if is_instance_valid(back_button):
		back_button.custom_minimum_size = Vector2(_scaled(104.0 if narrow else 116.0), _scaled(46.0 if narrow else 48.0))
	if is_instance_valid(title_label):
		title_label.add_theme_font_size_override("font_size", _scaled_font(18 if narrow else 20))
	if is_instance_valid(create_building_button):
		create_building_button.custom_minimum_size = Vector2(_scaled(142.0 if narrow else 170.0), _scaled(46.0 if narrow else 48.0))
	for selector in [floor_count_button, rooms_per_floor_button, door_type_button]:
		if is_instance_valid(selector):
			selector.custom_minimum_size = Vector2(_scaled(132.0), _scaled(46.0))
	for row in [floor_selection_row, rooms_selection_row, door_type_selection_row]:
		if is_instance_valid(row):
			row.add_theme_constant_override("separation", roundi(_scaled(10.0 if narrow else 12.0)))
	for label_control in [floor_selection_title, rooms_selection_title, door_type_selection_title]:
		if is_instance_valid(label_control):
			label_control.add_theme_font_size_override("font_size", _scaled_font(13 if narrow else 14))
			label_control.custom_minimum_size.x = _scaled(126.0 if narrow else 138.0)
	if is_instance_valid(configuration_stack):
		configuration_stack.add_theme_constant_override("separation", roundi(_scaled(12.0 if narrow else 14.0)))
	if is_instance_valid(page_root):
		page_root.add_theme_constant_override("separation", roundi(_scaled(10.0)))


func _on_viewport_size_changed() -> void:
	ui_scale = _calculate_ui_scale()
	_apply_shell_layout()


func _button(value: String, primary: bool, accent: Color) -> Button:
	var button := Button.new()
	button.text = value
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", _scaled_font(17))
	button.add_theme_color_override("font_color", TEXT_MAIN)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#805821") if primary else Color("#202326")
	normal.border_color = accent
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(8)
	normal.content_margin_left = roundi(_scaled(14.0))
	normal.content_margin_right = roundi(_scaled(14.0))
	normal.content_margin_top = roundi(_scaled(9.0))
	normal.content_margin_bottom = roundi(_scaled(9.0))
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#956A2E") if primary else Color("#2A2E30")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	return button


func _open_floor_count_picker() -> void:
	_open_numeric_picker("BuildingFloorCount", "NUMBER OF FLOORS",
		selected_floor_count, 1, 30)


func _open_rooms_per_floor_picker() -> void:
	_open_numeric_picker("BuildingRoomsPerFloor", "ROOMS PER FLOOR",
		selected_rooms_per_floor, 2, 12)


func _open_numeric_picker(
	component_id: String,
	prompt_title: String,
	current_selection: int,
	minimum_value: int,
	maximum_value: int
) -> void:
	if not is_instance_valid(confirm_modal):
		var existing_modal := get_tree().root.find_child("DigitalWorld_Confirm_Modal", true, false) as CanvasLayer
		if is_instance_valid(existing_modal):
			confirm_modal = existing_modal
	if not is_instance_valid(confirm_modal):
		return

	if component_id == "BuildingFloorCount":
		floor_selection_draft = current_selection
	else:
		rooms_selection_draft = current_selection

	var picker_content := VBoxContainer.new()
	picker_content.name = component_id + "PickerContent"
	picker_content.add_theme_constant_override("separation", roundi(_scaled(10.0)))

	var current_value := Label.new()
	current_value.name = component_id + "PickerCurrentValue"
	current_value.text = "SELECTED: %s" % _format_component_value(component_id, current_selection)
	current_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	current_value.add_theme_font_size_override("font_size", _scaled_font(14))
	current_value.add_theme_color_override("font_color", TEXT_MUTED)
	picker_content.add_child(current_value)

	picker_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picker_content.add_theme_constant_override("separation", roundi(_scaled(12.0)))
	current_value.add_theme_font_size_override("font_size", _scaled_font(18))
	current_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var option_grid := GridContainer.new()
	option_grid.name = component_id + "Grid"
	var viewport_width := get_viewport().get_visible_rect().size.x
	option_grid.columns = 6 if viewport_width >= 560.0 else 5
	option_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	option_grid.add_theme_constant_override("h_separation", roundi(_scaled(10.0)))
	option_grid.add_theme_constant_override("v_separation", roundi(_scaled(10.0)))
	picker_content.add_child(option_grid)

	for option_value in range(minimum_value, maximum_value + 1):
		var option_button := Button.new()
		option_button.name = component_id + "Option_%03d" % option_value
		option_button.text = str(option_value)
		option_button.set_meta("selection_value", option_value)
		if component_id == "BuildingFloorCount":
			option_button.set_meta("floor_value", option_value)
		else:
			option_button.set_meta("rooms_value", option_value)
		option_button.custom_minimum_size = Vector2(_scaled(54.0), _scaled(48.0))
		option_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option_button.size_flags_vertical = Control.SIZE_EXPAND_FILL
		option_button.focus_mode = Control.FOCUS_NONE
		option_button.add_theme_font_size_override("font_size", _scaled_font(14))
		option_button.add_theme_color_override("font_color", TEXT_MAIN)
		option_button.add_theme_color_override("font_hover_color", Color.WHITE)
		_style_floor_option(option_button, option_value == current_selection)
		option_button.pressed.connect(_on_numeric_option_pressed.bind(
			option_value, current_value, option_grid, component_id
		))
		option_grid.add_child(option_button)

	var action := Callable(self, "_apply_floor_count_selection")
	if component_id == "BuildingRoomsPerFloor":
		action = Callable(self, "_apply_rooms_per_floor_selection")
	confirm_modal.call("show_fullscreen_custom_prompt", prompt_title,
		picker_content, "APPLY", action)


func _open_door_type_picker() -> void:
	if not is_instance_valid(confirm_modal):
		confirm_modal = get_tree().root.find_child("DigitalWorld_Confirm_Modal", true, false) as CanvasLayer
	if not is_instance_valid(confirm_modal):
		return

	door_type_selection_draft = selected_door_type
	var picker_content := VBoxContainer.new()
	picker_content.name = "BuildingDoorTypePickerContent"
	picker_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picker_content.add_theme_constant_override("separation", roundi(_scaled(18.0)))

	var current_value := Label.new()
	current_value.name = "BuildingDoorTypePickerCurrentValue"
	current_value.text = "SELECTED: " + door_type_selection_draft.to_upper()
	current_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	current_value.add_theme_font_size_override("font_size", _scaled_font(18))
	current_value.add_theme_color_override("font_color", TEXT_MUTED)
	picker_content.add_child(current_value)

	var option_grid := GridContainer.new()
	option_grid.name = "BuildingDoorTypeGrid"
	option_grid.columns = 2
	option_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	option_grid.add_theme_constant_override("h_separation", roundi(_scaled(14.0)))
	option_grid.add_theme_constant_override("v_separation", roundi(_scaled(14.0)))
	picker_content.add_child(option_grid)

	for door_type in ["Sliding", "Push/Pull"]:
		var option_button := Button.new()
		option_button.name = "BuildingDoorTypeOption_" + ("Sliding" if door_type == "Sliding" else "PushPull")
		option_button.text = door_type.to_upper()
		option_button.set_meta("door_type_value", door_type)
		option_button.custom_minimum_size = Vector2(_scaled(120.0), _scaled(82.0))
		option_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option_button.size_flags_vertical = Control.SIZE_EXPAND_FILL
		option_button.focus_mode = Control.FOCUS_NONE
		option_button.add_theme_font_size_override("font_size", _scaled_font(17))
		option_button.add_theme_color_override("font_color", TEXT_MAIN)
		option_button.add_theme_color_override("font_hover_color", Color.WHITE)
		_style_floor_option(option_button, door_type == door_type_selection_draft)
		option_button.pressed.connect(_on_door_type_option_pressed.bind(
			door_type, current_value, option_grid
		))
		option_grid.add_child(option_button)

	confirm_modal.call("show_fullscreen_custom_prompt", "DOOR TYPE",
		picker_content, "APPLY", Callable(self, "_apply_door_type_selection"))


func _on_door_type_option_pressed(
	door_type: String,
	current_value: Label,
	option_grid: GridContainer
) -> void:
	door_type_selection_draft = _normalise_door_type(door_type)
	current_value.text = "SELECTED: " + door_type_selection_draft.to_upper()
	for child in option_grid.get_children():
		var option_button := child as Button
		if is_instance_valid(option_button):
			_style_floor_option(
				option_button,
				str(option_button.get_meta("door_type_value", "")) == door_type_selection_draft
			)


func _apply_door_type_selection() -> void:
	selected_door_type = _normalise_door_type(door_type_selection_draft)
	_update_floor_count_display()


func _format_component_value(component_id: String, value: int) -> String:
	if component_id == "BuildingFloorCount":
		return _format_floor_count(value)
	return _format_rooms_per_floor(value)


func _style_floor_option(option_button: Button, selected: bool) -> void:
	option_button.set_meta("selected_floor_option", selected)
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#805821") if selected else Color("#202326")
		style.border_color = ACCENT if selected else Color("#49443B")
		if state == "hover":
			style.bg_color = Color("#956A2E") if selected else Color("#2A2E30")
		elif state == "pressed":
			style.bg_color = Color("#6D4A20") if selected else Color("#191C1E")
		style.set_border_width_all(1 if not selected else 2)
		style.set_corner_radius_all(7)
		style.content_margin_left = 0
		style.content_margin_right = 0
		style.content_margin_top = 0
		style.content_margin_bottom = 0
		option_button.add_theme_stylebox_override(state, style)


func _on_numeric_option_pressed(
	option_value: int,
	current_value: Label,
	option_grid: GridContainer,
	component_id: String
) -> void:
	if component_id == "BuildingFloorCount":
		floor_selection_draft = clampi(option_value, 1, 30)
		current_value.text = "SELECTED: %s" % _format_floor_count(floor_selection_draft)
	else:
		rooms_selection_draft = clampi(option_value, 2, 12)
		current_value.text = "SELECTED: %s" % _format_rooms_per_floor(rooms_selection_draft)
	if is_instance_valid(option_grid):
		for child in option_grid.get_children():
			var option_button := child as Button
			if not is_instance_valid(option_button):
				continue
			var option_value_in_grid := int(option_button.get_meta("selection_value", 0))
			_style_floor_option(option_button, option_value_in_grid == option_value)


func _apply_floor_count_selection() -> void:
	selected_floor_count = clampi(floor_selection_draft, 1, 30)
	_update_floor_count_display()


func _apply_rooms_per_floor_selection() -> void:
	selected_rooms_per_floor = clampi(rooms_selection_draft, 2, 12)
	_update_floor_count_display()


func _update_floor_count_display() -> void:
	if is_instance_valid(floor_count_button):
		floor_count_button.text = _format_floor_count(selected_floor_count)
	if is_instance_valid(rooms_per_floor_button):
		rooms_per_floor_button.text = _format_rooms_per_floor(selected_rooms_per_floor)
	if is_instance_valid(door_type_button):
		door_type_button.text = selected_door_type.to_upper()
	set_meta("selected_floor_count", selected_floor_count)
	set_meta("selected_rooms_per_floor", selected_rooms_per_floor)
	set_meta("selected_door_type", selected_door_type)


func _on_create_building_pressed() -> void:
	if creation_pending:
		return
	creation_pending = true
	create_building_button.disabled = true
	create_building_requested.emit({
		"floor_count": selected_floor_count,
		"rooms_per_floor": selected_rooms_per_floor,
		"door_type": selected_door_type
	})


func set_creation_pending(is_pending: bool) -> void:
	creation_pending = is_pending
	if is_instance_valid(create_building_button):
		create_building_button.disabled = is_pending
