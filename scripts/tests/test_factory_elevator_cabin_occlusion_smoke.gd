extends SceneTree

const TestFactoryScene = preload("res://scenes/building_runtime.tscn")
const BUILDING_HALF_LENGTH := 24.0
const SHORT_FACADE_GRAPHITE_X_CENTER := 24.18
const SHORT_FACADE_GRAPHITE_X_TOLERANCE := 0.40
const LEGACY_FACADE_SHAFT_HALF_WIDTH := 2.4
const CABIN_DEPTH := 2.82
const CABIN_WIDTH := 3.78
const CABIN_HEIGHT := 2.72
const DOOR_WIDTH := 1.8
const DOOR_HEIGHT := 2.52
const PORTAL_FRAME_DEPTH := 0.12
const SIDE_RETURN_WIDTH := (CABIN_WIDTH - DOOR_WIDTH) * 0.5
const SIDE_RETURN_CENTER_Z := DOOR_WIDTH * 0.5 + SIDE_RETURN_WIDTH * 0.5
const HEADER_HEIGHT := CABIN_HEIGHT - DOOR_HEIGHT
const EXPECTED_CABIN_NAMES := ["ElevatorCabinBody_East"]


func _initialize() -> void:
	call_deferred("_run_elevator_cabin_occlusion_test")


