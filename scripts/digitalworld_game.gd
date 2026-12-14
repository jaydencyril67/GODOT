extends Node3D

signal account_detection_completed

# Smooth, purpose-built loading indicator. A continuous rotating arc replaces
# the tiny Unicode clock glyphs so the modal reads as a real progress spinner.
class AccountDetectionSpinner extends Control:
	var rotation_angle := -PI * 0.5
	var animation_start_usec := 0
	const SPIN_SPEED := TAU / 1.25 # one smooth revolution every 1.25 real seconds
	const RING_RADIUS := 23.0
	const RING_WIDTH := 5.0

	func _ready() -> void:
		custom_minimum_size = Vector2(64.0, 64.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		process_mode = Node.PROCESS_MODE_ALWAYS
		animation_start_usec = Time.get_ticks_usec()
		set_process(true)

	func _process(_delta: float) -> void:
		# Use the monotonic real-time clock, not frame delta. This keeps the
		# spinner moving at a fixed speed regardless of Engine.time_scale,
		# pause state, or device animation-duration preferences.
		var elapsed_seconds := float(Time.get_ticks_usec() - animation_start_usec) / 1000000.0
		rotation_angle = fposmod(-PI * 0.5 + elapsed_seconds * SPIN_SPEED, TAU)
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		# Quiet full track gives the moving arc a clear, premium silhouette.
		draw_arc(center, RING_RADIUS, 0.0, TAU, 72, Color("#35404A"), RING_WIDTH, true)
		# Long gold sweep: unmistakably a spinner, never a clock hand.
		var arc_start := rotation_angle
		var arc_end := rotation_angle + TAU * 0.72
		draw_arc(center, RING_RADIUS, arc_start, arc_end, 56, Color("#D5A15D"), RING_WIDTH, true)
		# Cool highlight at the leading edge adds a crisp motion cue.
		var tip := center + Vector2(cos(arc_end), sin(arc_end)) * RING_RADIUS
		draw_circle(tip, 2.8, Color("#8FE5E8"))
		# Subtle inner halo keeps the center intentional without adding clutter.
		draw_circle(center, 3.0, Color("#D5A15D", 0.22))

const PHONE_CREATION_WORKSITE_SCENE_PATH := "res://scenes/phone_creation_worksite.tscn"
const OS_CREATION_WORKSITE_SCENE_PATH := "res://scenes/os_creation_worksite.tscn"
const PROCESSOR_CREATION_WORKSITE_SCENE_PATH := "res://scenes/processor_creation_worksite.tscn"
const CAMERA_CREATION_WORKSITE_SCENE_PATH := "res://scenes/camera_creation_worksite.tscn"
const RESEARCH_ALLOCATION_DASHBOARD_SCENE_PATH := "res://scenes/research_allocation_dashboard.tscn"
const CAMERA_RESEARCH_DASHBOARD_SCENE_PATH := "res://scenes/camera_research_dashboard.tscn"
const PROCESSOR_RESEARCH_DASHBOARD_SCENE_PATH := "res://scenes/processor_research_dashboard.tscn"
const PROJECT_DASHBOARD_SCENE_PATH := "res://scenes/project_dashboard.tscn"
const RESEARCH_MANAGER_SCRIPT_PATH := "res://scripts/digitalworld_research_manager.gd"
const GATE_ASSET_LIBRARY_SCRIPT_PATH := "res://scripts/world/owned_plot_gate_assets.gd"
const GROUND_SURFACE_LIBRARY_SCRIPT_PATH := "res://scripts/world/ground_surface_library.gd"
const STAFF_MARKET_SCENE_PATH := "res://scenes/staff_market.tscn"
const LandingCampusScene: PackedScene = preload("res://scenes/landing_campus.tscn")
const HUMAN_FACTORY_SCENE_PATH := "res://scenes/human_factory.tscn"
const COMPANY_CAMPUS_SCENE_PATH := "res://scenes/company_campus.tscn"
const WORLD_GLOBE_SCENE_PATH := "res://scenes/world_globe.tscn"
const CONFIRM_MODAL_SCRIPT_PATH := "res://scripts/ui/digitalworld_confirm_modal.gd"
const APIClientScript = preload("res://scripts/network/api_client.gd")
const BuildingCostEngineScript = preload("res://scripts/world/building_cost_engine.gd")
const BuildingConstructionScheduleScript = preload("res://scripts/world/building_construction_schedule.gd")
const OwnedPlotGateConstructionManagerScript = preload("res://scripts/world/owned_plot_gate_construction_manager.gd")
const LEGACY_LOCAL_CAREER_PATH := "user://digitalworld_save.cfg"
# Bump a scope version whenever its generated scene structure changes.
const CAMPUS_SNAPSHOT_VERSION := 5
const PHONE_WORKSITE_SNAPSHOT_VERSION := 3
const PROCESSOR_WORKSITE_SNAPSHOT_VERSION := 3
const CAMERA_WORKSITE_SNAPSHOT_VERSION := 3
const OS_WORKSITE_SNAPSHOT_VERSION := 3
const STAFF_SCREEN_SNAPSHOT_VERSION := 3
const GAME_START_DATE_UNIX := 1577836800.0 # 2020-01-01 00:00:00 UTC
const ACCOUNT_CONNECTION_CHECK_INTERVAL_SECONDS := 12.0
const ACCOUNT_CONNECTION_REQUEST_TIMEOUT_SECONDS := 60.0
const STARTING_COMPANY_BALANCE := 900000000.0
const FENCE_UPGRADE_FULL_COSTS := {
	2: 2000000,
	3: 3500000,
	4: 5000000
}
const FENCE_UPGRADE_DURATION_DAYS := {
	2: 30,
	3: 45,
	4: 60
}
const FENCE_UPGRADE_DESIGN_NAMES := {
	2: "Concrete Block Wall",
	3: "Modern Steel Security Fence",
	4: "Premium Architectural Security Fence"
}

const LOGO_NAMES := [
	"Orchard", "Skybird", "Crown", "Apex", "Volt", "Prism", "Quantum", "Helix", "Titan", "Zenith",
	"Vertex", "Catalyst", "Photon", "Fusion", "Eclipse", "Infinity", "Shield", "Spark", "Wave", "Matrix",
	"Nova", "Orbit", "Falcon", "Monolith", "Comet", "Aurora", "Pinnacle", "Circuit", "Lattice", "Monarch",
	"Flare", "Keystone", "Bluepeak", "Atlas", "Crescent", "Vortex", "Beacon", "Stratos", "Ironclad", "Mosaic",
	"Northstar", "Vector", "Aether", "Pulse", "Forge", "Meridian", "Lumen", "Cobalt", "Terra", "Frontier"
]

const NAVY := Color("#17191B")
const BLUE := Color("#C58A3A")
const PANEL := Color(0.045, 0.065, 0.10, 0.94)
const PALE := Color("#E5E3DD")
const MUTED := Color("#A9A297")
const ACCENT := Color("#C58A3A")

var ui_layer: CanvasLayer
var ui_root: Control
var create_ui_layer: CanvasLayer
var create_ui_root: Control
var landing_world: Node3D
var human_factory: Node3D
var company_campus: Node3D
var campus_phone_return_active := false
var world_globe: Node3D
var research_allocation_dashboard: Control
var project_dashboard: Control
var phone_creation_worksite: Node3D
var os_creation_worksite: Node3D
var processor_creation_worksite: Node3D
var camera_creation_worksite: Node3D
var processor_worksite_open_pending := false
var camera_worksite_open_pending := false
var research_dashboard_return_to_worksite := false
var research_dashboard_return_to_camera_worksite := false
var research_dashboard_return_to_processor_worksite := false
var worksite_research_overlay_layer: CanvasLayer
var home_company_label: Label
var home_date_label: Label
var home_balance_label: Label
var home_finance_toast: Label
var home_finance_toast_tween: Tween
var home_time_button: Button
var staff_ui_layer: CanvasLayer
var staff_screen
var staff_market_screen
var staff_management_screen
var staff_gateway_active := false
var confirm_modal: CanvasLayer
var game_date_unix := GAME_START_DATE_UNIX
var game_clock_paused := false
var research_update_elapsed_seconds := 0.0
var building_construction_update_elapsed_seconds := 0.0
var last_saved_game_day := -1
var last_fence_manager_progress_step := -1
var last_fence_dashboard_progress_step := -1
var last_owned_gate_dashboard_progress_step := -1
var last_ground_dashboard_progress_step := -1
var career: Dictionary = {}
var api_client
var current_screen := "menu"
var full_name_input: LineEdit
var company_name_input: LineEdit
var logo_option: Button
var selected_logo_id := 1
var insignia_preview: TextureRect
var logo_picker_layer: Control
var logo_picker_panel: Control
var logo_picker_grid: GridContainer
var logo_picker_scroll: ScrollContainer
var logo_picker_scroll_tween: Tween
var logo_picker_touch_index := -1
var logo_picker_touch_start := Vector2.ZERO
var logo_picker_touch_dragging := false
var logo_picker_touch_velocity_y := 0.0
var logo_picker_touch_logo_id := 0
var logo_picker_mouse_logo_id := 0
var profile_status: Label
var loading_status_label: Label
var loading_progress_bar: ProgressBar
var loading_percent_label: Label
var loading_progress_tween: Tween
var loading_accent_tween: Tween
var campus_loading_finish_started := false
var campus_loading_progress_value := 0.0
var graphics_quality := "High"
var sound_enabled := true
var auth_mode := "signin"
var auth_request_pending := false
var auth_error_message := ""
var auth_email_draft := ""
var auth_password_draft := ""
var auth_confirm_password_draft := ""
var pending_authenticated_action := ""
var account_status_footer_panel: PanelContainer
var account_status_dot: Label
var account_status_label: Label
var account_retry_button: Button
var account_detection_overlay: Control
var account_detection_spinner_label: Control
var account_detection_title_label: Label
var account_detection_message_label: Label
var account_detection_detail_label: Label
var account_detection_in_flight := false
var offline_cache_continue_confirmed := false
var account_connection_poll_running := false
var account_connection_online := false
var account_detection_state := "checking"
var account_connection_timer: Timer
var landing_menu_buttons: Array[Button] = []
var auth_email_input: LineEdit
var auth_password_input: LineEdit
var auth_confirm_password_input: LineEdit
var auth_status_label: Label
var _research_manager_script = null
var _gate_asset_library_script = null
var _ground_surface_library_script = null
var _confirm_modal_script = null
var _phone_worksite_snapshot_hit := false
var _campus_snapshot_hit := false
var _os_worksite_snapshot_hit := false
var _os_worksite_snapshot_save_pending := false
var _os_worksite_brand_refresh_values: Dictionary = {}
var _processor_worksite_snapshot_hit := false
var _camera_worksite_snapshot_hit := false
var _staff_market_snapshot_hit := false
var _staff_management_snapshot_hit := false

func _ready() -> void:
	print("[DigitalWorld] Main scene _ready reached")
	set_process(true)
	if OS.has_feature("android"):
		call_deferred("_apply_android_fullscreen")
	api_client = APIClientScript.new()
	api_client.name = "DigitalWorld_API_Client"
	add_child(api_client)
	_remove_legacy_local_career()
	if not api_client.career_save_failed.is_connected(_on_cloud_save_failed):
		api_client.career_save_failed.connect(_on_cloud_save_failed)
	# Always enter through the main landing experience. The account overlay now
	# makes connection and saved-session detection visible instead of leaving
	# the landing controls silently disabled.
	_show_menu()
	account_connection_timer = Timer.new()
	account_connection_timer.name = "AccountConnectionMonitor"
	account_connection_timer.wait_time = ACCOUNT_CONNECTION_CHECK_INTERVAL_SECONDS
	account_connection_timer.one_shot = false
	account_connection_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	account_connection_timer.timeout.connect(_on_account_connection_timer_timeout)
	add_child(account_connection_timer)
	account_connection_timer.start()
	await _run_account_detection()
	print("[DigitalWorld] Online account startup completed")

func _get_smart_cache_node() -> Node:
	return get_node_or_null("/root/SmartCache")


func _smart_cache_needs_runtime_refresh(scope: String, values: Variant) -> bool:
	var cache := _get_smart_cache_node()
	if cache == null:
		return true
	return bool(cache.call("needs_runtime_refresh", scope, values))


func _smart_cache_mark_runtime_refreshed(scope: String, values: Variant) -> void:
	var cache := _get_smart_cache_node()
	if cache != null:
		cache.call("mark_runtime_refreshed", scope, values)


func _load_feature_scene(scene_path: String, feature_name: String) -> PackedScene:
	var cache := _get_smart_cache_node()
	var scene_resource: Resource = cache.call("load_packed_scene", scene_path) if cache != null else ResourceLoader.load(scene_path)
	if not (scene_resource is PackedScene):
		push_error("[DigitalWorld] Failed to load %s from %s." % [feature_name, scene_path])
		return null
	return scene_resource as PackedScene


func _generated_scene_cache_key(scope: String) -> String:
	var identity := ""
	if is_instance_valid(api_client):
		identity = str(api_client.career_id)
		if identity.is_empty():
			identity = str(api_client.user_id)
	if identity.is_empty():
		identity = str(career.get("career_id", career.get("company_name", "offline-career")))
	return "career.%s.%s" % [identity, scope]


func _restore_cached_scene_node_references(generated_root: Node) -> void:
	var cache := _get_smart_cache_node()
	if cache != null and is_instance_valid(generated_root):
		cache.call("restore_generated_scene_node_references", generated_root)


func _load_generated_scene_snapshot(scope: String, values: Dictionary, cache_version: int) -> PackedScene:
	var cache := _get_smart_cache_node()
	if cache == null:
		return null
	return cache.call(
		"load_generated_scene_snapshot",
		_generated_scene_cache_key(scope),
		values,
		cache_version,
		true
	) as PackedScene

func _save_generated_scene_snapshot(scope: String, generated_root: Node, values: Dictionary, cache_version: int) -> bool:
	var cache := _get_smart_cache_node()
	if cache == null or not is_instance_valid(generated_root):
		return false
	if generated_root.get("persistent_cache_snapshot") == null:
		push_warning("[DigitalWorld] %s does not expose a persistent snapshot marker." % scope)
		return false
	generated_root.set("persistent_cache_snapshot", true)
	var saved := bool(cache.call(
		"save_generated_scene_snapshot",
		_generated_scene_cache_key(scope),
		generated_root,
		values,
		cache_version
	))
	if not saved:
		generated_root.set("persistent_cache_snapshot", false)
	return saved


func _phone_worksite_snapshot_values() -> Dictionary:
	return {
		"schema": PHONE_WORKSITE_SNAPSHOT_VERSION,
		"layout": "phone-creation-worksite-v1"
	}

func _processor_worksite_snapshot_values() -> Dictionary:
	return {
		"schema": PROCESSOR_WORKSITE_SNAPSHOT_VERSION,
		"layout": "processor-creation-worksite-v1"
	}

func _camera_worksite_snapshot_values() -> Dictionary:
	return {
		"schema": CAMERA_WORKSITE_SNAPSHOT_VERSION,
		"layout": "camera-creation-worksite-v1"
	}

func _os_worksite_snapshot_values() -> Dictionary:
	return {
		"schema": OS_WORKSITE_SNAPSHOT_VERSION,
		"layout": "os-creation-worksite-v1"
	}

func _staff_screen_snapshot_values() -> Dictionary:
	var viewport_size := get_viewport().get_visible_rect().size
	return {
		"schema": STAFF_SCREEN_SNAPSHOT_VERSION,
		"layout": "staff-market-management-v1",
		"compact_layout": viewport_size.x < 900.0
	}

func _staff_market_refresh_values() -> Dictionary:
	var employees: Array = career.get("staff_employees", [])
	return {
		"candidates": career.get("staff_candidates", []),
		"employee_count": employees.size(),
		"capacity": -1,
		"company_name": str(career.get("company_name", "YOUR COMPANY")),
		"balance": float(career.get("balance", 0.0))
	}

func _staff_management_refresh_values() -> Dictionary:
	return {
		"employees": career.get("staff_employees", []),
		"company_name": str(career.get("company_name", "YOUR COMPANY")),
		"balance": float(career.get("balance", 0.0))
}


func _campus_snapshot_values() -> Dictionary:
	# This signature describes generated structure only. Career values such as
	# land ownership, upgrades, construction schedules and dates are live state:
	# they must be reconciled onto the cached world, never force the 3D world to
	# be regenerated merely because those values changed.
	return {
		"schema": CAMPUS_SNAPSHOT_VERSION,
		"layout": "campus-32-parcel-world-v2",
		"dimensions": Vector2(800.0, 600.0),
		"land_parcel_count": 32
	}


func _save_company_campus_snapshot() -> bool:
	if not is_instance_valid(company_campus):
		return false
	if not bool(company_campus.get_meta("campus_generation_complete", false)):
		return false
	var saved := _save_generated_scene_snapshot(
		"company-campus",
		company_campus,
		_campus_snapshot_values(),
		CAMPUS_SNAPSHOT_VERSION
	)
	if saved:
		_campus_snapshot_hit = true
	return saved

func _get_research_manager_script():
	if _research_manager_script == null:
		var cache := _get_smart_cache_node()
		_research_manager_script = cache.call("load_resource", RESEARCH_MANAGER_SCRIPT_PATH) if cache != null else ResourceLoader.load(RESEARCH_MANAGER_SCRIPT_PATH)
	return _research_manager_script


func _get_gate_asset_library_script():
	if _gate_asset_library_script == null:
		var cache := _get_smart_cache_node()
		_gate_asset_library_script = cache.call("load_resource", GATE_ASSET_LIBRARY_SCRIPT_PATH) if cache != null else ResourceLoader.load(GATE_ASSET_LIBRARY_SCRIPT_PATH)
	return _gate_asset_library_script


func _get_ground_surface_library_script():
	if _ground_surface_library_script == null:
		var cache := _get_smart_cache_node()
		_ground_surface_library_script = cache.call("load_resource", GROUND_SURFACE_LIBRARY_SCRIPT_PATH) if cache != null else ResourceLoader.load(GROUND_SURFACE_LIBRARY_SCRIPT_PATH)
	return _ground_surface_library_script


func _ensure_confirm_modal() -> CanvasLayer:
	if is_instance_valid(confirm_modal):
		return confirm_modal
	if _confirm_modal_script == null:
		var cache := _get_smart_cache_node()
		_confirm_modal_script = (cache.call("load_resource", CONFIRM_MODAL_SCRIPT_PATH) if cache != null else ResourceLoader.load(CONFIRM_MODAL_SCRIPT_PATH)) as Script
	if _confirm_modal_script == null:
		push_error("[DigitalWorld] The shared confirmation modal script could not be loaded.")
		return null
	confirm_modal = _confirm_modal_script.new() as CanvasLayer
	if not is_instance_valid(confirm_modal):
		push_error("[DigitalWorld] The shared confirmation modal could not be created.")
		return null
	confirm_modal.name = "DigitalWorld_Confirm_Modal"
	add_child(confirm_modal)
	return confirm_modal



func _remove_legacy_local_career() -> void:
	if not FileAccess.file_exists(LEGACY_LOCAL_CAREER_PATH):
		return
	var remove_error := DirAccess.remove_absolute(ProjectSettings.globalize_path(LEGACY_LOCAL_CAREER_PATH))
	if remove_error != OK:
		push_warning("The retired local career save could not be removed from this device.")


func _on_cloud_save_failed(message: String) -> void:
	push_error("[DigitalWorld] Cloud career save failed: " + message)
	_show_notice("CLOUD SAVE FAILED", "Your latest company changes could not be confirmed by the server. Check your internet connection before continuing. " + message)


func _process(delta: float) -> void:
	if career.is_empty() or str(career.get("company_name", "")).is_empty() or game_clock_paused:
		return
	# Keep the in-game clock and monthly staff refresh running on all company screens,
	# including while the player is browsing products, research, or other HQ features.
	if current_screen not in ["company_campus", "project_development", "create", "research", "research_allocation", "camera_research_allocation", "staffs", "staff_market", "staff_management", "phone_creation_worksite", "processor_creation_worksite", "camera_creation_worksite", "os_creation_worksite"]:
		return
	var previous_day := floori(game_date_unix / 86400.0)
	var previous_month := _get_game_month_key(game_date_unix)
	# One complete in-game day passes every three real-world seconds.
	var game_time_delta := delta * 28800.0
	game_date_unix += game_time_delta
	research_update_elapsed_seconds += delta
	var completed_rd_projects: Array[String] = []
	if research_update_elapsed_seconds >= 0.25:
		var research_game_time_delta := research_update_elapsed_seconds * 28800.0
		research_update_elapsed_seconds = 0.0
		completed_rd_projects = _get_research_manager_script().advance_projects(career, research_game_time_delta, game_date_unix)
	if not completed_rd_projects.is_empty():
		_save_career()
		for completed_id in completed_rd_projects:
			for project_value in career.get("research_projects", []):
				if not (project_value is Dictionary) or str(project_value.get("id", "")) != completed_id:
					continue
				var completed_project: Dictionary = project_value
				var component_name := str(completed_project.get("component", "Research"))
				if str(completed_project.get("status", "")) == _get_research_manager_script().STATUS_AWAITING_VALIDATION:
					_show_notice("RESEARCH READY FOR VALIDATION", "%s completed its R&D work and is ready for technical validation." % component_name)
				else:
					_show_notice("RESEARCH UNSUCCESSFUL", "%s research did not produce a successful result." % component_name)
				break
		if is_instance_valid(phone_creation_worksite):
			phone_creation_worksite.call("set_screen_width_research_level", int(career.get("research_component_levels", {}).get("Screen Width", 0)))
			phone_creation_worksite.call("set_screen_height_research_level", int(career.get("research_component_levels", {}).get("Screen Height", 0)))
			phone_creation_worksite.call("set_curved_screen_horizontal_research_level", int(career.get("research_component_levels", {}).get("Curved Screen Horizontal", 0)))
			phone_creation_worksite.call("set_curved_screen_vertical_research_level", int(career.get("research_component_levels", {}).get("Curved Screen Vertical", 0)))
			phone_creation_worksite.call("set_curved_screen_both_research_level", int(career.get("research_component_levels", {}).get("Curved Screen Both", 0)))
			phone_creation_worksite.call("set_refresh_rate_research_level", int(career.get("research_component_levels", {}).get("Refresh Rate", 0)))
			phone_creation_worksite.call("set_memory_clock_research_level", int(career.get("research_component_levels", {}).get("Memory Clock", 0)))
			phone_creation_worksite.call("set_screen_technology_research_level", int(career.get("research_component_levels", {}).get("Screen Technology", 0)))
			phone_creation_worksite.call("set_front_camera_research_level", int(career.get("research_component_levels", {}).get("Front Camera", 0)))
			phone_creation_worksite.call("set_front_camera_mp_research_level", int(career.get("research_component_levels", {}).get("Front Camera MP", 0)))
			phone_creation_worksite.call("set_ram_technology_research_level", int(career.get("research_component_levels", {}).get("RAM Technology", 0)))
			phone_creation_worksite.call("set_ram_capacity_research_level", int(career.get("research_component_levels", {}).get("RAM", 0)))
			phone_creation_worksite.call("set_internal_storage_research_level", int(career.get("research_component_levels", {}).get("Internal Storage", 0)))
			phone_creation_worksite.call("set_phone_sensor_research_levels", career.get("research_component_levels", {}))
			phone_creation_worksite.call("set_side_button_research_levels", career.get("research_component_levels", {}))
			phone_creation_worksite.call("set_power_volume_button_research_levels", career.get("research_component_levels", {}))
			phone_creation_worksite.call("set_smartwatch_research_level", int(career.get("research_component_levels", {}).get("Smartwatch", 0)))
			phone_creation_worksite.call("set_wireless_earbuds_research_level", int(career.get("research_component_levels", {}).get("Wireless Earbuds", 0)))
			phone_creation_worksite.call("set_charger_research_level", int(career.get("research_component_levels", {}).get("Charger", 0)))
			phone_creation_worksite.call("set_box_package_research_level", int(career.get("research_component_levels", {}).get("Box Package", 0)))
		if is_instance_valid(research_allocation_dashboard):
			research_allocation_dashboard.call("configure", _get_research_dashboard_data(), confirm_modal)
	_advance_fence_upgrade_schedule()
	_advance_owned_plot_gate_schedule()
	_advance_ground_upgrade_schedule()
	if is_instance_valid(company_campus):
		company_campus.call("update_fence_construction_clock", game_date_unix)
		company_campus.call("update_owned_plot_gate_clock", game_date_unix)
		company_campus.call("update_ground_construction_clock", game_date_unix)
	building_construction_update_elapsed_seconds += delta
	if building_construction_update_elapsed_seconds >= 0.25:
		building_construction_update_elapsed_seconds = 0.0
		_advance_building_construction_schedule()
	var current_day := floori(game_date_unix / 86400.0)
	var current_month := _get_game_month_key(game_date_unix)
	if current_month != previous_month:
		_process_pending_monthly_expenses()
		_process_staff_market_refresh(current_month)
	if current_day != previous_day:
		_save_career()
		last_saved_game_day = current_day
		if is_instance_valid(research_allocation_dashboard):
			research_allocation_dashboard.call("update_live_progress", career.get("research_projects", []), float(career.get("balance", 0.0)), career.get("staff_employees", []), game_date_unix)
	_update_home_status_bar()


func _get_game_month_key(timestamp: float) -> String:
	var date := Time.get_datetime_dict_from_unix_time(int(timestamp))
	return "%04d-%02d" % [date.year, date.month]


func _process_pending_monthly_expenses() -> void:
	var month_key := _get_game_month_key(game_date_unix)
	if month_key != str(career.get("last_payroll_billed_month", month_key)):
		_process_monthly_staff_payroll(month_key)


func _notification(what: int) -> void:
	# Persist simulation state when the app is backgrounded or closed.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if not career.is_empty():
			_save_career()
		_save_company_campus_snapshot()
	# Android can restore system bars after app switching; re-enter immersive mode
	# when the game resumes instead of allowing a reduced-height window to persist.
	if what == NOTIFICATION_APPLICATION_RESUMED and OS.has_feature("android"):
		call_deferred("_apply_android_fullscreen")


func _apply_android_fullscreen() -> void:
	if OS.has_feature("android"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func _finish_authenticated_startup(keep_detection_modal: bool = false) -> void:
	account_connection_online = true
	if not keep_detection_modal:
		_set_account_detection_state("authenticated")
	var response: Dictionary = await api_client.load_career()
	if not bool(response.get("ok", false)):
		career = {}
		pending_authenticated_action = ""
		if current_screen != "menu":
			_show_menu()
		if keep_detection_modal:
			_set_account_detection_state("career_unavailable")
		else:
			_show_notice("CLOUD CAREER UNAVAILABLE", "Your account is signed in, but its company data could not be loaded. " + str(response.get("error", "")))
		return
	if bool(response.get("from_cache", false)):
		account_connection_online = false
		_set_account_detection_state("offline_authenticated")
	_hydrate_career_from_response(response)
	if current_screen != "menu":
		_show_menu()
	if not keep_detection_modal:
		_resume_pending_authenticated_action()


func _restore_offline_cached_career() -> bool:
	if not api_client.restore_offline_identity():
		return false
	var cached_response: Dictionary = api_client.load_cached_career_snapshot()
	if not bool(cached_response.get("ok", false)):
		return false
	_hydrate_career_from_response(cached_response)
	return not career.is_empty()


func _hydrate_career_from_response(response: Dictionary) -> void:
	var wrapper: Dictionary = response.get("data", {})
	var rows: Variant = wrapper.get("data", [])
	career = {}
	if rows is Array and not rows.is_empty() and rows[0] is Dictionary:
		var row: Dictionary = rows[0]
		var saved_value: Variant = row.get("career_data", {})
		if saved_value is Dictionary:
			career = saved_value.duplicate(true)
			career["full_name"] = str(row.get("founder_name", career.get("full_name", "")))
			career["company_name"] = str(row.get("company_name", career.get("company_name", "")))
			career["logo_id"] = int(row.get("insignia_id", career.get("logo_id", 1)))
			career["career_id"] = str(row.get("id", ""))
			_normalize_land_parcel_state()
			_normalize_phone_identity()
			_get_research_manager_script().ensure_state(career)
			game_date_unix = float(career.get("game_date_unix", GAME_START_DATE_UNIX))
			game_clock_paused = bool(career.get("game_clock_paused", false))
			last_saved_game_day = floori(game_date_unix / 86400.0)
			if not str(career.get("company_name", "")).is_empty():
				_ensure_staff_data()


func _resume_pending_authenticated_action() -> void:
	var action := pending_authenticated_action
	pending_authenticated_action = ""
	match action:
		"new_game":
			_start_new_game()
		"continue":
			_load_game_pressed()


func _cancel_pending_authenticated_action() -> void:
	pending_authenticated_action = ""


func _normalize_land_parcel_state() -> void:
	var saved_parcels: Variant = career.get("land_parcels", [])
	var saved_by_id: Dictionary = {}
	if saved_parcels is Array:
		for saved_value in saved_parcels:
			if saved_value is Dictionary:
				var saved_parcel: Dictionary = saved_value
				var saved_id := str(saved_parcel.get("id", ""))
				if saved_id.begins_with("LAND-"):
					saved_by_id[saved_id] = saved_parcel.duplicate(true)

	var has_32_plot_schema := false
	for saved_id in saved_by_id.keys():
		if int(str(saved_id).get_slice("-", 1)) > 16:
			has_32_plot_schema = true
			break

	var parcels_by_id: Dictionary = {}
	if has_32_plot_schema:
		parcels_by_id = saved_by_id.duplicate(true)
	else:
		for old_number in range(1, 17):
			var old_value: Variant = saved_by_id.get("LAND-%02d" % old_number, {})
			var old_parcel: Dictionary = old_value.duplicate(true) if old_value is Dictionary else {}
			for child_number in [old_number * 2 - 1, old_number * 2]:
				var child_id := "LAND-%02d" % child_number
				var child_parcel: Dictionary = old_parcel.duplicate(true)
				child_parcel["id"] = child_id
				child_parcel["section_index"] = child_number - 1
				parcels_by_id[child_id] = child_parcel

		var old_active_id := str(career.get("active_land_parcel_id", "LAND-01"))
		var old_active_number := clampi(int(old_active_id.get_slice("-", 1)), 1, 16)
		career["active_land_parcel_id"] = "LAND-%02d" % (old_active_number * 2 - 1)

		var old_fence_index := int(career.get("fence_section_index", 0))
		career["fence_section_index"] = clampi(old_fence_index * 2, 0, 31)
		var pending_fence_value: Variant = career.get("pending_fence_upgrade", {})
		if pending_fence_value is Dictionary and not pending_fence_value.is_empty():
			var pending_fence: Dictionary = pending_fence_value.duplicate(true)
			pending_fence["section_index"] = clampi(int(pending_fence.get("section_index", old_fence_index)) * 2, 0, 31)
			career["pending_fence_upgrade"] = pending_fence

		var old_gate_value: Variant = career.get("owned_plot_gates", {})
		if old_gate_value is Dictionary:
			var old_gate_map: Dictionary = old_gate_value
			var migrated_gate_map: Dictionary = {}
			for old_key in old_gate_map.keys():
				var old_number := clampi(int(str(old_key).get_slice("-", 1)), 1, 16)
				migrated_gate_map["LAND-%02d" % (old_number * 2 - 1)] = old_gate_map[old_key]
				migrated_gate_map["LAND-%02d" % (old_number * 2)] = old_gate_map[old_key]
			career["owned_plot_gates"] = migrated_gate_map

		var pending_owned_value: Variant = career.get("pending_owned_plot_gate", {})
		if pending_owned_value is Dictionary and not pending_owned_value.is_empty():
			var pending_owned: Dictionary = pending_owned_value.duplicate(true)
			var old_plot_id := str(pending_owned.get("plot_id", "LAND-01"))
			var old_number := clampi(int(old_plot_id.get_slice("-", 1)), 1, 16)
			var migrated_plot_id := "LAND-%02d" % (old_number * 2 - 1)
			pending_owned["plot_id"] = migrated_plot_id
			pending_owned["entrance_count"] = OwnedPlotGateConstructionManagerScript.get_plot_entrance_count(migrated_plot_id)
			career["pending_owned_plot_gate"] = pending_owned

		var pending_ground_value: Variant = career.get("pending_ground_upgrade", {})
		if pending_ground_value is Dictionary and not pending_ground_value.is_empty():
			var pending_ground: Dictionary = pending_ground_value.duplicate(true)
			var old_ground_id := str(pending_ground.get("plot_id", ""))
			if old_ground_id.begins_with("LAND-"):
				var old_ground_number := clampi(int(old_ground_id.get_slice("-", 1)), 1, 16)
				pending_ground["plot_id"] = "LAND-%02d" % (old_ground_number * 2 - 1)
				career["pending_ground_upgrade"] = pending_ground

	var normalized_parcels: Array[Dictionary] = []
	for section_index in range(32):
		var parcel_id := "LAND-%02d" % (section_index + 1)
		var parcel_value: Variant = parcels_by_id.get(parcel_id, {})
		var parcel: Dictionary = parcel_value.duplicate(true) if parcel_value is Dictionary else {}
		var is_starter := section_index == 0
		var default_tenure := "starter_access" if is_starter else "not_acquired"
		var tenure_status := str(parcel.get("tenure_status", default_tenure))
		var access_granted := bool(parcel.get("access_granted", is_starter))
		if tenure_status in ["starter_access", "owned", "rented"]:
			access_granted = true
		if not parcels_by_id.has(parcel_id):
			access_granted = is_starter
			tenure_status = default_tenure
		var ground_type := str(parcel.get("ground_type", "natural_grass"))
		if not _get_ground_surface_library_script().is_valid_ground(ground_type):
			ground_type = "natural_grass"
		parcel["ground_type"] = ground_type
		parcel["id"] = parcel_id
		parcel["section_index"] = section_index
		parcel["access_granted"] = access_granted
		parcel["access_status"] = "accessible" if access_granted else "locked"
		parcel["tenure_status"] = tenure_status if access_granted else "not_acquired"
		normalized_parcels.append(parcel)

	var first_accessible_id := ""
	for parcel in normalized_parcels:
		if bool(parcel.get("access_granted", false)):
			first_accessible_id = str(parcel.get("id", ""))
			break
	if first_accessible_id.is_empty():
		normalized_parcels[0]["access_granted"] = true
		normalized_parcels[0]["access_status"] = "accessible"
		normalized_parcels[0]["tenure_status"] = "starter_access"
		first_accessible_id = "LAND-01"

	var active_id := str(career.get("active_land_parcel_id", "LAND-01"))
	var active_is_accessible := false
	for parcel in normalized_parcels:
		if str(parcel.get("id", "")) == active_id and bool(parcel.get("access_granted", false)):
			active_is_accessible = true
			break
	career["land_parcels"] = normalized_parcels
	career["active_land_parcel_id"] = active_id if active_is_accessible else first_accessible_id
	if not (career.get("pending_ground_upgrade", {}) is Dictionary):
		career["pending_ground_upgrade"] = {}
	career.erase("owned_security_buildings")
	career.erase("pending_security_building")

func set_land_parcel_access(parcel_id: String, access_granted: bool, tenure_status: String = "owned") -> bool:
	# Central write path for future purchase/rental systems. Save the updated
	# career state first, then apply the matching physical gate state in-world.
	_normalize_land_parcel_state()
	if not access_granted and str(career.get("active_land_parcel_id", "LAND-01")) == parcel_id:
		return false

	var parcels: Array = career.get("land_parcels", [])
	var parcel_index := -1
	for index in range(parcels.size()):
		if str(parcels[index].get("id", "")) == parcel_id:
			parcel_index = index
			break
	if parcel_index < 0:
		return false

	var previous_parcels: Array = parcels.duplicate(true)
	var updated_parcel: Dictionary = parcels[parcel_index].duplicate(true)
	updated_parcel["access_granted"] = access_granted
	updated_parcel["access_status"] = "accessible" if access_granted else "locked"
	updated_parcel["tenure_status"] = tenure_status if access_granted else "not_acquired"
	parcels[parcel_index] = updated_parcel
	career["land_parcels"] = parcels

	if not _save_career():
		career["land_parcels"] = previous_parcels
		return false

	if is_instance_valid(company_campus):
		var campus_updated: bool = bool(company_campus.call("set_land_parcel_access", parcel_id, access_granted, tenure_status))
		if not campus_updated:
			career["land_parcels"] = previous_parcels
			_save_career()
			return false
	return true


func _normalize_phone_identity() -> void:
	var phone_name_value: Variant = career.get("phone_name", "")
	var phone_model_value: Variant = career.get("phone_model", "")
	var phone_name: String = "" if phone_name_value == null else str(phone_name_value).strip_edges()
	var phone_model: String = "" if phone_model_value == null else str(phone_model_value).strip_edges()
	career["phone_name"] = phone_name if not phone_name.is_empty() else "DigitalWorld Phone"
	career["phone_model"] = phone_model if not phone_model.is_empty() else "DW-01"


func _save_career() -> bool:
	if career.is_empty() or not api_client.is_authenticated() or api_client.career_id.is_empty():
		return false
	_normalize_land_parcel_state()
	_normalize_phone_identity()
	career["game_date_unix"] = game_date_unix
	career["game_clock_paused"] = game_clock_paused
	career["last_opened_at"] = Time.get_datetime_string_from_system(true)
	return api_client.queue_career_save(career)


func _clear_world() -> void:
	if is_instance_valid(landing_world):
		landing_world.queue_free()
	landing_world = null
	if is_instance_valid(human_factory):
		human_factory.queue_free()
	human_factory = null
	if is_instance_valid(world_globe):
		world_globe.queue_free()
	world_globe = null
	# The generated campus snapshot is already on disk. Release only the live
	# Node tree for Android memory; the next Continue restores the packed copy and
	# reconciles current career state without repacking or regenerating the world.
	if is_instance_valid(company_campus):
		company_campus.queue_free()
	company_campus = null
	if is_instance_valid(project_dashboard):
		project_dashboard.queue_free()
	project_dashboard = null
	# Keep the prepared Staff workspaces, but suspend their processing off-screen.
	if is_instance_valid(staff_ui_layer):
		staff_ui_layer.hide()
		staff_ui_layer.process_mode = Node.PROCESS_MODE_DISABLED
		if is_instance_valid(staff_market_screen):
			staff_market_screen.hide()
		if is_instance_valid(staff_management_screen):
			staff_management_screen.hide()
	staff_screen = null

func _new_screen() -> Control:
	# Screens are transparent over the active 3D world. Non-3D pages naturally
	# fall back to the obsidian clear colour configured in project.godot.
	if is_instance_valid(ui_layer):
		ui_layer.hide()
		if ui_layer != create_ui_layer:
			ui_layer.queue_free()
	ui_layer = CanvasLayer.new()
	ui_layer.name = "Native_Godot_Interface"
	ui_layer.layer = 20
	add_child(ui_layer)
	ui_root = Control.new()
	ui_root.name = "ScreenRoot"
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_PASS
	ui_layer.add_child(ui_root)
	return ui_root


func _show_menu() -> void:
	current_screen = "menu"
	landing_menu_buttons.clear()
	_clear_world()

	# The curtains, camera, buildings and atmospheric motion are all real 3D.
	landing_world = LandingCampusScene.instantiate() as Node3D
	landing_world.name = "Landing_Corporate_World"
	add_child(landing_world)

	var root := _new_screen()
	var veil := ColorRect.new()
	veil.name = "Landing_Obsidian_Veil"
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.006, 0.008, 0.012, 0.22)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(veil)

	var layout := HBoxContainer.new()
	layout.name = "Landing_Layout"
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation", 0)
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(layout)

	var viewport_size := get_viewport().get_visible_rect().size
	var compact := viewport_size.x < 900.0 or viewport_size.y < 520.0
	var showcase := Control.new()
	showcase.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	showcase.size_flags_stretch_ratio = 1.25
	showcase.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(showcase)

	var welcome := VBoxContainer.new()
	welcome.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	welcome.position = Vector2(34.0 if compact else 58.0, 26.0 if compact else 30.0)
	welcome.custom_minimum_size = Vector2(300.0 if compact else 430.0, 160.0)
	welcome.add_theme_constant_override("separation", 10)
	welcome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	showcase.add_child(welcome)

	var eyebrow := _label("DIGITAL WORLD MOBILES", 9 if compact else 11, Color("#D2A15C"))
	eyebrow.name = "Landing_Eyebrow"
	welcome.add_child(eyebrow)

	# The headline is split into two independently revealed lines.
	var title_line_one := _label("BUILD YOUR", 25 if compact else 37, Color("#f4f6fa"))
	title_line_one.name = "Landing_Hero_Line_One"
	title_line_one.autowrap_mode = TextServer.AUTOWRAP_OFF
	_apply_menu_3d_label(title_line_one, 1)
	welcome.add_child(title_line_one)
	var title_line_two := _label("TECHNOLOGY EMPIRE.", 25 if compact else 37, Color("#f4f6fa"))
	title_line_two.name = "Landing_Hero_Line_Two"
	title_line_two.autowrap_mode = TextServer.AUTOWRAP_OFF
	_apply_menu_3d_label(title_line_two, 1)
	welcome.add_child(title_line_two)

	var caption_line_one := _label("Design the devices. Build your company.", 12 if compact else 15, Color("#D6D0C5"))
	caption_line_one.name = "Landing_Caption_Line_One"
	welcome.add_child(caption_line_one)
	var caption_line_two := _label("Lead the next generation of mobile technology.", 12 if compact else 15, Color("#D6D0C5"))
	caption_line_two.name = "Landing_Caption_Line_Two"
	welcome.add_child(caption_line_two)

	var command_area := CenterContainer.new()
	command_area.name = "Landing_Command_Area"
	# The menu card is static UI, not part of the landing cinematic.
	command_area.modulate.a = 1.0
	command_area.size_flags_horizontal = Control.SIZE_SHRINK_END
	command_area.custom_minimum_size.x = 292.0 if compact else 370.0
	command_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(command_area)

	var command_panel := PanelContainer.new()
	command_panel.name = "Landing_Glass_Command_Panel"
	command_panel.custom_minimum_size = Vector2(270.0 if compact else 330.0, 0.0)
	command_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.035, 0.038, 0.040, 0.94)
	panel_style.border_color = Color("#C58A3A")
	panel_style.border_color.a = 0.84
	panel_style.set_border_width_all(1)
	panel_style.border_width_top = 2
	panel_style.set_corner_radius_all(18)
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.76)
	panel_style.shadow_size = 28
	panel_style.shadow_offset = Vector2(0, 9)
	panel_style.anti_aliasing = true
	panel_style.content_margin_left = 20 if compact else 25
	panel_style.content_margin_right = 20 if compact else 25
	panel_style.content_margin_top = 21 if compact else 27
	panel_style.content_margin_bottom = 20 if compact else 25
	command_panel.add_theme_stylebox_override("panel", panel_style)
	command_area.add_child(command_panel)
	command_panel.scale = Vector2.ONE

	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 11 if compact else 14)
	command_panel.add_child(menu)
	var menu_heading := _label("DIGITAL WORLD MOBILES", 9 if compact else 10, Color("#D2A15C"), HORIZONTAL_ALIGNMENT_CENTER)
	menu.add_child(menu_heading)
	var menu_title := _label("YOUR COMPANY STARTS HERE", 16 if compact else 19, Color("#f4f6fa"), HORIZONTAL_ALIGNMENT_CENTER)
	menu.add_child(menu_title)
	var menu_rule := ColorRect.new()
	menu_rule.custom_minimum_size = Vector2(0, 1)
	menu_rule.color = Color(0.72, 0.49, 0.20, 0.82)
	menu.add_child(menu_rule)

	var new_game := _add_action_button(menu, "NEW GAME", true, _start_new_game)
	new_game.set_meta("requires_account", true)
	var continue_game := _add_action_button(menu, "CONTINUE", false, _load_game_pressed)
	continue_game.set_meta("requires_account", true)
	var human_factory_button := _add_action_button(menu, "HUMAN FACTORY", false, _open_human_factory)
	human_factory_button.name = "LandingHumanFactoryButton"
	human_factory_button.set_meta("requires_account", false)
	var account := _add_action_button(menu, "ACCOUNT", false, _show_account_screen)
	account.set_meta("requires_account", false)
	var settings := _add_action_button(menu, "SETTINGS", false, _show_settings)
	settings.set_meta("requires_account", false)
	var exit_game := _add_action_button(menu, "EXIT", false, _confirm_exit)
	exit_game.set_meta("requires_account", false)
	landing_menu_buttons = [new_game, continue_game, human_factory_button, account, settings, exit_game]
	for button in landing_menu_buttons:
		button.custom_minimum_size = Vector2(0, 42 if compact else 54)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = true
		_style_landing_command_button(button, button == new_game)

	var footer_rule := ColorRect.new()
	footer_rule.custom_minimum_size = Vector2(0, 1)
	footer_rule.color = Color(0.72, 0.49, 0.20, 0.38)
	menu.add_child(footer_rule)
	var footer := _label("POWERED BY KINGSHALL", 8 if compact else 9, Color("#A19A8F"), HORIZONTAL_ALIGNMENT_CENTER)
	menu.add_child(footer)

	_build_account_detection_ui(root, compact)
	# Menu interaction is independent of the promotional text/cinematic reveal.
	_update_landing_button_states()
	landing_world.connect("cinematic_reveal_finished", _animate_landing_menu.bind(root, welcome, command_area, command_panel))


