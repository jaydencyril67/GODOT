extends SceneTree

const STANDARD_GATE_METAL_MATERIAL := "res://scenes/world/world_metal_fence_material.tres"
const ELITE_GATE_TEXTURES := [
	"res://Textures/EliteGate/Albedo.jpg",
	"res://Textures/EliteGate/Metalic.jpg",
	"res://Textures/EliteGate/Normal.jpg",
	"res://Textures/EliteGate/Roughness.jpg",
	"res://Textures/EliteGate/AO.jpg"
]
const PREMIUM_METAL_TEXTURES := [
	"res://Textures/Metal/Albedo.jpg",
	"res://Textures/Metal/Metalic.jpg",
	"res://Textures/Metal/Normal.jpg",
	"res://Textures/Metal/Roughness.jpg",
	"res://Textures/Metal/Ao.jpg"
]
## Regression coverage for the authored wooden gate visuals and moving physics.

const GATE_SCENE := "res://scenes/world/wood_gate_step_1.tscn"
const WOOD_MATERIAL := "res://scenes/world/world_wood_gate_material.tres"

var _gate: Node3D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load(GATE_SCENE) as PackedScene
	if packed == null:
		_fail("The authored wood gate scene could not be loaded.")
		return

	_gate = packed.instantiate() as Node3D
	if _gate == null:
		_fail("The wood gate scene did not instantiate as Node3D.")
		return
	root.add_child(_gate)
	await process_frame
	await physics_frame
	var wood_pillars_valid := await _assert_gate_pillar_setup(_gate, "GatePillars", "LeftPillarBody", "RightPillarBody")
	if not wood_pillars_valid:
		return

	var wood_material := load(WOOD_MATERIAL) as StandardMaterial3D
	if wood_material == null:
		_fail("The shared Wood material could not be loaded.")
		return

	var left := _gate.get_node_or_null("LeftLeaf") as AnimatableBody3D
	var right := _gate.get_node_or_null("RightLeaf") as AnimatableBody3D
	if left == null or right == null:
		_fail("Both gate leaves must be their own AnimatableBody3D physics bodies.")
		return
	if not left.sync_to_physics or not right.sync_to_physics:
		_fail("Both gate leaves must synchronize their transforms with physics.")
		return
	if left.collision_layer != 1 or right.collision_layer != 1:
		_fail("Both gate leaves must block the World/player collision layer.")
		return

	for leaf in [left, right]:
		var collision := leaf.get_node_or_null("LeafCollision") as CollisionShape3D
		var box := collision.shape as BoxShape3D if collision != null else null
		if box == null or box.size != Vector3(3.82, 1.86, 0.30):
			_fail("Each leaf needs a correctly fitted 3.82 x 1.86 m collision shape.")
			return
		var board_count := 0
		var wood_mesh_count := 0
		for child in leaf.get_children():
			if child is MeshInstance3D:
				var mesh_instance := child as MeshInstance3D
				if mesh_instance.name.begins_with("Board_") or mesh_instance.name.begins_with("BackBoard_"):
					board_count += 1
				var material := mesh_instance.mesh.surface_get_material(0) as StandardMaterial3D if mesh_instance.mesh != null else null
				if material != wood_material:
					_fail("Every visible gate component must use the existing shared wood PBR material.")
					return
				wood_mesh_count += 1
		if board_count != 40 or wood_mesh_count != 47:
			_fail("Each leaf must contain matching board faces, three shared rails, two shared stiles and a mirrored pair of wood braces.")
			return
		var front_brace := leaf.get_node_or_null("DiagonalBrace") as MeshInstance3D
		var reverse_brace := leaf.get_node_or_null("ReverseDiagonalBrace") as MeshInstance3D
		var reverse_board := leaf.get_node_or_null("BackBoard_01") as MeshInstance3D
		if front_brace == null or reverse_brace == null or reverse_board == null or not is_equal_approx(front_brace.position.z, -reverse_brace.position.z) or front_brace.mesh != reverse_brace.mesh or not is_equal_approx(absf((leaf.get_node("Board_01") as MeshInstance3D).position.z), absf(reverse_board.position.z)):
			_fail("Wood gate boards and diagonal brace must have matching geometry on both faces.")
			return


	for leaf in [left, right]:
		var street_board := leaf.get_node_or_null("Board_01") as MeshInstance3D
		if street_board == null or leaf.to_global(street_board.position).z >= -0.001:
			_fail("The finished wooden board face must point out toward the street on both gate leaves.")
			return

	for mesh_instance in _gate.find_children("*", "MeshInstance3D", true, false):
		var lower_name := mesh_instance.name.to_lower()
		if lower_name.contains("lock") or lower_name.contains("hardware") or lower_name.contains("hinge") or lower_name.contains("strap"):
			_fail("The wood gate must not contain a lock or dark hardware mesh.")
			return

	if _gate.get_node_or_null("OutsideInteractionTarget") == null or _gate.get_node_or_null("InsideInteractionTarget") == null:
		_fail("The existing inside/outside gate interaction targets must remain available.")
		return

	var world := _gate.get_world_3d()
	if world == null:
		_fail("The gate does not have an active physics world.")
		return
	var closed_query := PhysicsRayQueryParameters3D.create(
		Vector3(-1.5, 1.0, -2.0),
		Vector3(-1.5, 1.0, 2.0)
	)
	closed_query.collision_mask = 1
	var closed_hit := world.direct_space_state.intersect_ray(closed_query)
	if closed_hit.is_empty() or closed_hit.get("collider") != left:
		_fail("A closed leaf must block the gate opening with its own physics body.")
		return

	if str(_gate.call("get_interaction_action")) != "Open":
		_fail("A closed wooden gate must advertise the Open action.")
		return

	_gate.call("set_gate_open", true)
	if str(_gate.call("get_interaction_action")) != "Close":
		_fail("As soon as opening is requested, the expected next action must become Close.")
		return
	await create_timer(0.325).timeout
	await physics_frame
	var left_open_rotation := Quaternion(Vector3.UP, -PI * 0.5)
	var right_open_rotation := Quaternion(Vector3.UP, PI * 1.5)
	var left_open_midpoint := Quaternion(Vector3.UP, 0.0).slerp(left_open_rotation, 0.5)
	var right_open_midpoint := Quaternion(Vector3.UP, PI).slerp(right_open_rotation, 0.5)
	if left.quaternion.angle_to(left_open_midpoint) > 0.22 or right.quaternion.angle_to(right_open_midpoint) > 0.22:
		_fail("Both leaves must follow the smooth shortest 90-degree opening arc at mid-transition.")
		return
	await create_timer(0.4).timeout
	await physics_frame
	if left.quaternion.angle_to(left_open_rotation) > 0.02 or right.quaternion.angle_to(right_open_rotation) > 0.02:
		_fail("Both gate leaves must complete the expected open swing without a long rotation.")
		return

	var open_left_query := PhysicsRayQueryParameters3D.create(
		Vector3(-5.0, 1.0, 1.9),
		Vector3(-2.0, 1.0, 1.9)
	)
	open_left_query.collision_mask = 1
	var open_left_hit := world.direct_space_state.intersect_ray(open_left_query)
	if open_left_hit.is_empty() or open_left_hit.get("collider") != left:
		_fail("The left leaf's physics must move to its open position with the visual leaf.")
		return

	var open_right_query := PhysicsRayQueryParameters3D.create(
		Vector3(2.0, 1.0, 1.9),
		Vector3(5.0, 1.0, 1.9)
	)
	open_right_query.collision_mask = 1
	var open_right_hit := world.direct_space_state.intersect_ray(open_right_query)
	if open_right_hit.is_empty() or open_right_hit.get("collider") != right:
		_fail("The right leaf's physics must move to its open position with the visual leaf.")
		return

	var cleared_opening_query := PhysicsRayQueryParameters3D.create(
		Vector3(-1.5, 1.0, -2.0),
		Vector3(-1.5, 1.0, 2.0)
	)
	cleared_opening_query.collision_mask = 1
	if not world.direct_space_state.intersect_ray(cleared_opening_query).is_empty():
		_fail("The open gate leaves must clear the original entrance passage.")
		return

	_gate.call("set_gate_open", false)
	if str(_gate.call("get_interaction_action")) != "Open":
		_fail("As soon as closing is requested, the expected next action must become Open.")
		return
	await create_timer(0.325).timeout
	await physics_frame
	var left_close_midpoint := left_open_rotation.slerp(Quaternion(Vector3.UP, 0.0), 0.5)
	var right_close_midpoint := right_open_rotation.slerp(Quaternion(Vector3.UP, PI), 0.5)
	if left.quaternion.angle_to(left_close_midpoint) > 0.22 or right.quaternion.angle_to(right_close_midpoint) > 0.22:
		_fail("Both leaves must follow the smooth shortest 90-degree closing arc at mid-transition.")
		return
	await create_timer(0.4).timeout
	await physics_frame
	var reclosed_hit := world.direct_space_state.intersect_ray(closed_query)
	if reclosed_hit.is_empty() or reclosed_hit.get("collider") != left:
		_fail("Closing the gate must return its physics collision to the closed position.")
		return

	_gate.queue_free()
	await process_frame
	await physics_frame

	var standard_scene := load("res://scenes/world/standard_gate_step_1.tscn") as PackedScene
	if standard_scene == null:
		_fail("The authored Standard gate scene could not be loaded.")
		return
	var standard_gate := standard_scene.instantiate() as Node3D
	if standard_gate == null:
		_fail("The Standard gate scene did not instantiate as Node3D.")
		return
	root.add_child(standard_gate)
	await process_frame
	await physics_frame
	var standard_pillars_valid := await _assert_gate_pillar_setup(standard_gate, "GatePillars", "LeftPillarBody", "RightPillarBody")
	if not standard_pillars_valid:
		return

	if str(standard_gate.get_meta("gate_type", "")) != "standard" or bool(standard_gate.get_meta("geometry_only", true)) or bool(standard_gate.get_meta("textureless", true)) or str(standard_gate.get_meta("phase", "")) != "step_2_textured_geometry" or str(standard_gate.get_meta("material", "")) != STANDARD_GATE_METAL_MATERIAL:
		_fail("The Standard gate must identify itself as Stage 2 geometry using the shared metal PBR material.")
		return
	var standard_geometry := standard_gate.find_children("*", "GeometryInstance3D", true, false)
	if standard_geometry.size() < 40:
		_fail("The Standard gate must contain a detailed, scene-authored geometry assembly on both leaves.")
		return
	for geometry_value in standard_geometry:
		var geometry := geometry_value as GeometryInstance3D
		if geometry.material_override != null:
			_fail("The Standard gate must keep its shared material on authored mesh surfaces rather than per-instance overrides.")
			return
		var mesh: Mesh = null
		if geometry is MeshInstance3D:
			mesh = (geometry as MeshInstance3D).mesh
		elif geometry is MultiMeshInstance3D:
			var multi := (geometry as MultiMeshInstance3D).multimesh
			mesh = multi.mesh if multi != null else null
		if mesh == null:
			_fail("Every Standard gate visual must be a real authored Mesh or MultiMesh resource.")
			return
		var surface_material := mesh.surface_get_material(0) as StandardMaterial3D if mesh.get_surface_count() > 0 else null
		if surface_material == null or surface_material.resource_path != STANDARD_GATE_METAL_MATERIAL:
			_fail("Every Standard gate rod, finial, rail and rounded detail must use the current shared metal PBR material.")
			return
		if not (mesh is CylinderMesh or mesh is SphereMesh):
			_fail("Standard gate visual geometry must use rounded or tapered profiles, not square box-shaped meshes.")
			return
		for surface_index in range(mesh.get_surface_count()):
			var indexed_surface_material := mesh.surface_get_material(surface_index) as StandardMaterial3D
			if indexed_surface_material == null or indexed_surface_material.resource_path != STANDARD_GATE_METAL_MATERIAL:
				_fail("Every Standard gate mesh surface must reference the shared metal PBR material resource.")
				return

	for leaf_name in ["LeftLeaf", "RightLeaf"]:
		var leaf := standard_gate.get_node_or_null(leaf_name) as AnimatableBody3D
		if leaf == null or not leaf.sync_to_physics or leaf.collision_layer != 1 or leaf.collision_mask != 1 or not is_equal_approx(leaf.position.z, 0.0) or not is_equal_approx(leaf.global_position.z, 0.0):
			_fail("Both Standard gate leaves must have independent physics-synchronized collision bodies.")
			return
		var leaf_collision := leaf.get_node_or_null("LeafCollision") as CollisionShape3D
		var leaf_box := leaf_collision.shape as BoxShape3D if leaf_collision != null else null
		if leaf_box == null or leaf_box.size != Vector3(3.82, 1.86, 0.18):
			_fail("Each Standard gate leaf must retain its fitted 3.82 x 1.86 x 0.18 m collision envelope.")
			return
		var bars := leaf.get_node_or_null("VerticalIronBars") as MultiMeshInstance3D
		var finials := leaf.get_node_or_null("Finials") as MultiMeshInstance3D
		if bars == null or bars.multimesh == null or bars.multimesh.instance_count != 13:
			_fail("Each Standard gate leaf must contain thirteen vertical iron bars.")
			return
		if finials == null or finials.multimesh == null or finials.multimesh.instance_count != 13:
			_fail("Each Standard gate leaf must contain thirteen rounded-profile finials.")
			return
		if leaf.find_children("ArchedCrestSegment_*", "MeshInstance3D", true, false).size() != 12:
			_fail("Each Standard gate leaf must have a segmented curved crest rather than a square top.")
			return
		if leaf.find_children("*HorizontalRail", "MeshInstance3D", true, false).size() != 3:
			_fail("Each Standard gate leaf must have three horizontal round-iron rails.")
			return


	for leaf_name in ["LeftLeaf", "RightLeaf"]:
		var standard_leaf := standard_gate.get_node(leaf_name) as AnimatableBody3D
		var street_rosette := standard_leaf.get_node_or_null("InnerRosette") as MeshInstance3D
		if street_rosette == null or standard_leaf.to_global(street_rosette.position).z >= -0.001:
			_fail("The Standard gate's detailed rosette face must point out toward the street on both leaves.")
			return
		var back_rosette := standard_leaf.get_node_or_null("BackInnerRosette") as MeshInstance3D
		var back_collar := standard_leaf.get_node_or_null("BackOuterRailCollar_1") as MeshInstance3D
		if back_rosette == null or standard_leaf.to_global(back_rosette.position).z <= 0.001 or back_collar == null or standard_leaf.to_global(back_collar.position).z <= 0.001:
			_fail("The Standard gate must repeat its rosettes and rail collars on the reverse face.")
			return

	for target_name in ["OutsideInteractionTarget", "InsideInteractionTarget"]:
		var target := standard_gate.get_node_or_null(target_name) as Area3D
		if target == null or target.collision_layer != 8 or str(target.get_meta("interaction_type", "")) != "plot_gate":
			_fail("The Standard gate must expose active two-sided generic gate interaction targets.")
			return

	standard_gate.call("set_gate_enabled", false)
	if bool(standard_gate.call("is_gate_enabled")) or str(standard_gate.call("get_interaction_action")) != "":
		_fail("A disabled Standard gate must not offer an Open/Close interaction.")
		return
	for leaf_name in ["LeftLeaf", "RightLeaf"]:
		var disabled_leaf := standard_gate.get_node(leaf_name) as AnimatableBody3D
		var disabled_collision := disabled_leaf.get_node("LeafCollision") as CollisionShape3D
		if disabled_leaf.collision_layer != 0 or not disabled_collision.disabled:
			_fail("Inactive Standard gate physics must be fully disabled when Wood is selected.")
			return
	for target_name in ["OutsideInteractionTarget", "InsideInteractionTarget"]:
		var disabled_target := standard_gate.get_node(target_name) as Area3D
		if disabled_target.collision_layer != 0:
			_fail("Inactive Standard gate interaction targets must be removed from the World raycast layer.")
			return

	standard_gate.call("set_gate_enabled", true)
	if not bool(standard_gate.call("is_gate_enabled")) or str(standard_gate.call("get_interaction_action")) != "Open":
		_fail("Enabling the Standard gate must restore its Open interaction.")
		return
	var standard_left := standard_gate.get_node("LeftLeaf") as AnimatableBody3D
	var standard_right := standard_gate.get_node("RightLeaf") as AnimatableBody3D
	standard_gate.call("set_gate_open", true, false)
	await process_frame
	await physics_frame
	var standard_left_open_error := standard_left.quaternion.angle_to(Quaternion(Vector3.UP, -PI * 0.5))
	var standard_right_open_error := standard_right.quaternion.angle_to(Quaternion(Vector3.UP, PI * 1.5))
	if standard_left_open_error > 0.02 or standard_right_open_error > 0.02:
		_fail("The Standard gate leaves must open through the same controlled 90-degree opposing swing. Left error: %.4f, right error: %.4f." % [standard_left_open_error, standard_right_open_error])
		return
	standard_gate.call("set_gate_open", false, false)
	await process_frame
	await physics_frame
	var standard_left_closed_error := standard_left.quaternion.angle_to(Quaternion(Vector3.UP, 0.0))
	var standard_right_closed_error := standard_right.quaternion.angle_to(Quaternion(Vector3.UP, PI))
	if standard_left_closed_error > 0.02 or standard_right_closed_error > 0.02:
		_fail("The Standard gate leaves must return to their exact closed rotations. Left error: %.4f, right error: %.4f." % [standard_left_closed_error, standard_right_closed_error])
		return

	var premium_scene := load("res://scenes/world/premium_gate_step_1.tscn") as PackedScene
	if premium_scene == null:
		_fail("The authored Premium gate scene could not be loaded.")
		return
	var premium_gate := premium_scene.instantiate() as Node3D
	if premium_gate == null:
		_fail("The Premium gate scene did not instantiate as Node3D.")
		return
	root.add_child(premium_gate)
	await process_frame
	await physics_frame
	var premium_pillars_valid := await _assert_gate_pillar_setup(premium_gate, "GatePillars", "LeftPillarBody", "RightPillarBody")
	if not premium_pillars_valid:
		return
	var premium_assembly := premium_gate.get_node_or_null("RollingAssembly") as Node3D
	if premium_assembly == null or not is_equal_approx(premium_assembly.position.z, 0.50) or premium_gate.get_node_or_null("OutsideInteractionTarget").get_parent() != premium_gate or premium_gate.get_node_or_null("InsideInteractionTarget").get_parent() != premium_gate:
		_fail("Premium must keep its gate root and interaction targets on the fence boundary while the full rolling assembly is offset onto a parallel 0.50 m plot-facing clearance plane.")
		return
	var premium_source := FileAccess.get_file_as_string("res://scenes/world/premium_gate_step_1.tscn")
	if premium_source.is_empty() or not premium_source.contains('metadata/phase = "step_2_textured_geometry"') or not premium_source.contains("metadata/textures_applied = true") or not premium_source.contains('metadata/gate_motion_mode = "single_panel_horizontal_rolling_slide_with_curved_entry"') or premium_source.contains("dual_leaf_horizontal_rolling_slide") or premium_source.contains("gate_leaf_count") or premium_source.contains("Displacement") or premium_source.contains("heightmap_texture"):
		_fail("Premium must be a fully textured Stage 2 gate using the current Metal PBR maps without displacement.")
		return
	for texture_path in PREMIUM_METAL_TEXTURES:
		if not FileAccess.file_exists(texture_path) or load(texture_path) == null:
			_fail("A Premium gate Metal PBR texture is missing or failed to import: " + texture_path)
			return
	if str(premium_gate.get_meta("gate_type", "")) != "premium" or bool(premium_gate.get_meta("geometry_only", true)) or bool(premium_gate.get_meta("textureless", true)) or str(premium_gate.get_meta("phase", "")) != "step_2_textured_geometry" or not bool(premium_gate.get_meta("textures_applied", false)) or str(premium_gate.get_meta("pbr_maps", "")) != "albedo_metallic_normal_roughness_ambient_occlusion_no_displacement" or str(premium_gate.get_meta("gate_motion_mode", "")) != "single_panel_horizontal_rolling_slide_with_curved_entry" or str(premium_gate.get_meta("gate_track_mode", "")) != "scripted_curved_entry_to_parallel_clearance_lane_no_visible_rails":
		_fail("Premium must identify itself as a textured Stage 2 single-panel metal rolling gate.")
		return
	var premium_geometry := premium_gate.find_children("*", "GeometryInstance3D", true, false)
	if premium_geometry.size() < 48 or premium_assembly.get_node_or_null("RollerTrackBase") != null or premium_assembly.get_node_or_null("RollerTrackGuide") != null or premium_assembly.get_node_or_null("RollerTrackGuideBack") != null or premium_assembly.get_node_or_null("RollerRunningRail") != null or premium_assembly.find_children("PremiumEntryRail_*", "MeshInstance3D", true, false).size() != 0:
		_fail("Premium must keep its detailed authored gate geometry while containing no visible guide, running or curved-entry rails.")
		return
	var premium_colour_variants: Array[Color] = []
	var has_box_mesh := false
	var has_cylinder_mesh := false
	var has_sphere_mesh := false
	for geometry_value in premium_geometry:
		var geometry := geometry_value as GeometryInstance3D
		if geometry.material_override != null:
			_fail("Premium gate geometry must use authored textured surface materials, not runtime overrides.")
			return
		var mesh: Mesh = null
		if geometry is MeshInstance3D:
			mesh = (geometry as MeshInstance3D).mesh
		elif geometry is MultiMeshInstance3D:
			var multi := (geometry as MultiMeshInstance3D).multimesh
			mesh = multi.mesh if multi != null else null
		if mesh == null or mesh.get_surface_count() < 1:
			_fail("Every Premium visual must be a scene-authored Mesh or MultiMesh resource.")
			return
		has_box_mesh = has_box_mesh or mesh is BoxMesh
		has_cylinder_mesh = has_cylinder_mesh or mesh is CylinderMesh
		has_sphere_mesh = has_sphere_mesh or mesh is SphereMesh
		for surface_index in range(mesh.get_surface_count()):
			var material := mesh.surface_get_material(surface_index) as StandardMaterial3D
			if material == null or material.albedo_texture == null or material.albedo_texture.resource_path != PREMIUM_METAL_TEXTURES[0]:
				_fail("Every Premium surface must use the current Metal albedo texture.")
				return
			if material.metallic_texture == null or material.metallic_texture.resource_path != PREMIUM_METAL_TEXTURES[1] or not material.normal_enabled or material.normal_texture == null or material.normal_texture.resource_path != PREMIUM_METAL_TEXTURES[2] or material.roughness_texture == null or material.roughness_texture.resource_path != PREMIUM_METAL_TEXTURES[3] or not material.ao_enabled or material.ao_texture == null or material.ao_texture.resource_path != PREMIUM_METAL_TEXTURES[4] or material.heightmap_enabled:
				_fail("Every Premium material must use the full current five-map metal PBR set with displacement disabled.")
				return
			var seen_colour := false
			for existing_colour in premium_colour_variants:
				if existing_colour.is_equal_approx(material.albedo_color):
					seen_colour = true
					break
			if not seen_colour:
				premium_colour_variants.append(material.albedo_color)
	if not has_box_mesh or not has_cylinder_mesh or not has_sphere_mesh or premium_colour_variants.size() < 3:
		_fail("Premium geometry must mix structured panels, sculpted curved metal and rounded hardware with at least three coordinated tint finishes.")
		return
	var premium_panel := premium_gate.get_node_or_null("RollingAssembly/GatePanel") as AnimatableBody3D
	if premium_panel == null or premium_panel.get_parent() != premium_assembly or premium_panel.position.distance_to(Vector3(-3.819614, 0.0, -0.50)) > 0.02 or not is_equal_approx(premium_assembly.position.z, 0.50) or not is_equal_approx(premium_panel.global_position.z, 0.0):
		_fail("Premium must close on the exact fence boundary line, with the offset clearance carriage kept on the 0.50 m parallel plane.")
		return
	if premium_panel == null or not premium_panel.sync_to_physics or premium_panel.collision_layer != 1 or premium_panel.collision_mask != 1 or absf(premium_panel.scale.z - 0.55) > 0.001:
		_fail("Premium must use one physics-synchronized AnimatableBody3D for its entire solid rolling panel.")
		return
	if premium_gate.get_node_or_null("LeftLeaf") != null or premium_gate.get_node_or_null("RightLeaf") != null:
		_fail("Premium must not contain separate left/right moving gate leaves.")
		return
	var premium_backing := premium_panel.get_node_or_null("SolidPanelSkin") as MeshInstance3D
	var premium_backing_mesh := premium_backing.mesh as BoxMesh if premium_backing != null else null
	if premium_backing_mesh == null or premium_backing_mesh.size != Vector3(7.639228, 1.86, 0.16):
		_fail("Premium must have one continuous full-width solid panel with no split at the centre.")
		return

	var premium_street_inset := premium_panel.get_node_or_null("InsetPanelSkin") as MeshInstance3D
	var premium_street_detail := premium_panel.get_node_or_null("CentralInsetFace") as MeshInstance3D
	var premium_inner_design := premium_panel.get_node_or_null("RightDesignSection") as Node3D
	var premium_mirrored_detail := premium_inner_design.get_node_or_null("CentralInsetFace") as MeshInstance3D if premium_inner_design != null else null
	if premium_street_inset == null or premium_panel.to_global(premium_street_inset.position).z >= -0.05 or premium_street_detail == null or premium_panel.to_global(premium_street_detail.position).z >= -0.05 or premium_mirrored_detail == null or premium_inner_design.to_global(premium_mirrored_detail.position).z >= -0.05:
		_fail("Premium's complete front design must keep both panel halves and their diamond detailing on the same outward-facing plane.")
		return

	var premium_back_design := premium_panel.get_node_or_null("BackDesign") as Node3D
	var premium_back_inset := premium_back_design.get_node_or_null("InsetPanelSkin") as MeshInstance3D if premium_back_design != null else null
	var premium_back_detail := premium_back_design.get_node_or_null("CentralInsetFace") as MeshInstance3D if premium_back_design != null else null
	var premium_back_inner_design := premium_back_design.get_node_or_null("RightDesignSection") as Node3D if premium_back_design != null else null
	var premium_back_mirrored_detail := premium_back_inner_design.get_node_or_null("CentralInsetFace") as MeshInstance3D if premium_back_inner_design != null else null
	if premium_back_design == null or premium_back_inset == null or premium_back_detail == null or premium_back_inner_design == null or premium_back_mirrored_detail == null:
		_fail("Premium must have a complete scene-authored reverse-face copy of its front design.")
		return
	if premium_back_design.to_global(premium_back_inset.position).z <= 0.05 or premium_back_design.to_global(premium_back_detail.position).z <= 0.05 or premium_back_inner_design.to_global(premium_back_mirrored_detail.position).z <= 0.05:
		_fail("Premium's reverse-face inset and both diamond-detail sections must face outward on the back.")
		return

	var premium_front_diamond_count := 0
	var premium_back_diamond_count := 0
	for central_face_value in premium_panel.find_children("CentralInsetFace", "MeshInstance3D", true, false):
		var central_face := central_face_value as MeshInstance3D
		if central_face.global_position.z < -0.05:
			premium_front_diamond_count += 1
		elif central_face.global_position.z > 0.05:
			premium_back_diamond_count += 1
	if premium_front_diamond_count != 2 or premium_back_diamond_count != 2:
		_fail("Premium must show the same two-diamond motif on both the front and the back.")
		return

	var premium_back_visuals := premium_back_design.find_children("*", "GeometryInstance3D", true, false)
	var premium_all_visuals := premium_panel.find_children("*", "GeometryInstance3D", true, false)
	if premium_back_visuals.is_empty() or premium_back_visuals.size() * 2 != premium_all_visuals.size() - 5 or premium_back_design.find_children("RollerPivot_*", "Node3D", true, false).size() != 0 or premium_back_design.get_node_or_null("PanelCollision") != null:
		_fail("Premium's reverse face must mirror the complete authored visual assembly without duplicating carriage rollers or collision.")
		return

	var premium_panel_collision := premium_panel.get_node_or_null("PanelCollision") as CollisionShape3D
	var premium_collision_box := premium_panel_collision.shape as BoxShape3D if premium_panel_collision != null else null
	if premium_collision_box == null or premium_collision_box.size != Vector3(7.639228, 1.86, 0.42):
		_fail("Premium must use one full-width collision envelope matching the continuous moving panel.")
		return
	var premium_roller_pivots := premium_panel.find_children("RollerPivot_*", "Node3D", true, false)
	var premium_roller_wheels := premium_panel.find_children("RollerWheel", "MeshInstance3D", true, false)
	if premium_roller_pivots.size() != 4 or premium_roller_wheels.size() != 4:
		_fail("Premium must retain its four concealed carriage rollers while all visible track and entry rails remain removed.")
		return
	for roller_pivot_value in premium_roller_pivots:
		var roller_pivot := roller_pivot_value as Node3D
		if not is_equal_approx(roller_pivot.global_position.z, 0.1705):
			_fail("Premium's mirrored carriage rollers must remain aligned with the moving panel.")
			return
	if premium_panel.get_node_or_null("CentralStructuralStile") == null or premium_panel.get_node_or_null("CentralSpineTrim") == null:
		_fail("Premium's single panel must retain a finished central reinforcement without a two-leaf meeting seam.")
		return
	if premium_panel.get_node_or_null("GoldHorizontalAccent") == null or premium_panel.get_node_or_null("CentralInsetBacking") == null or premium_panel.find_children("CurvedGoldSweep_*", "GeometryInstance3D", true, false).size() < 4:
		_fail("Premium must retain its horizontal metal accent, paired diamond medallions and sculpted flowing scrollwork across the unified panel.")
		return

	for target_name in ["OutsideInteractionTarget", "InsideInteractionTarget"]:
		var target := premium_gate.get_node_or_null(target_name) as Area3D
		if target == null or target.collision_layer != 8 or str(target.get_meta("interaction_type", "")) != "plot_gate":
			_fail("Premium must expose the same two-sided generic plot gate interaction targets.")
			return
	premium_gate.call("set_gate_enabled", false)
	if bool(premium_gate.call("is_gate_enabled")) or str(premium_gate.call("get_interaction_action")) != "":
		_fail("A disabled Premium gate must not offer an Open/Close interaction.")
		return
	premium_gate.call("set_gate_enabled", true)
	if not bool(premium_gate.call("is_gate_enabled")) or str(premium_gate.call("get_interaction_action")) != "Open":
		_fail("Enabling Premium must restore its Open interaction.")
		return
	var premium_closed_position := premium_panel.position
	var premium_roller_target_angle := 7.639228 / 0.085
	premium_gate.call("_apply_gate_travel_distance", 0.30)
	await process_frame
	await physics_frame
	var premium_midpoint_expected := premium_closed_position + Vector3(0.30, 0.0, 0.4375)
	if premium_panel.position.distance_to(premium_midpoint_expected) > 0.02:
		_fail("Premium's scripted curved-entry midpoint mismatch. Actual: %s Expected: %s" % [premium_panel.position, premium_midpoint_expected])
		return
	premium_gate.call("set_gate_open", false, false)
	premium_gate.call("set_gate_open", true, false)
	await process_frame
	await physics_frame
	if premium_panel.position.distance_to(premium_closed_position + Vector3(7.639228, 0.0, 0.50)) > 0.02 or not is_equal_approx(premium_assembly.position.z, 0.50) or not is_equal_approx(premium_panel.global_position.z, 0.50):
		_fail("Premium must finish opening on the 0.50 m parallel clearance lane after following its scripted curved lead-in without visible rails.")
		return
	if premium_panel.rotation.distance_to(Vector3.ZERO) > 0.02:
		_fail("Premium's single rolling panel must keep a fixed orientation without swinging or rotating.")
		return
	for roller_pivot_value in premium_roller_pivots:
		var roller_pivot := roller_pivot_value as Node3D
		if absf(wrapf(roller_pivot.rotation.z - premium_roller_target_angle, -PI, PI)) > 0.05:
			_fail("All four Premium rollers must rotate with the panel's one-direction rolling movement.")
			return
	premium_gate.call("set_gate_open", false, false)
	await process_frame
	await physics_frame
	if premium_panel.position.distance_to(premium_closed_position) > 0.02:
		_fail("Premium's single solid panel must return to its exact closed track position.")
		return

	var elite_scene := load("res://scenes/world/elite_gate_step_1.tscn") as PackedScene
	if elite_scene == null:
		_fail("The authored Elite gate scene could not be loaded.")
		return
	var elite_gate := elite_scene.instantiate() as Node3D
	if elite_gate == null:
		_fail("The Elite gate scene did not instantiate as Node3D.")
		return
	root.add_child(elite_gate)
	await process_frame
	await physics_frame
	var elite_pillars_valid := await _assert_gate_pillar_setup(elite_gate, "SignaturePillars", "WestColumnBody", "EastColumnBody")
	if not elite_pillars_valid:
		return
	var elite_assembly := elite_gate.get_node_or_null("RollingAssembly") as Node3D
	var elite_pillars := elite_gate.get_node_or_null("SignaturePillars") as Node3D
	var west_column := elite_pillars.get_node_or_null("WestColumnBody") as MeshInstance3D if elite_pillars != null else null
	var east_column := elite_pillars.get_node_or_null("EastColumnBody") as MeshInstance3D if elite_pillars != null else null
	if elite_assembly == null or elite_pillars == null or elite_pillars.get_parent() != elite_gate or west_column == null or east_column == null or west_column.get_parent() == elite_assembly or east_column.get_parent() == elite_assembly or west_column.position.distance_to(Vector3(-4.08, 1.0, -0.22)) > 0.01 or east_column.position.distance_to(Vector3(4.08, 1.0, -0.22)) > 0.01 or not is_equal_approx(elite_assembly.position.z, 0.50) or elite_gate.get_node_or_null("OutsideInteractionTarget").get_parent() != elite_gate or elite_gate.get_node_or_null("InsideInteractionTarget").get_parent() != elite_gate:
		_fail("Elite must keep its gate root and interaction targets on the fence boundary while both sliding leaves and the roller track use the same parallel 0.50 m plot-facing clearance plane.")
		return
	var elite_source := FileAccess.get_file_as_string("res://scenes/world/elite_gate_step_1.tscn")
	if elite_source.is_empty() or not elite_source.contains('metadata/phase = "step_2_textured_geometry"') or not elite_source.contains("metadata/textures_applied = true") or elite_source.contains("Displacement") or elite_source.contains("heightmap_texture") or not elite_source.contains('metadata/gate_motion_mode = "dual_leaf_horizontal_rolling_slide_with_curved_entry"') or not elite_source.contains('metadata/gate_primary_material = "metal"') or not elite_source.contains('metadata/gate_accent_material = "gold_metal"') or elite_source.contains("world_glass_fence_material.tres") or not elite_source.contains("res://Textures/EliteGate/Albedo.jpg"):
		_fail("Elite must use the dedicated five-map black-and-gold PBR material without displacement.")
		return
	for texture_path in ELITE_GATE_TEXTURES:
		if not FileAccess.file_exists(texture_path) or load(texture_path) == null:
			_fail("An EliteGate PBR texture is missing or failed to import: " + texture_path)
			return
	if str(elite_gate.get_meta("gate_type", "")) != "elite" or str(elite_gate.get_meta("gate_geometry_stage", "")) != "step_2_textured_geometry" or bool(elite_gate.get_meta("geometry_only", true)) or bool(elite_gate.get_meta("textureless", true)) or not bool(elite_gate.get_meta("textures_applied", false)) or str(elite_gate.get_meta("gate_motion_mode", "")) != "dual_leaf_horizontal_rolling_slide_with_curved_entry" or str(elite_gate.get_meta("gate_track_mode", "")) != "scripted_curved_entry_to_parallel_clearance_lane_no_visible_rails" or str(elite_gate.get_meta("gate_primary_material", "")) != "metal" or str(elite_gate.get_meta("gate_accent_material", "")) != "gold_metal":
		_fail("Elite must identify itself as a textured dual-leaf metal slider with gold detailing.")
		return
	var elite_geometry := elite_gate.find_children("*", "GeometryInstance3D", true, false)
	if elite_geometry.size() < 130 or elite_assembly.get_node_or_null("RollerTrackBase") != null or elite_assembly.get_node_or_null("RollerTrackGuide") != null or elite_assembly.get_node_or_null("RollerTrackGuideBack") != null or elite_assembly.get_node_or_null("RollerRunningRail") != null or elite_assembly.find_children("EliteEntryRail_*", "MeshInstance3D", true, false).size() != 0:
		_fail("Elite must retain the detailed two-leaf sliding assembly with no visible guide, running or curved-entry rails.")
		return
	var elite_has_box := false
	var elite_has_cylinder := false
	var elite_pbr_surface_count := 0
	for geometry_value in elite_geometry:
		var geometry := geometry_value as GeometryInstance3D
		if geometry.material_override != null:
			_fail("Elite visuals must use their authored scene materials, not runtime material overrides.")
			return
		var mesh: Mesh = null
		if geometry is MeshInstance3D:
			mesh = (geometry as MeshInstance3D).mesh
		elif geometry is MultiMeshInstance3D:
			var multi := (geometry as MultiMeshInstance3D).multimesh
			mesh = multi.mesh if multi != null else null
		if mesh == null or mesh.get_surface_count() < 1:
			_fail("Every Elite visual must use an authored mesh with a material surface.")
			return
		elite_has_box = elite_has_box or mesh is BoxMesh
		elite_has_cylinder = elite_has_cylinder or mesh is CylinderMesh
		for surface_index in range(mesh.get_surface_count()):
			var material := mesh.surface_get_material(surface_index) as StandardMaterial3D
			if material == null or material.albedo_texture == null or material.albedo_texture.resource_path != ELITE_GATE_TEXTURES[0]:
				_fail("Every Elite visual surface must use the dedicated EliteGate albedo map.")
				return
			if material.metallic_texture == null or material.metallic_texture.resource_path != ELITE_GATE_TEXTURES[1] or not material.normal_enabled or material.normal_texture == null or material.normal_texture.resource_path != ELITE_GATE_TEXTURES[2] or material.roughness_texture == null or material.roughness_texture.resource_path != ELITE_GATE_TEXTURES[3] or not material.ao_enabled or material.ao_texture == null or material.ao_texture.resource_path != ELITE_GATE_TEXTURES[4] or material.heightmap_enabled:
				_fail("Every Elite visual must use its complete EliteGate Albedo, Metallic, Normal, Roughness and AO PBR set without displacement.")
				return
			elite_pbr_surface_count += 1
	if not elite_has_box or not elite_has_cylinder or elite_pbr_surface_count < 100:
		_fail("Elite must retain solid framed panels, geometric diamond hardware and full PBR surface coverage.")
		return
	if elite_source.contains("CrestShield") or elite_source.contains("SculptedScroll_") or elite_source.contains("SculptedLeaf_"):
		_fail("The old cartoon-like oversized crest and scroll-rod assembly must not return to the Elite design.")
		return
	for leaf_name in ["LeftLeaf", "RightLeaf"]:
		var leaf := elite_gate.get_node_or_null("RollingAssembly/" + leaf_name) as AnimatableBody3D
		if leaf == null or not leaf.sync_to_physics or leaf.collision_layer != 1 or leaf.collision_mask != 1 or absf(leaf.scale.z - 0.55) > 0.001:
			_fail("Both Elite leaves must use independent physics-synchronized collision bodies.")
			return

		var elite_street_detail := leaf.get_node_or_null("FrontCentralSpine") as MeshInstance3D
		if elite_street_detail == null or leaf.to_global(elite_street_detail.position).z >= -0.001:
			_fail("The Elite gate's detailed front face must point out toward the street on both sliding leaves.")
			return

		var backing := leaf.get_node_or_null("SolidPanelSkin") as MeshInstance3D
		var backing_mesh := backing.mesh as BoxMesh if backing != null else null
		if backing_mesh == null or backing_mesh.size != Vector3(3.82, 1.86, 0.16):
			_fail("Each Elite leaf must retain one continuous full-size opaque PBR panel with no gaps.")
			return
		var backing_material := backing_mesh.material as StandardMaterial3D
		if backing_material == null or backing_material.albedo_texture == null or backing_material.albedo_texture.resource_path != ELITE_GATE_TEXTURES[0]:
			_fail("The main full-size Elite gate panel must use the dedicated EliteGate albedo texture.")
			return
		if leaf.find_children("RollerPivot_*", "Node3D", true, false).size() != 2 or leaf.find_children("RollerWheel", "MeshInstance3D", true, false).size() != 2:
			_fail("Each Elite leaf must have two authored rolling-wheel assemblies.")
			return
		for roller_pivot_value in leaf.find_children("RollerPivot_*", "Node3D", true, false):
			var roller_pivot := roller_pivot_value as Node3D
			if not is_equal_approx(roller_pivot.global_position.z, 0.1705):
				_fail("Both Elite leaves must keep their concealed carriage rollers aligned despite the mirrored right leaf.")
				return
		var leaf_collision := leaf.get_node_or_null("LeafCollision") as CollisionShape3D
		var leaf_box := leaf_collision.shape as BoxShape3D if leaf_collision != null else null
		if leaf_box == null or leaf_box.size != Vector3(3.82, 1.86, 0.42):
			_fail("Each Elite leaf must retain its collision envelope matched to the reduced visual depth.")
			return
		if leaf.get_node_or_null("FrontDiamondRib_1") == null or leaf.get_node_or_null("BackDiamondRib_1") == null or leaf.get_node_or_null("FrontFlushBolt_1") == null or leaf.get_node_or_null("BackFlushBolt_1") == null or leaf.get_node_or_null("FrontCenterAccentBand") == null or leaf.get_node_or_null("BackCenterAccentBand") == null:
			_fail("Each Elite leaf must have the three-band motif, central diamond pair and precision hardware on both faces.")
			return
		for detail_value in leaf.get_children():
			if not (detail_value is MeshInstance3D):
				continue
			var front_detail := detail_value as MeshInstance3D
			var front_name := String(front_detail.name)
			if not front_name.begins_with("Front"):
				continue
			var back_name := front_name.replace("Front", "Back")
			var back_detail := leaf.get_node_or_null(back_name) as MeshInstance3D
			if back_detail == null or front_detail.mesh != back_detail.mesh or absf(front_detail.position.x - back_detail.position.x) > 0.001 or absf(front_detail.position.y - back_detail.position.y) > 0.001 or absf(front_detail.position.z + back_detail.position.z) > 0.001:
				_fail("Elite front and back decorative components must be mirrored one-for-one: " + front_name)
				return
		if not is_equal_approx((leaf.get_node("FrontDiamondRib_1") as Node3D).position.x, 2.84) or not is_equal_approx((leaf.get_node("FrontDiamondRib_2") as Node3D).position.x, 3.38):
			_fail("Elite diamond ornaments must sit beside the centre meeting seam like the reference design.")
			return

	var elite_street_pillar_inset := elite_pillars.get_node_or_null("WestColumnGoldInset") as MeshInstance3D
	if elite_street_pillar_inset == null or elite_street_pillar_inset.global_position.z >= -0.22:
		_fail("The Elite gate pillar's gold detail must face the street-side column surface.")
		return

	for target_name in ["OutsideInteractionTarget", "InsideInteractionTarget"]:
		var target := elite_gate.get_node_or_null(target_name) as Area3D
		if target == null or target.collision_layer != 8 or str(target.get_meta("interaction_type", "")) != "plot_gate":
			_fail("Elite must expose the same two-sided generic plot gate interaction targets.")
			return
	elite_gate.call("set_gate_enabled", false)
	if bool(elite_gate.call("is_gate_enabled")) or str(elite_gate.call("get_interaction_action")) != "":
		_fail("A disabled Elite gate must not offer an Open/Close interaction.")
		return
	elite_gate.call("set_gate_enabled", true)
	if not bool(elite_gate.call("is_gate_enabled")) or str(elite_gate.call("get_interaction_action")) != "Open":
		_fail("Enabling Elite must restore its Open interaction.")
		return
	var elite_left := elite_gate.get_node("RollingAssembly/LeftLeaf") as AnimatableBody3D
	var elite_right := elite_gate.get_node("RollingAssembly/RightLeaf") as AnimatableBody3D
	if elite_left.get_parent() != elite_assembly or elite_right.get_parent() != elite_assembly or elite_left.position.distance_to(Vector3(-3.819614, 0.0, -0.50)) > 0.02 or elite_right.position.distance_to(Vector3(3.819614, 0.0, -0.50)) > 0.02 or not is_equal_approx(elite_assembly.position.z, 0.50):
		_fail("Elite must close both leaves on the fence boundary while keeping the parallel clearance track offset behind it.")
		return
	var elite_left_closed := elite_left.position
	var elite_right_closed := elite_right.position
	elite_gate.call("_apply_gate_travel_distance", 0.30)
	await process_frame
	await physics_frame
	var elite_left_midpoint_expected := elite_left_closed + Vector3(-0.30, 0.0, 0.4375)
	var elite_right_midpoint_expected := elite_right_closed + Vector3(0.30, 0.0, 0.4375)
	if elite_left.position.distance_to(elite_left_midpoint_expected) > 0.02 or elite_right.position.distance_to(elite_right_midpoint_expected) > 0.02:
		_fail("Elite lead-in midpoint mismatch. Left actual/expected: %s / %s; Right actual/expected: %s / %s" % [elite_left.position, elite_left_midpoint_expected, elite_right.position, elite_right_midpoint_expected])
		return
	elite_gate.call("set_gate_open", false, false)
	elite_gate.call("set_gate_open", true, false)
	await process_frame
	await physics_frame
	if elite_left.position.distance_to(elite_left_closed + Vector3(-3.82, 0.0, 0.50)) > 0.02 or elite_right.position.distance_to(elite_right_closed + Vector3(3.82, 0.0, 0.50)) > 0.02 or not is_equal_approx(elite_assembly.position.z, 0.50) or not is_equal_approx(elite_left.global_position.z, 0.50) or not is_equal_approx(elite_right.global_position.z, 0.50):
		_fail("Elite must finish opening both leaves on the same 0.50 m parallel clearance lane after their scripted curved lead-ins without visible rails.")
		return
	if elite_left.quaternion.angle_to(Quaternion(Vector3.UP, 0.0)) > 0.02 or elite_right.quaternion.angle_to(Quaternion(Vector3.UP, PI)) > 0.02:
		_fail("Elite leaves must keep their fixed facing and never rotate like swing doors.")
		return
	elite_gate.call("set_gate_open", false, false)
	await process_frame
	await physics_frame
	if elite_left.position.distance_to(elite_left_closed) > 0.02 or elite_right.position.distance_to(elite_right_closed) > 0.02:
		_fail("Elite must return both leaves to their exact closed track positions.")
		return

	var fence_ownership_valid := await _assert_fence_gate_support_ownership()
	if not fence_ownership_valid:
		return
	print("WOOD_GATE_PHYSICS_SMOKE_TEST: PASS (all four gate variants, all four fence variants, 0.05 m gate-pillar visual and physics clearance, gate interaction and moving-leaf physics)")
	quit(0)


