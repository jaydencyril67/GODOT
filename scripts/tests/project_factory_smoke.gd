extends SceneTree
# Confirm Project Factory still loads the final stage-aware, mobile-batched Standard Gate.
const FactoryScene: PackedScene = preload("res://scenes/project_factory.tscn")

func _initialize() -> void:
	call_deferred("_run_test")

func _run_test() -> void:
	var factory := FactoryScene.instantiate() as Node3D
	if factory == null:
		_fail("Project Factory scene could not instantiate.")
		return
	root.add_child(factory)
	var ready := false
	for _frame in range(360):
		if bool(factory.get_meta("project_factory_ready", false)):
			ready = true
			break
		await process_frame
	if not ready:
		_fail("Factory did not finish creating the clean ground, environment and controls.")
		return
	if str(factory.get_meta("project_factory_build_mode", "")) != "frame_budgeted_staged_loading" or int(factory.get_meta("project_factory_build_batches_completed", 0)) < 6:
		_fail("Project Factory must complete its staged, frame-budgeted startup sequence.")
		return
	if bool(factory.get_meta("project_factory_requires_account", true)) or not bool(factory.get_meta("project_factory_campus_grass_material_applied", false)):
		_fail("Factory authentication or campus grass setup is incorrect.")
		return
	if not bool(factory.get_meta("project_factory_has_campus_joystick", false)) or not bool(factory.get_meta("project_factory_has_run_jump_bend", false)):
		_fail("Campus character controls are incomplete.")
		return
	if not bool(factory.get_meta("project_factory_studio_geometry_removed", false)) or not bool(factory.get_meta("project_factory_world_labels_removed", false)):
		_fail("Project Factory must remain free of the removed studio structures and world-space labels.")
		return
	if factory.get_node_or_null("Campus_Matched_Natural_Grass_Ground") == null:
		_fail("The campus-matched grass ground must remain.")
		return
	var gate := factory.get_node_or_null("Standard_Gate_Leaf") as Node3D
	var gate_model := gate.get_node_or_null("GateModel_standard") as Node3D if gate != null else null
	if gate == null or gate.scene_file_path != "res://scenes/gates/standard_gate_baked.tscn":
		_fail("Project Factory must instantiate the single authoritative authored Standard Gate scene directly.")
		return
	if bool(gate.get_meta("gate_runtime_generation", true)) or gate_model == null or bool(gate_model.get_meta("gate_runtime_generation", true)):
		_fail("Project Factory Standard Gate must remain a static authored scene without runtime geometry generation.")
		return
	if (
		gate.get_node_or_null("GateLeafCollision_Left") == null
		or gate.get_node_or_null("GateLeafCollision_Right") == null
		or gate.get_node_or_null("GateInteractionFront") == null
		or gate.get_node_or_null("GateInteractionRear") == null
	):
		_fail("The directly loaded authored Standard Gate must retain both hinge-following leaf colliders and both interaction targets.")
		return
	if gate == null or gate_model == null or not bool(gate.get_meta("gate_ready", false)) or int(gate.get_meta("gate_leaf_count", 0)) != 2:
		_fail("The campus-matched double-leaf Standard gate must be placed in the Project Factory.")
		return
	if str(gate.get_meta("gate_build_mode", "")) != "authored_static_geometry" or str(gate.get_meta("gate_build_stage", "")) != "complete" or int(gate.get_meta("gate_build_batches_completed", 0)) < 5:
		_fail("The directly loaded authored gate scene must be complete and must not depend on runtime geometry generation.")
		return
	for leaf_path in ["GateModel_standard/GateLeafPivot_Left/Standard_Gate_Leaf", "GateModel_standard/GateLeafPivot_Right/Standard_Gate_Leaf"]:
		var leaf := gate.get_node_or_null(leaf_path) as Node3D
		if leaf == null or not bool(leaf.get_meta("gate_ready", false)) or int(leaf.get_meta("gate_build_stages_completed", 0)) < 16:
			_fail("Each gate leaf must finish every staged geometry group before the factory reports ready.")
			return
	var left_pivot := gate_model.get_node("GateLeafPivot_Left") as Node3D
	var right_pivot := gate_model.get_node("GateLeafPivot_Right") as Node3D
	var left_leaf := left_pivot.get_node("Standard_Gate_Leaf") as Node3D
	var right_leaf := right_pivot.get_node("Standard_Gate_Leaf") as Node3D
	if not is_zero_approx(left_pivot.rotation.y) or not is_zero_approx(right_pivot.rotation.y):
		_fail("Both gate leaves must keep the same front/rear orientation; the right leaf must not be flipped 180 degrees.")
		return
	if left_leaf.scale.x <= 0.0 or right_leaf.scale.x >= 0.0:
		_fail("The gate leaves must be mirrored horizontally so both front faces point toward the same side.")
		return
	if not bool(gate.get_meta("gate_geometry_only", false)) or bool(gate.get_meta("gate_textures_used", true)):
		_fail("The Standard gate must use untextured geometry only.")
		return
	if int(gate.get_meta("gate_texture_count", -1)) != 0 or not bool(gate.get_meta("gate_geometry_beveled_edges", false)):
		_fail("The Standard gate must use zero textures and real beveled structural geometry.")
		return
	if not bool(gate.get_meta("gate_double_leaf", false)) or not bool(gate.get_meta("gate_has_support_posts", false)):
		_fail("The Project Factory Standard gate must contain two independently hinged leaves and no duplicate support posts.")
	if not is_equal_approx(float(gate.get_meta("gate_total_opening_width_metres", 0.0)), 6.70) or not is_equal_approx(float(gate.get_meta("gate_leaf_width_metres", 0.0)), 3.35) or not is_equal_approx(float(gate.get_meta("gate_leaf_height_metres", 0.0)), 2.10):
		_fail("Project Factory gate dimensions must match the campus standard gate.")
	if gate_model.get_node_or_null("GateLeafPivot_Left/Standard_Gate_Leaf") == null or gate_model.get_node_or_null("GateLeafPivot_Right/Standard_Gate_Leaf") == null:
		_fail("Both campus-matched swing leaves must be present.")
		return
	if int(gate.get_meta("gate_picket_count", 0)) != 72 or int(gate.get_meta("gate_geometry_component_count", 0)) < 80:
		_fail("The Standard gate geometry is missing its maximum-detail pickets or fabricated components.")
		return
	if str(gate.get_meta("gate_structural_detail_level", "")) != "maximum_untextured_fabrication":
		_fail("The Standard gate must retain its maximum-detail, untextured fabrication geometry profile.")
		return
	if int(gate.get_meta("gate_picket_joint_count", 0)) != 216 or int(gate.get_meta("gate_picket_fastener_count", 0)) < 432:
		_fail("The Standard gate must have mechanically detailed picket-to-rail joints across all three rails on both faces.")
		return
	if int(gate.get_meta("gate_cross_rail_count", 0)) != 3 or int(gate.get_meta("gate_rear_x_brace_count", 0)) != 2:
		_fail("The Standard gate must retain its three-level rail structure and opposing rear X-braces.")
		return
	if gate.find_child("Gate_Centre_Tie_Rail_Core", true, false) == null or gate.find_child("Gate_Secondary_Rear_Diagonal_Structural_Brace", true, false) == null or gate.find_child("Gate_Rear_X_Brace_Crossing_Plate", true, false) == null:
		_fail("The reinforced centre rail and layered rear X-brace assembly must be present.")
		return
	if int(gate.get_meta("gate_geometry_batch_count", 0)) < 10 or gate.find_children("*", "MultiMeshInstance3D", true, false).size() < 10:
		_fail("Repeated gate hardware must use the required optimized mesh batches.")
		return
	# Traverse the live node tree explicitly. This also records runtime-created
	# descendants that may not be returned by scene-ownership-filtered queries.
	var gate_descendants: Array[Node] = []
	_collect_gate_descendants(gate, gate_descendants)
	var support_pier_mesh_count := 0
	var support_pier_collision_count := 0
	var pier_diagnostics: Array[String] = []
	for descendant in gate_descendants:
		if descendant is MeshInstance3D:
			var mesh_instance := descendant as MeshInstance3D
			# Identify the two authored support-pier components by their stable
			# node names. Vertex-colour baking changes BoxMesh into ArrayMesh, so
			# the smoke test must not depend on the source resource class.
			var is_support_pier := (
				mesh_instance.name == "Gate_Support_Pier_Left"
				or mesh_instance.name == "Gate_Support_Pier_Right"
			)
			if is_support_pier:
				var baked_dimensions := mesh_instance.mesh.get_aabb().size if mesh_instance.mesh != null else Vector3.ZERO
				var valid_pier := (
					mesh_instance.mesh != null
					and baked_dimensions.is_equal_approx(Vector3(0.54, 2.12, 0.62))
					and is_equal_approx(mesh_instance.position.y, 1.42)
					and is_equal_approx(absf(mesh_instance.position.x), 3.70)
				)
				if valid_pier:
					support_pier_mesh_count += 1
				pier_diagnostics.append("MESH path=%s local=%s global=%s visible=%s valid=%s mesh=%s size=%s" % [
					str(gate.get_path_to(mesh_instance)), str(mesh_instance.position),
					str(mesh_instance.global_position), str(mesh_instance.visible), str(valid_pier),
					str(mesh_instance.mesh.get_class() if mesh_instance.mesh != null else "NULL"),
					str(baked_dimensions)
				])
		if descendant is StaticBody3D:
			var pier_body := descendant as StaticBody3D
			var is_support_pier_collision := false
			for body_child in pier_body.get_children():
				if body_child is CollisionShape3D:
					var candidate_shape := body_child as CollisionShape3D
					if candidate_shape.shape is BoxShape3D:
						is_support_pier_collision = (
							(candidate_shape.shape as BoxShape3D).size.is_equal_approx(Vector3(0.60, 2.65, 0.68))
							and is_equal_approx(absf(pier_body.position.x), 3.70)
						)
			if not is_support_pier_collision:
				continue
			support_pier_collision_count += 1
			var shape_details := "NO_COLLISION_SHAPE"
			for body_child in pier_body.get_children():
				if body_child is CollisionShape3D:
					var collision_shape := body_child as CollisionShape3D
					shape_details = "%s disabled=%s" % [
						str(collision_shape.shape.get_class() if collision_shape.shape != null else "NULL"),
						str(collision_shape.disabled)
					]
					if collision_shape.shape is BoxShape3D:
						shape_details += " size=%s" % str((collision_shape.shape as BoxShape3D).size)
			pier_diagnostics.append("BODY path=%s local=%s global=%s collision=%s" % [
				str(gate.get_path_to(pier_body)), str(pier_body.position),
				str(pier_body.global_position), shape_details
				])
	print("[Project Factory Smoke][Gate Diagnostics] stage=%s structural_meta=%d declared_piers=%d descendant_nodes=%d mesh_count=%d collision_count=%d" % [
		str(gate.get_meta("gate_build_stage", "missing")),
		int(gate.get_meta("gate_support_pier_structural_mesh_count", 0)),
		int(gate.get_meta("gate_support_pier_count", 0)),
		gate_descendants.size(), support_pier_mesh_count, support_pier_collision_count
	])
	for diagnostic in pier_diagnostics:
		print("[Project Factory Smoke][Gate Diagnostics] " + diagnostic)
	if support_pier_mesh_count != 2 or support_pier_collision_count != 2:
		_fail("The Project Factory gate must include two support piers and collisions. Meshes=%d Collisions=%d StructuralMeta=%d DeclaredPiers=%d Descendants=%d" % [
			support_pier_mesh_count, support_pier_collision_count,
			int(gate.get_meta("gate_support_pier_structural_mesh_count", 0)),
			int(gate.get_meta("gate_support_pier_count", 0)), gate_descendants.size()
		])
		return
	if int(gate.get_meta("gate_support_pier_detail_instance_count", 0)) < 40 or int(gate.get_meta("gate_support_pier_detail_batch_count", 0)) <= 0:
		_fail("Both support piers must retain their detailed relief pieces in optimized MultiMesh batches.")
		return
	if gate.find_children("*", "MultiMeshInstance3D", true, false).size() < 10:
		_fail("Batched pier relief must remain present alongside the gate's repeated hardware batches.")
		return
	if str(gate.get_meta("gate_support_pier_detail_level", "")) != "high_structural_masonry_relief" or int(gate.get_meta("gate_support_pier_count", 0)) != 2 or int(gate.get_meta("gate_support_pier_structural_mesh_count", 0)) < 10:
		_fail("Detailed support pier structural geometry or metadata is incomplete.")
		return
	if not bool(gate.get_meta("gate_vertex_colour_triangle_counts_preserved", false)):
		_fail("Vertex-colour baking must preserve the original triangle count without subdivision.")
		return
	if not bool(gate.get_meta("gate_vertex_colour_multimesh_batches_preserved", false)) or int(gate.get_meta("gate_shadow_casters_disabled", 0)) <= int(gate.get_meta("gate_shadow_casters_retained", 0)):
		_fail("Repeated components must remain batched and decorative shadow casters must be reduced.")
		return
	if not bool(gate.get_meta("gate_vertex_colours_enabled", false)) or bool(gate.get_meta("gate_vertex_colour_textures_used", true)) or int(gate.get_meta("gate_vertex_colour_mesh_count", 0)) < 40 or int(gate.get_meta("gate_vertex_colour_vertex_count", 0)) < 1000:
		_fail("The full double-leaf gate and support piers must use baked vertex colours without image textures.")
		return
	if str(gate.get_meta("gate_vertex_colour_style", "")) != "smooth_multi_stop_same_hue_material_gradients" or int(gate.get_meta("gate_vertex_colour_gradient_stop_count", 0)) < 7 or float(gate.get_meta("gate_vertex_colour_gradient_factor_min", 1.0)) > 0.64 or float(gate.get_meta("gate_vertex_colour_gradient_factor_max", 1.0)) < 1.18:
		_fail("The gate must use smooth multi-stop gradients within each existing gold and black material family.")
		return
	if str(gate.get_meta("gate_vertex_colour_gradient_axis_mode", "")) != "longest_surface_axis_with_face_orientation_response":
		_fail("The gate's same-colour gradients must follow each surface's geometry and face orientation.")
		return
	if factory.find_children("*", "MeshInstance3D", true, false).size() < 50:
		_fail("The Standard gate must contribute its detailed 3D mesh components.")
		return
	if not bool(factory.get_meta("project_factory_standard_gate_present", false)) or not bool(factory.get_meta("project_factory_standard_gate_has_support_posts", false)) or int(factory.get_meta("project_factory_standard_gate_leaf_count", 0)) != 2:
		_fail("Project Factory gate placement metadata is incorrect.")
		return
	if factory.find_children("*", "Label3D", true, false).size() != 0:
		_fail("World-space factory labels must be removed.")
		return
	for obsolete_name in ["Studio_Canopy_Roof", "Project_Factory_Welcome_Sign", "FactoryTitle", "Project_Bay_01_Title", "Bench_01_Top_-2.2"]:
		if factory.find_child(obsolete_name, true, false) != null:
			_fail("Obsolete Project Factory scenery or label remains: " + obsolete_name)
			return
	var player := factory.get_node_or_null("PlayerCharacter") as CharacterBody3D
	var camera := factory.get_node_or_null("PlayerCamera") as Camera3D
	if player == null or camera == null or not camera.current or player.physics_interpolation_mode != Node.PHYSICS_INTERPOLATION_MODE_ON:
		_fail("First-person player or camera setup is invalid.")
		return
	for name in ["MovementJoystick", "SprintButton", "JumpButton", "BendButton", "BackButton"]:
		if factory.find_child(name, true, false) == null:
			_fail("Missing required control: " + name)
			return
	var world := factory.get_node_or_null("Campus_Matched_World_Environment") as WorldEnvironment
	if world == null or world.environment == null or not world.environment.fog_enabled:
		_fail("Campus environment is missing.")
		return
	var main_script := FileAccess.get_file_as_string("res://scripts/digitalworld_game.gd")
	if not main_script.contains("PROJECT_FACTORY_SCENE_PATH") or not main_script.contains("_open_project_factory") or not main_script.contains("PROJECT FACTORY"):
		_fail("Landing page access is missing.")
		return
	print("PROJECT_FACTORY_SMOKE_TEST: PASS")
	factory.queue_free()
	await process_frame
	quit(0)

func _fail(message: String) -> void:
	push_error("[Project Factory Smoke] " + message)
	quit(1)

func _collect_gate_descendants(parent: Node, output: Array[Node]) -> void:
	for child in parent.get_children():
		output.append(child)
		_collect_gate_descendants(child, output)
