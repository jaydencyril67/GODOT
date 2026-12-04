extends Node3D
## Login-free architectural worksite for staged, manual building development.
## Security Building 01 is assembled from reusable native Godot geometry.

signal back_requested

const JoystickScript = preload("res://scripts/world/campus_joystick.gd")
const FurnishingsScript = preload("res://scripts/world/security_building_furnishings.gd")

const MAP_WIDTH := 94.0
const MAP_DEPTH := 69.0
const BUILDING_01_WIDTH := 48.0
const BUILDING_01_DEPTH := 32.0
const BUILDING_01_WALL_HEIGHT := 6.0
const BUILDING_01_WALL_THICKNESS := 0.3
const BUILDING_01_DOOR_WIDTH := 4.0
const BUILDING_01_DOOR_HEIGHT := 4.2
const BUILDING_01_DOOR_LEAF_WIDTH := 2.04
const BUILDING_01_WINDOW_WIDTH := 3.2
const BUILDING_01_WINDOW_HEIGHT := 2.3
const BUILDING_01_WINDOW_BOTTOM := 1.35
const BUILDING_01_NEAR_DETAIL_END := 44.0
const BUILDING_01_FAR_LOD_END := 72.0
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

var player: CharacterBody3D
var player_camera: Camera3D
var movement_joystick: Control
var view_hint_label: Label
var camera_yaw := 0.0
var camera_pitch := 0.0
var camera_touch_index := -1
var mouse_look_active := false
var sprint_requested := false
var operable_doors: Array[AnimatableBody3D] = []
var nearest_operable_door: AnimatableBody3D
var door_control_button: Button
var building_roof: Node3D
var structure_collision_body: StaticBody3D
var structure_collision_tool: SurfaceTool
var structure_unit_box: BoxMesh
var structure_visual_tools: Dictionary = {}
var structure_visual_materials: Dictionary = {}
var structure_visual_zone_parents: Dictionary = {}
var cached_render_zones: Array[Node3D] = []
var render_focus_update_timer := 0.0
var active_render_zone_count := 0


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
	set_meta("building_01_stage", "fully_furnished_modern_security_facility")
	set_meta("construction_mode", "manual_step_by_step")
	set_meta("character_controller", "campus_first_person_eye_only")
	set_meta("character_walk_speed_metres_per_second", WALK_SPEED)
	set_meta("mobile_performance_profile", "eight_spatial_structure_batches_one_shared_static_trimesh_collider_distance_limited_far_shell_and_seven_furniture_zones")
	set_meta("render_focus_mode", "camera_forward_room_zone_focus")
	set_meta("render_distance_culling_end_metres", 44.0)
	set_meta("render_distance_culling_margin_metres", 6.0)

	_build_environment()
	_build_worksite_map()
	_build_security_building_01()
	_build_character()
	_build_cameras()
	_build_interface()
	_update_character_camera()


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
	structure_visual_tools.clear()
	structure_visual_materials.clear()
	structure_visual_zone_parents.clear()
	structure_unit_box = BoxMesh.new()
	structure_unit_box.size = Vector3.ONE
	structure_collision_tool = SurfaceTool.new()
	structure_collision_tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	var building := Node3D.new()
	building.name = "SecurityBuilding01"
	building.set_meta("building_id", "security_building_01")
	building.set_meta("footprint_metres", Vector2(BUILDING_01_WIDTH, BUILDING_01_DEPTH))
	building.set_meta("wall_height_metres", BUILDING_01_WALL_HEIGHT)
	building.set_meta("wall_thickness_metres", BUILDING_01_WALL_THICKNESS)
	building.set_meta("wall_sides", 4)
	building.set_meta("main_door_opening_width_metres", BUILDING_01_DOOR_WIDTH)
	building.set_meta("main_door_leaf_count", 2)
	building.set_meta("has_foundation", true)
	building.set_meta("has_floor_slab", true)
	building.set_meta("has_roof", true)
	building.set_meta("has_ceiling", false)
	building.set_meta("window_count", 20)
	building.set_meta("window_glazing_height_metres", BUILDING_01_WINDOW_HEIGHT)
	building.set_meta("window_sill_height_metres", BUILDING_01_WINDOW_BOTTOM)
	building.set_meta("interior_partition_count", 8)
	building.set_meta("door_count", 12)
	building.set_meta("prop_count", 0)
	building.set_meta("furniture_count", 0)
	building.set_meta("decoration_count", 0)
	add_child(building)

	structure_collision_body = StaticBody3D.new()
	structure_collision_body.name = "StructureCollision"
	structure_collision_body.collision_layer = 1
	structure_collision_body.collision_mask = 1
	structure_collision_body.set_meta("collision_role", "single_static_trimesh_for_fixed_building_geometry")
	building.add_child(structure_collision_body)

	var foundation_summary: Dictionary = FurnishingsScript.build_foundation(building)
	for foundation_key in foundation_summary.keys():
		building.set_meta(str(foundation_key), foundation_summary[foundation_key])
	var floor_slab_summary: Dictionary = FurnishingsScript.build_floor_slab(building)
	for slab_key in floor_slab_summary.keys():
		building.set_meta(str(slab_key), floor_slab_summary[slab_key])

	var half_width := BUILDING_01_WIDTH * 0.5
	var half_depth := BUILDING_01_DEPTH * 0.5
	var partition_material := FurnishingsScript.create_painted_wall_material()
	var exterior_wall_material := FurnishingsScript.create_painted_wall_material().duplicate() as StandardMaterial3D
	exterior_wall_material.albedo_color = Color("#D9D6CE")
	exterior_wall_material.uv1_scale = Vector3(5.5, 4.0, 1.0)
	exterior_wall_material.roughness = 0.9
	var trim_material := FurnishingsScript.create_structural_concrete_material()

	var frame_material := StandardMaterial3D.new()
	frame_material.albedo_color = Color("#48565F")
	frame_material.roughness = 0.62
	frame_material.metallic = 0.24

	var door_material := StandardMaterial3D.new()
	door_material.albedo_color = Color("#34434D")
	door_material.roughness = 0.58
	door_material.metallic = 0.28

	var glass_material := StandardMaterial3D.new()
	glass_material.albedo_color = Color(0.52, 0.72, 0.82, 0.38)
	glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_material.roughness = 0.12
	glass_material.metallic = 0.18
	glass_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	# The four elevations are four coarse render batches, not dozens of tiny draws.
	var north_zone := _create_structure_render_zone(building, "StructureZone_ExteriorNorth")
	for segment_index in range(3):
		var north_start_x := -half_width + float(segment_index) * 16.0
		_build_window_wall_x(north_zone, "NorthWallSegment%d" % segment_index, -half_depth, north_start_x, 16.0,
			[north_start_x + 4.0, north_start_x + 12.0], exterior_wall_material, glass_material, frame_material)
		_add_exterior_wall_finish_x(north_zone, "NorthFacade%d" % segment_index, north_start_x, 16.0, -half_depth, trim_material, frame_material)

	var south_zone := _create_structure_render_zone(building, "StructureZone_ExteriorSouth")
	for segment_index in range(3):
		var west_start := -half_width + float(segment_index) * 8.0
		var west_length := 8.0 if segment_index < 2 else 6.0
		_build_window_wall_x(south_zone, "SouthWallWestSegment%d" % segment_index, half_depth, west_start, west_length,
			[west_start + 4.0], exterior_wall_material, glass_material, frame_material)
		_add_exterior_wall_finish_x(south_zone, "SouthWestFacade%d" % segment_index, west_start, west_length, half_depth, trim_material, frame_material)

	var south_east_starts := [2.0, 8.0, 16.0]
	var south_east_lengths := [6.0, 8.0, 8.0]
	var south_east_centres := [4.0, 12.0, 20.0]
	for segment_index in range(3):
		_build_window_wall_x(south_zone, "SouthWallEastSegment%d" % segment_index, half_depth,
			float(south_east_starts[segment_index]), float(south_east_lengths[segment_index]),
			[float(south_east_centres[segment_index])], exterior_wall_material, glass_material, frame_material)
		_add_exterior_wall_finish_x(south_zone, "SouthEastFacade%d" % segment_index,
			float(south_east_starts[segment_index]), float(south_east_lengths[segment_index]), half_depth, trim_material, frame_material)

	# Main entrance canopy, frame and paired outward-swinging doors.
	_add_static_box(south_zone, "MainDoorLintel",
		Vector3(BUILDING_01_DOOR_WIDTH, BUILDING_01_WALL_HEIGHT - BUILDING_01_DOOR_HEIGHT, BUILDING_01_WALL_THICKNESS),
		Vector3(0.0, BUILDING_01_DOOR_HEIGHT + (BUILDING_01_WALL_HEIGHT - BUILDING_01_DOOR_HEIGHT) * 0.5, half_depth),
		exterior_wall_material)
	_add_static_box(south_zone, "MainDoorFrameWest", Vector3(0.18, BUILDING_01_DOOR_HEIGHT, 0.42),
		Vector3(-BUILDING_01_DOOR_WIDTH * 0.5, BUILDING_01_DOOR_HEIGHT * 0.5, half_depth), frame_material)
	_add_static_box(south_zone, "MainDoorFrameEast", Vector3(0.18, BUILDING_01_DOOR_HEIGHT, 0.42),
		Vector3(BUILDING_01_DOOR_WIDTH * 0.5, BUILDING_01_DOOR_HEIGHT * 0.5, half_depth), frame_material)
	_add_visual_box(south_zone, "MainEntranceCanopy", Vector3(5.2, 0.18, 1.35),
		Vector3(0.0, BUILDING_01_DOOR_HEIGHT + 0.22, half_depth + 0.48), frame_material)
	_add_operable_door(south_zone, "MainDoorLeafWest",
		Vector3(-2.0, 0.0, half_depth), Vector3(BUILDING_01_DOOR_LEAF_WIDTH, BUILDING_01_DOOR_HEIGHT, 0.14),
		Vector3(BUILDING_01_DOOR_LEAF_WIDTH * 0.5, BUILDING_01_DOOR_HEIGHT * 0.5, 0.0),
		0.0, -PI * 0.5, true, door_material, "main_entrance", BUILDING_01_DOOR_WIDTH)
	_add_operable_door(south_zone, "MainDoorLeafEast",
		Vector3(2.0, 0.0, half_depth), Vector3(BUILDING_01_DOOR_LEAF_WIDTH, BUILDING_01_DOOR_HEIGHT, 0.14),
		Vector3(-BUILDING_01_DOOR_LEAF_WIDTH * 0.5, BUILDING_01_DOOR_HEIGHT * 0.5, 0.0),
		0.0, PI * 0.5, true, door_material, "main_entrance", BUILDING_01_DOOR_WIDTH)

	var west_zone := _create_structure_render_zone(building, "StructureZone_ExteriorWest")
	var east_zone := _create_structure_render_zone(building, "StructureZone_ExteriorEast")
	for segment_index in range(4):
		var start_z := -half_depth + float(segment_index) * 8.0
		var centre_z := start_z + 4.0
		_build_window_wall_z(west_zone, "WestWallSegment%d" % segment_index, -half_width, start_z, 8.0,
			[centre_z], exterior_wall_material, glass_material, frame_material)
		_add_exterior_wall_finish_z(west_zone, "WestFacade%d" % segment_index, start_z, 8.0, -half_width, trim_material, frame_material)
		_build_window_wall_z(east_zone, "EastWallSegment%d" % segment_index, half_width, start_z, 8.0,
			[centre_z], exterior_wall_material, glass_material, frame_material)
		_add_exterior_wall_finish_z(east_zone, "EastFacade%d" % segment_index, start_z, 8.0, half_width, trim_material, frame_material)

	# Interior partitions stay grouped by floor-plan region and keep one shared collision mesh.
	var partition_h := BUILDING_01_PARTITION_HEIGHT
	var partition_t := BUILDING_01_PARTITION_THICKNESS
	var front_partition_zone := _create_structure_render_zone(building, "StructureZone_InteriorFront")
	_build_partition_wall_x(front_partition_zone, "FrontLobbyDivider", 8.0, -half_width, half_width,
		[Vector2(0.0, 4.2)], partition_h, partition_t, partition_material, door_material)

	var middle_partition_zone := _create_structure_render_zone(building, "StructureZone_InteriorMiddle")
	_build_partition_wall_z(middle_partition_zone, "WestCoreDivider", -12.0, -8.0, 8.0,
		1.8, 2.2, partition_h, partition_t, partition_material, door_material)
	_build_partition_wall_z(middle_partition_zone, "EastCoreDivider", 12.0, -8.0, 8.0,
		1.8, 2.2, partition_h, partition_t, partition_material, door_material)
	_build_partition_wall_x(middle_partition_zone, "WestWingDivider", 0.0, -half_width, -12.0,
		[Vector2(-18.0, 2.2)], partition_h, partition_t, partition_material, door_material)
	_build_partition_wall_x(middle_partition_zone, "EastWingDivider", 0.0, 12.0, half_width,
		[Vector2(18.0, 2.2)], partition_h, partition_t, partition_material, door_material)

	var rear_partition_zone := _create_structure_render_zone(building, "StructureZone_InteriorRear")
	_build_partition_wall_x(rear_partition_zone, "RearAccessDivider", -8.0, -half_width, half_width,
		[Vector2(-16.0, 2.2), Vector2(0.0, 4.2), Vector2(16.0, 2.2)],
		partition_h, partition_t, partition_material, door_material)
	_add_static_box(rear_partition_zone, "RearWestRoomDivider", Vector3(partition_t, partition_h, 8.0),
		Vector3(-8.0, partition_h * 0.5, -12.0), partition_material)
	_add_static_box(rear_partition_zone, "RearEastRoomDivider", Vector3(partition_t, partition_h, 8.0),
		Vector3(8.0, partition_h * 0.5, -12.0), partition_material)

	_build_building_roof(building)
	_finalize_structure_geometry(building)
	_build_structure_far_lod(building, exterior_wall_material, glass_material)

	var furnishing_summary: Dictionary = FurnishingsScript.build(building)
	_cache_render_zones()
	for summary_key in furnishing_summary.keys():
		building.set_meta(str(summary_key), furnishing_summary[summary_key])
	building.set_meta("prop_count", furnishing_summary["decorative_accessory_count"])
	building.set_meta("decoration_count", furnishing_summary["decorative_accessory_count"])
	building.set_meta("procedural_texture_count", 7)
	building.set_meta("structure_static_body_count", 1)
	building.set_meta("structure_collision_shape_count", structure_collision_body.get_child_count())
	building.set_meta("operable_door_leaf_count", operable_doors.size())
	building.set_meta("doors_start_open", true)
	building.set_meta("door_interaction", "nearby_touch_button_or_E_key")
	building.set_meta("room_demarcations", [
		"front_lobby", "central_security_hall", "west_wing_two_rooms",
		"east_wing_two_rooms", "rear_west_room", "rear_centre_room", "rear_east_room"
	])
	set_meta("building_count", 1)
	set_meta("construction_stage", "security_building_01_foundation_slab_and_complete_textured_interior")
	set_meta("interior_finish", "warm_modern_painted_walls_oak_porcelain_and_neutral_fabric")
	set_meta("mobile_fitout_profile", "seven_spatial_zones_shared_material_surfaces_static_collision_no_dynamic_furniture")
	set_meta("render_focus_mode", "camera_frustum_front_focus_and_spatial_structure_zone_culling_with_far_lod")
	set_meta("render_distance_culling_end_metres", BUILDING_01_FAR_LOD_END)
	set_meta("render_distance_culling_margin_metres", 6.0)


