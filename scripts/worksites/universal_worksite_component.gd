extends Control

const GlassStyle = preload("res://scripts/worksites/universal_worksite_glass_style.gd")

signal back_requested
signal previous_requested
signal next_requested

const COLOR_TEXT := Color("#F1EEE8")
const COLOR_MUTED := Color("#C2BDB3")
const COLOR_ACCENT := Color("#C58A3A")
const COLOR_GLASS_EDGE := Color(0.93, 0.96, 1.0, 0.68)
const COLOR_GLASS_FILL := Color(0.86, 0.91, 0.96, 0.085)

@onready var _back_button: Button = $WorksiteRoot/WorksiteBackButton
@onready var _previous_button: Button = $WorksiteRoot/PreviousStepButton
@onready var _next_button: Button = $WorksiteRoot/NextStepButton
@onready var _display_heading: Label = $WorksiteRoot/WorksiteMainContent/DisplayRegion/DisplayHeading
@onready var _controls_heading: Label = $WorksiteRoot/WorksiteMainContent/ControlsRegion/ControlsHeading
@onready var _display_host: Control = $WorksiteRoot/WorksiteMainContent/DisplayRegion/DisplayContentHost
@onready var _controls_host: CenterContainer = $WorksiteRoot/WorksiteMainContent/ControlsRegion/ControlsScroll/ControlsContentHost
@onready var _progress_label: Label = $WorksiteRoot/WorksiteProgress/ProgressNumber
@onready var _progress_bar: ProgressBar = $WorksiteRoot/WorksiteProgress/WizardProgressBar

var _display_content: Control
var _controls_content: Control
var _strong_font: FontVariation


func _ready() -> void:
	_strong_font = _make_strong_font()
	_back_button.pressed.connect(_on_back_pressed)
	_previous_button.pressed.connect(_on_previous_pressed)
	_next_button.pressed.connect(_on_next_pressed)
	_apply_visual_theme()
	set_step_progress(1, 1)


# The shell deliberately owns only the two Phone Creation-style regions:
# the left display and the right controls. Worksites own the content in each.
func configure(configuration: Dictionary = {}) -> void:
	_display_heading.text = str(configuration.get("display_title", "DISPLAY")).to_upper()
	_controls_heading.text = str(configuration.get("controls_title", "CONTROLS")).to_upper()
	_back_button.text = str(configuration.get("back_label", "BACK")).to_upper()
	set_step_progress(
		int(configuration.get("current_step", 1)),
		int(configuration.get("total_steps", 1))
	)
	set_step_navigation_enabled(
		bool(configuration.get("previous_enabled", true)),
		bool(configuration.get("next_enabled", true))
	)


func set_display_content(content: Control) -> void:
	_display_content = _replace_host_content(_display_host, _display_content, content)


func set_controls_content(content: Control) -> void:
	_controls_content = _replace_host_content(_controls_host, _controls_content, content)


# Arrange controls as one centered row up to the configured row capacity.
# Each HBox row is centered, including a partially filled final row.
func build_centered_button_layout(
	buttons: Array[Button],
	buttons_per_row: int = 4
) -> VBoxContainer:
	var layout := VBoxContainer.new()
	layout.name = "CenteredControlButtonLayout"
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	layout.add_theme_constant_override("separation", 12)

	var safe_row_capacity := maxi(buttons_per_row, 1)
	var visible_button_count := 0

	for button in buttons:
		if not is_instance_valid(button):
			continue

		var row_index := floori(float(visible_button_count) / float(safe_row_capacity))
		if row_index >= layout.get_child_count():
			var row := HBoxContainer.new()
			row.name = "CenteredButtonRow%d" % (row_index + 1)
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 10)
			layout.add_child(row)

		var target_row := layout.get_child(row_index) as HBoxContainer
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER

		var previous_parent := button.get_parent()
		if previous_parent != null:
			previous_parent.remove_child(button)
		target_row.add_child(button)
		visible_button_count += 1

	return layout


