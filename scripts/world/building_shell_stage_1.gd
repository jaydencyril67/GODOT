extends Node3D

const MINIMUM_FOOTPRINT_METRES := 5.0
const WALL_HEIGHT_METRES := 3.6
const WALL_THICKNESS_METRES := 0.24
const PARTITION_THICKNESS_METRES := 0.12
const FLOOR_RAISE_HEIGHT_METRES := 0.12
const FLOOR_ACCESS_RAMP_LENGTH_METRES := 1.2
const FLOOR_ACCESS_RAMP_THICKNESS_METRES := 0.06
const FLOOR_ACCESS_RAMP_WIDTH_EXTRA_METRES := 0.2
const BUILDING_FLOOR_VISIBILITY_RANGE_END_METRES := 180.0
# Each source map is authored as a multi-tile layout. These repeat extents
# keep each visible tile close to a real-world architectural tile size.
const FLOOR_TILE_REPEAT_SIZES_METRES: Array[Vector2] = [
	Vector2(1.5, 1.5), # Tile 1: three-across hex pattern, about 0.5 m per hex.
	Vector2(1.8, 1.8), # Tile 2: 3 x 3 square pattern, about 0.6 m per tile.
	Vector2(1.8, 1.4)  # Tile 3: staggered brick pattern, about 0.6 x 0.2 m.
]
const FLOOR_DESIGN_NAMES: Array[String] = ["Floor 1", "Floor 2", "Floor 3"]
const FLOOR_TILE_MATERIALS: Array[StandardMaterial3D] = [
	preload("res://scenes/world/building_floor_tile_1_material.tres"),
	preload("res://scenes/world/building_floor_tile_2_material.tres"),
	preload("res://scenes/world/building_floor_tile_3_material.tres")
]
const DOOR_WIDTH_METRES := 1.5
const DOOR_HEIGHT_METRES := 2.1
const DOOR_EDGE_CLEARANCE_METRES := 0.4
const WINDOW_OPENING_WIDTH_METRES := 2.0
const WINDOW_OPENING_HEIGHT_METRES := 1.7
const WINDOW_SILL_HEIGHT_METRES := 1.0
const WINDOW_EDGE_CLEARANCE_METRES := 0.4
const WINDOW_DOOR_CLEARANCE_METRES := 0.24
const BUILDING_SHAPES: Array[String] = ["SQUARED", "CIRCULAR"]
const CIRCULAR_WALL_SEGMENT_COUNT := 64
const CIRCULAR_ENTRANCE_FIRST_SEGMENT := 11
const CIRCULAR_ENTRANCE_LAST_SEGMENT := 20
const CIRCULAR_EXIT_FIRST_SEGMENT := 43
const CIRCULAR_EXIT_LAST_SEGMENT := 52
const WALL_SEGMENT_SCENE: PackedScene = preload("res://scenes/world/building_wall_segment_step_1.tscn")
const GLASS_WINDOW_SCENE: PackedScene = preload("res://scenes/world/building_glass_window.tscn")
const BUILDING_DOOR_SCENE: PackedScene = preload("res://scenes/world/building_door.tscn")
const ROOM_LAYOUT_CALCULATOR := preload("res://scripts/world/building_room_layout.gd")
const BUILDING_WALL_BASE_MATERIAL: StandardMaterial3D = preload("res://scenes/world/building_wall_concrete_material.tres")
const BUILDING_WALL_COLOR_SHADER: Shader = preload("res://scenes/world/building_wall_color.gdshader")

@onready var _squared_walls: Node3D = $SquaredWalls
@onready var _circular_wall_segments: Node3D = $CircularWallSegments
@onready var _north_wall: Node3D = $SquaredWalls/NorthWall
@onready var _south_wall: Node3D = $SquaredWalls/SouthWall
@onready var _east_wall: Node3D = $SquaredWalls/EastWall
@onready var _west_wall: Node3D = $SquaredWalls/WestWall
@onready var _generated_floors: Node3D = $GeneratedFloors
@onready var _generated_exterior_walls: Node3D = $GeneratedExteriorWalls
@onready var _generated_exterior_details: Node3D = $GeneratedExteriorDetails
@onready var _generated_windows: Node3D = $GeneratedWindows
@onready var _generated_doors: Node3D = $GeneratedDoors
@onready var _generated_floor_access: Node3D = $GeneratedFloorAccess
@onready var _floor_template: Node3D = $FloorTemplates/FloorTemplate
@onready var _floor_access_ramp_template: Node3D = $FloorTemplates/FloorAccessRampTemplate

var _selected_door_design := "WOOD"
var _selected_door_type := "SWING"


func configure_dimensions(
	width_metres: float,
	depth_metres: float,
	building_shape: String = "SQUARED",
	room_plan: Dictionary = {},
	floor_count: int = 1,
	floor_design_index: int = 0,
	door_design: String = "WOOD",
	door_type: String = "SWING",
	building_color_mode: String = "PLAIN",
	building_primary_color: Color = Color("#D8D1C4"),
	building_secondary_color: Color = Color("#657E9B")
) -> bool:
	if width_metres < MINIMUM_FOOTPRINT_METRES or depth_metres < MINIMUM_FOOTPRINT_METRES:
		return false

	var selected_shape := building_shape.strip_edges().to_upper()
	var selected_floor_design_index := clampi(floor_design_index, 0, FLOOR_TILE_MATERIALS.size() - 1)
	var normalized_door_design := door_design.strip_edges().to_upper()
	var normalized_door_type := door_type.strip_edges().to_upper()
	var normalized_building_color_mode := building_color_mode.strip_edges().to_upper()
	if normalized_building_color_mode not in ["PLAIN", "GRADIENT"]:
		push_warning("[BuildingShell] Unsupported building color mode: " + building_color_mode)
		return false
	if normalized_door_design not in ["WOOD", "METAL", "GLASS"] or normalized_door_type not in ["SWING", "SLIDE"]:
		push_warning("[BuildingShell] Unsupported door design or opening type: %s / %s" % [door_design, door_type])
		return false
	_selected_door_design = normalized_door_design
	_selected_door_type = normalized_door_type
	if not BUILDING_SHAPES.has(selected_shape):
		push_warning("[BuildingShell] Unsupported building shape: " + building_shape)
		return false

	_clear_generated_geometry()
	if selected_shape == "SQUARED":
		_configure_squared_walls(width_metres, depth_metres)
	else:
		if not _configure_circular_wall_segments(width_metres, depth_metres):
			return false

	_squared_walls.visible = selected_shape == "SQUARED"
	_circular_wall_segments.visible = selected_shape == "CIRCULAR"

	if room_plan.is_empty():
		room_plan = ROOM_LAYOUT_CALCULATOR.build_plan(
			width_metres,
			depth_metres,
			"NO CORRIDOR",
			1,
			selected_shape
		)
	if int(room_plan.get("room_count", 0)) <= 0:
		push_warning("[BuildingShell] The approved room plan contains no valid rooms.")
		return false

	# Keep an untouched wall source for every upper storey. Ground-floor doors
	# and windows must never become inherited holes in the next storey's shell.
	var wall_source: Node3D = _squared_walls if selected_shape == "SQUARED" else _circular_wall_segments
	var upper_storey_wall_template := wall_source.duplicate() as Node3D
	if upper_storey_wall_template == null:
		push_error("[BuildingShell] Could not create the clean upper-storey wall template.")
		return false

	# Build floor partitions first so the exterior shell can place any additional
	# room doors on a different wall section instead of doubling up a shared wall.
	_build_floor_plans(width_metres, depth_metres, selected_shape, room_plan, clampi(floor_count, 1, 30), selected_floor_design_index)
	_build_ground_floor_entrance(width_metres, depth_metres, selected_shape, room_plan)
	for floor_index in range(1, clampi(floor_count, 1, 30)):
		_build_upper_storey_exterior(
			upper_storey_wall_template,
			width_metres,
			depth_metres,
			selected_shape,
			float(floor_index) * WALL_HEIGHT_METRES,
			room_plan
		)
	upper_storey_wall_template.free()

	# Apply collision state only after doorway and window cuts have hidden their
	# source wall segments. This final deferred sync must win over no earlier
	# "visible wall" updates, so invisible source walls remain non-collidable.
	_set_wall_collision_enabled(_squared_walls, selected_shape == "SQUARED")
	_set_wall_collision_enabled(_circular_wall_segments, selected_shape == "CIRCULAR")

	set_meta("building_width_metres", width_metres)
	set_meta("building_depth_metres", depth_metres)
	set_meta("building_shape", selected_shape)
	set_meta("wall_height_metres", WALL_HEIGHT_METRES)
	set_meta("wall_thickness_metres", WALL_THICKNESS_METRES)
	set_meta("door_opening_width_metres", DOOR_WIDTH_METRES)
	set_meta("building_door_design", _selected_door_design)
	set_meta("building_door_type", _selected_door_type)
	set_meta("building_door_count", _generated_doors.get_child_count())
	set_meta("building_door_geometry", "authored_two_leaf_panelled_geometry_with_physics_synced_motion")
	set_meta("window_opening_width_metres", WINDOW_OPENING_WIDTH_METRES)
	set_meta("window_opening_height_metres", WINDOW_OPENING_HEIGHT_METRES)
	set_meta("window_design", "dark_charcoal_aluminium_two_panel_sliding_tinted_glass")
	set_meta("window_interaction", "camera_aimed_open_close_with_nearest_side_panel_selection")
	set_meta("wall_segment_count", 4 if selected_shape == "SQUARED" else _circular_wall_segments.get_child_count())
	set_meta("floor_count", clampi(floor_count, 1, 30))
	set_meta("floor_design_index", selected_floor_design_index)
	set_meta("floor_design", FLOOR_DESIGN_NAMES[selected_floor_design_index])
	set_meta("floor_raise_height_metres", FLOOR_RAISE_HEIGHT_METRES)
	set_meta("rooms_per_floor", int(room_plan.get("room_count", 0)))
	set_meta("maximum_rooms_per_floor", int(room_plan.get("max_rooms", 0)))
	set_meta("minimum_room_dimensions_metres", ROOM_LAYOUT_CALCULATOR.MINIMUM_ROOM_SIZE)
	set_meta("internal_layout", str(room_plan.get("layout_type", "NO CORRIDOR")))
	set_meta("corridor_layout", str(room_plan.get("corridor_layout", "")))
	set_meta("corridor_width_metres", float(room_plan.get("corridor_width", 0.0)))
	set_meta("construction_stage", 2)
	set_meta(
		"building_shell_type",
		"squared_exterior_with_generated_floor_plans" if selected_shape == "SQUARED" else "elliptical_exterior_with_generated_floor_plans"
	)
	if not apply_building_color_settings(normalized_building_color_mode, building_primary_color, building_secondary_color):
		return false
	return true