func _create_structure_render_zone(parent: Node3D, zone_name: String) -> Node3D:
	var zone := Node3D.new()
	zone.name = zone_name
	zone.set_meta("render_zone_kind", "static_structure_section")
	parent.add_child(zone)
	return zone


func _add_exterior_wall_finish_x(
	parent: Node3D, prefix: String, start_x: float, wall_length: float, wall_z: float,
	trim_material: Material, frame_material: Material
) -> void:
	var outward_z := wall_z + signf(wall_z) * 0.19
	var centre_x := start_x + wall_length * 0.5
	_add_visual_box(parent, prefix + "BaseCourse", Vector3(wall_length, 0.42, 0.46),
		Vector3(centre_x, 0.21, outward_z), trim_material)
	_add_visual_box(parent, prefix + "UpperBelt", Vector3(wall_length, 0.20, 0.42),
		Vector3(centre_x, 5.76, outward_z), frame_material)
	_add_visual_box(parent, prefix + "CornerPierStart", Vector3(0.22, 5.55, 0.42),
		Vector3(start_x + 0.12, 2.83, outward_z), frame_material)
	_add_visual_box(parent, prefix + "CornerPierEnd", Vector3(0.22, 5.55, 0.42),
		Vector3(start_x + wall_length - 0.12, 2.83, outward_z), frame_material)


