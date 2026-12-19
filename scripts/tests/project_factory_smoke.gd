extends SceneTree

const FactoryScene: PackedScene = preload("res://scenes/project_factory.tscn")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var factory := FactoryScene.instantiate() as Node3D
	if not is_instance_valid(factory):
		_fail("The empty Project Factory work scene could not instantiate.")
		return
	root.add_child(factory)

	var ready := false
	for _frame in range(360):
		if bool(factory.get_meta("project_factory_ready", false)):
			ready = true
			break
		await process_frame
	if not ready:
		_fail("The Project Factory did not finish its staged work-area setup.")
		return

	if str(factory.get_meta("project_factory_loading_stage", "")) != "complete":
		_fail("The Project Factory must finish loading before becoming the empty work scene.")
		return
	if not bool(factory.get_meta("project_factory_empty_workspace", false)):
		_fail("The Project Factory must declare itself an empty work area ready for new assets.")
		return
	if int(factory.get_meta("project_factory_gate_count", -1)) != 0 or not bool(factory.get_meta("project_factory_gate_previews_removed", false)):
		_fail("No transferred gate preview may remain inside the Project Factory.")
		return

	for removed_node_name in [
		"Standard_Gate_Preview",
		"Premium_Gate_Preview",
		"Luxury_Gate_Preview",
		"Elite_Gate_Preview",
		"StandardGateOpenCloseButton",
		"PremiumGateOpenCloseButton",
		"LuxuryGateOpenCloseButton",
		"EliteGateOpenCloseButton"
	]:
		if factory.find_child(removed_node_name, true, false) != null:
			_fail("The transferred gate asset or its Open/Close control still exists in the Project Factory: " + removed_node_name)
			return

	var gate_nodes := 0
	var pending: Array[Node] = [factory]
	while not pending.is_empty():
		var current: Node = pending.pop_back()
		if current.name.to_lower().contains("gate") or current.has_meta("gate_design_id"):
			gate_nodes += 1
		for child in current.get_children():
			pending.append(child)
	if gate_nodes > 0:
		_fail("The Project Factory must contain no gate models, gate controls or gate-specific nodes.")
		return

	if factory.get_node_or_null("Campus_Matched_Natural_Grass_Ground") != null:
		_fail("The Project Factory must no longer reuse the campus grass material or runtime floor.")
		return

	var grass_floor := factory.get_node_or_null("Project_Factory_Grass_Geometry") as Node3D
	if grass_floor == null or grass_floor.scene_file_path != "res://scenes/project_factory_grass_floor.tscn":
		_fail("The Project Factory must instance its own fully authored grass-floor scene.")
		return
	if not bool(grass_floor.get_meta("geometry_only_floor", false)) or bool(grass_floor.get_meta("uses_textures", true)):
		_fail("The Project Factory grass floor must be geometry-only and texture-free.")
		return
	var ground_collision := grass_floor.get_node_or_null("GroundCollision") as StaticBody3D
	if ground_collision == null:
		_fail("The authored grass floor must provide a walkable collision base.")
		return
	var walkable_shape := ground_collision.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var collision_box: BoxShape3D = null
	if walkable_shape != null:
		collision_box = walkable_shape.shape as BoxShape3D
	if collision_box == null or not collision_box.size.is_equal_approx(Vector3(64, 0.22, 64)):
		_fail("The grass collision must cover the entire 64 x 64 m floor.")
		return
	if not bool(grass_floor.get_meta("full_floor_geometry", false)) or not bool(grass_floor.get_meta("full_floor_walkable", false)):
		_fail("The authored grass geometry and walkable collision must cover the full Project Factory floor.")
		return
	if not bool(grass_floor.get_meta("grass_generation_complete", false)):
		_fail("The Project Factory must finish generating its full-floor grass before becoming ready.")
		return
	if not bool(grass_floor.get_meta("grass_mesh_reused", false)) or int(grass_floor.get_meta("grass_field_count", 0)) != 4 or str(grass_floor.get_meta("grass_geometry_style", "")) != "dense_low_profile_miniature_elephant_grass_shared_mesh_multimesh":
		_fail("The grass floor must reuse one shared blade mesh across four spatially culled fields.")
		return
	if int(grass_floor.get_meta("grass_ground_cover_facets_per_instance", 0)) != 2 or int(grass_floor.get_meta("grass_raised_blades_per_instance", 0)) != 8:
		_fail("Each shared tuft must combine one shallow turf quad with four tiny raised grass blades.")
		return
	if int(grass_floor.get_meta("grass_geometry_instances", 0)) != 128000 or int(grass_floor.get_meta("grass_blade_instances", 0)) != 1024000:
		_fail("The grass floor must contain 128,000 shared clumps and 1,024,000 miniature leaves.")
		return
	if str(grass_floor.get_meta("grass_distribution_pattern", "")) != "seeded_irregular_full_cell_jitter":
		_fail("Grass placement must use deterministic, irregular full-floor distribution.")
		return
	if not bool(grass_floor.get_meta("grass_roots_touch_floor_surface", false)) or float(grass_floor.get_meta("grass_roots_embedded_in_ground_m", -1.0)) != 0.0:
		_fail("Grass roots must start directly on the floor, without floating or burying the foliage.")
		return
	if int(grass_floor.get_meta("grass_triangles_per_tuft", 0)) != 18 or int(grass_floor.get_meta("grass_expected_total_triangles", 0)) != 2304000:
		_fail("The shared geometry must stay within its verified triangle budget.")
		return
	if int(grass_floor.get_meta("grass_multimesh_draw_batches", 0)) != 4:
		_fail("The floor must retain four spatially cullable MultiMesh batches.")
		return

	var blade_fields := grass_floor.find_children("*", "MultiMeshInstance3D", true, false)
	if blade_fields.size() != 4:
		_fail("The Project Factory lawn must use four cullable MultiMesh fields.")
		return

	var shared_blade_mesh: ArrayMesh = null
	var strip_indices := PackedInt32Array()
	for blade_field_value in blade_fields:
		var blade_field := blade_field_value as MultiMeshInstance3D
		if blade_field == null or blade_field.multimesh == null or blade_field.multimesh.instance_count != 32000:
			_fail("Each grass field must contain 32,000 instanced grass tufts.")
			return
		if blade_field.multimesh.visible_instance_count != -1:
			_fail("The MultiMesh must retain Godot’s -1 all-visible default after the transform buffer is built.")
			return
		if blade_field.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			_fail("Grass geometry must cast directional shadows.")
			return
		if not blade_field.multimesh.use_colors:
			_fail("Shared grass tufts must support per-instance green shade variation.")
			return

		var blade_mesh := blade_field.multimesh.mesh as ArrayMesh
		if blade_mesh == null or blade_mesh.get_surface_count() != 1:
			_fail("Grass fields must reuse one simple geometry-only tuft mesh.")
			return
		if shared_blade_mesh == null:
			shared_blade_mesh = blade_mesh
		elif blade_mesh != shared_blade_mesh:
			_fail("Every field must reference the exact same shared grass mesh resource.")
			return

		var blade_material := blade_mesh.surface_get_material(0) as StandardMaterial3D
		if blade_material == null or blade_material.albedo_texture != null or not blade_material.vertex_color_use_as_albedo:
			_fail("Grass blades must use untextured vertex-colored geometry.")
			return
		if blade_material.cull_mode != BaseMaterial3D.CULL_DISABLED or blade_material.roughness > 0.90 or blade_material.metallic_specular < 0.25:
			_fail("Grass geometry must retain lightweight double-sided shading and subtle reflections.")
			return

		var surface_arrays: Array = blade_mesh.surface_get_arrays(0)
		var blade_vertices: PackedVector3Array = surface_arrays[Mesh.ARRAY_VERTEX]
		var blade_colors: PackedColorArray = surface_arrays[Mesh.ARRAY_COLOR]
		var blade_normals: PackedVector3Array = surface_arrays[Mesh.ARRAY_NORMAL]
		var blade_indices: PackedInt32Array = surface_arrays[Mesh.ARRAY_INDEX]
		var blade_max_height := 0.0
		var blade_max_width := 0.0
		for vertex_index in range(blade_vertices.size()):
			var vertex: Vector3 = blade_vertices[vertex_index]
			blade_max_height = maxf(blade_max_height, vertex.y)
			if vertex_index >= 4:
				blade_max_width = maxf(blade_max_width, maxf(absf(vertex.x), absf(vertex.z)))
		if blade_vertices.size() != 36 or blade_colors.size() != blade_vertices.size() or blade_normals.size() != blade_vertices.size() or blade_indices.size() != 54:
			_fail("Each shared tuft must contain a flush ground facet and eight indexed, faceted 3D grass leaves.")
			return
		for color in blade_colors:
			if color.a < 0.999:
				_fail("Grass foliage must be opaque geometry, not transparent alpha cards.")
				return
		var low_cover_vertices := 0
		var raised_blade_vertices := 0
		for vertex_index in range(blade_vertices.size()):
			if vertex_index < 4:
				if blade_vertices[vertex_index].y < 0.0001 or blade_vertices[vertex_index].y > 0.0004:
					_fail("The turf facet must sit almost flush with the floor surface.")
					return
				low_cover_vertices += 1
			else:
				raised_blade_vertices += 1
		if low_cover_vertices != 4 or raised_blade_vertices != 32:
			_fail("The grass mesh must keep its shallow turf facet separate from eight raised leaves.")
			return
		var indexed_blade_vertices := 0
		var referenced_blade_vertices := PackedByteArray()
		referenced_blade_vertices.resize(blade_vertices.size())
		for index_offset in range(6, blade_indices.size()):
			var vertex_index := int(blade_indices[index_offset])
			if vertex_index < 4 or vertex_index >= blade_vertices.size():
				_fail("Every raised leaf facet must reference valid 3D geometry.")
				return
			referenced_blade_vertices[vertex_index] = 1
			indexed_blade_vertices += 1
		if indexed_blade_vertices != 48:
			_fail("All eight leaves must have two indexed geometry facets apiece.")
			return
		var min_leaf_tip_height := INF
		var max_leaf_tip_height := 0.0
		for blade_vertex_index in range(4, blade_vertices.size(), 4):
			var left_root: Vector3 = blade_vertices[blade_vertex_index]
			var right_root: Vector3 = blade_vertices[blade_vertex_index + 1]
			var leaf_ridge: Vector3 = blade_vertices[blade_vertex_index + 2]
			var tip: Vector3 = blade_vertices[blade_vertex_index + 3]
			var root_width := left_root.distance_to(right_root)
			if absf(left_root.y) > 0.00001 or absf(right_root.y) > 0.00001:
				_fail("Each leaf base must begin at the exact walkable floor plane.")
				return
			var horizontal_reach := Vector2(
				tip.x - (left_root.x + right_root.x) * 0.5,
				tip.z - (left_root.z + right_root.z) * 0.5
			).length()
			if root_width < 0.002 or root_width > 0.005 or tip.y < 0.035 or tip.y > 0.05 or horizontal_reach < 0.006 or horizontal_reach > 0.022:
				_fail("Each miniature elephant-grass leaf must be narrow, elongated, pointed and short.")
				return
			if leaf_ridge.y <= 0.0 or leaf_ridge.y >= tip.y:
				_fail("Each leaf must have a raised 3D ridge between its floor-level base and pointed tip.")
				return
			min_leaf_tip_height = minf(min_leaf_tip_height, tip.y)
			max_leaf_tip_height = maxf(max_leaf_tip_height, tip.y)
			for local_vertex_index in range(4):
				if referenced_blade_vertices[blade_vertex_index + local_vertex_index] == 0:
					_fail("A blade vertex is not referenced by the rendered mesh index buffer.")
					return
		if max_leaf_tip_height - min_leaf_tip_height < 0.002:
			_fail("Miniature leaves must have small natural variations in height.")
			return
		if blade_max_height < 0.035 or blade_max_height > 0.05 or blade_max_width > 0.03:
			_fail("Grass must remain short, narrow and low-profile rather than tall or shrub-like.")
			return

		var strip_index := int(blade_field.get_meta("grass_strip_index", -1))
		if strip_index < 0 or strip_index >= 4 or strip_indices.has(strip_index):
			_fail("Each MultiMesh field must identify one unique vertical grass strip.")
			return
		strip_indices.append(strip_index)
		var field_bounds: AABB = blade_field.custom_aabb
		if field_bounds.size.x < 16.0 or field_bounds.size.z < 64.0 or field_bounds.size.y < 0.10:
			_fail("Each MultiMesh field needs a correct 16 x 64 m vertical-strip culling bound.")
			return

		if int(blade_field.get_meta("grass_instance_buffer_float_count", 0)) != 32000 * 16:
			_fail("Each grass strip must upload one complete 16-float-per-instance buffer.")
			return
		var first_root: Vector3 = blade_field.get_meta("grass_first_root_position", Vector3.ZERO)
		var last_root: Vector3 = blade_field.get_meta("grass_last_root_position", Vector3.ZERO)
		for sample_root in [first_root, last_root]:
			if absf(sample_root.y) > 0.00001:
				_fail("Sampled grass clump origins must lie directly on the floor plane.")
				return
			if sample_root.x < -32.0 or sample_root.x > 32.0 or sample_root.z < -32.0 or sample_root.z > 32.0:
				_fail("Sampled grass roots must remain inside the walkable 64 x 64 m floor.")
				return

	if strip_indices.size() != 4:
		_fail("All four vertical grass strips must be present.")
		return
	var coverage: PackedInt32Array = grass_floor.get_meta("grass_coverage_bins", PackedInt32Array())
	if coverage.size() != 16:
		_fail("The grass generator must report all 16 full-floor coverage bins.")
		return
	var coverage_total := 0
	for coverage_index in range(16):
		coverage_total += coverage[coverage_index]
		if coverage[coverage_index] < 5000:
			_fail("Grass coverage bin %d contains only %d generated tufts; expected at least 5,000 across the full floor." % [coverage_index, coverage[coverage_index]])
			return
	if coverage_total != 128000 or int(grass_floor.get_meta("grass_coverage_total", 0)) != 128000:
		_fail("The full-floor grass coverage must account for all 128,000 generated tufts.")
		return

	var ground_base := grass_floor.get_node_or_null("Ground_Base") as MeshInstance3D
	if ground_base == null or ground_base.mesh == null:
		_fail("The authored floor must include its own geometric base.")
		return
	var ground_material := ground_base.mesh.surface_get_material(0) as StandardMaterial3D
	if ground_material == null or ground_material.albedo_texture != null:
		_fail("The factory base must not use a texture.")
		return
	var ground_box := ground_base.mesh as BoxMesh
	if ground_box == null or not ground_box.size.is_equal_approx(Vector3(64, 0.22, 64)):
		_fail("The visible grass base must cover the full 64 x 64 m work area.")
		return
	if ground_material.albedo_color.g <= ground_material.albedo_color.r or ground_material.roughness > 0.90 or ground_material.metallic_specular < 0.25:
		_fail("The ground base must use a natural green, subtly reflective geometry-only finish.")
		return

	var factory_sun := factory.get_node_or_null("Campus_Matched_Soft_Daylight") as DirectionalLight3D
	if factory_sun == null or not factory_sun.shadow_enabled:
		_fail("The Project Factory must enable directional shadows for its geometry-only grass.")
		return
	var player := factory.get_node_or_null("PlayerCharacter") as CharacterBody3D
	if player == null:
		_fail("The Project Factory must retain its walkable first-person work-scene controller.")
		return
	var hud := factory.find_child("ProjectFactoryHUD", true, false) as Control
	var joystick := factory.find_child("MovementJoystick", true, false) as Control
	if hud == null or joystick == null:
		_fail("The empty Project Factory must retain its navigation and movement controls.")
		return
	for _frame in range(6):
		await physics_frame
	if not player.is_on_floor():
		_fail("The character must stand on the grass floor collision without falling through.")
		return
	var start_position := player.global_position
	joystick.set("_value", Vector2(0.0, 0.10))
	for _frame in range(24):
		await physics_frame
	joystick.set("_value", Vector2.ZERO)
	if not player.is_on_floor() or player.global_position.z >= start_position.z - 0.08 or player.global_position.y < -0.02:
		_fail("The character must be able to walk across the tiny raised grass while staying grounded.")
		return
	if factory.get_node_or_null("Campus_Matched_World_Environment") == null:
		_fail("The Project Factory must keep the shared campus environment while remaining empty.")
		return
	if str(factory.get_meta("project_factory_view", "")) != "walkable_empty_project_work_area":
		_fail("The Project Factory must identify itself as the empty work area, not a gate showroom.")
		return

	print("PROJECT_FACTORY_SMOKE_TEST: PASS")
	factory.queue_free()
	await process_frame
	quit(0)


func _fail(message: String) -> void:
	push_error("[Project Factory Smoke] " + message)
	quit(1)
