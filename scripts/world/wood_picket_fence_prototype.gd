extends Node3D
## Standalone, untextured vertical timber-picket fence geometry prototype.
## Geometry is assembled into four shared mesh batches; no per-picket nodes.

const MODULE_WIDTH := 4.0
const FENCE_HEIGHT := 1.65
const POST_WIDTH := 0.16
const POST_DEPTH := 0.16
const PICKET_COUNT := 12
const DECORATIVE_BOARD_COUNT := 5
const DECORATIVE_BOARD_WIDTH := 0.24
const DECORATIVE_BOARD_DEPTH := 0.095
const DECORATIVE_BOARD_HEIGHT := 1.42
const PICKET_WIDTH := 0.105
const PICKET_DEPTH := 0.075
const PICKET_BODY_HEIGHT := 1.30
const PICKET_TOP_RADIUS := 0.052
const RAIL_WIDTH := MODULE_WIDTH - POST_WIDTH * 2.0
const RAIL_HEIGHT := 0.10
const RAIL_DEPTH := 0.11
const RAIL_BOTTOM_Y := 0.42
const RAIL_TOP_Y := 1.16
const GREY_GEOMETRY := Color(0.68, 0.70, 0.72, 1.0)


func _ready() -> void:
	_build_prototype()


func _build_prototype() -> void:
	var geometry_material := StandardMaterial3D.new()
	geometry_material.resource_name = "Untextured_Fence_Geometry_Grey"
	geometry_material.albedo_color = GREY_GEOMETRY
	geometry_material.roughness = 0.82
	geometry_material.metallic = 0.0

	var posts := _new_surface()
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(POST_WIDTH, FENCE_HEIGHT, POST_DEPTH)
	for x in [-MODULE_WIDTH * 0.5 + POST_WIDTH * 0.5, MODULE_WIDTH * 0.5 - POST_WIDTH * 0.5]:
		_append_mesh(posts, post_mesh, Transform3D(Basis.IDENTITY, Vector3(x, FENCE_HEIGHT * 0.5, 0.0)))
	_add_batch("EndPosts", posts, geometry_material)

	var rails := _new_surface()
	var rail_mesh := BoxMesh.new()
	rail_mesh.size = Vector3(RAIL_WIDTH, RAIL_HEIGHT, RAIL_DEPTH)
	for y in [RAIL_BOTTOM_Y, RAIL_TOP_Y]:
		_append_mesh(rails, rail_mesh, Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)))
	_add_batch("SupportRails", rails, geometry_material)

	var pickets := _new_surface()
	var picket_body := BoxMesh.new()
	picket_body.size = Vector3(PICKET_WIDTH, PICKET_BODY_HEIGHT, PICKET_DEPTH)
	var rounded_tip := SphereMesh.new()
	rounded_tip.radius = PICKET_TOP_RADIUS
	rounded_tip.height = PICKET_TOP_RADIUS * 2.0
	rounded_tip.radial_segments = 8
	rounded_tip.rings = 4
	var usable_width := MODULE_WIDTH - POST_WIDTH * 2.0 - PICKET_WIDTH
	var spacing := usable_width / float(PICKET_COUNT - 1)
	var first_x := -usable_width * 0.5
	for index in range(PICKET_COUNT):
		var x := first_x + spacing * float(index)
		var body_centre_y := 0.16 + PICKET_BODY_HEIGHT * 0.5
		_append_mesh(pickets, picket_body, Transform3D(Basis.IDENTITY, Vector3(x, body_centre_y, 0.0)))
		var tip_y := 0.16 + PICKET_BODY_HEIGHT + PICKET_TOP_RADIUS * 0.35
		var tip_basis := Basis.IDENTITY.scaled(Vector3(1.0, 0.70, 1.0))
		_append_mesh(pickets, rounded_tip, Transform3D(tip_basis, Vector3(x, tip_y, 0.0)))
	_add_batch("VerticalPickets", pickets, geometry_material)

	var decorative_boards := _new_surface()
	var feature_board := BoxMesh.new()
	feature_board.size = Vector3(DECORATIVE_BOARD_WIDTH, DECORATIVE_BOARD_HEIGHT, DECORATIVE_BOARD_DEPTH)
	var feature_cap := SphereMesh.new()
	feature_cap.radius = DECORATIVE_BOARD_WIDTH * 0.5
	feature_cap.height = DECORATIVE_BOARD_WIDTH
	feature_cap.radial_segments = 10
	feature_cap.rings = 5
	var feature_spacing := (MODULE_WIDTH - POST_WIDTH * 2.0 - DECORATIVE_BOARD_WIDTH) / float(DECORATIVE_BOARD_COUNT - 1)
	for index in range(DECORATIVE_BOARD_COUNT):
		var x := -((DECORATIVE_BOARD_COUNT - 1) * feature_spacing) * 0.5 + feature_spacing * float(index)
		var board_y := 0.16 + DECORATIVE_BOARD_HEIGHT * 0.5
		_append_mesh(decorative_boards, feature_board, Transform3D(Basis.IDENTITY, Vector3(x, board_y, -0.012)))
		var cap_y := 0.16 + DECORATIVE_BOARD_HEIGHT
		var cap_basis := Basis.IDENTITY.scaled(Vector3(1.0, 0.55, 0.55))
		_append_mesh(decorative_boards, feature_cap, Transform3D(cap_basis, Vector3(x, cap_y, -0.012)))
	_add_batch("DecorativeFeatureBoards", decorative_boards, geometry_material)

	set_meta("prototype_type", "vertical_wood_picket_fence")
	set_meta("textured", false)
	set_meta("picket_count", PICKET_COUNT)
	set_meta("module_width_metres", MODULE_WIDTH)
	set_meta("fence_height_metres", FENCE_HEIGHT)
	set_meta("mesh_batch_count", 4)
	set_meta("decorative_board_count", DECORATIVE_BOARD_COUNT)
	set_meta("fence_style", "premium_hybrid_horizontal_rails_vertical_decorative_boards")


func _new_surface() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface


func _append_mesh(surface: SurfaceTool, source_mesh: Mesh, transform: Transform3D) -> void:
	surface.append_from(source_mesh, 0, transform)


func _add_batch(node_name: String, surface: SurfaceTool, material: Material) -> void:
	var mesh := surface.commit() as ArrayMesh
	if mesh == null:
		push_error("[WoodPicketFencePrototype] Failed to build mesh batch: " + node_name)
		return
	mesh.resource_name = "Untextured_" + node_name
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(instance)
