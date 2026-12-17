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
const OSPhoneModelScript = preload("res://scripts/os_worksite_phone_model.gd")
const OwnedPlotGateConstructionManagerScript = preload("res://scripts/world/owned_plot_gate_construction_manager.gd")
const AuthoredSceneLoader = preload("res://scripts/core/authored_scene_loader.gd")
const GROUND_CONSTRUCTION_WORKSITE_SCENE_PATH := "res://scenes/ground_construction_worksite.tscn"
const CAMPUS_GROUND_BASE_SCENE_PATH := "res://scenes/campus_ground_base.tscn"
const CAMPUS_LAND_PLOTS_SCENE_PATH := "res://scenes/campus_land_plots.tscn"
const GroundSurfaceLibraryScript = preload("res://scripts/world/ground_surface_library.gd")
const FenceGeometryScript = preload("res://scripts/world/fence_geometry.gd")
const FenceMaterialLibraryScript = preload("res://scripts/world/fence_material_library.gd")
const TrackedExcavatorScene: PackedScene = preload("res://assets/machinery/tracked_excavator.glb")
const TelehandlerScene: PackedScene = preload("res://assets/machinery/telehandler.glb")
const CampusBuildingConstructionManagerScript = preload("res://scripts/world/campus_building_construction_manager.gd")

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
const CAMPUS_FOG_START := 165.0
const CAMPUS_FOG_END := 300.0
const GRASS_CHUNK_VISIBILITY_END := 105.0
const TREE_CHUNK_VISIBILITY_END := 270.0
const FENCE_CHUNK_VISIBILITY_END := 205.0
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
const PHONE_BUTTON_SIZE := Vector2(54.0, 54.0)
const PHONE_BODY_ASPECT_RATIO := 1.45 / 2.92
const PHONE_BODY_HEIGHT_RATIO := 1.0
const PHONE_BODY_EDGE_MARGIN := 2.0
const PHONE_BODY_BUTTON_GAP := 26.0
const PHONE_BUTTON_STACK_GAP := 10.0
const PHONE_BODY_LEFT_CLEARANCE := 230.0
const GRASS_INSTANCE_COUNT := 7600
const GRASS_BLADE_COUNT := 6
const MAINTAINED_GRASS_RATIO := 0.72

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
const SECTION_GATE_WIDTH := 8.0
const INTERNAL_ROAD_WIDTH := 12.0
const ASPHALT_TEXTURE_REPEAT_METRES := 3.0
const CENTRAL_DIVIDING_AISLE_WIDTH := INTERNAL_ROAD_WIDTH
const ROAD_VERTICAL_CENTERS := [-300.0, -200.0, -100.0, 0.0, 100.0, 200.0, 300.0]
const ROAD_HORIZONTAL_CENTERS := [-150.0, 0.0, 150.0]
const STARTER_LAND_PARCEL_ID := "LAND-01"
const FENCE_UPGRADE_FULL_COSTS := {
	2: 2000000,
	3: 3500000,
	4: 5000000
}
const FENCE_UPGRADE_TIER_NAMES := {
	1: "Wooden Fence",
	2: "Plastered Concrete Wall",
	3: "Modern Steel Security Fence",
	4: "Premium Architectural Security Fence"
}
const STARTER_PLOT_SPAWN_POSITION := Vector3(-202.0, 0.0, 225.0)
const LAND_PARCEL_COUNT := 32
const FENCE_COLLISION_PICKETS_PER_SPAN := 10
const CAMPUS_FENCE_HEIGHT_METRES := 3.0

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
@export_storage var phone_button: Button
@export_storage var phone_control_buttons: Array[Button] = []
@export_storage var phone_device: SubViewportContainer
@export_storage var phone_viewport: SubViewport
@export_storage var phone_model: Node3D
@export_storage var phone_screen_ui: Panel
@export_storage var phone_home_view: Control
@export_storage var explore_app_view: Control
@export_storage var explore_status_label: Label
@export_storage var explore_section_buttons: Array[Button] = []
@export_storage var phone_app_views: Dictionary = {}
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
@export_storage var _property_gate_mesh: Mesh
@export_storage var _property_gate_material: StandardMaterial3D
@export_storage var _plot_grass_material: StandardMaterial3D
@export_storage var _asphalt_texture: Texture2D
@export_storage var fence_construction_manager: Node
@export_storage var owned_plot_gate_construction_manager: Node
@export_storage var ground_construction_manager: Node
@export_storage var configured_pending_ground_upgrade: Dictionary = {}
@export_storage var configured_owned_plot_gates: Dictionary = {}
@export_storage var configured_pending_owned_plot_gate: Dictionary = {}
@export_storage var configured_fence_level := 1
@export_storage var configured_pending_fence_upgrade: Dictionary = {}
@export_storage var configured_fence_section_index := 0
@export_storage var configured_game_date_unix := 1577836800.0
@export_storage var configured_game_clock_paused := false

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
		if is_instance_valid(fence_construction_manager):
			fence_construction_manager.call("set_clock_paused", career_clock_paused)
		if is_instance_valid(owned_plot_gate_construction_manager):
			owned_plot_gate_construction_manager.call("set_clock_paused", career_clock_paused)
		if is_instance_valid(ground_construction_manager):
			ground_construction_manager.call("set_clock_paused", career_clock_paused)


func configure_fence_upgrade_state(installed_level: int, pending_upgrade: Dictionary, game_date_unix: float, active_section_index: int = -1) -> void:
	configured_fence_level = clampi(installed_level, 1, 4)
	configured_pending_fence_upgrade = pending_upgrade.duplicate(true)
	if configured_pending_fence_upgrade.has("section_index"):
		configured_fence_section_index = clampi(int(configured_pending_fence_upgrade.get("section_index", configured_fence_section_index)), 0, LAND_PARCEL_COUNT - 1)
	elif active_section_index >= 0:
		configured_fence_section_index = clampi(active_section_index, 0, LAND_PARCEL_COUNT - 1)
	configured_game_date_unix = game_date_unix
	if is_instance_valid(fence_construction_manager):
		fence_construction_manager.call("configure_state", configured_fence_level, configured_pending_fence_upgrade, configured_game_date_unix, configured_fence_section_index)


func update_fence_construction_clock(game_date_unix: float) -> void:
	configured_game_date_unix = game_date_unix
	if is_instance_valid(fence_construction_manager):
		fence_construction_manager.call("update_game_date", game_date_unix)


func get_active_land_parcel_id() -> String:
	return active_land_parcel_id


func configure_ground_upgrade_state(parcel_values: Array, pending_ground: Dictionary, game_date_unix: float) -> void:
	land_parcels.clear()
	for parcel_value in parcel_values:
		if parcel_value is Dictionary:
			land_parcels.append(parcel_value.duplicate(true))
	_ensure_default_land_parcels()
	configured_pending_ground_upgrade = pending_ground.duplicate(true)
	configured_game_date_unix = game_date_unix
	if is_instance_valid(ground_construction_manager):
		ground_construction_manager.call("configure_state", land_parcels, configured_pending_ground_upgrade, configured_game_date_unix)
		ground_construction_manager.call("set_clock_paused", configured_game_clock_paused)


func update_ground_construction_clock(game_date_unix: float) -> void:
	configured_game_date_unix = game_date_unix
	if is_instance_valid(ground_construction_manager):
		ground_construction_manager.call("update_game_date", game_date_unix)


func get_plot_grass_material() -> StandardMaterial3D:
	return _plot_grass_material


func configure_owned_plot_gate_state(installed_gates: Dictionary, pending_gate: Dictionary, game_date_unix: float) -> void:
	configured_owned_plot_gates = installed_gates.duplicate(true)
	configured_pending_owned_plot_gate = pending_gate.duplicate(true)
	configured_game_date_unix = game_date_unix
	if is_instance_valid(owned_plot_gate_construction_manager):
		owned_plot_gate_construction_manager.call("configure_state", configured_owned_plot_gates, configured_pending_owned_plot_gate, configured_game_date_unix)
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
	_refresh_explore_section_buttons()
	if is_instance_valid(ground_construction_manager):
		ground_construction_manager.call("configure_state", land_parcels, configured_pending_ground_upgrade, configured_game_date_unix)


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

	var gates_root := get_node_or_null("Campus_Wooden_Fences/Property_Gates") as Node3D
	if is_instance_valid(gates_root):
		var matching_gate_count := 0
		for gate_value in gates_root.get_children():
			var gate := gate_value as StaticBody3D
			if not is_instance_valid(gate) or str(gate.get_meta("property_id", "")) != parcel_id:
				continue
			matching_gate_count += 1
			gate.visible = not access_granted
			gate.set_meta("gate_locked", not access_granted)
			var gate_collision := gate.get_node_or_null("GateCollision") as CollisionShape3D
			if is_instance_valid(gate_collision):
				gate_collision.disabled = access_granted

		if matching_gate_count == 0:
			var row_index := floori(float(section_index) / float(CAMPUS_GRID_COLUMNS))
			var column_index := section_index % CAMPUS_GRID_COLUMNS
			var section_center := Vector3(SECTION_COLUMN_CENTERS[column_index], 0.0, SECTION_ROW_CENTERS[row_index])
			_create_property_gates_for_parcel(gates_root, section_center, section_index, access_granted)
		_refresh_property_gate_counts(gates_root)

	_refresh_explore_section_buttons()
	return true


func _refresh_explore_section_buttons() -> void:
	for section_index in range(explore_section_buttons.size()):
		var button := explore_section_buttons[section_index]
		var accessible := _is_section_accessible(section_index)
		var parcel_id := "LAND-%02d" % (section_index + 1)
		button.set_meta("property_access", "accessible" if accessible else "locked")
		button.set_meta("property_id", parcel_id)
		button.text = "%02d   %s   %s" % [section_index + 1, _get_plot_display_name(section_index, true), "OPEN" if accessible else "LOCKED"]
		button.tooltip_text = "%s - %s" % [parcel_id, "Access available" if accessible else "Locked: acquire or rent this land"]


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
	if is_instance_valid(player_camera):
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
	player_camera.global_position = rendered_player_transform.origin + Vector3.UP * camera_eye_height
	var look_direction := Vector3(
		sin(camera_yaw) * cos(camera_pitch),
		-sin(camera_pitch),
		-cos(camera_yaw) * cos(camera_pitch)
	)
	player_camera.look_at(player_camera.global_position + look_direction, Vector3.UP)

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
	var world_environment := WorldEnvironment.new()
	world_environment.name = "Campus_World_Environment"
	var environment := Environment.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#3e82bd")
	sky_material.sky_horizon_color = Color("#b9d7ed")
	sky_material.ground_bottom_color = Color("#34483b")
	sky_material.ground_horizon_color = Color("#a9b9aa")
	sky_material.sky_curve = 0.16
	sky_material.sky_energy_multiplier = 1.08
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.82
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	# A light distance fog blends the campus into the sky before the camera's
	# far plane, avoiding hard horizon cut-offs on the large 800 x 600 m map.
	environment.fog_enabled = true
	environment.fog_light_color = Color("#AEC4D1")
	environment.fog_light_energy = 0.74
	environment.fog_sun_scatter = 0.0
	environment.fog_depth_begin = CAMPUS_FOG_START
	environment.fog_depth_end = CAMPUS_FOG_END
	environment.fog_depth_curve = 1.25
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.0
	world_environment.environment = environment
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.name = "Soft_Daylight"
	sun.rotation_degrees = Vector3(-43.0, -32.0, 0.0)
	sun.light_color = Color("#FFF0D8")
	sun.light_energy = 1.18
	sun.light_indirect_energy = 0.62
	# Real-time directional shadows are expensive on lower-end Android GPUs.
	# Keep direct lighting, but avoid the extra shadow-map rendering pass.
	sun.shadow_enabled = false
	sun.directional_shadow_max_distance = 72.0
	add_child(sun)
	setup_progress.emit("Preparing campus environment", 100.0)
	await get_tree().process_frame


