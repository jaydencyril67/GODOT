extends Node3D
## Geometry-first asset studio with responsive preview, material palettes and touch orbit.

signal back_requested

const MODEL_RESOURCE_PATH := "res://assets/test.glb"
const PAINTER_SHADER: Shader = preload("res://shaders/art_factory_painter.gdshader")
const DEFAULT_VARIATION := 0.36
const DEFAULT_BRUSH_SCALE := 4.2
const MODEL_DISPLAY_SIZE := 1.85
const CAMERA_MIN_DISTANCE := 2.25
const CAMERA_MAX_DISTANCE := 6.2
const PAINT_PRESETS := [
	{"id":"linen","label":"LINEN","base":Color("#D8CEBE"),"accent":Color("#AFA08B"),"roughness":0.94},
	{"id":"stone","label":"STONE","base":Color("#B9BEBA"),"accent":Color("#858F8C"),"roughness":0.88},
	{"id":"sage","label":"SAGE","base":Color("#A4A98D"),"accent":Color("#707A5D"),"roughness":0.91},
	{"id":"clay","label":"CLAY","base":Color("#C58F72"),"accent":Color("#8F5F4A"),"roughness":0.9},
	{"id":"walnut","label":"WALNUT","base":Color("#9A7657"),"accent":Color("#5D4130"),"roughness":0.86},
	{"id":"graphite","label":"GRAPHITE","base":Color("#71797D"),"accent":Color("#3D464B"),"roughness":0.8}
]

@onready var model_anchor: Node3D = $ModelAnchor
@onready var chair_asset: Node3D = $ModelAnchor/ChairAsset
@onready var studio_camera: Camera3D = $StudioCamera

var painter_material: ShaderMaterial
var palette_buttons: Array[Button] = []
var variation_slider: HSlider
var brush_slider: HSlider
var model_mesh_instances: Array[MeshInstance3D] = []
var camera_target := Vector3(0.0, 1.0, 0.0)
var camera_yaw := 0.62
var camera_pitch := 0.16
var camera_distance := 4.15
var mouse_drag_active := false


func _ready() -> void:
	set_meta("art_factory_requires_account", false)
	set_meta("art_factory_model_resource_path", MODEL_RESOURCE_PATH)
	set_meta("art_factory_geometry_only_input", true)
	set_meta("art_factory_material_system", "procedural_object_space_multicolor_paint")
	set_meta("art_factory_touch_orbit_enabled", true)
	set_meta("art_factory_building_geometry_modified", false)
	_prepare_model()
	_create_painter_material()
	_apply_material_to_model()
	_build_interface()
	_update_camera()


func _prepare_model() -> void:
	if not is_instance_valid(chair_asset):
		push_error("[ArtFactory] Geometry-only chair scene is missing.")
		set_meta("art_factory_model_loaded", false)
		return
	model_anchor.scale = Vector3.ONE
	_collect_mesh_instances(chair_asset, model_mesh_instances)
	if model_mesh_instances.is_empty():
		push_error("[ArtFactory] test.glb contains no renderable MeshInstance3D.")
		set_meta("art_factory_model_loaded", false)
		return
	var bounds := _get_model_bounds()
	if bounds.size.length() <= 0.0001:
		push_error("[ArtFactory] Imported chair has empty geometry bounds.")
		set_meta("art_factory_model_loaded", false)
		return
	var largest_dimension := maxf(maxf(bounds.size.x, bounds.size.y), bounds.size.z)
	var scale_factor := MODEL_DISPLAY_SIZE / maxf(largest_dimension, 0.001)
	var center := bounds.position + bounds.size * 0.5
	model_anchor.scale = Vector3.ONE * scale_factor
	model_anchor.position = Vector3(-center.x * scale_factor, 0.272 - bounds.position.y * scale_factor, -center.z * scale_factor)
	var fitted_height := bounds.size.y * scale_factor
	camera_target = Vector3(0.0, 0.272 + fitted_height * 0.53, 0.0)
	camera_distance = clampf(3.15 + largest_dimension * 0.42, CAMERA_MIN_DISTANCE, CAMERA_MAX_DISTANCE)
	var surface_count := 0
	for mesh_instance in model_mesh_instances:
		if mesh_instance.mesh != null:
			surface_count += mesh_instance.mesh.get_surface_count()
	set_meta("art_factory_model_loaded", true)
	set_meta("art_factory_mesh_instance_count", model_mesh_instances.size())
	set_meta("art_factory_surface_count", surface_count)
	set_meta("art_factory_source_mesh_is_not_modified", true)


