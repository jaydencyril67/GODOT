extends SceneTree

const WORLD_SCENE := "res://scenes/World.tscn"

var _world_under_test: Node3D


func _initialize() -> void:
	call_deferred("_run_smoke_test")


func _run_smoke_test() -> void:
	var packed := load(WORLD_SCENE) as PackedScene
	if packed == null:
		_fail("World scene could not be loaded.")
		return
	_world_under_test = packed.instantiate() as Node3D
	if _world_under_test == null:
		_fail("World scene did not instantiate as Node3D.")
		return
	root.add_child(_world_under_test)
	await process_frame
	await process_frame

	var startup_interlock := _world_under_test.get_node_or_null("RockyGround/InterlockedGround") as MeshInstance3D
	if startup_interlock == null or not startup_interlock.visible:
		_fail("World must start with the interlocked paver surface visible.")
		return
	var startup_container := startup_interlock.get_node_or_null("InterlockingPaverInstances") as Node3D
	if startup_container == null or startup_container.get_child_count() != 16:
		_fail("The default interlocked ground must use sixteen independently culled paving chunks.")
		return
	var startup_total_instances := 0
	for chunk_node in startup_container.get_children():
		var startup_chunk := chunk_node as MultiMeshInstance3D
		if startup_chunk == null or startup_chunk.multimesh == null:
			_fail("Every World paving chunk must use a valid MultiMesh.")
			return
		if startup_chunk.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			_fail("Every World paving chunk must cast directional-light shadows.")
			return
		startup_total_instances += startup_chunk.multimesh.instance_count
	if startup_total_instances < 100000:
		_fail("The default interlocked ground must cover the full world with shared MultiMesh pavers.")
		return
	var grout_bedding := startup_interlock.get_node_or_null("InterlockingGroutBedding") as MeshInstance3D
	if grout_bedding == null or not (grout_bedding.mesh is PlaneMesh):
		_fail("The interlocking gaps must reveal the dark flat grout bedding, not the green floor.")
		return
	var startup_pavers := startup_container.get_child(0) as MultiMeshInstance3D
	if startup_pavers == null:
		_fail("The first cullable paving chunk is missing.")
		return
	var default_paver_material := startup_pavers.material_override as StandardMaterial3D
	if default_paver_material == null or not is_equal_approx(default_paver_material.roughness, 1.0):
		_fail("The default interlocked pavers must keep a fully rough stone finish.")
		return

	# Move once from the default interlock to the green option so the existing
	# green and asphalt surface checks continue to exercise their own modes.
	_world_under_test.call("_toggle_ground_type")
	var rocky_ground := _world_under_test.get_node_or_null("RockyGround/GroundFloor") as MeshInstance3D
	var asphalt_ground := _world_under_test.get_node_or_null("RockyGround/AsphaltGround") as MeshInstance3D
	if rocky_ground == null or not (rocky_ground.mesh is PlaneMesh):
		_fail("The green ground must build as one flat plane at World startup.")
		return
	var green_plane := rocky_ground.mesh as PlaneMesh
	if green_plane.size != Vector2(790.569415, 632.455532) or green_plane.subdivide_width != 1 or green_plane.subdivide_depth != 1:
		_fail("The green ground plane must retain the World dimensions without terrain subdivisions.")
		return
	var green_material := rocky_ground.material_override as StandardMaterial3D
	if green_material == null or green_material.albedo_texture == null or green_material.vertex_color_use_as_albedo or not is_equal_approx(green_material.roughness, 1.0):
		_fail("The flat green ground must use its rough, textured natural-colour material.")
		return
	var green_texture := green_material.albedo_texture as ImageTexture
	var green_image := green_texture.get_image() if green_texture != null else null
	if green_image == null or green_image.get_width() != 256 or green_image.get_height() != 256 or not green_image.has_mipmaps():
		_fail("The green ground must use its compact 256-by-256 mipmapped surface texture.")
		return
	var green_samples := 0
	var dark_samples := 0
	var pale_samples := 0
	var minimum_luminance := INF
	var maximum_luminance := -INF
	for sample_y in range(0, green_image.get_height(), 4):
		for sample_x in range(0, green_image.get_width(), 4):
			var colour := green_image.get_pixel(sample_x, sample_y)
			var luminance := colour.r * 0.2126 + colour.g * 0.7152 + colour.b * 0.0722
			minimum_luminance = minf(minimum_luminance, luminance)
			maximum_luminance = maxf(maximum_luminance, luminance)
			if colour.g > colour.r * 1.05 and colour.g > colour.b * 1.02:
				green_samples += 1
			if luminance < 0.08:
				dark_samples += 1
			if luminance > 0.28:
				pale_samples += 1
	if green_samples < 1000 or dark_samples < 100 or pale_samples < 10 or maximum_luminance - minimum_luminance < 0.20:
		_fail("The green ground is missing its green, near-black, whitish and multigradient colour variation.")
		return
	if str(rocky_ground.get_meta("ground_render_strategy", "")) != "single_flat_plane_shared_256px_mipmapped_texture":
		_fail("The green ground must retain its single-plane, shared-texture rendering strategy.")
		return

	if asphalt_ground == null or asphalt_ground.mesh != null or asphalt_ground.visible:
		_fail("Hidden asphalt ground should remain unbuilt and invisible at startup.")
		return
	_world_under_test.call("_toggle_ground_type")
	if not asphalt_ground.visible or asphalt_ground.mesh == null:
		_fail("Selecting asphalt did not build and reveal its ground mesh.")
		return
	if not (asphalt_ground.mesh is PlaneMesh):
		_fail("Asphalt must use the same single flat PlaneMesh structure as the green ground.")
		return
	var asphalt_plane := asphalt_ground.mesh as PlaneMesh
	if asphalt_plane.size != Vector2(790.569415, 632.455532) or asphalt_plane.subdivide_width != 1 or asphalt_plane.subdivide_depth != 1:
		_fail("Asphalt plane dimensions and subdivisions must match the green ground.")
		return
	var asphalt_material := asphalt_ground.material_override as StandardMaterial3D
	if asphalt_material == null or asphalt_material.albedo_texture == null or asphalt_material.vertex_color_use_as_albedo or not is_equal_approx(asphalt_material.roughness, 1.0):
		_fail("Asphalt must use its own rough, layered texture without vertex-colour mesh rendering.")
		return
	var asphalt_texture := asphalt_material.albedo_texture as ImageTexture
	var asphalt_image := asphalt_texture.get_image() if asphalt_texture != null else null
	if asphalt_image == null or asphalt_image.get_width() != 256 or asphalt_image.get_height() != 256 or not asphalt_image.has_mipmaps():
		_fail("Asphalt must use the same compact 256-by-256 mipmapped texture structure as the green ground.")
		return
	var asphalt_dark_samples := 0
	var asphalt_pale_samples := 0
	var asphalt_minimum := INF
	var asphalt_maximum := -INF
	for sample_y in range(0, asphalt_image.get_height(), 4):
		for sample_x in range(0, asphalt_image.get_width(), 4):
			var sample := asphalt_image.get_pixel(sample_x, sample_y)
			var luminance := sample.r * 0.2126 + sample.g * 0.7152 + sample.b * 0.0722
			asphalt_minimum = minf(asphalt_minimum, luminance)
			asphalt_maximum = maxf(asphalt_maximum, luminance)
			if luminance < 0.08:
				asphalt_dark_samples += 1
			if luminance > 0.20:
				asphalt_pale_samples += 1
	if asphalt_dark_samples < 100 or asphalt_pale_samples < 10 or asphalt_maximum - asphalt_minimum < 0.08:
		_fail("Asphalt texture is missing its near-black, pale mineral and multigradient variation.")
		return
	if str(asphalt_ground.get_meta("ground_render_strategy", "")) != "single_flat_plane_shared_256px_mipmapped_texture":
		_fail("Asphalt must use the same single-plane, shared-texture rendering strategy as green ground.")
		return
	var cached_mesh_id := asphalt_ground.mesh.get_instance_id()

	_world_under_test.call("_toggle_ground_type")
	var interlocked_ground := _world_under_test.get_node_or_null("RockyGround/InterlockedGround") as MeshInstance3D
	if interlocked_ground == null or not interlocked_ground.visible:
		_fail("Selecting the third ground mode did not reveal the interlocked surface.")
		return
	var paver_container := interlocked_ground.get_node_or_null("InterlockingPaverInstances") as Node3D
	if paver_container == null or paver_container.get_child_count() != 16:
		_fail("Interlocked ground must retain sixteen independently culled paver chunks.")
		return
	var paver_instances := paver_container.get_child(0) as MultiMeshInstance3D
	if paver_instances == null or paver_instances.multimesh == null:
		_fail("Interlocked ground must use valid chunked MultiMesh geometry.")
		return
	var total_paver_instances := 0
	for chunk_node in paver_container.get_children():
		var chunk := chunk_node as MultiMeshInstance3D
		if chunk == null or chunk.multimesh == null or chunk.multimesh.mesh != paver_instances.multimesh.mesh:
			_fail("Every paver chunk must share the same tile mesh resource.")
			return
		if chunk.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			_fail("Every paver chunk must keep shadow casting enabled.")
			return
		total_paver_instances += chunk.multimesh.instance_count
	if total_paver_instances < 100000:
		_fail("Chunked interlocked ground has too few pavers to cover the World.")
		return
	if not (paver_instances.multimesh.mesh is ArrayMesh):
		_fail("Interlocked pavers must use one shared authored geometry mesh.")
		return
	var paver_material := paver_instances.material_override as StandardMaterial3D
	if paver_material == null or paver_material.albedo_texture != null or not paver_material.vertex_color_use_as_albedo:
		_fail("Interlocked pavers must use vertex colours without any texture maps.")
		return
	if not is_equal_approx(paver_material.roughness, 1.0):
		_fail("Interlocked pavers must retain a fully rough weathered stone finish.")
		return
	if str(interlocked_ground.get_meta("ground_render_strategy", "")) != "spatially_chunked_bevelled_paver_multimesh_vertex_colours" or bool(interlocked_ground.get_meta("ground_uses_texture", true)):
		_fail("Interlocked ground must declare its bevelled, texture-free MultiMesh rendering strategy.")
		return
	var paver_arrays := paver_instances.multimesh.mesh.surface_get_arrays(0)
	var paver_colours: PackedColorArray = paver_arrays[Mesh.ARRAY_COLOR]
	if paver_colours.is_empty():
		_fail("Interlocked paver geometry must carry vertex-colour gradients.")
		return
	var paver_mesh_id := paver_instances.multimesh.mesh.get_instance_id()

	_world_under_test.call("_toggle_ground_type")
	if not rocky_ground.visible or asphalt_ground.visible or interlocked_ground.visible:
		_fail("Switching from interlock did not restore the rocky ground.")
		return
	_world_under_test.call("_toggle_ground_type")
	if asphalt_ground.mesh.get_instance_id() != cached_mesh_id:
		_fail("Asphalt ground was regenerated instead of reusing its cached mesh.")
		return
	_world_under_test.call("_toggle_ground_type")
	if not interlocked_ground.visible or paver_instances.multimesh.mesh.get_instance_id() != paver_mesh_id:
		_fail("Interlocked paver geometry was regenerated instead of reusing its cached mesh.")
		return

	print("WORLD_RENDERING_OPTIMIZATION_SMOKE_TEST: PASS (flat green plane; cached asphalt; bevelled texture-free interlocking pavers)")
	call_deferred("_cleanup_and_exit", 0)


func _fail(reason: String) -> void:
	push_error("WORLD_RENDERING_OPTIMIZATION_SMOKE_TEST: FAIL - " + reason)
	call_deferred("_cleanup_and_exit", 1)


func _cleanup_and_exit(exit_code: int) -> void:
	if is_instance_valid(_world_under_test):
		_world_under_test.queue_free()
		_world_under_test = null
	await process_frame
	await process_frame
	quit(exit_code)
