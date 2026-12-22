extends Node3D

signal back_requested
signal setup_progress(message: String, progress: float)
signal setup_completed
signal game_clock_toggle_requested
signal worksite_launch_requested(worksite_id: String)
signal research_launch_requested(research_id: String)
signal project_launch_requested
signal staff_launch_requested(staff_screen_id: String)
signal building_placement_confirmed(placement: Dictionary)
signal building_placement_cancelled(payment_id: String)
signal building_placement_alert_requested(title_text: String, message_text: String)

const JoystickScript = preload("res://scripts/world/campus_joystick.gd")
const HumanoidStepUpController = preload("res://scripts/world/humanoid_step_up_controller.gd")
const WorldInteractionManagerScript = preload("res://scripts/world/world_interaction_manager.gd")
const CampusBuildingPlacementManagerScript = preload("res://scripts/world/campus_building_placement_manager.gd")
const OwnedPlotGateConstructionManagerScript = preload("res://scripts/world/owned_plot_gate_construction_manager.gd")
const AuthoredSceneLoader = preload("res://scripts/core/authored_scene_loader.gd")
const CAMPUS_LAND_PLOTS_SCENE_PATH := "res://scenes/campus_land_plots.tscn"
const CampusBuildingConstructionManagerScript = preload("res://scripts/world/campus_building_construction_manager.gd")
const CampusEnvironmentProfile = preload("res://scripts/world/campus_environment_profile.gd")

const CAMPUS_WIDTH := 800.0
const CAMPUS_DEPTH := 600.0
const HALF_WIDTH := CAMPUS_WIDTH * 0.5
const HALF_DEPTH := CAMPUS_DEPTH * 0.5
const WALK_SPEED_MAX := 2.5
const RUN_SPEED_MAX := 5.5
const WALK_ACCELERATION := 16.0
const RUN_ACCELERATION := 18.0
const MOVEMENT_DECELERATION := 20.0
const WALK_CAMERA_FOV := 78.0
const RUN_CAMERA_FOV := 78.0
const CAMERA_FOV_RESPONSE := 8.0
const CAMPUS_CAMERA_FAR := 300.0
const CAMPUS_FOG_START := 245.0
const CAMPUS_FOG_END := 300.0
const TREE_CHUNK_VISIBILITY_END := 270.0
const GRAVITY := 9.8
const FIRST_PERSON_EYE_HEIGHT := 1.62
const BENT_EYE_HEIGHT := 1.02
const STANDING_CAPSULE_HEIGHT := 1.84
const BENT_CAPSULE_HEIGHT := 1.10
const JUMP_VELOCITY := 4.8
const CAMERA_SENSITIVITY := 0.004675
const CAMERA_DRAG_THRESHOLD_PIXELS := 9.0
const DOOR_INTERACTION_RADIUS := 2.8
const WORLD_INTERACTION_COLLISION_LAYER := 1 << 3
const BUILDING_PLOT_EDGE_CLEARANCE_METRES := 2.5

const CAMPUS_SECTION_NAMES := [
	"Main Entrance & Reception",
	"Administration & Corporate Offices",
	"Staff Facilities, Cafeteria & Recreation",
	"Parking, Roads & Transport",
	"Research & Technology",
	"Production & Operations",
	"Logistics, Warehouses & Loading",
	"Landscaping, Green Spaces & Utilities",
	"Expansion Zone A",
	"Expansion Zone B",
	"Innovation Hub",
	"Future Projects",
	"R&D Extension",
	"Manufacturing Expansion",
	"Global Business Hub",
	"Special Projects"
]
const CAMPUS_SECTION_SHORT_NAMES := [
	"Main Entrance & Reception",
	"Corporate Offices",
	"Staff & Recreation",
	"Parking & Transport",
	"Research & Technology",
	"Production & Operations",
	"Logistics & Warehouses",
	"Green Spaces & Utilities",
	"Expansion Zone A",
	"Expansion Zone B",
	"Innovation Hub",
	"Future Projects",
	"R&D Extension",
	"Manufacturing Expansion",
	"Global Business Hub",
	"Special Projects"
]
const CAMPUS_GRID_COLUMNS := 8
const CAMPUS_GRID_ROWS := 4
const SECTION_COLUMN_CENTERS := [-250.0, -350.0, -50.0, -150.0, 150.0, 50.0, 350.0, 250.0]
const SECTION_ROW_CENTERS := [225.0, 75.0, -75.0, -225.0]
const SECTION_HALF_WIDTH := 44.0
const SECTION_HALF_DEPTH := 69.0
const INTERNAL_ROAD_WIDTH := 12.0
const CENTRAL_DIVIDING_AISLE_WIDTH := INTERNAL_ROAD_WIDTH
const ROAD_VERTICAL_CENTERS := [-300.0, -200.0, -100.0, 0.0, 100.0, 200.0, 300.0]
const ROAD_HORIZONTAL_CENTERS := [-150.0, 0.0, 150.0]
const STARTER_LAND_PARCEL_ID := "LAND-01"
const STARTER_PLOT_SPAWN_POSITION := Vector3(-202.0, 0.0, 225.0)
const LAND_PARCEL_COUNT := 32

@export_storage var land_parcels: Array[Dictionary] = []
@export_storage var active_land_parcel_id := STARTER_LAND_PARCEL_ID
@export_storage var player: CharacterBody3D
@export_storage var player_camera: Camera3D
@export_storage var player_collision_shape: CollisionShape3D
@export_storage var movement_joystick: Control
@export_storage var sprint_button: Button
@export_storage var jump_button: Button
@export_storage var bend_button: Button
@export_storage var world_interaction_button: Button
@export_storage var building_placement_confirm_button: Button
@export_storage var building_placement_cancel_button: Button
@export_storage var building_placement_rotate_left_button: Button
@export_storage var building_placement_rotate_right_button: Button
@export_storage var building_entrance_pink_button: Button
@export_storage var building_entrance_yellow_button: Button
@export_storage var building_entrance_hint_label: Label
@export_storage var world_interaction_manager: Node
@export_storage var interaction_proximity_sensor: Area3D
@export_storage var sprint_requested := false
@export_storage var bend_requested := false
@export_storage var camera_eye_height := FIRST_PERSON_EYE_HEIGHT
@export_storage var camera_touch_start_position := Vector2.ZERO
@export_storage var camera_touch_dragging := false
@export_storage var camera_touch_look_enabled := false
@export_storage var world_touch_index := -1
@export_storage var world_touch_start_position := Vector2.ZERO
@export_storage var world_touch_dragging := false
@export_storage var mouse_look_start_position := Vector2.ZERO
@export_storage var mouse_look_dragging := false
@export_storage var building_placement_manager: Node
@export_storage var building_construction_manager: Node3D
@export_storage var _configured_building_projects: Array = []
@export_storage var _deferred_building_construction_ids: Dictionary = {}
@export_storage var _configured_building_game_date_unix := 1577836800.0
@export_storage var building_placement_hint_label: Label
@export_storage var last_campus_building_placement: Dictionary = {}
@export_storage var overlay_root: Control
@export_storage var career_company_name := "YOUR COMPANY"
@export_storage var career_insignia_texture: Texture2D
@export_storage var career_balance_text := "$10,000,000"
@export_storage var career_date_text := "1st Jan 2020"
@export_storage var career_clock_paused := false
@export_storage var career_overlay_requested_visible := false
@export_storage var career_company_label: Label
@export_storage var career_identity_card: PanelContainer
@export_storage var career_balance_label: Label
@export_storage var career_date_label: Label
@export_storage var career_clock_button: Button
@export_storage var owned_plot_gate_construction_manager: Node
@export_storage var configured_owned_plot_gates: Dictionary = {}
@export_storage var configured_pending_owned_plot_gate: Dictionary = {}
@export_storage var configured_game_date_unix := 1577836800.0
@export_storage var configured_game_clock_paused := false

# Cache the view direction so a stationary camera does not rebuild its basis every frame.
var _camera_look_direction_cached := Vector3.ZERO
var _camera_look_direction_cache_valid := false

@export_storage var camera_yaw := -PI * 0.5
@export_storage var camera_pitch := 0.0
@export_storage var camera_touch_index := -1
@export_storage var mouse_look_active := false


func configure_career_hud(
	company_name: String,
	insignia_texture: Texture2D,
	balance_text: String,
	date_text: String,
	clock_paused: bool
) -> void:
	career_company_name = company_name
	career_insignia_texture = insignia_texture
	career_balance_text = balance_text
	career_date_text = date_text
	career_clock_paused = clock_paused
	configured_game_clock_paused = clock_paused


func update_career_hud(
	company_name: String,
	balance_text: String,
	date_text: String,
	clock_paused: bool
) -> void:
	if career_company_name != company_name:
		career_company_name = company_name
		if is_instance_valid(career_company_label):
			career_company_label.text = career_company_name
			career_company_label.tooltip_text = career_company_name
			_update_career_identity_card_width()
	if career_balance_text != balance_text:
		career_balance_text = balance_text
		if is_instance_valid(career_balance_label):
			career_balance_label.text = career_balance_text
	if career_date_text != date_text:
		career_date_text = date_text
		if is_instance_valid(career_date_label):
			career_date_label.text = career_date_text
	if career_clock_paused != clock_paused:
		career_clock_paused = clock_paused
		if is_instance_valid(career_clock_button):
			career_clock_button.text = "▶  PLAY" if career_clock_paused else "Ⅱ  PAUSE"
		if is_instance_valid(owned_plot_gate_construction_manager):
			owned_plot_gate_construction_manager.call("set_clock_paused", career_clock_paused)




func get_active_land_parcel_id() -> String:
	return active_land_parcel_id





func configure_owned_plot_gate_state(installed_gates: Dictionary, pending_gate: Dictionary, game_date_unix: float) -> void:
	configured_owned_plot_gates = installed_gates.duplicate(true)
	configured_pending_owned_plot_gate = pending_gate.duplicate(true)
	configured_game_date_unix = game_date_unix
	if is_instance_valid(owned_plot_gate_construction_manager):
		owned_plot_gate_construction_manager.call("configure_state", configured_owned_plot_gates, configured_pending_owned_plot_gate, configured_game_date_unix, _get_accessible_plot_ids_for_gate_manager())
		owned_plot_gate_construction_manager.call("set_clock_paused", configured_game_clock_paused)


func update_owned_plot_gate_clock(game_date_unix: float) -> void:
	configured_game_date_unix = game_date_unix
	if is_instance_valid(owned_plot_gate_construction_manager):
		owned_plot_gate_construction_manager.call("update_game_date", game_date_unix)


func configure_land_parcels(parcel_values: Array, selected_parcel_id: String) -> void:
	land_parcels.clear()
	for parcel_value in parcel_values:
		if parcel_value is Dictionary:
			land_parcels.append(parcel_value.duplicate(true))
	_ensure_default_land_parcels()
	active_land_parcel_id = selected_parcel_id if _is_land_parcel_accessible(selected_parcel_id) else STARTER_LAND_PARCEL_ID


func _get_plot_display_name(section_index: int, short_name: bool) -> String:
	var parent_index := clampi(floori(float(section_index) / 2.0), 0, CAMPUS_SECTION_SHORT_NAMES.size() - 1)
	var parent_name: String = CAMPUS_SECTION_SHORT_NAMES[parent_index] if short_name else CAMPUS_SECTION_NAMES[parent_index]
	var half_name := "EAST" if section_index % 2 == 0 else "WEST"
	return "%s · %s" % [parent_name, half_name]

