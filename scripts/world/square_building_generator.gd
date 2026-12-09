extends RefCounted
## Independent Square perimeter strategy. The original straight building geometry
## is retained exactly; this module does not depend on the Circle generator.

static func append_opening_wall(owner: Node, tool: SurfaceTool, box: BoxMesh, axis: int, fixed: float, start: float, finish: float, windows: Array, entry: bool, entry_center: float, wall_height: float, floor_y: float, elevator: bool, balcony: Array, stair: bool) -> void:
	owner.call("_append_opening_wall", tool, box, axis, fixed, start, finish, windows, entry, entry_center, wall_height, floor_y, elevator, balcony, stair)

static func append_inner_cladding(owner: Node, tool: SurfaceTool, box: BoxMesh, axis: int, fixed: float, start: float, finish: float, windows: Array, entry: bool, entry_center: float, floor_y: float, balcony: Array) -> int:
	return int(owner.call("_append_interior_facade_cladding", tool, box, axis, fixed, start, finish, windows, entry, entry_center, floor_y, balcony))

static func append_window_frames(owner: Node, tool: SurfaceTool, box: BoxMesh, axis: int, fixed: float, centers: Array, floor_y: float) -> void:
	owner.call("_append_window_frame_and_record", tool, box, axis, fixed, centers, floor_y)

static func append_window_details(owner: Node, tool: SurfaceTool, box: BoxMesh, axis: int, fixed: float, centers: Array, floor_y: float) -> void:
	owner.call("_append_window_finish_details", tool, box, axis, fixed, centers, floor_y)

static func append_balcony_visuals(owner: Node, deck: SurfaceTool, metal: SurfaceTool, glass: SurfaceTool, collision: SurfaceTool, box: BoxMesh) -> void:
	owner.call("_append_balcony_visuals", deck, metal, glass, collision, box)

static func get_shell_radius(footprint: Vector2) -> float:
	return maxf(footprint.x, footprint.y) * 0.5

static func map_perimeter_point(point: Vector3, _footprint: Vector2) -> Vector3:
	return point

static func configure_building(building: Node3D, _footprint: Vector2) -> void:
	building.set_meta("building_shape", "Square")
	building.set_meta("building_shape_generator", "SquareBuildingGenerator")
	building.set_meta("building_shape_generator_version", 1)
	building.set_meta("building_shape_geometry_profile", "orthogonal_square_footprint")
	building.set_meta("circular_footprint_enabled", false)
	building.set_meta("circular_central_void", false)
