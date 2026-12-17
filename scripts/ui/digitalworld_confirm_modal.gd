extends CanvasLayer

var _pending_action: Callable
var _pending_cancel_action: Callable
var _keep_open_on_confirm := false
var _root: Control
var _shade: ColorRect
var _content: VBoxContainer
var _title: Label
var _message: Label
var _confirm_button: Button
var _cancel_button: Button
var _actions: BoxContainer
var _custom_content: Control
var _picker_overlay: Control
var _full_screen_prompt: Control


func _ready() -> void:
	layer = 100
	_build_modal()
	hide()


func show_confirmation(title_text: String, message_text: String, action_text: String, action: Callable) -> void:
	_clear_custom_content()
	_pending_action = action
	_pending_cancel_action = Callable()
	_keep_open_on_confirm = false
	_title.text = title_text.to_upper()
	_message.text = message_text
	_confirm_button.text = action_text.to_upper()
	_cancel_button.text = "CANCEL"
	_cancel_button.show()
	_configure_action_buttons()
	_open_overlay()


func show_action_prompt(title_text: String, message_text: String, action_text: String, action: Callable) -> void:
	_clear_custom_content()
	_pending_action = action
	_pending_cancel_action = Callable()
	_keep_open_on_confirm = false
	_title.text = title_text.to_upper()
	_message.text = message_text
	_confirm_button.text = action_text.to_upper()
	_cancel_button.text = "CLOSE"
	_cancel_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cancel_button.custom_minimum_size.x = 0
	_confirm_button.custom_minimum_size.x = 0
	_cancel_button.show()
	_configure_action_buttons()
	_open_overlay()


func show_status_prompt(title_text: String, message_text: String, custom_content: Control = null) -> void:
	_clear_custom_content()
	_pending_action = Callable()
	_pending_cancel_action = Callable()
	_keep_open_on_confirm = false
	_title.text = title_text.to_upper()
	_message.text = message_text
	if is_instance_valid(custom_content):
		_custom_content = custom_content
		_content.add_child(_custom_content)
		_content.move_child(_custom_content, _actions.get_index())
	_actions.hide()
	_open_overlay()


func show_notice(title_text: String, message_text: String) -> void:
	_show_notice_with_button(title_text, message_text, "GOT IT")


func show_action_notice(title_text: String, message_text: String, action_text: String, action: Callable) -> void:
	_clear_custom_content()
	_pending_action = action
	_pending_cancel_action = Callable()
	_keep_open_on_confirm = false
	_title.text = title_text.to_upper()
	_message.text = message_text
	_confirm_button.text = action_text.to_upper()
	_cancel_button.hide()
	_configure_action_buttons()
	_open_overlay()


func show_notice_with_secondary_action(
	title_text: String,
	message_text: String,
	secondary_text: String,
	secondary_action: Callable
) -> void:
	_show_notice_with_button(title_text, message_text, "GOT IT")
	if secondary_action.is_valid():
		add_action_button(secondary_text, secondary_action, false)


func show_close_notice(title_text: String, message_text: String) -> void:
	_show_notice_with_button(title_text, message_text, "CLOSE")


func _show_notice_with_button(title_text: String, message_text: String, button_text: String) -> void:
	_clear_custom_content()
	_pending_action = Callable()
	_pending_cancel_action = Callable()
	_keep_open_on_confirm = false
	_title.text = title_text.to_upper()
	_message.text = message_text
	_confirm_button.text = button_text
	_cancel_button.hide()
	_configure_action_buttons()
	_open_overlay()


func show_custom_prompt(
	title_text: String,
	message_text: String,
	custom_content: Control,
	action_text: String,
	action: Callable,
	cancel_action: Callable = Callable(),
	keep_open_on_confirm: bool = false
) -> void:
	_clear_custom_content()
	_pending_action = action
	_pending_cancel_action = cancel_action
	_keep_open_on_confirm = keep_open_on_confirm
	_title.text = title_text.to_upper()
	_message.text = message_text
	_confirm_button.text = action_text.to_upper()
	_cancel_button.text = "CLOSE"
	_cancel_button.show()
	_custom_content = custom_content
	if is_instance_valid(_custom_content):
		_content.add_child(_custom_content)
		_content.move_child(_custom_content, _actions.get_index())
	_configure_action_buttons()
	_open_overlay()