func _ensure_default_land_parcels() -> void:
	var existing_by_id: Dictionary = {}
	for existing_value in land_parcels:
		if existing_value is Dictionary:
			var existing_parcel: Dictionary = existing_value.duplicate(true)
			var existing_id := str(existing_parcel.get("id", ""))
			if existing_id.begins_with("LAND-"):
				existing_by_id[existing_id] = existing_parcel

	land_parcels.clear()
	for section_index in range(LAND_PARCEL_COUNT):
		var parcel_id := "LAND-%02d" % (section_index + 1)
		var is_starter := section_index == 0
		var parcel: Dictionary = existing_by_id.get(parcel_id, {})
		var access_granted := bool(parcel.get("access_granted", is_starter))
		var tenure_status := str(parcel.get("tenure_status", "starter_access" if is_starter else "not_acquired"))
		if not existing_by_id.has(parcel_id):
			access_granted = is_starter
			tenure_status = "starter_access" if is_starter else "not_acquired"
		if tenure_status in ["starter_access", "owned", "rented"]:
			access_granted = true
		parcel["id"] = parcel_id
		parcel["section_index"] = section_index
		parcel["access_granted"] = access_granted
		parcel["access_status"] = "accessible" if access_granted else "locked"
		parcel["tenure_status"] = tenure_status if access_granted else "not_acquired"
		land_parcels.append(parcel)


func _get_accessible_plot_ids_for_gate_manager() -> Array:
	var result: Array = [STARTER_LAND_PARCEL_ID]
	for parcel_value in land_parcels:
		if not (parcel_value is Dictionary):
			continue
		var parcel: Dictionary = parcel_value
		var parcel_id := str(parcel.get("id", ""))
		var tenure_status := str(parcel.get("tenure_status", ""))
		if bool(parcel.get("access_granted", false)) and tenure_status in ["starter_access", "owned", "rented"] and not result.has(parcel_id):
			result.append(parcel_id)
	return result


func _is_land_parcel_accessible(parcel_id: String) -> bool:
	for parcel in land_parcels:
		if str(parcel.get("id", "")) == parcel_id:
			return bool(parcel.get("access_granted", false))
	return false


func get_active_land_parcel_section_index() -> int:
	for parcel in land_parcels:
		if str(parcel.get("id", "")) == active_land_parcel_id:
			return clampi(int(parcel.get("section_index", 0)), 0, LAND_PARCEL_COUNT - 1)
	return 0


func _is_section_accessible(section_index: int) -> bool:
	if section_index < 0 or section_index >= LAND_PARCEL_COUNT:
		return false
	return _is_land_parcel_accessible("LAND-%02d" % (section_index + 1))


func _get_internal_plot_sides(row_index: int, column_index: int) -> Array[String]:
	var sides: Array[String] = []
	var center_x := float(SECTION_COLUMN_CENTERS[column_index])
	var center_z := float(SECTION_ROW_CENTERS[row_index])
	# Plot IDs retain legacy east/west pair order, so use world-space edges rather than array indices.
	var road_half_width := INTERNAL_ROAD_WIDTH * 0.5
	if center_x - SECTION_HALF_WIDTH > -HALF_WIDTH + road_half_width:
		sides.append("west")
	if center_x + SECTION_HALF_WIDTH < HALF_WIDTH - road_half_width:
		sides.append("east")
	if center_z + SECTION_HALF_DEPTH < HALF_DEPTH - road_half_width:
		sides.append("north")
	if center_z - SECTION_HALF_DEPTH > -HALF_DEPTH + road_half_width:
		sides.append("south")
	return sides


func set_land_parcel_access(parcel_id: String, access_granted: bool, tenure_status: String = "owned") -> bool:
	var section_index := -1
	for index in range(land_parcels.size()):
		if str(land_parcels[index].get("id", "")) == parcel_id:
			section_index = int(land_parcels[index].get("section_index", index))
			break
	if section_index < 0 or (not access_granted and parcel_id == active_land_parcel_id):
		return false

	for index in range(land_parcels.size()):
		if str(land_parcels[index].get("id", "")) == parcel_id:
			var updated_parcel: Dictionary = land_parcels[index].duplicate(true)
			updated_parcel["access_granted"] = access_granted
			updated_parcel["access_status"] = "accessible" if access_granted else "locked"
			updated_parcel["tenure_status"] = tenure_status if access_granted else "not_acquired"
			land_parcels[index] = updated_parcel
			break

	var section_root := get_node_or_null("Campus_Sections") as Node3D
	var section := section_root.get_node_or_null("Section_%02d" % (section_index + 1)) as Node3D if is_instance_valid(section_root) else null
	if is_instance_valid(section):
		section.set_meta("access_granted", access_granted)
		section.set_meta("access_status", "accessible" if access_granted else "locked")
		section.set_meta("tenure_status", tenure_status if access_granted else "not_acquired")

	if is_instance_valid(owned_plot_gate_construction_manager):
		owned_plot_gate_construction_manager.call(
			"configure_state",
			configured_owned_plot_gates,
			configured_pending_owned_plot_gate,
			configured_game_date_unix,
			_get_accessible_plot_ids_for_gate_manager()
		)
	return true


func _ready() -> void:
	_ensure_default_land_parcels()
	set_meta("career_home_scene", true)
	set_meta("map_dimensions", Vector2(CAMPUS_WIDTH, CAMPUS_DEPTH))
	set_meta("map_area_square_metres", CAMPUS_WIDTH * CAMPUS_DEPTH)
	set_meta("land_parcel_count", LAND_PARCEL_COUNT)
	set_meta("initially_accessible_land_parcel_count", 1)
	set_meta("active_land_parcel_id", active_land_parcel_id)
	set_meta("move_speed_metres_per_second", WALK_SPEED_MAX)
	set_meta("walk_speed_max_metres_per_second", WALK_SPEED_MAX)
	set_meta("run_speed_max_metres_per_second", RUN_SPEED_MAX)
	set_meta("movement_model", "continuous_velocity")
	set_meta("movement_response", "analog_walk_toggle_run_with_acceleration_and_deceleration")
	set_meta("movement_walk_speed_curve", [0.0, 1.0, 1.5, 2.0, 2.5])
	set_meta("movement_sprint_control", "tap_run_button_to_toggle_or_hold_left_shift")
	set_meta("mobile_render_profile", "performance_first_no_realtime_shadows")
	set_meta("movement_grass_follow_enabled", false)
	set_meta("camera_perspective", "first_person_eye_only")
	set_meta("rendering_visibility_model", "camera_frustum_plus_spatial_multimesh_chunks")
	set_meta("rendering_grass_chunk_count", LAND_PARCEL_COUNT)
	set_meta("rendering_tree_chunk_count", 4)
	set_meta("rendering_fence_chunk_count", LAND_PARCEL_COUNT)
	set_meta("rendering_camera_far_metres", CAMPUS_CAMERA_FAR)
	set_meta("rendering_fog_start_metres", CAMPUS_FOG_START)
	set_meta("rendering_fog_end_metres", CAMPUS_FOG_END)
	set_meta("player_spawn_zone", "starter_plot_01_east_entrance")
	set_meta("player_spawn_land_parcel_id", STARTER_LAND_PARCEL_ID)
	set_meta("player_spawn_position", STARTER_PLOT_SPAWN_POSITION)
	set_meta("player_spawn_heading", "west_into_starter_plot_01")
	set_meta("central_dividing_aisle_width_metres", CENTRAL_DIVIDING_AISLE_WIDTH)

	setup_progress.emit("Preparing campus environment", 0.0)
	await get_tree().process_frame
	await _build_environment_batched()

	await get_tree().process_frame
	setup_progress.emit("Generating campus grounds and landscaping", 0.0)
	await _build_terrain_batched()
	# Grass detail chunks are created during terrain generation, after the
	# ground manager has applied saved surface types. Apply final visibility
	# only now, when both the ground metadata and chunk nodes exist.
	_synchronize_plot_grass_chunks_with_ground_surfaces()

	await get_tree().process_frame
	setup_progress.emit("Setting up first-person campus controls", 0.0)
	_build_player()
	_build_camera()
	_update_camera()
	setup_progress.emit("Setting up first-person campus controls", 35.0)
	await get_tree().process_frame
	await _build_overlay_batched()
	# Final reconciliation runs after every ground, construction, and landscaping
	# system has finished initializing, so no startup manager can leave a stale
	# grass-detail visibility state behind before the campus is announced ready.
	_synchronize_plot_grass_chunks_with_ground_surfaces()
	setup_progress.emit("Setting up first-person campus controls", 100.0)
	set_meta("campus_generation_complete", true)
	if not _configured_building_projects.is_empty():
		_ensure_building_construction_manager()
	setup_completed.emit()


func set_career_home_overlay_visible(should_show: bool) -> void:
	career_overlay_requested_visible = should_show
	if not should_show:
		_set_sprint_pressed(false)
		_set_bend_pressed(false)
		if is_instance_valid(movement_joystick) and movement_joystick.has_method("reset_input"):
			movement_joystick.call("reset_input")
	var layer := get_node_or_null("Campus_Controls_Layer") as CanvasLayer
	if is_instance_valid(layer):
		layer.visible = should_show

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return

	var move_input := _get_move_input()
	var sprinting := _is_sprint_requested() and move_input.length_squared() > 0.0
	var target_horizontal_velocity := _calculate_move_velocity(move_input, sprinting)
	var current_horizontal_velocity := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var movement_acceleration := MOVEMENT_DECELERATION
	if target_horizontal_velocity.length_squared() > 0.000001:
		movement_acceleration = RUN_ACCELERATION if sprinting else WALK_ACCELERATION
	var smoothed_horizontal_velocity := current_horizontal_velocity.move_toward(
		target_horizontal_velocity,
		movement_acceleration * delta
	)

	# The joystick chooses the desired walk/run speed. A short, physics-based
	# acceleration and braking response blends into that target without gait
	# timers, visible body animation, or frame-rate-dependent movement.
	player.velocity.x = smoothed_horizontal_velocity.x
	player.velocity.z = smoothed_horizontal_velocity.z
	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	elif player.velocity.y < 0.0:
		player.velocity.y = -0.2

	var horizontal_step_motion := Vector3(player.velocity.x, 0.0, player.velocity.z) * delta
	if player.is_on_floor():
		HumanoidStepUpController.try_step_up(player, horizontal_step_motion)
	player.move_and_slide()
	player.global_position.x = clampf(player.global_position.x, -HALF_WIDTH + 1.0, HALF_WIDTH - 1.0)
	player.global_position.z = clampf(player.global_position.z, -HALF_DEPTH + 1.0, HALF_DEPTH - 1.0)

	player.rotation.y = -camera_yaw


func _get_move_input() -> Vector2:
	if is_instance_valid(movement_joystick):
		var joystick_value: Variant = movement_joystick.call("get_value")
		if joystick_value is Vector2 and joystick_value != Vector2.ZERO:
			return joystick_value

	return Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")


func _calculate_move_velocity(move_input: Vector2, sprinting: bool = false) -> Vector3:
	var input_strength := clampf(move_input.length(), 0.0, 1.0)
	if input_strength <= 0.0:
		return Vector3.ZERO

	var forward := Vector3(sin(camera_yaw), 0.0, -cos(camera_yaw))
	var right := Vector3(cos(camera_yaw), 0.0, sin(camera_yaw))
	var move_direction := right * move_input.x + forward * move_input.y
	if move_direction.length_squared() <= 0.000001:
		return Vector3.ZERO

	# Preserve the calibrated analog walking curve. Holding RUN scales the
	# same curve to a 5.5 m/s maximum, without making diagonal movement faster.
	var walk_speed := input_strength * 4.0 if input_strength <= 0.25 else 1.0 + (input_strength - 0.25) * 2.0
	var movement_speed := walk_speed
	if sprinting:
		movement_speed *= RUN_SPEED_MAX / WALK_SPEED_MAX
	return move_direction.normalized() * movement_speed


func _is_sprint_requested() -> bool:
	return sprint_requested or Input.is_key_pressed(KEY_SHIFT)