# Convenience API for worksites that want the reusable component to own the
# complete right-side button group.
func set_control_buttons(buttons: Array[Button], buttons_per_row: int = 4) -> void:
	set_controls_content(build_centered_button_layout(buttons, buttons_per_row))


# Public styling hook for a worksite that creates buttons after mounting its
# content. Mounted controls are styled automatically by the shared shell.
func apply_glassy_button_style(button: Button, emphasized: bool = false) -> void:
	_style_button(button, emphasized)


func clear_display_content() -> void:
	set_display_content(null)


func clear_controls_content() -> void:
	set_controls_content(null)


func set_step_progress(current_step: int, total_steps: int) -> void:
	var safe_total := maxi(total_steps, 1)
	var safe_current := clampi(current_step, 1, safe_total)
	_progress_label.text = "STEP %d / %d" % [safe_current, safe_total]
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = float(safe_total)
	_progress_bar.value = float(safe_current)


func set_step_navigation_enabled(previous_enabled: bool, next_enabled: bool) -> void:
	_previous_button.disabled = not previous_enabled
	_next_button.disabled = not next_enabled


func _replace_host_content(host: Control, current: Control, replacement: Control) -> Control:
	if replacement == current:
		return current

	if is_instance_valid(current):
		if current.get_parent() == host:
			host.remove_child(current)
		current.queue_free()

	if not is_instance_valid(replacement):
		return null

	var previous_parent := replacement.get_parent()
	if previous_parent != null:
		previous_parent.remove_child(replacement)

	if host is Container:
		replacement.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		replacement.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		replacement.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	host.add_child(replacement)
	_watch_and_style_buttons(replacement)
	return replacement


func _make_strong_font() -> FontVariation:
	return GlassStyle.make_strong_font()


func _watch_and_style_buttons(node: Node) -> void:
	if node is Button:
		_style_button(node as Button)

	if node is Control:
		var control := node as Control
		if not control.child_entered_tree.is_connected(_on_styled_content_child_entered):
			control.child_entered_tree.connect(_on_styled_content_child_entered)

	for child in node.get_children():
		_watch_and_style_buttons(child)


func _on_styled_content_child_entered(child: Node) -> void:
	_watch_and_style_buttons(child)


func _apply_visual_theme() -> void:
	_display_heading.add_theme_font_override("font", _strong_font)
	_display_heading.add_theme_color_override("font_color", COLOR_TEXT)
	_display_heading.add_theme_font_size_override("font_size", 14)
	_controls_heading.add_theme_font_override("font", _strong_font)
	_controls_heading.add_theme_color_override("font_color", COLOR_TEXT)
	_controls_heading.add_theme_font_size_override("font_size", 14)
	_progress_label.add_theme_font_override("font", _strong_font)
	_progress_label.add_theme_color_override("font_color", COLOR_MUTED)
	_progress_label.add_theme_font_size_override("font_size", 11)

	_style_button(_back_button)
	_style_button(_previous_button)
	_style_button(_next_button, true)

	var progress_background := StyleBoxFlat.new()
	progress_background.bg_color = Color("#414447")
	progress_background.set_corner_radius_all(4)
	_progress_bar.add_theme_stylebox_override("background", progress_background)

	var progress_fill := StyleBoxFlat.new()
	progress_fill.bg_color = COLOR_ACCENT
	progress_fill.set_corner_radius_all(4)
	_progress_bar.add_theme_stylebox_override("fill", progress_fill)


func _style_button(button: Button, emphasized: bool = false) -> void:
	GlassStyle.apply_button_style(button, _strong_font, emphasized)

func _on_back_pressed() -> void:
	back_requested.emit()


func _on_previous_pressed() -> void:
	if not _previous_button.disabled:
		previous_requested.emit()


func _on_next_pressed() -> void:
	if not _next_button.disabled:
		next_requested.emit()
