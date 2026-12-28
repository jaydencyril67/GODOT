extends SceneTree

const WORLD := "res://scenes/World.tscn"
const FENCE_STEP_1 := "res://scenes/world/wooden_fence_step_1.tscn"
const FENCE_BRICK_STEP_1 := "res://scenes/world/brick_fence_step_1.tscn"
const METAL_FENCE_STEP_1 := "res://scenes/world/metal_fence_step_1.tscn"
const METAL_FENCE_WORLD_BATCH := "res://scenes/world/world_plot_metal_fence_geometry.tscn"
const METAL_FENCE_MATERIAL := "res://scenes/world/world_metal_fence_material.tres"
const METAL_TEXTURES := [
	"res://Textures/Metal/1Albedo.jpg",
	"res://Textures/Metal/1Metalic.jpg",
	"res://Textures/Metal/1Normal.jpg",
	"res://Textures/Metal/1Ao.jpg"
]
const FENCE_BRICK_MATERIALS := [
	"res://scenes/world/world_brick_fence_north_south_material.tres",
	"res://scenes/world/world_brick_fence_east_west_material.tres",
	"res://scenes/world/world_brick_fence_detail_material.tres"
]
const FENCE_BRICK_COPING_MATERIAL := "res://scenes/world/world_brick_fence_coping_material.tres"
const BRICK_TEXTURES := [
	"res://Textures/Bricks/file_00000000aa1491f485401d8a9630e707_diffuse.jpg",
	"res://Textures/Bricks/file_00000000aa1491f485401d8a9630e707_normal.jpg",
	"res://Textures/Bricks/file_00000000aa1491f485401d8a9630e707_roughness.jpg",
	"res://Textures/Bricks/file_00000000aa1491f485401d8a9630e707_ao.jpg"
]
const BRICK_UV_SCALES := [
	Vector3(0.25, 0.625, 0.25),
	Vector3(0.25, 0.625, 0.25),
	Vector3(0.25, 0.625, 0.25)
]
const FENCE_WORLD_BATCH := "res://scenes/world/world_plot_fence_geometry.tscn"
const FENCE_WOOD_MATERIAL := "res://scenes/world/world_wood_fence_material.tres"
const GATE_WOOD_MATERIAL := "res://scenes/world/world_wood_gate_material.tres"
const WOOD_TEXTURES := [
	"res://Textures/Wood/1Albedo4.jpg",
	"res://Textures/Wood/1Normal4.jpg",
	"res://Textures/Wood/1Roughness3.jpg",
	"res://Textures/Wood/1Ao4.jpg"
]
const WOOD_IMPORTS := [
	"res://Textures/Wood/1Albedo4.jpg.import",
	"res://Textures/Wood/1Normal4.jpg.import",
	"res://Textures/Wood/1Roughness3.jpg.import",
	"res://Textures/Wood/1Ao4.jpg.import"
]
const SIDE := 707.1067811865476
const COLUMNS := 6
const ROWS := 5
const ROAD_WIDTH := 24.0
const EDGE_MARGIN := 6.0
const PLOT_WIDTH := (SIDE - 2.0 * EDGE_MARGIN - (COLUMNS + 1) * ROAD_WIDTH) / COLUMNS
const PLOT_DEPTH := (SIDE - 2.0 * EDGE_MARGIN - (ROWS + 1) * ROAD_WIDTH) / ROWS
const GRASS_TEXTURES := [
	"res://Textures/Grass/grass_dec_27_basecolor.jpg",
	"res://Textures/Grass/grass_dec_27_normal.jpg",
	"res://Textures/Grass/grass_dec_27_roughness.jpg",
	"res://Textures/Grass/grass_dec_27_ao.jpg",
	"res://Textures/Grass/grass_dec_27_height.jpg"
]
const ASPHALT_TEXTURES := [
	"res://Textures/Asphalt/Color.jpg",
	"res://Textures/Asphalt/NormalGL.jpg",
	"res://Textures/Asphalt/Roughness.jpg",
	"res://Textures/Asphalt/AmbientOcclusion.jpg"
]
const INTERLOCK_MATERIAL := "res://scenes/world/world_interlock_plot_material.tres"
const INTERLOCK_TEXTURES := [
	"res://Textures/Interlock/Albedo.jpg",
	"res://Textures/Interlock/Normal.jpg",
	"res://Textures/Interlock/Roughness.jpg",
	"res://Textures/Interlock/Ao.jpg"
]

const REMOVED := [
	"res://scenes/world_ground_rocky.tscn",
	"res://scenes/world_ground_asphalt.tscn",
	"res://scenes/world_ground_interlocked.tscn",
	"res://shaders/world_ground_rocky.gdshader",
	"res://shaders/world_ground_asphalt.gdshader",
	"res://shaders/world_ground_interlocked.gdshader",
	"res://scenes/grass_shrub.tscn",
	"res://scenes/grass_shrub_field.tscn",
	"res://assets/world/grass_shrub_mesh.obj",
	"res://materials/grass_shrub_gradient_material.tres",
	"res://assets/world/ground/asphalt/asphalt_albedo.svg",
	"res://assets/world/ground/asphalt/asphalt_normal.svg"
]

const BUILDING_WINDOW_SCENE := "res://scenes/world/building_glass_window.tscn"
const BUILDING_SHELL_SCENE := "res://scenes/world/building_shell_stage_1.tscn"
const BUILDING_ROOM_LAYOUT_CALCULATOR := preload("res://scripts/world/building_room_layout.gd")
const BUILDING_WINDOW_DISTANCE_CULL_METRES := 180.0
const BUILDING_FLOOR_DISTANCE_CULL_METRES := 180.0