func _suspend_company_campus_for_phone_app() -> void:
	if not is_instance_valid(company_campus):
		return
	campus_phone_return_active = true
	company_campus.process_mode = Node.PROCESS_MODE_DISABLED
	company_campus.hide()
	company_campus.call("set_career_home_overlay_visible", false)
	for layer in [ui_layer, create_ui_layer, staff_ui_layer]:
		if is_instance_valid(layer):
			layer.hide()


func _resume_company_campus_after_phone_app() -> bool:
	if not campus_phone_return_active or not is_instance_valid(company_campus):
		return false
	campus_phone_return_active = false
	staff_gateway_active = false
	if is_instance_valid(ui_layer) and ui_layer != create_ui_layer:
		ui_layer.hide()
		ui_layer.queue_free()
	ui_layer = null
	ui_root = null
	if is_instance_valid(create_ui_layer):
		create_ui_layer.hide()
	if is_instance_valid(staff_ui_layer):
		staff_ui_layer.hide()
	_close_staff_overlay()
	company_campus.process_mode = Node.PROCESS_MODE_INHERIT
	company_campus.show()
	company_campus.call("set_career_home_overlay_visible", true)
	current_screen = "company_campus"
	_update_home_status_bar()
	return true


func _show_home_scene() -> void:
	if is_instance_valid(company_campus):
		if _resume_company_campus_after_phone_app():
			return
		company_campus.process_mode = Node.PROCESS_MODE_INHERIT
		company_campus.show()
		company_campus.call("set_career_home_overlay_visible", true)
		current_screen = "company_campus"
		return

	current_screen = "company_campus"
	_clear_world()
	await get_tree().process_frame
	await _refresh_staff_market_on_startup_batched()

	# Restore the prepared workspaces from their device snapshots. Their
	# immutable layout is never rebuilt for a normal career-data update.
	_prepare_phone_creation_worksite()
	var phone_refresh: Dictionary = await _apply_phone_startup_settings_batched()
	var phone_progress_callback := Callable(self, "_update_phone_startup_loading")
	if not phone_creation_worksite.is_connected("startup_progress", phone_progress_callback):
		phone_creation_worksite.connect("startup_progress", phone_progress_callback)
	if not bool(phone_creation_worksite.get("startup_setup_complete")):
		await phone_creation_worksite.call("prepare_for_initial_load")
	if bool(phone_creation_worksite.get("startup_setup_complete")) and (not _phone_worksite_snapshot_hit or bool(phone_refresh.get("changed", false))):
		if _save_generated_scene_snapshot("phone-worksite", phone_creation_worksite, _phone_worksite_snapshot_values(), PHONE_WORKSITE_SNAPSHOT_VERSION):
			_phone_worksite_snapshot_hit = true
			_mark_worksite_settings_refreshed(phone_refresh)

	_prepare_processor_creation_worksite()
	var processor_refresh: Dictionary = await _apply_processor_startup_settings_batched()
	var processor_progress_callback := Callable(self, "_update_processor_startup_loading")
	if not processor_creation_worksite.is_connected("startup_progress", processor_progress_callback):
		processor_creation_worksite.connect("startup_progress", processor_progress_callback)
	if not bool(processor_creation_worksite.get("startup_setup_complete")):
		await processor_creation_worksite.call("prepare_for_initial_load")
	if bool(processor_creation_worksite.get("startup_setup_complete")) and (not _processor_worksite_snapshot_hit or bool(processor_refresh.get("changed", false))):
		if _save_generated_scene_snapshot("processor-worksite", processor_creation_worksite, _processor_worksite_snapshot_values(), PROCESSOR_WORKSITE_SNAPSHOT_VERSION):
			_processor_worksite_snapshot_hit = true
			_mark_worksite_settings_refreshed(processor_refresh)

	_prepare_camera_creation_worksite()
	var camera_refresh: Dictionary = await _apply_camera_startup_settings_batched()
	var camera_progress_callback := Callable(self, "_update_camera_startup_loading")
	if not camera_creation_worksite.is_connected("startup_progress", camera_progress_callback):
		camera_creation_worksite.connect("startup_progress", camera_progress_callback)
	if not bool(camera_creation_worksite.get("startup_setup_complete")):
		await camera_creation_worksite.call("prepare_for_initial_load")
	if bool(camera_creation_worksite.get("startup_setup_complete")) and (not _camera_worksite_snapshot_hit or bool(camera_refresh.get("changed", false))):
		if _save_generated_scene_snapshot("camera-worksite", camera_creation_worksite, _camera_worksite_snapshot_values(), CAMERA_WORKSITE_SNAPSHOT_VERSION):
			_camera_worksite_snapshot_hit = true
			_mark_worksite_settings_refreshed(camera_refresh)

	await _prepare_staff_scenes_batched()

	var campus_values := _campus_snapshot_values()
	var campus_scene := _load_generated_scene_snapshot("company-campus", campus_values, CAMPUS_SNAPSHOT_VERSION)
	_campus_snapshot_hit = campus_scene != null
	if campus_scene == null:
		campus_scene = _load_feature_scene(COMPANY_CAMPUS_SCENE_PATH, "Company Campus")
	if campus_scene == null:
		_show_notice("CAMPUS GENERATION FAILED", "The company campus could not be loaded. Please restart the game.")
		return
	var campus := campus_scene.instantiate() as Node3D
	if not is_instance_valid(campus):
		_campus_snapshot_hit = false
		push_error("The company campus scene could not be generated.")
		_show_notice("CAMPUS GENERATION FAILED", "The company campus could not be created. Please restart the game.")
		return
	campus.name = "Company_Campus_World"
	campus.call(
		"configure_career_hud",
		str(career.get("company_name", "YOUR COMPANY")),
		_company_logo_texture(clampi(int(career.get("logo_id", 1)), 1, 50)),
		_format_balance(float(career.get("balance", 10000000.0))),
		_format_game_date(game_date_unix),
		game_clock_paused
	)
	campus.call("configure_land_parcels", career.get("land_parcels", []), str(career.get("active_land_parcel_id", "LAND-01")))
	campus.call("configure_fence_upgrade_state", int(career.get("fence_level", 1)), career.get("pending_fence_upgrade", {}), game_date_unix, int(career.get("fence_section_index", 0)))
	campus.call("configure_owned_plot_gate_state", career.get("owned_plot_gates", {}), career.get("pending_owned_plot_gate", {}), game_date_unix)
	campus.call("configure_ground_upgrade_state", career.get("land_parcels", []), career.get("pending_ground_upgrade", {}), game_date_unix)
	campus.call("configure_building_construction_state", career.get("campus_buildings", []), game_date_unix)
	campus.connect("setup_progress", Callable(self, "_update_campus_startup_loading"))
	campus.connect("setup_completed", Callable(self, "_on_company_campus_setup_completed"))
	campus.connect("building_placement_alert_requested", Callable(self, "_on_building_placement_alert_requested"))
	campus.connect("building_placement_confirmed", Callable(self, "_on_building_placement_confirmed"))
	campus.connect("building_placement_cancelled", Callable(self, "_on_building_placement_cancelled"))
	campus.connect("back_requested", Callable(self, "_show_menu"))
	campus.connect("game_clock_toggle_requested", Callable(self, "_toggle_game_clock"))
	campus.connect("worksite_launch_requested", Callable(self, "_open_worksite_from_campus"))
	campus.connect("research_launch_requested", Callable(self, "_open_research_from_campus"))
	campus.connect("project_launch_requested", Callable(self, "_open_project_from_campus"))
	campus.connect("staff_launch_requested", Callable(self, "_open_staff_from_campus"))
	campus.visible = false
	company_campus = campus
	add_child(company_campus)

func _open_human_factory() -> void:
	# The Human Factory is a standalone, account-free character-testing workspace.
	current_screen = "human_factory"
	_clear_world()
	if is_instance_valid(ui_layer):
		ui_layer.queue_free()
	ui_layer = null
	ui_root = null
	var factory_scene := _load_feature_scene(HUMAN_FACTORY_SCENE_PATH, "Human Factory")
	if factory_scene == null:
		_show_menu()
		return
	var factory := factory_scene.instantiate() as Node3D
	if not is_instance_valid(factory):
		push_error("The Human Factory scene could not be instantiated.")
		_show_notice("HUMAN FACTORY UNAVAILABLE", "The standalone Human Factory could not be opened.")
		_show_menu()
		return
	factory.name = "DigitalWorld_Human_Factory"
	factory.connect("back_requested", Callable(self, "_show_menu"))
	human_factory = factory
	add_child(human_factory)


func _open_worksite_from_campus(_worksite_id: String) -> void:
	if not is_instance_valid(company_campus):
		return
	_suspend_company_campus_for_phone_app()
	_show_create_scene()


func _open_os_worksite_from_campus() -> void:
	if not is_instance_valid(os_creation_worksite):
		_prepare_os_creation_worksite()
	if not is_instance_valid(os_creation_worksite):
		_resume_company_campus_after_phone_app()
		return
	if bool(os_creation_worksite.get("setup_complete")):
		_show_os_creation_worksite()
		return
	var ready_callback := Callable(self, "_show_os_creation_worksite")
	if not os_creation_worksite.is_connected("setup_completed", ready_callback):
		os_creation_worksite.connect("setup_completed", ready_callback, CONNECT_ONE_SHOT)
	var failed_callback := Callable(self, "_on_campus_os_worksite_setup_failed")
	if not os_creation_worksite.is_connected("setup_failed", failed_callback):
		os_creation_worksite.connect("setup_failed", failed_callback, CONNECT_ONE_SHOT)


func _on_campus_os_worksite_setup_failed(message: String) -> void:
	push_error("OS Worksite could not be opened from the campus phone: " + message)
	_resume_company_campus_after_phone_app()


func _open_research_from_campus(_research_id: String) -> void:
	if not is_instance_valid(company_campus):
		return
	_suspend_company_campus_for_phone_app()
	_show_research_scene()


