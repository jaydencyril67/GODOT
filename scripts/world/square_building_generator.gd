extends RefCounted
## Square-only perimeter strategy for the procedural building system.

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

static func configure_building(building: Node3D, _footprint: Vector2) -> void:
	building.set_meta("building_structure", "Square")
	building.set_meta("building_generator", "SquareBuildingGenerator")
	building.set_meta("building_generator_version", 1)
	building.set_meta("building_geometry_profile", "orthogonal_square_footprint")
