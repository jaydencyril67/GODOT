extends Node3D
## Login-free architectural worksite. The map is half the dimensions of one
## campus plot and deliberately starts empty for manual building construction.

signal back_requested

const JoystickScript = preload("res://scripts/world/campus_joystick.gd")

const MAP_WIDTH := 94.0
const MAP_DEPTH := 69.0
const BUILDING_01_WIDTH := 48.0
const BUILDING_01_DEPTH := 32.0
const BUILDING_01_WALL_HEIGHT := 6.0
const BUILDING_01_WALL_THICKNESS := 0.3
const BUILDING_01_DOOR_WIDTH := 4.0
const BUILDING_01_DOOR_HEIGHT := 4.2
const BUILDING_01_DOOR_LEAF_WIDTH := 2.0
const BUILDING_01_WINDOW_WIDTH := 3.2
const BUILDING_01_WINDOW_HEIGHT := 1.6
const BUILDING_01_WINDOW_BOTTOM := 1.8
const BUILDING_01_PARTITION_HEIGHT := 4.2
const BUILDING_01_PARTITION_THICKNESS := 0.18
const BUILDING_01_INTERNAL_DOOR_HEIGHT := 2.5
const BUILDING_01_INTERNAL_DOOR_WIDTH := 1.8
const MAP_HALF_WIDTH := MAP_WIDTH * 0.5
const MAP_HALF_DEPTH := MAP_DEPTH * 0.5
const WALK_SPEED := 2.5
const RUN_SPEED := 5.5
const WALK_ACCELERATION := 16.0
const RUN_ACCELERATION := 18.0
const DECELERATION := 20.0
const GRAVITY := 9.8
const EYE_HEIGHT := 1.62
const LOOK_SENSITIVITY := 0.0055
const GOD_VIEW_HEIGHT := 88.0
const GOD_VIEW_DEFAULT_SIZE := 78.0
const GOD_VIEW_MIN_SIZE := 36.0
const GOD_VIEW_MAX_SIZE := 112.0
const GOD_VIEW_PAN_SPEED := 22.0

var player: CharacterBody3D
var player_camera: Camera3D
var god_view_camera: Camera3D
var movement_joystick: Control
var mode_toggle_button: Button
var god_view_zoom_in_button: Button
var god_view_zoom_out_button: Button
var view_hint_label: Label
var active_view_mode := "character"
var camera_yaw := 0.0
var camera_pitch := 0.0
var camera_touch_index := -1
var mouse_look_active := false
var god_view_target := Vector3.ZERO
var sprint_requested := false
var operable_doors: Array[AnimatableBody3D] = []
var nearest_operable_door: AnimatableBody3D
var door_control_button: Button
var building_roof: Node3D


func _ready() -> void:
	set_meta("building_factory", true)
	set_meta("account_required", false)
	set_meta("login_required", false)
	set_meta("map_dimensions_metres", Vector2(MAP_WIDTH, MAP_DEPTH))
	set_meta("map_area_square_metres", MAP_WIDTH * MAP_DEPTH)
	set_meta("campus_plot_dimensions_metres", Vector2(MAP_WIDTH * 2.0, MAP_DEPTH * 2.0))
	set_meta("map_is_half_campus_plot_dimensions", true)
	set_meta("initial_building_count", 1)
	set_meta("building_01_footprint_metres", Vector2(BUILDING_01_WIDTH, BUILDING_01_DEPTH))
	set_meta("building_01_wall_height_metres", BUILDING_01_WALL_HEIGHT)
	set_meta("building_01_stage", "roof_windows_partitions_and_operable_doors")
	set_meta("construction_mode", "manual_step_by_step")
	set_meta("character_controller", "campus_first_person_eye_only")
	set_meta("character_walk_speed_metres_per_second", WALK_SPEED)
	set_meta("god_view_mode", "orthographic_top_down")
	set_meta("mobile_performance_profile", "single_grid_multimesh_no_realtime_shadows")

	_build_environment()
	_build_worksite_map()
	_build_security_building_01()
	_build_character()
	_build_cameras()
	_build_interface()
	_update_character_camera()
	_update_god_view_camera()


func _build_environment() -> void:
	var world_environment := WorldEnvironment.new()
	world_environment.name = "BuildingFactoryEnvironment"
	var environment := Environment.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#31516D")
	sky_material.sky_horizon_color = Color("#B6C7D1")
	sky_material.ground_bottom_color = Color("#343B40")
	sky_material.ground_horizon_color = Color("#9BA8A9")
	sky_material.sky_curve = 0.18
	sky_material.sky_energy_multiplier = 1.0
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.78
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.0
	world_environment.environment = environment
	add_child(world_environment)

	var sunlight := DirectionalLight3D.new()
	sunlight.name = "FactorySoftDaylight"
	sunlight.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sunlight.light_color = Color("#FFF1DD")
	sunlight.light_energy = 1.15
	sunlight.shadow_enabled = false
	add_child(sunlight)


func _build_worksite_map() -> void:
	var worksite_floor := MeshInstance3D.new()
	worksite_floor.name = "FactoryWorksiteFloor"
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(MAP_WIDTH, MAP_DEPTH)
	floor_mesh.subdivide_width = 1
	floor_mesh.subdivide_depth = 1
	worksite_floor.mesh = floor_mesh
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("#596168")
	floor_material.roughness = 0.96
	floor_material.metallic = 0.0
	floor_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	worksite_floor.material_override = floor_material
	worksite_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	worksite_floor.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	worksite_floor.set_meta("surface_role", "open_building_construction_ground")
	add_child(worksite_floor)

	var ground_body := StaticBody3D.new()
	ground_body.name = "FactoryGroundCollider"
	ground_body.position.y = -0.5
	var ground_collision := CollisionShape3D.new()
	ground_collision.name = "FactoryGroundCollision"
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(MAP_WIDTH, 1.0, MAP_DEPTH)
	ground_collision.shape = ground_shape
	ground_body.add_child(ground_collision)
	add_child(ground_body)

	_build_grid()
	_build_map_boundaries()
	set_meta("floor_mesh_count", 1)
	set_meta("grid_render_batches", 1)
	set_meta("grid_spacing_metres", 5.0)
	set_meta("realtime_shadows_enabled", false)


