extends SceneTree
# Confirm Project Factory loads its environment and controls with no legacy gate.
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
	var gate := factory.get_node_or_null("Standard_Gate_Preview") as StaticBody3D
	var gate_model := gate.get_node_or_null("GateModel_standard") as Node3D if gate != null else null
	if gate == null or gate.scene_file_path != "res://scenes/gates/standard_gate.tscn" or gate_model == null:
		_fail("Project Factory must instantiate the new Standard Gate authored scene directly.")
		return
	if gate.get_script() == null or not gate.has_method("configure_gate_operation") or gate_model.get_script() != null or bool(gate.get_meta("gate_runtime_generation", true)):
		_fail("The authored Standard Gate must use its dedicated operation controller without runtime geometry generation.")
		return
	if int(gate.get_meta("gate_leaf_count", 0)) != 2 or not is_equal_approx(float(gate.get_meta("gate_total_opening_width_metres", 0.0)), 6.70) or not is_equal_approx(float(gate.get_meta("gate_leaf_width_metres", 0.0)), 3.35) or not is_equal_approx(float(gate.get_meta("gate_leaf_height_metres", 0.0)), 2.10):
		_fail("The new Standard Gate dimensions must match the Campus 6.70 m opening and two 3.35 m by 2.10 m leaves.")
		return
	if bool(gate.get_meta("gate_white_geometry_only", true)) or not bool(gate.get_meta("gate_metallic_grey_finish", false)) or not bool(gate.get_meta("gate_textures_used", false)) or int(gate.get_meta("gate_textured_surface_count", 0)) <= 0 or bool(factory.get_meta("project_factory_standard_gate_white_geometry_only", true)) or not bool(factory.get_meta("project_factory_standard_gate_metallic_grey_finish", false)):
		_fail("The new Standard Gate must use its authored, textureless layered metallic-grey finish.")
		return
	var left_pivot := gate_model.get_node_or_null("GateLeafPivot_Left") as Node3D
	var right_pivot := gate_model.get_node_or_null("GateLeafPivot_Right") as Node3D
	var left_leaf := gate_model.get_node_or_null("GateLeafPivot_Left/Standard_Gate_Leaf") as Node3D
	var right_leaf := gate_model.get_node_or_null("GateLeafPivot_Right/Standard_Gate_Leaf") as Node3D
	if left_pivot == null or right_pivot == null or left_leaf == null or right_leaf == null or left_leaf.scale.x <= 0.0 or right_leaf.scale.x >= 0.0:
		_fail("The Standard Gate must have two independently hinged, mirrored leaves.")
		return
	if not is_equal_approx(left_pivot.position.x, -3.35) or not is_equal_approx(right_pivot.position.x, 3.35):
		_fail("The Standard Gate hinge pivots must align to the 6.70 m opening edges.")
		return
	var left_rods := left_leaf.get_node_or_null("Left_Vertical_Rods_Batch") as MultiMeshInstance3D
	var right_rods := right_leaf.get_node_or_null("Right_Vertical_Rods_Batch") as MultiMeshInstance3D
	var left_collars := left_leaf.get_node_or_null("Left_Rod_Collars_Batch") as MultiMeshInstance3D
	var right_collars := right_leaf.get_node_or_null("Right_Rod_Collars_Batch") as MultiMeshInstance3D
	var left_finials := left_leaf.get_node_or_null("Left_Rod_Finials_Batch") as MultiMeshInstance3D
	var right_finials := right_leaf.get_node_or_null("Right_Rod_Finials_Batch") as MultiMeshInstance3D
	var left_x_braces := left_leaf.get_node_or_null("Left_X_Cross_Braces_Batch") as MultiMeshInstance3D
	var right_x_braces := right_leaf.get_node_or_null("Right_X_Cross_Braces_Batch") as MultiMeshInstance3D
	var left_rosettes := left_leaf.get_node_or_null("Left_X_Cross_Centre_Rosettes_Batch") as MultiMeshInstance3D
	var right_rosettes := right_leaf.get_node_or_null("Right_X_Cross_Centre_Rosettes_Batch") as MultiMeshInstance3D
	var left_bolts := left_leaf.get_node_or_null("Left_Hinge_Bolt_Heads_Batch") as MultiMeshInstance3D
	var right_bolts := right_leaf.get_node_or_null("Right_Hinge_Bolt_Heads_Batch") as MultiMeshInstance3D
	if left_rods == null or right_rods == null or left_collars == null or right_collars == null or left_finials == null or right_finials == null or left_x_braces == null or right_x_braces == null or left_rosettes == null or right_rosettes == null or left_bolts == null or right_bolts == null:
		_fail("The Standard Gate is missing its vertical rod, X-brace, finial, collar, rosette or hinge-hardware mesh batches.")
		return
	if left_rods.multimesh == null or right_rods.multimesh == null or left_rods.multimesh.instance_count != 36 or right_rods.multimesh.instance_count != 36:
		_fail("Each Standard Gate leaf must visibly carry 36 vertical rods.")
		return
	if left_collars.multimesh == null or left_collars.multimesh.instance_count != 72 or right_collars.multimesh == null or right_collars.multimesh.instance_count != 72 or left_finials.multimesh == null or left_finials.multimesh.instance_count != 36 or right_finials.multimesh == null or right_finials.multimesh.instance_count != 36:
		_fail("Each leaf's repeated rod collars and finials must be present in optimized batches.")
		return
	if left_x_braces.multimesh == null or left_x_braces.multimesh.instance_count != 4 or right_x_braces.multimesh == null or right_x_braces.multimesh.instance_count != 4 or left_rosettes.multimesh == null or left_rosettes.multimesh.instance_count != 2 or right_rosettes.multimesh == null or right_rosettes.multimesh.instance_count != 2:
		_fail("Each leaf must have a complete X of crossed rods on both faces, with central crossing plates.")
		return
	if left_bolts.multimesh == null or left_bolts.multimesh.instance_count != 24 or right_bolts.multimesh == null or right_bolts.multimesh.instance_count != 24 or left_rods.multimesh != right_rods.multimesh:
		_fail("Repeated gate hardware must be batched and the identical rod mesh resources must be reused by both leaves.")
		return
	if left_rods.multimesh.mesh == null or left_collars.multimesh.mesh != left_rods.multimesh.mesh or left_x_braces.multimesh.mesh != left_rods.multimesh.mesh:
		_fail("Vertical rods, collars and structural X-braces must share the precision rounded-tube profile mesh.")
		return
	var rounded_rod_mesh := left_rods.multimesh.mesh as CylinderMesh
	if rounded_rod_mesh == null or rounded_rod_mesh.radial_segments < 12 or not bool(gate.get_meta("gate_rounded_rod_profile", false)):
		_fail("The 36 pickets per leaf must use a genuinely rounded, sufficiently detailed cylindrical profile.")
		return
	if rounded_rod_mesh.radial_segments < 32:
		_fail("The Standard Gate round-tube profile must use a smooth, high-resolution cylindrical surface.")
		return
	for side in ["Left", "Right"]:
		var leaf_path: String = "GateLeafPivot_" + side + "/Standard_Gate_Leaf"
		var leaf_node := gate_model.get_node_or_null(leaf_path) as Node3D
		var top_rail := gate_model.get_node_or_null(leaf_path + "/" + side + "_Top_Rail") as MeshInstance3D
		var bottom_rail := gate_model.get_node_or_null(leaf_path + "/" + side + "_Bottom_Rail") as MeshInstance3D
		var hinge_stile := gate_model.get_node_or_null(leaf_path + "/" + side + "_Hinge_Side_Stile") as MeshInstance3D
		var meeting_stile := gate_model.get_node_or_null(leaf_path + "/" + side + "_Meeting_Side_Stile") as MeshInstance3D
		if leaf_node == null or top_rail == null or bottom_rail == null or hinge_stile == null or meeting_stile == null:
			_fail("The " + side + " leaf is missing its existing rounded perimeter frame members.")
			return
		if top_rail.mesh != rounded_rod_mesh or bottom_rail.mesh != rounded_rod_mesh or hinge_stile.mesh != rounded_rod_mesh or meeting_stile.mesh != rounded_rod_mesh:
			_fail("The " + side + " leaf perimeter frame must use the shared rounded steel-tube profile.")
			return
		if not is_equal_approx(top_rail.rotation.z, PI * 0.5) or not is_equal_approx(bottom_rail.rotation.z, PI * 0.5) or not is_equal_approx(top_rail.position.x, 1.655) or not is_equal_approx(bottom_rail.position.x, 1.655) or not is_equal_approx(top_rail.scale.y, 3.31) or not is_equal_approx(bottom_rail.scale.y, 3.31):
			_fail("The " + side + " leaf's horizontal rails must stop short of the centre seam instead of merging with the opposite leaf.")
			return
		for rail_index in range(1, 5):
			var rail_name: String = side + "_Structural_Cross_Rail_0" + str(rail_index)
			var cross_rail := leaf_node.get_node_or_null(rail_name) as MeshInstance3D
			if cross_rail == null or cross_rail.get_parent() != leaf_node or cross_rail.mesh != rounded_rod_mesh:
				_fail("The " + side + " leaf must own its own independent rounded centre cross-rails.")
				return
			if not is_equal_approx(cross_rail.position.x, 1.675) or not is_equal_approx(cross_rail.scale.y, 2.80) or not is_equal_approx(cross_rail.rotation.z, PI * 0.5):
				_fail("The " + side + " leaf cross-rails must stay within the individual leaf frame instead of spanning the complete double gate.")
				return
	for side in ["Left", "Right"]:
		var brace_batch := gate_model.get_node("GateLeafPivot_" + side + "/Standard_Gate_Leaf/" + side + "_X_Cross_Braces_Batch") as MultiMeshInstance3D
		for brace_index in range(brace_batch.multimesh.instance_count):
			var brace_transform := brace_batch.multimesh.get_instance_transform(brace_index)

			if absf(brace_transform.basis.y.x) < 2.8 or absf(brace_transform.basis.y.y) < 1.2 or brace_transform.basis.y.length() < 3.3:
				_fail("The " + side + " leaf X-brace members must form true in-frame diagonals, not upright protruding posts.")
				return
	for rounded_detail in ["GateLeafPivot_Left/Standard_Gate_Leaf/Left_X_Cross_Centre_Roundel_Front", "GateLeafPivot_Left/Standard_Gate_Leaf/Left_X_Cross_Centre_Roundel_Rear", "GateLeafPivot_Right/Standard_Gate_Leaf/Right_X_Cross_Centre_Roundel_Front", "GateLeafPivot_Right/Standard_Gate_Leaf/Right_X_Cross_Centre_Roundel_Rear", "GateSupportPier_Left/Pier_Base_Rounded_Collar", "GateSupportPier_Left/Pier_Crown_Rounded_Collar", "GateSupportPier_Right/Pier_Base_Rounded_Collar", "GateSupportPier_Right/Pier_Crown_Rounded_Collar"]:
		if gate_model.get_node_or_null(rounded_detail) == null:
			_fail("The Standard Gate is missing a required curved architectural detail: " + rounded_detail)
			return
	if int(gate.get_meta("gate_curved_rosette_rings", 0)) != 4 or int(gate.get_meta("gate_rounded_pier_collars", 0)) != 4:
		_fail("The Standard Gate must retain four curved centre roundels and four rounded pier collars.")
		return
	if gate.find_children("*", "MultiMeshInstance3D", true, false).size() < 12 or gate.find_children("*", "MeshInstance3D", true, false).size() < 40:
		_fail("The authored Standard Gate does not contain the required high-detail mesh assembly.")
		return
	var gate_finish_shades: Dictionary = {}
	var darkest_finish := 1.0
	var brightest_finish := 0.0
	var roughness_floor := 1.0
	var roughness_ceiling := 0.0
	if str(gate.get_meta("gate_colour_profile", "")) != "painted_black_silver_multitone" or int(gate.get_meta("gate_material_tone_count", 0)) != 13:
		_fail("The Standard Gate must declare its authored 13-tone textureless black-and-silver paint finish.")
		return
	if str(gate.get_meta("gate_colour_depth_system", "")) == "":
		_fail("The Standard Gate must declare its layered painted-metal shade and highlight system.")
		return
	for mesh_value in gate.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := mesh_value as MeshInstance3D
		var mesh_material := mesh_node.material_override as StandardMaterial3D
		if not _is_valid_standard_gate_finish(mesh_material):
			_fail("Every Standard Gate geometry component must use a neutral, textureless black-or-silver PBR paint material.")
			return
		gate_finish_shades[mesh_material.resource_name] = true
		var mesh_channel_peak := maxf(mesh_material.albedo_color.r, maxf(mesh_material.albedo_color.g, mesh_material.albedo_color.b))
		darkest_finish = minf(darkest_finish, mesh_channel_peak)
		brightest_finish = maxf(brightest_finish, mesh_channel_peak)
		roughness_floor = minf(roughness_floor, mesh_material.roughness)
		roughness_ceiling = maxf(roughness_ceiling, mesh_material.roughness)
	for batch_value in gate.find_children("*", "MultiMeshInstance3D", true, false):
		var batch := batch_value as MultiMeshInstance3D
		var batch_material := batch.material_override as StandardMaterial3D
		if not _is_valid_standard_gate_finish(batch_material):
			_fail("Every optimized Standard Gate batch must use a neutral, textureless black-or-silver PBR paint material.")
			return
		gate_finish_shades[batch_material.resource_name] = true
		var batch_channel_peak := maxf(batch_material.albedo_color.r, maxf(batch_material.albedo_color.g, batch_material.albedo_color.b))
		darkest_finish = minf(darkest_finish, batch_channel_peak)
		brightest_finish = maxf(brightest_finish, batch_channel_peak)
		roughness_floor = minf(roughness_floor, batch_material.roughness)
		roughness_ceiling = maxf(roughness_ceiling, batch_material.roughness)
		if batch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_fail("Repeated decorative gate batches must not create unnecessary mobile shadow casters.")
			return
	if gate_finish_shades.size() < 10 or darkest_finish > 0.12 or brightest_finish < 0.78 or roughness_floor > 0.20 or roughness_ceiling < 0.72:
		_fail("The Standard Gate must visibly span deep black, graphite and bright silver tones with both polished and matte paint finishes.")
		return
	if not bool(gate.get_meta("gate_reduced_decorative_shadow_casters", false)):
		_fail("The Standard Gate must keep its repeated decorative shadow casters reduced.")
		return
	for required_node in ["GateLeafCollision_Left", "GateLeafCollision_Right", "GatePillarCollision_Left", "GatePillarCollision_Right", "GateInteractionFront", "GateInteractionRear"]:
		if gate.get_node_or_null(required_node) == null:
			_fail("The Standard Gate is missing its authored collision or interaction node: " + required_node)
			return
	var leaf_collision := gate.get_node("GateLeafCollision_Left") as CollisionShape3D
	var leaf_shape := leaf_collision.shape as BoxShape3D if leaf_collision != null else null
	if leaf_shape == null or not leaf_shape.size.is_equal_approx(Vector3(3.35, 2.1, 0.3)):
		_fail("The Standard Gate leaf collision must match the Campus leaf dimensions.")
		return
	var pier_collision := gate.get_node("GatePillarCollision_Left") as CollisionShape3D
	var pier_shape := pier_collision.shape as BoxShape3D if pier_collision != null else null
	if pier_shape == null or not pier_shape.size.is_equal_approx(Vector3(0.90, 2.66, 0.96)):
		_fail("The Standard Gate support-pier collision must fully cover the upgraded existing pier geometry.")
		return

	if not bool(gate.get_meta("gate_interaction_enabled", false)) or str(gate.get_meta("gate_state", "")) != "closed":
		_fail("Project Factory Standard Gate must initialize in a usable closed state.")
		return
	var operation_button := factory.find_child("StandardGateOpenCloseButton", true, false) as Button
	if operation_button == null or operation_button.disabled or operation_button.text != "OPEN GATE":
		_fail("Project Factory must expose an enabled Open/Close control for the Standard Gate.")
		return
	if not bool(gate.call("toggle_gate")):
		_fail("The Standard Gate controller rejected its opening request.")
		return
	await create_timer(1.5).timeout
	var left_open := gate_model.get_node("GateLeafPivot_Left") as Node3D
	var right_open := gate_model.get_node("GateLeafPivot_Right") as Node3D
	if str(gate.get_meta("gate_state", "")) != "open" or not bool(gate.get_meta("gate_passage_clear", false)):
		_fail("The Standard Gate did not complete its open transition.")
		return
	if not is_equal_approx(left_open.rotation.y, PI * 0.5) or not is_equal_approx(right_open.rotation.y, -PI * 0.5):
		_fail("Both Standard Gate leaves must swing outward to opposite 90-degree open positions.")
		return
	for side in ["Left", "Right"]:
		var leaf_pivot := gate_model.get_node("GateLeafPivot_" + side) as Node3D
		var moving_leaf_collision := gate.get_node("GateLeafCollision_" + side) as CollisionShape3D
		var expected_offset := Vector3(1.675 if side == "Left" else -1.675, 1.05, 0.0)
		var expected_transform := gate_model.transform * leaf_pivot.transform * Transform3D(Basis.IDENTITY, expected_offset)
		if not moving_leaf_collision.transform.is_equal_approx(expected_transform) or not bool(moving_leaf_collision.get_meta("physics_shape_owner_synced", false)):
			_fail("The " + side + " leaf collider did not follow its moving hinge.")
			return
	if str((gate.get_node("GateInteractionFront") as Area3D).get_meta("interaction_action", "")) != "Close" or str((gate.get_node("GateInteractionRear") as Area3D).get_meta("interaction_action", "")) != "Close":
		_fail("Both sides of the Standard Gate must offer Close while it is open.")
		return
	if not bool(gate.call("toggle_gate")):
		_fail("The Standard Gate controller rejected its closing request.")
		return
	await create_timer(1.5).timeout
	if str(gate.get_meta("gate_state", "")) != "closed" or bool(gate.get_meta("gate_passage_clear", true)):
		_fail("The Standard Gate did not complete its closing transition.")
		return
	if not is_zero_approx(left_open.rotation.y) or not is_zero_approx(right_open.rotation.y):
		_fail("Both Standard Gate leaves must return to their closed positions.")
		return
	if str((gate.get_node("GateInteractionFront") as Area3D).get_meta("interaction_action", "")) != "Open" or str((gate.get_node("GateInteractionRear") as Area3D).get_meta("interaction_action", "")) != "Open":
		_fail("Both sides of the Standard Gate must offer Open while it is closed.")
		return

	var luxury_gate := factory.get_node_or_null("Luxury_Gate_Preview") as StaticBody3D
	var luxury_model := luxury_gate.get_node_or_null("GateModel_luxury") as Node3D if luxury_gate != null else null
	if luxury_gate == null or luxury_model == null or luxury_gate.scene_file_path != "res://scenes/gates/luxury_gate.tscn":
		_fail("Project Factory must instantiate the separate authored Luxury Gate scene directly.")
		return
	if not luxury_gate.position.is_equal_approx(Vector3(-17.0, 0.0, -10.0)) or not is_equal_approx(luxury_gate.rotation.y, -PI * 0.5):
		_fail("Luxury Gate must occupy the remaining side of Project Factory with its own outward-facing orientation.")
		return
	if luxury_gate.get_script() == null or not luxury_gate.has_method("configure_gate_operation") or bool(luxury_gate.get_meta("gate_runtime_generation", true)):
		_fail("Luxury Gate must use its dedicated authored-scene sliding controller without runtime geometry generation.")
		return
	if str(luxury_gate.get_meta("gate_operation_mode", "")) != "single_panel_sliding" or int(luxury_gate.get_meta("gate_panel_count", 0)) != 1 or int(luxury_gate.get_meta("gate_leaf_count", -1)) != 0:
		_fail("Luxury Gate must be a single-panel slider, not a hinged leaf gate.")
		return
	if luxury_model.get_node_or_null("GateSlidePanel") == null or luxury_model.get_node_or_null("GateLeafPivot_Left") != null or luxury_model.get_node_or_null("GateLeafPivot_Right") != null:
		_fail("Luxury Gate must own one sliding panel and no swing-gate pivots.")
		return
	if not is_equal_approx(float(luxury_gate.get_meta("gate_total_opening_width_metres", 0.0)), 8.10) or not is_equal_approx(float(luxury_gate.get_meta("gate_slide_travel_metres", 0.0)), 8.55):
		_fail("Luxury Gate opening and sliding travel dimensions are incorrect.")
		return
	for required_node in ["GatePanelCollision", "GatePillarCollision_Left", "GatePillarCollision_Right", "GateInteractionFront", "GateInteractionRear"]:
		if luxury_gate.get_node_or_null(required_node) == null:
			_fail("Luxury Gate is missing authored sliding, support or interaction geometry: " + required_node)
			return
	var luxury_meshes := luxury_model.find_children("*", "MeshInstance3D", true, false)
	if luxury_meshes.size() < 80:
		_fail("Luxury Gate must retain its full authored structural, fin, crest, roller and track geometry.")
		return
	var luxury_tones: Dictionary = {}
	for luxury_mesh_value in luxury_meshes:
		var luxury_mesh := luxury_mesh_value as MeshInstance3D
		var luxury_material := luxury_mesh.material_override as StandardMaterial3D
		if not _is_factory_gate_surface_material(luxury_material) or luxury_material.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
			_fail("Every Luxury Gate surface must use an authored textureless per-pixel PBR paint material.")
			return
		var luxury_colour := luxury_material.albedo_color
		if luxury_colour.r > 0.14 and (luxury_colour.g > luxury_colour.r * 0.30 or luxury_colour.b > luxury_colour.r * 0.42):
			_fail("Luxury Gate's bright paint tones must remain in the crimson-red colour family.")
			return
		luxury_tones[luxury_material.resource_name] = true
	if luxury_tones.size() != 13 or int(luxury_gate.get_meta("gate_material_tone_count", 0)) != 13 or not bool(luxury_gate.get_meta("gate_textures_used", false)) or int(luxury_gate.get_meta("gate_textured_surface_count", 0)) <= 0:
		_fail("Luxury Gate must actively use all thirteen authored black-to-crimson paint tones without textures.")
		return
	if not luxury_model.find_children("*", "Light3D", true, false).is_empty():
		_fail("Luxury Gate must not add extra real-time lights to the mobile factory scene.")
		return
	var luxury_operation_button := factory.find_child("LuxuryGateOpenCloseButton", true, false) as Button
	if luxury_operation_button == null or luxury_operation_button.disabled or luxury_operation_button.text != "OPEN LUXURY":
		_fail("Project Factory must expose an enabled, independent Open/Close control for the Luxury Gate.")
		return
	var luxury_panel := luxury_model.get_node("GateSlidePanel") as Node3D
	var luxury_panel_collision := luxury_gate.get_node("GatePanelCollision") as CollisionShape3D
	if not bool(luxury_gate.get_meta("gate_interaction_enabled", false)) or str(luxury_gate.get_meta("gate_state", "")) != "closed" or not is_zero_approx(luxury_panel.position.x):
		_fail("Luxury Gate must initialize in a usable closed state with the panel and collider aligned.")
		return
	if not bool(luxury_gate.call("toggle_gate")):
		_fail("Luxury Gate controller rejected its opening request.")
		return
	await create_timer(2.45).timeout
	if str(luxury_gate.get_meta("gate_state", "")) != "open" or not bool(luxury_gate.get_meta("gate_passage_clear", false)) or not is_equal_approx(luxury_panel.position.x, 8.55):
		_fail("Luxury Gate did not complete its single-panel sliding opening transition.")
		return
	if not is_equal_approx(luxury_panel_collision.position.x, luxury_panel.position.x) or not bool(luxury_panel_collision.get_meta("physics_shape_owner_synced", false)):
		_fail("Luxury Gate's collision shape did not follow its sliding panel.")
		return
	if str((luxury_gate.get_node("GateInteractionFront") as Area3D).get_meta("interaction_action", "")) != "Close":
		_fail("Luxury Gate front interaction must switch to Close while open.")
		return
	if not bool(luxury_gate.call("toggle_gate")):
		_fail("Luxury Gate controller rejected its closing request.")
		return
	await create_timer(2.45).timeout
	if str(luxury_gate.get_meta("gate_state", "")) != "closed" or bool(luxury_gate.get_meta("gate_passage_clear", true)) or not is_zero_approx(luxury_panel.position.x) or not is_zero_approx(luxury_panel_collision.position.x):
		_fail("Luxury Gate did not return to its closed position with its collider restored.")
		return
	if str((luxury_gate.get_node("GateInteractionRear") as Area3D).get_meta("interaction_action", "")) != "Open":
		_fail("Luxury Gate rear interaction must return to Open while closed.")
		return

	var elite_gate := factory.get_node_or_null("Elite_Gate_Preview") as StaticBody3D
	var elite_model := elite_gate.get_node_or_null("GateModel_elite") as Node3D if elite_gate != null else null
	if elite_gate == null or elite_model == null or elite_gate.scene_file_path != "res://scenes/gates/elite_gate.tscn":
		_fail("Project Factory must instantiate the separate authored Elite Gate scene directly.")
		return
	if not elite_gate.position.is_equal_approx(Vector3(0.0, 0.0, -24.0)) or not is_equal_approx(elite_gate.rotation.y, PI):
		_fail("Elite Gate must occupy the remaining rear side of Project Factory with its own orientation.")
		return
	if elite_gate.get_script() == null or not elite_gate.has_method("configure_gate_operation") or bool(elite_gate.get_meta("gate_runtime_generation", true)):
		_fail("Elite Gate must use its dedicated authored-scene sliding controller without runtime geometry generation.")
		return
	if str(elite_gate.get_meta("gate_operation_mode", "")) != "single_panel_sliding" or int(elite_gate.get_meta("gate_panel_count", 0)) != 1 or int(elite_gate.get_meta("gate_leaf_count", -1)) != 0:
		_fail("Elite Gate must be a single-panel slider, not a hinged leaf gate.")
		return
	var elite_panel := elite_model.get_node_or_null("GateSlidingPanel") as Node3D
	if elite_panel == null or elite_model.get_node_or_null("GateLeafPivot_Left") != null or elite_model.get_node_or_null("GateLeafPivot_Right") != null:
		_fail("Elite Gate must own one sliding panel and no swing-gate pivots.")
		return
	if str(elite_gate.get_meta("gate_rounded_member_system", "")) == "" or str(elite_gate.get_meta("gate_colour_depth_system", "")) == "":
		_fail("Elite Gate must declare its rounded-member and layered obsidian-gold-sapphire paint-depth systems.")
		return
	var elite_rounded_fin_batch := elite_panel.get_node_or_null("Panel_Sculpted_Fins_Batch_08") as MultiMeshInstance3D
	var elite_rounded_frame := elite_panel.get_node_or_null("Panel_Front_Outer_Frame_Left") as MeshInstance3D
	var elite_round_backplate := elite_panel.get_node_or_null("Panel_Centre_Ornament_Backplate") as MeshInstance3D
	var elite_crest_ring := elite_panel.get_node_or_null("Panel_Centre_Crest_Gold_Ring") as MeshInstance3D
	if elite_rounded_fin_batch == null or elite_rounded_fin_batch.multimesh == null or not (elite_rounded_fin_batch.multimesh.mesh is CylinderMesh) or elite_rounded_frame == null or not (elite_rounded_frame.mesh is CylinderMesh) or elite_round_backplate == null or not (elite_round_backplate.mesh is CylinderMesh) or elite_crest_ring == null or not (elite_crest_ring.mesh is TorusMesh):
		_fail("Elite Gate's batched fins, frame members, circular ornament and gold crest ring must use smooth cylindrical and toroidal geometry.")
		return
	if not is_equal_approx(float(elite_gate.get_meta("gate_total_opening_width_metres", 0.0)), 7.20) or not is_equal_approx(float(elite_gate.get_meta("gate_panel_width_metres", 0.0)), 7.90) or not is_equal_approx(float(elite_gate.get_meta("gate_panel_height_metres", 0.0)), 2.62) or not is_equal_approx(float(elite_gate.get_meta("gate_slide_travel_metres", 0.0)), 8.35):
		_fail("Elite Gate opening, panel or sliding travel dimensions are incorrect.")
		return
	for required_node in ["GatePanelCollision", "GatePillarCollision_Left", "GatePillarCollision_Right", "GateInteractionFront", "GateInteractionRear", "Ground_Track_Continuous_Base", "Ground_Track_Rolling_Rail"]:
		if elite_gate.get_node_or_null(required_node) == null and elite_model.get_node_or_null(required_node) == null:
			_fail("Elite Gate is missing authored sliding, support or cantilever-track geometry: " + required_node)
			return
	var elite_meshes := elite_model.find_children("*", "MeshInstance3D", true, false)
	if elite_meshes.size() < 80:
		_fail("Elite Gate must retain its full authored sculpted panel, piers, crest, roller and track geometry.")
		return
	var elite_rounded_fin := elite_model.get_node_or_null("GateSlidingPanel/Panel_Sculpted_Fins_Batch_00") as MultiMeshInstance3D
	var elite_round_collar := elite_model.get_node_or_null("GateSlidingPanel/Panel_Fin_Collars_Gold_Batch") as MultiMeshInstance3D
	var elite_rounded_rail := elite_model.get_node_or_null("GateSlidingPanel/Panel_Front_Top_Rail") as MeshInstance3D
	var elite_panel_roundel := elite_model.get_node_or_null("GateSlidingPanel/Panel_Roundel_Left") as MeshInstance3D
	if elite_rounded_fin == null or elite_rounded_fin.multimesh == null or not (elite_rounded_fin.multimesh.mesh is CylinderMesh) or (elite_rounded_fin.multimesh.mesh as CylinderMesh).radial_segments < 48:
		_fail("Elite Gate's repeated sculpted fins must use smooth cylindrical geometry.")
		return
	if elite_round_collar == null or elite_round_collar.multimesh == null or not (elite_round_collar.multimesh.mesh is TorusMesh):
		_fail("Elite Gate's repeated fin collars must use circular ring geometry.")
		return
	if elite_rounded_rail == null or not (elite_rounded_rail.mesh is CylinderMesh) or absf(elite_rounded_rail.rotation.z - PI * 0.5) > 0.01:
		_fail("Elite Gate's structural rails must use correctly oriented rounded tubes.")
		return
	if elite_panel_roundel == null or not (elite_panel_roundel.mesh is TorusMesh):
		_fail("Elite Gate's panel must include circular crest accents.")
		return
	var elite_multimeshes := elite_model.find_children("*", "MultiMeshInstance3D", true, false)
	if elite_multimeshes.size() != 21:
		_fail("Elite Gate must batch its repeated fins, collars and rear ribs into twenty-one authored MultiMeshes for mobile rendering.")
		return
	var elite_tones: Dictionary = {}
	var found_black := false
	var found_gold := false
	var found_blue := false
	for elite_batch_value in elite_multimeshes:
		var elite_batch := elite_batch_value as MultiMeshInstance3D
		var elite_batch_material := elite_batch.material_override as StandardMaterial3D
		if elite_batch.multimesh == null or elite_batch.multimesh.mesh == null or elite_batch.multimesh.instance_count < 1 or not _is_factory_gate_surface_material(elite_batch_material) or elite_batch_material.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
			_fail("Elite Gate's repeated geometry batches must use valid authored mesh instances and textureless PBR materials.")
			return
		elite_tones[elite_batch_material.resource_name] = true
	for elite_mesh_value in elite_meshes:
		var elite_mesh := elite_mesh_value as MeshInstance3D
		var elite_material := elite_mesh.material_override as StandardMaterial3D
		if not _is_factory_gate_surface_material(elite_material) or elite_material.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
			_fail("Every Elite Gate surface must use an authored textureless per-pixel PBR paint material.")
			return
		var elite_colour := elite_material.albedo_color
		found_black = found_black or maxf(elite_colour.r, maxf(elite_colour.g, elite_colour.b)) < 0.15
		found_gold = found_gold or (elite_colour.r > elite_colour.b * 1.4 and elite_colour.g > elite_colour.b * 1.2)
		found_blue = found_blue or (elite_colour.b > elite_colour.r * 1.4 and elite_colour.b > elite_colour.g * 1.15)
		elite_tones[elite_material.resource_name] = true
	if elite_tones.size() != 17 or int(elite_gate.get_meta("gate_material_tone_count", 0)) != 17 or not bool(elite_gate.get_meta("gate_textures_used", false)) or int(elite_gate.get_meta("gate_textured_surface_count", 0)) <= 0 or not found_black or not found_gold or not found_blue:
		_fail("Elite Gate must actively use all seventeen authored black-to-gold-to-sapphire paint tones without textures.")
		return
	if not elite_model.find_children("*", "Light3D", true, false).is_empty():
		_fail("Elite Gate must not add extra real-time lights to the mobile factory scene.")
		return
	var elite_operation_button := factory.find_child("EliteGateOpenCloseButton", true, false) as Button
	if elite_operation_button == null or elite_operation_button.disabled or elite_operation_button.text != "OPEN ELITE":
		_fail("Project Factory must expose an enabled, independent Open/Close control for the Elite Gate.")
		return
	var elite_panel_collision := elite_gate.get_node("GatePanelCollision") as CollisionShape3D
	if not bool(elite_gate.get_meta("gate_interaction_enabled", false)) or str(elite_gate.get_meta("gate_state", "")) != "closed" or not is_zero_approx(elite_panel.position.x) or not is_zero_approx(elite_panel_collision.position.x):
		_fail("Elite Gate must initialize in a usable closed state with its panel and collider aligned.")
		return
	if not bool(elite_gate.call("toggle_gate")):
		_fail("Elite Gate controller rejected its opening request.")
		return
	await create_timer(2.55).timeout
	if str(elite_gate.get_meta("gate_state", "")) != "open" or not bool(elite_gate.get_meta("gate_passage_clear", false)) or not is_equal_approx(elite_panel.position.x, 8.35):
		_fail("Elite Gate did not complete its single-panel sliding opening transition.")
		return
	if not is_equal_approx(elite_panel_collision.position.x, elite_panel.position.x) or not bool(elite_panel_collision.get_meta("physics_shape_owner_synced", false)):
		_fail("Elite Gate's moving collision shape did not follow its sliding panel.")
		return
	if str((elite_gate.get_node("GateInteractionFront") as Area3D).get_meta("interaction_action", "")) != "Close":
		_fail("Elite Gate front interaction must switch to Close while open.")
		return
	if not bool(elite_gate.call("toggle_gate")):
		_fail("Elite Gate controller rejected its closing request.")
		return
	await create_timer(2.55).timeout
	if str(elite_gate.get_meta("gate_state", "")) != "closed" or bool(elite_gate.get_meta("gate_passage_clear", true)) or not is_zero_approx(elite_panel.position.x) or not is_zero_approx(elite_panel_collision.position.x):
		_fail("Elite Gate did not return to its closed position with its collider restored.")
		return
	if str((elite_gate.get_node("GateInteractionRear") as Area3D).get_meta("interaction_action", "")) != "Open":
		_fail("Elite Gate rear interaction must return to Open while closed.")
		return
	if not bool(factory.get_meta("project_factory_elite_gate_present", false)) or int(factory.get_meta("project_factory_gate_count", 0)) != 4:
		_fail("Project Factory must report all four independent gate designs as present.")
		return

	if not bool(factory.get_meta("project_factory_luxury_gate_present", false)) or int(factory.get_meta("project_factory_gate_count", 0)) != 4:
		_fail("Project Factory must report all four independent gate designs as present.")
		return

	if not bool(factory.get_meta("project_factory_standard_gate_present", false)):
		_fail("Project Factory must report the new Standard Gate preview as present.")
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
	if world == null or world.environment == null or world.environment.fog_enabled:
		_fail("Project Factory must use the clear campus-matched daylight profile without short-range fog.")
		return
	if str(world.get_meta("lighting_profile", "")) != "clear_midday_mobile" or not bool(factory.get_meta("project_factory_uses_shared_campus_environment", false)):
		_fail("Project Factory must reuse the shared campus daylight profile rather than maintain a separate lighting setup.")
		return
	if world.environment.ambient_light_source != Environment.AMBIENT_SOURCE_SKY or not is_equal_approx(world.environment.ambient_light_energy, 0.92) or not is_equal_approx(world.environment.tonemap_exposure, 1.08):
		_fail("Project Factory must use the same bright sky fill and clear-day exposure as the campus.")
		return
	var gate_key_light := factory.get_node_or_null("Campus_Matched_Soft_Daylight") as DirectionalLight3D
	if gate_key_light == null or gate_key_light.shadow_enabled or world.environment.reflected_light_source != Environment.REFLECTION_SOURCE_BG:
		_fail("The mobile Project Factory must retain clear midday key lighting and sky reflections without expensive shadow maps.")
		return
	if not gate_key_light.rotation_degrees.is_equal_approx(Vector3(-58.0, -32.0, 0.0)) or not is_equal_approx(gate_key_light.light_energy, 1.28) or not is_equal_approx(gate_key_light.light_indirect_energy, 0.78):
		_fail("Project Factory daylight must match the brighter, higher-angle campus sun profile.")
		return
	var factory_camera := factory.get_node_or_null("PlayerCamera") as Camera3D
	var grass_ground := factory.get_node_or_null("Campus_Matched_Natural_Grass_Ground") as MeshInstance3D
	if factory_camera == null or factory_camera.far > 100.0 or grass_ground == null or factory.get_meta("project_factory_grass_texture_resolution", Vector2i.ZERO) != Vector2i(384, 384) or int(factory.get_meta("project_factory_grass_blade_strokes", 0)) != 7000:
		_fail("The Project Factory must use the reduced mobile render distance and optimized grass texture workload.")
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


