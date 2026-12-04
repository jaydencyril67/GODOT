extends RefCounted
## Mobile-first interior fit-out for Security Building 01.
## Static furniture is merged by material inside seven room-sized render zones.
## One shared static body owns coarse furniture collision shapes.

const BUILDING_WIDTH := 48.0
const BUILDING_DEPTH := 32.0
const TEXTURE_SIZE := 128
const RENDER_ZONE_NAMES := [
	"front_lobby",
	"middle_west",
	"middle_centre",
	"middle_east",
	"rear_west",
	"rear_server",
	"rear_east"
]
const FURNITURE_VISIBILITY_END := 44.0
const FURNITURE_VISIBILITY_MARGIN := 6.0

static var _unit_box: BoxMesh
static var _unit_cylinder: CylinderMesh
static var _painted_wall_material: StandardMaterial3D
static var _roof_soffit_material: StandardMaterial3D
static var _structural_concrete_material: StandardMaterial3D
static var _furniture_collision_tool: SurfaceTool
static var _procedural_texture_cache: Dictionary = {}
static var _fitout_material_cache: Dictionary = {}


static func create_painted_wall_material() -> StandardMaterial3D:
	if _painted_wall_material != null:
		return _painted_wall_material
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#F0ECE3")
	material.albedo_texture = _make_texture("paint", 17)
	material.roughness = 0.94
	material.uv1_scale = Vector3(3.0, 3.0, 1.0)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_painted_wall_material = material
	return _painted_wall_material


static func create_roof_soffit_material() -> StandardMaterial3D:
	if _roof_soffit_material != null:
		return _roof_soffit_material
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#EEE9DF")
	material.albedo_texture = _make_texture("paint", 23)
	material.roughness = 0.96
	material.uv1_scale = Vector3(4.0, 4.0, 1.0)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_roof_soffit_material = material
	return _roof_soffit_material


static func create_structural_concrete_material() -> StandardMaterial3D:
	if _structural_concrete_material != null:
		return _structural_concrete_material
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#A9A9A3")
	material.albedo_texture = _make_texture("stone", 83)
	material.roughness = 0.94
	material.uv1_scale = Vector3(8.0, 8.0, 1.0)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_structural_concrete_material = material
	return _structural_concrete_material


static func get_procedural_texture_stats() -> Dictionary:
	var image_payload_bytes := 0
	var rgba8_equivalent_bytes := 0
	var all_luminance := true
	var mipmapped_texture_count := 0
	for texture_value in _procedural_texture_cache.values():
		var texture := texture_value as Texture2D
		if texture == null:
			continue
		var image := texture.get_image()
		if image == null:
			continue
		var data_size := image.get_data_size()
		image_payload_bytes += data_size
		rgba8_equivalent_bytes += data_size * 4
		if image.get_format() != Image.FORMAT_L8:
			all_luminance = false
		if image.get_mipmap_count() > 0:
			mipmapped_texture_count += 1
	return {
		"texture_count": _procedural_texture_cache.size(),
		"image_payload_bytes": image_payload_bytes,
		"rgba8_equivalent_bytes": rgba8_equivalent_bytes,
		"all_luminance": all_luminance,
		"mipmapped_texture_count": mipmapped_texture_count
	}


static func build_foundation(parent: Node3D) -> Dictionary:
	var assembly := Node3D.new()
	assembly.name = "FoundationAssembly"
	assembly.set_meta("foundation_type", "continuous_perimeter_strip_with_isolated_pad_footings_and_ground_beams")
	assembly.set_meta("below_grade_depth_metres", 0.65)
	parent.add_child(assembly)

	var concrete_tool := SurfaceTool.new()
	concrete_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var collision_body := StaticBody3D.new()
	collision_body.name = "FoundationCollision"
	collision_body.collision_layer = 0
	collision_body.collision_mask = 0
	collision_body.set_meta("collision_role", "disabled_subgrade_geometry_floor_slab_provides_walkable_collision")

	# Continuous perimeter strip footings directly below all four exterior walls.
	_append_structural_box(concrete_tool, Vector3(48.8, 0.65, 0.9), Vector3(0.0, -0.325, -16.0))
	_append_structural_box(concrete_tool, Vector3(48.8, 0.65, 0.9), Vector3(0.0, -0.325, 16.0))
	_append_structural_box(concrete_tool, Vector3(0.9, 0.65, 32.0), Vector3(-24.0, -0.325, 0.0))
	_append_structural_box(concrete_tool, Vector3(0.9, 0.65, 32.0), Vector3(24.0, -0.325, 0.0))

	# Twelve reinforced pad footings on a 12 m × 12 m structural column grid.
	for z in [-12.0, 0.0, 12.0]:
		for x in [-18.0, -6.0, 6.0, 18.0]:
			_append_structural_box(concrete_tool,
				Vector3(1.8, 0.65, 1.8), Vector3(x, -0.325, z))

	# Seven connecting ground beams tie the column pads into one foundation system.
	for z in [-12.0, 0.0, 12.0]:
		_append_structural_box(concrete_tool,
			Vector3(36.0, 0.42, 0.42), Vector3(0.0, -0.31, z))
	for x in [-18.0, -6.0, 6.0, 18.0]:
		_append_structural_box(concrete_tool,
			Vector3(0.42, 0.42, 24.0), Vector3(x, -0.31, 0.0))

	concrete_tool.generate_normals()
	concrete_tool.index()
	var concrete_mesh := concrete_tool.commit()
	var foundation_visual := MeshInstance3D.new()
	foundation_visual.name = "FoundationConcreteBatch"
	foundation_visual.mesh = concrete_mesh
	foundation_visual.material_override = create_structural_concrete_material()
	foundation_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foundation_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	foundation_visual.set_meta("structural_batch", true)
	assembly.add_child(foundation_visual)
	assembly.add_child(collision_body)

	assembly.set_meta("perimeter_strip_footing_count", 4)
	assembly.set_meta("isolated_pad_footing_count", 12)
	assembly.set_meta("connecting_ground_beam_count", 7)
	assembly.set_meta("shared_static_collision_body_count", 1)
	assembly.set_meta("collision_shape_count", 0)
	assembly.set_meta("foundation_visual_mesh_count", 1)
	assembly.set_meta("foundation_has_realtime_shadows", false)
	return {
		"has_foundation": true,
		"perimeter_strip_footing_count": 4,
		"pad_footing_count": 12,
		"ground_beam_count": 7,
		"foundation_collision_shape_count": 0
	}


