extends Node3D
## Local shared worker asset loader.
## The imported Worker.glb is loaded once and duplicated with independent
## Skeleton3D/AnimationPlayer state while the imported mesh resources are shared.

signal status_changed(message: String)
signal load_completed
signal load_failed(message: String)

const WORKER_SCENE: PackedScene = preload("res://assets/characters/realistic/Worker.glb")
const WorkerAnimationSystemScript = preload("res://scripts/world/worker_animation_system.gd")
const EXPECTED_BONE_COUNT := 71
const EXPECTED_ANIMATION_COUNT := 20
const MINIMUM_REQUIRED_ANIMATION_COUNT := 2
const TARGET_WORKER_HEIGHT_METRES := 1.84
const LOD_MIN_VERTEX_COUNT := 30_000

@export var start_on_ready := true

var _base_worker_scene: Node3D
var _loaded := false
var _runtime_lod_surface_count := 0
var _source_worker_height_metres := 0.0
var _height_normalization_factor := 1.0
var _worker_animation_count := 0
var _locomotion_animation_metrics: Dictionary = {}


func _ready() -> void:
	add_to_group("digital_world_worker_asset_loader")
	if start_on_ready:
		begin_loading()


func begin_loading() -> void:
	if _loaded:
		return
	status_changed.emit("LOADING LOCAL DIGITAL WORLD WORKER")
	if WORKER_SCENE == null:
		load_failed.emit("The local Worker.glb scene could not be loaded.")
		return

	var worker_scene := WORKER_SCENE.instantiate() as Node3D
	if not is_instance_valid(worker_scene):
		load_failed.emit("Worker.glb did not instantiate as a Node3D scene.")
		return

	var skeleton := _find_first_skeleton(worker_scene)
	if skeleton == null or skeleton.get_bone_count() != EXPECTED_BONE_COUNT:
		worker_scene.free()
		load_failed.emit("Worker.glb must contain the shared 71-bone humanoid skeleton.")
		return

	var animation_player := _find_animation_player(worker_scene)
	if animation_player == null:
		worker_scene.free()
		load_failed.emit("Worker.glb has no AnimationPlayer.")
		return

	var valid_animation_count := 0
	var has_walk_animation := false
	var has_idle_animation := false
	for animation_name in animation_player.get_animation_list():
		var short_name := _short_animation_name(animation_name).to_lower()
		if short_name in ["rest", "reset"]:
			continue
		var animation := animation_player.get_animation(animation_name)
		if animation != null and animation.get_track_count() > 0 and animation.length > 0.0:
			valid_animation_count += 1
			has_walk_animation = has_walk_animation or short_name in ["walk_loop", "walk_formal_loop", "walk", "walk_formal", "walk_carry_loop", "walk_carry"]
			has_idle_animation = has_idle_animation or short_name in ["idle_loop", "idle"]
	if valid_animation_count < MINIMUM_REQUIRED_ANIMATION_COUNT or not has_walk_animation or not has_idle_animation:
		worker_scene.free()
		load_failed.emit(
			"Worker.glb must provide valid walk and idle clips (at least %d playable clips); found %d (walk=%s, idle=%s)." % [
				MINIMUM_REQUIRED_ANIMATION_COUNT,
				valid_animation_count,
				str(has_walk_animation),
				str(has_idle_animation)
			]
		)
		return
	_worker_animation_count = valid_animation_count

	if _count_renderable_meshes(worker_scene) == 0:
		worker_scene.free()
		load_failed.emit("Worker.glb contains no renderable skinned mesh.")
		return

	_source_worker_height_metres = _measure_worker_mesh_height(worker_scene)
	if _source_worker_height_metres <= 0.1:
		worker_scene.free()
		load_failed.emit("Worker.glb has no measurable humanoid mesh height.")
		return
	_height_normalization_factor = TARGET_WORKER_HEIGHT_METRES / _source_worker_height_metres
	worker_scene.scale = worker_scene.scale * Vector3.ONE * _height_normalization_factor
	worker_scene.set_meta("worker_source_height_metres", _source_worker_height_metres)
	worker_scene.set_meta("worker_normalized_height_metres", TARGET_WORKER_HEIGHT_METRES)
	worker_scene.set_meta("worker_height_normalization_factor", _height_normalization_factor)

	# Measure the imported stride after applying the same normalization scale
	# used by the visible character mesh and all of its animation tracks.
	_locomotion_animation_metrics = WorkerAnimationSystemScript.prepare_locomotion_clips(
		animation_player,
		_height_normalization_factor
	)

	_runtime_lod_surface_count = _generate_runtime_lods(worker_scene)
	_base_worker_scene = worker_scene
	_base_worker_scene.name = "Digital_World_Worker_Source"
	_base_worker_scene.visible = false
	# Keep the hidden source rig inside the loader so it is freed with the
	# loader after its ten independent worker instances are removed.
	add_child(_base_worker_scene)
	_loaded = true

	set_meta("asset_source", "res://assets/characters/realistic/Worker.glb")
	set_meta("asset_local", true)
	set_meta("worker_asset_loaded", true)
	set_meta("worker_bone_count", skeleton.get_bone_count())
	set_meta("worker_animation_count", valid_animation_count)
	set_meta("worker_animation_expected_count", EXPECTED_ANIMATION_COUNT)
	set_meta("worker_animation_count_matches_legacy_expectation", valid_animation_count == EXPECTED_ANIMATION_COUNT)
	set_meta("worker_required_locomotion_clips_valid", true)
	set_meta("worker_root_motion_normalized_clip_count", int(_locomotion_animation_metrics.get("normalized_clip_count", 0)))
	set_meta("worker_root_motion_track_count", int(_locomotion_animation_metrics.get("root_motion_track_count", 0)))
	set_meta("worker_root_motion_normalized_clips", ",".join(_locomotion_animation_metrics.get("normalized_clip_names", PackedStringArray())))
	set_meta("worker_root_motion_policy", "in_place_physics_driven_locomotion")
	set_meta("worker_source_height_metres", _source_worker_height_metres)
	set_meta("worker_normalized_height_metres", TARGET_WORKER_HEIGHT_METRES)
	set_meta("worker_height_normalization_factor", _height_normalization_factor)
	set_meta("worker_render_mesh_count", _count_renderable_meshes(worker_scene))
	set_meta("runtime_lod_surface_count", _runtime_lod_surface_count)
	set_meta("worker_integrated_clothing", true)

	status_changed.emit("LOCAL WORKER READY · 71-BONE RIG · %d PLAYABLE CLIPS" % valid_animation_count)
	load_completed.emit()