func _open_project_from_campus() -> void:
	if not is_instance_valid(company_campus):
		return
	_suspend_company_campus_for_phone_app()
	var root := _new_screen()
	root.name = "ProjectDevelopmentScreen"
	root.modulate.a = 0.0
	var dashboard_scene := _load_feature_scene(PROJECT_DASHBOARD_SCENE_PATH, "Project Dashboard")
	if dashboard_scene == null:
		_resume_company_campus_after_phone_app()
		return
	project_dashboard = dashboard_scene.instantiate() as Control
	if not is_instance_valid(project_dashboard):
		push_error("The Project development screen could not be instantiated.")
		_resume_company_campus_after_phone_app()
		return
	project_dashboard.name = "CompanyProjectDashboard"
	project_dashboard.connect("back_requested", Callable(self, "_return_from_project_dashboard"))
	project_dashboard.connect("fence_upgrade_requested", Callable(self, "_on_fence_upgrade_requested"))
	project_dashboard.connect("gate_purchase_requested", Callable(self, "_on_gate_purchase_requested"))
	project_dashboard.connect("ground_upgrade_requested", Callable(self, "_on_ground_upgrade_requested"))
	project_dashboard.connect("building_creation_requested", Callable(self, "_on_campus_building_creation_requested"))
	project_dashboard.call(
		"configure_fence_upgrade_state",
		int(career.get("fence_level", 1)),
		career.get("pending_fence_upgrade", {}),
		float(career.get("balance", STARTING_COMPANY_BALANCE))
	)
	var selected_plot_id := str(career.get("active_land_parcel_id", "LAND-01"))
	if is_instance_valid(company_campus):
		selected_plot_id = str(company_campus.call("get_active_land_parcel_id"))
	project_dashboard.call(
		"configure_gate_purchase_state",
		selected_plot_id,
		career.get("owned_plot_gates", {}),
		career.get("pending_owned_plot_gate", {}),
		float(career.get("balance", STARTING_COMPANY_BALANCE))
	)
	project_dashboard.call(
		"configure_ground_upgrade_state",
		selected_plot_id,
		career.get("land_parcels", []),
		career.get("pending_ground_upgrade", {}),
		float(career.get("balance", STARTING_COMPANY_BALANCE))
	)
	root.add_child(project_dashboard)
	current_screen = "project_development"
	var entrance := create_tween()
	entrance.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	entrance.tween_property(root, "modulate:a", 1.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _on_gate_purchase_requested(design_id: String, requested_cost: int, requested_duration_days: int, plot_id: String) -> void:
	var design: Dictionary = _get_gate_asset_library_script().get_design(design_id)
	var entrance_count: int = OwnedPlotGateConstructionManagerScript.get_plot_entrance_count(plot_id)
	var expected_total_cost: int = int(design.get("price", -1)) if not design.is_empty() else -1
	if design.is_empty() or entrance_count <= 0 or expected_total_cost != requested_cost or int(design.get("duration_days", -1)) != requested_duration_days:
		_show_notice("GATE NOT AVAILABLE", "That gate selection does not match the configured plot-level catalogue price.")
		return
	if not plot_id.begins_with("LAND-") or not _career_plot_is_accessible(plot_id):
		_show_notice("PLOT NOT AVAILABLE", "Choose a plot that your company can currently access before commissioning its entrance gate.")
		return
	var pending_value: Variant = career.get("pending_owned_plot_gate", {})
	if pending_value is Dictionary and not pending_value.is_empty():
		_show_notice("GATE INSTALLATION ALREADY PENDING", "A company gate installation is already in progress. Complete it before commissioning another entrance gate.")
		return
	var balance := float(career.get("balance", STARTING_COMPANY_BALANCE))
	if balance < float(requested_cost):
		_show_notice("INSUFFICIENT COMPANY FUNDS", "This gate requires %s. Your available company balance is %s." % [_format_balance(float(requested_cost)), _format_balance(balance)])
		return
	var remaining_balance := balance - float(requested_cost)
	_show_confirmation(
		"CONFIRM ENTRANCE GATE PAYMENT",
		"Commission %s for all %d entrances on %s?\n\nOne-time plot gate upgrade price: %s\nAll entrances are included in this plot-level fee.\nInstallation duration: %d in-game days for all entrances together\nAvailable balance: %s\nBalance after payment: %s\n\nAll %d gates will be upgraded together. Three construction workers will be distributed across the entrances during installation. No construction machines are used for gate installation." % [
			str(design.get("name", "Selected Gate")),
			entrance_count,
			plot_id,
			_format_balance(float(requested_cost)),
			requested_duration_days,
			_format_balance(balance),
			_format_balance(remaining_balance),
			entrance_count
		],
		"CONFIRM PAYMENT",
		Callable(self, "_complete_gate_purchase_payment").bind(design_id, requested_cost, requested_duration_days, plot_id)
	)


func _career_plot_is_accessible(plot_id: String) -> bool:
	for parcel_value in career.get("land_parcels", []):
		if not (parcel_value is Dictionary):
			continue
		var parcel: Dictionary = parcel_value
		if str(parcel.get("id", "")) == plot_id:
			return bool(parcel.get("access_granted", false)) and str(parcel.get("tenure_status", "")) in ["starter_access", "owned", "rented"]
	return plot_id == "LAND-01"


func _complete_gate_purchase_payment(design_id: String, requested_cost: int, requested_duration_days: int, plot_id: String) -> void:
	var design: Dictionary = _get_gate_asset_library_script().get_design(design_id)
	var entrance_count: int = OwnedPlotGateConstructionManagerScript.get_plot_entrance_count(plot_id)
	var expected_total_cost: int = int(design.get("price", -1)) if not design.is_empty() else -1
	if design.is_empty() or entrance_count <= 0 or expected_total_cost != requested_cost or int(design.get("duration_days", -1)) != requested_duration_days:
		_show_notice("PAYMENT CANCELLED", "The selected gate or plot-level price is no longer valid. No money was deducted.")
		return
	if not _career_plot_is_accessible(plot_id):
		_show_notice("PAYMENT CANCELLED", "The selected plot is no longer accessible. No money was deducted.")
		return
	var pending_value: Variant = career.get("pending_owned_plot_gate", {})
	if pending_value is Dictionary and not pending_value.is_empty():
		_show_notice("PAYMENT CANCELLED", "Another gate installation is already pending. No money was deducted.")
		return
	var previous_balance := float(career.get("balance", STARTING_COMPANY_BALANCE))
	if previous_balance < float(requested_cost):
		_show_notice("PAYMENT CANCELLED", "Your available balance changed before confirmation. No money was deducted.")
		return
	var previous_pending: Dictionary = pending_value.duplicate(true) if pending_value is Dictionary else {}
	var previous_gate_map: Dictionary = career.get("owned_plot_gates", {}).duplicate(true)
	var previous_active_plot_id := str(career.get("active_land_parcel_id", "LAND-01"))
	var start_date := game_date_unix
	var completion_date := start_date + float(requested_duration_days) * 86400.0
	career["balance"] = previous_balance - float(requested_cost)
	career["active_land_parcel_id"] = plot_id
	career["pending_owned_plot_gate"] = {
		"plot_id": plot_id,
		"design_id": design_id,
		"design_name": str(design.get("name", "Selected Gate")),
		"cost": requested_cost,
		"entrance_count": entrance_count,
		"duration_days": requested_duration_days,
		"status": "installation_in_progress",
		"construction_phase": "installation",
		"construction_progress_percent": 0,
		"construction_days_elapsed": 0.0,
		"construction_days_remaining": float(requested_duration_days),
		"started_at_game_date_unix": start_date,
		"completes_at_game_date_unix": completion_date,
		"paid_at_game_date_unix": start_date,
		"paid_at": Time.get_datetime_string_from_system(true)
	}
	if not _save_career():
		career["balance"] = previous_balance
		career["pending_owned_plot_gate"] = previous_pending
		career["owned_plot_gates"] = previous_gate_map
		career["active_land_parcel_id"] = previous_active_plot_id
		_show_notice("PAYMENT NOT SAVED", "The gate purchase could not be saved. Your company balance has not changed.")
		return
	last_owned_gate_dashboard_progress_step = -1
	_update_home_status_bar()
	_refresh_owned_gate_installation_state()
	_show_notice(
		"GATE PAYMENT CONFIRMED",
		"%s has been paid in full for the plot-wide upgrade covering all %d entrances on %s. Installation will take %d in-game days. Three workers will be distributed across the gate sites; no machines are used." % [
			_format_balance(float(requested_cost)),
			entrance_count,
			plot_id,
			requested_duration_days
		]
	)


func _refresh_owned_gate_installation_state() -> void:
	var installed_gates: Dictionary = career.get("owned_plot_gates", {})
	var pending_gate: Dictionary = career.get("pending_owned_plot_gate", {})
	if is_instance_valid(company_campus):
		company_campus.call("configure_owned_plot_gate_state", installed_gates, pending_gate, game_date_unix)
	if is_instance_valid(project_dashboard):
		project_dashboard.call(
			"configure_gate_purchase_state",
			str(career.get("active_land_parcel_id", "LAND-01")),
			installed_gates,
			pending_gate,
			float(career.get("balance", 0.0))
		)


func _advance_owned_plot_gate_schedule() -> void:
	var pending_value: Variant = career.get("pending_owned_plot_gate", {})
	if not (pending_value is Dictionary) or pending_value.is_empty():
		if last_owned_gate_dashboard_progress_step != -1:
			_refresh_owned_gate_installation_state()
			last_owned_gate_dashboard_progress_step = -1
		return
	var pending: Dictionary = pending_value.duplicate(true)
	if str(pending.get("status", "")) != "installation_in_progress":
		return
	var design: Dictionary = _get_gate_asset_library_script().get_design(str(pending.get("design_id", "")))
	if design.is_empty():
		push_warning("[OwnedPlotGate] Pending installation references an unknown gate design.")
		return
	var duration_days := maxf(float(pending.get("duration_days", design.get("duration_days", 1))), 1.0)
	var start_date := float(pending.get("started_at_game_date_unix", game_date_unix))
	var elapsed_days := maxf((game_date_unix - start_date) / 86400.0, 0.0)
	var overall_progress := clampf(elapsed_days / duration_days, 0.0, 1.0)
	var progress_percent := roundi(overall_progress * 100.0)
	pending["construction_phase"] = "installation"
	pending["construction_progress_percent"] = progress_percent
	pending["construction_days_elapsed"] = minf(elapsed_days, duration_days)
	pending["construction_days_remaining"] = maxf(duration_days - elapsed_days, 0.0)
	pending["completes_at_game_date_unix"] = start_date + duration_days * 86400.0
	career["pending_owned_plot_gate"] = pending
	var dashboard_step := floori(float(progress_percent) / 5.0)
	if dashboard_step != last_owned_gate_dashboard_progress_step:
		_refresh_owned_gate_installation_state()
		last_owned_gate_dashboard_progress_step = dashboard_step
	if overall_progress < 1.0:
		return
	var previous_gate_map: Dictionary = career.get("owned_plot_gates", {}).duplicate(true)
	var previous_pending := pending.duplicate(true)
	var installed_gates: Dictionary = previous_gate_map.duplicate(true)
	installed_gates[str(pending.get("plot_id", "LAND-01"))] = str(pending.get("design_id", ""))
	career["owned_plot_gates"] = installed_gates
	career["pending_owned_plot_gate"] = {}
	if not _save_career():
		career["owned_plot_gates"] = previous_gate_map
		career["pending_owned_plot_gate"] = previous_pending
		return
	last_owned_gate_dashboard_progress_step = -1
	_refresh_owned_gate_installation_state()
	_show_notice(
		"ENTRANCE GATE COMPLETED",
		"%s is now installed across all %d entrances on %s. The three-person installation crew has left the campus." % [
			str(pending.get("design_name", "Your new gate")),
			maxi(1, int(pending.get("entrance_count", OwnedPlotGateConstructionManagerScript.get_plot_entrance_count(str(pending.get("plot_id", "LAND-01")))))),
			str(pending.get("plot_id", "your plot"))
		]
	)


func _on_fence_upgrade_requested(level: int, requested_cost: int) -> void:
	var installed_level := clampi(int(career.get("fence_level", 1)), 1, 4)
	var pending_value: Variant = career.get("pending_fence_upgrade", {})
	if pending_value is Dictionary and not pending_value.is_empty():
		_show_notice("UPGRADE ALREADY PENDING", "A fence upgrade payment has already been recorded. Complete that construction project before commissioning another fence level.")
		return
	if level != installed_level + 1 or int(FENCE_UPGRADE_FULL_COSTS.get(level, -1)) != requested_cost:
		_show_notice("UPGRADE NOT AVAILABLE", "Only the next fence level can be commissioned, using its configured full upgrade price.")
		return
	var balance := float(career.get("balance", STARTING_COMPANY_BALANCE))
	if balance < float(requested_cost):
		_show_notice("INSUFFICIENT COMPANY FUNDS", "This upgrade requires %s. Your available company balance is %s." % [_format_balance(float(requested_cost)), _format_balance(balance)])
		return
	var design_name := str(FENCE_UPGRADE_DESIGN_NAMES.get(level, "Fence Level %02d" % level))
	var remaining_balance := balance - float(requested_cost)
	_show_confirmation(
		"CONFIRM FENCE UPGRADE PAYMENT",
		"Commission %s?\n\nFull one-time upgrade cost: %s\nAvailable balance: %s\nBalance after payment: %s\n\nConfirming will record the payment and queue this upgrade for construction. Your existing fence will remain in place until the physical demolition and rebuilding stages are completed." % [
			design_name,
			_format_balance(float(requested_cost)),
			_format_balance(balance),
			_format_balance(remaining_balance)
		],
		"CONFIRM PAYMENT",
		Callable(self, "_complete_fence_upgrade_payment").bind(level, requested_cost)
	)


func _complete_fence_upgrade_payment(level: int, requested_cost: int) -> void:
	var installed_level := clampi(int(career.get("fence_level", 1)), 1, 4)
	if level != installed_level + 1 or int(FENCE_UPGRADE_FULL_COSTS.get(level, -1)) != requested_cost:
		_show_notice("PAYMENT CANCELLED", "The fence upgrade selection is no longer valid. No money was deducted.")
		return
	var pending_value: Variant = career.get("pending_fence_upgrade", {})
	if pending_value is Dictionary and not pending_value.is_empty():
		_show_notice("PAYMENT CANCELLED", "Another fence upgrade is already awaiting construction. No money was deducted.")
		return
	var previous_balance := float(career.get("balance", STARTING_COMPANY_BALANCE))
	if previous_balance < float(requested_cost):
		_show_notice("PAYMENT CANCELLED", "Your available balance changed before confirmation. No money was deducted.")
		return
	var previous_pending: Dictionary = pending_value.duplicate(true) if pending_value is Dictionary else {}
	var active_section_index := int(company_campus.call("get_active_land_parcel_section_index")) if is_instance_valid(company_campus) else int(career.get("fence_section_index", 0))
	career["balance"] = previous_balance - float(requested_cost)
	career["pending_fence_upgrade"] = {
		"level": level,
		"section_index": active_section_index,
		"design_name": str(FENCE_UPGRADE_DESIGN_NAMES.get(level, "Fence Level %02d" % level)),
		"cost": requested_cost,
		"status": "upgrade_in_progress",
		"duration_days": int(FENCE_UPGRADE_DURATION_DAYS.get(level, 0)),
		"demolition_duration_days": float(FENCE_UPGRADE_DURATION_DAYS.get(level, 0)) * 0.40,
		"installation_duration_days": float(FENCE_UPGRADE_DURATION_DAYS.get(level, 0)) * 0.50,
		"finishing_duration_days": float(FENCE_UPGRADE_DURATION_DAYS.get(level, 0)) * 0.10,
		"construction_phase": "demolition",
		"construction_progress_percent": 0,
		"started_at_game_date_unix": game_date_unix,
		"completes_at_game_date_unix": game_date_unix + float(FENCE_UPGRADE_DURATION_DAYS.get(level, 0)) * 86400.0,
		"paid_at_game_date_unix": game_date_unix,
		"paid_at": Time.get_datetime_string_from_system(true)
	}
	if not _save_career():
		career["balance"] = previous_balance
		career["pending_fence_upgrade"] = previous_pending
		_show_notice("PAYMENT NOT SAVED", "The upgrade payment could not be saved. Your company balance has not changed.")
		return
	_update_home_status_bar()
	if is_instance_valid(project_dashboard):
		project_dashboard.call(
			"configure_fence_upgrade_state",
			installed_level,
			career.get("pending_fence_upgrade", {}),
			float(career.get("balance", 0.0))
		)
	if is_instance_valid(company_campus):
		company_campus.call("configure_fence_upgrade_state", installed_level, career.get("pending_fence_upgrade", {}), game_date_unix)
	_show_notice(
		"PAYMENT CONFIRMED",
		"%s has been paid in full for %s. The construction team is now mobilising. The full %d-day schedule includes demolition (40%%), installation (50%%), and site finishing and exit (10%%)." % [
			_format_balance(float(requested_cost)),
			str(FENCE_UPGRADE_DESIGN_NAMES.get(level, "the selected fence upgrade")),
			int(FENCE_UPGRADE_DURATION_DAYS.get(level, 0))
		]
	)


func _on_ground_upgrade_requested(ground_id: String, requested_cost: int, requested_duration_days: int, plot_id: String) -> void:
	var design: Dictionary = _get_ground_surface_library_script().get_design(ground_id)
	if design.is_empty() or int(design.get("price", -1)) != requested_cost or int(design.get("duration_days", -1)) != requested_duration_days:
		_show_notice("GROUND NOT AVAILABLE", "That Ground selection does not match a configured Utilities catalogue item.")
		return
	if not plot_id.begins_with("LAND-") or not _career_plot_is_accessible(plot_id):
		_show_notice("PLOT NOT AVAILABLE", "Choose a plot that your company can currently access before changing its ground.")
		return
	var current_ground := "natural_grass"
	for parcel_value in career.get("land_parcels", []):
		if parcel_value is Dictionary and str(parcel_value.get("id", "")) == plot_id:
			current_ground = str(parcel_value.get("ground_type", "natural_grass"))
			break
	if current_ground == ground_id:
		_show_notice("GROUND ALREADY INSTALLED", "That ground finish is already installed on %s." % plot_id)
		return
	var balance := float(career.get("balance", STARTING_COMPANY_BALANCE))
	if balance < float(requested_cost):
		_show_notice("INSUFFICIENT COMPANY FUNDS", "This ground upgrade requires %s. Your available company balance is %s." % [_format_balance(float(requested_cost)), _format_balance(balance)])
		return
	var design_name := str(design.get("name", "Selected Ground"))
	var remaining_balance := balance - float(requested_cost)
	var confirmation_title := "CONFIRM NATURAL GRASS RESTORATION" if requested_duration_days == 0 else "CONFIRM GROUND CONSTRUCTION PAYMENT"
	var crew_note := "This change is instant and does not deploy workers or machinery." if requested_duration_days == 0 else "A dedicated ground crew and two machines will work on this plot while other campus projects continue independently."
	_show_confirmation(
		confirmation_title,
		"Change %s to %s?\n\nFull one-time cost: %s\nConstruction duration: %s\nAvailable balance: %s\nBalance after payment: %s\n\n%s" % [
			plot_id,
			design_name,
			_format_balance(float(requested_cost)),
			"INSTANT" if requested_duration_days == 0 else "%d in-game days" % requested_duration_days,
			_format_balance(balance),
			_format_balance(remaining_balance),
			crew_note
		],
		"CONFIRM CHANGE",
		Callable(self, "_complete_ground_upgrade_payment").bind(ground_id, requested_cost, requested_duration_days, plot_id)
	)


func _complete_ground_upgrade_payment(ground_id: String, requested_cost: int, requested_duration_days: int, plot_id: String) -> void:
	var design: Dictionary = _get_ground_surface_library_script().get_design(ground_id)
	if design.is_empty() or int(design.get("price", -1)) != requested_cost or int(design.get("duration_days", -1)) != requested_duration_days:
		_show_notice("PAYMENT CANCELLED", "The selected ground finish is no longer valid. No money was deducted.")
		return
	if not _career_plot_is_accessible(plot_id):
		_show_notice("PAYMENT CANCELLED", "The selected plot is no longer accessible. No money was deducted.")
		return
	var previous_balance := float(career.get("balance", STARTING_COMPANY_BALANCE))
	if previous_balance < float(requested_cost):
		_show_notice("PAYMENT CANCELLED", "Your available balance changed before confirmation. No money was deducted.")
		return
	var previous_parcels: Array = career.get("land_parcels", []).duplicate(true)
	var previous_pending: Dictionary = career.get("pending_ground_upgrade", {}).duplicate(true)
	var previous_active_plot_id := str(career.get("active_land_parcel_id", "LAND-01"))
	if requested_duration_days == 0:
		var found_plot := false
		for parcel_value in career.get("land_parcels", []):
			if parcel_value is Dictionary and str(parcel_value.get("id", "")) == plot_id:
				parcel_value["ground_type"] = ground_id
				found_plot = true
				break
		if not found_plot:
			_show_notice("GROUND CHANGE CANCELLED", "The selected plot record could not be found. No money was deducted.")
			return
		career["active_land_parcel_id"] = plot_id
		career["pending_ground_upgrade"] = {}
		if not _save_career():
			career["land_parcels"] = previous_parcels
			career["active_land_parcel_id"] = previous_active_plot_id
			_show_notice("GROUND CHANGE NOT SAVED", "The natural-grass restoration could not be saved. Your plot has not been changed.")
			return
		_refresh_ground_upgrade_state()
		_show_notice("NATURAL GRASS RESTORED", "Natural grass is now installed on %s. No construction crew or machinery was required." % plot_id)
		return

	var start_date := game_date_unix
	var completion_date := start_date + float(requested_duration_days) * 86400.0
	career["balance"] = previous_balance - float(requested_cost)
	career["active_land_parcel_id"] = plot_id
	career["pending_ground_upgrade"] = {
		"plot_id": plot_id,
		"ground_id": ground_id,
		"design_name": str(design.get("name", "Selected Ground")),
		"cost": requested_cost,
		"duration_days": requested_duration_days,
		"status": "ground_installation_in_progress",
		"construction_phase": "machine_ground_laying",
		"construction_progress_percent": 0,
		"construction_days_elapsed": 0.0,
		"construction_days_remaining": float(requested_duration_days),
		"machine_count": 2,
		"worker_count": 10,
		"started_at_game_date_unix": start_date,
		"completes_at_game_date_unix": completion_date,
		"paid_at_game_date_unix": start_date,
		"paid_at": Time.get_datetime_string_from_system(true)
	}
	if not _save_career():
		career["balance"] = previous_balance
		career["pending_ground_upgrade"] = previous_pending
		career["land_parcels"] = previous_parcels
		career["active_land_parcel_id"] = previous_active_plot_id
		_show_notice("PAYMENT NOT SAVED", "The ground-construction payment could not be saved. Your company balance has not changed.")
		return
	last_ground_dashboard_progress_step = -1
	_update_home_status_bar()
	_refresh_ground_upgrade_state()
	_show_notice(
		"GROUND PAYMENT CONFIRMED",
		"%s has been paid in full for %s. Two machines will progressively lay the surface over %d in-game days while ten workers patrol and inspect the plot." % [
			_format_balance(float(requested_cost)),
			str(design.get("name", "Selected Ground")),
			requested_duration_days
		]
	)


func _refresh_ground_upgrade_state() -> void:
	var pending_ground: Dictionary = career.get("pending_ground_upgrade", {})
	var selected_plot_id := str(career.get("active_land_parcel_id", "LAND-01"))
	if is_instance_valid(company_campus):
		selected_plot_id = str(company_campus.call("get_active_land_parcel_id"))
		company_campus.call("configure_ground_upgrade_state", career.get("land_parcels", []), pending_ground, game_date_unix)
	if is_instance_valid(project_dashboard):
		project_dashboard.call(
			"configure_ground_upgrade_state",
			selected_plot_id,
			career.get("land_parcels", []),
			pending_ground,
			float(career.get("balance", 0.0))
		)


func _advance_ground_upgrade_schedule() -> void:
	var pending_value: Variant = career.get("pending_ground_upgrade", {})
	if not (pending_value is Dictionary) or pending_value.is_empty():
		if last_ground_dashboard_progress_step != -1:
			_refresh_ground_upgrade_state()
			last_ground_dashboard_progress_step = -1
		return
	var pending: Dictionary = pending_value.duplicate(true)
	if str(pending.get("status", "")) != "ground_installation_in_progress":
		return
	var design: Dictionary = _get_ground_surface_library_script().get_design(str(pending.get("ground_id", "")))
	if design.is_empty():
		push_warning("[GroundConstruction] Pending project references an unknown ground finish.")
		return
	var duration_days := maxf(float(pending.get("duration_days", design.get("duration_days", 1))), 1.0)
	var start_date := float(pending.get("started_at_game_date_unix", game_date_unix))
	var elapsed_days := maxf((game_date_unix - start_date) / 86400.0, 0.0)
	var overall_progress := clampf(elapsed_days / duration_days, 0.0, 1.0)
	var progress_percent := roundi(overall_progress * 100.0)
	pending["construction_phase"] = "machine_ground_laying" if overall_progress < 0.90 else "final_inspection_and_crew_exit"
	pending["construction_progress_percent"] = progress_percent
	pending["construction_days_elapsed"] = minf(elapsed_days, duration_days)
	pending["construction_days_remaining"] = maxf(duration_days - elapsed_days, 0.0)
	pending["completes_at_game_date_unix"] = start_date + duration_days * 86400.0
	career["pending_ground_upgrade"] = pending
	var dashboard_step := floori(float(progress_percent) / 5.0)
	if dashboard_step != last_ground_dashboard_progress_step:
		_refresh_ground_upgrade_state()
		last_ground_dashboard_progress_step = dashboard_step
	if overall_progress < 1.0:
		return

	var previous_parcels: Array = career.get("land_parcels", []).duplicate(true)
	var previous_pending := pending.duplicate(true)
	var updated_plot := false
	for parcel_value in career.get("land_parcels", []):
		if parcel_value is Dictionary and str(parcel_value.get("id", "")) == str(pending.get("plot_id", "")):
			parcel_value["ground_type"] = str(pending.get("ground_id", "natural_grass"))
			updated_plot = true
			break
	if not updated_plot:
		push_warning("[GroundConstruction] The completed project's plot record is missing; retaining the pending project.")
		return
	career["pending_ground_upgrade"] = {}
	if not _save_career():
		career["land_parcels"] = previous_parcels
		career["pending_ground_upgrade"] = previous_pending
		return
	last_ground_dashboard_progress_step = -1
	_refresh_ground_upgrade_state()
	_show_notice(
		"GROUND CONSTRUCTION COMPLETED",
		"%s is now installed on %s. The two machines have finished their coverage passes and the ten-person inspection crew has left the plot." % [
			str(pending.get("design_name", design.get("name", "Ground finish"))),
			str(pending.get("plot_id", "your plot"))
		]
	)


func _advance_fence_upgrade_schedule() -> void:
	var pending_value: Variant = career.get("pending_fence_upgrade", {})
	if not (pending_value is Dictionary) or pending_value.is_empty():
		if is_instance_valid(company_campus):
			if last_fence_manager_progress_step != -1:
				company_campus.call("configure_fence_upgrade_state", int(career.get("fence_level", 1)), {}, game_date_unix)
				last_fence_manager_progress_step = -1
		return

	var pending: Dictionary = pending_value.duplicate(true)
	var target_level := clampi(int(pending.get("level", 0)), 2, 4)
	var duration_days := maxf(float(pending.get("duration_days", FENCE_UPGRADE_DURATION_DAYS.get(target_level, 30))), 1.0)
	var start_date := float(pending.get("started_at_game_date_unix", game_date_unix))
	# Migrate Step 1 saves that finished the calendar and were waiting for the
	# physical rebuild. The construction clock now starts when Step 2 is available.
	if str(pending.get("status", "")) == "ready_for_physical_rebuild":
		start_date = game_date_unix
		pending["started_at_game_date_unix"] = start_date
		pending["status"] = "upgrade_in_progress"
		pending["completes_at_game_date_unix"] = start_date + duration_days * 86400.0
		pending["construction_phase"] = "demolition"
		pending["construction_progress_percent"] = 0
		career["pending_fence_upgrade"] = pending
		_save_career()
	if str(pending.get("status", "")) != "upgrade_in_progress":
		return

	var elapsed_days := maxf((game_date_unix - start_date) / 86400.0, 0.0)
	var overall_progress := clampf(elapsed_days / duration_days, 0.0, 1.0)
	var progress_percent := roundi(overall_progress * 100.0)
	var stage := "demolition" if overall_progress < 0.40 else ("installation" if overall_progress < 0.90 else "finishing")
	pending["construction_phase"] = stage
	pending["construction_progress_percent"] = progress_percent
	pending["construction_days_elapsed"] = minf(elapsed_days, duration_days)
	pending["construction_days_remaining"] = maxf(duration_days - elapsed_days, 0.0)
	pending["demolition_duration_days"] = duration_days * 0.40
	pending["installation_duration_days"] = duration_days * 0.50
	pending["finishing_duration_days"] = duration_days * 0.10
	career["pending_fence_upgrade"] = pending

	# Persist and refresh dashboard construction details at coarse percentage
	# steps. The campus separately receives the exact game date every frame.
	if progress_percent != last_fence_manager_progress_step:
		if is_instance_valid(company_campus):
			company_campus.call("configure_fence_upgrade_state", int(career.get("fence_level", 1)), pending, game_date_unix)
		last_fence_manager_progress_step = progress_percent
	var dashboard_step := floori(float(progress_percent) / 5.0)
	if dashboard_step != last_fence_dashboard_progress_step:
		if is_instance_valid(project_dashboard):
			project_dashboard.call("configure_fence_upgrade_state", int(career.get("fence_level", 1)), pending, float(career.get("balance", 0.0)))
		last_fence_dashboard_progress_step = dashboard_step

	if overall_progress < 1.0:
		return

	var previous_level := int(career.get("fence_level", 1))
	var previous_section_index := int(career.get("fence_section_index", 0))
	var previous_pending_value: Variant = career.get("pending_fence_upgrade", {})
	var previous_pending: Dictionary = previous_pending_value.duplicate(true) if previous_pending_value is Dictionary else {}
	var completed_section_index := clampi(int(previous_pending.get("section_index", previous_section_index)), 0, 31)
	career["fence_level"] = target_level
	career["fence_section_index"] = completed_section_index
	career["pending_fence_upgrade"] = {}
	if not _save_career():
		career["fence_level"] = previous_level
		career["fence_section_index"] = previous_section_index
		career["pending_fence_upgrade"] = previous_pending
		return

	last_fence_manager_progress_step = -1
	last_fence_dashboard_progress_step = -1
	if is_instance_valid(company_campus):
		company_campus.call("configure_fence_upgrade_state", target_level, {}, game_date_unix, completed_section_index)
	if is_instance_valid(project_dashboard):
		project_dashboard.call("configure_fence_upgrade_state", target_level, {}, float(career.get("balance", 0.0)))
	_show_notice(
		"FENCE UPGRADE COMPLETED",
		"%s is now installed. The demolition, new fence installation, final inspection, site cleanup and crew exit have all been completed." % str(FENCE_UPGRADE_DESIGN_NAMES.get(target_level, "The new fence"))
	)


func _on_campus_building_creation_requested(configuration: Dictionary) -> void:
	var captured_configuration := configuration.duplicate(true)
	_return_from_project_dashboard()
	if not is_instance_valid(company_campus):
		_show_notice("BUILDING PLACEMENT UNAVAILABLE", "The Company Campus is not available. No building payment was taken.")
		return
	var requested_width := int(captured_configuration.get("building_width_metres", 0))
	var requested_depth := int(captured_configuration.get("building_depth_metres", 0))
	if requested_width < 10 or requested_width > 400 or requested_depth < 10 or requested_depth > 400:
		_show_notice("BUILDING CONFIGURATION INVALID", "The building footprint must be between 10 m and 400 m in both dimensions. No payment was taken.")
		return

	var cost_breakdown := BuildingCostEngineScript.get_building_total_cost_breakdown(captured_configuration)
	var requested_cost := int(cost_breakdown.get("total", 0))
	if requested_cost <= 0:
		_show_notice("BUILDING COST UNAVAILABLE", "The selected building configuration did not produce a valid building cost. No payment was taken.")
		return
	var pending_value: Variant = career.get("pending_building_payment", {})
	if pending_value is Dictionary and not pending_value.is_empty():
		_show_notice("BUILDING PLACEMENT ALREADY ACTIVE", "A previously paid building is still awaiting flag pinning or placement confirmation. Complete or cancel that process before commissioning another building.")
		return

	captured_configuration["building_total_cost_breakdown"] = cost_breakdown.duplicate(true)
	captured_configuration["building_total_cost"] = requested_cost
	var available_balance := float(career.get("balance", STARTING_COMPANY_BALANCE))
	var balance_after_payment := available_balance - float(requested_cost)
	if available_balance < float(requested_cost):
		_show_notice("INSUFFICIENT COMPANY FUNDS", "This building requires %s. Your available company balance is %s." % [
			_format_balance(float(requested_cost)),
			_format_balance(available_balance)
		])
		return

	var confirmation_message := "Building footprint: %d m × %d m\nFloors: %d\n\nTotal building cost: %s\nAvailable company balance: %s\nBalance after payment: %s\n\nPayment is deducted only when you confirm. When you cancel the flag-pinning process before confirming the final placement, 90%% of the building cost is refunded and 10%% is retained as a processing tax." % [
		requested_width,
		requested_depth,
		int(captured_configuration.get("floor_count", 1)),
		_format_balance(float(requested_cost)),
		_format_balance(available_balance),
		_format_balance(balance_after_payment)
	]
	_show_confirmation(
		"CONFIRM BUILDING PAYMENT",
		confirmation_message,
		"CONFIRM PAYMENT",
		Callable(self, "_complete_building_payment").bind(captured_configuration, requested_cost)
	)


func _complete_building_payment(configuration: Dictionary, confirmed_total_cost: int) -> void:
	var captured_configuration := configuration.duplicate(true)
	var cost_breakdown := BuildingCostEngineScript.get_building_total_cost_breakdown(captured_configuration)
	var requested_cost := int(cost_breakdown.get("total", 0))
	if requested_cost <= 0 or requested_cost != confirmed_total_cost:
		_show_notice("PAYMENT CANCELLED", "The building cost changed before confirmation. Reopen the Building Worksite and review the latest price. No money was deducted.")
		return
	var pending_value: Variant = career.get("pending_building_payment", {})
	if pending_value is Dictionary and not pending_value.is_empty():
		_show_notice("PAYMENT CANCELLED", "Another building payment is already awaiting placement. No money was deducted.")
		return
	var previous_balance := float(career.get("balance", STARTING_COMPANY_BALANCE))
	if previous_balance < float(requested_cost):
		_show_notice("PAYMENT CANCELLED", "Your available company balance changed before confirmation. No money was deducted.")
		return

	var payment_id := "BLD-%d-%d" % [int(Time.get_unix_time_from_system()), int(Time.get_ticks_usec())]
	captured_configuration["building_payment_id"] = payment_id
	captured_configuration["building_total_cost_breakdown"] = cost_breakdown.duplicate(true)
	captured_configuration["building_total_cost"] = requested_cost
	var payment_record := {
		"payment_id": payment_id,
		"paid_amount": requested_cost,
		"currency": "USD",
		"status": "paid_awaiting_pinning",
		"refund_percent": 90,
		"processing_fee_percent": 10,
		"cost_breakdown": cost_breakdown.duplicate(true),
		"configuration": captured_configuration.duplicate(true),
		"paid_at": Time.get_datetime_string_from_system(true)
	}
	career["balance"] = previous_balance - float(requested_cost)
	career["pending_building_payment"] = payment_record
	if not _save_career():
		career["balance"] = previous_balance
		career["pending_building_payment"] = {}
		_show_notice("PAYMENT NOT SAVED", "The building payment could not be saved. Your company balance has not changed.")
		return

	_update_home_status_bar()
	_show_finance_toast(-float(requested_cost), "Building payment")
	_show_action_notice(
		"BUILDING PAYMENT SUCCESSFUL",
		"%s has been paid in full. Continue to the campus to pin and confirm the building footprint. If you cancel during flag pinning, 90%% will be refunded and 10%% will be retained as a processing tax." % _format_balance(float(requested_cost)),
		"CONTINUE TO FLAG PINNING",
		Callable(self, "_begin_paid_building_placement").bind(payment_id)
	)


func _begin_paid_building_placement(payment_id: String) -> void:
	var pending_value: Variant = career.get("pending_building_payment", {})
	if not (pending_value is Dictionary) or pending_value.is_empty():
		_show_notice("BUILDING PAYMENT NOT FOUND", "The saved building payment could not be matched to this placement request.")
		return
	var payment_record: Dictionary = pending_value.duplicate(true)
	if str(payment_record.get("payment_id", "")) != payment_id or str(payment_record.get("status", "")) != "paid_awaiting_pinning":
		_show_notice("BUILDING PLACEMENT UNAVAILABLE", "This building payment is no longer waiting for flag pinning.")
		return
	if not is_instance_valid(company_campus):
		_show_notice("BUILDING PLACEMENT UNAVAILABLE", "The campus is not ready. Your confirmed building payment remains recorded; no second payment will be taken.")
		return
	var configuration_value: Variant = payment_record.get("configuration", {})
	var placement_configuration: Dictionary = configuration_value.duplicate(true) if configuration_value is Dictionary else {}
	if placement_configuration.is_empty():
		_show_notice("BUILDING PLACEMENT UNAVAILABLE", "The saved building configuration is missing. Your confirmed payment remains recorded.")
		return
	placement_configuration["building_payment_id"] = payment_id
	payment_record["status"] = "placement_in_progress"
	career["pending_building_payment"] = payment_record
	if not _save_career():
		career["pending_building_payment"] = pending_value
		_show_notice("PLACEMENT NOT SAVED", "The payment is recorded, but the pinning session could not be saved. No additional money was deducted.")
		return
	company_campus.call_deferred("begin_building_placement", placement_configuration)


func _on_building_placement_cancelled(payment_id: String) -> void:
	if payment_id.is_empty():
		return
	var pending_value: Variant = career.get("pending_building_payment", {})
	if not (pending_value is Dictionary) or pending_value.is_empty():
		return
	var payment_record: Dictionary = pending_value.duplicate(true)
	if str(payment_record.get("payment_id", "")) != payment_id or str(payment_record.get("status", "")) != "placement_in_progress":
		return
	var paid_amount := maxi(0, int(payment_record.get("paid_amount", 0)))
	if paid_amount <= 0:
		return
	var refund_amount := roundi(float(paid_amount) * 0.90)
	var processing_fee := paid_amount - refund_amount
	var previous_balance := float(career.get("balance", STARTING_COMPANY_BALANCE))
	var previous_last_payment: Variant = career.get("last_building_payment", {})
	payment_record["status"] = "cancelled_refunded"
	payment_record["refund_amount"] = refund_amount
	payment_record["processing_fee"] = processing_fee
	payment_record["refunded_at"] = Time.get_datetime_string_from_system(true)
	career["balance"] = previous_balance + float(refund_amount)
	career["pending_building_payment"] = {}
	career["last_building_payment"] = payment_record
	if not _save_career():
		career["balance"] = previous_balance
		career["pending_building_payment"] = pending_value
		if previous_last_payment is Dictionary:
			career["last_building_payment"] = previous_last_payment
		else:
			career.erase("last_building_payment")
		_show_notice("REFUND NOT SAVED", "The 90% building refund could not be saved. The original payment remains recorded; contact support before retrying the cancellation.")
		return

	_update_home_status_bar()
	_show_finance_toast(float(refund_amount), "Building placement refund")
	_show_notice(
		"BUILDING PAYMENT REFUNDED",
		"%s has been returned to your company balance. The 10%% processing tax retained was %s." % [
			_format_balance(float(refund_amount)),
			_format_balance(float(processing_fee))
		]
	)


func _on_building_placement_confirmed(placement: Dictionary) -> void:
	var configuration_value: Variant = placement.get("configuration", {})
	var payment_id := str(placement.get("building_payment_id", ""))
	if payment_id.is_empty() and configuration_value is Dictionary:
		payment_id = str(configuration_value.get("building_payment_id", ""))
	if payment_id.is_empty():
		return
	var pending_value: Variant = career.get("pending_building_payment", {})
	if not (pending_value is Dictionary) or pending_value.is_empty():
		return
	var payment_record: Dictionary = pending_value.duplicate(true)
	if str(payment_record.get("payment_id", "")) != payment_id or str(payment_record.get("status", "")) != "placement_in_progress":
		return

	var configuration: Dictionary = configuration_value.duplicate(true) if configuration_value is Dictionary else {}
	if configuration.is_empty():
		var saved_configuration_value: Variant = payment_record.get("configuration", {})
		if saved_configuration_value is Dictionary:
			configuration = saved_configuration_value.duplicate(true)
	if configuration.is_empty():
		_show_notice("BUILDING CONFIGURATION MISSING", "The confirmed footprint has no saved Building Worksite configuration. Construction was not started.")
		return
	var paid_amount := maxi(0, int(payment_record.get("paid_amount", configuration.get("building_total_cost", 0))))
	var duration_days := BuildingConstructionScheduleScript.get_duration_days(paid_amount)
	if paid_amount <= 0 or duration_days <= 0.0:
		_show_notice("BUILDING CONSTRUCTION UNAVAILABLE", "The confirmed building does not have a valid paid total cost. Construction was not started.")
		return

	var placement_position := _get_building_placement_centre(placement)
	var project_record := {
		"building_id": payment_id,
		"payment_id": payment_id,
		"plot_id": str(placement.get("plot_id", "")),
		"entrance_wall": str(placement.get("entrance_wall", "")),
		"configuration": configuration.duplicate(true),
		"total_building_cost": paid_amount,
		"duration_days": duration_days,
		"duration_rate_cost_usd": 15000,
		"duration_rate_days": 30,
		"status": "construction_in_progress",
		"construction_progress_percent": 0.0,
		"construction_days_elapsed": 0.0,
		"construction_days_remaining": duration_days,
		"started_at_game_date_unix": game_date_unix,
		"completes_at_game_date_unix": game_date_unix + duration_days * 86400.0,
		"placement_confirmed_at": Time.get_datetime_string_from_system(true),
		"campus_position_x": placement_position.x,
		"campus_position_y": placement_position.y,
		"campus_position_z": placement_position.z,
		"orientation_yaw": float(placement.get("orientation_yaw", 0.0)),
		"depth_direction_sign": float(placement.get("depth_direction_sign", 1.0)),
		"pinned_footprint_corners": _serialize_building_placement_corners(placement)
	}

	var previous_projects_value: Variant = career.get("campus_buildings", [])
	var previous_projects: Array = previous_projects_value.duplicate(true) if previous_projects_value is Array else []
	var next_projects := previous_projects.duplicate(true)
	var existing_project_index := -1
	for index in range(next_projects.size()):
		var existing_value: Variant = next_projects[index]
		if existing_value is Dictionary and str(existing_value.get("building_id", "")) == payment_id:
			existing_project_index = index
			break
	if existing_project_index >= 0:
		next_projects[existing_project_index] = project_record.duplicate(true)
	else:
		next_projects.append(project_record.duplicate(true))

	var previous_last_payment: Variant = career.get("last_building_payment", {})
	payment_record["status"] = "construction_in_progress"
	payment_record["confirmed_plot_id"] = str(placement.get("plot_id", ""))
	payment_record["confirmed_entrance_wall"] = str(placement.get("entrance_wall", ""))
	payment_record["placement_confirmed_at"] = project_record["placement_confirmed_at"]
	payment_record["construction_duration_days"] = duration_days
	payment_record["construction_started_at_game_date_unix"] = game_date_unix
	payment_record["construction_completes_at_game_date_unix"] = project_record["completes_at_game_date_unix"]
	payment_record["construction_project_id"] = payment_id

	career["campus_buildings"] = next_projects
	career["pending_building_payment"] = {}
	career["last_building_payment"] = payment_record
	if not _save_career():
		career["campus_buildings"] = previous_projects
		career["pending_building_payment"] = pending_value
		if previous_last_payment is Dictionary:
			career["last_building_payment"] = previous_last_payment
		else:
			career.erase("last_building_payment")
		_show_notice("CONSTRUCTION NOT SAVED", "The flag placement is confirmed, but the construction schedule could not be saved. Your payment remains recorded; reopen the campus to retry the saved placement.")
		return

	if is_instance_valid(company_campus):
		company_campus.call("defer_building_construction_start", payment_id)
	_update_home_status_bar()
	var commencement_message := "Your building project has been commissioned successfully.\n\nStart date: %s\nCompletion date: %s\nTotal building cost: %s\n\nClose this notice to send the construction crew onto the site." % [
		_format_game_date(float(project_record["started_at_game_date_unix"])),
		_format_game_date(float(project_record["completes_at_game_date_unix"])),
		_format_balance(float(paid_amount))
	]
	_show_action_notice(
		"BUILDING COMMENCED",
		commencement_message,
		"CLOSE",
		Callable(self, "_start_building_construction_after_notice").bind(payment_id)
	)


func _start_building_construction_after_notice(payment_id: String) -> void:
	var project_record: Dictionary = {}
	var projects_value: Variant = career.get("campus_buildings", [])
	if projects_value is Array:
		for project_value in projects_value:
			if project_value is Dictionary and str(project_value.get("building_id", "")) == payment_id:
				project_record = project_value.duplicate(true)
				break
	if project_record.is_empty():
		_show_notice("CONSTRUCTION RECORD NOT FOUND", "The saved building project could not be located. Reopen the campus to restore its construction record.")
		return
	if not is_instance_valid(company_campus):
		_show_notice("CONSTRUCTION QUEUED", "The building schedule is saved. Its workers will enter the site when the campus is opened again.")
		return
	var started := bool(company_campus.call("start_building_construction", project_record))
	if not started:
		_show_notice("CONSTRUCTION QUEUED", "Your building schedule is saved, but its site crew could not be prepared in this session. It will be restored from the saved project when the campus loads again.")
		return
	_update_home_status_bar()


func _serialize_building_placement_corners(placement: Dictionary) -> Array[Dictionary]:
	var serialized_corners: Array[Dictionary] = []
	var corners_value: Variant = placement.get("corners", [])
	if not (corners_value is Array):
		return serialized_corners
	for corner_value in corners_value:
		if not (corner_value is Vector3):
			continue
		var corner: Vector3 = corner_value
		serialized_corners.append({
			"x": corner.x,
			"y": corner.y,
			"z": corner.z
		})
	return serialized_corners


func _get_building_placement_centre(placement: Dictionary) -> Vector3:
	var corners_value: Variant = placement.get("corners", [])
	if corners_value is Array:
		var centre := Vector3.ZERO
		var corner_count := 0
		for corner_value in corners_value:
			if corner_value is Vector3:
				centre += corner_value
				corner_count += 1
		if corner_count >= 4:
			return centre / float(corner_count)
	var origin_value: Variant = placement.get("origin", Vector3.ZERO)
	return origin_value if origin_value is Vector3 else Vector3.ZERO


func _advance_building_construction_schedule() -> void:
	var projects_value: Variant = career.get("campus_buildings", [])
	if not (projects_value is Array) or projects_value.is_empty():
		return
	var projects: Array = []
	var any_completed := false
	for project_value in projects_value:
		if not (project_value is Dictionary):
			continue
		var project: Dictionary = project_value.duplicate(true)
		if str(project.get("status", "")) == "construction_in_progress":
			var duration_days := maxf(float(project.get("duration_days", 0.0)), 0.0)
			var started_at := float(project.get("started_at_game_date_unix", game_date_unix))
			var elapsed_days := maxf((game_date_unix - started_at) / 86400.0, 0.0)
			var progress := clampf(elapsed_days / maxf(duration_days, 0.0001), 0.0, 1.0)
			project["construction_progress_percent"] = progress * 100.0
			project["construction_days_elapsed"] = minf(elapsed_days, duration_days)
			project["construction_days_remaining"] = maxf(duration_days - elapsed_days, 0.0)
			if progress >= 1.0:
				project["status"] = "completed"
				project["construction_progress_percent"] = 100.0
				project["construction_days_remaining"] = 0.0
				project["completed_at_game_date_unix"] = game_date_unix
				project["construction_completed_at"] = Time.get_datetime_string_from_system(true)
				any_completed = true
		projects.append(project)
	career["campus_buildings"] = projects
	if is_instance_valid(company_campus):
		company_campus.call("update_building_construction_state", projects, game_date_unix)
	if any_completed:
		_save_career()


func _return_from_project_dashboard() -> void:
	if is_instance_valid(project_dashboard):
		project_dashboard.queue_free()
	project_dashboard = null
	if _resume_company_campus_after_phone_app():
		return
	_restore_home_after_standalone_screen()


func _open_staff_from_campus(_staff_screen_id: String) -> void:
	if not is_instance_valid(company_campus):
		return
	_suspend_company_campus_for_phone_app()
	_ensure_staff_data()
	_show_staff_scene()


func _show_world_globe() -> void:
	current_screen = "globe"
	_clear_world()
	_new_screen() # Hide and release the landing-page controls before opening the globe scene.
	var globe_scene := _load_feature_scene(WORLD_GLOBE_SCENE_PATH, "World Globe")
	if globe_scene == null:
		_show_menu()
		return
	world_globe = globe_scene.instantiate() as Node3D
	world_globe.name = "Standalone_Earth_Globe"
	world_globe.connect("back_requested", Callable(self, "_show_menu"))
	add_child(world_globe)



func _build_account_detection_ui(_root: Control, _compact: bool) -> void:
	# Account status is presented only through the shared alert modal.
	# No persistent landing-page footer or separate overlay is created.
	account_status_footer_panel = null
	account_status_dot = null
	account_status_label = null
	account_retry_button = null
	account_detection_overlay = null


func _set_account_detection_state(state: String) -> void:
	account_detection_state = state
	# Apply readiness immediately when the shared account result changes.
	# Never wait for career loading, alert dismissal, or cinematic/text animation.
	_update_landing_button_states()
	var modal := _ensure_confirm_modal()
	if not is_instance_valid(modal):
		return
	match state:
		"checking":
			var content := VBoxContainer.new()
			content.name = "AccountDetectionContent"
			content.add_theme_constant_override("separation", 10)
			var spinner_holder := CenterContainer.new()
			spinner_holder.name = "AccountDetectionSpinnerHolder"
			spinner_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var spinner := AccountDetectionSpinner.new()
			spinner.name = "AccountDetectionSpinner"
			spinner_holder.add_child(spinner)
			content.add_child(spinner_holder)
			var detail := Label.new()
			detail.text = "Checking your Internet connection and saved account."
			detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			detail.add_theme_color_override("font_color", Color("#D6D0C5"))
			content.add_child(detail)
			account_detection_spinner_label = spinner
			modal.show_status_prompt("ACCOUNT DETECTION", "Please wait while Digital World checks your account.", content)
		"loading_career":
			var content := VBoxContainer.new()
			content.name = "AccountCareerLoadingContent"
			content.add_theme_constant_override("separation", 10)
			var spinner_holder := CenterContainer.new()
			spinner_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var spinner := AccountDetectionSpinner.new()
			spinner.name = "AccountCareerLoadingSpinner"
			spinner_holder.add_child(spinner)
			content.add_child(spinner_holder)
			var detail := Label.new()
			detail.text = "Account verified. Loading your saved career and company data..."
			detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			detail.add_theme_color_override("font_color", Color("#D6D0C5"))
			content.add_child(detail)
			account_detection_spinner_label = spinner
			modal.show_status_prompt("LOADING YOUR CAREER", "Your account is connected. Please wait while your Digital World career is prepared.", content)
		"career_unavailable":
			account_detection_spinner_label = null
			modal.show_status_prompt("CAREER UNAVAILABLE", "Logged in as %s, but your saved career could not be loaded. Check your connection and try again." % str(api_client.user_email))
		"authenticated":
			account_detection_spinner_label = null
			modal.show_status_prompt("ACCOUNT CONNECTED", "Logged in as %s\nYour account and saved career are ready." % str(api_client.user_email))
		"no_account":
			account_detection_spinner_label = null
			modal.show_status_prompt("NO SAVED ACCOUNT", "No saved account was found on this device. Choose ACCOUNT to sign in or create an account.")
		"offline", "offline_authenticated":
			account_detection_spinner_label = null
			var message := "Digital World could not reach its online service. Your device may still have Internet access. The game will retry automatically."
			if state == "offline_authenticated":
				message = "Digital World cloud services are temporarily unreachable. Logged in as %s. Your saved session remains on this device." % str(api_client.user_email)
			modal.show_status_prompt("SERVER UNAVAILABLE", message)
		"restored":
			var content := VBoxContainer.new()
			var detail := Label.new()
			detail.text = "The Internet connection is back. Rechecking your saved account..."
			detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			content.add_child(detail)
			modal.show_status_prompt("INTERNET RESTORED", "Your connection is available again.", content)


func _run_account_detection(known_connection: Dictionary = {}) -> void:
	# All callers join the same in-flight operation instead of starting duplicate
	# health checks or refresh-token requests.
	if account_detection_in_flight:
		await account_detection_completed
		return
	account_detection_in_flight = true
	_set_account_detection_state("checking")
	_update_landing_button_states()

	var connection := known_connection
	if connection.is_empty():
		connection = await api_client.check_service_connection(ACCOUNT_CONNECTION_REQUEST_TIMEOUT_SECONDS)
	if not bool(connection.get("ok", false)):
		account_connection_online = false
		if _restore_offline_cached_career():
			_set_account_detection_state("offline_authenticated")
		else:
			_set_account_detection_state("offline")
	else:
		account_connection_online = true
		var session_restored: bool = await api_client.restore_session()
		if session_restored:
			# Keep the same modal active while the authenticated career is fetched
			# and normalized. Account verification and career initialization are one
			# visible startup operation; never show a completed state between them.
			_set_account_detection_state("loading_career")
			await _finish_authenticated_startup(true)
			if account_detection_state == "loading_career":
				_set_account_detection_state("authenticated")
		elif api_client.last_restore_transient_failure and api_client.has_saved_session():
			account_connection_online = false
			if _restore_offline_cached_career():
				_set_account_detection_state("offline_authenticated")
			else:
				_set_account_detection_state("offline")
		else:
			_set_account_detection_state("no_account")

	_update_landing_button_states()
	account_detection_in_flight = false
	account_detection_completed.emit()
	await get_tree().create_timer(0.65).timeout
	if current_screen == "menu" and is_instance_valid(confirm_modal):
		confirm_modal.dismiss()
	if account_detection_state in ["authenticated", "offline_authenticated"]:
		_resume_pending_authenticated_action()


func _on_account_retry_pressed() -> void:
	if account_detection_in_flight or account_connection_poll_running:
		return
	await _run_account_detection()


func _on_account_connection_timer_timeout() -> void:
	if current_screen != "menu" or account_detection_in_flight or account_connection_poll_running:
		return
	account_connection_poll_running = true
	var was_online := account_connection_online
	var connection: Dictionary = await api_client.check_service_connection(ACCOUNT_CONNECTION_REQUEST_TIMEOUT_SECONDS)
	if current_screen == "menu":
		if bool(connection.get("ok", false)):
			account_connection_online = true
			if not was_online:
				_set_account_detection_state("restored")
				_update_landing_button_states()
				await get_tree().create_timer(1.25).timeout
				account_connection_poll_running = false
				await _run_account_detection(connection)
				return
		else:
			account_connection_online = false
			if was_online:
				if api_client.is_authenticated():
					_set_account_detection_state("offline_authenticated")
				else:
					_set_account_detection_state("offline")
	account_connection_poll_running = false



func _update_landing_button_states() -> void:
	for button in landing_menu_buttons:
		if not is_instance_valid(button):
			continue
		var requires_account := bool(button.get_meta("requires_account", true))
		var account_detection_complete := account_detection_state not in ["checking", "restored"]
		var account_available := account_detection_complete or not requires_account
		var enabled := current_screen == "menu" and account_available
		button.disabled = not enabled


func _animate_landing_menu(root: Control, welcome: Control, _command_area: Control, _command_panel: Control) -> void:
	if not is_instance_valid(root) or not is_instance_valid(welcome):
		return

	# Only the promotional copy participates in the cinematic reveal.
	# The menu card is already fully visible at its final size from creation.
	_animate_landing_text_label(welcome.get_node_or_null("Landing_Eyebrow") as Label, 0.62, 0.0, 0.12)
	_animate_landing_text_label(welcome.get_node_or_null("Landing_Hero_Line_One") as Label, 0.78, 0.42, 0.04)
	_animate_landing_text_label(welcome.get_node_or_null("Landing_Hero_Line_Two") as Label, 1.05, 1.08, 0.035)
	_animate_landing_text_label(welcome.get_node_or_null("Landing_Caption_Line_One") as Label, 0.88, 2.18, 0.018)
	_animate_landing_text_label(welcome.get_node_or_null("Landing_Caption_Line_Two") as Label, 1.12, 2.82, 0.016)
	_run_landing_copy_cycle(welcome)


func _animate_landing_text_label(label: Label, duration: float, delay: float, character_interval: float) -> void:
	if not is_instance_valid(label):
		return
	label.visible_characters = 0
	label.modulate.a = 0.0
	var reveal_duration := maxf(duration, float(label.text.length()) * character_interval)
	var reveal := create_tween()
	reveal.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	reveal.tween_interval(delay)
	reveal.set_parallel(true)
	reveal.tween_property(label, "visible_characters", label.text.length(), reveal_duration).set_trans(Tween.TRANS_LINEAR)
	reveal.tween_property(label, "modulate:a", 1.0, minf(0.28, duration * 0.45)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _run_landing_copy_cycle(welcome: Control) -> void:
	var hero_one := welcome.get_node_or_null("Landing_Hero_Line_One") as Label
	var hero_two := welcome.get_node_or_null("Landing_Hero_Line_Two") as Label
	var caption_one := welcome.get_node_or_null("Landing_Caption_Line_One") as Label
	var caption_two := welcome.get_node_or_null("Landing_Caption_Line_Two") as Label
	if not is_instance_valid(hero_one) or not is_instance_valid(hero_two) or not is_instance_valid(caption_one) or not is_instance_valid(caption_two):
		return

	var slides: Array[Dictionary] = [
		{"headline_one": "BUILD YOUR", "headline_two": "TECHNOLOGY EMPIRE.", "caption_one": "Design the devices. Build your company.", "caption_two": "Lead the next generation of mobile technology."},
		{"headline_one": "DREAM BIGGER.", "headline_two": "BUILD WHAT'S NEXT.", "caption_one": "Turn bold ideas into remarkable devices.", "caption_two": "Shape the future of mobile technology."},
		{"headline_one": "FROM WORKSHOP", "headline_two": "TO WORLDWIDE.", "caption_one": "Grow a company from its very first product.", "caption_two": "Create. Innovate. Expand your reach."},
		{"headline_one": "ENGINEER THE", "headline_two": "EXTRAORDINARY.", "caption_one": "Explore hardware, software and design.", "caption_two": "Make every generation of devices your own."},
		{"headline_one": "YOUR VISION.", "headline_two": "YOUR EMPIRE.", "caption_one": "Build teams. Develop products. Lead markets.", "caption_two": "Every great technology company starts somewhere."}
	]
	var slide_index := 1
	while is_instance_valid(welcome) and current_screen == "menu":
		await get_tree().create_timer(5.0).timeout
		if not is_instance_valid(welcome) or current_screen != "menu":
			return
		var fade := create_tween().set_parallel(true)
		for label in [hero_one, hero_two, caption_one, caption_two]:
			if is_instance_valid(label):
				fade.tween_property(label, "modulate:a", 0.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		await fade.finished
		if not is_instance_valid(welcome) or current_screen != "menu":
			return
		var slide: Dictionary = slides[slide_index]
		hero_one.text = str(slide["headline_one"])
		hero_two.text = str(slide["headline_two"])
		caption_one.text = str(slide["caption_one"])
		caption_two.text = str(slide["caption_two"])
		for label in [hero_one, hero_two, caption_one, caption_two]:
			label.visible_characters = 0
			label.modulate.a = 1.0
		_animate_landing_text_label(hero_one, 0.78, 0.0, 0.035)
		_animate_landing_text_label(hero_two, 0.92, 0.34, 0.032)
		_animate_landing_text_label(caption_one, 0.82, 1.02, 0.018)
		_animate_landing_text_label(caption_two, 0.92, 1.42, 0.016)
		slide_index = (slide_index + 1) % slides.size()


func _style_landing_command_button(button: Button, primary: bool) -> void:
	# Restrained amber action on graphite; secondary controls stay neutral steel.
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW
	var base_fill := Color("#805821") if primary else Color("#202326")
	var base_edge := Color("#C99347") if primary else Color("#45484A")
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = base_fill
		if state == "hover":
			style.bg_color = Color("#956A2E") if primary else Color("#2A2E30")
		elif state == "pressed":
			style.bg_color = Color("#61431C") if primary else Color("#181A1C")
		elif state == "disabled":
			style.bg_color = Color("#34302A")
		style.border_color = base_edge
		style.set_border_width_all(1)
		style.border_width_top = 2
		style.set_corner_radius_all(11)
		style.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
		style.shadow_size = 8 if primary else 4
		style.shadow_offset = Vector2(0, 3)
		style.anti_aliasing = true
		style.content_margin_left = 16
		style.content_margin_right = 16
		style.content_margin_top = 10
		style.content_margin_bottom = 10
		button.add_theme_stylebox_override(state, style)
	var text_color := Color("#F2EDE4")
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", text_color)
	button.add_theme_color_override("font_pressed_color", text_color)
	button.add_theme_color_override("font_focus_color", text_color)
	button.add_theme_color_override("font_disabled_color", Color("#A19A8F"))
	_apply_shared_page_typography(button, 15)
	button.add_theme_color_override("font_outline_color", Color("#090A0B"))
	button.add_theme_constant_override("outline_size", 1)

func _style_command_menu_button(button: Button, primary: bool) -> void:
	# Frosted-glass appearance: translucent white surfaces and crisp borders,
	# with no neon glow or coloured drop shadow.
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		if state == "pressed":
			style.bg_color = Color(0.42, 0.32, 0.19, 0.38)
		elif state == "hover":
			style.bg_color = Color(0.96, 0.92, 0.84, 0.28)
		else:
			style.bg_color = Color(0.92, 0.87, 0.76, 0.20) if primary else Color(0.92, 0.87, 0.76, 0.14)
		style.border_color = Color(1.0, 1.0, 1.0, 0.92)
		style.set_border_width_all(2)
		style.border_width_top = 3
		style.set_corner_radius_all(16)
		style.shadow_color = Color(0.0, 0.0, 0.0, 0.10)
		style.shadow_size = 2
		style.shadow_offset = Vector2(0, 1)
		style.anti_aliasing = true
		style.content_margin_left = 26
		style.content_margin_right = 26
		style.content_margin_top = 13
		style.content_margin_bottom = 13
		button.add_theme_stylebox_override(state, style)

	button.add_theme_color_override("font_color", Color("#ffffff"))
	button.add_theme_color_override("font_hover_color", Color("#ffffff"))
	button.add_theme_color_override("font_pressed_color", Color("#EEE9DF"))
	button.add_theme_color_override("font_focus_color", Color("#ffffff"))
	_apply_shared_page_typography(button, 22)
	button.add_theme_color_override("font_outline_color", Color(0.16, 0.13, 0.08, 0.72))
	button.add_theme_constant_override("outline_size", 1)
	button.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
	button.add_theme_constant_override("shadow_offset_x", 0)
	button.add_theme_constant_override("shadow_offset_y", 0)

func _show_auth_screen() -> void:
	# Authentication is collected inside the existing shared alert modal.
	# The landing scene stays alive underneath it; no sign-in page is created.
	if current_screen != "menu" or not is_instance_valid(_ensure_confirm_modal()):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var short_viewport := viewport_size.y < 560.0
	var compact := viewport_size.x < 600.0 or short_viewport
	var stack := VBoxContainer.new()
	stack.name = "AccountAccessForm"
	stack.add_theme_constant_override("separation", 7 if compact else 10)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	stack.add_child(_label("EMAIL ADDRESS", 10, Color("#C8BCA9")))
	auth_email_input = LineEdit.new()
	auth_email_input.placeholder_text = "Enter your email"
	auth_email_input.text = auth_email_draft
	auth_email_input.custom_minimum_size.y = 42 if compact else 48
	auth_email_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auth_email_input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	auth_email_input.text_changed.connect(_on_auth_email_changed)
	_style_line_edit(auth_email_input)
	stack.add_child(auth_email_input)

	stack.add_child(_label("PASSWORD", 10, Color("#C8BCA9")))
	auth_password_input = LineEdit.new()
	auth_password_input.placeholder_text = "At least 8 characters"
	auth_password_input.text = auth_password_draft
	auth_password_input.secret = true
	auth_password_input.custom_minimum_size.y = 42 if compact else 48
	auth_password_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auth_password_input.text_changed.connect(_on_auth_password_changed)
	_style_line_edit(auth_password_input)
	stack.add_child(auth_password_input)

	if auth_mode == "signup":
		stack.add_child(_label("CONFIRM PASSWORD", 10, Color("#C8BCA9")))
		auth_confirm_password_input = LineEdit.new()
		auth_confirm_password_input.placeholder_text = "Enter your password again"
		auth_confirm_password_input.text = auth_confirm_password_draft
		auth_confirm_password_input.secret = true
		auth_confirm_password_input.custom_minimum_size.y = 42 if compact else 48
		auth_confirm_password_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		auth_confirm_password_input.text_changed.connect(_on_auth_confirm_password_changed)
		_style_line_edit(auth_confirm_password_input)
		stack.add_child(auth_confirm_password_input)
	else:
		auth_confirm_password_input = null

	var google := _add_action_button(stack, "CONTINUE WITH GOOGLE", false, _start_google_sign_in)
	google.custom_minimum_size.y = 42 if compact else 48
	var mode_text := "HAVE AN ACCOUNT? SIGN IN" if auth_mode == "signup" else "NEW HERE? CREATE AN ACCOUNT"
	var switch_mode := _add_action_button(stack, mode_text, false, _switch_auth_mode)
	switch_mode.custom_minimum_size.y = 38 if compact else 44
	auth_status_label = _label(auth_error_message, 10, Color("#D2A15C"), HORIZONTAL_ALIGNMENT_CENTER)
	auth_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(auth_status_label)
	auth_error_message = ""

	var auth_content: Control = stack
	if short_viewport:
		var scroll := ScrollContainer.new()
		scroll.name = "AccountAccessScroll"
		scroll.custom_minimum_size.y = 172.0
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		scroll.follow_focus = true
		scroll.add_child(stack)
		auth_content = scroll

	var prompt_title := "CREATE YOUR ACCOUNT" if auth_mode == "signup" else "SIGN IN TO DIGITAL WORLD"
	var prompt_message := "Create an account to save your company online." if auth_mode == "signup" else "Sign in to continue with your company."
	var submit_text := "CREATE ACCOUNT" if auth_mode == "signup" else "SIGN IN"
	confirm_modal.show_custom_prompt(
		prompt_title,
		prompt_message,
		auth_content,
		submit_text,
		Callable(self, "_submit_auth"),
		Callable(self, "_cancel_pending_authenticated_action"),
		true
	)


func _on_auth_email_changed(value: String) -> void:
	auth_email_draft = value


func _on_auth_password_changed(value: String) -> void:
	auth_password_draft = value


func _on_auth_confirm_password_changed(value: String) -> void:
	auth_confirm_password_draft = value

func _switch_auth_mode() -> void:
	if auth_request_pending:
		return
	auth_mode = "signup" if auth_mode == "signin" else "signin"
	_show_auth_screen()


func _submit_auth() -> void:
	if auth_request_pending:
		return
	var email := auth_email_draft.strip_edges()
	var password := auth_password_draft
	if email.is_empty() or not email.contains("@") or password.length() < 8:
		if is_instance_valid(auth_status_label):
			auth_status_label.text = "Enter a valid email address and a password with at least 8 characters."
		return
	if auth_mode == "signup" and auth_confirm_password_draft != password:
		if is_instance_valid(auth_status_label):
			auth_status_label.text = "Your passwords do not match."
		return
	auth_request_pending = true
	if is_instance_valid(auth_status_label):
		auth_status_label.text = "Connecting securely..."
	var response: Dictionary
	if auth_mode == "signup":
		response = await api_client.sign_up(email, password, "")
	else:
		response = await api_client.sign_in(email, password)
	auth_request_pending = false
	if not bool(response.get("ok", false)):
		auth_error_message = str(response.get("error", "Authentication failed."))
		if is_instance_valid(auth_status_label):
			auth_status_label.text = auth_error_message
		return
	if bool(response.get("confirmation_required", false)):
		auth_mode = "signin"
		auth_password_draft = ""
		auth_confirm_password_draft = ""
		pending_authenticated_action = ""
		_show_notice("VERIFY YOUR EMAIL", "Your account has been created. Verify the email address, then choose NEW GAME or CONTINUE and sign in.")
		return
	auth_password_draft = ""
	auth_confirm_password_draft = ""
	await _finish_authenticated_startup()


func _start_google_sign_in() -> void:
	if auth_request_pending:
		return
	auth_request_pending = true
	if is_instance_valid(auth_status_label):
		auth_status_label.text = "Opening Google sign-in..."
	var response: Dictionary = await api_client.google_authenticate(false)
	auth_request_pending = false
	if not bool(response.get("ok", false)):
		auth_error_message = str(response.get("error", "Google sign-in failed."))
		if is_instance_valid(auth_status_label):
			auth_status_label.text = auth_error_message
		return
	await _finish_authenticated_startup()


func _show_account_screen() -> void:
	# Account UI consumes the result of the one shared startup/session check.
	if current_screen != "menu" or not is_instance_valid(_ensure_confirm_modal()):
		return
	if account_detection_in_flight:
		await account_detection_completed
	if not api_client.is_authenticated():
		if account_detection_state in ["offline", "offline_authenticated", "checking", "restored"]:
			_show_notice(
				"SERVER UNAVAILABLE",
				"Digital World could not reach its online account service. Your saved login is preserved and will be checked automatically when the service returns."
			)
			return
		pending_authenticated_action = ""
		auth_mode = "signin"
		_show_auth_screen()
		return
	var compact := get_viewport().get_visible_rect().size.x < 600.0
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var email := _label("SIGNED IN AS  " + api_client.user_email, 14 if compact else 16, Color("#D2A15C"), HORIZONTAL_ALIGNMENT_CENTER)
	email.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	actions.add_child(email)

	var link_google := _add_action_button(actions, "LINK GOOGLE ACCOUNT", true, _link_google_account)
	link_google.custom_minimum_size.y = 52
	link_google.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var sign_out := _add_action_button(actions, "SIGN OUT", false, _sign_out_account)
	sign_out.custom_minimum_size.y = 52
	sign_out.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	confirm_modal.show_custom_prompt(
		"ACCOUNT & SECURITY",
		"Manage the account connected to your company.",
		actions,
		"BACK TO GAME",
		Callable()
	)


func _link_google_account() -> void:
	if auth_request_pending:
		return
	auth_request_pending = true
	var response: Dictionary = await api_client.google_authenticate(true)
	auth_request_pending = false
	if not is_instance_valid(confirm_modal):
		return
	if not bool(response.get("ok", false)):
		confirm_modal.show_notice("GOOGLE LINK FAILED", str(response.get("error", "Google account linking failed.")))
		return
	confirm_modal.show_notice("GOOGLE ACCOUNT LINKED", "Your Google account has been linked successfully.")


func _sign_out_account() -> void:
	if auth_request_pending:
		return
	auth_request_pending = true
	await api_client.sign_out()
	auth_request_pending = false
	career = {}
	auth_email_draft = ""
	auth_password_draft = ""
	auth_confirm_password_draft = ""
	pending_authenticated_action = ""
	if is_instance_valid(confirm_modal):
		confirm_modal.dismiss()
	if current_screen != "menu":
		_show_menu()
	_set_account_detection_state("no_account")
	_update_landing_button_states()


func _ensure_account_for_landing_action(action: String) -> bool:
	# New Game and Continue consume the shared result; they never refresh tokens
	# independently from the startup/account modal.
	if account_detection_in_flight:
		await account_detection_completed
	if action == "continue" and api_client.career_cache_read_only and not career.is_empty():
		return true
	if api_client.is_authenticated():
		return true
	if account_detection_state in ["offline", "offline_authenticated", "checking", "restored"] or not account_connection_online:
		_show_notice(
			"SERVER UNAVAILABLE",
			"Digital World could not reach its online account service. Your saved login is preserved; account detection will retry automatically."
		)
		return false
	pending_authenticated_action = action
	auth_mode = "signin"
	auth_error_message = ""
	_show_auth_screen()
	return false


func _start_new_game() -> void:
	var account_ready: bool = await _ensure_account_for_landing_action("new_game")
	if not account_ready:
		return
	if not career.is_empty():
		_show_confirmation(
			"START A NEW COMPANY?",
			"Starting a new company will permanently delete your current cloud career, including your company, balance, employees, research and all other progress. This cannot be undone.\n\nDo you want to delete it and start again?",
			"DELETE CLOUD CAREER",
			Callable(self, "_reset_saved_game_and_start")
		)
		return
	_begin_fresh_game()


func _reset_saved_game_and_start() -> void:
	var response: Dictionary = await api_client.delete_career()
	if not bool(response.get("ok", false)):
		_show_notice("CLOUD CAREER RESET FAILED", "Your existing online company has not been deleted. " + str(response.get("error", "")))
		return
	_begin_fresh_game()


func _begin_fresh_game() -> void:
	career = {}
	selected_logo_id = 1
	game_date_unix = GAME_START_DATE_UNIX
	game_clock_paused = false
	last_saved_game_day = -1
	_clear_world()
	_show_profile()


func _show_profile() -> void:
	current_screen = "profile"
	_clear_world()
	var root := _new_screen()
	root.modulate.a = 0.0

	# Keep the photographic background readable with a soft vignette.
	var vignette := ColorRect.new()
	vignette.name = "CompanySetupVignette"
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vignette_shader := Shader.new()
	vignette_shader.code = """
shader_type canvas_item;
void fragment() {
	vec2 p = SCREEN_UV - vec2(0.5);
	float edge = smoothstep(0.22, 0.88, length(p));
	float top_shade = smoothstep(0.0, 0.75, SCREEN_UV.y) * 0.12;
	COLOR = vec4(vec3(0.0), edge * 0.42 + top_shade);
}
"""
	var vignette_material := ShaderMaterial.new()
	vignette_material.shader = vignette_shader
	vignette.material = vignette_material
	root.add_child(vignette)

	var viewport_size := get_viewport().get_visible_rect().size
	var compact := viewport_size.x < 820.0 or viewport_size.y < 560.0
	var frame := MarginContainer.new()
	frame.name = "CompanySetupFrame"
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.add_theme_constant_override("margin_left", 18 if compact else 48)
	frame.add_theme_constant_override("margin_right", 18 if compact else 48)
	frame.add_theme_constant_override("margin_top", 18 if compact else 28)
	frame.add_theme_constant_override("margin_bottom", 18 if compact else 28)
	root.add_child(frame)

	var layout: BoxContainer
	if compact:
		var scroll := ScrollContainer.new()
		scroll.name = "CompanySetupScroll"
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		scroll.follow_focus = true
		frame.add_child(scroll)
		var stacked := VBoxContainer.new()
		stacked.name = "CompanySetupContent"
		stacked.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stacked.add_theme_constant_override("separation", 22)
		scroll.add_child(stacked)
		layout = stacked
	else:
		var split := HBoxContainer.new()
		split.name = "CompanySetupLayout"
		split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		split.size_flags_vertical = Control.SIZE_EXPAND_FILL
		split.add_theme_constant_override("separation", 24)
		frame.add_child(split)
		layout = split

	# Left side mirrors the landing page's brand and welcome hierarchy.
	var showcase := VBoxContainer.new()
	showcase.name = "CompanySetupShowcase"
	showcase.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	showcase.size_flags_vertical = Control.SIZE_EXPAND_FILL
	showcase.size_flags_stretch_ratio = 1.35
	showcase.add_theme_constant_override("separation", 7)
	layout.add_child(showcase)

	if not compact:
		var showcase_spacer := Control.new()
		showcase_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		showcase.add_child(showcase_spacer)

	var welcome := VBoxContainer.new()
	welcome.name = "CompanySetupWelcome"
	welcome.add_theme_constant_override("separation", 9)
	showcase.add_child(welcome)
	welcome.add_child(_label("YOUR COMPANY. YOUR LEGACY.", 10 if compact else 11, Color("#BFA579")))
	var welcome_title := _label("BUILD THE\nNEXT GENERATION.", 27 if compact else 36, Color("#f4f6fa"))
	welcome_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_menu_3d_label(welcome_title, 1)
	welcome.add_child(welcome_title)
	var welcome_caption := _label(
		"Put your name behind the technology.\nChoose an identity and establish your company.",
		13 if compact else 15,
		Color("#CFC7BA")
	)
	welcome_caption.add_theme_constant_override("line_separation", 4)
	welcome.add_child(welcome_caption)

	if compact:
		var lower_spacer := Control.new()
		lower_spacer.custom_minimum_size.y = 4
		showcase.add_child(lower_spacer)

	# Right side follows the landing menu's single glass command panel.
	var command_area := CenterContainer.new()
	command_area.name = "CompanySetupCommandArea"
	command_area.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if compact:
		command_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		command_area.size_flags_horizontal = Control.SIZE_SHRINK_END
		command_area.custom_minimum_size.x = 0.0 if compact else 440.0
	layout.add_child(command_area)

	var command_panel := PanelContainer.new()
	command_panel.name = "CompanySetupCommandPanel"
	command_panel.custom_minimum_size = Vector2(0.0 if compact else 420.0, 0.0)
	command_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	command_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.035, 0.038, 0.040, 0.92)
	panel_style.border_color = Color(0.58, 0.46, 0.29, 0.62)
	panel_style.set_border_width_all(1)
	panel_style.border_width_top = 2
	panel_style.set_corner_radius_all(20)
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.58)
	panel_style.shadow_size = 28
	panel_style.shadow_offset = Vector2(0, 10)
	panel_style.anti_aliasing = true
	panel_style.content_margin_left = 23 if compact else 26
	panel_style.content_margin_right = 23 if compact else 26
	panel_style.content_margin_top = 22 if compact else 24
	panel_style.content_margin_bottom = 22 if compact else 24
	command_panel.add_theme_stylebox_override("panel", panel_style)
	command_area.add_child(command_panel)

	var menu := VBoxContainer.new()
	menu.name = "CompanySetupForm"
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.add_theme_constant_override("separation", 9)
	command_panel.add_child(menu)
	menu.add_child(_label("CREATE YOUR COMPANY", 21 if compact else 23, Color("#f4f6fa"), HORIZONTAL_ALIGNMENT_CENTER))
	var menu_rule := ColorRect.new()
	menu_rule.custom_minimum_size = Vector2(0, 1)
	menu_rule.color = Color(0.68, 0.50, 0.28, 0.52)
	menu.add_child(menu_rule)

	menu.add_child(_label("FOUNDER NAME", 11, Color("#C8BCA9")))
	full_name_input = LineEdit.new()
	full_name_input.name = "FounderNameInput"
	full_name_input.placeholder_text = "Enter your full name"
	full_name_input.text = str(career.get("full_name", ""))
	full_name_input.custom_minimum_size = Vector2(0, 52)
	full_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_shared_page_typography(full_name_input, 17)
	_style_company_setup_input(full_name_input)
	menu.add_child(full_name_input)

	menu.add_child(_label("COMPANY NAME", 11, Color("#C8BCA9")))
	company_name_input = LineEdit.new()
	company_name_input.name = "CompanyNameInput"
	company_name_input.placeholder_text = "Enter your company name"
	company_name_input.text = str(career.get("company_name", ""))
	company_name_input.custom_minimum_size = Vector2(0, 52)
	company_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_shared_page_typography(company_name_input, 17)
	_style_company_setup_input(company_name_input)
	menu.add_child(company_name_input)

	menu.add_child(_label("COMPANY INSIGNIA", 11, Color("#C8BCA9")))
	selected_logo_id = clampi(int(career.get("logo_id", 1)), 1, 50)
	var preview_panel := PanelContainer.new()
	preview_panel.name = "CompanyInsigniaPreview"
	preview_panel.custom_minimum_size = Vector2(0, 86 if compact else 92)
	preview_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var preview_style := StyleBoxFlat.new()
	preview_style.bg_color = Color(0.42, 0.28, 0.11, 0.16)
	preview_style.border_color = Color(0.72, 0.58, 0.36, 0.34)
	preview_style.set_border_width_all(1)
	preview_style.set_corner_radius_all(13)
	preview_style.content_margin_left = 10
	preview_style.content_margin_right = 10
	preview_style.content_margin_top = 8
	preview_style.content_margin_bottom = 8
	preview_panel.add_theme_stylebox_override("panel", preview_style)
	menu.add_child(preview_panel)

	var preview_row := HBoxContainer.new()
	preview_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_row.alignment = BoxContainer.ALIGNMENT_CENTER
	preview_row.add_theme_constant_override("separation", 13)
	preview_panel.add_child(preview_row)
	insignia_preview = TextureRect.new()
	insignia_preview.name = "SelectedInsigniaTexture"
	insignia_preview.custom_minimum_size = Vector2(68, 68)
	insignia_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	insignia_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	insignia_preview.texture = _company_logo_texture(selected_logo_id)
	preview_row.add_child(insignia_preview)
	var preview_copy := VBoxContainer.new()
	preview_copy.name = "PreviewCopy"
	preview_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_copy.alignment = BoxContainer.ALIGNMENT_CENTER
	preview_copy.add_theme_constant_override("separation", 4)
	preview_copy.add_child(_label("YOUR SELECTED MARK", 9, Color("#D2A15C")))
	var selected_name := _label("%02d / 50  ·  %s" % [selected_logo_id, LOGO_NAMES[selected_logo_id - 1].to_upper()], 12, Color("#f4f6fa"))
	selected_name.name = "SelectedInsigniaName"
	preview_copy.add_child(selected_name)
	preview_row.add_child(preview_copy)

	logo_option = Button.new()
	logo_option.name = "ChangeCompanyInsignia"
	logo_option.text = "CHANGE INSIGNIA  ›"
	logo_option.custom_minimum_size = Vector2(0, 46)
	logo_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_shared_page_typography(logo_option, 14)
	_style_company_glass_button(logo_option)
	logo_option.pressed.connect(_open_logo_picker)
	menu.add_child(logo_option)

	profile_status = _label("", 12, Color("#ffd0a8"))
	profile_status.name = "CompanySetupStatus"
	profile_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu.add_child(profile_status)

	var establish_button := _add_action_button(menu, "ESTABLISH COMPANY  ›", true, _create_company)
	establish_button.custom_minimum_size = Vector2(0, 54)
	establish_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_landing_command_button(establish_button, true)
	var back_button := _add_action_button(menu, "BACK TO MENU", false, _show_menu)
	back_button.custom_minimum_size = Vector2(0, 50)
	back_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_landing_command_button(back_button, false)

	var entrance := create_tween()
	entrance.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	entrance.tween_property(root, "modulate:a", 1.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _style_company_setup_input(field: LineEdit) -> void:
	field.add_theme_color_override("font_color", Color("#EEE9DF"))
	field.add_theme_color_override("font_placeholder_color", Color("#A9A297"))
	field.add_theme_color_override("caret_color", Color("#C58A3A"))
	field.add_theme_color_override("selection_color", Color(0.58, 0.39, 0.16, 0.42))
	for state in ["normal", "focus", "read_only"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#1B1E20")
		style.border_color = Color("#4A4740") if state != "focus" else Color("#C58A3A")
		style.set_border_width_all(1)
		style.set_corner_radius_all(10)
		style.content_margin_left = 13
		style.content_margin_right = 13
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		field.add_theme_stylebox_override(state, style)

func _company_logo_texture(logo_id: int) -> AtlasTexture:
	var atlas := load("res://assets/company_logos.svg") as Texture2D
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	var index := clampi(logo_id, 1, 50) - 1
	texture.region = Rect2(Vector2((index % 10) * 100, floori(float(index) / 10.0) * 100), Vector2(100, 100))
	return texture


func _open_logo_picker() -> void:
	if is_instance_valid(logo_picker_layer):
		logo_picker_layer.queue_free()

	logo_picker_layer = Control.new()
	logo_picker_layer.name = "CompanyInsigniaSelection"
	logo_picker_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(logo_picker_layer)

	var viewport_size := get_viewport().get_visible_rect().size
	var compact := viewport_size.x < 760.0 or viewport_size.y < 560.0
	var side_margin := 18.0 if compact else 34.0
	var top_margin := 12.0 if compact else 22.0
	var bottom_margin := 12.0 if compact else 22.0
	var grid_gap := 4 if compact else 7
	var available_width := maxf(1.0, viewport_size.x - side_margin * 2.0)
	var header_space := 78.0 if compact else 108.0
	var footer_space := 46.0 if compact else 58.0
	var grid_area_height := maxf(64.0, viewport_size.y - top_margin - bottom_margin - header_space - footer_space - 24.0)

	# Pick the column count that gives all 50 marks the largest possible square footprint.
	# This makes the complete selection fit on screen without a scroll container.
	var columns := 2
	var tile_size := 1
	for candidate_columns in range(2, 15):
		var candidate_rows := int(ceil(50.0 / float(candidate_columns)))
		var width_fit := int(floor((available_width - grid_gap * (candidate_columns - 1)) / candidate_columns))
		var height_fit := int(floor((grid_area_height - grid_gap * (candidate_rows - 1)) / candidate_rows))
		var candidate_size := mini(104, mini(maxi(1, width_fit), maxi(1, height_fit)))
		if candidate_size > tile_size:
			columns = candidate_columns
			tile_size = candidate_size

	var rows := int(ceil(50.0 / float(columns)))
	var grid_width := float(columns * tile_size + (columns - 1) * grid_gap)
	var grid_height := float(rows * tile_size + (rows - 1) * grid_gap)

	# Match Settings and Exit: a dedicated graphite screen with centred content.
	var scrim := ColorRect.new()
	scrim.name = "InsigniaDarkScreen"
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.004, 0.004, 0.004, 0.90)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	logo_picker_layer.add_child(scrim)

	var center := CenterContainer.new()
	center.name = "InsigniaDirectContent"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_left = side_margin
	center.offset_right = -side_margin
	center.offset_top = top_margin
	center.offset_bottom = -bottom_margin
	logo_picker_layer.add_child(center)

	var stack := VBoxContainer.new()
	stack.name = "InsigniaScreenLayout"
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stack.custom_minimum_size.x = minf(1240.0, available_width)
	stack.add_theme_constant_override("separation", 8 if compact else 12)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(stack)

	var accent := ColorRect.new()
	accent.name = "InsigniaAccent"
	accent.custom_minimum_size = Vector2(76 if compact else 96, 3)
	accent.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	accent.color = Color("#D2A15C")
	stack.add_child(accent)

	var eyebrow := _label("DIGITAL WORLD MOBILES", 10 if compact else 13, Color("#D2A15C"), HORIZONTAL_ALIGNMENT_CENTER)
	stack.add_child(eyebrow)
	var heading := _label("CHOOSE YOUR INSIGNIA", 22 if compact else 30, Color("#f4f6fa"), HORIZONTAL_ALIGNMENT_CENTER)
	_apply_menu_3d_label(heading, 2)
	stack.add_child(heading)
	var description := _label("50 distinctive marks  ·  Select one to represent your company", 11 if compact else 14, Color("#CEC5B7"), HORIZONTAL_ALIGNMENT_CENTER)
	stack.add_child(description)

	# This fixed-height viewport is intentionally non-scrollable; every logo is visible.
	var grid_viewport := ScrollContainer.new()
	grid_viewport.name = "InsigniaGridViewport"
	grid_viewport.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_viewport.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid_viewport.custom_minimum_size = Vector2(0.0, grid_height)
	grid_viewport.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	grid_viewport.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	grid_viewport.follow_focus = false
	grid_viewport.clip_contents = true
	logo_picker_scroll = grid_viewport
	logo_picker_panel = logo_picker_layer
	stack.add_child(grid_viewport)

	var grid_alignment := CenterContainer.new()
	grid_alignment.name = "InsigniaGridAlignment"
	grid_alignment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_alignment.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_viewport.add_child(grid_alignment)

	var grid := GridContainer.new()
	grid.name = "InsigniaGrid"
	grid.columns = columns
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.custom_minimum_size = Vector2(grid_width, grid_height)
	grid.add_theme_constant_override("h_separation", grid_gap)
	grid.add_theme_constant_override("v_separation", grid_gap)
	logo_picker_grid = grid
	grid_alignment.add_child(grid)

	for index in range(50):
		var logo_id := index + 1
		var option := Button.new()
		option.name = "InsigniaOption_%02d" % logo_id
		option.custom_minimum_size = Vector2(tile_size, tile_size)
		option.toggle_mode = false
		option.focus_mode = Control.FOCUS_NONE
		option.mouse_filter = Control.MOUSE_FILTER_IGNORE
		option.mouse_default_cursor_shape = Control.CURSOR_ARROW
		option.clip_contents = true
		option.flat = true
		var no_style := StyleBoxEmpty.new()
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			option.add_theme_stylebox_override(state, no_style)

		var logo_center := CenterContainer.new()
		logo_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		logo_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mark := TextureRect.new()
		var mark_size := mini(84, maxi(1, int(tile_size * 0.84)))
		mark.custom_minimum_size = Vector2(mark_size, mark_size)
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.texture = _company_logo_texture(logo_id)
		logo_center.add_child(mark)
		option.add_child(logo_center)
		grid.add_child(option)

	var footer := Button.new()
	footer.name = "InsigniaCancelButton"
	footer.text = "CANCEL"
	footer.custom_minimum_size = Vector2(0.0, 38 if compact else 46)
	footer.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	footer.focus_mode = Control.FOCUS_NONE
	footer.mouse_default_cursor_shape = Control.CURSOR_ARROW
	footer.pressed.connect(_close_logo_picker)
	_style_landing_command_button(footer, false)
	_apply_shared_page_typography(footer, 13 if compact else 16)
	stack.add_child(footer)


func _style_company_glass_button(button: Button, _selected: bool = false) -> void:
	# Satin graphite surface with a narrow warm-metal edge.
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#25292B")
	style.border_color = Color("#6B5637")
	style.set_border_width_all(1)
	style.border_width_top = 2
	style.set_corner_radius_all(12)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	style.shadow_size = 7
	style.shadow_offset = Vector2(0, 3)
	style.anti_aliasing = true
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color("#EEE9DF"))
	button.add_theme_color_override("font_hover_color", Color("#F2EDE4"))
	button.add_theme_color_override("font_pressed_color", Color("#F2EDE4"))
	button.add_theme_color_override("font_focus_color", Color("#F2EDE4"))
	button.add_theme_color_override("font_disabled_color", Color("#A19A8F"))
	button.add_theme_color_override("font_outline_color", Color("#090A0B"))
	button.add_theme_constant_override("outline_size", 0)
	button.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))