static func build_floor_slab(parent: Node3D) -> Dictionary:
	var slab := StaticBody3D.new()
	slab.name = "FloorSlab"
	slab.collision_layer = 1
	slab.collision_mask = 1
	slab.set_meta("structural_role", "separate_reinforced_concrete_floor_slab")
	slab.set_meta("footprint_metres", Vector2(47.6, 31.6))
	slab.set_meta("thickness_metres", 0.18)
	slab.set_meta("top_surface_height_metres", 0.0)

	var slab_mesh := BoxMesh.new()
	slab_mesh.size = Vector3(47.6, 0.18, 31.6)
	var visual := MeshInstance3D.new()
	visual.name = "FloorSlabConcreteMesh"
	visual.mesh = slab_mesh
	visual.position = Vector3(0.0, -0.09, 0.0)
	visual.material_override = create_structural_concrete_material()
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	slab.add_child(visual)

	var collision := CollisionShape3D.new()
	collision.name = "FloorSlabCollision"
	var shape := BoxShape3D.new()
	shape.size = slab_mesh.size
	collision.shape = shape
	collision.position = visual.position
	slab.add_child(collision)
	parent.add_child(slab)
	return {
		"has_floor_slab": true,
		"floor_slab_thickness_metres": 0.18,
		"floor_slab_footprint_metres": Vector2(47.6, 31.6),
		"floor_slab_collision_shape_count": 1
	}


static func _append_structural_box(
	tool: SurfaceTool,
	dimensions: Vector3,
	position: Vector3
) -> void:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	tool.append_from(_unit_box, 0, Transform3D(Basis.IDENTITY.scaled(dimensions), position))


