extends Node3D
## Open-air campus-plot studio for testing colour-driven materials and small textures.
## Field and furniture textures are generated locally from compact image buffers.

signal back_requested

const CampusJoystickScript = preload("res://scripts/world/campus_joystick.gd")
const GroundSurfaceLibraryScript = preload("res://scripts/world/ground_surface_library.gd")

const WALK_SPEED_MAX := 2.5
const RUN_SPEED_MAX := 5.5
const WALK_ACCELERATION := 16.0
const RUN_ACCELERATION := 18.0
const MOVEMENT_DECELERATION := 20.0
const GRAVITY := 9.8
const FIRST_PERSON_EYE_HEIGHT := 1.62
const BENT_EYE_HEIGHT := 1.02
const STANDING_CAPSULE_HEIGHT := 1.84
const BENT_CAPSULE_HEIGHT := 1.10
const JUMP_VELOCITY := 4.8
const CAMERA_SENSITIVITY := 0.004675
const CAMERA_DRAG_THRESHOLD_PIXELS := 9.0
const FIELD_HALF_WIDTH := 47.0
const FIELD_HALF_DEPTH := 69.0
const PLAYER_X_LIMIT := FIELD_HALF_WIDTH - 2.0
const PLAYER_Z_LIMIT := FIELD_HALF_DEPTH - 2.0

@onready var studio_field: MeshInstance3D = $StudioField
@onready var player: CharacterBody3D = $PlayerCharacter
@onready var player_collision_shape: CollisionShape3D = $PlayerCharacter/Humanoid_Collision
@onready var player_camera: Camera3D = $PlayerCharacter/PlayerCamera

var movement_joystick: Control
var sprint_button: Button
var jump_button: Button
var bend_button: Button
var status_label: Label
var sprint_requested := false
var bend_requested := false
var camera_yaw := -0.68
var camera_pitch := 0.06
var camera_eye_height := FIRST_PERSON_EYE_HEIGHT
var camera_touch_index := -1
var camera_touch_start_position := Vector2.ZERO
var camera_touch_dragging := false
var camera_touch_look_enabled := false
var mouse_look_start_position := Vector2.ZERO
var mouse_look_dragging := false


func _apply_soft_lighting_profile() -> void:
	var world := get_node_or_null("StudioWorldEnvironment") as WorldEnvironment
	if is_instance_valid(world) and world.environment != null:
		world.environment.ambient_light_color = Color("#B0BAB6")
		world.environment.ambient_light_energy = 0.48
		world.environment.tonemap_mode = Environment.TONE_MAPPER_REINHARDT
		world.environment.ssr_enabled = false
		world.environment.glow_enabled = false
		world.environment.volumetric_fog_enabled = false
	var key_light := get_node_or_null("StudioKeyLight") as DirectionalLight3D
	if is_instance_valid(key_light):
		key_light.light_energy = 0.52
		key_light.shadow_enabled = true
		key_light.directional_shadow_max_distance = 34.0
	set_meta("multicolor_studio_lighting_profile", "soft_daylight_no_screen_space_reflections_no_glow_no_volumetric_rays")

func _ready() -> void:
	set_meta("multicolor_studio_requires_account", false)
	set_meta("multicolor_studio_view", "open_campus_plot_field")
	set_meta("multicolor_studio_player_controller", "campus_first_person_movement")
	set_meta("multicolor_studio_texture_dependency_count", 0)
	set_meta("multicolor_studio_generated_texture_count", 4)
	set_meta("multicolor_studio_furniture_count", 2)
	set_meta("multicolor_studio_field_dimensions_metres", Vector2(94.0, 138.0))
	set_meta("multicolor_studio_experiment_ready", true)
	set_meta("studio_material_profile", "multicolor_natural_grass_honey_oak_powder_coat_and_terracotta_weave")
	set_meta("studio_performance_profile", "single_field_plane_one_directional_light_four_small_generated_textures_physics_interpolation")

	_apply_soft_lighting_profile()
	player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	player_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	player_camera.far = 240.0
	player_camera.make_current()
	_apply_field_material()
	_apply_furniture_materials()
	_build_static_collision()
	_build_controls()
	_update_camera()


func _exit_tree() -> void:
	if is_instance_valid(movement_joystick) and movement_joystick.has_method("reset_input"):
		movement_joystick.call("reset_input")
	_set_sprint_pressed(false)
	_set_bend_pressed(false)