func _input(event: InputEvent) -> void:
	if not is_instance_valid(logo_picker_layer) or not is_instance_valid(logo_picker_panel):
		return

	var panel_rect := logo_picker_panel.get_global_rect()
	var viewport := get_viewport()

	# Desktop mouse input is handled here, not by the logo tile Controls.
	if event is InputEventMouseButton and not OS.has_feature("android"):
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN or event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if event.pressed and is_instance_valid(logo_picker_scroll) and logo_picker_scroll.get_global_rect().has_point(event.position):
				var direction := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
				var target := clampi(logo_picker_scroll.scroll_vertical + direction * 132, 0, _logo_picker_max_scroll())
				_animate_logo_picker_scroll(target, 0.22)
				viewport.set_input_as_handled()
			return

		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if not panel_rect.has_point(event.position):
					_close_logo_picker()
					viewport.set_input_as_handled()
					return
				logo_picker_mouse_logo_id = _logo_picker_logo_at(event.position)
				if logo_picker_mouse_logo_id > 0:
					viewport.set_input_as_handled()
			else:
				if logo_picker_mouse_logo_id > 0:
					var released_logo_id := _logo_picker_logo_at(event.position)
					if released_logo_id == logo_picker_mouse_logo_id:
						_select_company_logo(released_logo_id)
					viewport.set_input_as_handled()
				logo_picker_mouse_logo_id = 0
		return

	# Android touch input is tracked before GUI dispatch. A drag moves the grid;
	# a short tap selects a logo only when it starts and ends on that same tile.
	if event is InputEventScreenTouch:
		if event.pressed:
			if not panel_rect.has_point(event.position):
				_close_logo_picker()
				viewport.set_input_as_handled()
				return
			if is_instance_valid(logo_picker_scroll) and logo_picker_scroll.get_global_rect().has_point(event.position):
				logo_picker_touch_index = event.index
				logo_picker_touch_start = event.position
				logo_picker_touch_dragging = false
				logo_picker_touch_velocity_y = 0.0
				logo_picker_touch_logo_id = _logo_picker_logo_at(event.position)
				viewport.set_input_as_handled()
		else:
			if event.index == logo_picker_touch_index:
				if logo_picker_touch_dragging:
					var fling_distance := clampf(logo_picker_touch_velocity_y * 0.10, -420.0, 420.0)
					var target := clampi(roundi(float(logo_picker_scroll.scroll_vertical) - fling_distance), 0, _logo_picker_max_scroll())
					_animate_logo_picker_scroll(target, 0.24)
				else:
					var released_logo_id := _logo_picker_logo_at(event.position)
					if logo_picker_touch_logo_id > 0 and released_logo_id == logo_picker_touch_logo_id:
						_select_company_logo(released_logo_id)
				viewport.set_input_as_handled()
				logo_picker_touch_index = -1
				logo_picker_touch_dragging = false
				logo_picker_touch_velocity_y = 0.0
				logo_picker_touch_logo_id = 0

	elif event is InputEventScreenDrag and event.index == logo_picker_touch_index:
		if not logo_picker_touch_dragging and logo_picker_touch_start.distance_to(event.position) >= 9.0:
			logo_picker_touch_dragging = true
		if logo_picker_touch_dragging and is_instance_valid(logo_picker_scroll):
			logo_picker_scroll.scroll_vertical = clampi(logo_picker_scroll.scroll_vertical - roundi(event.relative.y), 0, _logo_picker_max_scroll())
			logo_picker_touch_velocity_y = event.velocity.y
			viewport.set_input_as_handled()