func _build_security_building_01() -> void:
	operable_doors.clear()
	var building := Node3D.new()
	building.name = "SecurityBuilding01"
	building.set_meta("building_id", "security_building_01")
	building.set_meta("footprint_metres", Vector2(BUILDING_01_WIDTH, BUILDING_01_DEPTH))
	building.set_meta("wall_height_metres", BUILDING_01_WALL_HEIGHT)
	building.set_meta("wall_thickness_metres", BUILDING_01_WALL_THICKNESS)
	building.set_meta("wall_sides", 4)
	building.set_meta("main_door_opening_width_metres", BUILDING_01_DOOR_WIDTH)
	building.set_meta("main_door_leaf_count", 2)
	building.set_meta("has_foundation", false)
	building.set_meta("has_floor_slab", false)
	building.set_meta("has_roof", true)
	building.set_meta("has_ceiling", false)
	building.set_meta("window_count", 10)
	building.set_meta("interior_partition_count", 8)
	building.set_meta("door_count", 12)
	building.set_meta("prop_count", 0)
	building.set_meta("furniture_count", 0)
	building.set_meta("decoration_count", 0)
	add_child(building)

	var half_width := BUILDING_01_WIDTH * 0.5
	var half_depth := BUILDING_01_DEPTH * 0.5
	var side_wall_length := (BUILDING_01_WIDTH - BUILDING_01_DOOR_WIDTH) * 0.5
	var wall_material := StandardMaterial3D.new()
	wall_material.albedo_color = Color("#C7C6C0")
	wall_material.roughness = 0.92
	wall_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var partition_material := StandardMaterial3D.new()
	partition_material.albedo_color = Color("#AEB5B8")
	partition_material.roughness = 0.94
	partition_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var frame_material := StandardMaterial3D.new()
	frame_material.albedo_color = Color("#48565F")
	frame_material.roughness = 0.74
	frame_material.metallic = 0.16
	var door_material := StandardMaterial3D.new()
	door_material.albedo_color = Color("#34434D")
	door_material.roughness = 0.68
	door_material.metallic = 0.22
	var glass_material := StandardMaterial3D.new()
	glass_material.albedo_color = Color(0.58, 0.78, 0.86, 0.34)
	glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_material.roughness = 0.08
	glass_material.metallic = 0.12
	glass_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Ten collidable window openings, distributed across the four exterior walls.
	_build_window_wall_x(building, "NorthWall", -half_depth, -half_width, BUILDING_01_WIDTH,
		[-18.0, -6.0, 6.0, 18.0], wall_material, glass_material, frame_material)
	_build_window_wall_x(building, "SouthWallWest", half_depth, -half_width, side_wall_length,
		[-13.0], wall_material, glass_material, frame_material)
	_build_window_wall_x(building, "SouthWallEast", half_depth, BUILDING_01_DOOR_WIDTH * 0.5, side_wall_length,
		[13.0], wall_material, glass_material, frame_material)
	_build_window_wall_z(building, "WestWall", -half_width, -half_depth, BUILDING_01_DEPTH,
		[-8.0, 8.0], wall_material, glass_material, frame_material)
	_build_window_wall_z(building, "EastWall", half_width, -half_depth, BUILDING_01_DEPTH,
		[-8.0, 8.0], wall_material, glass_material, frame_material)

	# Main entrance frame and paired outward-swinging doors.
	_add_static_box(building, "MainDoorLintel",
		Vector3(BUILDING_01_DOOR_WIDTH, BUILDING_01_WALL_HEIGHT - BUILDING_01_DOOR_HEIGHT, BUILDING_01_WALL_THICKNESS),
		Vector3(0.0, BUILDING_01_DOOR_HEIGHT + (BUILDING_01_WALL_HEIGHT - BUILDING_01_DOOR_HEIGHT) * 0.5, half_depth),
		wall_material)
	_add_static_box(building, "MainDoorFrameWest", Vector3(0.18, BUILDING_01_DOOR_HEIGHT, 0.42),
		Vector3(-BUILDING_01_DOOR_WIDTH * 0.5, BUILDING_01_DOOR_HEIGHT * 0.5, half_depth), frame_material)
	_add_static_box(building, "MainDoorFrameEast", Vector3(0.18, BUILDING_01_DOOR_HEIGHT, 0.42),
		Vector3(BUILDING_01_DOOR_WIDTH * 0.5, BUILDING_01_DOOR_HEIGHT * 0.5, half_depth), frame_material)
	_add_operable_door(building, "MainDoorLeafWest",
		Vector3(-2.0, 0.0, half_depth), Vector3(BUILDING_01_DOOR_LEAF_WIDTH, BUILDING_01_DOOR_HEIGHT, 0.14),
		Vector3(BUILDING_01_DOOR_LEAF_WIDTH * 0.5, BUILDING_01_DOOR_HEIGHT * 0.5, 0.0),
		0.0, -PI * 0.5, true, door_material, "main_entrance")
	_add_operable_door(building, "MainDoorLeafEast",
		Vector3(2.0, 0.0, half_depth), Vector3(BUILDING_01_DOOR_LEAF_WIDTH, BUILDING_01_DOOR_HEIGHT, 0.14),
		Vector3(-BUILDING_01_DOOR_LEAF_WIDTH * 0.5, BUILDING_01_DOOR_HEIGHT * 0.5, 0.0),
		0.0, PI * 0.5, true, door_material, "main_entrance")

	# Interior walls define circulation and room boundaries without adding props.
	var partition_h := BUILDING_01_PARTITION_HEIGHT
	var partition_t := BUILDING_01_PARTITION_THICKNESS
	_build_partition_wall_x(building, "FrontLobbyDivider", 8.0, -half_width, half_width,
		[Vector2(0.0, 4.2)], partition_h, partition_t, partition_material, door_material)
	_build_partition_wall_z(building, "WestCoreDivider", -12.0, -8.0, 8.0,
		1.8, 2.2, partition_h, partition_t, partition_material, door_material)
	_build_partition_wall_z(building, "EastCoreDivider", 12.0, -8.0, 8.0,
		1.8, 2.2, partition_h, partition_t, partition_material, door_material)
	_build_partition_wall_x(building, "WestWingDivider", 0.0, -half_width, -12.0,
		[Vector2(-18.0, 2.2)], partition_h, partition_t, partition_material, door_material)
	_build_partition_wall_x(building, "EastWingDivider", 0.0, 12.0, half_width,
		[Vector2(18.0, 2.2)], partition_h, partition_t, partition_material, door_material)
	_build_partition_wall_x(building, "RearAccessDivider", -8.0, -half_width, half_width,
		[Vector2(-16.0, 2.2), Vector2(0.0, 4.2), Vector2(16.0, 2.2)],
		partition_h, partition_t, partition_material, door_material)
	_add_static_box(building, "RearWestRoomDivider", Vector3(partition_t, partition_h, 8.0),
		Vector3(-8.0, partition_h * 0.5, -12.0), partition_material)
	_add_static_box(building, "RearEastRoomDivider", Vector3(partition_t, partition_h, 8.0),
		Vector3(8.0, partition_h * 0.5, -12.0), partition_material)

	_build_building_roof(building)
	building.set_meta("operable_door_leaf_count", operable_doors.size())
	building.set_meta("doors_start_open", true)
	building.set_meta("door_interaction", "nearby_touch_button_or_E_key")
	building.set_meta("room_demarcations", [
		"front_lobby", "central_security_hall", "west_wing_two_rooms",
		"east_wing_two_rooms", "rear_west_room", "rear_centre_room", "rear_east_room"
	])
	set_meta("building_count", 1)
	set_meta("construction_stage", "security_building_01_roof_windows_partitions_operable_doors")