func show_fullscreen_custom_prompt(
	title_text: String,
	custom_content: Control,
	action_text: String,
	action: Callable,
	cancel_action: Callable = Callable()
) -> void:
	_clear_custom_content()
	_pending_action = action
	_pending_cancel_action = cancel_action
	_keep_open_on_confirm = false
	_title.text = title_text.to_upper()
	_message.text = ""
	_confirm_button.text = action_text.to_upper()
	_cancel_button.text = "CLOSE"
	_custom_content = custom_content
	_content.hide()

	_full_screen_prompt = Control.new()
	_full_screen_prompt.name = "FullScreenSelectionPrompt"
	_full_screen_prompt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_full_screen_prompt.mouse_filter = Control.MOUSE_FILTER_STOP
	_full_screen_prompt.z_index = 10
	_root.add_child(_full_screen_prompt)

	var viewport_size := get_viewport().get_visible_rect().size
	var compact := viewport_size.x < 620.0 or viewport_size.y < 560.0
	var panel_width := minf(760.0, maxf(280.0, viewport_size.x - 36.0))

	var center := CenterContainer.new()
	center.name = "SelectionPromptCenter"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	_full_screen_prompt.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "SelectionPromptPanel"
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.custom_minimum_size = Vector2(panel_width, 0.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#171C20")
	panel_style.border_color = Color("#5B4932")
	panel_style.set_border_width_all(1)
	panel_style.border_width_top = 3
	panel_style.set_corner_radius_all(20)
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.62)
	panel_style.shadow_size = 24
	panel_style.shadow_offset = Vector2(0.0, 9.0)
	panel_style.anti_aliasing = true
	panel_style.content_margin_left = 0.0
	panel_style.content_margin_right = 0.0
	panel_style.content_margin_top = 0.0
	panel_style.content_margin_bottom = 0.0
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.name = "SelectionPromptPadding"
	margin.add_theme_constant_override("margin_left", 18 if compact else 24)
	margin.add_theme_constant_override("margin_right", 18 if compact else 24)
	margin.add_theme_constant_override("margin_top", 16 if compact else 22)
	margin.add_theme_constant_override("margin_bottom", 16 if compact else 22)
	panel.add_child(margin)

	var layout := VBoxContainer.new()
	layout.name = "SelectionPromptLayout"
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	layout.add_theme_constant_override("separation", 12 if compact else 16)
	margin.add_child(layout)

	var accent := ColorRect.new()
	accent.name = "SelectionPromptAccent"
	accent.color = Color("#D2A15C")
	accent.custom_minimum_size = Vector2(72.0, 3.0)
	accent.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(accent)

	var header := HBoxContainer.new()
	header.name = "SelectionPromptHeader"
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.custom_minimum_size.y = 44.0
	header.add_theme_constant_override("separation", 12)
	layout.add_child(header)

	var heading := _make_label(title_text.to_upper(), 24 if compact else 27, Color("#EEE9DF"))
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.add_theme_color_override("font_color", Color("#F1E9DB"))
	heading.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.45))
	heading.add_theme_constant_override("shadow_offset_y", 1)
	var heading_font := FontVariation.new()
	heading_font.base_font = load("res://assets/fonts/STIXTwoText[wght].ttf")
	heading_font.variation_embolden = 0.65
	heading.add_theme_font_override("font", heading_font)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(heading)

	var close_button := Button.new()
	close_button.name = "SelectionPromptCloseButton"
	close_button.text = "CLOSE  ×"
	close_button.custom_minimum_size = Vector2(104.0, 42.0 if compact else 46.0)
	_style_button(close_button, false)
	close_button.add_theme_font_size_override("font_size", 14)
	close_button.pressed.connect(_cancel)
	header.add_child(close_button)

	var content_surface := PanelContainer.new()
	content_surface.name = "SelectionPromptContentSurface"
	content_surface.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_surface.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var content_style := StyleBoxFlat.new()
	content_style.bg_color = Color("#20262A")
	content_style.border_color = Color("#394146")
	content_style.set_border_width_all(1)
	content_style.set_corner_radius_all(14)
	content_style.anti_aliasing = true
	content_style.content_margin_left = 0.0
	content_style.content_margin_right = 0.0
	content_style.content_margin_top = 0.0
	content_style.content_margin_bottom = 0.0
	content_surface.add_theme_stylebox_override("panel", content_style)
	layout.add_child(content_surface)

	var content_padding := MarginContainer.new()
	content_padding.name = "SelectionPromptContentPadding"
	content_padding.add_theme_constant_override("margin_left", 16 if compact else 20)
	content_padding.add_theme_constant_override("margin_right", 16 if compact else 20)
	content_padding.add_theme_constant_override("margin_top", 14 if compact else 18)
	content_padding.add_theme_constant_override("margin_bottom", 14 if compact else 18)
	content_surface.add_child(content_padding)

	if is_instance_valid(_custom_content):
		_custom_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_custom_content.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		content_padding.add_child(_custom_content)
		_style_fullscreen_custom_content(_custom_content)

	var apply_button := Button.new()
	apply_button.name = "SelectionPromptApplyButton"
	apply_button.text = action_text.to_upper()
	apply_button.custom_minimum_size = Vector2(0.0, 48.0 if compact else 54.0)
	apply_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(apply_button, true)
	apply_button.add_theme_font_size_override("font_size", 17 if compact else 18)
	apply_button.pressed.connect(_confirm)
	layout.add_child(apply_button)

	_open_overlay()


