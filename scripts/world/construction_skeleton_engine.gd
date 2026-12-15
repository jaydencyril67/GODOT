extends Node3D

const AuthoredSceneLoader = preload("res://scripts/core/authored_scene_loader.gd")
class_name ConstructionSkeletonEngine
## Temporary construction frame generator with batched static physics.
## It owns only temporary construction geometry and never modifies or replaces
## a finished building. It has no dependency on payments or plot pinning.

signal progress_changed(progress: float, stage: String)
signal construction_completed
signal workers_ready(worker_count: int)

const REALISTIC_HUMAN_SCENE_PATH := "res://scenes/realistic_human_character.tscn"
const WorkerActorScript = preload("res://scripts/world/fence_worker_actor.gd")
const WorkerProfilesScript = preload("res://scripts/world/construction_skeleton_worker_profiles.gd")

const DEFAULT_WIDTH_METRES := 10.0
const DEFAULT_DEPTH_METRES := 10.0
const DEFAULT_FLOOR_COUNT := 1
const DEFAULT_FLOOR_HEIGHT_METRES := 3.8
const MIN_DIMENSION_METRES := 2.0
const MAX_DIMENSION_METRES := 400.0
const MAX_FLOOR_COUNT := 30
const MIN_WORKER_COUNT := 1
const MAX_WORKER_COUNT := 50
const DEFAULT_WORKER_COUNT := 4
const MAX_GRID_LINES := 16
const MAX_COLUMN_COLLISION_BANDS := 4
const TARGET_GRID_SPACING_METRES := 6.0
const FOUNDATION_TOP_Y := 0.28
const FOUNDATION_FOOTING_HEIGHT := 0.56
const FOUNDATION_BEAM_HEIGHT := 0.34
const SLAB_THICKNESS := 0.18
const STRUCTURAL_EDGE_INSET := 0.75
const SCAFFOLD_INSET := 0.55
const NETTING_INSET := 0.18
const WORKER_EDGE_INSET := 0.85

var _configuration: Dictionary = {}
var _construction_root: Node3D
var _foundation_root: Node3D
var _frame_root: Node3D
var _scaffolding_root: Node3D
var _netting_root: Node3D
var _worker_root: Node3D
var _worker_ground: StaticBody3D
var _foundation_collision_body: StaticBody3D
var _worker_asset_loader: Node3D
var _worker_actors: Array[CharacterBody3D] = []
var _floor_records: Array[Dictionary] = []
var _x_grid_points: Array[float] = []
var _z_grid_points: Array[float] = []
var _foundation_data: Dictionary = {}

var _concrete_material: StandardMaterial3D
var _steel_material: StandardMaterial3D
var _netting_material: ShaderMaterial

var _configured := false
var _progress := 0.0
var _stage := "NOT CONFIGURED"
var _active_floor := -1
var _running := false
var _worker_loading := false
var _worker_asset_status := "not_requested"
var _worker_asset_error := ""
var _worker_load_generation := 0
var _duration_seconds := 90.0
var _elapsed_seconds := 0.0


func _ready() -> void:
	set_process(true)
	set_meta("construction_skeleton_system", "support_first_physics_engine_v2")
	set_meta("finished_building_mutation_enabled", false)
	set_meta("campus_integration_enabled", false)
	set_meta("physics_collision_enabled", true)
	set_meta("collision_strategy", "batched_static_trimesh_per_assembly")


func _process(delta: float) -> void:
	if not _running or not _configured:
		return
	_elapsed_seconds += maxf(delta, 0.0)
	set_progress(_elapsed_seconds / maxf(_duration_seconds, 0.1))
	if _progress >= 1.0:
		_running = false


## Accepts a read-only snapshot from a future caller.
## Supported keys: width_m, depth_m, floor_count, floor_height_m, spawn_workers.
## The caller remains responsible for payment, pinning, persistence and placement.
func configure_from_snapshot(snapshot: Dictionary) -> bool:
	reset()
	_configuration = _normalize_configuration(snapshot)
	_create_runtime_roots()
	_create_materials()
	_x_grid_points = _build_axis_points(float(_configuration.width_m), STRUCTURAL_EDGE_INSET)
	_z_grid_points = _build_axis_points(float(_configuration.depth_m), STRUCTURAL_EDGE_INSET)
	_build_foundation()
	_build_floor_structures()
	_configured = true
	set_meta("configured_width_m", float(_configuration.width_m))
	set_meta("configured_depth_m", float(_configuration.depth_m))
	set_meta("configured_floor_count", int(_configuration.floor_count))
	set_meta("configured_floor_height_m", float(_configuration.floor_height_m))
	set_meta("total_height_m", float(_configuration.floor_count) * float(_configuration.floor_height_m))
	set_meta("strict_footprint_containment", true)
	set_meta("construction_footprint_source", "four_pinned_flags")
	set_meta("construction_footprint_local_bounds", Rect2(
		Vector2(-float(_configuration.width_m) * 0.5, -float(_configuration.depth_m) * 0.5),
		Vector2(float(_configuration.width_m), float(_configuration.depth_m))
	))
	set_meta("temporary_geometry_only", true)
	set_meta("original_building_modified", false)
	set_progress(0.0)

	_create_worker_ground()
	_worker_asset_status = "loading"
	_worker_loading = true
	_worker_load_generation += 1
	var load_generation := _worker_load_generation
	if is_instance_valid(_worker_root):
		_worker_root.visible = true
		_worker_root.process_mode = Node.PROCESS_MODE_INHERIT
	call_deferred("_begin_worker_loading", load_generation)

	return true


## Drives the staged visual only. Values may be moved forwards or backwards,
## which also makes this API safe for a future save/resume integration.
func set_progress(value: float) -> void:
	if not _configured:
		return

	var previous_progress := _progress
	_progress = clampf(value, 0.0, 1.0)
	var floor_count := int(_configuration.floor_count)
	var stage_count := 1 + floor_count * 5
	var stage_cursor := _progress * float(stage_count)

	var foundation_progress := clampf(stage_cursor, 0.0, 1.0)
	_apply_foundation_progress(foundation_progress)

	_active_floor = -1
	_stage = "COMPLETE" if _progress >= 1.0 else "FOUNDATION"
	for floor_index in range(_floor_records.size()):
		var floor_stage_start := 1.0 + float(floor_index * 5)
		var columns_progress := clampf(stage_cursor - floor_stage_start, 0.0, 1.0)
		var connections_progress := clampf(stage_cursor - (floor_stage_start + 1.0), 0.0, 1.0)
		var primary_beams_progress := clampf(stage_cursor - (floor_stage_start + 2.0), 0.0, 1.0)
		var cross_beams_progress := clampf(stage_cursor - (floor_stage_start + 3.0), 0.0, 1.0)
		var slab_progress := clampf(stage_cursor - (floor_stage_start + 4.0), 0.0, 1.0)
		_apply_floor_progress(
			floor_index,
			columns_progress,
			connections_progress,
			primary_beams_progress,
			cross_beams_progress,
			slab_progress
		)

		if _active_floor < 0 and slab_progress < 1.0:
			_active_floor = floor_index
			if columns_progress < 1.0:
				_stage = "COLUMNS · FLOOR %d" % (floor_index + 1)
			elif connections_progress < 1.0:
				_stage = "COLUMN CONNECTIONS · FLOOR %d" % (floor_index + 1)
			elif primary_beams_progress < 1.0:
				_stage = "PRIMARY BEAMS · FLOOR %d" % (floor_index + 1)
			elif cross_beams_progress < 1.0:
				_stage = "CROSS BEAMS · FLOOR %d" % (floor_index + 1)
			else:
				_stage = "FLOOR SLAB · LEVEL %d" % (floor_index + 1)

	_update_worker_visibility()
	set_meta("construction_progress", _progress)
	set_meta("construction_stage", _stage)
	set_meta("active_floor", _active_floor)
	progress_changed.emit(_progress, _stage)

	if previous_progress < 1.0 and _progress >= 1.0:
		_running = false
		construction_completed.emit()


## Optional local demonstration clock. Campus integration can instead drive
## set_progress() from its own authoritative schedule.
func start_construction(duration_seconds: float = 90.0) -> bool:
	if not _configured:
		return false
	_elapsed_seconds = 0.0
	_duration_seconds = maxf(duration_seconds, 0.1)
	_running = true
	set_progress(0.0)
	return true