func _build_window_wall_x(
	parent: Node3D, prefix: String, wall_z: float, start_x: float, wall_length: float,
	window_centers: Array[float], wall_material: Material, glass_material: Material, frame_material: Material
) -> void:
	var cursor := start_x
	var window_index := 0
	for window_center in window_centers:
		var left_edge := window_center - BUILDING_01_WINDOW_WIDTH * 0.5
		var right_edge := window_center + BUILDING_01_WINDOW_WIDTH * 0.5
		if left_edge > cursor:
			_add_static_box(parent, prefix + "Segment" + str(window_index),
				Vector3(left_edge - cursor, BUILDING_01_WALL_HEIGHT, BUILDING_01_WALL_THICKNESS),
				Vector3((cursor + left_edge) * 0.5, BUILDING_01_WALL_HEIGHT * 0.5, wall_z), wall_material)
		_add_static_box(parent, prefix + "WindowSill" + str(window_index),
			Vector3(BUILDING_01_WINDOW_WIDTH, BUILDING_01_WINDOW_BOTTOM, BUILDING_01_WALL_THICKNESS),
			Vector3(window_center, BUILDING_01_WINDOW_BOTTOM * 0.5, wall_z), wall_material)
		var header_height := BUILDING_01_WALL_HEIGHT - BUILDING_01_WINDOW_BOTTOM - BUILDING_01_WINDOW_HEIGHT
		_add_static_box(parent, prefix + "WindowHeader" + str(window_index),
			Vector3(BUILDING_01_WINDOW_WIDTH, header_height, BUILDING_01_WALL_THICKNESS),
			Vector3(window_center, BUILDING_01_WINDOW_BOTTOM + BUILDING_01_WINDOW_HEIGHT + header_height * 0.5, wall_z), wall_material)
		_add_window_panel_x(parent, prefix + "Window" + str(window_index), window_center, wall_z, glass_material, frame_material)
		cursor = right_edge
		window_index += 1
	var end_x := start_x + wall_length
	if cursor < end_x:
		_add_static_box(parent, prefix + "EndSegment",
			Vector3(end_x - cursor, BUILDING_01_WALL_HEIGHT, BUILDING_01_WALL_THICKNESS),
			Vector3((cursor + end_x) * 0.5, BUILDING_01_WALL_HEIGHT * 0.5, wall_z), wall_material)


func _build_window_wall_z(
	parent: Node3D, prefix: String, wall_x: float, start_z: float, wall_length: float,
	window_centers: Array[float], wall_material: Material, glass_material: Material, frame_material: Material
) -> void:
	var cursor := start_z
	var window_index := 0
	for window_center in window_centers:
		var left_edge := window_center - BUILDING_01_WINDOW_WIDTH * 0.5
		var right_edge := window_center + BUILDING_01_WINDOW_WIDTH * 0.5
		if left_edge > cursor:
			_add_static_box(parent, prefix + "Segment" + str(window_index),
				Vector3(BUILDING_01_WALL_THICKNESS, BUILDING_01_WALL_HEIGHT, left_edge - cursor),
				Vector3(wall_x, BUILDING_01_WALL_HEIGHT * 0.5, (cursor + left_edge) * 0.5), wall_material)
		_add_static_box(parent, prefix + "WindowSill" + str(window_index),
			Vector3(BUILDING_01_WALL_THICKNESS, BUILDING_01_WINDOW_BOTTOM, BUILDING_01_WINDOW_WIDTH),
			Vector3(wall_x, BUILDING_01_WINDOW_BOTTOM * 0.5, window_center), wall_material)
		var header_height := BUILDING_01_WALL_HEIGHT - BUILDING_01_WINDOW_BOTTOM - BUILDING_01_WINDOW_HEIGHT
		_add_static_box(parent, prefix + "WindowHeader" + str(window_index),
			Vector3(BUILDING_01_WALL_THICKNESS, header_height, BUILDING_01_WINDOW_WIDTH),
			Vector3(wall_x, BUILDING_01_WINDOW_BOTTOM + BUILDING_01_WINDOW_HEIGHT + header_height * 0.5, window_center), wall_material)
		_add_window_panel_z(parent, prefix + "Window" + str(window_index), wall_x, window_center, glass_material, frame_material)
		cursor = right_edge
		window_index += 1
	var end_z := start_z + wall_length
	if cursor < end_z:
		_add_static_box(parent, prefix + "EndSegment",
			Vector3(BUILDING_01_WALL_THICKNESS, BUILDING_01_WALL_HEIGHT, end_z - cursor),
			Vector3(wall_x, BUILDING_01_WALL_HEIGHT * 0.5, (cursor + end_z) * 0.5), wall_material)