func apply_building_color_settings(mode: String, primary_color: Color, secondary_color: Color) -> bool:
	var normalized_mode := mode.strip_edges().to_upper()
	if normalized_mode not in ["PLAIN", "GRADIENT"]:
		push_warning("[BuildingShell] Unsupported building color mode: " + mode)
		return false

	# Every authored and cutaway wall segment keeps the same concrete PBR maps.
	# A per-building override changes only its tint, and the gradient shader is
	# shared by all wall pieces so its transition never restarts at a doorway.
	var wall_geometry_nodes := find_children("WallGeometry", "MeshInstance3D", true, false)
	if wall_geometry_nodes.is_empty():
		push_warning("[BuildingShell] No wall geometry was found for the selected building color.")
		return false

	var selected_material: Material
	if normalized_mode == "PLAIN":
		var tinted_material := BUILDING_WALL_BASE_MATERIAL.duplicate() as StandardMaterial3D
		if tinted_material == null:
			push_error("[BuildingShell] Could not duplicate the authored concrete PBR wall material.")
			return false
		tinted_material.albedo_color = Color(primary_color.r, primary_color.g, primary_color.b, 1.0)
		selected_material = tinted_material
	else:
		var gradient_material := ShaderMaterial.new()
		gradient_material.shader = BUILDING_WALL_COLOR_SHADER
		gradient_material.set_shader_parameter("base_color_texture", BUILDING_WALL_BASE_MATERIAL.albedo_texture)
		gradient_material.set_shader_parameter("normal_texture", BUILDING_WALL_BASE_MATERIAL.normal_texture)
		gradient_material.set_shader_parameter("roughness_texture", BUILDING_WALL_BASE_MATERIAL.roughness_texture)
		gradient_material.set_shader_parameter("ao_texture", BUILDING_WALL_BASE_MATERIAL.ao_texture)
		gradient_material.set_shader_parameter("primary_color", Color(primary_color.r, primary_color.g, primary_color.b, 1.0))
		gradient_material.set_shader_parameter("secondary_color", Color(secondary_color.r, secondary_color.g, secondary_color.b, 1.0))
		gradient_material.set_shader_parameter("gradient_origin", global_position)
		gradient_material.set_shader_parameter("gradient_axis", global_basis.x.normalized())
		gradient_material.set_shader_parameter("gradient_extent", maxf(float(get_meta("building_width_metres", MINIMUM_FOOTPRINT_METRES)), MINIMUM_FOOTPRINT_METRES))
		gradient_material.set_shader_parameter("texture_scale", BUILDING_WALL_BASE_MATERIAL.uv1_scale.x)
		gradient_material.set_shader_parameter("normal_strength", BUILDING_WALL_BASE_MATERIAL.normal_scale)
		gradient_material.set_shader_parameter("base_roughness", BUILDING_WALL_BASE_MATERIAL.roughness)
		selected_material = gradient_material

	for wall_node in wall_geometry_nodes:
		var wall_geometry := wall_node as MeshInstance3D
		if wall_geometry != null:
			wall_geometry.material_override = selected_material

	set_meta("building_color_mode", normalized_mode)
	set_meta("building_color_primary", Color(primary_color.r, primary_color.g, primary_color.b, 1.0))
	set_meta("building_color_secondary", Color(secondary_color.r, secondary_color.g, secondary_color.b, 1.0))
	set_meta("building_color_gradient_direction", "HORIZONTAL_LEFT_TO_RIGHT" if normalized_mode == "GRADIENT" else "NONE")
	set_meta("building_color_wall_mesh_count", wall_geometry_nodes.size())
	return true


func _clear_generated_geometry() -> void:
	for container in [_generated_floors, _generated_exterior_walls, _generated_exterior_details, _generated_windows, _generated_doors, _generated_floor_access]:
		for child in container.get_children():
			container.remove_child(child)
			child.free()
	_generated_exterior_details.set_meta("window_opening_geometry_count", 0)
	_generated_exterior_details.set_meta("window_opening_dimensions_metres", [])
	_generated_exterior_details.set_meta("door_opening_widths_metres", [])
	_generated_exterior_details.set_meta("door_opening_center_offsets_metres", [])
	_generated_exterior_details.set_meta("door_opening_wall_spans_metres", [])
	_generated_exterior_details.set_meta("window_opening_center_offsets_metres", [])
	_generated_exterior_details.set_meta("window_opening_wall_spans_metres", [])
	_generated_exterior_details.set_meta("window_opening_center_offsets_metres", [])
	_generated_exterior_details.set_meta("window_opening_wall_spans_metres", [])
	for wall in _squared_walls.get_children():
		wall.visible = true
		wall.set_meta("opening_replacement_piece_count", 0)
		var wall_collision := wall.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
		if wall_collision != null:
			wall_collision.disabled = false
	_circular_wall_segments.visible = false
	for segment in _circular_wall_segments.get_children():
		segment.visible = true
		var collision := segment.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
		if collision != null:
			collision.disabled = false


func _configure_squared_walls(width_metres: float, depth_metres: float) -> void:
	var side_wall_length := depth_metres - WALL_THICKNESS_METRES * 2.0
	_north_wall.position = Vector3(0.0, 0.0, -(depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5))
	_north_wall.rotation = Vector3.ZERO
	_north_wall.scale = Vector3(width_metres, 1.0, 1.0)
	_south_wall.position = Vector3(0.0, 0.0, depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5)
	_south_wall.rotation = Vector3.ZERO
	_south_wall.scale = Vector3(width_metres, 1.0, 1.0)
	_east_wall.position = Vector3(width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5, 0.0, 0.0)
	_east_wall.rotation = Vector3(0.0, PI * 0.5, 0.0)
	_east_wall.scale = Vector3(side_wall_length, 1.0, 1.0)
	_west_wall.position = Vector3(-(width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5), 0.0, 0.0)
	_west_wall.rotation = Vector3(0.0, PI * 0.5, 0.0)
	_west_wall.scale = Vector3(side_wall_length, 1.0, 1.0)


func _configure_circular_wall_segments(width_metres: float, depth_metres: float) -> bool:
	if _circular_wall_segments.get_child_count() != CIRCULAR_WALL_SEGMENT_COUNT:
		push_error("[BuildingShell] Circular wall scene must keep all 64 authored wall segments.")
		return false

	_circular_wall_segments.set_meta("circular_window_segment_indices", [])
	_circular_wall_segments.set_meta("circular_exterior_window_room_indices", [])
	_circular_wall_segments.set_meta("circular_exterior_window_room_count", 0)
	_circular_wall_segments.set_meta("circular_exterior_windows_generated", 0)
	_circular_wall_segments.set_meta("circular_exterior_segment_windows_generated", 0)
	_circular_wall_segments.set_meta("circular_portal_window_count", 0)
	_circular_wall_segments.set_meta("circular_entrance_replacement_piece_count", 0)
	_circular_wall_segments.set_meta("circular_exit_replacement_piece_count", 0)
	var radius_x := width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
	var radius_z := depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
	for index in range(CIRCULAR_WALL_SEGMENT_COUNT):
		var start_angle := TAU * float(index) / float(CIRCULAR_WALL_SEGMENT_COUNT)
		var end_angle := TAU * float(index + 1) / float(CIRCULAR_WALL_SEGMENT_COUNT)
		var start_point := Vector3(radius_x * cos(start_angle), 0.0, radius_z * sin(start_angle))
		var end_point := Vector3(radius_x * cos(end_angle), 0.0, radius_z * sin(end_angle))
		var chord := end_point - start_point
		if chord.length() <= 0.01:
			return false
		var segment := _circular_wall_segments.get_child(index) as Node3D
		if not is_instance_valid(segment):
			return false
		segment.position = (start_point + end_point) * 0.5
		segment.rotation = Vector3(0.0, atan2(-chord.z, chord.x), 0.0)
		segment.scale = Vector3(chord.length(), 1.0, 1.0)
		# Keep the source perimeter complete. Ground-floor portals are cut only
		# after the clean template has been duplicated for upper storeys.
		segment.visible = true
		var collision := segment.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
		if collision != null:
			collision.disabled = false
	return true


func _build_ground_floor_entrance(width_metres: float, depth_metres: float, selected_shape: String, room_plan: Dictionary) -> void:
	if selected_shape == "SQUARED":
		_build_squared_exterior_storey(_squared_walls, width_metres, depth_metres, 0.0, room_plan, true)
		set_meta("entrance_side", "SOUTH")
		set_meta("exit_side", "NORTH")
		set_meta("entrance_exit_openings_count", 2)
		_build_floor_access_ramps(depth_metres)
		return

	var rooms: Array = room_plan.get("rooms", [])
	var normalized_layout := ROOM_LAYOUT_CALCULATOR.normalize_layout_type(str(room_plan.get("layout_type", "NO CORRIDOR")))
	var entrance_room_index := _find_portal_room(rooms, true)
	var exit_room_index := _find_portal_room(rooms, false)
	var portal_window_room_indices: Array[int] = []
	var excluded_portal_room_indices: Array[int] = []
	if normalized_layout == "NO CORRIDOR":
		if entrance_room_index >= 0:
			excluded_portal_room_indices.append(entrance_room_index)
		if exit_room_index >= 0 and not excluded_portal_room_indices.has(exit_room_index):
			excluded_portal_room_indices.append(exit_room_index)
	else:
		if entrance_room_index >= 0:
			portal_window_room_indices.append(entrance_room_index)

	_build_circular_exterior_portal(
		_circular_wall_segments,
		width_metres,
		depth_metres,
		0.0,
		CIRCULAR_ENTRANCE_FIRST_SEGMENT,
		CIRCULAR_ENTRANCE_LAST_SEGMENT,
		"entrance",
		normalized_layout == "CORRIDOR" and entrance_room_index >= 0
	)
	var exit_room_needs_its_own_window := (
		normalized_layout == "CORRIDOR"
		and exit_room_index >= 0
		and exit_room_index != entrance_room_index
	)
	if exit_room_needs_its_own_window:
		portal_window_room_indices.append(exit_room_index)
	_build_circular_exterior_portal(
		_circular_wall_segments,
		width_metres,
		depth_metres,
		0.0,
		CIRCULAR_EXIT_FIRST_SEGMENT,
		CIRCULAR_EXIT_LAST_SEGMENT,
		"exit",
		exit_room_needs_its_own_window
	)
	_build_circular_exterior_windows(
		_circular_wall_segments,
		width_metres,
		depth_metres,
		0.0,
		room_plan,
		portal_window_room_indices,
		excluded_portal_room_indices,
		_get_additional_exterior_door_room_indices(0)
	)
	_build_floor_access_ramps(depth_metres)
	set_meta("entrance_side", "SOUTH")
	set_meta("exit_side", "NORTH")
	set_meta("entrance_exit_openings_count", 2)


func _build_floor_access_ramps(depth_metres: float) -> void:
	var ramp_angle := asin(FLOOR_RAISE_HEIGHT_METRES / FLOOR_ACCESS_RAMP_LENGTH_METRES)
	_add_floor_access_ramp("EntranceAccessRamp", "SOUTH", depth_metres, ramp_angle)
	_add_floor_access_ramp("ExitAccessRamp", "NORTH", depth_metres, ramp_angle)


func _add_floor_access_ramp(ramp_name: String, access_side: String, depth_metres: float, ramp_angle: float) -> void:
	var ramp := _floor_access_ramp_template.duplicate() as Node3D
	if ramp == null:
		push_error("[BuildingShell] The authored floor-access ramp template could not be duplicated.")
		return
	ramp.name = ramp_name
	ramp.visible = true
	ramp.scale = Vector3(
		DOOR_WIDTH_METRES + FLOOR_ACCESS_RAMP_WIDTH_EXTRA_METRES,
		FLOOR_ACCESS_RAMP_THICKNESS_METRES,
		FLOOR_ACCESS_RAMP_LENGTH_METRES
	)
	var outward_direction := 1.0 if access_side == "SOUTH" else -1.0
	var inner_face_z := outward_direction * (depth_metres * 0.5 - WALL_THICKNESS_METRES)
	ramp.position = Vector3(
		0.0,
		FLOOR_RAISE_HEIGHT_METRES * 0.5 - FLOOR_ACCESS_RAMP_THICKNESS_METRES * 0.5 * cos(ramp_angle),
		inner_face_z + outward_direction * FLOOR_ACCESS_RAMP_LENGTH_METRES * cos(ramp_angle) * 0.5
	)
	ramp.rotation.x = ramp_angle if access_side == "SOUTH" else -ramp_angle
	var ramp_collision := ramp.get_node_or_null("AccessRampCollisionBody/AccessRampCollisionShape") as CollisionShape3D
	if ramp_collision == null:
		ramp.free()
		push_error("[BuildingShell] The authored floor-access ramp has no collision shape.")
		return
	ramp_collision.disabled = false
	ramp.set_meta("access_side", access_side)
	ramp.set_meta("rise_metres", FLOOR_RAISE_HEIGHT_METRES)
	ramp.set_meta("ramp_length_metres", FLOOR_ACCESS_RAMP_LENGTH_METRES)
	var ramp_visual := ramp.get_node_or_null("RampGeometry") as MeshInstance3D
	_configure_floor_visual_rendering(ramp_visual)
	_generated_floor_access.add_child(ramp)


func _configure_floor_visual_rendering(mesh_instance: MeshInstance3D) -> void:
	if not is_instance_valid(mesh_instance) or mesh_instance.mesh == null:
		return
	# Keep each authored floor piece independently frustum-cullable, then stop
	# sending distant tile/base/corridor/ramp geometry to the renderer.
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mesh_instance.visibility_range_begin = 0.0
	mesh_instance.visibility_range_end = BUILDING_FLOOR_VISIBILITY_RANGE_END_METRES
	mesh_instance.set_meta("building_floor_visual", true)
	mesh_instance.set_meta("distance_cull_metres", BUILDING_FLOOR_VISIBILITY_RANGE_END_METRES)


func _get_floor_design_material(floor_design_index: int) -> StandardMaterial3D:
	return FLOOR_TILE_MATERIALS[clampi(floor_design_index, 0, FLOOR_TILE_MATERIALS.size() - 1)]