var _world: Node3D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	# Stage 2 shares one imported PBR wood material across both fence scenes.
	var wood_material_source := FileAccess.get_file_as_string(FENCE_WOOD_MATERIAL)
	var wood_material := load(FENCE_WOOD_MATERIAL) as StandardMaterial3D
	if wood_material_source.is_empty() or wood_material == null:
		_fail("The shared Wood fence material failed to load.")
		return
	var wood_gate_material_source := FileAccess.get_file_as_string(GATE_WOOD_MATERIAL)
	var wood_gate_material := load(GATE_WOOD_MATERIAL) as StandardMaterial3D
	if wood_gate_material_source.is_empty() or wood_gate_material == null:
		_fail("The shared Wood gate material failed to load.")
		return
	if wood_material.albedo_texture == null or wood_material.albedo_texture.resource_path != WOOD_TEXTURES[0]:
		_fail("The Wood color map is not assigned to the fence material.")
		return
	if not wood_material.normal_enabled or wood_material.normal_texture == null or wood_material.normal_texture.resource_path != WOOD_TEXTURES[1]:
		_fail("The Wood normal map is not assigned or enabled.")
		return
	if wood_material.roughness_texture == null or wood_material.roughness_texture.resource_path != WOOD_TEXTURES[2]:
		_fail("The Wood roughness map is not assigned.")
		return
	if not wood_material.ao_enabled or wood_material.ao_texture == null or wood_material.ao_texture.resource_path != WOOD_TEXTURES[3]:
		_fail("The Wood ambient-occlusion map is not assigned or enabled.")
		return
	if wood_gate_material.albedo_texture == null or wood_gate_material.albedo_texture.resource_path != WOOD_TEXTURES[0]:
		_fail("The Wood gate albedo map is not assigned to the shared gate material.")
		return
	if not wood_gate_material.normal_enabled or wood_gate_material.normal_texture == null or wood_gate_material.normal_texture.resource_path != WOOD_TEXTURES[1]:
		_fail("The Wood gate normal map is not assigned or enabled.")
		return
	if wood_gate_material.roughness_texture == null or wood_gate_material.roughness_texture.resource_path != WOOD_TEXTURES[2]:
		_fail("The Wood gate roughness map is not assigned.")
		return
	if not wood_gate_material.ao_enabled or wood_gate_material.ao_texture == null or wood_gate_material.ao_texture.resource_path != WOOD_TEXTURES[3]:
		_fail("The Wood gate ambient-occlusion map is not assigned or enabled.")
		return
	if not is_equal_approx(wood_material.roughness, 0.86) or not is_equal_approx(wood_material.normal_scale, 0.6) or not is_zero_approx(wood_material.metallic):
		_fail("The shared wood material lost its non-metallic, rough timber response.")
		return
	if wood_material_source.contains("Displacement") or wood_material_source.contains("heightmap") or wood_gate_material_source.contains("Displacement") or wood_gate_material_source.contains("heightmap"):
		_fail("Wood fence and gate materials must not enable displacement or height mapping on the mobile renderer.")
		return
	for index in range(WOOD_TEXTURES.size()):
		var wood_texture := load(WOOD_TEXTURES[index]) as Texture2D
		if wood_texture == null or not FileAccess.file_exists(WOOD_IMPORTS[index]):
			_fail("A Wood PBR texture or its import settings are missing: " + WOOD_TEXTURES[index])
			return
		var import_source := FileAccess.get_file_as_string(WOOD_IMPORTS[index])
		for material_source_value in [wood_material_source, wood_gate_material_source]:
			var material_source := str(material_source_value)
			if not material_source.contains(WOOD_TEXTURES[index]):
				_fail("A shared Wood material is not linked to the current texture path: " + WOOD_TEXTURES[index])
				return
		if not import_source.contains("path.etc2=") or not import_source.contains('"vram_texture": true') or not import_source.contains("compress/mode=2") or not import_source.contains("mipmaps/generate=true"):
			_fail("A wood texture is not using GPU compression and mipmaps: " + WOOD_IMPORTS[index])
			return
		if index == 1 and not import_source.contains("compress/normal_map=1"):
			_fail("The Wood NormalGL map is not imported as a normal map.")
			return

	var fence_source := FileAccess.get_file_as_string(FENCE_STEP_1)
	if fence_source.is_empty() or not fence_source.contains(FENCE_WOOD_MATERIAL) or fence_source.contains("Script"):
		_fail("The standalone fence prototype must reference the shared PBR material and remain script-free.")
		return
	var fence_packed := load(FENCE_STEP_1) as PackedScene
	if fence_packed == null:
		_fail("The Stage 2 wooden fence prototype failed to load.")
		return
	var fence_instance := fence_packed.instantiate() as Node3D
	if fence_instance == null:
		_fail("The Stage 2 wooden fence prototype did not instantiate as Node3D.")
		return
	var fence_geometry := fence_instance.get_node_or_null("FenceGeometry") as Node3D
	var boards := fence_instance.get_node_or_null("FenceGeometry/VerticalBoards") as Node3D
	var rails := fence_instance.get_node_or_null("FenceGeometry/RearRails") as Node3D
	var posts := fence_instance.get_node_or_null("FenceGeometry/Posts") as Node3D
	var top_cap := fence_instance.get_node_or_null("FenceGeometry/TopCap") as Node3D
	var design_notes := fence_instance.get_node_or_null("DesignNotes") as Node3D
	if fence_geometry == null or boards == null or rails == null or posts == null or top_cap == null or design_notes == null:
		_fail("The authored fence prototype is missing one or more structural geometry groups.")
		return
	if boards.get_child_count() != 24 or rails.get_child_count() != 3 or posts.get_child_count() != 4 or top_cap.get_child_count() != 1:
		_fail("The fence prototype must retain 24 boards, three support rails, two posts with caps, and one top cap rail.")
		return
	if design_notes.visible or not bool(design_notes.get_meta("textures_applied", false)) or str(design_notes.get_meta("phase", "")) != "step_2_textured_geometry" or str(design_notes.get_meta("material", "")) != FENCE_WOOD_MATERIAL:
		_fail("The fence prototype design notes must identify the hidden Stage 2 Wood PBR finish.")
		return
	var fence_meshes := fence_instance.find_children("*", "MeshInstance3D", true, false)
	if fence_meshes.size() != 32:
		_fail("The fence prototype does not contain the expected 32 authored mesh instances.")
		return
	for mesh_node in fence_meshes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null or not (mesh_instance.mesh is BoxMesh or mesh_instance.mesh is CylinderMesh):
			_fail("Every fence prototype component must use an authored primitive mesh.")
			return
		var assigned_material := mesh_instance.get_active_material(0) as StandardMaterial3D
		if assigned_material == null or assigned_material.albedo_texture != wood_material.albedo_texture or assigned_material.normal_texture != wood_material.normal_texture or assigned_material.roughness_texture != wood_material.roughness_texture or assigned_material.ao_texture != wood_material.ao_texture:
			_fail("A standalone fence component is not using all four shared Wood PBR maps.")
			return
		if mesh_instance.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or mesh_instance.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
			_fail("The standalone fence prototype lost its low-overhead mobile rendering settings.")
			return
	fence_instance.free()

	# Bricks is shared by three authored materials so each fence side keeps
	# realistic brick repeat density while retaining the same PBR maps.
	for texture_path in BRICK_TEXTURES:
		if not FileAccess.file_exists(texture_path):
			_fail("A required Bricks texture map is missing: " + texture_path)
			return
	for material_index in range(FENCE_BRICK_MATERIALS.size()):
		var material_path: String = FENCE_BRICK_MATERIALS[material_index]
		if not FileAccess.file_exists(material_path):
			_fail("An optimized Brick fence material is missing: " + material_path)
			return
		var brick_material := load(material_path) as StandardMaterial3D
		if brick_material == null or brick_material.albedo_texture == null or brick_material.normal_texture == null or brick_material.roughness_texture == null or brick_material.ao_texture == null:
			_fail("The Brick fence material must load the complete Bricks PBR texture set.")
			return
		if brick_material.albedo_texture.resource_path != BRICK_TEXTURES[0] or brick_material.normal_texture.resource_path != BRICK_TEXTURES[1] or brick_material.roughness_texture.resource_path != BRICK_TEXTURES[2] or brick_material.ao_texture.resource_path != BRICK_TEXTURES[3] or not brick_material.normal_enabled or not brick_material.ao_enabled or brick_material.roughness_texture_channel != 4 or brick_material.ao_texture_channel != 4:
			_fail("The Brick fence material does not reference the correct Bricks Diffuse, NormalGL, Roughness and AO maps.")
			return
		if not brick_material.uv1_scale.is_equal_approx(BRICK_UV_SCALES[material_index]):
			_fail("The Brick fence material must use the enlarged, consistent real-world brick repeat scale.")
			return
		if brick_material.texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
			_fail("The Brick fence material must keep linear mipmap filtering for stable close and distance rendering.")
			return
		if not brick_material.uv1_triplanar or not brick_material.uv1_world_triplanar:
			_fail("The Brick fence material must use shared world-space triplanar Bricks mapping across separate mesh faces.")
			return
		if brick_material.roughness < 0.8 or brick_material.metallic > 0.01:
			_fail("The Brick fence must retain a realistic, non-metallic masonry finish.")
			return

	var coping_material := load(FENCE_BRICK_COPING_MATERIAL) as StandardMaterial3D
	if coping_material == null or coping_material.albedo_texture != null or coping_material.metallic > 0.01 or coping_material.roughness < 0.75 or coping_material.albedo_color.r > 0.35 or coping_material.albedo_color.g > 0.38 or coping_material.albedo_color.b > 0.40:
		_fail("The Brick fence coping and pier caps must use the dark, matte graphite concrete material.")
		return

	var brick_source := FileAccess.get_file_as_string(FENCE_BRICK_STEP_1)
	if brick_source.is_empty() or not brick_source.contains('metadata/phase = "step_2_textured_geometry"') or not brick_source.contains("metadata/textures_applied = true") or not brick_source.contains("metadata/partition_bay_count = 74") or not brick_source.contains("recessed_wall_bays_between_projecting_brick_piers"):
		_fail("The Brick fence must identify its completed Bricks partitioned masonry geometry.")
		return
	var brick_packed := load(FENCE_BRICK_STEP_1) as PackedScene
	var brick_instance := brick_packed.instantiate() as Node3D if brick_packed != null else null
	if brick_instance == null:
		_fail("The authored Brick fence geometry scene failed to instantiate.")
		return
	var brick_panels := brick_instance.get_node_or_null("FenceGeometry/WallPanels") as Node3D
	var brick_design_notes := brick_instance.get_node_or_null("DesignNotes") as Node3D
	var brick_physics := brick_instance.get_node_or_null("FencePhysics") as StaticBody3D
	if brick_panels == null or brick_panels.get_child_count() != 6 or brick_design_notes == null or brick_physics == null:
		_fail("The Brick fence must contain six solid wall panels, design notes and physics.")
		return
	if brick_instance.get_node_or_null("FenceGeometry/BaseCourse") != null:
		_fail("The Brick fence must not render a separate perimeter base strip at floor level.")
		return
	for wall_name in ["NorthWallLeft", "NorthWallRight", "SouthWallLeft", "SouthWallRight", "WestWall", "EastWall"]:
		var wall := brick_panels.get_node_or_null(wall_name) as MeshInstance3D
		var wall_box := wall.mesh as BoxMesh if wall != null else null
		if wall == null or wall_box == null or not is_equal_approx(wall_box.size.y, 1.76) or not is_zero_approx(wall.position.y - wall_box.size.y * 0.5):
			_fail("Every Brick wall panel must continue flush to ground without a separate floor-level strip: " + wall_name)
			return
	var coping_group := brick_instance.get_node_or_null("FenceGeometry/Coping") as Node3D
	var belt_group := brick_instance.get_node_or_null("FenceGeometry/BeltCourse") as Node3D
	if coping_group == null or coping_group.get_child_count() != 6 or belt_group == null or belt_group.get_child_count() != 6:
		_fail("The Brick fence must retain six continuous top coping pieces and six brick belt-course pieces.")
		return
	for coping_value in coping_group.get_children():
		var coping_mesh := coping_value as MeshInstance3D
		var coping_box := coping_mesh.mesh as BoxMesh if coping_mesh != null else null
		var coping_assigned := coping_mesh.mesh.surface_get_material(0) as StandardMaterial3D if coping_mesh != null and coping_mesh.mesh != null else null
		if coping_box == null or not is_equal_approx(coping_box.size.y, 0.14) or not is_equal_approx(coping_mesh.position.y, 1.89) or coping_assigned == null or coping_assigned.resource_path != FENCE_BRICK_COPING_MATERIAL:
			_fail("Every Brick fence top coping segment must use the thin graphite capstone and align to the brick belt course.")
			return
		if not is_equal_approx(coping_mesh.position.y - coping_box.size.y * 0.5, 1.82):
			_fail("The graphite coping must sit directly on the brick belt course without a visible gap.")
			return

	if brick_design_notes.visible or str(brick_instance.get_meta("phase", "")) != "step_2_textured_geometry" or not bool(brick_instance.get_meta("textures_applied", false)):
		_fail("The Brick fence design metadata must identify the finished Bricks PBR state.")
		return
	var brick_meshes := brick_instance.find_children("*", "MeshInstance3D", true, false)
	if brick_meshes.size() != 18:
		_fail("The Brick fence must contain 18 authored wall, belt and coping meshes with no separate ground-level base strip.")
		return
	for brick_mesh_value in brick_meshes:
		var brick_mesh := brick_mesh_value as MeshInstance3D
		var brick_material := brick_mesh.mesh.surface_get_material(0) as StandardMaterial3D if brick_mesh != null and brick_mesh.mesh != null else null
		if brick_mesh != null and brick_mesh.name.contains("Coping"):
			if brick_material == null or brick_material.resource_path != FENCE_BRICK_COPING_MATERIAL:
				_fail("Every continuous Brick fence coping segment must use the dedicated graphite concrete finish.")
				return
		elif brick_material == null or brick_material.albedo_texture == null or brick_material.normal_texture == null or brick_material.roughness_texture == null or brick_material.ao_texture == null:
			_fail("Every Brick fence wall and belt mesh must retain the complete Bricks PBR material maps.")
			return
		if brick_mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or brick_mesh.gi_mode != GeometryInstance3D.GI_MODE_DISABLED or not is_equal_approx(brick_mesh.visibility_range_end, 260.0):
			_fail("Every Brick fence wall/trim mesh must disable shadow/GI cost and use the 260m distance cull.")
			return
	var expected_brick_side_counts := {
		"NorthPilaster": 14, "NorthPilasterCap": 14,
		"SouthPilaster": 14, "SouthPilasterCap": 14,
		"WestPilaster": 24, "WestPilasterCap": 24,
		"EastPilaster": 24, "EastPilasterCap": 24
	}
	var brick_side_batches := brick_instance.find_children("*", "MultiMeshInstance3D", true, false)
	if brick_side_batches.size() != 8:
		_fail("Brick pilasters and caps must be split into eight side-specific MultiMesh batches for frustum culling.")
		return
	for batch_name in expected_brick_side_counts:
		var batch := brick_instance.get_node_or_null("FenceGeometry/" + batch_name) as MultiMeshInstance3D
		if batch == null or batch.multimesh == null or batch.multimesh.transform_format != MultiMesh.TRANSFORM_3D or batch.multimesh.instance_count != expected_brick_side_counts[batch_name]:
			_fail("A per-side Brick fence MultiMesh is missing its expected instance count: " + batch_name)
			return
		if batch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or batch.gi_mode != GeometryInstance3D.GI_MODE_DISABLED or not is_equal_approx(batch.visibility_range_end, 260.0):
			_fail("Brick fence detail batches must use 260m distance culling and skip shadow/GI rendering.")
			return
		var batch_material := batch.multimesh.mesh.surface_get_material(0) as StandardMaterial3D if batch.multimesh.mesh != null else null
		if batch_name.ends_with("Cap"):
			if batch_material == null or batch_material.resource_path != FENCE_BRICK_COPING_MATERIAL:
				_fail("Every brick pier cap batch must use the graphite concrete capstone material.")
				return
		elif batch_material == null or batch_material.albedo_texture == null or batch_material.albedo_texture.resource_path != BRICK_TEXTURES[0] or batch_material.normal_texture == null or batch_material.normal_texture.resource_path != BRICK_TEXTURES[1] or batch_material.roughness_texture == null or batch_material.roughness_texture.resource_path != BRICK_TEXTURES[2] or batch_material.ao_texture == null or batch_material.ao_texture.resource_path != BRICK_TEXTURES[3] or not batch_material.uv1_triplanar or not batch_material.uv1_world_triplanar:
			_fail("Every brick pier body batch must use complete Bricks PBR maps with shared world-space triplanar mapping.")
			return
		var detail_box := batch.multimesh.mesh as BoxMesh
		var expected_detail_size := Vector3(1.12, 0.16, 1.12) if batch_name.ends_with("Cap") else Vector3(0.96, 2.08, 0.96)
		if detail_box == null or not detail_box.size.is_equal_approx(expected_detail_size):
			_fail("Brick fence partitions must use projecting piers and wider masonry caps: " + batch_name)
			return
		var transform_buffer: PackedFloat32Array = batch.multimesh.buffer
		var expected_pier_y := 2.13 if batch_name.ends_with("Cap") else 1.04
		for instance_index in range(batch.multimesh.instance_count):
			var transform_offset := instance_index * 12
			if not is_equal_approx(transform_buffer[transform_offset], 1.0) or not is_zero_approx(transform_buffer[transform_offset + 1]) or not is_zero_approx(transform_buffer[transform_offset + 2]) or not is_zero_approx(transform_buffer[transform_offset + 4]) or not is_equal_approx(transform_buffer[transform_offset + 5], 1.0) or not is_zero_approx(transform_buffer[transform_offset + 6]) or not is_zero_approx(transform_buffer[transform_offset + 8]) or not is_zero_approx(transform_buffer[transform_offset + 9]) or not is_equal_approx(transform_buffer[transform_offset + 10], 1.0):
				_fail("A Brick fence pier transform is not serialized in Godot's expected row-major Transform3D format: " + batch_name)
				return
			var pier_origin := Vector3(transform_buffer[transform_offset + 3], transform_buffer[transform_offset + 7], transform_buffer[transform_offset + 11])
			var side_position_valid := false
			if batch_name.begins_with("North"):
				side_position_valid = absf(pier_origin.z + 55.110678) < 0.02 and absf(pier_origin.x) <= 39.1
			elif batch_name.begins_with("South"):
				side_position_valid = absf(pier_origin.z - 55.110678) < 0.02 and absf(pier_origin.x) <= 39.1
			elif batch_name.begins_with("West"):
				side_position_valid = absf(pier_origin.x + 43.925565) < 0.02 and absf(pier_origin.z) <= 54.8
			else:
				side_position_valid = absf(pier_origin.x - 43.925565) < 0.02 and absf(pier_origin.z) <= 54.8
			if not side_position_valid or not is_equal_approx(pier_origin.y, expected_pier_y):
				_fail("A Brick fence pier/cap is not positioned on its assigned perimeter side: " + batch_name)
				return
		var side_bounds: AABB = batch.multimesh.custom_aabb
		if (batch_name.begins_with("North") or batch_name.begins_with("South")) and side_bounds.size.z >= 2.0:
			_fail("North/South Brick detail batches must use narrow side bounds for camera-frustum culling.")
			return
		if (batch_name.begins_with("East") or batch_name.begins_with("West")) and side_bounds.size.x >= 2.0:
			_fail("East/West Brick detail batches must use narrow side bounds for camera-frustum culling.")
			return
	var brick_collisions := brick_physics.find_children("*", "CollisionShape3D", true, false)
	if brick_collisions.size() != 6 or brick_physics.collision_layer != 0 or brick_physics.collision_mask != 0:
		_fail("The inactive Brick fence must contain six gate-preserving collision sections with collision disabled.")
		return
	brick_instance.free()

	# Step 2 Metal: authored square-bar geometry with the updated four-map PBR set.
	var metal_material_source := FileAccess.get_file_as_string(METAL_FENCE_MATERIAL)
	if metal_material_source.is_empty() or metal_material_source.contains("Metal052A") or metal_material_source.contains("MetalPlates002_1K-JPG") or metal_material_source.contains("Displacement") or metal_material_source.contains("heightmap_texture") or not metal_material_source.contains("heightmap_enabled = false"):
		_fail("The shared Metal PBR fence material must explicitly use the new texture set without assigning displacement.")
		return
	for texture_path in METAL_TEXTURES:
		if not metal_material_source.contains(texture_path):
			_fail("The shared metal fence material does not explicitly reference the new texture: " + texture_path)
			return
	for texture_path in METAL_TEXTURES:
		if not FileAccess.file_exists(texture_path):
			_fail("A required shared Metal PBR texture file is missing: " + texture_path)
			return
		var texture_resource := load(texture_path) as Texture2D
		if texture_resource == null:
			_fail("A required shared Metal PBR texture could not be imported or loaded: " + texture_path)
			return
	var metal_material := load(METAL_FENCE_MATERIAL) as StandardMaterial3D
	if metal_material == null or metal_material.albedo_texture == null or metal_material.albedo_texture.resource_path != METAL_TEXTURES[0]:
		_fail("The shared Metal PBR color map is not assigned to the shared metal fence material.")
		return
	if metal_material.metallic_texture == null or metal_material.metallic_texture.resource_path != METAL_TEXTURES[1] or not is_equal_approx(metal_material.metallic, 1.0):
		_fail("The shared Metal PBR metalness map is not assigned or the fence is no longer metallic.")
		return
	if not metal_material.normal_enabled or metal_material.normal_texture == null or metal_material.normal_texture.resource_path != METAL_TEXTURES[2]:
		_fail("The shared Metal PBR normal map is not assigned and enabled.")
		return
	if not metal_material.ao_enabled or metal_material.ao_texture == null or metal_material.ao_texture.resource_path != METAL_TEXTURES[3]:
		_fail("The shared Metal PBR ambient-occlusion map is not assigned and enabled.")
		return
	if metal_material.roughness_texture != null or metal_material.heightmap_enabled or metal_material.heightmap_texture != null or not is_equal_approx(metal_material.roughness, 0.55) or not metal_material.uv1_triplanar or not metal_material.uv1_world_triplanar or not metal_material.uv1_scale.is_equal_approx(Vector3(3.0, 3.0, 3.0)):
		_fail("The shared Metal material must use its scalar roughness without a missing roughness map or height/parallax mapping.")
		return
	var metal_prototype_source := FileAccess.get_file_as_string(METAL_FENCE_STEP_1)
	if metal_prototype_source.is_empty() or not metal_prototype_source.contains('metadata/phase = "step_2_textured_geometry"') or not metal_prototype_source.contains("metadata/vertical_bar_count = 24") or not metal_prototype_source.contains("metadata/support_rail_count = 2") or metal_prototype_source.contains("Texture2D"):
		_fail("The authored Metal prototype must contain square-bar geometry, two supports and the shared textured material reference.")
		return
	var metal_prototype_packed := load(METAL_FENCE_STEP_1) as PackedScene
	var metal_prototype := metal_prototype_packed.instantiate() as Node3D if metal_prototype_packed != null else null
	if metal_prototype == null:
		_fail("The authored Metal prototype failed to instantiate.")
		return
	var metal_prototype_bars := metal_prototype.get_node_or_null("FenceGeometry/VerticalBars")
	var metal_prototype_posts := metal_prototype.get_node_or_null("FenceGeometry/SupportPosts")
	var metal_prototype_rails := metal_prototype.get_node_or_null("FenceGeometry/HorizontalRails")
	if metal_prototype_bars == null or metal_prototype_bars.get_child_count() != 24 or metal_prototype_posts == null or metal_prototype_posts.get_child_count() != 2 or metal_prototype_rails == null or metal_prototype_rails.get_child_count() != 2:
		_fail("The Metal prototype must contain 24 square bars, two square support posts and exactly two horizontal rails.")
		return
	var first_metal_bar := metal_prototype_bars.get_child(0) as MeshInstance3D
	var first_metal_bar_mesh := first_metal_bar.mesh as BoxMesh if first_metal_bar != null else null
	if first_metal_bar_mesh == null or not first_metal_bar_mesh.size.is_equal_approx(Vector3(0.055, 1.72, 0.055)):
		_fail("The Metal pickets must use genuine square-section steel geometry.")
		return
	var lower_metal_rail := metal_prototype.get_node_or_null("FenceGeometry/HorizontalRails/Lower_Rail") as MeshInstance3D
	var upper_metal_rail := metal_prototype.get_node_or_null("FenceGeometry/HorizontalRails/Upper_Rail") as MeshInstance3D
	if lower_metal_rail == null or upper_metal_rail == null or not is_equal_approx(lower_metal_rail.position.y, 0.40) or not is_equal_approx(upper_metal_rail.position.y, 1.52) or metal_prototype.get_node_or_null("FenceGeometry/TopRail") != null:
		_fail("The Metal fence must keep only its lower and upper support rails, leaving flat picket tops exposed.")
		return
	for component_value in metal_prototype.find_children("*", "MeshInstance3D", true, false):
		var component := component_value as MeshInstance3D
		var assigned := component.get_active_material(0) as StandardMaterial3D if component != null else null
		if assigned == null or assigned.resource_path != METAL_FENCE_MATERIAL or component.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or component.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
			_fail("Every Metal prototype component must use the shared textured PBR material and mobile-friendly render settings.")
			return
	metal_prototype.free()

	var metal_perimeter_source := FileAccess.get_file_as_string(METAL_FENCE_WORLD_BATCH)
	if metal_perimeter_source.is_empty() or not metal_perimeter_source.contains('metadata/phase = "step_2_textured_geometry"') or not metal_perimeter_source.contains("metadata/textures_applied = true") or not metal_perimeter_source.contains("metadata/render_batch_count = 20") or metal_perimeter_source.contains("TopCaps") or metal_perimeter_source.contains("Wood") or metal_perimeter_source.contains("Texture2D"):
		_fail("The optimized Metal perimeter must be the textured Step 2 authored scene with only two support rails.")
		return
	var metal_perimeter_packed := load(METAL_FENCE_WORLD_BATCH) as PackedScene
	var metal_perimeter := metal_perimeter_packed.instantiate() as Node3D if metal_perimeter_packed != null else null
	if metal_perimeter == null:
		_fail("The optimized Metal perimeter failed to instantiate.")
		return
	var metal_batches := metal_perimeter.find_children("*", "MultiMeshInstance3D", true, false)
	var metal_physics := metal_perimeter.get_node_or_null("FencePhysics") as StaticBody3D
	var metal_collisions := metal_physics.find_children("*", "CollisionShape3D", true, false) if metal_physics != null else []
	if metal_batches.size() != 20 or int(metal_perimeter.get_meta("render_batch_count", 0)) != 20 or bool(metal_perimeter.get_meta("textureless", true)) or not bool(metal_perimeter.get_meta("textures_applied", false)) or str(metal_perimeter.get_meta("material", "")) != METAL_FENCE_MATERIAL or metal_physics == null or metal_physics.collision_layer != 0 or metal_physics.collision_mask != 0 or metal_collisions.size() != 6:
		_fail("The optimized Metal perimeter must keep 20 side/LOD batches, textured material and six inactive collision segments.")
		return
	var metal_notes := metal_perimeter.get_node_or_null("DesignNotes") as Node3D
	if metal_notes == null or int(metal_notes.get_meta("near_board_instance_count", 0)) != 2384 or int(metal_notes.get_meta("far_board_instance_count", 0)) != 794 or not is_equal_approx(float(metal_perimeter.get_meta("gate_pillar_clearance_metres", -1.0)), 0.05):
		_fail("The optimized Metal perimeter must report its trimmed LOD totals and 0.05 m gate-pillar clearance.")
		return
	var expected_metal_batches := {
		"NorthBoardsNear": 496, "NorthBoardsFar": 165, "NorthRails": 44, "NorthPosts": 22, "NorthPostCaps": 22,
		"SouthBoardsNear": 496, "SouthBoardsFar": 165, "SouthRails": 44, "SouthPosts": 22, "SouthPostCaps": 22,
		"WestBoardsNear": 672, "WestBoardsFar": 224, "WestRails": 56, "WestPosts": 27, "WestPostCaps": 27,
		"EastBoardsNear": 672, "EastBoardsFar": 224, "EastRails": 56, "EastPosts": 27, "EastPostCaps": 27
	}
	for batch_name in expected_metal_batches:
		var expected_instance_count: int = expected_metal_batches[batch_name]
		var metal_batch := metal_perimeter.get_node_or_null(batch_name) as MultiMeshInstance3D
		if metal_batch == null or metal_batch.multimesh == null or metal_batch.multimesh.transform_format != MultiMesh.TRANSFORM_3D or metal_batch.multimesh.instance_count != expected_instance_count or metal_batch.multimesh.buffer.size() != expected_instance_count * 12:
			_fail("A Metal side/LOD batch has an incorrect count or transform buffer: " + batch_name)
			return
	for metal_batch_value in metal_batches:
		var metal_batch := metal_batch_value as MultiMeshInstance3D
		var metal_batch_material := metal_batch.multimesh.mesh.surface_get_material(0) as StandardMaterial3D if metal_batch != null and metal_batch.multimesh != null and metal_batch.multimesh.mesh != null else null
		var metal_override_material := metal_batch.material_override as StandardMaterial3D if metal_batch != null else null
		if metal_batch == null or metal_batch.multimesh == null or metal_batch.multimesh.transform_format != MultiMesh.TRANSFORM_3D or metal_batch_material == null or metal_batch_material.resource_path != METAL_FENCE_MATERIAL or metal_override_material == null or metal_override_material.resource_path != METAL_FENCE_MATERIAL or metal_override_material.albedo_texture != metal_material.albedo_texture or metal_override_material.normal_texture != metal_material.normal_texture or metal_override_material.roughness_texture != metal_material.roughness_texture or metal_override_material.metallic_texture != metal_material.metallic_texture or metal_override_material.ao_texture != metal_material.ao_texture:
			_fail("Every optimized Metal batch must retain authored 3D transforms and the shared textured PBR material.")
			return
		var expected_range_end := 140.0 if metal_batch.name.ends_with("BoardsNear") else 260.0
		if metal_batch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or metal_batch.gi_mode != GeometryInstance3D.GI_MODE_DISABLED or not is_equal_approx(metal_batch.visibility_range_end, expected_range_end):
			_fail("Every optimized Metal batch must retain mobile render settings and its near/far distance LOD.")
			return
	metal_perimeter.free()

	# Validate side-level frustum partitions, board-density LOD, and shared PBR material.
	var perimeter_source := FileAccess.get_file_as_string(FENCE_WORLD_BATCH)
	if perimeter_source.is_empty() or not perimeter_source.contains(FENCE_WOOD_MATERIAL) or perimeter_source.contains("Script"):
		_fail("The World plot-fence batch must reference the shared PBR material and remain script-free.")
		return
	var perimeter_packed := load(FENCE_WORLD_BATCH) as PackedScene
	if perimeter_packed == null:
		_fail("The authored World plot-fence geometry scene failed to load.")
		return
	var perimeter_instance := perimeter_packed.instantiate() as Node3D
	if perimeter_instance == null:
		_fail("The authored World plot-fence geometry scene did not instantiate as Node3D.")
		return
	var perimeter_notes := perimeter_instance.get_node_or_null("DesignNotes") as Node3D
	if perimeter_notes == null or perimeter_notes.visible or not bool(perimeter_notes.get_meta("textures_applied", false)) or str(perimeter_notes.get_meta("phase", "")) != "step_2_textured_geometry" or str(perimeter_notes.get_meta("source_design_scene", "")) != FENCE_STEP_1:
		_fail("The World plot-fence batch must retain hidden Stage 2 PBR source metadata.")
		return
	if int(perimeter_instance.get_meta("gate_opening_count", 0)) != 2 or str(perimeter_instance.get_meta("gate_opening_sides", "")) != "north,south":
		_fail("Each plot fence must author exactly two opposite-side gate openings.")
		return
	var perimeter_physics := perimeter_instance.get_node_or_null("FencePhysics") as StaticBody3D
	var perimeter_collisions := perimeter_physics.find_children("*", "CollisionShape3D", true, false) if perimeter_physics != null else []
	if perimeter_physics == null or perimeter_physics.collision_layer != 1 or perimeter_physics.collision_mask != 1 or perimeter_collisions.size() != 6:
		_fail("Each plot fence must use six lightweight static collision segments on the player's existing collision layer.")
		return
	for collision_node in perimeter_collisions:
		var collision_shape := collision_node as CollisionShape3D
		if collision_shape == null or collision_shape.shape == null or not (collision_shape.shape is BoxShape3D):
			_fail("Every fence physics segment must use a valid box collision shape.")
			return
	if perimeter_notes == null or int(perimeter_notes.get_meta("near_board_instance_count", 0)) != 2384 or int(perimeter_notes.get_meta("far_board_instance_count", 0)) != 794 or not is_equal_approx(float(perimeter_instance.get_meta("gate_pillar_clearance_metres", -1.0)), 0.05):
		_fail("The World Wood perimeter must report its trimmed LOD totals and 0.05 m gate-pillar clearance.")
		return
	var expected_batches := {
		"NorthBoardsNear": 496, "NorthBoardsFar": 165, "NorthRails": 66, "NorthPosts": 22, "NorthPostCaps": 22, "NorthTopCaps": 22,
		"SouthBoardsNear": 496, "SouthBoardsFar": 165, "SouthRails": 66, "SouthPosts": 22, "SouthPostCaps": 22, "SouthTopCaps": 22,
		"WestBoardsNear": 672, "WestBoardsFar": 224, "WestRails": 84, "WestPosts": 27, "WestPostCaps": 27, "WestTopCaps": 28,
		"EastBoardsNear": 672, "EastBoardsFar": 224, "EastRails": 84, "EastPosts": 27, "EastPostCaps": 27, "EastTopCaps": 28
	}
	var perimeter_batch_nodes := perimeter_instance.find_children("*", "MultiMeshInstance3D", true, false)
	if perimeter_batch_nodes.size() != expected_batches.size() or perimeter_batch_nodes.size() != 24:
		_fail("The World fence must use exactly 24 side-partitioned MultiMesh batches.")
		return
	for batch_name in expected_batches:
		var batch := perimeter_instance.get_node_or_null(batch_name) as MultiMeshInstance3D
		if batch == null or batch.multimesh == null or batch.multimesh.transform_format != MultiMesh.TRANSFORM_3D or batch.multimesh.instance_count != expected_batches[batch_name]:
			_fail("A side-partitioned fence MultiMesh has an incorrect instance count or transform format: " + batch_name)
			return
		if batch.multimesh.buffer.size() != batch.multimesh.instance_count * 12:
			_fail("A side-partitioned fence MultiMesh buffer has an incorrect 3D transform length: " + batch_name)
			return
		var bounds: AABB = batch.multimesh.custom_aabb
		if bounds.size == Vector3.ZERO or (batch_name.begins_with("North") or batch_name.begins_with("South")) and bounds.size.z >= 1.0 or (batch_name.begins_with("West") or batch_name.begins_with("East")) and bounds.size.x >= 1.0:
			_fail("A fence side does not have a narrow side-specific culling bound: " + batch_name)
			return
		if batch_name.ends_with("BoardsNear"):
			if not is_equal_approx(batch.visibility_range_begin, 0.0) or not is_equal_approx(batch.visibility_range_end, 140.0):
				_fail("Full-detail fence boards must be limited to the 140 m near range.")
				return
		elif batch_name.ends_with("BoardsFar"):
			if not is_equal_approx(batch.visibility_range_begin, 140.0) or not is_equal_approx(batch.visibility_range_end, 260.0):
				_fail("Reduced-detail fence boards must cover only the 140–260 m far range.")
				return
		elif not is_equal_approx(batch.visibility_range_end, 260.0):
			_fail("Shared fence supports and posts must be culled beyond 260 m.")
			return
		if batch.visibility_range_fade_mode != 0:
			_fail("Fence LOD must use non-transparent hysteresis transitions for mobile performance.")
			return
		if batch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or batch.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
			_fail("A World fence batch lost its low-overhead rendering settings: " + batch_name)
			return
		var mesh := batch.multimesh.mesh
		if mesh == null or mesh.get_surface_count() != 1:
			_fail("A World fence batch is missing its single shared primitive mesh: " + batch_name)
			return
		var assigned_material := mesh.surface_get_material(0) as StandardMaterial3D
		if assigned_material == null or assigned_material.albedo_texture != wood_material.albedo_texture or assigned_material.normal_texture != wood_material.normal_texture or assigned_material.roughness_texture != wood_material.roughness_texture or assigned_material.ao_texture != wood_material.ao_texture:
			_fail("A World fence batch does not use all four shared Wood PBR maps: " + batch_name)
			return
	# The widened gate passage ends at two real gate posts on each open side.
	# Short transition rails connect those posts to the first full fence bay.
	var gate_opening_half_width := 3.819614
	# Gate-end transition pieces now begin outside the 0.05 m pillar clearance.
	var gate_transition_rail_center_x := 5.0507
	for gate_side in ["North", "South"]:
		for batch_suffix in ["BoardsNear", "BoardsFar", "Rails", "Posts", "PostCaps", "TopCaps"]:
			var gate_batch := perimeter_instance.get_node_or_null(gate_side + batch_suffix) as MultiMeshInstance3D
			if gate_batch == null or gate_batch.multimesh == null:
				_fail("A gate-side render batch is missing: " + gate_side + batch_suffix)
				return
			var gate_buffer: PackedFloat32Array = gate_batch.multimesh.buffer
			for instance_index in range(gate_batch.multimesh.instance_count):
				var instance_x := gate_buffer[instance_index * 12 + 3]
				if absf(instance_x) < 3.80:
					_fail("A visual fence component still occupies the center of the " + gate_side + " gate opening.")
					return

		# Fixed end pillars belong to the active gate scene, never to the fence.
		# Verify the fence does not also place a post at the gate boundary.
		for post_suffix in ["Posts", "PostCaps"]:
			var end_post_batch := perimeter_instance.get_node_or_null(gate_side + post_suffix) as MultiMeshInstance3D
			var end_post_buffer: PackedFloat32Array = end_post_batch.multimesh.buffer
			for instance_index in range(end_post_batch.multimesh.instance_count):
				var post_x := absf(end_post_buffer[instance_index * 12 + 3])
				if absf(post_x - gate_opening_half_width) < 0.02:
					_fail("The " + gate_side + " fence still owns a gate-end pillar; the active gate scene must own it.")
					return

		# The short transition rails and caps must not project into the passage.
		for rail_suffix in ["Rails", "TopCaps"]:
			var transition_batch := perimeter_instance.get_node_or_null(gate_side + rail_suffix) as MultiMeshInstance3D
			var transition_mesh := transition_batch.multimesh.mesh as BoxMesh
			if transition_mesh == null:
				_fail("The " + gate_side + " transition geometry must use an authored box mesh: " + rail_suffix)
				return
			var transition_buffer: PackedFloat32Array = transition_batch.multimesh.buffer
			var transition_count := 0
			for instance_index in range(transition_batch.multimesh.instance_count):
				var buffer_offset := instance_index * 12
				var center_x := absf(transition_buffer[buffer_offset + 3])
				if absf(center_x - gate_transition_rail_center_x) < 0.02:
					transition_count += 1
					var half_extent_x := transition_mesh.size.x * absf(transition_buffer[buffer_offset]) * 0.5
					if center_x - half_extent_x < gate_opening_half_width - 0.02:
						_fail("The " + gate_side + " " + rail_suffix + " still extends into the widened gate passage.")
						return
			var expected_transition_count := 6 if rail_suffix == "Rails" else 2
			if transition_count != expected_transition_count:
				_fail("The " + gate_side + " opening has an incomplete short transition bay: " + rail_suffix)
				return
	perimeter_instance.free()

	for path in REMOVED:
		if FileAccess.file_exists(path):
			_fail("Legacy World ground resource still exists: " + path)
			return
	# The authored plot interlock material must use the current four-map PBR set.
	var interlock_material := load(INTERLOCK_MATERIAL) as StandardMaterial3D
	if interlock_material == null or interlock_material.albedo_texture == null or interlock_material.normal_texture == null or interlock_material.roughness_texture == null or interlock_material.ao_texture == null:
		_fail("The updated Interlock plot material failed to load its complete PBR map set.")
		return
	if interlock_material.albedo_texture.resource_path != INTERLOCK_TEXTURES[0] or interlock_material.normal_texture.resource_path != INTERLOCK_TEXTURES[1] or interlock_material.roughness_texture.resource_path != INTERLOCK_TEXTURES[2] or interlock_material.ao_texture.resource_path != INTERLOCK_TEXTURES[3] or not interlock_material.normal_enabled or not interlock_material.ao_enabled:
		_fail("The Interlock plot material does not reference the current Albedo, Normal, Roughness and AO maps.")
		return
	for path in INTERLOCK_TEXTURES:
		if not FileAccess.file_exists(path) or load(path) == null:
			_fail("An updated Interlock PBR texture is missing or failed to import: " + path)
			return

	for path in GRASS_TEXTURES + ASPHALT_TEXTURES:
		if not FileAccess.file_exists(path) or load(path) == null:
			_fail("Ground PBR texture is missing or failed to import: " + path)
			return

	var packed := load(WORLD) as PackedScene
	if packed == null:
		_fail("World.tscn failed to load.")
		return
	_world = packed.instantiate() as Node3D
	if _world == null:
		_fail("World.tscn failed to instantiate.")
		return
	root.add_child(_world)
	var initialization_frames := 0
	while str(_world.get_meta("world_initialization_state", "")) == "loading" and initialization_frames < 300:
		await process_frame
		initialization_frames += 1
	if str(_world.get_meta("world_initialization_state", "")) != "complete":
		_fail("World initialization did not complete its staged default-perimeter load.")
		return

	var body := _world.get_node_or_null("WorldGround") as StaticBody3D
	if body == null or body.get_child_count() != 1 or body.get_node_or_null("FloorCollision") == null:
		_fail("WorldGround must retain only its floor collision; plot surfaces are separate authored scenes.")
		return
	var plots := _world.get_node_or_null("WorldPlots") as Node3D
	if plots == null or plots.get_child_count() != 30:
		_fail("The World does not contain its 30 authored plot surfaces.")
		return

	for plot in plots.get_children():
		if not plot is Node3D or plot.get_child_count() != 1:
			_fail("Each plot must keep its one authored grass surface; the shared timber system is batched at World level.")
			return
		if not is_equal_approx(plot.scale.x, PLOT_WIDTH) or not is_equal_approx(plot.scale.z, PLOT_DEPTH):
			_fail("A World plot does not retain the enlarged 6 x 5 layout dimensions.")
			return
		var ground := plot.get_node_or_null("PlotGround") as MeshInstance3D
		var grass_material := ground.material_override as StandardMaterial3D if ground != null else null
		if ground == null or ground.mesh == null or grass_material == null:
			_fail("An authored grass plot surface is not renderable.")
			return
		if grass_material.albedo_texture == null or grass_material.albedo_texture.resource_path != GRASS_TEXTURES[0]:
			_fail("A plot is not using the existing AmbientCG grass color map.")
			return

	var world_fences := _world.get_node_or_null("WorldPlotFences") as Node3D
	if world_fences == null or world_fences.get_child_count() != 30:
		_fail("The World must contain one authored fence perimeter for each of its 30 plots.")
		return
	var total_fence_batches := 0
	for index in range(30):
		var plot := plots.get_child(index) as Node3D
		var fence_plot := world_fences.get_child(index) as Node3D
		if plot == null or fence_plot == null or fence_plot.name != "PlotFence_%02d" % (index + 1):
			_fail("A World plot is missing its matching authored fence perimeter.")
			return
		if fence_plot.position.distance_to(plot.position) > 0.001:
			_fail("A World fence perimeter is not centered on its matching plot.")
			return
		if not is_equal_approx(fence_plot.scale.x, 1.0) or not is_equal_approx(fence_plot.scale.y, 1.4) or not is_equal_approx(fence_plot.scale.z, 1.0):
			_fail("Both Wood and Brick fences must be 1.4x taller while preserving each plot's original footprint.")
			return
		var fence_batches := fence_plot.find_children("*", "MultiMeshInstance3D", true, false)
		if fence_batches.size() != 24:
			_fail("The default World scene must contain only the 24 optimized Wood side/LOD batches per plot.")
			return
		for alternate_fence_name in ["BrickFence", "MetalFence", "GlassFence"]:
			if fence_plot.get_node_or_null(alternate_fence_name) != null:
				_fail("A non-default fence was eagerly instantiated in the World scene: " + alternate_fence_name)
				return
		for gate_side in ["North", "South"]:
			for gate_suffix in ["Standard", "Premium", "Elite"]:
				if fence_plot.get_node_or_null(gate_side + gate_suffix + "Gate") != null:
					_fail("A non-default gate was eagerly instantiated in the World scene: " + gate_side + gate_suffix)
					return
		var fence_physics := fence_plot.get_node_or_null("FencePhysics") as StaticBody3D
		var fence_collisions := fence_physics.find_children("*", "CollisionShape3D", true, false) if fence_physics != null else []
		if fence_physics == null or fence_physics.collision_layer != 1 or fence_physics.collision_mask != 1 or fence_collisions.size() != 6:
			_fail("Every default Wood perimeter must block the player with six static box-collision segments.")
			return
		total_fence_batches += fence_batches.size()
	if total_fence_batches != 720:
		_fail("The World default scene must retain exactly 30 plots times 24 Wood side/LOD batches.")
		return
	# Physics regression: both centered gate passages stay clear, while the
	# neighboring fence sections remain solid and block a crossing ray.
	await physics_frame
	var first_fence_plot := world_fences.get_child(0) as Node3D
	# The authored gate leaves are intentionally solid while closed. Open both
	# gates instantly for this test so the crossing rays isolate the static
	# perimeter fence collision rather than reporting the gate leaves themselves.
	var north_gate := first_fence_plot.get_node_or_null("NorthWoodGate") as Node3D
	var south_gate := first_fence_plot.get_node_or_null("SouthWoodGate") as Node3D
	if north_gate == null or south_gate == null:
		_fail("The first World plot must retain both authored wooden gate leaves.")
		return
	north_gate.call("set_gate_open", true, false)
	south_gate.call("set_gate_open", true, false)
	await physics_frame
	var first_fence_center := first_fence_plot.global_position
	var physics_space := _world.get_world_3d().direct_space_state
	var north_gate_query := PhysicsRayQueryParameters3D.create(
		Vector3(first_fence_center.x, 1.0, first_fence_center.z - PLOT_DEPTH * 0.5 - 4.0),
		Vector3(first_fence_center.x, 1.0, first_fence_center.z - PLOT_DEPTH * 0.5 + 4.0)
	)
	north_gate_query.collision_mask = 1
	if not physics_space.intersect_ray(north_gate_query).is_empty():
		_fail("The north gate opening is blocked by fence collision.")
		return
	var north_solid_query := PhysicsRayQueryParameters3D.create(
		Vector3(first_fence_center.x + 12.0, 1.0, first_fence_center.z - PLOT_DEPTH * 0.5 - 4.0),
		Vector3(first_fence_center.x + 12.0, 1.0, first_fence_center.z - PLOT_DEPTH * 0.5 + 4.0)
	)
	north_solid_query.collision_mask = 1
	if physics_space.intersect_ray(north_solid_query).is_empty():
		_fail("The north fence section does not block physics movement.")
		return
	var south_gate_query := PhysicsRayQueryParameters3D.create(
		Vector3(first_fence_center.x, 1.0, first_fence_center.z + PLOT_DEPTH * 0.5 + 4.0),
		Vector3(first_fence_center.x, 1.0, first_fence_center.z + PLOT_DEPTH * 0.5 - 4.0)
	)
	south_gate_query.collision_mask = 1
	if not physics_space.intersect_ray(south_gate_query).is_empty():
		_fail("The south gate opening is blocked by fence collision.")
		return
	var south_solid_query := PhysicsRayQueryParameters3D.create(
		Vector3(first_fence_center.x + 12.0, 1.0, first_fence_center.z + PLOT_DEPTH * 0.5 + 4.0),
		Vector3(first_fence_center.x + 12.0, 1.0, first_fence_center.z + PLOT_DEPTH * 0.5 - 4.0)
	)
	south_solid_query.collision_mask = 1
	if physics_space.intersect_ray(south_solid_query).is_empty():
		_fail("The south fence section does not block physics movement.")
		return

	var roads := _world.get_node_or_null("World_Asphalt_Road_Network") as Node3D
	if roads == null:
		_fail("The authored asphalt road scene is missing.")
		return
	var horizontal := roads.get_node_or_null("HorizontalRoads") as MultiMeshInstance3D
	var vertical := roads.get_node_or_null("VerticalRoads") as MultiMeshInstance3D
	if horizontal == null or vertical == null or horizontal.multimesh == null or vertical.multimesh == null:
		_fail("The authored asphalt MultiMesh road surfaces are missing.")
		return
	if horizontal.multimesh.instance_count != ROWS + 1 or vertical.multimesh.instance_count != (COLUMNS + 1) * ROWS:
		_fail("The authored asphalt scene does not contain all 41 road segments.")
		return
	var horizontal_mesh := horizontal.multimesh.mesh as PlaneMesh
	var vertical_mesh := vertical.multimesh.mesh as PlaneMesh
	if horizontal_mesh == null or vertical_mesh == null or not is_equal_approx(horizontal_mesh.size.y, ROAD_WIDTH) or not is_equal_approx(vertical_mesh.size.x, ROAD_WIDTH) or not is_equal_approx(vertical_mesh.size.y, PLOT_DEPTH):
		_fail("The authored asphalt surfaces are not twice as wide or aligned to the enlarged plots.")
		return
	# MultiMesh visibility is all-or-nothing: both authored road batches must
	# explicitly bound every distant instance, not just the source PlaneMesh.
	var horizontal_bounds: AABB = horizontal.multimesh.custom_aabb
	var vertical_bounds: AABB = vertical.multimesh.custom_aabb
	for bounds in [horizontal_bounds, vertical_bounds]:
		var bounds_end: Vector3 = bounds.position + bounds.size
		if bounds.size == Vector3.ZERO or bounds.position.x > -SIDE * 0.5 or bounds.position.z > -SIDE * 0.5 or bounds_end.x < SIDE * 0.5 or bounds_end.z < SIDE * 0.5 or bounds.position.y > 0.035 or bounds_end.y < 0.035:
			_fail("An asphalt MultiMesh visibility bound does not enclose the complete World road network.")
			return
	# Validate the serialized 3D buffers directly. MultiMesh.buffer is the
	# bulk data used for rendering; get_instance_transform() reads a separate
	# CPU-side cache that is not refreshed by assigning the bulk buffer.
	var horizontal_buffer: PackedFloat32Array = horizontal.multimesh.buffer
	var vertical_buffer: PackedFloat32Array = vertical.multimesh.buffer
	if horizontal.multimesh.transform_format != MultiMesh.TRANSFORM_3D or vertical.multimesh.transform_format != MultiMesh.TRANSFORM_3D or horizontal_buffer.size() != (ROWS + 1) * 12 or vertical_buffer.size() != (COLUMNS + 1) * ROWS * 12:
		_fail("The authored asphalt MultiMesh buffers do not contain 12 floats per 3D road instance.")
		return
	for row in range(ROWS + 1):
		var expected_z := -SIDE * 0.5 + EDGE_MARGIN + ROAD_WIDTH * 0.5 + float(row) * (PLOT_DEPTH + ROAD_WIDTH)
		var buffer_offset := row * 12
		var actual := Vector3(horizontal_buffer[buffer_offset + 3], horizontal_buffer[buffer_offset + 7], horizontal_buffer[buffer_offset + 11])
		if not is_equal_approx(actual.x, 0.0) or not is_equal_approx(actual.y, 0.035) or not is_equal_approx(actual.z, expected_z):
			_fail("An authored horizontal asphalt lane has an incorrect buffer transform. row=%d actual=%s expected=(0.0, 0.035, %.6f)" % [row, str(actual), expected_z])
			return
	for column in range(COLUMNS + 1):
		for row in range(ROWS):
			var instance_index := column * ROWS + row
			var expected_x := -SIDE * 0.5 + EDGE_MARGIN + ROAD_WIDTH * 0.5 + float(column) * (PLOT_WIDTH + ROAD_WIDTH)
			var expected_z := -SIDE * 0.5 + EDGE_MARGIN + ROAD_WIDTH + PLOT_DEPTH * 0.5 + float(row) * (PLOT_DEPTH + ROAD_WIDTH)
			var buffer_offset := instance_index * 12
			var actual := Vector3(vertical_buffer[buffer_offset + 3], vertical_buffer[buffer_offset + 7], vertical_buffer[buffer_offset + 11])
			if not is_equal_approx(actual.x, expected_x) or not is_equal_approx(actual.y, 0.035) or not is_equal_approx(actual.z, expected_z):
				_fail("An authored vertical asphalt lane has an incorrect buffer transform. instance=%d actual=%s expected=(%.6f, 0.035, %.6f)" % [instance_index, str(actual), expected_x, expected_z])
				return
	var floor_collision := _world.get_node_or_null("WorldGround/FloorCollision") as CollisionShape3D
	var floor_shape := floor_collision.shape as BoxShape3D if floor_collision != null else null
	if floor_shape == null or not is_equal_approx(floor_collision.global_position.y + floor_shape.size.y * 0.5, 0.035):
		_fail("The invisible floor collision is not aligned with the asphalt road surface height.")
		return
	var asphalt_material := horizontal.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
	var vertical_material := vertical.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
	if horizontal.material_override != asphalt_material or vertical.material_override != vertical_material:
		_fail("The asphalt road instances must explicitly override with their matching PBR material resources.")
		return
	if asphalt_material == null or asphalt_material.albedo_texture == null or asphalt_material.albedo_texture.resource_path != ASPHALT_TEXTURES[0] or vertical_material == null or vertical_material.albedo_texture == null or vertical_material.albedo_texture.resource_path != ASPHALT_TEXTURES[0]:
		_fail("The Asphalt026C color map is not assigned to the road material.")
		return
	if not asphalt_material.normal_enabled or asphalt_material.normal_texture == null or asphalt_material.normal_texture.resource_path != ASPHALT_TEXTURES[1] or not vertical_material.normal_enabled or vertical_material.normal_texture == null or vertical_material.normal_texture.resource_path != ASPHALT_TEXTURES[1]:
		_fail("The Asphalt026C normal map is not assigned to the road material.")
		return
	if asphalt_material.roughness_texture == null or asphalt_material.roughness_texture.resource_path != ASPHALT_TEXTURES[2] or not asphalt_material.ao_enabled or asphalt_material.ao_texture == null or asphalt_material.ao_texture.resource_path != ASPHALT_TEXTURES[3] or vertical_material.roughness_texture == null or vertical_material.roughness_texture.resource_path != ASPHALT_TEXTURES[2] or not vertical_material.ao_enabled or vertical_material.ao_texture == null or vertical_material.ao_texture.resource_path != ASPHALT_TEXTURES[3]:
		_fail("The Asphalt026C roughness/AO maps are not assigned to the road material.")
		return
	if horizontal.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or horizontal.gi_mode != GeometryInstance3D.GI_MODE_DISABLED or vertical.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or vertical.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
		_fail("The merged asphalt surface lost its low-overhead render settings.")
		return
	if int(roads.get_meta("road_corridor_count", 0)) != 13 or int(roads.get_meta("road_intersection_count", 0)) != 42 or int(roads.get_meta("asphalt_surface_quad_count", 0)) != 41 or int(roads.get_meta("road_perimeter_side_count", 0)) != 4 or not is_equal_approx(float(roads.get_meta("road_width_metres", 0.0)), ROAD_WIDTH):
		_fail("The merged asphalt grid does not preserve all widened roads and the complete plot perimeter.")
		return
	for node_name in ["GrassShrubField", "RockyGround", "GroundFloor", "AsphaltGround", "InterlockedGround", "Fence", "Gates"]:
		if _world.get_node_or_null(node_name) != null:
			_fail("An unrequested World ground or fence node remains: " + node_name)
			return

	var building_rendering_is_optimized: bool = await _validate_building_visual_culling()
	if not building_rendering_is_optimized:
		return
	print("WORLD_RENDERING_OPTIMIZATION_SMOKE_TEST: PASS (30 authored grass plots, 30 optimized fence perimeters, two clear gate openings per plot, six static collision segments per plot, side-level frustum culling, near/far LOD, asphalt road grid, building window/floor distance culling)")
	_finish(0)