func _process(delta: float) -> void:
	# CanvasLayers do not inherit Node3D visibility. Keep the touch HUD alive
	# whenever this campus is the active visible world, even if another screen
	# accidentally hides the layer during a transition.
	if career_overlay_requested_visible and visible:
		var controls_layer := get_node_or_null("Campus_Controls_Layer") as CanvasLayer
		if is_instance_valid(controls_layer) and not controls_layer.visible:
			controls_layer.visible = true
	var moving_and_running := (
		is_instance_valid(player)
		and _is_sprint_requested()
		and Vector2(player.velocity.x, player.velocity.z).length() > 0.15
	)
	var target_fov := RUN_CAMERA_FOV if moving_and_running else WALK_CAMERA_FOV
	if is_instance_valid(player_camera) and not is_equal_approx(player_camera.fov, target_fov):
		player_camera.fov = lerpf(
			player_camera.fov,
			target_fov,
			clampf(delta * CAMERA_FOV_RESPONSE, 0.0, 1.0)
		)
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	var viewport_width := get_viewport().get_visible_rect().size.x
	var camera_start_x := maxf(220.0, viewport_width * 0.52)

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if touch.position.x >= camera_start_x and camera_touch_index == -1:
				camera_touch_index = touch.index
				camera_touch_start_position = touch.position
				camera_touch_dragging = false
				camera_touch_look_enabled = true
			elif touch.position.x < camera_start_x and world_touch_index == -1:
				world_touch_index = touch.index
				world_touch_start_position = touch.position
				world_touch_dragging = false
		elif not touch.pressed:
			if touch.index == camera_touch_index:
				camera_touch_index = -1
				camera_touch_dragging = false
				camera_touch_look_enabled = false
			elif touch.index == world_touch_index:
				world_touch_index = -1
				world_touch_dragging = false
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == camera_touch_index:
			var total_motion: Vector2 = drag.position - camera_touch_start_position
			if total_motion.length() >= CAMERA_DRAG_THRESHOLD_PIXELS:
				if not camera_touch_dragging and camera_touch_look_enabled:
					_rotate_camera(total_motion)
				elif camera_touch_dragging and camera_touch_look_enabled:
					_rotate_camera(drag.relative)
				camera_touch_dragging = true
		elif drag.index == world_touch_index:
			if drag.position.distance_to(world_touch_start_position) >= CAMERA_DRAG_THRESHOLD_PIXELS:
				world_touch_dragging = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			mouse_look_start_position = event.position
			mouse_look_dragging = false
			camera_touch_look_enabled = event.position.x >= camera_start_x
		else:
			camera_touch_look_enabled = false
			mouse_look_dragging = false
	elif event is InputEventMouseMotion and camera_touch_look_enabled and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var total_motion: Vector2 = event.position - mouse_look_start_position
		if total_motion.length() >= CAMERA_DRAG_THRESHOLD_PIXELS:
			if not mouse_look_dragging:
				_rotate_camera(total_motion)
			else:
				_rotate_camera(event.relative)
			mouse_look_dragging = true

func _rotate_camera(relative_motion: Vector2) -> void:
	camera_yaw += relative_motion.x * CAMERA_SENSITIVITY
	camera_pitch = clampf(camera_pitch + relative_motion.y * CAMERA_SENSITIVITY * 0.72, -1.42, 1.25)

func _update_camera() -> void:
	if not is_instance_valid(player_camera) or not is_instance_valid(player):
		return
	var rendered_player_transform := player.get_global_transform_interpolated()
	var desired_camera_position := rendered_player_transform.origin + Vector3.UP * camera_eye_height
	if not player_camera.global_position.is_equal_approx(desired_camera_position):
		player_camera.global_position = desired_camera_position

	var look_direction := Vector3(
		sin(camera_yaw) * cos(camera_pitch),
		-sin(camera_pitch),
		-cos(camera_yaw) * cos(camera_pitch)
	)
	# Camera translation follows the player every rendered frame, but its
	# orientation only changes when the player actually moves the view.
	if not _camera_look_direction_cache_valid or not look_direction.is_equal_approx(_camera_look_direction_cached):
		player_camera.look_at(desired_camera_position + look_direction, Vector3.UP)
		_camera_look_direction_cached = look_direction
		_camera_look_direction_cache_valid = true

func _build_jump_and_bend_buttons(root: Control) -> void:
	jump_button = _make_player_action_button("JUMP", "JumpButton", -290.0, "Tap to jump while grounded")
	jump_button.set_meta("jump_impulse_metres_per_second", JUMP_VELOCITY)
	jump_button.pressed.connect(_request_jump)
	root.add_child(jump_button)

	bend_button = _make_player_action_button("BEND", "BendButton", -106.0, "Tap to bend; tap again to stand")
	bend_button.toggle_mode = true
	bend_button.set_meta("tap_to_toggle_bend", true)
	bend_button.toggled.connect(_set_bend_pressed)
	root.add_child(bend_button)


func _build_world_interaction_button(root: Control) -> void:
	world_interaction_button = Button.new()
	world_interaction_button.name = "WorldInteractionButton"
	world_interaction_button.text = ""
	world_interaction_button.visible = false
	world_interaction_button.focus_mode = Control.FOCUS_NONE
	world_interaction_button.mouse_filter = Control.MOUSE_FILTER_STOP
	world_interaction_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	world_interaction_button.custom_minimum_size = Vector2(82.0, 82.0)
	world_interaction_button.size = Vector2(82.0, 82.0)
	# Contextual world actions belong on the right, matching the Test Factory.
	# Keep the left half reserved for the joystick and RUN / JUMP / BEND controls.
	world_interaction_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	world_interaction_button.offset_left = -106.0
	world_interaction_button.offset_top = 42.0
	world_interaction_button.offset_right = -24.0
	world_interaction_button.offset_bottom = 124.0
	world_interaction_button.tooltip_text = "Interact with the object you are looking at"
	world_interaction_button.set_meta("contextual_interaction_button", true)
	world_interaction_button.set_meta("control_side", "right")
	world_interaction_button.set_meta("short_action_labels_only", true)
	world_interaction_button.set_meta("round_action_button", true)
	world_interaction_button.set_meta("matches_movement_action_button_size", true)
	world_interaction_button.set_meta("visible_only_when_near_and_looking", true)
	_style_player_action_button(world_interaction_button)
	root.add_child(world_interaction_button)

	building_placement_confirm_button = Button.new()
	building_placement_confirm_button.name = "BuildingPlacementConfirmButton"
	building_placement_confirm_button.text = "Confirm"
	building_placement_confirm_button.visible = false
	building_placement_confirm_button.focus_mode = Control.FOCUS_NONE
	building_placement_confirm_button.mouse_filter = Control.MOUSE_FILTER_STOP
	building_placement_confirm_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	building_placement_confirm_button.custom_minimum_size = Vector2(82.0, 82.0)
	building_placement_confirm_button.size = Vector2(82.0, 82.0)
	building_placement_confirm_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	building_placement_confirm_button.offset_left = -106.0
	building_placement_confirm_button.offset_top = 132.0
	building_placement_confirm_button.offset_right = -24.0
	building_placement_confirm_button.offset_bottom = 214.0
	building_placement_confirm_button.tooltip_text = "Confirm this valid building footprint"
	building_placement_confirm_button.set_meta("contextual_interaction_button", true)
	building_placement_confirm_button.set_meta("control_side", "right")
	building_placement_confirm_button.set_meta("round_action_button", true)
	building_placement_confirm_button.set_meta("visible_only_when_looking_at_valid_building_flag", false)
	building_placement_confirm_button.set_meta("visible_whenever_footprint_valid", true)
	_style_player_action_button(building_placement_confirm_button)
	building_placement_confirm_button.pressed.connect(_on_building_placement_confirm_button_pressed)
	root.add_child(building_placement_confirm_button)

	building_placement_cancel_button = Button.new()
	building_placement_cancel_button.name = "BuildingPlacementCancelButton"
	building_placement_cancel_button.text = "CANCEL"
	building_placement_cancel_button.visible = false
	building_placement_cancel_button.focus_mode = Control.FOCUS_NONE
	building_placement_cancel_button.mouse_filter = Control.MOUSE_FILTER_STOP
	building_placement_cancel_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	building_placement_cancel_button.custom_minimum_size = Vector2(82.0, 82.0)
	building_placement_cancel_button.size = Vector2(82.0, 82.0)
	building_placement_cancel_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	building_placement_cancel_button.offset_left = -194.0
	building_placement_cancel_button.offset_top = 42.0
	building_placement_cancel_button.offset_right = -112.0
	building_placement_cancel_button.offset_bottom = 124.0
	building_placement_cancel_button.tooltip_text = "Cancel the entire building placement process"
	building_placement_cancel_button.set_meta("contextual_interaction_button", true)
	building_placement_cancel_button.set_meta("control_side", "right")
	building_placement_cancel_button.set_meta("round_action_button", true)
	building_placement_cancel_button.set_meta("adjacent_to_pin_button", true)
	building_placement_cancel_button.set_meta("touch_input_isolated_to_button_bounds", true)
	_style_player_action_button(building_placement_cancel_button)
	building_placement_cancel_button.add_theme_font_size_override("font_size", 10)
	var cancel_normal := _make_player_action_style(Color("#4B2630"))
	cancel_normal.border_color = Color("#F09AA8")
	var cancel_hover := _make_player_action_style(Color("#713542"))
	cancel_hover.border_color = Color("#FFC0C9")
	var cancel_pressed := _make_player_action_style(Color("#8B3948"))
	cancel_pressed.border_color = Color("#FFD6DC")
	building_placement_cancel_button.add_theme_stylebox_override("normal", cancel_normal)
	building_placement_cancel_button.add_theme_stylebox_override("hover", cancel_hover)
	building_placement_cancel_button.add_theme_stylebox_override("pressed", cancel_pressed)
	building_placement_cancel_button.pressed.connect(_on_building_placement_cancel_button_pressed)
	root.add_child(building_placement_cancel_button)

	building_placement_rotate_left_button = _make_building_placement_rotation_button(
		"BuildingPlacementRotateLeftButton",
		"DEPTH\nLEFT",
		"left",
		-224.0,
		-170.0
	)
	root.add_child(building_placement_rotate_left_button)
	building_placement_rotate_right_button = _make_building_placement_rotation_button(
		"BuildingPlacementRotateRightButton",
		"DEPTH\nRIGHT",
		"right",
		-164.0,
		-110.0
	)
	root.add_child(building_placement_rotate_right_button)

	building_entrance_hint_label = Label.new()
	building_entrance_hint_label.name = "BuildingEntranceChoiceHint"
	building_entrance_hint_label.text = "CHOOSE ENTRANCE WALL\nTAP PINK OR YELLOW"
	building_entrance_hint_label.visible = false
	building_entrance_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	building_entrance_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	building_entrance_hint_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	building_entrance_hint_label.offset_left = -220.0
	building_entrance_hint_label.offset_top = -86.0
	building_entrance_hint_label.offset_right = -18.0
	building_entrance_hint_label.offset_bottom = -48.0
	building_entrance_hint_label.add_theme_font_size_override("font_size", 10)
	building_entrance_hint_label.add_theme_color_override("font_color", Color("#F2F7FF"))
	building_entrance_hint_label.add_theme_color_override("font_shadow_color", Color("#07121B"))
	building_entrance_hint_label.add_theme_constant_override("shadow_offset_x", 1)
	building_entrance_hint_label.add_theme_constant_override("shadow_offset_y", 1)
	building_entrance_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	building_entrance_hint_label.set_meta("control_side", "right")
	building_entrance_hint_label.set_meta("placement_instruction", true)
	root.add_child(building_entrance_hint_label)

	building_entrance_pink_button = _make_building_entrance_choice_button(
		"BuildingEntrancePinkButton",
		"PINK",
		Color("#7C2459"),
		Color("#FF72C4"),
		"Choose the Pink width wall as the building's main entrance.",
		-194.0,
		-112.0
	)
	building_entrance_pink_button.pressed.connect(_on_building_entrance_wall_button_pressed.bind("pink"))
	root.add_child(building_entrance_pink_button)

	building_entrance_yellow_button = _make_building_entrance_choice_button(
		"BuildingEntranceYellowButton",
		"YELLOW",
		Color("#755F1C"),
		Color("#FFE16A"),
		"Choose the Yellow width wall as the building's main entrance.",
		-106.0,
		-24.0
	)
	building_entrance_yellow_button.pressed.connect(_on_building_entrance_wall_button_pressed.bind("yellow"))
	root.add_child(building_entrance_yellow_button)

	world_interaction_manager = WorldInteractionManagerScript.new()
	world_interaction_manager.name = "WorldInteractionManager"
	world_interaction_manager.set_meta("single_active_context_action", true)
	add_child(world_interaction_manager)
	world_interaction_manager.call(
		"configure",
		player_camera,
		player,
		world_interaction_button,
		Callable(self, "_get_campus_world_interaction_action"),
		Callable(self, "_handle_campus_world_interaction"),
		DOOR_INTERACTION_RADIUS,
		WORLD_INTERACTION_COLLISION_LAYER,
		1
	)