func _style_fullscreen_custom_content(content_root: Control) -> void:
	var modal_font := FontVariation.new()
	modal_font.base_font = load("res://assets/fonts/STIXTwoText[wght].ttf")
	modal_font.variation_embolden = 0.45
	_style_fullscreen_prompt_node(content_root, modal_font)


func _style_fullscreen_prompt_node(node: Node, modal_font: Font) -> void:
	if node is HSlider:
		_style_fullscreen_prompt_slider(node as HSlider)
	elif node is Label:
		var label := node as Label
		label.add_theme_font_override("font", modal_font)
		if label.name.ends_with("PickerCurrentValue") or label.name.ends_with("CurrentValue"):
			label.add_theme_color_override("font_color", Color("#F0C98F"))
			label.add_theme_font_size_override("font_size", 25)
			label.custom_minimum_size.y = maxf(label.custom_minimum_size.y, 44.0)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		elif label.name.to_lower().contains("hint"):
			label.add_theme_color_override("font_color", Color("#B9C1C4"))
			label.add_theme_font_size_override("font_size", 13)
			label.custom_minimum_size.y = maxf(label.custom_minimum_size.y, 42.0)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		elif label.get_parent() is HBoxContainer and str(label.get_parent().name).ends_with("SliderRange"):
			label.add_theme_color_override("font_color", Color("#9EA8AD"))
			label.add_theme_font_size_override("font_size", 13)
			label.custom_minimum_size.y = maxf(label.custom_minimum_size.y, 22.0)
	for child in node.get_children():
		_style_fullscreen_prompt_node(child, modal_font)