func _apply_field_material() -> void:
	var grass_image := GroundSurfaceLibraryScript.create_ground_image("natural_grass", 128, 128)
	_apply_multicolor_grass_variation(grass_image)
	var grass_texture := ImageTexture.create_from_image(grass_image)
	var grass_material := StandardMaterial3D.new()
	grass_material.albedo_texture = grass_texture
	grass_material.albedo_color = Color.WHITE
	grass_material.roughness = 0.97
	grass_material.metallic = 0.0
	grass_material.uv1_scale = Vector3(8.0, 12.0, 1.0)
	grass_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	studio_field.material_override = grass_material
	studio_field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	studio_field.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	studio_field.set_meta("ground_surface_style", "multicolor_campus_grass_with_soft_olive_sage_and_sunlit_blade_variation")
	studio_field.set_meta("ground_texture_resolution", Vector2i(128, 128))
	studio_field.set_meta("multicolor_surface", "multicolor_natural_grass_blend_128px")


func _apply_multicolor_grass_variation(image: Image) -> void:
	var width := image.get_width()
	var height := image.get_height()
	for y in range(height):
		var v := float(y) / float(height)
		for x in range(width):
			var u := float(x) / float(width)
			var broad_patch := sin(TAU * (u * 2.0 + sin(TAU * v * 1.5) * 0.12)) * cos(TAU * (v * 2.0 + 0.17))
			var fine_variation := sin(TAU * (u * 7.0 + v * 3.0)) * 0.5 + cos(TAU * (u * 5.0 - v * 9.0)) * 0.5
			var blade_fleck := float(posmod(x * 29 + y * 17 + x * y * 3, 31) - 15) / 15.0
			var sunlit_tone := maxf(0.0, sin(TAU * (u * 3.0 - v * 2.0))) * 0.004
			var colour := image.get_pixel(x, y)
			colour.r = clampf(colour.r + broad_patch * 0.020 + fine_variation * 0.008 + blade_fleck * 0.003 + sunlit_tone, 0.0, 1.0)
			colour.g = clampf(colour.g + broad_patch * 0.012 + fine_variation * 0.010 + blade_fleck * 0.004 - sunlit_tone * 0.35, 0.0, 1.0)
			colour.b = clampf(colour.b + broad_patch * 0.004 + fine_variation * 0.006 + blade_fleck * 0.002 - sunlit_tone * 0.20, 0.0, 1.0)
			image.set_pixel(x, y, colour)
	image.generate_mipmaps()


func _apply_furniture_materials() -> void:
	_apply_furniture_geometry()

	var wood_texture := _create_wood_grain_texture()
	var metal_texture := _create_powder_coat_texture()
	var fabric_texture := _create_upholstery_texture()

	var wood_material := _make_textured_material(wood_texture, Color.WHITE, 0.82, Vector3(2.1, 2.1, 1.0))
	var frame_material := _make_textured_material(metal_texture, Color.WHITE, 0.90, Vector3(1.6, 1.6, 1.0))
	frame_material.metallic = 0.035
	var upholstery_seat_material := _make_textured_material(fabric_texture, Color.WHITE, 0.97, Vector3(2.2, 2.2, 1.0))
	var upholstery_back_material := _make_textured_material(fabric_texture, Color("#E5D1C0"), 0.98, Vector3(2.2, 2.2, 1.0))

	var accent_material := StandardMaterial3D.new()
	accent_material.albedo_color = Color("#B18C65")
	accent_material.roughness = 0.90
	accent_material.metallic = 0.0
	var rubber_material := StandardMaterial3D.new()
	rubber_material.albedo_color = Color("#292F2D")
	rubber_material.roughness = 0.99

	var tabletop := get_node("StudioTable/TableTop") as MeshInstance3D
	if is_instance_valid(tabletop):
		tabletop.material_override = wood_material
		tabletop.set_meta("multicolor_surface", "layered_honey_oak_grain_64px_low_sheen")
	for leg_name in ["TableLegFrontLeft", "TableLegFrontRight", "TableLegBackLeft", "TableLegBackRight"]:
		var table_leg := get_node("StudioTable/" + leg_name) as MeshInstance3D
		if is_instance_valid(table_leg):
			table_leg.material_override = frame_material
	for chair_part in ["ChairSeat", "ChairBack"]:
		var upholstered_part := get_node("StudioChair/" + chair_part) as MeshInstance3D
		if is_instance_valid(upholstered_part):
			upholstered_part.material_override = upholstery_seat_material if chair_part == "ChairSeat" else upholstery_back_material
			upholstered_part.set_meta("multicolor_surface", "soft_terracotta_woven_upholstery_32px")
	for leg_name in ["ChairLegFrontLeft", "ChairLegFrontRight", "ChairLegBackLeft", "ChairLegBackRight"]:
		var chair_leg := get_node("StudioChair/" + leg_name) as MeshInstance3D
		if is_instance_valid(chair_leg):
			chair_leg.material_override = frame_material

	_add_table_details(frame_material, rubber_material)
	_add_chair_details(frame_material, upholstery_seat_material, upholstery_back_material, accent_material)

	set_meta("multicolor_studio_wood_texture_resolution", Vector2i(64, 64))
	set_meta("multicolor_studio_frame_texture_resolution", Vector2i(32, 32))
	set_meta("multicolor_studio_upholstery_texture_resolution", Vector2i(32, 32))
	set_meta("multicolor_studio_generated_textures_are_tileable", true)
	set_meta("multicolor_studio_detail_mesh_count", 21)
	set_meta("multicolor_studio_furniture_geometry", "rounded_oak_table_with_tapered_legs_and_cushioned_armchair")
	set_meta("multicolor_studio_furniture_material_profile", "matte_multicolor_oak_powder_coat_and_woven_fabric")


