extends SceneTree

const WORLD := "res://scenes/World.tscn"
const SIDE := 707.1067811865476
const WIDTH := SIDE
const DEPTH := SIDE
const EXPECTED_AREA_SQUARE_METRES := 500000.0
const COLUMNS := 6
const ROWS := 5
const PLOT_COUNT := COLUMNS * ROWS
const ROAD_WIDTH := 24.0
const GATE_FENCE_BOUNDARY_Z := 55.050678
const GATE_TRACK_STANDOFF_METRES := 0.50
const EDGE_MARGIN := 6.0
const PLOT_WIDTH := (WIDTH - 2.0 * EDGE_MARGIN - (COLUMNS + 1) * ROAD_WIDTH) / COLUMNS
const PLOT_DEPTH := (DEPTH - 2.0 * EDGE_MARGIN - (ROWS + 1) * ROAD_WIDTH) / ROWS
const COLUMN_PITCH := PLOT_WIDTH + ROAD_WIDTH
const ROW_PITCH := PLOT_DEPTH + ROAD_WIDTH
const GRASS_COLOR := "res://Textures/Grass/grass_dec_27_basecolor.jpg"
const GRASS_NORMAL := "res://Textures/Grass/grass_dec_27_normal.jpg"
const GRASS_ROUGHNESS := "res://Textures/Grass/grass_dec_27_roughness.jpg"
const GRASS_AO := "res://Textures/Grass/grass_dec_27_ao.jpg"
const GRASS_HEIGHT := "res://Textures/Grass/grass_dec_27_height.jpg"
const ASPHALT_COLOR := "res://Textures/Asphalt/Color.jpg"
const WOOD_FENCE_MATERIAL := "res://scenes/world/world_wood_fence_material.tres"
const WOOD_GATE_MATERIAL := "res://scenes/world/world_wood_gate_material.tres"
const ASPHALT_NORMAL := "res://Textures/Asphalt/NormalGL.jpg"
const ASPHALT_ROUGHNESS := "res://Textures/Asphalt/Roughness.jpg"
const ASPHALT_AO := "res://Textures/Asphalt/AmbientOcclusion.jpg"
var _world: Node3D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load(WORLD) as PackedScene
	if packed == null:
		_fail("World.tscn did not load.")
		return
	_world = packed.instantiate() as Node3D
	if _world == null:
		_fail("World.tscn did not instantiate.")
		return
	root.add_child(_world)
	var initialization_frames := 0
	while str(_world.get_meta("world_initialization_state", "")) == "loading" and initialization_frames < 300:
		await process_frame
		initialization_frames += 1
	if str(_world.get_meta("world_initialization_state", "")) != "complete":
		_fail("World initialization did not reach its ready state within 300 frames.")
		return

	var body := _world.get_node_or_null("WorldGround") as StaticBody3D
	var collision := _world.get_node_or_null("WorldGround/FloorCollision") as CollisionShape3D
	if body == null or collision == null or body.get_child_count() != 1:
		_fail("World must retain its single ground collision without a full-field grass mesh.")
		return
	if not (collision.shape is BoxShape3D) or (collision.shape as BoxShape3D).size != Vector3(WIDTH, 0.5, DEPTH):
		_fail("The floor collision no longer covers the complete 50-hectare World.")
		return

	var plots := _world.get_node_or_null("WorldPlots") as Node3D
	if plots == null or plots.get_child_count() != PLOT_COUNT:
		_fail("World must contain exactly 30 authored rectangular plot surfaces.")
		return

	for index in range(PLOT_COUNT):
		var row := int(floor(float(index) / float(COLUMNS)))
		var column := index % COLUMNS
		var plot_id := "WORLD-%02d" % (index + 1)
		var plot := plots.get_node_or_null("Plot_%02d" % (index + 1)) as Node3D
		if plot == null or str(plot.get_meta("plot_id", "")) != plot_id:
			_fail("The authored plot is missing or has an incorrect ID: " + plot_id)
			return
		if plot.get_child_count() != 1:
			_fail("Each plot must remain an authored grass surface; the shared fence network is batched at World level: " + plot_id)
			return
		var ground := plot.get_node_or_null("PlotGround") as MeshInstance3D
		if ground == null or not (ground.mesh is PlaneMesh):
			_fail("The grass PlaneMesh is missing from " + plot_id)
			return
		if (ground.mesh as PlaneMesh).size != Vector2.ONE:
			_fail("The reusable plot ground mesh changed its unit dimensions: " + plot_id)
			return
		var material := ground.material_override as StandardMaterial3D
		if material == null or material.albedo_texture != load(GRASS_COLOR):
			_fail("The Grass Albedo map is missing from " + plot_id)
			return
		if not material.normal_enabled or material.normal_texture != load(GRASS_NORMAL):
			_fail("The Grass Normal map is missing from " + plot_id)
			return
		if material.roughness_texture != load(GRASS_ROUGHNESS) or not material.ao_enabled or material.ao_texture != load(GRASS_AO):
			_fail("The Grass Roughness or AO map is missing from " + plot_id)
			return
		if not material.heightmap_enabled or material.heightmap_texture != load(GRASS_HEIGHT):
			_fail("The Grass Height map is missing from " + plot_id)
			return
		if not is_equal_approx(plot.scale.x, PLOT_WIDTH) or not is_equal_approx(plot.scale.z, PLOT_DEPTH):
			_fail("Plot dimensions do not match the enlarged 6 x 5 layout: " + plot_id)
			return
		var expected_x := -SIDE * 0.5 + EDGE_MARGIN + ROAD_WIDTH + PLOT_WIDTH * 0.5 + float(column) * COLUMN_PITCH
		var expected_z := -SIDE * 0.5 + EDGE_MARGIN + ROAD_WIDTH + PLOT_DEPTH * 0.5 + float(row) * ROW_PITCH
		if not is_equal_approx(plot.position.x, expected_x) or not is_equal_approx(plot.position.z, expected_z):
			_fail("Plot position does not align with the connected street grid: " + plot_id)
			return

	var world_fences := _world.get_node_or_null("WorldPlotFences") as Node3D
	if world_fences == null or world_fences.get_child_count() != PLOT_COUNT:
		_fail("World must keep one textureless authored fence perimeter for each of its 30 plots.")
		return
	if str(world_fences.get_meta("source_design_scene", "")) != "res://scenes/world/wooden_fence_step_1.tscn" or not bool(world_fences.get_meta("textures_applied", false)) or str(world_fences.get_meta("material", "")) != WOOD_FENCE_MATERIAL:
		_fail("World plot fences must retain the Stage 2 Wood PBR material.")
		return

	var expected_wood_material := load(WOOD_FENCE_MATERIAL) as StandardMaterial3D
	var expected_gate_material := load(WOOD_GATE_MATERIAL) as StandardMaterial3D
	if expected_wood_material == null or expected_gate_material == null:
		_fail("The Wood PBR fence or dedicated gate material failed to load.")
		return
	var gate_count := 0
	for plot_fence_value in world_fences.get_children():
		var plot_fence := plot_fence_value as Node3D
		if plot_fence == null:
			_fail("An authored plot fence root is not a Node3D.")
			return
		var north_gate := plot_fence.get_node_or_null("NorthWoodGate") as Node3D
		var south_gate := plot_fence.get_node_or_null("SouthWoodGate") as Node3D
		if plot_fence.get_node_or_null("NorthWoodGate") == null or plot_fence.get_node_or_null("SouthWoodGate") == null:
			_fail("Every plot must have default wooden gates fitted into both north and south openings: " + plot_fence.name)
			return
		for gate_variant_name in ["NorthStandardGate", "SouthStandardGate", "NorthPremiumGate", "SouthPremiumGate", "NorthEliteGate", "SouthEliteGate"]:
			if plot_fence.get_node_or_null(gate_variant_name) != null:
				_fail("A non-default gate was eagerly instantiated in " + plot_fence.name + ": " + gate_variant_name)
				return
		for gate_value in [north_gate, south_gate]:
			var gate := gate_value as Node3D
			if str(gate.get_meta("gate_type", "")) != "wood" or not bool(gate.get_meta("gate_default_for_plot_openings", false)) or bool(gate.call("is_gate_open")):
				_fail("Every plot opening must start with its own closed default wooden gate.")
				return
			var outside_target := gate.get_node_or_null("OutsideInteractionTarget") as Area3D
			var inside_target := gate.get_node_or_null("InsideInteractionTarget") as Area3D
			if outside_target == null or inside_target == null or outside_target.collision_layer != 8 or inside_target.collision_layer != 8 or str(outside_target.get_meta("interaction_type", "")) != "plot_wood_gate" or str(inside_target.get_meta("interaction_type", "")) != "plot_wood_gate":
				_fail("Each wooden gate must expose working interaction targets from both sides.")
				return
			gate_count += 1
	var first_gate := world_fences.get_node("PlotFence_01/NorthWoodGate") as Node3D
	var first_board := first_gate.get_node_or_null("LeftLeaf/Board_01") as MeshInstance3D
	var timber_material := first_board.get_active_material(0) as StandardMaterial3D if first_board != null and first_board.mesh != null else null
	if gate_count != PLOT_COUNT * 2 or int(world_fences.get_meta("wood_gate_count", 0)) != gate_count:
		_fail("All thirty plots must retain exactly sixty authored wooden gates.")
		return
	if int(world_fences.get_meta("standard_gate_count", -1)) != 0 or int(world_fences.get_meta("premium_gate_count", -1)) != 0 or int(world_fences.get_meta("elite_gate_count", -1)) != 0:
		_fail("Non-default gate variants must not be instantiated until a plot selects them.")
		return
	if timber_material == null or timber_material.albedo_texture != expected_wood_material.albedo_texture or timber_material.normal_texture != expected_wood_material.normal_texture or timber_material.roughness_texture != expected_wood_material.roughness_texture or timber_material.ao_texture != expected_wood_material.ao_texture or timber_material.albedo_color != expected_gate_material.albedo_color or timber_material.albedo_color == expected_wood_material.albedo_color:
		_fail("The wooden gate must use the same four Wood PBR maps with its own darker tint, leaving the fence material unchanged.")
		return

	var interaction_manager := _world.get_node_or_null("WorldInteractionManager") as Node
	var interaction_button := _world.get_node_or_null("WorldControlsLayer/WorldControls/WorldInteractionButton") as Button
	var player := _world.get_node_or_null("PlayerCharacter") as CharacterBody3D
	var camera_pivot := _world.get_node_or_null("PlayerCharacter/FirstPersonCameraPivot") as Node3D
	if interaction_manager == null or interaction_button == null or player == null or camera_pivot == null:
		_fail("World must provide the shared contextual gate interaction manager and its glass action button.")
		return
	if interaction_button.get_meta("button_visual_design", "") != "plot_worksite_glass_round" or interaction_button.custom_minimum_size != Vector2(64.0, 64.0) or str(interaction_button.get_meta("control_side", "")) != "right" or interaction_button.visible:
		_fail("The hidden contextual gate action must use the same 64 px right-side glass button as the World controls.")
		return
	player.velocity = Vector3.ZERO
	player.global_position = first_gate.global_position + Vector3(0.0, 0.0, -2.0)
	player.reset_physics_interpolation()
	var outside_gate_target := first_gate.get_node("OutsideInteractionTarget") as Area3D
	camera_pivot.look_at(outside_gate_target.global_position, Vector3.UP)
	# Let the teleported player/camera transforms and physics query space settle
	# before resolving the camera-centre interaction ray.
	await process_frame
	await physics_frame
	interaction_manager.call("refresh_target")
	if not interaction_button.visible or interaction_button.text != "Open":
		_fail("Approaching and looking toward a closed plot gate must reveal the Open action.")
		return
	interaction_button.pressed.emit()
	if not bool(first_gate.call("is_gate_open")) or interaction_button.text != "Close":
		_fail("The contextual button must animate the two gate leaves open and switch its action to Close.")
		return
	interaction_button.pressed.emit()
	if bool(first_gate.call("is_gate_open")) or interaction_button.text != "Open":
		_fail("The same contextual button must close the wooden gate and restore the Open action.")
		return

	var change_button := _world.get_node_or_null("WorldFloorChangeControls/FloorChangePanel/FloorChangeContent/ChangeFloorButton") as Button
	var first_plot := _world.get_node_or_null("WorldPlots/Plot_01") as Node3D
	var first_standard_gate: Node3D
	var first_south_standard_gate: Node3D
	var first_premium_gate: Node3D
	var first_south_premium_gate: Node3D
	var second_plot_wood_gate := world_fences.get_node_or_null("PlotFence_02/NorthWoodGate") as Node3D
	var second_plot_standard_gate := world_fences.get_node_or_null("PlotFence_02/NorthStandardGate") as Node3D
	var second_plot_premium_gate := world_fences.get_node_or_null("PlotFence_02/NorthPremiumGate") as Node3D
	var first_elite_gate: Node3D
	var first_south_elite_gate: Node3D
	var second_plot_elite_gate := world_fences.get_node_or_null("PlotFence_02/NorthEliteGate") as Node3D
	if change_button == null or first_plot == null or second_plot_wood_gate == null or second_plot_standard_gate != null or second_plot_premium_gate != null or second_plot_elite_gate != null:
		_fail("The default World gate set must contain only Wood on each plot.")
		return
	if not bool(_world.call("set_gate_change_mode", "standard_gate")):
		_fail("The World must accept the selected Standard gate from Plot Worksite.")
		return
	player.global_position = first_plot.global_position + Vector3(0.0, 0.5, 0.0)
	player.velocity = Vector3.ZERO
	await process_frame
	_world.call("_update_floor_change_button_state")
	if change_button.disabled:
		_fail("Selecting Standard Gate must arm the shared Change button while the player is inside Plot 01.")
		return
	change_button.pressed.emit()
	if not await _wait_for_world_meta("last_gate_changed_type", "standard_gate"):
		_fail("Threaded Standard gate loading did not finish for Plot_01.")
		return
	first_standard_gate = world_fences.get_node_or_null("PlotFence_01/NorthStandardGate") as Node3D
	first_south_standard_gate = world_fences.get_node_or_null("PlotFence_01/SouthStandardGate") as Node3D
	if first_standard_gate == null or first_south_standard_gate == null:
		_fail("The Standard gate was not fitted on demand to Plot_01.")
		return
	var first_wood_gate := world_fences.get_node_or_null("PlotFence_01/NorthWoodGate") as Node3D
	var first_south_wood_gate := world_fences.get_node_or_null("PlotFence_01/SouthWoodGate") as Node3D
	if first_standard_gate == null or first_wood_gate == null or first_south_wood_gate == null or not first_standard_gate.visible or first_wood_gate.visible or not first_south_standard_gate.visible or first_south_wood_gate.visible:
		_fail("Applying Standard Gate must replace both Wood openings on the selected plot only.")
		return
	if not bool(first_standard_gate.call("is_gate_enabled")) or first_wood_gate.call("is_gate_enabled") or not bool(first_south_standard_gate.call("is_gate_enabled")) or first_south_wood_gate.call("is_gate_enabled"):
		_fail("Standard gate physics must activate on both sides while both replaced Wood gates are disabled.")
		return
	if not second_plot_wood_gate.visible or world_fences.get_node_or_null("PlotFence_02/NorthStandardGate") != null:
		_fail("Changing Plot 01 must leave Plot 02's original Wood gates untouched and must not load its unused Standard gate.")
		return
	if not bool(first_plot.get_meta("gate_finish_changed", false)) or str(first_plot.get_meta("gate_type", "")) != "standard_gate":
		_fail("The changed plot must record its selected Standard gate finish.")
		return

	player.global_position = first_standard_gate.global_position + Vector3(0.0, 0.0, -2.0)
	camera_pivot.look_at(first_standard_gate.get_node("OutsideInteractionTarget").global_position, Vector3.UP)
	await process_frame
	await physics_frame
	interaction_manager.call("refresh_target")
	if not interaction_button.visible or interaction_button.text != "Open":
		_fail("The active Standard gate must use the existing World contextual Open interaction.")
		return
	interaction_button.pressed.emit()
	if not bool(first_standard_gate.call("is_gate_open")) or interaction_button.text != "Close":
		_fail("The Standard gate must open and update the shared contextual action to Close.")
		return
	interaction_button.pressed.emit()
	if bool(first_standard_gate.call("is_gate_open")) or interaction_button.text != "Open":
		_fail("The Standard gate must close and restore the shared contextual action to Open.")
		return

	var premium_scene := load("res://scenes/world/premium_gate_step_1.tscn") as PackedScene
	var premium_probe := premium_scene.instantiate() as Node3D if premium_scene != null else null
	if premium_probe == null or str(premium_probe.get_meta("gate_type", "")) != "premium":
		_fail("The Premium gate must remain an authored separate gate model.")
		return
	premium_probe.free()
	if not bool(_world.call("set_gate_change_mode", "premium_gate")):
		_fail("The World must accept the selected Premium gate from Plot Worksite.")
		return
	player.global_position = first_plot.global_position + Vector3(0.0, 0.5, 0.0)
	player.velocity = Vector3.ZERO
	await process_frame
	_world.call("_update_floor_change_button_state")
	if change_button.disabled:
		_fail("Selecting Premium Gate must arm the shared Change button while the player is inside Plot 01.")
		return
	change_button.pressed.emit()
	if not await _wait_for_world_meta("last_gate_changed_type", "premium_gate"):
		_fail("Threaded Premium gate loading did not finish for Plot_01.")
		return
	first_premium_gate = world_fences.get_node_or_null("PlotFence_01/NorthPremiumGate") as Node3D
	first_south_premium_gate = world_fences.get_node_or_null("PlotFence_01/SouthPremiumGate") as Node3D
	if first_premium_gate == null or first_south_premium_gate == null:
		_fail("The Premium gates were not fitted on demand to Plot_01.")
		return
	if not _has_plot_facing_gate_clearance(first_premium_gate, "north") or not _has_plot_facing_gate_clearance(first_south_premium_gate, "south"):
		_fail("Both Premium openings must keep their root and interaction targets on the exact fence boundary while the rolling assembly is offset 0.50 m inward, parallel to the fence.")
		return
	var first_north_wood_for_premium := world_fences.get_node_or_null("PlotFence_01/NorthWoodGate") as Node3D
	var first_south_wood_for_premium := world_fences.get_node_or_null("PlotFence_01/SouthWoodGate") as Node3D
	if not first_premium_gate.visible or not first_south_premium_gate.visible or not bool(first_premium_gate.call("is_gate_enabled")) or not bool(first_south_premium_gate.call("is_gate_enabled")):
		_fail("Applying Premium Gate must activate both openings on the selected plot.")
		return
	if first_north_wood_for_premium.visible or first_south_wood_for_premium.visible or first_standard_gate.visible or first_south_standard_gate.visible:
		_fail("Applying Premium Gate must disable both Wood and Standard alternatives on the selected plot.")
		return
	if world_fences.get_node_or_null("PlotFence_02/NorthPremiumGate") != null:
		_fail("Changing Plot 01 must not load Plot 02's unused Premium gate.")
		return
	if str(first_plot.get_meta("gate_type", "")) != "premium_gate" or str(_world.get_meta("last_gate_changed_type", "")) != "premium_gate":
		_fail("World must record the selected Premium gate on the changed plot.")
		return
	player.global_position = first_premium_gate.global_position + Vector3(0.0, 0.0, -2.0)
	camera_pivot.look_at(first_premium_gate.get_node("OutsideInteractionTarget").global_position, Vector3.UP)
	await process_frame
	await physics_frame
	interaction_manager.call("refresh_target")
	if not interaction_button.visible or interaction_button.text != "Open":
		_fail("The active Premium gate must use the same contextual Open interaction.")
		return
	interaction_button.pressed.emit()
	if not bool(first_premium_gate.call("is_gate_open")) or interaction_button.text != "Close":
		_fail("The Premium gate must open and update the shared contextual action to Close.")
		return
	interaction_button.pressed.emit()
	if bool(first_premium_gate.call("is_gate_open")) or interaction_button.text != "Open":
		_fail("The Premium gate must close and restore the shared contextual action to Open.")
		return
	first_premium_gate.call("set_gate_open", false, false)
	await process_frame
	await physics_frame
	var premium_panel := first_premium_gate.get_node("RollingAssembly/GatePanel") as AnimatableBody3D
	var premium_assembly := first_premium_gate.get_node("RollingAssembly") as Node3D
	var premium_closed_local := premium_panel.position
	if not is_equal_approx(premium_panel.global_position.z, first_premium_gate.global_position.z) or not is_equal_approx(premium_panel.position.z, -GATE_TRACK_STANDOFF_METRES):
		_fail("Premium must begin closed with its panel exactly on the fence boundary, not on the offset clearance lane.")
		return
	first_premium_gate.call("set_gate_open", true, false)
	await process_frame
	await physics_frame
	if premium_panel.position.distance_to(premium_closed_local + Vector3(7.639228, 0.0, 0.50)) > 0.02 or not is_equal_approx(premium_panel.global_position.z, first_premium_gate.global_position.z + GATE_TRACK_STANDOFF_METRES) or not is_equal_approx(premium_assembly.position.z, GATE_TRACK_STANDOFF_METRES) or not is_equal_approx(first_premium_gate.position.z, -GATE_FENCE_BOUNDARY_Z):
		_fail("Premium must follow the curved lead-in into the 0.50 m inward clearance lane while its gate root stays anchored to the fence boundary.")
		return
	first_premium_gate.call("set_gate_open", false, false)
	await process_frame
	await physics_frame
	if premium_panel.position.distance_to(premium_closed_local) > 0.02 or not is_equal_approx(premium_panel.global_position.z, first_premium_gate.global_position.z):
		_fail("Premium must return flush to the exact fence boundary when closed.")
		return

	var elite_scene := load("res://scenes/world/elite_gate_step_1.tscn") as PackedScene
	var elite_source := FileAccess.get_file_as_string("res://scenes/world/elite_gate_step_1.tscn")
	if elite_scene == null or elite_source.is_empty() or not elite_source.contains('metadata/phase = "step_2_textured_geometry"') or not elite_source.contains("metadata/textureless = false") or not elite_source.contains("metadata/textures_applied = true") or not elite_source.contains('metadata/gate_primary_material = "metal"') or not elite_source.contains('metadata/gate_accent_material = "gold_metal"') or elite_source.contains("res://scenes/world/world_glass_fence_material.tres") or not elite_source.contains("res://Textures/EliteGate/1Albedo.jpg") or not elite_source.contains("res://Textures/EliteGate/1AO.jpg") or not elite_source.contains('[node name="SignaturePillars" type="Node3D" parent="."]'):
		_fail("Elite must load as the solid black-and-gold Stage 2 slider with the dedicated EliteGate PBR maps and fixed signature pillars.")
		return
	if not bool(_world.call("set_gate_change_mode", "elite_gate")):
		_fail("The World must accept the selected Elite gate from Plot Worksite.")
		return
	player.global_position = first_plot.global_position + Vector3(0.0, 0.5, 0.0)
	player.velocity = Vector3.ZERO
	await process_frame
	_world.call("_update_floor_change_button_state")
	if change_button.disabled:
		_fail("Selecting Elite Gate must arm the shared Change button while the player is inside Plot 01.")
		return
	change_button.pressed.emit()
	if not await _wait_for_world_meta("last_gate_changed_type", "elite_gate"):
		_fail("Threaded Elite gate loading did not finish for Plot_01.")
		return
	first_elite_gate = world_fences.get_node_or_null("PlotFence_01/NorthEliteGate") as Node3D
	first_south_elite_gate = world_fences.get_node_or_null("PlotFence_01/SouthEliteGate") as Node3D
	if first_elite_gate == null or first_south_elite_gate == null or str(first_elite_gate.get_meta("gate_type", "")) != "elite":
		_fail("The authored Elite gates were not fitted on demand with their identity preserved.")
		return
	if not _has_plot_facing_gate_clearance(first_elite_gate, "north") or not _has_plot_facing_gate_clearance(first_south_elite_gate, "south"):
		_fail("Both Elite openings must keep their root and interaction targets on the exact fence boundary while both rolling leaves use a 0.50 m inward parallel track.")
		return
	if not first_elite_gate.visible or not first_south_elite_gate.visible or not bool(first_elite_gate.call("is_gate_enabled")) or not bool(first_south_elite_gate.call("is_gate_enabled")):
		_fail("Applying Elite Gate must activate both openings on the selected plot.")
		return
	if first_wood_gate.visible or first_south_wood_gate.visible or first_standard_gate.visible or first_south_standard_gate.visible or first_premium_gate.visible or first_south_premium_gate.visible:
		_fail("Applying Elite Gate must disable Wood, Standard and Premium alternatives on both openings.")
		return
	if world_fences.get_node_or_null("PlotFence_02/NorthEliteGate") != null:
		_fail("Changing Plot 01 must not load Plot 02's unused Elite gate.")
		return
	if str(first_plot.get_meta("gate_type", "")) != "elite_gate" or str(_world.get_meta("last_gate_changed_type", "")) != "elite_gate":
		_fail("World must record the selected Elite gate on the changed plot.")
		return
	player.global_position = first_elite_gate.global_position + Vector3(0.0, 0.0, -2.0)
	camera_pivot.look_at(first_elite_gate.get_node("OutsideInteractionTarget").global_position, Vector3.UP)
	await process_frame
	await physics_frame
	interaction_manager.call("refresh_target")
	if not interaction_button.visible or interaction_button.text != "Open":
		var elite_target := first_elite_gate.get_node("OutsideInteractionTarget") as Area3D
		var elite_target_shape := elite_target.get_node("OutsideInteractionShape") as CollisionShape3D
		print("ELITE INTERACTION DEBUG: resolution=", str(interaction_manager.get_meta("last_target_resolution", "")), " action=", str(interaction_manager.get_meta("current_action", "")), " target=", str(interaction_manager.get_meta("current_target_name", "")), " layer=", elite_target.collision_layer, " monitorable=", elite_target.monitorable, " shape_disabled=", elite_target_shape.disabled, " player=", player.global_position, " target_position=", elite_target.global_position, " camera_pivot=", camera_pivot.global_position)
		_fail("The active Elite gate must use the same contextual Open interaction.")
		return
	interaction_button.pressed.emit()
	if not bool(first_elite_gate.call("is_gate_open")) or interaction_button.text != "Close":
		_fail("The Elite gate must open and update the shared contextual action to Close.")
		return
	interaction_button.pressed.emit()
	if bool(first_elite_gate.call("is_gate_open")) or interaction_button.text != "Open":
		_fail("The Elite gate must close and restore the shared contextual action to Open.")
		return
	first_elite_gate.call("set_gate_open", false, false)
	await process_frame
	await physics_frame
	var elite_assembly := first_elite_gate.get_node("RollingAssembly") as Node3D
	var elite_left_leaf := first_elite_gate.get_node("RollingAssembly/LeftLeaf") as AnimatableBody3D
	var elite_right_leaf := first_elite_gate.get_node("RollingAssembly/RightLeaf") as AnimatableBody3D
	var elite_left_closed := elite_left_leaf.position
	var elite_right_closed := elite_right_leaf.position
	if not is_equal_approx(elite_left_leaf.global_position.z, first_elite_gate.global_position.z) or not is_equal_approx(elite_right_leaf.global_position.z, first_elite_gate.global_position.z) or not is_equal_approx(elite_left_leaf.position.z, -GATE_TRACK_STANDOFF_METRES) or not is_equal_approx(elite_right_leaf.position.z, -GATE_TRACK_STANDOFF_METRES):
		_fail("Elite must begin closed with both leaves aligned exactly on the fence boundary.")
		return
	first_elite_gate.call("set_gate_open", true, false)
	await process_frame
	await physics_frame
	if elite_left_leaf.position.distance_to(elite_left_closed + Vector3(-3.82, 0.0, 0.50)) > 0.02 or elite_right_leaf.position.distance_to(elite_right_closed + Vector3(3.82, 0.0, 0.50)) > 0.02 or not is_equal_approx(elite_left_leaf.global_position.z, first_elite_gate.global_position.z + GATE_TRACK_STANDOFF_METRES) or not is_equal_approx(elite_right_leaf.global_position.z, first_elite_gate.global_position.z + GATE_TRACK_STANDOFF_METRES) or not is_equal_approx(elite_assembly.position.z, GATE_TRACK_STANDOFF_METRES) or not is_equal_approx(first_elite_gate.position.z, -GATE_FENCE_BOUNDARY_Z):
		_fail("Elite must follow both curved lead-ins into the 0.50 m inward clearance lane while the root stays anchored at the fence boundary.")
		return
	first_elite_gate.call("set_gate_open", false, false)
	await process_frame
	await physics_frame
	if elite_left_leaf.position.distance_to(elite_left_closed) > 0.02 or elite_right_leaf.position.distance_to(elite_right_closed) > 0.02 or not is_equal_approx(elite_left_leaf.global_position.z, first_elite_gate.global_position.z) or not is_equal_approx(elite_right_leaf.global_position.z, first_elite_gate.global_position.z):
		_fail("Elite must return both leaves flush to the fence boundary without gaps when closed.")
		return

	if not bool(_world.call("set_gate_change_mode", "wood_gate")):
		_fail("The World must allow a plot to switch back to Wood.")
		return
	player.global_position = first_plot.global_position + Vector3(0.0, 0.5, 0.0)
	await process_frame
	_world.call("_update_floor_change_button_state")
	if change_button.disabled:
		_fail("Selecting Wood must arm the same one-plot Change control.")
		return
	change_button.pressed.emit()
	if not first_wood_gate.visible or first_standard_gate.visible or first_premium_gate.visible or first_elite_gate.visible or not first_south_wood_gate.visible or first_south_standard_gate.visible or first_south_premium_gate.visible or first_south_elite_gate.visible or not bool(first_wood_gate.call("is_gate_enabled")) or bool(first_standard_gate.call("is_gate_enabled")) or bool(first_premium_gate.call("is_gate_enabled")) or bool(first_elite_gate.call("is_gate_enabled")) or not bool(first_south_wood_gate.call("is_gate_enabled")) or bool(first_south_standard_gate.call("is_gate_enabled")) or bool(first_south_premium_gate.call("is_gate_enabled")) or bool(first_south_elite_gate.call("is_gate_enabled")):
		_fail("Switching back to Wood must restore both openings and disable Standard, Premium and Elite alternatives.")
		return
	if str(_world.get_meta("last_gate_changed_type", "")) != "wood_gate":
		_fail("World must record the most recent per-plot gate change.")
		return

	var roads := _world.get_node_or_null("World_Asphalt_Road_Network") as Node3D
	if roads == null:
		_fail("The authored asphalt road scene is missing.")
		return
	var horizontal := roads.get_node_or_null("HorizontalRoads") as MultiMeshInstance3D
	var vertical := roads.get_node_or_null("VerticalRoads") as MultiMeshInstance3D
	if horizontal == null or vertical == null or horizontal.multimesh == null or vertical.multimesh == null:
		_fail("The authored asphalt MultiMesh road surfaces are missing.")
		return
	if horizontal.multimesh.instance_count != ROWS + 1 or vertical.multimesh.instance_count != (COLUMNS + 1) * ROWS:
		_fail("The authored asphalt scene does not contain all 41 road segments for the 6 x 5 plot grid.")
		return
	var horizontal_mesh := horizontal.multimesh.mesh as PlaneMesh
	var vertical_mesh := vertical.multimesh.mesh as PlaneMesh
	if horizontal_mesh == null or vertical_mesh == null or not is_equal_approx(horizontal_mesh.size.x, WIDTH - 2.0 * EDGE_MARGIN) or not is_equal_approx(horizontal_mesh.size.y, ROAD_WIDTH) or not is_equal_approx(vertical_mesh.size.x, ROAD_WIDTH) or not is_equal_approx(vertical_mesh.size.y, PLOT_DEPTH):
		_fail("The authored asphalt corridors are not twice as wide or no longer align with the enlarged plots.")
		return
	var road_material := horizontal.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
	var vertical_material := vertical.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
	if road_material == null or road_material.albedo_texture == null or road_material.albedo_texture.resource_path != ASPHALT_COLOR or vertical_material == null or vertical_material.albedo_texture == null or vertical_material.albedo_texture.resource_path != ASPHALT_COLOR:
		_fail("The uploaded Asphalt026C color map is not assigned to the road surface.")
		return
	if not road_material.normal_enabled or road_material.normal_texture == null or road_material.normal_texture.resource_path != ASPHALT_NORMAL or not vertical_material.normal_enabled or vertical_material.normal_texture == null or vertical_material.normal_texture.resource_path != ASPHALT_NORMAL:
		_fail("The uploaded Asphalt026C normal map is not assigned to the road surface.")
		return
	if road_material.roughness_texture == null or road_material.roughness_texture.resource_path != ASPHALT_ROUGHNESS or not road_material.ao_enabled or road_material.ao_texture == null or road_material.ao_texture.resource_path != ASPHALT_AO or vertical_material.roughness_texture == null or vertical_material.roughness_texture.resource_path != ASPHALT_ROUGHNESS or not vertical_material.ao_enabled or vertical_material.ao_texture == null or vertical_material.ao_texture.resource_path != ASPHALT_AO:
		_fail("The uploaded Asphalt026C roughness or AO map is not assigned to the road surface.")
		return
	if int(roads.get_meta("road_corridor_count", 0)) != 13 or int(roads.get_meta("road_intersection_count", 0)) != 42 or not is_equal_approx(float(roads.get_meta("road_width_metres", 0.0)), ROAD_WIDTH):
		_fail("The asphalt grid does not preserve all 13 corridors, 42 junctions and 24-metre roads.")
		return
	if int(roads.get_meta("asphalt_surface_quad_count", 0)) != 41 or int(roads.get_meta("road_perimeter_side_count", 0)) != 4:
		_fail("The asphalt mesh is missing a plot-to-plot corridor or one of its four outer perimeter roads.")
		return
	var road_edge := -SIDE * 0.5 + EDGE_MARGIN
	if not is_equal_approx(float(roads.position.x), 0.0) or not is_equal_approx(float(roads.position.z), 0.0):
		_fail("The authored asphalt network is not aligned to the World origin.")
		return

	var world_dimensions: Vector2 = _world.get_meta("world_dimensions_metres", Vector2.ZERO)
	var world_area_square_metres := float(_world.get_meta("world_area_square_metres", 0.0))
	var world_area_hectares := float(_world.get_meta("world_area_hectares", 0.0))
	if world_dimensions != Vector2(SIDE, SIDE) or not is_equal_approx(world_area_square_metres, EXPECTED_AREA_SQUARE_METRES) or not is_equal_approx(world_area_hectares, 50.0):
		_fail("The World dimensions or area metadata do not describe a 50-hectare square.")
		return
	if _world.get_node_or_null("GrassGround") != null or _world.get_node_or_null("GrassShrubField") != null or _world.get_node_or_null("RockyGround") != null:
		_fail("An old full-field grass or legacy ground node remains.")
		return

	print("WORLD_GRASS_SPAWN_SMOKE_TEST: PASS (30 authored grass plots, 60 default Wood gates and Standard, Premium and Elite gates loaded only when selected, one-plot Wood/Standard/Premium/Elite switching, contextual Wood/Standard/Premium/Elite open/close interaction, solid black-and-gold Elite slider with fixed columns and EliteGate PBR maps, textured timber fence perimeters, current Grass PBR maps, 13 asphalt corridors, 41 road segments, 24-metre roads, 50-hectare floor collision)")
	_finish(0)



