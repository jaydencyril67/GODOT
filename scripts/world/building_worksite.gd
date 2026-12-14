extends CanvasLayer

const BuildingEngineScript = preload("res://scripts/world/building_engine.gd")
const BuildingCostEngineScript = preload("res://scripts/world/building_cost_engine.gd")
const BuildingInternalLayoutScript = preload("res://scripts/world/building_internal_layout.gd")

signal back_requested
signal create_building_requested(configuration: Dictionary)

const TEXT_MAIN := Color("#EEE9DF")
const TEXT_MUTED := Color("#AAA49A")
const ACCENT := Color("#C58A3A")
const DEFAULT_EXTERIOR_PAINT_COLOR := "#C4C1B8"
const DEFAULT_INTERIOR_PAINT_COLOR := "#E5E1D8"
const DEFAULT_PAINT_GRADIENT_COLOR := "#536DFE"
const PAINT_GRADIENT_DIRECTION_NAMES := ["VERTICAL", "HORIZONTAL", "DIAGONAL", "RADIAL"]
const DEFAULT_FLOOR_COLOR := "#C9C6BD"
const DEFAULT_FLOOR_DESIGN := "Square Grid"
const DOOR_DESIGNS := ["Glass", "Metal", "Wood"]
const DEFAULT_DOOR_DESIGN := "Metal"
const MIN_SKYSCRAPER_FLOOR_COUNT := 10
const BUILDING_BODY_TYPES := ["Conventional Body", "Skyscraper Body"]
const DEFAULT_BUILDING_BODY_TYPE := "Conventional Body"
const FLOOR_DESIGNS := ["Square Grid","Seamless","Straight Lay","Brick Bond","Diagonal Grid","Herringbone","Chevron","Basket Weave","Versailles Pattern","Hexagonal"]
const MIN_ROOMS_PER_FLOOR := BuildingEngineScript.MIN_ROOMS_PER_FLOOR
const MAX_ROOMS_PER_FLOOR := BuildingEngineScript.MAX_ROOMS_PER_FLOOR
const MIN_BUILDING_WIDTH_METRES := 10
const MAX_BUILDING_WIDTH_METRES := 400
const MIN_BUILDING_DEPTH_METRES := 10
const MAX_BUILDING_DEPTH_METRES := 400
const BUILDING_DIMENSION_STEP_METRES := 2


class GlassArrowButton extends Button:
	var points_right := true

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		flat = false
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			var transparent_style := StyleBoxFlat.new()
			transparent_style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
			transparent_style.border_color = Color(0.0, 0.0, 0.0, 0.0)
			transparent_style.set_border_width_all(0)
			add_theme_stylebox_override(state, transparent_style)
		custom_minimum_size = Vector2(54.0, 54.0)
		mouse_filter = Control.MOUSE_FILTER_STOP
		queue_redraw()
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)

	func _draw() -> void:
		var centre := size * 0.5
		var radius := minf(size.x, size.y) * 0.5 - 2.0
		var fill := Color("#6F4B20") if is_hovered() else Color("#15191C")
		if disabled:
			fill = Color("#292D2F")
		elif is_pressed():
			fill = Color("#523817")
		draw_circle(centre + Vector2(0.0, 2.0), radius + 1.0, Color(0.0, 0.0, 0.0, 0.42))
		draw_circle(centre, radius, fill)
		draw_arc(centre, radius - 1.0, PI * 1.08, PI * 1.92, 48, Color(0.94, 0.91, 0.84, 0.78 if not disabled else 0.24), 1.5, true)
		draw_arc(centre, radius - 1.5, -PI * 0.08, PI * 0.88, 48, Color(0.79, 0.61, 0.35, 0.36 if not disabled else 0.10), 1.0, true)
		var direction := 1.0 if points_right else -1.0
		var arrow_color := Color("#F2EDE4") if not disabled else Color("#8C8983")
		var tip := centre + Vector2(direction * 7.0, 0.0)
		var upper := centre + Vector2(-direction * 4.5, -7.0)
		var lower := centre + Vector2(-direction * 4.5, 7.0)
		draw_line(upper, tip, arrow_color, 2.8, true)
		draw_line(tip, lower, arrow_color, 2.8, true)
		draw_line(centre + Vector2(-direction * 5.0, 0.0), centre + Vector2(direction * 6.0, 0.0), arrow_color, 2.8, true)


class PaintColorSpectrum extends Control:
	signal color_changed(color: Color)
	var hue := 0.0
	var saturation := 1.0
	var brightness := 1.0
	var spectrum_texture: ImageTexture
	var dragging := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		_rebuild_spectrum()
		queue_redraw()

	func set_color_value(color: Color) -> void:
		if not is_equal_approx(hue, color.h):
			hue = color.h
			_rebuild_spectrum()
		saturation = color.s
		brightness = color.v
		queue_redraw()

	func set_hue(value: float) -> void:
		hue = fposmod(value, 1.0)
		_rebuild_spectrum()
		queue_redraw()

	func _rebuild_spectrum() -> void:
		var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y in range(128):
			for x in range(128):
				image.set_pixel(x, y, Color.from_hsv(hue, float(x) / 127.0, 1.0 - float(y) / 127.0))
		spectrum_texture = ImageTexture.create_from_image(image)

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		if spectrum_texture != null:
			draw_texture_rect(spectrum_texture, rect, false)
		draw_rect(rect, Color("#C58A3A"), false, 1.0)
		var cursor := Vector2(saturation * size.x, (1.0 - brightness) * size.y)
		draw_circle(cursor, 7.0, Color("#071522"))
		draw_arc(cursor, 7.0, 0.0, TAU, 32, Color.WHITE, 2.0, true)
		draw_circle(cursor, 2.0, Color.WHITE)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			if dragging:
				_update_from_position(event.position)
				accept_event()
		elif event is InputEventMouseMotion and dragging:
			_update_from_position(event.position)
			accept_event()
		elif event is InputEventScreenTouch:
			dragging = event.pressed
			if dragging:
				_update_from_position(event.position)
				accept_event()
		elif event is InputEventScreenDrag and dragging:
			_update_from_position(event.position)
			accept_event()

	func _update_from_position(point: Vector2) -> void:
		if size.x <= 0.0 or size.y <= 0.0:
			return
		saturation = clampf(point.x / size.x, 0.0, 1.0)
		brightness = 1.0 - clampf(point.y / size.y, 0.0, 1.0)
		queue_redraw()
		color_changed.emit(Color.from_hsv(hue, saturation, brightness))


class PaintHueBar extends Control:
	signal hue_changed(hue: float)
	var hue := 0.0
	var dragging := false

	func _ready() -> void:
		custom_minimum_size = Vector2(0.0, 33.0)
		mouse_filter = Control.MOUSE_FILTER_STOP
		queue_redraw()

	func set_hue(value: float) -> void:
		hue = fposmod(value, 1.0)
		queue_redraw()

	func _draw() -> void:
		var segments := 72
		var segment_width := size.x / float(segments)
		for index in range(segments):
			var x := float(index) * segment_width
			draw_rect(Rect2(x, 2.0, segment_width + 1.0, maxf(1.0, size.y - 4.0)), Color.from_hsv(float(index) / float(segments - 1), 1.0, 1.0))
		var marker_x := hue * size.x
		draw_line(Vector2(marker_x, 0.0), Vector2(marker_x, size.y), Color("#071522"), 5.0)
		draw_line(Vector2(marker_x, 0.0), Vector2(marker_x, size.y), Color.WHITE, 2.0)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			if dragging:
				_update_hue(event.position.x)
				accept_event()
		elif event is InputEventMouseMotion and dragging:
			_update_hue(event.position.x)
			accept_event()
		elif event is InputEventScreenTouch:
			dragging = event.pressed
			if dragging:
				_update_hue(event.position.x)
				accept_event()
		elif event is InputEventScreenDrag and dragging:
			_update_hue(event.position.x)
			accept_event()

	func _update_hue(x: float) -> void:
		if size.x <= 0.0:
			return
		hue = clampf(x / size.x, 0.0, 1.0)
		queue_redraw()
		hue_changed.emit(hue)


var screen_root: Control
var frame_container: MarginContainer
var page_root: VBoxContainer
var main_content: VBoxContainer
var top_bar: HBoxContainer
var back_button: Button
var title_label: Label
var create_building_button: Button
var workspace: Control
var configuration_stack: VBoxContainer
var component_grid: GridContainer
var configuration_buttons: Array[Button] = []
var actions_row: BoxContainer
var cancel_button: Button
var worksite_status_caption: Label
var worksite_status_value: Label
var floor_count_button: Button
var rooms_per_floor_button: Button
var building_width_button: Button
var building_depth_button: Button
var vertical_access_button: Button
var construction_worker_count_button: Button
var door_type_button: Button
var building_body_type_button: Button
var floor_design_button: Button
var floor_design_picker_content: VBoxContainer
var floor_design_grid: GridContainer
var floor_design_current_value: Label
var balcony_button: Button
var selected_balcony_enabled := false
var balcony_selection_draft := "Disabled"
var floor_color_spectrum: PaintColorSpectrum
var floor_color_hue_bar: PaintHueBar
var floor_color_hex_input: LineEdit
var floor_color_preview_swatch: ColorRect
var floor_color_preview_hex: Label
var floor_color_status: Label
var selected_floor_design_tab := "Design"
var selected_floor_design := DEFAULT_FLOOR_DESIGN
var floor_design_selection_draft := DEFAULT_FLOOR_DESIGN
var selected_floor_color := DEFAULT_FLOOR_COLOR
var floor_color_selection_draft := DEFAULT_FLOOR_COLOR
var paint_button: Button
var confirm_modal: CanvasLayer
var paint_picker_content: VBoxContainer
var paint_color_spectrum: PaintColorSpectrum
var paint_hue_bar: PaintHueBar
var paint_hex_input: LineEdit
var paint_gradient_color_spectrum: PaintColorSpectrum
var paint_gradient_hue_bar: PaintHueBar
var paint_gradient_hex_input: LineEdit
var paint_gradient_apply_button: Button
var paint_gradient_column: VBoxContainer
var paint_gradient_toggle: CheckButton
var paint_gradient_direction_selector: OptionButton
var paint_preview_swatch: ColorRect
var paint_preview_gradient_swatch: ColorRect
var paint_preview_hex: Label
var paint_gradient_preview_hex: Label
var paint_picker_status: Label
var selected_paint_tab := "Exterior"
var selected_floor_count := 10
var floor_selection_draft := 10
var selected_construction_worker_count := 4
var construction_worker_selection_draft := 4
var selected_rooms_per_floor := 12
var rooms_selection_draft := 12
var building_width_metres := 48.0
var building_depth_metres := 32.0
var building_width_selection_draft := 48
var building_depth_selection_draft := 32
var selected_door_type := "Push/Pull"
var door_type_selection_draft := "Push/Pull"
var selected_door_design := DEFAULT_DOOR_DESIGN
var door_design_selection_draft := DEFAULT_DOOR_DESIGN
var selected_building_body_type := DEFAULT_BUILDING_BODY_TYPE
var building_body_type_selection_draft := DEFAULT_BUILDING_BODY_TYPE
var selected_stairs_enabled := true
var selected_elevators_enabled := true
var selected_staircase_count := 1
var selected_elevator_count := 2
var staircase_count_selection_draft := 1
var elevator_count_selection_draft := 2
var stairs_enabled_selection_draft := true
var elevators_enabled_selection_draft := true
var selected_exterior_paint_color := DEFAULT_EXTERIOR_PAINT_COLOR
var selected_interior_paint_color := DEFAULT_INTERIOR_PAINT_COLOR
var paint_draft_exterior_color := DEFAULT_EXTERIOR_PAINT_COLOR
var paint_draft_interior_color := DEFAULT_INTERIOR_PAINT_COLOR
var selected_exterior_paint_gradient_enabled := false
var selected_exterior_paint_gradient_color := DEFAULT_PAINT_GRADIENT_COLOR
var selected_exterior_paint_gradient_direction := 0
var selected_interior_paint_gradient_enabled := false
var selected_interior_paint_gradient_color := DEFAULT_PAINT_GRADIENT_COLOR
var selected_interior_paint_gradient_direction := 0
var paint_draft_exterior_gradient_enabled := false
var paint_draft_exterior_gradient_color := DEFAULT_PAINT_GRADIENT_COLOR
var paint_draft_exterior_gradient_direction := 0
var paint_draft_interior_gradient_enabled := false
var paint_draft_interior_gradient_color := DEFAULT_PAINT_GRADIENT_COLOR
var paint_draft_interior_gradient_direction := 0
var ui_scale := 1.0
var worksite_theme: Theme
var creation_pending := false
var creation_debug_overlay: Control
var creation_debug_log := ""
var creation_debug_error := ""
var creation_debug_copy_button: Button
var preview_region: Control
var preview_container: SubViewportContainer
var preview_viewport: SubViewport
var preview_camera: Camera3D
var preview_model_root: Node3D
var preview_world: Node3D
var preview_geometry_root: Node3D
var preview_refresh_pending := false
var preview_configuration_cache: Dictionary = {}
var preview_orbit_yaw := deg_to_rad(37.0)
var preview_orbit_pitch := deg_to_rad(19.0)
var preview_camera_distance := 50.0
var preview_camera_target := Vector3.ZERO
var preview_drag_active := false
var preview_caption: Label
var preview_details: Label
var preview_cost_panel: PanelContainer
var preview_cost_label: Label
var selection_scroll: ScrollContainer
var selection_region: MarginContainer
var right_panel_column: VBoxContainer
var worksite_progress_bar: ProgressBar
var worksite_footer: VBoxContainer


func configure(
	alert_modal: CanvasLayer,
	initial_floor_count: int,
	initial_rooms_per_floor: int = 12,
	initial_door_type: String = "Push/Pull",
	initial_exterior_paint_color: String = DEFAULT_EXTERIOR_PAINT_COLOR,
	initial_interior_paint_color: String = DEFAULT_INTERIOR_PAINT_COLOR,
	initial_floor_design: String = DEFAULT_FLOOR_DESIGN,
	initial_floor_color: String = DEFAULT_FLOOR_COLOR,
	initial_door_design: String = DEFAULT_DOOR_DESIGN,
	initial_building_width_metres: float = 48.0,
	initial_building_depth_metres: float = 32.0,
	initial_balcony_enabled: bool = false,
	initial_building_body_type: String = DEFAULT_BUILDING_BODY_TYPE,
	initial_exterior_paint_gradient_enabled: bool = false,
	initial_exterior_paint_gradient_color: String = DEFAULT_PAINT_GRADIENT_COLOR,
	initial_exterior_paint_gradient_direction: int = 0,
	initial_interior_paint_gradient_enabled: bool = false,
	initial_interior_paint_gradient_color: String = DEFAULT_PAINT_GRADIENT_COLOR,
	initial_interior_paint_gradient_direction: int = 0,
	initial_stairs_enabled: bool = true,
	initial_elevators_enabled: bool = true,
	initial_staircase_count: int = 1,
	initial_elevator_count: int = 2,
) -> void:
	confirm_modal = alert_modal
	selected_floor_count = clampi(initial_floor_count, 1, 30)
	floor_selection_draft = selected_floor_count
	selected_stairs_enabled = initial_stairs_enabled and selected_floor_count > 1
	selected_elevators_enabled = initial_elevators_enabled and selected_floor_count > 1
	selected_staircase_count = clampi(initial_staircase_count, 1, 3) if selected_stairs_enabled else 0
	selected_elevator_count = clampi(initial_elevator_count, 1, 3) if selected_elevators_enabled else 0
	if selected_floor_count > 1 and not selected_stairs_enabled and not selected_elevators_enabled:
		selected_stairs_enabled = true
		selected_staircase_count = 1
	var required_internal_width := BuildingInternalLayoutScript.get_required_building_width_metres(
		selected_elevator_count, selected_staircase_count
	)
	building_width_metres = clampf(
		maxf(
			maxf(roundf(initial_building_width_metres / BUILDING_DIMENSION_STEP_METRES) * BUILDING_DIMENSION_STEP_METRES,
				float(BuildingEngineScript.get_minimum_building_width_for_floor_count(selected_floor_count))),
			ceilf(required_internal_width / float(BUILDING_DIMENSION_STEP_METRES)) * BUILDING_DIMENSION_STEP_METRES
		),
		MIN_BUILDING_WIDTH_METRES,
		MAX_BUILDING_WIDTH_METRES
	)
	building_depth_metres = clampf(roundf(initial_building_depth_metres / BUILDING_DIMENSION_STEP_METRES) * BUILDING_DIMENSION_STEP_METRES, MIN_BUILDING_DEPTH_METRES, MAX_BUILDING_DEPTH_METRES)
	var required_internal_depth := BuildingInternalLayoutScript.get_required_building_depth_metres(
		selected_staircase_count, selected_elevator_count
	)
	building_depth_metres = maxf(
		building_depth_metres,
		maxf(float(BuildingEngineScript.get_minimum_building_depth_for_floor_count(selected_floor_count)),
			ceilf(required_internal_depth / float(BUILDING_DIMENSION_STEP_METRES)) * BUILDING_DIMENSION_STEP_METRES)
	)
	building_width_selection_draft = roundi(building_width_metres)
	building_depth_selection_draft = roundi(building_depth_metres)
	var maximum_supported_rooms := _get_max_supported_rooms_per_floor()
	set_meta("building_footprint_width_metres", building_width_metres)
	set_meta("building_footprint_depth_metres", building_depth_metres)
	set_meta("building_dimension_step_metres", BUILDING_DIMENSION_STEP_METRES)
	set_meta("minimum_building_width_metres", MIN_BUILDING_WIDTH_METRES)
	set_meta("minimum_building_width_for_selected_floors_metres", BuildingEngineScript.get_minimum_building_width_for_floor_count(selected_floor_count))
	set_meta("maximum_building_width_metres", MAX_BUILDING_WIDTH_METRES)
	set_meta("minimum_building_depth_metres", MIN_BUILDING_DEPTH_METRES)
	set_meta("minimum_building_depth_for_selected_floors_metres", BuildingEngineScript.get_minimum_building_depth_for_floor_count(selected_floor_count))
	set_meta("maximum_building_depth_metres", MAX_BUILDING_DEPTH_METRES)
	set_meta("room_sizing_mode", "automatic_from_building_width_depth_and_selected_room_count")
	set_meta("room_dimensions_auto_calculated", true)
	set_meta("minimum_room_width_metres", BuildingEngineScript.MIN_ROOM_WIDTH_METRES)
	set_meta("minimum_room_depth_metres", BuildingEngineScript.MIN_ROOM_DEPTH_METRES)
	set_meta("maximum_rooms_per_floor", MAX_ROOMS_PER_FLOOR)
	set_meta("maximum_supported_rooms_per_floor", maximum_supported_rooms)
	selected_rooms_per_floor = clampi(initial_rooms_per_floor, MIN_ROOMS_PER_FLOOR, maxi(MIN_ROOMS_PER_FLOOR, maximum_supported_rooms))
	rooms_selection_draft = selected_rooms_per_floor
	selected_door_type = _normalise_door_type(initial_door_type)
	door_type_selection_draft = selected_door_type
	selected_door_design = DOOR_DESIGNS[DOOR_DESIGNS.find(initial_door_design)] if DOOR_DESIGNS.has(initial_door_design) else DEFAULT_DOOR_DESIGN
	door_design_selection_draft = selected_door_design
	selected_building_body_type = initial_building_body_type if BUILDING_BODY_TYPES.has(initial_building_body_type) else DEFAULT_BUILDING_BODY_TYPE
	if selected_floor_count < MIN_SKYSCRAPER_FLOOR_COUNT:
		selected_building_body_type = DEFAULT_BUILDING_BODY_TYPE
	building_body_type_selection_draft = selected_building_body_type
	selected_balcony_enabled = initial_balcony_enabled
	balcony_selection_draft = "Continuous Perimeter" if selected_balcony_enabled else "Disabled"
	selected_exterior_paint_color = _normalise_paint_hex(initial_exterior_paint_color, DEFAULT_EXTERIOR_PAINT_COLOR)
	selected_interior_paint_color = _normalise_paint_hex(initial_interior_paint_color, DEFAULT_INTERIOR_PAINT_COLOR)
	paint_draft_exterior_color = selected_exterior_paint_color
	paint_draft_interior_color = selected_interior_paint_color
	selected_exterior_paint_gradient_enabled = initial_exterior_paint_gradient_enabled
	selected_exterior_paint_gradient_color = _normalise_paint_hex(initial_exterior_paint_gradient_color, DEFAULT_PAINT_GRADIENT_COLOR)
	selected_exterior_paint_gradient_direction = clampi(initial_exterior_paint_gradient_direction, 0, 3)
	selected_interior_paint_gradient_enabled = initial_interior_paint_gradient_enabled
	selected_interior_paint_gradient_color = _normalise_paint_hex(initial_interior_paint_gradient_color, DEFAULT_PAINT_GRADIENT_COLOR)
	selected_interior_paint_gradient_direction = clampi(initial_interior_paint_gradient_direction, 0, 3)
	paint_draft_exterior_gradient_enabled = selected_exterior_paint_gradient_enabled
	paint_draft_exterior_gradient_color = selected_exterior_paint_gradient_color
	paint_draft_exterior_gradient_direction = selected_exterior_paint_gradient_direction
	paint_draft_interior_gradient_enabled = selected_interior_paint_gradient_enabled
	paint_draft_interior_gradient_color = selected_interior_paint_gradient_color
	paint_draft_interior_gradient_direction = selected_interior_paint_gradient_direction
	selected_floor_design = FLOOR_DESIGNS[0] if not FLOOR_DESIGNS.has(initial_floor_design) else initial_floor_design
	floor_design_selection_draft = selected_floor_design
	selected_floor_color = _normalise_paint_hex(initial_floor_color, DEFAULT_FLOOR_COLOR)
	floor_color_selection_draft = selected_floor_color


func _normalise_paint_hex(value: String, fallback: String) -> String:
	var hex_value := value.strip_edges().trim_prefix("#")
	if hex_value.length() != 6 or not Color.html_is_valid(hex_value):
		return fallback
	return "#" + hex_value.to_upper()


func _ready() -> void:
	layer = 40
	set_meta("building_worksite_empty_state", false)
	set_meta("configuration_controls_added", true)
	set_meta("floor_count_configuration_available", true)
	set_meta("door_type_configuration_available", true)
	set_meta("door_design_configuration_available", true)
	set_meta("building_body_type_configuration_available", true)
	set_meta("fixed_dark_reflective_glazing", true)
	set_meta("balcony_configuration_available", true)
	set_meta("paint_configuration_available", true)
	set_meta("floor_design_configuration_available", true)
	set_meta("floor_color_configuration_available", true)
	set_meta("footprint_configuration_available", true)
	set_meta("room_capacity_configuration_available", true)
	ui_scale = _calculate_ui_scale()
	worksite_theme = _create_worksite_theme()
	set_meta("worksite_custom_theme_ready", worksite_theme != null)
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