func set_building_placement_confirm_visible(should_be_visible: bool) -> void:
	if is_instance_valid(building_placement_confirm_button):
		building_placement_confirm_button.visible = should_be_visible
		building_placement_confirm_button.disabled = not should_be_visible


func set_building_placement_cancel_visible(should_be_visible: bool) -> void:
	if is_instance_valid(building_placement_cancel_button):
		building_placement_cancel_button.visible = should_be_visible
		building_placement_cancel_button.disabled = not should_be_visible


func set_building_placement_rotation_visible(should_be_visible: bool, active_direction: String = "right") -> void:
	for button in [building_placement_rotate_left_button, building_placement_rotate_right_button]:
		if is_instance_valid(button):
			button.visible = should_be_visible
			button.disabled = not should_be_visible
	if is_instance_valid(building_placement_rotate_left_button):
		building_placement_rotate_left_button.modulate = Color("#B8F1D4") if active_direction == "left" else Color.WHITE
	if is_instance_valid(building_placement_rotate_right_button):
		building_placement_rotate_right_button.modulate = Color("#B8F1D4") if active_direction == "right" else Color.WHITE
	set_meta("building_placement_rotation_visible", should_be_visible)
	set_meta("building_placement_depth_direction", active_direction)


func _make_building_placement_rotation_button(
	node_name: String,
	caption: String,
	direction: String,
	left_offset: float,
	right_offset: float
) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.visible = false
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(54.0, 54.0)
	button.size = Vector2(54.0, 54.0)
	button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	button.offset_left = left_offset
	button.offset_top = 146.0
	button.offset_right = right_offset
	button.offset_bottom = 200.0
	button.tooltip_text = "Extend the configured building depth toward the camera's %s." % direction
	button.set_meta("contextual_interaction_button", true)
	button.set_meta("control_side", "right")
	button.set_meta("round_action_button", true)
	button.set_meta("depth_direction_choice", direction)
	button.set_meta("touch_input_isolated_to_button_bounds", true)
	_style_player_action_button(button)
	button.add_theme_font_size_override("font_size", 8)
	button.pressed.connect(_on_building_placement_depth_direction_pressed.bind(direction))
	return button


func _make_building_entrance_choice_button(
	node_name: String,
	caption: String,
	background_color: Color,
	border_color: Color,
	hint: String,
	left_offset: float,
	right_offset: float
) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.visible = false
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(82.0, 82.0)
	button.size = Vector2(82.0, 82.0)
	button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	button.offset_left = left_offset
	button.offset_top = -41.0
	button.offset_right = right_offset
	button.offset_bottom = 41.0
	button.tooltip_text = hint
	button.set_meta("contextual_interaction_button", true)
	button.set_meta("control_side", "right")
	button.set_meta("round_action_button", true)
	button.set_meta("matches_movement_action_button_size", true)
	button.set_meta("entrance_wall_choice", caption.to_lower())
	button.set_meta("touch_input_isolated_to_button_bounds", true)
	_style_player_action_button(button)
	button.add_theme_font_size_override("font_size", 10)
	button.add_theme_stylebox_override("normal", _make_entrance_choice_style(background_color.darkened(0.10), border_color))
	button.add_theme_stylebox_override("hover", _make_entrance_choice_style(background_color.lightened(0.12), border_color))
	button.add_theme_stylebox_override("pressed", _make_entrance_choice_style(background_color.lightened(0.28), border_color))
	return button


func _make_entrance_choice_style(background_color: Color, border_color: Color) -> StyleBoxFlat:
	var style := _make_player_action_style(background_color)
	style.border_color = border_color
	style.set_border_width_all(2)
	style.set_corner_radius_all(48)
	return style


func set_building_entrance_choice_visible(should_be_visible: bool) -> void:
	for button in [building_entrance_pink_button, building_entrance_yellow_button]:
		if is_instance_valid(button):
			button.visible = should_be_visible
			button.disabled = not should_be_visible
	if is_instance_valid(building_entrance_hint_label):
		building_entrance_hint_label.visible = should_be_visible
	if is_instance_valid(world_interaction_manager) and world_interaction_manager.has_method("set_interaction_suppressed"):
		world_interaction_manager.call("set_interaction_suppressed", should_be_visible)
	set_meta("building_entrance_choice_visible", should_be_visible)


func _on_building_entrance_wall_button_pressed(wall_color: String) -> void:
	if not is_instance_valid(building_placement_manager):
		set_building_entrance_choice_visible(false)
		return
	if building_placement_manager.has_method("choose_entrance_wall"):
		building_placement_manager.call("choose_entrance_wall", wall_color)


func _on_building_placement_confirm_button_pressed() -> void:
	if not is_instance_valid(building_placement_manager):
		set_building_placement_confirm_visible(false)
		return
	if building_placement_manager.has_method("confirm_footprint_for_entrance_selection"):
		var confirmed := bool(building_placement_manager.call("confirm_footprint_for_entrance_selection"))
		if confirmed or not bool(building_placement_manager.call("can_confirm_placement")):
			set_building_placement_confirm_visible(false)


func _on_building_placement_depth_direction_pressed(direction: String) -> void:
	if not is_instance_valid(building_placement_manager):
		set_building_placement_rotation_visible(false)
		return
	if building_placement_manager.has_method("choose_depth_direction"):
		building_placement_manager.call("choose_depth_direction", direction)


func _on_building_placement_cancel_button_pressed() -> void:
	if not is_instance_valid(building_placement_manager):
		set_building_placement_cancel_visible(false)
		return
	if not building_placement_manager.has_method("cancel_placement"):
		return
	var cancelled := bool(building_placement_manager.call("cancel_placement"))
	if not cancelled:
		return
	var payment_id := str(building_placement_manager.get_meta("building_payment_id", ""))
	building_placement_cancelled.emit(payment_id)
	building_placement_manager.queue_free()
	building_placement_manager = null
	set_building_placement_confirm_visible(false)
	set_building_placement_cancel_visible(false)
	set_building_placement_rotation_visible(false)
	set_building_entrance_choice_visible(false)
	clear_building_placement_status()
	set_meta("campus_building_creation_status", "placement_cancelled")


func _build_building_placement_hint(root: Control) -> void:
	building_placement_hint_label = Label.new()
	building_placement_hint_label.name = "BuildingPlacementHint"
	building_placement_hint_label.visible = false
	building_placement_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	building_placement_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	building_placement_hint_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	building_placement_hint_label.offset_left = 18.0
	building_placement_hint_label.offset_top = 18.0
	building_placement_hint_label.offset_right = -18.0
	building_placement_hint_label.offset_bottom = 52.0
	building_placement_hint_label.add_theme_font_size_override("font_size", 14)
	building_placement_hint_label.add_theme_color_override("font_color", Color("#F4E7C6"))
	building_placement_hint_label.add_theme_color_override("font_shadow_color", Color("#101820"))
	building_placement_hint_label.add_theme_constant_override("shadow_offset_x", 1)
	building_placement_hint_label.add_theme_constant_override("shadow_offset_y", 1)
	building_placement_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	building_placement_hint_label.set_meta("placement_status_hint", true)
	root.add_child(building_placement_hint_label)


func _make_player_action_button(caption: String, node_name: String, top_offset: float, hint: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	button.offset_left = 270.0
	button.offset_top = top_offset
	button.offset_right = 352.0
	button.offset_bottom = top_offset + 82.0
	button.custom_minimum_size = Vector2(82.0, 82.0)
	button.size = Vector2(82.0, 82.0)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = hint
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.set_meta("round_action_button", true)
	button.set_meta("control_side", "left")
	_style_player_action_button(button)
	return button


func _style_player_action_button(button: Button) -> void:
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _make_player_action_style(Color("#173B42")))
	button.add_theme_stylebox_override("hover", _make_player_action_style(Color("#24515A")))
	button.add_theme_stylebox_override("pressed", _make_player_action_style(Color("#28745F")))


func _make_player_action_style(background_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background_color
	style.border_color = Color("#A9C7C7")
	style.set_border_width_all(2)
	style.set_corner_radius_all(48)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.25)
	style.shadow_size = 4
	return style


func _get_campus_building_runtime_for_target(target: Node) -> Node:
	var current: Node = target
	while is_instance_valid(current):
		if bool(current.get_meta("campus_building_runtime", false)):
			return current
		current = current.get_parent()
	return null


func _get_campus_world_interaction_action(collider: Object, shape_index: int = -1) -> String:
	if collider == null or not is_instance_valid(collider) or not (collider is Node):
		return ""
	var interaction_node := collider as Node
	var interaction_type := str(interaction_node.get_meta("interaction_type", ""))
	if interaction_type == "building_placement_flag" and is_instance_valid(building_placement_manager):
		var flag_index := int(interaction_node.get_meta("flag_index", -1))
		return str(building_placement_manager.call("get_flag_action", flag_index))
	if interaction_type == "owned_plot_gate":
		var gate_body := interaction_node.get_parent() as StaticBody3D
		if is_instance_valid(owned_plot_gate_construction_manager) and is_instance_valid(gate_body):
			return str(owned_plot_gate_construction_manager.call("get_gate_interaction_action", gate_body))
		return ""
	var building_runtime := _get_campus_building_runtime_for_target(interaction_node)
	if is_instance_valid(building_runtime):
		return str(building_runtime.call("get_interaction_action", interaction_node, shape_index))
	if interaction_node.has_method("get_interaction_action"):
		return str(interaction_node.call("get_interaction_action", player))
	return str(interaction_node.get_meta("interaction_action", "")).strip_edges()


func _handle_campus_world_interaction(collider: Object, shape_index: int = -1) -> bool:
	if collider == null or not is_instance_valid(collider) or not (collider is Node):
		return false
	var interaction_node := collider as Node
	var interaction_type := str(interaction_node.get_meta("interaction_type", ""))
	if interaction_type == "building_placement_flag":
		if is_instance_valid(building_placement_manager):
			var flag_index := int(interaction_node.get_meta("flag_index", -1))
			return bool(building_placement_manager.call("handle_flag_interaction", flag_index))
		return false
	if interaction_type == "owned_plot_gate":
		var gate_body := interaction_node.get_parent() as StaticBody3D
		if is_instance_valid(owned_plot_gate_construction_manager) and is_instance_valid(gate_body):
			return bool(owned_plot_gate_construction_manager.call("toggle_gate", gate_body))
		return false
	var building_runtime := _get_campus_building_runtime_for_target(interaction_node)
	if is_instance_valid(building_runtime):
		return bool(building_runtime.call("handle_world_interaction", interaction_node, shape_index))
	if interaction_node.has_method("handle_world_interaction"):
		return bool(interaction_node.call("handle_world_interaction", player))
	if interaction_node.has_method("interact"):
		return bool(interaction_node.call("interact", player))
	return false