func _logo_picker_logo_at(local_position: Vector2) -> int:
	if not is_instance_valid(logo_picker_grid):
		return 0
	for index in range(logo_picker_grid.get_child_count()):
		var tile := logo_picker_grid.get_child(index) as Control
		if is_instance_valid(tile) and tile.get_global_rect().has_point(local_position):
			return index + 1
	return 0

func _logo_picker_max_scroll() -> int:
	if not is_instance_valid(logo_picker_scroll):
		return 0
	var bar := logo_picker_scroll.get_v_scroll_bar()
	return maxi(0, roundi(bar.max_value - bar.page))


func _animate_logo_picker_scroll(target: int, duration: float) -> void:
	if not is_instance_valid(logo_picker_scroll):
		return
	if is_instance_valid(logo_picker_scroll_tween) and logo_picker_scroll_tween.is_running():
		logo_picker_scroll_tween.kill()
	logo_picker_scroll_tween = logo_picker_scroll.create_tween()
	logo_picker_scroll_tween.set_trans(Tween.TRANS_QUAD)
	logo_picker_scroll_tween.set_ease(Tween.EASE_OUT)
	logo_picker_scroll_tween.tween_property(logo_picker_scroll, "scroll_vertical", target, duration)

func _logo_option_style(selected: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.44, 0.28, 0.11, 0.42) if selected else Color(0.12, 0.13, 0.14, 0.22)
	style.border_color = Color(0.80, 0.64, 0.40, 0.74) if selected else Color(0.44, 0.44, 0.41, 0.40)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.shadow_size = 0
	style.content_margin_left = 5
	style.content_margin_right = 5
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style

func _select_company_logo(logo_id: int) -> void:
	selected_logo_id = clampi(logo_id, 1, 50)
	logo_option.text = "CHANGE INSIGNIA  ›"
	insignia_preview.texture = _company_logo_texture(selected_logo_id)
	var preview_row := insignia_preview.get_parent()
	var preview_copy := preview_row.get_node_or_null("PreviewCopy/SelectedInsigniaName") as Label
	if is_instance_valid(preview_copy):
		preview_copy.text = "%02d / 50  ·  %s" % [selected_logo_id, LOGO_NAMES[selected_logo_id - 1].to_upper()]
	_close_logo_picker()


func _close_logo_picker() -> void:
	if is_instance_valid(logo_picker_scroll_tween) and logo_picker_scroll_tween.is_running():
		logo_picker_scroll_tween.kill()
	if is_instance_valid(logo_picker_layer):
		logo_picker_layer.queue_free()
	logo_picker_layer = null
	logo_picker_panel = null
	logo_picker_grid = null
	logo_picker_scroll = null
	logo_picker_touch_index = -1
	logo_picker_touch_dragging = false
	logo_picker_touch_velocity_y = 0.0
	logo_picker_touch_logo_id = 0
	logo_picker_mouse_logo_id = 0

func _create_company() -> void:
	var founder := full_name_input.text.strip_edges()
	var company := company_name_input.text.strip_edges()
	if founder.is_empty() or company.is_empty():
		profile_status.text = "Enter both your full name and company name."
		return
	career["full_name"] = founder
	career["company_name"] = company
	career["logo_id"] = selected_logo_id
	_normalize_phone_identity()
	if not career.has("balance"):
		career["balance"] = STARTING_COMPANY_BALANCE
	if not career.has("fence_level"):
		career["fence_level"] = 1
	if not career.has("fence_section_index"):
		career["fence_section_index"] = 0
	if not career.has("pending_fence_upgrade"):
		career["pending_fence_upgrade"] = {}
	career.erase("owned_security_buildings")
	career.erase("pending_security_building")
	if not career.has("development_start_balance_applied"):
		career["development_start_balance_applied"] = true
	if not career.has("game_date_unix"):
		game_date_unix = GAME_START_DATE_UNIX
		career["game_date_unix"] = game_date_unix
	if not career.has("game_clock_paused"):
		game_clock_paused = false
		career["game_clock_paused"] = false
	if not career.has("last_payroll_billed_month"):
		career["last_payroll_billed_month"] = _get_game_month_key(game_date_unix)
	_ensure_staff_data()
	_get_research_manager_script().ensure_state(career)
	if str(career.get("created_at", "")).is_empty():
		career["created_at"] = Time.get_datetime_string_from_system(true)
	profile_status.text = "Creating your company online..."
	var response: Dictionary = await api_client.create_career(career)
	if not bool(response.get("ok", false)):
		profile_status.text = "Your company could not be saved online. " + str(response.get("error", "Check your connection and try again."))
		return
	var wrapper: Dictionary = response.get("data", {})
	var rows: Variant = wrapper.get("data", [])
	if rows is Array and not rows.is_empty() and rows[0] is Dictionary:
		career["career_id"] = str(rows[0].get("id", ""))
	if api_client.career_id.is_empty():
		profile_status.text = "The server did not confirm your new company record. Please try again."
		return
	_show_city()

func _show_city() -> void:
	# Generate the campus from the initial career preparation screen.
	campus_loading_finish_started = false
	campus_loading_progress_value = 0.0
	_show_campus_loading_screen()
	await RenderingServer.frame_post_draw
	if not api_client.career_cache_read_only:
		_process_pending_monthly_expenses()
	_show_home_scene()


func _load_game_pressed() -> void:
	var account_ready: bool = await _ensure_account_for_landing_action("continue")
	if not account_ready:
		return
	if career.is_empty() or str(career.get("company_name", "")).is_empty():
		_show_notice("NO CLOUD COMPANY", "No company career is saved to your account yet. Choose NEW GAME to create one.")
		return
	if api_client.career_cache_read_only and not offline_cache_continue_confirmed:
		offline_cache_continue_confirmed = true
		_show_notice(
			"CACHED CAREER - READ ONLY",
			"Digital World restored your last verified career from this device. This temporary copy is read-only until cloud services reconnect. Tap CONTINUE again after closing this notice to enter."
		)
		return
	_show_city()


func _apply_home_bold_typography(control: Control, font_size: int) -> void:
	var stix_font := FontVariation.new()
	stix_font.base_font = load("res://assets/fonts/STIXTwoText[wght].ttf")
	stix_font.variation_embolden = 1.1
	control.add_theme_font_override("font", stix_font)
	control.add_theme_font_size_override("font_size", font_size)


func _apply_home_button_typography(button: Control, font_size: int) -> void:
	# Use the project STIX variable font explicitly and strengthen its weight
	# without changing any button dimensions, layout, or visual styling.
	var stix_font := FontVariation.new()
	stix_font.base_font = load("res://assets/fonts/STIXTwoText[wght].ttf")
	stix_font.variation_embolden = 0.7
	button.add_theme_font_override("font", stix_font)
	button.add_theme_font_size_override("font_size", font_size)


func _format_game_date(timestamp: float) -> String:
	var date := Time.get_datetime_dict_from_unix_time(floori(timestamp))
	var day := int(date["day"])
	var suffix := "th"
	if day % 100 < 11 or day % 100 > 13:
		match day % 10:
			1: suffix = "st"
			2: suffix = "nd"
			3: suffix = "rd"
	var month_names := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%d%s %s %04d" % [day, suffix, month_names[int(date["month"]) - 1], int(date["year"])]


func _format_count(amount: int) -> String:
	var digits := str(maxi(amount, 0))
	var formatted := ""
	for index in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			formatted += ","
		formatted += digits.substr(index, 1)
	return formatted


func _format_balance(amount: float) -> String:
	var digits := str(roundi(amount))
	var formatted := ""
	for index in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			formatted += ","
		formatted += digits.substr(index, 1)
	return "$" + formatted


func _update_home_status_bar() -> void:
	var company_name := str(career.get("company_name", "YOUR COMPANY"))
	var balance_text := _format_balance(float(career.get("balance", 10000000.0)))
	var date_text := _format_game_date(game_date_unix)
	if is_instance_valid(home_date_label) and home_date_label.text != date_text:
		home_date_label.text = date_text
	if is_instance_valid(home_balance_label) and home_balance_label.text != balance_text:
		home_balance_label.text = balance_text
	if is_instance_valid(home_company_label):
		if home_company_label.text != company_name:
			home_company_label.text = company_name
		if home_company_label.tooltip_text != company_name:
			home_company_label.tooltip_text = company_name
	if is_instance_valid(home_time_button):
		var clock_text := "▶  PLAY" if game_clock_paused else "Ⅱ  PAUSE"
		if home_time_button.text != clock_text:
			home_time_button.text = clock_text
	if is_instance_valid(company_campus):
		company_campus.call("update_career_hud", company_name, balance_text, date_text, game_clock_paused)


func _show_finance_toast(amount: float, activity: String) -> void:
	# Attach the floating text to whichever balance display is currently visible:
	# the Home status card or the campus balance display.
	var toast_parent: Control
	var toast_y := 68.0
	if is_instance_valid(home_balance_label) and home_balance_label.is_visible_in_tree():
		toast_parent = home_balance_label.get_parent() as Control
	if not is_instance_valid(toast_parent):
		return
	if is_instance_valid(home_finance_toast_tween):
		home_finance_toast_tween.kill()
	if is_instance_valid(home_finance_toast):
		home_finance_toast.queue_free()

	var received := amount >= 0.0
	var toast := Label.new()
	toast.name = "Home_Financial_Activity_Toast"
	toast.z_index = 100
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.custom_minimum_size = Vector2(230.0, 38.0)
	toast.size = Vector2(230.0, 38.0)
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.position = Vector2(-115.0, toast_y)
	toast.modulate.a = 0.0
	toast.text = ("+" if received else "−") + _format_balance(absf(amount)) + "  ·  " + activity
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast.add_theme_font_size_override("font_size", 13)
	toast.add_theme_color_override("font_color", Color("#baffdf") if received else Color("#ffd0ca"))
	toast.clip_text = true
	toast.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	toast_parent.add_child(toast)
	home_finance_toast = toast

	home_finance_toast_tween = create_tween()
	home_finance_toast_tween.set_trans(Tween.TRANS_CUBIC)
	home_finance_toast_tween.set_ease(Tween.EASE_OUT)
	home_finance_toast_tween.tween_property(toast, "position:y", toast_y + 6.0, 0.16)
	home_finance_toast_tween.parallel().tween_property(toast, "modulate:a", 1.0, 0.16)
	home_finance_toast_tween.tween_interval(1.8)
	home_finance_toast_tween.set_ease(Tween.EASE_IN)
	home_finance_toast_tween.tween_property(toast, "modulate:a", 0.0, 0.22)
	home_finance_toast_tween.tween_callback(func():
		if is_instance_valid(toast):
			toast.queue_free()
		if home_finance_toast == toast:
			home_finance_toast = null
	)


func _toggle_game_clock() -> void:
	game_clock_paused = not game_clock_paused
	career["game_clock_paused"] = game_clock_paused
	_save_career()
	_update_home_status_bar()