func _make_worksite_stylebox(
	background: Color,
	border: Color,
	corner_radius: int = 9,
	border_width: int = 1,
	content_margin: float = 10.0
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(corner_radius)
	style.anti_aliasing = true
	var margin := _scaled(content_margin) if content_margin > 0.0 else 0.0
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = margin
	style.content_margin_bottom = margin
	return style


func _make_worksite_toggle_icon(enabled: bool, disabled: bool = false) -> Texture2D:
	var image := Image.create(42, 24, false, Image.FORMAT_RGBA8)
	var track_color := Color("#3B4144") if disabled else (Color("#805821") if enabled else Color("#252A2D"))
	var border_color := Color("#51575A") if disabled else (ACCENT if enabled else Color("#596064"))
	var thumb_color := Color("#989B9B") if disabled else Color("#F0C98F")
	var thumb_center := Vector2(30.0 if enabled else 12.0, 11.5)
	for y in range(24):
		for x in range(42):
			var nearest_x := clampf(float(x), 11.0, 30.0)
			var track_distance := Vector2(float(x) - nearest_x, float(y) - 11.5).length()
			if track_distance <= 9.5:
				image.set_pixel(x, y, border_color if track_distance >= 7.8 else track_color)
			if Vector2(float(x), float(y)).distance_to(thumb_center) <= 6.0:
				image.set_pixel(x, y, thumb_color)
	return ImageTexture.create_from_image(image)


func _make_worksite_dropdown_icon() -> Texture2D:
	var image := Image.create(18, 12, false, Image.FORMAT_RGBA8)
	for y in range(7):
		var half_width := y + 2
		for x in range(9 - half_width, 10 + half_width):
			if x >= 0 and x < 18:
				image.set_pixel(x, y + 1, Color("#D2A15C"))
	return ImageTexture.create_from_image(image)


func _create_worksite_theme() -> Theme:
	var custom_theme := Theme.new()
	var worksite_font := FontVariation.new()
	worksite_font.base_font = load("res://assets/fonts/STIXTwoText[wght].ttf")
	worksite_font.variation_embolden = 0.38
	custom_theme.default_font = worksite_font
	custom_theme.default_font_size = _scaled_font(13)

	custom_theme.set_color("font_color", "Label", TEXT_MAIN)
	custom_theme.set_color("font_shadow_color", "Label", Color(0.0, 0.0, 0.0, 0.38))
	custom_theme.set_font_size("font_size", "Label", _scaled_font(13))

	for control_type in ["Button", "OptionButton", "CheckButton", "CheckBox"]:
		var normal := _make_worksite_stylebox(Color("#202326"), Color("#5A5144"), 9, 1, 10.0)
		var hover := _make_worksite_stylebox(Color("#2D3235"), Color("#A77A3C"), 9, 1, 10.0)
		var pressed := _make_worksite_stylebox(Color("#171B1D"), Color("#C58A3A"), 9, 2, 10.0)
		var focus := _make_worksite_stylebox(Color("#25292B"), Color("#D2A15C"), 9, 2, 10.0)
		var disabled := _make_worksite_stylebox(Color("#242628"), Color("#393C3D"), 9, 1, 10.0)
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			var style: StyleBoxFlat = normal
			match state:
				"hover":
					style = hover
				"pressed":
					style = pressed
				"focus":
					style = focus
				"disabled":
					style = disabled
			custom_theme.set_stylebox(state, control_type, style)
		custom_theme.set_color("font_color", control_type, TEXT_MAIN)
		custom_theme.set_color("font_hover_color", control_type, Color.WHITE)
		custom_theme.set_color("font_pressed_color", control_type, Color("#FFF1D8"))
		custom_theme.set_color("font_focus_color", control_type, Color("#FFF1D8"))
		custom_theme.set_color("font_disabled_color", control_type, Color("#77736B"))
		custom_theme.set_font_size("font_size", control_type, _scaled_font(14))

	var toggle_on := _make_worksite_toggle_icon(true)
	var toggle_off := _make_worksite_toggle_icon(false)
	var toggle_disabled_on := _make_worksite_toggle_icon(true, true)
	var toggle_disabled_off := _make_worksite_toggle_icon(false, true)
	for control_type in ["CheckButton", "CheckBox"]:
		custom_theme.set_icon("checked", control_type, toggle_on)
		custom_theme.set_icon("unchecked", control_type, toggle_off)
		custom_theme.set_icon("checked_disabled", control_type, toggle_disabled_on)
		custom_theme.set_icon("unchecked_disabled", control_type, toggle_disabled_off)
	custom_theme.set_icon("arrow", "OptionButton", _make_worksite_dropdown_icon())

	for control_type in ["HSlider", "VSlider"]:
		var track := _make_worksite_stylebox(Color("#252A2D"), Color("#45413A"), 6, 1, 3.0)
		track.content_margin_top = 4.0
		track.content_margin_bottom = 4.0
		var filled := _make_worksite_stylebox(Color("#A87535"), Color("#A87535"), 6, 0, 3.0)
		filled.content_margin_top = 4.0
		filled.content_margin_bottom = 4.0
		var highlighted := filled.duplicate() as StyleBoxFlat
		highlighted.bg_color = Color("#D2A15C")
		custom_theme.set_stylebox("slider", control_type, track)
		custom_theme.set_stylebox("grabber_area", control_type, filled)
		custom_theme.set_stylebox("grabber_area_highlight", control_type, highlighted)
		custom_theme.set_icon("grabber", control_type, _make_worksite_slider_grabber(false))
		custom_theme.set_icon("grabber_highlight", control_type, _make_worksite_slider_grabber(true))

	for state in ["normal", "focus", "read_only", "disabled"]:
		var field_background := Color("#202326")
		var field_border := Color("#514B40")
		if state == "focus":
			field_border = Color("#D2A15C")
		elif state == "disabled":
			field_background = Color("#1A1D1F")
			field_border = Color("#363A3C")
		var field_style := _make_worksite_stylebox(field_background, field_border, 7, 1, 8.0)
		custom_theme.set_stylebox(state, "LineEdit", field_style)
	custom_theme.set_color("font_color", "LineEdit", TEXT_MAIN)
	custom_theme.set_color("font_selected_color", "LineEdit", Color.WHITE)
	custom_theme.set_color("font_placeholder_color", "LineEdit", TEXT_MUTED)
	custom_theme.set_color("caret_color", "LineEdit", Color("#D2A15C"))
	custom_theme.set_color("selection_color", "LineEdit", Color(0.77, 0.54, 0.23, 0.40))
	custom_theme.set_font_size("font_size", "LineEdit", _scaled_font(12))

	for state in ["normal", "focus", "read_only"]:
		var editor_background := Color("#101518") if state != "focus" else Color("#131A1E")
		var editor_border := Color("#454B4E") if state != "focus" else Color("#D2A15C")
		custom_theme.set_stylebox(state, "TextEdit", _make_worksite_stylebox(editor_background, editor_border, 8, 1, 8.0))
	custom_theme.set_color("font_color", "TextEdit", Color("#D8DED9"))
	custom_theme.set_color("font_selected_color", "TextEdit", Color.WHITE)
	custom_theme.set_color("caret_color", "TextEdit", Color("#D2A15C"))
	custom_theme.set_color("selection_color", "TextEdit", Color(0.77, 0.54, 0.23, 0.38))
	custom_theme.set_color("current_line_color", "TextEdit", Color(0.77, 0.54, 0.23, 0.08))
	custom_theme.set_font_size("font_size", "TextEdit", _scaled_font(12))

	for control_type in ["PanelContainer", "Panel", "PopupPanel"]:
		custom_theme.set_stylebox(
			"panel", control_type,
			_make_worksite_stylebox(Color("#171C20"), Color("#5B4932"), 14, 1, 12.0)
		)

	custom_theme.set_stylebox("panel", "PopupMenu", _make_worksite_stylebox(Color("#171C20"), Color("#6A5436"), 9, 1, 5.0))
	custom_theme.set_stylebox("hover", "PopupMenu", _make_worksite_stylebox(Color("#805821"), Color("#D2A15C"), 6, 1, 5.0))
	custom_theme.set_stylebox("pressed", "PopupMenu", _make_worksite_stylebox(Color("#60431F"), Color("#D2A15C"), 6, 1, 5.0))
	custom_theme.set_stylebox("disabled", "PopupMenu", _make_worksite_stylebox(Color("#202326"), Color("#393C3D"), 6, 1, 5.0))
	custom_theme.set_color("font_color", "PopupMenu", TEXT_MAIN)
	custom_theme.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	custom_theme.set_color("font_disabled_color", "PopupMenu", Color("#77736B"))
	custom_theme.set_color("font_accelerator_color", "PopupMenu", TEXT_MUTED)
	custom_theme.set_font_size("font_size", "PopupMenu", _scaled_font(12))

	for control_type in ["ScrollBar", "VScrollBar", "HScrollBar"]:
		custom_theme.set_stylebox("scroll", control_type, _make_worksite_stylebox(Color("#151A1D"), Color("#353B3E"), 6, 1, 2.0))
		custom_theme.set_stylebox("grabber", control_type, _make_worksite_stylebox(Color("#805821"), Color("#C58A3A"), 6, 1, 2.0))
		custom_theme.set_stylebox("grabber_highlight", control_type, _make_worksite_stylebox(Color("#A87535"), Color("#E0B875"), 6, 1, 2.0))
		custom_theme.set_stylebox("grabber_pressed", control_type, _make_worksite_stylebox(Color("#6D4A20"), Color("#D2A15C"), 6, 1, 2.0))

	custom_theme.set_stylebox("panel", "TabContainer", _make_worksite_stylebox(Color("#171C20"), Color("#49443B"), 10, 1, 8.0))
	for state in ["tab_selected", "tab_unselected", "tab_hovered", "tab_disabled", "tab_focus"]:
		var tab_background := Color("#805821") if state == "tab_selected" else Color("#202326")
		var tab_border := ACCENT if state == "tab_selected" or state == "tab_hovered" else Color("#49443B")
		custom_theme.set_stylebox(state, "TabBar", _make_worksite_stylebox(tab_background, tab_border, 7, 1, 6.0))
	custom_theme.set_color("font_selected_color", "TabBar", Color("#FFF1D8"))
	custom_theme.set_color("font_unselected_color", "TabBar", TEXT_MUTED)
	custom_theme.set_color("font_hovered_color", "TabBar", Color.WHITE)
	custom_theme.set_color("font_disabled_color", "TabBar", Color("#77736B"))

	custom_theme.set_stylebox("background", "ProgressBar", _make_worksite_stylebox(Color("#202629"), Color("#454B4E"), 6, 1, 2.0))
	custom_theme.set_stylebox("fill", "ProgressBar", _make_worksite_stylebox(Color("#A87535"), Color("#A87535"), 6, 0, 2.0))
	custom_theme.set_color("font_color", "ProgressBar", TEXT_MAIN)

	custom_theme.set_stylebox("panel", "ItemList", _make_worksite_stylebox(Color("#151A1D"), Color("#454B4E"), 8, 1, 6.0))
	custom_theme.set_stylebox("selected", "ItemList", _make_worksite_stylebox(Color("#805821"), Color("#D2A15C"), 5, 1, 4.0))
	custom_theme.set_stylebox("selected_focus", "ItemList", _make_worksite_stylebox(Color("#805821"), Color("#E0B875"), 5, 2, 4.0))
	custom_theme.set_color("font_color", "ItemList", TEXT_MAIN)
	custom_theme.set_color("font_selected_color", "ItemList", Color.WHITE)

	custom_theme.set_stylebox("normal", "RichTextLabel", _make_worksite_stylebox(Color("#111619"), Color("#454B4E"), 8, 1, 8.0))
	custom_theme.set_color("default_color", "RichTextLabel", TEXT_MAIN)
	return custom_theme


func _apply_worksite_theme(control: Control) -> void:
	if not is_instance_valid(control):
		return
	if worksite_theme == null:
		worksite_theme = _create_worksite_theme()
	control.theme = worksite_theme
	control.set_meta("custom_worksite_theme_applied", true)


func _format_floor_count(value: int) -> String:
	return "1 FLOOR" if value == 1 else "%d FLOORS" % value


func _format_rooms_per_floor(value: int) -> String:
	return "1 ROOM" if value == 1 else "%d ROOMS" % value


func _normalise_door_type(value: String) -> String:
	return "Sliding" if value == "Sliding" else "Push/Pull"


func _can_support_room_count(room_count: int) -> bool:
	return BuildingEngineScript.can_support_rooms_per_floor(
		room_count, building_width_metres, building_depth_metres,
		selected_stairs_enabled, selected_elevator_count, selected_staircase_count
	)


func _get_max_supported_rooms_per_floor() -> int:
	return BuildingEngineScript.get_max_supported_rooms_per_floor(
		building_width_metres, building_depth_metres,
		selected_stairs_enabled, selected_elevator_count, selected_staircase_count
	)


func _get_floor_availability_hint(requested_floor_count: int) -> String:
	var features := BuildingEngineScript.get_floor_function_availability(requested_floor_count)
	var vertical_access_text := "INTERNAL VERTICAL ACCESS IS CONFIGURABLE" if bool(features["stairs"]) else "NO VERTICAL ACCESS REQUIRED"
	var roof_text := "AUTOMATIC HIP ROOF" if bool(features["roof"]) else "ROOFLESS BUILDING"
	var body_text := "SKYSCRAPER BODY OPTION AVAILABLE" if bool(features["skyscraper_body"]) else "CONVENTIONAL BODY AVAILABLE"
	var minimum_width := BuildingEngineScript.get_minimum_building_width_for_floor_count(requested_floor_count)
	var minimum_depth := BuildingEngineScript.get_minimum_building_depth_for_floor_count(requested_floor_count)
	return "%s  •  %s  •  %s\nMINIMUM FOOTPRINT: %d M × %d M — AUTOMATICALLY ADJUSTED WHEN REQUIRED" % [
		vertical_access_text, roof_text, body_text, minimum_width, minimum_depth
	]


func _build_shell() -> void:
	# Use the same full-screen composition as Phone Creation: independent
	# top navigation, a split preview/configuration workspace and bottom
	# circular navigation controls.
	var worksite_root := Control.new()
	worksite_root.name = "WorksiteRoot"
	worksite_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	worksite_root.mouse_filter = Control.MOUSE_FILTER_STOP
	worksite_root.set_meta("standard_worksite_shell", true)
	worksite_root.set_meta("worksite_domain", "building")
	worksite_root.set_meta("worksite_layout", "phone_creation_split_preview_controls")
	add_child(worksite_root)

	var backdrop := ColorRect.new()
	backdrop.name = "WorksiteBackdrop"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color("#292B2D")
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	worksite_root.add_child(backdrop)

	# Keep the established themed screen node so existing diagnostics,
	# pickers and scene-level integrations remain compatible.
	screen_root = Control.new()
	screen_root.name = "BuildingWorksiteScreen"
	screen_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_root.mouse_filter = Control.MOUSE_FILTER_STOP
	screen_root.set_meta("standard_worksite_content_root", true)
	_apply_worksite_theme(screen_root)
	worksite_root.add_child(screen_root)

	top_bar = HBoxContainer.new()
	top_bar.name = "WorksiteHeader"
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 20.0
	top_bar.offset_top = 12.0
	top_bar.offset_right = -20.0
	top_bar.offset_bottom = 60.0
	top_bar.add_theme_constant_override("separation", roundi(_scaled(12.0)))
	screen_root.add_child(top_bar)

	back_button = _button("BACK", false, TEXT_MUTED)
	back_button.name = "BuildingWorksiteBackButton"
	back_button.set_meta("worksite_navigation_role", "back")
	back_button.custom_minimum_size = Vector2(82.0, 48.0)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_button.pressed.connect(_on_worksite_back_pressed)
	top_bar.add_child(back_button)

	var header_spacer := Control.new()
	header_spacer.name = "WorksiteHeaderSpacer"
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(header_spacer)

	var progress_container := VBoxContainer.new()
	progress_container.name = "WorksiteProgress"
	progress_container.custom_minimum_size = Vector2(_scaled(160.0), 0.0)
	progress_container.size_flags_horizontal = Control.SIZE_SHRINK_END
	progress_container.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress_container.alignment = BoxContainer.ALIGNMENT_CENTER
	progress_container.add_theme_constant_override("separation", 3)
	progress_container.set_meta("worksite_mode", "single_stage_configuration")
	progress_container.set_meta("single_stage_progress", 1.0)
	top_bar.add_child(progress_container)

	worksite_status_caption = Label.new()
	worksite_status_caption.name = "BuildingWorksiteStatusCaption"
	worksite_status_caption.text = "BUILDING WORKSITE"
	worksite_status_caption.add_theme_font_size_override("font_size", _scaled_font(10))
	worksite_status_caption.add_theme_color_override("font_color", TEXT_MUTED)
	worksite_status_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	worksite_status_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_container.add_child(worksite_status_caption)

	worksite_status_value = Label.new()
	worksite_status_value.name = "BuildingWorksiteStatusValue"
	worksite_status_value.text = "CONFIGURATION"
	worksite_status_value.add_theme_font_size_override("font_size", _scaled_font(13))
	worksite_status_value.add_theme_color_override("font_color", ACCENT)
	worksite_status_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	worksite_status_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_container.add_child(worksite_status_value)

	worksite_progress_bar = ProgressBar.new()
	worksite_progress_bar.name = "WorksiteProgressBar"
	worksite_progress_bar.custom_minimum_size = Vector2(0.0, 7.0)
	worksite_progress_bar.min_value = 0.0
	worksite_progress_bar.max_value = 1.0
	worksite_progress_bar.value = 1.0
	worksite_progress_bar.show_percentage = false
	var progress_fill := StyleBoxFlat.new()
	progress_fill.bg_color = ACCENT
	progress_fill.set_corner_radius_all(4)
	var progress_track := StyleBoxFlat.new()
	progress_track.bg_color = Color("#414345")
	progress_track.set_corner_radius_all(4)
	worksite_progress_bar.add_theme_stylebox_override("fill", progress_fill)
	worksite_progress_bar.add_theme_stylebox_override("background", progress_track)
	progress_container.add_child(worksite_progress_bar)

	frame_container = MarginContainer.new()
	frame_container.name = "BuildingWorksiteFrame"
	frame_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# This full-screen margin container must not sit on top of the header's
	# Back button. Its child controls keep receiving input normally.
	frame_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame_container.set_meta("worksite_navigation_passthrough", true)
	screen_root.add_child(frame_container)

	page_root = VBoxContainer.new()
	page_root.name = "WorksiteMainContent"
	page_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_root.add_theme_constant_override("separation", roundi(_scaled(8.0)))
	page_root.set_meta("building_configuration_content", true)
	frame_container.add_child(page_root)
	main_content = page_root

	workspace = BoxContainer.new()
	workspace.name = "BuildingWorksiteWorkspace"
	workspace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	workspace.set_meta("phone_creation_workspace_structure", true)
	page_root.add_child(workspace)

	preview_region = Control.new()
	preview_region.name = "BuildingPreviewRegion"
	preview_region.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_region.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_region.size_flags_stretch_ratio = 1.12
	preview_region.set_meta("live_building_preview", true)
	preview_region.set_meta("configuration_preview_only", true)
	workspace.add_child(preview_region)
	_build_building_preview()

	right_panel_column = VBoxContainer.new()
	right_panel_column.name = "BuildingConfigurationPanel"
	right_panel_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel_column.size_flags_stretch_ratio = 0.88
	right_panel_column.add_theme_constant_override("separation", roundi(_scaled(8.0)))
	workspace.add_child(right_panel_column)

	selection_scroll = ScrollContainer.new()
	selection_scroll.name = "BuildingConfigurationScroll"
	selection_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selection_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	selection_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	selection_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var selection_scroll_bar := selection_scroll.get_v_scroll_bar()
	selection_scroll_bar.modulate = Color(1.0, 1.0, 1.0, 0.0)
	selection_scroll_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	selection_region = MarginContainer.new()
	selection_region.name = "BuildingConfigurationRegion"
	selection_region.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selection_region.size_flags_vertical = Control.SIZE_EXPAND_FILL
	selection_region.add_theme_constant_override("margin_left", 24)
	selection_region.add_theme_constant_override("margin_right", 24)
	selection_region.add_theme_constant_override("margin_top", 20)
	selection_region.add_theme_constant_override("margin_bottom", 20)
	selection_scroll.add_child(selection_region)
	right_panel_column.add_child(selection_scroll)

	worksite_footer = VBoxContainer.new()
	worksite_footer.name = "WorksiteFooter"
	worksite_footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	worksite_footer.offset_left = 20.0
	worksite_footer.offset_top = -74.0
	worksite_footer.offset_right = -20.0
	worksite_footer.offset_bottom = -20.0
	worksite_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	worksite_footer.set_meta("worksite_role", "configuration_actions")
	screen_root.add_child(worksite_footer)


func _build_building_preview() -> void:
	preview_container = SubViewportContainer.new()
	preview_container.name = "BuildingPreviewViewportContainer"
	preview_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_container.stretch = true
	preview_container.mouse_filter = Control.MOUSE_FILTER_STOP
	preview_container.gui_input.connect(Callable(self, "_on_building_preview_gui_input"))
	preview_container.set_meta("preview_role", "transparent_rotatable_building_preview")
	preview_container.set_meta("drag_to_rotate_enabled", true)

	preview_viewport = SubViewport.new()
	preview_viewport.name = "BuildingPreviewViewport"
	preview_viewport.size = Vector2i(640, 420)
	preview_viewport.own_world_3d = true
	preview_viewport.transparent_bg = true
	preview_viewport.msaa_3d = Viewport.MSAA_DISABLED
	preview_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	preview_container.add_child(preview_viewport)
	preview_region.add_child(preview_container)
	preview_region.set_meta("uses_shared_worksite_backdrop", true)
	preview_region.set_meta("building_preview_rotatable", true)

	preview_world = Node3D.new()
	preview_world.name = "BuildingPreviewWorld"
	preview_viewport.add_child(preview_world)

	var environment_node := WorldEnvironment.new()
	environment_node.name = "BuildingPreviewEnvironment"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.0, 0.0, 0.0, 0.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#D5D0C7")
	environment.ambient_light_energy = 0.82
	environment_node.environment = environment
	preview_world.add_child(environment_node)

	var key_light := DirectionalLight3D.new()
	key_light.name = "BuildingPreviewKeyLight"
	key_light.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	key_light.light_color = Color("#FFF8EC")
	key_light.light_energy = 1.25
	key_light.shadow_enabled = false
	preview_world.add_child(key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.name = "BuildingPreviewFillLight"
	fill_light.rotation_degrees = Vector3(-18.0, 145.0, 0.0)
	fill_light.light_color = Color("#C5D5E0")
	fill_light.light_energy = 0.48
	fill_light.shadow_enabled = false
	preview_world.add_child(fill_light)

	preview_camera = Camera3D.new()
	preview_camera.name = "BuildingPreviewCamera"
	preview_camera.fov = 38.0
	preview_camera.near = 0.1
	preview_camera.current = true
	preview_world.add_child(preview_camera)
	_apply_building_preview_camera_orbit()

	preview_model_root = Node3D.new()
	preview_model_root.name = "BuildingPreviewModel"
	preview_world.add_child(preview_model_root)

	preview_caption = Label.new()
	preview_caption.name = "BuildingPreviewCaption"
	preview_caption.text = "3D BUILDING PREVIEW  ·  DRAG TO ROTATE"
	preview_caption.anchor_left = 0.0
	preview_caption.anchor_top = 0.0
	preview_caption.anchor_right = 1.0
	preview_caption.anchor_bottom = 0.0
	preview_caption.offset_left = 14.0
	preview_caption.offset_top = 12.0
	preview_caption.offset_right = -14.0
	preview_caption.offset_bottom = 36.0
	preview_caption.add_theme_font_size_override("font_size", _scaled_font(12))
	preview_caption.add_theme_color_override("font_color", Color("#EEE9DF"))
	preview_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_region.add_child(preview_caption)

	preview_details = Label.new()
	preview_details.name = "BuildingPreviewDetails"
	preview_details.anchor_left = 0.0
	preview_details.anchor_top = 1.0
	preview_details.anchor_right = 1.0
	preview_details.anchor_bottom = 1.0
	preview_details.offset_left = 14.0
	preview_details.offset_top = -84.0
	preview_details.offset_right = -14.0
	preview_details.offset_bottom = -58.0
	preview_details.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	preview_details.add_theme_font_size_override("font_size", _scaled_font(11))
	preview_details.add_theme_color_override("font_color", Color("#D8D2C8"))
	preview_details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_region.add_child(preview_details)

	preview_cost_panel = PanelContainer.new()
	preview_cost_panel.name = "BuildingPreviewLiveCostPanel"
	preview_cost_panel.anchor_left = 0.0
	preview_cost_panel.anchor_top = 1.0
	preview_cost_panel.anchor_right = 1.0
	preview_cost_panel.anchor_bottom = 1.0
	preview_cost_panel.offset_left = 14.0
	preview_cost_panel.offset_top = -52.0
	preview_cost_panel.offset_right = -14.0
	preview_cost_panel.offset_bottom = -10.0
	preview_cost_panel.custom_minimum_size.y = _scaled(42.0)
	preview_cost_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_cost_panel.set_meta("live_configuration_cost_display", true)
	var live_cost_style := StyleBoxFlat.new()
	live_cost_style.bg_color = Color(0.035, 0.045, 0.055, 0.96)
	live_cost_style.border_color = Color("#80663F")
	live_cost_style.set_border_width_all(1)
	live_cost_style.border_width_top = 2
	live_cost_style.set_corner_radius_all(9)
	live_cost_style.content_margin_left = _scaled(10.0)
	live_cost_style.content_margin_right = _scaled(10.0)
	live_cost_style.content_margin_top = _scaled(6.0)
	live_cost_style.content_margin_bottom = _scaled(6.0)
	preview_cost_panel.add_theme_stylebox_override("panel", live_cost_style)
	preview_cost_label = Label.new()
	preview_cost_label.name = "BuildingPreviewLiveCost"
	preview_cost_label.text = "TOTAL BUILDING COST · $0"
	preview_cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	preview_cost_label.add_theme_font_size_override("font_size", _scaled_font(14))
	preview_cost_label.add_theme_color_override("font_color", Color("#F0C98F"))
	preview_cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_cost_panel.add_child(preview_cost_label)
	preview_region.add_child(preview_cost_panel)


func _on_building_preview_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		preview_drag_active = event.pressed
		if event.pressed:
			preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		else:
			preview_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		preview_container.accept_event()
	elif event is InputEventScreenDrag and preview_drag_active:
		_rotate_building_preview(event.relative)
		preview_container.accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		preview_drag_active = event.pressed
		if event.pressed:
			preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		else:
			preview_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		preview_container.accept_event()
	elif event is InputEventMouseMotion and preview_drag_active:
		_rotate_building_preview(event.relative)
		preview_container.accept_event()


func _rotate_building_preview(relative: Vector2) -> void:
	if not is_instance_valid(preview_camera):
		return
	preview_orbit_yaw = wrapf(preview_orbit_yaw - relative.x * 0.009, -TAU, TAU)
	preview_orbit_pitch = clampf(
		preview_orbit_pitch + relative.y * 0.006,
		deg_to_rad(5.0),
		deg_to_rad(62.0)
	)
	_apply_building_preview_camera_orbit()
	if is_instance_valid(preview_viewport):
		preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _apply_building_preview_camera_orbit() -> void:
	if not is_instance_valid(preview_camera):
		return
	var horizontal_radius := cos(preview_orbit_pitch)
	var camera_direction := Vector3(
		sin(preview_orbit_yaw) * horizontal_radius,
		sin(preview_orbit_pitch),
		cos(preview_orbit_yaw) * horizontal_radius
	).normalized()
	preview_camera.position = preview_camera_target + camera_direction * preview_camera_distance
	preview_camera.far = maxf(100.0, preview_camera_distance * 3.0)
	preview_camera.look_at(preview_camera_target, Vector3.UP)

func _get_building_preview_configuration() -> Dictionary:
	return {
		"floor_count": selected_floor_count,
		"construction_worker_count": selected_construction_worker_count,
		"floor_cost_rate_per_square_metre_per_floor": BuildingCostEngineScript.FLOOR_COST_PER_SQUARE_METRE,
		"floor_cost_breakdown": BuildingCostEngineScript.get_floor_cost_breakdown(building_width_metres, building_depth_metres, selected_floor_count),
		"floor_total_cost": BuildingCostEngineScript.get_floor_cost(building_width_metres, building_depth_metres, selected_floor_count),
		"floor_design_cost_rate_per_square_metre": BuildingCostEngineScript.FLOOR_DESIGN_COST_PER_SQUARE_METRE,
		"floor_design_cost_breakdown": BuildingCostEngineScript.get_floor_design_cost_breakdown(building_width_metres, building_depth_metres, selected_floor_count),
		"floor_design_total_cost": BuildingCostEngineScript.get_floor_design_cost(building_width_metres, building_depth_metres, selected_floor_count),
		"floor_color_cost_rate_per_square_metre": BuildingCostEngineScript.FLOOR_COLOR_COST_PER_SQUARE_METRE,
		"floor_color_cost_breakdown": BuildingCostEngineScript.get_floor_color_cost_breakdown(building_width_metres, building_depth_metres, selected_floor_count),
		"floor_color_total_cost": BuildingCostEngineScript.get_floor_color_cost(building_width_metres, building_depth_metres, selected_floor_count),
		"exterior_paint_cost_breakdown": BuildingCostEngineScript.get_exterior_paint_cost_breakdown(building_width_metres, building_depth_metres, selected_floor_count, selected_exterior_paint_gradient_enabled),
		"exterior_paint_total_cost": BuildingCostEngineScript.get_exterior_paint_cost(building_width_metres, building_depth_metres, selected_floor_count, selected_exterior_paint_gradient_enabled),
		"interior_paint_cost_breakdown": BuildingCostEngineScript.get_interior_paint_cost_breakdown(building_width_metres, building_depth_metres, selected_floor_count, selected_interior_paint_gradient_enabled),
		"interior_paint_total_cost": BuildingCostEngineScript.get_interior_paint_cost(building_width_metres, building_depth_metres, selected_floor_count, selected_interior_paint_gradient_enabled),
		"rooms_per_floor": selected_rooms_per_floor,
		"rooms_per_floor_cost_rate": BuildingCostEngineScript.ROOM_COST_PER_ROOM_PER_FLOOR,
		"rooms_per_floor_total_cost": BuildingCostEngineScript.get_rooms_per_floor_cost(selected_floor_count, selected_rooms_per_floor),
		"stairs_enabled": selected_stairs_enabled,
		"elevators_enabled": selected_elevators_enabled,
		"staircase_count": selected_staircase_count,
		"elevator_count": selected_elevator_count,
		"building_width_metres": roundi(building_width_metres),
		"building_depth_metres": roundi(building_depth_metres),
		"building_cost_breakdown": BuildingCostEngineScript.get_dimensions_breakdown(building_width_metres, building_depth_metres),
		"building_dimensions_cost": BuildingCostEngineScript.get_dimensions_cost(building_width_metres, building_depth_metres),
		"door_type": selected_door_type,
		"door_design": selected_door_design,
		"door_count": int(_get_door_upgrade_breakdown()["total_configurable_door_count"]),
		"sliding_door_upgrade_rate_per_door": BuildingCostEngineScript.SLIDING_DOOR_UPGRADE_COST_PER_DOOR,
		"sliding_door_upgrade_cost": int(_get_door_upgrade_breakdown()["sliding_upgrade_cost"]),
		"door_design_upgrade_rate_per_door": BuildingCostEngineScript.DOOR_DESIGN_UPGRADE_COST_PER_DOOR,
		"door_design_upgrade_cost": int(_get_door_upgrade_breakdown()["door_design_upgrade_cost"]),
		"total_door_upgrade_cost": int(_get_door_upgrade_breakdown()["total_door_upgrade_cost"]),
		"door_upgrade_breakdown": _get_door_upgrade_breakdown(),
		"building_body_type": selected_building_body_type,
		"building_body_type_cost_rate_per_square_metre": BuildingCostEngineScript.SKYSCRAPER_BODY_COST_PER_SQUARE_METRE,
		"building_body_type_cost_breakdown": _get_building_body_type_cost_breakdown(),
		"building_body_type_cost": int(_get_building_body_type_cost_breakdown()["total"]),
		"balcony_enabled": selected_balcony_enabled,
		"balcony_layout": "Continuous Perimeter" if selected_balcony_enabled else "Disabled",
		"balcony_cost_rate_per_square_metre": BuildingCostEngineScript.BALCONY_COST_PER_SQUARE_METRE,
		"balcony_cost_breakdown": _get_balcony_cost_breakdown(),
		"balcony_cost": int(_get_balcony_cost_breakdown()["total"]),
		"exterior_paint_color": selected_exterior_paint_color,
		"interior_paint_color": selected_interior_paint_color,
		"exterior_paint_gradient_enabled": selected_exterior_paint_gradient_enabled,
		"exterior_paint_gradient_color": selected_exterior_paint_gradient_color,
		"exterior_paint_gradient_direction": selected_exterior_paint_gradient_direction,
		"interior_paint_gradient_enabled": selected_interior_paint_gradient_enabled,
		"interior_paint_gradient_color": selected_interior_paint_gradient_color,
		"interior_paint_gradient_direction": selected_interior_paint_gradient_direction,
		"floor_design": selected_floor_design,
		"floor_color": selected_floor_color
	}


func _get_building_exterior_preview_configuration(configuration: Dictionary) -> Dictionary:
	# Interior paint, floor finishes, lift/stair counts and room construction do
	# not change this miniature, so they are intentionally excluded from its cache.
	return {
		"floor_count": int(configuration.get("floor_count", 10)),
		"rooms_per_floor": int(configuration.get("rooms_per_floor", 12)),
		"building_width_metres": float(configuration.get("building_width_metres", 48.0)),
		"building_depth_metres": float(configuration.get("building_depth_metres", 32.0)),
		"building_body_type": str(configuration.get("building_body_type", "Conventional Body")),
		"balcony_enabled": bool(configuration.get("balcony_enabled", false)),
		"door_type": str(configuration.get("door_type", "Push/Pull")),
		"door_design": str(configuration.get("door_design", "Metal")),
		"exterior_paint_color": str(configuration.get("exterior_paint_color", DEFAULT_EXTERIOR_PAINT_COLOR)),
		"exterior_paint_gradient_enabled": bool(configuration.get("exterior_paint_gradient_enabled", false)),
		"exterior_paint_gradient_color": str(configuration.get("exterior_paint_gradient_color", DEFAULT_PAINT_GRADIENT_COLOR)),
		"exterior_paint_gradient_direction": int(configuration.get("exterior_paint_gradient_direction", 0))
	}


func _create_preview_exterior_material(configuration: Dictionary, building_size: Vector3) -> Material:
	var is_skyscraper := str(configuration.get("building_body_type", DEFAULT_BUILDING_BODY_TYPE)) == "Skyscraper Body"
	var base_color := Color("#080D12") if is_skyscraper else Color(
		str(configuration.get("exterior_paint_color", DEFAULT_EXTERIOR_PAINT_COLOR))
	)
	var gradient_enabled := bool(configuration.get("exterior_paint_gradient_enabled", false)) and not is_skyscraper
	if gradient_enabled:
		var exterior_shader := Shader.new()
		exterior_shader.code = """
shader_type spatial;

uniform vec4 base_color : source_color = vec4(0.77, 0.76, 0.73, 1.0);
uniform vec4 gradient_color : source_color = vec4(0.32, 0.43, 0.99, 1.0);
uniform bool gradient_enabled = false;
uniform int gradient_direction = 0;
uniform vec3 building_bounds = vec3(48.0, 36.0, 32.0);

varying vec3 preview_local_position;

void vertex() {
	preview_local_position = VERTEX;
}

void fragment() {
	vec3 normalized_position = clamp(
		preview_local_position / max(building_bounds, vec3(0.001)) + vec3(0.5),
		vec3(0.0),
		vec3(1.0)
	);
	float blend_amount = normalized_position.y;
	if (gradient_direction == 1) {
		blend_amount = normalized_position.x;
	} else if (gradient_direction == 2) {
		blend_amount = clamp((normalized_position.x + normalized_position.y) * 0.5, 0.0, 1.0);
	} else if (gradient_direction == 3) {
		blend_amount = clamp(distance(normalized_position.xz, vec2(0.5)) * 1.4142, 0.0, 1.0);
	}
	ALBEDO = gradient_enabled ? mix(base_color.rgb, gradient_color.rgb, blend_amount) : base_color.rgb;
	ROUGHNESS = 0.78;
	METALLIC = 0.04;
}
"""
		var shader_material := ShaderMaterial.new()
		shader_material.shader = exterior_shader
		shader_material.set_shader_parameter("base_color", base_color)
		shader_material.set_shader_parameter(
			"gradient_color",
			Color(str(configuration.get("exterior_paint_gradient_color", DEFAULT_PAINT_GRADIENT_COLOR)))
		)
		shader_material.set_shader_parameter("gradient_enabled", true)
		shader_material.set_shader_parameter(
			"gradient_direction",
			clampi(int(configuration.get("exterior_paint_gradient_direction", 0)), 0, 3)
		)
		shader_material.set_shader_parameter("building_bounds", building_size)
		return shader_material

	var material := StandardMaterial3D.new()
	material.albedo_color = base_color
	material.roughness = 0.78
	material.metallic = 0.04 if not is_skyscraper else 0.16
	return material


func _build_preview_box_batch(
	parent: Node3D,
	node_name: String,
	boxes: Array[Dictionary],
	material: Material
) -> MeshInstance3D:
	if boxes.is_empty():
		return null
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	var surface_tool := SurfaceTool.new()
	surface_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for box_data in boxes:
		var box_size: Vector3 = box_data.get("size", Vector3.ONE)
		var box_position: Vector3 = box_data.get("position", Vector3.ZERO)
		var box_transform := Transform3D(Basis().scaled(box_size), box_position)
		surface_tool.append_from(unit_box, 0, box_transform)
	var combined_mesh := surface_tool.commit()
	if combined_mesh == null or combined_mesh.get_surface_count() == 0:
		return null
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = combined_mesh
	instance.material_override = material
	instance.set_meta("batched_box_count", boxes.size())
	parent.add_child(instance)
	return instance


func _create_lightweight_exterior_preview(configuration: Dictionary) -> bool:
	if not is_instance_valid(preview_model_root):
		return false

	var floor_to_floor_height := 3.8
	var floor_count := clampi(int(configuration.get("floor_count", 10)), 1, 30)
	var room_count := clampi(int(configuration.get("rooms_per_floor", 12)), 2, MAX_ROOMS_PER_FLOOR)
	var building_width := maxf(10.0, float(configuration.get("building_width_metres", 48.0)))
	var building_depth := maxf(10.0, float(configuration.get("building_depth_metres", 32.0)))
	var building_height := float(floor_count) * floor_to_floor_height
	var body_type := str(configuration.get("building_body_type", DEFAULT_BUILDING_BODY_TYPE))
	var is_skyscraper := body_type == "Skyscraper Body"
	var balcony_enabled := bool(configuration.get("balcony_enabled", false)) and floor_count > 1

	var geometry_root := Node3D.new()
	geometry_root.name = "BuildingPreviewGeometry"
	geometry_root.set_meta("floor_count", floor_count)
	geometry_root.set_meta("footprint_metres", Vector2(building_width, building_depth))
	geometry_root.set_meta("building_body_type", body_type)
	geometry_root.set_meta("balcony_enabled", balcony_enabled)
	geometry_root.set_meta("exterior_only", true)
	geometry_root.set_meta("interior_geometry_generated", false)
	geometry_root.set_meta("collision_geometry_generated", false)
	geometry_root.set_meta("preview_floor_to_floor_height_metres", floor_to_floor_height)

	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(building_width, building_height, building_depth)
	var body_instance := MeshInstance3D.new()
	body_instance.name = "BuildingPreviewBody"
	body_instance.mesh = body_mesh
	body_instance.position.y = building_height * 0.5
	body_instance.material_override = _create_preview_exterior_material(
		configuration,
		Vector3(building_width, building_height, building_depth)
	)
	geometry_root.add_child(body_instance)

	var glazing_boxes: Array[Dictionary] = []
	var facade_detail_boxes: Array[Dictionary] = []
	var balcony_deck_boxes: Array[Dictionary] = []
	var balcony_glass_boxes: Array[Dictionary] = []
	var entrance_door_boxes: Array[Dictionary] = []

	var front_window_columns := clampi(int(ceil(sqrt(float(room_count)))), 3, 7)
	var side_window_columns := clampi(int(ceil(sqrt(float(room_count)) * 0.65)), 2, 4)
	var front_cell_width := building_width * 0.84 / float(front_window_columns)
	var side_cell_depth := building_depth * 0.82 / float(side_window_columns)
	var window_height := 2.45 if is_skyscraper else 1.55
	var window_width_ratio := 0.80 if is_skyscraper else 0.70
	var window_center_offset := floor_to_floor_height * 0.54

	for floor_index in range(floor_count):
		var window_y := float(floor_index) * floor_to_floor_height + window_center_offset
		for bay_index in range(front_window_columns):
			if floor_index == 0 and bay_index == floori(float(front_window_columns) * 0.5):
				continue
			var x_position := -building_width * 0.42 + (float(bay_index) + 0.5) * front_cell_width
			var pane_width := front_cell_width * window_width_ratio
			for side_sign in [-1.0, 1.0]:
				glazing_boxes.append({
					"position": Vector3(x_position, window_y, side_sign * (building_depth * 0.5 + 0.045)),
					"size": Vector3(pane_width, window_height, 0.07)
				})
		for bay_index in range(side_window_columns):
			var z_position := -building_depth * 0.41 + (float(bay_index) + 0.5) * side_cell_depth
			var pane_depth := side_cell_depth * window_width_ratio
			for side_sign in [-1.0, 1.0]:
				glazing_boxes.append({
					"position": Vector3(side_sign * (building_width * 0.5 + 0.045), window_y, z_position),
					"size": Vector3(0.07, window_height, pane_depth)
				})

	for floor_index in range(1, floor_count):
		var band_y := float(floor_index) * floor_to_floor_height
		for side_sign in [-1.0, 1.0]:
			facade_detail_boxes.append({
				"position": Vector3(0.0, band_y, side_sign * (building_depth * 0.5 + 0.045)),
				"size": Vector3(building_width + 0.10, 0.09, 0.08)
			})
			facade_detail_boxes.append({
				"position": Vector3(side_sign * (building_width * 0.5 + 0.045), band_y, 0.0),
				"size": Vector3(0.08, 0.09, building_depth + 0.10)
			})

	var door_width := clampf(building_width * 0.055, 1.8, 2.5)
	var entrance_z := building_depth * 0.5 + 0.09
	var door_design := str(configuration.get("door_design", DEFAULT_DOOR_DESIGN))
	if str(configuration.get("door_type", "Push/Pull")) == "Sliding":
		for leaf_index in range(2):
			var leaf_x := (-1.0 if leaf_index == 0 else 1.0) * door_width * 0.255
			entrance_door_boxes.append({
				"position": Vector3(leaf_x, 1.24, entrance_z),
				"size": Vector3(door_width * 0.48, 2.48, 0.10)
			})
	else:
		entrance_door_boxes.append({
			"position": Vector3(0.0, 1.24, entrance_z),
			"size": Vector3(door_width, 2.48, 0.10)
		})
	facade_detail_boxes.append({
		"position": Vector3(-door_width * 0.5 - 0.07, 1.30, entrance_z),
		"size": Vector3(0.12, 2.72, 0.14)
	})
	facade_detail_boxes.append({
		"position": Vector3(door_width * 0.5 + 0.07, 1.30, entrance_z),
		"size": Vector3(0.12, 2.72, 0.14)
	})
	facade_detail_boxes.append({
		"position": Vector3(0.0, 2.66, entrance_z),
		"size": Vector3(door_width + 0.26, 0.14, 0.14)
	})

	if balcony_enabled:
		var balcony_extension := 1.45
		for floor_index in range(1, floor_count):
			var floor_base := float(floor_index) * floor_to_floor_height
			var deck_y := floor_base + 0.10
			var rail_y := floor_base + 0.96
			for side_sign in [-1.0, 1.0]:
				balcony_deck_boxes.append({
					"position": Vector3(0.0, deck_y, side_sign * (building_depth * 0.5 + balcony_extension * 0.5)),
					"size": Vector3(building_width + balcony_extension * 2.0, 0.16, balcony_extension)
				})
				balcony_deck_boxes.append({
					"position": Vector3(side_sign * (building_width * 0.5 + balcony_extension * 0.5), deck_y, 0.0),
					"size": Vector3(balcony_extension, 0.16, building_depth)
				})
				balcony_glass_boxes.append({
					"position": Vector3(0.0, rail_y, side_sign * (building_depth * 0.5 + balcony_extension)),
					"size": Vector3(building_width + balcony_extension * 2.0, 0.92, 0.06)
				})
				balcony_glass_boxes.append({
					"position": Vector3(side_sign * (building_width * 0.5 + balcony_extension), rail_y, 0.0),
					"size": Vector3(0.06, 0.92, building_depth)
				})

	var glazing_material := StandardMaterial3D.new()
	glazing_material.albedo_color = Color("#193B52")
	glazing_material.roughness = 0.26
	glazing_material.metallic = 0.18

	var facade_detail_material := StandardMaterial3D.new()
	facade_detail_material.albedo_color = Color("#171D22") if is_skyscraper else Color("#34383A")
	facade_detail_material.roughness = 0.72
	facade_detail_material.metallic = 0.12

	var deck_material := StandardMaterial3D.new()
	deck_material.albedo_color = Color("#505153")
	deck_material.roughness = 0.88

	var balcony_glass_material := StandardMaterial3D.new()
	balcony_glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	balcony_glass_material.albedo_color = Color(0.16, 0.31, 0.41, 0.58)
	balcony_glass_material.roughness = 0.28
	balcony_glass_material.metallic = 0.12

	var door_material := StandardMaterial3D.new()
	match door_design:
		"Glass":
			door_material.albedo_color = Color("#193B52")
			door_material.roughness = 0.24
			door_material.metallic = 0.16
		"Wood":
			door_material.albedo_color = Color("#745238")
			door_material.roughness = 0.72
		_:
			door_material.albedo_color = Color("#343A40")
			door_material.roughness = 0.58
			door_material.metallic = 0.24

	_build_preview_box_batch(geometry_root, "BuildingPreviewGlazing", glazing_boxes, glazing_material)
	_build_preview_box_batch(geometry_root, "BuildingPreviewFacadeDetails", facade_detail_boxes, facade_detail_material)
	_build_preview_box_batch(geometry_root, "BuildingPreviewBalconyDecks", balcony_deck_boxes, deck_material)
	_build_preview_box_batch(geometry_root, "BuildingPreviewBalconyGlass", balcony_glass_boxes, balcony_glass_material)
	_build_preview_box_batch(geometry_root, "BuildingPreviewEntranceDoors", entrance_door_boxes, door_material)

	var roof_visible := floor_count <= 4
	if roof_visible:
		var roof_mesh := BoxMesh.new()
		roof_mesh.size = Vector3(building_width + 0.9, 0.28, building_depth + 0.9)
		var roof_instance := MeshInstance3D.new()
		roof_instance.name = "BuildingPreviewRoof"
		roof_instance.mesh = roof_mesh
		roof_instance.position.y = building_height + 0.12
		roof_instance.material_override = facade_detail_material
		geometry_root.add_child(roof_instance)

	var generated_box_count := 1 + glazing_boxes.size() + facade_detail_boxes.size() + balcony_deck_boxes.size() + balcony_glass_boxes.size() + entrance_door_boxes.size()
	if roof_visible:
		generated_box_count += 1
	geometry_root.set_meta("generated_box_count", generated_box_count)
	geometry_root.set_meta("window_panel_count", glazing_boxes.size())
	geometry_root.set_meta("balcony_level_count", floor_count - 1 if balcony_enabled else 0)
	geometry_root.set_meta("roof_visible", roof_visible)
	geometry_root.set_meta("mesh_batch_count", geometry_root.get_child_count())
	geometry_root.set_meta("generation_source", "BuildingWorksite._create_lightweight_exterior_preview")
	preview_model_root.add_child(geometry_root)
	preview_geometry_root = geometry_root
	set_meta("building_preview_uses_lightweight_exterior", true)
	set_meta("building_preview_uses_test_factory_geometry", false)
	set_meta("building_preview_generation_source", "BuildingWorksite._create_lightweight_exterior_preview")
	set_meta("building_preview_error", "")
	return true


func _fit_building_preview_camera(configuration: Dictionary) -> void:
	if not is_instance_valid(preview_camera):
		return
	var footprint_width := float(configuration.get("building_width_metres", 48.0))
	var footprint_depth := float(configuration.get("building_depth_metres", 32.0))
	var floors := int(configuration.get("floor_count", 10))
	var building_height := float(floors) * 3.8
	var roof_rise := 0.7 if floors <= 4 else 0.0
	var balcony_extension := 1.45 if bool(configuration.get("balcony_enabled", false)) else 0.0
	var overall_width := footprint_width + balcony_extension * 2.0
	var overall_depth := footprint_depth + balcony_extension * 2.0
	var overall_height := building_height + roof_rise
	preview_camera_target = Vector3(0.0, overall_height * 0.48, 0.0)
	var half_extents := Vector3(overall_width * 0.5, overall_height * 0.5, overall_depth * 0.5)
	var bounding_radius := half_extents.length()
	var aspect_ratio := float(preview_viewport.size.x) / maxf(1.0, float(preview_viewport.size.y))
	var vertical_half_fov := deg_to_rad(preview_camera.fov * 0.5)
	var horizontal_half_fov := atan(tan(vertical_half_fov) * maxf(0.1, aspect_ratio))
	var limiting_half_fov := minf(vertical_half_fov, horizontal_half_fov)
	preview_camera_distance = bounding_radius / maxf(0.1, sin(limiting_half_fov)) * 1.08
	_apply_building_preview_camera_orbit()


func _refresh_building_preview() -> void:
	if preview_refresh_pending:
		return
	preview_refresh_pending = true
	call_deferred("_refresh_building_preview_now")


func _refresh_building_preview_now() -> void:
	preview_refresh_pending = false
	if not is_instance_valid(preview_model_root):
		return
	var configuration := _get_building_preview_configuration()
	var exterior_configuration := _get_building_exterior_preview_configuration(configuration)
	if not is_instance_valid(preview_geometry_root) or exterior_configuration != preview_configuration_cache:
		if is_instance_valid(preview_geometry_root):
			preview_geometry_root.free()
			preview_geometry_root = null
		if not _create_lightweight_exterior_preview(exterior_configuration):
			if is_instance_valid(preview_caption):
				preview_caption.text = "BUILDING PREVIEW UNAVAILABLE"
			set_meta("building_preview_last_update_valid", false)
			return
		preview_configuration_cache = exterior_configuration.duplicate(true)
		set_meta("building_preview_last_update_valid", true)
		if is_instance_valid(preview_caption):
			preview_caption.text = "3D BUILDING PREVIEW  ·  DRAG TO ROTATE"

	var footprint_width := float(configuration.get("building_width_metres", 48.0))
	var footprint_depth := float(configuration.get("building_depth_metres", 32.0))
	if is_instance_valid(preview_details):
		preview_details.text = "%d FLOORS  ·  %d M × %d M  ·  %d ROOMS / FLOOR  ·  %s" % [
			int(configuration.get("floor_count", 10)),
			roundi(footprint_width),
			roundi(footprint_depth),
			int(configuration.get("rooms_per_floor", 12)),
			"SKYSCRAPER" if str(configuration.get("building_body_type", "Conventional Body")) == "Skyscraper Body" else "CONVENTIONAL"
		]
	if is_instance_valid(preview_geometry_root):
		preview_geometry_root.set_meta("configuration", configuration.duplicate(true))
	_fit_building_preview_camera(configuration)
	set_meta("building_preview_floor_count", int(configuration.get("floor_count", 10)))
	set_meta("building_preview_width_metres", roundi(footprint_width))
	set_meta("building_preview_depth_metres", roundi(footprint_depth))
	set_meta("building_preview_body_type", str(configuration.get("building_body_type", DEFAULT_BUILDING_BODY_TYPE)))
	set_meta("building_preview_balcony_enabled", bool(configuration.get("balcony_enabled", false)))
	set_meta("building_preview_configuration", configuration.duplicate(true))
	if is_instance_valid(preview_viewport):
		preview_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _build_configuration_controls() -> void:
	if not is_instance_valid(selection_scroll):
		return
	configuration_stack = VBoxContainer.new()
	configuration_stack.name = "BuildingConfigurationControls"
	configuration_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	configuration_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	configuration_stack.add_theme_constant_override("separation", roundi(_scaled(12.0)))
	configuration_stack.set_meta("configuration_controls_added", true)
	configuration_stack.set_meta("vertical_scroll_when_needed", true)
	configuration_stack.set_meta("phone_creation_control_stack", true)
	selection_region.add_child(configuration_stack)

	component_grid = GridContainer.new()
	component_grid.name = "BuildingConfigurationGrid"
	component_grid.columns = 2
	component_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	component_grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	component_grid.add_theme_constant_override("h_separation", roundi(_scaled(8.0)))
	component_grid.add_theme_constant_override("v_separation", roundi(_scaled(8.0)))
	component_grid.set_meta("two_column_worksite_controls", true)
	configuration_stack.add_child(component_grid)
	configuration_buttons.clear()

	floor_count_button = _create_configuration_button("BuildingFloorCountButton", _open_floor_count_picker)
	component_grid.add_child(floor_count_button)
	configuration_buttons.append(floor_count_button)

	building_body_type_button = _create_configuration_button("BuildingBodyTypeButton", _open_building_body_type_picker)
	component_grid.add_child(building_body_type_button)
	configuration_buttons.append(building_body_type_button)

	rooms_per_floor_button = _create_configuration_button("BuildingRoomsPerFloorButton", _open_rooms_per_floor_picker)
	component_grid.add_child(rooms_per_floor_button)
	configuration_buttons.append(rooms_per_floor_button)

	building_width_button = _create_configuration_button("BuildingWidthButton", _open_building_width_picker)
	component_grid.add_child(building_width_button)
	configuration_buttons.append(building_width_button)

	building_depth_button = _create_configuration_button("BuildingDepthButton", _open_building_depth_picker)
	component_grid.add_child(building_depth_button)
	configuration_buttons.append(building_depth_button)

	door_type_button = _create_configuration_button("BuildingDoorTypeButton", _open_door_type_picker)
	component_grid.add_child(door_type_button)
	configuration_buttons.append(door_type_button)

	balcony_button = _create_configuration_button("BuildingBalconyButton", _open_balcony_picker)
	component_grid.add_child(balcony_button)
	configuration_buttons.append(balcony_button)

	floor_design_button = _create_configuration_button("BuildingFloorDesignButton", _open_floor_design_picker)
	component_grid.add_child(floor_design_button)
	configuration_buttons.append(floor_design_button)

	paint_button = _create_configuration_button("BuildingPaintButton", _open_paint_picker)
	component_grid.add_child(paint_button)
	configuration_buttons.append(paint_button)

	vertical_access_button = _create_configuration_button("BuildingVerticalAccessButton", _open_vertical_access_picker)
	component_grid.add_child(vertical_access_button)
	configuration_buttons.append(vertical_access_button)

	construction_worker_count_button = _create_configuration_button("BuildingConstructionWorkerCountButton", _open_construction_worker_count_picker)
	component_grid.add_child(construction_worker_count_button)
	configuration_buttons.append(construction_worker_count_button)

	var roof_access_button := _create_configuration_button("BuildingAutomaticRoofAccessButton", _show_automatic_roof_access_info)
	roof_access_button.text = "ROOF POLICY\nAUTOMATIC"
	roof_access_button.set_meta("automatic_system_information_only", true)
	component_grid.add_child(roof_access_button)
	configuration_buttons.append(roof_access_button)

	create_building_button = _button("CREATE BUILDING", true, ACCENT)
	create_building_button.name = "CreateBuildingButton"
	create_building_button.tooltip_text = "CREATE BUILDING"
	create_building_button.custom_minimum_size = Vector2(_scaled(180.0), _scaled(58.0))
	create_building_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_building_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	create_building_button.set_meta("creates_test_factory_preview", true)
	create_building_button.set_meta("worksite_action_role", "create_building")
	create_building_button.pressed.connect(_on_create_building_pressed)
	component_grid.add_child(create_building_button)
	configuration_buttons.append(create_building_button)

	set_meta("automatic_roof_access_configuration_available", true)
	set_meta("automatic_roof_policy", "hip_roof_1_to_4_floors_roofless_5_plus")
	set_meta("single_floor_vertical_access_policy", "no_stairs_no_elevator")
	_update_floor_count_display()

	var actions := HBoxContainer.new()
	actions.name = "BuildingWorksiteActions"
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.size_flags_vertical = Control.SIZE_EXPAND_FILL
	actions.add_theme_constant_override("separation", roundi(_scaled(12.0)))
	worksite_footer.add_child(actions)
	actions_row = actions

	cancel_button = _button("BACK", false, TEXT_MUTED)
	cancel_button.name = "BuildingWorksiteCancelButton"
	cancel_button.tooltip_text = "RETURN TO THE PREVIOUS PAGE"
	cancel_button.custom_minimum_size = Vector2(_scaled(104.0), _scaled(54.0))
	cancel_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cancel_button.set_meta("worksite_navigation_role", "back")
	cancel_button.pressed.connect(_on_worksite_back_pressed)
	actions.add_child(cancel_button)

	var action_spacer := Control.new()
	action_spacer.name = "BuildingWorksiteActionSpacer"
	action_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_child(action_spacer)



func _apply_shell_layout() -> void:
	var narrow := _is_narrow_layout()
	if is_instance_valid(frame_container):
		frame_container.add_theme_constant_override("margin_left", roundi(_scaled(12.0 if narrow else 20.0)))
		frame_container.add_theme_constant_override("margin_right", roundi(_scaled(12.0 if narrow else 20.0)))
		frame_container.add_theme_constant_override("margin_top", roundi(_scaled(72.0)))
		frame_container.add_theme_constant_override("margin_bottom", roundi(_scaled(82.0)))
	if is_instance_valid(top_bar):
		top_bar.add_theme_constant_override("separation", roundi(_scaled(8.0 if narrow else 12.0)))
	if is_instance_valid(back_button):
		back_button.custom_minimum_size = Vector2(_scaled(82.0), _scaled(48.0))
		_apply_worksite_typography(back_button, 13)
	if is_instance_valid(worksite_status_caption):
		_apply_worksite_typography(worksite_status_caption, 10)
	if is_instance_valid(worksite_status_value):
		_apply_worksite_typography(worksite_status_value, 13)
	if is_instance_valid(worksite_progress_bar):
		worksite_progress_bar.custom_minimum_size = Vector2(_scaled(150.0 if narrow else 180.0), _scaled(7.0))
	if is_instance_valid(workspace):
		(workspace as BoxContainer).vertical = narrow
		(workspace as BoxContainer).add_theme_constant_override("separation", roundi(_scaled(10.0)))
	if is_instance_valid(preview_region):
		preview_region.size_flags_stretch_ratio = 0.82 if narrow else 1.12
		preview_region.custom_minimum_size = Vector2(0.0, maxf(140.0, get_viewport().get_visible_rect().size.y * 0.24)) if narrow else Vector2(0.0, 0.0)
	if is_instance_valid(right_panel_column):
		right_panel_column.size_flags_stretch_ratio = 1.18 if narrow else 0.88
		right_panel_column.custom_minimum_size = Vector2(0.0, maxf(300.0, get_viewport().get_visible_rect().size.y * 0.52)) if narrow else Vector2(_scaled(280.0), 0.0)
	if is_instance_valid(selection_region):
		selection_region.add_theme_constant_override("margin_left", 20 if narrow else 24)
		selection_region.add_theme_constant_override("margin_right", 20 if narrow else 24)
		selection_region.add_theme_constant_override("margin_top", 14 if narrow else 20)
		selection_region.add_theme_constant_override("margin_bottom", 14 if narrow else 20)
	if is_instance_valid(selection_scroll):
		selection_scroll.custom_minimum_size = Vector2.ZERO
		selection_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	if is_instance_valid(configuration_stack):
		configuration_stack.add_theme_constant_override("separation", roundi(_scaled(10.0 if narrow else 12.0)))
	if is_instance_valid(component_grid):
		component_grid.columns = 2
		component_grid.add_theme_constant_override("h_separation", roundi(_scaled(8.0)))
		component_grid.add_theme_constant_override("v_separation", roundi(_scaled(8.0)))
	for button in configuration_buttons:
		if is_instance_valid(button):
			button.custom_minimum_size = Vector2(0.0, _scaled(54.0 if narrow else 58.0))
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_apply_worksite_typography(button, 14 if narrow else 16)
	if is_instance_valid(worksite_footer):
		worksite_footer.offset_left = roundi(_scaled(20.0))
		worksite_footer.offset_top = roundi(_scaled(-74.0))
		worksite_footer.offset_right = roundi(_scaled(-20.0))
		worksite_footer.offset_bottom = roundi(_scaled(-20.0))
	if is_instance_valid(actions_row):
		actions_row.add_theme_constant_override("separation", roundi(_scaled(12.0)))
	if is_instance_valid(cancel_button):
		cancel_button.custom_minimum_size = Vector2(54.0, 54.0)
	if is_instance_valid(page_root):
		page_root.add_theme_constant_override("separation", roundi(_scaled(8.0)))


func _on_viewport_size_changed() -> void:
	ui_scale = _calculate_ui_scale()
	_apply_shell_layout()
	_refresh_building_preview()

func _open_vertical_access_picker() -> void:
	if selected_floor_count <= 1:
		_show_vertical_access_single_floor_info()
		return
	if not is_instance_valid(confirm_modal):
		confirm_modal = get_tree().root.find_child("DigitalWorld_Confirm_Modal", true, false) as CanvasLayer
	if not is_instance_valid(confirm_modal):
		return

	stairs_enabled_selection_draft = selected_stairs_enabled
	elevators_enabled_selection_draft = selected_elevators_enabled
	staircase_count_selection_draft = maxi(1, selected_staircase_count)
	elevator_count_selection_draft = maxi(1, selected_elevator_count)
	var content := VBoxContainer.new()
	content.name = "BuildingVerticalAccessPickerContent"
	_apply_worksite_theme(content)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", roundi(_scaled(12.0)))

	var guidance := Label.new()
	guidance.text = "Choose the internal access systems. Each shaft or stairwell is a separate core room and does not reduce your selected room count."
	guidance.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guidance.add_theme_color_override("font_color", TEXT_MUTED)
	content.add_child(guidance)

	var elevator_section := VBoxContainer.new()
	elevator_section.name = "BuildingElevatorAccessRow"
	elevator_section.add_theme_constant_override("separation", roundi(_scaled(5.0)))
	var elevator_header := HBoxContainer.new()
	var elevator_toggle := CheckButton.new()
	elevator_toggle.name = "BuildingElevatorsEnabledToggle"
	elevator_toggle.text = "ELEVATORS"
	elevator_toggle.button_pressed = elevators_enabled_selection_draft
	elevator_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	elevator_header.add_child(elevator_toggle)
	var elevator_count_value := Label.new()
	elevator_count_value.name = "BuildingElevatorShaftCountValue"
	elevator_count_value.text = "%d SHAFTS" % elevator_count_selection_draft
	elevator_count_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	elevator_count_value.add_theme_color_override("font_color", TEXT_MAIN)
	elevator_count_value.add_theme_font_size_override("font_size", _scaled_font(13))
	elevator_header.add_child(elevator_count_value)
	elevator_section.add_child(elevator_header)
	var elevator_count := HSlider.new()
	elevator_count.name = "BuildingElevatorShaftCount"
	elevator_count.min_value = 1
	elevator_count.max_value = 3
	elevator_count.step = 1
	elevator_count.value = elevator_count_selection_draft
	elevator_count.editable = elevators_enabled_selection_draft
	elevator_count.tick_count = 3
	elevator_count.ticks_on_borders = true
	elevator_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_worksite_slider(elevator_count)
	elevator_count.set_meta("selection_component", "BuildingElevatorShaftCount")
	elevator_count.set_meta("count_unit", "shafts")
	elevator_section.add_child(elevator_count)
	var elevator_range := HBoxContainer.new()
	var elevator_minimum := Label.new()
	elevator_minimum.text = "1 SHAFT"
	elevator_minimum.add_theme_color_override("font_color", TEXT_MUTED)
	elevator_minimum.add_theme_font_size_override("font_size", _scaled_font(10))
	var elevator_maximum := Label.new()
	elevator_maximum.text = "3 SHAFTS"
	elevator_maximum.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	elevator_maximum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	elevator_maximum.add_theme_color_override("font_color", TEXT_MUTED)
	elevator_maximum.add_theme_font_size_override("font_size", _scaled_font(10))
	elevator_range.add_child(elevator_minimum)
	elevator_range.add_child(elevator_maximum)
	elevator_section.add_child(elevator_range)
	content.add_child(elevator_section)

	var staircase_section := VBoxContainer.new()
	staircase_section.name = "BuildingStaircaseAccessRow"
	staircase_section.add_theme_constant_override("separation", roundi(_scaled(5.0)))
	var staircase_header := HBoxContainer.new()
	var staircase_toggle := CheckButton.new()
	staircase_toggle.name = "BuildingStaircasesEnabledToggle"
	staircase_toggle.text = "STAIRCASES"
	staircase_toggle.button_pressed = stairs_enabled_selection_draft
	staircase_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	staircase_header.add_child(staircase_toggle)
	var staircase_count_value := Label.new()
	staircase_count_value.name = "BuildingStaircaseRoomCountValue"
	staircase_count_value.text = "%d ROOMS" % staircase_count_selection_draft
	staircase_count_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	staircase_count_value.add_theme_color_override("font_color", TEXT_MAIN)
	staircase_count_value.add_theme_font_size_override("font_size", _scaled_font(13))
	staircase_header.add_child(staircase_count_value)
	staircase_section.add_child(staircase_header)
	var staircase_count := HSlider.new()
	staircase_count.name = "BuildingStaircaseRoomCount"
	staircase_count.min_value = 1
	staircase_count.max_value = 3
	staircase_count.step = 1
	staircase_count.value = staircase_count_selection_draft
	staircase_count.editable = stairs_enabled_selection_draft
	staircase_count.tick_count = 3
	staircase_count.ticks_on_borders = true
	staircase_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_worksite_slider(staircase_count)
	staircase_count.set_meta("selection_component", "BuildingStaircaseRoomCount")
	staircase_count.set_meta("count_unit", "rooms")
	staircase_section.add_child(staircase_count)
	var staircase_range := HBoxContainer.new()
	var staircase_minimum := Label.new()
	staircase_minimum.text = "1 ROOM"
	staircase_minimum.add_theme_color_override("font_color", TEXT_MUTED)
	staircase_minimum.add_theme_font_size_override("font_size", _scaled_font(10))
	var staircase_maximum := Label.new()
	staircase_maximum.text = "3 ROOMS"
	staircase_maximum.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	staircase_maximum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	staircase_maximum.add_theme_color_override("font_color", TEXT_MUTED)
	staircase_maximum.add_theme_font_size_override("font_size", _scaled_font(10))
	staircase_range.add_child(staircase_minimum)
	staircase_range.add_child(staircase_maximum)
	staircase_section.add_child(staircase_range)
	content.add_child(staircase_section)

	# The modal frees its custom content before invoking the confirmation callback,
	# so capture all selected values independently of the controls themselves.
	var vertical_access_selection := {
		"elevators_enabled": elevator_toggle.button_pressed,
		"elevator_count": int(elevator_count.value),
		"stairs_enabled": staircase_toggle.button_pressed,
		"staircase_count": int(staircase_count.value)
	}
	elevator_count.value_changed.connect(func(value: float) -> void:
		vertical_access_selection["elevator_count"] = roundi(value)
		elevator_count_value.text = "%d SHAFTS" % roundi(value)
	)
	staircase_count.value_changed.connect(func(value: float) -> void:
		vertical_access_selection["staircase_count"] = roundi(value)
		staircase_count_value.text = "%d ROOMS" % roundi(value)
	)

	var validation_label := Label.new()
	validation_label.name = "BuildingVerticalAccessValidation"
	validation_label.text = "At least one access system must remain enabled for a multi-floor building."
	validation_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	validation_label.add_theme_color_override("font_color", ACCENT)
	content.add_child(validation_label)

	elevator_toggle.toggled.connect(func(enabled: bool) -> void:
		elevator_count.editable = enabled
		if not enabled and not staircase_toggle.button_pressed:
			elevator_toggle.set_pressed_no_signal(true)
			elevator_count.editable = true
			validation_label.text = "Keep either elevators or staircases enabled."
		else:
			validation_label.text = "At least one access system must remain enabled for a multi-floor building."
		vertical_access_selection["elevators_enabled"] = elevator_toggle.button_pressed
	)
	staircase_toggle.toggled.connect(func(enabled: bool) -> void:
		staircase_count.editable = enabled
		if not enabled and not elevator_toggle.button_pressed:
			staircase_toggle.set_pressed_no_signal(true)
			staircase_count.editable = true
			validation_label.text = "Keep either elevators or staircases enabled."
		else:
			validation_label.text = "At least one access system must remain enabled for a multi-floor building."
		vertical_access_selection["stairs_enabled"] = staircase_toggle.button_pressed
	)

	set_meta("vertical_access_count_controls_use_sliders", true)
	set_meta("vertical_access_count_slider_minimum", 1)
	set_meta("vertical_access_count_slider_maximum", 3)
	set_meta("vertical_access_count_slider_step", 1)
	confirm_modal.call(
		"show_fullscreen_custom_prompt",
		"INTERNAL VERTICAL ACCESS",
		content,
		"APPLY",
		Callable(self, "_apply_vertical_access_selection").bind(vertical_access_selection)
	)



func _show_worksite_notice(title_text: String, message_text: String) -> void:
	if not is_instance_valid(confirm_modal):
		confirm_modal = get_tree().root.find_child("DigitalWorld_Confirm_Modal", true, false) as CanvasLayer
	if is_instance_valid(confirm_modal) and confirm_modal.has_method("show_notice"):
		confirm_modal.call("show_notice", title_text, message_text)


func _show_vertical_access_single_floor_info() -> void:
	_show_worksite_notice(
		"SINGLE-FLOOR BUILDING",
		"A one-floor building does not need an elevator shaft or a staircase room. Add another floor to configure vertical access."
	)


func _show_automatic_roof_access_info() -> void:
	_show_worksite_notice(
		"AUTOMATIC BUILDING STRUCTURE",
		"1–4 FLOORS: Automatically generated sloped hip roof\n5+ FLOORS: Roofless top, preserving the skyscraper profile\n\nElevators and internal staircases can be enabled independently for multi-floor buildings. At least one vertical-access system must remain enabled."
	)


func _apply_vertical_access_selection(selection: Dictionary) -> void:
	selected_elevators_enabled = bool(selection.get("elevators_enabled", true))
	selected_stairs_enabled = bool(selection.get("stairs_enabled", true))
	if not selected_elevators_enabled and not selected_stairs_enabled:
		selected_stairs_enabled = true
		selected_staircase_count = 1
		selected_elevators_enabled = false
		selected_elevator_count = 0
	else:
		selected_elevator_count = int(selection.get("elevator_count", 1)) if selected_elevators_enabled else 0
		selected_staircase_count = int(selection.get("staircase_count", 1)) if selected_stairs_enabled else 0
	selected_elevator_count = clampi(selected_elevator_count, 0, 3)
	selected_staircase_count = clampi(selected_staircase_count, 0, 3)
	_ensure_internal_core_footprint()
	_reconcile_room_capacity()
	_update_floor_count_display()


func _ensure_internal_core_footprint() -> void:
	var required_width := BuildingInternalLayoutScript.get_required_building_width_metres(
		selected_elevator_count, selected_staircase_count
	)
	var required_depth := BuildingInternalLayoutScript.get_required_building_depth_metres(
		selected_staircase_count, selected_elevator_count
	)
	building_width_metres = minf(
		float(MAX_BUILDING_WIDTH_METRES),
		maxf(building_width_metres, ceilf(required_width / float(BUILDING_DIMENSION_STEP_METRES)) * BUILDING_DIMENSION_STEP_METRES)
	)
	building_depth_metres = minf(
		float(MAX_BUILDING_DEPTH_METRES),
		maxf(building_depth_metres, ceilf(required_depth / float(BUILDING_DIMENSION_STEP_METRES)) * BUILDING_DIMENSION_STEP_METRES)
	)
	building_width_selection_draft = roundi(building_width_metres)
	building_depth_selection_draft = roundi(building_depth_metres)


func _create_configuration_button(button_name: String, open_picker: Callable) -> Button:
	var button := _button("", false, Color("#49463F"))
	button.name = button_name
	button.custom_minimum_size = Vector2(_scaled(180.0), _scaled(58.0))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = true
	button.add_theme_font_size_override("font_size", _scaled_font(16))
	button.set_meta("building_configuration_component", true)
	button.pressed.connect(open_picker)
	return button


func _apply_worksite_typography(control: Control, font_size: int) -> void:
	var stix_font := FontVariation.new()
	stix_font.base_font = load("res://assets/fonts/STIXTwoText[wght].ttf")
	stix_font.variation_embolden = 0.7
	control.add_theme_font_override("font", stix_font)
	control.add_theme_font_size_override("font_size", _scaled_font(font_size))


func _button(value: String, primary: bool, accent: Color) -> Button:
	var button := Button.new()
	button.text = value
	button.focus_mode = Control.FOCUS_NONE
	_apply_worksite_typography(button, 17)
	button.add_theme_color_override("font_color", TEXT_MAIN)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color("#FFF1D8"))
	button.add_theme_color_override("font_disabled_color", Color("#77736B"))
	var normal := _make_worksite_stylebox(Color("#805821") if primary else Color("#202326"), accent, 8, 1, 14.0)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#956A2E") if primary else Color("#2A2E30")
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#6D4A20") if primary else Color("#171B1D")
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = Color("#E0B875")
	focus.set_border_width_all(2)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color("#242628")
	disabled.border_color = Color("#393C3D")
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style: StyleBoxFlat = normal
		match state:
			"hover":
				style = hover
			"pressed":
				style = pressed
			"focus":
				style = focus
			"disabled":
				style = disabled
		button.add_theme_stylebox_override(state, style)
	button.set_meta("custom_worksite_button", true)
	return button


func _open_floor_count_picker() -> void:
	_open_numeric_picker("BuildingFloorCount", "NUMBER OF FLOORS",
		selected_floor_count, 1, 30)


func _open_construction_worker_count_picker() -> void:
	_open_numeric_picker("BuildingConstructionWorkerCount", "CONSTRUCTION CREW SIZE", selected_construction_worker_count, 1, 50)


func _open_rooms_per_floor_picker() -> void:
	_open_numeric_picker("BuildingRoomsPerFloor", "ROOMS PER FLOOR",
		selected_rooms_per_floor, MIN_ROOMS_PER_FLOOR, MAX_ROOMS_PER_FLOOR)


func _open_building_width_picker() -> void:
	_open_numeric_picker(
		"BuildingWidth", "BUILDING WIDTH",
		roundi(building_width_metres),
		maxi(MIN_BUILDING_WIDTH_METRES, BuildingEngineScript.get_minimum_building_width_for_floor_count(selected_floor_count)),
		MAX_BUILDING_WIDTH_METRES,
		BUILDING_DIMENSION_STEP_METRES
	)


func _open_building_depth_picker() -> void:
	_open_numeric_picker(
		"BuildingDepth", "BUILDING DEPTH",
		roundi(building_depth_metres),
		maxi(MIN_BUILDING_DEPTH_METRES, BuildingEngineScript.get_minimum_building_depth_for_floor_count(selected_floor_count)),
		MAX_BUILDING_DEPTH_METRES,
		BUILDING_DIMENSION_STEP_METRES
	)

func _style_worksite_slider(slider: HSlider) -> void:
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size = Vector2(0.0, _scaled(40.0))
	slider.set_meta("custom_worksite_slider", true)

	var track_style := StyleBoxFlat.new()
	track_style.bg_color = Color("#252A2D")
	track_style.border_color = Color("#45413A")
	track_style.set_border_width_all(1)
	track_style.set_corner_radius_all(6)
	track_style.content_margin_top = 4.0
	track_style.content_margin_bottom = 4.0
	slider.add_theme_stylebox_override("slider", track_style)

	var filled_style := StyleBoxFlat.new()
	filled_style.bg_color = Color("#A87535")
	filled_style.set_corner_radius_all(6)
	filled_style.content_margin_top = 4.0
	filled_style.content_margin_bottom = 4.0
	slider.add_theme_stylebox_override("grabber_area", filled_style)

	var highlighted_fill := filled_style.duplicate() as StyleBoxFlat
	highlighted_fill.bg_color = Color("#D2A15C")
	slider.add_theme_stylebox_override("grabber_area_highlight", highlighted_fill)
	slider.add_theme_icon_override("grabber", _make_worksite_slider_grabber(false))
	slider.add_theme_icon_override("grabber_highlight", _make_worksite_slider_grabber(true))


func _make_worksite_slider_grabber(highlighted: bool) -> Texture2D:
	var image := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	var center := Vector2(11.5, 11.5)
	for y in range(24):
		for x in range(24):
			var distance := Vector2(float(x), float(y)).distance_to(center)
			if distance <= 11.0:
				var color := Color("#171A1C") if distance >= 8.0 else (Color("#F0C98F") if highlighted else Color("#D2A15C"))
				image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


func _open_numeric_picker(
	component_id: String,
	prompt_title: String,
	current_selection: int,
	minimum_value: int,
	maximum_value: int,
	option_step: int = 1
) -> void:
	if not is_instance_valid(confirm_modal):
		var existing_modal := get_tree().root.find_child("DigitalWorld_Confirm_Modal", true, false) as CanvasLayer
		if is_instance_valid(existing_modal):
			confirm_modal = existing_modal
	if not is_instance_valid(confirm_modal):
		return

	var slider_maximum := maximum_value
	if component_id == "BuildingRoomsPerFloor":
		slider_maximum = mini(maximum_value, maxi(MIN_ROOMS_PER_FLOOR, _get_max_supported_rooms_per_floor()))
	var slider_value := clampi(current_selection, minimum_value, slider_maximum)

	match component_id:
		"BuildingFloorCount":
			floor_selection_draft = slider_value
		"BuildingRoomsPerFloor":
			rooms_selection_draft = slider_value
		"BuildingWidth":
			building_width_selection_draft = slider_value
		"BuildingDepth":
			building_depth_selection_draft = slider_value
		"BuildingConstructionWorkerCount":
			construction_worker_selection_draft = slider_value

	var picker_content := VBoxContainer.new()
	picker_content.name = component_id + "PickerContent"
	_apply_worksite_theme(picker_content)
	picker_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picker_content.add_theme_constant_override("separation", roundi(_scaled(10.0)))

	var current_value := Label.new()
	current_value.name = component_id + "PickerCurrentValue"
	current_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	current_value.add_theme_font_size_override("font_size", _scaled_font(21))
	current_value.add_theme_color_override("font_color", TEXT_MAIN)
	picker_content.add_child(current_value)

	var value_slider := HSlider.new()
	value_slider.name = component_id + "Slider"
	value_slider.min_value = minimum_value
	value_slider.max_value = slider_maximum
	value_slider.step = maxi(1, option_step)
	value_slider.value = slider_value
	value_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_worksite_slider(value_slider)
	value_slider.set_meta("selection_component", component_id)
	picker_content.add_child(value_slider)

	var range_row := HBoxContainer.new()
	range_row.name = component_id + "SliderRange"
	range_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var minimum_label := Label.new()
	var maximum_label := Label.new()
	match component_id:
		"BuildingFloorCount":
			minimum_label.text = "1 FLOOR"
			maximum_label.text = "30 FLOORS"
		"BuildingRoomsPerFloor":
			minimum_label.text = "2 ROOMS"
			maximum_label.text = "%d ROOMS" % slider_maximum
		"BuildingConstructionWorkerCount":
			minimum_label.text = "1 WORKER"
			maximum_label.text = "50 WORKERS"
		_:
			minimum_label.text = "%d M" % minimum_value
			maximum_label.text = "%d M" % slider_maximum
	for endpoint_label in [minimum_label, maximum_label]:
		endpoint_label.add_theme_font_size_override("font_size", _scaled_font(11))
		endpoint_label.add_theme_color_override("font_color", TEXT_MUTED)
	maximum_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	maximum_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	range_row.add_child(minimum_label)
	range_row.add_child(maximum_label)
	picker_content.add_child(range_row)

	var floor_hint: Label
	var capacity_hint: Label
	var dimension_hint: Label
	match component_id:
		"BuildingFloorCount":
			floor_hint = Label.new()
			floor_hint.name = "BuildingFloorCountAvailabilityHint"
			floor_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			floor_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			floor_hint.custom_minimum_size = Vector2(0.0, _scaled(42.0))
			floor_hint.add_theme_font_size_override("font_size", _scaled_font(12))
			floor_hint.add_theme_color_override("font_color", TEXT_MUTED)
			picker_content.add_child(floor_hint)
		"BuildingRoomsPerFloor":
			capacity_hint = Label.new()
			capacity_hint.name = "BuildingRoomsPerFloorCapacityHint"
			capacity_hint.text = "MAXIMUM CAPACITY AT THIS FOOTPRINT: %d ROOMS" % slider_maximum
			capacity_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			capacity_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			capacity_hint.add_theme_font_size_override("font_size", _scaled_font(12))
			capacity_hint.add_theme_color_override("font_color", TEXT_MUTED)
			picker_content.add_child(capacity_hint)
		"BuildingWidth", "BuildingDepth":
			dimension_hint = Label.new()
			dimension_hint.name = component_id + "CapacityHint"
			dimension_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			dimension_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dimension_hint.add_theme_font_size_override("font_size", _scaled_font(12))
			dimension_hint.add_theme_color_override("font_color", TEXT_MUTED)
			picker_content.add_child(dimension_hint)

	value_slider.value_changed.connect(_on_numeric_slider_changed.bind(
		component_id, current_value, floor_hint, dimension_hint
	))
	_on_numeric_slider_changed(float(slider_value), component_id, current_value, floor_hint, dimension_hint)

	set_meta(component_id.to_snake_case() + "_slider_minimum", minimum_value)
	set_meta(component_id.to_snake_case() + "_slider_maximum", slider_maximum)
	set_meta(component_id.to_snake_case() + "_slider_step", maxi(1, option_step))
	set_meta(component_id.to_snake_case() + "_slider_available", true)

	var action := Callable(self, "_apply_floor_count_selection")
	match component_id:
		"BuildingRoomsPerFloor":
			action = Callable(self, "_apply_rooms_per_floor_selection")
		"BuildingWidth":
			action = Callable(self, "_apply_building_width_selection")
		"BuildingDepth":
			action = Callable(self, "_apply_building_depth_selection")
		"BuildingConstructionWorkerCount":
			action = Callable(self, "_apply_construction_worker_count_selection")
	confirm_modal.call("show_fullscreen_custom_prompt", prompt_title,
		picker_content, "APPLY", action)


func _on_numeric_slider_changed(
	value: float,
	component_id: String,
	current_value: Label,
	floor_hint: Label,
	dimension_hint: Label
) -> void:
	var selected_value := roundi(value)
	match component_id:
		"BuildingFloorCount":
			floor_selection_draft = clampi(selected_value, 1, 30)
			current_value.text = "SELECTED: %s" % _format_floor_count(floor_selection_draft)
			if is_instance_valid(floor_hint):
				floor_hint.text = _get_floor_availability_hint(floor_selection_draft)
		"BuildingRoomsPerFloor":
			rooms_selection_draft = clampi(
				selected_value, MIN_ROOMS_PER_FLOOR,
				maxi(MIN_ROOMS_PER_FLOOR, _get_max_supported_rooms_per_floor())
			)
			current_value.text = "SELECTED: %s" % _format_rooms_per_floor(rooms_selection_draft)
		"BuildingWidth":
			building_width_selection_draft = clampi(selected_value, MIN_BUILDING_WIDTH_METRES, MAX_BUILDING_WIDTH_METRES)
			current_value.text = "SELECTED: %d M" % building_width_selection_draft
		"BuildingDepth":
			building_depth_selection_draft = clampi(selected_value, MIN_BUILDING_DEPTH_METRES, MAX_BUILDING_DEPTH_METRES)
			current_value.text = "SELECTED: %d M" % building_depth_selection_draft
		"BuildingConstructionWorkerCount":
			construction_worker_selection_draft = clampi(selected_value, 1, 50)
			current_value.text = "SELECTED: %d WORKERS" % construction_worker_selection_draft

	if is_instance_valid(dimension_hint):
		var preview_width := float(building_width_selection_draft) if component_id == "BuildingWidth" else building_width_metres
		var preview_depth := float(building_depth_selection_draft) if component_id == "BuildingDepth" else building_depth_metres
		preview_width = maxf(
			preview_width,
			float(BuildingEngineScript.get_minimum_building_width_for_floor_count(selected_floor_count))
		)
		preview_depth = maxf(
			preview_depth,
			float(BuildingEngineScript.get_minimum_building_depth_for_floor_count(selected_floor_count))
		)
		var preview_capacity := BuildingEngineScript.get_max_supported_rooms_per_floor(
			preview_width, preview_depth, selected_stairs_enabled,
			selected_elevator_count, selected_staircase_count
		)
		var rooms_after_apply := mini(
			selected_rooms_per_floor,
			maxi(MIN_ROOMS_PER_FLOOR, preview_capacity)
		)
		dimension_hint.text = "ROOM CAPACITY: %d  •  ROOMS AFTER APPLY: %d" % [
			preview_capacity, rooms_after_apply
		]


func _open_building_body_type_picker() -> void:
	building_body_type_selection_draft = selected_building_body_type
	_open_building_choice_picker(
		"BUILDING BODY TYPE", "BuildingBodyTypePickerContent", "BuildingBodyTypeGrid",
		[
			{"name": "BuildingBodyTypeOption_Conventional", "value": "Conventional Body", "label": "CONVENTIONAL BODY"},
			{
				"name": "BuildingBodyTypeOption_Skyscraper",
				"value": "Skyscraper Body",
				"label": "SKYSCRAPER BODY",
				"disabled": selected_floor_count < MIN_SKYSCRAPER_FLOOR_COUNT,
				"disabled_reason": "Skyscraper Body requires at least 10 floors."
			}
		],
		building_body_type_selection_draft,
		"building_body_type_value",
		Callable(self, "_on_building_body_type_option_pressed"),
		Callable(self, "_apply_building_body_type_selection")
	)


func _on_building_body_type_option_pressed(value: String, current_value: Label, option_grid: GridContainer) -> void:
	if value == "Skyscraper Body" and selected_floor_count < MIN_SKYSCRAPER_FLOOR_COUNT:
		building_body_type_selection_draft = DEFAULT_BUILDING_BODY_TYPE
	else:
		building_body_type_selection_draft = value if BUILDING_BODY_TYPES.has(value) else DEFAULT_BUILDING_BODY_TYPE
	current_value.text = "SELECTED: " + building_body_type_selection_draft.to_upper()
	for child in option_grid.get_children():
		var option_button := child as Button
		if is_instance_valid(option_button):
			_style_floor_option(option_button, str(option_button.get_meta("building_body_type_value", "")) == building_body_type_selection_draft)


func _apply_building_body_type_selection() -> void:
	selected_building_body_type = building_body_type_selection_draft if BUILDING_BODY_TYPES.has(building_body_type_selection_draft) else DEFAULT_BUILDING_BODY_TYPE
	if selected_floor_count < MIN_SKYSCRAPER_FLOOR_COUNT:
		selected_building_body_type = DEFAULT_BUILDING_BODY_TYPE
	_update_floor_count_display()





func _open_building_choice_picker(
	title_text: String,
	content_name: String,
	grid_name: String,
	choices: Array,
	selected_value: String,
	selection_meta_key: String,
	option_pressed: Callable,
	apply_pressed: Callable
) -> void:
	if not is_instance_valid(confirm_modal):
		confirm_modal = get_tree().root.find_child("DigitalWorld_Confirm_Modal", true, false) as CanvasLayer
	if not is_instance_valid(confirm_modal):
		return

	var picker_content := VBoxContainer.new()
	picker_content.name = content_name
	_apply_worksite_theme(picker_content)
	picker_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picker_content.add_theme_constant_override("separation", roundi(_scaled(12.0)))

	var heading := Label.new()
	heading.text = title_text
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", _scaled_font(16))
	heading.add_theme_color_override("font_color", TEXT_MUTED)
	picker_content.add_child(heading)

	var current_value := Label.new()
	current_value.name = content_name.replace("Content", "CurrentValue")
	current_value.text = "SELECTED: " + selected_value.to_upper()
	current_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	current_value.add_theme_font_size_override("font_size", _scaled_font(17))
	current_value.add_theme_color_override("font_color", TEXT_MAIN)
	picker_content.add_child(current_value)

	var option_grid := GridContainer.new()
	option_grid.name = grid_name
	option_grid.columns = 2
	option_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option_grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	option_grid.add_theme_constant_override("h_separation", roundi(_scaled(12.0)))
	option_grid.add_theme_constant_override("v_separation", roundi(_scaled(12.0)))
	picker_content.add_child(option_grid)

	for choice in choices:
		var option_button := Button.new()
		option_button.name = str(choice["name"])
		option_button.text = str(choice["label"])
		option_button.set_meta(selection_meta_key, str(choice["value"]))
		option_button.disabled = bool(choice.get("disabled", false))
		if option_button.disabled:
			option_button.tooltip_text = str(choice.get("disabled_reason", "This option is not available for the selected floor count."))
		option_button.custom_minimum_size = Vector2(_scaled(128.0), _scaled(48.0))
		option_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		option_button.focus_mode = Control.FOCUS_NONE
		option_button.add_theme_font_size_override("font_size", _scaled_font(14))
		option_button.add_theme_color_override("font_color", TEXT_MAIN)
		option_button.add_theme_color_override("font_hover_color", Color.WHITE)
		_style_floor_option(option_button, str(choice["value"]) == selected_value)
		option_button.pressed.connect(option_pressed.bind(str(choice["value"]), current_value, option_grid))
		option_grid.add_child(option_button)

	confirm_modal.call(
		"show_fullscreen_custom_prompt",
		title_text,
		picker_content,
		"APPLY",
		apply_pressed
	)



func _open_balcony_picker() -> void:
	balcony_selection_draft = "Continuous Perimeter" if selected_balcony_enabled else "Disabled"
	_open_building_choice_picker(
		"BALCONY", "BuildingBalconyPickerContent", "BuildingBalconyGrid",
		[
			{"name": "BuildingBalconyOption_Disabled", "value": "Disabled", "label": "DISABLED"},
			{"name": "BuildingBalconyOption_Continuous", "value": "Continuous Perimeter", "label": "CONTINUOUS PERIMETER"}
		],
		balcony_selection_draft,
		"balcony_value",
		Callable(self, "_on_balcony_option_pressed"),
		Callable(self, "_apply_balcony_selection")
	)


func _on_balcony_option_pressed(value: String, current_value: Label, option_grid: GridContainer) -> void:
	balcony_selection_draft = value if value == "Disabled" or value == "Continuous Perimeter" else "Disabled"
	current_value.text = "SELECTED: " + balcony_selection_draft.to_upper()
	for child in option_grid.get_children():
		var option_button := child as Button
		if is_instance_valid(option_button):
			_style_floor_option(option_button, str(option_button.get_meta("balcony_value", "")) == balcony_selection_draft)


func _apply_balcony_selection() -> void:
	selected_balcony_enabled = balcony_selection_draft == "Continuous Perimeter"
	_update_floor_count_display()


func _get_selected_balcony_count_preview() -> int:
	# Continuous perimeter balconies begin above the ground floor.
	return maxi(0, selected_floor_count - 1) if selected_balcony_enabled else 0

func _open_door_type_picker() -> void:
	if not is_instance_valid(confirm_modal):
		confirm_modal = get_tree().root.find_child("DigitalWorld_Confirm_Modal", true, false) as CanvasLayer
	if not is_instance_valid(confirm_modal):
		return

	door_type_selection_draft = selected_door_type
	door_design_selection_draft = selected_door_design
	var picker_content := VBoxContainer.new()
	picker_content.name = "BuildingDoorTypePickerContent"
	_apply_worksite_theme(picker_content)
	picker_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picker_content.add_theme_constant_override("separation", roundi(_scaled(10.0)))

	var tabs := HBoxContainer.new()
	tabs.name = "BuildingDoorPickerTabs"
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_theme_constant_override("separation", roundi(_scaled(8.0)))
	picker_content.add_child(tabs)
	var type_tab := Button.new()
	type_tab.name = "BuildingDoorPickerTab_Type"
	type_tab.text = "DOOR TYPE"
	var design_tab := Button.new()
	design_tab.name = "BuildingDoorPickerTab_Design"
	design_tab.text = "DOOR DESIGN"
	for tab_button in [type_tab, design_tab]:
		tab_button.custom_minimum_size = Vector2(0.0, _scaled(42.0))
		tab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_button.focus_mode = Control.FOCUS_NONE
		tab_button.add_theme_font_size_override("font_size", _scaled_font(13))
		tab_button.add_theme_color_override("font_color", TEXT_MAIN)
		tabs.add_child(tab_button)

	var type_panel := VBoxContainer.new()
	type_panel.name = "BuildingDoorTypeOptions"
	type_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	type_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	type_panel.add_theme_constant_override("separation", roundi(_scaled(12.0)))
	picker_content.add_child(type_panel)
	var type_current := Label.new()
	type_current.name = "BuildingDoorTypePickerCurrentValue"
	type_current.text = _format_door_type_picker_value(door_type_selection_draft)
	type_current.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	type_current.add_theme_font_size_override("font_size", _scaled_font(17))
	type_current.add_theme_color_override("font_color", TEXT_MUTED)
	type_panel.add_child(type_current)
	var type_grid := GridContainer.new()
	type_grid.name = "BuildingDoorTypeGrid"
	type_grid.columns = 2
	type_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	type_grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	type_grid.add_theme_constant_override("h_separation", roundi(_scaled(12.0)))
	type_grid.add_theme_constant_override("v_separation", roundi(_scaled(12.0)))
	type_panel.add_child(type_grid)
	for door_type in ["Sliding", "Push/Pull"]:
		var option_button := Button.new()
		option_button.name = "BuildingDoorTypeOption_" + ("Sliding" if door_type == "Sliding" else "PushPull")
		option_button.text = "SLIDING" if door_type == "Sliding" else "HINGED / PUSH-PULL"
		option_button.set_meta("door_type_value", door_type)
		option_button.custom_minimum_size = Vector2(0.0, _scaled(48.0))
		option_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		option_button.focus_mode = Control.FOCUS_NONE
		option_button.add_theme_font_size_override("font_size", _scaled_font(14))
		option_button.add_theme_color_override("font_color", TEXT_MAIN)
		option_button.add_theme_color_override("font_hover_color", Color.WHITE)
		_style_floor_option(option_button, door_type == door_type_selection_draft)
		option_button.pressed.connect(_on_door_type_option_pressed.bind(door_type, type_current, type_grid))
		type_grid.add_child(option_button)

	var design_panel := VBoxContainer.new()
	design_panel.name = "BuildingDoorDesignOptions"
	design_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	design_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	design_panel.add_theme_constant_override("separation", roundi(_scaled(12.0)))
	picker_content.add_child(design_panel)
	var design_current := Label.new()
	design_current.name = "BuildingDoorDesignPickerCurrentValue"
	design_current.text = _format_door_design_picker_value(door_design_selection_draft)
	design_current.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	design_current.add_theme_font_size_override("font_size", _scaled_font(17))
	design_current.add_theme_color_override("font_color", TEXT_MUTED)
	design_panel.add_child(design_current)
	var design_grid := GridContainer.new()
	design_grid.name = "BuildingDoorDesignGrid"
	design_grid.columns = 3
	design_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	design_grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	design_grid.add_theme_constant_override("h_separation", roundi(_scaled(9.0)))
	design_grid.add_theme_constant_override("v_separation", roundi(_scaled(9.0)))
	design_panel.add_child(design_grid)
	for design_name in DOOR_DESIGNS:
		var design_button := Button.new()
		design_button.name = "BuildingDoorDesignOption_" + design_name.replace(" ", "")
		design_button.text = design_name.to_upper()
		design_button.set_meta("door_design_value", design_name)
		design_button.custom_minimum_size = Vector2(_scaled(105.0), _scaled(48.0))
		design_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		design_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		design_button.focus_mode = Control.FOCUS_NONE
		design_button.add_theme_font_size_override("font_size", _scaled_font(12))
		design_button.add_theme_color_override("font_color", TEXT_MAIN)
		design_button.add_theme_color_override("font_hover_color", Color.WHITE)
		_style_floor_option(design_button, design_name == door_design_selection_draft)
		design_button.pressed.connect(_on_door_design_option_pressed.bind(design_name, design_current, design_grid))
		design_grid.add_child(design_button)

	type_tab.pressed.connect(_select_doors_picker_tab.bind("Type", type_panel, design_panel, type_tab, design_tab))
	design_tab.pressed.connect(_select_doors_picker_tab.bind("Design", type_panel, design_panel, type_tab, design_tab))
	_select_doors_picker_tab("Type", type_panel, design_panel, type_tab, design_tab)
	confirm_modal.call("show_fullscreen_custom_prompt", "DOORS", picker_content, "APPLY", Callable(self, "_apply_door_type_selection"))


func _select_doors_picker_tab(
	tab_name: String,
	type_panel: Control,
	design_panel: Control,
	type_tab: Button,
	design_tab: Button
) -> void:
	type_panel.visible = tab_name == "Type"
	design_panel.visible = tab_name == "Design"
	_style_floor_option(type_tab, tab_name == "Type")
	_style_floor_option(design_tab, tab_name == "Design")


func _on_door_type_option_pressed(
	door_type: String,
	current_value: Label,
	option_grid: GridContainer
) -> void:
	door_type_selection_draft = _normalise_door_type(door_type)
	current_value.text = _format_door_type_picker_value(door_type_selection_draft)
	for child in option_grid.get_children():
		var option_button := child as Button
		if is_instance_valid(option_button):
			_style_floor_option(option_button, str(option_button.get_meta("door_type_value", "")) == door_type_selection_draft)


func _on_door_design_option_pressed(
	design_name: String,
	current_value: Label,
	option_grid: GridContainer
) -> void:
	door_design_selection_draft = DOOR_DESIGNS[DOOR_DESIGNS.find(design_name)] if DOOR_DESIGNS.has(design_name) else DEFAULT_DOOR_DESIGN
	current_value.text = _format_door_design_picker_value(door_design_selection_draft)
	for child in option_grid.get_children():
		var option_button := child as Button
		if is_instance_valid(option_button):
			_style_floor_option(option_button, str(option_button.get_meta("door_design_value", "")) == door_design_selection_draft)


func _apply_door_type_selection() -> void:
	selected_door_type = _normalise_door_type(door_type_selection_draft)
	selected_door_design = DOOR_DESIGNS[DOOR_DESIGNS.find(door_design_selection_draft)] if DOOR_DESIGNS.has(door_design_selection_draft) else DEFAULT_DOOR_DESIGN
	_update_floor_count_display()



func _open_floor_design_picker() -> void:
	if not is_instance_valid(confirm_modal):
		confirm_modal = get_tree().root.find_child("DigitalWorld_Confirm_Modal", true, false) as CanvasLayer
	if not is_instance_valid(confirm_modal):
		return
	floor_design_selection_draft = selected_floor_design
	floor_color_selection_draft = selected_floor_color
	selected_floor_design_tab = "Design"
	_build_floor_design_picker_content()
	confirm_modal.call(
		"show_fullscreen_custom_prompt",
		"FLOOR DESIGN",
		floor_design_picker_content,
		"APPLY",
		Callable(self, "_apply_floor_design_selection")
	)


func _build_floor_design_picker_content() -> void:
	floor_design_picker_content = VBoxContainer.new()
	floor_design_picker_content.name = "BuildingFloorDesignPickerContent"
	_apply_worksite_theme(floor_design_picker_content)
	floor_design_picker_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	floor_design_picker_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	floor_design_picker_content.add_theme_constant_override("separation", roundi(_scaled(8.0)))

	var tabs := HBoxContainer.new()
	tabs.name = "BuildingFloorDesignTabs"
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_theme_constant_override("separation", roundi(_scaled(8.0)))
	floor_design_picker_content.add_child(tabs)
	for tab_name in ["Design", "Color"]:
		var tab_button := Button.new()
		tab_button.name = "BuildingFloorDesignTab_" + tab_name
		tab_button.text = "FLOOR DESIGN" if tab_name == "Design" else "FLOOR COLOR"
		tab_button.custom_minimum_size = Vector2(0.0, _scaled(42.0))
		tab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_button.focus_mode = Control.FOCUS_NONE
		tab_button.add_theme_font_size_override("font_size", _scaled_font(13))
		tab_button.add_theme_color_override("font_color", TEXT_MAIN)
		_style_floor_option(tab_button, tab_name == selected_floor_design_tab)
		tab_button.pressed.connect(_select_floor_design_tab.bind(tab_name))
		tabs.add_child(tab_button)

	var design_panel := VBoxContainer.new()
	design_panel.name = "BuildingFloorDesignOptions"
	design_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	design_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	design_panel.add_theme_constant_override("separation", roundi(_scaled(8.0)))
	floor_design_picker_content.add_child(design_panel)

	floor_design_current_value = Label.new()
	floor_design_current_value.name = "BuildingFloorDesignCurrentValue"
	floor_design_current_value.text = "SELECTED: " + floor_design_selection_draft.to_upper()
	floor_design_current_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	floor_design_current_value.add_theme_font_size_override("font_size", _scaled_font(16))
	floor_design_current_value.add_theme_color_override("font_color", TEXT_MUTED)
	design_panel.add_child(floor_design_current_value)

	floor_design_grid = GridContainer.new()
	floor_design_grid.name = "BuildingFloorDesignGrid"
	var viewport_width := get_viewport().get_visible_rect().size.x
	floor_design_grid.columns = 5 if viewport_width >= 600.0 else 2
	floor_design_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	floor_design_grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	floor_design_grid.add_theme_constant_override("h_separation", roundi(_scaled(9.0)))
	floor_design_grid.add_theme_constant_override("v_separation", roundi(_scaled(9.0)))
	design_panel.add_child(floor_design_grid)

	for design_name in FLOOR_DESIGNS:
		var option_button := Button.new()
		option_button.name = "BuildingFloorDesignOption_" + design_name.replace(" ", "").replace("/", "")
		option_button.text = design_name.to_upper()
		option_button.set_meta("floor_design_value", design_name)
		option_button.custom_minimum_size = Vector2(_scaled(105.0), _scaled(48.0))
		option_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		option_button.focus_mode = Control.FOCUS_NONE
		option_button.add_theme_font_size_override("font_size", _scaled_font(12))
		option_button.add_theme_color_override("font_color", TEXT_MAIN)
		option_button.add_theme_color_override("font_hover_color", Color.WHITE)
		_style_floor_option(option_button, design_name == floor_design_selection_draft)
		option_button.pressed.connect(_on_floor_design_option_pressed.bind(design_name))
		floor_design_grid.add_child(option_button)

	var color_panel := _build_floor_color_picker_panel()
	floor_design_picker_content.add_child(color_panel)
	_select_floor_design_tab(selected_floor_design_tab)


func _build_floor_color_picker_panel() -> VBoxContainer:
	var color_panel := VBoxContainer.new()
	color_panel.name = "BuildingFloorColorOptions"
	color_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	color_panel.add_theme_constant_override("separation", roundi(_scaled(6.0)))

	var preview_row := HBoxContainer.new()
	preview_row.name = "BuildingFloorColorPreviewRow"
	preview_row.alignment = BoxContainer.ALIGNMENT_CENTER
	preview_row.add_theme_constant_override("separation", roundi(_scaled(9.0)))
	color_panel.add_child(preview_row)

	floor_color_preview_swatch = ColorRect.new()
	floor_color_preview_swatch.name = "BuildingFloorColorPreviewSwatch"
	floor_color_preview_swatch.custom_minimum_size = Vector2(_scaled(54.0), _scaled(27.0))
	floor_color_preview_swatch.color = Color(floor_color_selection_draft)
	preview_row.add_child(floor_color_preview_swatch)

	floor_color_preview_hex = Label.new()
	floor_color_preview_hex.name = "BuildingFloorColorPreviewHex"
	floor_color_preview_hex.text = floor_color_selection_draft
	floor_color_preview_hex.add_theme_font_size_override("font_size", _scaled_font(12))
	floor_color_preview_hex.add_theme_color_override("font_color", TEXT_MAIN)
	preview_row.add_child(floor_color_preview_hex)

	var spectrum_title := Label.new()
	spectrum_title.text = "COLOR SPECTRUM"
	spectrum_title.add_theme_font_size_override("font_size", _scaled_font(10))
	spectrum_title.add_theme_color_override("font_color", ACCENT)
	color_panel.add_child(spectrum_title)

	floor_color_spectrum = PaintColorSpectrum.new()
	floor_color_spectrum.name = "BuildingFloorColorSpectrum"
	floor_color_spectrum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	floor_color_spectrum.size_flags_vertical = Control.SIZE_EXPAND_FILL
	floor_color_spectrum.custom_minimum_size = Vector2(0.0, clampf(get_viewport().get_visible_rect().size.y * 0.27, 112.0, 168.0))
	floor_color_spectrum.color_changed.connect(_on_floor_color_spectrum_changed)
	color_panel.add_child(floor_color_spectrum)

	var hue_title := Label.new()
	hue_title.text = "HUE"
	hue_title.add_theme_font_size_override("font_size", _scaled_font(10))
	hue_title.add_theme_color_override("font_color", ACCENT)
	color_panel.add_child(hue_title)

	floor_color_hue_bar = PaintHueBar.new()
	floor_color_hue_bar.name = "BuildingFloorColorHue"
	floor_color_hue_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	floor_color_hue_bar.hue_changed.connect(_on_floor_color_hue_changed)
	color_panel.add_child(floor_color_hue_bar)

	var hex_title := Label.new()
	hex_title.text = "HEX CODE"
	hex_title.add_theme_font_size_override("font_size", _scaled_font(10))
	hex_title.add_theme_color_override("font_color", ACCENT)
	color_panel.add_child(hex_title)

	var hex_row := HBoxContainer.new()
	hex_row.name = "BuildingFloorColorHexRow"
	hex_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hex_row.add_theme_constant_override("separation", roundi(_scaled(6.0)))
	color_panel.add_child(hex_row)

	floor_color_hex_input = LineEdit.new()
	floor_color_hex_input.name = "BuildingFloorColorHexInput"
	floor_color_hex_input.placeholder_text = "#RRGGBB"
	floor_color_hex_input.text = floor_color_selection_draft
	floor_color_hex_input.max_length = 7
	floor_color_hex_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	floor_color_hex_input.custom_minimum_size = Vector2(0.0, _scaled(36.0))
	floor_color_hex_input.add_theme_color_override("font_color", TEXT_MAIN)
	floor_color_hex_input.add_theme_color_override("font_placeholder_color", TEXT_MUTED)
	floor_color_hex_input.add_theme_color_override("caret_color", ACCENT)
	var hex_style := StyleBoxFlat.new()
	hex_style.bg_color = Color("#202326")
	hex_style.border_color = Color("#514B40")
	hex_style.set_border_width_all(1)
	hex_style.set_corner_radius_all(7)
	hex_style.content_margin_left = 8.0
	hex_style.content_margin_right = 8.0
	floor_color_hex_input.add_theme_stylebox_override("normal", hex_style)
	floor_color_hex_input.add_theme_stylebox_override("focus", hex_style)
	floor_color_hex_input.add_theme_stylebox_override("read_only", hex_style)
	floor_color_hex_input.text_submitted.connect(_on_floor_color_hex_submitted)
	hex_row.add_child(floor_color_hex_input)

	var apply_hex := Button.new()
	apply_hex.name = "ApplyBuildingFloorColorHexButton"
	apply_hex.text = "APPLY"
	apply_hex.custom_minimum_size = Vector2(_scaled(66.0), _scaled(36.0))
	apply_hex.focus_mode = Control.FOCUS_NONE
	apply_hex.add_theme_font_size_override("font_size", _scaled_font(11))
	_style_floor_option(apply_hex, true)
	apply_hex.pressed.connect(_on_floor_color_hex_apply)
	hex_row.add_child(apply_hex)

	floor_color_status = Label.new()
	floor_color_status.name = "BuildingFloorColorStatus"
	floor_color_status.text = "FLOOR COLOR"
	floor_color_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	floor_color_status.add_theme_font_size_override("font_size", _scaled_font(10))
	floor_color_status.add_theme_color_override("font_color", TEXT_MUTED)
	color_panel.add_child(floor_color_status)

	_refresh_floor_color_picker_controls()
	return color_panel


func _select_floor_design_tab(tab_name: String) -> void:
	if tab_name != "Design" and tab_name != "Color":
		return
	selected_floor_design_tab = tab_name
	if is_instance_valid(floor_design_picker_content):
		var design_panel := floor_design_picker_content.get_node_or_null("BuildingFloorDesignOptions") as Control
		var color_panel := floor_design_picker_content.get_node_or_null("BuildingFloorColorOptions") as Control
		if is_instance_valid(design_panel):
			design_panel.visible = tab_name == "Design"
		if is_instance_valid(color_panel):
			color_panel.visible = tab_name == "Color"
		for tab_name_value in ["Design", "Color"]:
			var tab_button := floor_design_picker_content.find_child("BuildingFloorDesignTab_" + tab_name_value, true, false) as Button
			if is_instance_valid(tab_button):
				_style_floor_option(tab_button, tab_name_value == tab_name)


func _on_floor_design_option_pressed(design_name: String) -> void:
	if not FLOOR_DESIGNS.has(design_name):
		return
	floor_design_selection_draft = design_name
	if is_instance_valid(floor_design_current_value):
		floor_design_current_value.text = "SELECTED: " + design_name.to_upper()
	if is_instance_valid(floor_design_grid):
		for child in floor_design_grid.get_children():
			var option_button := child as Button
			if is_instance_valid(option_button):
				_style_floor_option(option_button, str(option_button.get_meta("floor_design_value", "")) == design_name)


func _active_floor_color_draft() -> Color:
	return Color(floor_color_selection_draft)


func _refresh_floor_color_picker_controls() -> void:
	var selected_color := _active_floor_color_draft()
	if is_instance_valid(floor_color_spectrum):
		floor_color_spectrum.set_color_value(selected_color)
	if is_instance_valid(floor_color_hue_bar):
		floor_color_hue_bar.set_hue(selected_color.h)
	if is_instance_valid(floor_color_hex_input):
		floor_color_hex_input.text = "#" + selected_color.to_html(false).to_upper()
	if is_instance_valid(floor_color_preview_swatch):
		floor_color_preview_swatch.color = selected_color
	if is_instance_valid(floor_color_preview_hex):
		floor_color_preview_hex.text = "#" + selected_color.to_html(false).to_upper()
	if is_instance_valid(floor_color_status):
		floor_color_status.text = "FLOOR COLOR"
		floor_color_status.add_theme_color_override("font_color", TEXT_MUTED)


func _set_floor_color_draft(color: Color) -> void:
	var hex_value := "#" + color.to_html(false).to_upper()
	floor_color_selection_draft = hex_value
	if is_instance_valid(floor_color_preview_swatch):
		floor_color_preview_swatch.color = color
	if is_instance_valid(floor_color_preview_hex):
		floor_color_preview_hex.text = hex_value
	if is_instance_valid(floor_color_hex_input):
		floor_color_hex_input.text = hex_value
	if is_instance_valid(floor_color_status):
		floor_color_status.text = "FLOOR COLOR"
		floor_color_status.add_theme_color_override("font_color", TEXT_MUTED)
	if is_instance_valid(floor_color_hue_bar):
		floor_color_hue_bar.set_hue(color.h)


func _on_floor_color_spectrum_changed(color: Color) -> void:
	_set_floor_color_draft(color)


func _on_floor_color_hue_changed(hue: float) -> void:
	if not is_instance_valid(floor_color_spectrum):
		return
	floor_color_spectrum.set_hue(hue)
	_set_floor_color_draft(Color.from_hsv(
		hue, floor_color_spectrum.saturation, floor_color_spectrum.brightness
	))


func _on_floor_color_hex_submitted(value: String) -> void:
	_apply_floor_color_hex(value)


func _on_floor_color_hex_apply() -> void:
	if is_instance_valid(floor_color_hex_input):
		_apply_floor_color_hex(floor_color_hex_input.text)


func _apply_floor_color_hex(value: String) -> void:
	var hex_value := value.strip_edges().trim_prefix("#")
	if hex_value.length() != 6 or not Color.html_is_valid(hex_value):
		if is_instance_valid(floor_color_status):
			floor_color_status.text = "INVALID HEX CODE — USE #RRGGBB"
			floor_color_status.add_theme_color_override("font_color", Color("#FF7777"))
		return
	_set_floor_color_draft(Color.from_string("#" + hex_value, _active_floor_color_draft()))


func _apply_floor_design_selection() -> void:
	selected_floor_design = FLOOR_DESIGNS[0] if not FLOOR_DESIGNS.has(floor_design_selection_draft) else floor_design_selection_draft
	selected_floor_color = _normalise_paint_hex(floor_color_selection_draft, DEFAULT_FLOOR_COLOR)
	_update_floor_count_display()


func _open_paint_picker() -> void:
	if not is_instance_valid(confirm_modal):
		confirm_modal = get_tree().root.find_child("DigitalWorld_Confirm_Modal", true, false) as CanvasLayer
	if not is_instance_valid(confirm_modal):
		return

	paint_draft_exterior_color = selected_exterior_paint_color
	paint_draft_interior_color = selected_interior_paint_color
	paint_draft_exterior_gradient_enabled = selected_exterior_paint_gradient_enabled
	paint_draft_exterior_gradient_color = selected_exterior_paint_gradient_color
	paint_draft_exterior_gradient_direction = selected_exterior_paint_gradient_direction
	paint_draft_interior_gradient_enabled = selected_interior_paint_gradient_enabled
	paint_draft_interior_gradient_color = selected_interior_paint_gradient_color
	paint_draft_interior_gradient_direction = selected_interior_paint_gradient_direction
	selected_paint_tab = "Exterior"
	_build_paint_picker_content()
	confirm_modal.call(
		"show_fullscreen_custom_prompt",
		"PAINT",
		paint_picker_content,
		"APPLY",
		Callable(self, "_apply_paint_selection")
	)



func _build_paint_picker_content() -> void:
	paint_picker_content = VBoxContainer.new()
	paint_picker_content.name = "BuildingPaintPickerContent"
	_apply_worksite_theme(paint_picker_content)
	paint_picker_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paint_picker_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	paint_picker_content.add_theme_constant_override("separation", roundi(_scaled(7.0)))

	var tabs := HBoxContainer.new()
	tabs.name = "BuildingPaintTabs"
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_theme_constant_override("separation", roundi(_scaled(8.0)))
	paint_picker_content.add_child(tabs)
	for tab_name in ["Exterior", "Interior"]:
		var tab_button := Button.new()
		tab_button.name = "BuildingPaintTab_" + tab_name
		tab_button.text = tab_name.to_upper()
		tab_button.custom_minimum_size = Vector2(0.0, _scaled(38.0))
		tab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_button.focus_mode = Control.FOCUS_NONE
		tab_button.add_theme_font_size_override("font_size", _scaled_font(13))
		tab_button.add_theme_color_override("font_color", TEXT_MAIN)
		_style_floor_option(tab_button, tab_name == selected_paint_tab)
		tab_button.pressed.connect(_select_paint_tab.bind(tab_name))
		tabs.add_child(tab_button)

	var mode_label := Label.new()
	mode_label.name = "BuildingPaintModeLabel"
	mode_label.text = "EXTERIOR BUILDING SURFACES"
	mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mode_label.add_theme_font_size_override("font_size", _scaled_font(12))
	mode_label.add_theme_color_override("font_color", TEXT_MUTED)
	paint_picker_content.add_child(mode_label)

	var preview_row := HBoxContainer.new()
	preview_row.name = "BuildingPaintPreviewRow"
	preview_row.alignment = BoxContainer.ALIGNMENT_CENTER
	preview_row.add_theme_constant_override("separation", roundi(_scaled(7.0)))
	paint_picker_content.add_child(preview_row)

	paint_preview_swatch = ColorRect.new()
	paint_preview_swatch.name = "BuildingPaintPreviewSwatch"
	paint_preview_swatch.custom_minimum_size = Vector2(_scaled(34.0), _scaled(24.0))
	paint_preview_swatch.color = _active_paint_draft_color()
	preview_row.add_child(paint_preview_swatch)

	paint_preview_gradient_swatch = ColorRect.new()
	paint_preview_gradient_swatch.name = "BuildingPaintGradientPreviewSwatch"
	paint_preview_gradient_swatch.custom_minimum_size = Vector2(_scaled(72.0), _scaled(24.0))
	var preview_shader := Shader.new()
	preview_shader.code = """
shader_type canvas_item;
uniform vec4 first_color : source_color = vec4(0.77, 0.76, 0.72, 1.0);
uniform vec4 second_color : source_color = vec4(0.33, 0.43, 1.0, 1.0);
uniform bool gradient_enabled = false;
uniform int gradient_direction : hint_range(0, 3) = 0;
void fragment() {
	float t = UV.y;
	if (gradient_direction == 1) {
		t = UV.x;
	} else if (gradient_direction == 2) {
		t = clamp((UV.x + UV.y) * 0.5, 0.0, 1.0);
	} else if (gradient_direction == 3) {
		t = clamp(length((UV - vec2(0.5)) * vec2(1.0, 1.0)) * 1.4142, 0.0, 1.0);
	}
	COLOR = mix(first_color, second_color, gradient_enabled ? clamp(t, 0.0, 1.0) : 0.0);
}
"""
	var preview_material := ShaderMaterial.new()
	preview_material.shader = preview_shader
	paint_preview_gradient_swatch.material = preview_material
	preview_row.add_child(paint_preview_gradient_swatch)

	paint_preview_hex = Label.new()
	paint_preview_hex.name = "BuildingPaintPreviewHex"
	paint_preview_hex.text = paint_preview_swatch.color.to_html(false).to_upper()
	paint_preview_hex.add_theme_font_size_override("font_size", _scaled_font(11))
	paint_preview_hex.add_theme_color_override("font_color", TEXT_MAIN)
	preview_row.add_child(paint_preview_hex)

	paint_gradient_preview_hex = Label.new()
	paint_gradient_preview_hex.name = "BuildingPaintGradientPreviewHex"
	paint_gradient_preview_hex.text = _active_paint_gradient_color().to_html(false).to_upper()
	paint_gradient_preview_hex.add_theme_font_size_override("font_size", _scaled_font(11))
	paint_gradient_preview_hex.add_theme_color_override("font_color", TEXT_MAIN)
	preview_row.add_child(paint_gradient_preview_hex)

	var gradient_controls := HBoxContainer.new()
	gradient_controls.name = "BuildingPaintGradientControls"
	gradient_controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gradient_controls.add_theme_constant_override("separation", roundi(_scaled(8.0)))
	paint_picker_content.add_child(gradient_controls)

	paint_gradient_toggle = CheckButton.new()
	paint_gradient_toggle.name = "BuildingPaintGradientToggle"
	paint_gradient_toggle.text = "ENABLE GRADIENT"
	paint_gradient_toggle.custom_minimum_size = Vector2(0.0, _scaled(38.0))
	paint_gradient_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paint_gradient_toggle.focus_mode = Control.FOCUS_NONE
	paint_gradient_toggle.add_theme_font_size_override("font_size", _scaled_font(11))
	paint_gradient_toggle.add_theme_color_override("font_color", TEXT_MAIN)
	paint_gradient_toggle.button_pressed = _active_paint_gradient_enabled()
	_style_floor_option(paint_gradient_toggle, _active_paint_gradient_enabled())
	paint_gradient_toggle.toggled.connect(_on_paint_gradient_toggled)
	gradient_controls.add_child(paint_gradient_toggle)

	var direction_column := VBoxContainer.new()
	direction_column.name = "BuildingPaintGradientDirectionColumn"
	direction_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	direction_column.add_theme_constant_override("separation", 2)
	gradient_controls.add_child(direction_column)
	var direction_label := Label.new()
	direction_label.text = "GRADIENT DIRECTION"
	direction_label.add_theme_font_size_override("font_size", _scaled_font(9))
	direction_label.add_theme_color_override("font_color", ACCENT)
	direction_column.add_child(direction_label)
	paint_gradient_direction_selector = OptionButton.new()
	paint_gradient_direction_selector.name = "BuildingPaintGradientDirection"
	paint_gradient_direction_selector.custom_minimum_size = Vector2(0.0, _scaled(34.0))
	paint_gradient_direction_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paint_gradient_direction_selector.focus_mode = Control.FOCUS_NONE
	paint_gradient_direction_selector.add_theme_font_size_override("font_size", _scaled_font(10))
	for direction_name in PAINT_GRADIENT_DIRECTION_NAMES:
		paint_gradient_direction_selector.add_item(direction_name)
	_style_floor_option(paint_gradient_direction_selector, false)
	paint_gradient_direction_selector.item_selected.connect(_on_paint_gradient_direction_selected)
	direction_column.add_child(paint_gradient_direction_selector)

	var picker_columns := HBoxContainer.new()
	picker_columns.name = "BuildingPaintColorColumns"
	picker_columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker_columns.add_theme_constant_override("separation", roundi(_scaled(10.0)))
	paint_picker_content.add_child(picker_columns)
	picker_columns.add_child(_build_paint_color_picker_column(false))
	paint_gradient_column = _build_paint_color_picker_column(true)
	picker_columns.add_child(paint_gradient_column)

	paint_picker_status = Label.new()
	paint_picker_status.name = "BuildingPaintPickerStatus"
	paint_picker_status.text = "Choose the base color, then enable and customize its gradient."
	paint_picker_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	paint_picker_status.add_theme_font_size_override("font_size", _scaled_font(10))
	paint_picker_status.add_theme_color_override("font_color", TEXT_MUTED)
	paint_picker_content.add_child(paint_picker_status)

	_refresh_paint_picker_controls()


func _build_paint_color_picker_column(use_gradient_color: bool) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.name = "BuildingPaintGradientColorColumn" if use_gradient_color else "BuildingPaintBaseColorColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", roundi(_scaled(4.0)))

	var heading := Label.new()
	heading.text = "GRADIENT COLOR" if use_gradient_color else "BASE COLOR"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", _scaled_font(10))
	heading.add_theme_color_override("font_color", ACCENT)
	column.add_child(heading)

	var selected_color := _active_paint_gradient_color() if use_gradient_color else _active_paint_draft_color()
	var spectrum := PaintColorSpectrum.new()
	spectrum.name = "BuildingPaintGradientColorSpectrum" if use_gradient_color else "BuildingPaintColorSpectrum"
	spectrum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spectrum.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var viewport_height := get_viewport().get_visible_rect().size.y
	spectrum.custom_minimum_size = Vector2(0.0, clampf(viewport_height * 0.18, 82.0, 126.0))
	spectrum.set_color_value(selected_color)
	if use_gradient_color:
		paint_gradient_color_spectrum = spectrum
		spectrum.color_changed.connect(_on_paint_gradient_spectrum_color_changed)
	else:
		paint_color_spectrum = spectrum
		spectrum.color_changed.connect(_on_paint_spectrum_color_changed)
	column.add_child(spectrum)

	var hue_title := Label.new()
	hue_title.text = "HUE"
	hue_title.add_theme_font_size_override("font_size", _scaled_font(9))
	hue_title.add_theme_color_override("font_color", ACCENT)
	column.add_child(hue_title)

	var hue_bar := PaintHueBar.new()
	hue_bar.name = "BuildingPaintGradientColorHue" if use_gradient_color else "BuildingPaintColorHue"
	hue_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hue_bar.custom_minimum_size = Vector2(0.0, _scaled(15.0))
	hue_bar.set_hue(selected_color.h)
	if use_gradient_color:
		paint_gradient_hue_bar = hue_bar
		hue_bar.hue_changed.connect(_on_paint_gradient_hue_changed)
	else:
		paint_hue_bar = hue_bar
		hue_bar.hue_changed.connect(_on_paint_hue_changed)
	column.add_child(hue_bar)

	var hex_title := Label.new()
	hex_title.text = "HEX CODE"
	hex_title.add_theme_font_size_override("font_size", _scaled_font(9))
	hex_title.add_theme_color_override("font_color", ACCENT)
	column.add_child(hex_title)

	var hex_row := HBoxContainer.new()
	hex_row.name = "BuildingPaintGradientHexRow" if use_gradient_color else "BuildingPaintHexRow"
	hex_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hex_row.add_theme_constant_override("separation", roundi(_scaled(4.0)))
	column.add_child(hex_row)

	var hex_input := LineEdit.new()
	hex_input.name = "BuildingPaintGradientHexInput" if use_gradient_color else "BuildingPaintHexInput"
	hex_input.placeholder_text = "#RRGGBB"
	hex_input.text = "#" + selected_color.to_html(false).to_upper()
	hex_input.max_length = 7
	hex_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hex_input.custom_minimum_size = Vector2(0.0, _scaled(34.0))
	hex_input.add_theme_font_size_override("font_size", _scaled_font(10))
	hex_input.add_theme_color_override("font_color", TEXT_MAIN)
	hex_input.add_theme_color_override("font_placeholder_color", TEXT_MUTED)
	hex_input.add_theme_color_override("caret_color", ACCENT)
	var hex_style := StyleBoxFlat.new()
	hex_style.bg_color = Color("#202326")
	hex_style.border_color = Color("#514B40")
	hex_style.set_border_width_all(1)
	hex_style.set_corner_radius_all(7)
	hex_style.content_margin_left = 6.0
	hex_style.content_margin_right = 6.0
	hex_input.add_theme_stylebox_override("normal", hex_style)
	hex_input.add_theme_stylebox_override("focus", hex_style)
	hex_input.add_theme_stylebox_override("read_only", hex_style)
	if use_gradient_color:
		paint_gradient_hex_input = hex_input
		hex_input.text_submitted.connect(_on_paint_gradient_hex_submitted)
	else:
		paint_hex_input = hex_input
		hex_input.text_submitted.connect(_on_paint_hex_submitted)
	hex_row.add_child(hex_input)

	var apply_button := Button.new()
	apply_button.name = "ApplyBuildingPaintGradientHexButton" if use_gradient_color else "ApplyBuildingPaintHexButton"
	apply_button.text = "APPLY"
	apply_button.custom_minimum_size = Vector2(_scaled(54.0), _scaled(34.0))
	apply_button.focus_mode = Control.FOCUS_NONE
	apply_button.add_theme_font_size_override("font_size", _scaled_font(10))
	_style_floor_option(apply_button, true)
	if use_gradient_color:
		paint_gradient_apply_button = apply_button
		apply_button.pressed.connect(_on_paint_gradient_hex_apply)
	else:
		apply_button.pressed.connect(_on_paint_hex_apply)
	hex_row.add_child(apply_button)
	return column