func _collect_mesh_instances(node: Node, output: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		output.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_mesh_instances(child, output)


func _get_model_bounds() -> AABB:
	var combined := AABB()
	var has_bounds := false
	var anchor_inverse := model_anchor.global_transform.affine_inverse()
	for mesh_instance in model_mesh_instances:
		if mesh_instance.mesh == null:
			continue
		var relative_transform: Transform3D = anchor_inverse * mesh_instance.global_transform
		var transformed_bounds := _transform_bounds(mesh_instance.get_aabb(), relative_transform)
		if not has_bounds:
			combined = transformed_bounds
			has_bounds = true
		else:
			combined = combined.merge(transformed_bounds)
	return combined


func _transform_bounds(source: AABB, relative_transform: Transform3D) -> AABB:
	var result := AABB()
	var has_point := false
	for corner_index in range(8):
		var corner := Vector3(
			source.position.x + (source.size.x if (corner_index & 1) != 0 else 0.0),
			source.position.y + (source.size.y if (corner_index & 2) != 0 else 0.0),
			source.position.z + (source.size.z if (corner_index & 4) != 0 else 0.0)
		)
		var point: Vector3 = relative_transform * corner
		if not has_point:
			result = AABB(point, Vector3.ZERO)
			has_point = true
		else:
			result = result.expand(point)
	return result


func _create_painter_material() -> void:
	painter_material = ShaderMaterial.new()
	painter_material.shader = PAINTER_SHADER
	painter_material.set_shader_parameter("color_variation", DEFAULT_VARIATION)
	painter_material.set_shader_parameter("brush_scale", DEFAULT_BRUSH_SCALE)
	_apply_palette_parameters(0)


func _apply_material_to_model() -> void:
	if painter_material == null:
		return
	for mesh_instance in model_mesh_instances:
		mesh_instance.material_override = painter_material
	set_meta("art_factory_painter_material_applied", not model_mesh_instances.is_empty())
	set_meta("art_factory_uses_generated_texture_files", false)


func _apply_palette_parameters(index: int) -> void:
	if painter_material == null or index < 0 or index >= PAINT_PRESETS.size():
		return
	var preset: Dictionary = PAINT_PRESETS[index]
	painter_material.set_shader_parameter("base_tone", preset["base"])
	painter_material.set_shader_parameter("accent_tone", preset["accent"])
	painter_material.set_shader_parameter("surface_roughness", float(preset["roughness"]))
	set_meta("art_factory_active_palette", str(preset["id"]))


func _build_interface() -> void:
	var layer := CanvasLayer.new()
	layer.name = "ArtFactoryControlsLayer"
	layer.layer = 50
	add_child(layer)
	var root := Control.new()
	root.name = "ArtFactoryHUD"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var header := PanelContainer.new()
	header.name = "HeaderPanel"
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_left = 14.0
	header.offset_top = 12.0
	header.offset_right = -14.0
	header.offset_bottom = 82.0
	header.mouse_filter = Control.MOUSE_FILTER_STOP
	header.add_theme_stylebox_override("panel", _panel_style(Color(0.055,0.067,0.075,0.96), Color("#86704E")))
	root.add_child(header)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 9)
	header.add_child(header_row)

	var back := Button.new()
	back.name = "BackButton"
	back.text = "BACK  ‹"
	back.custom_minimum_size = Vector2(82, 46)
	back.focus_mode = Control.FOCUS_NONE
	_style_action_button(back, false)
	back.pressed.connect(_on_back_pressed)
	header_row.add_child(back)

	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_constant_override("separation", 1)
	header_row.add_child(heading)
	var title := Label.new()
	title.text = "ART FACTORY"
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color("#F1EEE7"))
	heading.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "GEOMETRY  ·  LIVE PAINT"
	subtitle.add_theme_font_size_override("font_size", 9)
	subtitle.add_theme_color_override("font_color", Color("#B8B1A5"))
	heading.add_child(subtitle)

	var zoom_out := Button.new()
	zoom_out.name = "ZoomOutButton"
	zoom_out.text = "−"
	zoom_out.custom_minimum_size = Vector2(42,44)
	zoom_out.focus_mode = Control.FOCUS_NONE
	_style_action_button(zoom_out, false)
	zoom_out.pressed.connect(_zoom_out)
	header_row.add_child(zoom_out)
	var zoom_in := Button.new()
	zoom_in.name = "ZoomInButton"
	zoom_in.text = "+"
	zoom_in.custom_minimum_size = Vector2(42,44)
	zoom_in.focus_mode = Control.FOCUS_NONE
	_style_action_button(zoom_in, false)
	zoom_in.pressed.connect(_zoom_in)
	header_row.add_child(zoom_in)

	var bottom := PanelContainer.new()
	bottom.name = "BottomPaintDock"
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 12
	bottom.offset_top = -294
	bottom.offset_right = -12
	bottom.offset_bottom = -12
	bottom.mouse_filter = Control.MOUSE_FILTER_STOP
	bottom.add_theme_stylebox_override("panel", _panel_style(Color(0.055,0.067,0.075,0.97), Color("#71634D")))
	root.add_child(bottom)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 7)
	bottom.add_child(content)

	var paint_heading := HBoxContainer.new()
	content.add_child(paint_heading)
	var paint_title := Label.new()
	paint_title.text = "SURFACE PAINT"
	paint_title.add_theme_font_size_override("font_size", 12)
	paint_title.add_theme_color_override("font_color", Color("#E8E2D8"))
	paint_heading.add_child(paint_title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paint_heading.add_child(spacer)
	var status := Label.new()
	status.name = "ModelStatusLabel"
	status.text = "test.glb  ·  GEOMETRY ONLY  ·  %d MESH" % model_mesh_instances.size()
	status.add_theme_font_size_override("font_size", 9)
	status.add_theme_color_override("font_color", Color("#B7C4BE"))
	paint_heading.add_child(status)

	var grid := GridContainer.new()
	grid.name = "PaletteGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 6)
	content.add_child(grid)
	for index in range(PAINT_PRESETS.size()):
		var swatch := _make_palette_button(index)
		palette_buttons.append(swatch)
		grid.add_child(swatch)

	content.add_child(_make_slider_row("VariationSlider", "COLOR VARIATION", 0.0, 0.75, 0.01, DEFAULT_VARIATION, _on_variation_changed, true))
	content.add_child(_make_slider_row("BrushScaleSlider", "PAINT GRAIN", 1.5, 8.0, 0.1, DEFAULT_BRUSH_SCALE, _on_brush_scale_changed, false))

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	content.add_child(footer)
	var reset := Button.new()
	reset.name = "ResetPaintButton"
	reset.text = "RESET PAINT"
	reset.custom_minimum_size = Vector2(116,36)
	reset.focus_mode = Control.FOCUS_NONE
	_style_action_button(reset, true)
	reset.pressed.connect(_reset_paint)
	footer.add_child(reset)
	var help := Label.new()
	help.text = "DRAG TO ROTATE  ·  + / − TO ZOOM"
	help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	help.add_theme_font_size_override("font_size", 8)
	help.add_theme_color_override("font_color", Color("#AAA69E"))
	footer.add_child(help)

	set_meta("art_factory_ui_palette_count", PAINT_PRESETS.size())
	set_meta("art_factory_live_variation_control", true)
	set_meta("art_factory_brush_grain_control", true)


func _make_slider_row(slider_name: String, caption: String, minimum: float, maximum: float, step: float, initial: float, callback: Callable, percentage: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 105
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 9)
	label.add_theme_color_override("font_color", Color("#D1CBC1"))
	row.add_child(label)
	var slider := HSlider.new()
	slider.name = slider_name
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.value = initial
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 20
	slider.focus_mode = Control.FOCUS_NONE
	row.add_child(slider)
	var value_label := Label.new()
	value_label.custom_minimum_size.x = 42
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.add_theme_font_size_override("font_size", 9)
	value_label.add_theme_color_override("font_color", Color("#E7D0A8"))
	value_label.text = ("%d%%" % roundi(initial * 100.0)) if percentage else ("%.1f" % initial)
	row.add_child(value_label)
	slider.value_changed.connect(func(value: float) -> void:
		value_label.text = ("%d%%" % roundi(value * 100.0)) if percentage else ("%.1f" % value)
		callback.call(value)
	)
	if slider_name == "VariationSlider":
		variation_slider = slider
	else:
		brush_slider = slider
	return row


func _make_palette_button(index: int) -> Button:
	var preset: Dictionary = PAINT_PRESETS[index]
	var base: Color = preset["base"]
	var accent: Color = preset["accent"]
	var button := Button.new()
	button.name = "Palette_" + str(preset["id"]).capitalize()
	button.text = str(preset["label"])
	button.custom_minimum_size.y = 40
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE
	var luminance := base.r * 0.2126 + base.g * 0.7152 + base.b * 0.0722
	var text_color := Color("#1D2224") if luminance > 0.52 else Color("#F3F0E9")
	for state in ["normal","hover","pressed","focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = base
		if state == "hover":
			style.bg_color = base.lightened(0.07)
		elif state == "pressed":
			style.bg_color = base.darkened(0.035)
		style.border_color = Color("#F2E8D5") if state == "pressed" else accent
		style.set_border_width_all(1)
		style.border_width_top = 2
		style.set_corner_radius_all(8)
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", text_color)
	button.add_theme_color_override("font_pressed_color", text_color)
	button.add_theme_font_size_override("font_size", 9)
	button.set_meta("paint_palette_id", str(preset["id"]))
	button.pressed.connect(_select_palette.bind(index))
	return button


func _panel_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(13)
	style.shadow_color = Color(0,0,0,0.38)
	style.shadow_size = 9
	style.shadow_offset = Vector2(0,3)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	return style


func _style_action_button(button: Button, primary: bool) -> void:
	for state in ["normal","hover","pressed","focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#65502F") if primary else Color("#2D363A")
		if state == "hover":
			style.bg_color = Color("#80643B") if primary else Color("#3A464B")
		elif state == "pressed":
			style.bg_color = Color("#4E3D26") if primary else Color("#20282C")
		style.border_color = Color("#B28B55") if primary else Color("#68767A")
		style.set_border_width_all(1)
		style.set_corner_radius_all(8)
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color("#F5F0E7"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_font_size_override("font_size", 10)


func _select_palette(index: int) -> void:
	if index < 0 or index >= PAINT_PRESETS.size():
		return
	_apply_palette_parameters(index)
	for button_index in range(palette_buttons.size()):
		palette_buttons[button_index].set_pressed_no_signal(button_index == index)


func _on_variation_changed(value: float) -> void:
	if painter_material != null:
		painter_material.set_shader_parameter("color_variation", clampf(value, 0.0, 0.75))


func _on_brush_scale_changed(value: float) -> void:
	if painter_material != null:
		painter_material.set_shader_parameter("brush_scale", clampf(value, 1.5, 8.0))


func _reset_paint() -> void:
	if is_instance_valid(variation_slider):
		variation_slider.value = DEFAULT_VARIATION
	if is_instance_valid(brush_slider):
		brush_slider.value = DEFAULT_BRUSH_SCALE
	_select_palette(0)


func _zoom_in() -> void:
	camera_distance = maxf(CAMERA_MIN_DISTANCE, camera_distance - 0.35)
	_update_camera()


func _zoom_out() -> void:
	camera_distance = minf(CAMERA_MAX_DISTANCE, camera_distance + 0.35)
	_update_camera()


func _update_camera() -> void:
	var horizontal := cos(camera_pitch)
	var offset := Vector3(sin(camera_yaw) * horizontal, sin(camera_pitch), cos(camera_yaw) * horizontal) * camera_distance
	studio_camera.position = camera_target + offset
	studio_camera.look_at(camera_target, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		_rotate_camera((event as InputEventScreenDrag).relative)
	elif event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_WHEEL_UP and mouse_button.pressed:
			_zoom_in()
		elif mouse_button.button_index == MOUSE_BUTTON_WHEEL_DOWN and mouse_button.pressed:
			_zoom_out()
		elif mouse_button.button_index == MOUSE_BUTTON_LEFT:
			mouse_drag_active = mouse_button.pressed
	elif event is InputEventMouseMotion and mouse_drag_active:
		_rotate_camera((event as InputEventMouseMotion).relative)


func _rotate_camera(relative_motion: Vector2) -> void:
	camera_yaw -= relative_motion.x * 0.006
	camera_pitch = clampf(camera_pitch + relative_motion.y * 0.0045, -0.12, 0.82)
	_update_camera()


func _on_back_pressed() -> void:
	mouse_drag_active = false
	back_requested.emit()