func _build_terrain_batched() -> void:
	# Campus ground geometry and collision are authored resources. Only the
	# career-dependent material and rendering metadata are assigned at runtime.
	var ground_base := AuthoredSceneLoader.instantiate_scene(
		CAMPUS_GROUND_BASE_SCENE_PATH,
		"Campus Ground Base"
	) as Node3D
	if not is_instance_valid(ground_base):
		push_error("[Company Campus] The authored campus ground base could not be loaded.")
		return
	ground_base.name = "Campus_Ground_Base"
	add_child(ground_base)
	var terrain := ground_base.get_node_or_null("Terrain") as MeshInstance3D
	if not is_instance_valid(terrain):
		push_error("[Company Campus] The authored campus ground base is missing Terrain.")
		return
	terrain.set_meta("ground_layout", "asphalt_grey_non_plot_with_grass_inside_32_plots")
	terrain.set_meta("grass_layout", "grass_inside_plot_footprints_only")

	# Shared ground is a dark, slightly textured asphalt grey rather than pure black.
	# The actual road corridors are a little lighter, with centre-line markings.
	_asphalt_texture = _create_asphalt_texture()
	var base_ground_material := StandardMaterial3D.new()
	base_ground_material.albedo_color = Color.WHITE
	base_ground_material.albedo_texture = _asphalt_texture
	base_ground_material.uv1_scale = Vector3(
		CAMPUS_WIDTH / ASPHALT_TEXTURE_REPEAT_METRES,
		CAMPUS_DEPTH / ASPHALT_TEXTURE_REPEAT_METRES,
		1.0
	)
	base_ground_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	base_ground_material.roughness = 0.99
	base_ground_material.metallic = 0.0
	base_ground_material.metallic_specular = 0.10
	base_ground_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	terrain.material_override = base_ground_material
	terrain.set_meta("ground_surface_style", "dense_tileable_bitumen_mineral_aggregate")
	terrain.set_meta("ground_base_color", "#34383A")
	terrain.set_meta("ground_texture_repeat_metres", ASPHALT_TEXTURE_REPEAT_METRES)
	terrain.set_meta("ground_render_strategy", "single_plane_shared_256px_mipmapped_texture")
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	terrain.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

	_plot_grass_material = StandardMaterial3D.new()
	_plot_grass_material.albedo_texture = await _create_grass_texture_batched(0.0, 18.0)
	_plot_grass_material.roughness = 1.0
	# Match the former whole-campus texture density on each individual plot.
	_plot_grass_material.uv1_scale = Vector3(
		42.0 * SECTION_HALF_WIDTH * 2.0 / CAMPUS_WIDTH,
		32.0 * SECTION_HALF_DEPTH * 2.0 / CAMPUS_DEPTH,
		1.0
	)
	_plot_grass_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	setup_progress.emit("Generating campus grounds and landscaping", 18.0)
	await get_tree().process_frame
	await _add_grass_instances_batched(18.0, 65.0)
	await _build_campus_trees_batched(65.0, 72.0)
	await _build_campus_sections_batched(72.0, 100.0)


func _create_asphalt_texture() -> Texture2D:
	# Reuse the same compact, tileable mineral-aggregate texture as asphalt plot finishes.
	var asphalt_image := GroundSurfaceLibraryScript.create_ground_image(
		"asphalt_ground",
		GroundSurfaceLibraryScript.ASPHALT_TEXTURE_SIZE,
		GroundSurfaceLibraryScript.ASPHALT_TEXTURE_SIZE
	)
	return ImageTexture.create_from_image(asphalt_image)


func set_plot_grass_render_enabled(plot_id: String, enabled: bool) -> void:
	if not plot_id.begins_with("LAND-"):
		return
	var plot_number := clampi(int(plot_id.get_slice("-", 1)), 1, LAND_PARCEL_COUNT)
	var chunks_root := get_node_or_null("Campus_Plot_Grass_Chunks") as Node3D
	var chunk := chunks_root.get_node_or_null("Plot_Grass_Chunk_%02d" % plot_number) as MultiMeshInstance3D if is_instance_valid(chunks_root) else null
	if not is_instance_valid(chunk):
		return
	chunk.visible = enabled
	chunk.set_meta("ground_finish_grass_enabled", enabled)


func _synchronize_plot_grass_chunks_with_ground_surfaces() -> void:
	# The detail batches are generated before the ground-upgrade manager is
	# initialized. Reconcile them once the manager has applied saved finishes
	# and any in-progress installation state to the actual plot surfaces.
	var sections_root := get_node_or_null("Campus_Sections") as Node3D
	if not is_instance_valid(sections_root):
		return
	for plot_index in range(LAND_PARCEL_COUNT):
		var plot_id := "LAND-%02d" % (plot_index + 1)
		var section := sections_root.get_node_or_null("Section_%02d" % (plot_index + 1)) as Node3D
		var ground := section.get_node_or_null("Plot_Ground") as MeshInstance3D if is_instance_valid(section) else null
		if not is_instance_valid(ground):
			continue
		var is_natural_grass := str(ground.get_meta("ground_type", "natural_grass")) == "natural_grass"
		var installation_in_progress := bool(ground.get_meta("ground_installation_in_progress", false))
		set_plot_grass_render_enabled(plot_id, is_natural_grass and not installation_in_progress)


func _is_saved_plot_natural_grass(plot_index: int) -> bool:
	var plot_id := "LAND-%02d" % (plot_index + 1)
	for parcel_value in land_parcels:
		if parcel_value is Dictionary and str(parcel_value.get("id", "")) == plot_id:
			return str(parcel_value.get("ground_type", "natural_grass")) == "natural_grass"
	return true


func _configure_plot_ground_surface(section: Node3D) -> void:
	if _plot_grass_material == null:
		return
	var plot_id := str(section.get_meta("property_id", "LAND-01"))
	var ground_type := "natural_grass"
	for parcel_value in land_parcels:
		if parcel_value is Dictionary and str(parcel_value.get("id", "")) == plot_id:
			var saved_type := str(parcel_value.get("ground_type", "natural_grass"))
			if GroundSurfaceLibraryScript.is_valid_ground(saved_type):
				ground_type = saved_type
			break
	var plot_ground := section.get_node_or_null("Plot_Ground") as MeshInstance3D
	if not is_instance_valid(plot_ground):
		push_error("[Company Campus] The authored campus land plot is missing Plot_Ground.")
		return
	plot_ground.material_override = _plot_grass_material if ground_type == "natural_grass" else GroundSurfaceLibraryScript.create_material(ground_type)
	plot_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plot_ground.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	plot_ground.set_meta("ground_type", ground_type)
	plot_ground.set_meta("plot_ground_surface", true)
	plot_ground.set_meta("property_id", plot_id)


func _build_campus_sections_batched(progress_start: float, progress_end: float) -> void:
	var section_root := AuthoredSceneLoader.instantiate_scene(
		CAMPUS_LAND_PLOTS_SCENE_PATH,
		"Campus Land Plots"
	) as Node3D
	if not is_instance_valid(section_root):
		push_error("[Company Campus] The authored campus land-plots scene could not be loaded.")
		return
	section_root.set_meta("section_count", LAND_PARCEL_COUNT)
	section_root.set_meta("layout", "eight_columns_four_rows")
	section_root.set_meta("grid_columns", CAMPUS_GRID_COLUMNS)
	section_root.set_meta("grid_rows", CAMPUS_GRID_ROWS)
	section_root.set_meta("property_model", "thirty_two_independent_land_parcels")
	section_root.set_meta("plot_size_metres", Vector2(SECTION_HALF_WIDTH * 2.0, SECTION_HALF_DEPTH * 2.0))
	add_child(section_root)

	_build_asphalt_road_network()

	var fence_root := AuthoredSceneLoader.instantiate_scene(
		"res://scenes/campus_fence.tscn",
		"Campus Fence"
	) as Node3D
	if not is_instance_valid(fence_root):
		push_error("[Company Campus] The authored Campus Fence scene could not be loaded.")
		return
	fence_root.name = "Campus_Wooden_Fences"
	fence_root.set_meta("wooden_fence", true)
	fence_root.set_meta("fence_upgrade_system_configured", true)
	fence_root.set_meta("current_fence_level", configured_fence_level)
	fence_root.set_meta("fence_level_names", FENCE_UPGRADE_TIER_NAMES.duplicate(true))
	fence_root.set_meta("fence_upgrade_full_costs", FENCE_UPGRADE_FULL_COSTS.duplicate(true))
	fence_root.set_meta("fence_upgrade_currency", "USD")
	fence_root.set_meta("gate_opening_width_metres", SECTION_GATE_WIDTH)
	fence_root.set_meta("plot_count", LAND_PARCEL_COUNT)
	fence_root.set_meta("active_construction_section_index", configured_fence_section_index)
	add_child(fence_root)

	var gates_root := fence_root.get_node_or_null("Property_Gates") as Node3D
	if not is_instance_valid(gates_root):
		push_error("[Company Campus] The authored Campus Fence scene is missing Property_Gates.")
		return
	gates_root.set_meta("gate_system", "individual_plot_internal_perimeter_entrances")
	_ensure_property_gate_resources()

	var post_material := FenceMaterialLibraryScript.create_material(1, "posts")
	var picket_material := FenceMaterialLibraryScript.create_material(1, "pickets")
	fence_root.set_meta("fence_material_pipeline", "shared_tileable_128px_mipmapped_textures_with_per_instance_palette")
	fence_root.set_meta("fence_material_texture_resolution", FenceMaterialLibraryScript.get_texture_resolution())
	fence_root.set_meta("fence_material_texture_profile_count", 4)
	fence_root.set_meta("fence_materials_cast_shadows", false)
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3.ONE
	var picket_mesh := BoxMesh.new()
	picket_mesh.size = Vector3(0.16, CAMPUS_FENCE_HEIGHT_METRES, 0.10)
	var post_transforms: Array[Transform3D] = []
	var picket_transforms: Array[Transform3D] = []
	var plot_post_transforms: Array = []
	var plot_picket_transforms: Array = []
	for plot_index in range(LAND_PARCEL_COUNT):
		plot_post_transforms.append([])
		plot_picket_transforms.append([])
	var fence_segment_data: Array[Dictionary] = []

	var fence_collisions := fence_root.get_node_or_null("Fence_Collisions") as StaticBody3D
	if not is_instance_valid(fence_collisions):
		push_error("[Company Campus] The authored Campus Fence scene is missing Fence_Collisions.")
		return
	fence_collisions.collision_layer = 1
	fence_collisions.collision_mask = 1
	fence_collisions.set_meta("blocks_player", true)
	fence_collisions.set_meta("collision_layer", 1)

	var locked_gate_count := 0
	var segment_index := 0
	for section_index in range(LAND_PARCEL_COUNT):
		var row_index := floori(float(section_index) / float(CAMPUS_GRID_COLUMNS))
		var column_index := section_index % CAMPUS_GRID_COLUMNS
		var center := Vector3(SECTION_COLUMN_CENTERS[column_index], 0.0, SECTION_ROW_CENTERS[row_index])
		var section := section_root.get_node_or_null("Section_%02d" % (section_index + 1)) as Node3D
		if not is_instance_valid(section):
			push_error("[Company Campus] The authored campus land-plots scene is missing Section_%02d." % (section_index + 1))
			return
		var parcel_id := "LAND-%02d" % (section_index + 1)
		var parcel_accessible := _is_section_accessible(section_index)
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
		section.set_meta("access_granted", parcel_accessible)
		section.set_meta("access_status", "accessible" if parcel_accessible else "locked")
		section.set_meta("tenure_status", parcel_tenure)
		section.set_meta("section_bounds_local", Vector4(-SECTION_HALF_WIDTH, -SECTION_HALF_DEPTH, SECTION_HALF_WIDTH, SECTION_HALF_DEPTH))
		_configure_plot_ground_surface(section)

		var side_specs: Array[Dictionary] = [
			{"side": "south", "start": center + Vector3(SECTION_HALF_WIDTH, 0.0, -SECTION_HALF_DEPTH), "direction": Vector3.LEFT, "length": SECTION_HALF_WIDTH * 2.0},
			{"side": "east", "start": center + Vector3(SECTION_HALF_WIDTH, 0.0, -SECTION_HALF_DEPTH), "direction": Vector3(0.0, 0.0, 1.0), "length": SECTION_HALF_DEPTH * 2.0},
			{"side": "north", "start": center + Vector3(-SECTION_HALF_WIDTH, 0.0, SECTION_HALF_DEPTH), "direction": Vector3.RIGHT, "length": SECTION_HALF_WIDTH * 2.0},
			{"side": "west", "start": center + Vector3(-SECTION_HALF_WIDTH, 0.0, -SECTION_HALF_DEPTH), "direction": Vector3(0.0, 0.0, 1.0), "length": SECTION_HALF_DEPTH * 2.0},
		]
		for side_spec in side_specs:
			var side_name := str(side_spec["side"])
			var side_start: Vector3 = side_spec["start"]
			var side_direction: Vector3 = side_spec["direction"]
			var side_length := float(side_spec["length"])
			var has_entrance := internal_sides.has(side_name)
			var post_start := post_transforms.size()
			var picket_start := picket_transforms.size()
			var post_plot_start: int = plot_post_transforms[section_index].size()
			var picket_plot_start: int = plot_picket_transforms[section_index].size()
			var collision_start := fence_collisions.get_child_count()
			var edge_frame: Dictionary = FenceGeometryScript.get_edge_frame(side_start, side_direction, side_length, center)
			side_start = edge_frame["start"]
			side_direction = edge_frame["direction"]
			var edge_basis: Basis = edge_frame["basis"]
			var outward_normal: Vector3 = edge_frame["outward_normal"]
			var side_progress_span := (progress_end - progress_start) * 0.55 / float(LAND_PARCEL_COUNT * 4)
			var side_progress_base := progress_start + float(segment_index) * side_progress_span
			await _append_fence_side_batched(
				post_transforms,
				picket_transforms,
				fence_collisions,
				side_start,
				side_direction,
				side_length,
				center,
				side_progress_base,
				side_progress_base + side_progress_span,
				has_entrance
			)
			for transform_index in range(post_start, post_transforms.size()):
				plot_post_transforms[section_index].append(post_transforms[transform_index])
			for transform_index in range(picket_start, picket_transforms.size()):
				plot_picket_transforms[section_index].append(picket_transforms[transform_index])
			fence_segment_data.append({
				"segment_index": segment_index,
				"section_index": section_index,
				"section_id": parcel_id,
				"side": side_name,
				"start": side_start,
				"direction": side_direction,
				"length": side_length,
				"plot_center": center,
				"outward_normal": outward_normal,
				"edge_basis": edge_basis,
				"has_entrance": has_entrance,
				"gate_width": SECTION_GATE_WIDTH,
				"post_start": post_start,
				"post_count": post_transforms.size() - post_start,
				"post_plot_start": post_plot_start,
				"picket_start": picket_start,
				"picket_count": picket_transforms.size() - picket_start,
				"picket_plot_start": picket_plot_start,
				"collision_start": collision_start,
				"collision_count": fence_collisions.get_child_count() - collision_start
			})
			segment_index += 1

		for side in internal_sides:
			_build_locked_property_gate(gates_root, center, section_index, side, parcel_accessible)
		if not parcel_accessible:
			locked_gate_count += internal_sides.size()
		await get_tree().process_frame

	var posts: MultiMeshInstance3D = await _add_fence_multimesh_batched(fence_root, "Fence_Posts", post_mesh, post_material, post_transforms, progress_start + (progress_end - progress_start) * 0.55, progress_start + (progress_end - progress_start) * 0.68, 1, "posts")
	var pickets: MultiMeshInstance3D = await _add_fence_multimesh_batched(fence_root, "Fence_Vertical_Pickets", picket_mesh, picket_material, picket_transforms, progress_start + (progress_end - progress_start) * 0.80, progress_start + (progress_end - progress_start) * 0.99, 1, "pickets")
	posts.set_meta("fence_component", "structural_posts")
	pickets.set_meta("fence_component", "vertical_pickets")
	# These whole-campus buffers remain available to the construction controller,
	# but are excluded from the player camera. Per-plot copies below receive the
	# same live transform changes while allowing real frustum/distance culling.
	posts.layers = 2
	pickets.layers = 2
	var fence_visual_chunks := fence_root.get_node_or_null("Fence_Visual_Chunks") as Node3D
	if not is_instance_valid(fence_visual_chunks):
		push_error("[Company Campus] The authored Campus Fence scene is missing Fence_Visual_Chunks.")
		return
	fence_visual_chunks.set_meta("chunk_count", LAND_PARCEL_COUNT)
	fence_visual_chunks.set_meta("chunking_strategy", "one_plot_local_multimesh_pair")
	fence_visual_chunks.set_meta("visibility_range_end_metres", FENCE_CHUNK_VISIBILITY_END)
	for plot_index in range(LAND_PARCEL_COUNT):
		var plot_center := Vector3(
			SECTION_COLUMN_CENTERS[plot_index % CAMPUS_GRID_COLUMNS],
			0.0,
			SECTION_ROW_CENTERS[floori(float(plot_index) / float(CAMPUS_GRID_COLUMNS))]
		)
		_add_fence_plot_visual_chunk(
			fence_visual_chunks,
			"Plot_%02d_Posts" % (plot_index + 1),
			post_mesh,
			post_material,
			plot_post_transforms[plot_index],
			plot_center,
			plot_index,
			"posts"
		)
		_add_fence_plot_visual_chunk(
			fence_visual_chunks,
			"Plot_%02d_Pickets" % (plot_index + 1),
			picket_mesh,
			picket_material,
			plot_picket_transforms[plot_index],
			plot_center,
			plot_index,
			"pickets"
		)
	fence_root.set_meta("fence_visual_chunk_count", LAND_PARCEL_COUNT)
	fence_root.set_meta("fence_style", "vertical_post_picket_only")
	fence_root.set_meta("fence_height_metres", CAMPUS_FENCE_HEIGHT_METRES)
	fence_root.set_meta("post_count", post_transforms.size())
	fence_root.set_meta("horizontal_rail_count", 0)
	fence_root.set_meta("horizontal_rails_removed", true)
	fence_root.set_meta("picket_count", picket_transforms.size())
	fence_root.set_meta("collision_segment_count", fence_collisions.get_child_count())
	fence_root.set_meta("locked_gate_count", locked_gate_count)
	fence_root.set_meta("construction_segments", fence_segment_data)
	fence_root.set_meta("construction_segment_count", fence_segment_data.size())
	_refresh_property_gate_counts(gates_root)

	fence_construction_manager = AuthoredSceneLoader.instantiate_scene(
		"res://scenes/fence_construction_worksite.tscn",
		"Fence Construction Worksite"
	) as Node
	if not is_instance_valid(fence_construction_manager):
		push_error("[Company Campus] The authored Fence Construction Worksite could not be loaded.")
		return
	fence_construction_manager.name = "Fence_Construction_Manager"
	add_child(fence_construction_manager)
	fence_construction_manager.call(
		"initialize",
		fence_root,
		configured_fence_level,
		configured_pending_fence_upgrade,
		configured_game_date_unix,
		configured_fence_section_index
	)
	fence_construction_manager.call("set_clock_paused", configured_game_clock_paused)
	_build_idle_construction_machinery()

	ground_construction_manager = AuthoredSceneLoader.instantiate_scene(
		GROUND_CONSTRUCTION_WORKSITE_SCENE_PATH,
		"Ground Construction Worksite"
	) as Node3D
	if not is_instance_valid(ground_construction_manager):
		push_error("[Company Campus] The authored Ground Construction Worksite could not be loaded.")
		return
	ground_construction_manager.name = "Ground_Construction_Manager"
	add_child(ground_construction_manager)
	ground_construction_manager.call(
		"initialize",
		section_root,
		get_node_or_null("Campus_Construction_Machinery"),
		_plot_grass_material,
		land_parcels,
		configured_pending_ground_upgrade,
		configured_game_date_unix
	)
	ground_construction_manager.call("set_clock_paused", configured_game_clock_paused)
	_synchronize_plot_grass_chunks_with_ground_surfaces()

	# Player-owned entrance gates have their own root and installer. The older
	# Property_Gates above continue to protect unowned plots and are not altered.
	owned_plot_gate_construction_manager = OwnedPlotGateConstructionManagerScript.new()
	owned_plot_gate_construction_manager.name = "Owned_Plot_Gate_Construction_Manager"
	add_child(owned_plot_gate_construction_manager)
	owned_plot_gate_construction_manager.call(
		"initialize",
		configured_owned_plot_gates,
		configured_pending_owned_plot_gate,
		configured_game_date_unix
	)
	owned_plot_gate_construction_manager.call("set_clock_paused", configured_game_clock_paused)



