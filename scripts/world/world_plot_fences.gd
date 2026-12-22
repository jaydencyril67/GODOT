extends Node3D
## Shared, mobile-friendly timber fencing for all authored World plots.
## Nine local 2x2-plot clusters each use one panel and one post MultiMesh batch.

const WOOD_MATERIAL: StandardMaterial3D = preload("res://scenes/world/world_plot_wood_material.tres")

const EXPECTED_PLOT_COUNT := 30
const OPENING_CLEAR_WIDTH := 8.0
const GATE_POST_DIAMETER := 0.30
const POST_DIAMETER := 0.22
const FENCE_HEIGHT := 2.28
const MAX_PANEL_LENGTH := 2.40
const PANEL_END_CLEARANCE := 0.025
const COLLISION_DEPTH := 0.18
const BOARD_COUNT := 7
const BOARD_HEIGHT := 0.24
const BOARD_GAP := 0.045
const BOARD_DEPTH := 0.075
const RAIL_HEIGHT := 0.11
const RAIL_DEPTH := 0.13
const TOP_CAP_HEIGHT := 0.14
const TOP_CAP_DEPTH := 0.13
const RENDER_CHUNK_COLUMNS := 2
const RENDER_CHUNK_ROWS := 2
const FENCE_VISIBILITY_END := 260.0
const FENCE_VISIBILITY_END_MARGIN := 12.0

var _panel_transforms: Array[Transform3D] = []
var _panel_transforms_by_chunk: Dictionary = {}
var _post_records: Dictionary = {}
var _post_records_by_chunk: Dictionary = {}
var _chunk_plot_positions: Dictionary = {}
var _chunk_plot_bounds: Dictionary = {}
var _chunk_has_plot_bounds: Dictionary = {}
var _collision_records: Array[Dictionary] = []
var _opening_records: Array[Dictionary] = []


func _ready() -> void:
	call_deferred("_build_fence_network")


func _build_fence_network() -> void:
	if bool(get_meta("fence_network_built", false)):
		return
	var world := get_parent() as Node3D
	if not is_instance_valid(world):
		push_error("[WorldPlotFences] The fence network must be a child of the World scene.")
		return
	var plots := world.get_node_or_null("WorldPlots") as Node3D
	if not is_instance_valid(plots) or plots.get_child_count() != EXPECTED_PLOT_COUNT:
		push_error("[WorldPlotFences] Expected the authored 30-plot WorldPlots scene.")
		return

	for plot_index in range(plots.get_child_count()):
		var plot := plots.get_child(plot_index) as Node3D
		if not is_instance_valid(plot):
			push_error("[WorldPlotFences] A World plot is not a Node3D.")
			return
		var chunk_id := _get_render_chunk_id(plot_index)
		if not _panel_transforms_by_chunk.has(chunk_id):
			_panel_transforms_by_chunk[chunk_id] = []
			_post_records_by_chunk[chunk_id] = {}
			_chunk_plot_positions[chunk_id] = []
			_chunk_plot_bounds[chunk_id] = AABB()
			_chunk_has_plot_bounds[chunk_id] = false
		var chunk_positions: Array = _chunk_plot_positions[chunk_id]
		chunk_positions.append(global_transform.affine_inverse() * plot.global_position)
		_chunk_plot_positions[chunk_id] = chunk_positions
		_build_plot_fence(plot, chunk_id)

	var panel_mesh := _create_panel_mesh()
	if panel_mesh == null or _panel_transforms.is_empty() or _post_records.is_empty():
		push_error("[WorldPlotFences] Timber mesh generation produced no fence geometry.")
		return
	_add_batched_panels(panel_mesh)
	_add_batched_posts()
	_add_fence_collisions()

	set_meta("fence_network_built", true)
	set_meta("plots_fenced", EXPECTED_PLOT_COUNT)
	set_meta("gate_opening_count", _opening_records.size())
	set_meta("gate_opening_width_metres", OPENING_CLEAR_WIDTH)
	set_meta("gate_openings", _opening_records)
	set_meta("fence_height_metres", FENCE_HEIGHT)
	set_meta("fence_panel_count", _panel_transforms.size())
	set_meta("fence_post_count", _post_records.size())
	set_meta("fence_collision_segment_count", _collision_records.size())
	set_meta("fence_render_chunk_count", _panel_transforms_by_chunk.size())
	set_meta("fence_render_batch_count", _panel_transforms_by_chunk.size() * 2)
	set_meta("fence_render_chunking_strategy", "two_by_two_plot_clusters")
	set_meta("fence_visibility_distance_metres", FENCE_VISIBILITY_END)
	set_meta("fence_frustum_culling_enabled", true)
	set_meta("fence_distance_culling_enabled", true)
	set_meta("fence_occlusion_culling_eligible", true)
	set_meta("fence_shadow_rendering_disabled", true)
	set_meta("wood_material_path", "res://scenes/world/world_plot_wood_material.tres")
	set_meta("wood_color_texture_path", "res://Textures/Wood/WoodFloor034_1K-JPG_Color.jpg")


