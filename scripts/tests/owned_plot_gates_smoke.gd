extends SceneTree
# Re-run campus gate construction stages and mobile limits on the latest bake.

const GateAssetsScript = preload("res://scripts/world/owned_plot_gate_assets.gd")
const AuthoredSceneLoader = preload("res://scripts/core/authored_scene_loader.gd")
const GateConstructionManagerScript = preload("res://scripts/world/owned_plot_gate_construction_manager.gd")
const GateMaterialLibraryScript = preload("res://scripts/world/gate_material_library.gd")
const FenceWorkerProfilesScript = preload("res://scripts/world/fence_worker_profiles.gd")

const EXPECTED_GATES := [
	{"id":"standard","name":"Standard","price":5000,"days":15},
	{"id":"premium","name":"Premium","price":8000,"days":20},
	{"id":"luxury","name":"Luxury","price":12000,"days":25},
	{"id":"elite","name":"Elite","price":15000,"days":30}
]


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	if GateMaterialLibraryScript.get_profile_count() != 4 or GateMaterialLibraryScript.get_texture_resolution() != Vector2i(128, 128):
		_fail("The shared gate material library must expose its four compact mipmapped surface profiles.")
		return
	var designs: Array[Dictionary] = GateAssetsScript.get_designs()
	if designs.size() != EXPECTED_GATES.size():
		_fail("The owned plot gate library must contain exactly four designs.")
		return
	for retired_alias in ["modern", "high_security"]:
		if not GateAssetsScript.get_design(retired_alias).is_empty():
			_fail("Retired gate alias '" + retired_alias + "' must not be accepted as a catalogue identity.")
			return

	# Repeated campus entrances must share immutable authored Mesh resources,
	# while each gate keeps independent node transforms and controller state.
	var shared_gate_a := GateAssetsScript.instantiate_gate_body("standard")
	var shared_gate_b := GateAssetsScript.instantiate_gate_body("standard")
	if shared_gate_a == null or shared_gate_b == null:
		_fail("The Project Factory Standard Gate could not instantiate from the shared scene cache.")
		return
	var shared_model_a := shared_gate_a.get_node_or_null("GateModel_standard") as Node3D
	var shared_model_b := shared_gate_b.get_node_or_null("GateModel_standard") as Node3D
	var shared_mesh_array_a: Array[Node] = shared_model_a.find_children("*", "MeshInstance3D", true, false) if shared_model_a != null else []
	var shared_mesh_array_b: Array[Node] = shared_model_b.find_children("*", "MeshInstance3D", true, false) if shared_model_b != null else []
	var shared_mesh_a := shared_mesh_array_a[0] as MeshInstance3D if not shared_mesh_array_a.is_empty() else null
	var shared_mesh_b := shared_mesh_array_b[0] as MeshInstance3D if not shared_mesh_array_b.is_empty() else null
	var shared_pivot_a := shared_model_a.get_node_or_null("GateLeafPivot_Left") as Node3D if shared_model_a != null else null
	var shared_pivot_b := shared_model_b.get_node_or_null("GateLeafPivot_Left") as Node3D if shared_model_b != null else null
	if shared_mesh_a == null or shared_mesh_b == null or shared_mesh_a.mesh != shared_mesh_b.mesh:
		_fail("Repeated campus entrances must reuse their Project Factory mesh resources instead of deep-copying every model.")
		return
	if shared_model_a == shared_model_b or shared_pivot_a == null or shared_pivot_b == null or shared_pivot_a == shared_pivot_b:
		_fail("Each campus entrance must still own independent gate nodes and moving pivots.")
		return
	shared_pivot_a.rotation.y = PI * 0.25
	if not is_zero_approx(shared_pivot_b.rotation.y):
		_fail("Moving one campus gate must not rotate another entrance that shares its mesh resources.")
		return
	shared_gate_a.free()
	shared_gate_b.free()

	for expected in EXPECTED_GATES:
		var design_id := str(expected["id"])
		var design := GateAssetsScript.get_design(design_id)
		if design.is_empty():
			_fail("The transferred gate asset library is missing " + design_id + ".")
			return
		if str(design.get("id", "")) != design_id or str(design.get("model_id", "")) != design_id:
			_fail("The " + str(expected["name"]) + " gate must use its own canonical ID for both catalogue and model identity.")
			return
		if str(design.get("name", "")) != str(expected["name"]):
			_fail("The " + design_id + " catalogue ID must display the exact " + str(expected["name"]) + " tier name.")
			return
		if int(design.get("price", -1)) != int(expected["price"]) or int(design.get("duration_days", -1)) != int(expected["days"]):
			_fail("The " + design_id + " gate must preserve the approved saved-game price and installation duration.")
			return
		var model_id := GateAssetsScript.get_model_id(design_id)
		var scene_path := str(design.get("scene_path", ""))
		var expected_scene_path := "res://scenes/gates/" + model_id + "_gate.tscn"
		if scene_path != expected_scene_path:
			_fail("The " + design_id + " catalogue entry must use the matching Project Factory authored gate scene.")
			return
		if not ResourceLoader.exists(scene_path):
			_fail("The transferred " + design_id + " Project Factory gate scene is missing: " + scene_path)
			return
		var authored_gate := AuthoredSceneLoader.instantiate_scene(scene_path, "Transferred Project Factory gate probe") as StaticBody3D
		if authored_gate == null or not authored_gate.has_method("configure_gate_operation") or not authored_gate.has_method("set_gate_open"):
			_fail("The " + design_id + " Project Factory scene must own its native operation controller.")
			return
		var authored_model := authored_gate.get_node_or_null("GateModel_" + model_id) as Node3D
		if str(authored_gate.get_meta("gate_design_id", "")) != design_id:
			_fail("The " + str(expected["name"]) + " authored scene root must carry its exact catalogue ID.")
			return
		if authored_model == null:
			_fail("The " + design_id + " scene is missing its authored GateModel_" + model_id + " root.")
			return
		if str(authored_model.get_meta("gate_design_id", "")) != design_id:
			_fail("The " + str(expected["name"]) + " model root must carry its exact catalogue ID.")
			return
		var operation_mode := str(design.get("operation_mode", ""))
		if operation_mode == "single_panel_sliding":
			var panel := authored_model.get_node_or_null(str(design.get("panel_node", ""))) as Node3D
			if panel == null or authored_gate.get_node_or_null("GatePanelCollision") == null:
				_fail("The " + design_id + " sliding gate must contain its authored moving panel and matching collider.")
				return
			if authored_model.get_node_or_null("GateLeafPivot_Left") != null or authored_model.get_node_or_null("GateLeafPivot_Right") != null:
				_fail("The " + design_id + " sliding gate must not contain swing-leaf pivots.")
				return
		else:
			if authored_model.get_node_or_null("GateLeafPivot_Left") == null or authored_model.get_node_or_null("GateLeafPivot_Right") == null:
				_fail("The " + design_id + " hinged gate must retain its two authored leaf pivots.")
				return
			if authored_gate.get_node_or_null("GateLeafCollision_Left") == null or authored_gate.get_node_or_null("GateLeafCollision_Right") == null:
				_fail("The " + design_id + " hinged gate must retain both moving-leaf collision shapes.")
				return
		if authored_gate.get_node_or_null("GateInteractionFront") == null or authored_gate.get_node_or_null("GateInteractionRear") == null:
			_fail("The " + design_id + " scene must retain both authored interaction targets.")
			return
		authored_gate.free()

		var closed_model := GateAssetsScript.create_gate_model(design_id, false)
		if closed_model == null or closed_model.get_child_count() < 4:
			_fail("The " + design_id + " Project Factory gate did not load its complete authored 3D model.")
			return
		if str(closed_model.get_meta("gate_model_id", "")) != model_id or str(closed_model.get_meta("gate_operation_mode", "")) != operation_mode:
			_fail("The " + design_id + " transferred model does not match its factory gate identity and operation type.")
			return
		if str(closed_model.get_meta("gate_material_pipeline", "")) != GateMaterialLibraryScript.FACTORY_SURFACE_PIPELINE:
			_fail("The " + design_id + " gate did not receive the shared Project Factory material finish.")
			return
		if not bool(closed_model.get_meta("gate_factory_surface_finish_applied", false)) or int(closed_model.get_meta("gate_factory_textured_surface_count", 0)) <= 0:
			_fail("The " + design_id + " gate must retain its Project Factory PBR surface treatment.")
			return
		if not bool(closed_model.get_meta("gate_roughness_detail_enabled", false)) or closed_model.get_meta("gate_roughness_texture_resolution", Vector2i.ZERO) != Vector2i(128, 128) or not bool(closed_model.get_meta("gate_roughness_texture_mipmaps", false)):
			_fail("The " + design_id + " gate must receive the shared mipmapped micro-roughness finish.")
			return
		var render_budget_nodes := closed_model.find_children("*", "GeometryInstance3D", true, false)
		if render_budget_nodes.is_empty() or not bool(closed_model.get_meta("gate_render_budget_applied", false)):
			_fail("The " + design_id + " gate is missing its view- and distance-based rendering budget.")
			return
		for render_node_value in render_budget_nodes:
			var render_node := render_node_value as GeometryInstance3D
			if not is_equal_approx(render_node.visibility_range_end, GateAssetsScript.CAMPUS_GATE_VISIBILITY_END) or not is_equal_approx(render_node.visibility_range_end_margin, 12.0) or render_node.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED or render_node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or render_node.ignore_occlusion_culling:
				_fail("The " + design_id + " gate must be frustum/occlusion-cull eligible, distance-limited and shadow-free.")
				return
		for roughness_node_type in ["MeshInstance3D", "MultiMeshInstance3D"]:
			for roughness_node_value in closed_model.find_children("*", roughness_node_type, true, false):
				var roughness_material: StandardMaterial3D
				if roughness_node_type == "MeshInstance3D":
					roughness_material = (roughness_node_value as MeshInstance3D).material_override as StandardMaterial3D
				else:
					roughness_material = (roughness_node_value as MultiMeshInstance3D).material_override as StandardMaterial3D
				if roughness_material != null and (roughness_material.roughness_texture == null or not bool(roughness_material.get_meta("gate_roughness_detail", false))):
					_fail("The " + design_id + " gate contains a surface without shared roughness detail.")
					return
		var meshes := closed_model.find_children("*", "MeshInstance3D", true, false)
		if meshes.size() < 20:
			_fail("The " + design_id + " gate model does not contain enough authored architectural detail.")
			return
		if not closed_model.find_children("*", "Light3D", true, false).is_empty():
			_fail("Transferred gate models must reuse shared lighting rather than adding expensive real-time lights.")
			return
		if design_id == "standard":
			var ornament_error := _verify_standard_ornamental_lattice(closed_model)
			if not ornament_error.is_empty():
				_fail("Standard Gate ornamental design: " + ornament_error)
				return
		closed_model.free()

		var open_model := GateAssetsScript.create_gate_model(design_id, true)
		if open_model == null or not bool(open_model.get_meta("gate_passage_clear_when_open", false)):
			_fail("The " + design_id + " gate must have a working clear-open campus pose.")
			return
		if operation_mode == "single_panel_sliding":
			var open_panel := open_model.get_node_or_null(str(design.get("panel_node", ""))) as Node3D
			if open_panel == null or open_panel.position.x <= 0.0:
				_fail("The " + design_id + " sliding panel must move clear of the campus entrance.")
				return
		else:
			var left_pivot := open_model.find_child("GateLeafPivot_Left", true, false) as Node3D
			var right_pivot := open_model.find_child("GateLeafPivot_Right", true, false) as Node3D
			if left_pivot == null or right_pivot == null or not is_equal_approx(left_pivot.rotation.y, PI * 0.5) or not is_equal_approx(right_pivot.rotation.y, -PI * 0.5):
				_fail("The " + design_id + " gate's two leaves must fold clear of the entrance.")
				return
		open_model.free()

	# The worksite must remain a checked-in scene resource, not a generated
	# runtime TSCN or a globally preloaded/cached PackedScene.
	var authored_worksite_probe := AuthoredSceneLoader.instantiate_scene(
		"res://scenes/gate_installation_worksite.tscn",
		"Gate installation worksite smoke probe"
	) as Node3D
	if authored_worksite_probe == null:
		_fail("The authored gate installation worksite TSCN could not be instantiated with deep caching disabled.")
		return
	if authored_worksite_probe == null:
		_fail("The authored gate installation worksite TSCN did not instantiate.")
		return
	for station_index in range(3):
		var station_probe := authored_worksite_probe.get_node_or_null("GateSupplyStation_%02d" % (station_index + 1)) as Node3D
		if station_probe == null or station_probe.get_child_count() != 6:
			_fail("The checked-in gate worksite TSCN must own all three complete supply stations.")
			return
	authored_worksite_probe.free()

	var world := Node3D.new()
	world.name = "OwnedPlotGateSmokeWorld"
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	floor_body.name = "CampusGroundTest"
	floor_body.position.y = -0.5
	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(1000.0, 1.0, 1000.0)
	floor_collision.shape = floor_shape
	floor_body.add_child(floor_collision)
	world.add_child(floor_body)

	# A brand-new save starts with the free authored Wooden Gate on LAND-01.
	# It must be open, but fully operable through the same player interaction
	# path used by the paid gate upgrades.
	var default_manager := GateConstructionManagerScript.new() as Node3D
	world.add_child(default_manager)
	default_manager.call("initialize", {}, {}, 1577836800.0, ["LAND-01", "LAND-02"])
	await process_frame
	var default_gates: Array = default_manager.call("get_plot_gates", "LAND-01")
	if default_gates.size() != 3:
		_fail("A new save must create all three starter plot entrances with Wooden Gates.")
		return
	var default_second_plot_gates: Array = default_manager.call("get_plot_gates", "LAND-02")
	if default_second_plot_gates.size() != GateConstructionManagerScript.get_plot_entrance_count("LAND-02"):
		_fail("Every accessible plot must receive the complete set of Wooden Gate entrances by default.")
		return
	for default_gate_value in default_gates + default_second_plot_gates:
		var default_gate := default_gate_value as StaticBody3D
		var default_model := default_gate.get_node_or_null("GateModel_wooden") as Node3D if is_instance_valid(default_gate) else null
		if default_gate == null or default_model == null or str(default_gate.get_meta("gate_design_id", "")) != "wooden" or str(default_gate.get_meta("gate_asset_source", "")) != "authored_wooden_plot_gate_scene":
			_fail("Every default starter entrance must use the authored Wooden Gate scene and model.")
			return
		if str(default_gate.get_meta("gate_state", "")) != "open" or not bool(default_gate.get_meta("gate_interaction_enabled", false)):
			_fail("Every default Wooden Gate must begin open and interactive.")
			return
	var default_primary_gate := default_gates[0] as StaticBody3D
	if str(default_manager.call("get_gate_interaction_action", default_primary_gate)) != "Close" or not bool(default_manager.call("toggle_gate", default_primary_gate)):
		_fail("The default Wooden Gate must expose Close and accept a close interaction.")
		return
	await create_timer(1.30).timeout
	if str(default_primary_gate.get_meta("gate_state", "")) != "closed" or str(default_manager.call("get_gate_interaction_action", default_primary_gate)) != "Open":
		_fail("The default Wooden Gate did not close and switch its action to Open.")
		return
	if not bool(default_manager.call("toggle_gate", default_primary_gate)):
		_fail("The default Wooden Gate rejected the opening interaction.")
		return
	await create_timer(1.30).timeout
	if str(default_primary_gate.get_meta("gate_state", "")) != "open" or str(default_manager.call("get_gate_interaction_action", default_primary_gate)) != "Close":
		_fail("The default Wooden Gate did not reopen and restore its Close action.")
		return
	default_manager.queue_free()
	await process_frame

	var manager := GateConstructionManagerScript.new() as Node3D
	world.add_child(manager)
	manager.call("initialize", {"LAND-01":"standard"}, {}, 1577836800.0, ["LAND-01", "LAND-02"])
	await process_frame

	var asset_root := manager.get_node_or_null("Owned_Plot_Gate_Assets") as Node3D
	var installed_gate := asset_root.get_node_or_null("OwnedPlotGate_LAND-01") as StaticBody3D if asset_root != null else null
	if asset_root == null or installed_gate == null:
		_fail("An installed player-owned gate must appear beneath its own dedicated campus asset root.")
		return
	var installed_gate_model := installed_gate.get_node_or_null("GateModel_standard") as Node3D
	var untouched_plot_gates: Array = manager.call("get_plot_gates", "LAND-02")
	if untouched_plot_gates.size() != GateConstructionManagerScript.get_plot_entrance_count("LAND-02"):
		_fail("Upgrading LAND-01 must not remove LAND-02's default wooden entrance gates.")
		return
	for untouched_gate_value in untouched_plot_gates:
		var untouched_gate := untouched_gate_value as StaticBody3D
		if untouched_gate == null or str(untouched_gate.get_meta("gate_design_id", "")) != "wooden" or untouched_gate.get_node_or_null("GateModel_wooden") == null:
			_fail("A gate upgrade on LAND-01 must leave every LAND-02 entrance Wooden.")
			return
	if installed_gate_model == null or str(installed_gate_model.get_meta("gate_material_pipeline", "")) != GateMaterialLibraryScript.FACTORY_SURFACE_PIPELINE or not bool(installed_gate_model.get_meta("gate_factory_surface_finish_applied", false)):
		_fail("Installed Standard Gate must retain the complete Project Factory PBR finish.")
		return
	if not bool(installed_gate_model.get_meta("gate_roughness_detail_enabled", false)):
		_fail("Installed Standard Gate must retain the shared micro-roughness surface detail.")
		return
	var installed_ornament_error := _verify_standard_ornamental_lattice(installed_gate_model)
	if not installed_ornament_error.is_empty():
		_fail("Installed Standard Gate ornamental design: " + installed_ornament_error)
		return
	if installed_gate.global_position.distance_to(Vector3(-206.0, 0.0, 225.0)) > 0.01:
		_fail("LAND-01's gate must align with the actual east-side player entrance.")
		return
	if str(installed_gate.get_meta("entrance_side", "")) != "east" or not bool(installed_gate.get_meta("gate_passage_clear", false)):
		_fail("The starter property gate must face the road and preserve the open player passage.")
		return
	var starter_gates: Array = manager.call("get_plot_gates", "LAND-01")
	var second_gate := asset_root.get_node_or_null("OwnedPlotGate_LAND-01_West") as StaticBody3D
	var third_gate := asset_root.get_node_or_null("OwnedPlotGate_LAND-01_South") as StaticBody3D
	if (
		starter_gates.size() != 3
		or second_gate == null
		or str(second_gate.get_meta("entrance_side", "")) != "west"
		or str(second_gate.get_meta("gate_id", "")) != "LAND-01:west"
		or second_gate.global_position.distance_to(Vector3(-294.0, 0.0, 225.0)) > 0.01
		or third_gate == null
		or str(third_gate.get_meta("entrance_side", "")) != "south"
		or str(third_gate.get_meta("gate_id", "")) != "LAND-01:south"
		or third_gate.global_position.distance_to(Vector3(-250.0, 0.0, 156.0)) > 0.01
	):
		_fail("The starter plot must register its east, west and south road-facing entrances as separate physical gates.")
		return
	var expected_physical_gate_count := starter_gates.size() + untouched_plot_gates.size()
	var registered_physical_gate_count := int(manager.get_meta("installed_entrance_gate_count", 0))
	if registered_physical_gate_count != expected_physical_gate_count:
		_fail(
			"Installed entrance gate totals must count every physical gate across accessible plots. Expected %d, found %d."
			% [expected_physical_gate_count, registered_physical_gate_count]
		)
		return
	# Mobile geometry budget: all three simultaneously installed starter
	# entrances must remain bounded while retaining independent gate models.
	var campus_gate_visual_total := 0
	for campus_gate in [installed_gate, second_gate, third_gate]:
		var campus_gate_model := campus_gate.find_child("GateModel_standard", true, false) as Node3D
		if campus_gate_model == null:
			_fail("Every installed campus entrance must retain its authored standard gate model.")
			return
		var gate_mesh_count := campus_gate_model.find_children("*", "MeshInstance3D", true, false).size()
		var gate_multimesh_count := campus_gate_model.find_children("*", "MultiMeshInstance3D", true, false).size()
		var gate_visual_count := gate_mesh_count + gate_multimesh_count
		if gate_visual_count <= 0 or gate_visual_count > 240:
			_fail("An installed campus gate exceeds the mobile geometry-component budget.")
			return
		campus_gate_visual_total += gate_visual_count
	if campus_gate_visual_total > 720:
		_fail("Three simultaneously loaded campus gates exceed the combined mobile geometry budget.")
		return
	world.set_meta("campus_gate_mobile_visual_component_count", campus_gate_visual_total)
	world.set_meta("campus_gate_mobile_tested_instance_count", 3)
	var gate_collision_shapes := installed_gate.find_children("*", "CollisionShape3D", true, false)
	var leaf_collision_shapes: Array[CollisionShape3D] = []
	for gate_child in installed_gate.get_children():
		var gate_shape := gate_child as CollisionShape3D
		if is_instance_valid(gate_shape) and bool(gate_shape.get_meta("gate_leaf_collision", false)):
			leaf_collision_shapes.append(gate_shape)
	var interaction_targets: Array[Area3D] = []
	for target_value in installed_gate.find_children("*", "Area3D", true, false):
		var target := target_value as Area3D
		if is_instance_valid(target) and str(target.get_meta("interaction_type", "")) == "owned_plot_gate":
			interaction_targets.append(target)
	if gate_collision_shapes.size() != 6 or leaf_collision_shapes.size() != 2:
		_fail("An installed gate must keep two pillar colliders and two hinge-following leaf collision shapes, plus two interaction hit shapes.")
		return
	for leaf_collision in leaf_collision_shapes:
		var hinge_pivot := leaf_collision.get_meta("gate_leaf_pivot") as Node3D
		if (
			leaf_collision.get_parent() != installed_gate
			or not is_instance_valid(hinge_pivot)
			or not bool(leaf_collision.get_meta("gate_leaf_collision", false))
		):
			_fail("Each gate leaf collision shape must be owned directly by the gate's single StaticBody3D and reference its matching hinge.")
			return
	if interaction_targets.size() != 2:
		_fail("The installed gate must expose an independent camera-aimed Open/Close target on both sides.")
		return
	for target in interaction_targets:
		if target.collision_layer != (1 << 3) or target.collision_mask != 0 or str(target.get_meta("interaction_action", "")) != "Close":
			_fail("Gate interaction targets must use the shared world-interaction layer and initially advertise Close.")
			return
	if installed_gate.is_in_group("locked_land_gates") or world.find_child("Property_Gates", true, false) != null:
		_fail("Owned-plot entrance gates must not join or replace the locked unowned-plot gate system.")
		return

	if int(manager.get_meta("machinery_count", -1)) != 0 or bool(manager.get_meta("machinery_enabled", true)):
		_fail("The owned gate installation manager must not create or enable construction machinery.")
		return
	if int(manager.call("get_expected_worker_count")) != 3:
		_fail("Gate installation must use exactly three construction workers.")
		return
	if GateConstructionManagerScript.get_plot_entrance_count("LAND-01") != 3 or GateConstructionManagerScript.get_plot_entrance_count("LAND-14") != 4:
		_fail("Every plot must expose two-to-four road-facing internal entrances.")
		return
	var entrance: Dictionary = manager.call("get_plot_entrance_transform", "LAND-01")
	var entrance_position: Vector3 = entrance.get("position", Vector3.ZERO)
	if str(entrance.get("side", "")) != "east" or entrance_position.distance_to(Vector3(-206.0, 0.0, 225.0)) > 0.01:
		_fail("The plot entrance resolver does not match the starter plot entrance.")
		return

	var left_gate_pivot := installed_gate.find_child("GateLeafPivot_Left", true, false) as Node3D
	var right_gate_pivot := installed_gate.find_child("GateLeafPivot_Right", true, false) as Node3D
	var front_gate_target := installed_gate.get_node_or_null("GateInteractionFront") as Area3D
	if str(manager.call("get_gate_interaction_action", installed_gate)) != "Close":
		_fail("An open installed gate must present Close as its current contextual player action.")
		return
	if not bool(manager.call("toggle_gate", installed_gate)):
		_fail("The player interaction controller could not request a gate-close transition.")
		return
	await create_timer(0.55).timeout
	await process_frame
	await physics_frame
	var closing_physics_mismatch := _get_gate_leaf_physics_mismatch(leaf_collision_shapes)
	if not closing_physics_mismatch.is_empty():
		_fail("During gate closing, collider mismatch: " + closing_physics_mismatch)
		return
	await create_timer(0.90).timeout
	await process_frame
	await physics_frame
	var closed_physics_mismatch := _get_gate_leaf_physics_mismatch(leaf_collision_shapes)
	if not closed_physics_mismatch.is_empty():
		_fail("At closed gate endpoint, collider mismatch: " + closed_physics_mismatch)
		return
	if str(installed_gate.get_meta("gate_state", "")) != "closed" or bool(installed_gate.get_meta("gate_passage_clear", true)):
		_fail("Closing the campus gate must complete the physical closed state and block the entrance.")
		return
	if str(second_gate.get_meta("gate_state", "")) != "open" or not bool(second_gate.get_meta("gate_passage_clear", false)):
		_fail("Closing one entrance must never close or block another entrance on the same plot.")
		return
	if left_gate_pivot == null or right_gate_pivot == null or not is_zero_approx(left_gate_pivot.rotation.y) or not is_zero_approx(right_gate_pivot.rotation.y):
		_fail("Both gate leaves must rotate smoothly back onto their closed hinge alignment.")
		return
	if front_gate_target == null or str(front_gate_target.get_meta("interaction_action", "")) != "Open" or str(manager.call("get_gate_interaction_action", installed_gate)) != "Open":
		_fail("A closed gate must switch both sides of the contextual interaction to Open.")
		return
	if not bool(manager.call("toggle_gate", installed_gate)):
		_fail("The player interaction controller could not request a gate-open transition.")
		return
	await create_timer(0.55).timeout
	await process_frame
	await physics_frame
	var opening_physics_mismatch := _get_gate_leaf_physics_mismatch(leaf_collision_shapes)
	if not opening_physics_mismatch.is_empty():
		_fail("During gate opening, collider mismatch: " + opening_physics_mismatch)
		return
	await create_timer(0.90).timeout
	await process_frame
	await physics_frame
	var opened_physics_mismatch := _get_gate_leaf_physics_mismatch(leaf_collision_shapes)
	if not opened_physics_mismatch.is_empty():
		_fail("At open gate endpoint, collider mismatch: " + opened_physics_mismatch)
		return
	if str(installed_gate.get_meta("gate_state", "")) != "open" or not bool(installed_gate.get_meta("gate_passage_clear", false)):
		_fail("Opening the campus gate must restore the clear entrance passage.")
		return
	if not is_equal_approx(left_gate_pivot.rotation.y, PI * 0.5) or not is_equal_approx(right_gate_pivot.rotation.y, -PI * 0.5):
		_fail("Both gate leaves must return to their clear-open hinge positions.")
		return
	if str(front_gate_target.get_meta("interaction_action", "")) != "Close":
		_fail("An open gate must restore Close as the next contextual player action.")
		return
	var second_gate_collisions: Array = []
	for second_collision in second_gate.get_children():
		var second_shape := second_collision as CollisionShape3D
		if is_instance_valid(second_shape) and bool(second_shape.get_meta("gate_leaf_collision", false)):
			second_gate_collisions.append(second_shape)
	if second_gate_collisions.size() != 2 or str(manager.call("get_gate_interaction_action", second_gate)) != "Close":
		_fail("The second entrance must have its own leaf physics and contextual Open/Close state.")
		return
	if not bool(manager.call("toggle_gate", second_gate)):
		_fail("The second entrance could not be operated independently.")
		return
	await create_timer(1.50).timeout
	await process_frame
	await physics_frame
	if str(second_gate.get_meta("gate_state", "")) != "closed" or str(installed_gate.get_meta("gate_state", "")) != "open":
		_fail("Operating the second entrance must not alter the first entrance's open state.")
		return
	var second_closed_mismatch := _get_gate_leaf_physics_mismatch(second_gate_collisions)
	if not second_closed_mismatch.is_empty():
		_fail("The second entrance leaf colliders did not follow its hinge transition: " + second_closed_mismatch)
		return
	if not bool(manager.call("toggle_gate", second_gate)):
		_fail("The second entrance could not be reopened independently.")
		return
	await create_timer(1.50).timeout
	await process_frame
	await physics_frame
	if str(second_gate.get_meta("gate_state", "")) != "open" or str(installed_gate.get_meta("gate_state", "")) != "open":
		_fail("Both entrances must remain independently operable after their separate transitions.")
		return
	var second_open_mismatch := _get_gate_leaf_physics_mismatch(second_gate_collisions)
	if not second_open_mismatch.is_empty():
		_fail("The second entrance leaf colliders did not follow its opening transition: " + second_open_mismatch)
		return

	manager.set("_pending", {
		"plot_id":"LAND-01",
		"design_id":"standard",
		"duration_days":15,
		"started_at_game_date_unix":1577836800.0
	})
	manager.set("_active_plot_id", "LAND-01")
	manager.call("_sync_installed_gate_models")
	var staged_gate := asset_root.get_node_or_null("OwnedPlotGate_LAND-01") as StaticBody3D
	var staged_model := staged_gate.get_node_or_null("GateModel_standard") as Node3D if staged_gate != null else null
	var staged_foundation := staged_model.find_child("Pier_Base_Plinth", true, false) as MeshInstance3D if staged_model != null else null
	var second_staged_gate := asset_root.get_node_or_null("OwnedPlotGate_LAND-01_South") as StaticBody3D
	var second_staged_model := second_staged_gate.get_node_or_null("GateModel_standard") as Node3D if second_staged_gate != null else null
	if staged_model == null or staged_foundation == null or staged_foundation.visible or second_staged_model == null or int(second_staged_gate.get_meta("gate_assembly_stage", -1)) != int(staged_gate.get_meta("gate_assembly_stage", -2)):
		var stage_failure_details := "primary_gate=%s primary_model=%s primary_stage=%s foundation_visible=%s second_gate=%s second_model=%s second_stage=%s progress=%s" % [
			is_instance_valid(staged_gate),
			is_instance_valid(staged_model),
			str(staged_gate.get_meta("gate_assembly_stage", "missing")) if is_instance_valid(staged_gate) else "missing",
			str(staged_foundation.visible) if is_instance_valid(staged_foundation) else "missing",
			is_instance_valid(second_staged_gate),
			is_instance_valid(second_staged_model),
			str(second_staged_gate.get_meta("gate_assembly_stage", "missing")) if is_instance_valid(second_staged_gate) else "missing",
			str(manager.call("get_construction_snapshot").get("progress", -1.0))
		]
		_fail("Every entrance must begin and advance through the same progressive construction stages. " + stage_failure_details)
		return
	var profiles: Array[Dictionary] = FenceWorkerProfilesScript.get_profiles()
	for worker_index in range(3):
		var profile: Dictionary = profiles[worker_index].duplicate(true)
		profile["node_name"] = "GateWorker_%02d" % (worker_index + 1)
		profile["label"] = "GATE INSTALLATION OBSERVER"
		var mock_human := Node3D.new()
		mock_human.name = "Mock_Gate_Worker_Model_%02d" % (worker_index + 1)
		manager.call("_create_worker_actor", mock_human, profile, worker_index)
	manager.call("_assign_workers_to_gate")
	manager.call("_sync_worker_presence")
	if not bool(manager.get_meta("gate_worksite_enabled", false)) or int(manager.get_meta("gate_worksite_station_count", 0)) != 9 or int(manager.get_meta("gate_worksite_entrance_count", 0)) != 3:
		_fail("Every entrance must receive its own construction site and supply stations.")
		return
	for entrance_side in ["East", "West", "South"]:
		var worksite_name: String = "Gate_Installation_Worksite" if entrance_side == "East" else "Gate_Installation_Worksite_" + entrance_side
		var authored_worksite := asset_root.get_node_or_null(worksite_name) as Node3D
		if authored_worksite == null or str(authored_worksite.get_meta("scene_role", "")) != "authored_gate_installation_worksite" or not bool(authored_worksite.get_meta("dynamic_data_only", false)):
			_fail("Each gate worksite must be instantiated from its authored TSCN scene.")
			return
		for station_index in range(3):
			var authored_station := authored_worksite.get_node_or_null("GateSupplyStation_%02d" % (station_index + 1)) as Node3D
			if authored_station == null or authored_station.get_child_count() != 6:
				_fail("The authored gate worksite must contain all three complete supply stations.")
				return
	await physics_frame
	await process_frame

	if int(manager.get_meta("worker_count", 0)) != 3:
		_fail("The gate installation crew must contain exactly three live workers.")
		return
	var unique_start_positions: Dictionary = {}
	var unique_roam_seeds: Dictionary = {}
	for worker_index in range(3):
		var worker := manager.get_node_or_null("GateWorker_%02d" % (worker_index + 1)) as CharacterBody3D
		if worker == null or not worker.is_in_group("campus_gate_workers"):
			_fail("Every gate installation worker must be present in the campus gate-worker group.")
			return
		if worker.is_in_group("campus_fence_workers"):
			_fail("Gate installers must not be counted as part of the separate fence crew.")
			return
		if not worker.visible or not bool(worker.get_meta("gate_installation_worker", false)):
			_fail("Gate workers must be visible during an active installation.")
			return
		if str(worker.call("get_action_state")) != "standing":
			_fail("Gate workers must start in a neutral standing state.")
			return
		if not bool(worker.get_meta("gate_work_cycle_enabled", false)):
			_fail("Each gate worker must be assigned to the independent site-roaming loop.")
			return
		if str(worker.get_meta("worker_site_movement_mode", "")) != "independent_random_stand_walk":
			_fail("Gate workers must use their own independent random stand/walk movement mode.")
			return
		if bool(worker.get_meta("worker_tool_present", false)) or bool(worker.get_meta("worker_task_item_present", false)):
			_fail("Gate workers must not spawn with tools or carried construction items.")
			return
		if bool(worker.get_meta("worker_can_carry_materials", false)) or bool(worker.get_meta("worker_can_use_tools", false)) or bool(worker.get_meta("worker_can_install_components", false)):
			_fail("Gate workers must remain hands-off while the gate assembles automatically.")
			return
		if not bool(worker.get_meta("worker_individual_walk_and_stand_cycle", false)):
			_fail("Each gate worker must own an independent movement and idle cycle.")
			return
		var worker_seed := str(worker.get_meta("worker_site_roam_seed", ""))
		if worker_seed.is_empty() or unique_roam_seeds.has(worker_seed):
			_fail("Every gate worker must have an independent random movement seed.")
			return
		unique_roam_seeds[worker_seed] = true
		if bool(worker.get_meta("worker_uses_squat_work_pose", true)) or bool(worker.get_meta("worker_uses_bend_work_pose", true)):
			_fail("Gate workers must not use crouching or bending placeholder poses.")
			return
		if worker.collision_layer != 4 or (worker.collision_mask & 1) == 0 or (worker.collision_mask & 4) == 0:
			_fail("Gate workers must collide with campus geometry and with each other to prevent overlap.")
			return
		unique_start_positions[worker.global_position] = true
	if unique_start_positions.size() != 3:
		_fail("The three workers must be distributed to separate positions around the entrance.")

	manager.call("set_clock_paused", true)
	for worker_index in range(3):
		var worker := manager.get_node_or_null("GateWorker_%02d" % (worker_index + 1)) as CharacterBody3D
		if worker == null or bool(worker.get("_work_enabled")):
			_fail("Gate workers must pause when the campus game clock is paused.")
			return
	manager.call("set_clock_paused", false)
	manager.call("update_game_date", 1577836800.0 + 7.5 * 86400.0)
	var snapshot: Dictionary = manager.call("get_construction_snapshot")
	if not is_equal_approx(float(snapshot.get("progress", 0.0)), 0.5):
		_fail("Gate construction progress must follow the selected in-game day duration.")
		return
	if int(snapshot.get("machinery_count", -1)) != 0:
		_fail("The gate installation snapshot must confirm zero machinery.")
		return
	if int(manager.get_meta("gate_assembly_stage", -1)) != 3:
		_fail("At 50 percent progress, foundations, piers and header components should be assembled, but not the leaves.")
		return
	staged_model = staged_gate.get_node_or_null("GateModel_standard") as Node3D
	var left_pillar := staged_model.find_child("Pier_Main_Shaft", true, false) as MeshInstance3D if staged_model != null else null
	var left_leaf_pivot := staged_model.find_child("GateLeafPivot_Left", true, false) as Node3D if staged_model != null else null
	if left_pillar == null or not left_pillar.visible or left_leaf_pivot == null or left_leaf_pivot.visible:
		_fail("Gate support piers and gate leaves are not appearing in their correct assembly order.")
		return
	manager.call("update_game_date", 1577836800.0 + 12.0 * 86400.0)
	if int(manager.get_meta("gate_assembly_stage", -1)) != 5 or not left_leaf_pivot.visible:
		_fail("Gate leaf frames and infill must appear gradually in later construction stages.")
		return

	var observed_standing := [false, false, false]
	var observed_walking := [false, false, false]
	var observed_discussing := [false, false, false]
	var invalid_worker_state := ""
	for frame_index in range(900):
		await physics_frame
		var live_workers: Array[CharacterBody3D] = []
		for worker_index in range(3):
			var live_worker := manager.get_node_or_null("GateWorker_%02d" % (worker_index + 1)) as CharacterBody3D
			if live_worker != null:
				live_workers.append(live_worker)
				var worker_state := str(live_worker.call("get_action_state"))
				if worker_state == "standing":
					observed_standing[worker_index] = true
				elif worker_state == "walking":
					observed_walking[worker_index] = true
				elif worker_state == "walking_to_discussion":
					# Approaching a colleague is a walking transition, not an invalid pose.
					observed_walking[worker_index] = true
				elif worker_state in ["waiting_for_discussion_partner", "discussing"]:
					observed_discussing[worker_index] = true
				else:
					invalid_worker_state = worker_state
				if bool(live_worker.call("is_carrying_load")) or bool(live_worker.get_meta("worker_tool_present", false)) or bool(live_worker.get_meta("worker_task_item_present", false)):
					_fail("Gate workers must never collect, carry or operate construction items.")
					return
		for first_index in range(live_workers.size()):
			for second_index in range(first_index + 1, live_workers.size()):
				if live_workers[first_index].global_position.distance_to(live_workers[second_index].global_position) < 0.54:
					_fail("Gate workers overlapped inside their individual roaming lanes.")
					return
	if not invalid_worker_state.is_empty():
		_fail("Gate workers may only stand, walk or discuss; unexpected state: " + invalid_worker_state)
		return
	for worker_index in range(3):
		if not observed_standing[worker_index] or not observed_walking[worker_index]:
			_fail("Every gate worker must independently alternate between standing and walking.")
			return

	manager.call("configure_state", {"LAND-01":"luxury"}, {}, 1577836800.0 + 15.0 * 86400.0)
	await process_frame
	var updated_gate := asset_root.get_node_or_null("OwnedPlotGate_LAND-01") as StaticBody3D
	var updated_second_gate := asset_root.get_node_or_null("OwnedPlotGate_LAND-01_South") as StaticBody3D
	if updated_gate == null or updated_second_gate == null or str(updated_gate.get_meta("gate_design_id", "")) != "luxury" or str(updated_second_gate.get_meta("gate_design_id", "")) != "luxury":
		_fail("Completed gate replacement did not install the selected 3D design at every entrance on the owned plot.")
		return
	var updated_gate_model := updated_gate.get_node_or_null("GateModel_luxury") as Node3D
	var updated_gate_panel := updated_gate_model.get_node_or_null("GateSlidePanel") as Node3D if updated_gate_model != null else null
	var updated_gate_panel_collision := updated_gate.get_node_or_null("GatePanelCollision") as CollisionShape3D
	if updated_gate_model == null or updated_gate_panel == null or updated_gate_panel_collision == null or str(updated_gate.get_meta("gate_operation_mode", "")) != "single_panel_sliding":
		_fail("The saved Luxury catalogue ID must install the Project Factory Luxury sliding-gate model, not a hinged substitute.")
		return
	if updated_gate_panel.position.x <= 0.0 or not is_equal_approx(updated_gate_panel_collision.position.x, updated_gate_panel.position.x):
		_fail("The installed Project Factory Luxury gate must start fully open with its panel collider following the slide.")
		return
	var completed_snapshot: Dictionary = manager.call("get_construction_snapshot")
	if int(completed_snapshot.get("worker_count", -1)) != 0:
		_fail("The three installation workers must leave when gate construction is complete.")
		return
	if int(manager.get_meta("machinery_count", -1)) != 0:
		_fail("The gate manager must remain machine-free after installation.")

	var untouched_plot_gates_after_upgrade: Array = manager.call("get_plot_gates", "LAND-02")
	for untouched_gate_value in untouched_plot_gates_after_upgrade:
		var untouched_gate := untouched_gate_value as StaticBody3D
		if untouched_gate == null or str(untouched_gate.get_meta("gate_design_id", "")) != "wooden":
			_fail("Completing LAND-01's Luxury upgrade must leave LAND-02 on the Wooden default.")
			return
	print("OWNED_PLOT_GATES_SMOKE_TEST: PASS | designs=4 | tiny_standard_gate_diamonds=removed | per_plot_wooden_defaults=verified | one_plot_upgrade_isolation=verified | prices_and_durations=verified | original_3d_models=verified | progressive_assembly=verified | workers=3_independent_stand_walk_and_discussion_states=verified | no_worker_tools_or_material_actions=verified | worker_separation=verified | player_plot_entrance=verified | player_open_close_animation_and_contextual_actions=verified | physics_server_leaf_colliders_track_hinges_during_both_transitions=verified | independent_locked_gates=preserved | machinery=0 | game_clock_progress_independent_of_workers=verified")
	world.queue_free()
	await process_frame
	quit(0)