func show_building_placement_alert(title_text: String, message_text: String) -> void:
	var alert_count := int(get_meta("building_placement_alert_count", 0)) + 1
	set_meta("building_placement_alert_count", alert_count)
	set_meta("last_building_placement_alert", {
		"title": title_text,
		"message": message_text,
		"count": alert_count
	})
	building_placement_alert_requested.emit(title_text, message_text)


func set_building_placement_status(message: String) -> void:
	if is_instance_valid(building_placement_hint_label):
		building_placement_hint_label.text = message
		building_placement_hint_label.visible = not message.is_empty()


func clear_building_placement_status() -> void:
	if is_instance_valid(building_placement_hint_label):
		building_placement_hint_label.text = ""
		building_placement_hint_label.visible = false


func get_camera_yaw() -> float:
	return camera_yaw


func sample_building_ground_position(reference_position: Vector3) -> Vector3:
	var ground_position := Vector3(reference_position.x, 0.0, reference_position.z)
	var world := get_world_3d()
	if world == null:
		return ground_position
	var query := PhysicsRayQueryParameters3D.create(
		reference_position + Vector3.UP * 8.0,
		reference_position - Vector3.UP * 30.0
	)
	query.collision_mask = 1
	query.collide_with_areas = false
	query.collide_with_bodies = true
	if is_instance_valid(player):
		query.exclude = [player.get_rid()]
	var hit := world.direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var hit_position: Vector3 = hit.get("position", ground_position)
		ground_position.y = hit_position.y
	return ground_position


func validate_building_footprint(corners: Array) -> Dictionary:
	if corners.size() != 4:
		return {"ok": false, "reason": "A building footprint must have exactly four corners."}
	for corner_value in corners:
		if not (corner_value is Vector3):
			return {"ok": false, "reason": "The footprint contains an invalid corner."}

	var corner_zero: Vector3 = corners[0]
	var width_vector: Vector3 = corners[1] - corner_zero
	var depth_vector: Vector3 = corners[2] - corner_zero
	if width_vector.length() <= 0.01 or depth_vector.length() <= 0.01:
		return {"ok": false, "reason": "The footprint dimensions are invalid."}
	if absf(width_vector.normalized().dot(depth_vector.normalized())) > 0.001:
		return {"ok": false, "reason": "The footprint axes must be perpendicular; only square and rectangular layouts are supported."}
	for corner_value in corners:
		var corner: Vector3 = corner_value
		if absf(corner.y - corner_zero.y) > 0.02:
			return {"ok": false, "reason": "The footprint corners must share one ground elevation."}
	if corners[3].distance_to(corners[1] + depth_vector) > 0.02:
		return {"ok": false, "reason": "The four flags do not form a complete square or rectangle."}

	# Resolve the target plot from the complete footprint, not only the first
	# corner. This keeps rotated/repositioned rectangles tied to one plot.
	var footprint_center: Vector3 = (corners[0] + corners[1] + corners[2] + corners[3]) * 0.25
	var selected_column := -1
	var selected_row := -1
	for row_index in range(SECTION_ROW_CENTERS.size()):
		for column_index in range(SECTION_COLUMN_CENTERS.size()):
			var plot_center_x := float(SECTION_COLUMN_CENTERS[column_index])
			var plot_center_z := float(SECTION_ROW_CENTERS[row_index])
			if absf(footprint_center.x - plot_center_x) <= SECTION_HALF_WIDTH and absf(footprint_center.z - plot_center_z) <= SECTION_HALF_DEPTH:
				selected_column = column_index
				selected_row = row_index
				break
		if selected_column >= 0:
			break
	if selected_column < 0 or selected_row < 0:
		return {"ok": false, "reason": "The complete footprint must be placed inside one campus plot."}
	var parcel_index := selected_row * SECTION_COLUMN_CENTERS.size() + selected_column
	var parcel_id := "LAND-%02d" % (parcel_index + 1)
	if not _is_land_parcel_accessible(parcel_id):
		return {"ok": false, "plot_id": parcel_id, "reason": "%s is locked. Acquire or rent this plot before placing a building." % parcel_id}
	var center := Vector2(float(SECTION_COLUMN_CENTERS[selected_column]), float(SECTION_ROW_CENTERS[selected_row]))
	var available_half_width := SECTION_HALF_WIDTH - BUILDING_PLOT_EDGE_CLEARANCE_METRES
	var available_half_depth := SECTION_HALF_DEPTH - BUILDING_PLOT_EDGE_CLEARANCE_METRES
	for corner_value in corners:
		var corner: Vector3 = corner_value
		if absf(corner.x - center.x) > available_half_width or absf(corner.z - center.y) > available_half_depth:
			return {"ok": false, "plot_id": parcel_id, "reason": "The complete building footprint must fit inside %s with safe clearance from its fence." % parcel_id}
	var obstruction_reason := _get_building_footprint_obstruction_reason(corners)
	if not obstruction_reason.is_empty():
		return {"ok": false, "plot_id": parcel_id, "reason": obstruction_reason}
	return {"ok": true, "plot_id": parcel_id, "reason": "The complete square or rectangular footprint fits inside %s without crossing a fence or overlapping an existing structure." % parcel_id}


func _get_building_footprint_obstruction_reason(corners: Array) -> String:
	var width_vector: Vector3 = corners[1] - corners[0]
	var depth_vector: Vector3 = corners[2] - corners[0]
	var width_metres := width_vector.length()
	var depth_metres := depth_vector.length()
	if width_metres <= 0.01 or depth_metres <= 0.01:
		return "The footprint dimensions are invalid."
	var world := get_world_3d()
	if world == null:
		return "Campus collision validation is unavailable."
	var right_axis := width_vector.normalized()
	var forward_axis := depth_vector.normalized()
	var footprint_shape := BoxShape3D.new()
	footprint_shape.size = Vector3(width_metres, 2.8, depth_metres)
	var footprint_centre: Vector3 = (corners[0] + corners[1] + corners[2] + corners[3]) * 0.25 + Vector3.UP * 1.5
	var footprint_basis := Basis(right_axis, Vector3.UP, -forward_axis).orthonormalized()
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = footprint_shape
	query.transform = Transform3D(footprint_basis, footprint_centre)
	query.collision_mask = 1
	query.collide_with_bodies = true
	query.collide_with_areas = false
	if is_instance_valid(player):
		query.exclude = [player.get_rid()]
	var overlaps := world.direct_space_state.intersect_shape(query, 64)
	for overlap in overlaps:
		var collider: Object = overlap.get("collider")
		if collider == null or collider == player or collider is CharacterBody3D:
			continue
		# The full-campus ground slab is intentionally beneath the building base.
		if collider is StaticBody3D and (collider as StaticBody3D).name == "GroundCollider":
			continue
		if collider is StaticBody3D or collider is RigidBody3D:
			var blocker_name := str((collider as Node).name) if collider is Node else "campus object"
			return "The building footprint overlaps %s. Move or clear the obstruction before confirming." % blocker_name
	return ""

func begin_building_placement(configuration: Dictionary) -> void:
	set_building_entrance_choice_visible(false)
	set_building_placement_confirm_visible(false)
	set_building_placement_cancel_visible(false)
	set_building_placement_rotation_visible(false)
	if not is_instance_valid(player) or not is_instance_valid(player_camera) or not is_instance_valid(world_interaction_manager):
		push_error("[Campus] Cannot begin building placement before the first-person controller is ready.")
		return
	if is_instance_valid(building_placement_manager):
		if building_placement_manager.has_method("cancel_placement"):
			building_placement_manager.call("cancel_placement")
		building_placement_manager.queue_free()
		building_placement_manager = null
	var placement_manager := CampusBuildingPlacementManagerScript.new() as Node3D
	placement_manager.name = "CampusBuildingPlacementManager"
	placement_manager.set_meta("building_payment_id", str(configuration.get("building_payment_id", "")))
	building_placement_manager = placement_manager
	add_child(placement_manager)
	placement_manager.connect("placement_confirmed", Callable(self, "_on_building_placement_confirmed"))
	placement_manager.call("begin", self, player, player_camera, world_interaction_manager, configuration.duplicate(true))
	set_meta("campus_building_creation_status", "placement_in_progress")
	set_meta("last_building_configuration", configuration.duplicate(true))


func _on_building_placement_confirmed(placement: Dictionary) -> void:
	set_building_entrance_choice_visible(false)
	set_building_placement_cancel_visible(false)
	set_building_placement_rotation_visible(false)
	last_campus_building_placement = placement.duplicate(true)
	set_meta("last_campus_building_placement", last_campus_building_placement)
	set_meta("campus_building_creation_status", "placement_confirmed_waiting_for_construction_pipeline")
	clear_building_placement_status()
	building_placement_confirmed.emit(last_campus_building_placement.duplicate(true))


func configure_building_construction_state(projects: Array, game_date_unix: float) -> void:
	_configured_building_projects.clear()
	for project_value in projects:
		if project_value is Dictionary:
			_configured_building_projects.append(project_value.duplicate(true))
	_configured_building_game_date_unix = game_date_unix
	if bool(get_meta("campus_generation_complete", false)):
		_ensure_building_construction_manager()


func defer_building_construction_start(project_id: String) -> void:
	var safe_id := project_id.strip_edges()
	if safe_id.is_empty():
		return
	_deferred_building_construction_ids[safe_id] = true
	if _ensure_building_construction_manager():
		building_construction_manager.call("defer_project_start", safe_id)


func start_building_construction(project: Dictionary) -> bool:
	var project_id := str(project.get("building_id", project.get("payment_id", ""))).strip_edges()
	if project_id.is_empty():
		return false
	_deferred_building_construction_ids.erase(project_id)
	var replaced := false
	for index in range(_configured_building_projects.size()):
		var existing: Dictionary = _configured_building_projects[index]
		if str(existing.get("building_id", existing.get("payment_id", ""))) == project_id:
			_configured_building_projects[index] = project.duplicate(true)
			replaced = true
			break
	if not replaced:
		_configured_building_projects.append(project.duplicate(true))
	if not bool(get_meta("campus_generation_complete", false)):
		return true
	if not _ensure_building_construction_manager():
		return false
	building_construction_manager.call("release_project_start", project_id)
	building_construction_manager.call("sync_projects", _configured_building_projects, _configured_building_game_date_unix)
	return (
		is_instance_valid(building_construction_manager.call("get_active_construction_root", project_id))
		or is_instance_valid(building_construction_manager.call("get_completed_building_root", project_id))
	)


func update_building_construction_state(projects: Array, game_date_unix: float) -> void:
	_configured_building_projects.clear()
	for project_value in projects:
		if project_value is Dictionary:
			_configured_building_projects.append(project_value.duplicate(true))
	_configured_building_game_date_unix = game_date_unix
	if not _configured_building_projects.is_empty() and bool(get_meta("campus_generation_complete", false)):
		_ensure_building_construction_manager()
	elif is_instance_valid(building_construction_manager):
		building_construction_manager.call("sync_projects", _configured_building_projects, _configured_building_game_date_unix)


func _ensure_building_construction_manager() -> bool:
	if not bool(get_meta("campus_generation_complete", false)):
		return false
	if not is_instance_valid(building_construction_manager):
		building_construction_manager = CampusBuildingConstructionManagerScript.new() as Node3D
		if not is_instance_valid(building_construction_manager):
			return false
		building_construction_manager.name = "CampusBuildingConstructionManager"
		add_child(building_construction_manager)
		building_construction_manager.call("configure", self)
	for deferred_id_value in _deferred_building_construction_ids.keys():
		building_construction_manager.call("defer_project_start", str(deferred_id_value))
	if not _configured_building_projects.is_empty():
		building_construction_manager.call("sync_projects", _configured_building_projects, _configured_building_game_date_unix)
	return true