func _style_fullscreen_prompt_slider(slider: HSlider) -> void:
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size.y = maxf(slider.custom_minimum_size.y, 58.0)
	slider.set_meta("alert_modal_slider_styled", true)

	var track := StyleBoxFlat.new()
	track.bg_color = Color("#11171A")
	track.border_color = Color("#424B50")
	track.set_border_width_all(1)
	track.set_corner_radius_all(9)
	track.content_margin_top = 8.0
	track.content_margin_bottom = 8.0
	track.anti_aliasing = true
	slider.add_theme_stylebox_override("slider", track)

	var filled_track := StyleBoxFlat.new()
	filled_track.bg_color = Color("#A87535")
	filled_track.set_corner_radius_all(9)
	filled_track.content_margin_top = 8.0
	filled_track.content_margin_bottom = 8.0
	filled_track.anti_aliasing = true
	slider.add_theme_stylebox_override("grabber_area", filled_track)

	var highlighted_track := filled_track.duplicate() as StyleBoxFlat
	highlighted_track.bg_color = Color("#D2A15C")
	slider.add_theme_stylebox_override("grabber_area_highlight", highlighted_track)
	slider.add_theme_icon_override("grabber", _make_prompt_slider_grabber(false))
	slider.add_theme_icon_override("grabber_highlight", _make_prompt_slider_grabber(true))


func _make_prompt_slider_grabber(highlighted: bool) -> Texture2D:
	var image := Image.create(40, 40, false, Image.FORMAT_RGBA8)
	var center := Vector2(19.5, 19.5)
	for y in range(40):
		for x in range(40):
			var distance := Vector2(float(x), float(y)).distance_to(center)
			if distance <= 18.0:
				var color := Color("#101619")
				if distance <= 15.0:
					color = Color("#D2A15C") if highlighted else Color("#B77D38")
				if distance <= 11.5:
					color = Color("#F0C98F") if highlighted else Color("#E2B46F")
				if distance <= 5.0:
					color = Color("#FFF0D4")
				image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