func _apply_furniture_geometry() -> void:
	var table := get_node("StudioTable") as Node3D
	var tabletop := get_node("StudioTable/TableTop") as MeshInstance3D
	if is_instance_valid(tabletop):
		tabletop.mesh = _make_rounded_box_mesh(Vector3(2.0, 0.085, 0.86), 0.045, 6)
		tabletop.position = Vector3(0.0, 0.775, 0.0)
	for leg_name in ["TableLegFrontLeft", "TableLegFrontRight", "TableLegBackLeft", "TableLegBackRight"]:
		var leg := get_node("StudioTable/" + leg_name) as MeshInstance3D
		if not is_instance_valid(leg):
			continue
		leg.mesh = _make_tapered_cylinder(0.73, 0.034, 0.052, 16)
		var x := -0.86 if leg_name.ends_with("Left") else 0.86
		var z := -0.31 if leg_name.contains("Front") else 0.31
		leg.position = Vector3(x, 0.37, z)
		leg.rotation = Vector3(deg_to_rad(-2.0 if z < 0.0 else 2.0), 0.0, deg_to_rad(2.0 if x < 0.0 else -2.0))

	var chair := get_node("StudioChair") as Node3D
	var seat := get_node("StudioChair/ChairSeat") as MeshInstance3D
	var back := get_node("StudioChair/ChairBack") as MeshInstance3D
	if is_instance_valid(seat):
		seat.mesh = _make_rounded_box_mesh(Vector3(0.74, 0.13, 0.68), 0.065, 6)
		seat.position = Vector3(0.0, 0.49, 0.0)
	if is_instance_valid(back):
		back.mesh = _make_rounded_box_mesh(Vector3(0.74, 0.76, 0.14), 0.075, 6)
		back.position = Vector3(0.0, 1.005, 0.275)
		back.rotation.x = deg_to_rad(7.0)
	for leg_name in ["ChairLegFrontLeft", "ChairLegFrontRight", "ChairLegBackLeft", "ChairLegBackRight"]:
		var leg := get_node("StudioChair/" + leg_name) as MeshInstance3D
		if not is_instance_valid(leg):
			continue
		leg.mesh = _make_tapered_cylinder(0.47, 0.026, 0.039, 14)
		var x := -0.285 if leg_name.ends_with("Left") else 0.285
		var z := -0.255 if leg_name.contains("Front") else 0.255
		leg.position = Vector3(x, 0.235, z)
		leg.rotation = Vector3(deg_to_rad(-3.0 if z < 0.0 else 3.0), 0.0, deg_to_rad(3.0 if x < 0.0 else -3.0))


func _make_tapered_cylinder(height: float, top_radius: float, bottom_radius: float, radial_segments: int) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.height = height
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.radial_segments = radial_segments
	return mesh