func _show_campus_loading_screen() -> void:
	var root := _new_screen()
	# The campus preparation overlay is a global modal surface. Keep it above
	# every other CanvasLayer so a prepared scene can never draw through it.
	if is_instance_valid(ui_layer):
		ui_layer.layer = RenderingServer.CANVAS_LAYER_MAX
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	# Keep the preparation screen fully visible on its very first rendered frame.
	root.modulate.a = 1.0

	var viewport_size := get_viewport().get_visible_rect().size
	var compact := viewport_size.y < 540.0 or viewport_size.x < 920.0
	var content_width := minf(620.0, maxf(270.0, viewport_size.x - (56.0 if compact else 88.0)))

	# The preparation page uses the graphite atmosphere and subtle warm-metal
	# accent shared by the landing and company setup screens.
	var background := ColorRect.new()
	background.name = "Campus_Preparation_Background"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background_shader := Shader.new()
	background_shader.code = """
shader_type canvas_item;
void fragment() {
	vec2 p = UV - vec2(0.5);
	vec2 stretched = p * vec2(1.0, 1.25);
	float glow = exp(-dot(stretched, stretched) * 5.0);
	float edge = smoothstep(0.12, 0.82, length(p));
	vec3 graphite = vec3(0.075, 0.078, 0.080);
	vec3 deep = vec3(0.012, 0.014, 0.015);
	vec3 base = mix(graphite, deep, edge * 0.88);
	base += vec3(0.035, 0.022, 0.008) * glow;
	COLOR = vec4(base, 1.0);
}
"""
	var background_material := ShaderMaterial.new()
	background_material.shader = background_shader
	background.material = background_material
	root.add_child(background)

	var center := CenterContainer.new()
	center.name = "Campus_Preparation_Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	var content := VBoxContainer.new()
	content.name = "Campus_Preparation_Content"
	content.custom_minimum_size = Vector2(content_width, 0.0)
	content.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 10 if compact else 15)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.modulate.a = 0.0
	content.pivot_offset = Vector2(content_width * 0.5, 132.0 if compact else 154.0)
	center.add_child(content)

	var accent := ColorRect.new()
	accent.name = "Preparation_Accent"
	accent.custom_minimum_size = Vector2(96.0, 4.0)
	accent.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	accent.color = Color("#D2A15C")
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(accent)

	var brand := Label.new()
	brand.text = "DIGITAL WORLD MOBILES"
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_home_button_typography(brand, 16 if compact else 18)
	brand.add_theme_color_override("font_color", Color("#C8BCA9"))
	brand.add_theme_color_override("font_outline_color", Color("#080A0A"))
	brand.add_theme_constant_override("outline_size", 1)
	content.add_child(brand)

	var title := Label.new()
	title.name = "Preparation_Title"
	title.text = "PREPARING YOUR CAMPUS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(0.0, 58.0 if compact else 70.0)
	_apply_home_button_typography(title, 29 if compact else 36)
	title.add_theme_color_override("font_color", Color("#f5f8fc"))
	title.add_theme_color_override("font_outline_color", Color("#080A0A"))
	title.add_theme_constant_override("outline_size", 2)
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.025, 0.008, 0.9))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 3)
	content.add_child(title)

	var company_label := Label.new()
	company_label.name = "Preparation_Company"
	company_label.text = str(career.get("company_name", "YOUR COMPANY"))
	company_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	company_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	company_label.custom_minimum_size = Vector2(0.0, 34.0)
	_apply_home_button_typography(company_label, 20 if compact else 23)
	company_label.add_theme_color_override("font_color", Color("#E5DFD4"))
	company_label.add_theme_color_override("font_outline_color", Color("#080A0A"))
	company_label.add_theme_constant_override("outline_size", 1)
	content.add_child(company_label)

	var loading_status_label_new := Label.new()
	loading_status_label = loading_status_label_new
	loading_status_label.name = "Preparation_Status"
	loading_status_label.text = "Initializing game..."
	loading_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	loading_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	loading_status_label.custom_minimum_size = Vector2(0.0, 42.0)
	_apply_home_button_typography(loading_status_label, 17 if compact else 19)
	loading_status_label.add_theme_color_override("font_color", Color("#F2EDE4"))
	loading_status_label.add_theme_color_override("font_outline_color", Color("#080A0A"))
	loading_status_label.add_theme_constant_override("outline_size", 1)
	content.add_child(loading_status_label)

	var progress_heading := HBoxContainer.new()
	progress_heading.name = "Preparation_Progress_Heading"
	progress_heading.add_theme_constant_override("separation", 8)
	content.add_child(progress_heading)

	var progress_caption := Label.new()
	progress_caption.text = "SETUP PROGRESS"
	progress_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_apply_home_button_typography(progress_caption, 12 if compact else 14)
	progress_caption.add_theme_color_override("font_color", Color("#D2A15C"))
	progress_heading.add_child(progress_caption)

	loading_percent_label = Label.new()
	loading_percent_label.name = "Preparation_Percentage"
	loading_percent_label.text = "0%"
	loading_percent_label.custom_minimum_size = Vector2(58.0, 0.0)
	loading_percent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_apply_home_button_typography(loading_percent_label, 14 if compact else 16)
	loading_percent_label.add_theme_color_override("font_color", Color("#f4f6fa"))
	progress_heading.add_child(loading_percent_label)

	loading_progress_bar = ProgressBar.new()
	loading_progress_bar.name = "Preparation_Progress"
	loading_progress_bar.custom_minimum_size = Vector2(0.0, 12.0 if compact else 14.0)
	loading_progress_bar.min_value = 0.0
	loading_progress_bar.max_value = 100.0
	loading_progress_bar.value = 0.0
	loading_progress_bar.show_percentage = false
	loading_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var progress_track := StyleBoxFlat.new()
	progress_track.bg_color = Color(0.055, 0.060, 0.062, 0.96)
	progress_track.border_color = Color(0.58, 0.46, 0.29, 0.72)
	progress_track.set_border_width_all(1)
	progress_track.set_corner_radius_all(8)
	loading_progress_bar.add_theme_stylebox_override("background", progress_track)
	var progress_fill := StyleBoxFlat.new()
	progress_fill.bg_color = Color("#C58A3A")
	progress_fill.border_color = Color("#E2C58E")
	progress_fill.set_border_width_all(1)
	progress_fill.set_corner_radius_all(8)
	loading_progress_bar.add_theme_stylebox_override("fill", progress_fill)
	content.add_child(loading_progress_bar)

	var footer := Label.new()
	footer.text = "POWERED BY KINGSHALL"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_home_button_typography(footer, 11 if compact else 12)
	footer.add_theme_color_override("font_color", Color("#A19A8F"))
	content.add_child(footer)

	# A restrained entrance and breathing accent keep the screen polished
	# without distracting from the live preparation status.
	var entrance := create_tween()
	entrance.set_parallel(true)
	entrance.tween_property(content, "modulate:a", 1.0, 0.52).set_delay(0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	entrance.tween_property(content, "scale", Vector2.ONE, 0.5).from(Vector2(0.985, 0.985)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	if loading_accent_tween != null and loading_accent_tween.is_running():
		loading_accent_tween.kill()
	loading_accent_tween = create_tween()
	loading_accent_tween.set_loops()
	loading_accent_tween.tween_property(accent, "modulate:a", 0.58, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	loading_accent_tween.tween_property(accent, "modulate:a", 1.0, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _update_campus_loading(message: String, progress: float) -> void:
	_update_campus_loading_absolute(message, maxf(campus_loading_progress_value, clampf(progress, 0.0, 100.0)))


func _update_workspace_startup_loading(
	message: String,
	progress: float,
	stage_start: float,
	stage_end: float,
	global_start: float,
	global_end: float
) -> void:
	var stage_progress := lerpf(stage_start, stage_end, clampf(progress, 0.0, 100.0) / 100.0)
	var global_progress := lerpf(global_start, global_end, stage_progress / 100.0)
	_update_campus_loading_absolute(message, global_progress)


func _update_phone_startup_loading(message: String, progress: float) -> void:
	if message == "Building Phone Creation preview":
		_update_workspace_startup_loading(message, progress, 0.0, 30.0, 3.0, 10.0)
	else:
		_update_workspace_startup_loading(message, progress, 30.0, 100.0, 3.0, 10.0)


func _update_processor_startup_loading(message: String, progress: float) -> void:
	if message == "Building Processor Creation Worksite interface":
		_update_workspace_startup_loading(message, progress, 0.0, 30.0, 11.0, 20.0)
	elif message == "Building processor preview models":
		_update_workspace_startup_loading(message, progress, 30.0, 95.0, 11.0, 20.0)
	else:
		_update_workspace_startup_loading(message, progress, 30.0, 100.0, 11.0, 20.0)


func _update_camera_startup_loading(message: String, progress: float) -> void:
	if message == "Building Camera Worksite preview":
		_update_workspace_startup_loading(message, progress, 0.0, 25.0, 21.0, 30.0)
	else:
		_update_workspace_startup_loading(message, progress, 25.0, 100.0, 21.0, 30.0)


func _update_campus_startup_loading(message: String, progress: float) -> void:
	match message:
		"Preparing campus environment":
			_update_campus_loading_range(message, progress, 38.0, 43.0)
		"Generating campus grounds and landscaping":
			_update_campus_loading_range(message, progress, 43.0, 69.0)
		"Setting up first-person campus controls":
			_update_campus_loading_range(message, progress, 69.0, 74.0)
		_:
			_update_campus_loading_range(message, progress, 38.0, 74.0)


func _update_os_startup_loading(message: String, progress: float) -> void:
	var stage_start := 74.0
	var stage_end := 75.5
	match message:
		"Building OS worksite screen layout":
			stage_start = 74.0
			stage_end = 75.5
		"Preparing handset screen and boot interface":
			stage_start = 75.5
			stage_end = 77.0
		"Preparing handset scene connection":
			stage_start = 77.0
			stage_end = 77.3
		"Building OS worksite controls and navigation":
			stage_start = 77.3
			stage_end = 79.0
		"Generating the default lock screen":
			stage_start = 84.7
			stage_end = 85.2
		"Preparing lock-screen clock styles":
			stage_start = 85.2
			stage_end = 90.8
		"Loading Papirus app catalogue":
			stage_start = 90.8
			stage_end = 91.5
		"Building the One UI homepage and dock":
			stage_start = 91.5
			stage_end = 92.5
		"Building app drawer icons":
			stage_start = 92.5
			stage_end = 96.5
		"Building OS worksite step panels":
			stage_start = 96.5
			stage_end = 100.0
		_:
			var handset_stages := [
				"Building handset studio environment",
				"Setting up handset studio lighting",
				"Preparing handset preview camera",
				"Constructing handset chassis",
				"Building handset glass display",
				"Building handset front hardware",
				"Building handset side controls",
				"Building handset bottom hardware"
			]
			var handset_index := handset_stages.find(message)
			if handset_index >= 0:
				stage_start = 79.0 + float(handset_index) * 0.35
				stage_end = stage_start + 0.35
			else:
				var asset_categories := [
					"app icons", "widgets", "wallpapers", "status bar",
					"quick settings", "notifications", "navigation", "recent apps"
				]
				var asset_index := -1
				for index in range(asset_categories.size()):
					if message == "Indexing " + asset_categories[index] + " assets":
						asset_index = index
						break
				if asset_index >= 0:
					stage_start = 81.8 + float(asset_index) * 0.36
					stage_end = stage_start + 0.36
	_update_campus_loading_range(message, progress, stage_start, stage_end)


func _update_campus_loading_range(message: String, progress: float, range_start: float, range_end: float) -> void:
	var mapped_progress := lerpf(range_start, range_end, clampf(progress, 0.0, 100.0) / 100.0)
	_update_campus_loading_absolute(message, mapped_progress)


func _update_campus_loading_absolute(message: String, progress: float) -> void:
	var safe_progress := clampf(maxf(campus_loading_progress_value, progress), 0.0, 100.0)
	campus_loading_progress_value = safe_progress
	var stage_changed := is_instance_valid(loading_status_label) and loading_status_label.text != message
	if stage_changed:
		if loading_progress_tween != null and loading_progress_tween.is_running():
			loading_progress_tween.kill()
		var status_fade := create_tween()
		status_fade.tween_property(loading_status_label, "modulate:a", 0.35, 0.07)
		status_fade.tween_callback(func():
			if is_instance_valid(loading_status_label):
				loading_status_label.text = message
		)
		status_fade.tween_property(loading_status_label, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if is_instance_valid(loading_percent_label):
		loading_percent_label.text = "%d%%" % roundi(safe_progress)
	if is_instance_valid(loading_progress_bar):
		# Setup batches can report every rendered frame. Apply each value directly
		# so repeatedly restarted tweens cannot hide fast batch-by-batch progress.
		if loading_progress_tween != null and loading_progress_tween.is_running():
			loading_progress_tween.kill()
		loading_progress_tween = null
		loading_progress_bar.value = safe_progress


func _are_career_startup_scenes_ready() -> bool:
	if not is_instance_valid(company_campus):
		return false
	if not bool(company_campus.get_meta("campus_generation_complete", false)):
		return false
	if not is_instance_valid(phone_creation_worksite):
		return false
	if not is_instance_valid(processor_creation_worksite) or not bool(processor_creation_worksite.get("startup_setup_complete")):
		return false
	if not is_instance_valid(camera_creation_worksite) or not bool(camera_creation_worksite.get("startup_setup_complete")):
		return false
	if not bool(phone_creation_worksite.get("startup_setup_complete")):
		return false
	if not is_instance_valid(staff_market_screen) or not is_instance_valid(staff_management_screen):
		return false
	if not is_instance_valid(os_creation_worksite):
		return false
	return bool(os_creation_worksite.get("setup_complete"))


func _finish_campus_loading() -> void:
	if is_instance_valid(os_creation_worksite) and bool(os_creation_worksite.get("setup_complete")):
		if not _os_worksite_snapshot_hit or _os_worksite_snapshot_save_pending:
			if _save_generated_scene_snapshot("os-worksite", os_creation_worksite, _os_worksite_snapshot_values(), OS_WORKSITE_SNAPSHOT_VERSION):
				_os_worksite_snapshot_hit = true
				_os_worksite_snapshot_save_pending = false
				if not _os_worksite_brand_refresh_values.is_empty():
					_smart_cache_mark_runtime_refreshed("career.worksite.os_brand", _os_worksite_brand_refresh_values)
					_os_worksite_brand_refresh_values.clear()
	if campus_loading_finish_started:
		return
	# Do not dismiss preparation until every scene required by the first
	# career session has completed its synchronous construction and OS setup.
	if not _are_career_startup_scenes_ready():
		return
	campus_loading_finish_started = true
	if loading_progress_tween != null and loading_progress_tween.is_running():
		loading_progress_tween.kill()
	loading_progress_tween = null
	if loading_accent_tween != null and loading_accent_tween.is_running():
		loading_accent_tween.kill()
	loading_accent_tween = null

	var preparation_layer := ui_layer
	ui_layer = null
	ui_root = null
	loading_status_label = null
	loading_percent_label = null
	loading_progress_bar = null
	if is_instance_valid(preparation_layer):
		preparation_layer.queue_free()

	company_campus.process_mode = Node.PROCESS_MODE_INHERIT
	company_campus.visible = true
	company_campus.call("set_career_home_overlay_visible", true)
	home_company_label = company_campus.find_child("CampusCompanyName", true, false) as Label
	home_balance_label = company_campus.find_child("CampusBalanceValue", true, false) as Label
	home_date_label = company_campus.find_child("CampusDateValue", true, false) as Label
	home_time_button = company_campus.find_child("CampusGameClockControl", true, false) as Button
	_update_home_status_bar()
	current_screen = "company_campus"

func _show_create_scene() -> void:
	current_screen = "create"

	# Reuse the product page when returning from a product editor.
	if is_instance_valid(create_ui_layer) and is_instance_valid(create_ui_root):
		if is_instance_valid(ui_layer) and ui_layer != create_ui_layer:
			ui_layer.queue_free()
		ui_layer = create_ui_layer
		ui_root = create_ui_root
		ui_layer.show()
		return

	# Keep the generated campus resident but inactive behind this app.
	# It is restored directly when the player returns to Home.
	var root := _new_screen()
	root.name = "CreateProductScreen"
	root.modulate.a = 0.0
	create_ui_layer = ui_layer
	create_ui_root = ui_root

	# Use the shared photographic background as the page backdrop.
	var vignette := ColorRect.new()
	vignette.name = "CreateProductVignette"
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vignette_shader := Shader.new()
	vignette_shader.code = """
shader_type canvas_item;
void fragment() {
	vec2 p = SCREEN_UV - vec2(0.5);
	float edge = smoothstep(0.22, 0.88, length(p));
	float top_shade = smoothstep(0.0, 0.75, SCREEN_UV.y) * 0.12;
	COLOR = vec4(vec3(0.0), edge * 0.42 + top_shade);
}
"""
	var vignette_material := ShaderMaterial.new()
	vignette_material.shader = vignette_shader
	vignette.material = vignette_material
	root.add_child(vignette)

	var viewport_size := get_viewport().get_visible_rect().size
	var compact := viewport_size.x < 820.0 or viewport_size.y < 560.0
	var margin_x := 14 if compact else 48
	var margin_y := 12 if compact else 24
	var frame := MarginContainer.new()
	frame.name = "CreateProductFrame"
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.add_theme_constant_override("margin_left", margin_x)
	frame.add_theme_constant_override("margin_right", margin_x)
	frame.add_theme_constant_override("margin_top", margin_y)
	frame.add_theme_constant_override("margin_bottom", margin_y)
	root.add_child(frame)

	# No ScrollContainer: the back control and all four cards stay on one screen.
	var page := VBoxContainer.new()
	page.name = "CreateProductContent"
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10 if compact else 16)
	frame.add_child(page)

	var top_bar := HBoxContainer.new()
	top_bar.name = "CreateProductTopBar"
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.alignment = BoxContainer.ALIGNMENT_END
	page.add_child(top_bar)

	var back_button := _add_action_button(top_bar, "BACK  ‹", false, _return_to_home)
	back_button.custom_minimum_size = Vector2(94 if compact else 124, 40 if compact else 48)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_style_landing_command_button(back_button, false)
	_apply_shared_page_typography(back_button, 13 if compact else 15)

	var grid := GridContainer.new()
	grid.name = "Create_Category_Grid"
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10 if compact else 18)
	grid.add_theme_constant_override("v_separation", 10 if compact else 18)
	page.add_child(grid)

	var horizontal_page_width := maxf(0.0, viewport_size.x - float(margin_x * 2))
	var card_width := maxf(1.0, (horizontal_page_width - (10.0 if compact else 18.0)) * 0.5)
	var available_grid_height := viewport_size.y - float(margin_y * 2) - (40.0 if compact else 48.0) - (10.0 if compact else 16.0) - (10.0 if compact else 18.0)
	var card_height := maxf(108.0 if compact else 170.0, available_grid_height * 0.5)
	var categories := [
		{"name": "PHONE", "number": "01", "descriptor": "THE FLAGSHIP", "description": "Shape every detail of your smartphone, from its physical design to the experience inside."},
		{"name": "PROCESSOR", "number": "02", "descriptor": "THE PERFORMANCE", "description": "Create the silicon that drives speed, efficiency and the next generation of mobile power."},
		{"name": "OPERATING SYSTEM", "number": "03", "descriptor": "THE EXPERIENCE", "description": "Build the software interface and system components behind your devices."},
		{"name": "CAMERA", "number": "04", "descriptor": "THE IMAGING", "description": "Develop camera systems and imaging technology that capture every detail."}
	]

	for category in categories:
		var card := PanelContainer.new()
		card.name = str(category["name"]).replace(" ", "_") + "_Category_Card"
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(card_width, card_height)
		var card_style := StyleBoxFlat.new()
		card_style.bg_color = Color(0.018, 0.065, 0.039, 0.84)
		card_style.border_color = Color(0.58, 0.46, 0.29, 0.62)
		card_style.set_border_width_all(1)
		card_style.border_width_top = 2
		card_style.set_corner_radius_all(18)
		card_style.shadow_color = Color(0.0, 0.025, 0.008, 0.48)
		card_style.shadow_size = 14
		card_style.shadow_offset = Vector2(0.0, 5.0)
		card_style.anti_aliasing = true
		card_style.content_margin_left = 12 if compact else 22
		card_style.content_margin_right = 12 if compact else 22
		card_style.content_margin_top = 10 if compact else 20
		card_style.content_margin_bottom = 10 if compact else 20
		card.add_theme_stylebox_override("panel", card_style)
		grid.add_child(card)

		var content := VBoxContainer.new()
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_theme_constant_override("separation", 4 if compact else 7)
		card.add_child(content)

		var top_line := HBoxContainer.new()
		top_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_child(top_line)
		var index := _label(str(category["number"]) + "  /  PRODUCT TYPE", 8 if compact else 10, Color("#D2A15C"))
		index.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_line.add_child(index)
		top_line.add_child(_label("✦", 12, Color("#D2A15C")))

		var category_title := _label(str(category["name"]), 15 if compact else 22, Color("#f4f6fa"))
		category_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_apply_menu_3d_label(category_title, 1)
		content.add_child(category_title)
		content.add_child(_label(str(category["descriptor"]), 8 if compact else 10, Color("#BFA579")))

		var divider := ColorRect.new()
		divider.custom_minimum_size = Vector2(0, 1)
		divider.color = Color(0.58, 0.46, 0.29, 0.30)
		content.add_child(divider)

		var description := _label(str(category["description"]), 9 if compact else 13, Color("#CFC7BA"))
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(description)

		var choose := _add_action_button(content, "EXPLORE CATEGORY  ›", true, _on_create_category_pressed.bind(str(category["name"])))
		choose.custom_minimum_size = Vector2(0, 34 if compact else 48)
		choose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_landing_command_button(choose, true)
		_apply_shared_page_typography(choose, 10 if compact else 13)

	var entrance := create_tween()
	entrance.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	entrance.tween_property(root, "modulate:a", 1.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _show_research_scene() -> void:
	current_screen = "research"

	# Keep the generated campus resident but inactive behind this app.
	# It is restored directly when the player returns to Home.
	var root := _new_screen()
	root.name = "ResearchDevelopmentScreen"
	root.modulate.a = 0.0

	# Match the Create Product page: keep the photo visible and avoid a
	# scrolling page or extra headings outside the research cards.
	var vignette := ColorRect.new()
	vignette.name = "ResearchDevelopmentVignette"
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vignette_shader := Shader.new()
	vignette_shader.code = """
shader_type canvas_item;
void fragment() {
	vec2 p = SCREEN_UV - vec2(0.5);
	float edge = smoothstep(0.22, 0.88, length(p));
	float top_shade = smoothstep(0.0, 0.75, SCREEN_UV.y) * 0.12;
	COLOR = vec4(vec3(0.0), edge * 0.42 + top_shade);
}
"""
	var vignette_material := ShaderMaterial.new()
	vignette_material.shader = vignette_shader
	vignette.material = vignette_material
	root.add_child(vignette)

	var viewport_size := get_viewport().get_visible_rect().size
	var compact := viewport_size.x < 820.0 or viewport_size.y < 560.0
	var margin_x := 14 if compact else 48
	var margin_y := 12 if compact else 24
	var frame := MarginContainer.new()
	frame.name = "ResearchDevelopmentFrame"
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.add_theme_constant_override("margin_left", margin_x)
	frame.add_theme_constant_override("margin_right", margin_x)
	frame.add_theme_constant_override("margin_top", margin_y)
	frame.add_theme_constant_override("margin_bottom", margin_y)
	root.add_child(frame)

	var page := VBoxContainer.new()
	page.name = "ResearchDevelopmentContent"
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10 if compact else 16)
	frame.add_child(page)

	var top_bar := HBoxContainer.new()
	top_bar.name = "ResearchDevelopmentTopBar"
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.alignment = BoxContainer.ALIGNMENT_END
	page.add_child(top_bar)

	var back_button := _add_action_button(top_bar, "BACK  ‹", false, _return_home_from_research)
	back_button.custom_minimum_size = Vector2(94 if compact else 124, 40 if compact else 48)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_style_landing_command_button(back_button, false)
	_apply_shared_page_typography(back_button, 13 if compact else 15)

	var grid := GridContainer.new()
	grid.name = "Research_Product_Grid"
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10 if compact else 18)
	grid.add_theme_constant_override("v_separation", 10 if compact else 18)
	page.add_child(grid)

	var horizontal_page_width := maxf(0.0, viewport_size.x - float(margin_x * 2))
	var card_width := maxf(1.0, (horizontal_page_width - (10.0 if compact else 18.0)) * 0.5)
	var available_grid_height := viewport_size.y - float(margin_y * 2) - (40.0 if compact else 48.0) - (10.0 if compact else 16.0) - (10.0 if compact else 18.0)
	var card_height := maxf(108.0 if compact else 170.0, available_grid_height * 0.5)
	var categories := [
		{"name": "PHONE", "number": "01", "descriptor": "DEVICE ENGINEERING", "description": "Research the materials, dimensions and technology behind your next smartphone."},
		{"name": "PROCESSOR", "number": "02", "descriptor": "CHIPSET INNOVATION", "description": "Advance processing power, graphics performance and energy efficiency."},
		{"name": "OPERATING SYSTEM", "number": "03", "descriptor": "SOFTWARE DEVELOPMENT", "description": "Improve the platform, interface and core software experience."},
		{"name": "CAMERA", "number": "04", "descriptor": "IMAGING TECHNOLOGY", "description": "Explore camera modules, sensors and next-generation image processing."}
	]

	for category in categories:
		var card := PanelContainer.new()
		card.name = str(category["name"]).replace(" ", "_") + "_Research_Card"
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(card_width, card_height)
		var card_style := StyleBoxFlat.new()
		card_style.bg_color = Color(0.018, 0.065, 0.039, 0.84)
		card_style.border_color = Color(0.58, 0.46, 0.29, 0.62)
		card_style.set_border_width_all(1)
		card_style.border_width_top = 2
		card_style.set_corner_radius_all(18)
		card_style.shadow_color = Color(0.0, 0.025, 0.008, 0.48)
		card_style.shadow_size = 14
		card_style.shadow_offset = Vector2(0.0, 5.0)
		card_style.anti_aliasing = true
		card_style.content_margin_left = 12 if compact else 22
		card_style.content_margin_right = 12 if compact else 22
		card_style.content_margin_top = 10 if compact else 20
		card_style.content_margin_bottom = 10 if compact else 20
		card.add_theme_stylebox_override("panel", card_style)
		grid.add_child(card)

		var content := VBoxContainer.new()
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_theme_constant_override("separation", 4 if compact else 7)
		card.add_child(content)

		var top_line := HBoxContainer.new()
		top_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_child(top_line)
		var index := _label(str(category["number"]) + "  /  RESEARCH", 8 if compact else 10, Color("#D2A15C"))
		index.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_line.add_child(index)
		top_line.add_child(_label("✦", 12, Color("#D2A15C")))

		var category_title := _label(str(category["name"]), 15 if compact else 22, Color("#f4f6fa"))
		category_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_apply_menu_3d_label(category_title, 1)
		content.add_child(category_title)
		content.add_child(_label(str(category["descriptor"]), 8 if compact else 10, Color("#BFA579")))

		var divider := ColorRect.new()
		divider.custom_minimum_size = Vector2(0, 1)
		divider.color = Color(0.58, 0.46, 0.29, 0.30)
		content.add_child(divider)

		var description := _label(str(category["description"]), 9 if compact else 13, Color("#CFC7BA"))
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(description)

		var explore := _add_action_button(content, "OPEN RESEARCH  ›", true, _on_research_category_pressed.bind(str(category["name"])))
		explore.custom_minimum_size = Vector2(0, 34 if compact else 48)
		explore.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_landing_command_button(explore, true)
		_apply_shared_page_typography(explore, 10 if compact else 13)

	var entrance := create_tween()
	entrance.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	entrance.tween_property(root, "modulate:a", 1.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _on_research_category_pressed(category: String) -> void:
	var selected_category := category.to_upper()
	if selected_category == "PHONE":
		_show_research_allocation_dashboard()
		return
	if selected_category == "CAMERA":
		_show_research_allocation_dashboard(true)
		return
	if selected_category == "PROCESSOR":
		_show_research_allocation_dashboard(false, true)
		return
	_show_notice("RESEARCH", category.capitalize() + " research will be added here.")


func _return_home_from_research() -> void:
	if _resume_company_campus_after_phone_app():
		return
	_restore_home_after_standalone_screen()


func _restore_home_after_standalone_screen() -> void:
	if _resume_company_campus_after_phone_app():
		return
	if not is_instance_valid(company_campus):
		push_error("Cannot return to the career campus because it is not available.")
		return
	company_campus.process_mode = Node.PROCESS_MODE_INHERIT
	company_campus.show()
	company_campus.call("set_career_home_overlay_visible", true)
	current_screen = "company_campus"
	_update_home_status_bar()


func _open_research_from_phone_creation_worksite() -> void:
	if not is_instance_valid(phone_creation_worksite):
		return
	if research_dashboard_return_to_worksite:
		return
	research_dashboard_return_to_camera_worksite = false
	research_dashboard_return_to_processor_worksite = false
	# The worksite runs without the normal screen UI root, so open research in
	# a dedicated top-layer CanvasLayer and restore the same worksite on return.
	phone_creation_worksite.process_mode = Node.PROCESS_MODE_DISABLED
	phone_creation_worksite.hide()
	for child in phone_creation_worksite.get_children():
		if child is CanvasLayer:
			child.hide()
	worksite_research_overlay_layer = CanvasLayer.new()
	worksite_research_overlay_layer.name = "WorksiteResearchOverlay"
	worksite_research_overlay_layer.layer = 100
	add_child(worksite_research_overlay_layer)
	var overlay_root := Control.new()
	overlay_root.name = "WorksiteResearchRoot"
	overlay_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_root.mouse_filter = Control.MOUSE_FILTER_STOP
	worksite_research_overlay_layer.add_child(overlay_root)
	ui_layer = worksite_research_overlay_layer
	ui_root = overlay_root
	research_dashboard_return_to_worksite = true
	_show_research_allocation_dashboard()

func _open_research_from_processor_creation_worksite() -> void:
	if not is_instance_valid(processor_creation_worksite):
		return
	if research_dashboard_return_to_worksite:
		return
	research_dashboard_return_to_camera_worksite = false
	research_dashboard_return_to_processor_worksite = true
	processor_creation_worksite.process_mode = Node.PROCESS_MODE_DISABLED
	processor_creation_worksite.hide()
	for child in processor_creation_worksite.get_children():
		if child is CanvasLayer:
			child.hide()
	worksite_research_overlay_layer = CanvasLayer.new()
	worksite_research_overlay_layer.name = "WorksiteResearchOverlay"
	worksite_research_overlay_layer.layer = 100
	add_child(worksite_research_overlay_layer)
	var overlay_root := Control.new()
	overlay_root.name = "WorksiteResearchRoot"
	overlay_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_root.mouse_filter = Control.MOUSE_FILTER_STOP
	worksite_research_overlay_layer.add_child(overlay_root)
	ui_layer = worksite_research_overlay_layer
	ui_root = overlay_root
	research_dashboard_return_to_worksite = true
	_show_research_allocation_dashboard(false, true)


func _open_research_from_camera_creation_worksite() -> void:
	if not is_instance_valid(camera_creation_worksite):
		return
	if research_dashboard_return_to_worksite:
		return
	research_dashboard_return_to_camera_worksite = true
	research_dashboard_return_to_processor_worksite = false
	camera_creation_worksite.call("set_preview_active", false)
	camera_creation_worksite.process_mode = Node.PROCESS_MODE_DISABLED
	camera_creation_worksite.hide()
	for child in camera_creation_worksite.get_children():
		if child is CanvasLayer:
			child.hide()
	worksite_research_overlay_layer = CanvasLayer.new()
	worksite_research_overlay_layer.name = "WorksiteResearchOverlay"
	worksite_research_overlay_layer.layer = 100
	add_child(worksite_research_overlay_layer)
	var overlay_root := Control.new()
	overlay_root.name = "WorksiteResearchRoot"
	overlay_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_root.mouse_filter = Control.MOUSE_FILTER_STOP
	worksite_research_overlay_layer.add_child(overlay_root)
	ui_layer = worksite_research_overlay_layer
	ui_root = overlay_root
	research_dashboard_return_to_worksite = true
	_show_research_allocation_dashboard(true)



func _show_research_allocation_dashboard(camera_research: bool = false, processor_research: bool = false) -> void:
	if not is_instance_valid(ui_root):
		push_error("Cannot open Research Allocation: the Research screen root is missing.")
		return
	if is_instance_valid(research_allocation_dashboard):
		research_allocation_dashboard.queue_free()
	var dashboard_path := RESEARCH_ALLOCATION_DASHBOARD_SCENE_PATH
	var dashboard_name := "Phone Research Allocation Dashboard"
	if camera_research:
		dashboard_path = CAMERA_RESEARCH_DASHBOARD_SCENE_PATH
		dashboard_name = "Camera Research Allocation Dashboard"
	elif processor_research:
		dashboard_path = PROCESSOR_RESEARCH_DASHBOARD_SCENE_PATH
		dashboard_name = "Processor Research Allocation Dashboard"
	var dashboard_scene := _load_feature_scene(dashboard_path, dashboard_name)
	if dashboard_scene == null:
		return
	research_allocation_dashboard = dashboard_scene.instantiate() as Control
	if not is_instance_valid(research_allocation_dashboard):
		push_error("Could not instantiate the %s Research Allocation Dashboard." % ("Processor" if processor_research else ("Camera" if camera_research else "Phone")))
		return
	research_allocation_dashboard.name = "CompanyCameraResearchDashboard" if camera_research else ("CompanyProcessorResearchDashboard" if processor_research else "CompanyResearchAllocationDashboard")
	var modal := _ensure_confirm_modal()
	if not is_instance_valid(modal):
		return
	research_allocation_dashboard.call("configure", _get_research_dashboard_data(), modal)
	research_allocation_dashboard.connect("back_requested", Callable(self, "_return_from_research_allocation_dashboard"))
	research_allocation_dashboard.connect("project_commission_requested", Callable(self, "_on_rd_project_commission_requested"))
	research_allocation_dashboard.connect("project_approve_requested", Callable(self, "_on_rd_project_approve_requested"))
	research_allocation_dashboard.connect("project_retry_requested", Callable(self, "_on_rd_project_retry_requested"))
	research_allocation_dashboard.connect("project_cancel_requested", Callable(self, "_on_rd_project_cancel_requested"))
	ui_root.add_child(research_allocation_dashboard)
	current_screen = "camera_research_allocation" if camera_research else ("processor_research_allocation" if processor_research else "research_allocation")

func _get_research_dashboard_data() -> Dictionary:
	return {
		"company_name": str(career.get("company_name", "Your Company")),
		"balance": float(career.get("balance", 0.0)),
		"staff_employees": career.get("staff_employees", []),
		"research_projects": career.get("research_projects", []),
		"research_technologies": career.get("research_technologies", {}),
		"research_component_levels": career.get("research_component_levels", {}),
		"research_history": career.get("research_history", []),
		"game_date_unix": game_date_unix
	}


func _refresh_research_dashboard() -> void:
	if is_instance_valid(research_allocation_dashboard):
		research_allocation_dashboard.call("configure", _get_research_dashboard_data(), confirm_modal)


func _on_rd_project_commission_requested(request: Dictionary) -> void:
	var result := commission_research_project(request)
	if not bool(result.get("ok", false)):
		_show_notice("PROJECT NOT COMMISSIONED", str(result.get("error", "The project could not be commissioned.")))
		return
	if is_instance_valid(research_allocation_dashboard):
		research_allocation_dashboard.call("complete_creation_flow")
	_refresh_research_dashboard()
	_show_notice("PROJECT COMMISSIONED", "Research project %s has been created and assigned to its research team." % str(result.get("project", {}).get("id", "")))


func _on_rd_project_approve_requested(project_id: String, results: Array) -> void:
	var result := approve_research_project(project_id, results)
	if not bool(result.get("ok", false)):
		_show_notice("APPROVAL FAILED", str(result.get("error", "The research findings could not be approved.")))
		return
	_refresh_research_dashboard()
	if is_instance_valid(phone_creation_worksite):
		phone_creation_worksite.call("set_screen_width_research_level", int(career.get("research_component_levels", {}).get("Screen Width", 0)))
		phone_creation_worksite.call("set_screen_height_research_level", int(career.get("research_component_levels", {}).get("Screen Height", 0)))
		phone_creation_worksite.call("set_curved_screen_horizontal_research_level", int(career.get("research_component_levels", {}).get("Curved Screen Horizontal", 0)))
		phone_creation_worksite.call("set_curved_screen_vertical_research_level", int(career.get("research_component_levels", {}).get("Curved Screen Vertical", 0)))
		phone_creation_worksite.call("set_curved_screen_both_research_level", int(career.get("research_component_levels", {}).get("Curved Screen Both", 0)))
		phone_creation_worksite.call("set_ram_technology_research_level", int(career.get("research_component_levels", {}).get("RAM Technology", 0)))
		phone_creation_worksite.call("set_ram_capacity_research_level", int(career.get("research_component_levels", {}).get("RAM", 0)))
		phone_creation_worksite.call("set_internal_storage_research_level", int(career.get("research_component_levels", {}).get("Internal Storage", 0)))
		phone_creation_worksite.call("set_mobile_network_research_level", int(career.get("research_component_levels", {}).get("Mobile Network", 0)))
		phone_creation_worksite.call("set_wifi_research_level", int(career.get("research_component_levels", {}).get("Wi-Fi", 0)))
		phone_creation_worksite.call("set_bluetooth_research_level", int(career.get("research_component_levels", {}).get("Bluetooth", 0)))
		phone_creation_worksite.call("set_phone_sensor_research_levels", career.get("research_component_levels", {}))
		phone_creation_worksite.call("set_side_button_research_levels", career.get("research_component_levels", {}))
		phone_creation_worksite.call("set_power_volume_button_research_levels", career.get("research_component_levels", {}))
		phone_creation_worksite.call("set_rear_camera_count_research_level", int(career.get("research_component_levels", {}).get("Rear Camera Count", 0)))
		phone_creation_worksite.call("set_rear_flash_count_research_level", int(career.get("research_component_levels", {}).get("Rear Flash Count", 0)))
		phone_creation_worksite.call("set_rear_camera_size_research_level", int(career.get("research_component_levels", {}).get("Rear Camera Size", 0)))
		phone_creation_worksite.call("set_rear_flash_size_research_level", int(career.get("research_component_levels", {}).get("Rear Flash Size", 0)))
		phone_creation_worksite.call("set_phone_case_research_level", int(career.get("research_component_levels", {}).get("Phone Case", 0)))
		phone_creation_worksite.call("set_box_package_research_level", int(career.get("research_component_levels", {}).get("Box Package", 0)))
		phone_creation_worksite.call("set_protection_glass_research_level", int(career.get("research_component_levels", {}).get("Protection Glass", 0)))
		phone_creation_worksite.call("set_back_raised_design_research_level", int(career.get("research_component_levels", {}).get("Back Raised Design", 0)))
		phone_creation_worksite.call("set_device_color_research_level", int(career.get("research_component_levels", {}).get("Device Color", 0)))
	if is_instance_valid(camera_creation_worksite):
		camera_creation_worksite.call("set_rear_camera_mp_research_level", int(career.get("research_component_levels", {}).get("Rear Camera MP", 0)))
		camera_creation_worksite.call("set_rear_camera_count_research_level", int(career.get("research_component_levels", {}).get("Rear Camera Count", 0)))
		camera_creation_worksite.call("set_rear_flash_count_research_level", int(career.get("research_component_levels", {}).get("Rear Flash Count", 0)))
		camera_creation_worksite.call("set_front_camera_research_level", int(career.get("research_component_levels", {}).get("Front Camera", 0)))
		camera_creation_worksite.call("set_front_camera_mp_research_level", int(career.get("research_component_levels", {}).get("Front Camera MP", 0)))
		camera_creation_worksite.call("set_camera_sensor_research_levels", career.get("research_component_levels", {}))
	var approved_component := str(result.get("project", {}).get("component", ""))
	var next_mobile_project: Dictionary = result.get("auto_next_project", {}) if approved_component == "Mobile Network" else {}
	var next_wifi_project: Dictionary = result.get("auto_next_project", {}) if approved_component == "Wi-Fi" else {}
	var next_bluetooth_project: Dictionary = result.get("auto_next_project", {}) if approved_component == "Bluetooth" else {}
	if not next_mobile_project.is_empty():
		_show_notice("RESEARCH APPROVED", "The findings were validated. Research has automatically started on %s (%s) with the same team." % [
			str(next_mobile_project.get("research_target", "")),
			str(next_mobile_project.get("research_generation", ""))
		])
	elif not next_wifi_project.is_empty():
		_show_notice("RESEARCH APPROVED", "The findings were validated. Research has automatically started on Wi-Fi %s (%s) with the same team." % [
			str(next_wifi_project.get("research_generation", "")).trim_prefix("Wi-Fi "),
			str(next_wifi_project.get("research_target", ""))
		])
	elif not next_bluetooth_project.is_empty():
		_show_notice("RESEARCH APPROVED", "The findings were validated. Research has automatically started on %s with the same team." % [
			str(next_bluetooth_project.get("research_target", ""))
		])
	elif not str(result.get("auto_next_project_error", "")).is_empty():
		_show_notice("RESEARCH APPROVED", "The findings were validated, but the next %s project could not start automatically: %s" % [
			approved_component,
			str(result.get("auto_next_project_error", ""))
		])
	else:
		_show_notice("RESEARCH APPROVED", "The validated findings have been recorded in the company's technology development history.")


func _on_rd_project_retry_requested(project_id: String) -> void:
	var failed_project: Dictionary = {}
	for project_value in career.get("research_projects", []):
		if project_value is Dictionary and str(project_value.get("id", "")) == project_id:
			failed_project = project_value.duplicate(true)
			break
	if failed_project.is_empty() or str(failed_project.get("status", "")) != _get_research_manager_script().STATUS_UNSUCCESSFUL:
		_show_notice("RETRY UNAVAILABLE", "This research project is no longer eligible for a retry.")
		return
	var retry_result := commission_research_project({
		"component": str(failed_project.get("component", "")),
		"staff_ids": failed_project.get("staff_ids", []).duplicate()
	})
	if not bool(retry_result.get("ok", false)):
		_show_notice("RESEARCH NOT RETRIED", str(retry_result.get("error", "The research could not be restarted.")))
		return
	_refresh_research_dashboard()
	_show_notice("RESEARCH RETRIED", "A new research project has been commissioned with the previous research team.")


func _on_rd_project_cancel_requested(project_id: String) -> void:
	var result := cancel_research_project(project_id)
	if not bool(result.get("ok", false)):
		_show_notice("CANCELLATION FAILED", str(result.get("error", "The research project could not be cancelled.")))
		return
	_refresh_research_dashboard()
	_show_notice("RESEARCH CANCELLED", "Project %s has been cancelled. Its assigned researchers are now available for other work." % project_id)


func cancel_research_project(project_id: String) -> Dictionary:
	var previous_career := career.duplicate(true)
	var result: Dictionary = _get_research_manager_script().cancel_project(career, project_id, game_date_unix)
	if not bool(result.get("ok", false)):
		return result
	if not _save_career():
		career = previous_career
		return {"ok": false, "error": "The cancellation could not be saved. The research project remains active."}
	return result


func get_research_workforce_summary() -> Dictionary:
	return _get_research_manager_script().get_workforce_summary(career)


func commission_research_project(request: Dictionary) -> Dictionary:
	var previous_career := career.duplicate(true)
	var result: Dictionary = _get_research_manager_script().commission_project(career, request, game_date_unix)
	if not bool(result.get("ok", false)):
		return result
	if not _save_career():
		career = previous_career
		return {"ok": false, "error": "The project could not be saved. No funds were deducted."}
	_update_home_status_bar()
	return result


func approve_research_project(project_id: String, results: Array) -> Dictionary:
	var previous_career := career.duplicate(true)
	var result: Dictionary = _get_research_manager_script().approve_project(career, project_id, results, game_date_unix)
	if not bool(result.get("ok", false)):
		return result

	var approved_project: Dictionary = result.get("project", {})
	if str(approved_project.get("component", "")) in ["Mobile Network", "Wi-Fi", "Bluetooth"]:
		var sequence_component := str(approved_project.get("component", ""))
		var previous_team: Array = approved_project.get("staff_ids", []).duplicate()
		var next_target: Dictionary = {}
		var component_levels: Dictionary = career.get("research_component_levels", {})
		match sequence_component:
			"Mobile Network":
				next_target = _get_research_manager_script().get_mobile_network_research_target(component_levels)
			"Wi-Fi":
				next_target = _get_research_manager_script().get_wifi_research_target(component_levels)
			"Bluetooth":
				next_target = _get_research_manager_script().get_bluetooth_research_target(component_levels)
		if not previous_team.is_empty() and not next_target.is_empty():
			var next_project_result: Dictionary = _get_research_manager_script().commission_project(career, {
				"component": sequence_component,
				"staff_ids": previous_team
			}, game_date_unix)
			if bool(next_project_result.get("ok", false)):
				result["auto_next_project"] = next_project_result.get("project", {})
			else:
				result["auto_next_project_error"] = str(next_project_result.get("error", "The next technology could not be started automatically."))

	if not _save_career():
		career = previous_career
		return {"ok": false, "error": "The approval could not be saved. The project remains awaiting validation."}
	if is_instance_valid(processor_creation_worksite):
		processor_creation_worksite.call("set_processor_technology_research_levels", career.get("research_component_levels", {}))
		processor_creation_worksite.call("set_cpu_core_research_level", int(career.get("research_component_levels", {}).get("CPU Cores", 0)))
		processor_creation_worksite.call("set_instruction_scheduler_research_level", int(career.get("research_component_levels", {}).get("Instruction Scheduler", 0)))
		processor_creation_worksite.call("set_l1_cache_research_level", int(career.get("research_component_levels", {}).get("L1 Cache", 0)))
		processor_creation_worksite.call("set_l2_cache_research_level", int(career.get("research_component_levels", {}).get("L2 Cache", 0)))
		processor_creation_worksite.call("set_l3_cache_research_level", int(career.get("research_component_levels", {}).get("L3 Cache", 0)))
		processor_creation_worksite.call("set_processor_design_research_level", int(career.get("research_component_levels", {}).get("Processor Design", 0)))
	if is_instance_valid(phone_creation_worksite):
		phone_creation_worksite.call("set_screen_technology_research_level", int(career.get("research_component_levels", {}).get("Screen Technology", 0)))
		phone_creation_worksite.call("set_charge_port_research_level", int(career.get("research_component_levels", {}).get("Charge Port", 0)))
		phone_creation_worksite.call("set_home_button_research_level", int(career.get("research_component_levels", {}).get("Home Button", 0)))
		phone_creation_worksite.call("set_front_camera_research_level", int(career.get("research_component_levels", {}).get("Front Camera", 0)))
		phone_creation_worksite.call("set_speaker_research_level", int(career.get("research_component_levels", {}).get("Speakers", 0)))
		phone_creation_worksite.call("set_speaker_quality_research_level", int(career.get("research_component_levels", {}).get("Speaker Quality", 0)))
		phone_creation_worksite.call("set_battery_capacity_research_level", int(career.get("research_component_levels", {}).get("Battery Capacity", 0)))
		phone_creation_worksite.call("set_power_bank_research_level", int(career.get("research_component_levels", {}).get("Power Bank", 0)))
		phone_creation_worksite.call("set_wireless_earbuds_research_level", int(career.get("research_component_levels", {}).get("Wireless Earbuds", 0)))
		phone_creation_worksite.call("set_charger_research_level", int(career.get("research_component_levels", {}).get("Charger", 0)))
		phone_creation_worksite.call("set_phone_thickness_research_level", int(career.get("research_component_levels", {}).get("Phone Thickness", 0)))
		phone_creation_worksite.call("set_border_radius_research_level", int(career.get("research_component_levels", {}).get("Border Radius", 0)))
		phone_creation_worksite.call("set_refresh_rate_research_level", int(career.get("research_component_levels", {}).get("Refresh Rate", 0)))
		phone_creation_worksite.call("set_memory_clock_research_level", int(career.get("research_component_levels", {}).get("Memory Clock", 0)))
		phone_creation_worksite.call("set_cooling_system_research_level", int(career.get("research_component_levels", {}).get("Cooling System Design", 0)))
		phone_creation_worksite.call("set_phone_type_research_level", int(career.get("research_component_levels", {}).get("Phone Type", 0)))
		phone_creation_worksite.call("set_charging_speed_research_level", int(career.get("research_component_levels", {}).get("Charging Speed", 0)))
		phone_creation_worksite.call("set_wireless_charging_research_level", int(career.get("research_component_levels", {}).get("Wireless Charging", 0)))
		phone_creation_worksite.call("set_front_camera_mp_research_level", int(career.get("research_component_levels", {}).get("Front Camera MP", 0)))
		phone_creation_worksite.call("set_rear_camera_mp_research_level", int(career.get("research_component_levels", {}).get("Rear Camera MP", 0)))
		phone_creation_worksite.call("set_rear_camera_count_research_level", int(career.get("research_component_levels", {}).get("Rear Camera Count", 0)))
		phone_creation_worksite.call("set_rear_flash_count_research_level", int(career.get("research_component_levels", {}).get("Rear Flash Count", 0)))
		phone_creation_worksite.call("set_rear_camera_size_research_level", int(career.get("research_component_levels", {}).get("Rear Camera Size", 0)))
		phone_creation_worksite.call("set_rear_flash_size_research_level", int(career.get("research_component_levels", {}).get("Rear Flash Size", 0)))
		phone_creation_worksite.call("set_phone_case_research_level", int(career.get("research_component_levels", {}).get("Phone Case", 0)))
		phone_creation_worksite.call("set_box_package_research_level", int(career.get("research_component_levels", {}).get("Box Package", 0)))
		phone_creation_worksite.call("set_protection_glass_research_level", int(career.get("research_component_levels", {}).get("Protection Glass", 0)))
	phone_creation_worksite.call("set_back_raised_design_research_level", int(career.get("research_component_levels", {}).get("Back Raised Design", 0)))
	phone_creation_worksite.call("set_device_color_research_level", int(career.get("research_component_levels", {}).get("Device Color", 0)))
	return result


func reject_research_project(project_id: String, review_note: String) -> Dictionary:
	var previous_career := career.duplicate(true)
	var result: Dictionary = _get_research_manager_script().reject_project(career, project_id, review_note)
	if not bool(result.get("ok", false)):
		return result
	if not _save_career():
		career = previous_career
		return {"ok": false, "error": "The review could not be saved. The project remains awaiting validation."}
	return result


func _return_from_research_allocation_dashboard() -> void:
	if is_instance_valid(research_allocation_dashboard):
		research_allocation_dashboard.queue_free()
	research_allocation_dashboard = null
	if research_dashboard_return_to_worksite:
		research_dashboard_return_to_worksite = false
		if is_instance_valid(worksite_research_overlay_layer):
			worksite_research_overlay_layer.queue_free()
		worksite_research_overlay_layer = null
		ui_layer = null
		ui_root = null
		if research_dashboard_return_to_camera_worksite:
			research_dashboard_return_to_camera_worksite = false
			if is_instance_valid(camera_creation_worksite):
				camera_creation_worksite.process_mode = Node.PROCESS_MODE_INHERIT
				camera_creation_worksite.call("set_back_raised_design_research_level", int(career.get("research_component_levels", {}).get("Back Raised Design", 0)))
				camera_creation_worksite.call("set_rear_camera_mp_research_level", int(career.get("research_component_levels", {}).get("Rear Camera MP", 0)))
				camera_creation_worksite.call("set_rear_camera_count_research_level", int(career.get("research_component_levels", {}).get("Rear Camera Count", 0)))
				camera_creation_worksite.call("set_rear_flash_count_research_level", int(career.get("research_component_levels", {}).get("Rear Flash Count", 0)))
				camera_creation_worksite.call("set_front_camera_research_level", int(career.get("research_component_levels", {}).get("Front Camera", 0)))
				camera_creation_worksite.call("set_front_camera_mp_research_level", int(career.get("research_component_levels", {}).get("Front Camera MP", 0)))
				camera_creation_worksite.call("set_camera_sensor_research_levels", career.get("research_component_levels", {}))
				camera_creation_worksite.show()
				camera_creation_worksite.call("set_preview_active", true)
				for child in camera_creation_worksite.get_children():
					if child is CanvasLayer:
						child.show()
			current_screen = "camera_creation_worksite"
		elif research_dashboard_return_to_processor_worksite:
			research_dashboard_return_to_processor_worksite = false
			if is_instance_valid(processor_creation_worksite):
				processor_creation_worksite.process_mode = Node.PROCESS_MODE_INHERIT
				processor_creation_worksite.call("set_processor_technology_research_levels", career.get("research_component_levels", {}))
				processor_creation_worksite.call("set_cpu_core_research_level", int(career.get("research_component_levels", {}).get("CPU Cores", 0)))
				processor_creation_worksite.call("set_instruction_scheduler_research_level", int(career.get("research_component_levels", {}).get("Instruction Scheduler", 0)))
				processor_creation_worksite.call("set_l1_cache_research_level", int(career.get("research_component_levels", {}).get("L1 Cache", 0)))
				processor_creation_worksite.call("set_l2_cache_research_level", int(career.get("research_component_levels", {}).get("L2 Cache", 0)))
				processor_creation_worksite.call("set_l3_cache_research_level", int(career.get("research_component_levels", {}).get("L3 Cache", 0)))
				processor_creation_worksite.call("set_processor_design_research_level", int(career.get("research_component_levels", {}).get("Processor Design", 0)))
				processor_creation_worksite.show()
				for child in processor_creation_worksite.get_children():
					if child is CanvasLayer:
						child.show()
			current_screen = "processor_creation_worksite"
		else:
			if is_instance_valid(phone_creation_worksite):
				phone_creation_worksite.process_mode = Node.PROCESS_MODE_INHERIT
				phone_creation_worksite.show()
				for child in phone_creation_worksite.get_children():
					if child is CanvasLayer:
						child.show()
			current_screen = "phone_creation_worksite"
		return
	# The Research dashboard is opened on top of the Research access page.
	# Leave the campus suspended; the parent page owns the next BACK action.
	current_screen = "research"


func _return_to_home() -> void:
	_restore_home_after_standalone_screen()


func _style_create_glass_button(button: Button, primary: bool) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#805821") if primary else Color("#292D2F")
		if state == "hover":
			style.bg_color = Color("#956A2E") if primary else Color("#373B3D")
		elif state == "pressed":
			style.bg_color = Color("#61431C") if primary else Color("#202325")
		style.border_color = Color("#A17A42") if primary else Color("#55524A")
		style.set_border_width_all(1)
		style.set_corner_radius_all(11)
		style.shadow_color = Color(0.0, 0.0, 0.0, 0.30)
		style.shadow_size = 7
		style.shadow_offset = Vector2(0, 2)
		style.anti_aliasing = true
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color("#EEE9DF"))
	button.add_theme_color_override("font_hover_color", Color("#F2EDE4"))
	button.add_theme_color_override("font_pressed_color", Color("#F2EDE4"))
	button.add_theme_color_override("font_focus_color", Color("#F2EDE4"))

func _on_create_category_pressed(category: String) -> void:
	# Ignore stale taps from the previous page after a worksite transition starts.
	if current_screen != "create":
		return
	if category.to_upper() == "PHONE":
		_show_phone_creation_worksite()
		return
	if category.to_upper() == "PROCESSOR":
		_show_processor_creation_worksite()
		return
	if category.to_upper() == "CAMERA":
		_show_camera_creation_worksite()
		return
	if category.to_upper() == "OPERATING SYSTEM":
		_show_os_creation_worksite()
		return
	_show_notice("PRODUCT STUDIO", category.capitalize() + " creation will be available here.")


func _on_building_placement_alert_requested(title_text: String, message_text: String) -> void:
	var modal := _ensure_confirm_modal()
	if is_instance_valid(modal) and modal.has_method("show_close_notice"):
		modal.call("show_close_notice", title_text, message_text)


func _on_company_campus_setup_completed() -> void:
	# Commit a generated campus once. A restored campus is already persistent;
	# live construction and ownership data are reconciled by its restore path.
	if not _campus_snapshot_hit:
		_save_company_campus_snapshot()
	# Home is not revealed until the OS Worksite is also completely prepared.
	if is_instance_valid(os_creation_worksite):
		if bool(os_creation_worksite.get("setup_complete")):
			_finish_campus_loading()
		return
	_update_campus_loading("Preparing OS Creation Worksite", 0.0)
	_prepare_os_creation_worksite()

func _on_os_worksite_setup_failed(message: String) -> void:
	push_error("OS Creation Worksite startup preparation failed: " + message)
	_update_campus_loading("OS Worksite setup failed: " + message, 0.0)


func _prepare_os_creation_worksite() -> void:
	if is_instance_valid(os_creation_worksite):
		return
	var os_values := _os_worksite_snapshot_values()
	var cached_scene := _load_generated_scene_snapshot("os-worksite", os_values, OS_WORKSITE_SNAPSHOT_VERSION)
	_os_worksite_snapshot_hit = cached_scene != null
	_os_worksite_snapshot_save_pending = not _os_worksite_snapshot_hit
	var worksite_scene := cached_scene if cached_scene != null else _load_feature_scene(OS_CREATION_WORKSITE_SCENE_PATH, "OS Creation Worksite")
	if worksite_scene == null:
		return
	os_creation_worksite = worksite_scene.instantiate() as Node3D
	if not is_instance_valid(os_creation_worksite):
		push_error("OS Creation Worksite scene could not be initialized during company startup.")
		return
	os_creation_worksite.name = "OS_Creation_Worksite"
	if _os_worksite_snapshot_hit:
		_restore_cached_scene_node_references(os_creation_worksite)
	os_creation_worksite.call("set_preparing_for_first_load", true)

	var os_brand_values := {"logo_id": clampi(int(career.get("logo_id", 1)), 1, 50)}
	if not _os_worksite_snapshot_hit or _smart_cache_needs_runtime_refresh("career.worksite.os_brand", os_brand_values):
		os_creation_worksite.set_company_logo_texture(_company_logo_texture(int(os_brand_values["logo_id"])))
		_os_worksite_snapshot_save_pending = true
		_os_worksite_brand_refresh_values = os_brand_values.duplicate(true)
	else:
		_os_worksite_brand_refresh_values.clear()

	os_creation_worksite.process_mode = Node.PROCESS_MODE_DISABLED
	os_creation_worksite.connect("back_requested", Callable(self, "_return_from_os_creation_worksite"))
	os_creation_worksite.connect("setup_progress", Callable(self, "_update_os_startup_loading"))
	os_creation_worksite.connect("setup_completed", Callable(self, "_finish_campus_loading"))
	os_creation_worksite.connect("setup_failed", Callable(self, "_on_os_worksite_setup_failed"))
	os_creation_worksite.hide()
	add_child(os_creation_worksite)
	for child in os_creation_worksite.get_children():
		if child is CanvasLayer:
			child.hide()

func _show_os_creation_worksite() -> void:
	if current_screen == "os_creation_worksite" and is_instance_valid(os_creation_worksite):
		return
	if not is_instance_valid(os_creation_worksite) or not bool(os_creation_worksite.get("setup_complete")):
		push_error("OS Creation Worksite cannot open before startup preparation is complete.")
		_show_notice("OS WORKSITE NOT READY", "The operating-system workspace has not finished preparing. Return to Home and try again after startup completes.")
		return
	for layer in [ui_layer, create_ui_layer, staff_ui_layer]:
		if is_instance_valid(layer):
			layer.hide()
	if is_instance_valid(phone_creation_worksite):
		phone_creation_worksite.process_mode = Node.PROCESS_MODE_DISABLED
		phone_creation_worksite.hide()
		for child in phone_creation_worksite.get_children():
			if child is CanvasLayer:
				child.hide()
	if is_instance_valid(processor_creation_worksite):
		processor_creation_worksite.process_mode = Node.PROCESS_MODE_DISABLED
		processor_creation_worksite.hide()
		for child in processor_creation_worksite.get_children():
			if child is CanvasLayer:
				child.hide()
	ui_layer = null
	ui_root = null
	current_screen = "os_creation_worksite"
	os_creation_worksite.process_mode = Node.PROCESS_MODE_INHERIT
	os_creation_worksite.show()
	for child in os_creation_worksite.get_children():
		if child is CanvasLayer:
			child.show()


func _return_from_os_creation_worksite() -> void:
	if current_screen != "os_creation_worksite":
		return
	current_screen = "create"
	if is_instance_valid(os_creation_worksite):
		os_creation_worksite.process_mode = Node.PROCESS_MODE_DISABLED
		os_creation_worksite.hide()
		for child in os_creation_worksite.get_children():
			if child is CanvasLayer:
				child.hide()
	# Return to the Create access page. Keep the campus suspended until
	# the player explicitly presses BACK on that parent page.
	if is_instance_valid(create_ui_layer):
		create_ui_layer.show()
		ui_layer = create_ui_layer
		ui_root = create_ui_root


func _apply_worksite_settings_batched(
	target: Node,
	settings: Array,
	message: String,
	range_start: float,
	range_end: float,
	refresh_scope: String,
	force_refresh: bool = false
) -> Dictionary:
	if not is_instance_valid(target):
		return {"changed": false, "signatures": {}}
	var total_settings := maxi(1, settings.size())
	var refreshed_signatures: Dictionary = {}
	_update_campus_loading_range(message, 0.0, range_start, range_end)
	for setting_index in range(settings.size()):
		var setting: Array = settings[setting_index]
		var setting_name := str(setting[0])
		var arguments: Array = setting[1]
		var setting_scope := refresh_scope + "." + setting_name
		if force_refresh or _smart_cache_needs_runtime_refresh(setting_scope, arguments):
			target.callv(setting_name, arguments)
			refreshed_signatures[setting_scope] = arguments.duplicate(true)
		if (setting_index + 1) % 5 == 0 or setting_index + 1 == total_settings:
			_update_campus_loading_range(
				message,
				float(setting_index + 1) * 100.0 / float(total_settings),
				range_start,
				range_end
			)
			await get_tree().process_frame
	return {
		"changed": not refreshed_signatures.is_empty(),
		"signatures": refreshed_signatures
	}


func _mark_worksite_settings_refreshed(refresh_result: Dictionary) -> void:
	var signatures: Variant = refresh_result.get("signatures", {})
	if not (signatures is Dictionary):
		return
	for scope_value in signatures.keys():
		_smart_cache_mark_runtime_refreshed(str(scope_value), signatures[scope_value])

func _apply_phone_startup_settings_batched() -> Dictionary:
	var levels: Dictionary = career.get("research_component_levels", {})
	var force_refresh := not is_instance_valid(phone_creation_worksite) or not bool(phone_creation_worksite.get("startup_setup_complete"))
	var settings: Array = [
		["set_screen_technology_research_level", [int(levels.get("Screen Technology", 0))]],
		["set_screen_width_research_level", [int(levels.get("Screen Width", 0))]],
		["set_screen_height_research_level", [int(levels.get("Screen Height", 0))]],
		["set_curved_screen_horizontal_research_level", [int(levels.get("Curved Screen Horizontal", 0))]],
		["set_curved_screen_vertical_research_level", [int(levels.get("Curved Screen Vertical", 0))]],
		["set_curved_screen_both_research_level", [int(levels.get("Curved Screen Both", 0))]],
		["set_ram_technology_research_level", [int(levels.get("RAM Technology", 0))]],
		["set_memory_clock_research_level", [int(levels.get("Memory Clock", 0))]],
		["set_ram_capacity_research_level", [int(levels.get("RAM", 0))]],
		["set_internal_storage_research_level", [int(levels.get("Internal Storage", 0))]],
		["set_cooling_system_research_level", [int(levels.get("Cooling System Design", 0))]],
		["set_charge_port_research_level", [int(levels.get("Charge Port", 0))]],
		["set_home_button_research_level", [int(levels.get("Home Button", 0))]],
		["set_front_camera_research_level", [int(levels.get("Front Camera", 0))]],
		["set_front_camera_mp_research_level", [int(levels.get("Front Camera MP", 0))]],
		["set_rear_camera_mp_research_level", [int(levels.get("Rear Camera MP", 0))]],
		["set_rear_camera_count_research_level", [int(levels.get("Rear Camera Count", 0))]],
		["set_rear_flash_count_research_level", [int(levels.get("Rear Flash Count", 0))]],
		["set_rear_camera_size_research_level", [int(levels.get("Rear Camera Size", 0))]],
		["set_rear_flash_size_research_level", [int(levels.get("Rear Flash Size", 0))]],
		["set_back_raised_design_research_level", [int(levels.get("Back Raised Design", 0))]],
		["set_device_color_research_level", [int(levels.get("Device Color", 0))]],
		["set_phone_case_research_level", [int(levels.get("Phone Case", 0))]],
		["set_box_package_research_level", [int(levels.get("Box Package", 0))]],
		["set_protection_glass_research_level", [int(levels.get("Protection Glass", 0))]],
		["set_speaker_research_level", [int(levels.get("Speakers", 0))]],
		["set_speaker_quality_research_level", [int(levels.get("Speaker Quality", 0))]],
		["set_battery_capacity_research_level", [int(levels.get("Battery Capacity", 0))]],
		["set_power_bank_research_level", [int(levels.get("Power Bank", 0))]],
		["set_wireless_earbuds_research_level", [int(levels.get("Wireless Earbuds", 0))]],
		["set_charger_research_level", [int(levels.get("Charger", 0))]],
		["set_charging_speed_research_level", [int(levels.get("Charging Speed", 0))]],
		["set_wireless_charging_research_level", [int(levels.get("Wireless Charging", 0))]],
		["set_phone_thickness_research_level", [int(levels.get("Phone Thickness", 0))]],
		["set_border_radius_research_level", [int(levels.get("Border Radius", 0))]],
		["set_wifi_research_level", [int(levels.get("Wi-Fi", 0))]],
		["set_bluetooth_research_level", [int(levels.get("Bluetooth", 0))]],
		["set_mobile_network_research_level", [int(levels.get("Mobile Network", 0))]],
		["set_phone_type_research_level", [int(levels.get("Phone Type", 0))]],
		["set_phone_sensor_research_levels", [levels]],
		["set_side_button_research_levels", [levels]],
		["set_power_volume_button_research_levels", [levels]],
		["set_company_branding", [str(career.get("company_name", "")), int(career.get("logo_id", 1))]]
	]
	var refreshed := await _apply_worksite_settings_batched(
		phone_creation_worksite,
		settings,
		"Applying Phone Worksite settings",
		2.0,
		3.0,
		"career.worksite.phone",
		force_refresh
	)
	if not bool(refreshed.get("changed", false)):
		_update_campus_loading_range("Reusing Phone Worksite", 100.0, 2.0, 3.0)
	return refreshed

func _apply_processor_startup_settings_batched() -> Dictionary:
	var levels: Dictionary = career.get("research_component_levels", {})
	var force_refresh := not is_instance_valid(processor_creation_worksite) or not bool(processor_creation_worksite.get("startup_setup_complete"))
	var settings: Array = [
		["configure_design", [career.get("processor_design", {})]],
		["set_processor_technology_research_levels", [levels]],
		["set_cpu_core_research_level", [int(levels.get("CPU Cores", 0))]],
		["set_instruction_scheduler_research_level", [int(levels.get("Instruction Scheduler", 0))]],
		["set_l1_cache_research_level", [int(levels.get("L1 Cache", 0))]],
		["set_l2_cache_research_level", [int(levels.get("L2 Cache", 0))]],
		["set_l3_cache_research_level", [int(levels.get("L3 Cache", 0))]],
		["set_processor_design_research_level", [int(levels.get("Processor Design", 0))]]
	]
	var refreshed := await _apply_worksite_settings_batched(
		processor_creation_worksite,
		settings,
		"Applying Processor Worksite settings",
		10.0,
		11.0,
		"career.worksite.processor",
		force_refresh
	)
	if not bool(refreshed.get("changed", false)):
		_update_campus_loading_range("Reusing Processor Worksite", 100.0, 10.0, 11.0)
	return refreshed

func _apply_camera_startup_settings_batched() -> Dictionary:
	var levels: Dictionary = career.get("research_component_levels", {})
	var force_refresh := not is_instance_valid(camera_creation_worksite) or not bool(camera_creation_worksite.get("startup_setup_complete"))
	var settings: Array = [
		["set_back_raised_design_research_level", [int(levels.get("Back Raised Design", 0))]],
		["set_rear_camera_mp_research_level", [int(levels.get("Rear Camera MP", 0))]],
		["set_rear_camera_count_research_level", [int(levels.get("Rear Camera Count", 0))]],
		["set_rear_flash_count_research_level", [int(levels.get("Rear Flash Count", 0))]],
		["set_front_camera_research_level", [int(levels.get("Front Camera", 0))]],
		["set_front_camera_mp_research_level", [int(levels.get("Front Camera MP", 0))]],
		["set_camera_sensor_research_levels", [levels]]
	]
	var refreshed := await _apply_worksite_settings_batched(
		camera_creation_worksite,
		settings,
		"Applying Camera Worksite settings",
		20.0,
		21.0,
		"career.worksite.camera",
		force_refresh
	)
	if not bool(refreshed.get("changed", false)):
		_update_campus_loading_range("Reusing Camera Worksite", 100.0, 20.0, 21.0)
	return refreshed

func _prepare_camera_creation_worksite() -> void:
	if is_instance_valid(camera_creation_worksite):
		return
	var snapshot_values := _camera_worksite_snapshot_values()
	var cached_scene := _load_generated_scene_snapshot("camera-worksite", snapshot_values, CAMERA_WORKSITE_SNAPSHOT_VERSION)
	_camera_worksite_snapshot_hit = cached_scene != null
	var worksite_scene := cached_scene if cached_scene != null else _load_feature_scene(CAMERA_CREATION_WORKSITE_SCENE_PATH, "Camera Creation Worksite")
	if worksite_scene == null:
		return
	camera_creation_worksite = worksite_scene.instantiate() as Node3D
	if not is_instance_valid(camera_creation_worksite):
		push_error("Camera Creation Worksite scene could not be initialized.")
		return
	camera_creation_worksite.name = "Camera_Creation_Worksite"
	if _camera_worksite_snapshot_hit:
		_restore_cached_scene_node_references(camera_creation_worksite)
	camera_creation_worksite.process_mode = Node.PROCESS_MODE_DISABLED
	camera_creation_worksite.call("set_defer_initial_setup", true)
	camera_creation_worksite.connect("back_requested", Callable(self, "_return_from_camera_creation_worksite"))
	camera_creation_worksite.connect("research_requested", Callable(self, "_open_research_from_camera_creation_worksite"))
	add_child(camera_creation_worksite)
	camera_creation_worksite.hide()
	for child in camera_creation_worksite.get_children():
		if child is CanvasLayer:
			child.hide()


func _show_camera_creation_worksite() -> void:
	if current_screen == "camera_creation_worksite" and is_instance_valid(camera_creation_worksite):
		return
	if camera_worksite_open_pending:
		return
	camera_worksite_open_pending = true
	current_screen = "camera_creation_worksite"
	call_deferred("_activate_camera_creation_worksite")


func _activate_camera_creation_worksite() -> void:
	camera_worksite_open_pending = false
	if current_screen != "camera_creation_worksite":
		return
	if not is_instance_valid(camera_creation_worksite):
		_prepare_camera_creation_worksite()
	if not is_instance_valid(camera_creation_worksite):
		current_screen = "create"
		if is_instance_valid(create_ui_layer):
			create_ui_layer.show()
			ui_layer = create_ui_layer
			ui_root = create_ui_root
		return
	if not bool(camera_creation_worksite.get("startup_setup_complete")):
		await _apply_camera_startup_settings_batched()
		await camera_creation_worksite.call("prepare_for_initial_load")
	camera_creation_worksite.call("set_back_raised_design_research_level", int(career.get("research_component_levels", {}).get("Back Raised Design", 0)))
	camera_creation_worksite.call("set_rear_camera_mp_research_level", int(career.get("research_component_levels", {}).get("Rear Camera MP", 0)))
	camera_creation_worksite.call("set_rear_camera_count_research_level", int(career.get("research_component_levels", {}).get("Rear Camera Count", 0)))
	camera_creation_worksite.call("set_rear_flash_count_research_level", int(career.get("research_component_levels", {}).get("Rear Flash Count", 0)))
	camera_creation_worksite.call("set_front_camera_research_level", int(career.get("research_component_levels", {}).get("Front Camera", 0)))
	camera_creation_worksite.call("set_front_camera_mp_research_level", int(career.get("research_component_levels", {}).get("Front Camera MP", 0)))
	camera_creation_worksite.call("set_camera_sensor_research_levels", career.get("research_component_levels", {}))

	for layer in [ui_layer, create_ui_layer, staff_ui_layer]:
		if is_instance_valid(layer):
			layer.hide()
	for worksite in [phone_creation_worksite, processor_creation_worksite, os_creation_worksite]:
		if is_instance_valid(worksite):
			worksite.process_mode = Node.PROCESS_MODE_DISABLED
			worksite.hide()
			for child in worksite.get_children():
				if child is CanvasLayer:
					child.hide()

	ui_layer = null
	ui_root = null
	camera_creation_worksite.process_mode = Node.PROCESS_MODE_INHERIT
	camera_creation_worksite.show()
	for child in camera_creation_worksite.get_children():
		if child is CanvasLayer:
			child.show()
	camera_creation_worksite.call("set_preview_active", true)


func _return_from_camera_creation_worksite() -> void:
	if current_screen != "camera_creation_worksite":
		return
	current_screen = "create"
	camera_worksite_open_pending = false
	if is_instance_valid(camera_creation_worksite):
		camera_creation_worksite.call("set_preview_active", false)
		camera_creation_worksite.process_mode = Node.PROCESS_MODE_DISABLED
		camera_creation_worksite.hide()
		for child in camera_creation_worksite.get_children():
			if child is CanvasLayer:
				child.hide()
	# Return to the Create access page. Keep the campus suspended until
	# the player explicitly presses BACK on that parent page.
	if is_instance_valid(create_ui_layer):
		create_ui_layer.show()
		ui_layer = create_ui_layer
		ui_root = create_ui_root


func _prepare_processor_creation_worksite() -> void:
	if is_instance_valid(processor_creation_worksite):
		return
	var snapshot_values := _processor_worksite_snapshot_values()
	var cached_scene := _load_generated_scene_snapshot("processor-worksite", snapshot_values, PROCESSOR_WORKSITE_SNAPSHOT_VERSION)
	_processor_worksite_snapshot_hit = cached_scene != null
	var worksite_scene := cached_scene if cached_scene != null else _load_feature_scene(PROCESSOR_CREATION_WORKSITE_SCENE_PATH, "Processor Creation Worksite")
	if worksite_scene == null:
		return
	processor_creation_worksite = worksite_scene.instantiate() as Node3D
	if not is_instance_valid(processor_creation_worksite):
		push_error("Processor Creation Worksite scene could not be initialized.")
		return
	processor_creation_worksite.name = "Processor_Creation_Worksite"
	if _processor_worksite_snapshot_hit:
		_restore_cached_scene_node_references(processor_creation_worksite)
	processor_creation_worksite.process_mode = Node.PROCESS_MODE_DISABLED
	processor_creation_worksite.call("set_defer_initial_setup", true)
	processor_creation_worksite.connect("back_requested", Callable(self, "_return_from_processor_creation_worksite"))
	processor_creation_worksite.connect("design_saved", Callable(self, "_on_processor_design_saved"))
	processor_creation_worksite.connect("research_requested", Callable(self, "_open_research_from_processor_creation_worksite"))
	add_child(processor_creation_worksite)
	processor_creation_worksite.hide()
	for child in processor_creation_worksite.get_children():
		if child is CanvasLayer:
			child.hide()


func _show_processor_creation_worksite() -> void:
	if current_screen == "processor_creation_worksite" and is_instance_valid(processor_creation_worksite):
		return
	if processor_worksite_open_pending:
		return
	# Lock the destination immediately, but wait until the current GUI touch/click
	# event finishes before replacing the creation page with another interactive UI.
	processor_worksite_open_pending = true
	current_screen = "processor_creation_worksite"
	call_deferred("_activate_processor_creation_worksite")


func _activate_processor_creation_worksite() -> void:
	processor_worksite_open_pending = false
	if current_screen != "processor_creation_worksite":
		return
	if not is_instance_valid(processor_creation_worksite):
		_prepare_processor_creation_worksite()
	if not is_instance_valid(processor_creation_worksite):
		current_screen = "create"
		if is_instance_valid(create_ui_layer):
			create_ui_layer.show()
			ui_layer = create_ui_layer
			ui_root = create_ui_root
		return
	if not bool(processor_creation_worksite.get("startup_setup_complete")):
		await _apply_processor_startup_settings_batched()
		await processor_creation_worksite.call("prepare_for_initial_load")

	# Make this a single-owner screen transition: no previous page or worksite
	# may remain visible or continue processing behind the Processor Worksite.
	for layer in [ui_layer, create_ui_layer, staff_ui_layer]:
		if is_instance_valid(layer):
			layer.hide()
	if is_instance_valid(phone_creation_worksite):
		phone_creation_worksite.process_mode = Node.PROCESS_MODE_DISABLED
		phone_creation_worksite.hide()
		for child in phone_creation_worksite.get_children():
			if child is CanvasLayer:
				child.hide()

	ui_layer = null
	ui_root = null
	processor_creation_worksite.call("set_processor_technology_research_levels", career.get("research_component_levels", {}))
	processor_creation_worksite.call("set_cpu_core_research_level", int(career.get("research_component_levels", {}).get("CPU Cores", 0)))
	processor_creation_worksite.call("set_instruction_scheduler_research_level", int(career.get("research_component_levels", {}).get("Instruction Scheduler", 0)))
	processor_creation_worksite.call("set_processor_design_research_level", int(career.get("research_component_levels", {}).get("Processor Design", 0)))
	processor_creation_worksite.process_mode = Node.PROCESS_MODE_INHERIT
	processor_creation_worksite.show()
	for child in processor_creation_worksite.get_children():
		if child is CanvasLayer:
			child.show()


func _on_processor_design_saved(design: Dictionary) -> void:
	var previous_design: Dictionary = career.get("processor_design", {}).duplicate(true)
	career["processor_design"] = design.duplicate(true)
	if not _save_career():
		career["processor_design"] = previous_design
		_show_notice("SAVE FAILED", "The processor design could not be saved to the company career.")


func _return_from_processor_creation_worksite() -> void:
	if current_screen != "processor_creation_worksite":
		return
	current_screen = "create"
	processor_worksite_open_pending = false
	if is_instance_valid(processor_creation_worksite):
		processor_creation_worksite.process_mode = Node.PROCESS_MODE_DISABLED
		processor_creation_worksite.hide()
		for child in processor_creation_worksite.get_children():
			if child is CanvasLayer:
				child.hide()
	# Return to the Create access page. Keep the campus suspended until
	# the player explicitly presses BACK on that parent page.
	if is_instance_valid(create_ui_layer):
		create_ui_layer.show()
		ui_layer = create_ui_layer
		ui_root = create_ui_root


func _dispose_phone_creation_worksite() -> void:
	if not is_instance_valid(phone_creation_worksite):
		phone_creation_worksite = null
		return
	for child in phone_creation_worksite.get_children():
		if child is CanvasLayer:
			child.hide()
	phone_creation_worksite.queue_free()
	phone_creation_worksite = null


func _prepare_phone_creation_worksite() -> void:
	if is_instance_valid(phone_creation_worksite):
		return
	var snapshot_values := _phone_worksite_snapshot_values()
	var cached_scene := _load_generated_scene_snapshot("phone-worksite", snapshot_values, PHONE_WORKSITE_SNAPSHOT_VERSION)
	_phone_worksite_snapshot_hit = cached_scene != null
	var worksite_scene := cached_scene if cached_scene != null else _load_feature_scene(PHONE_CREATION_WORKSITE_SCENE_PATH, "Phone Creation Worksite")
	if worksite_scene == null:
		return
	phone_creation_worksite = worksite_scene.instantiate() as Node3D
	if not is_instance_valid(phone_creation_worksite):
		push_error("Phone Creation Worksite scene could not be initialized during company startup.")
		return
	phone_creation_worksite.name = "Phone_Creation_Worksite"
	if _phone_worksite_snapshot_hit:
		_restore_cached_scene_node_references(phone_creation_worksite)
	phone_creation_worksite.process_mode = Node.PROCESS_MODE_DISABLED
	phone_creation_worksite.call("set_defer_initial_setup", true)
	phone_creation_worksite.connect("back_requested", Callable(self, "_return_from_phone_creation_worksite"))
	phone_creation_worksite.connect("research_requested", Callable(self, "_open_research_from_phone_creation_worksite"))
	add_child(phone_creation_worksite)
	phone_creation_worksite.hide()
	for child in phone_creation_worksite.get_children():
		if child is CanvasLayer:
			child.hide()


func _show_phone_creation_worksite() -> void:
	if current_screen == "phone_creation_worksite" and is_instance_valid(phone_creation_worksite):
		return

	if not is_instance_valid(phone_creation_worksite):
		_prepare_phone_creation_worksite()
	if not is_instance_valid(phone_creation_worksite):
		return
	if not bool(phone_creation_worksite.get("startup_setup_complete")):
		await _apply_phone_startup_settings_batched()
		await phone_creation_worksite.call("prepare_for_initial_load")
	if is_instance_valid(ui_layer):
		ui_layer.hide()
	if is_instance_valid(create_ui_layer):
		create_ui_layer.hide()
	if is_instance_valid(staff_ui_layer):
		staff_ui_layer.hide()

	ui_layer = null
	ui_root = null
	current_screen = "phone_creation_worksite"
	phone_creation_worksite.process_mode = Node.PROCESS_MODE_INHERIT
	phone_creation_worksite.show()
	for child in phone_creation_worksite.get_children():
		if child is CanvasLayer:
			child.show()

func _return_from_phone_creation_worksite() -> void:
	current_screen = "create"
	if is_instance_valid(phone_creation_worksite):
		phone_creation_worksite.process_mode = Node.PROCESS_MODE_DISABLED
		phone_creation_worksite.hide()
		for child in phone_creation_worksite.get_children():
			if child is CanvasLayer:
				child.hide()
	# Return to the Create access page. Keep the campus suspended until
	# the player explicitly presses BACK on that parent page.
	if is_instance_valid(create_ui_layer):
		create_ui_layer.show()
		ui_layer = create_ui_layer
		ui_root = create_ui_root



func _process_monthly_staff_payroll(month_key: String) -> void:
	if month_key == str(career.get("last_payroll_billed_month", "")):
		return
	var payroll := 0.0
	for employee in career.get("staff_employees", []):
		payroll += float(employee.get("monthly_salary", 0.0))
	var previous_balance := float(career.get("balance", 10000000.0))
	career["last_payroll_billed_month"] = month_key
	if payroll <= 0.0:
		_save_career()
		return
	if previous_balance < payroll:
		_save_career()
		_show_notice("PAYROLL UNPAID", "Your company needs %s for monthly staff salaries, but only has %s available. No money was deducted." % [_format_balance(payroll), _format_balance(previous_balance)])
		return
	career["balance"] = previous_balance - payroll
	if not _save_career():
		career["balance"] = previous_balance
		career["last_payroll_billed_month"] = _get_game_month_key(game_date_unix - 86400.0)
		_show_notice("PAYROLL NOT SAVED", "Monthly staff payroll could not be saved. Your balance has not changed.")
		return
	_update_home_status_bar()
	_update_staff_office_balance()
	_show_finance_toast(-payroll, "MONTHLY PAYROLL")


func _ensure_staff_data() -> void:
	if not career.has("staff_candidates") or not (career.get("staff_candidates") is Array):
		career["staff_candidates"] = []
	if not career.has("staff_employees") or not (career.get("staff_employees") is Array):
		career["staff_employees"] = []
	if not bool(career.get("staff_market_initialized", false)):
		var initial_candidates: Array = []
		for index in range(50):
			initial_candidates.append(_generate_staff_candidate())
		career["staff_candidates"] = initial_candidates
		career["staff_market_initialized"] = true
	# Remove retired staff attributes from existing saves during migration.
	for candidate_value in career["staff_candidates"]:
		if candidate_value is Dictionary:
			var candidate_data: Dictionary = candidate_value
			candidate_data.erase("ability")
			candidate_data.erase("potential")
			candidate_data.erase("reliability")
			candidate_data.erase("communication")
			candidate_data.erase("personality")
			candidate_data.erase("rarity")
	for employee_value in career["staff_employees"]:
		if employee_value is Dictionary:
			var employee_data: Dictionary = employee_value
			employee_data.erase("ability")
			employee_data.erase("potential")
			employee_data.erase("reliability")
			employee_data.erase("communication")
			employee_data.erase("personality")
			employee_data.erase("rarity")
			# Migrate employees from retired departments into the new three-team structure.
			if str(employee_data.get("department", "")) not in ["Development", "Marketing", "Research"]:
				var legacy_position := str(employee_data.get("position", "")).to_lower()
				if "research" in legacy_position or "analyst" in legacy_position or "scientist" in legacy_position:
					employee_data["department"] = "Research"
				elif "marketing" in legacy_position or "brand" in legacy_position or "social" in legacy_position or "recruit" in legacy_position:
					employee_data["department"] = "Marketing"
				else:
					employee_data["department"] = "Development"
	if not career.has("next_staff_candidate_id"):
		career["next_staff_candidate_id"] = 1
	# Older saves migrate to the current in-game month without triggering an instant refresh.
	if not career.has("last_candidate_refresh_month"):
		career["last_candidate_refresh_month"] = _get_game_month_key(game_date_unix)
	if not career.has("last_payroll_billed_month"):
		career["last_payroll_billed_month"] = _get_game_month_key(game_date_unix)


func _generate_staff_candidate() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	# Keep given names and surnames paired within nine international name pools.
	var international_names := {
		"China": {"first": ["Wei", "Yun", "Jia", "Ming", "Mei", "Hao", "Xinyi", "Lei", "Lina", "Jun", "Yating", "Chen"], "last": ["Wang", "Li", "Zhang", "Liu", "Chen", "Yang", "Huang", "Zhao", "Wu", "Zhou"]},
		"USA": {"first": ["James", "Olivia", "Ethan", "Ava", "Noah", "Madison", "Liam", "Grace", "Mason", "Chloe", "Logan", "Harper"], "last": ["Smith", "Johnson", "Williams", "Brown", "Miller", "Davis", "Wilson", "Taylor", "Anderson", "Thomas"]},
		"UK": {"first": ["Oliver", "Amelia", "George", "Isla", "Harry", "Charlotte", "Arthur", "Freya", "Oscar", "Florence", "Jack", "Emily"], "last": ["Smith", "Jones", "Taylor", "Brown", "Wilson", "Davies", "Evans", "Thomas", "Roberts", "Walker"]},
		"Belgium": {"first": ["Lucas", "Emma", "Arthur", "Louise", "Louis", "Alice", "Jules", "Marie", "Victor", "Elise", "Noah", "Lena"], "last": ["Peeters", "Janssens", "Maes", "Jacobs", "Mertens", "Willems", "Claes", "Goossens", "Dubois", "Lambert"]},
		"Netherlands": {"first": ["Daan", "Emma", "Sem", "Julia", "Milan", "Sophie", "Lars", "Tess", "Finn", "Lotte", "Bram", "Eva"], "last": ["de Jong", "Jansen", "de Vries", "van den Berg", "Bakker", "Visser", "Smit", "Meijer", "de Boer", "Mulder"]},
		"Poland": {"first": ["Jakub", "Zofia", "Antoni", "Julia", "Jan", "Maja", "Szymon", "Hanna", "Aleksander", "Alicja", "Filip", "Oliwia"], "last": ["Nowak", "Kowalski", "Wiśniewski", "Wójcik", "Kamiński", "Lewandowski", "Zieliński", "Szymański", "Woźniak", "Dąbrowski"]},
		"Nigeria": {"first": ["Chinedu", "Amara", "Tobi", "Adaora", "Ifeanyi", "Zainab", "Oluwaseun", "Nneka", "Emeka", "Amina", "Kelechi", "Temiloluwa"], "last": ["Okafor", "Adeyemi", "Balogun", "Eze", "Nwosu", "Adebayo", "Onyeka", "Ibrahim", "Ogunleye", "Mohammed"]},
		"Russia": {"first": ["Alexander", "Anastasia", "Dmitri", "Sofia", "Nikolai", "Ekaterina", "Mikhail", "Alina", "Ivan", "Daria", "Artem", "Natalia"], "last": ["Ivanov", "Smirnov", "Kuznetsov", "Popov", "Sokolov", "Lebedev", "Kozlov", "Novikov", "Morozov", "Volkov"]},
		"Spain": {"first": ["Hugo", "Lucia", "Mateo", "Sofia", "Martin", "Martina", "Leo", "Valeria", "Daniel", "Carmen", "Pablo", "Alba"], "last": ["Garcia", "Rodriguez", "Gonzalez", "Fernandez", "Lopez", "Martinez", "Sanchez", "Perez", "Gomez", "Martin"]}
	}
	var countries: Array = international_names.keys()
	var country: String = str(countries[rng.randi_range(0, countries.size() - 1)])
	var name_pool: Dictionary = international_names[country]
	var first_names: Array = name_pool["first"]
	var surnames: Array = name_pool["last"]
	var roles := {
		"Development": ["Software Developer", "Senior Developer", "Game Developer", "UI/UX Designer", "Systems Engineer"],
		"Research": ["Research Analyst", "Data Analyst", "Research Scientist", "Product Researcher", "Innovation Specialist"],
		"Marketing": ["Marketing Manager", "Marketing Specialist", "Brand Strategist", "Social Media Manager", "Advertising Specialist"]
	}
	var departments := ["Development", "Marketing", "Research"]
	var department: String = departments[rng.randi_range(0, departments.size() - 1)]
	var role_list: Array = roles[department]
	var efficiency := rng.randi_range(48, 99)
	var experience := rng.randi_range(0, 22)
	var base_salary := 145000.0
	match department:
		"Development": base_salary = 190000.0
		"Research": base_salary = 175000.0
		"Marketing": base_salary = 145000.0
	var salary := roundf(base_salary * (0.65 + float(efficiency) / 100.0) * (1.0 + float(experience) * 0.035) / 1000.0) * 1000.0
	var candidate_id := "candidate_%05d" % int(career.get("next_staff_candidate_id", 1))
	career["next_staff_candidate_id"] = int(career.get("next_staff_candidate_id", 1)) + 1
	return {
		"id": candidate_id,
		"full_name": str(first_names[rng.randi_range(0, first_names.size() - 1)]) + " " + str(surnames[rng.randi_range(0, surnames.size() - 1)]),
		"country": country,
		"age": rng.randi_range(21, 58),
		"gender": "Female" if rng.randi_range(0, 1) == 0 else "Male",
		"department": department,
		"position": role_list[rng.randi_range(0, role_list.size() - 1)],
		"efficiency": efficiency,
		"experience": experience,
		"education": ["Diploma", "Bachelor's Degree", "Master's Degree", "Doctorate"][rng.randi_range(0, 3)],
		"monthly_salary": salary
	}


func _refresh_staff_market_on_startup_batched() -> void:
	# The candidate market is a monthly game system, not a per-launch generator.
	# Offline cached careers remain read-only and must not generate or replace data.
	if api_client.career_cache_read_only:
		_update_campus_loading_range("Restoring Staff market", 100.0, 0.0, 2.0)
		return

	_ensure_staff_data()
	var current_month := _get_game_month_key(game_date_unix)
	if bool(career.get("staff_market_initialized", false)) and str(career.get("last_candidate_refresh_month", "")) == current_month:
		_update_campus_loading_range("Restoring Staff market", 100.0, 0.0, 2.0)
		return

	var refreshed_market: Array = []
	for index in range(50):
		refreshed_market.append(_generate_staff_candidate())
		if (index + 1) % 5 == 0 or index + 1 == 50:
			_update_campus_loading_range("Refreshing monthly Staff market", float(index + 1) * 2.0, 0.0, 2.0)
			await get_tree().process_frame
	career["staff_candidates"] = refreshed_market
	career["staff_market_initialized"] = true
	career["last_candidate_refresh_month"] = current_month
	_save_career()
	_update_campus_loading_range("Refreshing monthly Staff market", 100.0, 0.0, 2.0)


func _process_staff_market_refresh(current_month: String) -> void:
	var last_refresh_month := str(career.get("last_candidate_refresh_month", current_month))
	var current_parts := current_month.split("-")
	var previous_parts := last_refresh_month.split("-")
	if current_parts.size() != 2 or previous_parts.size() != 2:
		career["last_candidate_refresh_month"] = current_month
		_save_career()
		return
	var current_month_index := int(current_parts[0]) * 12 + int(current_parts[1])
	var previous_month_index := int(previous_parts[0]) * 12 + int(previous_parts[1])
	if current_month_index <= previous_month_index:
		return
	# Replace all 50 candidates once per in-game month, even off the staff screens.
	var refreshed_market: Array = []
	for index in range(50):
		refreshed_market.append(_generate_staff_candidate())
	career["staff_candidates"] = refreshed_market
	career["staff_market_initialized"] = true
	career["last_candidate_refresh_month"] = current_month
	_save_career()
	_refresh_staff_screen_data()


func _refresh_staff_screen_data() -> void:
	# Keep each prepared screen's shell and refresh only its data panel.
	var candidates: Array = career.get("staff_candidates", [])
	var employees: Array = career.get("staff_employees", [])
	var capacity := -1
	var business_name := str(career.get("company_name", "YOUR COMPANY"))
	var balance := float(career.get("balance", 0.0))
	var layout_values := _staff_screen_snapshot_values()

	if is_instance_valid(staff_market_screen):
		staff_market_screen.call("refresh_data", "market", candidates, employees, capacity, business_name, balance)
		if _save_generated_scene_snapshot("staff-market", staff_market_screen, layout_values, STAFF_SCREEN_SNAPSHOT_VERSION):
			_smart_cache_mark_runtime_refreshed("career.worksite.staff_market", _staff_market_refresh_values())
	if is_instance_valid(staff_management_screen):
		staff_management_screen.call("refresh_data", "management", candidates, employees, capacity, business_name, balance)
		if _save_generated_scene_snapshot("staff-management", staff_management_screen, layout_values, STAFF_SCREEN_SNAPSHOT_VERSION):
			_smart_cache_mark_runtime_refreshed("career.worksite.staff_management", _staff_management_refresh_values())

func _update_staff_office_balance() -> void:
	if is_instance_valid(staff_screen):
		staff_screen.update_balance(float(career.get("balance", 0.0)))


func _prepare_staff_scenes_batched() -> void:
	var layout_values := _staff_screen_snapshot_values()
	var market_values := _staff_market_refresh_values()
	var management_values := _staff_management_refresh_values()

	if not is_instance_valid(staff_ui_layer):
		staff_ui_layer = CanvasLayer.new()
		staff_ui_layer.name = "DigitalWorld_Prepared_Staff_Layer"
		staff_ui_layer.layer = 60
		add_child(staff_ui_layer)
	staff_ui_layer.hide()

	# A workspace already alive in this process needs only data refreshes. Do
	# not call open_batched(), which intentionally creates its first layout.
	if is_instance_valid(staff_market_screen) and is_instance_valid(staff_management_screen):
		staff_ui_layer.process_mode = Node.PROCESS_MODE_INHERIT
		if _smart_cache_needs_runtime_refresh("career.worksite.staff_market", market_values):
			await staff_market_screen.call(
				"refresh_data_batched", "market",
				career.get("staff_candidates", []), career.get("staff_employees", []), -1,
				str(career.get("company_name", "YOUR COMPANY")), float(career.get("balance", 0.0))
			)
			if _save_generated_scene_snapshot("staff-market", staff_market_screen, layout_values, STAFF_SCREEN_SNAPSHOT_VERSION):
				_smart_cache_mark_runtime_refreshed("career.worksite.staff_market", market_values)
		if _smart_cache_needs_runtime_refresh("career.worksite.staff_management", management_values):
			await staff_management_screen.call(
				"refresh_data_batched", "management",
				career.get("staff_candidates", []), career.get("staff_employees", []), -1,
				str(career.get("company_name", "YOUR COMPANY")), float(career.get("balance", 0.0))
			)
			if _save_generated_scene_snapshot("staff-management", staff_management_screen, layout_values, STAFF_SCREEN_SNAPSHOT_VERSION):
				_smart_cache_mark_runtime_refreshed("career.worksite.staff_management", management_values)
		staff_market_screen.hide()
		staff_management_screen.hide()
		staff_ui_layer.process_mode = Node.PROCESS_MODE_DISABLED
		_update_campus_loading_range("Restoring Staff screens", 100.0, 30.0, 38.0)
		return

	var base_staff_scene: PackedScene
	if not is_instance_valid(staff_market_screen):
		var cached_market_scene := _load_generated_scene_snapshot("staff-market", layout_values, STAFF_SCREEN_SNAPSHOT_VERSION)
		_staff_market_snapshot_hit = cached_market_scene != null
		var market_scene := cached_market_scene
		if market_scene == null:
			base_staff_scene = _load_feature_scene(STAFF_MARKET_SCENE_PATH, "Staff Market")
			if base_staff_scene == null:
				return
			market_scene = base_staff_scene
		staff_market_screen = market_scene.instantiate() as Control
		if not is_instance_valid(staff_market_screen):
			return
		staff_market_screen.name = "Prepared_Staff_Market"
		if _staff_market_snapshot_hit:
			_restore_cached_scene_node_references(staff_market_screen)
		staff_ui_layer.add_child(staff_market_screen)
		_connect_staff_screen_signals(staff_market_screen)
	else:
		_staff_market_snapshot_hit = true

	if not is_instance_valid(staff_management_screen):
		var cached_management_scene := _load_generated_scene_snapshot("staff-management", layout_values, STAFF_SCREEN_SNAPSHOT_VERSION)
		_staff_management_snapshot_hit = cached_management_scene != null
		var management_scene := cached_management_scene
		if management_scene == null:
			if base_staff_scene == null:
				base_staff_scene = _load_feature_scene(STAFF_MARKET_SCENE_PATH, "Staff Management")
			if base_staff_scene == null:
				return
			management_scene = base_staff_scene
		staff_management_screen = management_scene.instantiate() as Control
		if not is_instance_valid(staff_management_screen):
			return
		staff_management_screen.name = "Prepared_Staff_Management"
		if _staff_management_snapshot_hit:
			_restore_cached_scene_node_references(staff_management_screen)
		staff_ui_layer.add_child(staff_management_screen)
		_connect_staff_screen_signals(staff_management_screen)
	else:
		_staff_management_snapshot_hit = true

	staff_ui_layer.process_mode = Node.PROCESS_MODE_INHERIT
	if not _staff_market_snapshot_hit:
		_update_campus_loading_range("Preparing Staff Market", 0.0, 30.0, 34.0)
		await get_tree().process_frame
		staff_market_screen.connect("startup_progress", Callable(self, "_update_campus_loading_range").bind(30.0, 34.0))
		await staff_market_screen.call(
			"open_batched", "market",
			career.get("staff_candidates", []), career.get("staff_employees", []), -1,
			str(career.get("company_name", "YOUR COMPANY")), float(career.get("balance", 0.0))
		)
		staff_market_screen.hide()
		if _save_generated_scene_snapshot("staff-market", staff_market_screen, layout_values, STAFF_SCREEN_SNAPSHOT_VERSION):
			_staff_market_snapshot_hit = true
			_smart_cache_mark_runtime_refreshed("career.worksite.staff_market", market_values)
	else:
		if _smart_cache_needs_runtime_refresh("career.worksite.staff_market", market_values):
			await staff_market_screen.call(
				"refresh_data_batched", "market",
				career.get("staff_candidates", []), career.get("staff_employees", []), -1,
				str(career.get("company_name", "YOUR COMPANY")), float(career.get("balance", 0.0))
			)
			if _save_generated_scene_snapshot("staff-market", staff_market_screen, layout_values, STAFF_SCREEN_SNAPSHOT_VERSION):
				_smart_cache_mark_runtime_refreshed("career.worksite.staff_market", market_values)
		staff_market_screen.hide()

	if not _staff_management_snapshot_hit:
		_update_campus_loading_range("Preparing Staff Management", 0.0, 34.0, 38.0)
		await get_tree().process_frame
		staff_management_screen.connect("startup_progress", Callable(self, "_update_campus_loading_range").bind(34.0, 38.0))
		await staff_management_screen.call(
			"open_batched", "management",
			career.get("staff_candidates", []), career.get("staff_employees", []), -1,
			str(career.get("company_name", "YOUR COMPANY")), float(career.get("balance", 0.0))
		)
		staff_management_screen.hide()
		if _save_generated_scene_snapshot("staff-management", staff_management_screen, layout_values, STAFF_SCREEN_SNAPSHOT_VERSION):
			_staff_management_snapshot_hit = true
			_smart_cache_mark_runtime_refreshed("career.worksite.staff_management", management_values)
	else:
		if _smart_cache_needs_runtime_refresh("career.worksite.staff_management", management_values):
			await staff_management_screen.call(
				"refresh_data_batched", "management",
				career.get("staff_candidates", []), career.get("staff_employees", []), -1,
				str(career.get("company_name", "YOUR COMPANY")), float(career.get("balance", 0.0))
			)
			if _save_generated_scene_snapshot("staff-management", staff_management_screen, layout_values, STAFF_SCREEN_SNAPSHOT_VERSION):
				_smart_cache_mark_runtime_refreshed("career.worksite.staff_management", management_values)
		staff_management_screen.hide()

	staff_ui_layer.process_mode = Node.PROCESS_MODE_DISABLED
	_update_campus_loading_range("Restoring Staff screens", 100.0, 30.0, 38.0)

func _prepare_staff_scenes() -> void:
	if is_instance_valid(staff_market_screen) and is_instance_valid(staff_management_screen):
		return
	var staff_market_scene := _load_feature_scene(STAFF_MARKET_SCENE_PATH, "Staff Market")
	if staff_market_scene == null:
		return

	staff_ui_layer = CanvasLayer.new()
	staff_ui_layer.name = "DigitalWorld_Prepared_Staff_Layer"
	staff_ui_layer.layer = 60
	add_child(staff_ui_layer)
	staff_ui_layer.hide()

	staff_market_screen = staff_market_scene.instantiate()
	staff_market_screen.name = "Prepared_Staff_Market"
	staff_ui_layer.add_child(staff_market_screen)
	_connect_staff_screen_signals(staff_market_screen)
	staff_market_screen.open("market", career.get("staff_candidates", []), career.get("staff_employees", []), -1, str(career.get("company_name", "YOUR COMPANY")), float(career.get("balance", 0.0)))
	staff_market_screen.hide()

	staff_management_screen = staff_market_scene.instantiate()
	staff_management_screen.name = "Prepared_Staff_Management"
	staff_ui_layer.add_child(staff_management_screen)
	_connect_staff_screen_signals(staff_management_screen)
	staff_management_screen.open("management", career.get("staff_candidates", []), career.get("staff_employees", []), -1, str(career.get("company_name", "YOUR COMPANY")), float(career.get("balance", 0.0)))
	staff_management_screen.hide()


func _connect_staff_screen_signals(screen: Control) -> void:
	screen.back_requested.connect(_return_home_from_staff)
	screen.hire_requested.connect(_hire_staff_candidate)
	screen.dismiss_requested.connect(_request_staff_dismissal)


func _show_staff_scene() -> void:
	current_screen = "staffs"
	staff_gateway_active = true
	var root := _new_screen()
	root.name = "StaffManagementGatewayScreen"
	root.modulate.a = 0.0

	var vignette := ColorRect.new()
	vignette.name = "StaffGatewayVignette"
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vignette_shader := Shader.new()
	vignette_shader.code = """
shader_type canvas_item;
void fragment() {
	vec2 p = SCREEN_UV - vec2(0.5);
	float edge = smoothstep(0.22, 0.88, length(p));
	float top_shade = smoothstep(0.0, 0.75, SCREEN_UV.y) * 0.12;
	COLOR = vec4(vec3(0.0), edge * 0.42 + top_shade);
}
"""
	var vignette_material := ShaderMaterial.new()
	vignette_material.shader = vignette_shader
	vignette.material = vignette_material
	root.add_child(vignette)

	var viewport_size := get_viewport().get_visible_rect().size
	var compact := viewport_size.x < 820.0 or viewport_size.y < 560.0
	var margin_x := 14 if compact else 48
	var margin_y := 12 if compact else 24
	var frame := MarginContainer.new()
	frame.name = "StaffGatewayFrame"
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.add_theme_constant_override("margin_left", margin_x)
	frame.add_theme_constant_override("margin_right", margin_x)
	frame.add_theme_constant_override("margin_top", margin_y)
	frame.add_theme_constant_override("margin_bottom", margin_y)
	root.add_child(frame)

	var page := VBoxContainer.new()
	page.name = "StaffGatewayContent"
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10 if compact else 16)
	frame.add_child(page)

	var top_bar := HBoxContainer.new()
	top_bar.name = "StaffGatewayTopBar"
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.alignment = BoxContainer.ALIGNMENT_END
	page.add_child(top_bar)

	var back_button := _add_action_button(top_bar, "BACK  ‹", false, _return_home_from_staff_gateway)
	back_button.custom_minimum_size = Vector2(94 if compact else 124, 40 if compact else 48)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_style_landing_command_button(back_button, false)
	_apply_shared_page_typography(back_button, 13 if compact else 15)

	var heading := VBoxContainer.new()
	heading.name = "StaffGatewayHeading"
	heading.add_theme_constant_override("separation", 2 if compact else 5)
	page.add_child(heading)
	heading.add_child(_label("PEOPLE & OPERATIONS", 8 if compact else 10, Color("#D2A15C")))
	var title := _label("STAFF MANAGEMENT", 19 if compact else 28, Color("#F4F6FA"))
	title.name = "StaffGatewayTitle"
	heading.add_child(title)
	var subtitle := _label("Recruit your team or manage the employees already working for your company.", 9 if compact else 13, Color("#CFC7BA"))
	subtitle.name = "StaffGatewayDescription"
	heading.add_child(subtitle)

	var grid := GridContainer.new()
	grid.name = "StaffGatewayCardGrid"
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10 if compact else 18)
	grid.add_theme_constant_override("v_separation", 10 if compact else 18)
	page.add_child(grid)

	var horizontal_page_width := maxf(0.0, viewport_size.x - float(margin_x * 2))
	var card_width := maxf(1.0, (horizontal_page_width - (10.0 if compact else 18.0)) * 0.5)
	var available_grid_height := viewport_size.y - float(margin_y * 2) - (40.0 if compact else 48.0) - (76.0 if compact else 104.0) - (10.0 if compact else 16.0)
	var card_height := maxf(112.0 if compact else 190.0, available_grid_height)

	_add_staff_gateway_card(
		grid,
		"01",
		"STAFF MARKET",
		"RECRUIT YOUR TEAM",
		"Browse available candidates, compare their skills and hire employees for your company.",
		"OPEN STAFF MARKET  ›",
		card_width,
		card_height,
		compact,
		Callable(self, "_open_staff_screen").bind("market")
	)
	_add_staff_gateway_card(
		grid,
		"02",
		"STAFF MANAGEMENT",
		"MANAGE YOUR TEAM",
		"Review your employees, monitor your workforce and manage existing staff.",
		"OPEN STAFF MANAGEMENT  ›",
		card_width,
		card_height,
		compact,
		Callable(self, "_open_staff_screen").bind("management")
	)

	var entrance := create_tween()
	entrance.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	entrance.tween_property(root, "modulate:a", 1.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _add_staff_gateway_card(
	parent: GridContainer,
	number: String,
	title_text: String,
	descriptor: String,
	description_text: String,
	button_text: String,
	card_width: float,
	card_height: float,
	compact: bool,
	action: Callable
) -> void:
	var card := PanelContainer.new()
	card.name = title_text.replace(" ", "") + "GatewayCard"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(card_width, card_height)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.018, 0.065, 0.039, 0.84)
	card_style.border_color = Color(0.58, 0.46, 0.29, 0.62)
	card_style.set_border_width_all(1)
	card_style.border_width_top = 2
	card_style.set_corner_radius_all(18)
	card_style.shadow_color = Color(0.0, 0.025, 0.008, 0.48)
	card_style.shadow_size = 14
	card_style.shadow_offset = Vector2(0.0, 5.0)
	card_style.anti_aliasing = true
	card_style.content_margin_left = 12 if compact else 22
	card_style.content_margin_right = 12 if compact else 22
	card_style.content_margin_top = 10 if compact else 20
	card_style.content_margin_bottom = 10 if compact else 20
	card.add_theme_stylebox_override("panel", card_style)
	parent.add_child(card)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 4 if compact else 7)
	card.add_child(content)

	var top_line := HBoxContainer.new()
	top_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(top_line)
	var index := _label(number + "  /  STAFF SERVICES", 8 if compact else 10, Color("#D2A15C"))
	index.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_line.add_child(index)
	top_line.add_child(_label("✦", 12, Color("#D2A15C")))

	var card_title := _label(title_text, 15 if compact else 22, Color("#F4F6FA"))
	card_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_menu_3d_label(card_title, 1)
	content.add_child(card_title)
	content.add_child(_label(descriptor, 8 if compact else 10, Color("#BFA579")))

	var separator := ColorRect.new()
	separator.custom_minimum_size = Vector2(0, 1)
	separator.color = Color(0.58, 0.46, 0.29, 0.30)
	content.add_child(separator)

	var description := _label(description_text, 9 if compact else 13, Color("#CFC7BA"))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(description)

	var open_button := _add_action_button(content, button_text, true, action)
	open_button.custom_minimum_size = Vector2(0, 34 if compact else 48)
	open_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_landing_command_button(open_button, true)
	_apply_shared_page_typography(open_button, 10 if compact else 13)