static func build(parent: Node3D) -> Dictionary:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	_furniture_collision_tool = SurfaceTool.new()
	_furniture_collision_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fit_out := Node3D.new()
	fit_out.name = "InteriorFitOut"
	fit_out.set_meta("style_reference", "warm_modern_wood_neutral_fabric_and_soft_warm_lighting")
	fit_out.set_meta("room_plan", [
		"entrance_reception_lounge",
		"central_security_operations_centre",
		"west_executive_office",
		"west_communications_office",
		"east_briefing_room",
		"east_staff_lounge",
		"rear_equipment_store",
		"rear_server_room",
		"rear_records_room"
	])
	parent.add_child(fit_out)

	var materials := _create_materials()
	var tools := _create_surface_tools()
	tools["__asset_parent"] = fit_out
	tools["__asset_count"] = 0
	tools["__asset_cache"] = {}
	tools["__asset_batches"] = {}
	tools["__asset_batch_count"] = 0
	var blockers := StaticBody3D.new()
	blockers.name = "FurnitureCollision"
	blockers.collision_layer = 1
	blockers.collision_mask = 1

	# Continuous warm porcelain tile finish over the existing ground plane.
	_box(tools["tile"], Vector3(47.3, 0.025, 31.3), Vector3(0.0, 0.0125, 0.0))
	# Lobby runner and wall treatment create a clear arrival zone.
	_box(tools["fabric"], Vector3(11.0, 0.025, 4.8), Vector3(8.5, 0.026, 11.9))
	for panel_index in range(9):
		_box(tools["wood"], Vector3(0.12, 4.5, 0.12),
			Vector3(-23.0 + float(panel_index) * 1.55, 3.0, 7.72))
	_box(tools["wood"], Vector3(13.0, 0.16, 0.2), Vector3(-15.0, 5.25, 7.7))

	# Entrance lobby: staffed reception, guest seating, coffee tables and planters.
	_add_reception_counter(tools, blockers, Vector3(-10.0, 0.0, 12.0))
	_add_sofa(tools, Vector3(8.3, 0.0, 11.5), PI)
	_add_sofa(tools, Vector3(8.3, 0.0, 14.0), PI)
	_add_lounge_chair(tools, Vector3(14.0, 0.0, 11.4), -PI * 0.5)
	_add_lounge_chair(tools, Vector3(14.0, 0.0, 14.0), -PI * 0.5)
	_add_low_table(tools, blockers, Vector3(10.9, 0.0, 12.7), Vector2(2.0, 1.2))
	_add_plant(tools, Vector3(20.4, 0.0, 14.2), 1.0)
	_add_plant(tools, Vector3(-20.5, 0.0, 14.4), 0.9)
	_add_visitor_console(tools, Vector3(-2.0, 0.0, 10.6))
	_add_lounge_chair(tools, Vector3(-4.8, 0.0, 12.4), -PI * 0.5)
	_add_lounge_chair(tools, Vector3(-4.8, 0.0, 14.4), -PI * 0.5)

	# Central security operations centre: eight staffed consoles and a six-panel video wall.
	for row in range(2):
		for column in range(4):
			var x := -8.2 + float(column) * 5.45
			var z := -1.65 + float(row) * 5.0
			_add_operations_console(tools, blockers, Vector3(x, 0.0, z), 3.25)
			_add_task_chair(tools, Vector3(x, 0.0, z + 1.25), PI)
	for screen_index in range(6):
		var sx := -5.0 + float(screen_index) * 2.0
		_box(tools["metal"], Vector3(1.88, 1.14, 0.12), Vector3(sx, 4.45, -7.45))
		_add_glb_asset(tools, "Tv-v1.glb", Vector3(sx, 3.88, -7.37), Vector3(1.8, 1.9, 1.0))
	_box(tools["wood"], Vector3(12.6, 0.18, 0.24), Vector3(0.0, 3.78, -7.42))
	_add_low_table(tools, blockers, Vector3(0.0, 0.0, 5.5), Vector2(4.4, 1.5))
	_add_plant(tools, Vector3(-10.8, 0.0, -6.1), 0.75)
	_add_plant(tools, Vector3(10.8, 0.0, -6.1), 0.75)

	# West upper room: executive office, desk, return credenza, visitors and bookcase.
	_add_executive_desk(tools, blockers, Vector3(-18.0, 0.0, -5.2))
	_add_task_chair(tools, Vector3(-18.0, 0.0, -3.7), PI)
	_add_lounge_chair(tools, Vector3(-21.4, 0.0, -2.2), 0.0)
	_add_lounge_chair(tools, Vector3(-14.6, 0.0, -2.2), 0.0)
	_add_bookcase(tools, Vector3(-22.0, 0.0, -6.4), 3.4)
	_add_storage_cabinet(tools, blockers, Vector3(-13.4, 0.0, -6.2), Vector3(1.0, 2.0, 0.55))

	# West lower room: three communications workstations.
	for index in range(3):
		var x := -21.3 + float(index) * 3.3
		_add_operations_console(tools, blockers, Vector3(x, 0.0, 4.4), 2.5)
		_add_task_chair(tools, Vector3(x, 0.0, 5.7), PI)

	# East upper room: briefing room with long table, twelve chairs and a presentation display.
	_add_conference_table(tools, blockers, Vector3(18.0, 0.0, -4.1), 8.2, 2.0)
	for index in range(6):
		var x := 14.0 + float(index) * 1.6
		_add_task_chair(tools, Vector3(x, 0.0, -5.8), 0.0)
		_add_task_chair(tools, Vector3(x, 0.0, -2.4), PI)
	_box(tools["metal"], Vector3(4.8, 2.6, 0.14), Vector3(18.0, 3.7, -7.55))
	_add_glb_asset(tools, "Tv-v1.glb", Vector3(18.0, 2.55, -7.46), Vector3(4.3, 3.85, 1.0))

	# East lower room: kitchenette, cabinets, communal table and seating.
	_add_kitchenette(tools, blockers, Vector3(20.7, 0.0, 4.1))
	_add_conference_table(tools, blockers, Vector3(16.8, 0.0, 5.6), 4.8, 1.2)
	for index in range(3):
		var x := 15.0 + float(index) * 1.75
		_add_lounge_chair(tools, Vector3(x, 0.0, 4.4), 0.0)
		_add_lounge_chair(tools, Vector3(x, 0.0, 6.8), PI)
	_add_plant(tools, Vector3(13.1, 0.0, 1.0), 0.7)

	# Rear west room: secure lockers, durable shelving and equipment benches.
	for index in range(6):
		var x := -22.0 + float(index) * 2.65
		_add_locker(tools, blockers, Vector3(x, 0.0, -15.0))
	for index in range(3):
		_add_equipment_shelf(tools, blockers, Vector3(-20.5 + float(index) * 5.0, 0.0, -9.8))

	# Rear centre room: server racks, patching desk and network display.
	for index in range(4):
		_add_server_rack(tools, blockers, Vector3(-5.5 + float(index) * 3.65, 0.0, -14.1))
	_add_operations_console(tools, blockers, Vector3(0.0, 0.0, -9.6), 3.2)
	_add_task_chair(tools, Vector3(0.0, 0.0, -8.9), PI)

	# Rear east room: records office, filing cabinets and a compact work desk.
	for index in range(5):
		_add_filing_cabinet(tools, blockers, Vector3(10.0 + float(index) * 2.75, 0.0, -15.0))
	_add_executive_desk(tools, blockers, Vector3(17.0, 0.0, -9.7))
	_add_task_chair(tools, Vector3(17.0, 0.0, -8.9), PI)
	_add_bookcase(tools, Vector3(22.2, 0.0, -11.4), 3.5)

	# Small accessories: books, binders, desk lamps, keyboards and mugs.
	_add_accessories(tools)
	_add_ceiling_lights(tools)
	_flush_glb_asset_batches(tools, fit_out)

	# One separate large surface finish batch sits directly on the concrete slab.
	var tile_tool: SurfaceTool = tools["tile"]
	var floor_finish_batch_count := 0
	tile_tool.generate_normals()
	tile_tool.index()
	var tile_mesh := tile_tool.commit()
	if tile_mesh != null and tile_mesh.get_surface_count() > 0:
		var floor_finish := MeshInstance3D.new()
		floor_finish.name = "FloorFinishSurface"
		floor_finish.mesh = tile_mesh
		floor_finish.material_override = materials["tile"]
		floor_finish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		floor_finish.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		floor_finish.set_meta("floor_finish", true)
		fit_out.add_child(floor_finish)
		floor_finish_batch_count = 1

	# Furniture is spatially divided into seven room zones. Each zone is one
	# combined mesh with shared material surfaces, giving the camera tight
	# bounds for frustum/focus culling instead of one building-sized mesh.
	var render_zone_count := 0
	var material_surface_count := 0
	for zone_name in RENDER_ZONE_NAMES:
		var zone_mesh := ArrayMesh.new()
		for material_key in ["wood", "fabric", "metal", "screen", "stone", "foliage", "light"]:
			var tool_set: Dictionary = tools[material_key]
			var zone_use_counts: Dictionary = tool_set["__zone_use_counts"]
			if int(zone_use_counts[zone_name]) == 0:
				continue
			var surface_tool: SurfaceTool = tool_set[zone_name]
			surface_tool.generate_normals()
			surface_tool.index()
			var surface_index := zone_mesh.get_surface_count()
			surface_tool.commit(zone_mesh)
			if zone_mesh.get_surface_count() > surface_index:
				zone_mesh.surface_set_material(surface_index, materials[material_key])
				material_surface_count += 1
		if zone_mesh.get_surface_count() == 0:
			continue
		var zone_instance := MeshInstance3D.new()
		zone_instance.name = "FitOutZone_" + zone_name
		zone_instance.mesh = zone_mesh
		zone_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		zone_instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		zone_instance.visibility_range_end = FURNITURE_VISIBILITY_END
		zone_instance.visibility_range_end_margin = FURNITURE_VISIBILITY_MARGIN
		zone_instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		zone_instance.add_to_group("security_building_render_zones")
		zone_instance.set_meta("render_zone", zone_name)
		zone_instance.set_meta("camera_frustum_culling", true)
		zone_instance.set_meta("front_focus_culling", true)
		zone_instance.set_meta("distance_culling_end_metres", FURNITURE_VISIBILITY_END)
		zone_instance.set_meta("distance_culling_margin_metres", FURNITURE_VISIBILITY_MARGIN)
		fit_out.add_child(zone_instance)
		render_zone_count += 1

	# All fixed furniture blockers are combined into one static triangle mesh.
	# This retains walk-around collision without maintaining dozens of BoxShape3D nodes.
	_furniture_collision_tool.generate_normals()
	_furniture_collision_tool.index()
	var blocker_mesh := _furniture_collision_tool.commit()
	var blocker_shape := blocker_mesh.create_trimesh_shape() if blocker_mesh != null else null
	if blocker_shape != null:
		var blocker_collision := CollisionShape3D.new()
		blocker_collision.name = "FurnitureCollisionTrimesh"
		blocker_collision.shape = blocker_shape
		blockers.add_child(blocker_collision)
	blockers.set_meta("collision_mode", "single_static_trimesh")
	fit_out.add_child(blockers)
	_add_soft_room_lighting(fit_out)
	var collision_shape_count := blockers.get_child_count()
	var glb_instance_count := int(tools["__asset_count"])
	var glb_batch_count := int(tools["__asset_batch_count"])
	var furniture_summary := {
		"furniture_count": 92,
		"furniture_glb_instance_count": glb_instance_count,
		"furniture_glb_batch_count": glb_batch_count,
		"decorative_accessory_count": 36,
		"furnished_room_count": 9,
		"furnished_rooms": fit_out.get_meta("room_plan"),
		"furniture_mesh_batch_count": render_zone_count + floor_finish_batch_count + glb_batch_count,
		"furniture_render_zone_count": render_zone_count,
		"furniture_total_render_zone_count": render_zone_count + glb_batch_count,
		"furniture_material_surface_count": material_surface_count + floor_finish_batch_count + glb_batch_count,
		"furniture_floor_finish_batch_count": floor_finish_batch_count,
		"furniture_collision_shape_count": collision_shape_count,
		"furniture_dynamic_body_count": 0,
		"furniture_realtime_shadow_count": 0,
		"procedural_texture_count": 4,
		"interior_light_count": fit_out.get_meta("interior_light_count", 4),
		"emissive_light_panel_count": 20,
		"furniture_style": "warm_modern_security_facility",
		"furniture_is_static_and_batched": true,
		"furniture_rendering_strategy": "batched_procedural_surfaces_plus_glb_meshes_batched_by_asset_and_room",
		"furniture_glb_realtime_shadows": false,
		"furniture_camera_frustum_culling": true,
		"furniture_front_focus_culling": true,
		"furniture_distance_culling_end_metres": FURNITURE_VISIBILITY_END,
		"furniture_distance_culling_margin_metres": FURNITURE_VISIBILITY_MARGIN
	}

	for key in furniture_summary.keys():
		fit_out.set_meta(str(key), furniture_summary[key])
	return furniture_summary