func _make_rounded_box_mesh(dimensions: Vector3, requested_radius: float, subdivisions: int = 5) -> ArrayMesh:
	var half := dimensions * 0.5
	var radius := clampf(requested_radius, 0.001, minf(half.x, minf(half.y, half.z)) * 0.46)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := maxi(2, subdivisions)
	var faces := [
		{"normal": Vector3.RIGHT, "u": Vector3.FORWARD, "v": Vector3.UP},
		{"normal": Vector3.LEFT, "u": Vector3.BACK, "v": Vector3.UP},
		{"normal": Vector3.UP, "u": Vector3.RIGHT, "v": Vector3.FORWARD},
		{"normal": Vector3.DOWN, "u": Vector3.RIGHT, "v": Vector3.BACK},
		{"normal": Vector3.BACK, "u": Vector3.RIGHT, "v": Vector3.UP},
		{"normal": Vector3.FORWARD, "u": Vector3.LEFT, "v": Vector3.UP}
	]
	for face in faces:
		var face_normal: Vector3 = face["normal"]
		var axis_u: Vector3 = face["u"]
		var axis_v: Vector3 = face["v"]
		for row in range(segments):
			for column in range(segments):
				var u0 := -1.0 + 2.0 * float(column) / float(segments)
				var u1 := -1.0 + 2.0 * float(column + 1) / float(segments)
				var v0 := -1.0 + 2.0 * float(row) / float(segments)
				var v1 := -1.0 + 2.0 * float(row + 1) / float(segments)
				var p00 := face_normal * half + axis_u * (u0 * _axis_extent(axis_u, half)) + axis_v * (v0 * _axis_extent(axis_v, half))
				var p10 := face_normal * half + axis_u * (u1 * _axis_extent(axis_u, half)) + axis_v * (v0 * _axis_extent(axis_v, half))
				var p11 := face_normal * half + axis_u * (u1 * _axis_extent(axis_u, half)) + axis_v * (v1 * _axis_extent(axis_v, half))
				var p01 := face_normal * half + axis_u * (u0 * _axis_extent(axis_u, half)) + axis_v * (v1 * _axis_extent(axis_v, half))
				_add_rounded_vertex(surface, p00, half, radius, face_normal)
				_add_rounded_vertex(surface, p10, half, radius, face_normal)
				_add_rounded_vertex(surface, p11, half, radius, face_normal)
				_add_rounded_vertex(surface, p00, half, radius, face_normal)
				_add_rounded_vertex(surface, p11, half, radius, face_normal)
				_add_rounded_vertex(surface, p01, half, radius, face_normal)
	return surface.commit()


func _axis_extent(axis: Vector3, half: Vector3) -> float:
	return absf(axis.x) * half.x + absf(axis.y) * half.y + absf(axis.z) * half.z


func _add_rounded_vertex(surface: SurfaceTool, point: Vector3, half: Vector3, radius: float, fallback_normal: Vector3) -> void:
	var inner := Vector3(
		clampf(point.x, -half.x + radius, half.x - radius),
		clampf(point.y, -half.y + radius, half.y - radius),
		clampf(point.z, -half.z + radius, half.z - radius)
	)
	var normal_delta := point - inner
	var vertex_normal := fallback_normal if normal_delta.length_squared() < 0.000001 else normal_delta.normalized()
	surface.set_normal(vertex_normal)
	surface.add_vertex(inner + vertex_normal * radius)

func _make_textured_material(
	texture: Texture2D,
	tint: Color,
	surface_roughness: float,
	texture_scale: Vector3
) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.albedo_color = tint
	material.roughness = surface_roughness
	material.uv1_scale = texture_scale
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material.metallic = 0.0
	return material


func _add_box_detail(
	parent: Node3D,
	node_name: String,
	dimensions: Vector3,
	local_position: Vector3,
	surface_material: Material
) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var corner_radius := minf(dimensions.x, minf(dimensions.y, dimensions.z)) * 0.28
	instance.mesh = _make_rounded_box_mesh(dimensions, corner_radius, 4)
	instance.material_override = surface_material
	instance.position = local_position
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(instance)
	return instance

func _add_table_details(frame_material: Material, rubber_material: Material) -> void:
	var table := get_node("StudioTable") as Node3D
	if not is_instance_valid(table):
		return
	_add_box_detail(table, "TableApronFront", Vector3(1.72, 0.11, 0.055), Vector3(0.0, 0.685, -0.31), frame_material)
	_add_box_detail(table, "TableApronBack", Vector3(1.72, 0.11, 0.055), Vector3(0.0, 0.685, 0.31), frame_material)
	_add_box_detail(table, "TableApronLeft", Vector3(0.055, 0.11, 0.58), Vector3(-0.86, 0.685, 0.0), frame_material)
	_add_box_detail(table, "TableApronRight", Vector3(0.055, 0.11, 0.58), Vector3(0.86, 0.685, 0.0), frame_material)
	_add_box_detail(table, "TableLowerStretcher", Vector3(1.52, 0.045, 0.055), Vector3(0.0, 0.19, 0.31), frame_material)
	for foot_name in ["TableFootFrontLeft", "TableFootFrontRight", "TableFootBackLeft", "TableFootBackRight"]:
		var foot_x := -0.86 if foot_name.ends_with("Left") else 0.86
		var foot_z := -0.31 if foot_name.contains("Front") else 0.31
		_add_box_detail(table, foot_name, Vector3(0.12, 0.035, 0.12), Vector3(foot_x, 0.018, foot_z), rubber_material)

