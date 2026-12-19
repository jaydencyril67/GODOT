extends SceneTree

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
		_fail("Project Factory did not finish its staged environment and gate setup.")
		return

	var standard_gate := factory.get_node_or_null("Standard_Gate_Preview") as StaticBody3D
	var premium_gate := factory.get_node_or_null("Premium_Gate_Preview") as StaticBody3D
	if standard_gate == null or premium_gate == null:
		_fail("Project Factory must show both authored two-leaf gate designs.")
		return
	if standard_gate.scene_file_path != "res://scenes/gates/standard_gate.tscn" or premium_gate.scene_file_path != "res://scenes/gates/premium_gate.tscn":
		_fail("Project Factory must instantiate the exact checked-in Standard and Premium Gate scenes.")
		return
	if standard_gate.position.distance_to(premium_gate.position) < 20.0:
		_fail("Premium Gate must stand on a separate side of the Project Factory, away from the Standard Gate.")
		return
	if not is_equal_approx(premium_gate.rotation.y, PI * 0.5):
		_fail("Premium Gate must face across its own side of the factory rather than duplicate the Standard Gate orientation.")
		return
	if premium_gate.get_script() == null or not premium_gate.has_method("configure_gate_operation"):
		_fail("Premium Gate must own its independent two-leaf operation controller.")
		return

	var model := premium_gate.get_node_or_null("GateModel_premium") as Node3D
	if model == null or int(model.get_meta("gate_leaf_count", 0)) != 2:
		_fail("Premium Gate's authored model must declare exactly two leaves.")
		return
	if int(premium_gate.get_meta("gate_total_opening_width_metres", 0.0)) != 6 or not is_equal_approx(float(premium_gate.get_meta("gate_total_opening_width_metres", 0.0)), 6.70):
		_fail("Premium Gate must retain the 6.70 m opening shared with the Standard Gate.")
		return
	if not is_equal_approx(float(premium_gate.get_meta("gate_leaf_width_metres", 0.0)), 3.35) or not is_equal_approx(float(premium_gate.get_meta("gate_leaf_height_metres", 0.0)), 2.10):
		_fail("Premium Gate must use two independently hinged 3.35 m by 2.10 m leaves.")
		return
	if str(premium_gate.get_meta("gate_colour_profile", "")) != "painted_black_emerald_multitone" or int(premium_gate.get_meta("gate_material_tone_count", 0)) != 13 or not bool(premium_gate.get_meta("gate_textures_used", false)) or int(premium_gate.get_meta("gate_textured_surface_count", 0)) <= 0:
		_fail("Premium Gate must use its thirteen-tone, textureless black-and-emerald paint finish.")
		return


	if str(premium_gate.get_meta("gate_rounded_member_system", "")) == "" or str(premium_gate.get_meta("gate_colour_depth_system", "")) == "":
		_fail("Premium Gate must declare its rounded-member and layered paint-depth systems.")
		return
	var premium_round_fin := model.get_node_or_null("GateLeafPivot_Left/GateLeaf_Left/Left_Emerald_Vertical_Fin_01") as MeshInstance3D
	var premium_round_pier := model.get_node_or_null("GateSupportPier_Left/Left_Pier_Main_Shaft") as MeshInstance3D
	var premium_round_brace := model.get_node_or_null("GateLeafPivot_Left/GateLeaf_Left/Left_Front_Outer_Diamond_Bar_1") as MeshInstance3D
	var premium_rosette := model.get_node_or_null("GateLeafPivot_Left/GateLeaf_Left/Left_Front_Diamond_Centre_Ring") as MeshInstance3D
	if premium_round_fin == null or not (premium_round_fin.mesh is CylinderMesh) or premium_round_pier == null or not (premium_round_pier.mesh is CylinderMesh) or premium_round_brace == null or not (premium_round_brace.mesh is CylinderMesh) or premium_rosette == null or not (premium_rosette.mesh is TorusMesh):
		_fail("Premium Gate fins, pier shafts, diagonal braces and rosette rings must use smooth rounded geometry.")
		return

	var left_pivot := model.get_node_or_null("GateLeafPivot_Left") as Node3D
	var right_pivot := model.get_node_or_null("GateLeafPivot_Right") as Node3D
	var left_leaf := model.get_node_or_null("GateLeafPivot_Left/GateLeaf_Left") as Node3D
	var right_leaf := model.get_node_or_null("GateLeafPivot_Right/GateLeaf_Right") as Node3D
	if left_pivot == null or right_pivot == null or left_leaf == null or right_leaf == null or left_leaf.scale.x <= 0.0 or right_leaf.scale.x >= 0.0:
		_fail("Premium Gate must own two mirrored, independent gate leaves.")
		return
	if model.get_node_or_null("GateSupportPier_Left") == null or model.get_node_or_null("GateSupportPier_Right") == null:
		_fail("Premium Gate must include both of its authored structural support piers.")
		return
	for collision_name in ["GateLeafCollision_Left", "GateLeafCollision_Right", "GatePillarCollision_Left", "GatePillarCollision_Right", "GateInteractionFront", "GateInteractionRear"]:
		if premium_gate.get_node_or_null(collision_name) == null:
			_fail("Premium Gate is missing authored collision or interaction geometry: " + collision_name)
			return

	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if meshes.size() < 55:
		_fail("Premium Gate must contain its complete layered architectural geometry.")
		return
	var rounded_fin := model.get_node_or_null("GateLeafPivot_Left/GateLeaf_Left/Left_Emerald_Vertical_Fin_01") as MeshInstance3D
	var rounded_rail := model.get_node_or_null("GateLeafPivot_Left/GateLeaf_Left/Left_Leaf_Top_Rail") as MeshInstance3D
	var round_collar := model.get_node_or_null("GateSupportPier_Left/Left_Pier_Base_Round_Collar") as MeshInstance3D
	if rounded_fin == null or not (rounded_fin.mesh is CylinderMesh) or (rounded_fin.mesh as CylinderMesh).radial_segments < 48:
		_fail("Premium Gate's repeated emerald fins must use smooth rounded metal profiles.")
		return
	if rounded_rail == null or not (rounded_rail.mesh is CylinderMesh) or absf(rounded_rail.rotation.z - PI * 0.5) > 0.01:
		_fail("Premium Gate's structural rails must use correctly oriented rounded tubes.")
		return
	if round_collar == null or not (round_collar.mesh is TorusMesh):
		_fail("Premium Gate's support piers must include authored circular collar details.")
		return

	var used_tones: Dictionary = {}
	for mesh_value in meshes:
		var mesh_node := mesh_value as MeshInstance3D
		var material := mesh_node.material_override as StandardMaterial3D
		if not _has_factory_surface_texture(material) or material.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
			_fail("Every Premium Gate component must use a textureless per-pixel PBR paint material.")
			return
		var colour := material.albedo_color
		if colour.g + 0.001 < colour.r or colour.g + 0.001 < colour.b:
			_fail("Premium Gate must stay within a black-and-emerald-green paint palette.")
			return
		used_tones[material.resource_name] = true
	if used_tones.size() < 13:
		_fail("Premium Gate must actively use all thirteen multicolour gradient tones.")
		return

	var operation_button := factory.find_child("PremiumGateOpenCloseButton", true, false) as Button
	if operation_button == null or operation_button.disabled or operation_button.text != "OPEN PREMIUM":
		_fail("Project Factory must provide a working Open/Close control for the Premium Gate.")
		return
	if not bool(premium_gate.get_meta("gate_interaction_enabled", false)) or str(premium_gate.get_meta("gate_state", "")) != "closed":
		_fail("Premium Gate must initialize in its usable closed state.")
		return
	if not bool(premium_gate.call("toggle_gate")):
		_fail("Premium Gate controller rejected its opening request.")
		return
	await create_timer(1.55).timeout
	if str(premium_gate.get_meta("gate_state", "")) != "open" or not bool(premium_gate.get_meta("gate_passage_clear", false)):
		_fail("Premium Gate did not complete its open transition.")
		return
	if not is_equal_approx(left_pivot.rotation.y, PI * 0.5) or not is_equal_approx(right_pivot.rotation.y, -PI * 0.5):
		_fail("Premium Gate's two leaves must swing outward to opposite 90-degree open positions.")
		return
	for side in ["Left", "Right"]:
		var moving_collision := premium_gate.get_node("GateLeafCollision_" + side) as CollisionShape3D
		if not bool(moving_collision.get_meta("physics_shape_owner_synced", false)):
			_fail("Premium Gate's " + side + " leaf collision did not follow its hinge.")
			return
	if str((premium_gate.get_node("GateInteractionFront") as Area3D).get_meta("interaction_action", "")) != "Close":
		_fail("Premium Gate's front interaction must switch to Close while open.")
		return
	if not bool(premium_gate.call("toggle_gate")):
		_fail("Premium Gate controller rejected its closing request.")
		return
	await create_timer(1.55).timeout
	if str(premium_gate.get_meta("gate_state", "")) != "closed" or bool(premium_gate.get_meta("gate_passage_clear", true)):
		_fail("Premium Gate did not return to its closed state.")
		return
	if not is_zero_approx(left_pivot.rotation.y) or not is_zero_approx(right_pivot.rotation.y):
		_fail("Premium Gate leaves did not return to their closed positions.")
		return

	print("PREMIUM_GATE_FACTORY_SMOKE_TEST: PASS")
	factory.queue_free()
	await process_frame
	quit(0)

func _has_factory_surface_texture(material: StandardMaterial3D) -> bool:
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


func _fail(message: String) -> void:
	push_error("[Premium Gate Factory Smoke] " + message)
	quit(1)