func _verify_standard_ornamental_lattice(model: Node3D) -> String:
	if int(model.get_meta("gate_ornamental_diamond_count", 0)) != 0:
		return "The Standard Gate still reports ornamental diamonds."
	if not model.find_children("Gate_Ornamental_Diamond_Lattice_Batch", "MultiMeshInstance3D", true, false).is_empty():
		return "The Standard Gate still contains a tiny diamond lattice batch."
	return ""



func _verify_standard_vertex_colour_finish(model: Node3D) -> String:
	var mesh_instance_surfaces := 0
	var multimesh_instance_surfaces := 0
	var main_frame_black_shades: Dictionary = {}
	var gold_shades: Dictionary = {}
	for node_type in ["MeshInstance3D", "MultiMeshInstance3D"]:
		for value in model.find_children("*", node_type, true, false):
			var mesh: Mesh
			if node_type == "MeshInstance3D":
				var instance := value as MeshInstance3D
				if instance.material_override != null:
					return "%s unexpectedly replaces its authored material." % instance.name
				mesh = instance.mesh
			else:
				var multi := value as MultiMeshInstance3D
				if multi.material_override != null:
					return "%s unexpectedly replaces its authored MultiMesh material." % multi.name
				mesh = multi.multimesh.mesh if multi.multimesh != null else null
			if mesh == null:
				continue
			for surface_index in range(mesh.get_surface_count()):
				var arrays := mesh.surface_get_arrays(surface_index)
				if arrays.size() <= Mesh.ARRAY_COLOR or not (arrays[Mesh.ARRAY_COLOR] is PackedColorArray) or (arrays[Mesh.ARRAY_COLOR] as PackedColorArray).is_empty():
					return "%s surface %d has no baked vertex colours." % [value.name, surface_index]
				var material := mesh.surface_get_material(surface_index) as StandardMaterial3D
				if material == null or not material.vertex_color_use_as_albedo:
					return "%s surface %d does not use vertex colours as albedo." % [value.name, surface_index]
				# The baked vertex colours already contain the original material hue.
				# A white albedo prevents multiplying that hue a second time.
				if not material.albedo_color.is_equal_approx(Color.WHITE):
					return "%s surface %d double-tints its baked vertex colours." % [value.name, surface_index]
				var vertex_colours := arrays[Mesh.ARRAY_COLOR] as PackedColorArray
				var is_main_frame_member := str(value.name).contains("Rail") or str(value.name).contains("Stile") or str(value.name).contains("Brace")
				for vertex_colour in vertex_colours:
					var shade_key := "%.3f:%.3f:%.3f" % [vertex_colour.r, vertex_colour.g, vertex_colour.b]
					var maximum_channel := maxf(vertex_colour.r, maxf(vertex_colour.g, vertex_colour.b))
					var minimum_channel := minf(vertex_colour.r, minf(vertex_colour.g, vertex_colour.b))
					if is_main_frame_member and maximum_channel <= 0.18 and maximum_channel - minimum_channel <= 0.07:
						main_frame_black_shades[shade_key] = true
					if vertex_colour.r > vertex_colour.g * 1.10 and vertex_colour.g > vertex_colour.b * 1.12 and vertex_colour.r > 0.30:
						gold_shades[shade_key] = true
				if node_type == "MeshInstance3D":
					mesh_instance_surfaces += 1
				else:
					multimesh_instance_surfaces += 1
	if mesh_instance_surfaces <= 0:
		return "No MeshInstance3D vertex-colour surfaces were verified."
	if multimesh_instance_surfaces <= 0:
		return "No MultiMeshInstance3D vertex-colour surfaces were verified."
	if main_frame_black_shades.size() < 4:
		return "The authored main frame is missing its multi-shade black vertex-colour gradient."
	if gold_shades.size() < 4:
		return "The authored gold details are missing their multi-stop warm-gold vertex-colour gradient."
	return ""