func _add_exterior_wall_finish_z(
	parent: Node3D, prefix: String, start_z: float, wall_length: float, wall_x: float,
	trim_material: Material, frame_material: Material
) -> void:
	var outward_x := wall_x + signf(wall_x) * 0.19
	var centre_z := start_z + wall_length * 0.5
	_add_visual_box(parent, prefix + "BaseCourse", Vector3(0.46, 0.42, wall_length),
		Vector3(outward_x, 0.21, centre_z), trim_material)
	_add_visual_box(parent, prefix + "UpperBelt", Vector3(0.42, 0.20, wall_length),
		Vector3(outward_x, 5.76, centre_z), frame_material)
	_add_visual_box(parent, prefix + "CornerPierStart", Vector3(0.42, 5.55, 0.22),
		Vector3(outward_x, 2.83, start_z + 0.12), frame_material)
	_add_visual_box(parent, prefix + "CornerPierEnd", Vector3(0.42, 5.55, 0.22),
		Vector3(outward_x, 2.83, start_z + wall_length - 0.12), frame_material)


func _build_structure_far_lod(building: Node3D, wall_material: Material, glass_material: Material) -> void:
	var wall_box := BoxMesh.new()
	wall_box.size = Vector3(BUILDING_01_WIDTH, BUILDING_01_WALL_HEIGHT, BUILDING_01_DEPTH)
	var roof_box := BoxMesh.new()
	roof_box.size = Vector3(BUILDING_01_WIDTH + 0.6, 0.32, BUILDING_01_DEPTH + 0.6)
	var wall_tool := SurfaceTool.new()
	wall_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	wall_tool.append_from(wall_box, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, BUILDING_01_WALL_HEIGHT * 0.5, 0.0)))
	wall_tool.append_from(roof_box, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, BUILDING_01_WALL_HEIGHT + 0.12, 0.0)))
	wall_tool.generate_normals()
	wall_tool.index()
	var far_mesh := wall_tool.commit()
	far_mesh.surface_set_material(0, wall_material)

	var far_glass_box_x := BoxMesh.new()
	far_glass_box_x.size = Vector3(BUILDING_01_WINDOW_WIDTH - 0.24, BUILDING_01_WINDOW_HEIGHT - 0.2, 0.06)
	var far_glass_box_z := BoxMesh.new()
	far_glass_box_z.size = Vector3(0.06, BUILDING_01_WINDOW_HEIGHT - 0.2, BUILDING_01_WINDOW_WIDTH - 0.24)
	var glass_tool := SurfaceTool.new()
	glass_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for window_x in [-20.0, -12.0, -4.0, 4.0, 12.0, 20.0]:
		var glass_y := BUILDING_01_WINDOW_BOTTOM + BUILDING_01_WINDOW_HEIGHT * 0.5
		glass_tool.append_from(far_glass_box_x, 0, Transform3D(Basis.IDENTITY, Vector3(window_x, glass_y, -BUILDING_01_DEPTH * 0.5 - 0.04)))
		glass_tool.append_from(far_glass_box_x, 0, Transform3D(Basis.IDENTITY, Vector3(window_x, glass_y, BUILDING_01_DEPTH * 0.5 + 0.04)))
	for window_z in [-12.0, -4.0, 4.0, 12.0]:
		var glass_y := BUILDING_01_WINDOW_BOTTOM + BUILDING_01_WINDOW_HEIGHT * 0.5
		glass_tool.append_from(far_glass_box_z, 0, Transform3D(Basis.IDENTITY, Vector3(-BUILDING_01_WIDTH * 0.5 - 0.04, glass_y, window_z)))
		glass_tool.append_from(far_glass_box_z, 0, Transform3D(Basis.IDENTITY, Vector3(BUILDING_01_WIDTH * 0.5 + 0.04, glass_y, window_z)))
	glass_tool.generate_normals()
	glass_tool.index()
	var glass_surface_index := far_mesh.get_surface_count()
	far_mesh = glass_tool.commit(far_mesh)
	far_mesh.surface_set_material(glass_surface_index, glass_material)

	var far_lod := MeshInstance3D.new()
	far_lod.name = "StructureFarLOD"
	far_lod.mesh = far_mesh
	far_lod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far_lod.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	far_lod.visibility_range_begin = BUILDING_01_NEAR_DETAIL_END
	far_lod.visibility_range_begin_margin = 4.0
	far_lod.visibility_range_end = BUILDING_01_FAR_LOD_END
	far_lod.visibility_range_end_margin = 6.0
	far_lod.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	far_lod.set_meta("detail_tier", "low_polygon_distant_shell_with_simplified_glazing")
	far_lod.set_meta("render_focus_center_local", Vector3(0.0, 3.0, 0.0))
	far_lod.set_meta("render_focus_radius", 34.0)
	far_lod.add_to_group("security_building_render_zones")
	building.add_child(far_lod)
	building.set_meta("structure_far_lod_present", true)
	building.set_meta("structure_far_lod_surface_count", far_mesh.get_surface_count())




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
	_add_visual_box(parent, prefix + "FrameMullion", Vector3(0.08, BUILDING_01_WINDOW_HEIGHT - 0.08, 0.20),
		Vector3(center_x, y_center, wall_z), frame)
	var outward_z := wall_z + signf(wall_z) * 0.20
	_add_visual_box(parent, prefix + "Sunshade", Vector3(BUILDING_01_WINDOW_WIDTH + 0.34, 0.14, 0.62),
		Vector3(center_x, BUILDING_01_WINDOW_BOTTOM + BUILDING_01_WINDOW_HEIGHT + 0.18, outward_z), frame)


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
	_add_visual_box(parent, prefix + "FrameMullion", Vector3(0.20, BUILDING_01_WINDOW_HEIGHT - 0.08, 0.08),
		Vector3(wall_x, y_center, center_z), frame)
	var outward_x := wall_x + signf(wall_x) * 0.20
	_add_visual_box(parent, prefix + "Sunshade", Vector3(0.62, 0.14, BUILDING_01_WINDOW_WIDTH + 0.34),
		Vector3(outward_x, BUILDING_01_WINDOW_BOTTOM + BUILDING_01_WINDOW_HEIGHT + 0.18, center_z), frame)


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
			var leaf_width := opening_width * 0.5 + 0.02
			_add_operable_door(parent, wall_name + "DoorWest" + str(opening_index),
				Vector3(left_edge, 0.0, wall_z), Vector3(leaf_width, BUILDING_01_INTERNAL_DOOR_HEIGHT, 0.12),
				Vector3(leaf_width * 0.5, BUILDING_01_INTERNAL_DOOR_HEIGHT * 0.5, 0.0),
				0.0, -PI * 0.5, true, door_material, group_name, opening_width)
			_add_operable_door(parent, wall_name + "DoorEast" + str(opening_index),
				Vector3(right_edge, 0.0, wall_z), Vector3(leaf_width, BUILDING_01_INTERNAL_DOOR_HEIGHT, 0.12),
				Vector3(-leaf_width * 0.5, BUILDING_01_INTERNAL_DOOR_HEIGHT * 0.5, 0.0),
				0.0, PI * 0.5, true, door_material, group_name, opening_width)
		else:
			var leaf_width := opening_width + 0.04
			_add_operable_door(parent, wall_name + "Door" + str(opening_index),
				Vector3(left_edge - 0.02, 0.0, wall_z), Vector3(leaf_width, BUILDING_01_INTERNAL_DOOR_HEIGHT, 0.12),
				Vector3(leaf_width * 0.5, BUILDING_01_INTERNAL_DOOR_HEIGHT * 0.5, 0.0),
				0.0, -PI * 0.5, true, door_material, group_name, opening_width)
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
	var leaf_width := opening_width + 0.04
	_add_operable_door(parent, wall_name + "Door",
		Vector3(wall_x, 0.0, left_edge - 0.02), Vector3(0.12, BUILDING_01_INTERNAL_DOOR_HEIGHT, leaf_width),
		Vector3(0.0, BUILDING_01_INTERNAL_DOOR_HEIGHT * 0.5, leaf_width * 0.5),
		0.0, PI * 0.5, true, door_material, wall_name, opening_width)
	if right_edge < end_z:
		_add_static_box(parent, wall_name + "SectionB", Vector3(wall_thickness, wall_height, end_z - right_edge),
			Vector3(wall_x, wall_height * 0.5, (right_edge + end_z) * 0.5), wall_material)