func _get_render_chunk_id(plot_index: int) -> int:
	var plot_row := floori(float(plot_index) / 6.0)
	var plot_column := plot_index % 6
	var chunk_row := floori(float(plot_row) / float(RENDER_CHUNK_ROWS))
	var chunk_column := floori(float(plot_column) / float(RENDER_CHUNK_COLUMNS))
	return chunk_row * 3 + chunk_column


func _build_plot_fence(plot: Node3D, chunk_id: int) -> void:
	var plot_id := str(plot.get_meta("plot_id", plot.name))
	var local_plot_transform: Transform3D = global_transform.affine_inverse() * plot.global_transform
	var local_plot_centre: Vector3 = local_plot_transform.origin
	var local_half_width := local_plot_transform.basis.x.length() * 0.5
	var local_half_depth := local_plot_transform.basis.z.length() * 0.5
	var plot_bounds := AABB(
		Vector3(local_plot_centre.x - local_half_width - 1.0, -0.1, local_plot_centre.z - local_half_depth - 1.0),
		Vector3((local_half_width + 1.0) * 2.0, FENCE_HEIGHT + 0.2, (local_half_depth + 1.0) * 2.0)
	)
	if bool(_chunk_has_plot_bounds[chunk_id]):
		var existing_bounds: AABB = _chunk_plot_bounds[chunk_id]
		_chunk_plot_bounds[chunk_id] = existing_bounds.merge(plot_bounds)
	else:
		_chunk_plot_bounds[chunk_id] = plot_bounds
		_chunk_has_plot_bounds[chunk_id] = true
	var centre := plot.global_position
	var plot_basis := plot.global_transform.basis
	var x_axis := plot_basis.x.normalized()
	var z_axis := plot_basis.z.normalized()
	var half_width := plot_basis.x.length() * 0.5
	var half_depth := plot_basis.z.length() * 0.5

	_add_plot_edge(plot_id, chunk_id, "north", centre - z_axis * half_depth, -z_axis, half_width * 2.0, true)
	_add_plot_edge(plot_id, chunk_id, "south", centre + z_axis * half_depth, z_axis, half_width * 2.0, true)
	_add_plot_edge(plot_id, chunk_id, "east", centre + x_axis * half_width, x_axis, half_depth * 2.0, false)
	_add_plot_edge(plot_id, chunk_id, "west", centre - x_axis * half_width, -x_axis, half_depth * 2.0, false)


func _add_plot_edge(
	plot_id: String,
	chunk_id: int,
	edge_name: String,
	edge_centre: Vector3,
	outward: Vector3,
	edge_length: float,
	has_gate_opening: bool
) -> void:
	var direction := Vector3.UP.cross(outward).normalized()
	var edge_start := edge_centre - direction * edge_length * 0.5
	var edge_end := edge_centre + direction * edge_length * 0.5

	if not has_gate_opening:
		_add_fence_span(plot_id, chunk_id, edge_name, edge_start, edge_end, direction, outward, false, false)
		return

	var jamb_centre_offset := OPENING_CLEAR_WIDTH * 0.5 + GATE_POST_DIAMETER * 0.5
	var left_jamb := edge_centre - direction * jamb_centre_offset
	var right_jamb := edge_centre + direction * jamb_centre_offset

	_add_fence_span(plot_id, chunk_id, edge_name, edge_start, left_jamb, direction, outward, false, true)
	_add_fence_span(plot_id, chunk_id, edge_name, right_jamb, edge_end, direction, outward, true, false)

	_opening_records.append({
		"plot_id": plot_id,
		"edge": edge_name,
		"clear_width_metres": OPENING_CLEAR_WIDTH,
		"left_jamb_centre": left_jamb,
		"right_jamb_centre": right_jamb
	})