static func _create_materials() -> Dictionary:
	if not _fitout_material_cache.is_empty():
		return _fitout_material_cache
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#C89A69")
	wood.albedo_texture = _make_texture("wood", 31)
	wood.roughness = 0.78
	wood.uv1_scale = Vector3(5.0, 4.0, 1.0)
	wood.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var fabric := StandardMaterial3D.new()
	fabric.albedo_color = Color("#C7BBA9")
	fabric.albedo_texture = _make_texture("fabric", 43)
	fabric.roughness = 0.98
	fabric.uv1_scale = Vector3(3.0, 3.0, 1.0)
	fabric.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#4B5459")
	metal.metallic = 0.72
	metal.roughness = 0.38

	var screen := StandardMaterial3D.new()
	screen.albedo_color = Color("#172B3B")
	screen.emission_enabled = true
	screen.emission = Color("#193B52")
	screen.emission_energy_multiplier = 0.55
	screen.roughness = 0.18

	var tile := StandardMaterial3D.new()
	tile.albedo_color = Color("#E4DED2")
	tile.albedo_texture = _make_texture("stone", 59)
	tile.roughness = 0.3
	tile.metallic = 0.0
	tile.uv1_scale = Vector3(24.0, 24.0, 1.0)
	tile.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color("#D7D1C5")
	stone.albedo_texture = _make_texture("stone", 67)
	stone.roughness = 0.26
	stone.uv1_scale = Vector3(5.0, 5.0, 1.0)

	var foliage := StandardMaterial3D.new()
	foliage.albedo_color = Color("#59745A")
	foliage.roughness = 0.94

	var light := StandardMaterial3D.new()
	light.albedo_color = Color("#FFF0D5")
	light.emission_enabled = true
	light.emission = Color("#FFE0AB")
	light.emission_energy_multiplier = 1.5
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_fitout_material_cache = {"wood":wood, "fabric":fabric, "metal":metal, "screen":screen, "tile":tile, "stone":stone, "foliage":foliage, "light":light}
	return _fitout_material_cache