func _add_operable_door(
	parent: Node3D, node_name: String, hinge_position: Vector3,
	panel_dimensions: Vector3, panel_center: Vector3,
	closed_rotation_y: float, open_rotation_y: float, start_open: bool, material: Material,
	door_group: String = "",
	clear_opening_width: float = 0.0
) -> AnimatableBody3D:
	var door := AnimatableBody3D.new()
	door.name = node_name
	door.position = hinge_position
	door.sync_to_physics = true
	door.collision_layer = 0 if start_open else 1
	door.collision_mask = 0 if start_open else 1
	door.rotation.y = open_rotation_y if start_open else closed_rotation_y
	door.set_meta("is_open", start_open)
	door.set_meta("closed_rotation_y", closed_rotation_y)
	door.set_meta("open_rotation_y", open_rotation_y)
	door.set_meta("door_id", node_name)
	door.set_meta("door_group", door_group if not door_group.is_empty() else node_name)
	door.set_meta("closed_leaf_width_metres", maxf(panel_dimensions.x, panel_dimensions.z))
	door.set_meta("clear_opening_width_metres", clear_opening_width)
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
	collision.disabled = start_open
	door.add_child(collision)
	door.set_meta("collision_active", not start_open)
	parent.add_child(door)
	operable_doors.append(door)
	return door