func _add_window_panel_x(parent: Node3D, prefix: String, center_x: float, wall_z: float, glass: Material, frame: Material) -> void:
	var y_center := BUILDING_01_WINDOW_BOTTOM + BUILDING_01_WINDOW_HEIGHT * 0.5
	_add_static_box(parent, prefix + "Glass",
		Vector3(BUILDING_01_WINDOW_WIDTH - 0.24, BUILDING_01_WINDOW_HEIGHT - 0.2, 0.08),
		Vector3(center_x, y_center, wall_z), glass)
	_add_visual_box(parent, prefix + "FrameTop", Vector3(BUILDING_01_WINDOW_WIDTH, 0.12, 0.22),
		Vector3(center_x, BUILDING_01_WINDOW_BOTTOM + BUILDING_01_WINDOW_HEIGHT, wall_z), frame)
	_add_visual_box(parent, prefix + "FrameBottom", Vector3(BUILDING_01_WINDOW_WIDTH, 0.12, 0.22),
		Vector3(center_x, BUILDING_01_WINDOW_BOTTOM, wall_z), frame)
	_add_visual_box(parent, prefix + "FrameLeft", Vector3(0.12, BUILDING_01_WINDOW_HEIGHT, 0.22),
		Vector3(center_x - BUILDING_01_WINDOW_WIDTH * 0.5, y_center, wall_z), frame)
	_add_visual_box(parent, prefix + "FrameRight", Vector3(0.12, BUILDING_01_WINDOW_HEIGHT, 0.22),
		Vector3(center_x + BUILDING_01_WINDOW_WIDTH * 0.5, y_center, wall_z), frame)


func _add_window_panel_z(parent: Node3D, prefix: String, wall_x: float, center_z: float, glass: Material, frame: Material) -> void:
	var y_center := BUILDING_01_WINDOW_BOTTOM + BUILDING_01_WINDOW_HEIGHT * 0.5
	_add_static_box(parent, prefix + "Glass",
		Vector3(0.08, BUILDING_01_WINDOW_HEIGHT - 0.2, BUILDING_01_WINDOW_WIDTH - 0.24),
		Vector3(wall_x, y_center, center_z), glass)
	_add_visual_box(parent, prefix + "FrameTop", Vector3(0.22, 0.12, BUILDING_01_WINDOW_WIDTH),
		Vector3(wall_x, BUILDING_01_WINDOW_BOTTOM + BUILDING_01_WINDOW_HEIGHT, center_z), frame)
	_add_visual_box(parent, prefix + "FrameBottom", Vector3(0.22, 0.12, BUILDING_01_WINDOW_WIDTH),
		Vector3(wall_x, BUILDING_01_WINDOW_BOTTOM, center_z), frame)
	_add_visual_box(parent, prefix + "FrameStart", Vector3(0.22, BUILDING_01_WINDOW_HEIGHT, 0.12),
		Vector3(wall_x, y_center, center_z - BUILDING_01_WINDOW_WIDTH * 0.5), frame)
	_add_visual_box(parent, prefix + "FrameEnd", Vector3(0.22, BUILDING_01_WINDOW_HEIGHT, 0.12),
		Vector3(wall_x, y_center, center_z + BUILDING_01_WINDOW_WIDTH * 0.5), frame)


func _build_partition_wall_x(
	parent: Node3D, wall_name: String, wall_z: float, start_x: float, end_x: float,
	openings: Array[Vector2], wall_height: float, wall_thickness: float,
	wall_material: Material, door_material: Material
) -> void:
	var cursor := start_x
	var opening_index := 0
	for opening in openings:
		var opening_center := opening.x
		var opening_width := opening.y
		var left_edge := opening_center - opening_width * 0.5
		var right_edge := opening_center + opening_width * 0.5
		if left_edge > cursor:
			_add_static_box(parent, wall_name + "Section" + str(opening_index),
				Vector3(left_edge - cursor, wall_height, wall_thickness),
				Vector3((cursor + left_edge) * 0.5, wall_height * 0.5, wall_z), wall_material)
		var lintel_height := wall_height - BUILDING_01_INTERNAL_DOOR_HEIGHT
		_add_static_box(parent, wall_name + "Lintel" + str(opening_index),
			Vector3(opening_width, lintel_height, wall_thickness),
			Vector3(opening_center, BUILDING_01_INTERNAL_DOOR_HEIGHT + lintel_height * 0.5, wall_z), wall_material)
		var group_name := wall_name + "Opening" + str(opening_index)
		if opening_width >= 3.5:
			_add_operable_door(parent, wall_name + "DoorWest" + str(opening_index),
				Vector3(left_edge + 0.1, 0.0, wall_z), Vector3(2.0, BUILDING_01_INTERNAL_DOOR_HEIGHT, 0.12),
				Vector3(1.0, BUILDING_01_INTERNAL_DOOR_HEIGHT * 0.5, 0.0), 0.0, -PI * 0.5, true, door_material, group_name)
			_add_operable_door(parent, wall_name + "DoorEast" + str(opening_index),
				Vector3(right_edge - 0.1, 0.0, wall_z), Vector3(2.0, BUILDING_01_INTERNAL_DOOR_HEIGHT, 0.12),
				Vector3(-1.0, BUILDING_01_INTERNAL_DOOR_HEIGHT * 0.5, 0.0), 0.0, PI * 0.5, true, door_material, group_name)
		else:
			var leaf_width := minf(BUILDING_01_INTERNAL_DOOR_WIDTH, opening_width - 0.2)
			_add_operable_door(parent, wall_name + "Door" + str(opening_index),
				Vector3(left_edge + 0.1, 0.0, wall_z), Vector3(leaf_width, BUILDING_01_INTERNAL_DOOR_HEIGHT, 0.12),
				Vector3(leaf_width * 0.5, BUILDING_01_INTERNAL_DOOR_HEIGHT * 0.5, 0.0),
				0.0, -PI * 0.5, true, door_material, group_name)
		cursor = right_edge
		opening_index += 1
	if cursor < end_x:
		_add_static_box(parent, wall_name + "EndSection",
			Vector3(end_x - cursor, wall_height, wall_thickness),
			Vector3((cursor + end_x) * 0.5, wall_height * 0.5, wall_z), wall_material)


