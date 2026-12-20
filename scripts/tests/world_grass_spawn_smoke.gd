extends SceneTree

const WORLD_SCENE := "res://scenes/World.tscn"
const SHRUB_SCENE := "res://scenes/grass_shrub.tscn"
const EXPECTED_PATCH_COUNT := 16
const EXPECTED_SHRUBS_PER_PATCH := 36
const MIN_SHRUB_SEPARATION := 3.0

var _world_under_test: Node
var _shrub_under_test: Node


func _initialize() -> void:
	call_deferred("_run_smoke_test")


func _run_smoke_test() -> void:
	var packed := load(WORLD_SCENE) as PackedScene
	if packed == null:
		_fail("World scene could not be loaded.")
		return
	var world := packed.instantiate()
	if world == null:
		_fail("World scene could not be instantiated.")
		return
	_world_under_test = world
	root.add_child(world)
	await process_frame
	await process_frame

	if not _verify_asphalt_ground(world):
		return

	if world.get_node_or_null("SingleTree") != null:
		_fail("The old tree is still present.")
		return
	if world.get_node_or_null("GrassField") != null:
		_fail("The old 4,096-instance grass field is still present.")
		return
	for old_node in ["GrassClumpLeft", "GrassClumpRight"]:
		if world.get_node_or_null(old_node) != null:
			_fail("A legacy spawn grass clump is still present: " + old_node)
			return
	for old_resource in [
		"res://scenes/grass_clump.tscn",
		"res://scenes/grass_field.tscn",
		"res://assets/world/grass_clump_mesh.obj",
		"res://materials/grass_gradient_material.tres"
	]:
		if ResourceLoader.exists(old_resource):
			_fail("Legacy grass clump resource still exists: " + old_resource)
			return

	var shrub_source := load(SHRUB_SCENE) as PackedScene
	if shrub_source == null:
		_fail("Reusable authored grass_shrub.tscn could not be loaded.")
		return
	var shrub := shrub_source.instantiate()
	_shrub_under_test = shrub
	if shrub.get_child_count() != 1:
		_fail("A shrub must render as one combined mesh for efficient drawing.")
		return
	var shrub_mesh := shrub.get_child(0) as MeshInstance3D
	if shrub_mesh == null or shrub_mesh.mesh == null or shrub_mesh.mesh.get_surface_count() < 1:
		_fail("The authored shrub has no importable combined mesh.")
		return
	if not shrub_mesh.material_override is ShaderMaterial:
		_fail("The shrub lost its multigradient green material.")
		return
	if shrub_mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		_fail("Grass shrubs must not cast shadows.")

	var field := world.get_node_or_null("GrassShrubField") as Node3D
	if field == null:
		_fail("The authored GrassShrubField scene is missing.")
		return
	var total := 0
	var patch_count := 0
	var shrub_positions: Array[Vector3] = []
	var min_patch_x := INF
	var max_patch_x := -INF
	var min_patch_z := INF
	var max_patch_z := -INF
	var min_scale := INF
	var max_scale := 0.0
	for child in field.get_children():
		if not child is MultiMeshInstance3D:
			_fail("The shrub field contains a non-MultiMesh child.")
			return
		var patch := child as MultiMeshInstance3D
		min_patch_x = minf(min_patch_x, patch.position.x)
		max_patch_x = maxf(max_patch_x, patch.position.x)
		min_patch_z = minf(min_patch_z, patch.position.z)
		max_patch_z = maxf(max_patch_z, patch.position.z)
		if patch.multimesh == null or patch.multimesh.mesh == null:
			_fail("A shrub patch is missing its authored MultiMesh mesh.")
			return
		if patch.multimesh.instance_count != EXPECTED_SHRUBS_PER_PATCH:
			_fail("Expected %d shrubs in a patch; found %d." % [EXPECTED_SHRUBS_PER_PATCH, patch.multimesh.instance_count])
			return
		if patch.multimesh.buffer.size() != patch.multimesh.instance_count * 12:
			_fail("A shrub patch has incomplete 3D MultiMesh buffer data.")
			return
		if patch.multimesh.transform_array.size() != patch.multimesh.instance_count * 4:
			_fail("A shrub patch has incomplete 3D transform data.")
			return
		if patch.multimesh.mesh.get_surface_count() < 1:
			_fail("A shrub patch mesh has no renderable surface.")
			return
		if patch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_fail("Shrub patches must not cast shadows.")
			return
		if patch.visibility_range_end <= 0.0 or patch.visibility_range_end > 240.0:
			_fail("A shrub patch is missing its distance visibility limit.")
			return
		if patch.custom_aabb.size.x < 22.0 or patch.custom_aabb.size.z < 22.0:
			_fail("A shrub patch has a culling bound that is too small.")
			return
		var transform_buffer: PackedFloat32Array = patch.multimesh.buffer
		for instance_index in range(patch.multimesh.instance_count):
			var buffer_index := instance_index * 12
			# MultiMesh.buffer is the authoritative row-major draw data.
			# get_instance_transform() may return identity after set_buffer().
			var instance_scale := Vector3(
				transform_buffer[buffer_index + 1],
				transform_buffer[buffer_index + 5],
				transform_buffer[buffer_index + 9]
			).length()
			min_scale = minf(min_scale, instance_scale)
			max_scale = maxf(max_scale, instance_scale)
			var instance_origin := Vector3(
				transform_buffer[buffer_index + 3],
				transform_buffer[buffer_index + 7],
				transform_buffer[buffer_index + 11]
			)
			shrub_positions.append(patch.position + instance_origin)
		total += patch.multimesh.instance_count
		patch_count += 1

	if patch_count != EXPECTED_PATCH_COUNT:
		_fail("Expected %d independently culled shrub patches; found %d." % [EXPECTED_PATCH_COUNT, patch_count])
		return
	if total != EXPECTED_PATCH_COUNT * EXPECTED_SHRUBS_PER_PATCH:
		_fail("Unexpected total shrub count: %d." % total)
		return
	if min_patch_x > -250.0 or max_patch_x < 250.0 or min_patch_z > -200.0 or max_patch_z < 200.0:
		_fail("Shrub sections do not cover enough of the world ground (X %.1f..%.1f, Z %.1f..%.1f)." % [min_patch_x, max_patch_x, min_patch_z, max_patch_z])
		return
	if min_scale > 0.80 or max_scale < 1.25:
		_fail("Shrubs do not have enough size variation (min %.2f, max %.2f)." % [min_scale, max_scale])
		return

	var nearest_gap := INF
	for first_index in range(shrub_positions.size()):
		for second_index in range(first_index + 1, shrub_positions.size()):
			nearest_gap = minf(nearest_gap, shrub_positions[first_index].distance_to(shrub_positions[second_index]))
	if nearest_gap < MIN_SHRUB_SEPARATION:
		_fail("Shrubs are too tightly packed; nearest centre gap is %.2f m." % nearest_gap)
		return

	print("WORLD_GRASS_SPAWN_SMOKE_TEST: PASS (%d spaced shrubs in %d independently culled patches; scale range %.2f–%.2f; minimum gap %.2f m)" % [total, patch_count, min_scale, max_scale, nearest_gap])
	call_deferred("_cleanup_and_exit", 0)



