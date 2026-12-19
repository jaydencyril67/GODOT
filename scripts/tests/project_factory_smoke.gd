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
	var ground_collision := grass_floor.get_node_or_null("GroundCollision") as StaticBody3D
	if ground_collision == null:
		_fail("The authored grass floor must provide a walkable collision base.")
		return
	var walkable_shape := ground_collision.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var collision_box: BoxShape3D = null
	if walkable_shape != null:
		collision_box = walkable_shape.shape as BoxShape3D
	if collision_box == null or not collision_box.size.is_equal_approx(Vector3(64, 0.22, 64)):
		_fail("The grass collision must cover the entire 64 x 64 m floor.")
		return
	if not bool(grass_floor.get_meta("full_floor_geometry", false)) or not bool(grass_floor.get_meta("full_floor_walkable", false)):
		_fail("The authored grass geometry and walkable collision must cover the full Project Factory floor.")
		return

	var blade_fields := grass_floor.find_children("*", "MultiMeshInstance3D", true, false)
	if blade_fields.size() != 3:
		_fail("The authored grass floor must use its three pre-authored, batched geometry fields.")
		return
	for blade_field_value in blade_fields:
		var blade_field := blade_field_value as MultiMeshInstance3D
		if blade_field == null or blade_field.multimesh == null or blade_field.multimesh.instance_count < 6000:
			_fail("Every grass geometry field must contain pre-authored blade instances.")
			return
		if blade_field.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			_fail("Grass blade geometry must cast directional shadows.")
			return
		# Godot 4.8 clamps CylinderMesh.radial_segments to a minimum of four.
		var blade_mesh := blade_field.multimesh.mesh as CylinderMesh
		if blade_mesh == null or blade_mesh.get_surface_count() == 0:
			_fail("Grass blade geometry is missing its authored tapered mesh surface.")
			return
		if blade_mesh.height < 0.08 or blade_mesh.height > 0.10 or blade_mesh.bottom_radius > 0.006 or blade_mesh.radial_segments > 4:
			_fail("Grass must be tiny raised blades, not tall bush-like geometry. Runtime mesh: height=%.4f, radius=%.4f, radial_segments=%d." % [blade_mesh.height, blade_mesh.bottom_radius, blade_mesh.radial_segments])
			return
		var blade_material := blade_mesh.surface_get_material(0) as StandardMaterial3D
		if blade_material == null or blade_material.albedo_texture != null:
			_fail("Grass blade geometry must use untextured material surfaces.")
			return
		if blade_material.albedo_color.g <= blade_material.albedo_color.r or blade_material.roughness > 0.82 or blade_material.metallic_specular < 0.30:
			_fail("Grass blades must use natural green shades with subtle geometry-based reflections.")
			return

	var ground_base := grass_floor.get_node_or_null("Ground_Base") as MeshInstance3D
	if ground_base == null or ground_base.mesh == null:
		_fail("The authored floor must include its own geometric base.")
		return
	var ground_material := ground_base.mesh.surface_get_material(0) as StandardMaterial3D
	if ground_material == null or ground_material.albedo_texture != null:
		_fail("The factory base must not use a texture.")
		return
	var ground_box := ground_base.mesh as BoxMesh
	if ground_box == null or not ground_box.size.is_equal_approx(Vector3(64, 0.22, 64)):
		_fail("The visible grass base must cover the full 64 x 64 m work area.")
		return
	if ground_material.albedo_color.g <= ground_material.albedo_color.r or ground_material.roughness > 0.90 or ground_material.metallic_specular < 0.25:
		_fail("The ground base must use a natural green, subtly reflective geometry-only finish.")
		return

	var factory_sun := factory.get_node_or_null("Campus_Matched_Soft_Daylight") as DirectionalLight3D
	if factory_sun == null or not factory_sun.shadow_enabled:
		_fail("The Project Factory must enable directional shadows for its geometry-only grass.")
		return
	var player := factory.get_node_or_null("PlayerCharacter") as CharacterBody3D
	if player == null:
		_fail("The Project Factory must retain its walkable first-person work-scene controller.")
		return
	var hud := factory.find_child("ProjectFactoryHUD", true, false) as Control
	var joystick := factory.find_child("MovementJoystick", true, false) as Control
	if hud == null or joystick == null:
		_fail("The empty Project Factory must retain its navigation and movement controls.")
		return
	for _frame in range(6):
		await physics_frame
	if not player.is_on_floor():
		_fail("The character must stand on the grass floor collision without falling through.")
		return
	var start_position := player.global_position
	joystick.set("_value", Vector2(0.0, 0.10))
	for _frame in range(24):
		await physics_frame
	joystick.set("_value", Vector2.ZERO)
	if not player.is_on_floor() or player.global_position.z >= start_position.z - 0.08 or player.global_position.y < -0.02:
		_fail("The character must be able to walk across the tiny raised grass while staying grounded.")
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