func _build_partition_wall_z(
	parent: Node3D, wall_name: String, wall_x: float, start_z: float, end_z: float,
	opening_center_z: float, opening_width: float, wall_height: float, wall_thickness: float,
	wall_material: Material, door_material: Material
) -> void:
	var left_edge := opening_center_z - opening_width * 0.5
	var right_edge := opening_center_z + opening_width * 0.5
	if left_edge > start_z:
		_add_static_box(parent, wall_name + "SectionA", Vector3(wall_thickness, wall_height, left_edge - start_z),
			Vector3(wall_x, wall_height * 0.5, (start_z + left_edge) * 0.5), wall_material)
	var lintel_height := wall_height - BUILDING_01_INTERNAL_DOOR_HEIGHT
	_add_static_box(parent, wall_name + "Lintel", Vector3(wall_thickness, lintel_height, opening_width),
		Vector3(wall_x, BUILDING_01_INTERNAL_DOOR_HEIGHT + lintel_height * 0.5, opening_center_z), wall_material)
	var leaf_width := minf(BUILDING_01_INTERNAL_DOOR_WIDTH, opening_width - 0.2)
	_add_operable_door(parent, wall_name + "Door",
		Vector3(wall_x, 0.0, left_edge + 0.1), Vector3(0.12, BUILDING_01_INTERNAL_DOOR_HEIGHT, leaf_width),
		Vector3(0.0, BUILDING_01_INTERNAL_DOOR_HEIGHT * 0.5, leaf_width * 0.5),
		0.0, PI * 0.5, true, door_material, wall_name)
	if right_edge < end_z:
		_add_static_box(parent, wall_name + "SectionB", Vector3(wall_thickness, wall_height, end_z - right_edge),
			Vector3(wall_x, wall_height * 0.5, (right_edge + end_z) * 0.5), wall_material)


func _add_operable_door(
	parent: Node3D, node_name: String, hinge_position: Vector3,
	panel_dimensions: Vector3, panel_center: Vector3,
	closed_rotation_y: float, open_rotation_y: float, start_open: bool, material: Material,
	door_group: String = ""
) -> AnimatableBody3D:
	var door := AnimatableBody3D.new()
	door.name = node_name
	door.position = hinge_position
	door.sync_to_physics = true
	door.collision_layer = 1
	door.collision_mask = 1
	door.rotation.y = open_rotation_y if start_open else closed_rotation_y
	door.set_meta("is_open", start_open)
	door.set_meta("closed_rotation_y", closed_rotation_y)
	door.set_meta("open_rotation_y", open_rotation_y)
	door.set_meta("door_id", node_name)
	door.set_meta("door_group", door_group if not door_group.is_empty() else node_name)
	var panel := MeshInstance3D.new()
	panel.name = node_name + "Mesh"
	var panel_mesh := BoxMesh.new()
	panel_mesh.size = panel_dimensions
	panel.mesh = panel_mesh
	panel.position = panel_center
	panel.material_override = material
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	door.add_child(panel)
	var collision := CollisionShape3D.new()
	collision.name = node_name + "Collision"
	var panel_shape := BoxShape3D.new()
	panel_shape.size = panel_dimensions
	collision.shape = panel_shape
	collision.position = panel_center
	door.add_child(collision)
	parent.add_child(door)
	operable_doors.append(door)
	return door


func _build_building_roof(parent: Node3D) -> void:
	building_roof = Node3D.new()
	building_roof.name = "RoofAssembly"
	building_roof.set_meta("roof_type", "flat_roof_with_perimeter_parapet")
	building_roof.set_meta("roof_height_metres", BUILDING_01_WALL_HEIGHT)
	parent.add_child(building_roof)
	var roof_material := StandardMaterial3D.new()
	roof_material.albedo_color = Color("#737B80")
	roof_material.roughness = 0.88
	var parapet_material := StandardMaterial3D.new()
	parapet_material.albedo_color = Color("#59656C")
	parapet_material.roughness = 0.84
	_add_static_box(building_roof, "RoofSlab",
		Vector3(BUILDING_01_WIDTH + 0.6, 0.32, BUILDING_01_DEPTH + 0.6),
		Vector3(0.0, BUILDING_01_WALL_HEIGHT + 0.12, 0.0), roof_material)
	var parapet_y := BUILDING_01_WALL_HEIGHT + 0.49
	_add_visual_box(building_roof, "RoofParapetNorth", Vector3(BUILDING_01_WIDTH + 0.6, 0.42, 0.28),
		Vector3(0.0, parapet_y, -BUILDING_01_DEPTH * 0.5 - 0.16), parapet_material)
	_add_visual_box(building_roof, "RoofParapetSouth", Vector3(BUILDING_01_WIDTH + 0.6, 0.42, 0.28),
		Vector3(0.0, parapet_y, BUILDING_01_DEPTH * 0.5 + 0.16), parapet_material)
	_add_visual_box(building_roof, "RoofParapetWest", Vector3(0.28, 0.42, BUILDING_01_DEPTH),
		Vector3(-BUILDING_01_WIDTH * 0.5 - 0.16, parapet_y, 0.0), parapet_material)
	_add_visual_box(building_roof, "RoofParapetEast", Vector3(0.28, 0.42, BUILDING_01_DEPTH),
		Vector3(BUILDING_01_WIDTH * 0.5 + 0.16, parapet_y, 0.0), parapet_material)


func _add_visual_box(parent: Node3D, node_name: String, dimensions: Vector3, local_position: Vector3, material: Material) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh_instance.mesh = mesh
	mesh_instance.position = local_position
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mesh_instance)
	return mesh_instance