func _fail(reason: String) -> void:
	push_error("WOOD_GATE_PHYSICS_SMOKE_TEST: FAIL - " + reason)
	quit(1)



func _assert_gate_pillar_setup(gate: Node3D, assembly_path: String, left_visual_name: String, right_visual_name: String) -> bool:
	var visual_assembly := gate.get_node_or_null(assembly_path) as Node3D
	var left_visual := visual_assembly.get_node_or_null(left_visual_name) as MeshInstance3D if visual_assembly != null else null
	var right_visual := visual_assembly.get_node_or_null(right_visual_name) as MeshInstance3D if visual_assembly != null else null
	var pillar_physics := gate.get_node_or_null("GatePillarPhysics") as StaticBody3D
	if visual_assembly == null or visual_assembly.get_parent() != gate or left_visual == null or right_visual == null or pillar_physics == null or pillar_physics.get_parent() != gate:
		_fail("Every gate must own both fixed visual pillars and their root-level pillar physics body: " + gate.name)
		return false
	if left_visual.position.distance_to(Vector3(-4.08, 1.0, -0.22)) > 0.01 or right_visual.position.distance_to(Vector3(4.08, 1.0, -0.22)) > 0.01:
		_fail("Gate pillar visual centers must align to the shared closed gate boundary: " + gate.name)
		return false
	if pillar_physics.collision_layer != 1 or pillar_physics.collision_mask != 1:
		_fail("Enabled gate pillars must block the player's normal collision layer: " + gate.name)
		return false
	for side in ["Left", "Right"]:
		var collision_node := pillar_physics.get_node_or_null(side + "PillarCollision") as CollisionShape3D
		var box := collision_node.shape as BoxShape3D if collision_node != null else null
		var expected_x := -4.08 if side == "Left" else 4.08
		if box == null or box.size.distance_to(Vector3(0.52, 2.10, 0.52)) > 0.001 or collision_node.position.distance_to(Vector3(expected_x, 1.05, -0.22)) > 0.001 or collision_node.disabled:
			_fail("Each gate-owned pillar needs a fitted, active fixed collider: " + gate.name)
			return false
	if absf((4.08 - 0.26) - 3.819614) > 0.001:
		_fail("The closed leaf edge must meet the inner face of its side pillar: " + gate.name)
		return false
	gate.call("set_gate_enabled", false)
	if pillar_physics.collision_layer != 0 or pillar_physics.collision_mask != 0:
		_fail("Disabling a gate must also disable its two pillar colliders: " + gate.name)
		return false
	for side in ["Left", "Right"]:
		var collision_node := pillar_physics.get_node_or_null(side + "PillarCollision") as CollisionShape3D
		if collision_node == null or not collision_node.disabled:
			_fail("An inactive gate must not leave a pillar collider enabled: " + gate.name)
			return false
	gate.call("set_gate_enabled", true)
	await physics_frame
	if pillar_physics.collision_layer != 1 or pillar_physics.collision_mask != 1:
		_fail("Enabling a gate must restore both pillar colliders: " + gate.name)
		return false
	return true