## Creates an independent rig instance while retaining shared imported mesh data.
func create_variant(profile: Dictionary) -> Node3D:
	if not _loaded or not is_instance_valid(_base_worker_scene):
		return null

	var variant := _base_worker_scene.duplicate() as Node3D
	if variant == null:
		return null
	variant.name = str(profile.get("node_name", "DigitalWorld_Worker"))
	variant.visible = true
	_share_mesh_resources(_base_worker_scene, variant)
	_set_worker_renderables_visible(variant)
	_apply_mobile_render_budget(variant)

	variant.set_meta("worker_asset_name", "Digital World Worker")
	variant.set_meta("worker_asset_source", "res://assets/characters/realistic/Worker.glb")
	variant.set_meta("worker_asset_license", "CC0-1.0")
	variant.set_meta("integrated_clothing", true)
	variant.set_meta("complete_construction_uniform", true)
	variant.set_meta("worker_profile_id", str(profile.get("id", "")))
	variant.set_meta("worker_role", str(profile.get("label", "CONSTRUCTION WORKER")))
	variant.set_meta("worker_source_height_metres", _source_worker_height_metres)
	variant.set_meta("worker_normalized_height_metres", TARGET_WORKER_HEIGHT_METRES)
	variant.set_meta("worker_height_normalization_factor", _height_normalization_factor)
	variant.set_meta("worker_animation_count", _worker_animation_count)
	variant.set_meta("worker_animation_expected_count", EXPECTED_ANIMATION_COUNT)
	variant.set_meta("worker_required_locomotion_clips_valid", _worker_animation_count >= MINIMUM_REQUIRED_ANIMATION_COUNT)
	variant.set_meta("worker_render_mesh_count", _count_renderable_meshes(variant))
	variant.set_meta("worker_runtime_lods", _runtime_lod_surface_count)
	variant.set_meta("worker_root_motion_normalized_clip_count", int(_locomotion_animation_metrics.get("normalized_clip_count", 0)))
	variant.set_meta("worker_root_motion_track_count", int(_locomotion_animation_metrics.get("root_motion_track_count", 0)))
	variant.set_meta("worker_root_motion_policy", "in_place_physics_driven_locomotion")
	return variant


func is_loaded() -> bool:
	return _loaded


func _short_animation_name(animation_name: StringName) -> String:
	var short_name := str(animation_name)
	var separator_index := short_name.rfind("/")
	if separator_index >= 0:
		short_name = short_name.substr(separator_index + 1)
	return short_name