func _add_static_box(parent: Node3D, node_name: String, dimensions: Vector3, local_position: Vector3, material: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = local_position
	body.collision_layer = 1
	body.collision_mask = 1
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name + "Mesh"
	var box_mesh := BoxMesh.new()
	box_mesh.size = dimensions
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	body.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	collision.name = node_name + "Collision"
	var box_shape := BoxShape3D.new()
	box_shape.size = dimensions
	collision.shape = box_shape
	body.add_child(collision)
	parent.add_child(body)
	return body


func _set_door_open(door: AnimatableBody3D, should_open: bool) -> void:
	if not is_instance_valid(door) or bool(door.get_meta("is_open", false)) == should_open:
		return
	var target_rotation := float(door.get_meta("open_rotation_y")) if should_open else float(door.get_meta("closed_rotation_y"))
	var tween := create_tween()
	tween.tween_property(door, "rotation:y", target_rotation, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	door.set_meta("is_open", should_open)


func _toggle_nearest_door() -> void:
	if not is_instance_valid(nearest_operable_door):
		return
	var group_name := str(nearest_operable_door.get_meta("door_group", ""))
	var should_open := not bool(nearest_operable_door.get_meta("is_open", false))
	for door in operable_doors:
		if is_instance_valid(door) and str(door.get_meta("door_group", "")) == group_name:
			_set_door_open(door, should_open)
	_update_door_interaction()


func _update_door_interaction() -> void:
	nearest_operable_door = null
	if active_view_mode == "character" and is_instance_valid(player):
		var closest_distance := 3.8
		for door in operable_doors:
			if not is_instance_valid(door):
				continue
			var distance := player.global_position.distance_to(door.global_position)
			if distance < closest_distance:
				closest_distance = distance
				nearest_operable_door = door
	if is_instance_valid(door_control_button):
		door_control_button.visible = is_instance_valid(nearest_operable_door)
		if is_instance_valid(nearest_operable_door):
			door_control_button.text = "CLOSE DOOR" if bool(nearest_operable_door.get_meta("is_open", false)) else "OPEN DOOR"


func _update_building_roof_visibility() -> void:
	if not is_instance_valid(building_roof):
		return
	var player_inside := false
	if active_view_mode == "character" and is_instance_valid(player):
		var inside_x := absf(player.global_position.x) < BUILDING_01_WIDTH * 0.5 - 0.4
		var inside_z := absf(player.global_position.z) < BUILDING_01_DEPTH * 0.5 - 0.4
		player_inside = inside_x and inside_z and player.global_position.y < BUILDING_01_WALL_HEIGHT
	building_roof.visible = not player_inside
	building_roof.set_meta("temporarily_hidden_for_interior_view", player_inside)


func _build_grid() -> void:
	# One MultiMesh batches every five-metre guide line into a single draw.
	var line_mesh := BoxMesh.new()
	line_mesh.size = Vector3.ONE
	var line_material := StandardMaterial3D.new()
	line_material.albedo_color = Color(0.82, 0.86, 0.88, 0.34)
	line_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mesh.material = line_material

	var transforms: Array[Transform3D] = []
	for x in range(-45, 46, 5):
		var axis_strength := x == 0
		transforms.append(Transform3D(
			Basis().scaled(Vector3(0.018 if not axis_strength else 0.045, 0.012, MAP_DEPTH)),
			Vector3(float(x), 0.012, 0.0)
		))
	for z in range(-30, 31, 5):
		var axis_strength := z == 0
		transforms.append(Transform3D(
			Basis().scaled(Vector3(MAP_WIDTH, 0.012, 0.018 if not axis_strength else 0.045)),
			Vector3(0.0, 0.012, float(z))
		))

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = line_mesh
	multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		multimesh.set_instance_transform(index, transforms[index])

	var grid := MultiMeshInstance3D.new()
	grid.name = "FactoryMeasurementGrid"
	grid.multimesh = multimesh
	grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grid.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	grid.set_meta("grid_spacing_metres", 5.0)
	grid.set_meta("single_multimesh_batch", true)
	add_child(grid)

	var boundary_material := StandardMaterial3D.new()
	boundary_material.albedo_color = Color("#C58A3A")
	boundary_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add_boundary_bar("FactoryBoundaryNorth", Vector3(MAP_WIDTH, 0.12, 0.16), Vector3(0.0, 0.07, -MAP_HALF_DEPTH), boundary_material)
	_add_boundary_bar("FactoryBoundarySouth", Vector3(MAP_WIDTH, 0.12, 0.16), Vector3(0.0, 0.07, MAP_HALF_DEPTH), boundary_material)
	_add_boundary_bar("FactoryBoundaryWest", Vector3(0.16, 0.12, MAP_DEPTH), Vector3(-MAP_HALF_WIDTH, 0.07, 0.0), boundary_material)
	_add_boundary_bar("FactoryBoundaryEast", Vector3(0.16, 0.12, MAP_DEPTH), Vector3(MAP_HALF_WIDTH, 0.07, 0.0), boundary_material)


func _add_boundary_bar(node_name: String, dimensions: Vector3, local_position: Vector3, material: Material) -> void:
	var bar := MeshInstance3D.new()
	bar.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	bar.mesh = mesh
	bar.position = local_position
	bar.material_override = material
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(bar)


func _build_map_boundaries() -> void:
	set_meta("map_boundary", "four_low_profile_measurement_edges")
	set_meta("map_bounds_x", Vector2(-MAP_HALF_WIDTH, MAP_HALF_WIDTH))
	set_meta("map_bounds_z", Vector2(-MAP_HALF_DEPTH, MAP_HALF_DEPTH))


func _build_character() -> void:
	player = CharacterBody3D.new()
	player.name = "PlayerCharacter"
	player.position = Vector3(0.0, 0.0, 22.0)
	player.collision_layer = 1
	player.collision_mask = 1
	player.floor_snap_length = 0.28
	player.safe_margin = 0.06
	player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	player.set_meta("motion_model", "continuous_velocity")
	player.set_meta("visual_body_mode", "eye_only_first_person")
	player.set_meta("movement_source", "same_campus_style_mobile_joystick_and_touch_look")

	var collision := CollisionShape3D.new()
	collision.name = "Humanoid_Collision"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.29
	capsule.height = 1.84
	collision.shape = capsule
	collision.position.y = 0.92
	player.add_child(collision)
	add_child(player)
	player.get_global_transform_interpolated()
	player.reset_physics_interpolation()


func _build_cameras() -> void:
	player_camera = Camera3D.new()
	player_camera.name = "CharacterViewCamera"
	player_camera.fov = 78.0
	player_camera.near = 0.08
	player_camera.far = 145.0
	player_camera.cull_mask = 1
	player_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(player_camera)
	player_camera.make_current()

	god_view_camera = Camera3D.new()
	god_view_camera.name = "GodViewCamera"
	god_view_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	god_view_camera.size = GOD_VIEW_DEFAULT_SIZE
	god_view_camera.near = 0.1
	god_view_camera.far = 145.0
	god_view_camera.cull_mask = 1
	god_view_camera.current = false
	add_child(god_view_camera)
	god_view_camera.set_meta("camera_mode", "true_top_down_orthographic")
	god_view_camera.set_meta("zoom_min", GOD_VIEW_MIN_SIZE)
	god_view_camera.set_meta("zoom_max", GOD_VIEW_MAX_SIZE)


func _build_interface() -> void:
	var layer := CanvasLayer.new()
	layer.name = "BuildingFactoryInterface"
	layer.layer = 30
	add_child(layer)

	var root := Control.new()
	root.name = "BuildingFactoryOverlay"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var back_button := _make_ui_button("‹  BACK", Vector2(16.0, 14.0), Vector2(104.0, 44.0))
	back_button.name = "FactoryBackButton"
	back_button.pressed.connect(_on_back_pressed)
	root.add_child(back_button)

	var heading := Label.new()
	heading.name = "FactoryHeading"
	heading.text = "BUILDING FACTORY"
	heading.position = Vector2(16.0, 67.0)
	heading.add_theme_font_size_override("font_size", 17)
	heading.add_theme_color_override("font_color", Color("#F5F2EA"))
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(heading)

	var dimensions := Label.new()
	dimensions.name = "FactoryMapDimensions"
	dimensions.text = "SECURITY BUILDING 01  |  48 m × 32 m"
	dimensions.position = Vector2(17.0, 92.0)
	dimensions.add_theme_font_size_override("font_size", 10)
	dimensions.add_theme_color_override("font_color", Color("#D2A15C"))
	dimensions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dimensions)

	mode_toggle_button = _make_ui_button("GOD VIEW", Vector2(-154.0, 14.0), Vector2(138.0, 44.0))
	mode_toggle_button.name = "ViewModeToggleButton"
	mode_toggle_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mode_toggle_button.pressed.connect(toggle_view_mode)
	root.add_child(mode_toggle_button)

	door_control_button = _make_ui_button("OPEN DOOR", Vector2(-178.0, -88.0), Vector2(160.0, 48.0))
	door_control_button.name = "DoorOpenCloseButton"
	door_control_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	door_control_button.visible = false
	door_control_button.pressed.connect(_toggle_nearest_door)
	root.add_child(door_control_button)

	god_view_zoom_in_button = _make_ui_button("+", Vector2(-58.0, 72.0), Vector2(44.0, 44.0))
	god_view_zoom_in_button.name = "GodViewZoomInButton"
	god_view_zoom_in_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	god_view_zoom_in_button.visible = false
	god_view_zoom_in_button.pressed.connect(_zoom_god_view_in)
	root.add_child(god_view_zoom_in_button)

	god_view_zoom_out_button = _make_ui_button("−", Vector2(-58.0, 122.0), Vector2(44.0, 44.0))
	god_view_zoom_out_button.name = "GodViewZoomOutButton"
	god_view_zoom_out_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	god_view_zoom_out_button.visible = false
	god_view_zoom_out_button.pressed.connect(_zoom_god_view_out)
	root.add_child(god_view_zoom_out_button)

	view_hint_label = Label.new()
	view_hint_label.name = "ViewControlsHint"
	view_hint_label.position = Vector2(18.0, -24.0)
	view_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	view_hint_label.add_theme_font_size_override("font_size", 9)
	view_hint_label.add_theme_color_override("font_color", Color("#F1EEE7"))
	view_hint_label.text = "LEFT STICK: MOVE     DRAG RIGHT SIDE: LOOK"
	view_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(view_hint_label)

	movement_joystick = JoystickScript.new() as Control
	movement_joystick.name = "MovementJoystick"
	movement_joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	movement_joystick.offset_left = 22.0
	movement_joystick.offset_top = -257.2
	movement_joystick.offset_right = 257.2
	movement_joystick.offset_bottom = -22.0
	movement_joystick.custom_minimum_size = Vector2(235.2, 235.2)
	root.add_child(movement_joystick)


func _make_ui_button(caption: String, button_position: Vector2, button_size: Vector2) -> Button:
	var button := Button.new()
	button.text = caption
	button.position = button_position
	button.size = button_size
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", Color("#F5F2EA"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#1A252D")
		style.border_color = Color("#C58A3A")
		style.set_border_width_all(1)
		style.set_corner_radius_all(9)
		if state == "hover":
			style.bg_color = Color("#263A45")
		elif state == "pressed":
			style.bg_color = Color("#354D56")
		button.add_theme_stylebox_override(state, style)
	return button


func _on_back_pressed() -> void:
	back_requested.emit()


func toggle_view_mode() -> void:
	set_view_mode("god" if active_view_mode == "character" else "character")


func set_view_mode(mode: String) -> void:
	if mode not in ["character", "god"]:
		return
	active_view_mode = mode
	if is_instance_valid(player):
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
	if mode == "god":
		god_view_target = Vector3.ZERO
		_update_god_view_camera()
		god_view_camera.make_current()
		mode_toggle_button.text = "CHARACTER VIEW"
		god_view_zoom_in_button.show()
		god_view_zoom_out_button.show()
		view_hint_label.text = "LEFT STICK: PAN     DRAG RIGHT SIDE: PAN     + / −: ZOOM"
	else:
		player_camera.make_current()
		mode_toggle_button.text = "GOD VIEW"
		god_view_zoom_in_button.hide()
		god_view_zoom_out_button.hide()
		view_hint_label.text = "LEFT STICK: MOVE     DRAG RIGHT SIDE: LOOK"
	set_meta("active_view_mode", active_view_mode)


func get_view_mode() -> String:
	return active_view_mode


func _zoom_god_view_in() -> void:
	if not is_instance_valid(god_view_camera):
		return
	god_view_camera.size = clampf(god_view_camera.size - 8.0, GOD_VIEW_MIN_SIZE, GOD_VIEW_MAX_SIZE)


func _zoom_god_view_out() -> void:
	if not is_instance_valid(god_view_camera):
		return
	god_view_camera.size = clampf(god_view_camera.size + 8.0, GOD_VIEW_MIN_SIZE, GOD_VIEW_MAX_SIZE)


func _get_move_input() -> Vector2:
	if is_instance_valid(movement_joystick):
		var value: Variant = movement_joystick.call("get_value")
		if value is Vector2 and value != Vector2.ZERO:
			return value
	return Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")


func _physics_process(delta: float) -> void:
	if active_view_mode != "character" or not is_instance_valid(player):
		if is_instance_valid(player):
			player.velocity = Vector3.ZERO
		return

	var move_input := _get_move_input()
	var moving := move_input.length_squared() > 0.0001
	var sprinting := (sprint_requested or Input.is_key_pressed(KEY_SHIFT)) and moving
	var direction_forward := Vector3(sin(camera_yaw), 0.0, -cos(camera_yaw))
	var direction_right := Vector3(cos(camera_yaw), 0.0, sin(camera_yaw))
	var direction := direction_right * move_input.x + direction_forward * move_input.y
	if direction.length_squared() > 0.0001:
		direction = direction.normalized()
	var target_speed := RUN_SPEED if sprinting else WALK_SPEED
	var target_velocity := direction * target_speed * clampf(move_input.length(), 0.0, 1.0)
	var current_horizontal := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var response := RUN_ACCELERATION if sprinting else WALK_ACCELERATION
	var horizontal := current_horizontal.move_toward(target_velocity, (response if moving else DECELERATION) * delta)
	player.velocity.x = horizontal.x
	player.velocity.z = horizontal.z
	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	elif player.velocity.y < 0.0:
		player.velocity.y = -0.2
	player.move_and_slide()
	player.global_position.x = clampf(player.global_position.x, -MAP_HALF_WIDTH + 1.0, MAP_HALF_WIDTH - 1.0)
	player.global_position.z = clampf(player.global_position.z, -MAP_HALF_DEPTH + 1.0, MAP_HALF_DEPTH - 1.0)
	player.rotation.y = -camera_yaw


func _process(delta: float) -> void:
	_update_door_interaction()
	_update_building_roof_visibility()
	if active_view_mode == "character":
		_update_character_camera()
	else:
		var pan_input := _get_move_input()
		if pan_input.length_squared() > 0.0001:
			god_view_target += Vector3(pan_input.x, 0.0, -pan_input.y) * GOD_VIEW_PAN_SPEED * delta
			_clamp_god_view_target()
		_update_god_view_camera()


func _update_character_camera() -> void:
	if not is_instance_valid(player_camera) or not is_instance_valid(player):
		return
	var player_transform := player.get_global_transform_interpolated()
	player_camera.global_position = player_transform.origin + Vector3.UP * EYE_HEIGHT
	var look_direction := Vector3(
		sin(camera_yaw) * cos(camera_pitch),
		-sin(camera_pitch),
		-cos(camera_yaw) * cos(camera_pitch)
	)
	player_camera.look_at(player_camera.global_position + look_direction, Vector3.UP)


func _update_god_view_camera() -> void:
	if not is_instance_valid(god_view_camera):
		return
	god_view_camera.global_position = god_view_target + Vector3.UP * GOD_VIEW_HEIGHT
	god_view_camera.look_at(god_view_target, Vector3.FORWARD)


func _clamp_god_view_target() -> void:
	god_view_target.x = clampf(god_view_target.x, -MAP_HALF_WIDTH * 0.35, MAP_HALF_WIDTH * 0.35)
	god_view_target.z = clampf(god_view_target.z, -MAP_HALF_DEPTH * 0.35, MAP_HALF_DEPTH * 0.35)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		_toggle_nearest_door()
		return
	var viewport_width := get_viewport().get_visible_rect().size.x
	var camera_start_x := maxf(220.0, viewport_width * 0.48)

	if event is InputEventScreenTouch:
		if event.pressed and event.position.x >= camera_start_x and camera_touch_index == -1:
			camera_touch_index = event.index
		elif not event.pressed and event.index == camera_touch_index:
			camera_touch_index = -1
	elif event is InputEventScreenDrag and event.index == camera_touch_index:
		if active_view_mode == "character":
			_rotate_character_camera(event.relative)
		else:
			_pan_god_view(event.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		mouse_look_active = event.pressed and event.position.x >= camera_start_x
	elif event is InputEventMouseMotion and mouse_look_active and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		if active_view_mode == "character":
			_rotate_character_camera(event.relative)
		else:
			_pan_god_view(event.relative)


func _rotate_character_camera(relative_motion: Vector2) -> void:
	camera_yaw += relative_motion.x * LOOK_SENSITIVITY
	camera_pitch = clampf(camera_pitch + relative_motion.y * LOOK_SENSITIVITY * 0.72, -0.45, 1.25)


func _pan_god_view(relative_motion: Vector2) -> void:
	if not is_instance_valid(god_view_camera):
		return
	var viewport_height := maxf(1.0, get_viewport().get_visible_rect().size.y)
	var world_per_pixel := god_view_camera.size / viewport_height
	god_view_target.x -= relative_motion.x * world_per_pixel
	god_view_target.z += relative_motion.y * world_per_pixel
	_clamp_god_view_target()
	_update_god_view_camera()
