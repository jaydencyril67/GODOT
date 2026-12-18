extends SceneTree
## Bakes the live Standard Gate assembly into a script-free authored scene.
## This is an isolated CI operation: it never changes production scene references.

const GateAssemblyScript = preload("res://scripts/world/standard_gate_assembly.gd")
const OUTPUT_PATH := "res://scenes/gates/standard_gate_baked.tscn"
const LEAF_WIDTH := 3.35
const LEAF_HEIGHT := 2.10

func _initialize() -> void:
	call_deferred("_run_bake")

func _run_bake() -> void:
	print("[STANDARD_GATE_BAKE] Starting Godot 4.8 runtime geometry bake.")
	var gate_body := StaticBody3D.new()
	gate_body.name = "AuthoredStandardGate"
	gate_body.collision_layer = 1
	gate_body.collision_mask = 1
	gate_body.set_meta("gate_scene_design", "standard")
	gate_body.set_meta("gate_asset_geometry", "baked_from_project_factory_standard_gate_assembly")
	gate_body.set_meta("gate_bake_source", "scripts/world/standard_gate_assembly.gd")
	gate_body.set_meta("gate_bake_version", 1)
	root.add_child(gate_body)

	var assembly := GateAssemblyScript.new() as Node3D
	if assembly == null:
		_fail("Could not instantiate the existing Standard Gate assembly.")
		return
	assembly.name = "GateModel_standard"
	gate_body.add_child(assembly)
	print("[STANDARD_GATE_BAKE] Waiting for all staged leaves, piers, vertex colours and shadow optimization.")
	await assembly.build_completed
	if not bool(assembly.get_meta("gate_ready", false)):
		_fail("The source assembly emitted completion without gate_ready=true.")
		return
	assembly.name = "GateModel_standard"

	# The source assembly owns the visible geometry and pier bodies. The two
	# moving-leaf colliders and interaction targets are authored at the gate root
	# because the campus gate manager requires this exact hierarchy.
	_add_leaf_collision(gate_body, "GateLeafCollision_Left", Vector3(-LEAF_WIDTH * 0.5, 1.12, 0.0))
	_add_leaf_collision(gate_body, "GateLeafCollision_Right", Vector3(LEAF_WIDTH * 0.5, 1.12, 0.0))
	_add_interaction(gate_body, "GateInteractionFront", Vector3(0.0, 1.32, 0.34))
	_add_interaction(gate_body, "GateInteractionRear", Vector3(0.0, 1.32, -0.34))

	var left_pivot := assembly.get_node_or_null("GateLeafPivot_Left") as Node3D
	var right_pivot := assembly.get_node_or_null("GateLeafPivot_Right") as Node3D
	if left_pivot == null or right_pivot == null:
		_fail("The generated assembly does not contain both required hinge pivots.")
		return
	if assembly.get_node_or_null("Gate_Pier_Collision_Left") == null or assembly.get_node_or_null("Gate_Pier_Collision_Right") == null:
		_fail("The generated assembly is missing one or both support-pier collision bodies.")
		return

	# The source leaf generator embeds a StaticBody3D inside each moving leaf.
	# Campus already owns one root-level collider per hinge and updates those
	# transforms from the matching pivot. Keeping both sets would double every
	# leaf's collision volume, so remove only the two embedded duplicate bodies.
	var embedded_leaf_collision_count := _remove_embedded_leaf_collisions(assembly)
	if embedded_leaf_collision_count != 2:
		_fail("Expected exactly two embedded source leaf colliders to remove; found %d." % embedded_leaf_collision_count)
		return
	for side in ["Left", "Right"]:
		var pivot := assembly.get_node("GateLeafPivot_" + side) as Node3D
		var collision := gate_body.get_node("GateLeafCollision_" + side) as CollisionShape3D
		var centre_offset := Vector3(1.675 if side == "Left" else -1.675, 1.12, 0.0)
		collision.transform = assembly.transform * pivot.transform * Transform3D(Basis.IDENTITY, centre_offset)
		if collision.get_parent() != gate_body or collision.shape == null:
			_fail("Campus leaf collider is not a valid direct child of the gate root: " + side)
			return

	# Geometry is now complete and static. Strip generator scripts so loading the
	# saved scene cannot regenerate duplicate geometry at runtime.
	_strip_generation_scripts(assembly)
	_set_owner_recursive(gate_body, gate_body)

	var mesh_stats := _collect_mesh_stats(assembly)
	var source_triangles_before := int(assembly.get_meta("gate_vertex_colour_triangle_count_before", -1))
	var source_triangles_after := int(assembly.get_meta("gate_vertex_colour_triangle_count_after", -1))
	if source_triangles_before < 0 or source_triangles_before != source_triangles_after:
		_fail("Vertex-colour baking did not preserve the source triangle count.")
		return
	if mesh_stats.mesh_count < 20 or mesh_stats.vertex_colour_mesh_count < 1:
		_fail("The baked geometry is missing expected detailed meshes or vertex-colour data.")
		return
	if mesh_stats.multimesh_count < 1:
		_fail("The baked gate lost its repeated-detail MultiMesh batches.")
		return

	var packed := PackedScene.new()
	var pack_error := packed.pack(gate_body)
	if pack_error != OK:
		_fail("PackedScene.pack failed with error code %d." % pack_error)
		return
	var save_error := ResourceSaver.save(packed, OUTPUT_PATH)
	if save_error != OK:
		_fail("ResourceSaver.save failed with error code %d." % save_error)
		return
	print("[STANDARD_GATE_BAKE] Saved temporary scene: %s" % OUTPUT_PATH)

	# Reload from disk to verify serialization, not merely the in-memory tree.
	var reloaded := ResourceLoader.load(OUTPUT_PATH, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if reloaded == null:
		_fail("The saved TSCN could not be reloaded.")
		return
	var probe := reloaded.instantiate() as StaticBody3D
	if probe == null:
		_fail("The reloaded TSCN did not instantiate as StaticBody3D.")
		return
	var probe_model := probe.get_node_or_null("GateModel_standard") as Node3D
	if probe_model == null:
		_fail("Reloaded scene is missing GateModel_standard.")
		return
	if probe_model.get_node_or_null("GateLeafPivot_Left") == null or probe_model.get_node_or_null("GateLeafPivot_Right") == null:
		_fail("Reloaded scene lost one or both hinge pivots.")
		return
	if probe.get_node_or_null("GateLeafCollision_Left") == null or probe.get_node_or_null("GateLeafCollision_Right") == null:
		_fail("Reloaded scene lost the campus-required direct leaf colliders.")
		return
	if probe.get_node_or_null("GateInteractionFront") == null or probe.get_node_or_null("GateInteractionRear") == null:
		_fail("Reloaded scene lost one or both interaction targets.")
		return
	if _count_named_nodes(probe_model, "Gate_Leaf_Collision") != 0:
		_fail("Reloaded scene contains duplicate leaf colliders inside the moving pivots.")
		return
	for side in ["Left", "Right"]:
		var pivot := probe_model.get_node("GateLeafPivot_" + side) as Node3D
		var collision := probe.get_node("GateLeafCollision_" + side) as CollisionShape3D
		if collision.get_parent() != probe or collision.shape == null:
			_fail("Reloaded campus leaf collider is not attached directly to the gate root: " + side)
			return
		var expected_centre := probe_model.transform * pivot.transform * Transform3D(Basis.IDENTITY, Vector3(1.675 if side == "Left" else -1.675, 1.12, 0.0))
		if not collision.transform.is_equal_approx(expected_centre):
			_fail("Reloaded leaf collider does not align with its hinge pivot: " + side)
			return
	if probe_model.find_children("*", "MultiMeshInstance3D", true, false).size() < 1:
		_fail("Reloaded scene lost its MultiMesh batches.")
		return
	if _count_vertex_colour_meshes(probe_model) < 1:
		_fail("Reloaded scene lost its vertex-colour mesh arrays.")
		return
	if _count_scripted_nodes(probe_model) > 0:
		_fail("Reloaded baked geometry still contains runtime generator scripts.")
		return

	var report := {
		"leaf_count": 2,
		"leaf_width_metres": LEAF_WIDTH,
		"leaf_height_metres": LEAF_HEIGHT,
		"opening_width_metres": LEAF_WIDTH * 2.0,
		"mesh_instance_count": mesh_stats.mesh_count,
		"multimesh_instance_count": mesh_stats.multimesh_count,
		"vertex_colour_mesh_count": mesh_stats.vertex_colour_mesh_count,
		"triangle_count_before_vertex_colours": source_triangles_before,
		"triangle_count_after_vertex_colours": source_triangles_after,
		"support_pier_collision_count": 2,
		"leaf_collision_count": 2,
		"embedded_duplicate_leaf_collision_bodies_removed": embedded_leaf_collision_count,
		"interaction_target_count": 2,
		"runtime_generator_script_count": 0,
		"scene_reload_validation": "PASS"
	}
	var report_file := FileAccess.open("user://standard_gate_bake_report.json", FileAccess.WRITE)
	if report_file != null:
		report_file.store_string(JSON.stringify(report, "\t"))
		report_file.close()
	print("[STANDARD_GATE_BAKE_REPORT] %s" % JSON.stringify(report))
	probe.free()
	gate_body.queue_free()
	print("STANDARD_GATE_BAKE_VALIDATION: PASS")
	quit(0)

func _remove_embedded_leaf_collisions(node: Node) -> int:
	var removed := 0
	for child in node.get_children():
		if child is StaticBody3D and child.name == "Gate_Leaf_Collision":
			child.free()
			removed += 1
		else:
			removed += _remove_embedded_leaf_collisions(child)
	return removed

func _count_named_nodes(node: Node, target_name: String) -> int:
	var count := 1 if node.name == target_name else 0
	for child in node.get_children():
		count += _count_named_nodes(child, target_name)
	return count

func _add_leaf_collision(parent: StaticBody3D, node_name: String, position_value: Vector3) -> void:
	var collision := CollisionShape3D.new()
	collision.name = node_name
	var shape := BoxShape3D.new()
	shape.size = Vector3(LEAF_WIDTH, LEAF_HEIGHT, 0.24)
	collision.shape = shape
	collision.position = position_value
	parent.add_child(collision)

func _add_interaction(parent: StaticBody3D, node_name: String, position_value: Vector3) -> void:
	var area := Area3D.new()
	area.name = node_name
	area.position = position_value
	area.collision_layer = 8
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("interaction_type", "owned_plot_gate")
	area.set_meta("interaction_action", "Close")
	area.set_meta("interaction_target_profile", "two_sided_camera_aimed_gate_aperture")
	var hit := CollisionShape3D.new()
	hit.name = "GateInteractionHitShape"
	var shape := BoxShape3D.new()
	shape.size = Vector3(7.05, 2.64, 0.38)
	hit.shape = shape
	area.add_child(hit)
	parent.add_child(area)

func _strip_generation_scripts(node: Node) -> void:
	for child in node.get_children():
		_strip_generation_scripts(child)
	if node.get_script() != null:
		node.set_script(null)

func _set_owner_recursive(node: Node, scene_owner: Node) -> void:
	for child in node.get_children():
		child.owner = scene_owner
		_set_owner_recursive(child, scene_owner)

func _collect_mesh_stats(node: Node) -> Dictionary:
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	var multimeshes := node.find_children("*", "MultiMeshInstance3D", true, false)
	return {
		"mesh_count": meshes.size(),
		"multimesh_count": multimeshes.size(),
		"vertex_colour_mesh_count": _count_vertex_colour_meshes(node)
	}

func _count_vertex_colour_meshes(node: Node) -> int:
	var count := 0
	for value in node.find_children("*", "MeshInstance3D", true, false):
		var instance := value as MeshInstance3D
		if instance.mesh == null:
			continue
		for surface_index in range(instance.mesh.get_surface_count()):
			var arrays := instance.mesh.surface_get_arrays(surface_index)
			if arrays.size() > Mesh.ARRAY_COLOR and arrays[Mesh.ARRAY_COLOR] is PackedColorArray:
				if not (arrays[Mesh.ARRAY_COLOR] as PackedColorArray).is_empty():
					count += 1
					break
	for value in node.find_children("*", "MultiMeshInstance3D", true, false):
		var instance := value as MultiMeshInstance3D
		if instance.multimesh == null or instance.multimesh.mesh == null:
			continue
		for surface_index in range(instance.multimesh.mesh.get_surface_count()):
			var arrays := instance.multimesh.mesh.surface_get_arrays(surface_index)
			if arrays.size() > Mesh.ARRAY_COLOR and arrays[Mesh.ARRAY_COLOR] is PackedColorArray:
				if not (arrays[Mesh.ARRAY_COLOR] as PackedColorArray).is_empty():
					count += 1
					break
	return count

func _count_scripted_nodes(node: Node) -> int:
	var count := 1 if node.get_script() != null else 0
	for child in node.get_children():
		count += _count_scripted_nodes(child)
	return count

func _fail(message: String) -> void:
	push_error("[STANDARD_GATE_BAKE] " + message)
	print("STANDARD_GATE_BAKE_VALIDATION: FAIL")
	quit(1)