func _active_paint_draft_color() -> Color:
	return Color(paint_draft_exterior_color if selected_paint_tab == "Exterior" else paint_draft_interior_color)


func _active_paint_gradient_color() -> Color:
	return Color(paint_draft_exterior_gradient_color if selected_paint_tab == "Exterior" else paint_draft_interior_gradient_color)


func _active_paint_gradient_enabled() -> bool:
	return paint_draft_exterior_gradient_enabled if selected_paint_tab == "Exterior" else paint_draft_interior_gradient_enabled


func _active_paint_gradient_direction() -> int:
	return paint_draft_exterior_gradient_direction if selected_paint_tab == "Exterior" else paint_draft_interior_gradient_direction


func _select_paint_tab(tab_name: String) -> void:
	if tab_name != "Exterior" and tab_name != "Interior":
		return
	selected_paint_tab = tab_name
	for tab in paint_picker_content.find_children("BuildingPaintTab_*", "Button", true, false):
		_style_floor_option(tab as Button, (tab as Button).name == "BuildingPaintTab_" + selected_paint_tab)
	var mode_label := paint_picker_content.get_node_or_null("BuildingPaintModeLabel") as Label
	if is_instance_valid(mode_label):
		mode_label.text = "EXTERIOR BUILDING SURFACES" if tab_name == "Exterior" else "INTERIOR WALL SURFACES"
	_refresh_paint_picker_controls()


