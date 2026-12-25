extends SceneTree

const STANDARD_GATE_METAL_MATERIAL := "res://scenes/world/world_metal_fence_material.tres"
const ELITE_GLASS_TEXTURES := [
	"res://Textures/Glass/Albedo.jpg",
	"res://Textures/Glass/Normal.jpg",
	"res://Textures/Glass/Roughness.jpg",
	"res://Textures/Glass/Ao.jpg"
]
const ELITE_METAL_TEXTURES := [
	"res://Textures/Metal/Albedo.jpg",
	"res://Textures/Metal/Metalic.jpg",
	"res://Textures/Metal/Normal.jpg",
	"res://Textures/Metal/Roughness.jpg",
	"res://Textures/Metal/Ao.jpg"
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
		if box == null or box.size != Vector3(3.82, 1.86, 0.18):
			_fail("Each leaf needs a correctly fitted 3.82 x 1.86 m collision shape.")
			return
		var board_count := 0
		var wood_mesh_count := 0
		for child in leaf.get_children():
			if child is MeshInstance3D:
				var mesh_instance := child as MeshInstance3D
				if mesh_instance.name.begins_with("Board_"):
					board_count += 1
				var material := mesh_instance.mesh.surface_get_material(0) as StandardMaterial3D if mesh_instance.mesh != null else null
				if material != wood_material:
					_fail("Every visible gate component must use the existing shared wood PBR material.")
					return
				wood_mesh_count += 1
		if board_count != 20 or wood_mesh_count != 26:
			_fail("Each leaf must contain 20 boards, three rails, two stiles and one wood brace.")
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
			_fail("Each Standard gate leaf must retain the same fitted collision envelope as the Wood gate.")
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
	if str(premium_gate.get_meta("gate_type", "")) != "premium" or bool(premium_gate.get_meta("geometry_only", true)) or bool(premium_gate.get_meta("textureless", true)) or str(premium_gate.get_meta("phase", "")) != "step_2_textured_geometry" or not bool(premium_gate.get_meta("textures_applied", false)) or str(premium_gate.get_meta("pbr_maps", "")) != "albedo_metallic_normal_roughness_ambient_occlusion_no_displacement" or str(premium_gate.get_meta("gate_motion_mode", "")) != "single_panel_horizontal_rolling_slide_with_curved_entry" or str(premium_gate.get_meta("gate_track_mode", "")) != "curved_entry_transition_to_parallel_clearance_lane_four_rollers":
		_fail("Premium must identify itself as a textured Stage 2 single-panel metal rolling gate.")
		return
	var premium_geometry := premium_gate.find_children("*", "GeometryInstance3D", true, false)
	if premium_geometry.size() < 48 or premium_gate.get_node_or_null("RollingAssembly/RollerTrackBase") == null or premium_gate.get_node_or_null("RollingAssembly/RollerTrackGuide") == null or premium_gate.get_node_or_null("RollingAssembly/RollerTrackGuideBack") == null:
		_fail("Premium must retain a detailed authored geometry assembly on one continuous solid panel and its full-width roller track.")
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
	if premium_panel == null or not premium_panel.sync_to_physics or premium_panel.collision_layer != 1 or premium_panel.collision_mask != 1:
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
	var premium_panel_collision := premium_panel.get_node_or_null("PanelCollision") as CollisionShape3D
	var premium_collision_box := premium_panel_collision.shape as BoxShape3D if premium_panel_collision != null else null
	if premium_collision_box == null or premium_collision_box.size != Vector3(7.639228, 1.86, 0.18):
		_fail("Premium must use one full-width collision envelope matching the continuous moving panel.")
		return
	var premium_roller_pivots := premium_panel.find_children("RollerPivot_*", "Node3D", true, false)
	var premium_roller_wheels := premium_panel.find_children("RollerWheel", "MeshInstance3D", true, false)
	var premium_entry_rails := premium_assembly.find_children("PremiumEntryRail_*", "MeshInstance3D", true, false)
	var premium_track_bed := (premium_assembly.get_node("RollerTrackBase") as MeshInstance3D).mesh as BoxMesh
	var premium_running_rail := (premium_assembly.get_node("RollerRunningRail") as MeshInstance3D).mesh as CylinderMesh
	if premium_roller_pivots.size() != 4 or premium_roller_wheels.size() != 4 or premium_entry_rails.size() != 48 or premium_track_bed == null or not is_equal_approx(premium_track_bed.size.z, 0.32) or premium_running_rail == null or not is_equal_approx(premium_running_rail.top_radius, 0.025):
		_fail("Premium's single panel must ride on four authored rollers spaced across its narrow sculpted track.")
		return
	for roller_pivot_value in premium_roller_pivots:
		var roller_pivot := roller_pivot_value as Node3D
		if not is_equal_approx(roller_pivot.global_position.z, 0.31):
			_fail("Premium's mirrored roller groups must share the same aligned running-rail lane.")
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
		_fail("Premium's lead-in midpoint mismatch. Actual: %s Expected: %s" % [premium_panel.position, premium_midpoint_expected])
		return
	premium_gate.call("set_gate_open", false, false)
	premium_gate.call("set_gate_open", true, false)
	await process_frame
	await physics_frame
	if premium_panel.position.distance_to(premium_closed_position + Vector3(7.639228, 0.0, 0.50)) > 0.02 or not is_equal_approx(premium_assembly.position.z, 0.50) or not is_equal_approx(premium_panel.global_position.z, 0.50):
		_fail("Premium must finish opening on the 0.50 m parallel clearance lane after following its curved entry rail.")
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
	var elite_assembly := elite_gate.get_node_or_null("RollingAssembly") as Node3D
	if elite_assembly == null or not is_equal_approx(elite_assembly.position.z, 0.50) or elite_gate.get_node_or_null("OutsideInteractionTarget").get_parent() != elite_gate or elite_gate.get_node_or_null("InsideInteractionTarget").get_parent() != elite_gate:
		_fail("Elite must keep its gate root and interaction targets on the fence boundary while both sliding leaves and the roller track use the same parallel 0.50 m plot-facing clearance plane.")
		return
	var elite_source := FileAccess.get_file_as_string("res://scenes/world/elite_gate_step_1.tscn")
	if elite_source.is_empty() or not elite_source.contains('metadata/phase = "step_2_textured_geometry"') or not elite_source.contains("metadata/textures_applied = true") or elite_source.contains("Displacement") or elite_source.contains("heightmap_texture") or not elite_source.contains('metadata/gate_motion_mode = "dual_leaf_horizontal_rolling_slide_with_curved_entry"') or not elite_source.contains('metadata/gate_primary_material = "glass"') or not elite_source.contains('metadata/gate_accent_material = "metal"') or not elite_source.contains('path="res://scenes/world/world_glass_fence_material.tres"'):
		_fail("Elite must be a smoked-glass-primary Stage 2 rolling gate with metal accents and no displacement maps.")
		return
	for texture_path in ELITE_GLASS_TEXTURES + ELITE_METAL_TEXTURES:
		if not FileAccess.file_exists(texture_path) or load(texture_path) == null:
			_fail("An Elite gate Glass or Metal PBR texture is missing or failed to import: " + texture_path)
			return
	if str(elite_gate.get_meta("gate_type", "")) != "elite" or str(elite_gate.get_meta("gate_geometry_stage", "")) != "step_2_textured_geometry" or bool(elite_gate.get_meta("geometry_only", true)) or bool(elite_gate.get_meta("textureless", true)) or not bool(elite_gate.get_meta("textures_applied", false)) or str(elite_gate.get_meta("gate_motion_mode", "")) != "dual_leaf_horizontal_rolling_slide_with_curved_entry" or str(elite_gate.get_meta("gate_track_mode", "")) != "curved_entry_transition_to_parallel_clearance_lane_per_leaf_rollers" or str(elite_gate.get_meta("gate_primary_material", "")) != "glass" or str(elite_gate.get_meta("gate_accent_material", "")) != "metal":
		_fail("Elite must identify itself as a textured smoked-glass rolling gate with metal detail finishes.")
		return
	var elite_geometry := elite_gate.find_children("*", "GeometryInstance3D", true, false)
	var elite_entry_rails := elite_assembly.find_children("EliteEntryRail_*", "MeshInstance3D", true, false)
	var elite_track_bed := (elite_assembly.get_node("RollerTrackBase") as MeshInstance3D).mesh as BoxMesh
	var elite_running_rail := (elite_assembly.get_node("RollerRunningRail") as MeshInstance3D).mesh as CylinderMesh
	if elite_geometry.size() < 130 or elite_entry_rails.size() != 48 or elite_track_bed == null or not is_equal_approx(elite_track_bed.size.z, 0.32) or elite_running_rail == null or not is_equal_approx(elite_running_rail.top_radius, 0.025) or elite_gate.get_node_or_null("RollingAssembly/RollerTrackGuide") == null or elite_gate.get_node_or_null("RollingAssembly/RollerTrackGuideBack") == null:
		_fail("Elite must retain a dense, scene-authored architectural assembly across both glass leaves and the roller tracks.")
		return
	var elite_has_box := false
	var elite_has_cylinder := false
	var elite_glass_surface_count := 0
	var elite_metal_surface_count := 0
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
			_fail("Every Elite visual must use a scene-authored mesh with a material surface.")
			return
		elite_has_box = elite_has_box or mesh is BoxMesh
		elite_has_cylinder = elite_has_cylinder or mesh is CylinderMesh
		for surface_index in range(mesh.get_surface_count()):
			var material := mesh.surface_get_material(surface_index) as StandardMaterial3D
			if material == null or material.albedo_texture == null:
				_fail("Every Elite surface must use a textured Glass or Metal material.")
				return
			if material.albedo_texture.resource_path == ELITE_GLASS_TEXTURES[0]:
				elite_glass_surface_count += 1
				if material.normal_texture == null or material.normal_texture.resource_path != ELITE_GLASS_TEXTURES[1] or material.roughness_texture == null or material.roughness_texture.resource_path != ELITE_GLASS_TEXTURES[2] or material.ao_texture == null or material.ao_texture.resource_path != ELITE_GLASS_TEXTURES[3] or material.heightmap_enabled:
					_fail("Elite glass must use the current Glass albedo, normal, roughness and AO maps without displacement.")
					return
			elif material.albedo_texture.resource_path == ELITE_METAL_TEXTURES[0]:
				elite_metal_surface_count += 1
				if material.metallic_texture == null or material.metallic_texture.resource_path != ELITE_METAL_TEXTURES[1] or not material.normal_enabled or material.normal_texture == null or material.normal_texture.resource_path != ELITE_METAL_TEXTURES[2] or material.roughness_texture == null or material.roughness_texture.resource_path != ELITE_METAL_TEXTURES[3] or not material.ao_enabled or material.ao_texture == null or material.ao_texture.resource_path != ELITE_METAL_TEXTURES[4] or material.heightmap_enabled:
					_fail("Elite metal accents must use the full current five-map Metal PBR set without displacement.")
					return
			else:
				_fail("Elite must not contain unrelated or flat-colour visual materials.")
				return
	if not elite_has_box or not elite_has_cylinder or elite_glass_surface_count < 2 or elite_metal_surface_count < 50:
		_fail("Elite must be glass-led with substantial PBR metal detailing and finely authored curved hardware.")
		return
	if elite_source.contains("CrestShield") or elite_source.contains("SculptedScroll_") or elite_source.contains("SculptedLeaf_"):
		_fail("The old cartoon-like oversized crest and scroll-rod assembly must not return to the Elite design.")
		return
	for leaf_name in ["LeftLeaf", "RightLeaf"]:
		var leaf := elite_gate.get_node_or_null("RollingAssembly/" + leaf_name) as AnimatableBody3D
		if leaf == null or not leaf.sync_to_physics or leaf.collision_layer != 1 or leaf.collision_mask != 1:
			_fail("Both Elite leaves must use independent physics-synchronized collision bodies.")
			return
		var backing := leaf.get_node_or_null("SolidPanelSkin") as MeshInstance3D
		var backing_mesh := backing.mesh as BoxMesh if backing != null else null
		if backing_mesh == null or backing_mesh.size != Vector3(3.82, 1.86, 0.16):
			_fail("Each Elite leaf must retain one continuous full-size glass panel with no gaps or see-through openings.")
			return
		var backing_material := backing_mesh.material as StandardMaterial3D
		if backing_material == null or backing_material.albedo_texture == null or backing_material.albedo_texture.resource_path != ELITE_GLASS_TEXTURES[0]:
			_fail("The main full-size Elite gate panel must use the Glass albedo texture as its primary surface.")
			return
		if leaf.find_children("RollerPivot_*", "Node3D", true, false).size() != 2 or leaf.find_children("RollerWheel", "MeshInstance3D", true, false).size() != 2:
			_fail("Each Elite leaf must have two authored rolling-wheel assemblies.")
			return
		for roller_pivot_value in leaf.find_children("RollerPivot_*", "Node3D", true, false):
			var roller_pivot := roller_pivot_value as Node3D
			if not is_equal_approx(roller_pivot.global_position.z, 0.31):
				_fail("Both Elite leaves must place their rollers on the same running-rail lane despite the mirrored right leaf.")
				return
		var leaf_collision := leaf.get_node_or_null("LeafCollision") as CollisionShape3D
		var leaf_box := leaf_collision.shape as BoxShape3D if leaf_collision != null else null
		if leaf_box == null or leaf_box.size != Vector3(3.82, 1.86, 0.18):
			_fail("Each Elite leaf must retain the same fitted collision envelope as the existing gates.")
			return
		if leaf.get_node_or_null("FrontDiamondRib_1") == null or leaf.get_node_or_null("BackDiamondRib_1") == null or leaf.get_node_or_null("FrontFlushBolt_1") == null or leaf.get_node_or_null("BackFlushBolt_1") == null:
			_fail("Each Elite leaf must have finished geometric inlays and precision hardware on both faces.")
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
		_fail("Elite must finish opening both leaves on the same 0.50 m parallel clearance lane after their curved lead-ins.")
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

	print("WOOD_GATE_PHYSICS_SMOKE_TEST: PASS (Wood and Standard regression, textured Premium metal gate plus glass-primary Elite gate, boundary-flush closed poses, curved lead-ins, narrow sculpted rails, solid panels and physics)")
	quit(0)


func _fail(reason: String) -> void:
	push_error("WOOD_GATE_PHYSICS_SMOKE_TEST: FAIL - " + reason)
	quit(1)