func _assert_fence_gate_support_ownership() -> bool:
	var cases := [
		{"scene": "res://scenes/world/world_plot_fence_geometry.tscn", "nodes": ["NorthPosts", "NorthPostCaps", "SouthPosts", "SouthPostCaps"], "count": 22, "brick": false, "clearance": ["NorthBoardsNear", "NorthBoardsFar", "NorthRails", "NorthTopCaps", "SouthBoardsNear", "SouthBoardsFar", "SouthRails", "SouthTopCaps"]},
		{"scene": "res://scenes/world/world_plot_metal_fence_geometry.tscn", "nodes": ["NorthPosts", "NorthPostCaps", "SouthPosts", "SouthPostCaps"], "count": 22, "brick": false, "clearance": ["NorthBoardsNear", "NorthBoardsFar", "NorthRails", "SouthBoardsNear", "SouthBoardsFar", "SouthRails"]},
		{"scene": "res://scenes/world/world_plot_glass_fence_geometry.tscn", "nodes": ["NorthSupportPosts", "SouthSupportPosts"], "count": 22, "brick": false, "clearance": ["NorthGlassPanels", "SouthGlassPanels", "NorthPanelClamps", "SouthPanelClamps", "ConcretePavement"]},
		{"scene": "res://scenes/world/brick_fence_step_1.tscn", "nodes": ["FenceGeometry/NorthPilaster", "FenceGeometry/NorthPilasterCap", "FenceGeometry/SouthPilaster", "FenceGeometry/SouthPilasterCap"], "count": 14, "brick": true, "clearance": ["FenceGeometry/WallPanels/NorthWallLeft", "FenceGeometry/WallPanels/NorthWallRight", "FenceGeometry/WallPanels/SouthWallLeft", "FenceGeometry/WallPanels/SouthWallRight", "FenceGeometry/BeltCourse/NorthBeltLeft", "FenceGeometry/BeltCourse/NorthBeltRight", "FenceGeometry/BeltCourse/SouthBeltLeft", "FenceGeometry/BeltCourse/SouthBeltRight", "FenceGeometry/Coping/NorthCopingLeft", "FenceGeometry/Coping/NorthCopingRight", "FenceGeometry/Coping/SouthCopingLeft", "FenceGeometry/Coping/SouthCopingRight"]}
	]
	for test_case in cases:
		var scene_path := str(test_case["scene"])
		var packed := load(scene_path) as PackedScene
		var fence := packed.instantiate() as Node3D if packed != null else null
		if fence == null:
			_fail("A fence scene failed to load for gate-pillar ownership validation: " + scene_path)
			return false
		root.add_child(fence)
		await process_frame
		if not is_equal_approx(float(fence.get_meta("gate_pillar_clearance_metres", -1.0)), 0.05):
			_fail("Every fence finish must declare the shared 0.05 m gate-pillar clearance: " + scene_path)
			return false
		for clearance_path in test_case["clearance"]:
			if not _assert_gate_pillar_visual_clearance(fence, str(clearance_path), scene_path):
				return false
		var fence_physics := fence.get_node_or_null("FencePhysics") as StaticBody3D
		for collision_name in ["North_Left_Collision", "North_Right_Collision", "South_Left_Collision", "South_Right_Collision"]:
			var fence_collision := fence_physics.get_node_or_null(collision_name) as CollisionShape3D if fence_physics != null else null
			var collision_box := fence_collision.shape as BoxShape3D if fence_collision != null else null
			if collision_box == null or absf(fence_collision.position.x) - collision_box.size.x * 0.5 < 4.39:
				_fail("Fence collision must stop outside the complete gate-pillar footprint: " + scene_path + " / " + collision_name)
				return false
		for node_path in test_case["nodes"]:
			var batch := fence.get_node_or_null(str(node_path)) as MultiMeshInstance3D
			var expected_count := int(test_case["count"])
			if batch == null or batch.multimesh == null or batch.multimesh.instance_count != expected_count or batch.multimesh.buffer.size() != expected_count * 12:
				_fail("A fence still owns one or more gate-end supports: " + scene_path + " / " + str(node_path))
				return false
			var buffer: PackedFloat32Array = batch.multimesh.buffer
			for instance_index in range(expected_count):
				var offset := instance_index * 12
				var x := buffer[offset + 3]
				var z := buffer[offset + 11]
				if absf(absf(z) - 55.11) > 0.25:
					continue
				if bool(test_case["brick"]):
					if absf(x) < 6.0:
						_fail("Brick fence piers must stop outside the gate-owned side pillars: " + scene_path)
						return false
				elif absf(absf(x) - 3.819614) < 0.01:
					_fail("A Wood, Metal or Glass fence still owns a post at the gate boundary: " + scene_path)
					return false
		fence.queue_free()
		await process_frame
	return true