func _add_fence_span(
	plot_id: String,
	chunk_id: int,
	edge_name: String,
	span_start: Vector3,
	span_end: Vector3,
	direction: Vector3,
	outward: Vector3,
	gate_at_start: bool,
	gate_at_end: bool
) -> void:
	var span_length := span_start.distance_to(span_end)
	if span_length <= 0.5:
		return
	var bay_count := maxi(1, ceili(span_length / MAX_PANEL_LENGTH))
	var bay_length := span_length / float(bay_count)
	var post_diameters: Array[float] = []

	for post_index in range(bay_count + 1):
		var post_position := span_start + direction * bay_length * float(post_index)
		var is_gate_post := (post_index == 0 and gate_at_start) or (post_index == bay_count and gate_at_end)
		var post_diameter := GATE_POST_DIAMETER if is_gate_post else POST_DIAMETER
		post_diameters.append(post_diameter)
		_register_post(chunk_id, post_position, post_diameter)

	for bay_index in range(bay_count):
		var start_position := span_start + direction * bay_length * float(bay_index)
		var end_position := span_start + direction * bay_length * float(bay_index + 1)
		var start_diameter := post_diameters[bay_index]
		var end_diameter := post_diameters[bay_index + 1]
		var panel_length := bay_length - (start_diameter + end_diameter) * 0.5 - PANEL_END_CLEARANCE
		if panel_length <= 0.1:
			continue
		var panel_centre := (start_position + end_position) * 0.5
		var world_basis := Basis(direction, Vector3.UP, outward).orthonormalized()
		world_basis = world_basis.scaled(Vector3(panel_length / MAX_PANEL_LENGTH, 1.0, 1.0))
		var world_transform := Transform3D(world_basis, panel_centre)
		var root_local_transform := global_transform.affine_inverse() * world_transform
		_panel_transforms.append(root_local_transform)
		var chunk_transforms: Array = _panel_transforms_by_chunk[chunk_id]
		chunk_transforms.append(root_local_transform)
		_panel_transforms_by_chunk[chunk_id] = chunk_transforms

	var collision_start_diameter := GATE_POST_DIAMETER if gate_at_start else POST_DIAMETER
	var collision_end_diameter := GATE_POST_DIAMETER if gate_at_end else POST_DIAMETER
	var collision_length := span_length + (collision_start_diameter + collision_end_diameter) * 0.5
	var endpoint_offset := (collision_end_diameter - collision_start_diameter) * 0.25
	var collision_centre := (span_start + span_end) * 0.5 + direction * endpoint_offset + Vector3.UP * (FENCE_HEIGHT * 0.5)
	var collision_basis := Basis(direction, Vector3.UP, outward).orthonormalized()
	var collision_transform := global_transform.affine_inverse() * Transform3D(collision_basis, collision_centre)
	var opening_side := "before" if gate_at_end else ("after" if gate_at_start else "")
	_collision_records.append({
		"plot_id": plot_id,
		"edge": edge_name,
		"opening_side": opening_side,
		"length": collision_length,
		"transform": collision_transform
	})


func _register_post(chunk_id: int, position: Vector3, diameter: float) -> void:
	var key := "%d:%d:%d" % [
		roundi(position.x * 1000.0),
		roundi(position.y * 1000.0),
		roundi(position.z * 1000.0)
	]
	if _post_records.has(key):
		var existing: Dictionary = _post_records[key]
		existing["diameter"] = maxf(float(existing["diameter"]), diameter)
	else:
		_post_records[key] = {
			"position": position,
			"diameter": diameter
		}
	var chunk_records: Dictionary = _post_records_by_chunk[chunk_id]
	if chunk_records.has(key):
		var chunk_existing: Dictionary = chunk_records[key]
		chunk_existing["diameter"] = maxf(float(chunk_existing["diameter"]), diameter)
	else:
		chunk_records[key] = {"position": position, "diameter": diameter}
	_post_records_by_chunk[chunk_id] = chunk_records


func _create_panel_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(WOOD_MATERIAL)
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE

	for board_index in range(BOARD_COUNT):
		var board_centre_y := 0.12 + BOARD_HEIGHT * 0.5 + float(board_index) * (BOARD_HEIGHT + BOARD_GAP)
		_append_box(surface, unit_box, Vector3(MAX_PANEL_LENGTH, BOARD_HEIGHT, BOARD_DEPTH), Vector3(0.0, board_centre_y, 0.0))

	for rail_y in [0.38, 1.08, 1.78]:
		_append_box(surface, unit_box, Vector3(MAX_PANEL_LENGTH, RAIL_HEIGHT, RAIL_DEPTH), Vector3(0.0, rail_y, -0.075))

	_append_box(surface, unit_box, Vector3(MAX_PANEL_LENGTH, TOP_CAP_HEIGHT, TOP_CAP_DEPTH), Vector3(0.0, 2.17, 0.0))
	surface.generate_normals()
	var mesh := surface.commit() as ArrayMesh
	if mesh != null:
		mesh.resource_name = "World_Timber_Fence_Panel_With_Three_Back_Rails"
	return mesh


func _append_box(surface: SurfaceTool, unit_box: BoxMesh, box_size: Vector3, centre: Vector3) -> void:
	var box_transform := Transform3D(Basis.IDENTITY.scaled(box_size), centre)
	surface.append_from(unit_box, 0, box_transform)


