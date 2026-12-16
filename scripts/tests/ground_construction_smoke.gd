extends SceneTree

const GroundSurfaceLibraryScript = preload("res://scripts/world/ground_surface_library.gd")
const GroundConstructionManagerScript = preload("res://scripts/world/ground_construction_manager.gd")
const GroundConstructionWorksiteScene: PackedScene = preload("res://scenes/ground_construction_worksite.tscn")
const GroundPlotSurfaceScene: PackedScene = preload("res://scenes/ground_plot_surface.tscn")
const CampusLandPlotsScene: PackedScene = preload("res://scenes/campus_land_plots.tscn")
const CampusGroundBaseScene: PackedScene = preload("res://scenes/campus_ground_base.tscn")
const CampusLandPlotScene: PackedScene = preload("res://scenes/campus_land_plot.tscn")
const FenceWorkerProfilesScript = preload("res://scripts/world/fence_worker_profiles.gd")

const EXPECTED_GROUNDS := [
	{"id":"natural_grass","price":0,"days":0},
	{"id":"concrete_ground","price":10000000,"days":60},
	{"id":"asphalt_ground","price":14500000,"days":65},
	{"id":"interlock_tiles","price":20000000,"days":70}
]


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var designs := GroundSurfaceLibraryScript.get_designs()
	if designs.size() != EXPECTED_GROUNDS.size():
		_fail("The Ground library must expose exactly four configured finishes.")
		return
	for index in range(EXPECTED_GROUNDS.size()):
		var expected: Dictionary = EXPECTED_GROUNDS[index]
		var actual: Dictionary = designs[index]
		if str(actual.get("id", "")) != str(expected["id"]) or int(actual.get("price", -1)) != int(expected["price"]) or int(actual.get("duration_days", -1)) != int(expected["days"]):
			_fail("Ground finish %d has an incorrect id, price or construction duration." % index)
			return
		var ground_id := str(expected["id"])
		var image := GroundSurfaceLibraryScript.create_ground_image(ground_id, 128, 96)
		if image == null or image.get_width() != 128 or image.get_height() != 96:
			_fail("The " + ground_id + " ground image did not generate at the requested mobile texture size.")
			return
		var material := GroundSurfaceLibraryScript.create_material(ground_id)
		if material == null or material.albedo_texture == null:
			_fail("The " + ground_id + " finish has no usable 3D surface material.")
			return
		if ground_id == "concrete_ground":
			if not image.has_mipmaps():
				_fail("Concrete must generate mipmaps for stable mobile rendering at distance.")
				return
			var minimum_tone := 1.0
			var maximum_tone := 0.0
			for y in range(image.get_height()):
				for x in range(image.get_width()):
					var pixel := image.get_pixel(x, y)
					var tone := (pixel.r + pixel.g + pixel.b) / 3.0
					minimum_tone = minf(minimum_tone, tone)
					maximum_tone = maxf(maximum_tone, tone)
			if minimum_tone < 0.30 or maximum_tone > 0.62 or maximum_tone - minimum_tone < 0.02 or maximum_tone - minimum_tone > 0.13:
				_fail("Concrete must stay medium grey with restrained, visible natural cement variation.")
				return
			if not is_equal_approx(material.uv1_scale.x, 32.0) or not is_equal_approx(material.uv1_scale.y, 24.0):
				_fail("Concrete grain must repeat at a fine real-world scale instead of stretching across the full plot.")
				return
			if float(material.roughness) < 0.96 or float(material.metallic_specular) > 0.20:
				_fail("Concrete must remain matte and avoid bright polished-looking glare.")
				return
			if str(material.get_meta("ground_surface_style", "")) != "matte_cast_concrete_fine_aggregate" or str(material.get_meta("ground_render_strategy", "")) != "single_plane_shared_mipmapped_texture":
				_fail("Concrete must keep its fine detail inside the shared single-plane texture.")
				return
			if GroundSurfaceLibraryScript.create_material("concrete_ground") != material:
				_fail("All campus plots must share one cached concrete material and texture.")
				return

		if ground_id == "asphalt_ground":
			if not image.has_mipmaps():
				_fail("Asphalt aggregate texture must generate mipmaps for stable mobile rendering at distance.")
				return
			var asphalt_material_texture := material.albedo_texture as ImageTexture
			var asphalt_material_image := asphalt_material_texture.get_image() if asphalt_material_texture != null else null
			if asphalt_material_image == null or asphalt_material_image.get_width() != 256 or asphalt_material_image.get_height() != 256 or not asphalt_material_image.has_mipmaps():
				_fail("The cached asphalt material must use the full 256-by-256 mipmapped aggregate texture.")
				return
			var asphalt_min_tone := 1.0
			var asphalt_max_tone := 0.0
			for sample_y in range(0, asphalt_material_image.get_height(), 32):
				for sample_x in range(0, asphalt_material_image.get_width(), 32):
					var sample_pixel := asphalt_material_image.get_pixel(sample_x, sample_y)
					var sample_tone := (sample_pixel.r + sample_pixel.g + sample_pixel.b) / 3.0
					asphalt_min_tone = minf(asphalt_min_tone, sample_tone)
					asphalt_max_tone = maxf(asphalt_max_tone, sample_tone)
			if asphalt_max_tone - asphalt_min_tone < 0.02 or asphalt_max_tone - asphalt_min_tone > 0.10:
				_fail("Plot asphalt must keep visible fine aggregate without excessive contrast or bright speckling.")
				return
			if not is_equal_approx(material.uv1_scale.x, 94.0 / 3.0) or not is_equal_approx(material.uv1_scale.y, 138.0 / 3.0):
				_fail("Asphalt aggregate texture must repeat at a consistent 3 m real-world scale across every plot.")
				return
			if float(material.roughness) < 0.98 or float(material.metallic_specular) > 0.15:
				_fail("Asphalt must retain a dry, matte finish without excessive specular glare.")
				return
			if str(material.get_meta("ground_surface_style", "")) != "tileable_bitumen_with_fine_mineral_aggregate" or str(material.get_meta("ground_render_strategy", "")) != "single_plane_tileable_256px_mipmapped_texture":
				_fail("Asphalt aggregate detail must stay on the shared single-plane mipmapped texture.")
				return
			if GroundSurfaceLibraryScript.create_material("asphalt_ground") != material:
				_fail("All asphalt plot surfaces must reuse one cached material and texture.")
				return

		if ground_id == "interlock_tiles":
			var joint_colour := image.get_pixel(0, 0)
			var paver_face_colour := image.get_pixel(8, 6)
			if paver_face_colour.r <= joint_colour.r + 0.10:
				_fail("Interlock pavers must have visible concrete faces separated by narrow, darker joints.")
				return
			if not image.has_mipmaps():
				_fail("Interlock texture must generate mipmaps for stable mobile rendering at distance.")
				return
			if not is_equal_approx(material.uv1_scale.x, 26.0) or not is_equal_approx(material.uv1_scale.y, 29.0):
				_fail("Interlock pavers must repeat at approximately 0.90 m by 0.60 m across the campus plot.")
				return
			if float(material.roughness) < 0.95 or float(material.metallic_specular) > 0.25:
				_fail("Interlock concrete must remain matte and avoid excessive surface glare.")
				return
			if str(material.get_meta("ground_render_strategy", "")) != "single_plane_repeated_mipmapped_texture":
				_fail("Interlock detail must stay on one repeated plane rather than spawning individual paver meshes.")
				return
			if GroundSurfaceLibraryScript.create_material("interlock_tiles") != material:
				_fail("All campus plots must share one cached interlock material and texture.")
				return

	if not GroundSurfaceLibraryScript.is_valid_ground("natural_grass") or GroundSurfaceLibraryScript.is_valid_ground("unknown_ground"):
		_fail("Ground id validation must accept only the four configured finishes.")
		return

	var authored_worksite := GroundConstructionWorksiteScene.instantiate()
	if authored_worksite == null or not (authored_worksite is Node3D) or authored_worksite.get_script() != GroundConstructionManagerScript:
		_fail("Ground construction worksite must load from its authored TSCN with the manager script attached.")
		return
	authored_worksite.free()

	var authored_land_plots := CampusLandPlotsScene.instantiate() as Node3D
	if not is_instance_valid(authored_land_plots) or authored_land_plots.get_child_count() != 32:
		_fail("The campus land-plots TSCN must author all 32 plot instances without runtime scene generation.")
		return
	for plot_index in range(32):
		var authored_section := authored_land_plots.get_node_or_null("Section_%02d" % (plot_index + 1)) as Node3D
		if not is_instance_valid(authored_section) or authored_section.get_node_or_null("Plot_Ground") == null:
			_fail("The authored campus land-plots TSCN is missing a plot or its ground surface.")
			return
	authored_land_plots.free()

	var authored_plot_surface := GroundPlotSurfaceScene.instantiate() as MeshInstance3D
	if not is_instance_valid(authored_plot_surface) or not (authored_plot_surface.mesh is PlaneMesh):
		_fail("Each plot ground must instantiate the authored PlaneMesh scene.")
		return
	var authored_plot_mesh := authored_plot_surface.mesh as PlaneMesh
	if not is_equal_approx(authored_plot_mesh.size.x, 94.0) or not is_equal_approx(authored_plot_mesh.size.y, 138.0):
		_fail("The authored plot ground scene must preserve the 94 m by 138 m plot footprint.")
		return
	authored_plot_surface.free()

	var campus_ground_base := CampusGroundBaseScene.instantiate() as Node3D
	var campus_terrain := campus_ground_base.get_node_or_null("Terrain") as MeshInstance3D if is_instance_valid(campus_ground_base) else null
	var campus_ground_collider := campus_ground_base.get_node_or_null("GroundCollider/CollisionShape3D") as CollisionShape3D if is_instance_valid(campus_ground_base) else null
	if not is_instance_valid(campus_terrain) or not (campus_terrain.mesh is PlaneMesh):
		_fail("The campus ground base must load its authored terrain PlaneMesh from TSCN.")
		return
	var campus_terrain_mesh := campus_terrain.mesh as PlaneMesh
	if not is_equal_approx(campus_terrain_mesh.size.x, 800.0) or not is_equal_approx(campus_terrain_mesh.size.y, 600.0):
		_fail("The authored campus terrain must preserve the 800 m by 600 m footprint.")
		return
	if not is_instance_valid(campus_ground_collider) or not (campus_ground_collider.shape is BoxShape3D):
		_fail("The campus ground collision must be authored in the campus ground TSCN.")
		return
	campus_ground_base.free()

	var campus_land_plot := CampusLandPlotScene.instantiate() as Node3D
	var campus_plot_ground := campus_land_plot.get_node_or_null("Plot_Ground") as MeshInstance3D if is_instance_valid(campus_land_plot) else null
	if not is_instance_valid(campus_plot_ground) or not (campus_plot_ground.mesh is PlaneMesh):
		_fail("Campus land plots must load their ground surface through the authored land-plot TSCN.")
		return
	campus_land_plot.free()

	var campus_land_plots := CampusLandPlotsScene.instantiate() as Node3D
	if not is_instance_valid(campus_land_plots) or campus_land_plots.get_child_count() != 32:
		_fail("The authored campus land-plots scene must contain all 32 permanent plot instances.")
		return
	for plot_index in range(32):
		var authored_section := campus_land_plots.get_node_or_null("Section_%02d" % (plot_index + 1)) as Node3D
		var authored_ground := authored_section.get_node_or_null("Plot_Ground") as MeshInstance3D if is_instance_valid(authored_section) else null
		if not is_instance_valid(authored_ground) or not (authored_ground.mesh is PlaneMesh):
			_fail("Every authored campus section must contain its own Plot_Ground surface.")
			return
	campus_land_plots.free()

	var authored_fence_scene := load("res://scenes/campus_fence.tscn") as PackedScene
	var authored_fence := authored_fence_scene.instantiate() as Node3D if authored_fence_scene != null else null
	var authored_fence_visuals := authored_fence.get_node_or_null("Fence_Visual_Chunks") as Node3D if is_instance_valid(authored_fence) else null
	var authored_fence_collisions := authored_fence.get_node_or_null("Fence_Collisions") as StaticBody3D if is_instance_valid(authored_fence) else null
	var authored_fence_gates := authored_fence.get_node_or_null("Property_Gates") as Node3D if is_instance_valid(authored_fence) else null
	if not is_instance_valid(authored_fence_visuals) or authored_fence_visuals.get_child_count() != 8 or not is_instance_valid(authored_fence_collisions) or not is_instance_valid(authored_fence_gates) or authored_fence_gates.get_child_count() != 72 or authored_fence_collisions.get_child_count() != 4296:
		_fail("The campus fence scene must author all 32 plot visual chunks, 4,296 collision spans, and 72 fixed locked gates.")
		return
	for plot_index in range(32):
		var plot_number := plot_index + 1
		var group_start := floori(float(plot_index) / 4.0) * 4 + 1
		var group_end := group_start + 3
		var plot_path := "Fence_Plots_%02d_%02d/Plot_%02d" % [group_start, group_end, plot_number]
		var plot_root := authored_fence_visuals.get_node_or_null(plot_path) as Node3D
		var plot_posts := plot_root.get_node_or_null("Plot_%02d_Posts" % plot_number) as MultiMeshInstance3D if is_instance_valid(plot_root) else null
		var plot_pickets := plot_root.get_node_or_null("Plot_%02d_Pickets" % plot_number) as MultiMeshInstance3D if is_instance_valid(plot_root) else null
		if not is_instance_valid(plot_posts) or not is_instance_valid(plot_pickets) or plot_posts.multimesh == null or plot_pickets.multimesh == null:
			_fail("The authored fence scene is missing Plot %02d post or picket MultiMeshes." % plot_number)
			return
	authored_fence.free()

	var campus_script_source := FileAccess.get_file_as_string("res://scripts/world/company_campus.gd")
	var authored_loader_source := FileAccess.get_file_as_string("res://scripts/core/authored_scene_loader.gd")
	var campus_scene_source := FileAccess.get_file_as_string("res://scenes/company_campus.tscn")
	var game_scene_loader_source := FileAccess.get_file_as_string("res://scripts/digitalworld_game.gd")
	if not campus_script_source.contains("CAMPUS_GROUND_BASE_SCENE_PATH") or not campus_script_source.contains("CAMPUS_LAND_PLOTS_SCENE_PATH") or not campus_script_source.contains("GROUND_CONSTRUCTION_WORKSITE_SCENE_PATH"):
		_fail("Campus ground geometry and its construction manager must be sourced from authored TSCN paths.")
		return
	for forbidden_token in ["GroundPlotSurfaceScene", "GroundConstructionManagerScene", "PackedScene.new(", "ResourceSaver.save(", "save_generated_scene_snapshot", "func _create_grass_clump_mesh(", "func _create_tree_trunk_mesh(", "func _create_tree_canopy_mesh(", "func _append_tapered_branch(", "func _append_leaf_cluster("]:
		if campus_script_source.contains(forbidden_token):
			_fail("Campus ground runtime script contains forbidden scene caching or generation code: " + forbidden_token)
			return
	if not authored_loader_source.contains("ResourceLoader.CACHE_MODE_IGNORE_DEEP") or not game_scene_loader_source.contains("ResourceLoader.CACHE_MODE_IGNORE_DEEP"):
		_fail("The campus root scene and its authored dependencies must load with deep resource caching disabled.")
		return
	for fixed_scene_path in ["campus_environment.tscn", "campus_ground_base.tscn", "campus_land_plots.tscn", "campus_roads.tscn", "campus_grass_chunks.tscn", "campus_tree_layout.tscn", "campus_fence.tscn", "fence_construction_worksite.tscn", "ground_construction_worksite.tscn"]:
		if not campus_scene_source.contains(fixed_scene_path):
			_fail("The fixed campus hierarchy is missing its authored child scene: " + fixed_scene_path)
			return
	var game_script_source := FileAccess.get_file_as_string("res://scripts/digitalworld_game.gd")
	if game_script_source.contains("_campus_snapshot_values") or game_script_source.contains("_save_company_campus_snapshot") or game_script_source.contains("_load_generated_scene_snapshot(\"company-campus\""):
		_fail("The campus ground must not be included in generated-scene snapshot caching.")
		return

	# Fixed campus grass, road markings and trees must have serialized MultiMesh buffers.
	var authored_roads_scene := load("res://scenes/campus_roads.tscn") as PackedScene
	var authored_roads := authored_roads_scene.instantiate() as Node3D if authored_roads_scene != null else null
	var authored_road_markings := authored_roads.get_node_or_null("Campus_Road_Markings") as MultiMeshInstance3D if is_instance_valid(authored_roads) else null
	if not is_instance_valid(authored_roads) or authored_roads.get_child_count() != 7 or authored_road_markings == null or authored_road_markings.multimesh == null or authored_road_markings.multimesh.instance_count != 255 or authored_road_markings.multimesh.buffer.size() != 255 * 12:
		_fail("The authored road scene must preserve six corridors and 255 packed 3D dash transforms.")
		return
	authored_roads.free()

	var authored_grass_scene := load("res://scenes/campus_grass_chunks.tscn") as PackedScene
	var authored_grass := authored_grass_scene.instantiate() as Node3D if authored_grass_scene != null else null
	if not is_instance_valid(authored_grass) or authored_grass.get_child_count() != 32:
		_fail("The authored campus grass scene must contain thirty-two plot chunks.")
		return
	var authored_grass_count := 0
	for grass_value in authored_grass.get_children():
		var grass_chunk := grass_value as MultiMeshInstance3D
		if grass_chunk == null or grass_chunk.multimesh == null or grass_chunk.multimesh.mesh == null:
			_fail("Every plot grass chunk must load its authored clump mesh and MultiMesh.")
			return
		if not grass_chunk.multimesh.use_colors or grass_chunk.multimesh.buffer.size() != grass_chunk.multimesh.instance_count * 16:
			_fail("Every grass chunk must load its authored transforms and per-instance colors from its packed buffer.")
			return
		authored_grass_count += grass_chunk.multimesh.instance_count
	if authored_grass_count != 7600:
		_fail("The authored grass chunks must serialize all 7,600 clump transforms.")
		return
	authored_grass.free()

	var authored_tree_scene := load("res://scenes/campus_tree_layout.tscn") as PackedScene
	var authored_tree_root := authored_tree_scene.instantiate() as Node3D if authored_tree_scene != null else null
	var authored_tree_visuals := authored_tree_root.get_node_or_null("Campus_Tree_Visual_Chunks") as Node3D if is_instance_valid(authored_tree_root) else null
	var authored_tree_collisions := authored_tree_root.get_node_or_null("Campus_Tree_Collisions") as StaticBody3D if is_instance_valid(authored_tree_root) else null
	if not is_instance_valid(authored_tree_visuals) or authored_tree_visuals.get_child_count() != 8 or not is_instance_valid(authored_tree_collisions) or authored_tree_collisions.get_child_count() != 44:
		_fail("The authored tree scene must contain eight visual batches and forty-four collider shapes.")
		return
	var authored_tree_instance_count := 0
	for tree_chunk_value in authored_tree_visuals.get_children():
		var tree_chunk := tree_chunk_value as MultiMeshInstance3D
		if tree_chunk == null or tree_chunk.multimesh == null or tree_chunk.multimesh.mesh == null or tree_chunk.multimesh.instance_count != 11:
			_fail("Each campus tree edge chunk must serialize eleven visual transforms.")
			return
		var expected_tree_buffer_size := tree_chunk.multimesh.instance_count * (16 if tree_chunk.multimesh.use_colors else 12)
		if tree_chunk.multimesh.buffer.size() != expected_tree_buffer_size:
			_fail("Each campus tree edge chunk must load its authored transform and optional color buffer.")
			return
		authored_tree_instance_count += tree_chunk.multimesh.instance_count
	if authored_tree_instance_count != 88:
		_fail("The authored campus tree visuals must preserve forty-four trunks and forty-four canopies.")
		return
	authored_tree_root.free()

	var profiles := FenceWorkerProfilesScript.get_profiles()
	var crew_controller := GroundConstructionManagerScript.new()
	if profiles.size() < crew_controller.get_expected_worker_count():
		_fail("The shared realistic human profile library must provide all ten Ground inspectors.")
		return
	if crew_controller.get_expected_worker_count() != 10 or crew_controller.get_machine_count() != 2:
		_fail("A paid Ground project must reserve exactly ten inspectors and two machines.")

	# Legacy parcel saves without a ground_type must remain natural grass. Applying
	# a selected paved type must affect only that plot's Plot_Ground node.
	var sections_root := Node3D.new()
	root.add_child(sections_root)
	for section_index in range(2):
		var section := Node3D.new()
		section.name = "Section_%02d" % (section_index + 1)
		sections_root.add_child(section)
		var plot_surface := MeshInstance3D.new()
		plot_surface.name = "Plot_Ground"
		plot_surface.mesh = PlaneMesh.new()
		section.add_child(plot_surface)
	var road_material := StandardMaterial3D.new()
	road_material.albedo_color = Color("#222222")
	var road_surface := MeshInstance3D.new()
	road_surface.material_override = road_material
	root.add_child(road_surface)
	var grass_material := GroundSurfaceLibraryScript.create_material("natural_grass")
	crew_controller.initialize(sections_root, null, grass_material, [{"id":"LAND-01"}], {}, 1577836800.0)
	var plot_one := sections_root.get_node("Section_01/Plot_Ground") as MeshInstance3D
	var plot_two := sections_root.get_node("Section_02/Plot_Ground") as MeshInstance3D
	if str(plot_one.get_meta("ground_type", "")) != "natural_grass" or plot_one.material_override != grass_material:
		_fail("A legacy parcel without saved Ground data must keep the existing Natural Grass default.")
		return
	crew_controller.configure_state(
		[{"id":"LAND-01","ground_type":"natural_grass"},{"id":"LAND-02","ground_type":"interlock_tiles"}],
		{},
		1577836800.0
	)
	if str(plot_one.get_meta("ground_type", "")) != "natural_grass" or str(plot_two.get_meta("ground_type", "")) != "interlock_tiles":
		_fail("Ground application must remain independent for each parcel.")
		return
	var applied_interlock := plot_two.material_override as StandardMaterial3D
	if applied_interlock == null or not is_equal_approx(applied_interlock.uv1_scale.x, 26.0) or not is_equal_approx(applied_interlock.uv1_scale.y, 29.0):
		_fail("The selected plot must receive the correctly scaled Interlock material.")
		return
	if not (plot_two.mesh is PlaneMesh):
		_fail("Interlock detail must use the existing single plot plane, not per-paver geometry.")
		return
	if applied_interlock != GroundSurfaceLibraryScript.create_material("interlock_tiles"):
		_fail("The applied plot must reuse the shared cached Interlock material.")
		return
	if road_surface.material_override != road_material:
		_fail("Changing a plot Ground type must never modify the campus roads.")
		return

	# A replacement must start from the finish already installed on this plot,
	# not from the Natural Grass default. The first machine pass then replaces
	# only its swept area while the untouched image remains the previous finish.
	var previous_ground_material := plot_two.material_override as StandardMaterial3D
	var previous_ground_texture := previous_ground_material.albedo_texture as Texture2D if previous_ground_material != null else null
	var expected_previous_image := previous_ground_texture.get_image() if previous_ground_texture != null else null
	if expected_previous_image == null or expected_previous_image.is_empty():
		_fail("The installed Interlock finish must expose its image for a progressive replacement.")
		return
	expected_previous_image.resize(256, 192, Image.INTERPOLATE_LANCZOS)
	crew_controller.set("_active_plot_id", "LAND-02")
	crew_controller.set("_active_plot_root", sections_root.get_node("Section_02"))
	crew_controller.set("_active_ground", plot_two)
	crew_controller.set("_target_ground_id", "concrete_ground")
	crew_controller.call("_prepare_progressive_surface")
	var transition_images: Dictionary = crew_controller.get("_surface_images")
	var transition_targets: Dictionary = crew_controller.get("_target_images")
	var transition_image := transition_images.get("LAND-02") as Image
	var transition_target := transition_targets.get("LAND-02") as Image
	var transition_material := plot_two.material_override as StandardMaterial3D
	if transition_image == null or transition_target == null or transition_material == null:
		_fail("The progressive replacement must prepare a live source image, target image and transition material.")
		return
	if str(plot_two.get_meta("ground_type", "")) != "interlock_tiles" or str(plot_two.get_meta("ground_transition_source_type", "")) != "interlock_tiles" or str(plot_two.get_meta("ground_target_type", "")) != "concrete_ground":
		_fail("An in-progress upgrade must retain Interlock as the current finish until each area is physically replaced.")
		return
	if not is_equal_approx(transition_material.uv1_scale.x, previous_ground_material.uv1_scale.x) or not is_equal_approx(transition_material.uv1_scale.y, previous_ground_material.uv1_scale.y):
		_fail("The replacement must initially preserve the installed finish's texture scale.")
		return
	for probe in [Vector2i(0, 0), Vector2i(16, 16), Vector2i(255, 191)]:
		if not transition_image.get_pixel(probe.x, probe.y).is_equal_approx(expected_previous_image.get_pixel(probe.x, probe.y)):
			_fail("The new ground transition image must exactly begin with the previous Interlock finish.")
			return
	var test_routes: Array = [
		[Vector3(-1.0, 0.0, 0.0), Vector3(1.0, 0.0, 0.0)],
		[Vector3(0.0, 0.0, -1.0), Vector3(0.0, 0.0, 1.0)]
	]
	var test_route_lengths: Array[float] = [2.0, 2.0]
	crew_controller.set("_routes", test_routes)
	crew_controller.set("_route_lengths", test_route_lengths)
	crew_controller.call("_stamp_route_range", 0, 0.0, 1.3)
	if not transition_image.get_pixel(128, 96).is_equal_approx(transition_target.get_pixel(128, 96)):
		_fail("The machine sweep must paint the new Concrete finish into the area it passes over.")
		return
	if not transition_image.get_pixel(0, 0).is_equal_approx(expected_previous_image.get_pixel(0, 0)):
		_fail("The machine sweep must leave the untouched plot area on its previous Interlock finish.")
		return
	if str(plot_two.get_meta("ground_type", "")) != "interlock_tiles" or not bool(plot_two.get_meta("ground_installation_in_progress", false)):
		_fail("The previous ground type must remain authoritative until the replacement project completes.")
		return

	var same_route_length := 900.0
	var concrete_speed := GroundConstructionManagerScript.calculate_machine_speed(same_route_length, 60.0)
	var asphalt_speed := GroundConstructionManagerScript.calculate_machine_speed(same_route_length, 65.0)
	var interlock_speed := GroundConstructionManagerScript.calculate_machine_speed(same_route_length, 70.0)
	if concrete_speed <= asphalt_speed or asphalt_speed <= interlock_speed or interlock_speed <= 0.0:
		_fail("Ground machine travel speed must be derived from each project's duration.")
		return
	if not is_equal_approx(concrete_speed, same_route_length / (60.0 * 3.0 * 0.90)):
		_fail("Ground machine speed no longer matches the in-game clock and ground-laying work window.")
		return

	print("GROUND_CONSTRUCTION_SMOKE_TEST: PASS | per_plot_finishes=verified | progressive_replacement_preserves_current_finish=verified | machine_sweep_changes_only_covered_area=verified")
	crew_controller.free()
	sections_root.free()
	road_surface.free()
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	print("GROUND_CONSTRUCTION_SMOKE_TEST: FAIL: " + message)
	quit(1)