func _open_staff_screen(screen_mode: String) -> void:
	current_screen = "staff_market" if screen_mode == "market" else "staff_management"
	# Keep the standalone Staff gateway visible behind the selected destination.
	# Other callers retain the legacy cleanup path if no gateway is active.
	if not staff_gateway_active:
		if is_instance_valid(ui_layer) and ui_layer != create_ui_layer:
			ui_layer.hide()
			ui_layer.queue_free()
		ui_layer = null
		ui_root = null
	if not is_instance_valid(staff_market_screen) or not is_instance_valid(staff_management_screen):
		_prepare_staff_scenes()
	if is_instance_valid(ui_layer) and staff_gateway_active:
		ui_layer.show()
	if is_instance_valid(staff_ui_layer):
		staff_ui_layer.process_mode = Node.PROCESS_MODE_INHERIT
		staff_ui_layer.show()
	staff_market_screen.hide()
	staff_management_screen.hide()
	staff_screen = staff_market_screen if screen_mode == "market" else staff_management_screen
	# Both pages are prepared during campus generation. Opening is visibility-only.
	staff_screen.show()


func _close_staff_overlay() -> void:
	if is_instance_valid(staff_market_screen):
		staff_market_screen.hide()
	if is_instance_valid(staff_management_screen):
		staff_management_screen.hide()
	staff_screen = null