func _refresh_paint_picker_controls() -> void:
	if not is_instance_valid(paint_picker_content):
		return
	var selected_color := _active_paint_draft_color()
	var gradient_color := _active_paint_gradient_color()
	var gradient_enabled := _active_paint_gradient_enabled()
	if is_instance_valid(paint_color_spectrum):
		paint_color_spectrum.set_color_value(selected_color)
	if is_instance_valid(paint_hue_bar):
		paint_hue_bar.set_hue(selected_color.h)
	if is_instance_valid(paint_hex_input):
		paint_hex_input.text = "#" + selected_color.to_html(false).to_upper()
	if is_instance_valid(paint_gradient_color_spectrum):
		paint_gradient_color_spectrum.set_color_value(gradient_color)
		paint_gradient_color_spectrum.mouse_filter = Control.MOUSE_FILTER_STOP if gradient_enabled else Control.MOUSE_FILTER_IGNORE
	if is_instance_valid(paint_gradient_hue_bar):
		paint_gradient_hue_bar.set_hue(gradient_color.h)
		paint_gradient_hue_bar.mouse_filter = Control.MOUSE_FILTER_STOP if gradient_enabled else Control.MOUSE_FILTER_IGNORE
	if is_instance_valid(paint_gradient_hex_input):
		paint_gradient_hex_input.text = "#" + gradient_color.to_html(false).to_upper()
		paint_gradient_hex_input.editable = gradient_enabled
	if is_instance_valid(paint_gradient_apply_button):
		paint_gradient_apply_button.disabled = not gradient_enabled
	if is_instance_valid(paint_gradient_column):
		paint_gradient_column.modulate = Color(1.0, 1.0, 1.0, 1.0) if gradient_enabled else Color(1.0, 1.0, 1.0, 0.42)
	if is_instance_valid(paint_gradient_toggle):
		paint_gradient_toggle.set_pressed_no_signal(gradient_enabled)
		_style_floor_option(paint_gradient_toggle, gradient_enabled)
	if is_instance_valid(paint_gradient_direction_selector):
		paint_gradient_direction_selector.select(clampi(_active_paint_gradient_direction(), 0, 3))
		paint_gradient_direction_selector.disabled = not gradient_enabled
		_style_floor_option(paint_gradient_direction_selector, gradient_enabled)
	if is_instance_valid(paint_preview_swatch):
		paint_preview_swatch.color = selected_color
	if is_instance_valid(paint_preview_hex):
		paint_preview_hex.text = "#" + selected_color.to_html(false).to_upper()
	if is_instance_valid(paint_preview_gradient_swatch):
		paint_preview_gradient_swatch.color = selected_color
		var preview_material := paint_preview_gradient_swatch.material as ShaderMaterial
		if is_instance_valid(preview_material):
			preview_material.set_shader_parameter("first_color", selected_color)
			preview_material.set_shader_parameter("second_color", gradient_color)
			preview_material.set_shader_parameter("gradient_enabled", gradient_enabled)
			preview_material.set_shader_parameter("gradient_direction", clampi(_active_paint_gradient_direction(), 0, 3))
	if is_instance_valid(paint_gradient_preview_hex):
		paint_gradient_preview_hex.text = "#" + gradient_color.to_html(false).to_upper()
	if is_instance_valid(paint_picker_status):
		paint_picker_status.text = ("EXTERIOR" if selected_paint_tab == "Exterior" else "INTERIOR") + (" · GRADIENT" if gradient_enabled else " · SOLID")
		paint_picker_status.add_theme_color_override("font_color", TEXT_MUTED)