# Verify the World ground options are independent, static TSCN-authored scene instances.
func _verify_asphalt_ground(world: Node3D) -> bool:
	var rocky_ground := world.get_node_or_null("RockyGround/GroundFloor") as MeshInstance3D
	var asphalt_ground := world.get_node_or_null("RockyGround/AsphaltGround") as MeshInstance3D
	var interlocked_ground := world.get_node_or_null("RockyGround/InterlockedGround") as MeshInstance3D
	var grounds := [rocky_ground, asphalt_ground, interlocked_ground]
	var scene_paths := [
		"res://scenes/world_ground_rocky.tscn",
		"res://scenes/world_ground_asphalt.tscn",
		"res://scenes/world_ground_interlocked.tscn"
	]
	for index in range(grounds.size()):
		var ground := grounds[index] as MeshInstance3D
		if ground == null or ground.scene_file_path != scene_paths[index]:
			_fail("A World ground option is missing its dedicated TSCN scene.")
			return false
		if ground.get_script() != null or ground.get_child_count() != 0 or not (ground.mesh is PlaneMesh):
			_fail("World grounds must be pre-authored PlaneMesh nodes, not runtime-generated geometry.")
			return false
		var material := ground.material_override as ShaderMaterial
		if material == null or material.shader == null:
			_fail("World ground must keep its scene-authored ShaderMaterial.")
			return false
		var expects_textures := index == 1
		var shader_uses_textures := material.shader.code.contains("sampler2D") and material.shader.code.contains("texture(")
		if shader_uses_textures != expects_textures:
			_fail("Only the asphalt ground should use imported image textures.")
			return false
		if bool(ground.get_meta("ground_runtime_mesh_generation", true)) or bool(ground.get_meta("ground_uses_texture", not expects_textures)) != expects_textures:
			_fail("World ground metadata must match authored texture use and keep geometry static.")
			return false
		if expects_textures:
			if material.get_shader_parameter("asphalt_albedo_texture") == null or material.get_shader_parameter("asphalt_normal_texture") == null:
				_fail("Asphalt is missing one of its scene-assigned PBR textures.")
				return false

	var expected_size := Vector2(790.569415, 632.455532)
	for ground in grounds:
		var plane := (ground as MeshInstance3D).mesh as PlaneMesh
		if plane.size != expected_size:
			_fail("All World ground options must retain the same full World dimensions.")
			return false

	if rocky_ground.visible or asphalt_ground.visible or not interlocked_ground.visible:
		_fail("World should start with only the interlocking ground visible.")
		return false
	var floor_collision := world.get_node_or_null("RockyGround/FloorCollision") as CollisionShape3D
	if floor_collision == null or not (floor_collision.shape is BoxShape3D):
		_fail("World ground changes must preserve the authored floor collision.")
		return false

	var ground_button := world.get_node_or_null("WorldControlsLayer/WorldControls/GroundTypeButton") as Button
	if ground_button == null or ground_button.text != "GROUND: INTERLOCK":
		_fail("The ground selector must show interlock as its default.")
		return false
	var mesh_ids := [
		rocky_ground.mesh.get_instance_id(),
		asphalt_ground.mesh.get_instance_id(),
		interlocked_ground.mesh.get_instance_id()
	]
	ground_button.emit_signal("button_down")
	if not rocky_ground.visible or asphalt_ground.visible or interlocked_ground.visible or ground_button.text != "GROUND: ROCKY":
		_fail("The selector did not switch from interlock to green ground.")
		return false
	ground_button.emit_signal("button_down")
	if rocky_ground.visible or not asphalt_ground.visible or interlocked_ground.visible or ground_button.text != "GROUND: ASPHALT":
		_fail("The selector did not switch from green ground to asphalt.")
		return false
	ground_button.emit_signal("button_down")
	if rocky_ground.visible or asphalt_ground.visible or not interlocked_ground.visible or ground_button.text != "GROUND: INTERLOCK":
		_fail("The selector did not restore interlocked ground.")
		return false
	if mesh_ids != [
		rocky_ground.mesh.get_instance_id(),
		asphalt_ground.mesh.get_instance_id(),
		interlocked_ground.mesh.get_instance_id()
	]:
		_fail("Switching ground types must not replace or generate meshes.")
		return false
	return true


func _fail(reason: String) -> void:
	push_error("WORLD_GRASS_SHRUB_SMOKE_TEST: FAIL - " + reason)
	call_deferred("_cleanup_and_exit", 1)


func _cleanup_and_exit(exit_code: int) -> void:
	if is_instance_valid(_shrub_under_test):
		_shrub_under_test.free()
		_shrub_under_test = null
	if is_instance_valid(_world_under_test):
		_world_under_test.queue_free()
		_world_under_test = null
	await process_frame
	await process_frame
	RenderingServer.force_sync()
	quit(exit_code)