func _build_circular_exterior_portal(
	source_walls: Node3D,
	width_metres: float,
	depth_metres: float,
	floor_y: float,
	first_segment_index: int,
	last_segment_index: int,
	portal_name: String,
	include_window_transom: bool = false
) -> void:
	var radius_x := width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
	var radius_z := depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
	var start_angle := TAU * float(first_segment_index) / float(CIRCULAR_WALL_SEGMENT_COUNT)
	var end_angle := TAU * float(last_segment_index + 1) / float(CIRCULAR_WALL_SEGMENT_COUNT)
	var start_point := Vector2(radius_x * cos(start_angle), radius_z * sin(start_angle))
	var end_point := Vector2(radius_x * cos(end_angle), radius_z * sin(end_angle))
	var original_segments: Array[Node3D] = []
	for segment_index in range(first_segment_index, last_segment_index + 1):
		var segment := source_walls.get_child(segment_index) as Node3D
		if segment == null:
			continue
		segment.visible = true
		var collision := segment.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
		if collision != null:
			collision.set_deferred("disabled", false)
		original_segments.append(segment)

	var portal_length := start_point.distance_to(end_point)
	var portal_openings: Array[Dictionary] = [{
		"offset": portal_length * 0.5,
		"width": minf(DOOR_WIDTH_METRES, maxf(0.8, portal_length - DOOR_EDGE_CLEARANCE_METRES * 2.0)),
		"bottom": 0.0,
		"height": DOOR_HEIGHT_METRES
	}]
	if include_window_transom:
		var transom_size := minf(
			WINDOW_OPENING_WIDTH_METRES,
			WALL_HEIGHT_METRES - DOOR_HEIGHT_METRES - 0.12
		)
		portal_openings.append({
			"offset": portal_length * 0.5,
			"width": transom_size,
			"bottom": DOOR_HEIGHT_METRES + 0.06,
			"height": transom_size,
			"is_glass_window": true
		})
	var replacement_start_count := _generated_exterior_details.get_child_count()
	_add_wall_with_openings(
		_generated_exterior_details,
		start_point,
		end_point,
		floor_y,
		WALL_THICKNESS_METRES,
		portal_openings
	)
	var replacement_piece_count := _generated_exterior_details.get_child_count() - replacement_start_count
	source_walls.set_meta("circular_" + portal_name + "_replacement_piece_count", replacement_piece_count)
	source_walls.set_meta(portal_name + "_replacement_piece_count", replacement_piece_count)
	if replacement_piece_count <= 0:
		return
	for segment in original_segments:
		segment.visible = false
		var collision := segment.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
		if collision != null:
			collision.set_deferred("disabled", true)


func _build_upper_storey_exterior(
	source_template: Node3D,
	width_metres: float,
	depth_metres: float,
	selected_shape: String,
	floor_y: float,
	room_plan: Dictionary
) -> void:
	var upper_walls := source_template.duplicate() as Node3D
	if upper_walls == null:
		push_error("[BuildingShell] Could not duplicate the clean upper-storey wall template.")
		return
	upper_walls.name = "ExteriorWalls_Storey_%02d" % int(round(floor_y / WALL_HEIGHT_METRES) + 1)
	upper_walls.position.y = floor_y
	upper_walls.visible = true
	_generated_exterior_walls.add_child(upper_walls)

	if selected_shape == "SQUARED":
		# Entrance and exit are ground-floor portals only. Upper storeys keep
		# a complete perimeter and receive only their room windows.
		_build_squared_exterior_storey(upper_walls, width_metres, depth_metres, floor_y, room_plan, false)
	else:
		var floor_index := int(round(floor_y / WALL_HEIGHT_METRES))
		_build_circular_exterior_windows(
			upper_walls,
			width_metres,
			depth_metres,
			floor_y,
			room_plan,
			[],
			[],
			_get_additional_exterior_door_room_indices(floor_index)
		)