func _add_chair_details(
	frame_material: Material,
	seat_material: Material,
	back_material: Material,
	accent_material: Material
) -> void:
	var chair := get_node("StudioChair") as Node3D
	if not is_instance_valid(chair):
		return
	_add_box_detail(chair, "ChairSeatCushion", Vector3(0.68, 0.055, 0.61), Vector3(0.0, 0.56, 0.0), seat_material)
	_add_box_detail(chair, "ChairBackCushionPanel", Vector3(0.65, 0.67, 0.075), Vector3(0.0, 1.005, 0.205), back_material)
	_add_box_detail(chair, "ChairSeatFrontPiping", Vector3(0.58, 0.012, 0.012), Vector3(0.0, 0.59, -0.29), accent_material)
	_add_box_detail(chair, "ChairSeatBackPiping", Vector3(0.58, 0.012, 0.012), Vector3(0.0, 0.59, 0.29), accent_material)
	_add_box_detail(chair, "ChairBackStitchLeft", Vector3(0.010, 0.52, 0.008), Vector3(-0.29, 1.005, 0.164), accent_material)
	_add_box_detail(chair, "ChairBackStitchRight", Vector3(0.010, 0.52, 0.008), Vector3(0.29, 1.005, 0.164), accent_material)

	for side in [-1.0, 1.0]:
		_add_cylinder_detail(
			chair,
			"ChairArmSupportFront" + ("Left" if side < 0.0 else "Right"),
			0.30,
			0.027,
			0.034,
			Vector3(side * 0.375, 0.69, -0.17),
			frame_material
		)
		_add_cylinder_detail(
			chair,
			"ChairArmSupportBack" + ("Left" if side < 0.0 else "Right"),
			0.30,
			0.027,
			0.034,
			Vector3(side * 0.375, 0.69, 0.25),
			frame_material
		)
		var armrest_mesh := CapsuleMesh.new()
		armrest_mesh.radius = 0.038
		armrest_mesh.height = 0.58
		var armrest := MeshInstance3D.new()
		armrest.name = "ChairArmrestLeft" if side < 0.0 else "ChairArmrestRight"
		armrest.mesh = armrest_mesh
		armrest.material_override = frame_material
		armrest.position = Vector3(side * 0.375, 0.845, 0.04)
		armrest.rotation.x = PI * 0.5
		armrest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		armrest.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		chair.add_child(armrest)


func _add_cylinder_detail(
	parent: Node3D,
	node_name: String,
	height: float,
	top_radius: float,
	bottom_radius: float,
	local_position: Vector3,
	surface_material: Material
) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = _make_tapered_cylinder(height, top_radius, bottom_radius, 12)
	instance.material_override = surface_material
	instance.position = local_position
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(instance)
	return instance