static func _create_surface_tools() -> Dictionary:
	var result := {}
	var tile_tool := SurfaceTool.new()
	tile_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	result["tile"] = tile_tool
	for material_key in ["wood", "fabric", "metal", "screen", "stone", "foliage", "light"]:
		var zone_tools: Dictionary = {}
		var zone_use_counts: Dictionary = {}
		for zone_name in RENDER_ZONE_NAMES:
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			zone_tools[zone_name] = tool
			zone_use_counts[zone_name] = 0
		zone_tools["__zone_use_counts"] = zone_use_counts
		result[material_key] = zone_tools
	return result


static func _make_texture(kind: String, seed_value: int) -> Texture2D:
	var cache_key := "%s:%d" % [kind, seed_value]
	if _procedural_texture_cache.has(cache_key):
		return _procedural_texture_cache[cache_key] as Texture2D
	# These are opaque grayscale maps generated at runtime. L8 stores one
	# luminance byte per texel instead of four RGBA bytes, without losing detail.
	# Image.compress() is editor-build-only, so it cannot compress exported runtime maps.
	var image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_L8)
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.065
	for y in range(TEXTURE_SIZE):
		for x in range(TEXTURE_SIZE):
			var broad := noise.get_noise_2d(float(x), float(y))
			var fine := noise.get_noise_2d(float(x) * 2.9, float(y) * 2.9)
			var shade := 0.92
			if kind == "wood":
				var grain := 0.5 + 0.5 * sin(float(y) * 0.48 + broad * 2.4 + sin(float(x) * 0.035) * 0.8)
				shade = 0.78 + grain * 0.17 + broad * 0.07 + fine * 0.025
			elif kind == "fabric":
				shade = 0.9 + broad * 0.07 + fine * 0.045
			else:
				var grout := 0.94 if (x % 32 == 0 or y % 32 == 0) else 1.0
				shade = (0.92 + broad * 0.055 + fine * 0.02) * grout
			var value := clampf(shade, 0.55, 1.08)
			image.set_pixel(x, y, Color(value, value, value, 1.0))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	_procedural_texture_cache[cache_key] = texture
	return texture


static func _get_render_zone_for_position(position: Vector3) -> String:
	if position.z > 8.0:
		return "front_lobby"
	if position.z < -8.0:
		if position.x < -8.0:
			return "rear_west"
		if position.x > 8.0:
			return "rear_east"
		return "rear_server"
	if position.x < -12.0:
		return "middle_west"
	if position.x > 12.0:
		return "middle_east"
	return "middle_centre"


static func _get_zone_tool(tool_or_zones: Variant, position: Vector3) -> SurfaceTool:
	if tool_or_zones is SurfaceTool:
		return tool_or_zones as SurfaceTool
	var zone_tools: Dictionary = tool_or_zones
	var zone_name := _get_render_zone_for_position(position)
	var zone_use_counts: Dictionary = zone_tools["__zone_use_counts"]
	zone_use_counts[zone_name] = int(zone_use_counts[zone_name]) + 1
	return zone_tools[zone_name] as SurfaceTool


static func _box(tool_or_zones: Variant, size: Vector3, position: Vector3, yaw: float = 0.0) -> void:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	var tool := _get_zone_tool(tool_or_zones, position)
	var basis := Basis(Vector3.UP, yaw).scaled(size)
	tool.append_from(_unit_box, 0, Transform3D(basis, position))


static func _cylinder(tool_or_zones: Variant, radius: float, height: float, position: Vector3) -> void:
	if _unit_cylinder == null:
		_unit_cylinder = CylinderMesh.new()
		_unit_cylinder.top_radius = 0.5
		_unit_cylinder.bottom_radius = 0.5
		_unit_cylinder.height = 1.0
	var tool := _get_zone_tool(tool_or_zones, position)
	var basis := Basis.IDENTITY.scaled(Vector3(radius * 2.0, height, radius * 2.0))
	tool.append_from(_unit_cylinder, 0, Transform3D(basis, position))


static func _blocker(_body: StaticBody3D, size: Vector3, position: Vector3, yaw: float = 0.0) -> void:
	if _furniture_collision_tool == null:
		_furniture_collision_tool = SurfaceTool.new()
		_furniture_collision_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	var blocker_basis := Basis(Vector3.UP, yaw).scaled(size)
	_furniture_collision_tool.append_from(_unit_box, 0, Transform3D(blocker_basis, position))