func pause_construction(paused: bool) -> void:
	_running = not paused and _configured and _progress < 1.0


func is_running() -> bool:
	return _running


func get_snapshot() -> Dictionary:
	var completed_floor_count := 0
	var scaffolded_floor_count := 0
	var netted_floor_count := 0
	for floor_record in _floor_records:
		if float(floor_record.get("slab_progress", 0.0)) >= 0.999:
			completed_floor_count += 1
		if float(floor_record.get("scaffold_progress", 0.0)) > 0.001:
			scaffolded_floor_count += 1
		if float(floor_record.get("netting_progress", 0.0)) > 0.001:
			netted_floor_count += 1

	return {
		"configured": _configured,
		"width_m": float(_configuration.get("width_m", 0.0)),
		"depth_m": float(_configuration.get("depth_m", 0.0)),
		"floor_count": int(_configuration.get("floor_count", 0)),
		"floor_height_m": float(_configuration.get("floor_height_m", DEFAULT_FLOOR_HEIGHT_METRES)),
		"total_height_m": float(_configuration.get("floor_count", 0)) * float(_configuration.get("floor_height_m", DEFAULT_FLOOR_HEIGHT_METRES)),
		"progress": _progress,
		"stage": _stage,
		"active_floor": _active_floor,
		"completed_floors": completed_floor_count,
		"scaffolded_floors": scaffolded_floor_count,
		"netted_floors": netted_floor_count,
		"worker_count": _worker_actors.size(),
		"requested_worker_count": int(_configuration.get("worker_count", DEFAULT_WORKER_COUNT)),
		"worker_loading": _worker_loading,
		"worker_asset_status": _worker_asset_status,
		"worker_asset_error": _worker_asset_error,
		"worker_root_visible": is_instance_valid(_worker_root) and _worker_root.is_visible_in_tree(),
		"worker_visible_count": _get_visible_worker_count(),
		"worker_model_visible_count": _get_visible_worker_model_count(),
		"worker_ground_ready": is_instance_valid(_worker_ground),
		"running": _running,
		"temporary_geometry_only": true,
		"original_building_modified": false,
		"campus_integration_enabled": false,
		"physics_enabled": is_instance_valid(_foundation_collision_body),
		"structural_collision_shape_count": _count_structural_collision_shapes(),
		"collision_strategy": "batched_static_trimesh_per_assembly"
	}


func get_footprint_containment_report() -> Dictionary:
	if not _configured:
		return {"configured": false, "inside": false, "violations": ["skeleton_not_configured"]}
	var half_width := float(_configuration.width_m) * 0.5
	var half_depth := float(_configuration.depth_m) * 0.5
	var violations: Array[String] = []
	var audited_geometry_count := 0
	var engine_inverse := global_transform.affine_inverse()

	if is_instance_valid(_construction_root):
		for geometry_value in _construction_root.find_children("*", "", true, false):
			if not (geometry_value is GeometryInstance3D):
				continue
			var geometry := geometry_value as GeometryInstance3D
			if is_instance_valid(_worker_root) and _worker_root.is_ancestor_of(geometry):
				continue
			var geometry_to_engine := engine_inverse * geometry.global_transform
			if geometry is MultiMeshInstance3D:
				var multi_instance := geometry as MultiMeshInstance3D
				if multi_instance.multimesh == null or multi_instance.multimesh.mesh == null:
					continue
				var local_aabb := multi_instance.multimesh.mesh.get_aabb()
				for instance_index in range(multi_instance.multimesh.instance_count):
					var instance_transform := geometry_to_engine * multi_instance.multimesh.get_instance_transform(instance_index)
					_audit_footprint_aabb(str(geometry.name), instance_index, local_aabb, instance_transform, half_width, half_depth, violations)
					audited_geometry_count += 1
			elif geometry is MeshInstance3D:
				var mesh_instance := geometry as MeshInstance3D
				if mesh_instance.mesh == null:
					continue
				_audit_footprint_aabb(str(geometry.name), -1, mesh_instance.mesh.get_aabb(), geometry_to_engine, half_width, half_depth, violations)
				audited_geometry_count += 1

	var audited_worker_count := 0
	for worker in _worker_actors:
		if not is_instance_valid(worker):
			continue
		audited_worker_count += 1
		var worker_local := to_local(worker.global_position)
		if absf(worker_local.x) > half_width - WORKER_EDGE_INSET + 0.001 or absf(worker_local.z) > half_depth - WORKER_EDGE_INSET + 0.001:
			violations.append("worker_outside_safe_footprint:" + worker.name)

	return {
		"configured": true,
		"inside": violations.is_empty() and audited_geometry_count > 0,
		"strict_boundary": "four_pinned_flags",
		"audited_geometry_count": audited_geometry_count,
		"audited_worker_count": audited_worker_count,
		"violations": violations,
		"footprint_width_m": half_width * 2.0,
		"footprint_depth_m": half_depth * 2.0
	}


func _audit_footprint_aabb(
	geometry_name: String,
	instance_index: int,
	local_aabb: AABB,
	geometry_transform: Transform3D,
	half_width: float,
	half_depth: float,
	violations: Array[String]
) -> void:
	for corner_index in range(8):
		var corner := Vector3(
			local_aabb.position.x + (local_aabb.size.x if (corner_index & 1) != 0 else 0.0),
			local_aabb.position.y + (local_aabb.size.y if (corner_index & 2) != 0 else 0.0),
			local_aabb.position.z + (local_aabb.size.z if (corner_index & 4) != 0 else 0.0)
		)
		var point := geometry_transform * corner
		if absf(point.x) > half_width + 0.01 or absf(point.z) > half_depth + 0.01:
			violations.append("%s[%d]" % [geometry_name, instance_index])
			return


func reset() -> void:
	_worker_load_generation += 1
	_running = false
	_configured = false
	_progress = 0.0
	_stage = "NOT CONFIGURED"
	_active_floor = -1
	_elapsed_seconds = 0.0
	_worker_loading = false
	_worker_asset_status = "not_requested"
	_worker_asset_error = ""
	_worker_actors.clear()
	_foundation_collision_body = null
	_floor_records.clear()
	_x_grid_points.clear()
	_z_grid_points.clear()
	_foundation_data.clear()
	_configuration.clear()

	if is_instance_valid(_construction_root):
		_construction_root.free()
	_construction_root = null
	_foundation_root = null
	_frame_root = null
	_scaffolding_root = null
	_netting_root = null
	_worker_root = null
	_worker_ground = null
	_worker_asset_loader = null


func _normalize_configuration(snapshot: Dictionary) -> Dictionary:
	var width_value := float(snapshot.get("width_m", snapshot.get("width", DEFAULT_WIDTH_METRES)))
	var depth_value := float(snapshot.get("depth_m", snapshot.get("depth", DEFAULT_DEPTH_METRES)))
	var floor_count_value := int(snapshot.get("floor_count", snapshot.get("floors", DEFAULT_FLOOR_COUNT)))
	var floor_height_value := float(snapshot.get("floor_height_m", snapshot.get("floor_height", DEFAULT_FLOOR_HEIGHT_METRES)))
	if floor_height_value <= 0.1:
		floor_height_value = DEFAULT_FLOOR_HEIGHT_METRES

	return {
		"width_m": clampf(width_value, MIN_DIMENSION_METRES, MAX_DIMENSION_METRES),
		"depth_m": clampf(depth_value, MIN_DIMENSION_METRES, MAX_DIMENSION_METRES),
		"floor_count": clampi(floor_count_value, 1, MAX_FLOOR_COUNT),
		"floor_height_m": clampf(floor_height_value, 2.0, 8.0),
		"worker_count": clampi(int(snapshot.get("worker_count", DEFAULT_WORKER_COUNT)), MIN_WORKER_COUNT, MAX_WORKER_COUNT)
	}


func _create_runtime_roots() -> void:
	_construction_root = Node3D.new()
	_construction_root.name = "Temporary_Construction_Skeleton"
	add_child(_construction_root)

	_foundation_root = _make_root("Foundation", _construction_root)
	_foundation_collision_body = _create_static_body("Foundation_Physics", _foundation_root)
	_frame_root = _make_root("Structural_Frame", _construction_root)
	_scaffolding_root = _make_root("Scaffolding", _construction_root)
	_netting_root = _make_root("Safety_Netting", _construction_root)
	_worker_root = _make_root("Worker_Crew", _construction_root)
	_worker_root.visible = true
	_worker_root.process_mode = Node.PROCESS_MODE_INHERIT


