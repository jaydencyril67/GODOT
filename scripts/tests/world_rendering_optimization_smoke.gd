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
	if startup_container == null or startup_container.get_child_count() != 64:
		_fail("The default interlocked ground must use sixty-four independently frustum-culled paving chunks.")
		return
	var startup_total_instances := 0
	for chunk_node in startup_container.get_children():
		var startup_chunk := chunk_node as MultiMeshInstance3D
		if startup_chunk == null or startup_chunk.multimesh == null:
			_fail("Every World paving chunk must use a valid MultiMesh.")
			return
		if startup_chunk.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_fail("Every World paving chunk must disable shadow casting for mobile performance.")
			return
		if not is_equal_approx(startup_chunk.visibility_range_end, 320.0) or not is_equal_approx(startup_chunk.visibility_range_end_margin, 20.0) or startup_chunk.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF:
			_fail("Every World paving chunk must stop rendering beyond the configured distance range.")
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

	# The initial interlocked mode has already been checked above. We are now on
	# the green option, so one toggle must select and build asphalt.
	_world_under_test.call("_toggle_ground_type")
	var interlocked_ground := _world_under_test.get_node_or_null("RockyGround/InterlockedGround") as MeshInstance3D
	if asphalt_ground == null or not asphalt_ground.visible or rocky_ground.visible or interlocked_ground == null or interlocked_ground.visible or not (asphalt_ground.mesh is ArrayMesh):
		_fail("Selecting asphalt from the green option did not build and reveal the flat asphalt mesh.")
		return
	var asphalt_arrays: Array = asphalt_ground.mesh.surface_get_arrays(0)
	var asphalt_vertices: PackedVector3Array = asphalt_arrays[Mesh.ARRAY_VERTEX]
	var asphalt_colours: PackedColorArray = asphalt_arrays[Mesh.ARRAY_COLOR]
	var asphalt_indices: PackedInt32Array = asphalt_arrays[Mesh.ARRAY_INDEX]
	if asphalt_vertices.size() != 129 * 105 or asphalt_colours.size() != asphalt_vertices.size() or asphalt_indices.size() != 128 * 104 * 6:
		_fail("Asphalt must use its indexed 128-by-104 flat vertex-colour grid.")
		return
	var distinct_asphalt_colours := {}
	var asphalt_minimum_height := INF
	var asphalt_maximum_height := -INF
	var asphalt_minimum_luminance := INF
	var asphalt_maximum_luminance := -INF
	for vertex_index in range(asphalt_vertices.size()):
		var vertex := asphalt_vertices[vertex_index]
		asphalt_minimum_height = minf(asphalt_minimum_height, vertex.y)
		asphalt_maximum_height = maxf(asphalt_maximum_height, vertex.y)
		var colour := asphalt_colours[vertex_index]
		var colour_key := "%d:%d:%d" % [roundi(colour.r * 255.0), roundi(colour.g * 255.0), roundi(colour.b * 255.0)]
		distinct_asphalt_colours[colour_key] = true
		var luminance := colour.r * 0.2126 + colour.g * 0.7152 + colour.b * 0.0722
		asphalt_minimum_luminance = minf(asphalt_minimum_luminance, luminance)
		asphalt_maximum_luminance = maxf(asphalt_maximum_luminance, luminance)
	if absf(asphalt_minimum_height) > 0.0001 or absf(asphalt_maximum_height) > 0.0001:
		_fail("Asphalt must remain a perfectly flat plane without terrain displacement.")
		return
	if distinct_asphalt_colours.size() < 24 or asphalt_maximum_luminance - asphalt_minimum_luminance < 0.035:
		_fail("Asphalt must retain its dark multicolour, multigradient vertex finish.")
		return
	var asphalt_material := asphalt_ground.material_override as StandardMaterial3D
	if asphalt_material == null or not asphalt_material.vertex_color_use_as_albedo or asphalt_material.albedo_texture != null or not is_equal_approx(asphalt_material.roughness, 1.0) or not is_zero_approx(asphalt_material.metallic):
		_fail("Asphalt must use texture-free vertex colours, roughness 1.0 and no metallic response.")
		return
	if str(asphalt_ground.get_meta("ground_render_strategy", "")) != "single_flat_indexed_vertex_colour_mesh" or bool(asphalt_ground.get_meta("ground_uses_texture", true)):
		_fail("Asphalt must declare its flat, texture-free vertex-colour rendering strategy.")
		return
	var cached_mesh_id := asphalt_ground.mesh.get_instance_id()
	_world_under_test.call("_toggle_ground_type")
	if not interlocked_ground.visible or asphalt_ground.visible or rocky_ground.visible:
		_fail("The World ground selector did not restore the interlocked surface after asphalt.")
		return
	var paver_container := interlocked_ground.get_node_or_null("InterlockingPaverInstances") as Node3D
	if paver_container == null or paver_container.get_child_count() != 64:
		_fail("Interlocked ground must retain sixty-four independently frustum-culled paver chunks.")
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
		if chunk.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_fail("Every paver chunk must keep shadow casting disabled.")
			return
		if not is_equal_approx(chunk.visibility_range_end, 320.0) or not is_equal_approx(chunk.visibility_range_end_margin, 20.0) or chunk.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF:
			_fail("Every paver chunk must retain its distance-based visibility limit.")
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
	if str(interlocked_ground.get_meta("ground_render_strategy", "")) != "spatially_chunked_flat_paver_multimesh_vertex_colours" or bool(interlocked_ground.get_meta("ground_uses_texture", true)):
		_fail("Interlocked ground must declare its flat, texture-free MultiMesh rendering strategy.")
		return
	var paver_arrays := paver_instances.multimesh.mesh.surface_get_arrays(0)
	var paver_vertices: PackedVector3Array = paver_arrays[Mesh.ARRAY_VERTEX]
	var paver_colours: PackedColorArray = paver_arrays[Mesh.ARRAY_COLOR]
	if paver_vertices.size() != 6 or int(interlocked_ground.get_meta("ground_paver_triangles_per_instance", 0)) != 2:
		_fail("Every interlocking paver must be a flat two-triangle quad with no bevelled side geometry.")
		return
	for vertex in paver_vertices:
		if not is_equal_approx(vertex.y, paver_vertices[0].y):
			_fail("All paver vertices must remain on one flat surface plane.")
			return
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

	print("WORLD_RENDERING_OPTIMIZATION_SMOKE_TEST: PASS (flat green plane; cached asphalt; flat texture-free colour-defined interlocking pavers)")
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