func _return_home_from_staff() -> void:
	_close_staff_overlay()
	if staff_gateway_active and is_instance_valid(ui_layer):
		ui_layer.show()
		current_screen = "staffs"
		return
	staff_gateway_active = false
	if _resume_company_campus_after_phone_app():
		return
	_restore_home_after_standalone_screen()


func _return_home_from_staff_gateway() -> void:
	staff_gateway_active = false
	_close_staff_overlay()
	if _resume_company_campus_after_phone_app():
		return
	_restore_home_after_standalone_screen()


func _hire_staff_candidate(candidate_id: String) -> void:
	var market: Array = career.get("staff_candidates", [])
	for candidate_value in market:
		if not (candidate_value is Dictionary):
			continue
		var candidate: Dictionary = candidate_value
		if str(candidate.get("id", "")) != candidate_id:
			continue
		var candidate_name := str(candidate.get("name", candidate.get("full_name", "this candidate")))
		var salary := float(candidate.get("monthly_salary", 0.0))
		_show_confirmation("HIRE EMPLOYEE", "Hire %s to join your company?\n\nDepartment: %s\nMonthly salary: %s" % [candidate_name, str(candidate.get("department", "Unassigned")), _format_balance(salary)], "HIRE", Callable(self, "_apply_staff_hire_candidate").bind(candidate_id))
		return


func _apply_staff_hire_candidate(candidate_id: String) -> void:
	# Re-check that the selected candidate still exists after confirmation.
	var market: Array = career.get("staff_candidates", [])
	var team: Array = career.get("staff_employees", [])
	var candidate_index := -1
	for index in range(market.size()):
		if str(market[index].get("id", "")) == candidate_id:
			candidate_index = index
			break
	if candidate_index < 0:
		return
	var previous_market := market.duplicate(true)
	var previous_team := team.duplicate(true)
	var hired: Dictionary = market[candidate_index].duplicate(true)
	market.remove_at(candidate_index)
	team.append(hired)
	career["staff_candidates"] = market
	career["staff_employees"] = team
	if not _save_career():
		career["staff_candidates"] = previous_market
		career["staff_employees"] = previous_team
		_show_notice("HIRE NOT SAVED", "The employee could not be saved. No candidate was removed from the market.")
		return
	_refresh_staff_screen_data()
	_open_staff_screen("market")
func _request_staff_dismissal(employee_id: String) -> void:
	var employee_name := "this employee"
	for employee_value in career.get("staff_employees", []):
		if employee_value is Dictionary and str(employee_value.get("id", "")) == employee_id:
			employee_name = str(employee_value.get("name", employee_value.get("full_name", employee_name)))
			break
	_show_confirmation("DISMISS EMPLOYEE", "Dismiss %s from your company? This action cannot be undone." % employee_name, "DISMISS", Callable(self, "_dismiss_staff_employee").bind(employee_id))
func _dismiss_staff_employee(employee_id: String) -> void:
	var team: Array = career.get("staff_employees", [])
	var previous_team := team.duplicate(true)
	for index in range(team.size() - 1, -1, -1):
		if str(team[index].get("id", "")) == employee_id:
			team.remove_at(index)
			break
	career["staff_employees"] = team
	if not _save_career():
		career["staff_employees"] = previous_team
		_show_notice("DISMISSAL NOT SAVED", "Your employee roster has not changed.")
		return
	_refresh_staff_screen_data()
	_open_staff_screen("management")


func _assign_staff_department(employee_id: String, department: String) -> void:
	var team: Array = career.get("staff_employees", [])
	var previous_team := team.duplicate(true)
	for employee in team:
		if str(employee.get("id", "")) == employee_id:
			employee["department"] = department
			break
	career["staff_employees"] = team
	if not _save_career():
		career["staff_employees"] = previous_team
		_show_notice("ASSIGNMENT NOT SAVED", "The employee's department has not changed.")
		return
	_refresh_staff_screen_data()
	_open_staff_screen("management")


func _show_settings() -> void:
	if not is_instance_valid(ui_root):
		_new_screen()
	var compact := get_viewport().get_visible_rect().size.y < 520.0
	var shade := ColorRect.new()
	shade.name = "Settings_Dim_Backdrop"
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.002, 0.008, 0.025, 0.88)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(shade)

	var center := CenterContainer.new()
	center.name = "Settings_Direct_Content"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_theme_constant_override("margin_left", 28)
	center.add_theme_constant_override("margin_right", 28)
	center.add_theme_constant_override("margin_top", 16 if compact else 24)
	center.add_theme_constant_override("margin_bottom", 16 if compact else 24)
	ui_root.add_child(center)

	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.custom_minimum_size.x = minf(560.0, maxf(260.0, get_viewport().get_visible_rect().size.x - 56.0))
	stack.add_theme_constant_override("separation", 11 if compact else 18)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(stack)

	var accent := ColorRect.new()
	accent.custom_minimum_size = Vector2(96, 4)
	accent.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	accent.color = Color("#D2A15C")
	stack.add_child(accent)
	var eyebrow := _label("DIGITAL WORLD MOBILES", 13 if compact else 16, Color("#D2A15C"), HORIZONTAL_ALIGNMENT_CENTER)
	stack.add_child(eyebrow)
	var heading := _label("SETTINGS", 28 if compact else 34, Color("#f4f6fa"), HORIZONTAL_ALIGNMENT_CENTER)
	_apply_menu_3d_label(heading, 2)
	stack.add_child(heading)
	var description := _label("Personalise the presentation and sound of your game.", 16 if compact else 20, Color("#D6D0C5"), HORIZONTAL_ALIGNMENT_CENTER)
	stack.add_child(description)

	var quality_label := _label("GRAPHICS QUALITY", 16 if compact else 19, Color("#F2EDE4"))
	stack.add_child(quality_label)
	var quality := OptionButton.new()
	quality.custom_minimum_size = Vector2(0, 48 if compact else 58)
	quality.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for option in ["High", "Balanced", "Performance"]:
		quality.add_item(option)
	quality.select(0 if graphics_quality == "High" else (1 if graphics_quality == "Balanced" else 2))
	quality.item_selected.connect(func(index: int): graphics_quality = quality.get_item_text(index))
	_style_settings_dropdown(quality)
	_apply_shared_page_typography(quality, 18 if compact else 21)
	stack.add_child(quality)

	var sound := CheckButton.new()
	sound.text = "SOUND ENABLED"
	sound.custom_minimum_size.y = 42 if compact else 52
	sound.button_pressed = sound_enabled
	sound.toggled.connect(func(enabled: bool): sound_enabled = enabled)
	_apply_shared_page_typography(sound, 18 if compact else 20)
	sound.add_theme_color_override("font_color", Color("#F2EDE4"))
	stack.add_child(sound)

	var done_button := _add_action_button(stack, "DONE", true, Callable())
	done_button.custom_minimum_size = Vector2(0, 52 if compact else 62)
	_style_landing_command_button(done_button, true)
	_apply_shared_page_typography(done_button, 18 if compact else 21)
	done_button.pressed.connect(_close_settings_overlay.bind(shade, center))

func _style_settings_dropdown(selector: OptionButton) -> void:
	selector.focus_mode = Control.FOCUS_NONE
	var field := StyleBoxFlat.new()
	field.bg_color = Color("#202326")
	field.border_color = Color("#806239")
	field.set_border_width_all(1)
	field.set_corner_radius_all(14)
	field.content_margin_left = 16
	field.content_margin_right = 16
	field.content_margin_top = 12
	field.content_margin_bottom = 12
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		selector.add_theme_stylebox_override(state, field)
	selector.add_theme_color_override("font_color", Color("#EEE9DF"))
	selector.add_theme_color_override("font_hover_color", Color("#F2EDE4"))
	selector.add_theme_color_override("font_pressed_color", Color("#F2EDE4"))
	selector.add_theme_color_override("font_focus_color", Color("#F2EDE4"))
	var popup := selector.get_popup()
	popup.min_size = Vector2i(maxi(roundi(selector.custom_minimum_size.x), 280), 0)
	popup.add_theme_font_size_override("font_size", 19)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("#1B1E20")
	panel.border_color = Color("#C58A3A")
	panel.set_border_width_all(2)
	panel.set_corner_radius_all(12)
	popup.add_theme_stylebox_override("panel", panel)
	var item_idle := StyleBoxFlat.new()
	item_idle.bg_color = Color("#1B1E20")
	item_idle.set_corner_radius_all(7)
	item_idle.content_margin_left = 14
	item_idle.content_margin_right = 14
	item_idle.content_margin_top = 12
	item_idle.content_margin_bottom = 12
	popup.add_theme_stylebox_override("hover", item_idle)
	popup.add_theme_stylebox_override("pressed", item_idle)
	popup.add_theme_stylebox_override("focus", item_idle)
	popup.add_theme_color_override("font_color", Color("#EEE9DF"))
	popup.add_theme_color_override("font_hover_color", Color("#F2EDE4"))
	popup.add_theme_color_override("font_pressed_color", Color("#F2EDE4"))
	popup.add_theme_color_override("font_focus_color", Color("#F2EDE4"))
	popup.add_theme_constant_override("v_separation", 10)
	popup.add_theme_constant_override("outline_size", 1)
	popup.add_theme_color_override("font_outline_color", Color("#101214"))

func _close_settings_overlay(shade: Control, center: Control) -> void:
	if is_instance_valid(shade):
		shade.queue_free()
	if is_instance_valid(center):
		center.queue_free()

func _confirm_exit() -> void:
	_show_confirmation("EXIT DIGITAL WORLD MOBILES", "Are you sure you want to leave Digital World Mobiles? Your online company data will remain in your account.", "EXIT", Callable(self, "_exit_digitalworld"))


func _exit_digitalworld() -> void:
	get_tree().quit()
func _show_confirmation(title_text: String, message_text: String, action_text: String, action: Callable) -> void:
	var modal := _ensure_confirm_modal()
	if is_instance_valid(modal):
		modal.show_confirmation(title_text, message_text, action_text, action)


func _show_action_notice(title_text: String, message_text: String, action_text: String, action: Callable) -> void:
	var modal := _ensure_confirm_modal()
	if is_instance_valid(modal) and modal.has_method("show_action_notice"):
		modal.call("show_action_notice", title_text, message_text, action_text, action)


func _show_notice(title_text: String, message_text: String) -> void:
	var modal := _ensure_confirm_modal()
	if is_instance_valid(modal):
		modal.show_notice(title_text, message_text)

func _add_plain_background(root: Control, color: Color) -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = color
	root.add_child(backdrop)

func _panel(background: Color, border: Color, radius: int) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0, 0, 0, 0.18)
	style.shadow_size = 8
	panel.add_theme_stylebox_override("panel", style)
	return panel

func _margin(parent: Control, left: int, right: int, top: int, bottom: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", left)
	margin.add_theme_constant_override("margin_right", right)
	margin.add_theme_constant_override("margin_top", top)
	margin.add_theme_constant_override("margin_bottom", bottom)
	parent.add_child(margin)
	return margin

func _apply_shared_page_typography(control: Control, font_size: int) -> void:
	var stix_font := FontVariation.new()
	stix_font.base_font = load("res://assets/fonts/STIXTwoText[wght].ttf")
	stix_font.variation_embolden = 0.7
	control.add_theme_font_override("font", stix_font)
	control.add_theme_font_size_override("font_size", font_size)


func _label(text_value: String, size: int, color: Color, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text_value
	_apply_shared_page_typography(label, size + 2)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = alignment
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _add_action_button(parent: Node, caption: String, primary: bool, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 44)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_shared_page_typography(button, 13)
	button.add_theme_color_override("font_color", Color("#ffffff") if primary else Color("#E5E0D6"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	_style_button(button, primary)
	if callback.is_valid():
		button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _hero_font_base(font_variation: FontVariation) -> void:
	font_variation.base_font = load("res://assets/fonts/STIXTwoText[wght].ttf")
	font_variation.variation_embolden = 0.7


func _style_glass_menu_button(button: Button, primary: bool) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#6F4B20") if primary else Color("#24282A")
		if state == "hover":
			style.bg_color = Color("#8B622A") if primary else Color("#303437")
		elif state == "pressed":
			style.bg_color = Color("#523817") if primary else Color("#191C1E")
		style.border_color = Color("#79613D") if primary else Color("#515355")
		style.set_border_width_all(1)
		style.border_width_top = 2
		style.border_width_left = 1
		style.set_corner_radius_all(11)
		style.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
		style.shadow_size = 10 if primary else 7
		style.shadow_offset = Vector2(0, 4)
		style.anti_aliasing = true
		style.content_margin_left = 14
		style.content_margin_right = 14
		style.content_margin_top = 10
		style.content_margin_bottom = 10
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color("#F2EDE4"))
	button.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	button.add_theme_color_override("font_pressed_color", Color("#FFFFFF"))
	button.add_theme_color_override("font_focus_color", Color("#FFFFFF"))
	_apply_shared_page_typography(button, 20)
	button.add_theme_color_override("font_outline_color", Color("#211A11"))
	button.add_theme_constant_override("outline_size", 1)
	button.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	button.add_theme_constant_override("shadow_offset_x", 1)
	button.add_theme_constant_override("shadow_offset_y", 2)

func _apply_menu_3d_label(label: Label, depth: int = 3) -> void:
	# Layered outline and offset shadow give every menu caption a consistent
	# raised, extruded finish while keeping the interface crisp on mobile.
	label.add_theme_color_override("font_outline_color", Color("#2D261C"))
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.025, 0.012, 0.92))
	label.add_theme_constant_override("shadow_offset_x", depth)
	label.add_theme_constant_override("shadow_offset_y", depth + 2)


func _style_button(button: Button, primary: bool) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#93652C") if primary else Color("#292D2F")
		if state == "hover":
			style.bg_color = Color("#AA7837") if primary else Color("#373B3D")
		elif state == "pressed":
			style.bg_color = Color("#6D4A20") if primary else Color("#202325")
		style.border_color = Color("#85683F") if primary else Color("#515456")
		style.set_border_width_all(1)
		style.set_corner_radius_all(9)
		style.content_margin_left = 10
		style.content_margin_right = 10
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		button.add_theme_stylebox_override(state, style)

func _style_line_edit(field: LineEdit) -> void:
	field.add_theme_color_override("font_color", Color("#EEE9DF"))
	field.add_theme_color_override("font_placeholder_color", Color("#A9A297"))
	field.add_theme_color_override("caret_color", Color("#C58A3A"))
	field.add_theme_color_override("selection_color", Color(0.58, 0.39, 0.16, 0.42))
	for state in ["normal", "focus", "read_only"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#1B1E20")
		style.border_color = Color("#4A4740") if state != "focus" else Color("#C58A3A")
		style.set_border_width_all(1)
		style.set_corner_radius_all(10)
		style.shadow_color = Color(0.0, 0.0, 0.0, 0.18)
		style.shadow_size = 5
		style.content_margin_left = 14
		style.content_margin_right = 14
		style.content_margin_top = 9
		style.content_margin_bottom = 9
		field.add_theme_stylebox_override(state, style)

func _add_spacer(parent: VBoxContainer, height: int) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size.y = height
	parent.add_child(spacer)