func _build_environment_batched() -> void:
	CampusEnvironmentProfile.add_to_scene(
		self,
		"Campus_World_Environment",
		"Soft_Daylight",
		true,
		CAMPUS_FOG_START,
		CAMPUS_FOG_END
	)
	setup_progress.emit("Preparing campus environment", 100.0)
	await get_tree().process_frame


func _build_terrain_batched() -> void:
	# Campus no longer creates its own terrain, plot grass, or asphalt.
	# Those environment systems are owned by the World scene.
	setup_progress.emit("Preparing campus plots", 72.0)
	await get_tree().process_frame
	await _build_campus_trees_batched(65.0, 72.0)
	await _build_campus_sections_batched(72.0, 100.0)







func _build_campus_sections_batched(_progress_start: float, progress_end: float) -> void:
	var section_root := AuthoredSceneLoader.instantiate_scene(
		CAMPUS_LAND_PLOTS_SCENE_PATH,
		"Campus Land Plots"
	) as Node3D
	if not is_instance_valid(section_root):
		push_error("[Company Campus] The authored campus land-plots scene could not be loaded.")
		return
	section_root.name = "Campus_Sections"
	section_root.set_meta("section_count", LAND_PARCEL_COUNT)
	section_root.set_meta("layout", "eight_columns_four_rows")
	section_root.set_meta("grid_columns", CAMPUS_GRID_COLUMNS)
	section_root.set_meta("grid_rows", CAMPUS_GRID_ROWS)
	section_root.set_meta("property_model", "thirty_two_independent_land_parcels")
	section_root.set_meta("plot_size_metres", Vector2(SECTION_HALF_WIDTH * 2.0, SECTION_HALF_DEPTH * 2.0))
	add_child(section_root)

	for section_index in range(LAND_PARCEL_COUNT):
		var row_index := floori(float(section_index) / float(CAMPUS_GRID_COLUMNS))
		var column_index := section_index % CAMPUS_GRID_COLUMNS
		var section := section_root.get_node_or_null("Section_%02d" % (section_index + 1)) as Node3D
		if not is_instance_valid(section):
			push_error("[Company Campus] The authored campus land-plots scene is missing Section_%02d." % (section_index + 1))
			return
		var parcel_id := "LAND-%02d" % (section_index + 1)
		var parcel_tenure := "starter_access" if section_index == 0 else "not_acquired"
		for parcel in land_parcels:
			if str(parcel.get("id", "")) == parcel_id:
				parcel_tenure = str(parcel.get("tenure_status", parcel_tenure))
				break
		var internal_sides := _get_internal_plot_sides(row_index, column_index)
		section.set_meta("section_number", section_index + 1)
		section.set_meta("section_name", _get_plot_display_name(section_index, false))
		section.set_meta("property_id", parcel_id)
		section.set_meta("is_individual_land_parcel", true)
		section.set_meta("property_area_square_metres", SECTION_HALF_WIDTH * 2.0 * SECTION_HALF_DEPTH * 2.0)
		section.set_meta("plot_size_metres", Vector2(SECTION_HALF_WIDTH * 2.0, SECTION_HALF_DEPTH * 2.0))
		section.set_meta("grid_row", row_index)
		section.set_meta("grid_column", column_index)
		section.set_meta("entrance_sides", internal_sides.duplicate())
		section.set_meta("access_granted", _is_section_accessible(section_index))
		section.set_meta("access_status", "accessible" if _is_section_accessible(section_index) else "locked")
		section.set_meta("tenure_status", parcel_tenure)
		section.set_meta("section_bounds_local", Vector4(-SECTION_HALF_WIDTH, -SECTION_HALF_DEPTH, SECTION_HALF_WIDTH, SECTION_HALF_DEPTH))
		await get_tree().process_frame

	# Keep the separate owned-plot gate workflow; it is not the retired wooden fence.
	owned_plot_gate_construction_manager = OwnedPlotGateConstructionManagerScript.new()
	owned_plot_gate_construction_manager.name = "Owned_Plot_Gate_Construction_Manager"
	add_child(owned_plot_gate_construction_manager)
	owned_plot_gate_construction_manager.call(
		"initialize",
		configured_owned_plot_gates,
		configured_pending_owned_plot_gate,
		configured_game_date_unix,
		_get_accessible_plot_ids_for_gate_manager()
	)
	owned_plot_gate_construction_manager.call("set_clock_paused", configured_game_clock_paused)
	setup_progress.emit("Campus plots ready", progress_end)







func _is_on_asphalt_road(x: float, z: float) -> bool:
	var road_clearance := INTERNAL_ROAD_WIDTH * 0.5 + 0.25
	for road_x in ROAD_VERTICAL_CENTERS:
		if absf(x - road_x) < road_clearance:
			return true
	for road_z in ROAD_HORIZONTAL_CENTERS:
		if absf(z - road_z) < road_clearance:
			return true
	return false


func _is_inside_plot_area(x: float, z: float, margin: float = 0.0) -> bool:
	var plot_half_width := SECTION_HALF_WIDTH - maxf(margin, 0.0)
	var plot_half_depth := SECTION_HALF_DEPTH - maxf(margin, 0.0)
	if plot_half_width <= 0.0 or plot_half_depth <= 0.0:
		return false
	for plot_x in SECTION_COLUMN_CENTERS:
		if absf(x - plot_x) > plot_half_width:
			continue
		for plot_z in SECTION_ROW_CENTERS:
			if absf(z - plot_z) <= plot_half_depth:
				return true
	return false














func _build_campus_trees_batched(progress_start: float, progress_end: float) -> void:
	var trunk_material := StandardMaterial3D.new()
	trunk_material.albedo_color = Color.WHITE
	trunk_material.albedo_texture = _create_tree_bark_texture()
	trunk_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	trunk_material.uv1_scale = Vector3.ONE
	trunk_material.roughness = 0.98
	trunk_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var leaf_material := StandardMaterial3D.new()
	leaf_material.vertex_color_use_as_albedo = true
	leaf_material.roughness = 0.92
	leaf_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	var trunk_mesh := _create_tree_trunk_mesh(trunk_material)
	var canopy_mesh := _create_tree_canopy_mesh(leaf_material)
	var positions: Array[Vector3] = []
	var edge_centers := [
		Vector3(-398.0, 0.0, 0.0),
		Vector3(398.0, 0.0, 0.0),
		Vector3(0.0, 0.0, -298.0),
		Vector3(0.0, 0.0, 298.0)
	]
	var edge_transforms: Array = []
	var edge_foliage_colors: Array = []
	for edge_index in range(4):
		edge_transforms.append([])
		edge_foliage_colors.append([])

	# Keep all perimeter tree trunks outside the fenced plot footprints. The
	# six-metre border strip remains green without placing blockers in plots or roads.
	var perimeter_tree_z_positions := [-260.0, -220.0, -185.0, -110.0, -75.0, -35.0, 35.0, 75.0, 110.0, 185.0, 260.0]
	for z in perimeter_tree_z_positions:
		positions.append(Vector3(-398.0, 0.0, z))
		positions.append(Vector3(398.0, 0.0, z))
	var perimeter_tree_x_positions := [-380.0, -340.0, -280.0, -240.0, -120.0, -80.0, 80.0, 120.0, 240.0, 280.0, 340.0]
	for x in perimeter_tree_x_positions:
		positions.append(Vector3(x, 0.0, -298.0))
		positions.append(Vector3(x, 0.0, 298.0))

	var trunk_multi := MultiMesh.new()
	trunk_multi.transform_format = MultiMesh.TRANSFORM_3D
	trunk_multi.mesh = trunk_mesh
	trunk_multi.instance_count = positions.size()
	var canopy_multi := MultiMesh.new()
	canopy_multi.transform_format = MultiMesh.TRANSFORM_3D
	canopy_multi.mesh = canopy_mesh
	# Configure the mesh before allocating the color buffer. MultiMesh color
	# storage must be enabled while instance_count is still zero.
	canopy_multi.use_colors = true
	canopy_multi.instance_count = positions.size()
	var foliage_palette: Array[Color] = [
		Color("#477B3D"), Color("#548448"), Color("#688F4E"),
		Color("#3F6F3C"), Color("#78915A"), Color("#4A7545")
	]

	var rng := RandomNumberGenerator.new()
	rng.seed = 72519
	var tree_collision_body := StaticBody3D.new()
	tree_collision_body.name = "Campus_Tree_Collisions"
	tree_collision_body.collision_layer = 1
	tree_collision_body.collision_mask = 0
	tree_collision_body.set_meta("blocks_player", true)
	tree_collision_body.set_meta("tree_collision_count", positions.size())
	for index in range(positions.size()):
		var size_x := rng.randf_range(0.82, 1.18)
		var size_y := rng.randf_range(0.88, 1.24)
		var size_z := rng.randf_range(0.82, 1.18)
		var yaw := rng.randf_range(0.0, TAU)
		var tree_instance_basis := Basis(Vector3.UP, yaw).scaled(Vector3(size_x, size_y, size_z))
		var tree_instance_transform := Transform3D(tree_instance_basis, positions[index])
		trunk_multi.set_instance_transform(index, tree_instance_transform)
		canopy_multi.set_instance_transform(index, tree_instance_transform)

		var edge_index := 0
		if absf(positions[index].x) > 390.0:
			edge_index = 0 if positions[index].x < 0.0 else 1
		else:
			edge_index = 2 if positions[index].z < 0.0 else 3
		var chunk_transform := tree_instance_transform
		chunk_transform.origin -= edge_centers[edge_index]
		edge_transforms[edge_index].append(chunk_transform)
		# Choose shades in each visible edge batch's local order. A stride of
		# two cycles through three clearly distinct natural greens, ensuring
		# neighboring trees never inherit the same base foliage shade.
		var local_tree_index: int = edge_foliage_colors[edge_index].size()
		var foliage_color_index := posmod(local_tree_index * 2 + edge_index, foliage_palette.size())
		var foliage_tint: Color = foliage_palette[foliage_color_index] * rng.randf_range(0.94, 1.06)
		canopy_multi.set_instance_color(index, foliage_tint)
		edge_foliage_colors[edge_index].append(foliage_tint)

		var trunk_collision := CollisionShape3D.new()
		trunk_collision.name = "TreeTrunkCollision_%02d" % (index + 1)
		var trunk_shape := CylinderShape3D.new()
		trunk_shape.radius = 0.25 * maxf(size_x, size_z)
		trunk_shape.height = 4.35 * size_y
		trunk_collision.shape = trunk_shape
		trunk_collision.position = positions[index] + Vector3.UP * (trunk_shape.height * 0.5)
		tree_collision_body.add_child(trunk_collision)
		if (index + 1) % 8 == 0 or index + 1 == positions.size():
			setup_progress.emit("Generating campus grounds and landscaping", lerpf(progress_start, progress_end * 0.94, float(index + 1) / float(positions.size())))
			await get_tree().process_frame
	add_child(tree_collision_body)

	# Aggregate compatibility buffers are retained off the player camera's
	# render layer. The four spatial chunks below are what the camera draws.
	var trunks := MultiMeshInstance3D.new()
	trunks.name = "Campus_Tree_Trunks"
	trunks.multimesh = trunk_multi
	trunks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trunks.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	trunks.layers = 2
	trunks.set_meta("tree_count", positions.size())
	trunks.set_meta("rendering_role", "compatibility_buffer_excluded_from_player_camera")
	add_child(trunks)

	var canopies := MultiMeshInstance3D.new()
	canopies.name = "Campus_Tree_Canopies"
	canopies.multimesh = canopy_multi
	canopies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	canopies.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	canopies.layers = 2
	canopies.set_meta("tree_count", positions.size())
	canopies.set_meta("rendering_role", "compatibility_buffer_excluded_from_player_camera")
	add_child(canopies)

	var tree_chunks_root := Node3D.new()
	tree_chunks_root.name = "Campus_Tree_Visual_Chunks"
	tree_chunks_root.set_meta("chunk_count", 4)
	tree_chunks_root.set_meta("chunking_strategy", "one_multimesh_per_campus_edge")
	tree_chunks_root.set_meta("visibility_range_end_metres", TREE_CHUNK_VISIBILITY_END)
	add_child(tree_chunks_root)

	var edge_names := ["West", "East", "North", "South"]
	for edge_index in range(4):
		var transforms: Array = edge_transforms[edge_index]
		var edge_multi := MultiMesh.new()
		edge_multi.transform_format = MultiMesh.TRANSFORM_3D
		edge_multi.mesh = trunk_mesh
		edge_multi.instance_count = transforms.size()
		var canopy_edge_multi := MultiMesh.new()
		canopy_edge_multi.transform_format = MultiMesh.TRANSFORM_3D
		canopy_edge_multi.mesh = canopy_mesh
		# Enable per-instance colors before allocating this edge's instance buffer.
		canopy_edge_multi.use_colors = true
		canopy_edge_multi.instance_count = transforms.size()
		for local_index in range(transforms.size()):
			var tree_transform: Transform3D = transforms[local_index]
			edge_multi.set_instance_transform(local_index, tree_transform)
			canopy_edge_multi.set_instance_transform(local_index, tree_transform)
			canopy_edge_multi.set_instance_color(local_index, edge_foliage_colors[edge_index][local_index])
		for component in [
			{"suffix": "Trunks", "multi": edge_multi},
			{"suffix": "Canopies", "multi": canopy_edge_multi}
		]:
			var chunk := MultiMeshInstance3D.new()
			chunk.name = "Campus_Trees_%s_Chunk" % [edge_names[edge_index] + "_" + str(component["suffix"])]
			chunk.position = edge_centers[edge_index]
			chunk.multimesh = component["multi"]
			chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			chunk.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			chunk.visibility_range_end = TREE_CHUNK_VISIBILITY_END
			chunk.set_meta("tree_edge", edge_names[edge_index].to_lower())
			chunk.set_meta("tree_count", transforms.size())
			if str(component["suffix"]) == "Canopies":
				chunk.set_meta("foliage_instance_tints", edge_foliage_colors[edge_index].duplicate())
			tree_chunks_root.add_child(chunk)

	set_meta("tree_render_chunk_count", 4)
	set_meta("tree_render_instance_count", positions.size())
	set_meta("tree_foliage_palette_count", foliage_palette.size())
	set_meta("tree_foliage_rendering", "shared_leaf_mesh_with_per_instance_shade_palette")