func _create_wood_grain_texture() -> Texture2D:
	const TEXTURE_SIZE := 64
	var image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var base := Color("#98704F")
	for y in range(TEXTURE_SIZE):
		for x in range(TEXTURE_SIZE):
			var u := float(x) / float(TEXTURE_SIZE)
			var broad_grain := sin(TAU * (float(y) / 16.0 + sin(TAU * u * 3.0) * 0.20))
			var fine_grain := sin(TAU * (float(y) / 4.0 + sin(TAU * u * 7.0) * 0.09))
			var pore_noise := sin(TAU * float(x * 13 + y * 7) / float(TEXTURE_SIZE))
			var fleck := sin(TAU * float(x * 17 + y * 23) / float(TEXTURE_SIZE))
			var variation := broad_grain * 0.032 + fine_grain * 0.012 + pore_noise * 0.004 + fleck * 0.002
			image.set_pixel(x, y, Color(
				clampf(base.r + variation, 0.0, 1.0),
				clampf(base.g + variation * 0.78 + broad_grain * 0.004, 0.0, 1.0),
				clampf(base.b + variation * 0.54 + fine_grain * 0.003, 0.0, 1.0),
				1.0
			))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _create_powder_coat_texture() -> Texture2D:
	const TEXTURE_SIZE := 32
	var image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var base := Color("#414947")
	for y in range(TEXTURE_SIZE):
		for x in range(TEXTURE_SIZE):
			var micrograin := sin(TAU * float(x * 7 + y * 11) / float(TEXTURE_SIZE)) * 0.0045
			var colour_shift := sin(TAU * float(x * 17 + y * 29) / float(TEXTURE_SIZE)) * 0.0011
			var edge_sparkle := 0.0
			image.set_pixel(x, y, Color(
				clampf(base.r + micrograin * 0.72 + colour_shift + edge_sparkle, 0.0, 1.0),
				clampf(base.g + micrograin + colour_shift + edge_sparkle, 0.0, 1.0),
				clampf(base.b + micrograin * 1.04 + colour_shift + edge_sparkle, 0.0, 1.0),
				1.0
			))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _create_upholstery_texture() -> Texture2D:
	const TEXTURE_SIZE := 32
	var image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var base := Color("#986B57")
	for y in range(TEXTURE_SIZE):
		for x in range(TEXTURE_SIZE):
			var warp := 0.014 if posmod(x, 4) == 0 else -0.003
			var weft := 0.012 if posmod(y, 4) == 0 else -0.003
			var cross_thread := 0.006 if posmod(x + y, 2) == 0 else -0.004
			var thread_shade := 0.004 if posmod(x * 3 + y, 8) == 0 else 0.0
			var variation := warp + weft + cross_thread - thread_shade
			image.set_pixel(x, y, Color(
				clampf(base.r + variation, 0.0, 1.0),
				clampf(base.g + variation * 0.88 + warp * 0.08, 0.0, 1.0),
				clampf(base.b + variation * 0.70 + weft * 0.08, 0.0, 1.0),
				1.0
			))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _build_static_collision() -> void:
	var collision_root := StaticBody3D.new()
	collision_root.name = "StudioCollision"
	collision_root.collision_layer = 1
	collision_root.collision_mask = 1
	add_child(collision_root)

	_add_box_collision(
		collision_root,
		"OpenFieldGround",
		Vector3(94.0, 0.2, 138.0),
		Vector3(0.0, -0.1, 0.0)
	)

	_add_box_collision(collision_root, "TableTop", Vector3(2.0, 0.085, 0.86), Vector3(-0.75, 0.775, -0.8))
	for leg_name in ["TableLegFrontLeft", "TableLegFrontRight", "TableLegBackLeft", "TableLegBackRight"]:
		var x_offset := -0.86 if leg_name.ends_with("Left") else 0.86
		var z_offset := -0.31 if leg_name.contains("Front") else 0.31
		_add_box_collision(
			collision_root,
			leg_name,
			Vector3(0.085, 0.73, 0.085),
			Vector3(-0.75 + x_offset, 0.37, -0.8 + z_offset)
		)

	_add_box_collision(collision_root, "ChairSeat", Vector3(0.74, 0.13, 0.68), Vector3(-0.3, 0.49, 0.55))
	_add_box_collision(collision_root, "ChairBack", Vector3(0.74, 0.76, 0.14), Vector3(-0.3, 1.005, 0.825))
	for leg_name in ["ChairLegFrontLeft", "ChairLegFrontRight", "ChairLegBackLeft", "ChairLegBackRight"]:
		var x_offset := -0.285 if leg_name.ends_with("Left") else 0.285
		var z_offset := -0.255 if leg_name.contains("Front") else 0.255
		_add_box_collision(
			collision_root,
			leg_name,
			Vector3(0.07, 0.47, 0.07),
			Vector3(-0.3 + x_offset, 0.235, 0.55 + z_offset)
		)

	set_meta("studio_static_collision_shape_count", collision_root.get_child_count())

func _add_box_collision(parent: StaticBody3D, shape_name: String, dimensions: Vector3, local_position: Vector3) -> void:
	var collision := CollisionShape3D.new()
	collision.name = shape_name
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.shape = shape
	collision.position = local_position
	parent.add_child(collision)