func _build_idle_construction_machinery() -> void:
	var machinery_root := Node3D.new()
	machinery_root.name = "Campus_Construction_Machinery"
	machinery_root.set_meta("machinery_state", "parked_idle")
	machinery_root.set_meta("machinery_count", 2)
	machinery_root.set_meta("work_enabled", false)
	machinery_root.set_meta("animation_playback_enabled", false)
	machinery_root.set_meta("asset_license", "CC0-1.0")
	machinery_root.set_meta("parking_positions_by_section", _get_machine_parking_positions_by_section())
	add_child(machinery_root)

	# Both machines are parked just inside the starter plot entrance, with
	# enough room between their real-world footprints to avoid overlap.
	# The excavator faces the entrance and the telehandler faces inward.
	# Park both machines beyond the starter plot's east boundary, clear of the
	# player entrance. Construction yaw is derived from each live route vector.
	_add_parked_construction_machine(
		machinery_root,
		"Parked_Tracked_Excavator",
		TrackedExcavatorScene,
		"tracked_excavator",
		Vector3(-198.0, 0.0, 215.0),
		PI * 0.5,
		0.0
	)
	_add_parked_construction_machine(
		machinery_root,
		"Parked_Telehandler",
		TelehandlerScene,
		"telehandler",
		Vector3(-198.0, 0.0, 235.0),
		PI * 0.5,
		0.0
	)
	if is_instance_valid(fence_construction_manager):
		fence_construction_manager.call("configure_machinery", machinery_root)


func _get_machine_parking_positions_by_section() -> Dictionary:
	var positions_by_section: Dictionary = {}
	for section_index in range(LAND_PARCEL_COUNT):
		var column_index := section_index % CAMPUS_GRID_COLUMNS
		var row_index := floori(float(section_index) / float(CAMPUS_GRID_COLUMNS))
		var center := Vector3(SECTION_COLUMN_CENTERS[column_index], 0.0, SECTION_ROW_CENTERS[row_index])
		var east_road_edge := center.x + SECTION_HALF_WIDTH + INTERNAL_ROAD_WIDTH * 0.5
		var west_road_edge := center.x - SECTION_HALF_WIDTH - INTERNAL_ROAD_WIDTH * 0.5
		var selected_road_x := float(ROAD_VERTICAL_CENTERS[0])
		var selected_distance := INF
		for road_x_value in ROAD_VERTICAL_CENTERS:
			var road_x := float(road_x_value)
			var east_distance := absf(road_x - east_road_edge)
			var west_distance := absf(road_x - west_road_edge)
			var candidate_distance := minf(east_distance, west_distance)
			if candidate_distance < selected_distance or (
				is_equal_approx(candidate_distance, selected_distance)
				and east_distance < west_distance
			):
				selected_distance = candidate_distance
				selected_road_x = road_x
		positions_by_section[section_index] = {
			"excavator": Vector3(selected_road_x, 0.0, center.z - 10.0),
			"telehandler": Vector3(selected_road_x, 0.0, center.z + 10.0)
		}
	return positions_by_section

func _add_parked_construction_machine(
	parent_root: Node3D,
	node_name: String,
	imported_scene: PackedScene,
	machine_type: String,
	local_position: Vector3,
	yaw_radians: float,
	route_yaw_offset: float
) -> void:
	if imported_scene == null:
		push_error("[CampusMachinery] Imported scene is missing: " + machine_type)
		return

	var machine_root := Node3D.new()
	machine_root.name = node_name
	machine_root.position = local_position
	machine_root.rotation.y = yaw_radians
	machine_root.set_meta("machine_type", machine_type)
	machine_root.set_meta("construction_state", "idle_parked")
	machine_root.set_meta("work_enabled", false)
	machine_root.set_meta("asset_license", "CC0-1.0")
	machine_root.set_meta("physics_mode", "static_vehicle_hull_with_fence_contact_query")
	machine_root.set_meta("route_yaw_offset", route_yaw_offset)
	machine_root.add_to_group("campus_fence_machines")

	var imported_model := imported_scene.instantiate() as Node3D
	if imported_model == null:
		push_error("[CampusMachinery] Could not instance imported model: " + machine_type)
		machine_root.free()
		return
	imported_model.name = "Imported_Model"

	# A lightweight solid hull lets the player and workers collide with the
	# vehicles. The moving boom/forks make fence contact; the chassis stays out.
	var machine_collision := StaticBody3D.new()
	machine_collision.name = "Machine_Collision"
	machine_collision.collision_layer = 1
	machine_collision.collision_mask = 1
	var machine_collision_shape := CollisionShape3D.new()
	machine_collision_shape.name = "CollisionShape3D"
	var machine_box := BoxShape3D.new()
	if machine_type == "tracked_excavator":
		machine_box.size = Vector3(3.4, 2.0, 4.8)
		machine_collision.position.y = 1.0
	else:
		machine_box.size = Vector3(1.9, 2.4, 4.4)
		machine_collision.position.y = 1.2
	machine_root.set_meta("machine_half_extents", machine_box.size * 0.5)
	machine_collision_shape.shape = machine_box
	machine_collision.add_child(machine_collision_shape)
	machine_collision.set_meta("vehicle_collision_proxy", true)
	machine_root.add_child(machine_collision)

	var animation_clip_count := 0
	for player_value in imported_model.find_children("*", "AnimationPlayer", true, false):
		var animation_player := player_value as AnimationPlayer
		if animation_player == null:
			continue
		animation_clip_count += animation_player.get_animation_list().size()
		animation_player.autoplay = ""
		animation_player.stop()
		animation_player.set_process(false)
		animation_player.set_physics_process(false)
		if animation_player.is_playing():
			push_error("[CampusMachinery] An imported machine animation did not stop: " + machine_type)

	machine_root.set_meta("animation_clip_count", animation_clip_count)
	machine_root.set_meta("animation_playback_enabled", false)
	machine_root.add_child(imported_model)
	parent_root.add_child(machine_root)


