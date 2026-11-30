extends Node3D

signal back_requested

const AMBER := Color("#C58A3A")
const TEXT := Color("#F0ECE4")
const MUTED := Color("#A9A297")
const BaseHumanScene: PackedScene = preload("res://scenes/human_base_character.tscn")

var camera: Camera3D
var preview_character: Node3D


func _process(delta: float) -> void:
	if is_instance_valid(preview_character):
		preview_character.rotation.y += delta * 0.12


func _ready() -> void:
	_build_studio()
	_build_interface()


func _build_studio() -> void:
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#101316")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#D2C8B8")
	environment.ambient_light_energy = 0.7
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment_node.environment = environment
	add_child(environment_node)

	camera = Camera3D.new()
	camera.name = "HumanFactory_Camera"
	camera.position = Vector3(3.2, 2.65, 6.0)
	camera.fov = 42.0
	add_child(camera)
	camera.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)
	camera.current = true

	var key := DirectionalLight3D.new()
	key.name = "Studio_Key_Light"
	key.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	key.light_color = Color("#F1E7D5")
	key.light_energy = 1.25
	key.shadow_enabled = true
	add_child(key)

	var rim := OmniLight3D.new()
	rim.name = "Studio_Amber_Rim"
	rim.position = Vector3(-5.0, 4.0, -3.0)
	rim.light_color = AMBER
	rim.light_energy = 1.0
	rim.omni_range = 18.0
	add_child(rim)

	var studio_floor := MeshInstance3D.new()
	studio_floor.name = "Studio_Floor"
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(30.0, 30.0)
	studio_floor.mesh = floor_mesh
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("#171B1E")
	floor_material.roughness = 0.82
	studio_floor.material_override = floor_material
	studio_floor.position.y = -0.04
	add_child(studio_floor)

	var platform := MeshInstance3D.new()
	platform.name = "Character_Stage"
	var platform_mesh := CylinderMesh.new()
	platform_mesh.top_radius = 2.35
	platform_mesh.bottom_radius = 2.45
	platform_mesh.height = 0.24
	platform_mesh.radial_segments = 64
	platform.mesh = platform_mesh
	platform.position = Vector3(0.0, 0.12, 0.0)
	var platform_material := StandardMaterial3D.new()
	platform_material.albedo_color = Color("#25292B")
	platform_material.metallic = 0.48
	platform_material.roughness = 0.38
	platform.material_override = platform_material
	add_child(platform)

	var ring := MeshInstance3D.new()
	ring.name = "Stage_Amber_Rim"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 2.38
	ring_mesh.outer_radius = 2.43
	ring_mesh.rings = 64
	ring_mesh.ring_segments = 8
	ring.mesh = ring_mesh
	ring.position.y = 0.25
	var ring_material := StandardMaterial3D.new()
	ring_material.albedo_color = AMBER
	ring_material.emission_enabled = true
	ring_material.emission = Color("#805621")
	ring_material.emission_energy_multiplier = 0.45
	ring.material_override = ring_material
	add_child(ring)

	preview_character = BaseHumanScene.instantiate() as Node3D
	if is_instance_valid(preview_character):
		preview_character.name = "HumanCharacterPreview"
		preview_character.position = Vector3(0.0, 0.25, 0.0)
		add_child(preview_character)
	else:
		push_error("The base human preview scene could not be instantiated.")


func _build_interface() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HumanFactory_Interface"
	layer.layer = 30
	add_child(layer)

	var root := Control.new()
	root.name = "HumanFactory_UI"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	layer.add_child(root)

	var top := HBoxContainer.new()
	top.name = "Header"
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 24.0
	top.offset_top = 20.0
	top.offset_right = -24.0
	top.offset_bottom = 76.0
	top.add_theme_constant_override("separation", 16)
	root.add_child(top)

	var back := Button.new()
	back.text = "‹  BACK"
	back.custom_minimum_size = Vector2(112.0, 44.0)
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(func() -> void: back_requested.emit())
	_style_button(back, false)
	top.add_child(back)

	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_constant_override("separation", 2)
	top.add_child(heading)

	var title := Label.new()
	title.text = "HUMAN FACTORY"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", TEXT)
	heading.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "CHARACTER DEVELOPMENT STUDIO"
	subtitle.add_theme_font_size_override("font_size", 10)
	subtitle.add_theme_color_override("font_color", AMBER)
	heading.add_child(subtitle)

	var info := PanelContainer.new()
	info.name = "Workshop_Information"
	info.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	info.offset_left = 24.0
	info.offset_top = -142.0
	info.offset_right = 420.0
	info.offset_bottom = -24.0
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.035, 0.042, 0.048, 0.94)
	panel_style.border_color = Color("#6B5637")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(12)
	panel_style.content_margin_left = 18
	panel_style.content_margin_right = 18
	panel_style.content_margin_top = 14
	panel_style.content_margin_bottom = 14
	info.add_theme_stylebox_override("panel", panel_style)
	root.add_child(info)

	var copy := VBoxContainer.new()
	copy.add_theme_constant_override("separation", 6)
	info.add_child(copy)

	var status := Label.new()
	status.text = "WORKSHOP READY"
	status.add_theme_font_size_override("font_size", 11)
	status.add_theme_color_override("font_color", AMBER)
	copy.add_child(status)

	var description := Label.new()
	description.text = "The character studio is prepared.\nYour first human character will be created here."
	description.add_theme_font_size_override("font_size", 13)
	description.add_theme_color_override("font_color", TEXT)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(description)

	var note := Label.new()
	note.text = "BASE HUMAN  ·  SHORTS ONLY  ·  OPTIMIZED MESH"
	note.add_theme_font_size_override("font_size", 10)
	note.add_theme_color_override("font_color", MUTED)
	copy.add_child(note)


func _style_button(button: Button, primary: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#3A2C1B") if primary else Color("#25292B")
	style.border_color = AMBER
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