func _build_building_roof(parent: Node3D) -> void:
	building_roof = Node3D.new()
	building_roof.name = "RoofAssembly"
	building_roof.set_meta("roof_type", "flat_roof_with_perimeter_parapet")
	building_roof.set_meta("roof_height_metres", BUILDING_01_WALL_HEIGHT)
	parent.add_child(building_roof)
	var roof_material := FurnishingsScript.create_roof_soffit_material()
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


func _add_visual_box(parent: Node3D, node_name: String, dimensions: Vector3, local_position: Vector3, material: Material) -> Node3D:
	return _append_structure_box(parent, node_name, dimensions, local_position, material, false)


func _add_static_box(parent: Node3D, node_name: String, dimensions: Vector3, local_position: Vector3, material: Material) -> Node3D:
	return _append_structure_box(parent, node_name, dimensions, local_position, material, true)


func _append_structure_box(
	parent: Node3D,
	node_name: String,
	dimensions: Vector3,
	local_position: Vector3,
	material: Material,
	collidable: bool
) -> Node3D:
	if structure_unit_box == null or structure_collision_body == null:
		push_error("Structure geometry batch was not initialised before adding: " + node_name)
		return Node3D.new()

	var zone_key := str(parent.get_instance_id())
	var material_key := zone_key + "|" + str(material.get_instance_id())
	if not structure_visual_tools.has(material_key):
		var new_surface_tool := SurfaceTool.new()
		new_surface_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		structure_visual_tools[material_key] = new_surface_tool
		structure_visual_materials[material_key] = material
		structure_visual_zone_parents[zone_key] = parent

	var parent_to_building := structure_collision_body.global_transform.affine_inverse() * parent.global_transform
	var box_transform := parent_to_building * Transform3D(Basis.IDENTITY.scaled(dimensions), local_position)
	var visual_tool := structure_visual_tools[material_key] as SurfaceTool
	visual_tool.append_from(structure_unit_box, 0, box_transform)
	if collidable:
		structure_collision_tool.append_from(structure_unit_box, 0, box_transform)

	var marker := Node3D.new()
	marker.name = node_name
	marker.position = local_position
	marker.set_meta("dimensions_metres", dimensions)
	marker.set_meta("material", material)
	marker.set_meta("collidable", collidable)
	parent.add_child(marker)
	return marker