func _assert_gate_pillar_visual_clearance(fence: Node3D, node_path: String, scene_path: String) -> bool:
	var node := fence.get_node_or_null(node_path)
	if node is MultiMeshInstance3D:
		var batch := node as MultiMeshInstance3D
		var box := batch.multimesh.mesh as BoxMesh if batch.multimesh != null and batch.multimesh.mesh != null else null
		if box == null:
			_fail("Gate-end fence batches must use measurable authored box geometry: " + scene_path + " / " + node_path)
			return false
		var buffer: PackedFloat32Array = batch.multimesh.buffer
		for instance_index in range(batch.multimesh.instance_count):
			var offset := instance_index * 12
			var x := buffer[offset + 3]
			var z := buffer[offset + 11]
			if absf(absf(z) - 55.11) > 0.35:
				continue
			var x_axis := Vector3(buffer[offset], buffer[offset + 4], buffer[offset + 8])
			var half_width := x_axis.length() * box.size.x * 0.5
			if absf(x) - half_width < 4.39:
				_fail("Fence visual geometry overlaps its gate-owned pillar: " + scene_path + " / " + node_path)
				return false
		return true
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		var box := mesh_node.mesh as BoxMesh if mesh_node.mesh != null else null
		if box == null:
			_fail("Brick gate-end runs must use authored box meshes: " + scene_path + " / " + node_path)
			return false
		var inner_edge := absf(mesh_node.position.x) - box.size.x * absf(mesh_node.scale.x) * 0.5
		if inner_edge < 4.39:
			_fail("Brick wall, belt or coping overlaps its gate-owned pillar: " + scene_path + " / " + node_path)
			return false
		return true
	_fail("A gate-end clearance node is missing: " + scene_path + " / " + node_path)
	return false