static func _add_glb_asset(
	tools: Dictionary,
	asset_file: String,
	position: Vector3,
	asset_scale: Vector3,
	yaw: float = 0.0
) -> void:
	var asset_cache: Dictionary = tools["__asset_cache"]
	if not asset_cache.has(asset_file):
		var asset_path := "res://assets/models/security_building/" + asset_file
		var packed_asset := load(asset_path) as PackedScene
		if packed_asset == null:
			push_error("Unable to load security building GLB asset: " + asset_path)
			return
		var prototype := packed_asset.instantiate()
		var mesh_instance: MeshInstance3D = null
		if prototype is MeshInstance3D:
			mesh_instance = prototype as MeshInstance3D
		else:
			var mesh_nodes := prototype.find_children("*", "MeshInstance3D", true, false)
			if not mesh_nodes.is_empty():
				mesh_instance = mesh_nodes[0] as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null or mesh_instance.mesh.get_surface_count() != 1:
			push_error("Security building GLB must contain one renderable mesh surface: " + asset_path)
			prototype.free()
			return
		var mesh_local_transform := Transform3D.IDENTITY
		var cursor: Node = mesh_instance
		while cursor != prototype:
			if cursor is Node3D:
				mesh_local_transform = (cursor as Node3D).transform * mesh_local_transform
			cursor = cursor.get_parent()
		var asset_material := mesh_instance.material_override
		if asset_material == null:
			asset_material = mesh_instance.mesh.surface_get_material(0)
		asset_cache[asset_file] = {
			"mesh": mesh_instance.mesh,
			"local_transform": mesh_local_transform,
			"material": asset_material
		}
		prototype.free()
		tools["__asset_cache"] = asset_cache

	var asset_data: Dictionary = asset_cache[asset_file]
	var zone_name := _get_render_zone_for_position(position)
	var batch_key := asset_file + "::" + zone_name
	var asset_batches: Dictionary = tools["__asset_batches"]
	if not asset_batches.has(batch_key):
		var new_batch_tool := SurfaceTool.new()
		new_batch_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		asset_batches[batch_key] = {
			"tool": new_batch_tool,
			"material": asset_data["material"],
			"asset_file": asset_file,
			"zone": zone_name
		}
	var batch: Dictionary = asset_batches[batch_key]
	var root_transform := Transform3D(Basis(Vector3.UP, yaw).scaled(asset_scale), position)
	var final_transform: Transform3D = root_transform * asset_data["local_transform"]
	var batch_tool: SurfaceTool = batch["tool"]
	batch_tool.append_from(asset_data["mesh"], 0, final_transform)
	asset_batches[batch_key] = batch
	tools["__asset_batches"] = asset_batches
	tools["__asset_count"] = int(tools.get("__asset_count", 0)) + 1


static func _flush_glb_asset_batches(tools: Dictionary, parent: Node3D) -> void:
	var asset_batches: Dictionary = tools["__asset_batches"]
	var batch_count := 0
	for batch_key in asset_batches.keys():
		var batch: Dictionary = asset_batches[batch_key]
		var batch_tool: SurfaceTool = batch["tool"]
		batch_tool.generate_normals()
		batch_tool.index()
		var combined_mesh := batch_tool.commit()
		if combined_mesh == null or combined_mesh.get_surface_count() == 0:
			continue
		var asset_batch := MeshInstance3D.new()
		asset_batch.name = str(batch["asset_file"]).get_basename() + "_" + str(batch["zone"]) + "_GLBBatch"
		asset_batch.mesh = combined_mesh
		asset_batch.material_override = batch["material"]
		asset_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		asset_batch.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		asset_batch.visibility_range_end = FURNITURE_VISIBILITY_END
		asset_batch.visibility_range_end_margin = FURNITURE_VISIBILITY_MARGIN
		asset_batch.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		asset_batch.add_to_group("security_building_render_zones")
		asset_batch.set_meta("external_glb_asset_batch", true)
		asset_batch.set_meta("source_glb", batch["asset_file"])
		asset_batch.set_meta("render_zone", batch["zone"])
		asset_batch.set_meta("static_combined_glb_instances", true)
		parent.add_child(asset_batch)
		batch_count += 1
	tools["__asset_batch_count"] = batch_count


static func _add_reception_counter(tools: Dictionary, blockers: StaticBody3D, center: Vector3) -> void:
	_add_glb_asset(tools, "Desk-v2.glb", center, Vector3(7.0, 3.7, 1.5))
	_box(tools["stone"], Vector3(7.5, 0.12, 0.96), center + Vector3(0.0, 1.12, 0.0))
	_box(tools["wood"], Vector3(6.6, 0.13, 0.1), center + Vector3(0.0, 0.82, 0.43))
	_blocker(blockers, Vector3(7.0, 1.15, 0.78), center + Vector3(0.0, 0.58, 0.0))

static func _add_visitor_console(tools: Dictionary, center: Vector3) -> void:
	_box(tools["wood"], Vector3(3.8, 0.08, 0.72), center + Vector3(0.0, 0.8, 0.0))
	_box(tools["metal"], Vector3(0.08, 0.74, 0.08), center + Vector3(-1.7, 0.39, -0.28))
	_box(tools["metal"], Vector3(0.08, 0.74, 0.08), center + Vector3(1.7, 0.39, -0.28))
	_box(tools["metal"], Vector3(0.08, 0.74, 0.08), center + Vector3(-1.7, 0.39, 0.28))
	_box(tools["metal"], Vector3(0.08, 0.74, 0.08), center + Vector3(1.7, 0.39, 0.28))
	_box(tools["screen"], Vector3(0.65, 0.42, 0.035), center + Vector3(0.0, 1.12, -0.18))


static func _add_sofa(tools: Dictionary, center: Vector3, yaw: float) -> void:
	_add_glb_asset(tools, "Sofa-v1.glb", center, Vector3(2.5, 2.5, 2.5), yaw)

static func _add_lounge_chair(tools: Dictionary, center: Vector3, yaw: float) -> void:
	_add_glb_asset(tools, "Chair-v2.glb", center, Vector3(1.4, 0.85, 1.3), yaw)