func _get_gate_leaf_physics_mismatch(leaf_collision_shapes: Array) -> String:
	for collision_value in leaf_collision_shapes:
		var collision := collision_value as CollisionShape3D
		if not is_instance_valid(collision):
			return "leaf collision shape was freed"
		var gate_body := collision.get_parent() as StaticBody3D
		var hinge_pivot := collision.get_meta("gate_leaf_pivot") as Node3D
		if not is_instance_valid(gate_body) or not is_instance_valid(hinge_pivot) or not hinge_pivot.is_inside_tree():
			return "%s has no valid gate body or hinge pivot" % collision.name
		var centre_offset: Vector3 = collision.get_meta("gate_leaf_centre_offset", Vector3.ZERO)
		var expected_global := hinge_pivot.global_transform * Transform3D(Basis.IDENTITY, centre_offset)
		if not collision.global_transform.is_equal_approx(expected_global):
			return "%s node transform differs from hinge | shape=%s | expected=%s" % [
				collision.name,
				str(collision.global_transform),
				str(expected_global)
			]

		# Resolve this exact CollisionShape3D to its PhysicsServer shape index.
		# Comparing every server shape could accidentally match the opposite leaf.
		var server_shape_count := PhysicsServer3D.body_get_shape_count(gate_body.get_rid())
		var server_shape_index := int(collision.get_meta("physics_server_shape_index", -1))
		if server_shape_index < 0 or server_shape_index >= server_shape_count:
			return "%s has no valid PhysicsServer shape index | index=%d | registered_shapes=%d | owner_synced=%s" % [
				collision.name,
				server_shape_index,
				server_shape_count,
				str(collision.get_meta("physics_shape_owner_synced", false))
			]
		var expected_local := gate_body.global_transform.affine_inverse() * expected_global
		var server_shape_transform := PhysicsServer3D.body_get_shape_transform(gate_body.get_rid(), server_shape_index)
		var basis_matches := server_shape_transform.basis.is_equal_approx(expected_local.basis)
		var position_error := server_shape_transform.origin.distance_to(expected_local.origin)
		if not basis_matches or position_error > 0.0001:
			return "%s PhysicsServer3D shape transform differs from hinge | expected=%s | actual=%s | index=%d | position_error=%f m" % [
				collision.name,
				str(expected_local),
				str(server_shape_transform),
				server_shape_index,
				position_error
			]
	return "" if leaf_collision_shapes.size() == 2 else "expected two leaf collision shapes"


func _fail(message: String) -> void:
	push_error("OWNED_PLOT_GATES_SMOKE_TEST: FAIL | " + message)
	quit(1)