func _run_elevator_cabin_occlusion_test() -> void:
	print("TEST_ELEVATOR_CABIN_OCCLUSION: START")
	var factory := TestFactoryScene.instantiate() as Node3D
	if factory == null:
		_fail("The Test Factory scene could not be instantiated.")
		return
	root.add_child(factory)
	await process_frame

	var elevator := factory.find_child("TestFactoryElevatorSystem", true, false) as Node3D
	if elevator == null or int(elevator.get_meta("elevator_count", -1)) != 1:
		_fail("The single east-side passenger elevator must be installed alongside the separate external staircase.")
		return
	var frame_visual := elevator.find_child("ElevatorShaftFramesAndLandingSurrounds", true, false) as MeshInstance3D
	if frame_visual == null or int(frame_visual.get_meta("horizontal_floor_band_count", -1)) != 0 or not bool(frame_visual.get_meta("stacked_floor_plate_visuals_removed", false)):
		_fail("The shaft must remain free of repeated horizontal graphite floor bands.")
		return

	# The elevator and staircase are now internal. The old access bays on both
	# short elevations must be filled by the building body, and their graphite
	# floor datums must run continuously across the former 4.8 m cut-out.
	var building_visual := factory.find_child("TestBuildingMesh", true, false) as MeshInstance3D
	if building_visual == null or building_visual.mesh == null or building_visual.mesh.get_surface_count() != 4:
		_fail("The combined building facade and room-facing perimeter shell mesh is required for the side-facade closure regression.")
		return
	if not is_zero_approx(float(building_visual.get_meta("short_facade_elevator_clear_width_metres", -1.0))):
		_fail("The short elevations must no longer reserve an exterior shaft opening.")
		return
	if int(building_visual.get_meta("short_facade_elevator_floor_band_segment_count", -1)) != 18 or int(building_visual.get_meta("short_facade_elevator_crown_segment_count", -1)) != 0:
		_fail("Ten-floor buildings must use one uninterrupted graphite floor-band run per short elevation and remain roofless.")
		return
	if not bool(building_visual.get_meta("side_facade_legacy_vertical_access_openings_removed", false)):
		_fail("The building facade must report that the obsolete exterior elevator and staircase openings have been removed.")
		return
	if int(building_visual.get_meta("long_facade_floor_band_run_count", -1)) != 18:
		_fail("The long elevations must retain all continuous graphite floor-band runs.")
		return

	# Check the actual body shell, not just metadata: both side elevations must
	# have opaque wall triangles below the former lift/stair door head height.
	var body_arrays: Array = building_visual.mesh.surface_get_arrays(0)
	var body_vertices: PackedVector3Array = body_arrays[Mesh.ARRAY_VERTEX]
	var body_indices: PackedInt32Array = body_arrays[Mesh.ARRAY_INDEX]
	var side_body_fill := {"west": false, "east": false}
	for triangle_start in range(0, body_indices.size(), 3):
		var a: Vector3 = body_vertices[body_indices[triangle_start]]
		var b: Vector3 = body_vertices[body_indices[triangle_start + 1]]
		var c: Vector3 = body_vertices[body_indices[triangle_start + 2]]
		var face_normal := (b - a).cross(c - a)
		if face_normal.length_squared() <= 0.000001:
			continue
		face_normal = face_normal.normalized()
		var center := (a + b + c) / 3.0
		if absf(face_normal.x) < 0.999 or absf(absf(center.x) - BUILDING_HALF_LENGTH) > 0.20 or absf(center.z) > 1.10 or center.y < 0.10 or center.y > 2.40:
			continue
		if center.x < 0.0:
			side_body_fill["west"] = true
		else:
			side_body_fill["east"] = true
	if not bool(side_body_fill["west"]) or not bool(side_body_fill["east"]):
		_fail("The actual building body must fill both former side-facade vertical-access door bays below the old doorway height.")
		return

	var graphite_arrays: Array = building_visual.mesh.surface_get_arrays(2)
	var graphite_vertices: PackedVector3Array = graphite_arrays[Mesh.ARRAY_VERTEX]
	if graphite_vertices.is_empty():
		_fail("The combined graphite facade surface must not be empty.")
		return
	var legacy_band_split_edge_detected := false
	var continuous_short_band_end_detected := false
	var long_facade_band_corner_preserved := false
	for vertex in graphite_vertices:
		var near_short_facade_band_depth := absf(absf(vertex.x) - SHORT_FACADE_GRAPHITE_X_CENTER) <= SHORT_FACADE_GRAPHITE_X_TOLERANCE
		var at_first_floor_band_edge := absf(vertex.y - (3.8 - 0.08 - 0.10)) < 0.001 or absf(vertex.y - (3.8 - 0.08 + 0.10)) < 0.001
		if near_short_facade_band_depth and at_first_floor_band_edge:
			if absf(absf(vertex.z) - LEGACY_FACADE_SHAFT_HALF_WIDTH) < 0.001:
				legacy_band_split_edge_detected = true
			if absf(absf(vertex.z) - (16.0 + 0.25)) < 0.001:
				continuous_short_band_end_detected = true
		var at_long_facade_band_edge := absf(absf(vertex.x) - (BUILDING_HALF_LENGTH + 0.25)) < 0.001 and absf(absf(vertex.z) - (16.0 + 0.18 + 0.23)) < 0.001
		if at_long_facade_band_edge and at_first_floor_band_edge:
			long_facade_band_corner_preserved = true
	if legacy_band_split_edge_detected:
		_fail("Short-elevation graphite bands still contain the old central elevator/staircase split.")
		return
	if not continuous_short_band_end_detected:
		_fail("Both short-elevation graphite bands must span the complete former shaft opening.")
		return
	if not long_facade_band_corner_preserved:
		_fail("The short-elevation closure change must not remove the continuous long-elevation facade bands.")
		return

	var cabin_bodies: Array[AnimatableBody3D] = []
	var left_return_shapes: Array[CollisionShape3D] = []
	var fixed_local_positions: Array[Vector3] = []
	for cabin_name in EXPECTED_CABIN_NAMES:
		var car := elevator.find_child(cabin_name, true, false) as AnimatableBody3D
		if car == null or not car.sync_to_physics or not bool(car.get_meta("is_moving_platform", false)):
			_fail("%s must remain a physics-synchronised moving passenger cabin." % cabin_name)
			return
		var cabin_visual := car.find_child("ElevatorCabinInterior", true, false) as MeshInstance3D
		if cabin_visual == null or cabin_visual.mesh == null or cabin_visual.mesh.get_surface_count() != 1:
			_fail("%s must keep one combined interior shell mesh." % cabin_name)
			return
		var cabin_material := cabin_visual.material_override as StandardMaterial3D
		if cabin_material == null or cabin_material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or cabin_material.cull_mode != BaseMaterial3D.CULL_DISABLED:
			_fail("%s portal blocking surfaces must be fully opaque and visible from inside the cabin." % cabin_name)
			return
		if int(cabin_visual.get_meta("front_portal_side_return_count", -1)) != 2 or int(cabin_visual.get_meta("front_portal_header_panel_count", -1)) != 1 or not is_equal_approx(float(cabin_visual.get_meta("front_portal_clear_opening_width_metres", 0.0)), DOOR_WIDTH):
			_fail("%s must have two fixed portal returns, a header and the original clear centre-door opening." % cabin_name)
			return

		var vertices := _get_mesh_vertices(cabin_visual.mesh)
		if vertices.is_empty():
			_fail("%s interior shell mesh is empty." % cabin_name)
			return
		var vertex_lookup: Dictionary = {}
		for vertex in vertices:
			vertex_lookup[_quantize_vertex(vertex)] = true

		var portal_x := 0.0
		var side_sign := -1.0 if cabin_name.ends_with("West") else 1.0
		portal_x = -side_sign * (CABIN_DEPTH * 0.5 - PORTAL_FRAME_DEPTH * 0.5)
		for return_side in [-1.0, 1.0]:
			var return_center := Vector3(portal_x, DOOR_HEIGHT * 0.5, return_side * SIDE_RETURN_CENTER_Z)
			if not _has_all_box_corners(vertex_lookup, return_center, Vector3(PORTAL_FRAME_DEPTH, DOOR_HEIGHT, SIDE_RETURN_WIDTH)):
				_fail("%s is missing a full-height opaque side return beside the sliding doors." % cabin_name)
				return
		var header_center := Vector3(portal_x, DOOR_HEIGHT + HEADER_HEIGHT * 0.5, 0.0)
		if not _has_all_box_corners(vertex_lookup, header_center, Vector3(PORTAL_FRAME_DEPTH, HEADER_HEIGHT, CABIN_WIDTH)):
			_fail("%s is missing the opaque header above the moving door opening." % cabin_name)
			return

		var left_return := car.find_child("CabinPortalSideReturnCollision_Left", true, false) as CollisionShape3D
		var right_return := car.find_child("CabinPortalSideReturnCollision_Right", true, false) as CollisionShape3D
		var header_collision := car.find_child("CabinPortalHeaderCollision", true, false) as CollisionShape3D
		if left_return == null or right_return == null or header_collision == null:
			_fail("%s fixed visual portal panels must have matching physical collision." % cabin_name)
			return
		if not _box_matches(left_return, Vector3(PORTAL_FRAME_DEPTH, DOOR_HEIGHT, SIDE_RETURN_WIDTH), Vector3(portal_x, DOOR_HEIGHT * 0.5, -SIDE_RETURN_CENTER_Z)) or not _box_matches(right_return, Vector3(PORTAL_FRAME_DEPTH, DOOR_HEIGHT, SIDE_RETURN_WIDTH), Vector3(portal_x, DOOR_HEIGHT * 0.5, SIDE_RETURN_CENTER_Z)):
			_fail("%s side-return colliders do not close the complete side reveals." % cabin_name)
			return
		if not _box_matches(header_collision, Vector3(PORTAL_FRAME_DEPTH, HEADER_HEIGHT, CABIN_WIDTH), header_center):
			_fail("%s header collider does not close the area above the door leaves." % cabin_name)
			return
		var door_left := car.find_child("CabinDoorLeafCollision_1", true, false) as CollisionShape3D
		var door_right := car.find_child("CabinDoorLeafCollision_2", true, false) as CollisionShape3D
		if door_left == null or door_right == null or door_left.disabled or door_right.disabled:
			_fail("%s must retain both active moving door-leaf colliders." % cabin_name)
			return
		if not (door_left.shape is BoxShape3D) or not (door_right.shape is BoxShape3D):
			_fail("%s moving door leaves must retain their original box colliders." % cabin_name)
			return
		if not is_equal_approx((door_left.shape as BoxShape3D).size.z, DOOR_WIDTH * 0.5) or not is_equal_approx((door_right.shape as BoxShape3D).size.z, DOOR_WIDTH * 0.5):
			_fail("%s clear centre-door opening dimensions have changed." % cabin_name)
			return

		cabin_bodies.append(car)
		left_return_shapes.append(left_return)
		fixed_local_positions.append(left_return.position)

	# Exercise the real physics-driven travel loop and ensure the new opaque
	# panels move with the cabin while retaining their fixed local alignment.
	var passenger_car := cabin_bodies[0]
	var initial_car_y := passenger_car.position.y
	var initial_return_global_position := left_return_shapes[0].global_position
	elevator.call("request_floor", 0, 1)
	var moving_state: Dictionary = elevator.call("get_elevator_state", 0)
	if not bool(moving_state.get("moving", false)):
		_fail("The east passenger cabin must begin travel after its doors are interlocked closed.")
		return
	for travel_frame in range(360):
		await physics_frame
	var after_travel_state: Dictionary = elevator.call("get_elevator_state", 0)
	var after_travel_car_position: Vector3 = after_travel_state.get("car_position", Vector3.ZERO)
	var travel_delta_y := after_travel_car_position.y - initial_car_y
	if not is_equal_approx(after_travel_car_position.y, 3.8) or travel_delta_y <= 3.79 or bool(after_travel_state.get("moving", true)) or str(after_travel_state.get("door_state", "")) != "open":
		_fail("The passenger cabin must complete its floor travel and open normally with the portal returns installed.")
		return
	var expected_return_global_position := initial_return_global_position + Vector3.UP * travel_delta_y
	if not left_return_shapes[0].global_position.is_equal_approx(expected_return_global_position):
		_fail("The fixed side-return occlusion panel must travel with the cabin without drifting.")
		return
	if not left_return_shapes[0].position.is_equal_approx(fixed_local_positions[0]):
		_fail("The fixed side-return occlusion panel must preserve its local alignment while the cabin travels.")
		return
	if not bool(passenger_car.get_meta("front_portal_opaque_occlusion", false)):
		_fail("The moving cabin must retain its opaque portal-occlusion policy.")
		return

	print("TEST_ELEVATOR_CABIN_OCCLUSION: PASS")
	quit(0)