func _add_batched_panels(panel_mesh: ArrayMesh) -> void:
	var panels_root := Node3D.new()
	panels_root.name = "FencePanels"
	add_child(panels_root)
	var chunk_ids: Array = _panel_transforms_by_chunk.keys()
	chunk_ids.sort()
	for chunk_id_value in chunk_ids:
		var chunk_id := int(chunk_id_value)
		var chunk_transforms: Array = _panel_transforms_by_chunk[chunk_id]
		var chunk_centre := _get_chunk_centre(chunk_id)
		_add_chunk_multimesh(
			panels_root,
			"Chunk_%02d" % (chunk_id + 1),
			panel_mesh,
			chunk_transforms,
			chunk_centre,
			"panels",
			chunk_id
		)


func _add_batched_posts() -> void:
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.5
	post_mesh.bottom_radius = 0.5
	post_mesh.height = 1.0
	post_mesh.radial_segments = 12
	post_mesh.rings = 1
	post_mesh.resource_name = "World_Timber_Fence_Round_Post"
	var posts_root := Node3D.new()
	posts_root.name = "FencePosts"
	add_child(posts_root)
	var chunk_ids: Array = _post_records_by_chunk.keys()
	chunk_ids.sort()
	for chunk_id_value in chunk_ids:
		var chunk_id := int(chunk_id_value)
		var transforms: Array = []
		var chunk_records: Dictionary = _post_records_by_chunk[chunk_id]
		for record_value in chunk_records.values():
			var record: Dictionary = record_value
			var position: Vector3 = record["position"]
			var diameter := float(record["diameter"])
			var world_basis := Basis.IDENTITY.scaled(Vector3(diameter, FENCE_HEIGHT, diameter))
			var world_transform := Transform3D(world_basis, position + Vector3.UP * (FENCE_HEIGHT * 0.5))
			transforms.append(global_transform.affine_inverse() * world_transform)
		_add_chunk_multimesh(
			posts_root,
			"Chunk_%02d" % (chunk_id + 1),
			post_mesh,
			transforms,
			_get_chunk_centre(chunk_id),
			"posts",
			chunk_id
		)


func _get_chunk_centre(chunk_id: int) -> Vector3:
	var positions: Array = _chunk_plot_positions[chunk_id]
	var centre := Vector3.ZERO
	for position_value in positions:
		var plot_position: Vector3 = position_value
		centre += plot_position
	return centre / maxf(float(positions.size()), 1.0)


func _add_chunk_multimesh(
	parent: Node3D,
	node_name: String,
	mesh: Mesh,
	transforms: Array,
	chunk_centre: Vector3,
	component_name: String,
	chunk_id: int
) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	var chunk_inverse := Transform3D(Basis.IDENTITY, chunk_centre).affine_inverse()
	for index in range(transforms.size()):
		var root_local_transform: Transform3D = transforms[index]
		var chunk_local_transform := chunk_inverse * root_local_transform
		multimesh.set_instance_transform(index, chunk_local_transform)
	var chunk_bounds: AABB = _chunk_plot_bounds[chunk_id]
	chunk_bounds.position -= chunk_centre
	multimesh.custom_aabb = chunk_bounds.grow(1.0)

	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.position = chunk_centre
	instance.multimesh = multimesh
	instance.material_override = WOOD_MATERIAL
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	instance.visibility_range_begin = 0.0
	instance.visibility_range_end = FENCE_VISIBILITY_END
	instance.visibility_range_end_margin = FENCE_VISIBILITY_END_MARGIN
	instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	instance.ignore_occlusion_culling = false
	instance.set_meta("render_chunk", true)
	instance.set_meta("fence_component", component_name)
	instance.set_meta("visibility_range_end_metres", FENCE_VISIBILITY_END)
	instance.set_meta("frustum_culling_enabled", true)
	instance.set_meta("distance_culling_enabled", true)
	instance.set_meta("occlusion_culling_eligible", true)
	instance.set_meta("shadow_rendering_disabled", true)
	parent.add_child(instance)


func _add_fence_collisions() -> void:
	var body := StaticBody3D.new()
	body.name = "FenceCollision"
	body.collision_layer = 1
	body.collision_mask = 1
	body.set_meta("world_plot_fence_collision", true)
	body.set_meta("gate_opening_width_metres", OPENING_CLEAR_WIDTH)
	add_child(body)

	for index in range(_collision_records.size()):
		var record: Dictionary = _collision_records[index]
		var collision := CollisionShape3D.new()
		collision.name = "FenceSpan_%04d" % (index + 1)
		var box := BoxShape3D.new()
		box.size = Vector3(float(record["length"]), FENCE_HEIGHT, COLLISION_DEPTH)
		collision.shape = box
		collision.transform = record["transform"]
		collision.set_meta("plot_id", str(record["plot_id"]))
		collision.set_meta("fence_edge", str(record["edge"]))
		collision.set_meta("gate_opening_side", str(record["opening_side"]))
		collision.set_meta("gate_opening_clear_width_metres", OPENING_CLEAR_WIDTH if str(record["opening_side"]) != "" else 0.0)
		body.add_child(collision)