func _build_asphalt_road_network() -> void:
	var asphalt_material := StandardMaterial3D.new()
	# A road-grey finish with fine aggregate grain; slightly lighter than the
	# shared ground so the main traffic corridors remain visually legible.
	asphalt_material.albedo_color = Color(1.04, 1.04, 1.04, 1.0)
	asphalt_material.albedo_texture = _asphalt_texture
	asphalt_material.roughness = 0.99
	asphalt_material.metallic = 0.0
	asphalt_material.metallic_specular = 0.10
	asphalt_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL

	var road_surface := SurfaceTool.new()
	road_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	road_surface.set_material(asphalt_material)

	var campus_min_x := -HALF_WIDTH + 6.0
	var campus_max_x := HALF_WIDTH - 6.0
	var campus_min_z := -HALF_DEPTH + 6.0
	var campus_max_z := HALF_DEPTH - 6.0

	for horizontal_z in ROAD_HORIZONTAL_CENTERS:
		_append_road_quad(road_surface, campus_min_x, campus_max_x, horizontal_z - INTERNAL_ROAD_WIDTH * 0.5, horizontal_z + INTERNAL_ROAD_WIDTH * 0.5)

	for vertical_x in ROAD_VERTICAL_CENTERS:
		var z_start := campus_min_z
		for horizontal_z in ROAD_HORIZONTAL_CENTERS:
			var intersection_min_z: float = float(horizontal_z) - INTERNAL_ROAD_WIDTH * 0.5
			var intersection_max_z: float = float(horizontal_z) + INTERNAL_ROAD_WIDTH * 0.5
			if intersection_min_z > z_start:
				_append_road_quad(road_surface, vertical_x - INTERNAL_ROAD_WIDTH * 0.5, vertical_x + INTERNAL_ROAD_WIDTH * 0.5, z_start, intersection_min_z)
			z_start = intersection_max_z
		if z_start < campus_max_z:
			_append_road_quad(road_surface, vertical_x - INTERNAL_ROAD_WIDTH * 0.5, vertical_x + INTERNAL_ROAD_WIDTH * 0.5, z_start, campus_max_z)

	road_surface.generate_normals()
	var road_instance := MeshInstance3D.new()
	road_instance.name = "Campus_Asphalt_Roads"
	road_instance.mesh = road_surface.commit()
	road_instance.material_override = asphalt_material
	road_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	road_instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	road_instance.set_meta("road_corridor_count", 10)
	road_instance.set_meta("asphalt_surface_quad_count", 31)
	road_instance.set_meta("road_width_metres", INTERNAL_ROAD_WIDTH)
	road_instance.set_meta("asphalt_style", "tileable_mineral_aggregate_asphalt")
	road_instance.set_meta("asphalt_base_color", "#363A3C")
	road_instance.set_meta("asphalt_texture_repeat_metres", ASPHALT_TEXTURE_REPEAT_METRES)
	road_instance.set_meta("asphalt_render_strategy", "single_merged_mesh_shared_mipmapped_texture")
	add_child(road_instance)

	var marking_material := StandardMaterial3D.new()
	marking_material.albedo_color = Color("#E1E2DC")
	marking_material.roughness = 0.84
	marking_material.metallic_specular = 0.12
	marking_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3.ONE
	var dash_transforms: Array[Transform3D] = []

	for horizontal_z in ROAD_HORIZONTAL_CENTERS:
		var x_position := campus_min_x + 10.0
		while x_position <= campus_max_x - 10.0:
			var near_intersection := false
			for vertical_x in ROAD_VERTICAL_CENTERS:
				if absf(x_position - vertical_x) < INTERNAL_ROAD_WIDTH:
					near_intersection = true
					break
			if not near_intersection:
				var dash_basis := Basis.IDENTITY.scaled(Vector3(2.6, 0.012, 0.16))
				dash_transforms.append(Transform3D(dash_basis, Vector3(x_position, 0.041, horizontal_z)))
			x_position += 14.0

	for vertical_x in ROAD_VERTICAL_CENTERS:
		var z_position := campus_min_z + 10.0
		while z_position <= campus_max_z - 10.0:
			var near_intersection := false
			for horizontal_z in ROAD_HORIZONTAL_CENTERS:
				if absf(z_position - horizontal_z) < INTERNAL_ROAD_WIDTH:
					near_intersection = true
					break
			if not near_intersection:
				var dash_basis := Basis.IDENTITY.scaled(Vector3(0.16, 0.012, 2.6))
				dash_transforms.append(Transform3D(dash_basis, Vector3(vertical_x, 0.041, z_position)))
			z_position += 14.0

	# Zebra crossings share the existing center-line MultiMesh: 4 approaches per road
	# junction, with no extra nodes, materials, or independent draw calls.
	var crosswalk_stripe_count := 0
	var crosswalk_stripes_per_approach := 6
	var crosswalk_stripe_spacing := 0.68
	var crosswalk_approach_offset := 7.2
	for vertical_x in ROAD_VERTICAL_CENTERS:
		for horizontal_z in ROAD_HORIZONTAL_CENTERS:
			for approach_sign in [-1.0, 1.0]:
				for stripe_index in range(crosswalk_stripes_per_approach):
					var approach_offset := crosswalk_approach_offset + float(stripe_index) * crosswalk_stripe_spacing
					var horizontal_crossing := Basis.IDENTITY.scaled(Vector3(0.34, 0.012, INTERNAL_ROAD_WIDTH - 1.2))
					dash_transforms.append(Transform3D(horizontal_crossing, Vector3(float(vertical_x) + approach_sign * approach_offset, 0.043, float(horizontal_z))))
					var vertical_crossing := Basis.IDENTITY.scaled(Vector3(INTERNAL_ROAD_WIDTH - 1.2, 0.012, 0.34))
					dash_transforms.append(Transform3D(vertical_crossing, Vector3(float(vertical_x), 0.043, float(horizontal_z) + approach_sign * approach_offset)))
					crosswalk_stripe_count += 2

	var dash_multi := MultiMesh.new()
	dash_multi.transform_format = MultiMesh.TRANSFORM_3D
	dash_multi.mesh = dash_mesh
	dash_multi.instance_count = dash_transforms.size()
	for dash_index in range(dash_transforms.size()):
		dash_multi.set_instance_transform(dash_index, dash_transforms[dash_index])
	var markings := MultiMeshInstance3D.new()
	markings.name = "Campus_Road_Markings"
	markings.multimesh = dash_multi
	markings.material_override = marking_material
	markings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	markings.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	markings.set_meta("marking_style", "dashed_center_lines_with_instanced_zebra_crossings")
	markings.set_meta("dash_count", dash_transforms.size())
	markings.set_meta("crosswalk_stripe_count", crosswalk_stripe_count)
	markings.set_meta("marking_instance_budget", 1200)
	add_child(markings)


func _append_road_quad(surface: SurfaceTool, min_x: float, max_x: float, min_z: float, max_z: float) -> void:
	var a := Vector3(min_x, 0.035, min_z)
	var b := Vector3(min_x, 0.035, max_z)
	var c := Vector3(max_x, 0.035, max_z)
	var d := Vector3(max_x, 0.035, min_z)
	surface.set_uv(Vector2(min_x / ASPHALT_TEXTURE_REPEAT_METRES, min_z / ASPHALT_TEXTURE_REPEAT_METRES))
	surface.add_vertex(a)
	surface.set_uv(Vector2(min_x / ASPHALT_TEXTURE_REPEAT_METRES, max_z / ASPHALT_TEXTURE_REPEAT_METRES))
	surface.add_vertex(b)
	surface.set_uv(Vector2(max_x / ASPHALT_TEXTURE_REPEAT_METRES, max_z / ASPHALT_TEXTURE_REPEAT_METRES))
	surface.add_vertex(c)
	surface.set_uv(Vector2(min_x / ASPHALT_TEXTURE_REPEAT_METRES, min_z / ASPHALT_TEXTURE_REPEAT_METRES))
	surface.add_vertex(a)
	surface.set_uv(Vector2(max_x / ASPHALT_TEXTURE_REPEAT_METRES, max_z / ASPHALT_TEXTURE_REPEAT_METRES))
	surface.add_vertex(c)
	surface.set_uv(Vector2(max_x / ASPHALT_TEXTURE_REPEAT_METRES, min_z / ASPHALT_TEXTURE_REPEAT_METRES))
	surface.add_vertex(d)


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


func _append_fence_side(
	post_transforms: Array[Transform3D],
	picket_transforms: Array[Transform3D],
	fence_collisions: StaticBody3D,
	start: Vector3,
	direction: Vector3,
	length: float,
	has_entrance: bool = false,
	plot_center: Vector3 = Vector3.ZERO
) -> void:
	var edge_frame: Dictionary = FenceGeometryScript.get_edge_frame(start, direction, length, plot_center)
	var canonical_start: Vector3 = edge_frame["start"]
	var normalized_direction: Vector3 = edge_frame["direction"]
	var edge_basis: Basis = edge_frame["basis"]
	start = canonical_start
	var gate_start := (length - SECTION_GATE_WIDTH) * 0.5
	var gate_end := gate_start + SECTION_GATE_WIDTH
	var segments: Array[Vector2] = [Vector2(0.0, length)]
	if has_entrance:
		segments = [Vector2(0.0, gate_start), Vector2(gate_end, length)]

	for segment in segments:
		var segment_start: float = segment.x
		var segment_end: float = segment.y
		var segment_length := segment_end - segment_start
		if segment_length <= 0.5:
			continue


		var picket_spacing := 0.34
		var picket_count := maxi(1, ceili(segment_length / picket_spacing))
		var side_picket_start := picket_transforms.size()
		for picket_index in range(picket_count):
			var picket_distance := minf(segment_length - 0.10, (float(picket_index) + 0.5) * segment_length / float(picket_count))
			var picket_position := start + normalized_direction * (segment_start + picket_distance) + Vector3.UP * (CAMPUS_FENCE_HEIGHT_METRES * 0.5)
			var picket_basis := edge_basis
			picket_transforms.append(Transform3D(picket_basis, picket_position))

		var post_steps := maxi(1, ceili(segment_length / 3.4))
		for post_index in range(post_steps + 1):
			var post_distance := lerpf(segment_start, segment_end, float(post_index) / float(post_steps))
			var post_position := start + normalized_direction * post_distance + Vector3.UP * (CAMPUS_FENCE_HEIGHT_METRES * 0.5)
			var post_basis := edge_basis.scaled_local(Vector3(0.20, CAMPUS_FENCE_HEIGHT_METRES, 0.20))
			post_transforms.append(Transform3D(post_basis, post_position))

		# Split the solid fence collider into short spans. Each span covers
		# ten pickets (~3.4 m), so a fully demolished span becomes a real,
		# player-sized opening instead of leaving one invisible wall collider.
		var collision_span_count := ceili(float(picket_count) / float(FENCE_COLLISION_PICKETS_PER_SPAN))
		for collision_span_index in range(collision_span_count):
			var local_picket_start := collision_span_index * FENCE_COLLISION_PICKETS_PER_SPAN
			var local_picket_end := mini(local_picket_start + FENCE_COLLISION_PICKETS_PER_SPAN, picket_count)
			var span_start_distance := segment_start + segment_length * float(local_picket_start) / float(picket_count)
			var span_end_distance := segment_start + segment_length * float(local_picket_end) / float(picket_count)
			var span_length := span_end_distance - span_start_distance
			var span_center := start + normalized_direction * ((span_start_distance + span_end_distance) * 0.5)
			var fence_shape := CollisionShape3D.new()
			fence_shape.name = "Fence_Wall_Collision_%04d" % collision_span_index
			var fence_box := BoxShape3D.new()
			fence_box.size = Vector3(span_length, CAMPUS_FENCE_HEIGHT_METRES, 0.30)
			fence_shape.shape = fence_box
			fence_shape.transform = Transform3D(edge_basis, span_center + Vector3.UP * (CAMPUS_FENCE_HEIGHT_METRES * 0.5))
			fence_shape.set_meta("picket_start", side_picket_start + local_picket_start)
			fence_shape.set_meta("picket_end", side_picket_start + local_picket_end)
			fence_collisions.add_child(fence_shape)


