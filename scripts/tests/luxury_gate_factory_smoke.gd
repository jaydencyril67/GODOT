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
		_fail("Project Factory did not finish loading its authored gate scenes.")
		return

	var gate := factory.get_node_or_null("Luxury_Gate_Preview") as StaticBody3D
	var model := gate.get_node_or_null("GateModel_luxury") as Node3D if gate != null else null
	if gate == null or model == null or gate.scene_file_path != "res://scenes/gates/luxury_gate.tscn":
		_fail("Project Factory must instantiate the checked-in Luxury Gate scene directly.")
		return
	if not gate.position.is_equal_approx(Vector3(-17.0, 0.0, -10.0)) or not is_equal_approx(gate.rotation.y, -PI * 0.5):
		_fail("Luxury Gate must occupy the remaining side of Project Factory with its own orientation.")
		return
	if gate.get_script() == null or not gate.has_method("configure_gate_operation") or bool(gate.get_meta("gate_runtime_generation", true)):
		_fail("Luxury Gate must use its dedicated controller and fully authored scene geometry.")
		return
	if str(gate.get_meta("gate_operation_mode", "")) != "single_panel_sliding" or int(gate.get_meta("gate_panel_count", 0)) != 1 or int(gate.get_meta("gate_leaf_count", -1)) != 0:
		_fail("Luxury Gate must operate as one sliding panel, not as hinged leaves.")
		return
	var panel := model.get_node_or_null("GateSlidePanel") as Node3D
	var collision := gate.get_node_or_null("GatePanelCollision") as CollisionShape3D
	if panel == null or collision == null or collision.shape == null:
		_fail("Luxury Gate is missing its authored panel or moving collider.")
		return
	if str(gate.get_meta("gate_rounded_member_system", "")) == "" or str(gate.get_meta("gate_colour_depth_system", "")) == "":
		_fail("Luxury Gate must declare its rounded-member and layered paint-depth systems.")
		return
	var luxury_round_pier := model.get_node_or_null("GateSupportPier_Left/Left_Pier_Main_Shaft") as MeshInstance3D
	var luxury_round_fin := panel.get_node_or_null("Panel_Vertical_Sculpted_Fin_13") as MeshInstance3D
	var luxury_round_back_rod := panel.get_node_or_null("Panel_Back_Vertical_Rib_07") as MeshInstance3D
	var luxury_crest_ring := panel.get_node_or_null("Panel_Crest_Ruby_Ring_Highlight") as MeshInstance3D
	if luxury_round_pier == null or not (luxury_round_pier.mesh is CylinderMesh) or luxury_round_fin == null or not (luxury_round_fin.mesh is CylinderMesh) or luxury_round_back_rod == null or not (luxury_round_back_rod.mesh is CylinderMesh) or luxury_crest_ring == null or not (luxury_crest_ring.mesh is TorusMesh):
		_fail("Luxury Gate supports, front fins, rear ribs and layered crest must use rounded geometry.")
		return
	if model.get_node_or_null("GateLeafPivot_Left") != null or model.get_node_or_null("GateLeafPivot_Right") != null:
		_fail("Luxury Gate must not contain swing-gate leaf pivots.")
		return
	for required_node in ["GatePillarCollision_Left", "GatePillarCollision_Right", "GateInteractionFront", "GateInteractionRear"]:
		if gate.get_node_or_null(required_node) == null:
			_fail("Luxury Gate is missing authored support or two-sided interaction geometry: " + required_node)
			return

	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if meshes.size() < 100:
		_fail("Luxury Gate must retain its complete detailed authored geometry and hardware.")
		return
	var rounded_fin := model.get_node_or_null("GateSlidePanel/Panel_Vertical_Sculpted_Fin_01") as MeshInstance3D
	var rounded_rail := model.get_node_or_null("GateSlidePanel/Panel_Top_Structural_Rail") as MeshInstance3D
	var panel_roundel := model.get_node_or_null("GateSlidePanel/Panel_Roundel_Left") as MeshInstance3D
	if rounded_fin == null or not (rounded_fin.mesh is CylinderMesh) or (rounded_fin.mesh as CylinderMesh).radial_segments < 48:
		_fail("Luxury Gate's repeated crimson fins must use smooth rounded metal profiles.")
		return
	if rounded_rail == null or not (rounded_rail.mesh is CylinderMesh) or absf(rounded_rail.rotation.z - PI * 0.5) > 0.01:
		_fail("Luxury Gate's structural rails must use correctly oriented rounded tubes.")
		return
	if panel_roundel == null or not (panel_roundel.mesh is TorusMesh):
		_fail("Luxury Gate's panel must include its circular crest accents.")
		return
	var tones: Dictionary = {}
	for mesh_value in meshes:
		var mesh_node := mesh_value as MeshInstance3D
		var material := mesh_node.material_override as StandardMaterial3D
		if not _has_factory_surface_texture(material) or material.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
			_fail("Every Luxury Gate component must use texture-free per-pixel PBR paint.")
			return
		var colour := material.albedo_color
		if colour.r > 0.14 and (colour.g > colour.r * 0.30 or colour.b > colour.r * 0.42):
			_fail("Luxury Gate's brighter finishes must remain in the crimson-red palette.")
			return
		tones[material.resource_name] = true
	if tones.size() != 13 or int(gate.get_meta("gate_material_tone_count", 0)) != 13 or not bool(gate.get_meta("gate_textures_used", false)) or int(gate.get_meta("gate_textured_surface_count", 0)) <= 0:
		_fail("Luxury Gate must actively use all thirteen black-to-crimson gradient paint tones without textures.")
		return
	if not model.find_children("*", "Light3D", true, false).is_empty():
		_fail("Luxury Gate must reuse the Project Factory's mobile lighting instead of adding gate-specific real-time lights.")
		return

	var operation_button := factory.find_child("LuxuryGateOpenCloseButton", true, false) as Button
	if operation_button == null or operation_button.disabled or operation_button.text != "OPEN LUXURY":
		_fail("Project Factory must expose an enabled Luxury Gate Open/Close control.")
		return
	if not bool(gate.get_meta("gate_interaction_enabled", false)) or str(gate.get_meta("gate_state", "")) != "closed":
		_fail("Luxury Gate must initialize in its usable closed state.")
		return
	if not bool(gate.call("toggle_gate")):
		_fail("Luxury Gate controller rejected its sliding-open request.")
		return
	await create_timer(2.40).timeout
	if str(gate.get_meta("gate_state", "")) != "open" or not bool(gate.get_meta("gate_passage_clear", false)) or not is_equal_approx(panel.position.x, 8.55):
		_fail("Luxury Gate did not complete its full 8.55-metre sliding-open movement.")
		return
	if not is_equal_approx(collision.position.x, panel.position.x) or not bool(collision.get_meta("physics_shape_owner_synced", false)):
		_fail("Luxury Gate's collision shape did not follow the moving panel.")
		return
	for side in ["GateInteractionFront", "GateInteractionRear"]:
		if str((gate.get_node(side) as Area3D).get_meta("interaction_action", "")) != "Close":
			_fail("Luxury Gate " + side + " interaction did not switch to Close while open.")
			return

	if not bool(gate.call("toggle_gate")):
		_fail("Luxury Gate controller rejected its sliding-close request.")
		return
	await create_timer(2.40).timeout
	if str(gate.get_meta("gate_state", "")) != "closed" or bool(gate.get_meta("gate_passage_clear", true)) or not is_zero_approx(panel.position.x) or not is_zero_approx(collision.position.x):
		_fail("Luxury Gate did not return to its closed position with collision restored.")
		return
	for side in ["GateInteractionFront", "GateInteractionRear"]:
		if str((gate.get_node(side) as Area3D).get_meta("interaction_action", "")) != "Open":
			_fail("Luxury Gate " + side + " interaction did not return to Open while closed.")
			return
	if not bool(factory.get_meta("project_factory_luxury_gate_present", false)) or int(factory.get_meta("project_factory_gate_count", 0)) != 4:
		_fail("Project Factory must register all four independent Standard, Premium, Luxury and Elite gate previews.")
		return

	print("LUXURY_GATE_FACTORY_SMOKE_TEST: PASS")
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
	push_error("[Luxury Gate Factory Smoke] " + message)
	quit(1)