func _has_plot_facing_gate_clearance(gate: Node3D, side: String) -> bool:
	if not is_instance_valid(gate) or side not in ["north", "south"]:
		return false
	var assembly := gate.get_node_or_null("RollingAssembly") as Node3D
	var outside_target := gate.get_node_or_null("OutsideInteractionTarget") as Area3D
	var inside_target := gate.get_node_or_null("InsideInteractionTarget") as Area3D
	var expected_boundary_z := -GATE_FENCE_BOUNDARY_Z if side == "north" else GATE_FENCE_BOUNDARY_Z
	var expected_yaw := 0.0 if side == "north" else PI
	var expected_inward_world_z := gate.global_position.z + (GATE_TRACK_STANDOFF_METRES if side == "north" else -GATE_TRACK_STANDOFF_METRES)
	return assembly != null and is_equal_approx(assembly.position.z, GATE_TRACK_STANDOFF_METRES) and is_equal_approx(gate.position.z, expected_boundary_z) and absf(wrapf(gate.rotation.y - expected_yaw, -PI, PI)) < 0.001 and is_equal_approx(assembly.global_position.z, expected_inward_world_z) and outside_target != null and inside_target != null and outside_target.get_parent() == gate and inside_target.get_parent() == gate and is_equal_approx(float(gate.get_meta("gate_track_standoff_metres", -1.0)), GATE_TRACK_STANDOFF_METRES) and str(gate.get_meta("gate_track_plane", "")) == "plot_facing_parallel_clearance_plane"


func _wait_for_world_meta(meta_name: String, expected_value: String, max_frames: int = 600) -> bool:
	for _frame_index in range(max_frames):
		if str(_world.get_meta(meta_name, "")) == expected_value:
			return true
		await process_frame
	return str(_world.get_meta(meta_name, "")) == expected_value



func _fail(reason: String) -> void:
	push_error("WORLD_GRASS_SPAWN_SMOKE_TEST: FAIL - " + reason)
	_finish(1)


func _finish(code: int) -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		_world = null
	await process_frame
	await process_frame
	RenderingServer.force_sync()
	quit(code)