func _make_root(root_name: String, parent: Node3D) -> Node3D:
	var result := Node3D.new()
	result.name = root_name
	parent.add_child(result)
	return result


func _create_static_body(body_name: String, parent: Node3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = 1
	body.collision_mask = 1
	body.input_ray_pickable = false
	body.add_to_group("construction_skeleton_physics")
	parent.add_child(body)
	return body


func _create_materials() -> void:
	_concrete_material = StandardMaterial3D.new()
	_concrete_material.albedo_color = Color("#969B9E")
	_concrete_material.roughness = 0.90
	_concrete_material.metallic = 0.02

	_steel_material = StandardMaterial3D.new()
	_steel_material.albedo_color = Color("#515D66")
	_steel_material.roughness = 0.72
	_steel_material.metallic = 0.48

	var net_shader := Shader.new()
	net_shader.code = """
shader_type spatial;
render_mode blend_mix, cull_disabled;

uniform vec4 net_tint : source_color = vec4(0.08, 0.38, 0.18, 0.62);

void fragment() {
	vec2 mesh_cell = abs(fract(UV * vec2(34.0, 24.0)) - vec2(0.5));
	float strand = 1.0 - smoothstep(0.41, 0.48, max(mesh_cell.x, mesh_cell.y));
	ALBEDO = net_tint.rgb;
	ROUGHNESS = 1.0;
	ALPHA = net_tint.a * strand;
}
"""
	_netting_material = ShaderMaterial.new()
	_netting_material.shader = net_shader


func _build_axis_points(dimension: float, requested_inset: float = 0.0) -> Array[float]:
	var safe_inset := minf(maxf(requested_inset, 0.0), dimension * 0.25)
	var half_span := maxf(dimension * 0.5 - safe_inset, 0.05)
	var usable_span := half_span * 2.0
	var span_count := clampi(int(ceil(usable_span / TARGET_GRID_SPACING_METRES)), 1, MAX_GRID_LINES - 1)
	var points: Array[float] = []
	for point_index in range(span_count + 1):
		points.append(lerpf(-half_span, half_span, float(point_index) / float(span_count)))
	return points


func _build_foundation() -> void:
	var footing_width := _get_column_width()
	var footing_depth := FOUNDATION_FOOTING_HEIGHT
	var footing_transforms: Array[Transform3D] = []
	for x_value in _x_grid_points:
		for z_value in _z_grid_points:
			footing_transforms.append(
				Transform3D(
					Basis.from_scale(Vector3(footing_width * 1.55, footing_depth, footing_width * 1.55)),
					Vector3(x_value, 0.02, z_value)
				)
			)
	var footing_instance := _make_box_multimesh(
		"Pad_Footings",
		_foundation_root,
		footing_transforms,
		_concrete_material
	)

	var grade_beam_height := FOUNDATION_BEAM_HEIGHT
	var grade_beam_width := clampf(footing_width * 0.82, 0.28, 0.55)
	var grade_x_definitions := _make_grid_line_definitions(
		"x", _x_grid_points, _z_grid_points, FOUNDATION_TOP_Y - grade_beam_height * 0.5,
		grade_beam_width, grade_beam_height
	)
	var grade_z_definitions := _make_grid_line_definitions(
		"z", _x_grid_points, _z_grid_points, FOUNDATION_TOP_Y - grade_beam_height * 0.5,
		grade_beam_width, grade_beam_height
	)
	var grade_x_transforms := _make_line_transforms(grade_x_definitions, 1.0)
	var grade_z_transforms := _make_line_transforms(grade_z_definitions, 1.0)
	var grade_x_instance := _make_box_multimesh(
		"Ground_Beams_X",
		_foundation_root,
		grade_x_transforms,
		_concrete_material
	)
	var grade_z_instance := _make_box_multimesh(
		"Ground_Beams_Z",
		_foundation_root,
		grade_z_transforms,
		_concrete_material
	)

	var starter_bar_transforms: Array[Transform3D] = []
	var bar_radius := clampf(footing_width * 0.035, 0.035, 0.065)
	for x_value in _x_grid_points:
		for z_value in _z_grid_points:
			for bar_offset in [
				Vector2(-0.13, -0.13), Vector2(0.13, -0.13),
				Vector2(-0.13, 0.13), Vector2(0.13, 0.13)
			]:
				starter_bar_transforms.append(
					Transform3D(
						Basis.from_scale(Vector3(bar_radius, 0.92, bar_radius)),
						Vector3(x_value + bar_offset.x, FOUNDATION_TOP_Y + 0.36, z_value + bar_offset.y)
					)
				)
	var rebar_instance := _make_box_multimesh(
		"Column_Rebar_Starter_Bars",
		_foundation_root,
		starter_bar_transforms,
		_steel_material
	)

	_foundation_root.set_meta("footing_count", footing_transforms.size())
	_foundation_root.set_meta("grade_beam_count", grade_x_definitions.size() + grade_z_definitions.size())
	_foundation_root.set_meta("starter_rebar_count", starter_bar_transforms.size())
	_foundation_root.set_meta("foundation_type", "isolated_pad_footings_with_ground_beams_and_column_starters")
	_foundation_data = {
		"footings": footing_instance,
		"footing_transforms": footing_transforms,
		"grade_x": grade_x_instance,
		"grade_x_defs": grade_x_definitions,
		"grade_x_transforms": grade_x_transforms,
		"grade_z": grade_z_instance,
		"grade_z_defs": grade_z_definitions,
		"grade_z_transforms": grade_z_transforms,
		"rebar": rebar_instance,
		"footing_progress": -1.0,
		"beam_progress": -1.0
	}


func _build_floor_structures() -> void:
	_floor_records.clear()
	var floor_count := int(_configuration.floor_count)
	var floor_height := float(_configuration.floor_height_m)
	var base_y := FOUNDATION_TOP_Y

	for floor_index in range(floor_count):
		var floor_number := floor_index + 1
		var floor_root := _make_root("Floor_%02d" % floor_number, _frame_root)
		var collision_body := _create_static_body("Structural_Physics", floor_root)
		var scaffold_floor_root := _make_root("Floor_%02d" % floor_number, _scaffolding_root)
		var scaffold_collision_body := _create_static_body("Scaffold_Physics", scaffold_floor_root)
		var net_floor_root := _make_root("Floor_%02d" % floor_number, _netting_root)
		var floor_base_y := base_y + float(floor_index) * floor_height
		var beam_height := clampf(floor_height * 0.115, 0.34, 0.56)
		var beam_width := clampf(_get_minimum_grid_spacing() * 0.105, 0.30, 0.72)
		var column_width := _get_column_width()

		var column_definitions: Array[Dictionary] = []
		for x_value in _x_grid_points:
			for z_value in _z_grid_points:
				column_definitions.append({"x": x_value, "z": z_value})
		var column_instance := _make_box_multimesh(
			"Concrete_Columns",
			floor_root,
			_make_column_transforms(column_definitions, floor_base_y, floor_height, column_width, 1.0),
			_concrete_material
		)

		var beam_y := floor_base_y + floor_height - beam_height * 0.5
		var beam_x_definitions := _make_grid_line_definitions(
			"x", _x_grid_points, _z_grid_points, beam_y, beam_width, beam_height
		)
		var beam_z_definitions := _make_grid_line_definitions(
			"z", _x_grid_points, _z_grid_points, beam_y, beam_width, beam_height
		)
		var beam_x_instance := _make_box_multimesh(
			"Structural_Beams_X",
			floor_root,
			_make_line_transforms(beam_x_definitions, 1.0),
			_concrete_material
		)
		var beam_z_instance := _make_box_multimesh(
			"Structural_Beams_Z",
			floor_root,
			_make_line_transforms(beam_z_definitions, 1.0),
			_concrete_material
		)

		var joint_width := clampf(column_width * 1.65, 0.42, 1.25)
		var joint_height := beam_height * 1.15
		var joint_transforms := _make_joint_transforms(
			column_definitions, beam_y, joint_width, joint_height, 1.0
		)
		var column_connections := _make_box_multimesh(
			"Column_Head_Connections",
			floor_root,
			joint_transforms,
			_steel_material
		)

		var slab := _make_box_mesh_instance(
			"Reinforced_Concrete_Slab",
			floor_root,
			_concrete_material
		)
		slab.scale = Vector3(float(_configuration.width_m), SLAB_THICKNESS, float(_configuration.depth_m))
		slab.position = Vector3(0.0, floor_base_y + floor_height - SLAB_THICKNESS * 0.5, 0.0)
		slab.visible = false
		slab.set_meta("level_number", floor_number)
		slab.set_meta("acts_as_roof_when_final_level", floor_index == floor_count - 1)

		var scaffold_width := maxf(float(_configuration.width_m) * 0.5 - SCAFFOLD_INSET, 0.05)
		var scaffold_depth := maxf(float(_configuration.depth_m) * 0.5 - SCAFFOLD_INSET, 0.05)
		var scaffold_pole_definitions := _make_perimeter_pole_definitions(scaffold_width, scaffold_depth)
		var scaffold_poles := _make_box_multimesh(
			"Scaffold_Standards",
			scaffold_floor_root,
			_make_scaffold_pole_transforms(scaffold_pole_definitions, floor_base_y, floor_height, 1.0),
			_steel_material
		)
		var scaffold_rail_definitions := _make_scaffold_rail_definitions(
			scaffold_width, scaffold_depth, floor_base_y, floor_height
		)
		var scaffold_rails := _make_box_multimesh(
			"Scaffold_Ledgers_And_Guardrails",
			scaffold_floor_root,
			_make_line_transforms(scaffold_rail_definitions, 1.0),
			_steel_material
		)
		var platform_definitions := _make_scaffold_platform_definitions(
			scaffold_width, scaffold_depth, floor_base_y, floor_height
		)
		var scaffold_platforms := _make_box_multimesh(
			"Scaffold_Working_Platforms",
			scaffold_floor_root,
			_make_platform_transforms(platform_definitions, 1.0),
			_steel_material
		)

		var net_panels := _create_netting_panels(
			net_floor_root,
			maxf(float(_configuration.width_m) - NETTING_INSET * 2.0, 0.1),
			maxf(float(_configuration.depth_m) - NETTING_INSET * 2.0, 0.1),
			floor_base_y,
			floor_height
		)

		_floor_records.append({
			"floor_index": floor_index,
			"floor_root": floor_root,
			"collision_body": collision_body,
			"scaffold_root": scaffold_floor_root,
			"scaffold_collision_body": scaffold_collision_body,
			"net_root": net_floor_root,
			"columns": column_instance,
			"column_defs": column_definitions,
			"column_connections": column_connections,
			"joint_defs": column_definitions,
			"joint_transforms": joint_transforms,
			"joint_y": beam_y,
			"joint_width": joint_width,
			"joint_height": joint_height,
			"beam_x": beam_x_instance,
			"beam_x_defs": beam_x_definitions,
			"beam_z": beam_z_instance,
			"beam_z_defs": beam_z_definitions,
			"slab": slab,
			"scaffold_poles": scaffold_poles,
			"scaffold_pole_defs": scaffold_pole_definitions,
			"scaffold_rails": scaffold_rails,
			"scaffold_rail_defs": scaffold_rail_definitions,
			"scaffold_platforms": scaffold_platforms,
			"scaffold_platform_defs": platform_definitions,
			"net_panels": net_panels,
			"base_y": floor_base_y,
			"floor_height": floor_height,
			"column_width": column_width,
			"beam_height": beam_height,
			"beam_width": beam_width,
			"columns_progress": -1.0,
			"connections_progress": -1.0,
			"primary_beams_progress": -1.0,
			"cross_beams_progress": -1.0,
			"slab_progress": -1.0,
			"scaffold_progress": -1.0,
			"netting_progress": -1.0
		})


func _apply_foundation_progress(value: float) -> void:
	if _foundation_data.is_empty():
		return
	var footing_progress := clampf(value / 0.62, 0.0, 1.0)
	var beam_progress := clampf((value - 0.22) / 0.78, 0.0, 1.0)

	if not is_equal_approx(float(_foundation_data.get("footing_progress", -1.0)), footing_progress):
		var footings := _foundation_data.get("footings") as MultiMeshInstance3D
		if is_instance_valid(footings) and footings.multimesh != null:
			footings.visible = footing_progress > 0.001
			if footings.visible:
				var definitions: Array = []
				for x_value in _x_grid_points:
					for z_value in _z_grid_points:
						definitions.append({"x": x_value, "z": z_value})
				for index in range(definitions.size()):
					var point: Dictionary = definitions[index]
					var scale_factor := maxf(footing_progress, 0.001)
					var full_width := _get_column_width() * 1.55
					var footing_transform := Transform3D(
						Basis.from_scale(Vector3(full_width * scale_factor, FOUNDATION_FOOTING_HEIGHT * footing_progress, full_width * scale_factor)),
						Vector3(float(point.x), 0.02, float(point.z))
					)
					footings.multimesh.set_instance_transform(index, footing_transform)
		var rebar := _foundation_data.get("rebar") as MultiMeshInstance3D
		if is_instance_valid(rebar):
			rebar.visible = footing_progress >= 0.72
		_foundation_data["footing_progress"] = footing_progress

	if not is_equal_approx(float(_foundation_data.get("beam_progress", -1.0)), beam_progress):
		var grade_x := _foundation_data.get("grade_x") as MultiMeshInstance3D
		var grade_x_defs: Array = _foundation_data.get("grade_x_defs", [])
		_apply_growing_lines(grade_x, grade_x_defs, beam_progress)
		var grade_z := _foundation_data.get("grade_z") as MultiMeshInstance3D
		var grade_z_defs: Array = _foundation_data.get("grade_z_defs", [])
		_apply_growing_lines(grade_z, grade_z_defs, beam_progress)
		_foundation_data["beam_progress"] = beam_progress

	var foundation_complete := value >= 0.999
	var foundation_transforms: Array[Transform3D] = []
	if foundation_complete:
		for transform_value in _foundation_data.get("footing_transforms", []):
			foundation_transforms.append(transform_value)
		for transform_value in _foundation_data.get("grade_x_transforms", []):
			foundation_transforms.append(transform_value)
		for transform_value in _foundation_data.get("grade_z_transforms", []):
			foundation_transforms.append(transform_value)
	_sync_collision_shape(
		_foundation_collision_body,
		"Foundation_Assembly",
		foundation_transforms,
		foundation_complete
	)


func _apply_floor_progress(
	floor_index: int,
	columns_progress: float,
	connections_progress: float,
	primary_beams_progress: float,
	cross_beams_progress: float,
	slab_progress: float
) -> void:
	if floor_index < 0 or floor_index >= _floor_records.size():
		return
	var record: Dictionary = _floor_records[floor_index]
	var floor_height := float(record.get("floor_height", DEFAULT_FLOOR_HEIGHT_METRES))
	var base_y := float(record.get("base_y", FOUNDATION_TOP_Y))
	var column_width := float(record.get("column_width", 0.4))
	var width := float(_configuration.width_m)
	var depth := float(_configuration.depth_m)
	var collision_body := record.get("collision_body") as StaticBody3D

	if not is_equal_approx(float(record.get("columns_progress", -1.0)), columns_progress):
		var columns := record.get("columns") as MultiMeshInstance3D
		var column_defs: Array = record.get("column_defs", [])
		if is_instance_valid(columns) and columns.multimesh != null:
			columns.visible = columns_progress > 0.001
			if columns.visible:
				var current_height := maxf(floor_height * columns_progress, 0.025)
				for index in range(column_defs.size()):
					var point: Dictionary = column_defs[index]
					columns.multimesh.set_instance_transform(
						index,
						Transform3D(
							Basis.from_scale(Vector3(column_width, current_height, column_width)),
							Vector3(float(point.x), base_y + current_height * 0.5, float(point.z))
						)
					)
		_sync_column_lift_collisions(record, columns_progress)
		record["columns_progress"] = columns_progress

	if not is_equal_approx(float(record.get("connections_progress", -1.0)), connections_progress):
		var connections := record.get("column_connections") as MultiMeshInstance3D
		var joint_defs: Array = record.get("joint_defs", [])
		var joint_y := float(record.get("joint_y", base_y + floor_height))
		var joint_width := float(record.get("joint_width", 0.5))
		var joint_height := float(record.get("joint_height", 0.4))
		if is_instance_valid(connections) and connections.multimesh != null:
			connections.visible = connections_progress > 0.001
			if connections.visible:
				var joint_transforms := _make_joint_transforms(
					joint_defs, joint_y, joint_width, joint_height, connections_progress
				)
				for index in range(joint_transforms.size()):
					connections.multimesh.set_instance_transform(index, joint_transforms[index])
		_sync_collision_shape(
			collision_body,
			"Column_Head_Connections",
			record.get("joint_transforms", []),
			connections_progress >= 0.999
		)
		record["connections_progress"] = connections_progress

	if not is_equal_approx(float(record.get("primary_beams_progress", -1.0)), primary_beams_progress):
		_apply_grid_lines_by_span(
			record.get("beam_x") as MultiMeshInstance3D,
			record.get("beam_x_defs", []),
			primary_beams_progress,
			collision_body,
			"Primary_Beams"
		)
		record["primary_beams_progress"] = primary_beams_progress

	if not is_equal_approx(float(record.get("cross_beams_progress", -1.0)), cross_beams_progress):
		_apply_grid_lines_by_span(
			record.get("beam_z") as MultiMeshInstance3D,
			record.get("beam_z_defs", []),
			cross_beams_progress,
			collision_body,
			"Cross_Beams"
		)
		record["cross_beams_progress"] = cross_beams_progress

	if not is_equal_approx(float(record.get("slab_progress", -1.0)), slab_progress):
		var slab := record.get("slab") as MeshInstance3D
		if is_instance_valid(slab):
			slab.visible = slab_progress > 0.001
			slab.scale = Vector3(width * maxf(slab_progress, 0.001), SLAB_THICKNESS, depth * maxf(slab_progress, 0.001))
		var slab_transform := Transform3D(
			Basis.from_scale(Vector3(width, SLAB_THICKNESS, depth)),
			Vector3(0.0, base_y + floor_height - SLAB_THICKNESS * 0.5, 0.0)
		)
		_sync_collision_shape(
			collision_body,
			"Reinforced_Concrete_Slab",
			[slab_transform],
			slab_progress >= 0.999
		)
		record["slab_progress"] = slab_progress

	var scaffold_progress := maxf(
		columns_progress,
		maxf(connections_progress, maxf(primary_beams_progress, maxf(cross_beams_progress, slab_progress)))
	)
	if not is_equal_approx(float(record.get("scaffold_progress", -1.0)), scaffold_progress):
		_apply_scaffold_progress(record, scaffold_progress)
		var scaffold_complete := scaffold_progress >= 0.999
		var scaffold_transforms: Array[Transform3D] = []
		if scaffold_complete:
			for transform_value in _make_scaffold_pole_transforms(
				record.get("scaffold_pole_defs", []),
				base_y,
				floor_height,
				1.0
			):
				scaffold_transforms.append(transform_value)
			for transform_value in _make_line_transforms(record.get("scaffold_rail_defs", []), 1.0):
				scaffold_transforms.append(transform_value)
			for transform_value in _make_platform_transforms(record.get("scaffold_platform_defs", []), 1.0):
				scaffold_transforms.append(transform_value)
		_sync_collision_shape(
			record.get("scaffold_collision_body") as StaticBody3D,
			"Scaffold_Assembly",
			scaffold_transforms,
			scaffold_complete
		)
		record["scaffold_progress"] = scaffold_progress

	var netting_progress := clampf((scaffold_progress - 0.35) / 0.45, 0.0, 1.0)
	if not is_equal_approx(float(record.get("netting_progress", -1.0)), netting_progress):
		_apply_netting_progress(record, netting_progress)
		record["netting_progress"] = netting_progress

	_floor_records[floor_index] = record


func _sync_column_lift_collisions(record: Dictionary, progress: float) -> void:
	var collision_body := record.get("collision_body") as StaticBody3D
	var definitions: Array = record.get("column_defs", [])
	var base_y := float(record.get("base_y", FOUNDATION_TOP_Y))
	var floor_height := float(record.get("floor_height", DEFAULT_FLOOR_HEIGHT_METRES))
	var column_width := float(record.get("column_width", 0.4))
	var completed_lifts := clampi(
		int(floorf(progress * float(MAX_COLUMN_COLLISION_BANDS) + 0.0001)),
		0,
		MAX_COLUMN_COLLISION_BANDS
	)
	for lift_index in range(MAX_COLUMN_COLLISION_BANDS):
		var shape_name := "Column_Lift_%02d" % (lift_index + 1)
		var should_exist := lift_index < completed_lifts
		var existing := collision_body.get_node_or_null(shape_name) as CollisionShape3D
		if should_exist and not is_instance_valid(existing):
			var lift_transforms := _make_column_lift_transforms(
				definitions, base_y, floor_height, column_width, lift_index, MAX_COLUMN_COLLISION_BANDS
			)
			_sync_collision_shape(collision_body, shape_name, lift_transforms, true)
		elif not should_exist and is_instance_valid(existing):
			_sync_collision_shape(collision_body, shape_name, [], false)


func _make_column_lift_transforms(
	definitions: Array,
	base_y: float,
	floor_height: float,
	column_width: float,
	lift_index: int,
	lift_count: int
) -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	var band_height := floor_height / float(maxi(lift_count, 1))
	var center_y := base_y + (float(lift_index) + 0.5) * band_height
	for definition_value in definitions:
		var definition: Dictionary = definition_value
		transforms.append(
			Transform3D(
				Basis.from_scale(Vector3(column_width, band_height, column_width)),
				Vector3(float(definition.x), center_y, float(definition.z))
			)
		)
	return transforms


func _count_structural_collision_shapes() -> int:
	var count := _count_collision_shapes_in(_foundation_collision_body)
	for record_value in _floor_records:
		var record: Dictionary = record_value
		count += _count_collision_shapes_in(record.get("collision_body") as Node)
		count += _count_collision_shapes_in(record.get("scaffold_collision_body") as Node)
	return count


func _count_collision_shapes_in(parent: Node) -> int:
	if not is_instance_valid(parent):
		return 0
	var count := 1 if parent is CollisionShape3D else 0
	for child in parent.get_children():
		count += _count_collision_shapes_in(child)
	return count

func _apply_scaffold_progress(record: Dictionary, value: float) -> void:
	var standards_progress := clampf(value / 0.35, 0.0, 1.0)
	var ledgers_progress := clampf((value - 0.35) / 0.30, 0.0, 1.0)
	var platforms_progress := clampf((value - 0.65) / 0.35, 0.0, 1.0)
	var poles := record.get("scaffold_poles") as MultiMeshInstance3D
	var pole_defs: Array = record.get("scaffold_pole_defs", [])
	if is_instance_valid(poles) and poles.multimesh != null:
		poles.visible = standards_progress > 0.001
		if poles.visible:
			var floor_height := float(record.get("floor_height", DEFAULT_FLOOR_HEIGHT_METRES))
			var base_y := float(record.get("base_y", FOUNDATION_TOP_Y))
			for index in range(pole_defs.size()):
				var point: Dictionary = pole_defs[index]
				var current_height := maxf(floor_height * standards_progress, 0.025)
				poles.multimesh.set_instance_transform(
					index,
					Transform3D(
						Basis.from_scale(Vector3(0.075, current_height, 0.075)),
						Vector3(float(point.x), base_y + current_height * 0.5, float(point.z))
					)
				)

	var rails := record.get("scaffold_rails") as MultiMeshInstance3D
	_apply_growing_lines(rails, record.get("scaffold_rail_defs", []), ledgers_progress)
	var platforms := record.get("scaffold_platforms") as MultiMeshInstance3D
	_apply_growing_lines(platforms, record.get("scaffold_platform_defs", []), platforms_progress)


func _apply_netting_progress(record: Dictionary, value: float) -> void:
	var net_panels: Array = record.get("net_panels", [])
	var floor_height := float(record.get("floor_height", DEFAULT_FLOOR_HEIGHT_METRES))
	var base_y := float(record.get("base_y", FOUNDATION_TOP_Y))
	for panel_value in net_panels:
		var panel := panel_value as MeshInstance3D
		if not is_instance_valid(panel):
			continue
		panel.visible = value > 0.001
		panel.scale = Vector3.ONE
		panel.scale.y = maxf(value, 0.001)
		panel.position.y = base_y + floor_height * value * 0.5


func _make_grid_line_definitions(
	axis: String,
	x_points: Array[float],
	z_points: Array[float],
	y: float,
	line_width: float,
	line_height: float
) -> Array[Dictionary]:
	var definitions: Array[Dictionary] = []
	if axis == "x":
		for z_value in z_points:
			for span_index in range(x_points.size() - 1):
				var start_x := x_points[span_index]
				var span_length := x_points[span_index + 1] - start_x
				definitions.append({
					"axis": "x",
					"span_index": span_index,
					"start": Vector3(start_x, y, z_value),
					"length": span_length,
					"width": line_width,
					"height": line_height
				})
	else:
		for x_value in x_points:
			for span_index in range(z_points.size() - 1):
				var start_z := z_points[span_index]
				var span_length := z_points[span_index + 1] - start_z
				definitions.append({
					"axis": "z",
					"span_index": span_index,
					"start": Vector3(x_value, y, start_z),
					"length": span_length,
					"width": line_width,
					"height": line_height
				})
	return definitions


func _make_line_transforms(definitions: Array[Dictionary], progress: float) -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	for definition in definitions:
		transforms.append(_make_growing_line_transform(definition, progress))
	return transforms


func _make_growing_line_transform(definition: Dictionary, progress: float) -> Transform3D:
	var start: Vector3 = definition.get("start", Vector3.ZERO)
	var full_length := float(definition.get("length", 0.0))
	var current_length := maxf(full_length * progress, 0.001)
	var width := float(definition.get("width", 0.1))
	var height := float(definition.get("height", 0.1))
	var axis := str(definition.get("axis", "x"))
	var size := Vector3(current_length, height, width)
	var center := start + Vector3(current_length * 0.5, 0.0, 0.0)
	if axis == "z":
		size = Vector3(width, height, current_length)
		center = start + Vector3(0.0, 0.0, current_length * 0.5)
	return Transform3D(Basis.from_scale(size), center)


func _apply_growing_lines(instance: MultiMeshInstance3D, definitions: Array, progress: float) -> void:
	if not is_instance_valid(instance) or instance.multimesh == null:
		return
	instance.visible = progress > 0.001
	if not instance.visible:
		return
	for index in range(definitions.size()):
		var definition: Dictionary = definitions[index]
		instance.multimesh.set_instance_transform(
			index,
			_make_growing_line_transform(definition, progress)
		)


## Each beam bay is installed as a complete supported span. A single batched
## collision mesh is added for that bay at the same moment; no beam is left
## physically or visually hanging from one unsupported end.
func _apply_grid_lines_by_span(
	instance: MultiMeshInstance3D,
	definitions: Array,
	progress: float,
	collision_body: StaticBody3D,
	collider_prefix: String
) -> void:
	if not is_instance_valid(instance) or instance.multimesh == null:
		return
	var span_count := 0
	for definition_value in definitions:
		var definition: Dictionary = definition_value
		span_count = maxi(span_count, int(definition.get("span_index", 0)) + 1)
	if span_count <= 0:
		instance.visible = false
		return

	instance.visible = progress > 0.001
	for index in range(definitions.size()):
		var definition: Dictionary = definitions[index]
		var span_index := int(definition.get("span_index", 0))
		var installed := clampf(progress * float(span_count) - float(span_index), 0.0, 1.0) > 0.001
		instance.multimesh.set_instance_transform(
			index,
			_make_growing_line_transform(definition, 1.0 if installed else 0.001)
		)

	for span_index in range(span_count):
		var span_installed := clampf(progress * float(span_count) - float(span_index), 0.0, 1.0) > 0.001
		var shape_name := "%s_Span_%02d" % [collider_prefix, span_index + 1]
		var existing := collision_body.get_node_or_null(shape_name) as CollisionShape3D
		if span_installed and not is_instance_valid(existing):
			var span_transforms: Array[Transform3D] = []
			for definition_value in definitions:
				var definition: Dictionary = definition_value
				if int(definition.get("span_index", 0)) == span_index:
					span_transforms.append(_make_growing_line_transform(definition, 1.0))
			_sync_collision_shape(collision_body, shape_name, span_transforms, span_installed)
		elif not span_installed and is_instance_valid(existing):
			_sync_collision_shape(collision_body, shape_name, [], false)


func _sync_collision_shape(
	body: StaticBody3D,
	shape_name: String,
	transforms: Array,
	should_exist: bool
) -> void:
	if not is_instance_valid(body):
		return
	var existing := body.get_node_or_null(shape_name) as CollisionShape3D
	if not should_exist:
		if is_instance_valid(existing):
			existing.free()
		return
	if is_instance_valid(existing) or transforms.is_empty():
		return

	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3.ONE
	var surface_tool := SurfaceTool.new()
	surface_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for transform_value in transforms:
		surface_tool.append_from(box_mesh, 0, transform_value)
	var aggregate_mesh := surface_tool.commit()
	if not is_instance_valid(aggregate_mesh) or aggregate_mesh.get_surface_count() == 0:
		push_warning("[ConstructionSkeleton] Could not build collision mesh for " + shape_name)
		return
	var concave_shape := aggregate_mesh.create_trimesh_shape()
	if not is_instance_valid(concave_shape):
		push_warning("[ConstructionSkeleton] Could not create physics shape for " + shape_name)
		return
	var collision := CollisionShape3D.new()
	collision.name = shape_name
	collision.shape = concave_shape
	body.add_child(collision)


func _make_joint_transforms(
	definitions: Array,
	joint_y: float,
	joint_width: float,
	joint_height: float,
	progress: float
) -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	var scale_factor := maxf(progress, 0.001)
	for definition_value in definitions:
		var definition: Dictionary = definition_value
		transforms.append(
			Transform3D(
				Basis.from_scale(Vector3(joint_width * scale_factor, joint_height * scale_factor, joint_width * scale_factor)),
				Vector3(float(definition.x), joint_y, float(definition.z))
			)
		)
	return transforms


func _make_column_transforms(
	definitions: Array[Dictionary],
	base_y: float,
	floor_height: float,
	column_width: float,
	progress: float
) -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	var height := maxf(floor_height * progress, 0.001)
	for definition in definitions:
		transforms.append(
			Transform3D(
				Basis.from_scale(Vector3(column_width, height, column_width)),
				Vector3(float(definition.x), base_y + height * 0.5, float(definition.z))
			)
		)
	return transforms


func _make_box_multimesh(
	node_name: String,
	parent: Node3D,
	transforms: Array[Transform3D],
	material: Material
) -> MultiMeshInstance3D:
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3.ONE
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = box_mesh
	multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		multimesh.set_instance_transform(index, transforms[index])

	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.material_override = material
	instance.visible = false
	parent.add_child(instance)
	return instance


func _make_box_mesh_instance(
	node_name: String,
	parent: Node3D,
	material: Material
) -> MeshInstance3D:
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3.ONE
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = box_mesh
	instance.material_override = material
	parent.add_child(instance)
	return instance


func _get_minimum_grid_spacing() -> float:
	var min_x_spacing := float(_configuration.width_m) / float(maxi(_x_grid_points.size() - 1, 1))
	var min_z_spacing := float(_configuration.depth_m) / float(maxi(_z_grid_points.size() - 1, 1))
	return minf(min_x_spacing, min_z_spacing)


func _get_column_width() -> float:
	return clampf(_get_minimum_grid_spacing() * 0.13, 0.30, 0.82)


func _make_perimeter_pole_definitions(half_width: float, half_depth: float) -> Array[Dictionary]:
	var definitions: Array[Dictionary] = []
	for x_value in _x_grid_points:
		definitions.append({"x": x_value, "z": -half_depth})
		definitions.append({"x": x_value, "z": half_depth})
	for z_value in _z_grid_points:
		definitions.append({"x": -half_width, "z": z_value})
		definitions.append({"x": half_width, "z": z_value})
	return definitions


func _make_scaffold_pole_transforms(
	definitions: Array[Dictionary],
	base_y: float,
	floor_height: float,
	progress: float
) -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	var height := maxf(floor_height * progress, 0.001)
	for definition in definitions:
		transforms.append(
			Transform3D(
				Basis.from_scale(Vector3(0.075, height, 0.075)),
				Vector3(float(definition.x), base_y + height * 0.5, float(definition.z))
			)
		)
	return transforms


func _make_scaffold_rail_definitions(
	half_width: float,
	half_depth: float,
	base_y: float,
	floor_height: float
) -> Array[Dictionary]:
	var definitions: Array[Dictionary] = []
	var rail_heights := [0.62, 1.68, floor_height - 0.32]
	for rail_y in rail_heights:
		for x_index in range(_x_grid_points.size() - 1):
			var start_x := _x_grid_points[x_index]
			var length_x := _x_grid_points[x_index + 1] - start_x
			for side_z in [-half_depth, half_depth]:
				definitions.append({
					"axis": "x",
					"start": Vector3(start_x, base_y + float(rail_y), float(side_z)),
					"length": length_x,
					"width": 0.065,
					"height": 0.065
				})
		for z_index in range(_z_grid_points.size() - 1):
			var start_z := _z_grid_points[z_index]
			var length_z := _z_grid_points[z_index + 1] - start_z
			for side_x in [-half_width, half_width]:
				definitions.append({
					"axis": "z",
					"start": Vector3(float(side_x), base_y + float(rail_y), start_z),
					"length": length_z,
					"width": 0.065,
					"height": 0.065
				})
	return definitions


func _make_scaffold_platform_definitions(
	half_width: float,
	half_depth: float,
	base_y: float,
	floor_height: float
) -> Array[Dictionary]:
	var definitions: Array[Dictionary] = []
	var platform_y := base_y + floor_height * 0.72
	for x_index in range(_x_grid_points.size() - 1):
		var start_x := _x_grid_points[x_index]
		var length_x := _x_grid_points[x_index + 1] - start_x
		for side_z in [-half_depth, half_depth]:
			definitions.append({
				"axis": "x",
				"start": Vector3(start_x, platform_y, float(side_z)),
				"length": length_x,
				"width": 0.66,
				"height": 0.12
			})
	for z_index in range(_z_grid_points.size() - 1):
		var start_z := _z_grid_points[z_index]
		var length_z := _z_grid_points[z_index + 1] - start_z
		for side_x in [-half_width, half_width]:
			definitions.append({
				"axis": "z",
				"start": Vector3(float(side_x), platform_y, start_z),
				"length": length_z,
				"width": 0.66,
				"height": 0.12
			})
	return definitions


func _make_platform_transforms(definitions: Array[Dictionary], progress: float) -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	for definition in definitions:
		transforms.append(_make_growing_line_transform(definition, progress))
	return transforms


func _create_netting_panels(
	parent: Node3D,
	panel_width: float,
	panel_depth: float,
	base_y: float,
	floor_height: float
) -> Array[MeshInstance3D]:
	var panels: Array[MeshInstance3D] = []
	var half_width := panel_width * 0.5
	var half_depth := panel_depth * 0.5
	var panel_specs := [
		{"name": "North_Netting", "size": Vector2(panel_width, floor_height), "position": Vector3(0.0, base_y + floor_height * 0.5, -half_depth), "rotation_y": 0.0},
		{"name": "South_Netting", "size": Vector2(panel_width, floor_height), "position": Vector3(0.0, base_y + floor_height * 0.5, half_depth), "rotation_y": PI},
		{"name": "East_Netting", "size": Vector2(panel_depth, floor_height), "position": Vector3(half_width, base_y + floor_height * 0.5, 0.0), "rotation_y": -PI * 0.5},
		{"name": "West_Netting", "size": Vector2(panel_depth, floor_height), "position": Vector3(-half_width, base_y + floor_height * 0.5, 0.0), "rotation_y": PI * 0.5}
	]
	for spec in panel_specs:
		var quad := QuadMesh.new()
		quad.size = spec.get("size", Vector2.ONE)
		var panel := MeshInstance3D.new()
		panel.name = str(spec.get("name", "Safety_Net_Panel"))
		panel.mesh = quad
		panel.material_override = _netting_material
		panel.position = spec.get("position", Vector3.ZERO)
		panel.rotation.y = float(spec.get("rotation_y", 0.0))
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		panel.visible = false
		parent.add_child(panel)
		panels.append(panel)
	return panels


func _create_worker_ground() -> void:
	var body := StaticBody3D.new()
	body.name = "Temporary_Worker_Ground_Collision"
	body.collision_layer = 1
	body.collision_mask = 1
	var collision := CollisionShape3D.new()
	collision.name = "Worker_Ground_Collision"
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(
		maxf(float(_configuration.width_m) - WORKER_EDGE_INSET * 2.0, 0.1),
		0.20,
		maxf(float(_configuration.depth_m) - WORKER_EDGE_INSET * 2.0, 0.1)
	)
	collision.shape = ground_shape
	body.position.y = -0.10
	body.add_child(collision)
	_worker_root.add_child(body)
	_worker_ground = body


func _begin_worker_loading(load_generation: int) -> void:
	if load_generation != _worker_load_generation:
		return
	_worker_asset_error = ""
	if not _configured:
		_worker_loading = false
		_worker_asset_status = "cancelled"
		_worker_asset_error = "The construction worker load was cancelled before initialization."
		set_meta("worker_asset_error", _worker_asset_error)
		call_deferred("_emit_workers_ready", 0)
		return
	if not is_instance_valid(_worker_root):
		_worker_loading = false
		_worker_asset_status = "worker_root_unavailable"
		_worker_asset_error = "The construction worker root was not created."
		set_meta("worker_asset_error", _worker_asset_error)
		call_deferred("_emit_workers_ready", 0)
		return

	var loader := AuthoredSceneLoader.instantiate_scene(REALISTIC_HUMAN_SCENE_PATH, "Construction Worker Asset Loader") as Node3D
	if not is_instance_valid(loader):
		_worker_loading = false
		_worker_asset_status = "loader_unavailable"
		_worker_asset_error = "The realistic worker asset loader scene could not be instantiated."
		set_meta("worker_asset_error", _worker_asset_error)
		call_deferred("_emit_workers_ready", 0)
		return
	_worker_asset_loader = loader
	_worker_asset_loader.name = "Construction_Skeleton_Worker_Asset_Loader"
	_worker_asset_loader.set("start_on_ready", false)
	_worker_asset_loader.connect("load_completed", Callable(self, "_on_worker_assets_loaded").bind(load_generation), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	_worker_asset_loader.connect("load_failed", Callable(self, "_on_worker_assets_failed").bind(load_generation), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	_worker_asset_loader.connect("status_changed", Callable(self, "_on_worker_asset_status_changed").bind(load_generation))
	_worker_root.add_child(_worker_asset_loader)
	_worker_asset_loader.call("begin_loading")


func _on_worker_asset_status_changed(message: String, load_generation: int) -> void:
	if load_generation != _worker_load_generation:
		return
	_worker_asset_status = message
	set_meta("construction_skeleton_worker_asset_status", message)
	if is_instance_valid(_worker_root):
		_worker_root.set_meta("worker_asset_status", message)


func _on_worker_assets_failed(message: String, load_generation: int) -> void:
	if load_generation != _worker_load_generation:
		return
	_worker_loading = false
	_worker_asset_status = "failed: " + message
	_worker_asset_error = message
	set_meta("worker_asset_error", message)
	set_meta("construction_skeleton_worker_asset_status", _worker_asset_status)
	if is_instance_valid(_worker_root):
		_worker_root.set_meta("worker_asset_status", _worker_asset_status)
		_worker_root.set_meta("worker_asset_error", message)
	push_warning("[ConstructionSkeleton] Realistic worker assets could not be loaded: " + message)
	call_deferred("_emit_workers_ready", 0)


func _on_worker_assets_loaded(load_generation: int) -> void:
	if load_generation != _worker_load_generation:
		return
	if not is_instance_valid(_worker_asset_loader):
		_worker_loading = false
		_worker_asset_status = "loader_disappeared"
		_worker_asset_error = "The realistic worker asset loader disappeared before crew creation."
		set_meta("worker_asset_error", _worker_asset_error)
		set_meta("construction_skeleton_worker_asset_status", _worker_asset_status)
		call_deferred("_emit_workers_ready", 0)
		return

	var requested_worker_count := int(_configuration.get("worker_count", DEFAULT_WORKER_COUNT))
	var profiles: Array[Dictionary] = WorkerProfilesScript.get_profiles(requested_worker_count)
	var failed_worker_profiles: Array[String] = []
	for worker_index in range(profiles.size()):
		var profile: Dictionary = profiles[worker_index]
		var worker_model := _worker_asset_loader.call("create_variant", profile) as Node3D
		if not is_instance_valid(worker_model):
			failed_worker_profiles.append(str(profile.get("id", worker_index)))
			continue
		var worker := WorkerActorScript.new() as CharacterBody3D
		if not is_instance_valid(worker):
			worker_model.free()
			failed_worker_profiles.append(str(profile.get("id", worker_index)) + ":actor_creation_failed")
			continue
		worker.call("initialize", worker_model, profile, worker_index, self)
		worker.remove_from_group("campus_fence_workers")
		worker.name = str(profile.get("node_name", "ConstructionSkeletonWorker_%02d" % (worker_index + 1)))
		_worker_root.add_child(worker)
		worker.remove_from_group("campus_fence_workers")
		worker.add_to_group("construction_skeleton_workers")
		_configure_worker_station(worker, worker_index)
		_worker_actors.append(worker)
		_set_worker_render_visibility(worker, _configured and _progress < 1.0)

	_worker_loading = false
	_worker_asset_status = "ready" if _worker_actors.size() == profiles.size() else "partial"
	if _worker_actors.size() != profiles.size():
		_worker_asset_error = "Created %d of %d requested construction workers; failed profiles: %s" % [
			_worker_actors.size(), profiles.size(), ", ".join(failed_worker_profiles)
		]
		set_meta("worker_asset_error", _worker_asset_error)
		push_warning("[ConstructionSkeleton] " + _worker_asset_error)
	set_meta("construction_skeleton_requested_worker_count", requested_worker_count)
	set_meta("construction_skeleton_worker_count", _worker_actors.size())
	set_meta("construction_skeleton_all_workers_spawned", _worker_actors.size() == profiles.size())
	set_meta("construction_skeleton_worker_load_generation", load_generation)
	set_meta("construction_skeleton_worker_visible_count", _get_visible_worker_count())
	set_meta("construction_skeleton_worker_model_visible_count", _get_visible_worker_model_count())
	set_meta("construction_skeleton_worker_asset_status", _worker_asset_status)
	if is_instance_valid(_worker_root):
		_worker_root.set_meta("worker_requested_count", requested_worker_count)
		_worker_root.set_meta("worker_spawned_count", _worker_actors.size())
		_worker_root.set_meta("worker_all_spawned", _worker_actors.size() == profiles.size())
		_worker_root.set_meta("worker_asset_status", _worker_asset_status)
		_worker_root.set_meta("worker_asset_error", _worker_asset_error)
	_update_worker_visibility()
	set_meta("worker_source", "local_realistic_worker_glb")
	set_meta("worker_actor_group", "construction_skeleton_workers")
	workers_ready.emit(_worker_actors.size())
	if is_instance_valid(_worker_asset_loader):
		_worker_asset_loader.queue_free()
		_worker_asset_loader = null


func _configure_worker_station(worker: CharacterBody3D, worker_index: int) -> void:
	var width := float(_configuration.width_m)
	var depth := float(_configuration.depth_m)
	var requested_worker_count := clampi(int(_configuration.get("worker_count", DEFAULT_WORKER_COUNT)), MIN_WORKER_COUNT, MAX_WORKER_COUNT)

	# Place the crew in an interior work grid. No worker is stationed outside a
	# pinned edge, and each roaming cell is sized to remain within that edge.
	var aspect_ratio := width / maxf(depth, 0.1)
	var column_count := clampi(ceili(sqrt(float(requested_worker_count) * aspect_ratio)), 1, requested_worker_count)
	var row_count := maxi(1, ceili(float(requested_worker_count) / float(column_count)))
	var usable_width := maxf(width - WORKER_EDGE_INSET * 2.0, 0.1)
	var usable_depth := maxf(depth - WORKER_EDGE_INSET * 2.0, 0.1)
	var cell_width := usable_width / float(column_count)
	var cell_depth := usable_depth / float(row_count)
	var column_index := posmod(worker_index, column_count)
	var row_index := floori(float(worker_index) / float(column_count))
	var center := Vector3(
		-width * 0.5 + WORKER_EDGE_INSET + (float(column_index) + 0.5) * cell_width,
		0.0,
		-depth * 0.5 + WORKER_EDGE_INSET + (float(row_index) + 0.5) * cell_depth
	)
	var roam_half_width := clampf((cell_width - 0.70) * 0.5, 0.35, 0.95)
	var roam_half_depth := clampf((cell_depth - 0.90) * 0.5, 0.45, 1.20)
	var world_center := to_global(center)
	var world_side_axis := (global_transform.basis * Vector3.RIGHT).normalized()
	var world_forward_axis := (global_transform.basis * Vector3.BACK).normalized()
	var look_target := to_global(Vector3(0.0, 1.6, 0.0))
	var profile: Dictionary = WorkerProfilesScript.get_profile(worker_index, requested_worker_count)
	worker.call(
		"set_construction_roam_cycle",
		world_center,
		world_side_axis,
		world_forward_axis,
		roam_half_width,
		roam_half_depth,
		float(worker_index) * 0.36,
		look_target,
		str(profile.get("label", "CONSTRUCTION CREW")),
		"structural_frame"
	)
	worker.call("set_construction_site_bounds", self, width, depth, WORKER_EDGE_INSET)
	worker.set_meta("worker_active_project_site", true)
	worker.set_meta("worker_site_task_sequence", "walk_to_structure_inspect_signal_peer_discussion_return")
	worker.set_meta("worker_project_crew_index", worker_index + 1)
	worker.set_meta("worker_project_crew_size", requested_worker_count)
	worker.call("set_work_enabled", true)


func _emit_workers_ready(worker_count: int) -> void:
	workers_ready.emit(worker_count)


func _update_worker_visibility() -> void:
	var should_be_visible := _configured and _progress < 1.0
	if is_instance_valid(_worker_root):
		_worker_root.process_mode = Node.PROCESS_MODE_INHERIT
		_worker_root.visible = should_be_visible
		_worker_root.set_meta("worker_crew_visible", should_be_visible)
	for worker in _worker_actors:
		if is_instance_valid(worker):
			worker.process_mode = Node.PROCESS_MODE_INHERIT
			_set_worker_render_visibility(worker, should_be_visible)
	set_meta("construction_skeleton_worker_visible_count", _get_visible_worker_count())
	set_meta("construction_skeleton_worker_model_visible_count", _get_visible_worker_model_count())


func _set_worker_render_visibility(worker: CharacterBody3D, should_be_visible: bool) -> void:
	worker.visible = should_be_visible
	var visual_root := worker.get_node_or_null("VisualRoot") as Node3D
	if not is_instance_valid(visual_root):
		return
	visual_root.visible = should_be_visible
	var worker_model := visual_root.get_node_or_null("Rigged_Digital_World_Worker") as Node3D
	if not is_instance_valid(worker_model):
		return
	worker_model.visible = should_be_visible
	_set_worker_geometry_visibility(worker_model, should_be_visible)


func _set_worker_geometry_visibility(node: Node, should_be_visible: bool) -> void:
	if node is GeometryInstance3D:
		var geometry := node as GeometryInstance3D
		geometry.visible = should_be_visible
		geometry.layers = 1
	for child in node.get_children():
		_set_worker_geometry_visibility(child, should_be_visible)


func _get_visible_worker_count() -> int:
	var count := 0
	for worker in _worker_actors:
		if is_instance_valid(worker) and worker.is_visible_in_tree():
			count += 1
	return count


func _get_visible_worker_model_count() -> int:
	var count := 0
	for worker in _worker_actors:
		if not is_instance_valid(worker):
			continue
		var visual_root := worker.get_node_or_null("VisualRoot") as Node3D
		var worker_model := visual_root.get_node_or_null("Rigged_Digital_World_Worker") as Node3D if is_instance_valid(visual_root) else null
		if is_instance_valid(worker_model) and worker_model.is_visible_in_tree():
			count += 1
	return count