func _validate_building_visual_culling() -> bool:
	# Validate the actual authored sliding-window scene after _ready has applied
	# render settings; interaction Areas and moving-panel physics must survive.
	var window_packed := load(BUILDING_WINDOW_SCENE) as PackedScene
	var window := window_packed.instantiate() as Node3D if window_packed != null else null
	if window == null:
		_fail("The authored building sliding-window scene failed to instantiate for render-culling validation.")
		return false
	get_root().add_child(window)
	await process_frame
	var window_meshes := window.find_children("*", "MeshInstance3D", true, false)
	var window_targets := window.find_children("*", "Area3D", true, false)
	if window_meshes.size() != 19 or window_targets.size() != 2 or int(window.get_meta("window_render_mesh_count", 0)) != 19:
		window.queue_free()
		_fail("The optimized sliding window must retain all 19 authored visual meshes and both interaction targets.")
		return false
	for visual_value in window_meshes:
		var visual := visual_value as MeshInstance3D
		if visual == null or visual.mesh == null or visual.get_aabb().size == Vector3.ZERO:
			window.queue_free()
			_fail("A sliding-window visual mesh has no valid independent frustum-culling bounds.")
			return false
		if visual.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or visual.gi_mode != GeometryInstance3D.GI_MODE_DISABLED or not is_equal_approx(visual.visibility_range_begin, 0.0) or not is_equal_approx(visual.visibility_range_end, BUILDING_WINDOW_DISTANCE_CULL_METRES):
			window.queue_free()
			_fail("Every sliding-window frame/glass/handle mesh must disable shadow/GI cost and use the 180 m distance cull.")
			return false
	var left_panel := window.get_node_or_null("LeftPanel") as AnimatableBody3D
	var right_panel := window.get_node_or_null("RightPanel") as AnimatableBody3D
	if left_panel == null or right_panel == null or left_panel.collision_layer != 1 or right_panel.collision_layer != 1 or not bool(window.call("is_window_enabled")):
		window.queue_free()
		_fail("Window render culling must not disable either sliding panel's collision or interaction state.")
		return false
	window.queue_free()
	await process_frame

	# Build a real two-storey corridor layout so both room tiles and corridor
	# tile surfaces are checked, including their still-active floor collision.
	var shell_packed := load(BUILDING_SHELL_SCENE) as PackedScene
	var shell := shell_packed.instantiate() as Node3D if shell_packed != null else null
	if shell == null:
		_fail("The authored building shell failed to instantiate for floor render-culling validation.")
		return false
	get_root().add_child(shell)
	await process_frame
	var room_plan: Dictionary = BUILDING_ROOM_LAYOUT_CALCULATOR.build_plan(24.0, 20.0, "CORRIDOR", 2, "SQUARED")
	if not bool(shell.call("configure_dimensions", 24.0, 20.0, "SQUARED", room_plan, 2, 0)):
		shell.queue_free()
		_fail("The two-storey corridor building could not generate its authored floor/tile surfaces for validation.")
		return false
	var generated_floors := shell.get_node_or_null("GeneratedFloors") as Node3D
	if generated_floors == null or generated_floors.get_child_count() != 2:
		shell.queue_free()
		_fail("The building floor generator did not preserve both authored storey floor plans.")
		return false
	await physics_frame
	for floor_value in generated_floors.get_children():
		var floor_root := floor_value as Node3D
		if floor_root == null:
			shell.queue_free()
			_fail("A generated building floor plan is not a valid Node3D.")
			return false
		for visual_name in ["FloorBaseSquare", "FloorBaseCircular", "FloorSurfaceSquare", "FloorSurfaceCircular"]:
			var visual := floor_root.get_node_or_null(visual_name) as MeshInstance3D
			if visual == null or visual.mesh == null or visual.get_aabb().size == Vector3.ZERO:
				shell.queue_free()
				_fail("A room-floor/base visual is missing its independently cullable authored mesh: " + visual_name)
				return false
			if visual.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or visual.gi_mode != GeometryInstance3D.GI_MODE_DISABLED or not is_equal_approx(visual.visibility_range_begin, 0.0) or not is_equal_approx(visual.visibility_range_end, BUILDING_FLOOR_DISTANCE_CULL_METRES):
				shell.queue_free()
				_fail("Every building room tile/base visual must skip shadow/GI cost and use the 180 m distance cull: " + visual_name)
				return false
			if not bool(visual.get_meta("building_floor_visual", false)):
				shell.queue_free()
				_fail("A generated building floor visual is missing its render-optimization marker: " + visual_name)
				return false
		var corridor_surfaces := floor_root.get_node_or_null("CorridorSurfaces") as Node3D
		if corridor_surfaces == null or corridor_surfaces.get_child_count() <= 0:
			shell.queue_free()
			_fail("The corridor building did not generate its separate tile-covered corridor surfaces.")
			return false
		for corridor_value in corridor_surfaces.get_children():
			var corridor_visual := corridor_value as MeshInstance3D
			if corridor_visual == null or corridor_visual.mesh == null or corridor_visual.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or corridor_visual.gi_mode != GeometryInstance3D.GI_MODE_DISABLED or not is_equal_approx(corridor_visual.visibility_range_end, BUILDING_FLOOR_DISTANCE_CULL_METRES):
				shell.queue_free()
				_fail("A corridor tile surface is missing its per-mesh frustum/distance culling settings.")
				return false
		var square_collision := floor_root.get_node_or_null("FloorCollisionBody/SquareFloorCollision") as CollisionShape3D
		var circular_collision := floor_root.get_node_or_null("FloorCollisionBody/CircularFloorCollision") as CollisionShape3D
		if square_collision == null or circular_collision == null or square_collision.disabled or not circular_collision.disabled:
			shell.queue_free()
			_fail("Building floor render culling must preserve the active square collision and inactive circular collision.")
			return false
	shell.queue_free()
	await process_frame
	return true


func _fail(reason: String) -> void:
	push_error("WORLD_RENDERING_OPTIMIZATION_SMOKE_TEST: FAIL - " + reason)
	_finish(1)


func _finish(code: int) -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		_world = null
	await process_frame
	await process_frame
	RenderingServer.force_sync()
	quit(code)