func _finalize_structure_geometry(building: Node3D) -> void:
	var meshes_by_zone: Dictionary = {}
	for batch_key_value in structure_visual_tools.keys():
		var batch_key := str(batch_key_value)
		var separator_index := batch_key.find("|")
		if separator_index < 0:
			push_error("Invalid structure render batch key: " + batch_key)
			continue
		var zone_key := batch_key.substr(0, separator_index)
		var visual_tool := structure_visual_tools[batch_key] as SurfaceTool
		visual_tool.generate_normals()
		visual_tool.index()
		var combined_mesh := meshes_by_zone.get(zone_key, ArrayMesh.new()) as ArrayMesh
		var previous_surface_count := combined_mesh.get_surface_count()
		combined_mesh = visual_tool.commit(combined_mesh)
		if combined_mesh.get_surface_count() > previous_surface_count:
			combined_mesh.surface_set_material(previous_surface_count, structure_visual_materials[batch_key])
		meshes_by_zone[zone_key] = combined_mesh

	var total_surface_count := 0
	var batch_index := 0
	for zone_key_value in meshes_by_zone.keys():
		var zone_key := str(zone_key_value)
		var zone_parent := structure_visual_zone_parents.get(zone_key) as Node3D
		var zone_mesh := meshes_by_zone[zone_key] as ArrayMesh
		if zone_parent == null or zone_mesh == null or zone_mesh.get_surface_count() == 0:
			push_error("A static structure render zone produced no combined mesh: " + zone_key)
			continue

		var structure_visual := MeshInstance3D.new()
		structure_visual.name = "StructureVisualBatch" if batch_index == 0 else "StructureVisualBatch_" + zone_parent.name
		structure_visual.mesh = zone_mesh
		structure_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		structure_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		structure_visual.visibility_range_end = BUILDING_01_NEAR_DETAIL_END
		structure_visual.visibility_range_end_margin = 4.0
		structure_visual.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		structure_visual.set_meta("material_batched_static_geometry", true)
		structure_visual.set_meta("render_zone_name", zone_parent.name)
		structure_visual.add_to_group("security_building_structure_batches")
		zone_parent.add_child(structure_visual)

		var zone_bounds := zone_mesh.get_aabb()
		zone_parent.set_meta("render_focus_center_local", zone_bounds.get_center())
		zone_parent.set_meta("render_focus_radius", maxf(zone_bounds.size.length() * 0.5, 1.0))
		zone_parent.set_meta("render_distance_culling_end_metres", BUILDING_01_NEAR_DETAIL_END)
		zone_parent.set_meta("render_distance_culling_margin_metres", 4.0)
		zone_parent.add_to_group("security_building_render_zones")
		total_surface_count += zone_mesh.get_surface_count()
		batch_index += 1

	structure_collision_tool.generate_normals()
	structure_collision_tool.index()
	var collision_mesh := structure_collision_tool.commit()
	var collision_shape := collision_mesh.create_trimesh_shape() if collision_mesh != null else null
	if collision_shape != null:
		var collision_instance := CollisionShape3D.new()
		collision_instance.name = "StructureCollisionShape"
		collision_instance.shape = collision_shape
		structure_collision_body.add_child(collision_instance)
	structure_collision_body.set_meta("triangle_mesh_collision", true)
	structure_collision_body.set_meta("collision_shape_count", structure_collision_body.get_child_count())
	building.set_meta("structure_visual_batch_count", batch_index)
	building.set_meta("structure_render_zone_count", batch_index)
	building.set_meta("structure_visual_surface_count", total_surface_count)
	building.set_meta("structure_collision_shape_count", structure_collision_body.get_child_count())