func _build_controls() -> void:
	var controls_layer := CanvasLayer.new()
	controls_layer.name = "StudioControlsLayer"
	controls_layer.layer = 40
	add_child(controls_layer)

	var hud := Control.new()
	hud.name = "MulticolorStudioHUD"
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_PASS
	controls_layer.add_child(hud)

	var header := PanelContainer.new()
	header.name = "HeaderPanel"
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_left = 14.0
	header.offset_top = 12.0
	header.offset_right = -14.0
	header.offset_bottom = 82.0
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_header_panel(header)
	hud.add_child(header)

	var header_row := HBoxContainer.new()
	header_row.name = "HeaderRow"
	header_row.add_theme_constant_override("separation", 14)
	header.add_child(header_row)

	var back_button := Button.new()
	back_button.name = "BackButton"
	back_button.text = "BACK  ‹"
	back_button.custom_minimum_size = Vector2(96.0, 46.0)
	back_button.focus_mode = Control.FOCUS_NONE
	back_button.mouse_filter = Control.MOUSE_FILTER_STOP
	back_button.add_theme_font_size_override("font_size", 12)
	_style_back_button(back_button)
	back_button.pressed.connect(_on_back_pressed)
	header_row.add_child(back_button)

	var heading_stack := VBoxContainer.new()
	heading_stack.name = "HeadingStack"
	heading_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_stack.add_theme_constant_override("separation", 2)
	header_row.add_child(heading_stack)

	var title := Label.new()
	title.name = "StudioTitle"
	title.text = "MULTICOLOR STUDIO"
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color("#F0F2F1"))
	heading_stack.add_child(title)

	status_label = Label.new()
	status_label.name = "StudioStatus"
	status_label.text = "OPEN PLOT MATERIAL EXPERIMENT  ·  READY"
	status_label.add_theme_font_size_override("font_size", 9)
	status_label.add_theme_color_override("font_color", Color("#AEB9B8"))
	heading_stack.add_child(status_label)

	movement_joystick = CampusJoystickScript.new() as Control
	movement_joystick.name = "MovementJoystick"
	movement_joystick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	movement_joystick.offset_left = 22.0
	movement_joystick.offset_top = -257.2
	movement_joystick.offset_right = 257.2
	movement_joystick.offset_bottom = -22.0
	movement_joystick.custom_minimum_size = Vector2(235.2, 235.2)
	hud.add_child(movement_joystick)

	sprint_button = _make_player_action_button("RUN", "SprintButton", -290.0, "Tap to toggle running")
	sprint_button.toggle_mode = true
	sprint_button.set_meta("tap_to_toggle_sprint", true)
	sprint_button.toggled.connect(_set_sprint_pressed)
	hud.add_child(sprint_button)

	jump_button = _make_player_action_button("JUMP", "JumpButton", -198.0, "Tap to jump while grounded")
	jump_button.pressed.connect(_request_jump)
	hud.add_child(jump_button)

	bend_button = _make_player_action_button("BEND", "BendButton", -106.0, "Tap to bend; tap again to stand")
	bend_button.toggle_mode = true
	bend_button.toggled.connect(_set_bend_pressed)
	hud.add_child(bend_button)


func _make_player_action_button(caption: String, node_name: String, bottom_offset: float, hint: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	button.offset_left = 270.0
	button.offset_top = bottom_offset
	button.offset_right = 352.0
	button.offset_bottom = bottom_offset + 82.0
	button.custom_minimum_size = Vector2(82.0, 82.0)
	button.size = Vector2(82.0, 82.0)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = hint
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.set_meta("round_action_button", true)
	button.set_meta("control_side", "left")
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _make_action_style(Color("#173B42")))
	button.add_theme_stylebox_override("hover", _make_action_style(Color("#24515A")))
	button.add_theme_stylebox_override("pressed", _make_action_style(Color("#28745F")))
	return button


func _make_action_style(background_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background_color
	style.border_color = Color("#A9C7C7")
	style.set_border_width_all(2)
	style.set_corner_radius_all(48)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.25)
	style.shadow_size = 4
	return style


func _style_header_panel(panel: PanelContainer) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.075, 0.09, 0.095, 0.94)
	style.border_color = Color("#657174")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 10.0
	style.content_margin_right = 12.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	panel.add_theme_stylebox_override("panel", style)