static func _add_low_table(tools: Dictionary, blockers: StaticBody3D, center: Vector3, dimensions: Vector2) -> void:
	_box(tools["wood"], Vector3(dimensions.x, 0.12, dimensions.y), center + Vector3(0.0, 0.5, 0.0))
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			_box(tools["metal"], Vector3(0.08, 0.48, 0.08), center + Vector3(x * (dimensions.x * 0.5 - 0.12), 0.25, z * (dimensions.y * 0.5 - 0.12)))
	_blocker(blockers, Vector3(dimensions.x * 0.9, 0.56, dimensions.y * 0.9), center + Vector3(0.0, 0.28, 0.0))


static func _add_task_chair(tools: Dictionary, center: Vector3, yaw: float) -> void:
	_add_glb_asset(tools, "Chair-v2.glb", center, Vector3.ONE, yaw)

static func _add_operations_console(tools: Dictionary, blockers: StaticBody3D, center: Vector3, width: float) -> void:
	_add_glb_asset(tools, "Desk-v2.glb", center, Vector3(width / 1.0328, 3.0, 1.7))
	_box(tools["metal"], Vector3(width - 0.26, 0.045, 0.74), center + Vector3(0.0, 1.0, 0.0))
	var monitor_count := 2 if width > 3.0 else 1
	for index in range(monitor_count):
		var x := (float(index) - float(monitor_count - 1) * 0.5) * 0.88
		_box(tools["metal"], Vector3(0.78, 0.54, 0.055), center + Vector3(x, 1.35, -0.28))
		_box(tools["screen"], Vector3(0.69, 0.43, 0.025), center + Vector3(x, 1.35, -0.245))
		_box(tools["metal"], Vector3(0.11, 0.18, 0.1), center + Vector3(x, 1.08, -0.28))
	_box(tools["metal"], Vector3(0.62, 0.045, 0.22), center + Vector3(0.0, 0.98, 0.18))
	_blocker(blockers, Vector3(width, 0.94, 0.92), center + Vector3(0.0, 0.47, 0.0))

static func _add_executive_desk(tools: Dictionary, blockers: StaticBody3D, center: Vector3) -> void:
	_add_glb_asset(tools, "Desk-v2.glb", center, Vector3(3.0, 3.0, 2.8))
	_box(tools["metal"], Vector3(0.85, 0.52, 0.06), center + Vector3(0.0, 1.18, -0.45))
	_box(tools["screen"], Vector3(0.74, 0.42, 0.025), center + Vector3(0.0, 1.18, -0.41))
	_blocker(blockers, Vector3(3.0, 0.95, 1.5), center + Vector3(0.0, 0.48, 0.0))

static func _add_bookcase(tools: Dictionary, center: Vector3, width: float) -> void:
	_add_glb_asset(tools, "Shelf-v1.glb", center + Vector3(0.0, 0.0, 0.14),
		Vector3(width / 0.509, 2.1 / 1.08, 0.42 / 0.128))
	for index in range(10):
		var x := -width * 0.43 + float(index) * (width * 0.086)
		_box(tools["stone"], Vector3(0.12, 0.32 + float(index % 3) * 0.08, 0.16), center + Vector3(x, 0.76, 0.24))
		_box(tools["wood"], Vector3(0.13, 0.3, 0.16), center + Vector3(x + 0.22, 0.76, 0.24))

static func _add_conference_table(tools: Dictionary, blockers: StaticBody3D, center: Vector3, width: float, depth: float) -> void:
	_box(tools["wood"], Vector3(width, 0.1, depth), center + Vector3(0.0, 0.78, 0.0))
	for x in [-1.0,1.0]:
		_box(tools["metal"], Vector3(0.12, 0.72, depth * 0.75), center + Vector3(x * (width * 0.5 - 0.25), 0.36, 0.0))
	_blocker(blockers, Vector3(width, 0.9, depth), center + Vector3(0.0, 0.45, 0.0))


static func _add_kitchenette(tools: Dictionary, blockers: StaticBody3D, center: Vector3) -> void:
	_box(tools["wood"], Vector3(5.8, 0.92, 0.72), center + Vector3(0.0, 0.48, 0.0))
	_box(tools["stone"], Vector3(6.0, 0.1, 0.88), center + Vector3(0.0, 0.99, 0.0))
	for index in range(4):
		_box(tools["wood"], Vector3(1.25, 1.15, 0.4), center + Vector3(-2.05 + float(index) * 1.35, 2.1, -0.17))
		_box(tools["metal"], Vector3(0.06, 0.65, 0.035), center + Vector3(-2.05 + float(index) * 1.35, 2.1, 0.05))
	_blocker(blockers, Vector3(5.8, 1.1, 0.72), center + Vector3(0.0, 0.55, 0.0))
	# Sink and cooktop are simple low-poly surfaces, not interactive appliances.
	_box(tools["metal"], Vector3(1.0, 0.05, 0.5), center + Vector3(-1.5, 1.08, 0.0))
	_box(tools["metal"], Vector3(0.9, 0.05, 0.46), center + Vector3(1.2, 1.08, 0.0))


static func _add_locker(tools: Dictionary, blockers: StaticBody3D, center: Vector3) -> void:
	_box(tools["metal"], Vector3(1.12, 2.35, 0.68), center + Vector3(0.0, 1.18, 0.0))
	_box(tools["metal"], Vector3(0.08, 0.16, 0.025), center + Vector3(0.36, 1.3, 0.36))
	_box(tools["stone"], Vector3(0.02, 0.55, 0.03), center + Vector3(-0.28, 1.65, 0.36))
	_blocker(blockers, Vector3(1.12, 2.35, 0.68), center + Vector3(0.0, 1.18, 0.0))