func _set_active_paint_draft_color(color: Color) -> void:
	var hex_value := "#" + color.to_html(false).to_upper()
	if selected_paint_tab == "Exterior":
		paint_draft_exterior_color = hex_value
	else:
		paint_draft_interior_color = hex_value
	if is_instance_valid(paint_preview_swatch):
		paint_preview_swatch.color = color
	if is_instance_valid(paint_preview_hex):
		paint_preview_hex.text = hex_value
	if is_instance_valid(paint_hex_input):
		paint_hex_input.text = hex_value
	if is_instance_valid(paint_picker_status):
		paint_picker_status.text = ("EXTERIOR" if selected_paint_tab == "Exterior" else "INTERIOR") + " · BASE COLOR"
		paint_picker_status.add_theme_color_override("font_color", TEXT_MUTED)
	if is_instance_valid(paint_hue_bar):
		paint_hue_bar.set_hue(color.h)
	if is_instance_valid(paint_preview_gradient_swatch):
		_refresh_paint_picker_controls()


func _set_active_paint_draft_gradient_color(color: Color) -> void:
	var hex_value := "#" + color.to_html(false).to_upper()
	if selected_paint_tab == "Exterior":
		paint_draft_exterior_gradient_color = hex_value
	else:
		paint_draft_interior_gradient_color = hex_value
	if is_instance_valid(paint_gradient_color_spectrum):
		paint_gradient_color_spectrum.set_color_value(color)
	if is_instance_valid(paint_gradient_hue_bar):
		paint_gradient_hue_bar.set_hue(color.h)
	if is_instance_valid(paint_gradient_hex_input):
		paint_gradient_hex_input.text = hex_value
	if is_instance_valid(paint_gradient_preview_hex):
		paint_gradient_preview_hex.text = hex_value
	_refresh_paint_picker_controls()