func _create_tree_bark_texture() -> Texture2D:
	var bark_texture_size := 128
	var image := Image.create(bark_texture_size, bark_texture_size, false, Image.FORMAT_RGBA8)
	var base := Color("#60432E")
	for y in range(bark_texture_size):
		var v := float(y) / float(bark_texture_size)
		for x in range(bark_texture_size):
			var u := float(x) / float(bark_texture_size)
			var grain := sin(TAU * u * 19.0 + sin(TAU * v * 3.0) * 0.55)
			var fibre := sin(TAU * u * 43.0 + TAU * v * 2.0) * 0.32
			var bark_fleck := cos(TAU * (u * 11.0 + v * 7.0)) * 0.28
			var tone := clampf(0.78 + grain * 0.075 + fibre * 0.026 + bark_fleck * 0.022, 0.60, 0.94)
			image.set_pixel(x, y, Color(base.r * tone, base.g * tone, base.b * tone, 1.0))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	texture.resource_name = "Campus_Shared_Bark_Grain_128"
	return texture


func _create_tree_trunk_mesh(material: Material) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	_append_tapered_branch(surface, Vector3.ZERO, Vector3(0.0, 4.35, 0.0), 0.22, 0.095, 9)
	for branch_index in range(7):
		var angle := TAU * float(branch_index) / 7.0
		var start_height := 2.05 + float(branch_index % 3) * 0.40
		var end_height := 3.45 + float(branch_index % 2) * 0.55
		var end_position := Vector3(cos(angle) * rngless_branch_length(branch_index), end_height, sin(angle) * rngless_branch_length(branch_index))
		_append_tapered_branch(surface, Vector3(0.0, start_height, 0.0), end_position, 0.095, 0.025, 6)
	surface.generate_normals()
	return surface.commit()


func rngless_branch_length(branch_index: int) -> float:
	return 0.92 + float((branch_index * 37) % 5) * 0.10


func _append_tapered_branch(surface: SurfaceTool, start: Vector3, finish: Vector3, start_radius: float, end_radius: float, side_count: int) -> void:
	var axis := (finish - start).normalized()
	var tangent := axis.cross(Vector3.UP)
	if tangent.length_squared() < 0.001:
		tangent = axis.cross(Vector3.RIGHT)
	tangent = tangent.normalized()
	var bitangent := axis.cross(tangent).normalized()
	var start_ring: Array[Vector3] = []
	var end_ring: Array[Vector3] = []
	for side_index in range(side_count):
		var angle := TAU * float(side_index) / float(side_count)
		var radial := tangent * cos(angle) + bitangent * sin(angle)
		start_ring.append(start + radial * start_radius)
		end_ring.append(finish + radial * end_radius)
	for side_index in range(side_count):
		var next_index := (side_index + 1) % side_count
		var u0 := float(side_index) / float(side_count)
		var u1 := float(side_index + 1) / float(side_count)
		surface.set_uv(Vector2(u0, 0.0))
		surface.add_vertex(start_ring[side_index])
		surface.set_uv(Vector2(u0, 1.0))
		surface.add_vertex(end_ring[side_index])
		surface.set_uv(Vector2(u1, 1.0))
		surface.add_vertex(end_ring[next_index])
		surface.set_uv(Vector2(u0, 0.0))
		surface.add_vertex(start_ring[side_index])
		surface.set_uv(Vector2(u1, 1.0))
		surface.add_vertex(end_ring[next_index])
		surface.set_uv(Vector2(u1, 0.0))
		surface.add_vertex(start_ring[next_index])