func _append_fence_side_batched(
	post_transforms: Array[Transform3D],
	picket_transforms: Array[Transform3D],
	fence_collisions: StaticBody3D,
	start: Vector3,
	direction: Vector3,
	length: float,
	plot_center: Vector3,
	progress_start: float,
	progress_end: float,
	has_entrance: bool = false
) -> void:
	var edge_frame: Dictionary = FenceGeometryScript.get_edge_frame(start, direction, length, plot_center)
	var normalized_direction: Vector3 = edge_frame["direction"]
	var edge_basis: Basis = edge_frame["basis"]
	start = edge_frame["start"]
	var gate_start := (length - SECTION_GATE_WIDTH) * 0.5
	var gate_end := gate_start + SECTION_GATE_WIDTH
	var segments: Array[Vector2] = [Vector2(0.0, length)]
	if has_entrance:
		segments = [Vector2(0.0, gate_start), Vector2(gate_end, length)]
	var total_pickets := 0
	for segment_value in segments:
		var segment_value_length := float(segment_value.y - segment_value.x)
		if segment_value_length > 0.5:
			total_pickets += maxi(1, ceili(segment_value_length / 0.34))
	var processed_pickets := 0
	for segment in segments:
		var segment_start: float = segment.x
		var segment_end: float = segment.y
		var segment_length := segment_end - segment_start
		if segment_length <= 0.5:
			continue
		var picket_spacing := 0.34
		var picket_count := maxi(1, ceili(segment_length / picket_spacing))
		var side_picket_start := picket_transforms.size()
		for picket_index in range(picket_count):
			var picket_distance := minf(segment_length - 0.10, (float(picket_index) + 0.5) * segment_length / float(picket_count))
			var picket_position := start + normalized_direction * (segment_start + picket_distance) + Vector3.UP * (CAMPUS_FENCE_HEIGHT_METRES * 0.5)
			picket_transforms.append(Transform3D(edge_basis, picket_position))
			processed_pickets += 1
			if processed_pickets % 128 == 0 or processed_pickets == total_pickets:
				var batch_ratio := float(processed_pickets) / maxf(float(total_pickets), 1.0)
				setup_progress.emit("Generating campus grounds and landscaping", lerpf(progress_start, progress_end, batch_ratio))
				await get_tree().process_frame
		var post_steps := maxi(1, ceili(segment_length / 3.4))
		for post_index in range(post_steps + 1):
			var post_distance := lerpf(segment_start, segment_end, float(post_index) / float(post_steps))
			var post_position := start + normalized_direction * post_distance + Vector3.UP * (CAMPUS_FENCE_HEIGHT_METRES * 0.5)
			var post_basis := edge_basis.scaled_local(Vector3(0.20, CAMPUS_FENCE_HEIGHT_METRES, 0.20))
			post_transforms.append(Transform3D(post_basis, post_position))
		# Keep each ten-picket collider independent so completed demolition
		# spans can be disabled without leaving an invisible full-length wall.
		var collision_span_count := ceili(float(picket_count) / float(FENCE_COLLISION_PICKETS_PER_SPAN))
		for collision_span_index in range(collision_span_count):
			var local_picket_start := collision_span_index * FENCE_COLLISION_PICKETS_PER_SPAN
			var local_picket_end := mini(local_picket_start + FENCE_COLLISION_PICKETS_PER_SPAN, picket_count)
			var span_start_distance := segment_start + segment_length * float(local_picket_start) / float(picket_count)
			var span_end_distance := segment_start + segment_length * float(local_picket_end) / float(picket_count)
			var span_length := span_end_distance - span_start_distance
			var span_center := start + normalized_direction * ((span_start_distance + span_end_distance) * 0.5)
			var fence_shape := CollisionShape3D.new()
			fence_shape.name = "Fence_Wall_Collision_%04d" % collision_span_index
			var fence_box := BoxShape3D.new()
			fence_box.size = Vector3(span_length, CAMPUS_FENCE_HEIGHT_METRES, 0.30)
			fence_shape.shape = fence_box
			fence_shape.transform = Transform3D(edge_basis, span_center + Vector3.UP * (CAMPUS_FENCE_HEIGHT_METRES * 0.5))
			fence_shape.set_meta("picket_start", side_picket_start + local_picket_start)
			fence_shape.set_meta("picket_end", side_picket_start + local_picket_end)
			fence_collisions.add_child(fence_shape)
	setup_progress.emit("Generating campus grounds and landscaping", progress_end)


func _add_fence_plot_visual_chunk(
	parent: Node3D,
	node_name: String,
	mesh: Mesh,
	material: Material,
	world_transforms: Array,
	plot_center: Vector3,
	plot_index: int,
	component_name: String
) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	var supports_instance_colors := material is StandardMaterial3D and (material as StandardMaterial3D).vertex_color_use_as_albedo
	multi.use_colors = supports_instance_colors
	multi.mesh = mesh
	multi.instance_count = world_transforms.size()
	for index in range(world_transforms.size()):
		var local_transform: Transform3D = world_transforms[index]
		var world_position := local_transform.origin
		local_transform.origin -= plot_center
		multi.set_instance_transform(index, local_transform)
		if supports_instance_colors:
			multi.set_instance_color(index, FenceMaterialLibraryScript.get_instance_tint(1, component_name, world_position))

	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.position = plot_center
	instance.multimesh = multi
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	instance.visibility_range_end = FENCE_CHUNK_VISIBILITY_END
	instance.set_meta("plot_index", plot_index)
	instance.set_meta("fence_component", component_name)
	instance.set_meta("render_chunk", true)
	parent.add_child(instance)
	return instance


func _add_fence_multimesh_batched(
	parent: Node3D,
	node_name: String,
	mesh: Mesh,
	material: Material,
	transforms: Array[Transform3D],
	progress_start: float,
	progress_end: float,
	level: int,
	component_name: String
) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	var supports_instance_colors := material is StandardMaterial3D and (material as StandardMaterial3D).vertex_color_use_as_albedo
	multi.use_colors = supports_instance_colors
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for index in range(transforms.size()):
		var instance_transform: Transform3D = transforms[index]
		multi.set_instance_transform(index, instance_transform)
		if supports_instance_colors:
			multi.set_instance_color(index, FenceMaterialLibraryScript.get_instance_tint(level, component_name, instance_transform.origin))
		if (index + 1) % 256 == 0 or index + 1 == transforms.size():
			var ratio := float(index + 1) / maxf(float(transforms.size()), 1.0)
			setup_progress.emit("Generating campus grounds and landscaping", lerpf(progress_start, progress_end, ratio))
			await get_tree().process_frame
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multi
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	instance.set_meta("instance_count", transforms.size())
	parent.add_child(instance)
	return instance


func _add_fence_multimesh(
	parent: Node3D,
	node_name: String,
	mesh: Mesh,
	material: Material,
	transforms: Array[Transform3D]
) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for index in range(transforms.size()):
		multi.set_instance_transform(index, transforms[index])

	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multi
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	instance.set_meta("instance_count", transforms.size())
	parent.add_child(instance)
	return instance


func _ensure_property_gate_resources() -> void:
	if _property_gate_mesh != null and _property_gate_material != null:
		return

	_property_gate_material = FenceMaterialLibraryScript.create_material(1, "pickets", true)
	_property_gate_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(_property_gate_material)
	var timber_color := Color("#563922")
	var slat_color := Color("#8A5B38")
	var sign_color := Color("#2D2118")
	var fence_half_height := CAMPUS_FENCE_HEIGHT_METRES * 0.5
	var sign_center_height := CAMPUS_FENCE_HEIGHT_METRES + 0.36

	_append_gate_box(surface, Vector3(0.22, CAMPUS_FENCE_HEIGHT_METRES, 0.24), Vector3(-3.86, fence_half_height, 0.0), timber_color)
	_append_gate_box(surface, Vector3(0.22, CAMPUS_FENCE_HEIGHT_METRES, 0.24), Vector3(3.86, fence_half_height, 0.0), timber_color)
	_append_gate_box(surface, Vector3(7.72, 0.20, 0.24), Vector3(0.0, CAMPUS_FENCE_HEIGHT_METRES - 0.10, 0.0), timber_color)
	_append_gate_box(surface, Vector3(7.72, 0.20, 0.24), Vector3(0.0, 0.10, 0.0), timber_color)
	for slat_index in range(11):
		var slat_x := lerpf(-3.35, 3.35, float(slat_index) / 10.0)
		_append_gate_box(surface, Vector3(0.15, CAMPUS_FENCE_HEIGHT_METRES - 0.30, 0.14), Vector3(slat_x, fence_half_height, 0.0), slat_color)
	_append_gate_box(surface, Vector3(5.8, 0.62, 0.18), Vector3(0.0, sign_center_height, 0.0), sign_color)

	surface.generate_normals()
	_property_gate_mesh = surface.commit()


func _append_gate_box(surface: SurfaceTool, size: Vector3, center: Vector3, color: Color) -> void:
	var half := size * 0.5
	var p000 := center + Vector3(-half.x, -half.y, -half.z)
	var p001 := center + Vector3(-half.x, -half.y, half.z)
	var p010 := center + Vector3(-half.x, half.y, -half.z)
	var p011 := center + Vector3(-half.x, half.y, half.z)
	var p100 := center + Vector3(half.x, -half.y, -half.z)
	var p101 := center + Vector3(half.x, -half.y, half.z)
	var p110 := center + Vector3(half.x, half.y, -half.z)
	var p111 := center + Vector3(half.x, half.y, half.z)

	_append_gate_face(surface, p001, p101, p111, p011, color)
	_append_gate_face(surface, p100, p000, p010, p110, color)
	_append_gate_face(surface, p101, p100, p110, p111, color)
	_append_gate_face(surface, p000, p001, p011, p010, color)
	_append_gate_face(surface, p011, p111, p110, p010, color)
	_append_gate_face(surface, p000, p100, p101, p001, color)


func _append_gate_face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var face_normal := (b - a).cross(c - a).normalized()
	var uv_u_axis := Vector3.RIGHT
	var uv_v_axis := Vector3.UP
	if absf(face_normal.y) > 0.9:
		uv_v_axis = Vector3.FORWARD
	elif absf(face_normal.x) > 0.9:
		uv_u_axis = Vector3.FORWARD
	_append_gate_vertex(surface, a, color, uv_u_axis, uv_v_axis)
	_append_gate_vertex(surface, b, color, uv_u_axis, uv_v_axis)
	_append_gate_vertex(surface, c, color, uv_u_axis, uv_v_axis)
	_append_gate_vertex(surface, a, color, uv_u_axis, uv_v_axis)
	_append_gate_vertex(surface, c, color, uv_u_axis, uv_v_axis)
	_append_gate_vertex(surface, d, color, uv_u_axis, uv_v_axis)


func _append_gate_vertex(surface: SurfaceTool, point: Vector3, surface_color: Color, uv_u_axis: Vector3, uv_v_axis: Vector3) -> void:
	surface.set_color(surface_color)
	surface.set_uv(Vector2(point.dot(uv_u_axis), point.dot(uv_v_axis)))
	surface.add_vertex(point)


func _create_property_gates_for_parcel(gates_root: Node3D, section_center: Vector3, section_index: int, parcel_accessible: bool) -> int:
	var row_index := floori(float(section_index) / float(CAMPUS_GRID_COLUMNS))
	var column_index := section_index % CAMPUS_GRID_COLUMNS
	var sides := _get_internal_plot_sides(row_index, column_index)
	for side in sides:
		_build_locked_property_gate(gates_root, section_center, section_index, side, parcel_accessible)
	return sides.size()


func _refresh_property_gate_counts(gates_root: Node3D) -> void:
	var total_gate_count := 0
	var locked_gate_count := 0
	for gate_value in gates_root.get_children():
		var gate := gate_value as StaticBody3D
		if not is_instance_valid(gate):
			continue
		total_gate_count += 1
		if bool(gate.get_meta("gate_locked", false)):
			locked_gate_count += 1
	gates_root.set_meta("gate_count", total_gate_count)
	gates_root.set_meta("locked_gate_count", locked_gate_count)
	var fence_root := gates_root.get_parent() as Node3D
	if is_instance_valid(fence_root):
		fence_root.set_meta("locked_gate_count", locked_gate_count)


func _build_locked_property_gate(gates_root: Node3D, section_center: Vector3, section_index: int, side: String, parcel_accessible: bool) -> StaticBody3D:
	_ensure_property_gate_resources()
	var parcel_id := "LAND-%02d" % (section_index + 1)
	var gate := StaticBody3D.new()
	gate.name = "PropertyGate_%02d_%s" % [section_index + 1, side.capitalize()]
	gate.collision_layer = 1
	gate.collision_mask = 1
	gate.visible = not parcel_accessible
	gate.set_meta("property_id", parcel_id)
	gate.set_meta("entrance_side", side)
	gate.set_meta("faces_campus_interior", true)
	gate.set_meta("gate_front_faces_internal_road", true)
	gate.set_meta("gate_locked", not parcel_accessible)
	gate.set_meta("blocks_player", true)
	gate.add_to_group("locked_land_gates")

	var gate_offset := Vector3.ZERO
	match side:
		"north":
			gate_offset = Vector3(0.0, 0.0, SECTION_HALF_DEPTH)
			gate.rotation.y = 0.0
		"south":
			gate_offset = Vector3(0.0, 0.0, -SECTION_HALF_DEPTH)
			gate.rotation.y = PI
		"east":
			gate_offset = Vector3(SECTION_HALF_WIDTH, 0.0, 0.0)
			gate.rotation.y = PI * 0.5
		"west":
			gate_offset = Vector3(-SECTION_HALF_WIDTH, 0.0, 0.0)
			gate.rotation.y = -PI * 0.5
		_:
			push_error("Unknown internal plot gate side: " + side)
			return gate
	gate.position = section_center + gate_offset

	var gate_mesh_instance := MeshInstance3D.new()
	gate_mesh_instance.name = "GateMesh"
	gate_mesh_instance.mesh = _property_gate_mesh
	gate_mesh_instance.material_override = _property_gate_material
	gate_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gate_mesh_instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	gate.add_child(gate_mesh_instance)

	var gate_collision := CollisionShape3D.new()
	gate_collision.name = "GateCollision"
	var gate_shape := BoxShape3D.new()
	gate_shape.size = Vector3(SECTION_GATE_WIDTH, CAMPUS_FENCE_HEIGHT_METRES, 0.40)
	gate_collision.shape = gate_shape
	gate_collision.position = Vector3(0.0, CAMPUS_FENCE_HEIGHT_METRES * 0.5, 0.0)
	gate_collision.disabled = parcel_accessible
	gate.add_child(gate_collision)

	var label := Label3D.new()
	label.name = "Gate_Locked_Label"
	label.text = "PLOT %02d  -  LOCKED" % (section_index + 1)
	label.font_size = 25
	label.pixel_size = 0.008
	label.outline_size = 5
	label.modulate = Color("#FFF0D5")
	label.outline_modulate = Color("#2D2118")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = Vector3(0.0, CAMPUS_FENCE_HEIGHT_METRES + 0.36, 0.125)
	gate.add_child(label)

	gates_root.add_child(gate)
	return gate