func _on_paint_spectrum_color_changed(color: Color) -> void:
	_set_active_paint_draft_color(color)


func _on_paint_gradient_spectrum_color_changed(color: Color) -> void:
	_set_active_paint_draft_gradient_color(color)


func _on_paint_hue_changed(hue: float) -> void:
	if not is_instance_valid(paint_color_spectrum):
		return
	paint_color_spectrum.set_hue(hue)
	_set_active_paint_draft_color(Color.from_hsv(
		hue, paint_color_spectrum.saturation, paint_color_spectrum.brightness
	))


func _on_paint_gradient_hue_changed(hue: float) -> void:
	if not is_instance_valid(paint_gradient_color_spectrum):
		return
	paint_gradient_color_spectrum.set_hue(hue)
	_set_active_paint_draft_gradient_color(Color.from_hsv(
		hue, paint_gradient_color_spectrum.saturation, paint_gradient_color_spectrum.brightness
	))


func _on_paint_hex_submitted(value: String) -> void:
	_apply_paint_hex(value)


func _on_paint_hex_apply() -> void:
	if is_instance_valid(paint_hex_input):
		_apply_paint_hex(paint_hex_input.text)


func _apply_paint_hex(value: String) -> void:
	var hex_value := value.strip_edges().trim_prefix("#")
	if hex_value.length() != 6 or not Color.html_is_valid(hex_value):
		if is_instance_valid(paint_picker_status):
			paint_picker_status.text = "INVALID BASE HEX CODE — USE #RRGGBB"
			paint_picker_status.add_theme_color_override("font_color", Color("#FF7777"))
		return
	var color := Color.from_string("#" + hex_value, _active_paint_draft_color())
	if is_instance_valid(paint_color_spectrum):
		paint_color_spectrum.set_color_value(color)
	_set_active_paint_draft_color(color)
	_refresh_paint_picker_controls()