static func _add_equipment_shelf(tools: Dictionary, blockers: StaticBody3D, center: Vector3) -> void:
	_add_glb_asset(tools, "Shelf-v1.glb", center, Vector3(4.4 / 0.509, 2.2 / 1.08, 0.82 / 0.128))
	_blocker(blockers, Vector3(4.4, 2.2, 0.82), center + Vector3(0.0, 1.1, 0.0))

static func _add_server_rack(tools: Dictionary, blockers: StaticBody3D, center: Vector3) -> void:
	_box(tools["metal"], Vector3(1.05, 2.45, 0.95), center + Vector3(0.0, 1.23, 0.0))
	for index in range(5):
		var y := 0.42 + float(index) * 0.39
		_box(tools["screen"], Vector3(0.82, 0.24, 0.025), center + Vector3(0.0, y, 0.49))
		_box(tools["stone"], Vector3(0.1, 0.06, 0.04), center + Vector3(0.38, y, 0.52))
	_blocker(blockers, Vector3(1.05, 2.45, 0.95), center + Vector3(0.0, 1.23, 0.0))


static func _add_filing_cabinet(tools: Dictionary, blockers: StaticBody3D, center: Vector3) -> void:
	_box(tools["metal"], Vector3(1.1, 1.8, 0.65), center + Vector3(0.0, 0.9, 0.0))
	for y in [0.45,0.9,1.35]:
		_box(tools["stone"], Vector3(0.16,0.035,0.025), center + Vector3(0.0,y,0.34))
	_blocker(blockers, Vector3(1.1, 1.8, 0.65), center + Vector3(0.0, 0.9, 0.0))


static func _add_storage_cabinet(tools: Dictionary, blockers: StaticBody3D, center: Vector3, dimensions: Vector3) -> void:
	_box(tools["wood"], dimensions, center + Vector3(0.0, dimensions.y * 0.5, 0.0))
	_box(tools["metal"], Vector3(dimensions.x * 0.82, dimensions.y * 0.72, 0.035),
		center + Vector3(0.0, dimensions.y * 0.52, dimensions.z * 0.5 + 0.02))
	_box(tools["metal"], Vector3(0.055, dimensions.y * 0.62, 0.04),
		center + Vector3(0.0, dimensions.y * 0.52, dimensions.z * 0.5 + 0.055))
	_blocker(blockers, Vector3(dimensions.x, dimensions.y, dimensions.z),
		center + Vector3(0.0, dimensions.y * 0.5, 0.0))


static func _add_plant(tools: Dictionary, center: Vector3, scale: float) -> void:
	_cylinder(tools["stone"], 0.32 * scale, 0.48 * scale, center + Vector3(0.0, 0.24 * scale, 0.0))
	for index in range(7):
		var angle := float(index) * TAU / 7.0
		var offset := Vector3(cos(angle) * 0.3 * scale, 1.0 * scale + float(index % 2) * 0.12, sin(angle) * 0.3 * scale)
		_box(tools["foliage"], Vector3(0.13 * scale, 0.7 * scale, 0.28 * scale), center + offset, angle)


static func _add_accessories(tools: Dictionary) -> void:
	# Shelf books and binders sit on the built-in bookcase rather than floating.
	for index in range(12):
		var column := index % 6
		var shelf_row := 0 if index < 6 else 1
		var x := -23.35 + float(column) * 0.5
		var y := 0.72 + float(shelf_row) * 0.5
		_box(tools["stone"], Vector3(0.34, 0.25, 0.22), Vector3(x, y, -6.18), float(index) * 0.06)
		_box(tools["wood"], Vector3(0.035, 0.27, 0.23), Vector3(x + 0.16, y, -6.18))

	# Workstation keyboards, mice and mugs are placed on the eight actual desks.
	for row in range(2):
		for column in range(4):
			var x := -8.2 + float(column) * 5.45
			var z := -1.65 + float(row) * 5.0
			_box(tools["metal"], Vector3(0.58, 0.035, 0.2), Vector3(x, 0.94, z + 0.22))
			_box(tools["metal"], Vector3(0.09, 0.035, 0.13), Vector3(x + 0.42, 0.94, z + 0.22))
			if column % 2 == 0:
				_cylinder(tools["stone"], 0.055, 0.12, Vector3(x - 1.1, 0.98, z + 0.2))

static func _add_ceiling_lights(tools: Dictionary) -> void:
	# Flush-mounted panels are attached to the roof underside; no separate ceiling is created.
	for row in range(4):
		for column in range(5):
			var x := -18.0 + float(column) * 9.0
			var z := -12.0 + float(row) * 8.0
			_box(tools["light"], Vector3(1.25, 0.045, 0.42), Vector3(x, 5.78, z))


static func _add_soft_room_lighting(parent: Node3D) -> void:
	# Three broadly spaced, shadow-free light volumes reduce per-surface
	# lighting work while the environment fill and emissive panels preserve ambience.
	var light_positions := [
		Vector3(-15.0, 5.35, 0.0),
		Vector3(0.0, 5.35, 0.0),
		Vector3(15.0, 5.35, 0.0)
	]
	for index in range(light_positions.size()):
		var light := OmniLight3D.new()
		light.name = "WarmInteriorLight_%02d" % (index + 1)
		light.position = light_positions[index]
		light.light_color = Color("#FFE4C0")
		light.light_energy = 0.38
		light.omni_range = 17.0
		light.shadow_enabled = false
		parent.add_child(light)
	parent.set_meta("interior_light_count", light_positions.size())