func _create_grass_texture_batched(progress_start: float, progress_end: float) -> Texture2D:
	var image := Image.create(512, 512, false, Image.FORMAT_RGB8)
	var broad_noise := FastNoiseLite.new()
	broad_noise.seed = 4817
	broad_noise.frequency = 0.012
	broad_noise.fractal_octaves = 4
	var mid_noise := FastNoiseLite.new()
	mid_noise.seed = 9127
	mid_noise.frequency = 0.075
	mid_noise.fractal_octaves = 3
	var fine_noise := FastNoiseLite.new()
	fine_noise.seed = 7319
	fine_noise.frequency = 0.34
	for y in range(512):
		for x in range(512):
			var broad := broad_noise.get_noise_2d(float(x), float(y))
			var mid := mid_noise.get_noise_2d(float(x), float(y))
			var fine := fine_noise.get_noise_2d(float(x), float(y))
			var patch := clampf(0.54 + broad * 0.23 + mid * 0.14, 0.0, 1.0)
			var dry_tone := maxf(0.0, mid - 0.18) * 0.08
			var micro := fine * 0.025
			var color := Color(
				0.075 + patch * 0.050 + dry_tone * 0.55 + micro * 0.42,
				0.175 + patch * 0.115 - dry_tone * 0.16 + micro,
				0.038 + patch * 0.040 + dry_tone * 0.16 + micro * 0.25
			)
			image.set_pixel(x, y, color)
		if (y + 1) % 16 == 0:
			var row_progress := float(y + 1) / 512.0
			setup_progress.emit("Generating campus grounds and landscaping", lerpf(progress_start, progress_start + (progress_end - progress_start) * 0.65, row_progress))
			await get_tree().process_frame

	var rng := RandomNumberGenerator.new()
	rng.seed = 490217
	for blade_index in range(9000):
		var start_x := rng.randi_range(0, 511)
		var start_y := rng.randi_range(0, 511)
		var blade_length := rng.randi_range(3, 11)
		var drift := rng.randf_range(-1.5, 1.5)
		var blade_tone := rng.randf_range(0.78, 1.22)
		var light_blade := rng.randf() > 0.44
		for step in range(blade_length):
			var px := wrapi(start_x + roundi(drift * float(step) / float(blade_length)), 0, 512)
			var py := wrapi(start_y + step, 0, 512)
			var old_color := image.get_pixel(px, py)
			var blade_color := Color(0.25, 0.38, 0.13) if light_blade else Color(0.08, 0.19, 0.035)
			image.set_pixel(px, py, old_color.lerp(blade_color * blade_tone, 0.42))
		if (blade_index + 1) % 300 == 0 or blade_index + 1 == 9000:
			var blade_progress := float(blade_index + 1) / 9000.0
			setup_progress.emit("Generating campus grounds and landscaping", lerpf(progress_start + (progress_end - progress_start) * 0.65, progress_end, blade_progress))
			await get_tree().process_frame
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _add_grass_instances_batched(progress_start: float, progress_end: float) -> void:
	var blade_material := StandardMaterial3D.new()
	blade_material.albedo_color = Color.WHITE
	blade_material.vertex_color_use_as_albedo = true
	blade_material.roughness = 0.96
	blade_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	blade_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	var blade_mesh := _create_grass_clump_mesh(blade_material, 0.19, GRASS_BLADE_COUNT)

	# Keep the original full-campus MultiMesh as a non-rendering compatibility
	# buffer for tests/tools. The player camera excludes its render layer.
	var master_multi := MultiMesh.new()
	master_multi.transform_format = MultiMesh.TRANSFORM_3D
	master_multi.use_colors = true
	master_multi.mesh = blade_mesh
	master_multi.instance_count = GRASS_INSTANCE_COUNT

	# A single campus-wide MultiMesh defeats per-instance frustum culling:
	# one visible clump makes the renderer submit all 7,600 clumps. Split it into
	# one independently-cullable batch per plot.
	var plot_transforms: Array = []
	var plot_colors: Array = []
	for plot_index in range(LAND_PARCEL_COUNT):
		plot_transforms.append([])
		plot_colors.append([])

	var rng := RandomNumberGenerator.new()
	rng.seed = 260911
	var maintained_count := int(float(GRASS_INSTANCE_COUNT) * MAINTAINED_GRASS_RATIO)
	var plot_safe_instance_count := 0
	var plot_bounds_violation_count := 0
	var road_safe_instance_count := 0
	for index in range(GRASS_INSTANCE_COUNT):
		var is_maintained := index < maintained_count
		var plot_index := rng.randi_range(0, LAND_PARCEL_COUNT - 1)
		var row_index := floori(float(plot_index) / float(CAMPUS_GRID_COLUMNS))
		var column_index := plot_index % CAMPUS_GRID_COLUMNS
		var x: float = float(SECTION_COLUMN_CENTERS[column_index]) + rng.randf_range(-SECTION_HALF_WIDTH + 2.0, SECTION_HALF_WIDTH - 2.0)
		var z: float = float(SECTION_ROW_CENTERS[row_index]) + rng.randf_range(-SECTION_HALF_DEPTH + 2.0, SECTION_HALF_DEPTH - 2.0)
		plot_safe_instance_count += 1
		if not _is_inside_plot_area(x, z, 1.0):
			plot_bounds_violation_count += 1
		if not _is_on_asphalt_road(x, z):
			road_safe_instance_count += 1

		var scale_value := rng.randf_range(0.72, 0.98) if is_maintained else rng.randf_range(1.25, 2.05)
		var grass_transform_basis := Basis.IDENTITY.scaled(Vector3(scale_value, scale_value, scale_value))
		var grass_transform := Transform3D(grass_transform_basis, Vector3(x, 0.026, z))
		var shade := rng.randf_range(0.90, 1.08) if is_maintained else rng.randf_range(0.72, 1.12)
		var tint := Color(0.78, 0.94, 0.68, 1.0) if is_maintained else Color(0.74, 0.91, 0.61, 1.0)
		var grass_color := Color(tint.r * shade, tint.g * shade, tint.b * shade, 1.0)

		master_multi.set_instance_transform(index, grass_transform)
		master_multi.set_instance_color(index, grass_color)
		plot_transforms[plot_index].append(grass_transform)
		plot_colors[plot_index].append(grass_color)

		if (index + 1) % 256 == 0 or index + 1 == GRASS_INSTANCE_COUNT:
			setup_progress.emit("Generating campus grounds and landscaping", lerpf(progress_start, progress_start + (progress_end - progress_start) * 0.86, float(index + 1) / float(GRASS_INSTANCE_COUNT)))
			await get_tree().process_frame

	var grass := MultiMeshInstance3D.new()
	grass.name = "Campus_Plot_Grass_Clumps"
	grass.multimesh = master_multi
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grass.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	grass.layers = 2
	grass.set_meta("instance_count", GRASS_INSTANCE_COUNT)
	grass.set_meta("blade_count_per_instance", GRASS_BLADE_COUNT)
	grass.set_meta("maintained_plot_instance_count", maintained_count)
	grass.set_meta("natural_plot_instance_count", GRASS_INSTANCE_COUNT - maintained_count)
	grass.set_meta("plot_safe_instance_count", plot_safe_instance_count)
	grass.set_meta("plot_bounds_violation_count", plot_bounds_violation_count)
	grass.set_meta("plot_exclusion_enabled", plot_safe_instance_count == GRASS_INSTANCE_COUNT and plot_bounds_violation_count == 0)
	grass.set_meta("road_safe_instance_count", road_safe_instance_count)
	grass.set_meta("road_exclusion_enabled", road_safe_instance_count == GRASS_INSTANCE_COUNT)
	grass.set_meta("rendering_role", "compatibility_buffer_excluded_from_player_camera")
	add_child(grass)

	var grass_chunks_root := Node3D.new()
	grass_chunks_root.name = "Campus_Plot_Grass_Chunks"
	grass_chunks_root.set_meta("chunk_count", LAND_PARCEL_COUNT)
	grass_chunks_root.set_meta("chunking_strategy", "one_multimesh_per_plot")
	grass_chunks_root.set_meta("visibility_range_end_metres", GRASS_CHUNK_VISIBILITY_END)
	add_child(grass_chunks_root)

	for plot_index in range(LAND_PARCEL_COUNT):
		var center := Vector3(
			SECTION_COLUMN_CENTERS[plot_index % CAMPUS_GRID_COLUMNS],
			0.0,
			SECTION_ROW_CENTERS[floori(float(plot_index) / float(CAMPUS_GRID_COLUMNS))]
		)
		var transforms: Array = plot_transforms[plot_index]
		var colors: Array = plot_colors[plot_index]
		var chunk_multi := MultiMesh.new()
		chunk_multi.transform_format = MultiMesh.TRANSFORM_3D
		chunk_multi.use_colors = true
		chunk_multi.mesh = blade_mesh
		chunk_multi.instance_count = transforms.size()
		for local_index in range(transforms.size()):
			var local_transform: Transform3D = transforms[local_index]
			local_transform.origin -= center
			chunk_multi.set_instance_transform(local_index, local_transform)
			chunk_multi.set_instance_color(local_index, colors[local_index])

		var chunk := MultiMeshInstance3D.new()
		chunk.name = "Plot_Grass_Chunk_%02d" % (plot_index + 1)
		chunk.position = center
		chunk.multimesh = chunk_multi
		chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		chunk.visibility_range_end = GRASS_CHUNK_VISIBILITY_END
		var grass_finish_enabled := _is_saved_plot_natural_grass(plot_index)
		chunk.visible = grass_finish_enabled
		chunk.set_meta("ground_finish_grass_enabled", grass_finish_enabled)
		chunk.set_meta("plot_index", plot_index)
		chunk.set_meta("instance_count", transforms.size())
		grass_chunks_root.add_child(chunk)

	set_meta("grass_render_chunk_count", LAND_PARCEL_COUNT)
	set_meta("grass_render_total_instances", GRASS_INSTANCE_COUNT)




func _create_grass_clump_mesh(material: Material, max_height: float, blade_count: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	var rng := RandomNumberGenerator.new()
	rng.seed = blade_count * 731 + roundi(max_height * 1000.0)
	for blade_index in range(blade_count):
		var angle := TAU * float(blade_index) / float(blade_count) + rng.randf_range(-0.24, 0.24)
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-direction.z, 0.0, direction.x)
		var base := direction * rng.randf_range(0.0, 0.022)
		var height := rng.randf_range(max_height * 0.62, max_height)
		var bend := direction * rng.randf_range(0.025, 0.085) + side * rng.randf_range(-0.025, 0.025)
		var width := rng.randf_range(0.010, 0.018)
		var base_left := base - side * width
		var base_right := base + side * width
		var middle := base + bend * 0.42 + Vector3.UP * height * 0.56
		var middle_width := width * 0.58
		var middle_left := middle - side * middle_width
		var middle_right := middle + side * middle_width
		var tip := base + bend + Vector3.UP * height
		var tip_left := tip - side * 0.0015
		var tip_right := tip + side * 0.0015
		var brightness := rng.randf_range(0.82, 1.16)
		var root_color := Color(0.12, 0.25, 0.07, 1.0) * brightness
		var middle_color := Color(0.31, 0.53, 0.15, 1.0) * brightness
		var tip_color := Color(0.56, 0.68, 0.28, 1.0) * brightness
		_add_grass_quad(surface, base_left, base_right, middle_right, middle_left, root_color, middle_color)
		_add_grass_quad(surface, middle_left, middle_right, tip_right, tip_left, middle_color, tip_color)
	surface.generate_normals()
	return surface.commit()