func _on_paint_gradient_hex_submitted(value: String) -> void:
	_apply_paint_gradient_hex(value)


func _on_paint_gradient_hex_apply() -> void:
	if is_instance_valid(paint_gradient_hex_input) and _active_paint_gradient_enabled():
		_apply_paint_gradient_hex(paint_gradient_hex_input.text)


func _apply_paint_gradient_hex(value: String) -> void:
	if not _active_paint_gradient_enabled():
		return
	var hex_value := value.strip_edges().trim_prefix("#")
	if hex_value.length() != 6 or not Color.html_is_valid(hex_value):
		if is_instance_valid(paint_picker_status):
			paint_picker_status.text = "INVALID GRADIENT HEX CODE — USE #RRGGBB"
			paint_picker_status.add_theme_color_override("font_color", Color("#FF7777"))
		return
	var color := Color.from_string("#" + hex_value, _active_paint_gradient_color())
	if is_instance_valid(paint_gradient_color_spectrum):
		paint_gradient_color_spectrum.set_color_value(color)
	_set_active_paint_draft_gradient_color(color)


func _on_paint_gradient_toggled(enabled: bool) -> void:
	if selected_paint_tab == "Exterior":
		paint_draft_exterior_gradient_enabled = enabled
	else:
		paint_draft_interior_gradient_enabled = enabled
	_refresh_paint_picker_controls()


func _on_paint_gradient_direction_selected(index: int) -> void:
	if index < 0 or index >= PAINT_GRADIENT_DIRECTION_NAMES.size():
		return
	if selected_paint_tab == "Exterior":
		paint_draft_exterior_gradient_direction = index
	else:
		paint_draft_interior_gradient_direction = index
	_refresh_paint_picker_controls()


func _apply_paint_selection() -> void:
	selected_exterior_paint_color = _normalise_paint_hex(paint_draft_exterior_color, DEFAULT_EXTERIOR_PAINT_COLOR)
	selected_interior_paint_color = _normalise_paint_hex(paint_draft_interior_color, DEFAULT_INTERIOR_PAINT_COLOR)
	selected_exterior_paint_gradient_enabled = paint_draft_exterior_gradient_enabled
	selected_exterior_paint_gradient_color = _normalise_paint_hex(paint_draft_exterior_gradient_color, DEFAULT_PAINT_GRADIENT_COLOR)
	selected_exterior_paint_gradient_direction = clampi(paint_draft_exterior_gradient_direction, 0, 3)
	selected_interior_paint_gradient_enabled = paint_draft_interior_gradient_enabled
	selected_interior_paint_gradient_color = _normalise_paint_hex(paint_draft_interior_gradient_color, DEFAULT_PAINT_GRADIENT_COLOR)
	selected_interior_paint_gradient_direction = clampi(paint_draft_interior_gradient_direction, 0, 3)
	_update_floor_count_display()

func _get_building_total_cost_breakdown() -> Dictionary:
	return BuildingCostEngineScript.get_building_total_cost_breakdown(_get_building_preview_configuration())


func _get_building_body_type_cost_breakdown() -> Dictionary:
	return BuildingCostEngineScript.get_skyscraper_body_breakdown(
		building_width_metres,
		building_depth_metres,
		selected_floor_count,
		selected_building_body_type
	)


func _get_balcony_cost_breakdown() -> Dictionary:
	return BuildingCostEngineScript.get_balcony_breakdown(
		building_width_metres,
		building_depth_metres,
		selected_floor_count,
		selected_balcony_enabled
	)


func _get_vertical_access_cost_breakdown() -> Dictionary:
	return BuildingCostEngineScript.get_vertical_access_breakdown(
		selected_floor_count,
		selected_elevator_count,
		selected_elevators_enabled,
		selected_staircase_count,
		selected_stairs_enabled
	)


func _get_door_upgrade_breakdown(door_design: String = "") -> Dictionary:
	var design := selected_door_design if door_design.is_empty() else door_design
	return BuildingCostEngineScript.get_door_upgrade_breakdown(selected_floor_count, selected_rooms_per_floor, design)


func _get_selected_door_upgrade_cost() -> int:
	var breakdown := _get_door_upgrade_breakdown()
	return int(breakdown["sliding_upgrade_cost"]) if selected_door_type == "Sliding" else 0


func _format_door_type_picker_value(door_type: String) -> String:
	var breakdown := _get_door_upgrade_breakdown()
	var count := int(breakdown["total_configurable_door_count"])
	if door_type == "Sliding":
		return "SELECTED: SLIDING\n%d DOORS" % count
	return "SELECTED: HINGED / PUSH-PULL\n%d DOORS" % count


func _format_door_design_picker_value(door_design: String) -> String:
	var breakdown := _get_door_upgrade_breakdown(door_design)
	var count := int(breakdown["total_configurable_door_count"])
	if door_design == DEFAULT_DOOR_DESIGN:
		return "SELECTED: %s\n%d DOORS" % [door_design.to_upper(), count]
	return "SELECTED: %s\n%d DOORS" % [door_design.to_upper(), count]


func _format_building_cost(amount: int) -> String:
	var digits := str(amount)
	var formatted := ""
	for index in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			formatted += ","
		formatted += digits.substr(index, 1)
	return formatted


func _format_component_value(component_id: String, value: int) -> String:
	match component_id:
		"BuildingFloorCount":
			return _format_floor_count(value)
		"BuildingRoomsPerFloor":
			return _format_rooms_per_floor(value)
		"BuildingWidth", "BuildingDepth":
			return "%d M" % value
	return str(value)


func _style_floor_option(option_button: Button, selected: bool) -> void:
	option_button.set_meta("selected_floor_option", selected)
	option_button.set_meta("custom_worksite_button", true)
	option_button.focus_mode = Control.FOCUS_NONE
	option_button.add_theme_color_override("font_color", TEXT_MAIN)
	option_button.add_theme_color_override("font_hover_color", Color.WHITE)
	option_button.add_theme_color_override("font_pressed_color", Color("#FFF1D8"))
	option_button.add_theme_color_override("font_disabled_color", Color("#77736B"))
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var background := Color("#805821") if selected else Color("#202326")
		var border := ACCENT if selected else Color("#49443B")
		var border_width := 2 if selected else 1
		match state:
			"hover":
				background = Color("#956A2E") if selected else Color("#2A2E30")
				border = Color("#E0B875") if selected else Color("#8D704A")
			"pressed":
				background = Color("#6D4A20") if selected else Color("#191C1E")
			"focus":
				border = Color("#E0B875")
				border_width = 2
			"disabled":
				background = Color("#242628")
				border = Color("#393C3D")
		var style := _make_worksite_stylebox(background, border, 7, border_width, 0.0)
		option_button.add_theme_stylebox_override(state, style)


func _apply_floor_count_selection() -> void:
	selected_floor_count = clampi(floor_selection_draft, 1, 30)
	if selected_floor_count <= 1:
		selected_stairs_enabled = false
		selected_elevators_enabled = false
		selected_staircase_count = 0
		selected_elevator_count = 0
	else:
		if not selected_stairs_enabled and not selected_elevators_enabled:
			selected_stairs_enabled = true
			selected_elevators_enabled = true
			selected_staircase_count = 1
			selected_elevator_count = 2
		if selected_stairs_enabled and selected_staircase_count == 0:
			selected_staircase_count = 1
		if selected_elevators_enabled and selected_elevator_count == 0:
			selected_elevator_count = 2
	var previous_width := building_width_metres
	var required_width := maxf(
		float(BuildingEngineScript.get_minimum_building_width_for_floor_count(selected_floor_count)),
		BuildingInternalLayoutScript.get_required_building_width_metres(selected_elevator_count, selected_staircase_count)
	)
	if building_width_metres < required_width:
		building_width_metres = ceilf(required_width / float(BUILDING_DIMENSION_STEP_METRES)) * BUILDING_DIMENSION_STEP_METRES
		building_width_selection_draft = roundi(building_width_metres)
		set_meta("last_floor_count_width_adjustment", {
			"from_metres": previous_width,
			"to_metres": building_width_metres,
			"floor_count": selected_floor_count,
			"reason": "internal_core_room_clearance"
		})
	else:
		set_meta("last_floor_count_width_adjustment", {})
	var previous_depth := building_depth_metres
	var required_depth := maxf(
		float(BuildingEngineScript.get_minimum_building_depth_for_floor_count(selected_floor_count)),
		BuildingInternalLayoutScript.get_required_building_depth_metres(selected_staircase_count, selected_elevator_count)
	)
	if building_depth_metres < required_depth:
		building_depth_metres = ceilf(required_depth / float(BUILDING_DIMENSION_STEP_METRES)) * BUILDING_DIMENSION_STEP_METRES
		building_depth_selection_draft = roundi(building_depth_metres)
		set_meta("last_floor_count_depth_adjustment", {
			"from_metres": previous_depth,
			"to_metres": building_depth_metres,
			"floor_count": selected_floor_count,
			"reason": "internal_vertical_access_clearance"
		})
	else:
		set_meta("last_floor_count_depth_adjustment", {})
	_reconcile_room_capacity()
	if selected_floor_count < MIN_SKYSCRAPER_FLOOR_COUNT:
		selected_building_body_type = DEFAULT_BUILDING_BODY_TYPE
		building_body_type_selection_draft = DEFAULT_BUILDING_BODY_TYPE
	_update_floor_count_display()