func show_custom_picker(options: Array, title_text: String, selected_value: String, on_selected: Callable) -> void:
	_close_custom_picker()
	if not is_instance_valid(_root):
		return

	# A second alert layer: keep the original alert visible underneath it.
	_picker_overlay = Control.new()
	_picker_overlay.name = "ResearchNestedAlert"
	_picker_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picker_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_picker_overlay.z_index = 20
	_root.add_child(_picker_overlay)

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.004, 0.004, 0.004, 0.92)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_picker_overlay.add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_theme_constant_override("margin_left", 22)
	center.add_theme_constant_override("margin_right", 22)
	center.add_theme_constant_override("margin_top", 14)
	center.add_theme_constant_override("margin_bottom", 14)
	_picker_overlay.add_child(center)

	# Match the existing dark alert presentation; no card or scroll container.
	var alert_content := VBoxContainer.new()
	alert_content.name = "NestedAlertContent"
	alert_content.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	alert_content.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	alert_content.custom_minimum_size.x = minf(650.0, maxf(220.0, get_viewport().get_visible_rect().size.x - 44.0))
	alert_content.add_theme_constant_override("separation", 12)
	alert_content.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(alert_content)

	var accent := ColorRect.new()
	accent.custom_minimum_size = Vector2(76, 4)
	accent.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	accent.color = Color("#D2A15C")
	alert_content.add_child(accent)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	alert_content.add_child(header)

	var heading := _make_label(title_text.to_upper(), 19, Color("#EEE9DF"))
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(heading)

	var close_button := Button.new()
	close_button.text = "CLOSE  ×"
	close_button.custom_minimum_size = Vector2(94, 42)
	_style_button(close_button, false)
	close_button.pressed.connect(_close_custom_picker)
	header.add_child(close_button)

	var hint := _make_label("CHOOSE ONE OPTION", 11, Color("#AAA49A"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	alert_content.add_child(hint)

	var options_grid := GridContainer.new()
	options_grid.name = "ResearchAlertOptions"
	options_grid.columns = 2
	options_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options_grid.add_theme_constant_override("h_separation", 10)
	options_grid.add_theme_constant_override("v_separation", 8)
	alert_content.add_child(options_grid)

	if options.is_empty():
		var empty := _make_label("No available options.", 15, Color("#AAA49A"))
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		alert_content.add_child(empty)
	else:
		for option_value in options:
			var option_text := str(option_value)
			var option_button := Button.new()
			option_button.text = option_text.to_upper()
			option_button.custom_minimum_size = Vector2(0, 44)
			option_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_style_button(option_button, option_text == selected_value)
			option_button.pressed.connect(_choose_custom_picker_option.bind(option_text, on_selected))
			options_grid.add_child(option_button)

	var footer_note := _make_label("SELECTING AN OPTION RETURNS TO THE PREVIOUS ALERT", 9, Color("#938D83"))
	footer_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	alert_content.add_child(footer_note)

func _choose_custom_picker_option(option_text: String, on_selected: Callable) -> void:
	_close_custom_picker()
	if on_selected.is_valid():
		on_selected.call(option_text)


func _close_custom_picker() -> void:
	if is_instance_valid(_picker_overlay):
		_picker_overlay.queue_free()
	_picker_overlay = null

func _configure_action_buttons() -> void:
	if not is_instance_valid(_actions):
		return
	_actions.show()
	_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_actions.alignment = BoxContainer.ALIGNMENT_BEGIN
	var visible_buttons: Array[Button] = []
	for child in _actions.get_children():
		if child is Button and child.visible:
			visible_buttons.append(child)
	for button in visible_buttons:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.size_flags_stretch_ratio = 1.0
		button.custom_minimum_size.x = 0.0
	# Equal stretch ratios divide the complete row among only visible buttons.
	# One visible button therefore receives the entire row; three receive thirds.
func add_action_button(button_text: String, action: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = button_text.to_upper()
	button.custom_minimum_size = Vector2(0.0, _confirm_button.custom_minimum_size.y)
	_style_button(button, primary)
	button.pressed.connect(func() -> void:
		if action.is_valid():
			action.call()
	)
	_actions.add_child(button)
	_configure_action_buttons()
	return button

func _clear_custom_content() -> void:
	_close_custom_picker()
	if is_instance_valid(_custom_content):
		# Remove findings content synchronously before another prompt can be
		# opened in the same frame after an approval or retry action.
		var content_parent := _custom_content.get_parent()
		if is_instance_valid(content_parent):
			content_parent.remove_child(_custom_content)
		_custom_content.free()
	_custom_content = null
	if is_instance_valid(_full_screen_prompt):
		_full_screen_prompt.queue_free()
	_full_screen_prompt = null
	if is_instance_valid(_content):
		_content.show()


func _open_overlay() -> void:
	show()
	_shade.modulate.a = 0.0
	_content.modulate.a = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_shade, "modulate:a", 1.0, 0.2)
	tween.tween_property(_content, "modulate:a", 1.0, 0.24)


func _build_modal() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_shade = ColorRect.new()
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.color = Color(0.004, 0.004, 0.004, 0.88)
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var viewport_size := get_viewport().get_visible_rect().size
	var short_viewport := viewport_size.y < 560.0
	center.add_theme_constant_override("margin_left", 26)
	center.add_theme_constant_override("margin_right", 26)
	center.add_theme_constant_override("margin_top", 8 if short_viewport else 24)
	center.add_theme_constant_override("margin_bottom", 8 if short_viewport else 24)
	_root.add_child(center)

	_content = VBoxContainer.new()
	_content.name = "DimPage_AlertContent"
	_content.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_content.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_content.custom_minimum_size.x = minf(720.0, maxf(220.0, get_viewport().get_visible_rect().size.x - 52.0))
	_content.add_theme_constant_override("separation", 8 if short_viewport else 16)
	_content.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(_content)

	var accent := ColorRect.new()
	accent.custom_minimum_size = Vector2(92, 4)
	accent.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	accent.color = Color("#D2A15C")
	_content.add_child(accent)

	_title = _make_label("", 28, Color("#EEE9DF"))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_outline_color", Color(0.10, 0.075, 0.04, 0.9))
	_title.add_theme_constant_override("outline_size", 2)
	_title.add_theme_constant_override("shadow_offset_x", 2)
	_title.add_theme_constant_override("shadow_offset_y", 3)
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_content.add_child(_title)

	_message = _make_label("", 19, Color("#D6D0C5"))
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.custom_minimum_size.y = 28
	_content.add_child(_message)

	var compact := get_viewport().get_visible_rect().size.x < 600.0 or short_viewport
	var actions: BoxContainer = HBoxContainer.new()
	_actions = actions
	actions.alignment = BoxContainer.ALIGNMENT_BEGIN
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_theme_constant_override("separation", 12 if compact else 14)
	_content.add_child(actions)

	_cancel_button = Button.new()
	_cancel_button.text = "CANCEL"
	_cancel_button.custom_minimum_size = Vector2(0, 56 if compact else 58)
	_cancel_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(_cancel_button, false)
	_cancel_button.pressed.connect(_cancel)
	actions.add_child(_cancel_button)

	_confirm_button = Button.new()
	_confirm_button.text = "CONFIRM"
	_confirm_button.custom_minimum_size = Vector2(0, 56 if compact else 58)
	_confirm_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(_confirm_button, true)
	_confirm_button.pressed.connect(_confirm)
	actions.add_child(_confirm_button)

	_refresh_responsive_type()


func _make_label(text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _refresh_responsive_type() -> void:
	var width := get_viewport().get_visible_rect().size.x
	var short_viewport := get_viewport().get_visible_rect().size.y < 560.0
	var compact := width < 760.0 or short_viewport
	var font := FontVariation.new()
	font.base_font = load("res://assets/fonts/STIXTwoText[wght].ttf")
	font.variation_embolden = 0.85
	for label in [_title, _message]:
		label.add_theme_font_override("font", font)
	_title.add_theme_font_size_override("font_size", 25 if compact else 34)
	_message.add_theme_font_size_override("font_size", 17 if compact else 21)
	for button in [_cancel_button, _confirm_button]:
		button.add_theme_font_override("font", font)
		button.add_theme_font_size_override("font_size", 17 if compact else 19)
		button.custom_minimum_size.y = (44 if short_viewport else 52) if compact else 60


func _style_button(button: Button, primary: bool) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_color_override("font_color", Color("#EEE9DF"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_outline_color", Color("#211A11"))
	button.add_theme_constant_override("outline_size", 1)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#805821") if primary else Color("#292D2F")
		if state == "hover":
			style.bg_color = Color("#956A2E") if primary else Color("#373B3D")
		elif state == "pressed":
			style.bg_color = Color("#61431C") if primary else Color("#202325")
		elif state == "disabled":
			style.bg_color = Color("#34302A")
		style.border_color = Color("#A17A42") if primary else Color("#515456")
		style.set_border_width_all(1)
		style.border_width_top = 2
		style.set_corner_radius_all(14)
		style.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
		style.shadow_size = 11 if primary else 7
		style.shadow_offset = Vector2(0, 4)
		style.anti_aliasing = true
		style.content_margin_left = 16
		style.content_margin_right = 16
		style.content_margin_top = 10
		style.content_margin_bottom = 10
		button.add_theme_stylebox_override(state, style)

func dismiss() -> void:
	_pending_action = Callable()
	_pending_cancel_action = Callable()
	_keep_open_on_confirm = false
	_clear_custom_content()
	hide()


func _confirm() -> void:
	var action := _pending_action
	if _keep_open_on_confirm and action.is_valid():
		action.call()
		return
	_pending_action = Callable()
	_pending_cancel_action = Callable()
	_clear_custom_content()
	hide()
	if action.is_valid():
		action.call()


func _cancel() -> void:
	var cancel_action := _pending_cancel_action
	_pending_action = Callable()
	_pending_cancel_action = Callable()
	_keep_open_on_confirm = false
	_clear_custom_content()
	hide()
	if cancel_action.is_valid():
		cancel_action.call()
