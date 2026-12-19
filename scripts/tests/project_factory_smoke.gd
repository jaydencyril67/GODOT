extends SceneTree

const FactoryScene: PackedScene = preload("res://scenes/project_factory.tscn")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var factory := FactoryScene.instantiate() as Node3D
	if not is_instance_valid(factory):
		_fail("The empty Project Factory work scene could not instantiate.")
		return
	root.add_child(factory)

	var ready := false
	for _frame in range(360):
		if bool(factory.get_meta("project_factory_ready", false)):
			ready = true
			break
		await process_frame
	if not ready:
		_fail("The Project Factory did not finish its staged work-area setup.")
		return

	if str(factory.get_meta("project_factory_loading_stage", "")) != "complete":
		_fail("The Project Factory must finish loading before becoming the empty work scene.")
		return
	if not bool(factory.get_meta("project_factory_empty_workspace", false)):
		_fail("The Project Factory must declare itself an empty work area ready for new assets.")
		return
	if int(factory.get_meta("project_factory_gate_count", -1)) != 0 or not bool(factory.get_meta("project_factory_gate_previews_removed", false)):
		_fail("No transferred gate preview may remain inside the Project Factory.")
		return

	for removed_node_name in [
		"Standard_Gate_Preview",
		"Premium_Gate_Preview",
		"Luxury_Gate_Preview",
		"Elite_Gate_Preview",
		"StandardGateOpenCloseButton",
		"PremiumGateOpenCloseButton",
		"LuxuryGateOpenCloseButton",
		"EliteGateOpenCloseButton"
	]:
		if factory.find_child(removed_node_name, true, false) != null:
			_fail("The transferred gate asset or its Open/Close control still exists in the Project Factory: " + removed_node_name)
			return

	var gate_nodes := 0
	var pending: Array[Node] = [factory]
	while not pending.is_empty():
		var current: Node = pending.pop_back()
		if current.name.to_lower().contains("gate") or current.has_meta("gate_design_id"):
			gate_nodes += 1
		for child in current.get_children():
			pending.append(child)
	if gate_nodes > 0:
		_fail("The Project Factory must contain no gate models, gate controls or gate-specific nodes.")
		return

	if factory.get_node_or_null("Campus_Matched_Natural_Grass_Ground") != null:
		_fail("The Project Factory must no longer reuse the campus grass material or runtime floor.")
		return

	var grass_floor := factory.get_node_or_null("Project_Factory_Grass_Geometry") as Node3D
	if grass_floor == null or grass_floor.scene_file_path != "res://scenes/project_factory_grass_floor.tscn":
		_fail("The Project Factory must instance its own fully authored grass-floor scene.")
		return
	if not bool(grass_floor.get_meta("geometry_only_floor", false)) or bool(grass_floor.get_meta("uses_textures", true)):
		_fail("The Project Factory grass floor must be geometry-only and texture-free.")
		return
	if grass_floor.get_node_or_null("GroundCollision") == null:
		_fail("The authored grass floor must provide a walkable collision base.")
		return

	var blade_fields := grass_floor.find_children("*", "MultiMeshInstance3D", true, false)
	if blade_fields.size() != 3:
		_fail("The authored grass floor must use its three pre-authored, batched geometry fields.")
		return
	for blade_field_value in blade_fields:
		var blade_field := blade_field_value as MultiMeshInstance3D
		if blade_field == null or blade_field.multimesh == null or blade_field.multimesh.instance_count <= 0:
			_fail("Every grass geometry field must contain pre-authored blade instances.")
			return
		if blade_field.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			_fail("Grass blade geometry must cast directional shadows.")
			return
		var blade_mesh := blade_field.multimesh.mesh
		if blade_mesh == null or blade_mesh.get_surface_count() == 0:
			_fail("Grass blade geometry is missing its authored mesh surface.")
			return
		var blade_material := blade_mesh.surface_get_material(0) as StandardMaterial3D
		if blade_material == null or blade_material.albedo_texture != null:
			_fail("Grass blade geometry must use untextured material surfaces.")
			return

	var ground_base := grass_floor.get_node_or_null("Ground_Base") as MeshInstance3D
	if ground_base == null or ground_base.mesh == null:
		_fail("The authored floor must include its own geometric base.")
		return
	var ground_material := ground_base.mesh.surface_get_material(0) as StandardMaterial3D
	if ground_material == null or ground_material.albedo_texture != null:
		_fail("The factory base must not use a texture.")
		return

	var factory_sun := factory.get_node_or_null("Campus_Matched_Soft_Daylight") as DirectionalLight3D
	if factory_sun == null or not factory_sun.shadow_enabled:
		_fail("The Project Factory must enable directional shadows for its geometry-only grass.")
		return
	if factory.get_node_or_null("PlayerCharacter") == null:
		_fail("The Project Factory must retain its walkable first-person work-scene controller.")
		return
	var hud := factory.find_child("ProjectFactoryHUD", true, false) as Control
	var joystick := factory.find_child("MovementJoystick", true, false) as Control
	if hud == null or joystick == null:
		_fail("The empty Project Factory must retain its navigation and movement controls.")
		return
	if factory.get_node_or_null("Campus_Matched_World_Environment") == null:
		_fail("The Project Factory must keep the shared campus environment while remaining empty.")
		return
	if str(factory.get_meta("project_factory_view", "")) != "walkable_empty_project_work_area":
		_fail("The Project Factory must identify itself as the empty work area, not a gate showroom.")
		return

	print("PROJECT_FACTORY_SMOKE_TEST: PASS")
	factory.queue_free()
	await process_frame
	quit(0)


func _fail(message: String) -> void:
	push_error("[Project Factory Smoke] " + message)
	quit(1)