func _get_additional_exterior_door_edges(floor_index: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var floor_root := _generated_floors.get_node_or_null("FloorPlan_%02d" % (floor_index + 1)) as Node3D
	if floor_root == null:
		return result
	var partitions := floor_root.get_node_or_null("RoomPartitions") as Node3D
	if partitions == null:
		return result
	var stored_edges: Array = partitions.get_meta("room_additional_exterior_door_edges", [])
	for edge_value in stored_edges:
		if edge_value is Dictionary:
			result.append(edge_value)
	return result


func _get_additional_exterior_door_room_indices(floor_index: int) -> Array[int]:
	var result: Array[int] = []
	for edge in _get_additional_exterior_door_edges(floor_index):
		var room_index := int(edge.get("room_index", -1))
		if room_index >= 0:
			result.append(room_index)
	return result


func _build_floor_plans(width_metres: float, depth_metres: float, selected_shape: String, room_plan: Dictionary, floor_count: int, floor_design_index: int) -> void:
	var interior_width := width_metres - WALL_THICKNESS_METRES * 2.0
	var interior_depth := depth_metres - WALL_THICKNESS_METRES * 2.0
	var selected_tile_repeat_size: Vector2 = FLOOR_TILE_REPEAT_SIZES_METRES[
		clampi(floor_design_index, 0, FLOOR_TILE_REPEAT_SIZES_METRES.size() - 1)
	]
	for floor_index in range(floor_count):
		var floor_root := _floor_template.duplicate() as Node3D
		floor_root.name = "FloorPlan_%02d" % (floor_index + 1)
		floor_root.visible = true
		floor_root.position.y = float(floor_index) * WALL_HEIGHT_METRES
		_generated_floors.add_child(floor_root)

		var square_base := floor_root.get_node("FloorBaseSquare") as MeshInstance3D
		var circular_base := floor_root.get_node("FloorBaseCircular") as MeshInstance3D
		var square_surface := floor_root.get_node("FloorSurfaceSquare") as MeshInstance3D
		var circular_surface := floor_root.get_node("FloorSurfaceCircular") as MeshInstance3D
		for floor_visual in [square_base, circular_base, square_surface, circular_surface]:
			_configure_floor_visual_rendering(floor_visual)
		var floor_size := Vector3(interior_width, 1.0, interior_depth)
		var floor_material := _get_floor_design_material(floor_design_index).duplicate() as StandardMaterial3D
		floor_material.uv1_scale = Vector3(
			interior_width / selected_tile_repeat_size.x,
			interior_depth / selected_tile_repeat_size.y,
			1.0
		)
		square_base.visible = selected_shape == "SQUARED"
		circular_base.visible = selected_shape == "CIRCULAR"
		square_surface.visible = selected_shape == "SQUARED"
		circular_surface.visible = selected_shape == "CIRCULAR"
		square_base.scale = floor_size
		circular_base.scale = floor_size
		square_surface.scale = floor_size
		circular_surface.scale = floor_size
		square_surface.material_override = floor_material
		circular_surface.material_override = floor_material
		floor_root.set_meta("floor_design_index", floor_design_index)
		floor_root.set_meta("floor_design", FLOOR_DESIGN_NAMES[clampi(floor_design_index, 0, FLOOR_DESIGN_NAMES.size() - 1)])
		floor_root.set_meta("tile_repeat_size_metres", selected_tile_repeat_size)
		floor_root.set_meta("floor_raise_height_metres", FLOOR_RAISE_HEIGHT_METRES)
		floor_root.set_meta("floor_visual_distance_cull_metres", BUILDING_FLOOR_VISIBILITY_RANGE_END_METRES)
		floor_root.set_meta("floor_visual_culling", "automatic_mesh_frustum_plus_distance_culling")

		# Match the active collision footprint to the selected floor surface.
		# Both collision shapes stay disabled on the hidden authored template,
		# so no stray 1 m collider exists at the world origin.
		var floor_collision_body := floor_root.get_node("FloorCollisionBody") as StaticBody3D
		floor_collision_body.position.y = FLOOR_RAISE_HEIGHT_METRES * 0.5
		var square_floor_collision := floor_root.get_node("FloorCollisionBody/SquareFloorCollision") as CollisionShape3D
		var circular_floor_collision := floor_root.get_node("FloorCollisionBody/CircularFloorCollision") as CollisionShape3D
		square_floor_collision.scale = floor_size
		circular_floor_collision.scale = floor_size
		square_floor_collision.set_deferred("disabled", selected_shape != "SQUARED")
		circular_floor_collision.set_deferred("disabled", selected_shape != "CIRCULAR")

		var corridor_container := floor_root.get_node("CorridorSurfaces") as Node3D
		var partition_container := floor_root.get_node("RoomPartitions") as Node3D
		var corridor_template := floor_root.get_node("CorridorSurfaceTemplate") as MeshInstance3D
		var corridor_index := 0
		for corridor_value in room_plan.get("corridors", []):
			var corridor: Rect2 = corridor_value
			var corridor_surface := corridor_template.duplicate() as MeshInstance3D
			corridor_surface.name = "CorridorSurface_%02d" % corridor_index
			corridor_surface.visible = true
			corridor_surface.position = Vector3(corridor.position.x + corridor.size.x * 0.5, corridor_template.position.y, corridor.position.y + corridor.size.y * 0.5)
			corridor_surface.scale = Vector3(corridor.size.x, 1.0, corridor.size.y)
			var corridor_material := floor_material.duplicate() as StandardMaterial3D
			corridor_material.uv1_scale = Vector3(
				corridor.size.x / selected_tile_repeat_size.x,
				corridor.size.y / selected_tile_repeat_size.y,
				1.0
			)
			corridor_surface.material_override = corridor_material
			_configure_floor_visual_rendering(corridor_surface)
			corridor_container.add_child(corridor_surface)
			corridor_index += 1

		_build_room_partitions(
			partition_container,
			room_plan.get("rooms", []),
			interior_width,
			interior_depth,
			0.0,
			str(room_plan.get("layout_type", "NO CORRIDOR")),
			room_plan.get("corridors", []),
			selected_shape,
			floor_index == 0
		)


func _build_room_partitions(
	parent: Node3D,
	room_rectangles: Array,
	interior_width: float,
	interior_depth: float,
	floor_y: float,
	layout_type: String,
	corridor_rectangles: Array,
	building_shape: String,
	is_ground_floor: bool = true
) -> void:
	var half_width := interior_width * 0.5
	var half_depth := interior_depth * 0.5
	var normalized_layout := ROOM_LAYOUT_CALCULATOR.normalize_layout_type(layout_type)
	var room_count := room_rectangles.size()
	var room_edges: Array[Dictionary] = _build_room_edges(room_rectangles)
	var room_window_counts: Array[int] = []
	var room_access_doors_per_room: Array[int] = []
	var room_access_door_wall_sections: Array = []
	var room_requires_exterior_window: Array[bool] = []
	var room_additional_exterior_door_edges: Array[Dictionary] = []
	var entrance_room_index := _find_portal_room(room_rectangles, true) if normalized_layout == "NO CORRIDOR" else -1
	var exit_room_index := _find_portal_room(room_rectangles, false) if normalized_layout == "NO CORRIDOR" else -1
	for _room_index in range(room_count):
		room_window_counts.append(0)
		room_access_doors_per_room.append(0)
		room_access_door_wall_sections.append([])
		room_requires_exterior_window.append(false)

	parent.set_meta("window_opening_count", 0)
	parent.set_meta("window_opening_geometry_count", 0)
	parent.set_meta("window_opening_dimensions_metres", [])
	parent.set_meta("door_opening_widths_metres", [])
	parent.set_meta("door_opening_center_offsets_metres", [])
	parent.set_meta("door_opening_wall_spans_metres", [])
	parent.set_meta("window_opening_center_offsets_metres", [])
	parent.set_meta("window_opening_wall_spans_metres", [])
	parent.set_meta("window_opening_width_metres", WINDOW_OPENING_WIDTH_METRES)
	parent.set_meta("window_opening_height_metres", WINDOW_OPENING_HEIGHT_METRES)
	parent.set_meta("window_sill_height_metres", WINDOW_SILL_HEIGHT_METRES)
	parent.set_meta("room_access_doors_complete", false)
	parent.set_meta("room_windows_complete", false)
	parent.set_meta("circular_partition_edge_count", 0)
	parent.set_meta("circular_partition_boundary_connection_count", 0)

	# Build a room adjacency graph from genuinely shared straight wall spans.
	# Every partition is emitted once, so door/window openings cannot be
	# duplicated or drift out of alignment between neighboring rooms.
	var paired_edges: Dictionary = {}
	var shared_pairs: Array[Dictionary] = []
	var room_adjacencies: Array = []
	for _room_index in range(room_count):
		room_adjacencies.append([])

	for first_index in range(room_edges.size()):
		var first_edge: Dictionary = room_edges[first_index]
		for second_index in range(first_index + 1, room_edges.size()):
			var second_edge: Dictionary = room_edges[second_index]
			if int(first_edge["room"]) == int(second_edge["room"]):
				continue
			if bool(first_edge["horizontal"]) != bool(second_edge["horizontal"]):
				continue
			if absf(float(first_edge["boundary"]) - float(second_edge["boundary"])) > PARTITION_THICKNESS_METRES + 0.02:
				continue
			var overlap_start := maxf(float(first_edge["start"]), float(second_edge["start"]))
			var overlap_end := minf(float(first_edge["end"]), float(second_edge["end"]))
			if overlap_end - overlap_start < 0.2:
				continue
			var boundary := (float(first_edge["boundary"]) + float(second_edge["boundary"])) * 0.5
			var horizontal := bool(first_edge["horizontal"])
			var point_a := Vector2(overlap_start, boundary) if horizontal else Vector2(boundary, overlap_start)
			var point_b := Vector2(overlap_end, boundary) if horizontal else Vector2(boundary, overlap_end)
			if building_shape == "CIRCULAR":
				var clipped_points := _clip_partition_edge_to_circular_shell(parent, point_a, point_b, half_width, half_depth)
				if clipped_points.size() != 2:
					continue
				point_a = clipped_points[0]
				point_b = clipped_points[1]
			var pair_index := shared_pairs.size()
			shared_pairs.append({
				"edge_a": first_index,
				"edge_b": second_index,
				"room_a": int(first_edge["room"]),
				"room_b": int(second_edge["room"]),
				"point_a": point_a,
				"point_b": point_b,
				"length": point_a.distance_to(point_b)
			})
			room_adjacencies[int(first_edge["room"])].append(pair_index)
			room_adjacencies[int(second_edge["room"])].append(pair_index)
			paired_edges[first_index] = true
			paired_edges[second_index] = true

	# Resolve each shared connection to the physical side it occupies in
	# both adjacent rooms. Pair indices cannot distinguish two openings
	# cut into different spans of the same room wall.
	var shared_pair_wall_sections: Array[Dictionary] = []
	for shared_pair in shared_pairs:
		var shared_room_a := int(shared_pair["room_a"])
		var shared_room_b := int(shared_pair["room_b"])
		var shared_edge_a: Dictionary = room_edges[int(shared_pair["edge_a"])]
		var shared_edge_b: Dictionary = room_edges[int(shared_pair["edge_b"])]
		shared_pair_wall_sections.append({
			"room_a": _room_wall_section_id(shared_edge_a, room_rectangles[shared_room_a]),
			"room_b": _room_wall_section_id(shared_edge_b, room_rectangles[shared_room_b])
		})

	# A room needs a window only when its own floor-plan region reaches the
	# building perimeter. Internal rooms intentionally receive no windows.
	for room_index in range(room_count):
		var room: Rect2 = room_rectangles[room_index]
		var touches_exterior := (
			_room_touches_circular_shell(room, half_width, half_depth)
			if building_shape == "CIRCULAR"
			else _room_touches_squared_shell(room, half_width, half_depth)
		)
		var is_ground_floor_portal_room := (
			normalized_layout == "NO CORRIDOR"
			and is_ground_floor
			and (room_index == entrance_room_index or room_index == exit_room_index)
		)
		if touches_exterior and not is_ground_floor_portal_room:
			room_requires_exterior_window[room_index] = true
			room_window_counts[room_index] = 1

	var doorway_pairs: Dictionary = {}
	var doorway_edges: Dictionary = {}
	var reached_rooms: Dictionary = {}
	var queue: Array[int] = []

	if normalized_layout == "CORRIDOR":
		# Seed the accessibility search with every room directly opening to
		# the corridor. Rooms deeper in a grid row are reached through doors
		# selected by the spanning-tree walk below.
		for edge_index in range(room_edges.size()):
			if paired_edges.has(edge_index):
				continue
			var edge: Dictionary = room_edges[edge_index]
			if _edge_touches_corridor(edge, corridor_rectangles):
				var room_index := int(edge["room"])
				var corridor_wall_section := _room_wall_section_id(edge, room_rectangles[room_index])
				if room_access_door_wall_sections[room_index].has(corridor_wall_section):
					continue
				doorway_edges[edge_index] = true
				room_access_door_wall_sections[room_index].append(corridor_wall_section)
				if not reached_rooms.has(room_index):
					reached_rooms[room_index] = true
					queue.append(room_index)
	else:
		if entrance_room_index >= 0:
			if is_ground_floor:
				room_access_doors_per_room[entrance_room_index] += 1
				room_access_door_wall_sections[entrance_room_index].append("WALL_SOUTH")
			reached_rooms[entrance_room_index] = true
			queue.append(entrance_room_index)
		if exit_room_index >= 0 and is_ground_floor:
			room_access_doors_per_room[exit_room_index] += 1
			room_access_door_wall_sections[exit_room_index].append("WALL_NORTH")
		if queue.is_empty() and room_count > 0:
			var fallback_root := _find_centre_room(room_rectangles)
			if fallback_root >= 0:
				reached_rooms[fallback_root] = true
				queue.append(fallback_root)

	# Select a spanning set of room-to-room doors. Every newly reached room
	# is connected once; extra shared walls remain solid or can host windows.
	while not queue.is_empty():
		var current_room: int = queue.pop_front()
		for pair_index_value in room_adjacencies[current_room]:
			var pair_index := int(pair_index_value)
			var pair: Dictionary = shared_pairs[pair_index]
			var neighbor_room := int(pair["room_b"]) if int(pair["room_a"]) == current_room else int(pair["room_a"])
			if reached_rooms.has(neighbor_room):
				continue
			var pair_wall_sections: Dictionary = shared_pair_wall_sections[pair_index]
			var pair_room_a := int(pair["room_a"])
			var current_wall_section := str(pair_wall_sections["room_a"]) if current_room == pair_room_a else str(pair_wall_sections["room_b"])
			var neighbor_wall_section := str(pair_wall_sections["room_b"]) if current_room == pair_room_a else str(pair_wall_sections["room_a"])
			if room_access_door_wall_sections[current_room].has(current_wall_section):
				continue
			if room_access_door_wall_sections[neighbor_room].has(neighbor_wall_section):
				continue
			doorway_pairs[pair_index] = true
			room_access_doors_per_room[current_room] += 1
			room_access_doors_per_room[neighbor_room] += 1
			room_access_door_wall_sections[current_room].append(current_wall_section)
			room_access_door_wall_sections[neighbor_room].append(neighbor_wall_section)
			reached_rooms[neighbor_room] = true
			queue.append(neighbor_room)

	# Handle any disconnected geometry conservatively. If the room graph has
	# another adjacent room at the boundary of the reached set, connect it.
	var made_progress := true
	while reached_rooms.size() < room_count and made_progress:
		made_progress = false
		for pair_index in range(shared_pairs.size()):
			var pair: Dictionary = shared_pairs[pair_index]
			var room_a := int(pair["room_a"])
			var room_b := int(pair["room_b"])
			var a_reached := reached_rooms.has(room_a)
			var b_reached := reached_rooms.has(room_b)
			if a_reached == b_reached:
				continue
			var pair_wall_sections: Dictionary = shared_pair_wall_sections[pair_index]
			var room_a_wall_section := str(pair_wall_sections["room_a"])
			var room_b_wall_section := str(pair_wall_sections["room_b"])
			if room_access_door_wall_sections[room_a].has(room_a_wall_section):
				continue
			if room_access_door_wall_sections[room_b].has(room_b_wall_section):
				continue
			doorway_pairs[pair_index] = true
			var newly_reached := room_b if a_reached else room_a
			reached_rooms[newly_reached] = true
			room_access_doors_per_room[newly_reached] += 1
			if a_reached:
				room_access_doors_per_room[room_a] += 1
			else:
				room_access_doors_per_room[room_b] += 1
			room_access_door_wall_sections[room_a].append(room_a_wall_section)
			room_access_door_wall_sections[room_b].append(room_b_wall_section)
			made_progress = true

	for edge_index in doorway_edges:
		var room_index := int(room_edges[int(edge_index)]["room"])
		room_access_doors_per_room[room_index] += 1

	# Every room's two access doors must occupy separate wall sections. Prefer
	# another unused room-to-room partition; only use the exterior shell when
	# the room has no second shared wall available.
	var selected_window_edge_by_room: Dictionary = {}
	if building_shape == "SQUARED":
		var selected_window_edges := _select_room_window_edges(
			room_edges,
			half_width,
			half_depth,
			is_ground_floor
		)
		for selected_edge_index in selected_window_edges:
			var selected_edge: Dictionary = room_edges[int(selected_edge_index)]
			selected_window_edge_by_room[int(selected_edge["room"])] = int(selected_edge_index)

	for room_index in range(room_count):
		var fallback_guard := 0
		while room_access_doors_per_room[room_index] < 2 and fallback_guard < room_edges.size() + shared_pairs.size() + 2:
			fallback_guard += 1
			var selected_pair_index := -1
			var selected_partner_score := 2147483647
			for pair_index_value in room_adjacencies[room_index]:
				var pair_index := int(pair_index_value)
				if doorway_pairs.has(pair_index):
					continue
				var pair: Dictionary = shared_pairs[pair_index]
				if float(pair.get("length", 0.0)) <= 1.8:
					continue
				var pair_wall_sections: Dictionary = shared_pair_wall_sections[pair_index]
				var current_wall_section := str(pair_wall_sections["room_a"]) if int(pair["room_a"]) == room_index else str(pair_wall_sections["room_b"])
				var partner_wall_section := str(pair_wall_sections["room_b"]) if int(pair["room_a"]) == room_index else str(pair_wall_sections["room_a"])
				var partner_room := int(pair["room_b"]) if int(pair["room_a"]) == room_index else int(pair["room_a"])
				if room_access_door_wall_sections[room_index].has(current_wall_section):
					continue
				if room_access_door_wall_sections[partner_room].has(partner_wall_section):
					continue
				var partner_count := room_access_doors_per_room[partner_room]
				# Do not create a third door for a neighbour that already has
				# two sections; use an exterior edge for this room instead.
				if partner_count >= 2:
					continue
				if partner_count < selected_partner_score:
					selected_pair_index = pair_index
					selected_partner_score = partner_count

			if selected_pair_index >= 0:
				doorway_pairs[selected_pair_index] = true
				var selected_pair: Dictionary = shared_pairs[selected_pair_index]
				var selected_partner := int(selected_pair["room_b"]) if int(selected_pair["room_a"]) == room_index else int(selected_pair["room_a"])
				var selected_wall_sections: Dictionary = shared_pair_wall_sections[selected_pair_index]
				var selected_room_wall_section := str(selected_wall_sections["room_a"]) if int(selected_pair["room_a"]) == room_index else str(selected_wall_sections["room_b"])
				var selected_partner_wall_section := str(selected_wall_sections["room_b"]) if int(selected_pair["room_a"]) == room_index else str(selected_wall_sections["room_a"])
				room_access_doors_per_room[room_index] += 1
				room_access_doors_per_room[selected_partner] += 1
				room_access_door_wall_sections[room_index].append(selected_room_wall_section)
				room_access_door_wall_sections[selected_partner].append(selected_partner_wall_section)
				continue

			if building_shape == "SQUARED":
				var used_exterior_sides: Dictionary = {}
				for wall_section_value in room_access_door_wall_sections[room_index]:
					var wall_section_id := str(wall_section_value)
					if wall_section_id.begins_with("WALL_"):
						used_exterior_sides[wall_section_id.substr(5)] = true
				for existing_edge in room_additional_exterior_door_edges:
					if int(existing_edge.get("room_index", -1)) == room_index:
						used_exterior_sides[str(existing_edge.get("side", ""))] = true

				var best_exterior_edge := -1
				var best_exterior_length := -INF
				for edge_index in range(room_edges.size()):
					var edge: Dictionary = room_edges[edge_index]
					if int(edge["room"]) != room_index:
						continue
					var side := _exterior_side_for_edge(edge, half_width, half_depth)
					if side.is_empty() or used_exterior_sides.has(side):
						continue
					if int(selected_window_edge_by_room.get(room_index, -1)) == edge_index:
						continue
					var edge_length := float(edge["end"]) - float(edge["start"])
					if edge_length < DOOR_WIDTH_METRES + DOOR_EDGE_CLEARANCE_METRES:
						continue
					if edge_length > best_exterior_length:
						best_exterior_edge = edge_index
						best_exterior_length = edge_length
				if best_exterior_edge >= 0:
					var chosen_edge: Dictionary = room_edges[best_exterior_edge]
					var chosen_side := _exterior_side_for_edge(chosen_edge, half_width, half_depth)
					room_additional_exterior_door_edges.append({
						"room_index": room_index,
						"side": chosen_side
					})
					room_access_doors_per_room[room_index] += 1
					room_access_door_wall_sections[room_index].append("WALL_%s" % chosen_side)
					continue

			elif building_shape == "CIRCULAR" and _room_touches_circular_shell(room_rectangles[room_index], half_width, half_depth):
				var curved_door_index := room_additional_exterior_door_edges.size()
				room_additional_exterior_door_edges.append({
					"room_index": room_index,
					"side": ""
				})
				room_access_doors_per_room[room_index] += 1
				room_access_door_wall_sections[room_index].append("CURVED_EXTERIOR_%d" % curved_door_index)
				continue

			break


	# Shared interior partitions are reserved for access doors or solid walls.
	# Rooms without an exterior edge deliberately remain windowless.
	# Emit each shared partition once. Doors connect rooms; every other
	# internal partition remains a solid wall.
	for pair_index in range(shared_pairs.size()):
		var pair: Dictionary = shared_pairs[pair_index]
		var point_a: Vector2 = pair["point_a"]
		var point_b: Vector2 = pair["point_b"]
		if doorway_pairs.has(pair_index):
			_add_partition_wall_openings(parent, point_a, point_b, floor_y, PARTITION_THICKNESS_METRES, true)
		else:
			_add_full_wall(parent, point_a, point_b, floor_y, PARTITION_THICKNESS_METRES)

	# Emit non-shared interior room edges. Corridor-facing edges get centered
	# access doors; other internal edges remain solid. Exterior walls and all
	# room windows are owned by the exterior shell builder above.
	for edge_index in range(room_edges.size()):
		if paired_edges.has(edge_index):
			continue
		var edge: Dictionary = room_edges[edge_index]
		var horizontal := bool(edge["horizontal"])
		var boundary := float(edge["boundary"])
		if _exterior_side_for_edge(edge, half_width, half_depth) != "":
			continue
		var edge_start := float(edge["start"])
		var edge_end := float(edge["end"])
		var point_a := Vector2(edge_start, boundary) if horizontal else Vector2(boundary, edge_start)
		var point_b := Vector2(edge_end, boundary) if horizontal else Vector2(boundary, edge_end)
		if building_shape == "CIRCULAR":
			var clipped_points := _clip_partition_edge_to_circular_shell(parent, point_a, point_b, half_width, half_depth)
			if clipped_points.size() != 2:
				continue
			point_a = clipped_points[0]
			point_b = clipped_points[1]
		var needs_corridor_door := doorway_edges.has(edge_index)
		if needs_corridor_door:
			_add_partition_wall_openings(parent, point_a, point_b, floor_y, PARTITION_THICKNESS_METRES, true)
		else:
			_add_full_wall(parent, point_a, point_b, floor_y, PARTITION_THICKNESS_METRES)

	var doors_complete := room_access_doors_per_room.size() == room_count
	var windows_complete := room_window_counts.size() == room_count
	var exterior_window_room_count := 0
	var association_count := 0
	for room_index in range(room_count):
		var unique_wall_sections: Dictionary = {}
		for wall_section_id in room_access_door_wall_sections[room_index]:
			unique_wall_sections[str(wall_section_id)] = true
		doors_complete = (
			doors_complete
			and room_access_doors_per_room[room_index] >= 2
			and unique_wall_sections.size() >= 2
			and unique_wall_sections.size() == room_access_door_wall_sections[room_index].size()
		)
		if room_requires_exterior_window[room_index]:
			exterior_window_room_count += 1
			windows_complete = windows_complete and room_window_counts[room_index] == 1
		else:
			windows_complete = windows_complete and room_window_counts[room_index] == 0
		association_count += room_access_doors_per_room[room_index]
	parent.set_meta("window_opening_count", exterior_window_room_count)
	parent.set_meta("room_exterior_window_required_per_room", room_requires_exterior_window)
	parent.set_meta("room_access_doors_per_room", room_access_doors_per_room)
	parent.set_meta("room_access_door_wall_sections", room_access_door_wall_sections)
	parent.set_meta("room_additional_exterior_door_edges", room_additional_exterior_door_edges)
	parent.set_meta("room_access_doors_complete", doors_complete)
	parent.set_meta("room_access_door_minimum_per_room", 2)
	parent.set_meta("room_access_door_association_count", association_count)
	parent.set_meta("room_window_openings_per_room", room_window_counts)
	parent.set_meta("room_windows_complete", windows_complete)
	parent.set_meta("entrance_room_index", entrance_room_index)
	parent.set_meta("exit_room_index", exit_room_index)


func _find_portal_room(room_rectangles: Array, entrance: bool) -> int:
	var selected_room := -1
	var selected_boundary := -INF if entrance else INF
	var selected_centre_distance := INF
	for room_index in range(room_rectangles.size()):
		var room: Rect2 = room_rectangles[room_index]
		var boundary := room.end.y if entrance else room.position.y
		var candidate_is_more_extreme := boundary > selected_boundary + 0.02 if entrance else boundary < selected_boundary - 0.02
		var candidate_is_tied := absf(boundary - selected_boundary) <= 0.02
		var centre_distance := absf(room.get_center().x)
		if selected_room < 0 or candidate_is_more_extreme or (candidate_is_tied and centre_distance < selected_centre_distance):
			selected_room = room_index
			selected_boundary = boundary
			selected_centre_distance = centre_distance
	return selected_room


func _find_centre_room(room_rectangles: Array) -> int:
	var selected_room := -1
	var selected_distance := INF
	for room_index in range(room_rectangles.size()):
		var room: Rect2 = room_rectangles[room_index]
		var distance := room.get_center().length_squared()
		if distance < selected_distance:
			selected_room = room_index
			selected_distance = distance
	return selected_room


func _clip_partition_edge_to_circular_shell(
	parent: Node3D,
	start_point: Vector2,
	end_point: Vector2,
	half_width: float,
	half_depth: float
) -> Array[Vector2]:
	if half_width <= 0.0 or half_depth <= 0.0:
		return []
	var clipped_start := start_point
	var clipped_end := end_point
	var boundary_connections := 0

	if absf(start_point.x - end_point.x) <= 0.001:
		var normalized_x := start_point.x / half_width
		var vertical_remaining := 1.0 - normalized_x * normalized_x
		if vertical_remaining < 0.0:
			return []
		var z_extent := half_depth * sqrt(maxf(0.0, vertical_remaining))
		var vertical_lower := maxf(minf(start_point.y, end_point.y), -z_extent)
		var vertical_upper := minf(maxf(start_point.y, end_point.y), z_extent)
		if vertical_upper - vertical_lower <= 0.08:
			return []
		if start_point.y <= end_point.y:
			clipped_start = Vector2(start_point.x, vertical_lower)
			clipped_end = Vector2(start_point.x, vertical_upper)
		else:
			clipped_start = Vector2(start_point.x, vertical_upper)
			clipped_end = Vector2(start_point.x, vertical_lower)
	else:
		if absf(start_point.y - end_point.y) > 0.001:
			return []
		var normalized_z := start_point.y / half_depth
		var horizontal_remaining := 1.0 - normalized_z * normalized_z
		if horizontal_remaining < 0.0:
			return []
		var x_extent := half_width * sqrt(maxf(0.0, horizontal_remaining))
		var horizontal_lower := maxf(minf(start_point.x, end_point.x), -x_extent)
		var horizontal_upper := minf(maxf(start_point.x, end_point.x), x_extent)
		if horizontal_upper - horizontal_lower <= 0.08:
			return []
		if start_point.x <= end_point.x:
			clipped_start = Vector2(horizontal_lower, start_point.y)
			clipped_end = Vector2(horizontal_upper, start_point.y)
		else:
			clipped_start = Vector2(horizontal_upper, start_point.y)
			clipped_end = Vector2(horizontal_lower, start_point.y)

	var start_radius_squared := pow(clipped_start.x / half_width, 2.0) + pow(clipped_start.y / half_depth, 2.0)
	var end_radius_squared := pow(clipped_end.x / half_width, 2.0) + pow(clipped_end.y / half_depth, 2.0)
	if clipped_start.distance_to(start_point) > 0.04 or start_radius_squared >= 0.985:
		boundary_connections += 1
	if clipped_end.distance_to(end_point) > 0.04 or end_radius_squared >= 0.985:
		boundary_connections += 1
	if boundary_connections > 0:
		parent.set_meta(
			"circular_partition_edge_count",
			int(parent.get_meta("circular_partition_edge_count", 0)) + 1
		)
		parent.set_meta(
			"circular_partition_boundary_connection_count",
			int(parent.get_meta("circular_partition_boundary_connection_count", 0)) + boundary_connections
		)
	return [clipped_start, clipped_end]


func _room_touches_squared_shell(room: Rect2, half_width: float, half_depth: float) -> bool:
	return (
		absf(room.position.x + half_width) <= 0.03
		or absf(room.end.x - half_width) <= 0.03
		or absf(room.position.y + half_depth) <= 0.03
		or absf(room.end.y - half_depth) <= 0.03
	)


func _room_touches_circular_shell(room: Rect2, radius_x: float, radius_z: float) -> bool:
	if radius_x <= 0.0 or radius_z <= 0.0:
		return false
	var closest_x := 0.0
	if room.position.x > 0.0:
		closest_x = room.position.x
	elif room.end.x < 0.0:
		closest_x = room.end.x
	var closest_z := 0.0
	if room.position.y > 0.0:
		closest_z = room.position.y
	elif room.end.y < 0.0:
		closest_z = room.end.y
	var nearest_radius_squared := pow(closest_x / radius_x, 2.0) + pow(closest_z / radius_z, 2.0)
	var farthest_radius_squared := 0.0
	var corners: Array[Vector2] = [
		room.position,
		Vector2(room.end.x, room.position.y),
		Vector2(room.position.x, room.end.y),
		room.end
	]
	for corner in corners:
		var normalized_x := corner.x / radius_x
		var normalized_z := corner.y / radius_z
		farthest_radius_squared = maxf(
			farthest_radius_squared,
			normalized_x * normalized_x + normalized_z * normalized_z
		)
	return nearest_radius_squared <= 1.001 and farthest_radius_squared >= 0.985


func _circular_exterior_room_indices(rooms: Array, radius_x: float, radius_z: float) -> Array[int]:
	var result: Array[int] = []
	for room_index in range(rooms.size()):
		var room: Rect2 = rooms[room_index]
		if _room_touches_circular_shell(room, radius_x, radius_z):
			result.append(room_index)
	return result


func _build_room_edges(room_rectangles: Array) -> Array[Dictionary]:
	var room_edges: Array[Dictionary] = []
	for room_index in range(room_rectangles.size()):
		var room: Rect2 = room_rectangles[room_index]
		room_edges.append({"room": room_index, "horizontal": true, "boundary": room.position.y, "start": room.position.x, "end": room.end.x})
		room_edges.append({"room": room_index, "horizontal": true, "boundary": room.end.y, "start": room.position.x, "end": room.end.x})
		room_edges.append({"room": room_index, "horizontal": false, "boundary": room.position.x, "start": room.position.y, "end": room.end.y})
		room_edges.append({"room": room_index, "horizontal": false, "boundary": room.end.x, "start": room.position.y, "end": room.end.y})
	return room_edges


func _room_wall_section_id(edge: Dictionary, room: Rect2) -> String:
	var boundary := float(edge["boundary"])
	if bool(edge["horizontal"]):
		if absf(boundary - room.position.y) <= 0.03:
			return "WALL_NORTH"
		if absf(boundary - room.end.y) <= 0.03:
			return "WALL_SOUTH"
	else:
		if absf(boundary - room.position.x) <= 0.03:
			return "WALL_WEST"
		if absf(boundary - room.end.x) <= 0.03:
			return "WALL_EAST"
	return "WALL_UNKNOWN"


func _select_room_window_edges(
	room_edges: Array[Dictionary],
	half_width: float,
	half_depth: float,
	reserve_portal_spans: bool = true
) -> Dictionary:
	var best_edge_by_room: Dictionary = {}
	var best_score_by_room: Dictionary = {}
	for edge_index in range(room_edges.size()):
		var edge: Dictionary = room_edges[edge_index]
		var room_index := int(edge["room"])
		var exterior_side := _exterior_side_for_edge(edge, half_width, half_depth)
		if exterior_side.is_empty():
			continue
		var edge_start := float(edge["start"])
		var edge_end := float(edge["end"])
		var edge_length := edge_end - edge_start
		if reserve_portal_spans and bool(edge["horizontal"]) and (exterior_side == "NORTH" or exterior_side == "SOUTH"):
			# Reserve the centred portal on the ground floor only. Upper-storey
			# exterior walls have no entrance/exit cut and may take a full window.
			var portal_half_span := DOOR_WIDTH_METRES * 0.5 + WINDOW_DOOR_CLEARANCE_METRES
			if edge_start < portal_half_span and edge_end > -portal_half_span:
				continue
		var score := edge_length
		if not best_edge_by_room.has(room_index) or score > float(best_score_by_room[room_index]):
			best_edge_by_room[room_index] = edge_index
			best_score_by_room[room_index] = score
	var selected: Dictionary = {}
	for room_index in best_edge_by_room:
		selected[int(best_edge_by_room[room_index])] = true
	return selected


func _exterior_side_for_edge(edge: Dictionary, half_width: float, half_depth: float) -> String:
	var boundary := float(edge["boundary"])
	if bool(edge["horizontal"]):
		if absf(boundary + half_depth) <= 0.03:
			return "NORTH"
		if absf(boundary - half_depth) <= 0.03:
			return "SOUTH"
	else:
		if absf(boundary + half_width) <= 0.03:
			return "WEST"
		if absf(boundary - half_width) <= 0.03:
			return "EAST"
	return ""


func _window_opening_width(wall_length: float, reserved_width: float = 0.0, clearance: float = WINDOW_EDGE_CLEARANCE_METRES) -> float:
	# Window openings are rectangular: retain the full 2.0 m width where the
	# wall span allows it. Height is controlled independently by the 1.7 m
	# WINDOW_OPENING_HEIGHT_METRES constant at each opening definition.
	var available_width := maxf(0.0, wall_length - reserved_width - clearance)
	return minf(WINDOW_OPENING_WIDTH_METRES, available_width)


func _exterior_window_openings(
	room_rectangles: Array,
	interior_width: float,
	interior_depth: float,
	building_width: float,
	building_depth: float,
	side: String,
	include_portal_transom: bool = false,
	excluded_room_indices: Array[int] = [],
	additional_exterior_door_edges: Array[Dictionary] = []
) -> Array[Dictionary]:
	var room_edges := _build_room_edges(room_rectangles)
	var selected_edges := _select_room_window_edges(
		room_edges,
		interior_width * 0.5,
		interior_depth * 0.5,
		include_portal_transom
	)
	var openings: Array[Dictionary] = []
	for edge_index in selected_edges:
		var edge: Dictionary = room_edges[int(edge_index)]
		if excluded_room_indices.has(int(edge["room"])):
			continue
		if _exterior_side_for_edge(edge, interior_width * 0.5, interior_depth * 0.5) != side:
			continue
		var edge_centre := (float(edge["start"]) + float(edge["end"])) * 0.5
		var edge_length := float(edge["end"]) - float(edge["start"])
		var offset := edge_centre + building_width * 0.5 if side == "NORTH" or side == "SOUTH" else edge_centre + building_depth * 0.5 - WALL_THICKNESS_METRES
		var opening_size := _window_opening_width(edge_length)
		if opening_size < 0.2:
			continue
		openings.append({
			"offset": offset,
			"reference_offset": edge_length * 0.5,
			"reference_span": edge_length,
			"width": opening_size,
			"bottom": WINDOW_SILL_HEIGHT_METRES,
			"height": WINDOW_OPENING_HEIGHT_METRES,
			"is_glass_window": true
		})

	# A portal room still gets exactly one window, but only on its exterior
	# portal wall and above the door when no other exterior side was selected.
	if include_portal_transom and excluded_room_indices.is_empty() and (side == "NORTH" or side == "SOUTH"):
		var entrance_room_index := _find_portal_room(room_rectangles, true)
		var exit_room_index := _find_portal_room(room_rectangles, false)
		var should_add_portal_window := side == "SOUTH" or exit_room_index != entrance_room_index
		var portal_room_index := entrance_room_index if side == "SOUTH" else exit_room_index
		var portal_room_has_other_window := false
		for selected_edge_index in selected_edges:
			var selected_edge: Dictionary = room_edges[int(selected_edge_index)]
			if int(selected_edge["room"]) == portal_room_index:
				portal_room_has_other_window = true
				break
		if should_add_portal_window and portal_room_index >= 0 and not portal_room_has_other_window:
			for edge_value in room_edges:
				var portal_edge: Dictionary = edge_value
				if int(portal_edge["room"]) != portal_room_index:
					continue
				if _exterior_side_for_edge(portal_edge, interior_width * 0.5, interior_depth * 0.5) != side:
					continue
				var portal_edge_length := float(portal_edge["end"]) - float(portal_edge["start"])
				var transom_size := minf(
					WINDOW_OPENING_WIDTH_METRES,
					WALL_HEIGHT_METRES - DOOR_HEIGHT_METRES - 0.12
				)
				transom_size = minf(transom_size, portal_edge_length - WINDOW_EDGE_CLEARANCE_METRES)
				if transom_size >= 0.2:
					var portal_edge_centre := (float(portal_edge["start"]) + float(portal_edge["end"])) * 0.5
					var transom_offset := portal_edge_centre + building_width * 0.5 if side == "NORTH" or side == "SOUTH" else portal_edge_centre + building_depth * 0.5 - WALL_THICKNESS_METRES
					openings.append({
						"offset": transom_offset,
						"reference_offset": portal_edge_length * 0.5,
						"reference_span": portal_edge_length,
						"width": transom_size,
						"bottom": DOOR_HEIGHT_METRES + 0.06,
						"height": transom_size,
						"is_glass_window": true
					})
				break

	# Extra room doors are placed in a different exterior wall section from
	# the room's existing doors and windows, with their own real opening.
	for additional_door in additional_exterior_door_edges:
		if str(additional_door.get("side", "")) != side:
			continue
		var room_index := int(additional_door.get("room_index", -1))
		if room_index < 0 or room_index >= room_rectangles.size():
			continue
		var room: Rect2 = room_rectangles[room_index]
		var edge_length := room.size.x if side == "NORTH" or side == "SOUTH" else room.size.y
		var opening_width := minf(DOOR_WIDTH_METRES, edge_length - DOOR_EDGE_CLEARANCE_METRES)
		if opening_width < 0.8:
			continue
		var room_edge_centre := room.get_center().x if side == "NORTH" or side == "SOUTH" else room.get_center().y
		var door_offset := (
			room_edge_centre + building_width * 0.5
			if side == "NORTH" or side == "SOUTH"
			else room_edge_centre + building_depth * 0.5 - WALL_THICKNESS_METRES
		)
		openings.append({
			"offset": door_offset,
			"reference_offset": edge_length * 0.5,
			"reference_span": edge_length,
			"width": opening_width,
			"bottom": 0.0,
			"height": DOOR_HEIGHT_METRES
		})
	return openings


func _build_squared_exterior_storey(
	source_walls: Node3D,
	width_metres: float,
	depth_metres: float,
	floor_y: float,
	room_plan: Dictionary,
	include_entry_door: bool
) -> void:
	var interior_width := width_metres - WALL_THICKNESS_METRES * 2.0
	var interior_depth := depth_metres - WALL_THICKNESS_METRES * 2.0
	var side_names: Array[String] = ["NORTH", "SOUTH", "EAST", "WEST"]
	var portal_count := 0
	var floor_index := int(round(floor_y / WALL_HEIGHT_METRES))
	var additional_exterior_door_edges := _get_additional_exterior_door_edges(floor_index)
	var excluded_portal_room_indices: Array[int] = []
	if include_entry_door and ROOM_LAYOUT_CALCULATOR.normalize_layout_type(str(room_plan.get("layout_type", "NO CORRIDOR"))) == "NO CORRIDOR":
		var entrance_room_index := _find_portal_room(room_plan.get("rooms", []), true)
		var exit_room_index := _find_portal_room(room_plan.get("rooms", []), false)
		if entrance_room_index >= 0:
			excluded_portal_room_indices.append(entrance_room_index)
		if exit_room_index >= 0 and not excluded_portal_room_indices.has(exit_room_index):
			excluded_portal_room_indices.append(exit_room_index)
	for side in side_names:
		var wall_node_name := str(side).capitalize() + "Wall"
		var source_wall := source_walls.get_node_or_null(wall_node_name) as Node3D
		if source_wall == null:
			continue
		source_wall.set_meta("opening_replacement_piece_count", 0)
		var start_point := Vector2.ZERO
		var end_point := Vector2.ZERO
		match side:
			"NORTH":
				var z := -(depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5)
				start_point = Vector2(-width_metres * 0.5, z)
				end_point = Vector2(width_metres * 0.5, z)
			"SOUTH":
				var z := depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
				start_point = Vector2(-width_metres * 0.5, z)
				end_point = Vector2(width_metres * 0.5, z)
			"EAST":
				var x := width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
				start_point = Vector2(x, -depth_metres * 0.5 + WALL_THICKNESS_METRES)
				end_point = Vector2(x, depth_metres * 0.5 - WALL_THICKNESS_METRES)
			"WEST":
				var x := -(width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5)
				start_point = Vector2(x, -depth_metres * 0.5 + WALL_THICKNESS_METRES)
				end_point = Vector2(x, depth_metres * 0.5 - WALL_THICKNESS_METRES)

		var window_openings := _exterior_window_openings(
			room_plan.get("rooms", []),
			interior_width,
			interior_depth,
			width_metres,
			depth_metres,
			str(side),
			include_entry_door,
			excluded_portal_room_indices,
			additional_exterior_door_edges
		)
		var needs_portal := include_entry_door and (side == "SOUTH" or side == "NORTH")
		if needs_portal:
			portal_count += 1
		if window_openings.is_empty() and not needs_portal:
			continue

		var openings := window_openings.duplicate()
		if needs_portal:
			openings.append({
				"offset": start_point.distance_to(end_point) * 0.5,
				"width": DOOR_WIDTH_METRES,
				"bottom": 0.0,
				"height": DOOR_HEIGHT_METRES
			})
		var replacement_start_count := _generated_exterior_details.get_child_count()
		_add_wall_with_openings(_generated_exterior_details, start_point, end_point, floor_y, WALL_THICKNESS_METRES, openings)
		var replacement_piece_count := _generated_exterior_details.get_child_count() - replacement_start_count
		source_wall.set_meta("opening_replacement_piece_count", replacement_piece_count)
		if replacement_piece_count <= 0:
			# Keep the original continuous wall when a full replacement fails.
			source_wall.visible = true
			var source_collision := source_wall.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
			if source_collision != null:
				source_collision.set_deferred("disabled", false)
			continue

		source_wall.visible = false
		var source_collision := source_wall.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
		if source_collision != null:
			source_collision.set_deferred("disabled", true)
	if include_entry_door:
		source_walls.set_meta("entrance_exit_openings_count", portal_count)


func _build_circular_exterior_windows(
	source_walls: Node3D,
	width_metres: float,
	depth_metres: float,
	floor_y: float,
	room_plan: Dictionary,
	portal_window_room_indices: Array[int] = [],
	excluded_room_indices: Array[int] = [],
	additional_exterior_door_room_indices: Array[int] = []
) -> int:
	var rooms: Array = room_plan.get("rooms", [])
	var replaced_segment_indices: Array[int] = []
	var generated_room_indices: Array[int] = []
	var generated_door_segment_indices: Array[int] = []
	var generated_door_room_indices: Array[int] = []
	var radius_x := width_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
	var radius_z := depth_metres * 0.5 - WALL_THICKNESS_METRES * 0.5
	var interior_radius_x := width_metres * 0.5 - WALL_THICKNESS_METRES
	var interior_radius_z := depth_metres * 0.5 - WALL_THICKNESS_METRES
	var exterior_room_indices := _circular_exterior_room_indices(rooms, interior_radius_x, interior_radius_z)
	var eligible_exterior_room_count := 0
	for room_index in exterior_room_indices:
		if not excluded_room_indices.has(room_index):
			eligible_exterior_room_count += 1
	for room_index in portal_window_room_indices:
		if (
			exterior_room_indices.has(room_index)
			and not excluded_room_indices.has(room_index)
			and not generated_room_indices.has(room_index)
		):
			generated_room_indices.append(room_index)
	var remaining_room_indices: Array[int] = []
	for room_index in exterior_room_indices:
		if excluded_room_indices.has(room_index) or generated_room_indices.has(room_index):
			continue
		remaining_room_indices.append(room_index)
	var generated_windows := generated_room_indices.size()
	var generated_segment_windows := 0
	source_walls.set_meta("circular_window_segment_indices", replaced_segment_indices)
	source_walls.set_meta("circular_exterior_window_room_indices", generated_room_indices)
	source_walls.set_meta("circular_exterior_window_room_count", eligible_exterior_room_count)
	source_walls.set_meta("circular_exterior_windows_generated", generated_windows)
	source_walls.set_meta("circular_exterior_segment_windows_generated", 0)
	source_walls.set_meta("circular_portal_window_count", generated_room_indices.size())
	source_walls.set_meta("circular_exterior_door_segment_indices", generated_door_segment_indices)
	source_walls.set_meta("circular_exterior_door_room_indices", generated_door_room_indices)
	source_walls.set_meta("circular_exterior_doors_generated", 0)
	if rooms.is_empty() or (remaining_room_indices.is_empty() and additional_exterior_door_room_indices.is_empty()):
		return generated_windows
	if radius_x <= 0.1 or radius_z <= 0.1:
		return generated_windows

	# Reserve the two fixed portal arcs, then place any second room doors on
	# separate curved wall sections before allocating the window segments.
	var reserved_segments: Dictionary = {}
	for entrance_index in range(CIRCULAR_ENTRANCE_FIRST_SEGMENT, CIRCULAR_ENTRANCE_LAST_SEGMENT + 1):
		reserved_segments[entrance_index] = true
	for exit_index in range(CIRCULAR_EXIT_FIRST_SEGMENT, CIRCULAR_EXIT_LAST_SEGMENT + 1):
		reserved_segments[exit_index] = true

	var minimum_radius := minf(radius_x, radius_z)
	var required_door_ratio := clampf(
		(DOOR_WIDTH_METRES + DOOR_EDGE_CLEARANCE_METRES) / (2.0 * minimum_radius),
		0.0,
		0.999
	)
	var required_door_angle := 2.0 * asin(required_door_ratio)
	var door_segment_span := maxi(
		1,
		ceili(required_door_angle / TAU * float(CIRCULAR_WALL_SEGMENT_COUNT))
	)
	for room_index in additional_exterior_door_room_indices:
		if room_index < 0 or room_index >= rooms.size() or not exterior_room_indices.has(room_index):
			continue
		var room: Rect2 = rooms[room_index]
		var room_centre := room.get_center()
		var target_angle := atan2(room_centre.y / radius_z, room_centre.x / radius_x)
		var best_start_index := -1
		var best_angle_delta := INF
		for candidate_start in range(CIRCULAR_WALL_SEGMENT_COUNT):
			var candidate_valid := true
			for segment_offset in range(door_segment_span):
				var candidate_segment := (candidate_start + segment_offset) % CIRCULAR_WALL_SEGMENT_COUNT
				if reserved_segments.has(candidate_segment):
					candidate_valid = false
					break
			if not candidate_valid:
				continue
			var candidate_start_angle := TAU * float(candidate_start) / float(CIRCULAR_WALL_SEGMENT_COUNT)
			var candidate_end_angle := TAU * (float(candidate_start) + float(door_segment_span)) / float(CIRCULAR_WALL_SEGMENT_COUNT)
			var candidate_start_point := Vector2(radius_x * cos(candidate_start_angle), radius_z * sin(candidate_start_angle))
			var candidate_end_point := Vector2(radius_x * cos(candidate_end_angle), radius_z * sin(candidate_end_angle))
			var candidate_wall_length := candidate_start_point.distance_to(candidate_end_point)
			if minf(DOOR_WIDTH_METRES, candidate_wall_length - DOOR_EDGE_CLEARANCE_METRES) < 0.8:
				continue
			var candidate_centre_angle := TAU * (float(candidate_start) + float(door_segment_span) * 0.5) / float(CIRCULAR_WALL_SEGMENT_COUNT)
			var angle_delta := absf(wrapf(candidate_centre_angle - target_angle, -PI, PI))
			if angle_delta < best_angle_delta:
				best_angle_delta = angle_delta
				best_start_index = candidate_start
		if best_start_index < 0:
			continue

		var selected_door_segments: Array[Node3D] = []
		var selected_door_indices: Array[int] = []
		var selected_door_segments_valid := true
		for segment_offset in range(door_segment_span):
			var selected_segment_index := (best_start_index + segment_offset) % CIRCULAR_WALL_SEGMENT_COUNT
			var selected_segment := source_walls.get_child(selected_segment_index) as Node3D
			if selected_segment == null:
				selected_door_segments_valid = false
				break
			selected_door_segments.append(selected_segment)
			selected_door_indices.append(selected_segment_index)
		if not selected_door_segments_valid:
			continue

		var door_start_angle := TAU * float(best_start_index) / float(CIRCULAR_WALL_SEGMENT_COUNT)
		var door_end_angle := TAU * (float(best_start_index) + float(door_segment_span)) / float(CIRCULAR_WALL_SEGMENT_COUNT)
		var door_start_point := Vector2(radius_x * cos(door_start_angle), radius_z * sin(door_start_angle))
		var door_end_point := Vector2(radius_x * cos(door_end_angle), radius_z * sin(door_end_angle))
		var door_wall_length := door_start_point.distance_to(door_end_point)
		var door_opening_width := minf(DOOR_WIDTH_METRES, door_wall_length - DOOR_EDGE_CLEARANCE_METRES)
		if door_opening_width < 0.8:
			continue
		var door_openings: Array[Dictionary] = [{
			"offset": door_wall_length * 0.5,
			"reference_offset": door_wall_length * 0.5,
			"reference_span": door_wall_length,
			"width": door_opening_width,
			"bottom": 0.0,
			"height": DOOR_HEIGHT_METRES
		}]
		var door_replacement_start := _generated_exterior_details.get_child_count()
		_add_wall_with_openings(
			_generated_exterior_details,
			door_start_point,
			door_end_point,
			floor_y,
			WALL_THICKNESS_METRES,
			door_openings
		)
		if _generated_exterior_details.get_child_count() <= door_replacement_start:
			continue
		for selected_segment_index in selected_door_indices:
			reserved_segments[selected_segment_index] = true
			var selected_segment := source_walls.get_child(selected_segment_index) as Node3D
			selected_segment.visible = false
			var selected_collision := selected_segment.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
			if selected_collision != null:
				selected_collision.set_deferred("disabled", true)
			generated_door_segment_indices.append(selected_segment_index)
		generated_door_room_indices.append(room_index)

	# Every remaining exterior room receives one curved shell window near its
	# perimeter-facing centre. Door segments are already reserved above.
	var available_segments := CIRCULAR_WALL_SEGMENT_COUNT - reserved_segments.size()
	var maximum_segments_per_room := maxi(1, int(floor(float(available_segments) / float(maxi(1, remaining_room_indices.size())))))
	var target_wall_length := WINDOW_OPENING_WIDTH_METRES + WINDOW_EDGE_CLEARANCE_METRES
	var target_ratio := clampf(target_wall_length / (2.0 * minimum_radius), 0.0, 0.999)
	var required_window_angle := 2.0 * asin(target_ratio)
	var required_segment_span := maxi(1, ceili(required_window_angle / TAU * float(CIRCULAR_WALL_SEGMENT_COUNT)))
	var segment_span := mini(maximum_segments_per_room, required_segment_span)
	var free_arc_ranges: Array[Vector2i] = [
		Vector2i(0, CIRCULAR_ENTRANCE_FIRST_SEGMENT - 1),
		Vector2i(CIRCULAR_ENTRANCE_LAST_SEGMENT + 1, CIRCULAR_EXIT_FIRST_SEGMENT - 1),
		Vector2i(CIRCULAR_EXIT_LAST_SEGMENT + 1, CIRCULAR_WALL_SEGMENT_COUNT - 1)
	]
	var candidate_starts: Array[int] = []
	for arc_range in free_arc_ranges:
		for candidate_start in range(arc_range.x, arc_range.y - segment_span + 2, segment_span):
			candidate_starts.append(candidate_start)

	for room_index in remaining_room_indices:
		var room: Rect2 = rooms[room_index]
		var room_centre := room.get_center()
		var target_angle := atan2(room_centre.y / radius_z, room_centre.x / radius_x)
		var best_start_index := -1
		var best_angle_delta := INF
		for candidate_start in candidate_starts:
			var candidate_valid := true
			for segment_offset in range(segment_span):
				var candidate_segment := (candidate_start + segment_offset) % CIRCULAR_WALL_SEGMENT_COUNT
				if reserved_segments.has(candidate_segment):
					candidate_valid = false
					break
			if not candidate_valid:
				continue
			var candidate_start_angle := TAU * float(candidate_start) / float(CIRCULAR_WALL_SEGMENT_COUNT)
			var candidate_end_angle := TAU * (float(candidate_start) + float(segment_span)) / float(CIRCULAR_WALL_SEGMENT_COUNT)
			var candidate_start_point := Vector2(radius_x * cos(candidate_start_angle), radius_z * sin(candidate_start_angle))
			var candidate_end_point := Vector2(radius_x * cos(candidate_end_angle), radius_z * sin(candidate_end_angle))
			var candidate_wall_length := candidate_start_point.distance_to(candidate_end_point)
			if _window_opening_width(candidate_wall_length) < 0.2:
				continue
			var candidate_centre_angle := TAU * (float(candidate_start) + float(segment_span) * 0.5) / float(CIRCULAR_WALL_SEGMENT_COUNT)
			var angle_delta := absf(wrapf(candidate_centre_angle - target_angle, -PI, PI))
			if angle_delta < best_angle_delta:
				best_angle_delta = angle_delta
				best_start_index = candidate_start
		if best_start_index < 0:
			continue

		var selected_segment_indices: Array[int] = []
		var selected_segments_valid := true
		for segment_offset in range(segment_span):
			var selected_segment_index := (best_start_index + segment_offset) % CIRCULAR_WALL_SEGMENT_COUNT
			var selected_segment := source_walls.get_child(selected_segment_index) as Node3D
			if selected_segment == null:
				selected_segments_valid = false
				break
			selected_segment_indices.append(selected_segment_index)
		if not selected_segments_valid:
			continue

		var start_angle := TAU * float(best_start_index) / float(CIRCULAR_WALL_SEGMENT_COUNT)
		var end_angle := TAU * (float(best_start_index) + float(segment_span)) / float(CIRCULAR_WALL_SEGMENT_COUNT)
		var start_point := Vector2(radius_x * cos(start_angle), radius_z * sin(start_angle))
		var end_point := Vector2(radius_x * cos(end_angle), radius_z * sin(end_angle))
		var wall_length := start_point.distance_to(end_point)
		var opening_size := _window_opening_width(wall_length)
		if opening_size < 0.2:
			continue
		var openings: Array[Dictionary] = [{
			"offset": wall_length * 0.5,
			"width": opening_size,
			"bottom": WINDOW_SILL_HEIGHT_METRES,
			"height": WINDOW_OPENING_HEIGHT_METRES,
			"is_glass_window": true
		}]
		var replacement_start_count := _generated_exterior_details.get_child_count()
		_add_wall_with_openings(_generated_exterior_details, start_point, end_point, floor_y, WALL_THICKNESS_METRES, openings)
		var replacement_piece_count := _generated_exterior_details.get_child_count() - replacement_start_count
		if replacement_piece_count <= 0:
			continue

		for selected_segment_index in selected_segment_indices:
			reserved_segments[selected_segment_index] = true
			var selected_segment := source_walls.get_child(selected_segment_index) as Node3D
			selected_segment.visible = false
			var selected_collision := selected_segment.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
			if selected_collision != null:
				selected_collision.set_deferred("disabled", true)
			replaced_segment_indices.append(selected_segment_index)
		generated_windows += 1
		generated_segment_windows += 1
		generated_room_indices.append(room_index)

	source_walls.set_meta("circular_window_segment_indices", replaced_segment_indices)
	source_walls.set_meta("circular_exterior_window_room_indices", generated_room_indices)
	source_walls.set_meta("circular_exterior_window_room_count", eligible_exterior_room_count)
	source_walls.set_meta("circular_exterior_windows_generated", generated_windows)
	source_walls.set_meta("circular_exterior_segment_windows_generated", generated_segment_windows)
	source_walls.set_meta("circular_portal_window_count", generated_room_indices.size() - generated_segment_windows)
	source_walls.set_meta("circular_exterior_door_segment_indices", generated_door_segment_indices)
	source_walls.set_meta("circular_exterior_door_room_indices", generated_door_room_indices)
	source_walls.set_meta("circular_exterior_doors_generated", generated_door_room_indices.size())
	return generated_windows


func _add_partition_wall_openings(
	parent: Node3D,
	start_point: Vector2,
	end_point: Vector2,
	floor_y: float,
	thickness: float,
	include_doorway: bool
) -> void:
	var total_length := start_point.distance_to(end_point)
	if total_length <= 0.08:
		return
	var openings: Array[Dictionary] = []
	if include_doorway:
		var door_width := minf(DOOR_WIDTH_METRES, maxf(0.8, total_length - DOOR_EDGE_CLEARANCE_METRES * 2.0))
		openings.append({
			"offset": total_length * 0.5,
			"width": door_width,
			"bottom": 0.0,
			"height": DOOR_HEIGHT_METRES
		})
	_add_wall_with_openings(parent, start_point, end_point, floor_y, thickness, openings)



func _add_wall_with_openings(
	parent: Node3D,
	start_point: Vector2,
	end_point: Vector2,
	floor_y: float,
	thickness: float,
	openings: Array[Dictionary]
) -> void:
	var total_length := start_point.distance_to(end_point)
	if total_length <= 0.08:
		return
	var direction := (end_point - start_point).normalized()
	var valid_openings: Array[Dictionary] = []
	var valid_window_count := 0
	var window_dimensions: Array = parent.get_meta("window_opening_dimensions_metres", [])
	var door_widths: Array = parent.get_meta("door_opening_widths_metres", [])
	var door_centres: Array = parent.get_meta("door_opening_center_offsets_metres", [])
	var door_spans: Array = parent.get_meta("door_opening_wall_spans_metres", [])
	var window_centres: Array = parent.get_meta("window_opening_center_offsets_metres", [])
	var window_spans: Array = parent.get_meta("window_opening_wall_spans_metres", [])
	var breakpoints: Array[float] = [0.0, total_length]
	for opening in openings:
		var opening_width := minf(float(opening.get("width", 0.0)), total_length)
		var opening_centre := clampf(float(opening.get("offset", total_length * 0.5)), 0.0, total_length)
		var reference_centre := float(opening.get("reference_offset", opening_centre))
		var reference_span := float(opening.get("reference_span", total_length))
		var opening_start := clampf(opening_centre - opening_width * 0.5, 0.0, total_length)
		var opening_end := clampf(opening_centre + opening_width * 0.5, 0.0, total_length)
		var opening_bottom := clampf(float(opening.get("bottom", 0.0)), 0.0, WALL_HEIGHT_METRES)
		var opening_top := clampf(opening_bottom + float(opening.get("height", 0.0)), 0.0, WALL_HEIGHT_METRES)
		if opening_end - opening_start < 0.12 or opening_top - opening_bottom < 0.12:
			continue
		valid_openings.append({
			"start": opening_start,
			"end": opening_end,
			"bottom": opening_bottom,
			"top": opening_top,
			"is_glass_window": bool(opening.get("is_glass_window", false))
		})
		var actual_opening_width := opening_end - opening_start
		var actual_opening_height := opening_top - opening_bottom
		if opening_bottom >= WINDOW_SILL_HEIGHT_METRES - 0.001:
			valid_window_count += 1
			window_dimensions.append(Vector2(actual_opening_width, actual_opening_height))
			window_centres.append(reference_centre)
			window_spans.append(reference_span)
		else:
			door_widths.append(actual_opening_width)
			door_centres.append(reference_centre)
			door_spans.append(reference_span)
		breakpoints.append(opening_start)
		breakpoints.append(opening_end)
	if valid_window_count > 0:
		var existing_window_count := int(parent.get_meta("window_opening_geometry_count", 0))
		parent.set_meta("window_opening_geometry_count", existing_window_count + valid_window_count)
	parent.set_meta("window_opening_dimensions_metres", window_dimensions)
	parent.set_meta("door_opening_widths_metres", door_widths)
	parent.set_meta("door_opening_center_offsets_metres", door_centres)
	parent.set_meta("door_opening_wall_spans_metres", door_spans)
	parent.set_meta("window_opening_center_offsets_metres", window_centres)
	parent.set_meta("window_opening_wall_spans_metres", window_spans)
	breakpoints.sort()
	var unique_breakpoints: Array[float] = []
	for wall_point in breakpoints:
		if unique_breakpoints.is_empty() or absf(wall_point - unique_breakpoints.back()) > 0.001:
			unique_breakpoints.append(wall_point)
	for breakpoint_index in range(unique_breakpoints.size() - 1):
		var slice_start := unique_breakpoints[breakpoint_index]
		var slice_end := unique_breakpoints[breakpoint_index + 1]
		if slice_end - slice_start <= 0.05:
			continue
		var blocked_heights: Array[Vector2] = []
		for opening in valid_openings:
			if float(opening["start"]) <= slice_start + 0.001 and float(opening["end"]) >= slice_end - 0.001:
				blocked_heights.append(Vector2(float(opening["bottom"]), float(opening["top"])))
		blocked_heights.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		var solid_start := 0.0
		for blocked in blocked_heights:
			var blocked_start := maxf(solid_start, blocked.x)
			if blocked_start - solid_start > 0.05:
				_add_wall_piece(
					parent,
					start_point + direction * slice_start,
					start_point + direction * slice_end,
					floor_y + solid_start,
					blocked_start - solid_start,
					thickness
				)
			solid_start = maxf(solid_start, blocked.y)
		if WALL_HEIGHT_METRES - solid_start > 0.05:
			_add_wall_piece(
				parent,
				start_point + direction * slice_start,
				start_point + direction * slice_end,
				floor_y + solid_start,
				WALL_HEIGHT_METRES - solid_start,
				thickness
			)

	for opening in valid_openings:
		if bool(opening.get("is_glass_window", false)):
			_add_glass_window_assembly(start_point, direction, floor_y, float(opening["start"]), float(opening["end"]), float(opening["bottom"]), float(opening["top"]))
		elif float(opening["bottom"]) < WINDOW_SILL_HEIGHT_METRES:
			_add_building_door_assembly(start_point, direction, floor_y, float(opening["start"]), float(opening["end"]), float(opening["bottom"]), float(opening["top"]))


func _add_building_door_assembly(start_point: Vector2, direction: Vector2, floor_y: float, opening_start: float, opening_end: float, opening_bottom: float, opening_top: float) -> void:
	var opening_width := opening_end - opening_start
	var opening_height := opening_top - opening_bottom
	if opening_width < 0.2 or opening_height < 0.2:
		return
	var door := BUILDING_DOOR_SCENE.instantiate() as Node3D
	if door == null:
		push_error("[BuildingShell] Could not instance the authored building door scene.")
		return
	var opening_centre := (opening_start + opening_end) * 0.5
	var centre_point := start_point + direction * opening_centre
	door.name = "BuildingDoor_%03d" % (_generated_doors.get_child_count() + 1)
	door.position = Vector3(centre_point.x, floor_y + opening_bottom, centre_point.y)
	door.rotation.y = atan2(-direction.y, direction.x)
	_generated_doors.add_child(door)
	if not bool(door.call("configure_dimensions", opening_width, opening_height, _selected_door_design, _selected_door_type)):
		door.queue_free()
		push_warning("[BuildingShell] Skipped a door whose generated opening dimensions were invalid.")
		return
	door.set_meta("door_floor_elevation_metres", floor_y)
	door.set_meta("door_opening_width_metres", opening_width)
	door.set_meta("door_opening_height_metres", opening_height)


func _add_glass_window_assembly(
	start_point: Vector2,
	direction: Vector2,
	floor_y: float,
	opening_start: float,
	opening_end: float,
	opening_bottom: float,
	opening_top: float
) -> void:
	var opening_width := opening_end - opening_start
	var opening_height := opening_top - opening_bottom
	if opening_width < 0.2 or opening_height < 0.2:
		return

	var window := GLASS_WINDOW_SCENE.instantiate() as Node3D
	if window == null:
		push_error("[BuildingShell] Could not instance the authored sliding glass window scene.")
		return
	if not bool(window.call("configure_dimensions", opening_width, opening_height)):
		window.free()
		push_warning("[BuildingShell] Skipped a window whose generated opening dimensions were invalid.")
		return

	var opening_centre := (opening_start + opening_end) * 0.5
	var centre_point := start_point + direction * opening_centre
	window.name = "SlidingGlassWindow_%02d" % (_generated_windows.get_child_count() + 1)
	window.position = Vector3(
		centre_point.x,
		floor_y + opening_bottom + opening_height * 0.5,
		centre_point.y
	)
	window.rotation.y = atan2(-direction.y, direction.x)
	window.set_meta("window_floor_elevation_metres", floor_y)
	_generated_windows.add_child(window)


func _edge_touches_corridor(edge: Dictionary, corridor_rectangles: Array) -> bool:
	var horizontal := bool(edge["horizontal"])
	var boundary := float(edge["boundary"])
	var edge_start := float(edge["start"])
	var edge_end := float(edge["end"])
	var tolerance := PARTITION_THICKNESS_METRES + 0.025
	for corridor_value in corridor_rectangles:
		var corridor: Rect2 = corridor_value
		var overlap: float
		var touches_lane: bool
		if horizontal:
			overlap = minf(edge_end, corridor.end.x) - maxf(edge_start, corridor.position.x)
			touches_lane = absf(boundary - corridor.position.y) <= tolerance or absf(boundary - corridor.end.y) <= tolerance
		else:
			overlap = minf(edge_end, corridor.end.y) - maxf(edge_start, corridor.position.y)
			touches_lane = absf(boundary - corridor.position.x) <= tolerance or absf(boundary - corridor.end.x) <= tolerance
		if touches_lane and overlap > 0.2:
			return true
	return false


func _add_full_wall(
	parent: Node3D,
	start_point: Vector2,
	end_point: Vector2,
	floor_y: float,
	thickness: float
) -> void:
	if start_point.distance_to(end_point) <= 0.08:
		return
	_add_wall_piece(parent, start_point, end_point, floor_y, WALL_HEIGHT_METRES, thickness)


func _add_wall_with_doorway(
	parent: Node3D,
	start_point: Vector2,
	end_point: Vector2,
	floor_y: float,
	requested_gap: float,
	thickness: float
) -> void:
	var total_length := start_point.distance_to(end_point)
	if total_length <= 0.08:
		return
	var available_gap := maxf(0.0, total_length - DOOR_EDGE_CLEARANCE_METRES)
	var openings: Array[Dictionary] = [{
		"offset": total_length * 0.5,
		"width": minf(requested_gap, available_gap),
		"bottom": 0.0,
		"height": DOOR_HEIGHT_METRES
	}]
	_add_wall_with_openings(parent, start_point, end_point, floor_y, thickness, openings)


func _add_wall_piece(
	parent: Node3D,
	start_point: Vector2,
	end_point: Vector2,
	bottom_y: float,
	height: float,
	thickness: float
) -> void:
	var length := start_point.distance_to(end_point)
	if length <= 0.05 or height <= 0.05:
		return
	var segment := WALL_SEGMENT_SCENE.instantiate() as Node3D
	if segment == null:
		push_error("[BuildingShell] Could not instance an authored wall segment.")
		return
	segment.position = Vector3(
		(start_point.x + end_point.x) * 0.5,
		bottom_y,
		(start_point.y + end_point.y) * 0.5
	)
	var direction := end_point - start_point
	segment.rotation.y = atan2(-direction.y, direction.x)
	segment.scale = Vector3(
		length,
		height / WALL_HEIGHT_METRES,
		thickness / WALL_THICKNESS_METRES
	)
	parent.add_child(segment)


func _set_wall_collision_enabled(wall_container: Node3D, enabled: bool) -> void:
	for wall_segment in wall_container.get_children():
		var collision_shape := wall_segment.get_node_or_null("WallCollisionBody/WallCollisionShape") as CollisionShape3D
		if collision_shape != null:
			collision_shape.set_deferred("disabled", not enabled or not wall_segment.visible)


func get_dimensions() -> Vector2:
	return Vector2(
		float(get_meta("building_width_metres", 0.0)),
		float(get_meta("building_depth_metres", 0.0))
	)


func get_building_shape() -> String:
	return str(get_meta("building_shape", "SQUARED"))


func get_room_count() -> int:
	return int(get_meta("rooms_per_floor", 0))