func _apply_rooms_per_floor_selection() -> void:
	var maximum_supported := _get_max_supported_rooms_per_floor()
	selected_rooms_per_floor = clampi(
		rooms_selection_draft, MIN_ROOMS_PER_FLOOR, maxi(MIN_ROOMS_PER_FLOOR, maximum_supported)
	)
	rooms_selection_draft = selected_rooms_per_floor
	_update_floor_count_display()


func _reconcile_room_capacity() -> void:
	var maximum_supported := _get_max_supported_rooms_per_floor()
	selected_rooms_per_floor = clampi(
		mini(selected_rooms_per_floor, maxi(MIN_ROOMS_PER_FLOOR, maximum_supported)),
		MIN_ROOMS_PER_FLOOR,
		MAX_ROOMS_PER_FLOOR
	)
	rooms_selection_draft = selected_rooms_per_floor


func _apply_construction_worker_count_selection() -> void:
	selected_construction_worker_count = clampi(construction_worker_selection_draft, 1, 50)
	construction_worker_selection_draft = selected_construction_worker_count
	_update_floor_count_display()


func _apply_building_width_selection() -> void:
	var required_width := BuildingInternalLayoutScript.get_required_building_width_metres(
		selected_elevator_count, selected_staircase_count
	)
	building_width_metres = clampf(
		float(building_width_selection_draft),
		ceilf(maxf(MIN_BUILDING_WIDTH_METRES, maxf(float(BuildingEngineScript.get_minimum_building_width_for_floor_count(selected_floor_count)), required_width)) / float(BUILDING_DIMENSION_STEP_METRES)) * BUILDING_DIMENSION_STEP_METRES,
		MAX_BUILDING_WIDTH_METRES
	)
	building_width_selection_draft = roundi(building_width_metres)
	_reconcile_room_capacity()
	_update_floor_count_display()


func _apply_building_depth_selection() -> void:
	var minimum_depth := maxf(
		float(BuildingEngineScript.get_minimum_building_depth_for_floor_count(selected_floor_count)),
		BuildingInternalLayoutScript.get_required_building_depth_metres(selected_staircase_count, selected_elevator_count)
	)
	building_depth_metres = clampf(
		ceilf(maxf(float(building_depth_selection_draft), minimum_depth) / float(BUILDING_DIMENSION_STEP_METRES)) * BUILDING_DIMENSION_STEP_METRES,
		MIN_BUILDING_DEPTH_METRES,
		MAX_BUILDING_DEPTH_METRES
	)
	building_depth_selection_draft = roundi(building_depth_metres)
	_reconcile_room_capacity()
	_update_floor_count_display()


func _update_floor_count_display() -> void:
	var maximum_supported_rooms := _get_max_supported_rooms_per_floor()
	var door_breakdown := _get_door_upgrade_breakdown()
	if selected_floor_count < MIN_SKYSCRAPER_FLOOR_COUNT:
		selected_building_body_type = DEFAULT_BUILDING_BODY_TYPE
		building_body_type_selection_draft = DEFAULT_BUILDING_BODY_TYPE
	var floor_cost_breakdown := BuildingCostEngineScript.get_floor_cost_breakdown(building_width_metres, building_depth_metres, selected_floor_count)
	var floor_design_cost_breakdown := BuildingCostEngineScript.get_floor_design_cost_breakdown(building_width_metres, building_depth_metres, selected_floor_count)
	var floor_color_cost_breakdown := BuildingCostEngineScript.get_floor_color_cost_breakdown(building_width_metres, building_depth_metres, selected_floor_count)
	var exterior_paint_cost_breakdown := BuildingCostEngineScript.get_exterior_paint_cost_breakdown(building_width_metres, building_depth_metres, selected_floor_count, selected_exterior_paint_gradient_enabled)
	var interior_paint_cost_breakdown := BuildingCostEngineScript.get_interior_paint_cost_breakdown(building_width_metres, building_depth_metres, selected_floor_count, selected_interior_paint_gradient_enabled)
	var building_total_cost_breakdown := _get_building_total_cost_breakdown()
	var building_total_cost := int(building_total_cost_breakdown.get("total", 0))
	if is_instance_valid(preview_cost_label):
		preview_cost_label.text = "TOTAL BUILDING COST · $%s" % _format_building_cost(building_total_cost)
	set_meta("building_total_cost_breakdown", building_total_cost_breakdown.duplicate(true))
	set_meta("building_total_cost", building_total_cost)
	if is_instance_valid(floor_count_button):
		floor_count_button.text = "NUMBER OF FLOORS\n%s" % _format_floor_count(selected_floor_count)
	if is_instance_valid(construction_worker_count_button):
		construction_worker_count_button.text = "SITE CREW\n%d WORKERS" % selected_construction_worker_count
	var rooms_cost_breakdown := BuildingCostEngineScript.get_rooms_per_floor_breakdown(selected_floor_count, selected_rooms_per_floor)
	if is_instance_valid(rooms_per_floor_button):
		rooms_per_floor_button.text = "ROOMS PER FLOOR\n%s" % _format_rooms_per_floor(selected_rooms_per_floor)
	if is_instance_valid(building_width_button):
		building_width_button.text = "BUILDING WIDTH\n%d M" % roundi(building_width_metres)
	if is_instance_valid(building_depth_button):
		building_depth_button.text = "BUILDING DEPTH\n%d M" % roundi(building_depth_metres)
	if is_instance_valid(door_type_button):
		var door_count := int(door_breakdown["total_configurable_door_count"])
		door_type_button.text = "DOORS\n%s · %s\n%d DOORS" % [selected_door_type.to_upper(), selected_door_design.to_upper(), door_count]
	if is_instance_valid(paint_button):
		paint_button.text = "PAINT\nEXTERIOR %s · INTERIOR %s" % ["GRADIENT" if selected_exterior_paint_gradient_enabled else "SOLID", "GRADIENT" if selected_interior_paint_gradient_enabled else "SOLID"]
	var balcony_breakdown := BuildingCostEngineScript.get_balcony_breakdown(
		building_width_metres,
		building_depth_metres,
		selected_floor_count,
		selected_balcony_enabled
	)
	if is_instance_valid(building_body_type_button):
		building_body_type_button.text = "BODY TYPE\n%s" % selected_building_body_type.to_upper()
	if is_instance_valid(balcony_button):
		balcony_button.text = "BALCONY\n%s" % (("CONTINUOUS · %d FLOORS" % int(balcony_breakdown["balcony_floor_count"])) if selected_balcony_enabled else "DISABLED")
	if is_instance_valid(floor_design_button):
		floor_design_button.text = "FLOOR DESIGN\n%s · FLOOR COLOR" % selected_floor_design.to_upper()
	var vertical_access_breakdown := _get_vertical_access_cost_breakdown()
	if is_instance_valid(vertical_access_button):
		vertical_access_button.text = "VERTICAL ACCESS\n%s ELEVATOR · %s STAIR" % [str(selected_elevator_count) if selected_elevators_enabled else "OFF", str(selected_staircase_count) if selected_stairs_enabled else "OFF"]
		vertical_access_button.disabled = selected_floor_count <= 1
	set_meta("selected_stairs_enabled", selected_stairs_enabled)
	set_meta("selected_elevators_enabled", selected_elevators_enabled)
	set_meta("selected_staircase_count", selected_staircase_count)
	set_meta("selected_elevator_count", selected_elevator_count)
	set_meta("selected_floor_count", selected_floor_count)
	set_meta("selected_construction_worker_count", selected_construction_worker_count)
	set_meta("construction_worker_count_minimum", 1)
	set_meta("construction_worker_count_maximum", 50)
	set_meta("total_floor_area_square_metres", BuildingCostEngineScript.get_total_floor_area(building_width_metres, building_depth_metres, selected_floor_count))
	set_meta("floor_cost_rate_per_square_metre_per_floor", BuildingCostEngineScript.FLOOR_COST_PER_SQUARE_METRE)
	set_meta("floor_cost_breakdown", floor_cost_breakdown.duplicate(true))
	set_meta("floor_total_cost", int(floor_cost_breakdown["total"]))
	set_meta("floor_design_cost_rate_per_square_metre", BuildingCostEngineScript.FLOOR_DESIGN_COST_PER_SQUARE_METRE)
	set_meta("floor_design_cost_breakdown", floor_design_cost_breakdown.duplicate(true))
	set_meta("floor_design_total_cost", int(floor_design_cost_breakdown["total"]))
	set_meta("floor_color_cost_rate_per_square_metre", BuildingCostEngineScript.FLOOR_COLOR_COST_PER_SQUARE_METRE)
	set_meta("floor_color_cost_breakdown", floor_color_cost_breakdown.duplicate(true))
	set_meta("floor_color_total_cost", int(floor_color_cost_breakdown["total"]))
	set_meta("exterior_paint_cost_breakdown", exterior_paint_cost_breakdown.duplicate(true))
	set_meta("exterior_paint_cost_rate_per_square_metre", float(exterior_paint_cost_breakdown["rate_per_square_metre"]))
	set_meta("exterior_paint_total_cost", int(exterior_paint_cost_breakdown["total"]))
	set_meta("interior_paint_cost_breakdown", interior_paint_cost_breakdown.duplicate(true))
	set_meta("interior_paint_cost_rate_per_square_metre", float(interior_paint_cost_breakdown["rate_per_square_metre"]))
	set_meta("interior_paint_total_cost", int(interior_paint_cost_breakdown["total"]))
	set_meta("elevator_cost_rate_per_floor", BuildingCostEngineScript.ELEVATOR_COST_PER_FLOOR)
	set_meta("staircase_cost_rate_per_floor", BuildingCostEngineScript.STAIRCASE_COST_PER_FLOOR)
	set_meta("vertical_access_cost_breakdown", vertical_access_breakdown.duplicate(true))
	set_meta("elevator_cost", int(vertical_access_breakdown["elevator_cost"]))
	set_meta("staircase_cost", int(vertical_access_breakdown["staircase_cost"]))
	set_meta("vertical_access_total_cost", int(vertical_access_breakdown["total"]))
	var selected_floor_features := BuildingEngineScript.get_floor_function_availability(selected_floor_count)
	set_meta("selected_floor_function_availability", selected_floor_features.duplicate(true))
	set_meta("selected_stairs_available", bool(selected_floor_features["stairs"]))
	set_meta("selected_elevators_available", bool(selected_floor_features["elevators"]))
	set_meta("selected_automatic_roof_available", bool(selected_floor_features["roof"]))
	set_meta("selected_skyscraper_body_available", bool(selected_floor_features["skyscraper_body"]))
	set_meta("minimum_building_width_for_selected_floors_metres", BuildingEngineScript.get_minimum_building_width_for_floor_count(selected_floor_count))
	set_meta("minimum_building_depth_for_selected_floors_metres", BuildingEngineScript.get_minimum_building_depth_for_floor_count(selected_floor_count))
	set_meta("selected_rooms_per_floor", selected_rooms_per_floor)
	set_meta("rooms_per_floor_cost_rate", BuildingCostEngineScript.ROOM_COST_PER_ROOM_PER_FLOOR)
	set_meta("rooms_per_floor_cost_breakdown", rooms_cost_breakdown.duplicate(true))
	set_meta("rooms_per_floor_total_cost", int(rooms_cost_breakdown["total"]))
	set_meta("building_footprint_width_metres", building_width_metres)
	set_meta("building_footprint_depth_metres", building_depth_metres)
	set_meta("building_width_cost", BuildingCostEngineScript.get_width_cost(building_width_metres))
	set_meta("building_depth_cost", BuildingCostEngineScript.get_depth_cost(building_depth_metres))
	set_meta("building_dimensions_cost", BuildingCostEngineScript.get_dimensions_cost(building_width_metres, building_depth_metres))
	set_meta("minimum_room_width_metres", BuildingEngineScript.MIN_ROOM_WIDTH_METRES)
	set_meta("minimum_room_depth_metres", BuildingEngineScript.MIN_ROOM_DEPTH_METRES)
	set_meta("maximum_supported_rooms_per_floor", maximum_supported_rooms)
	set_meta("selected_building_width_metres", building_width_metres)
	set_meta("selected_building_depth_metres", building_depth_metres)
	set_meta("selected_maximum_supported_rooms_per_floor", maximum_supported_rooms)
	set_meta("selected_door_type", selected_door_type)
	set_meta("selected_configurable_door_count", int(door_breakdown["total_configurable_door_count"]))
	set_meta("selected_room_door_count", int(door_breakdown["room_door_count"]))
	set_meta("selected_main_entrance_door_count", int(door_breakdown["entrance_door_count"]))
	set_meta("sliding_door_upgrade_rate_per_door", int(door_breakdown["sliding_upgrade_rate_per_door"]))
	set_meta("sliding_door_upgrade_cost", int(door_breakdown["sliding_upgrade_cost"]))
	set_meta("door_design_upgrade_rate_per_door", int(door_breakdown["door_design_upgrade_rate_per_door"]))
	set_meta("door_design_upgrade_cost", int(door_breakdown["door_design_upgrade_cost"]))
	set_meta("total_door_upgrade_cost", int(door_breakdown["total_door_upgrade_cost"]))
	set_meta("selected_door_opening_type_upgrade_cost", _get_selected_door_upgrade_cost())
	set_meta("door_upgrade_breakdown", door_breakdown.duplicate(true))
	set_meta("selected_door_design", selected_door_design)
	set_meta("selected_building_body_type", selected_building_body_type)
	set_meta("skyscraper_body_minimum_floor_count", MIN_SKYSCRAPER_FLOOR_COUNT)
	set_meta("building_body_type_cost_rate_per_square_metre", BuildingCostEngineScript.SKYSCRAPER_BODY_COST_PER_SQUARE_METRE)
	set_meta("building_body_type_cost_breakdown", _get_building_body_type_cost_breakdown().duplicate(true))
	set_meta("building_body_type_cost", int(_get_building_body_type_cost_breakdown()["total"]))
	set_meta("selected_balcony_enabled", selected_balcony_enabled)
	set_meta("selected_balcony_layout", "Continuous Perimeter" if selected_balcony_enabled else "Disabled")
	set_meta("selected_balcony_count", _get_selected_balcony_count_preview())
	set_meta("selected_balcony_ground_floor_open_terrace", false)
	set_meta("selected_balcony_guardrail_floor_count", _get_selected_balcony_count_preview())
	set_meta("balcony_cost_rate_per_square_metre", BuildingCostEngineScript.BALCONY_COST_PER_SQUARE_METRE)
	set_meta("balcony_cost_breakdown", balcony_breakdown.duplicate(true))
	set_meta("balcony_cost", int(balcony_breakdown["total"]))
	set_meta("selected_exterior_paint_color", selected_exterior_paint_color)
	set_meta("selected_interior_paint_color", selected_interior_paint_color)
	set_meta("selected_exterior_paint_gradient_enabled", selected_exterior_paint_gradient_enabled)
	set_meta("selected_exterior_paint_gradient_color", selected_exterior_paint_gradient_color)
	set_meta("selected_exterior_paint_gradient_direction", selected_exterior_paint_gradient_direction)
	set_meta("selected_interior_paint_gradient_enabled", selected_interior_paint_gradient_enabled)
	set_meta("selected_interior_paint_gradient_color", selected_interior_paint_gradient_color)
	set_meta("selected_interior_paint_gradient_direction", selected_interior_paint_gradient_direction)
	set_meta("selected_floor_design", selected_floor_design)
	set_meta("selected_floor_color", selected_floor_color)

	_refresh_building_preview()

func _on_worksite_back_pressed() -> void:
	set_meta("worksite_back_requested", true)
	back_requested.emit()


func _on_create_building_pressed() -> void:
	if creation_pending:
		return
	creation_pending = true
	create_building_button.disabled = true
	var building_total_cost_breakdown := _get_building_total_cost_breakdown()
	var building_total_cost := int(building_total_cost_breakdown.get("total", 0))
	set_meta("building_total_cost_breakdown", building_total_cost_breakdown.duplicate(true))
	set_meta("building_total_cost", building_total_cost)
	create_building_requested.emit({
		"building_total_cost_breakdown": building_total_cost_breakdown,
		"building_total_cost": building_total_cost,
		"floor_count": selected_floor_count,
		"construction_worker_count": selected_construction_worker_count,
		"rooms_per_floor": selected_rooms_per_floor,
		"stairs_enabled": selected_stairs_enabled,
		"elevators_enabled": selected_elevators_enabled,
		"staircase_count": selected_staircase_count,
		"elevator_count": selected_elevator_count,
		"building_width_metres": roundi(building_width_metres),
		"building_depth_metres": roundi(building_depth_metres),
		"total_floor_area_square_metres": BuildingCostEngineScript.get_total_floor_area(building_width_metres, building_depth_metres, selected_floor_count),
		"floor_cost_rate_per_square_metre_per_floor": BuildingCostEngineScript.FLOOR_COST_PER_SQUARE_METRE,
		"floor_cost_breakdown": BuildingCostEngineScript.get_floor_cost_breakdown(building_width_metres, building_depth_metres, selected_floor_count),
		"floor_total_cost": BuildingCostEngineScript.get_floor_cost(building_width_metres, building_depth_metres, selected_floor_count),
		"floor_design_cost_rate_per_square_metre": BuildingCostEngineScript.FLOOR_DESIGN_COST_PER_SQUARE_METRE,
		"floor_design_cost_breakdown": BuildingCostEngineScript.get_floor_design_cost_breakdown(building_width_metres, building_depth_metres, selected_floor_count),
		"floor_design_total_cost": BuildingCostEngineScript.get_floor_design_cost(building_width_metres, building_depth_metres, selected_floor_count),
		"floor_color_cost_rate_per_square_metre": BuildingCostEngineScript.FLOOR_COLOR_COST_PER_SQUARE_METRE,
		"floor_color_cost_breakdown": BuildingCostEngineScript.get_floor_color_cost_breakdown(building_width_metres, building_depth_metres, selected_floor_count),
		"floor_color_total_cost": BuildingCostEngineScript.get_floor_color_cost(building_width_metres, building_depth_metres, selected_floor_count),
		"exterior_paint_cost_breakdown": BuildingCostEngineScript.get_exterior_paint_cost_breakdown(building_width_metres, building_depth_metres, selected_floor_count, selected_exterior_paint_gradient_enabled),
		"exterior_paint_total_cost": BuildingCostEngineScript.get_exterior_paint_cost(building_width_metres, building_depth_metres, selected_floor_count, selected_exterior_paint_gradient_enabled),
		"interior_paint_cost_breakdown": BuildingCostEngineScript.get_interior_paint_cost_breakdown(building_width_metres, building_depth_metres, selected_floor_count, selected_interior_paint_gradient_enabled),
		"interior_paint_total_cost": BuildingCostEngineScript.get_interior_paint_cost(building_width_metres, building_depth_metres, selected_floor_count, selected_interior_paint_gradient_enabled),
		"door_type": selected_door_type,
		"door_design": selected_door_design,
		"building_body_type": selected_building_body_type,
		"balcony_enabled": selected_balcony_enabled,
		"balcony_layout": "Continuous Perimeter" if selected_balcony_enabled else "Disabled",
		"exterior_paint_color": selected_exterior_paint_color,
		"interior_paint_color": selected_interior_paint_color,
		"exterior_paint_gradient_enabled": selected_exterior_paint_gradient_enabled,
		"exterior_paint_gradient_color": selected_exterior_paint_gradient_color,
		"exterior_paint_gradient_direction": selected_exterior_paint_gradient_direction,
		"interior_paint_gradient_enabled": selected_interior_paint_gradient_enabled,
		"interior_paint_gradient_color": selected_interior_paint_gradient_color,
		"interior_paint_gradient_direction": selected_interior_paint_gradient_direction,
		"floor_design": selected_floor_design,
		"floor_color": selected_floor_color,
	})


func set_creation_pending(is_pending: bool) -> void:
	creation_pending = is_pending
	if is_instance_valid(create_building_button):
		create_building_button.disabled = is_pending

func show_creation_failure(error_message: String, diagnostic_log: String) -> void:
	set_creation_pending(false)
	creation_debug_error = error_message.strip_edges()
	creation_debug_log = diagnostic_log.strip_edges()
	if creation_debug_log.is_empty():
		creation_debug_log = "DIGITAL WORLD BUILDING CREATION DIAGNOSTICS\nFailure: " + creation_debug_error
	if is_instance_valid(creation_debug_overlay):
		creation_debug_overlay.queue_free()
	creation_debug_overlay = Control.new()
	creation_debug_overlay.name = "BuildingCreationDebugPanel"
	creation_debug_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	creation_debug_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	screen_root.add_child(creation_debug_overlay)

	var shade := ColorRect.new()
	shade.name = "BuildingCreationDebugShade"
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.015, 0.020, 0.025, 0.88)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	creation_debug_overlay.add_child(shade)

	var panel := PanelContainer.new()
	panel.name = "BuildingCreationDebugCard"
	panel.anchor_left = 0.035
	panel.anchor_top = 0.045
	panel.anchor_right = 0.965
	panel.anchor_bottom = 0.955
	panel.offset_left = 0.0
	panel.offset_top = 0.0
	panel.offset_right = 0.0
	panel.offset_bottom = 0.0
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#171B1E")
	panel_style.border_color = Color("#A64B43")
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(10)
	panel_style.content_margin_left = _scaled(14.0)
	panel_style.content_margin_right = _scaled(14.0)
	panel_style.content_margin_top = _scaled(12.0)
	panel_style.content_margin_bottom = _scaled(12.0)
	panel.add_theme_stylebox_override("panel", panel_style)
	creation_debug_overlay.add_child(panel)

	var content := VBoxContainer.new()
	content.name = "BuildingCreationDebugContent"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", roundi(_scaled(9.0)))
	panel.add_child(content)

	var heading := Label.new()
	heading.name = "BuildingCreationDebugHeading"
	heading.text = "BUILDING CREATION FAILED"
	heading.add_theme_font_size_override("font_size", _scaled_font(20))
	heading.add_theme_color_override("font_color", Color("#F08C80"))
	content.add_child(heading)

	var error_label := Label.new()
	error_label.name = "BuildingCreationDebugError"
	error_label.text = creation_debug_error
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error_label.add_theme_font_size_override("font_size", _scaled_font(14))
	error_label.add_theme_color_override("font_color", TEXT_MAIN)
	content.add_child(error_label)

	var log_view := TextEdit.new()
	log_view.name = "BuildingCreationDebugLog"
	log_view.text = creation_debug_log
	log_view.editable = false
	log_view.selecting_enabled = true
	log_view.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	log_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_view.custom_minimum_size = Vector2(0.0, _scaled(135.0))
	log_view.add_theme_color_override("background_color", Color("#0D1114"))
	log_view.add_theme_color_override("font_color", Color("#D6DED9"))
	log_view.add_theme_font_size_override("font_size", _scaled_font(12))
	content.add_child(log_view)

	var actions := HBoxContainer.new()
	actions.name = "BuildingCreationDebugActions"
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_theme_constant_override("separation", roundi(_scaled(10.0)))
	content.add_child(actions)

	creation_debug_copy_button = _button("COPY LOGS", true, ACCENT)
	creation_debug_copy_button.name = "BuildingCreationDebugCopyButton"
	creation_debug_copy_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	creation_debug_copy_button.pressed.connect(_copy_creation_debug_logs)
	actions.add_child(creation_debug_copy_button)

	var close_button := _button("CLOSE", false, TEXT_MUTED)
	close_button.name = "BuildingCreationDebugCloseButton"
	close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_button.pressed.connect(_close_creation_debug_panel)
	actions.add_child(close_button)

	set_meta("creation_debug_panel_visible", true)
	set_meta("creation_debug_copy_available", true)
	set_meta("last_creation_debug_log", creation_debug_log)


func _copy_creation_debug_logs() -> void:
	if creation_debug_log.is_empty():
		return
	DisplayServer.clipboard_set(creation_debug_log)
	if is_instance_valid(creation_debug_copy_button):
		creation_debug_copy_button.text = "LOGS COPIED"


func _close_creation_debug_panel() -> void:
	if is_instance_valid(creation_debug_overlay):
		creation_debug_overlay.queue_free()
	creation_debug_overlay = null
	creation_debug_copy_button = null
	set_meta("creation_debug_panel_visible", false)