func _get_mesh_vertices(mesh: ArrayMesh) -> PackedVector3Array:
	var combined := PackedVector3Array()
	for surface_index in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surface_index)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		combined.append_array(vertices)
	return combined


func _has_all_box_corners(vertex_lookup: Dictionary, center: Vector3, size: Vector3) -> bool:
	for x_sign in [-1.0, 1.0]:
		for y_sign in [-1.0, 1.0]:
			for z_sign in [-1.0, 1.0]:
				var corner := center + Vector3(x_sign * size.x * 0.5, y_sign * size.y * 0.5, z_sign * size.z * 0.5)
				if not vertex_lookup.has(_quantize_vertex(corner)):
					return false
	return true


func _quantize_vertex(vertex: Vector3) -> Vector3i:
	return Vector3i(roundi(vertex.x * 1000.0), roundi(vertex.y * 1000.0), roundi(vertex.z * 1000.0))


func _box_matches(shape_node: CollisionShape3D, expected_size: Vector3, expected_position: Vector3) -> bool:
	if not (shape_node.shape is BoxShape3D):
		return false
	var box := shape_node.shape as BoxShape3D
	return box.size.is_equal_approx(expected_size) and shape_node.position.is_equal_approx(expected_position)


func _fail(message: String) -> void:
	push_error("[ElevatorCabinOcclusion] " + message)
	print("TEST_ELEVATOR_CABIN_OCCLUSION: FAIL")
	quit(1)