func _add_grass_quad(surface: SurfaceTool, left_base: Vector3, right_base: Vector3, right_top: Vector3, left_top: Vector3, base_color: Color, top_color: Color) -> void:
	surface.set_color(base_color)
	surface.add_vertex(left_base)
	surface.set_color(base_color)
	surface.add_vertex(right_base)
	surface.set_color(top_color)
	surface.add_vertex(right_top)
	surface.set_color(base_color)
	surface.add_vertex(left_base)
	surface.set_color(top_color)
	surface.add_vertex(right_top)
	surface.set_color(top_color)
	surface.add_vertex(left_top)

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
		if edge_index == 0 and canopy_edge_multi.instance_count >= 2:
			print("CAMPUS_FOLIAGE_SOURCE_DEBUG: palette=", foliage_palette[0], "/", foliage_palette[2], " source=", edge_foliage_colors[0][0], "/", edge_foliage_colors[0][1], " buffer=", canopy_edge_multi.get_instance_color(0), "/", canopy_edge_multi.get_instance_color(1))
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
	root.resized.connect(_layout_phone_controls)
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

	await _build_phone_controls_batched(root)
	_layout_phone_controls()
	call_deferred("_layout_phone_controls")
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

func _build_phone_controls_batched(root: Control) -> void:
	phone_control_buttons.clear()

	var first_action_button := _create_phone_control_button(root, "PhoneActionButton1", "···")
	var second_action_button := _create_phone_control_button(root, "PhoneActionButton2", "···")
	phone_button = _create_phone_control_button(root, "PhoneButton", "")
	var fourth_action_button := _create_phone_control_button(root, "PhoneActionButton4", "···")

	first_action_button.set_meta("functionless", true)
	second_action_button.set_meta("functionless", true)
	fourth_action_button.set_meta("functionless", true)
	phone_button.tooltip_text = "Open phone"
	phone_button.set_meta("phone_toggle", true)
	_build_phone_button_icon(phone_button)
	phone_button.pressed.connect(_toggle_phone)

	phone_control_buttons.append(first_action_button)
	phone_control_buttons.append(second_action_button)
	phone_control_buttons.append(phone_button)
	phone_control_buttons.append(fourth_action_button)

	# Use the actual OS Worksite handset model, not a hand-drawn UI substitute.
	# The worksite model supplies its own fixed front-facing camera, metal chassis,
	# true rounded extrusion, inset bezel, dark glass, side keys and bottom hardware.
	phone_device = SubViewportContainer.new()
	phone_device.name = "PhoneDevice"
	phone_device.visible = false
	phone_device.mouse_filter = Control.MOUSE_FILTER_STOP
	phone_device.focus_mode = Control.FOCUS_NONE
	phone_device.stretch = true
	phone_device.set_meta("phone_design", "shared_os_worksite_physical_handset")
	phone_device.set_meta("screen_powered", true)
	phone_device.set_meta("phone_fixed", true)
	phone_device.z_index = 5
	root.add_child(phone_device)

	phone_viewport = SubViewport.new()
	phone_viewport.name = "CampusPhoneModelViewport"
	phone_viewport.size = Vector2i(700, 1400)
	phone_viewport.msaa_3d = Viewport.MSAA_DISABLED
	phone_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	phone_viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	phone_viewport.scaling_3d_scale = 1.0
	phone_viewport.own_world_3d = true
	phone_viewport.transparent_bg = true
	phone_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	phone_device.add_child(phone_viewport)

	phone_model = OSPhoneModelScript.new() as Node3D
	phone_model.name = "CampusOSWorksiteHandsetModel"
	phone_model.set_meta("handset_source", "res://scripts/os_worksite_phone_model.gd")
	phone_model.set_meta("rotation_locked", true)
	phone_viewport.add_child(phone_model)
	phone_model.call("build", _create_phone_screen_texture())
	phone_model.rotation = Vector3.ZERO
	setup_progress.emit("Setting up first-person campus controls", 62.0)
	await get_tree().process_frame
	await _build_phone_screen_ui_batched(root)


func _create_phone_control_button(root: Control, button_name: String, button_text: String) -> Button:
	var button := Button.new()
	button.name = button_name
	button.text = button_text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.custom_minimum_size = PHONE_BUTTON_SIZE
	button.size = PHONE_BUTTON_SIZE
	button.tooltip_text = "Reserved control" if button_name != "PhoneButton" else "Open phone"
	_style_phone_button(button)
	if not button_text.is_empty():
		button.add_theme_font_size_override("font_size", 17)
	root.add_child(button)
	return button


func _create_phone_screen_texture() -> Texture2D:
	var image := Image.create(32, 64, false, Image.FORMAT_RGBA8)
	for y in range(image.get_height()):
		var shade := lerpf(0.055, 0.105, float(y) / float(maxi(image.get_height() - 1, 1)))
		for x in range(image.get_width()):
			image.set_pixel(x, y, Color(shade * 0.78, shade, shade * 1.22, 1.0))
	return ImageTexture.create_from_image(image)


func _build_phone_screen_ui_batched(root: Control) -> void:
	phone_screen_ui = Panel.new()
	phone_screen_ui.name = "PhoneScreenUI"
	phone_screen_ui.visible = false
	phone_screen_ui.mouse_filter = Control.MOUSE_FILTER_STOP
	phone_screen_ui.focus_mode = Control.FOCUS_NONE
	phone_screen_ui.clip_contents = true
	phone_screen_ui.z_index = 8
	phone_screen_ui.set_meta("screen_powered", true)
	phone_screen_ui.set_meta("home_app_count", 10)
	phone_screen_ui.set_meta("active_app", "home")
	phone_screen_ui.add_theme_stylebox_override(
		"panel",
		_make_phone_style(Color("#101923"), Color("#273847"), 1, 34)
	)
	root.add_child(phone_screen_ui)

	phone_home_view = VBoxContainer.new()
	phone_home_view.name = "PhoneHomeScreen"
	phone_home_view.mouse_filter = Control.MOUSE_FILTER_PASS
	phone_home_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	phone_home_view.offset_left = 9.0
	phone_home_view.offset_top = 8.0
	phone_home_view.offset_right = -9.0
	phone_home_view.offset_bottom = -8.0
	phone_home_view.add_theme_constant_override("separation", 5)
	phone_screen_ui.add_child(phone_home_view)
	phone_home_view.add_child(_make_phone_status_bar("PhoneHomeStatusBar"))

	var home_heading := Label.new()
	home_heading.name = "PhoneHomeHeading"
	home_heading.text = "Campus"
	home_heading.add_theme_font_size_override("font_size", 18)
	home_heading.add_theme_color_override("font_color", Color("#F4F7FA"))
	phone_home_view.add_child(home_heading)

	var home_subtitle := Label.new()
	home_subtitle.name = "PhoneHomeSubtitle"
	home_subtitle.text = career_company_name
	home_subtitle.add_theme_font_size_override("font_size", 8)
	home_subtitle.add_theme_color_override("font_color", Color("#A9BAC8"))
	phone_home_view.add_child(home_subtitle)

	var app_grid := GridContainer.new()
	app_grid.name = "PhoneHomeAppGrid"
	app_grid.columns = 3
	app_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	app_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	app_grid.add_theme_constant_override("h_separation", 5)
	app_grid.add_theme_constant_override("v_separation", 3)
	phone_home_view.add_child(app_grid)

	_add_phone_home_app(app_grid, "Explore", "ExploreAppIcon", "⌖", Callable(self, "_launch_explore_app"))
	_add_phone_home_app(app_grid, "Project", "ProjectAppIcon", "▤", Callable(self, "_request_project_launch"))
	_add_phone_home_app(app_grid, "Worksite", "WorksiteAppIcon", "▦", Callable(self, "_launch_worksite_app"))
	_add_phone_home_app(app_grid, "Research", "ResearchAppIcon", "◈", Callable(self, "_launch_research_app"))
	_add_phone_home_app(app_grid, "Staffs", "StaffsAppIcon", "♙", Callable(self, "_launch_staffs_app"))
	_add_phone_home_app(app_grid, "Products", "ProductsAppIcon", "▣", Callable(self, "_launch_phone_feature_app").bind("products"))
	setup_progress.emit("Setting up first-person campus controls", 68.0)
	await get_tree().process_frame
	_add_phone_home_app(app_grid, "Marketing", "MarketingAppIcon", "↗", Callable(self, "_launch_phone_feature_app").bind("marketing"))
	_add_phone_home_app(app_grid, "Media", "MediaAppIcon", "▧", Callable(self, "_launch_phone_feature_app").bind("media"))
	_add_phone_home_app(app_grid, "Office", "OfficeAppIcon", "⌂", Callable(self, "_launch_office_shortcut"))
	_add_phone_home_app(app_grid, "Statistics", "StatisticsAppIcon", "▥", Callable(self, "_launch_phone_feature_app").bind("statistics"))
	setup_progress.emit("Setting up first-person campus controls", 72.0)
	await get_tree().process_frame

	var home_footer := Label.new()
	home_footer.name = "PhoneHomeFooter"
	home_footer.text = "DIGITALWORLD CAMPUS"
	home_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	home_footer.add_theme_font_size_override("font_size", 7)
	home_footer.add_theme_color_override("font_color", Color("#778B9B"))
	phone_home_view.add_child(home_footer)

	var explore_page := _create_phone_app_page("ExploreAppScreen", "Explore", "Choose a campus section to travel there", "ExploreBackToHomeButton")
	explore_app_view = explore_page["page"]
	phone_screen_ui.add_child(explore_app_view)
	phone_app_views["explore"] = explore_app_view
	var explore_list: VBoxContainer = explore_page["list"]
	explore_section_buttons.clear()
	for section_index in range(LAND_PARCEL_COUNT):
		var section_button := _create_phone_destination_button(
			explore_list,
			"ExploreSectionButton_%02d" % (section_index + 1),
			"%02d   %s" % [section_index + 1, _get_plot_display_name(section_index, true)],
			"",
			Callable(self, "_transport_to_campus_section").bind(section_index)
		)
		section_button.tooltip_text = _get_plot_display_name(section_index, false)
		section_button.custom_minimum_size.y = 34.0
		section_button.set_meta("campus_section_index", section_index)
		section_button.set_meta("property_id", "LAND-%02d" % (section_index + 1))
		explore_section_buttons.append(section_button)
		_refresh_explore_section_buttons()
		if (section_index + 1) % 2 == 0 or section_index + 1 == LAND_PARCEL_COUNT:
			setup_progress.emit("Setting up first-person campus controls", 72.0 + 4.0 * float(section_index + 1) / float(LAND_PARCEL_COUNT))
			await get_tree().process_frame

	explore_status_label = Label.new()
	explore_status_label.name = "ExploreStatusLabel"
	explore_status_label.text = "Select a section to travel there"
	explore_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explore_status_label.custom_minimum_size.y = 24.0
	explore_status_label.add_theme_font_size_override("font_size", 8)
	explore_status_label.add_theme_color_override("font_color", Color("#8FD7D1"))
	explore_app_view.add_child(explore_status_label)

	# Worksite and Research now open their standalone gateway screens directly.
	setup_progress.emit("Setting up first-person campus controls", 80.0)
	await get_tree().process_frame

	# Staffs now opens the standalone Staff gateway instead of an in-phone list.
	setup_progress.emit("Setting up first-person campus controls", 92.0)
	await get_tree().process_frame

	_add_phone_feature_page("ProductsAppScreen", "Products", "Company product catalogue", "ProductsBackToHomeButton", "Your product catalogue will appear here.")
	_add_phone_feature_page("MarketingAppScreen", "Marketing", "Promote your company's products", "MarketingBackToHomeButton", "Marketing tools will appear here.")
	setup_progress.emit("Setting up first-person campus controls", 96.0)
	await get_tree().process_frame
	_add_phone_feature_page("MediaAppScreen", "Media", "Company media and campaigns", "MediaBackToHomeButton", "Media tools will appear here.")
	_add_phone_feature_page("StatisticsAppScreen", "Statistics", "Company performance overview", "StatisticsBackToHomeButton", "Company statistics will appear here.")
	setup_progress.emit("Setting up first-person campus controls", 100.0)
	await get_tree().process_frame


func _add_phone_feature_page(page_name: String, title_text: String, description_text: String, back_button_name: String, message: String) -> void:
	var page_data := _create_phone_app_page(page_name, title_text, description_text, back_button_name)
	phone_screen_ui.add_child(page_data["page"])
	phone_app_views[page_name.trim_suffix("AppScreen").to_lower()] = page_data["page"]
	var status := Label.new()
	status.name = page_name + "Status"
	status.text = message
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.size_flags_vertical = Control.SIZE_EXPAND_FILL
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", 9)
	status.add_theme_color_override("font_color", Color("#A9BAC8"))
	page_data["list"].add_child(status)


func _add_phone_home_app(parent: GridContainer, app_title: String, button_name: String, glyph: String, action: Callable) -> void:
	var tile := VBoxContainer.new()
	tile.name = app_title.replace(" ", "") + "Tile"
	tile.alignment = BoxContainer.ALIGNMENT_CENTER
	tile.add_theme_constant_override("separation", 3)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(tile)

	var app_icon := Button.new()
	app_icon.name = button_name
	app_icon.text = glyph
	app_icon.custom_minimum_size = Vector2(40.0, 40.0)
	app_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	app_icon.focus_mode = Control.FOCUS_NONE
	app_icon.tooltip_text = "Open " + app_title
	_style_phone_app_icon(app_icon)
	app_icon.add_theme_font_size_override("font_size", 20)
	app_icon.pressed.connect(action)
	tile.add_child(app_icon)

	var caption := Label.new()
	caption.name = button_name.replace("Icon", "Label")
	caption.text = app_title
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 8)
	caption.add_theme_color_override("font_color", Color("#F0F4F7"))
	tile.add_child(caption)