func _generate_runtime_lods(root_node: Node) -> int:
	var generated_surface_count := 0
	for child in root_node.get_children():
		generated_surface_count += _generate_runtime_lods(child)

	if not root_node is MeshInstance3D:
		return generated_surface_count
	var mesh_instance := root_node as MeshInstance3D
	if not mesh_instance.mesh is ArrayMesh:
		return generated_surface_count

	var source_mesh := mesh_instance.mesh as ArrayMesh
	var vertex_count := 0
	for surface_index in range(source_mesh.get_surface_count()):
		var arrays := source_mesh.surface_get_arrays(surface_index)
		if arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
			vertex_count += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	if vertex_count < LOD_MIN_VERTEX_COUNT:
		return generated_surface_count

	var importer_mesh := ImporterMesh.from_mesh(source_mesh)
	if importer_mesh == null:
		return generated_surface_count
	importer_mesh.generate_lods(25.0, 60.0, [])
	var optimized_mesh := importer_mesh.get_mesh()
	if optimized_mesh != null:
		mesh_instance.mesh = optimized_mesh
		generated_surface_count += source_mesh.get_surface_count()
	return generated_surface_count


func _measure_worker_mesh_height(root_node: Node3D) -> float:
	var bounds := {
		"minimum": Vector3(INF, INF, INF),
		"maximum": Vector3(-INF, -INF, -INF),
		"has_mesh": false
	}
	_collect_worker_mesh_bounds(root_node, Transform3D.IDENTITY, bounds)
	if not bool(bounds.get("has_mesh", false)):
		return 0.0
	var minimum: Vector3 = bounds["minimum"]
	var maximum: Vector3 = bounds["maximum"]
	return maxf(maximum.y - minimum.y, 0.0)


func _collect_worker_mesh_bounds(node: Node, parent_transform: Transform3D, bounds: Dictionary) -> void:
	var accumulated_transform := parent_transform
	if node is Node3D:
		accumulated_transform = parent_transform * (node as Node3D).transform

	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mesh_instance := node as MeshInstance3D
		var local_bounds := mesh_instance.get_aabb()
		if local_bounds.size.length_squared() > 0.000001:
			for x in [local_bounds.position.x, local_bounds.end.x]:
				for y in [local_bounds.position.y, local_bounds.end.y]:
					for z in [local_bounds.position.z, local_bounds.end.z]:
						var point := accumulated_transform * Vector3(x, y, z)
						var current_minimum: Vector3 = bounds["minimum"]
						var current_maximum: Vector3 = bounds["maximum"]
						bounds["minimum"] = current_minimum.min(point)
						bounds["maximum"] = current_maximum.max(point)
						bounds["has_mesh"] = true

	for child in node.get_children():
		_collect_worker_mesh_bounds(child, accumulated_transform, bounds)


func _count_renderable_meshes(root_node: Node) -> int:
	var count := 0
	if root_node is MeshInstance3D and (root_node as MeshInstance3D).mesh != null:
		count += 1
	for child in root_node.get_children():
		count += _count_renderable_meshes(child)
	return count


func _set_worker_renderables_visible(root_node: Node) -> void:
	if root_node is GeometryInstance3D:
		var geometry := root_node as GeometryInstance3D
		geometry.visible = true
		geometry.layers = 1
	for child in root_node.get_children():
		_set_worker_renderables_visible(child)


func _share_mesh_resources(source: Node, duplicate_node: Node) -> void:
	if source is MeshInstance3D and duplicate_node is MeshInstance3D:
		(duplicate_node as MeshInstance3D).mesh = (source as MeshInstance3D).mesh
	for child_index in range(mini(source.get_child_count(), duplicate_node.get_child_count())):
		_share_mesh_resources(source.get_child(child_index), duplicate_node.get_child(child_index))


func _apply_mobile_render_budget(root_node: Node) -> void:
	if root_node is GeometryInstance3D:
		var geometry := root_node as GeometryInstance3D
		geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geometry.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	for child in root_node.get_children():
		_apply_mobile_render_budget(child)


func _find_first_skeleton(root_node: Node) -> Skeleton3D:
	if root_node is Skeleton3D:
		return root_node as Skeleton3D
	for child in root_node.get_children():
		var found := _find_first_skeleton(child)
		if found != null:
			return found
	return null


func _find_animation_player(root_node: Node) -> AnimationPlayer:
	if root_node is AnimationPlayer:
		return root_node as AnimationPlayer
	for child in root_node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null