func _set_door_open(door: AnimatableBody3D, should_open: bool) -> void:
	if not is_instance_valid(door) or bool(door.get_meta("is_open", false)) == should_open:
		return
	var collision := door.find_child(door.name + "Collision", true, false) as CollisionShape3D
	if should_open:
		# Open leaves remain visible but do not occupy the walkable doorway.
		door.collision_layer = 0
		door.collision_mask = 0
		if collision != null:
			collision.set_deferred("disabled", true)
	else:
		# The leaf is kept out of physics while moving, then restored when shut.
		door.collision_layer = 0
		door.collision_mask = 0
	var target_rotation := float(door.get_meta("open_rotation_y")) if should_open else float(door.get_meta("closed_rotation_y"))
	var tween := create_tween()
	tween.tween_property(door, "rotation:y", target_rotation, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not should_open:
		tween.tween_callback(func() -> void:
			if is_instance_valid(door):
				door.collision_layer = 1
				door.collision_mask = 1
			if is_instance_valid(collision):
				collision.set_deferred("disabled", false)
				door.set_meta("collision_active", true)
		)
	else:
		door.set_meta("collision_active", false)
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
	if is_instance_valid(player):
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
	player_camera.far = 105.0
	player_camera.cull_mask = 1
	player_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(player_camera)
	player_camera.make_current()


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

	door_control_button = _make_ui_button("OPEN DOOR", Vector2(-178.0, -88.0), Vector2(160.0, 48.0))
	door_control_button.name = "DoorOpenCloseButton"
	door_control_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	door_control_button.visible = false
	door_control_button.pressed.connect(_toggle_nearest_door)
	root.add_child(door_control_button)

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


func _get_move_input() -> Vector2:
	if is_instance_valid(movement_joystick):
		var value: Variant = movement_joystick.call("get_value")
		if value is Vector2 and value != Vector2.ZERO:
			return value
	return Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return

	var move_input := _get_move_input()
	var sprinting := (sprint_requested or Input.is_key_pressed(KEY_SHIFT)) and move_input.length_squared() > 0.0
	var target_horizontal_velocity := _calculate_move_velocity(move_input, sprinting)
	var current_horizontal_velocity := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var movement_acceleration := DECELERATION
	if target_horizontal_velocity.length_squared() > 0.000001:
		movement_acceleration = RUN_ACCELERATION if sprinting else WALK_ACCELERATION
	var smoothed_horizontal_velocity := current_horizontal_velocity.move_toward(
		target_horizontal_velocity,
		movement_acceleration * delta
	)
	player.velocity.x = smoothed_horizontal_velocity.x
	player.velocity.z = smoothed_horizontal_velocity.z
	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	elif player.velocity.y < 0.0:
		player.velocity.y = -0.2
	player.move_and_slide()
	player.global_position.x = clampf(player.global_position.x, -MAP_HALF_WIDTH + 1.0, MAP_HALF_WIDTH - 1.0)
	player.global_position.z = clampf(player.global_position.z, -MAP_HALF_DEPTH + 1.0, MAP_HALF_DEPTH - 1.0)
	player.rotation.y = -camera_yaw


func _calculate_move_velocity(move_input: Vector2, sprinting: bool = false) -> Vector3:
	var input_strength := clampf(move_input.length(), 0.0, 1.0)
	if input_strength <= 0.0:
		return Vector3.ZERO

	var forward := Vector3(sin(camera_yaw), 0.0, -cos(camera_yaw))
	var right := Vector3(cos(camera_yaw), 0.0, sin(camera_yaw))
	var move_direction := right * move_input.x + forward * move_input.y
	if move_direction.length_squared() <= 0.000001:
		return Vector3.ZERO

	# Match the campus analog response exactly: precise low-speed control,
	# the same 2.5 m/s walk cap, and the same proportional sprint scaling.
	var walk_speed := input_strength * 4.0 if input_strength <= 0.25 else 1.0 + (input_strength - 0.25) * 2.0
	var movement_speed := walk_speed
	if sprinting:
		movement_speed *= RUN_SPEED / WALK_SPEED
	return move_direction.normalized() * movement_speed


func _process(delta: float) -> void:
	_update_door_interaction()
	_update_character_camera()
	render_focus_update_timer += delta
	if render_focus_update_timer >= 0.2:
		render_focus_update_timer = 0.0
		_update_render_focus()


func _cache_render_zones() -> void:
	cached_render_zones.clear()
	for zone_value in get_tree().get_nodes_in_group("security_building_render_zones"):
		var zone := zone_value as Node3D
		if zone == null:
			continue
		var has_mesh := zone is MeshInstance3D and (zone as MeshInstance3D).mesh != null
		var has_bounds := zone.has_meta("render_focus_radius") and zone.has_meta("render_focus_center_local")
		if has_mesh or has_bounds:
			cached_render_zones.append(zone)
	set_meta("render_focus_zone_total", cached_render_zones.size())
	set_meta("render_focus_mode", "camera_field_of_view_zone_culling_with_native_frustum_culling_and_distance_lod")


func _update_render_focus() -> void:
	if not is_instance_valid(player_camera):
		return
	var camera_position := player_camera.global_position
	var camera_forward := -player_camera.global_transform.basis.z.normalized()
	active_render_zone_count = 0
	for zone in cached_render_zones:
		if not is_instance_valid(zone):
			continue

		var zone_center: Vector3
		var zone_radius := 1.0
		if zone.has_meta("render_focus_center_local"):
			var centre_local: Vector3 = zone.get_meta("render_focus_center_local")
			zone_center = zone.to_global(centre_local)
			zone_radius = float(zone.get_meta("render_focus_radius", 1.0))
		elif zone is MeshInstance3D:
			var zone_mesh := zone as MeshInstance3D
			var zone_bounds := zone_mesh.get_aabb()
			zone_center = zone.to_global(zone_bounds.get_center())
			zone_radius = maxf(zone_bounds.size.length() * 0.5, 1.0)
		else:
			continue

		var offset := zone_center - camera_position
		var distance := offset.length()
		var direction := offset / maxf(distance, 0.001)
		var near_player_visible := distance <= 3.0 and camera_forward.dot(direction) > -0.15
		var angular_radius := asin(clampf(zone_radius / maxf(distance, 0.001), 0.0, 0.92))
		var expanded_half_fov := deg_to_rad(player_camera.fov * 0.5 + 8.0)
		var focus_angle := minf(PI, expanded_half_fov + angular_radius)
		var inside_view_cone := camera_forward.dot(direction) >= cos(focus_angle)
		# Very close zones may remain visible at the edge of view, but never behind the camera.
		zone.visible = near_player_visible or inside_view_cone
		if zone.visible:
			active_render_zone_count += 1
	set_meta("active_render_zone_count", active_render_zone_count)
	set_meta("render_focus_zone_total", cached_render_zones.size())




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
		_rotate_character_camera(event.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		mouse_look_active = event.pressed and event.position.x >= camera_start_x
	elif event is InputEventMouseMotion and mouse_look_active and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_rotate_character_camera(event.relative)


func _rotate_character_camera(relative_motion: Vector2) -> void:
	camera_yaw += relative_motion.x * LOOK_SENSITIVITY
	camera_pitch = clampf(camera_pitch + relative_motion.y * LOOK_SENSITIVITY * 0.72, -1.42, 1.25)