func _create_tree_canopy_mesh(material: Material) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	var centers := [
		Vector3(0.0, 4.45, 0.0),
		Vector3(0.83, 3.95, 0.22),
		Vector3(-0.82, 4.02, -0.18),
		Vector3(0.18, 4.12, 0.92),
		Vector3(-0.12, 4.08, -0.95),
		Vector3(0.72, 4.55, -0.58),
		Vector3(-0.72, 4.48, 0.56)
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 18731
	for index in range(centers.size()):
		var size := rng.randf_range(0.88, 1.12)
		var radii := Vector3(1.12, 0.82, 1.06) * size
		var green_variation := rng.randf_range(0.84, 1.12)
		var leaf_color := Color(0.16, 0.34, 0.105, 1.0) * green_variation
		_append_leaf_cluster(surface, centers[index], radii, leaf_color)
	surface.generate_normals()
	return surface.commit()


func _append_leaf_cluster(surface: SurfaceTool, center: Vector3, radii: Vector3, base_color: Color) -> void:
	const RINGS := 7
	const SIDES := 12
	var points: Array = []
	for ring in range(RINGS + 1):
		var row: Array[Vector3] = []
		var latitude := PI * float(ring) / float(RINGS)
		for side in range(SIDES):
			var longitude := TAU * float(side) / float(SIDES)
			var unit := Vector3(sin(latitude) * cos(longitude), cos(latitude), sin(latitude) * sin(longitude))
			var wobble := 1.0 + sin(longitude * 3.0 + latitude * 4.0) * 0.035 + cos(longitude * 5.0 - latitude * 2.0) * 0.018
			row.append(center + Vector3(unit.x * radii.x, unit.y * radii.y, unit.z * radii.z) * wobble)
		points.append(row)
	for ring in range(RINGS):
		for side in range(SIDES):
			var next_side := (side + 1) % SIDES
			var brightness := 0.90 + float((ring * 7 + side * 3) % 9) * 0.025
			var color := base_color * brightness
			var a: Vector3 = points[ring][side]
			var b: Vector3 = points[ring + 1][side]
			var c: Vector3 = points[ring + 1][next_side]
			var d: Vector3 = points[ring][next_side]
			_add_colored_triangle(surface, a, b, c, color)
			_add_colored_triangle(surface, a, c, d, color)


func _add_colored_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	surface.set_color(color)
	surface.add_vertex(a)
	surface.set_color(color)
	surface.add_vertex(b)
	surface.set_color(color)
	surface.add_vertex(c)


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "PlayerCharacter"
	player.position = STARTER_PLOT_SPAWN_POSITION
	player.collision_layer = 1
	player.collision_mask = 1
	player.floor_snap_length = HumanoidStepUpController.MAX_STEP_HEIGHT_METRES + HumanoidStepUpController.FLOOR_SNAP_PADDING_METRES
	player.safe_margin = 0.06
	player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	player.set_meta("automatic_step_up_enabled", true)
	player.set_meta("automatic_step_up_max_height_metres", HumanoidStepUpController.MAX_STEP_HEIGHT_METRES)
	player.set_meta("automatic_step_up_profile", "grounded_wall_clearance_and_walkable_landing_probe")
	player.set_meta("motion_model", "continuous_velocity")
	player.set_meta("motion_animation_drives_translation", false)
	player.set_meta("walk_speed_max_metres_per_second", WALK_SPEED_MAX)
	player.set_meta("run_speed_max_metres_per_second", RUN_SPEED_MAX)
	player.set_meta("sprint_control", "tap_run_button_to_toggle_or_hold_left_shift")
	player.set_meta("jump_control", "tap_when_grounded")
	player.set_meta("bend_control", "tap_to_toggle_lower_stance")
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.29
	capsule.height = STANDING_CAPSULE_HEIGHT
	player_collision_shape = CollisionShape3D.new()
	player_collision_shape.name = "Humanoid_Collision"
	player_collision_shape.shape = capsule
	player_collision_shape.position.y = STANDING_CAPSULE_HEIGHT * 0.5
	player.add_child(player_collision_shape)
	add_child(player)
	player.get_global_transform_interpolated()
	player.reset_physics_interpolation()

func _build_camera() -> void:
	player_camera = Camera3D.new()
	player_camera.name = "PlayerCamera"
	player_camera.fov = 78.0
	player_camera.near = 0.08
	player_camera.far = CAMPUS_CAMERA_FAR
	player_camera.cull_mask = 1
	player_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(player_camera)
	player_camera.make_current()
	_build_interaction_proximity_sensor()


func _build_interaction_proximity_sensor() -> void:
	interaction_proximity_sensor = Area3D.new()
	interaction_proximity_sensor.name = "InteractionProximitySensor"
	interaction_proximity_sensor.collision_layer = 0
	interaction_proximity_sensor.collision_mask = WORLD_INTERACTION_COLLISION_LAYER
	interaction_proximity_sensor.monitoring = true
	interaction_proximity_sensor.monitorable = false
	interaction_proximity_sensor.set_meta("sensor_profile", "camera_centered_spherical_world_interaction_range")
	interaction_proximity_sensor.set_meta("interaction_radius_metres", DOOR_INTERACTION_RADIUS)
	var sensor_shape := CollisionShape3D.new()
	sensor_shape.name = "InteractionProximityShape"
	var sensor_sphere := SphereShape3D.new()
	sensor_sphere.radius = DOOR_INTERACTION_RADIUS
	sensor_shape.shape = sensor_sphere
	interaction_proximity_sensor.add_child(sensor_shape)
	player_camera.add_child(interaction_proximity_sensor)

func _career_company_identity_width(company_name: String) -> float:
	var font: Font = ThemeDB.fallback_font
	var name_width := font.get_string_size(company_name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16).x
	var brand_width := font.get_string_size("DIGITAL WORLD MOBILES", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 8).x
	return clampf(maxf(name_width, brand_width) + 16.0, 118.0, 232.0)


func _update_career_identity_card_width() -> void:
	if not is_instance_valid(career_identity_card):
		return
	var card_width := _career_company_identity_width(career_company_name)
	career_identity_card.custom_minimum_size = Vector2(card_width, 48.0)
	if is_instance_valid(career_company_label):
		career_company_label.custom_minimum_size = Vector2(card_width - 12.0, 0.0)


func _build_career_hud(root: Control) -> void:
	# This is only a transparent horizontal layout row. Each item below owns
	# its own card so the campus remains visible between the HUD elements.
	var row := HBoxContainer.new()
	row.name = "CampusCareerStatusBar"
	row.anchor_left = 0.0
	row.anchor_top = 0.0
	row.anchor_right = 1.0
	row.anchor_bottom = 0.0
	row.offset_left = 14.0
	row.offset_top = 10.0
	row.offset_right = -14.0
	row.offset_bottom = 78.0
	row.add_theme_constant_override("separation", 8)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(row)

	var insignia_frame := PanelContainer.new()
	insignia_frame.name = "CampusCompanyInsigniaFrame"
	insignia_frame.custom_minimum_size = Vector2(48.0, 48.0)
	_apply_career_hud_card_style(insignia_frame)
	row.add_child(insignia_frame)

	var insignia := TextureRect.new()
	insignia.name = "CampusCompanyInsignia"
	insignia.texture = career_insignia_texture
	insignia.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	insignia.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	insignia.custom_minimum_size = Vector2(40.0, 40.0)
	insignia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	insignia_frame.add_child(insignia)

	career_identity_card = PanelContainer.new()
	career_identity_card.name = "CampusCompanyIdentityCard"
	career_identity_card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	career_identity_card.custom_minimum_size = Vector2(_career_company_identity_width(career_company_name), 48.0)
	_apply_career_hud_card_style(career_identity_card)
	row.add_child(career_identity_card)

	# Keep company identity at the left and push all financial/time controls
	# together to the far right edge of the landscape HUD.
	var alignment_spacer := Control.new()
	alignment_spacer.name = "CampusCareerHudAlignmentSpacer"
	alignment_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	alignment_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(alignment_spacer)

	var identity := VBoxContainer.new()
	identity.name = "CampusCompanyIdentity"
	identity.alignment = BoxContainer.ALIGNMENT_CENTER
	identity.add_theme_constant_override("separation", 1)
	career_identity_card.add_child(identity)

	var brand := Label.new()
	brand.text = "DIGITAL WORLD MOBILES"
	brand.add_theme_font_size_override("font_size", 8)
	brand.add_theme_color_override("font_color", Color("#D2A15C"))
	identity.add_child(brand)

	career_company_label = Label.new()
	career_company_label.name = "CampusCompanyName"
	career_company_label.text = career_company_name
	career_company_label.tooltip_text = career_company_name
	career_company_label.clip_text = true
	career_company_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	career_company_label.add_theme_font_size_override("font_size", 16)
	career_company_label.add_theme_color_override("font_color", Color("#F4F7FA"))
	career_company_label.custom_minimum_size = Vector2(career_identity_card.custom_minimum_size.x - 12.0, 0.0)
	identity.add_child(career_company_label)

	var balance_card := _make_career_metric_card("CampusBalanceCard", "BALANCE")
	row.add_child(balance_card)
	career_balance_label = balance_card.find_child("Value", true, false) as Label
	career_balance_label.name = "CampusBalanceValue"
	career_balance_label.text = career_balance_text

	var date_card := _make_career_metric_card("CampusDateCard", "DATE")
	row.add_child(date_card)
	career_date_label = date_card.find_child("Value", true, false) as Label
	career_date_label.name = "CampusDateValue"
	career_date_label.text = career_date_text

	var clock_card := PanelContainer.new()
	clock_card.name = "CampusGameClockCard"
	clock_card.custom_minimum_size = Vector2(90.0, 48.0)
	_apply_career_hud_card_style(clock_card)
	row.add_child(clock_card)

	career_clock_button = Button.new()
	career_clock_button.name = "CampusGameClockControl"
	career_clock_button.custom_minimum_size = Vector2(84.0, 42.0)
	career_clock_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	career_clock_button.focus_mode = Control.FOCUS_NONE
	career_clock_button.text = "▶  PLAY" if career_clock_paused else "Ⅱ  PAUSE"
	_style_overlay_button(career_clock_button)
	career_clock_button.add_theme_font_size_override("font_size", 10)
	career_clock_button.pressed.connect(func(): game_clock_toggle_requested.emit())
	clock_card.add_child(career_clock_button)


func _apply_career_hud_card_style(card: PanelContainer) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.035, 0.045, 0.78)
	style.border_color = Color(0.62, 0.49, 0.31, 0.72)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 5.0
	style.content_margin_right = 5.0
	style.content_margin_top = 3.0
	style.content_margin_bottom = 3.0
	card.add_theme_stylebox_override("panel", style)


func _make_career_metric_card(card_name: String, caption: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = card_name
	card.custom_minimum_size = Vector2(104.0, 46.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.075, 0.088, 0.92)
	style.border_color = Color(0.35, 0.43, 0.48, 0.72)
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.content_margin_left = 7.0
	style.content_margin_right = 7.0
	style.content_margin_top = 3.0
	style.content_margin_bottom = 3.0
	card.add_theme_stylebox_override("panel", style)

	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 0)
	card.add_child(content)
	var caption_label := Label.new()
	caption_label.text = caption
	caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption_label.add_theme_font_size_override("font_size", 7)
	caption_label.add_theme_color_override("font_color", Color("#A9BAC8"))
	content.add_child(caption_label)
	var value_label := Label.new()
	value_label.name = "Value"
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value_label.clip_text = true
	value_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	value_label.add_theme_font_size_override("font_size", 11)
	value_label.add_theme_color_override("font_color", Color("#F4F7FA"))
	content.add_child(value_label)
	return card


func _build_overlay_batched() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Campus_Controls_Layer"
	layer.layer = 30
	# CanvasLayer visibility is independent of the parent Node3D's visibility.
	# Keep all campus HUD and touch controls hidden throughout startup loading.
	layer.visible = false
	add_child(layer)

	var root := Control.new()
	root.name = "CampusOverlay"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	overlay_root = root
	_build_career_hud(root)
	setup_progress.emit("Setting up first-person campus controls", 45.0)
	await get_tree().process_frame

	movement_joystick = JoystickScript.new() as Control
	movement_joystick.name = "MovementJoystick"
	movement_joystick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	movement_joystick.offset_left = 22.0
	movement_joystick.offset_top = -257.2
	movement_joystick.offset_right = 257.2
	movement_joystick.offset_bottom = -22.0
	movement_joystick.custom_minimum_size = Vector2(235.2, 235.2)
	root.add_child(movement_joystick)
	_build_sprint_button(root)
	_build_jump_and_bend_buttons(root)
	_build_world_interaction_button(root)
	_build_building_placement_hint(root)
	setup_progress.emit("Setting up first-person campus controls", 55.0)
	await get_tree().process_frame

	setup_progress.emit("Setting up first-person campus controls", 100.0)
	await get_tree().process_frame




func _build_sprint_button(root: Control) -> void:
	sprint_button = _make_player_action_button("RUN", "SprintButton", -198.0, "Tap to toggle running on/off")
	sprint_button.toggle_mode = true
	sprint_button.set_meta("tap_to_toggle_sprint", true)
	sprint_button.set_meta("control_side", "left")
	sprint_button.set_meta("sprint_speed_max_metres_per_second", RUN_SPEED_MAX)
	sprint_button.toggled.connect(_set_sprint_pressed)
	root.add_child(sprint_button)

func _style_sprint_button(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#1C3037")
		style.border_color = Color("#86BDB4")
		style.set_border_width_all(2)
		style.set_corner_radius_all(41)
		if state == "hover":
			style.bg_color = Color("#294A4F")
		elif state == "pressed":
			style.bg_color = Color("#397D70")
		button.add_theme_stylebox_override(state, style)
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", Color("#F0FAF7"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)


func _set_sprint_pressed(pressed: bool) -> void:
	sprint_requested = pressed
	if is_instance_valid(sprint_button):
		sprint_button.set_meta("sprint_active", pressed)
		sprint_button.modulate = Color("#B7F3D8") if pressed else Color.WHITE
		if sprint_button.toggle_mode and sprint_button.button_pressed != pressed:
			sprint_button.set_pressed_no_signal(pressed)


func _set_bend_pressed(pressed: bool) -> void:
	if not is_instance_valid(player_collision_shape):
		return
	var capsule := player_collision_shape.shape as CapsuleShape3D
	if capsule == null:
		return
	bend_requested = pressed
	capsule.height = BENT_CAPSULE_HEIGHT if pressed else STANDING_CAPSULE_HEIGHT
	player_collision_shape.position.y = capsule.height * 0.5
	camera_eye_height = BENT_EYE_HEIGHT if pressed else FIRST_PERSON_EYE_HEIGHT
	if is_instance_valid(bend_button) and bend_button.toggle_mode and bend_button.button_pressed != pressed:
		bend_button.set_pressed_no_signal(pressed)


func _request_jump() -> void:
	if is_instance_valid(player) and player.is_on_floor():
		player.velocity.y = JUMP_VELOCITY

func _transport_to_campus_section(section_index: int) -> void:
	if not is_instance_valid(player) or section_index < 0 or section_index >= LAND_PARCEL_COUNT:
		return
	if not _is_section_accessible(section_index):
		var locked_parcel_id := "LAND-%02d" % (section_index + 1)
		set_meta("last_locked_land_request", locked_parcel_id)
		return
	var row_index := floori(float(section_index) / float(CAMPUS_GRID_COLUMNS))
	var column_index := section_index % CAMPUS_GRID_COLUMNS
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(
		SECTION_COLUMN_CENTERS[column_index],
		player.global_position.y,
		SECTION_ROW_CENTERS[row_index]
	)
	player.reset_physics_interpolation()
	player.set_meta("last_explore_section_index", section_index)
	set_meta("last_explore_section", section_index + 1)
	_update_camera()


func _style_overlay_button(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.035, 0.055, 0.045, 0.78)
		style.border_color = Color(0.83, 0.87, 0.77, 0.55)
		if state == "hover":
			style.bg_color = Color(0.12, 0.17, 0.12, 0.94)
		elif state == "pressed":
			style.bg_color = Color(0.20, 0.25, 0.17, 0.96)
		style.set_border_width_all(1)
		style.set_corner_radius_all(12)
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color("#f4f2e9"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_font_size_override("font_size", 13)


func _request_back() -> void:
	back_requested.emit()


func _add_capsule(parent: Node3D, node_name: String, radius: float, height: float, local_position: Vector3, material: Material, segments: int) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 6
	instance.mesh = mesh
	instance.position = local_position
	instance.material_override = material
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(instance)
	return instance


func _add_sphere(parent: Node3D, node_name: String, radius: float, local_position: Vector3, material: Material, segments: int) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = 8
	instance.mesh = mesh
	instance.position = local_position
	instance.material_override = material
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(instance)
	return instance


func _add_box(parent: Node3D, node_name: String, size: Vector3, local_position: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.position = local_position
	instance.material_override = material
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(instance)
	return instance


func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material