func _create_phone_app_page(page_name: String, title_text: String, description_text: String, back_button_name: String) -> Dictionary:
	var page := VBoxContainer.new()
	page.name = page_name
	page.visible = false
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.offset_left = 7.0
	page.offset_top = 7.0
	page.offset_right = -7.0
	page.offset_bottom = -7.0
	page.add_theme_constant_override("separation", 5)
	page.add_child(_make_phone_status_bar(page_name + "StatusBar"))

	var header := HBoxContainer.new()
	header.name = page_name + "Header"
	header.add_theme_constant_override("separation", 5)
	page.add_child(header)

	var back_button := Button.new()
	back_button.name = back_button_name
	back_button.text = "‹"
	back_button.custom_minimum_size = Vector2(27.0, 28.0)
	back_button.focus_mode = Control.FOCUS_NONE
	_style_phone_small_button(back_button)
	back_button.add_theme_font_size_override("font_size", 21)
	back_button.pressed.connect(_return_to_phone_home)
	header.add_child(back_button)

	var title := Label.new()
	title.name = page_name + "Title"
	title.text = title_text
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color("#F4F7FA"))
	header.add_child(title)

	var description := Label.new()
	description.name = page_name + "Description"
	description.text = description_text
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_font_size_override("font_size", 9)
	description.add_theme_color_override("font_color", Color("#A9BAC8"))
	page.add_child(description)

	var scroll := ScrollContainer.new()
	scroll.name = page_name + "Scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	page.add_child(scroll)

	var options_list := VBoxContainer.new()
	options_list.name = page_name + "Options"
	options_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options_list.add_theme_constant_override("separation", 4)
	scroll.add_child(options_list)
	return {"page": page, "list": options_list}


func _create_phone_destination_button(
	parent: VBoxContainer,
	button_name: String,
	title_text: String,
	detail_text: String,
	action: Callable
) -> Button:
	var button := Button.new()
	button.name = button_name
	button.text = title_text if detail_text.is_empty() else title_text + "\n" + detail_text
	button.custom_minimum_size = Vector2(0.0, 43.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_style_phone_small_button(button)
	button.add_theme_font_size_override("font_size", 9)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _make_phone_status_bar(node_name: String) -> Control:
	var status_bar := HBoxContainer.new()
	status_bar.name = node_name
	status_bar.custom_minimum_size.y = 15.0
	var clock := Label.new()
	clock.name = node_name + "Clock"
	clock.text = "%02d:%02d" % [
		int(Time.get_datetime_dict_from_system().get("hour", 9)),
		int(Time.get_datetime_dict_from_system().get("minute", 41))
	]
	clock.add_theme_font_size_override("font_size", 8)
	clock.add_theme_color_override("font_color", Color("#D5E0E8"))
	status_bar.add_child(clock)

	var status_spacer := Control.new()
	status_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_bar.add_child(status_spacer)

	var indicators := Label.new()
	indicators.name = node_name + "Indicators"
	indicators.text = "●  ▮  ▰"
	indicators.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	indicators.add_theme_font_size_override("font_size", 8)
	indicators.add_theme_color_override("font_color", Color("#D5E0E8"))
	status_bar.add_child(indicators)
	return status_bar


func _style_phone_app_icon(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#245E68")
		style.border_color = Color("#71CFCC")
		style.set_border_width_all(1)
		style.set_corner_radius_all(18)
		if state == "hover":
			style.bg_color = Color("#2E7880")
		elif state == "pressed":
			style.bg_color = Color("#174A54")
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color("#F0FFFF"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)


func _style_phone_small_button(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#1B2A37")
		style.border_color = Color("#34495A")
		style.set_border_width_all(1)
		style.set_corner_radius_all(8)
		if state == "hover":
			style.bg_color = Color("#263C4D")
		elif state == "pressed":
			style.bg_color = Color("#315268")
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color("#EDF4F8"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)


func _open_phone_app(app_id: String) -> void:
	if not is_instance_valid(phone_home_view) or not is_instance_valid(phone_screen_ui):
		return
	phone_home_view.visible = false
	for view_id in phone_app_views.keys():
		var app_view := phone_app_views[view_id] as Control
		if is_instance_valid(app_view):
			app_view.visible = str(view_id) == app_id
	phone_screen_ui.set_meta("active_app", app_id.capitalize())


func _launch_phone_feature_app(app_id: String) -> void:
	_open_phone_app(app_id)


func _launch_office_shortcut() -> void:
	_open_phone_app("explore")
	# Resolve the corporate-office destination by its stable parcel ID rather
	# than relying on a positional section number in the expanded 8x4 layout.
	const office_parcel_id := "LAND-02"
	var office_section_index := -1
	for parcel in land_parcels:
		if str(parcel.get("id", "")) == office_parcel_id:
			office_section_index = int(parcel.get("section_index", -1))
			break
	if office_section_index < 0 or not _is_land_parcel_accessible(office_parcel_id):
		set_meta("last_locked_land_request", office_parcel_id)
		if is_instance_valid(explore_status_label):
			explore_status_label.text = "ACCESS RESTRICTED: %s is not acquired. Its entrance gate is locked." % office_parcel_id
		return
	_transport_to_campus_section(office_section_index)


func _launch_explore_app() -> void:
	_open_phone_app("explore")
	_refresh_explore_section_buttons()
	if is_instance_valid(explore_status_label):
		explore_status_label.text = "LAND-01 is your starter compound. 31 other plots remain visible and gated."


func _launch_worksite_app() -> void:
	_request_worksite_launch("create")


func _launch_research_app() -> void:
	_request_research_launch("hub")


func _request_project_launch() -> void:
	_close_phone_for_external_scene()
	project_launch_requested.emit()


func _launch_staffs_app() -> void:
	_request_staff_launch("hub")


func _return_to_phone_home() -> void:
	if not is_instance_valid(phone_home_view) or not is_instance_valid(phone_screen_ui):
		return
	for view_id in phone_app_views.keys():
		var app_view := phone_app_views[view_id] as Control
		if is_instance_valid(app_view):
			app_view.visible = false
	phone_home_view.visible = true
	phone_screen_ui.set_meta("active_app", "home")


func _close_phone_for_external_scene() -> void:
	_return_to_phone_home()
	if is_instance_valid(phone_device):
		phone_device.visible = false
		phone_device.set_meta("phone_open", false)
	if is_instance_valid(phone_screen_ui):
		phone_screen_ui.visible = false
	if is_instance_valid(phone_button):
		phone_button.tooltip_text = "Open phone"
		phone_button.set_meta("phone_open", false)


func _request_worksite_launch(worksite_id: String) -> void:
	if worksite_id != "create":
		return
	_close_phone_for_external_scene()
	worksite_launch_requested.emit(worksite_id)


func _request_research_launch(research_id: String) -> void:
	if not ["hub", "phone", "camera", "processor"].has(research_id):
		return
	_close_phone_for_external_scene()
	research_launch_requested.emit(research_id)


func _request_staff_launch(staff_screen_id: String) -> void:
	if staff_screen_id != "hub":
		return
	_close_phone_for_external_scene()
	staff_launch_requested.emit(staff_screen_id)


func _transport_to_campus_section(section_index: int) -> void:
	if not is_instance_valid(player) or section_index < 0 or section_index >= LAND_PARCEL_COUNT:
		return
	if not _is_section_accessible(section_index):
		var locked_parcel_id := "LAND-%02d" % (section_index + 1)
		set_meta("last_locked_land_request", locked_parcel_id)
		if is_instance_valid(explore_status_label):
			explore_status_label.text = "ACCESS RESTRICTED: %s is not acquired. Its entrance gate is locked." % locked_parcel_id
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
	if is_instance_valid(explore_status_label):
		explore_status_label.text = "Arrived: " + _get_plot_display_name(section_index, true)


func _build_phone_button_icon(button: Button) -> void:
	var icon_frame := Panel.new()
	icon_frame.name = "PhoneButtonIcon"
	icon_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_frame.position = Vector2(18.0, 11.0)
	icon_frame.size = Vector2(18.0, 32.0)
	icon_frame.add_theme_stylebox_override(
		"panel",
		_make_phone_style(Color("#171a1d"), Color("#e4e8e1"), 1, 4)
	)
	button.add_child(icon_frame)

	var icon_screen := Panel.new()
	icon_screen.name = "PhoneButtonIconScreen"
	icon_screen.position = Vector2(3.0, 4.0)
	icon_screen.size = Vector2(12.0, 23.0)
	icon_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_screen.add_theme_stylebox_override(
		"panel",
		_make_phone_style(Color("#050606"), Color("#050606"), 0, 2)
	)
	icon_frame.add_child(icon_screen)


func _style_phone_button(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.025, 0.035, 0.030, 0.84)
		style.border_color = Color(0.86, 0.90, 0.84, 0.64)
		style.set_border_width_all(1)
		style.set_corner_radius_all(14)
		if state == "hover":
			style.bg_color = Color(0.12, 0.16, 0.13, 0.96)
		elif state == "pressed":
			style.bg_color = Color(0.20, 0.24, 0.19, 0.98)
		button.add_theme_stylebox_override(state, style)


func _make_phone_style(
	background_color: Color,
	border_color: Color,
	border_width: int,
	corner_radius: int
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background_color
	style.border_color = border_color
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(corner_radius)
	return style


func _layout_phone_controls() -> void:
	if not is_instance_valid(overlay_root) or phone_control_buttons.size() != 4 or not is_instance_valid(phone_device):
		return

	var viewport_size := overlay_root.size
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		viewport_size = get_viewport().get_visible_rect().size
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		return

	# Let the handset nearly touch both landscape screen edges while
	# retaining a tiny two-pixel safety margin against clipping.
	var phone_height := minf(viewport_size.y * PHONE_BODY_HEIGHT_RATIO, viewport_size.y - PHONE_BODY_EDGE_MARGIN * 2.0)
	var desired_phone_width := phone_height * PHONE_BODY_ASPECT_RATIO
	var available_phone_width := maxf(
		96.0,
		viewport_size.x - PHONE_BODY_LEFT_CLEARANCE - PHONE_BUTTON_SIZE.x - PHONE_BODY_EDGE_MARGIN * 2.0 - PHONE_BODY_BUTTON_GAP
	)
	var phone_width := minf(desired_phone_width, available_phone_width)
	phone_height = phone_width / PHONE_BODY_ASPECT_RATIO

	var button_column_x := viewport_size.x - PHONE_BUTTON_SIZE.x - PHONE_BODY_EDGE_MARGIN
	var stack_gap := minf(
		PHONE_BUTTON_STACK_GAP,
		maxf(0.0, (viewport_size.y - PHONE_BUTTON_SIZE.y * 4.0 - PHONE_BODY_EDGE_MARGIN * 2.0) / 3.0)
	)
	var stack_height := PHONE_BUTTON_SIZE.y * 4.0 + stack_gap * 3.0
	var stack_top := (viewport_size.y - stack_height) * 0.5
	for button_index in range(phone_control_buttons.size()):
		var control_button := phone_control_buttons[button_index]
		control_button.size = PHONE_BUTTON_SIZE
		control_button.position = Vector2(
			button_column_x,
			stack_top + float(button_index) * (PHONE_BUTTON_SIZE.y + stack_gap)
		)

	phone_device.size = Vector2(phone_width, phone_height)
	phone_device.position = Vector2(
		button_column_x - PHONE_BODY_BUTTON_GAP - phone_width,
		(viewport_size.y - phone_height) * 0.5
	)
	if is_instance_valid(phone_screen_ui):
		phone_screen_ui.position = phone_device.position + Vector2(phone_width * 0.055, phone_height * 0.045)
		phone_screen_ui.size = Vector2(phone_width * 0.89, phone_height * 0.91)
		phone_screen_ui.add_theme_stylebox_override(
			"panel",
			_make_phone_style(Color("#101923"), Color("#273847"), 1, roundi(phone_screen_ui.size.y * 0.085))
		)
	phone_device.set_meta("phone_aspect_ratio", PHONE_BODY_ASPECT_RATIO)
	phone_device.set_meta("screen_height_ratio", phone_height / viewport_size.y)
	phone_device.set_meta("phone_left_of_control_stack", true)
	phone_device.set_meta("control_button_count", phone_control_buttons.size())


func _toggle_phone() -> void:
	if not is_instance_valid(phone_device):
		return
	_set_sprint_pressed(false)
	phone_device.visible = not phone_device.visible
	if is_instance_valid(phone_screen_ui):
		phone_screen_ui.visible = phone_device.visible
	phone_button.tooltip_text = "Close phone" if phone_device.visible else "Open phone"
	phone_button.set_meta("phone_open", phone_device.visible)
	phone_device.set_meta("screen_powered", true)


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