func _is_factory_gate_surface_material(material: StandardMaterial3D) -> bool:
	if material == null or not bool(material.get_meta("gate_factory_surface_material", false)):
		return false
	var texture := material.albedo_texture as ImageTexture
	if texture == null:
		return false
	var image := texture.get_image()
	if image == null or image.get_size() != Vector2i(128, 128) or not image.has_mipmaps():
		return false
	var roughness_texture := material.roughness_texture as ImageTexture
	if roughness_texture == null or not bool(material.get_meta("gate_roughness_detail", false)):
		return false
	var roughness_image := roughness_texture.get_image()
	return roughness_image != null and roughness_image.get_size() == Vector2i(128, 128) and roughness_image.has_mipmaps()


func _is_valid_standard_gate_finish(material: StandardMaterial3D) -> bool:
	if not _is_factory_gate_surface_material(material):
		return false
	if material.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
		return false
	if material.metallic < 0.35 or material.metallic > 1.0:
		return false
	if material.roughness < 0.15 or material.roughness > 0.90:
		return false
	var colour := material.albedo_color
	var channel_min := minf(colour.r, minf(colour.g, colour.b))
	var channel_max := maxf(colour.r, maxf(colour.g, colour.b))
	return channel_min >= 0.025 and channel_max <= 0.92 and channel_max - channel_min <= 0.10
