extends SceneTree

const FactoryScene = preload("res://scenes/building_factory.tscn")
const FurnishingsScript = preload("res://scripts/world/security_building_furnishings.gd")


func _initialize() -> void:
	call_deferred("_run_building_factory_test")


func _run_building_factory_test() -> void:
	var factory := FactoryScene.instantiate() as Node3D
	if factory == null:
		_fail("Building Factory scene failed to instantiate.")
		return
	root.add_child(factory)
	await process_frame

	var expected_map_dimensions := Vector2(94.0, 69.0)
	var expected_building_dimensions := Vector2(48.0, 32.0)
	var map_dimensions: Vector2 = factory.get_meta("map_dimensions_metres")
	var worksite_floor := factory.find_child("FactoryWorksiteFloor", true, false) as MeshInstance3D
	var grid := factory.find_child("FactoryMeasurementGrid", true, false) as MultiMeshInstance3D
	var player := factory.find_child("PlayerCharacter", true, false) as CharacterBody3D
	var player_camera := factory.find_child("CharacterViewCamera", true, false) as Camera3D
	var joystick := factory.find_child("MovementJoystick", true, false) as Control
	var back_button := factory.find_child("FactoryBackButton", true, false) as Button
	var door_button := factory.find_child("DoorOpenCloseButton", true, false) as Button
	var building := factory.find_child("SecurityBuilding01", true, false) as Node3D
	var fitout := building.find_child("InteriorFitOut", true, false) as Node3D if building != null else null

	if not map_dimensions.is_equal_approx(expected_map_dimensions):
		_fail("The factory map must remain 94 × 69 metres.")
		return
	if worksite_floor == null or worksite_floor.mesh == null or not worksite_floor.mesh is PlaneMesh:
		_fail("The factory needs one simple construction-ground floor.")
		return
	var floor_mesh := worksite_floor.mesh as PlaneMesh
	if not floor_mesh.size.is_equal_approx(expected_map_dimensions):
		_fail("The worksite floor dimensions do not match the factory map.")
		return
	if grid == null or grid.multimesh == null or grid.multimesh.instance_count <= 0 or int(factory.get_meta("grid_render_batches")) != 1:
		_fail("The measuring grid must use one batched MultiMesh.")
		return
	if player == null or player.find_child("Humanoid_Collision", true, false) == null:
		_fail("The campus-style first-person character controller is missing.")
		return
	if player_camera == null or joystick == null or back_button == null or door_button == null:
		_fail("The factory is missing its character camera, joystick, door interaction or back control.")
		return
	if not player_camera.current:
		_fail("The factory must open in first-person character view.")
		return
	if factory.find_child("GodViewCamera", true, false) != null:
		_fail("God View camera must be removed entirely.")
		return
	if factory.find_child("ViewModeToggleButton", true, false) != null or factory.find_child("GodViewZoomInButton", true, false) != null or factory.find_child("GodViewZoomOutButton", true, false) != null:
		_fail("God View controls must be removed entirely.")
		return
	if bool(factory.get_meta("account_required")) or bool(factory.get_meta("login_required")):
		_fail("The Building Factory must remain accessible without login.")
		return
	if building == null:
		_fail("Security Building 01 is missing from the Building Factory.")
		return

	var building_dimensions: Vector2 = building.get_meta("footprint_metres")
	if not building_dimensions.is_equal_approx(expected_building_dimensions):
		_fail("Security Building 01 must use the approved 48 × 32 metre footprint.")
		return
	if not is_equal_approx(float(building.get_meta("wall_height_metres")), 6.0):
		_fail("The building must retain its six-metre exterior walls.")
		return

	# Verify the roof exists, has collision and renders from below while inside.
	if not bool(building.get_meta("has_roof")) or bool(building.get_meta("has_ceiling")):
		_fail("The roof must remain present without a separate ceiling.")
		return
	var roof := building.find_child("RoofAssembly", true, false) as Node3D
	var roof_slab := building.find_child("RoofSlab", true, false) as Node3D
	var structure_collision := building.find_child("StructureCollision", true, false) as StaticBody3D
	var structure_collision_shape := structure_collision.find_child("StructureCollisionShape", true, false) as CollisionShape3D if structure_collision != null else null
	if roof == null or roof_slab == null or structure_collision == null or structure_collision_shape == null:
		_fail("The roof and shared static structure collider are missing.")
		return
	if not structure_collision_shape.shape is ConcavePolygonShape3D:
		_fail("Fixed walls, window panes and roof must share one static triangle-mesh collider.")
		return
	var structure_visual_batch := building.find_child("StructureVisualBatch", true, false) as MeshInstance3D
	if structure_visual_batch == null or structure_visual_batch.mesh == null or structure_visual_batch.mesh.get_surface_count() < 3:
		_fail("A facade batch must retain several shared material surfaces for wall, glass and trim.")
		return
	var structure_batches := factory.get_tree().get_nodes_in_group("security_building_structure_batches")
	if structure_batches.size() < 7 or structure_batches.size() > 10 or int(building.get_meta("structure_visual_batch_count")) != structure_batches.size():
		_fail("The fixed shell must use a small set of spatially focused facade and interior mesh batches.")
		return
	for batch_value in structure_batches:
		var structure_batch := batch_value as MeshInstance3D
		if structure_batch == null or structure_batch.mesh == null or structure_batch.mesh.get_surface_count() == 0:
			_fail("Every structure zone must compile to one valid material-batched mesh.")
			return
		if structure_batch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_fail("Static building zones must remain free of real-time shadow cost.")
			return
	if int(building.get_meta("structure_static_body_count")) != 1:
		_fail("Facade batching must preserve one shared static collision body.")
		return
	var structure_far_lod := building.find_child("StructureFarLOD", true, false) as MeshInstance3D
	if structure_far_lod == null or structure_far_lod.mesh == null or structure_far_lod.mesh.get_surface_count() != 2:
		_fail("A two-material distant shell must be present as the lower-detail building representation.")
		return
	if not is_equal_approx(structure_far_lod.visibility_range_begin, 44.0) or not is_equal_approx(structure_far_lod.visibility_range_end, 72.0):
		_fail("The distant structural LOD must activate after the detailed shell and stop at its configured range.")
		return
	if structure_far_lod.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		_fail("The distant structural shell must not cast real-time shadows.")
		return
	var roof_material := roof_slab.get_meta("material") as StandardMaterial3D
	if roof_material == null:
		_fail("The roof underside material is missing.")
		return
	if roof_material.cull_mode != BaseMaterial3D.CULL_DISABLED:
		_fail("The roof must render when viewed from underneath.")
		return
	player.position = Vector3.ZERO
	if not roof.visible:
		_fail("The roof must stay visible while the player is standing inside.")
		return
	factory.call("_rotate_character_camera", Vector2(0.0, -10000.0))
	if not is_equal_approx(float(factory.get("camera_pitch")), -1.42):
		_fail("The first-person camera must be able to look almost vertically upwards.")
		return

	# Verify all twenty enlarged exterior windows have collision panes.
	if int(building.get_meta("window_count")) != 20:
		_fail("Security Building 01 must contain twenty windows across all four elevations.")
		return
	var window_glass_count := 0
	for marker_value in building.find_children("*", "Node3D", true, false):
		var window_marker := marker_value as Node3D
		if window_marker != null and window_marker.name.ends_with("Glass") and bool(window_marker.get_meta("collidable", false)):
			window_glass_count += 1
	if window_glass_count != 20:
		_fail("Every enlarged exterior window must be represented in the shared static collision mesh.")
		return

	# Verify the interior partitions remain wall-only room demarcations.
	if int(building.get_meta("interior_partition_count")) != 8:
		_fail("The interior must contain all eight room demarcations.")
		return
	for partition_name in [
		"FrontLobbyDividerSection0", "WestCoreDividerSectionA", "EastCoreDividerSectionA",
		"WestWingDividerSection0", "EastWingDividerSection0",
		"RearAccessDividerSection0", "RearWestRoomDivider", "RearEastRoomDivider"
	]:
		if building.find_child(partition_name, true, false) == null:
			_fail("An interior room demarcation is missing: " + partition_name)
			return

	# Every door's closed leaf width must cover the clear opening for its group.
	if int(building.get_meta("door_count")) != 12:
		_fail("The hall should contain twelve operable door leaves.")
		return
	var doors: Array = factory.get("operable_doors")
	if doors.size() != 12:
		_fail("The Building Factory did not register all twelve operable door leaves.")
		return
	var coverage_by_group: Dictionary = {}
	var clear_width_by_group: Dictionary = {}
	for door_value in doors:
		var door := door_value as AnimatableBody3D
		if door == null or door.find_child(door.name + "Collision", true, false) == null:
			_fail("An operable door or its collision is missing.")
			return
		if not bool(door.get_meta("is_open")):
			_fail("Doors should start open for inspection.")
			return
		var door_collision := door.find_child(door.name + "Collision", true, false) as CollisionShape3D
		if door_collision == null or not door_collision.disabled or door.collision_layer != 0 or door.collision_mask != 0:
			_fail("Open doors must disable their collision until they are closed.")
			return
		var group_name := str(door.get_meta("door_group"))
		var leaf_width := float(door.get_meta("closed_leaf_width_metres"))
		var clear_width := float(door.get_meta("clear_opening_width_metres"))
		coverage_by_group[group_name] = float(coverage_by_group.get(group_name, 0.0)) + leaf_width
		clear_width_by_group[group_name] = clear_width
	for group_value in coverage_by_group.keys():
		var group_name := str(group_value)
		if float(coverage_by_group[group_name]) + 0.001 < float(clear_width_by_group[group_name]):
			_fail("Closed door leaves leave a gap across opening: " + group_name)
			return

	# The paired entrance must close and reopen as one set without an uncovered seam.
	var main_door := building.find_child("MainDoorLeafWest", true, false) as AnimatableBody3D
	var main_door_pair := building.find_child("MainDoorLeafEast", true, false) as AnimatableBody3D
	player.position = Vector3(0.0, 0.0, 17.5)
	factory.call("_update_door_interaction")
	if not door_button.visible or door_button.text != "CLOSE DOOR":
		_fail("The nearby mobile door control should appear and show the current open state.")
		return
	factory.call("_toggle_nearest_door")
	await create_timer(0.38).timeout
	if bool(main_door.get_meta("is_open")) or bool(main_door_pair.get_meta("is_open")):
		_fail("The double entrance must close both leaves together.")
		return
	if not is_equal_approx(main_door.rotation.y, 0.0) or not is_equal_approx(main_door_pair.rotation.y, 0.0):
		_fail("The double entrance did not reach its flush closed position.")
		return
	var main_door_collision := main_door.find_child(main_door.name + "Collision", true, false) as CollisionShape3D
	if main_door_collision == null or main_door_collision.disabled or main_door.collision_layer != 1:
		_fail("A closed door must restore collision after the animation completes.")
		return
	factory.call("_toggle_nearest_door")
	await create_timer(0.38).timeout
	if not bool(main_door.get_meta("is_open")) or not bool(main_door_pair.get_meta("is_open")):
		_fail("The double entrance must reopen both leaves together.")
		return
	if not main_door_collision.disabled or main_door.collision_layer != 0:
		_fail("Reopened doors must disable collision again.")
		return
	if not is_equal_approx(main_door.rotation.y, -PI * 0.5) or not is_equal_approx(main_door_pair.rotation.y, PI * 0.5):
		_fail("The double entrance did not reach its fully open position.")
		return

	if not bool(building.get_meta("has_foundation")) or not bool(building.get_meta("has_floor_slab")):
		_fail("Security Building 01 must include both a structural foundation and separate floor slab.")
		return
	var foundation := building.find_child("FoundationAssembly", true, false) as Node3D
	var foundation_visual := building.find_child("FoundationConcreteBatch", true, false) as MeshInstance3D
	var foundation_collision := building.find_child("FoundationCollision", true, false) as StaticBody3D
	if foundation == null or foundation_visual == null or foundation_visual.mesh == null or foundation_collision == null:
		_fail("The foundation assembly needs one batched concrete mesh and a disabled sub-grade collision placeholder.")
		return
	if int(foundation.get_meta("perimeter_strip_footing_count")) != 4 or int(foundation.get_meta("isolated_pad_footing_count")) != 12 or int(foundation.get_meta("connecting_ground_beam_count")) != 7:
		_fail("Foundation geometry must contain four strip footings, twelve pads and seven connecting ground beams.")
		return
	if foundation_collision.get_child_count() != 0 or foundation_collision.collision_layer != 0 or foundation_collision.collision_mask != 0 or int(foundation.get_meta("collision_shape_count")) != 0:
		_fail("Below-grade footings must not compete with the separate floor slab for player collision.")
		return
	if foundation.get_child_count() != 2 or foundation_visual.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		_fail("The foundation must remain one visual mesh with no real-time shadow cost.")
		return
	var floor_slab := building.find_child("FloorSlab", true, false) as StaticBody3D
	if floor_slab == null:
		_fail("The separate concrete floor slab is missing.")
		return
	var slab_visual := floor_slab.find_child("FloorSlabConcreteMesh", true, false) as MeshInstance3D
	var slab_collision := floor_slab.find_child("FloorSlabCollision", true, false) as CollisionShape3D
	if slab_visual == null or slab_visual.mesh == null or slab_collision == null:
		_fail("The floor slab needs a visual mesh and one matching collision shape.")
		return
	var slab_mesh := slab_visual.mesh as BoxMesh
	if slab_mesh == null or not slab_mesh.size.is_equal_approx(Vector3(47.6, 0.18, 31.6)):
		_fail("The reinforced floor slab must be 47.6 × 31.6 metres and 180 mm thick.")
		return
	if not is_equal_approx(slab_visual.position.y, -0.09):
		_fail("The floor slab top must align with the building's finished floor datum.")
		return
	if int(building.get_meta("floor_slab_collision_shape_count")) != 1:
		_fail("The floor slab must use one simple collision shape.")
		return
	if fitout == null:
		_fail("The building must include its complete InteriorFitOut.")
		return
	var furniture_batches := 0
	var furniture_room_zone_count := 0
	var furniture_glb_batch_count := 0
	var furniture_floor_finish_count := 0
	for child in fitout.get_children():
		if child is MeshInstance3D:
			furniture_batches += 1
			var batch := child as MeshInstance3D
			if batch.mesh == null or batch.mesh.get_surface_count() == 0:
				_fail("Every furniture batch must have a combined mesh and at least one surface.")
				return
			if batch.material_override == null:
				for surface_index in range(batch.mesh.get_surface_count()):
					if batch.mesh.surface_get_material(surface_index) == null:
						_fail("Every room-zone surface must retain its shared material assignment.")
						return
			if batch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or batch.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
				_fail("Furniture batches must not introduce real-time shadows or GI costs.")
				return
			if batch.name.begins_with("FitOutZone_"):
				furniture_room_zone_count += 1
			elif bool(batch.get_meta("external_glb_asset_batch", false)):
				furniture_glb_batch_count += 1
				var source_glb := str(batch.get_meta("source_glb", ""))
				var source_zone := str(batch.get_meta("render_zone", ""))
				if not source_glb.ends_with(".glb") or source_zone.is_empty() or not bool(batch.get_meta("static_combined_glb_instances", false)):
					_fail("Every reusable GLB render batch must retain its source asset, room zone and static-batching metadata.")
					return
				if not batch.is_in_group("security_building_render_zones"):
					_fail("Reusable GLB batches must participate in camera-focus culling.")
					return
				if not is_equal_approx(batch.visibility_range_end, 44.0) or not is_equal_approx(batch.visibility_range_end_margin, 6.0):
					_fail("Reusable GLB batches must preserve the room furniture distance-culling thresholds.")
					return
			elif bool(batch.get_meta("floor_finish", false)):
				furniture_floor_finish_count += 1
	if furniture_room_zone_count != 7 or furniture_floor_finish_count != 1:
		_fail("The fit-out must retain seven room-zone batches and one separate floor-finish batch.")
		return
	if furniture_glb_batch_count != int(building.get_meta("furniture_glb_batch_count", -1)):
		_fail("Reusable GLB assets must be combined by source model and room zone.")
		return
	if furniture_batches != furniture_room_zone_count + furniture_floor_finish_count + furniture_glb_batch_count:
		_fail("Every furniture mesh batch must be classified as a room zone, reusable GLB batch or floor finish.")
		return
	if furniture_batches != int(building.get_meta("furniture_mesh_batch_count")):
		_fail("Furniture mesh-batch metadata must match the actual number of combined meshes.")
		return
	if int(building.get_meta("furniture_render_zone_count")) != 7:
		_fail("The building must expose seven procedural room render zones.")
		return
	var expected_furniture_render_zones := furniture_room_zone_count + furniture_glb_batch_count
	if int(building.get_meta("furniture_total_render_zone_count")) != expected_furniture_render_zones:
		_fail("Furniture room zones and reusable GLB batches must be counted independently from structural zones.")
		return
	var expected_total_render_zones := expected_furniture_render_zones + int(building.get_meta("structure_render_zone_count")) + 1
	if int(building.get_meta("furniture_material_surface_count")) < 30:
		_fail("Spatially batched furniture must retain shared material surfaces in each visible room zone.")
		return
	if int(building.get_meta("furniture_distance_culling_end_metres")) != 44 or int(building.get_meta("furniture_distance_culling_margin_metres")) != 6:
		_fail("Furniture must preserve its configured distance-based culling thresholds.")
		return
	if not bool(building.get_meta("furniture_camera_frustum_culling")) or not bool(building.get_meta("furniture_front_focus_culling")):
		_fail("Furniture batches must enable camera-frustum and front-focus visibility management.")
		return
	var floor_finish := fitout.find_child("FloorFinishSurface", true, false) as MeshInstance3D
	if floor_finish == null or floor_finish.mesh == null:
		_fail("The porcelain floor finish must be a separate combined surface on top of the concrete slab.")
		return
	for zone_name in ["front_lobby", "middle_west", "middle_centre", "middle_east", "rear_west", "rear_server", "rear_east"]:
		var zone := fitout.find_child("FitOutZone_" + zone_name, true, false) as MeshInstance3D
		if zone == null or zone.mesh == null or zone.mesh.get_surface_count() < 3:
			_fail("A room-specific furniture render zone is missing or has too few shared material surfaces: " + zone_name)
			return
		if not zone.is_in_group("security_building_render_zones"):
			_fail("Every furniture zone must participate in camera focus culling.")
			return
		if not is_equal_approx(zone.visibility_range_end, 44.0) or not is_equal_approx(zone.visibility_range_end_margin, 6.0):
			_fail("Furniture zones must use the configured distance-based visibility range.")
			return
		if zone.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED:
			_fail("Compatibility rendering must use fast hysteresis-based distance culling, not transparent fading.")
			return
	var wood_batch := fitout.find_child("FitOutZone_middle_centre", true, false) as MeshInstance3D
	var fabric_batch := fitout.find_child("FitOutZone_front_lobby", true, false) as MeshInstance3D
	var tile_batch := floor_finish
	var wood_texture_found := false
	for surface_index in range(wood_batch.mesh.get_surface_count()):
		var surface_material := wood_batch.mesh.surface_get_material(surface_index) as StandardMaterial3D
		if surface_material != null and surface_material.albedo_texture != null:
			wood_texture_found = true
	if not wood_texture_found:
		_fail("Furniture wood must use its procedural grain texture within its shared material surfaces.")
		return
	var fabric_texture_found := false
	for surface_index in range(fabric_batch.mesh.get_surface_count()):
		var surface_material := fabric_batch.mesh.surface_get_material(surface_index) as StandardMaterial3D
		if surface_material != null and surface_material.albedo_texture != null:
			fabric_texture_found = true
	if not fabric_texture_found:
		_fail("Seating upholstery must use its procedural fabric texture within its shared material surfaces.")
		return
	if not (tile_batch.material_override is StandardMaterial3D) or (tile_batch.material_override as StandardMaterial3D).albedo_texture == null:
		_fail("The floor finish must use its procedural porcelain tile texture.")
		return
	if int(building.get_meta("procedural_texture_count")) != 7:
		_fail("The building must reuse seven procedural texture maps across its interior and structural finishes.")
		return
	var texture_stats: Dictionary = FurnishingsScript.get_procedural_texture_stats()
	var texture_count := int(texture_stats.get("texture_count", 0))
	var texture_payload_bytes := int(texture_stats.get("image_payload_bytes", 0))
	var rgba8_equivalent_bytes := int(texture_stats.get("rgba8_equivalent_bytes", 0))
	if texture_count != 7 or not bool(texture_stats.get("all_luminance", false)):
		_fail("All seven procedural building maps must use single-channel luminance storage.")
		return
	if texture_payload_bytes <= 0 or rgba8_equivalent_bytes != texture_payload_bytes * 4:
		_fail("Procedural luminance maps must use one quarter of the equivalent RGBA8 image payload.")
		return
	if int(texture_stats.get("mipmapped_texture_count", 0)) != texture_count:
		_fail("Memory-optimised procedural textures must retain mipmaps for stable distant rendering.")
		return
	var cached_texture_a := FurnishingsScript._make_texture("paint", 17)
	var cached_texture_b := FurnishingsScript._make_texture("paint", 17)
	if cached_texture_a != cached_texture_b:
		_fail("Repeated procedural texture requests must reuse the same GPU texture resource.")
		return
	var cached_materials_a: Dictionary = FurnishingsScript._create_materials()
	var cached_materials_b: Dictionary = FurnishingsScript._create_materials()
	if cached_materials_a.get("wood") != cached_materials_b.get("wood"):
		_fail("Procedural fit-out materials must be shared between Security Building instances.")
		return
	if int(building.get_meta("furniture_count")) < 90 or int(building.get_meta("decoration_count")) < 30:
		_fail("All nine rooms must be fully furnished with practical accessories.")
		return
	var furnished_rooms: Array = building.get_meta("furnished_rooms")
	if furnished_rooms.size() != 9:
		_fail("Every designated building room must be furnished.")
		return
	var furniture_collision := fitout.find_child("FurnitureCollision", true, false) as StaticBody3D
	var furniture_collider := furniture_collision.find_child("FurnitureCollisionTrimesh", true, false) as CollisionShape3D if furniture_collision != null else null
	if int(building.get_meta("furniture_collision_shape_count")) != 1 or furniture_collision == null or furniture_collider == null or not furniture_collider.shape is ConcavePolygonShape3D:
		_fail("Major furniture must retain walk-around collision using one consolidated static triangle mesh.")
		return
	if int(building.get_meta("furniture_dynamic_body_count")) != 0 or int(building.get_meta("furniture_realtime_shadow_count")) != 0:
		_fail("The fit-out must use static, shadow-free furniture for mobile performance.")
		return
	if int(building.get_meta("interior_light_count")) != 3:
		_fail("The interior must retain three broad, shadow-free local lights for mobile performance.")
		return
	if int(building.get_meta("emissive_light_panel_count")) != 20:
		_fail("The roof soffit should use twenty batched emissive light panels.")
		return
	if int(building.get_meta("prop_count")) < 30:
		_fail("The complete interior should include practical accessories as well as furniture.")
		return
	# Looking into the building should reveal more zones than looking away from it.
	factory.set("camera_yaw", 0.0)
	factory.set("camera_pitch", 0.0)
	factory.call("_update_character_camera")
	factory.call("_update_render_focus")
	var total_render_zones: int = factory.get_tree().get_nodes_in_group("security_building_render_zones").size()
	var inward_visible_zone_count := 0
	for zone_value in factory.get_tree().get_nodes_in_group("security_building_render_zones"):
		var zone := zone_value as Node3D
		if zone != null and zone.visible:
			inward_visible_zone_count += 1
	if total_render_zones != expected_total_render_zones or inward_visible_zone_count <= 0:
		_fail("The camera must reveal spatial zones that fall within the Building Factory's inward view.")
		return

	factory.set("camera_yaw", PI)
	factory.call("_update_character_camera")
	factory.call("_update_render_focus")
	var outward_visible_zone_count := 0
	for zone_value in factory.get_tree().get_nodes_in_group("security_building_render_zones"):
		var zone := zone_value as Node3D
		if zone != null and zone.visible:
			outward_visible_zone_count += 1
	if int(factory.get_meta("render_focus_zone_total")) != expected_total_render_zones or outward_visible_zone_count >= inward_visible_zone_count:
		_fail("Turning away from the building must hide the zones that are behind the camera.")
		return

	if int(factory.get_meta("building_count")) != 1 or int(factory.get_meta("initial_building_count")) != 1:
		_fail("The factory must report exactly one constructed building.")
		return

	factory.free()
	print("BUILDING_FACTORY_SMOKE_TEST: PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	print("BUILDING_FACTORY_SMOKE_TEST: FAIL — " + message)
	quit(1)