func _style_back_button(button: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#343D40")
	normal.border_color = Color("#879395")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(8)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", normal)
	button.add_theme_stylebox_override("pressed", normal)
	button.add_theme_color_override("font_color", Color("#F1F3F3"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)


func _physics_process(delta: float) -> void:
	var move_input := _get_move_input()
	var sprinting := (sprint_requested or Input.is_key_pressed(KEY_SHIFT)) and move_input.length_squared() > 0.0
	var target_horizontal_velocity := _calculate_move_velocity(move_input, sprinting)
	var current_horizontal_velocity := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var acceleration := MOVEMENT_DECELERATION
	if target_horizontal_velocity.length_squared() > 0.000001:
		acceleration = RUN_ACCELERATION if sprinting else WALK_ACCELERATION
	var smoothed_horizontal_velocity := current_horizontal_velocity.move_toward(
		target_horizontal_velocity,
		acceleration * delta
	)
	player.velocity.x = smoothed_horizontal_velocity.x
	player.velocity.z = smoothed_horizontal_velocity.z

	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	elif player.velocity.y < 0.0:
		player.velocity.y = -0.2

	player.move_and_slide()
	player.global_position.x = clampf(player.global_position.x, -PLAYER_X_LIMIT, PLAYER_X_LIMIT)
	player.global_position.z = clampf(player.global_position.z, -PLAYER_Z_LIMIT, PLAYER_Z_LIMIT)
	player.rotation.y = -camera_yaw


func _get_move_input() -> Vector2:
	if is_instance_valid(movement_joystick):
		var joystick_value: Variant = movement_joystick.call("get_value")
		if joystick_value is Vector2 and joystick_value != Vector2.ZERO:
			return joystick_value
	return Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")


func _calculate_move_velocity(move_input: Vector2, sprinting: bool) -> Vector3:
	var input_strength := clampf(move_input.length(), 0.0, 1.0)
	if input_strength <= 0.0:
		return Vector3.ZERO
	var forward := Vector3(sin(camera_yaw), 0.0, -cos(camera_yaw))
	var right := Vector3(cos(camera_yaw), 0.0, sin(camera_yaw))
	var move_direction := right * move_input.x + forward * move_input.y
	if move_direction.length_squared() <= 0.000001:
		return Vector3.ZERO
	var walk_speed := input_strength * 4.0 if input_strength <= 0.25 else 1.0 + (input_strength - 0.25) * 2.0
	var movement_speed := walk_speed
	if sprinting:
		movement_speed *= RUN_SPEED_MAX / WALK_SPEED_MAX
	return move_direction.normalized() * movement_speed


func _process(_delta: float) -> void:
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	var camera_start_x := maxf(220.0, get_viewport().get_visible_rect().size.x * 0.52)

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if touch.position.x >= camera_start_x and camera_touch_index == -1:
				camera_touch_index = touch.index
				camera_touch_start_position = touch.position
				camera_touch_dragging = false
				camera_touch_look_enabled = true
		elif touch.index == camera_touch_index:
			camera_touch_index = -1
			camera_touch_dragging = false
			camera_touch_look_enabled = false
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == camera_touch_index:
			var total_motion: Vector2 = drag.position - camera_touch_start_position
			if total_motion.length() >= CAMERA_DRAG_THRESHOLD_PIXELS:
				if not camera_touch_dragging:
					_rotate_camera(total_motion)
				else:
					_rotate_camera(drag.relative)
				camera_touch_dragging = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			mouse_look_start_position = event.position
			mouse_look_dragging = false
			camera_touch_look_enabled = event.position.x >= camera_start_x
		else:
			camera_touch_look_enabled = false
			mouse_look_dragging = false
	elif event is InputEventMouseMotion and camera_touch_look_enabled and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var total_motion: Vector2 = event.position - mouse_look_start_position
		if total_motion.length() >= CAMERA_DRAG_THRESHOLD_PIXELS:
			if not mouse_look_dragging:
				_rotate_camera(total_motion)
			else:
				_rotate_camera(event.relative)
			mouse_look_dragging = true


func _rotate_camera(relative_motion: Vector2) -> void:
	camera_yaw += relative_motion.x * CAMERA_SENSITIVITY
	camera_pitch = clampf(camera_pitch + relative_motion.y * CAMERA_SENSITIVITY * 0.72, -1.42, 1.25)


func _update_camera() -> void:
	var rendered_player_transform := player.get_global_transform_interpolated()
	player_camera.global_position = rendered_player_transform.origin + Vector3.UP * camera_eye_height
	var look_direction := Vector3(
		sin(camera_yaw) * cos(camera_pitch),
		-sin(camera_pitch),
		-cos(camera_yaw) * cos(camera_pitch)
	)
	player_camera.look_at(player_camera.global_position + look_direction, Vector3.UP)


func _set_sprint_pressed(pressed: bool) -> void:
	sprint_requested = pressed
	if is_instance_valid(sprint_button):
		sprint_button.set_meta("sprint_active", pressed)
		sprint_button.modulate = Color("#B7F3D8") if pressed else Color.WHITE
		if sprint_button.toggle_mode and sprint_button.button_pressed != pressed:
			sprint_button.set_pressed_no_signal(pressed)


func _set_bend_pressed(pressed: bool) -> void:
	var capsule := player_collision_shape.shape as CapsuleShape3D
	if capsule == null:
		return
	bend_requested = pressed
	capsule.height = BENT_CAPSULE_HEIGHT if pressed else STANDING_CAPSULE_HEIGHT
	player_collision_shape.position.y = capsule.height * 0.5
	camera_eye_height = BENT_EYE_HEIGHT if pressed else FIRST_PERSON_EYE_HEIGHT
	if is_instance_valid(bend_button) and bend_button.button_pressed != pressed:
		bend_button.set_pressed_no_signal(pressed)


func _request_jump() -> void:
	if player.is_on_floor():
		player.velocity.y = JUMP_VELOCITY


func _on_back_pressed() -> void:
	if is_instance_valid(movement_joystick):
		movement_joystick.call("reset_input")
	_set_sprint_pressed(false)
	_set_bend_pressed(false)
	back_requested.emit()
