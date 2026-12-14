extends SceneTree

const TestFactoryScene = preload("res://scenes/building_runtime.tscn")
const BuildingEngineScript = preload("res://scripts/world/building_engine.gd")
const BuildingInternalLayoutScript = preload("res://scripts/world/building_internal_layout.gd")
const SkyscraperFacadeBuilderScript = preload("res://scripts/world/skyscraper_facade_builder.gd")
const HumanoidStepUpController = preload("res://scripts/world/humanoid_step_up_controller.gd")


class VerticalAccessAdjustmentTarget extends Node:
	var applied_configuration: Dictionary = {}

	func can_support_vertical_access(
		requested_floor_count: int,
		requested_depth: float,
		requested_width: float,
		_requested_elevator_count: int,
		_requested_staircase_count: int,
	) -> bool:
		return requested_floor_count <= 1 or (requested_depth >= 10.0 and requested_width >= 10.0)

	func apply_building_configuration(requested_configuration: Dictionary) -> bool:
		applied_configuration = requested_configuration.duplicate(true)
		return true


func _initialize() -> void:
	call_deferred("_run_building_worksite_test")


func _run_building_worksite_test() -> void:
	print("BUILDING_WORKSITE_SMOKE_TEST: START")
	var factory := TestFactoryScene.instantiate() as Node3D
	if factory == null:
		_fail("The Test Factory scene could not be instantiated.")
		return
	root.add_child(factory)
	await process_frame
	if not await _verify_humanoid_step_up_controller():
		_fail("The shared player controller must climb a low step automatically and continue blocking a wall above its step-up limit.")
		return

	var original_player := factory.find_child("PlayerCharacter", true, false)
	var original_building := factory.find_child("TestBuilding01", true, false)
	var original_elevator := factory.find_child("TestFactoryElevatorSystem", true, false)
	var original_entrance_system := original_building.find_child("EntranceDoorSystem", true, false) as Node3D if original_building != null else null
	var navigation_button := factory.find_child("TestFactoryBuildingWorksiteButton", true, false) as Button
	if navigation_button == null or not bool(navigation_button.get_meta("opens_building_worksite", false)):
		_fail("The Test Factory is missing its Building Worksite navigation button.")
		return
	if original_building == null or original_elevator == null or original_player == null or original_entrance_system == null:
		_fail("The original Test Factory building, elevator, entrance door and player must be present.")
		return
	var original_entrance_left := original_building.find_child("EntranceDoorLeafLeft", true, false) as AnimatableBody3D
	var original_entrance_collision := original_entrance_left.get_node_or_null("EntranceDoorLeafCollision") as CollisionShape3D if original_entrance_left != null else null
	var original_entrance_box := original_entrance_collision.shape as BoxShape3D if original_entrance_collision != null else null
	var measured_threshold_height := original_entrance_collision.position.y - original_entrance_box.size.y * 0.5 if original_entrance_box != null else -1.0
	if (
		original_entrance_box == null
		or not is_equal_approx(float(original_building.get_meta("front_entry_door_leaf_bottom_metres", -1.0)), 0.0)
		or not is_equal_approx(float(original_building.get_meta("front_entry_door_leaf_top_metres", -1.0)), 2.65)
		or not is_equal_approx(float(original_building.get_meta("front_entry_threshold_height_metres", -1.0)), 0.0)
		or not is_equal_approx(measured_threshold_height, 0.0)
	):
		_fail("The entrance door leaves and doorway infill must begin flush with the ground floor; the former 15 cm raised threshold must be removed.")
		return
	var original_entrance_open_center_x := float(original_entrance_left.get_meta("open_center_x", -1.0)) if original_entrance_left != null else -1.0
	if int(factory.get_meta("building_floor_count", -1)) != 10 or int(factory.get_meta("rooms_per_floor", -1)) != 12 or str(factory.get_meta("room_door_type", "")) != "Push/Pull":
		_fail("The default Test Factory must begin with ten floors and twelve rooms per floor.")
		return
	if str(original_building.get_meta("building_body_type", "")) != "Conventional Body" or not bool(original_building.get_meta("conventional_shell_visual_enabled", false)) or original_building.find_child("TestBuildingCurtainWallGlass", true, false) != null:
		_fail("The default ten-floor Test Factory must use the normal visible Conventional Body without skyscraper curtain-wall geometry.")
		return
	if bool(factory.get_meta("balcony_enabled", true)) or original_building.find_child("TestBuildingBalconyDecks", true, false) != null:
		_fail("Balconies must remain disabled by default until the player enables them in the Worksite.")
		return
	if not bool(factory.get_meta("room_dimensions_auto_calculated", false)) or str(factory.get_meta("room_sizing_mode", "")) != "automatic_from_building_width_depth_and_selected_room_count" or int(factory.get_meta("maximum_supported_rooms_per_floor", -1)) != 21:
		_fail("Default room-capacity metadata mismatch: auto=%s, mode=%s, max=%s, width=%s, depth=%s." % [
			str(factory.get_meta("room_dimensions_auto_calculated", false)),
			str(factory.get_meta("room_sizing_mode", "")),
			str(factory.get_meta("maximum_supported_rooms_per_floor", -1)),
			str(factory.get("building_size").x),
			str(factory.get("building_size").y)
		])
		return
	if int(factory.call("get_max_supported_rooms_per_floor", 24.0, 32.0)) < 2 or int(factory.call("get_max_supported_rooms_per_floor", 24.0, 32.0)) >= 12 or int(factory.call("get_max_supported_rooms_per_floor", 60.0, 32.0)) < 13 or int(factory.call("get_max_supported_rooms_per_floor", 348.0, 32.0)) != 100:
		_fail("The capacity calculator must support smaller buildings with fewer rooms, unlock more than twelve rooms at 60 m, and support one hundred at 348 × 32 m.")
		return
	if not is_equal_approx(BuildingEngineScript.MIN_ROOM_WIDTH_METRES, 3.4) or not is_equal_approx(BuildingEngineScript.MIN_ROOM_DEPTH_METRES, 3.2) or BuildingEngineScript.get_max_supported_rooms_per_floor(48.0, 8.0) != 0:
		_fail("The shared capacity rule must enforce the minimum 3.4 m room width and 3.2 m room depth.")
		return

	var invalid_engine := BuildingEngineScript.new()
	var invalid_low: Dictionary = invalid_engine.apply_configuration(factory, {"floor_count": 0})
	var invalid_high: Dictionary = invalid_engine.apply_configuration(factory, {"floor_count": 31})
	var invalid_rooms_low: Dictionary = invalid_engine.apply_configuration(factory, {"rooms_per_floor": 1})
	var invalid_rooms_high: Dictionary = invalid_engine.apply_configuration(factory, {"rooms_per_floor": 101})
	var legacy_shape_payload: Dictionary = invalid_engine.apply_configuration(factory, {"building_shape": "retired"})
	var vertical_access_target := VerticalAccessAdjustmentTarget.new()
	var adjusted_multifloor_result: Dictionary = invalid_engine.apply_configuration(
		vertical_access_target,
		{"floor_count": 10, "rooms_per_floor": 2, "building_width_metres": 14, "building_depth_metres": 22}
	)
	var invalid_width_too_small: Dictionary = invalid_engine.apply_configuration(factory, {"building_width_metres": 8})
	var invalid_depth_too_large: Dictionary = invalid_engine.apply_configuration(factory, {"building_depth_metres": 402})
	var invalid_door_type: Dictionary = invalid_engine.apply_configuration(factory, {"door_type": "Folding"})
	var invalid_door_design: Dictionary = invalid_engine.apply_configuration(factory, {"door_design": "Stone"})
	var invalid_exterior_paint: Dictionary = invalid_engine.apply_configuration(factory, {"exterior_paint_color": "not-a-color"})
	var invalid_exterior_gradient_paint: Dictionary = invalid_engine.apply_configuration(factory, {"exterior_paint_gradient_color": "not-a-gradient"})
	var invalid_interior_gradient_direction: Dictionary = invalid_engine.apply_configuration(factory, {"interior_paint_gradient_direction": 4})
	var invalid_floor_design: Dictionary = invalid_engine.apply_configuration(factory, {"floor_design": "Random Pattern"})
	var invalid_floor_color: Dictionary = invalid_engine.apply_configuration(factory, {"floor_color": "not-a-color"})
	var invalid_building_body_type: Dictionary = invalid_engine.apply_configuration(factory, {"building_body_type": "Concrete Tower"})
	var retired_style_input: Dictionary = invalid_engine.apply_configuration(factory, {"building_style": "Glass House"})
	var legacy_glass_type_input: Dictionary = invalid_engine.apply_configuration(factory, {"glass_type": "Transparent"})
	var legacy_balcony_density_ignored: Dictionary = invalid_engine.apply_configuration(vertical_access_target, {"balcony_enabled": true, "balcony_density": "Extreme"})
	if bool(invalid_low.get("ok", true)) or bool(invalid_high.get("ok", true)):
		_fail("The Building Engine must reject floor counts outside the 1–30 range.")
		return
	if bool(invalid_rooms_low.get("ok", true)) or bool(invalid_rooms_high.get("ok", true)):
		_fail("The Building Engine must reject values outside the supported 2–100 room-count range.")
		return
	if not bool(legacy_shape_payload.get("ok", false)) or legacy_shape_payload.get("configuration", {}).has("building_shape") or invalid_engine.configuration.has("building_shape") or factory.has_meta("building_engine_building_shape"):
		_fail("Legacy shape settings must be ignored; the active building configuration must remain square-only.")
		return
	var minimum_internal_core_width := BuildingInternalLayoutScript.get_required_building_width_metres(2, 1)
	var minimum_internal_core_depth := BuildingInternalLayoutScript.get_required_building_depth_metres(1, 2)
	if (
		not bool(factory.call("can_support_vertical_access", 1, 10.0))
		or bool(factory.call("can_support_vertical_access", 2, minimum_internal_core_depth, minimum_internal_core_width - 2.0))
		or not bool(factory.call("can_support_vertical_access", 2, minimum_internal_core_depth, minimum_internal_core_width))
	):
		_fail("The vertical-access capacity check must honour the calculated minimum footprint for its two-lift and one-staircase core.")
		return
	if (
		not bool(adjusted_multifloor_result.get("ok", false))
		or int(adjusted_multifloor_result.get("configuration", {}).get("building_width_metres", -1)) != minimum_internal_core_width
		or int(adjusted_multifloor_result.get("configuration", {}).get("building_depth_metres", -1)) != 22
		or int(vertical_access_target.applied_configuration.get("building_width_metres", -1)) != minimum_internal_core_width
		or int(vertical_access_target.applied_configuration.get("building_depth_metres", -1)) != 22
	):
		_fail("The Building Engine must automatically adjust a 14 m footprint to the 16 m minimum required by its two internal lifts and staircase, while preserving the 22 m depth.")
		return
	var adjusted_floor_functions: Dictionary = adjusted_multifloor_result.get("configuration", {}).get("floor_function_availability", {})
	if not bool(adjusted_floor_functions.get("stairs", false)) or not bool(adjusted_floor_functions.get("elevators", false)) or bool(adjusted_floor_functions.get("roof", true)) or not bool(adjusted_floor_functions.get("skyscraper_body", false)):
		_fail("Ten floors must expose stairs and elevators, disable the automatic roof, and make Skyscraper Body available.")
		return
	var single_floor_functions := BuildingEngineScript.get_floor_function_availability(1)
	if bool(single_floor_functions.get("stairs", true)) or bool(single_floor_functions.get("elevators", true)) or not bool(single_floor_functions.get("roof", false)):
		_fail("One floor must remain a ground-only building without stairs/elevators and retain the automatic roof.")
		return
	if bool(invalid_width_too_small.get("ok", true)) or bool(invalid_depth_too_large.get("ok", true)):
		_fail("The Building Engine must reject invalid building dimensions outside the supported 2 m footprint steps.")
		return
	if bool(invalid_door_type.get("ok", true)):
		_fail("The Building Engine must reject Door Types other than Sliding and Push/Pull.")
		return
	if bool(invalid_door_design.get("ok", true)):
		_fail("The Building Engine must reject door systems outside Glass, Metal and Wood.")
		return
	if bool(invalid_exterior_paint.get("ok", true)):
		_fail("The Building Engine must reject malformed HEX paint colors.")
		return
	if bool(invalid_exterior_gradient_paint.get("ok", true)) or bool(invalid_interior_gradient_direction.get("ok", true)):
		_fail("The Building Engine must reject invalid gradient endpoint colors and unsupported gradient directions.")
		return
	if bool(invalid_floor_design.get("ok", true)) or bool(invalid_floor_color.get("ok", true)):
		_fail("The Building Engine must reject unsupported floor designs and malformed floor colors.")
		return
	if bool(invalid_building_body_type.get("ok", true)) or bool(retired_style_input.get("ok", true)):
		_fail("The Building Engine must reject unsupported body types and retired style inputs.")
		return
	if not bool(legacy_balcony_density_ignored.get("ok", false)) or str(legacy_balcony_density_ignored.get("configuration", {}).get("balcony_layout", "")) != "Continuous Perimeter":
		_fail("Legacy balcony-density save data must be ignored and normalized to the continuous perimeter layout.")
		return
	if not bool(legacy_glass_type_input.get("ok", false)) or invalid_engine.configuration.has("glass_type") or factory.has_meta("glass_type"):
		_fail("Legacy Glass Type data must be ignored; the Building Engine must not expose, store or apply a selectable glass type.")
		return
	if invalid_engine.configuration.has("building_style"):
		_fail("The Building Engine default configuration must no longer store a separate Building Style field.")
		return
	if int(factory.get_meta("building_floor_count", -1)) != 10 or int(factory.get_meta("rooms_per_floor", -1)) != 12 or str(factory.get_meta("room_door_type", "")) != "Push/Pull":
		_fail("Invalid configuration inputs must not modify the Test Factory's current floors, rooms or door type.")
		return

	navigation_button.pressed.emit()
	await process_frame

	var worksite := factory.find_child("BuildingWorksite", true, false) as CanvasLayer
	if worksite == null or not bool(worksite.get_meta("opened_from_test_factory", false)):
		_fail("The Building Worksite did not open as an overlay from the Test Factory.")
		return
	if worksite.layer <= 30:
		_fail("The Building Worksite must render above the existing Test Factory controls.")
		return
	var worksite_screen := worksite.find_child("BuildingWorksiteScreen", true, false) as Control
	var shared_worksite_root := worksite.find_child("WorksiteRoot", true, false) as Control
	var shared_worksite_backdrop := worksite.find_child("WorksiteBackdrop", true, false) as ColorRect
	var shared_worksite_content := worksite.find_child("WorksiteMainContent", true, false) as VBoxContainer
	var shared_worksite_progress := worksite.find_child("WorksiteProgress", true, false) as VBoxContainer
	var shared_worksite_footer := worksite.find_child("WorksiteFooter", true, false) as VBoxContainer
	var shared_worksite_header := worksite.find_child("WorksiteHeader", true, false) as HBoxContainer
	var shared_worksite_back_button := worksite.find_child("BuildingWorksiteBackButton", true, false) as Button
	var shared_worksite_actions := worksite.find_child("BuildingWorksiteActions", true, false) as BoxContainer
	if (
		shared_worksite_root == null
		or shared_worksite_backdrop == null
		or shared_worksite_content == null
		or shared_worksite_progress == null
		or shared_worksite_footer == null
		or shared_worksite_header == null
		or shared_worksite_back_button == null
		or shared_worksite_actions == null
	):
		_fail("The Building Worksite must use the shared Worksite root, backdrop, progress context, main content and footer structure.")
		return
	if (
		worksite_screen == null
		or worksite_screen.get_parent() != shared_worksite_root
		or shared_worksite_backdrop.get_parent() != shared_worksite_root
		or shared_worksite_progress.get_parent() != shared_worksite_header
		or shared_worksite_header.get_child_count() != 3
		or shared_worksite_header.get_child(0) != shared_worksite_back_button
		or not bool((shared_worksite_header.get_child(1) as Control).size_flags_horizontal & Control.SIZE_EXPAND_FILL)
		or shared_worksite_header.get_child(2) != shared_worksite_progress
		or str(shared_worksite_root.get_meta("worksite_layout", "")) != "phone_creation_split_preview_controls"
		or shared_worksite_actions.get_parent() != shared_worksite_footer
		or str(shared_worksite_back_button.get_meta("worksite_navigation_role", "")) != "back"
		or not bool(shared_worksite_root.get_meta("standard_worksite_shell", false))
		or str(shared_worksite_progress.get_meta("worksite_mode", "")) != "single_stage_configuration"
		or shared_worksite_content.find_child("BuildingConfigurationControls", true, false) == null
	):
		_fail("The shared Worksite shell roles must wrap the original Building Worksite navigation, configuration and actions.")
		return
	var worksite_theme: Theme = worksite_screen.theme if worksite_screen != null else null
	if worksite_screen == null or worksite_theme == null or not bool(worksite_screen.get_meta("custom_worksite_theme_applied", false)):
		_fail("The Building Worksite must apply its own complete local theme instead of inheriting the project-wide Godot theme.")
		return
	if (
		not worksite_theme.has_stylebox("normal", "Button")
		or not worksite_theme.has_stylebox("disabled", "Button")
		or not worksite_theme.has_stylebox("slider", "HSlider")
		or not worksite_theme.has_stylebox("normal", "LineEdit")
		or not worksite_theme.has_stylebox("disabled", "LineEdit")
		or not worksite_theme.has_stylebox("normal", "TextEdit")
		or not worksite_theme.has_stylebox("panel", "PanelContainer")
		or not worksite_theme.has_stylebox("panel", "PopupMenu")
		or not worksite_theme.has_icon("checked", "CheckButton")
		or not worksite_theme.has_icon("arrow", "OptionButton")
	):
		_fail("The Worksite theme must provide custom button states, slider tracks, text fields, editor panels, dropdown menus and toggle/dropdown icons.")
		return

	# Exercise the real Create callback failure path and the in-Worksite copy panel.
	factory.call("_on_building_worksite_create_requested", {
		"floor_count": 10,
		"rooms_per_floor": 12,
		"building_width_metres": 8,
		"building_depth_metres": 32
	})
	await process_frame
	var creation_debug_panel := worksite.find_child("BuildingCreationDebugPanel", true, false) as Control
	var creation_debug_log_view := worksite.find_child("BuildingCreationDebugLog", true, false) as TextEdit
	var creation_debug_copy_button := worksite.find_child("BuildingCreationDebugCopyButton", true, false) as Button
	if creation_debug_panel == null or creation_debug_log_view == null or creation_debug_copy_button == null or not creation_debug_log_view.text.contains("footprint_validation") or not creation_debug_log_view.text.contains("10 and 400"):
		_fail("A failed Create request must open the diagnostic panel with the stage, validation details and requested configuration.")
		return
	if bool(worksite.get_meta("creation_debug_panel_visible", false)) != true or bool(worksite.get_meta("creation_debug_copy_available", false)) != true:
		_fail("The creation failure panel must expose its Copy Logs action and visible state.")
		return
	creation_debug_copy_button.pressed.emit()
	await process_frame
	if creation_debug_copy_button.text != "LOGS COPIED":
		_fail("The diagnostic Copy Logs button must copy the full failure log and confirm the action.")
		return
	worksite.call("_close_creation_debug_panel")
	await process_frame
	if bool(worksite.get_meta("creation_debug_panel_visible", true)) or bool(worksite.get("creation_pending")):
		_fail("Closing the diagnostic panel must leave the Worksite usable for another Create attempt.")
		return
	var floor_button := worksite.find_child("BuildingFloorCountButton", true, false) as Button
	var rooms_button := worksite.find_child("BuildingRoomsPerFloorButton", true, false) as Button
	var building_width_button := worksite.find_child("BuildingWidthButton", true, false) as Button
	var building_depth_button := worksite.find_child("BuildingDepthButton", true, false) as Button
	var door_type_button := worksite.find_child("BuildingDoorTypeButton", true, false) as Button
	var building_body_type_button := worksite.find_child("BuildingBodyTypeButton", true, false) as Button
	var balcony_button := worksite.find_child("BuildingBalconyButton", true, false) as Button
	var floor_design_button := worksite.find_child("BuildingFloorDesignButton", true, false) as Button
	var paint_button := worksite.find_child("BuildingPaintButton", true, false) as Button
	var roof_access_button := worksite.find_child("BuildingAutomaticRoofAccessButton", true, false) as Button
	var create_button := worksite.find_child("CreateBuildingButton", true, false) as Button
	var back_button := worksite.find_child("BuildingWorksiteBackButton", true, false) as Button
	var vertical_access_button := worksite.find_child("BuildingVerticalAccessButton", true, false) as Button
	var construction_worker_count_button := worksite.find_child("BuildingConstructionWorkerCountButton", true, false) as Button
	var modal := factory.find_child("TestFactory_Confirm_Modal", true, false) as CanvasLayer
	if modal == null:
		modal = root.find_child("DigitalWorld_Confirm_Modal", true, false) as CanvasLayer
	var top_bar := worksite.find_child("WorksiteHeader", true, false) as HBoxContainer
	var configuration_root := worksite.find_child("BuildingConfigurationControls", true, false) as VBoxContainer
	var component_grid := worksite.find_child("BuildingConfigurationGrid", true, false) as GridContainer
	var worksite_workspace := worksite.find_child("BuildingWorksiteWorkspace", true, false) as BoxContainer
	var preview_region := worksite.find_child("BuildingPreviewRegion", true, false) as Control
	var preview_container := worksite.find_child("BuildingPreviewViewportContainer", true, false) as SubViewportContainer
	var preview_viewport := worksite.find_child("BuildingPreviewViewport", true, false) as SubViewport
	await process_frame
	var preview_model := worksite.find_child("BuildingPreviewModel", true, false) as Node3D
	var preview_world := preview_viewport.get_node_or_null("BuildingPreviewWorld") as Node3D
	var preview_environment_node := preview_world.get_node_or_null("BuildingPreviewEnvironment") as WorldEnvironment if preview_world != null else null
	var preview_camera := preview_world.get_node_or_null("BuildingPreviewCamera") as Camera3D if preview_world != null else null
	var preview_building := preview_model.find_child("BuildingPreviewGeometry", true, false) as Node3D if preview_model != null else null
	var preview_body := preview_building.find_child("BuildingPreviewBody", false, false) as MeshInstance3D if preview_building != null else null
	var preview_glazing := preview_building.find_child("BuildingPreviewGlazing", false, false) as MeshInstance3D if preview_building != null else null
	var configuration_scroll := worksite.find_child("BuildingConfigurationScroll", true, false) as ScrollContainer
	var progress_bar := worksite.find_child("WorksiteProgressBar", true, false) as ProgressBar
	var actions_row := worksite.find_child("BuildingWorksiteActions", true, false) as BoxContainer
	var cancel_button := worksite.find_child("BuildingWorksiteCancelButton", true, false) as Button
	var status_caption := worksite.find_child("BuildingWorksiteStatusCaption", true, false) as Label
	var status_value := worksite.find_child("BuildingWorksiteStatusValue", true, false) as Label
	if configuration_root == null or floor_button == null or rooms_button == null or building_width_button == null or building_depth_button == null or door_type_button == null or building_body_type_button == null or balcony_button == null or floor_design_button == null or paint_button == null or vertical_access_button == null or construction_worker_count_button == null or roof_access_button == null or create_button == null or back_button == null or top_bar == null or component_grid == null or actions_row == null or cancel_button == null or status_caption == null or status_value == null or worksite_workspace == null or preview_region == null or preview_container == null or preview_viewport == null or preview_model == null or configuration_scroll == null or progress_bar == null:
		_fail("The Worksite must expose every configuration tile in one responsive grid with a framed header and bottom actions.")
		return
	if top_bar.get_child_count() != 3 or top_bar.get_child(0) != back_button or top_bar.get_child(2) != worksite.find_child("WorksiteProgress", true, false):
		_fail("The Phone-style header must keep Back at the left and the single-stage progress/status region at the right.")
		return
	if not bool(configuration_root.get_meta("phone_creation_control_stack", false)) or not bool(configuration_root.get_meta("vertical_scroll_when_needed", false)):
		_fail("Building settings must use the Phone Creation-style scrollable configuration stack.")
		return
		if component_grid.columns != 2 or component_grid.get_child_count() != 13 or component_grid.get_child(component_grid.get_child_count() - 1) != create_button or not bool(component_grid.get_meta("two_column_worksite_controls", false)):
		_fail("All twelve building settings must be followed by the Create Building action in the two-column grid.")
		return
	var initial_crew_cost := int(worksite.get_meta("building_total_cost", -1))
	if modal == null or int(worksite.get_meta("selected_construction_worker_count", 0)) != 4:
		_fail("The Worksite must initialize an independent four-person site crew and reusable modal.")
		return
	construction_worker_count_button.pressed.emit()
	await process_frame
	var crew_slider := modal.find_child("BuildingConstructionWorkerCountSlider", true, false) as HSlider
	if crew_slider == null or not is_equal_approx(crew_slider.min_value, 1.0) or not is_equal_approx(crew_slider.max_value, 50.0):
		_fail("The construction crew picker must allow one through fifty workers.")
		return
	crew_slider.value = 2.0
	await process_frame
	modal.call("_confirm")
	await process_frame
	if int(worksite.get_meta("selected_construction_worker_count", 0)) != 2 or int(worksite.get_meta("building_total_cost", -1)) != initial_crew_cost:
		_fail("Selecting two workers must update the building crew without changing the building price.")
		return
	construction_worker_count_button.pressed.emit()
	await process_frame
	crew_slider = modal.find_child("BuildingConstructionWorkerCountSlider", true, false) as HSlider
	if crew_slider == null:
		_fail("The crew picker must reopen after a selection is applied.")
		return
	crew_slider.value = 50.0
	await process_frame
	modal.call("_confirm")
	await process_frame
	if int(worksite.get_meta("selected_construction_worker_count", 0)) != 50:
		_fail("The Worksite must support the full fifty-worker project crew.")
		return
	construction_worker_count_button.pressed.emit()
	await process_frame
	crew_slider = modal.find_child("BuildingConstructionWorkerCountSlider", true, false) as HSlider
	if crew_slider == null:
		_fail("The crew picker must remain available after choosing fifty workers.")
		return
	crew_slider.value = 4.0
	await process_frame
	modal.call("_confirm")
	await process_frame
	if worksite_workspace.get_child_count() != 2 or worksite_workspace.get_child(0) != preview_region or worksite_workspace.get_child(1) != worksite.find_child("BuildingConfigurationPanel", true, false) or worksite.find_child("BuildingConfigurationRegion", true, false) == null:
		_fail("The Building Worksite must use the Phone Creation split preview-and-controls workspace.")
		return
	if (
		not bool(preview_region.get_meta("live_building_preview", false))
		or not bool(preview_region.get_meta("configuration_preview_only", false))
		or preview_container.get_child(0) != preview_viewport
		or preview_building == null
		or preview_body == null
		or preview_body.mesh == null
		or preview_model.get_child_count() != 1
		or worksite.find_child("BuildingPreviewFactory", true, false) != null
		or factory.find_child("TestBuilding01", true, false) != original_building
		or not bool(worksite.get_meta("building_preview_uses_lightweight_exterior", false))
		or bool(worksite.get_meta("building_preview_uses_test_factory_geometry", true))
		or not bool(preview_building.get_meta("exterior_only", false))
		or bool(preview_building.get_meta("interior_geometry_generated", true))
		or bool(preview_building.get_meta("collision_geometry_generated", true))
		or int(preview_building.get_meta("mesh_batch_count", 99)) > 7
		or preview_glazing == null
		or preview_glazing.mesh == null
	):
		_fail("The Worksite must render a compact exterior-only preview without instantiating the Test Factory, interior systems or collision geometry.")
		return
	if (
		preview_world == null
		or preview_environment_node == null
		or preview_environment_node.environment == null
		or preview_camera == null
		or not preview_viewport.own_world_3d
		or not preview_viewport.transparent_bg
		or preview_environment_node.environment.background_mode != Environment.BG_COLOR
		or preview_environment_node.environment.background_color.a > 0.001
		or worksite.find_child("BuildingPreviewGround", true, false) != null
		or not bool(preview_region.get_meta("uses_shared_worksite_backdrop", false))
		or not bool(preview_region.get_meta("building_preview_rotatable", false))
		or not bool(preview_container.get_meta("drag_to_rotate_enabled", false))
		or not preview_container.gui_input.is_connected(Callable(worksite, "_on_building_preview_gui_input"))
	):
		_fail("The 3D building preview must be transparent over the shared Worksite background, without a separate ground panel, and support drag rotation.")
		return

	var initial_preview_camera_position := preview_camera.position
	worksite.call("_rotate_building_preview", Vector2(36.0, 12.0))
	if preview_camera.position.is_equal_approx(initial_preview_camera_position):
		_fail("Dragging the Building Worksite preview must orbit the camera around the actual 3D building.")
		return
	worksite.call("_fit_building_preview_camera", worksite.call("_get_building_preview_configuration"))
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

	if (
		int(preview_building.get_meta("floor_count", -1)) != 10
		or preview_building.get_meta("footprint_metres", Vector2.ZERO) != Vector2(48.0, 32.0)
		or str(preview_building.get_meta("building_body_type", "")) != "Conventional Body"
	):
		_fail("The lightweight preview must begin with the same ten-floor, 48 × 32 m conventional exterior as the default Test Factory configuration.")
		return

	var initial_preview_instance_id := preview_building.get_instance_id()
	var saved_interior_paint := str(worksite.get("selected_interior_paint_color"))
	worksite.set("selected_interior_paint_color", "#D0E0F0")
	worksite.call("_refresh_building_preview")
	await process_frame
	var interior_only_preview := preview_model.find_child("BuildingPreviewGeometry", true, false) as Node3D
	if interior_only_preview == null or interior_only_preview.get_instance_id() != initial_preview_instance_id:
		_fail("Interior-only paint changes must not regenerate the exterior preview model.")
		return
	worksite.set("selected_interior_paint_color", saved_interior_paint)
	worksite.call("_refresh_building_preview")
	await process_frame

	if configuration_scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_AUTO or progress_bar.max_value != 1.0 or progress_bar.value != 1.0:
		_fail("The Building Worksite must retain a scrollable settings panel and a completed single-stage progress indicator.")
		return
	for tile in component_grid.get_children():
		var configuration_tile := tile as Button
		if configuration_tile == null or configuration_tile.get_parent() != component_grid:
			_fail("Every Worksite grid item must be a button owned by the shared component grid.")
			return
		if configuration_tile == create_button:
			if configuration_tile.get_index() != component_grid.get_child_count() - 1 or str(configuration_tile.get_meta("worksite_action_role", "")) != "create_building":
				_fail("Create Building must occupy the final grid slot.")
				return
		elif not bool(configuration_tile.get_meta("building_configuration_component", false)):
			_fail("Every building setting tile must retain its configuration-component role.")
			return
	if worksite.find_child("BuildingConfigurationPages", true, false) != null or worksite.find_child("BuildingConfigurationPageNavigation", true, false) != null or worksite.find_child("BuildingConfigurationPagePrevious", true, false) != null or worksite.find_child("BuildingConfigurationPageNext", true, false) != null or worksite.find_child("BuildingConfigurationPageIndicator", true, false) != null:
		_fail("The Building Worksite must not contain pagination containers, arrows or page indicators.")
		return
	if worksite.find_child("BuildingConfigurationHeading", true, false) != null:
		_fail("The Building Worksite must not display the SELECT COMPONENT heading.")
		return
	var preview_cost_label := worksite.find_child("BuildingPreviewLiveCost", true, false) as Label
	var initial_total_cost := int(worksite.get_meta("building_total_cost", -1))
	var expected_preview_cost_text := "TOTAL BUILDING COST · $%s" % str(worksite.call("_format_building_cost", initial_total_cost))
	var preview_cost_panel := worksite.find_child("BuildingPreviewLiveCostPanel", true, false) as PanelContainer
	if preview_cost_label == null or preview_cost_panel == null or initial_total_cost < 0 or preview_cost_label.text != expected_preview_cost_text or preview_cost_panel.anchor_bottom != 1.0:
		_fail("The transparent, rotatable 3D preview must retain its single live total-cost panel fixed at the bottom.")
		return
	var nodes_to_inspect: Array[Node] = [worksite]
	while not nodes_to_inspect.is_empty():
		var inspected_node: Node = nodes_to_inspect.pop_back()
		if inspected_node != preview_cost_label:
			for property in inspected_node.get_property_list():
				if str(property.get("name", "")) == "text" and str(inspected_node.get("text")).contains("$"):
					_fail("The preview total must be the only price display anywhere in the Building Worksite.")
					return
		for child in inspected_node.get_children():
			nodes_to_inspect.append(child)
	if (
		floor_button.text != "NUMBER OF FLOORS\n10 FLOORS"
		or rooms_button.text != "ROOMS PER FLOOR\n12 ROOMS"
		or building_width_button.text != "BUILDING WIDTH\n48 M"
		or building_depth_button.text != "BUILDING DEPTH\n32 M"
		or door_type_button.text != "DOORS\nPUSH/PULL · METAL\n121 DOORS"
		or building_body_type_button.text != "BODY TYPE\nCONVENTIONAL BODY"
		or balcony_button.text != "BALCONY\nDISABLED"
		or floor_design_button.text != "FLOOR DESIGN\nSQUARE GRID · FLOOR COLOR"
		or paint_button.text != "PAINT\nEXTERIOR SOLID · INTERIOR SOLID"
		or roof_access_button.text != "ROOF POLICY\nAUTOMATIC"
	):
		_fail("Every component tile must identify its setting and selected value without showing an individual price.")
		return
	if not is_equal_approx(float(worksite.get_meta("total_floor_area_square_metres", -1.0)), 15360.0):
		_fail("The Worksite must expose total floor area as footprint area multiplied by the number of floors.")
		return
	if worksite.find_child("BuildingConfigurationTitle", true, false) != null or worksite.find_child("BuildingFloorCountHint", true, false) != null:
		_fail("The Worksite must not show a duplicate section heading or explanatory paragraph.")
		return
	if (
		create_button.get_parent() != component_grid
		or component_grid.get_child(component_grid.get_child_count() - 1) != create_button
		or cancel_button.get_parent() != actions_row
		or create_button.text != "CREATE BUILDING"
		or cancel_button.text != "BACK"
		or create_button.tooltip_text != "CREATE BUILDING"
		or cancel_button.tooltip_text != "RETURN TO THE PREVIOUS PAGE"
		or str(cancel_button.get_meta("worksite_navigation_role", "")) != "back"
		or str(create_button.get_meta("worksite_action_role", "")) != "create_building"
		or not bool(create_button.get_meta("creates_test_factory_preview", false))
	):
		_fail("Create Building must be the final grid tile while Back remains in the footer.")
		return
	if worksite.find_child("BuildingConfigurationScrollPanel", true, false) != null or worksite.find_child("BuildingConfigurationCenter", true, false) != null:
		_fail("The old centered stacked configuration scroll panel must be removed.")
		return
	if worksite.find_child("BuildingStyleButton", true, false) != null or worksite.find_child("BuildingStyleGrid", true, false) != null or worksite.has_meta("building_style_configuration_available"):
		_fail("The obsolete Glass House / Block & Windows style selector must be completely removed; body type is the only structural choice.")
		return
	if bool(worksite.get_meta("building_worksite_empty_state", true)) or not bool(worksite.get_meta("configuration_controls_added", false)) or not bool(worksite.get_meta("building_body_type_configuration_available", false)) or not bool(worksite.get_meta("balcony_configuration_available", false)) or not bool(worksite.get_meta("paint_configuration_available", false)) or not bool(worksite.get_meta("floor_design_configuration_available", false)) or not bool(worksite.get_meta("floor_color_configuration_available", false)) or not bool(worksite.get_meta("fixed_dark_reflective_glazing", false)) or not bool(worksite.get_meta("footprint_configuration_available", false)) or not bool(worksite.get_meta("room_capacity_configuration_available", false)) or not bool(worksite.get_meta("automatic_roof_access_configuration_available", false)):
		_fail("The Building Worksite must retain all validated configuration controls and use fixed dark reflective glazing without a Glass Type selector.")
		return
	if worksite.find_child("BuildingShapeButton", true, false) != null or worksite.find_child("BuildingShapeGrid", true, false) != null or worksite.has_meta("building_shape_configuration_available") or worksite.has_meta("selected_building_shape"):
		_fail("The Worksite must not expose a structural-shape selector or persist a selected shape.")
		return
	if worksite.find_child("BuildingGlassTypeButton", true, false) != null or worksite.find_child("BuildingGlassTypeGrid", true, false) != null or worksite.has_meta("glass_type_configuration_available") or worksite.has_meta("selected_glass_type"):
		_fail("The Glass Type setting, picker and saved selection must be completely removed from the Building Worksite.")
		return


	roof_access_button.pressed.emit()
	await process_frame
	var roof_access_modal := factory.find_child("TestFactory_Confirm_Modal", true, false) as CanvasLayer
	if roof_access_modal == null:
		roof_access_modal = root.find_child("DigitalWorld_Confirm_Modal", true, false) as CanvasLayer
	var roof_access_message := roof_access_modal.get("_message") as Label if roof_access_modal != null else null
	if roof_access_modal == null or not roof_access_modal.visible or roof_access_message == null or not roof_access_message.text.contains("1–4 FLOORS") or not roof_access_message.text.contains("5+ FLOORS"):
		_fail("The Worksite automatic roof/access information button must explain both roof eligibility ranges inside the custom game notice modal.")
		return
	if worksite.find_child("BuildingAutomaticRoofAccessInfo", true, false) != null:
		_fail("The Building Worksite must not create a native Godot AcceptDialog for information notices.")
		return
	roof_access_modal.call("_confirm")
	await process_frame

	# Ten floors is the exact eligibility boundary: the skyscraper option is enabled here.
	var body_boundary_modal := factory.find_child("TestFactory_Confirm_Modal", true, false) as CanvasLayer
	if body_boundary_modal == null:
		body_boundary_modal = root.find_child("DigitalWorld_Confirm_Modal", true, false) as CanvasLayer
	building_body_type_button.pressed.emit()
	await process_frame
	var ten_floor_body_grid := body_boundary_modal.find_child("BuildingBodyTypeGrid", true, false) as GridContainer if body_boundary_modal != null else null
	var ten_floor_skyscraper_option := ten_floor_body_grid.find_child("BuildingBodyTypeOption_Skyscraper", true, false) as Button if ten_floor_body_grid != null else null
	if ten_floor_skyscraper_option == null or ten_floor_skyscraper_option.disabled:
		_fail("Skyscraper Body must become available at exactly ten floors.")
		return
	var ten_floor_conventional_option := ten_floor_body_grid.find_child("BuildingBodyTypeOption_Conventional", true, false) as Button
	if ten_floor_conventional_option == null:
		_fail("The Conventional Body option must remain available at the ten-floor threshold.")
		return
	ten_floor_conventional_option.pressed.emit()
	await process_frame
	body_boundary_modal.call("_confirm")
	await process_frame

	floor_button.pressed.emit()
	await process_frame
	if modal == null or not modal.visible:
		_fail("Selecting Number of Floors must display the reusable alert modal.")
		return
	var full_screen_picker := modal.find_child("FullScreenSelectionPrompt", true, false) as Control
	var floor_picker_content := modal.find_child("BuildingFloorCountPickerContent", true, false) as Control
	var floor_slider := modal.find_child("BuildingFloorCountSlider", true, false) as HSlider
	var floor_current_value := modal.find_child("BuildingFloorCountPickerCurrentValue", true, false) as Label
	var floor_availability_hint := modal.find_child("BuildingFloorCountAvailabilityHint", true, false) as Label
	if full_screen_picker == null or floor_picker_content == null or floor_slider == null or floor_current_value == null or floor_availability_hint == null:
		_fail("The reusable alert must display the floor count as a custom slider with a live building-feature preview.")
		return
	if floor_picker_content.theme != worksite_theme or not bool(floor_picker_content.get_meta("custom_worksite_theme_applied", false)):
		_fail("Picker content must keep the Building Worksite theme when it is moved into the shared fullscreen modal.")
		return
	if not is_equal_approx(floor_slider.min_value, 1.0) or not is_equal_approx(floor_slider.max_value, 30.0) or not is_equal_approx(floor_slider.step, 1.0) or not bool(floor_slider.get_meta("custom_worksite_slider", false)):
		_fail("The floor slider must cover one through thirty floors with one-floor steps and the custom Worksite styling.")
		return
	if modal.find_child("BuildingFloorCountGrid", true, false) != null or modal.find_child("BuildingFloorCountScrollPanel", true, false) != null:
		_fail("The floor picker must not display a wall of number buttons or a scroll panel.")
		return
	await process_frame
	if floor_slider.size.x <= 0.0 or floor_slider.size.y <= 0.0:
		_fail("The custom floor slider must occupy visible space inside the reusable alert.")
		return
	floor_slider.value = 1.0
	await process_frame
	if floor_current_value.text != "SELECTED: 1 FLOOR" or not floor_availability_hint.text.contains("NO VERTICAL ACCESS REQUIRED"):
		_fail("Dragging the floor slider to one floor must preview the single-floor roof and access rules.")
		return
	floor_slider.value = 17.0
	await process_frame
	if not floor_availability_hint.text.contains("INTERNAL VERTICAL ACCESS IS CONFIGURABLE") or not floor_availability_hint.text.contains("ROOFLESS") or not floor_availability_hint.text.contains("MINIMUM FOOTPRINT: 10 M × 10 M"):
		_fail("Sliding to seventeen floors must immediately preview the access systems, roof rule and required footprint.")
		return
	modal.call("_confirm")
	await process_frame
	if floor_button.text != "NUMBER OF FLOORS\n17 FLOORS" or int(worksite.get_meta("selected_floor_count", -1)) != 17:
		_fail("Applying the floor slider must update the Worksite's chosen floor count.")
		return
	if factory.find_child("BuildingWorksite", true, false) != worksite:
		_fail("Applying a floor choice should prepare the configuration without prematurely creating the building.")
		return

	# Simulate a saved/stale one-floor footprint at the 10 m minimum, then
	# raise the floor count: the Worksite must self-correct depth and feature
	# availability without rejecting the selection.
	worksite.set("selected_floor_count", 1)
	worksite.set("floor_selection_draft", 1)
	worksite.set("building_depth_metres", 10.0)
	worksite.set("building_depth_selection_draft", 10)
	worksite.call("_apply_floor_count_selection")
	if not is_equal_approx(float(worksite.get("building_depth_metres")), 10.0) or bool(worksite.get_meta("selected_stairs_available", true)) or bool(worksite.get_meta("selected_elevators_available", true)) or not bool(worksite.get_meta("selected_automatic_roof_available", false)):
		_fail("A one-floor building must retain the 10 m depth option and make stairs/elevators unavailable.")
		return
	worksite.set("floor_selection_draft", 17)
	worksite.call("_apply_floor_count_selection")
	if (
		not is_equal_approx(float(worksite.get("building_width_metres")), 48.0)
		or not is_equal_approx(float(worksite.get("building_depth_metres")), 16.0)
		or building_depth_button.text != "BUILDING DEPTH\n16 M"
		or not bool(worksite.get_meta("selected_stairs_available", false))
		or not bool(worksite.get_meta("selected_elevators_available", false))
		or bool(worksite.get_meta("selected_automatic_roof_available", true))
	):
		_fail("Increasing from one to seventeen floors must reserve the 16 m depth required by the internal staircase room and two lift shafts.")
		return
	await process_frame
	var seventeen_floor_preview := preview_model.find_child("BuildingPreviewGeometry", true, false) as Node3D
	if seventeen_floor_preview == null or int(seventeen_floor_preview.get_meta("floor_count", -1)) != 17:
		_fail("Changing the floor count must refresh the lightweight exterior model to the selected seventeen floors.")
		return

	building_body_type_button.pressed.emit()
	await process_frame
	var body_type_content := modal.find_child("BuildingBodyTypePickerContent", true, false) as VBoxContainer
	var body_type_grid := modal.find_child("BuildingBodyTypeGrid", true, false) as GridContainer
	if body_type_content == null or body_type_grid == null or body_type_grid.get_child_count() != 2 or not modal.visible or not _picker_buttons_are_compact(body_type_grid):
		_fail("Building Body Type must open the reusable picker with Conventional Body and Skyscraper Body.")
		return
	var skyscraper_body_option := body_type_grid.find_child("BuildingBodyTypeOption_Skyscraper", true, false) as Button
	if skyscraper_body_option == null or skyscraper_body_option.disabled or not _picker_buttons_are_compact(body_type_grid):
		_fail("A seventeen-floor building must allow the Skyscraper Body option.")
		return
	skyscraper_body_option.pressed.emit()
	await process_frame
	var body_type_current := body_type_content.find_child("BuildingBodyTypePickerCurrentValue", true, false) as Label
	if body_type_current == null or body_type_current.text != "SELECTED: SKYSCRAPER BODY":
		_fail("Selecting Skyscraper Body must update the displayed body-type choice.")
		return
	modal.call("_confirm")
	await process_frame
	var skyscraper_body_breakdown: Dictionary = worksite.get_meta("building_body_type_cost_breakdown", {})
	var skyscraper_body_expected_area := (
		float(worksite.get_meta("selected_building_width_metres", 0.0))
		* float(worksite.get_meta("selected_building_depth_metres", 0.0))
		* float(worksite.get_meta("selected_floor_count", 0))
	)
	var skyscraper_body_expected_cost := roundi(skyscraper_body_expected_area * 9.0)
	if (
		building_body_type_button.text != "BODY TYPE\nSKYSCRAPER BODY"
		or str(worksite.get_meta("selected_building_body_type", "")) != "Skyscraper Body"
		or not is_equal_approx(float(worksite.get_meta("building_body_type_cost_rate_per_square_metre", 0.0)), 9.0)
		or not is_equal_approx(float(skyscraper_body_breakdown.get("total_floor_area_square_metres", -1.0)), skyscraper_body_expected_area)
		or int(skyscraper_body_breakdown.get("total", -1)) != skyscraper_body_expected_cost
		or skyscraper_body_expected_cost != 117504
	):
		_fail("Skyscraper Body must use the selected footprint area multiplied by all floors at $9/m².")
		return
	await process_frame
	var skyscraper_preview := preview_model.find_child("BuildingPreviewGeometry", true, false) as Node3D
	if skyscraper_preview == null or str(skyscraper_preview.get_meta("building_body_type", "")) != "Skyscraper Body":
		_fail("Changing the body type must update the exterior-only preview without invoking the Test Factory building engine.")
		return

	rooms_button.pressed.emit()
	await process_frame
	var large_footprint_room_capacity := int(worksite.get_meta("maximum_supported_rooms_per_floor", -1))
	if not bool(worksite.get_meta("room_dimensions_auto_calculated", false)) or str(worksite.get_meta("room_sizing_mode", "")) != "automatic_from_building_width_depth_and_selected_room_count" or int(worksite.get_meta("maximum_rooms_per_floor", -1)) != 100 or large_footprint_room_capacity < 13 or large_footprint_room_capacity > 100:
		_fail("The Worksite must expose automatic room sizing and calculate a valid available room count from the actual building footprint.")
		return
	var rooms_full_screen_picker := modal.find_child("FullScreenSelectionPrompt", true, false) as Control
	var rooms_slider := modal.find_child("BuildingRoomsPerFloorSlider", true, false) as HSlider
	var rooms_current_value := modal.find_child("BuildingRoomsPerFloorPickerCurrentValue", true, false) as Label
	var rooms_capacity_hint := modal.find_child("BuildingRoomsPerFloorCapacityHint", true, false) as Label
	if rooms_full_screen_picker == null or rooms_slider == null or rooms_current_value == null or rooms_capacity_hint == null:
		_fail("Rooms per Floor must use a compact slider and show the available footprint capacity.")
		return
	if not is_equal_approx(rooms_slider.min_value, 2.0) or not is_equal_approx(rooms_slider.max_value, float(large_footprint_room_capacity)) or not is_equal_approx(rooms_slider.step, 1.0) or not bool(rooms_slider.get_meta("custom_worksite_slider", false)):
		_fail("The room slider must cover the two-to-twenty-three rooms supported by the current footprint.")
		return
	if modal.find_child("BuildingRoomsPerFloorGrid", true, false) != null or modal.find_child("BuildingRoomsPerFloorScrollPanel", true, false) != null:
		_fail("Rooms per Floor must not display dozens of oversized number buttons or a scroll panel.")
		return
	rooms_slider.value = 8.0
	await process_frame
	if rooms_current_value.text != "SELECTED: 8 ROOMS" or not rooms_capacity_hint.text.contains("%d ROOMS" % large_footprint_room_capacity):
		_fail("Moving the room slider must update its selected count while retaining the live footprint capacity.")
		return
	modal.call("_confirm")
	await process_frame
	if rooms_button.text != "ROOMS PER FLOOR\n8 ROOMS" or int(worksite.get_meta("selected_rooms_per_floor", -1)) != 8:
		_fail("Applying Rooms per Floor must update the selected configuration without rebuilding early.")
		return
	if factory.find_child("BuildingWorksite", true, false) != worksite:
		_fail("Applying a room-count choice must keep the Worksite open until Create Building is pressed.")
		return

	# Increase the width: the live capacity must increase, expose room 13,
	# then clamp back to twelve when the footprint is reduced to its default.
	building_width_button.pressed.emit()
	await process_frame
	var width_slider := modal.find_child("BuildingWidthSlider", true, false) as HSlider
	if width_slider == null or not is_equal_approx(width_slider.min_value, 10.0) or not is_equal_approx(width_slider.max_value, 400.0) or not is_equal_approx(width_slider.step, 2.0):
		_fail("Multi-floor Building Width must use a full-width horizontal slider from the 10 m building minimum through 400 m in exact 2 m increments.")
		return
	width_slider.value = 60.0
	await process_frame
	modal.call("_confirm")
	await process_frame
	if not is_equal_approx(float(worksite.get_meta("selected_building_width_metres", 0.0)), 60.0) or building_width_button.text != "BUILDING WIDTH\n60 M" or int(worksite.get_meta("maximum_supported_rooms_per_floor", -1)) < 13:
		_fail("Increasing building width to 60 m must update the Worksite footprint and unlock at least thirteen properly sized rooms.")
		return

	rooms_button.pressed.emit()
	await process_frame
	var larger_room_slider := modal.find_child("BuildingRoomsPerFloorSlider", true, false) as HSlider
	if larger_room_slider == null or larger_room_slider.max_value < 13.0:
		_fail("Increasing the building width must extend the room slider to include room thirteen.")
		return
	larger_room_slider.value = 8.0
	await process_frame
	modal.call("_confirm")
	await process_frame

	building_width_button.pressed.emit()
	await process_frame
	var reset_width_slider := modal.find_child("BuildingWidthSlider", true, false) as HSlider
	if reset_width_slider == null:
		_fail("The width slider must remain reusable after changing the building dimensions.")
		return
	reset_width_slider.value = 48.0
	await process_frame
	modal.call("_confirm")
	await process_frame
	if int(worksite.get_meta("maximum_supported_rooms_per_floor", -1)) != large_footprint_room_capacity or int(worksite.get_meta("selected_rooms_per_floor", -1)) != 8:
		_fail("Reducing the width to 48 m must recalculate the footprint-driven capacity and preserve the valid eight-room selection.")
		return

	rooms_button.pressed.emit()
	await process_frame
	var maximum_room_slider := modal.find_child("BuildingRoomsPerFloorSlider", true, false) as HSlider
	if maximum_room_slider == null or not is_equal_approx(maximum_room_slider.max_value, float(large_footprint_room_capacity)):
		_fail("The room slider must expose the full twenty-seven-room capacity after restoring the default footprint.")
		return
	maximum_room_slider.value = float(large_footprint_room_capacity)
	await process_frame
	modal.call("_confirm")
	await process_frame
	if int(worksite.get_meta("selected_rooms_per_floor", -1)) != large_footprint_room_capacity:
		_fail("Sliding to the current maximum room count must update the Worksite selection.")
		return


	building_width_button.pressed.emit()
	await process_frame
	var shrink_width_slider := modal.find_child("BuildingWidthSlider", true, false) as HSlider
	var shrink_width_hint := modal.find_child("BuildingWidthCapacityHint", true, false) as Label
	if shrink_width_slider == null or shrink_width_hint == null:
		_fail("The width picker must expose its live room-capacity preview.")
		return
	var expected_small_footprint_room_capacity := BuildingEngineScript.get_max_supported_rooms_per_floor(
		18.0, float(worksite.get("building_depth_metres")),
		bool(worksite.get_meta("selected_stairs_enabled", false)),
		int(worksite.get_meta("selected_elevator_count", 0)),
		int(worksite.get_meta("selected_staircase_count", 0))
	)
	var expected_small_footprint_room_count := mini(
		int(worksite.get_meta("selected_rooms_per_floor", -1)),
		maxi(BuildingEngineScript.MIN_ROOMS_PER_FLOOR, expected_small_footprint_room_capacity)
	)
	var expected_small_footprint_room_label := "ROOMS PER FLOOR\n%d ROOMS" % expected_small_footprint_room_count
	shrink_width_slider.value = 18.0
	await process_frame
	if not shrink_width_hint.text.contains("ROOM CAPACITY: %d" % expected_small_footprint_room_capacity) or not shrink_width_hint.text.contains("ROOMS AFTER APPLY: %d" % expected_small_footprint_room_count):
		_fail("The 18 m width preview must calculate room capacity using the selected internal stair and elevator cores.")
		return
	modal.call("_confirm")
	await process_frame
	var small_footprint_room_capacity := int(worksite.get_meta("maximum_supported_rooms_per_floor", -1))
	var small_footprint_room_count := int(worksite.get_meta("selected_rooms_per_floor", -1))
	var expected_rebuilt_total_room_count := 17 * small_footprint_room_count
	if small_footprint_room_capacity != expected_small_footprint_room_capacity or small_footprint_room_count != expected_small_footprint_room_count or rooms_button.text != expected_small_footprint_room_label:
		_fail("Applying the smaller footprint must reconcile room count against the internal vertical-access core and match its preview.")
		return

	building_width_button.pressed.emit()
	await process_frame
	var restore_width_slider := modal.find_child("BuildingWidthSlider", true, false) as HSlider
	if restore_width_slider == null:
		_fail("The width slider must remain reusable after automatic room-count reduction.")
		return
	restore_width_slider.value = 48.0
	await process_frame
	modal.call("_confirm")
	await process_frame
	if int(worksite.get_meta("maximum_supported_rooms_per_floor", -1)) != large_footprint_room_capacity or int(worksite.get_meta("selected_rooms_per_floor", -1)) != small_footprint_room_count:
		_fail("Expanding the footprint must restore the room options without increasing the user's reduced room-count selection.")
		return
	rooms_button.pressed.emit()
	await process_frame
	var restored_room_slider := modal.find_child("BuildingRoomsPerFloorSlider", true, false) as HSlider
	if restored_room_slider == null or not is_equal_approx(restored_room_slider.max_value, float(large_footprint_room_capacity)):
		_fail("The room slider must restore its full capacity after the footprint grows again.")
		return
	modal.call("_confirm")
	await process_frame
	building_depth_button.pressed.emit()
	await process_frame
	var depth_slider := modal.find_child("BuildingDepthSlider", true, false) as HSlider
	if depth_slider == null or not is_equal_approx(depth_slider.min_value, 10.0) or not is_equal_approx(depth_slider.max_value, 400.0) or not is_equal_approx(depth_slider.step, 2.0):
		_fail("A multi-floor building's depth slider must enforce the 10 m building minimum, while retaining the 400 m maximum and 2 m increments.")
		return
	depth_slider.value = 48.0
	await process_frame
	modal.call("_confirm")
	await process_frame
	if not is_equal_approx(float(worksite.get_meta("selected_building_depth_metres", 0.0)), 48.0) or building_depth_button.text != "BUILDING DEPTH\n48 M":
		_fail("Applying the depth control must retain a selected 48 m building depth.")
		return

	building_width_button.pressed.emit()
	await process_frame
	var final_width_slider := modal.find_child("BuildingWidthSlider", true, false) as HSlider
	if final_width_slider == null:
		_fail("The width slider must remain reusable after a depth change.")
		return
	final_width_slider.value = 60.0
	await process_frame
	modal.call("_confirm")
	await process_frame
	if not is_equal_approx(float(worksite.get_meta("selected_building_width_metres", 0.0)), 60.0) or int(worksite.get_meta("maximum_supported_rooms_per_floor", -1)) < 13:
		_fail("The Worksite must keep its larger width and recalculated room capacity after changing depth.")
		return

	door_type_button.pressed.emit()
	await process_frame
	var door_type_picker := modal.find_child("FullScreenSelectionPrompt", true, false) as Control
	var door_type_grid := modal.find_child("BuildingDoorTypeGrid", true, false) as GridContainer
	var door_type_tab := modal.find_child("BuildingDoorPickerTab_Type", true, false) as Button
	var door_design_tab := modal.find_child("BuildingDoorPickerTab_Design", true, false) as Button
	if door_type_picker == null or door_type_grid == null or door_type_grid.get_child_count() != 2 or door_type_tab == null or door_design_tab == null:
		_fail("Doors must open the reusable alert modal with separate Door Type and Door Design tabs.")
		return
	var sliding_option := door_type_grid.find_child("BuildingDoorTypeOption_Sliding", true, false) as Button
	var push_pull_option := door_type_grid.find_child("BuildingDoorTypeOption_PushPull", true, false) as Button
	if sliding_option == null or push_pull_option == null or not _picker_buttons_are_compact(door_type_grid):
		_fail("The Door Type tab must offer both Sliding and Push/Pull.")
		return
	sliding_option.pressed.emit()
	await process_frame
	door_design_tab.pressed.emit()
	await process_frame
	var door_design_grid := modal.find_child("BuildingDoorDesignGrid", true, false) as GridContainer
	if door_design_grid == null or door_design_grid.get_child_count() != 3 or not _picker_buttons_are_compact(door_design_grid):
		_fail("The Door Design tab must offer exactly three door systems.")
		return
	for expected_design in ["Glass", "Metal", "Wood"]:
		var option_id: String = "BuildingDoorDesignOption_" + str(expected_design).replace(" ", "")
		if door_design_grid.find_child(option_id, true, false) == null:
			_fail("Door Design is missing the %s finish." % expected_design)
			return
	var wooden_option := door_design_grid.find_child("BuildingDoorDesignOption_Wood", true, false) as Button
	if wooden_option == null:
		_fail("The Door Design tab must allow the Wood system.")
		return
	wooden_option.pressed.emit()
	await process_frame
	modal.call("_confirm")
	await process_frame
	if not door_type_button.text.begins_with("DOORS\nSLIDING · WOOD\n") or door_type_button.text.contains("$") or str(worksite.get_meta("selected_door_type", "")) != "Sliding" or str(worksite.get_meta("selected_door_design", "")) != "Wood":
		_fail("Applying door type and design must save both selections in the Building Worksite.")
		return
	if factory.find_child("BuildingWorksite", true, false) != worksite:
		_fail("Applying door settings must keep the Worksite open until Create Building is pressed.")
		return


	paint_button.pressed.emit()
	await process_frame
	var paint_picker := modal.find_child("BuildingPaintPickerContent", true, false) as VBoxContainer
	var exterior_tab := modal.find_child("BuildingPaintTab_Exterior", true, false) as Button
	var interior_tab := modal.find_child("BuildingPaintTab_Interior", true, false) as Button
	var paint_spectrum := modal.find_child("BuildingPaintColorSpectrum", true, false) as Control
	var paint_hue := modal.find_child("BuildingPaintColorHue", true, false) as Control
	var paint_hex := modal.find_child("BuildingPaintHexInput", true, false) as LineEdit
	var paint_hex_apply := modal.find_child("ApplyBuildingPaintHexButton", true, false) as Button
	var paint_swatch := modal.find_child("BuildingPaintPreviewSwatch", true, false) as ColorRect
	var paint_gradient_toggle := modal.find_child("BuildingPaintGradientToggle", true, false) as CheckButton
	var paint_gradient_spectrum := modal.find_child("BuildingPaintGradientColorSpectrum", true, false) as Control
	var paint_gradient_hue := modal.find_child("BuildingPaintGradientColorHue", true, false) as Control
	var paint_gradient_hex := modal.find_child("BuildingPaintGradientHexInput", true, false) as LineEdit
	var paint_gradient_hex_apply := modal.find_child("ApplyBuildingPaintGradientHexButton", true, false) as Button
	var paint_gradient_direction := modal.find_child("BuildingPaintGradientDirection", true, false) as OptionButton
	var paint_gradient_swatch := modal.find_child("BuildingPaintGradientPreviewSwatch", true, false) as ColorRect
	if paint_picker == null or exterior_tab == null or interior_tab == null or paint_spectrum == null or paint_hue == null or paint_hex == null or paint_hex_apply == null or paint_swatch == null or paint_gradient_toggle == null or paint_gradient_spectrum == null or paint_gradient_hue == null or paint_gradient_hex == null or paint_gradient_hex_apply == null or paint_gradient_direction == null or paint_gradient_swatch == null:
		_fail("Paint must open the reusable full-screen alert with separate paint tabs and the complete device-style color panel.")
		return
	if not modal.visible or modal.find_child("FullScreenSelectionPrompt", true, false) == null:
		_fail("The Paint color editor must run inside the reusable full-screen alert modal.")
		return
	if paint_picker.theme != worksite_theme or paint_gradient_direction.get_theme_icon("arrow") == null:
		_fail("Paint controls and the gradient dropdown must use the Worksite theme, including its custom dropdown arrow.")
		return

	paint_hex.text = "#58A6D6"
	paint_hex_apply.pressed.emit()
	await process_frame
	if not paint_swatch.color.is_equal_approx(Color("#58A6D6")):
		_fail("Applying an exterior HEX color must update the paint preview swatch immediately.")
		return
	paint_gradient_toggle.toggled.emit(true)
	paint_gradient_hex.text = "#3F5BCB"
	paint_gradient_hex_apply.pressed.emit()
	paint_gradient_direction.item_selected.emit(2)
	await process_frame
	if str(paint_gradient_hex.text).to_upper() != "#3F5BCB" or paint_gradient_direction.selected != 2:
		_fail("The exterior gradient editor must apply its second HEX color and diagonal direction.")
		return
	interior_tab.pressed.emit()
	await process_frame
	if str(paint_hex.text).to_upper() != "#E5E1D8" or paint_gradient_toggle.button_pressed:
		_fail("Switching to Interior must load its independent base color and disabled gradient state.")
		return
	paint_hex.text = "#D89A63"
	paint_hex_apply.pressed.emit()
	paint_gradient_toggle.toggled.emit(true)
	paint_gradient_hex.text = "#F27861"
	paint_gradient_hex_apply.pressed.emit()
	paint_gradient_direction.item_selected.emit(3)
	await process_frame
	exterior_tab.pressed.emit()
	await process_frame
	if str(paint_hex.text).to_upper() != "#58A6D6" or str(paint_gradient_hex.text).to_upper() != "#3F5BCB" or paint_gradient_direction.selected != 2:
		_fail("Switching between Paint tabs must preserve independent base colors, gradient colors and directions.")
		return
	modal.call("_confirm")
	await process_frame
	if str(worksite.get_meta("selected_exterior_paint_color", "")) != "#58A6D6" or str(worksite.get_meta("selected_interior_paint_color", "")) != "#D89A63":
		_fail("Applying Paint must save both independent HEX selections into the Worksite configuration.")
		return
	if not bool(worksite.get_meta("selected_exterior_paint_gradient_enabled", false)) or str(worksite.get_meta("selected_exterior_paint_gradient_color", "")) != "#3F5BCB" or int(worksite.get_meta("selected_exterior_paint_gradient_direction", -1)) != 2:
		_fail("Applying Paint must persist the exterior gradient toggle, endpoint and diagonal direction.")
		return
	if not bool(worksite.get_meta("selected_interior_paint_gradient_enabled", false)) or str(worksite.get_meta("selected_interior_paint_gradient_color", "")) != "#F27861" or int(worksite.get_meta("selected_interior_paint_gradient_direction", -1)) != 3:
		_fail("Applying Paint must persist the interior gradient toggle, endpoint and radial direction.")
		return
	if int(worksite.get_meta("exterior_paint_total_cost", -1)) != 48960 or int(worksite.get_meta("interior_paint_total_cost", -1)) != 73440:
		_fail("Exterior and interior gradient paint must use their selected per-square-metre rates across all floors.")
		return
	if paint_button.text != "PAINT\nEXTERIOR GRADIENT · INTERIOR GRADIENT" or paint_button.text.contains("$"):
		_fail("The Paint component must display the selected solid or gradient mode for both surfaces without individual prices.")
		return
	if factory.find_child("BuildingWorksite", true, false) != worksite:
		_fail("Applying Paint must keep the Worksite open until Create Building is pressed.")
		return
 
	floor_design_button.pressed.emit()
	await process_frame
	var floor_design_content := modal.find_child("BuildingFloorDesignPickerContent", true, false) as VBoxContainer
	var floor_design_full_screen := modal.find_child("FullScreenSelectionPrompt", true, false) as Control
	var floor_design_tab := modal.find_child("BuildingFloorDesignTab_Design", true, false) as Button
	var floor_color_tab := modal.find_child("BuildingFloorDesignTab_Color", true, false) as Button
	var floor_design_grid := modal.find_child("BuildingFloorDesignGrid", true, false) as GridContainer
	var floor_color_options := modal.find_child("BuildingFloorColorOptions", true, false) as Control
	if floor_design_content == null or floor_design_full_screen == null or floor_design_tab == null or floor_color_tab == null or floor_design_grid == null or floor_color_options == null:
		_fail("Floor Design must open the reusable full-screen alert with separate Floor Design and Floor Color tabs.")
		return
	if not modal.visible or floor_design_grid.get_child_count() != 10:
		_fail("The Floor Design tab must expose all ten design options at once.")
		return
	var expected_design_buttons := [
		"BuildingFloorDesignOption_SquareGrid",
		"BuildingFloorDesignOption_Seamless",
		"BuildingFloorDesignOption_StraightLay",
		"BuildingFloorDesignOption_BrickBond",
		"BuildingFloorDesignOption_DiagonalGrid",
		"BuildingFloorDesignOption_Herringbone",
		"BuildingFloorDesignOption_Chevron",
		"BuildingFloorDesignOption_BasketWeave",
		"BuildingFloorDesignOption_VersaillesPattern",
		"BuildingFloorDesignOption_Hexagonal"
	]
	for button_name in expected_design_buttons:
		if floor_design_grid.find_child(button_name, true, false) == null:
			_fail("The Floor Design selector is missing an option: " + button_name)
			return
	if floor_design_grid.get_child_count() != 10 or floor_design_grid.size.y <= 0.0:
		_fail("The ten floor pattern buttons must be displayed in the full-screen selection layout without a scroll panel.")
		return
	var brick_bond_option := floor_design_grid.find_child("BuildingFloorDesignOption_BrickBond", true, false) as Button
	if brick_bond_option == null:
		_fail("The Brick Bond floor design option is missing.")
		return
	brick_bond_option.pressed.emit()
	await process_frame
	var floor_design_current_value := floor_design_content.find_child("BuildingFloorDesignCurrentValue", true, false) as Label
	if floor_design_current_value == null or floor_design_current_value.text != "SELECTED: BRICK BOND":
		_fail("Selecting Brick Bond must update the active floor design choice.")
		return
	floor_color_tab.pressed.emit()
	await process_frame
	var floor_color_spectrum := modal.find_child("BuildingFloorColorSpectrum", true, false) as Control
	var floor_color_hue := modal.find_child("BuildingFloorColorHue", true, false) as Control
	var floor_color_hex := modal.find_child("BuildingFloorColorHexInput", true, false) as LineEdit
	var floor_color_hex_apply := modal.find_child("ApplyBuildingFloorColorHexButton", true, false) as Button
	var floor_color_swatch := modal.find_child("BuildingFloorColorPreviewSwatch", true, false) as ColorRect
	if not floor_color_options.visible or floor_color_spectrum == null or floor_color_hue == null or floor_color_hex == null or floor_color_hex_apply == null or floor_color_swatch == null:
		_fail("Floor Color must contain the complete phone-style color spectrum, hue bar, preview swatch and HEX editor.")
		return
	floor_color_hex.text = "#8FC6A4"
	floor_color_hex_apply.pressed.emit()
	await process_frame
	if not floor_color_swatch.color.is_equal_approx(Color("#8FC6A4")) or str(floor_color_hex.text).to_upper() != "#8FC6A4":
		_fail("Applying a Floor Color HEX code must update the swatch and current color value.")
		return
	floor_design_tab.pressed.emit()
	await process_frame
	if floor_design_current_value.text != "SELECTED: BRICK BOND":
		_fail("Switching back to Floor Design must preserve the selected pattern.")
		return
	modal.call("_confirm")
	await process_frame
	if floor_design_button.text != "FLOOR DESIGN\nBRICK BOND · FLOOR COLOR" or str(worksite.get_meta("selected_floor_design", "")) != "Brick Bond" or str(worksite.get_meta("selected_floor_color", "")) != "#8FC6A4" or int(worksite.get_meta("floor_color_total_cost", -1)) != 48960:
		_fail("Applying Floor Design must save the selected pattern and independent floor color into the Building Worksite.")
		return
	if factory.find_child("BuildingWorksite", true, false) != worksite:
		_fail("Applying floor design and color must keep the Worksite open until Create Building is pressed.")
		return

	balcony_button.pressed.emit()
	await process_frame
	var balcony_picker := modal.find_child("BuildingBalconyPickerContent", true, false) as VBoxContainer
	var balcony_grid := modal.find_child("BuildingBalconyGrid", true, false) as GridContainer
	if balcony_picker == null or balcony_grid == null or balcony_grid.get_child_count() != 2 or not modal.visible:
		_fail("Balcony must offer only Disabled and Continuous Perimeter; density choices are removed.")
		return
	var continuous_balcony_option := balcony_grid.find_child("BuildingBalconyOption_Continuous", true, false) as Button
	if continuous_balcony_option == null:
		_fail("The balcony selector is missing the Continuous Perimeter option.")
		return
	continuous_balcony_option.pressed.emit()
	await process_frame
	var balcony_current_value := balcony_picker.find_child("BuildingBalconyPickerCurrentValue", true, false) as Label
	if balcony_current_value == null or balcony_current_value.text != "SELECTED: CONTINUOUS PERIMETER":
		_fail("Selecting Continuous Perimeter must update the balcony layout preview in the modal.")
		return
	modal.call("_confirm")
	await process_frame
	var balcony_cost_breakdown: Dictionary = worksite.get_meta("balcony_cost_breakdown", {})
	var balcony_expected_area := (
		float(worksite.get_meta("selected_building_width_metres", 0.0))
		* float(worksite.get_meta("selected_building_depth_metres", 0.0))
		* float(worksite.get_meta("selected_balcony_guardrail_floor_count", 0))
	)
	var balcony_expected_cost := roundi(balcony_expected_area * 3.0)
	if (
		balcony_button.text != "BALCONY\nCONTINUOUS · 16 FLOORS"
		or not bool(worksite.get_meta("selected_balcony_enabled", false))
		or str(worksite.get_meta("selected_balcony_layout", "")) != "Continuous Perimeter"
		or int(worksite.get_meta("selected_balcony_count", -1)) != 16
		or bool(worksite.get_meta("selected_balcony_ground_floor_open_terrace", true))
		or int(worksite.get_meta("selected_balcony_guardrail_floor_count", -1)) != 16
		or not is_equal_approx(float(worksite.get_meta("balcony_cost_rate_per_square_metre", 0.0)), 3.0)
		or not is_equal_approx(float(balcony_cost_breakdown.get("total_balcony_area_square_metres", -1.0)), balcony_expected_area)
		or int(balcony_cost_breakdown.get("total", -1)) != balcony_expected_cost
		or balcony_expected_cost != 138240
	):
		_fail("Continuous Perimeter must price its sixteen upper-floor balcony areas at $3/m² while leaving the ground floor without a balcony.")
		return

	create_button.pressed.emit()
	await process_frame
	await process_frame
	if factory.find_child("BuildingWorksite", true, false) != null or bool(factory.get_meta("building_worksite_open", true)):
		_fail("Create Building must close the Worksite after a successful live preview update.")
		return
	if not is_instance_valid(original_player) or factory.find_child("PlayerCharacter", true, false) != original_player:
		_fail("Changing floors must preserve the existing player and movement controls.")
		return

	var rebuilt_building := factory.find_child("TestBuilding01", true, false) as Node3D
	var rebuilt_elevator := factory.find_child("TestFactoryElevatorSystem", true, false) as Node3D
	if not is_instance_valid(rebuilt_building) or rebuilt_building == original_building:
		_fail("The selected configuration must regenerate the existing Test Factory building.")
		return
	if rebuilt_building.has_meta("glass_type") or factory.has_meta("glass_type") or str(rebuilt_building.get_meta("building_engine_glazing_profile", "")) != "transparent_dark_blue_reflective_architectural_glass_shared_game_wide":
		_fail("The live Test Factory must not retain a Glass Type setting and must use the shared blue architectural-glass profile.")
		return
	if str(rebuilt_building.get_meta("building_body_type", "")) != "Skyscraper Body" or str(factory.get_meta("building_body_type", "")) != "Skyscraper Body":
		_fail("The live Test Factory must retain the selected Skyscraper Body independently of facade style and glass type.")
		return
	var skyscraper_curtainwall := rebuilt_building.find_child("TestBuildingCurtainWallGlass", true, false) as MeshInstance3D
	var skyscraper_body_visual := rebuilt_building.find_child("TestBuildingMesh", true, false) as MeshInstance3D
	var skyscraper_glass_material := skyscraper_curtainwall.material_override as ShaderMaterial if skyscraper_curtainwall != null else null
	var glass_base_tint: Color = skyscraper_glass_material.get_shader_parameter("base_tint") if skyscraper_glass_material != null else Color.TRANSPARENT
	var glass_grid_pitch := float(skyscraper_glass_material.get_shader_parameter("grid_pitch_metres")) if skyscraper_glass_material != null else 0.0
	var glass_surface_roughness := float(skyscraper_glass_material.get_shader_parameter("surface_roughness")) if skyscraper_glass_material != null else 0.0
	var skyscraper_curtainwall_vertices: PackedVector3Array = skyscraper_curtainwall.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if skyscraper_curtainwall != null and skyscraper_curtainwall.mesh != null else PackedVector3Array()
	var skyscraper_core_vertices: PackedVector3Array = skyscraper_body_visual.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if skyscraper_body_visual != null and skyscraper_body_visual.mesh != null else PackedVector3Array()
	var curtainwall_footprint: Vector2 = rebuilt_building.get_meta("footprint_metres", Vector2.ZERO)
	var expected_long_columns := maxi(1, roundi(curtainwall_footprint.x / 1.35))
	var expected_short_columns := maxi(1, roundi(curtainwall_footprint.y / 1.35))
	var expected_tile_rows := maxi(1, roundi(float(rebuilt_building.get_meta("floor_count", 0)) * 3.8 / 1.35))
	var expected_vertical_mullion_runs := 2 * (expected_long_columns + 1) + 2 * (expected_short_columns + 1)
	if skyscraper_curtainwall == null or skyscraper_curtainwall.mesh == null or skyscraper_curtainwall.mesh.get_surface_count() != 1 or skyscraper_curtainwall_vertices.is_empty() or skyscraper_core_vertices.is_empty() or skyscraper_glass_material == null or skyscraper_glass_material.shader == null or not skyscraper_glass_material.shader.code.contains("ALPHA =") or glass_base_tint != Color("#193B52", 0.24) or not is_equal_approx(glass_base_tint.a, 0.24) or not is_equal_approx(float(skyscraper_glass_material.get_shader_parameter("exterior_view_opacity")), 0.94) or not is_equal_approx(float(skyscraper_glass_material.get_shader_parameter("interior_view_opacity")), 0.24) or not is_equal_approx(glass_grid_pitch, 1.35) or not is_equal_approx(glass_surface_roughness, 0.22):
		_fail("Skyscraper Body curtain-wall modules must be transparent dark-blue reflective architectural glass with an unobstructed view through the facade.")
		return
	if skyscraper_body_visual == null or skyscraper_body_visual.mesh == null or skyscraper_body_visual.mesh.get_surface_count() != 2 or bool(skyscraper_body_visual.get_meta("conventional_shell_visual_enabled", true)) or str(skyscraper_body_visual.get_meta("body_visual_profile", "")) != "structural_stair_core_plus_continuous_planar_blue_reflective_curtainwall_glass_with_integrated_black_mullions":
		_fail("Skyscraper Body must remove the conventional shell and generate its dedicated unitised high-rise body assembly.")
		return
	if str(skyscraper_curtainwall.get_meta("geometry_generation_mode", "")) != "continuous_planar_quad_envelope" or int(skyscraper_curtainwall.get_meta("individual_raised_glass_box_count", -1)) != 0 or int(skyscraper_curtainwall.get_meta("physical_elevation_plane_count", -1)) != 4 or skyscraper_curtainwall_vertices.size() > 5000 or str(rebuilt_building.get_meta("curtainwall_generation_mode", "")) != "continuous_planar_glazing_with_shared_transparent_facade_panel_material_no_visible_window_grid":
		_fail("The rebuilt skyscraper must use a flat continuous four-elevation glazing envelope, not thousands of raised glass-box modules.")
		return
	if not bool(skyscraper_curtainwall.get_meta("replaces_conventional_wall_shell_visual", false)) or int(skyscraper_curtainwall.get_meta("render_batch_count", -1)) != 1 or rebuilt_building.find_child("SkyscraperStructuralFrame", true, false) != null:
		_fail("Skyscraper Body must use its integrated mullion/transom curtain-wall system, not a separate decorative cage.")
		return
	if rebuilt_building.find_child("TestBuildingCurtainWallSpandrels", true, false) != null or int(rebuilt_building.get_meta("curtainwall_spandrel_panel_count", -1)) != 0 or int(rebuilt_building.get_meta("curtainwall_spandrel_render_batch_count", -1)) != 0:
		_fail("The skyscraper must not create separate floor-height spandrel bands or a separate spandrel mesh batch.")
		return
	if not bool(rebuilt_building.get_meta("skyscraper_curtain_wall_enabled", false)) or bool(rebuilt_building.get_meta("conventional_shell_visual_enabled", true)):
		_fail("The selected skyscraper body must keep its architecture profile exclusive from the Conventional Body shell.")
		return
	if int(rebuilt_building.get_meta("window_opening_count", -1)) != 0 or not bool(rebuilt_building.get_meta("curtainwall_uses_room_window_cutouts", false)) or bool(rebuilt_building.get_meta("curtainwall_uses_floor_aligned_panels", true)) or bool(rebuilt_building.get_meta("curtainwall_square_grid_enabled", true)) or bool(rebuilt_building.get_meta("curtainwall_floor_to_floor_glazing", true)) or not bool(rebuilt_building.get_meta("openable_window_system_enabled", false)) or rebuilt_building.find_child("TestBuildingOpenableWindows", true, false) != null or rebuilt_building.find_child("OpenableWindowInteractionArea", true, false) != null:
		_fail("Skyscraper Body must preserve the continuous four-elevation curtain-wall envelope while disabling visible window-cell grid lines and retaining its flush operable awning panels.")
		return
	if not bool(rebuilt_building.get_meta("room_vision_glass_coverage_complete", false)) or int(rebuilt_building.get_meta("room_vision_glass_coverage_owner_count", -1)) != int(rebuilt_building.get_meta("floor_count", 0)) * int(rebuilt_building.get_meta("rooms_per_floor", 0)) or str(rebuilt_building.get_meta("room_vision_glass_coverage_profile", "")) != "continuous_transparent_dark_blue_reflective_planar_glass_with_shared_uniform_facade_panel_finish_across_every_exterior_room_bay":
		_fail("Every skyscraper room must retain the continuous blue reflective glass skin with the shared uniform panel colour and reflection response around the flush operable panes.")
		return
	var facade_diagnostics_label := factory.find_child("TestFactoryDetails", true, false) as Label
	var expected_glass_module_count := int(rebuilt_building.get_meta("curtainwall_panel_count", 0))
	if facade_diagnostics_label == null or facade_diagnostics_label.text.find("GLASS MODULES: %d" % expected_glass_module_count) < 0 or facade_diagnostics_label.text.find("WINDOWS:") >= 0:
		_fail("The Skyscraper Body worksite diagnostics must report its generated glass modules, not a zero room-window count.")
		return
	if int(skyscraper_body_visual.get_meta("vertical_structural_column_count", -1)) != expected_vertical_mullion_runs or int(skyscraper_body_visual.get_meta("horizontal_floor_band_level_count", -1)) != 0 or int(rebuilt_building.get_meta("curtainwall_square_tile_row_count", -1)) != expected_tile_rows or int(rebuilt_building.get_meta("curtainwall_panel_count", -1)) != expected_tile_rows * 2 * (expected_long_columns + expected_short_columns) or int(rebuilt_building.get_meta("curtainwall_horizontal_grid_line_count", -1)) != 4 * (expected_tile_rows + 1) or int(skyscraper_body_visual.get_meta("megacolumn_count", -1)) != 0 or int(skyscraper_body_visual.get_meta("secondary_structural_column_count", -1)) != 0:
		_fail("The skyscraper must keep its floor-independent structural module rhythm, integrated mullions and transoms, and no horizontal floor bands.")
		return
	if not bool(rebuilt_building.get_meta("skyscraper_base_finish_complete", false)) or not bool(rebuilt_building.get_meta("skyscraper_roofline_crown_complete", false)) or int(rebuilt_building.get_meta("skyscraper_corner_cap_count", 0)) != 4 or str(rebuilt_building.get_meta("skyscraper_facade_frame_profile", "")) != "flush_slim_black_mullions_with_integrated_base_crown_and_corner_caps" or not is_equal_approx(float(rebuilt_building.get_meta("curtainwall_mullion_width_metres", 0.0)), 0.022) or not is_equal_approx(float(rebuilt_building.get_meta("curtainwall_square_tile_pitch_metres", 0.0)), 1.35):
		_fail("The skyscraper facade must have slim flush black framing, a finished base and crown, and four clean continuous corners.")
		return
	var expected_balcony_floor_count := maxi(0, int(rebuilt_building.get_meta("floor_count", 0)) - 1)
	var expected_balcony_door_count := expected_balcony_floor_count * int(rebuilt_building.get_meta("rooms_per_floor", 0))
	if not bool(rebuilt_building.get_meta("balcony_enabled", false)) or str(rebuilt_building.get_meta("balcony_layout", "")) != "continuous_wraparound_per_floor" or not bool(rebuilt_building.get_meta("balcony_continuous_perimeter", false)) or int(rebuilt_building.get_meta("balcony_count", -1)) != expected_balcony_floor_count or int(rebuilt_building.get_meta("balcony_deck_count", -1)) != expected_balcony_floor_count or int(rebuilt_building.get_meta("balcony_door_count", -1)) != expected_balcony_door_count or int(rebuilt_building.get_meta("balcony_room_access_door_count", -1)) != expected_balcony_door_count or bool(rebuilt_building.get_meta("balcony_ground_floor_open_terrace", true)) or bool(rebuilt_building.get_meta("balcony_ground_floor_deck_enabled", true)) or int(rebuilt_building.get_meta("balcony_ground_floor_access_door_count", -1)) != 0 or not bool(rebuilt_building.get_meta("balcony_room_access_complete", false)):
		_fail("A seventeen-floor skyscraper must have sixteen raised perimeter decks and room-access doors only above the ground floor.")
		return
	if not bool(factory.get_meta("building_engine_balcony_enabled", false)) or str(factory.get_meta("building_engine_balcony_layout", "")) != "Continuous Perimeter":
		_fail("The Building Engine must persist the Continuous Perimeter balcony layout on the live preview target.")
		return
	var balcony_floor_indices: Array = rebuilt_building.get_meta("balcony_floor_indices", [])
	if balcony_floor_indices.size() != expected_balcony_floor_count or int(rebuilt_building.get_meta("balcony_level_count", -1)) != expected_balcony_floor_count or int(balcony_floor_indices[0]) != 1 or int(balcony_floor_indices[balcony_floor_indices.size() - 1]) != 16:
		_fail("A seventeen-floor building must generate balconies on floors two through seventeen only.")
		return
	var generated_balcony_records: Array = factory.get("balcony_data")
	for balcony_record_value in generated_balcony_records:
		var balcony_record: Dictionary = balcony_record_value
		if int(balcony_record.get("floor_index", -1)) <= 0:
			_fail("The ground floor must not receive a balcony sliding door or room-access record.")
			return
	factory.set("floor_count", 1)
	var one_floor_balcony_levels: Array = factory.call("_get_balcony_floor_indices")
	factory.set("floor_count", 17)
	if not one_floor_balcony_levels.is_empty():
		_fail("A single-floor building must not generate a balcony or ground-floor terrace.")
		return
	var balcony_decks := rebuilt_building.find_child("TestBuildingBalconyDecks", true, false) as MeshInstance3D
	var balcony_metalwork := rebuilt_building.find_child("TestBuildingBalconyMetalwork", true, false) as MeshInstance3D
	var balcony_rail_glass := rebuilt_building.find_child("TestBuildingBalconyGlassRailings", true, false) as MeshInstance3D
	var balcony_doors := rebuilt_building.find_child("TestBuildingBalconyDoors", true, false) as MultiMeshInstance3D
	var balcony_door_area := rebuilt_building.find_child("OpenableBalconyDoorInteractionArea", true, false) as Area3D
	var balcony_door_collision_body := rebuilt_building.find_child("BalconyDoorCollisionBody", true, false) as AnimatableBody3D
	if balcony_decks == null or balcony_metalwork == null or balcony_doors == null or balcony_door_area == null or balcony_door_collision_body == null or balcony_rail_glass == null:
		_fail("Skyscraper balconies must include their shared-glass guardrails, structural deck, metalwork, single sliding access doors and interaction area.")
		return
	if (
		balcony_decks.mesh == null
		or balcony_decks.mesh.get_surface_count() != 1
		or balcony_metalwork.mesh == null
		or balcony_metalwork.mesh.get_surface_count() != 1
		or balcony_rail_glass.mesh == null
		or balcony_rail_glass.mesh.get_surface_count() != 1
	):
		_fail("Continuous skyscraper balcony deck, metalwork and glass guardrails must each stay in a single mobile-friendly render batch.")
		return
	var expected_balcony_bounds: Vector2 = rebuilt_building.get_meta("balcony_deck_bounds_metres", Vector2.ZERO)
	var generated_balcony_aabb := balcony_decks.mesh.get_aabb()
	var generated_balcony_bounds := generated_balcony_aabb.size
	var first_upper_floor_y := float(rebuilt_building.get_meta("floor_to_floor_height_metres", 0.0))
	if generated_balcony_aabb.position.y < first_upper_floor_y - 0.205:
		_fail("The balcony deck mesh must begin at the first upper floor; no deck geometry may appear at ground level.")
		return
	var expected_guard_panel_count := int(rebuilt_building.get_meta("balcony_guard_panel_count", 0))
	if (
		not is_equal_approx(generated_balcony_bounds.x, expected_balcony_bounds.x)
		or not is_equal_approx(generated_balcony_bounds.z, expected_balcony_bounds.y)
		or int(rebuilt_building.get_meta("balcony_guardrail_floor_count", -1)) != 16
		or int(rebuilt_building.get_meta("balcony_guardrail_edge_run_count", -1)) != 64
		or int(rebuilt_building.get_meta("balcony_underdeck_support_bracket_count", -1)) != 0
		or int(rebuilt_building.get_meta("balcony_guard_vertical_post_count", -1)) != 0
		or int(balcony_metalwork.get_meta("vertical_guard_post_count", -1)) != 0
		or not bool(rebuilt_building.get_meta("balcony_cantilevered_without_visible_vertical_supports", false))
		or expected_guard_panel_count <= 0
		or int(balcony_rail_glass.get_meta("glass_panel_count", -1)) != expected_guard_panel_count
		or int(rebuilt_building.get_meta("balcony_iron_baluster_count", -1)) != 0
		or not bool(balcony_rail_glass.get_meta("glazing_material_shared_with_skyscraper_body", false))
	):
		_fail("Every raised skyscraper balcony must have four complete glass-guard runs using the skyscraper body glazing; conventional iron balusters must not be generated.")
		return
	var balcony_rail_material := balcony_metalwork.material_override as StandardMaterial3D
	var balcony_deck_material := balcony_decks.material_override as StandardMaterial3D
	if (
		balcony_rail_material == null
		or balcony_rail_material.albedo_color != Color("#343A3D")
		or not is_equal_approx(balcony_rail_material.roughness, 0.62)
		or not is_equal_approx(balcony_rail_material.metallic, 0.22)
		or balcony_deck_material == null
		or balcony_deck_material.albedo_color != Color("#151B20")
		or str(balcony_decks.get_meta("finish_profile", "")) != "dark_skyscraper_structural_fascia_with_shared_blue_glass_top_and_soffit_panels"
		or not bool(balcony_decks.get_meta("glass_soffit_panels_share_exact_body_glass_material", false))
		or not bool(balcony_decks.get_meta("cantilevered_without_visible_vertical_supports", false))
	):
		_fail("Skyscraper balcony supports must retain graphite metalwork and a dark structural fascia instead of the conventional exterior-paint finish.")
		return
	if (
		not bool(rebuilt_building.get_meta("room_vision_glass_coverage_complete", false))
		or int(rebuilt_building.get_meta("room_vision_glass_coverage_owner_count", -1)) != int(rebuilt_building.get_meta("total_room_shells", -2))
		or not bool(rebuilt_building.get_meta("balcony_glass_floor_uses_shared_body_glass", false))
		or int(rebuilt_building.get_meta("balcony_glass_floor_panel_count", 0)) <= 0
		or not bool(rebuilt_building.get_meta("balcony_glass_soffit_uses_shared_body_glass", false))
		or int(rebuilt_building.get_meta("balcony_glass_soffit_panel_count", 0)) <= 0
		or int(balcony_rail_glass.get_meta("glass_underside_panel_count", 0)) != int(rebuilt_building.get_meta("balcony_glass_soffit_panel_count", -1))
		or not bool(balcony_rail_glass.get_meta("soffit_panels_share_exact_skyscraper_body_glass", false))
	):
		_fail("Every skyscraper room and balcony extension must retain the shared architectural glass system on both the walking surface and underside.")
		return
	var balcony_glass_surface_arrays := balcony_rail_glass.mesh.surface_get_arrays(0)
	var balcony_glass_normals: PackedVector3Array = balcony_glass_surface_arrays[Mesh.ARRAY_NORMAL]
	var has_downward_facing_soffit_panels := false
	for balcony_glass_normal in balcony_glass_normals:
		if balcony_glass_normal.y < -0.9:
			has_downward_facing_soffit_panels = true
			break
	if not has_downward_facing_soffit_panels:
		_fail("Skyscraper balcony extensions must contain downward-facing glass panels across their underside, not only upper floor glass.")
		return
	if balcony_doors.multimesh == null or balcony_doors.multimesh.instance_count != expected_balcony_door_count or balcony_door_area.get_child_count() != expected_balcony_door_count:
		_fail("Every exterior-facing upper-floor room must receive one single-leaf sliding glass door and its own distinct balcony access interaction target.")
		return
	if not balcony_door_collision_body.sync_to_physics or balcony_door_collision_body.get_child_count() != expected_balcony_door_count or str(balcony_doors.get_meta("opening_style", "")) != "single_glass_leaf_sliding_into_adjacent_wall_pocket":
		_fail("Balcony access doors must use one 1.4 m glass leaf that retracts into the wall pocket with a synchronized collision body.")
		return
	var balcony_interaction_shape := balcony_door_area.get_child(0) as CollisionShape3D
	var balcony_interaction_box := balcony_interaction_shape.shape as BoxShape3D if balcony_interaction_shape != null else null
	if balcony_interaction_box == null or balcony_interaction_box.size.z < 1.5:
		_fail("Balcony door interaction must be reachable from both the room interior and balcony exterior.")
		return
	var balcony_collision_shapes: Array = factory.get("balcony_door_collision_shapes")
	if balcony_collision_shapes.size() != expected_balcony_door_count or not bool(rebuilt_building.get_meta("balcony_collision_included", false)):
		_fail("Continuous decks, conventional iron balusters and every moving room-access door panel must be represented in collision.")
		return
	var expected_openable_window_count := int(rebuilt_building.get_meta("window_opening_count", -2))
	if str(rebuilt_building.get_meta("building_body_type", "")) == "Skyscraper Body":
		expected_openable_window_count = int(rebuilt_building.get_meta("skyscraper_awning_window_count", -1))
	if int(rebuilt_building.get_meta("window_openable_count", -1)) != expected_openable_window_count:
		_fail("Balcony access doors must preserve the selected body's complete operable-window catalogue without stale conventional or skyscraper window counts.")
		return
	var balcony_player := factory.get("player") as CharacterBody3D
	var balcony_records: Array = factory.get("balcony_data")
	var balcony_access_door_counts: Dictionary = {}
	for balcony_record_value in balcony_records:
		var balcony_room_id := str(balcony_record_value.get("room_id", ""))
		balcony_access_door_counts[balcony_room_id] = int(balcony_access_door_counts.get(balcony_room_id, 0)) + 1
	var factory_room_ids: Dictionary = {}
	for room_record in factory.get("room_door_data"):
		# Ground-floor rooms intentionally have no balcony access doors.
		if int(room_record.get("floor_index", -1)) <= 0:
			continue
		var room_id := str(room_record.get("room_id", ""))
		factory_room_ids[room_id] = true
	var all_rooms_have_balcony_access := (
		balcony_records.size() == expected_balcony_door_count
		and factory_room_ids.size() == expected_balcony_door_count
	)
	var room_access_mismatches: Array[String] = []
	for room_id_value in factory_room_ids:
		var room_id := str(room_id_value)
		var owned_door_count := int(balcony_access_door_counts.get(room_id, 0))
		if room_id.is_empty() or owned_door_count != 1:
			all_rooms_have_balcony_access = false
			room_access_mismatches.append("%s:%d" % [room_id, owned_door_count])
	for balcony_room_id_value in balcony_access_door_counts:
		var balcony_room_id := str(balcony_room_id_value)
		if not factory_room_ids.has(balcony_room_id):
			all_rooms_have_balcony_access = false
			room_access_mismatches.append("unexpected_%s:%d" % [balcony_room_id, int(balcony_access_door_counts[balcony_room_id])])
	if balcony_player == null or not all_rooms_have_balcony_access:
		_fail("Every upper-floor room must own exactly one balcony access door, and ground-floor rooms must be excluded. Expected %d upper-floor rooms; factory=%d, doors=%d; mismatches=%s" % [expected_balcony_door_count, factory_room_ids.size(), balcony_access_door_counts.size(), str(room_access_mismatches.slice(0, 12))])
		return
	var first_balcony: Dictionary = balcony_records[0]
	var balcony_center_x := float(first_balcony.get("center_along_wall", 0.0))
	var balcony_floor_y := float(first_balcony.get("floor_y", 0.0))
	var balcony_wall_z := float(first_balcony.get("fixed_wall_position", 0.0))
	var balcony_outward := signf(balcony_wall_z)
	var balcony_moving_panel_indices: Dictionary = factory.get("balcony_door_moving_panel_indices")
	var balcony_slide_directions: Dictionary = factory.get("balcony_door_slide_directions")
	var expected_pocket_direction := float(balcony_slide_directions.get(0, 0.0))
	if int(balcony_moving_panel_indices.get(0, -1)) != 0 or absf(expected_pocket_direction) < 0.99:
		_fail("Each balcony door must have one moving panel and a deterministic pocket direction away from its own room window.")
		return
	var original_balcony_player_position := balcony_player.global_position
	balcony_player.global_position = balcony_doors.to_global(Vector3(
		balcony_center_x - 2.0, balcony_floor_y, balcony_wall_z + balcony_outward * 1.5
	))
	var balcony_open_interaction_succeeded := bool(factory.call("_handle_world_component_interaction", balcony_door_area, 0))
	var opened_balcony_door_states: Dictionary = factory.get("balcony_door_open_states")
	balcony_slide_directions = factory.get("balcony_door_slide_directions")
	if not balcony_open_interaction_succeeded or not bool(opened_balcony_door_states.get(0, false)) or not is_equal_approx(float(balcony_slide_directions.get(0, 0.0)), expected_pocket_direction):
		_fail("Opening the door from either approach side must preserve its fixed window-safe wall-pocket direction.")
		return
	factory.call("_set_balcony_door_visual_progress", 1.0, 0)
	var expected_balcony_door_transform: Transform3D = factory.call("_get_balcony_door_leaf_transform", 0, 0, 1.0)
	if (
		signf(expected_balcony_door_transform.origin.x - balcony_center_x) != expected_pocket_direction
		or not is_equal_approx(expected_balcony_door_transform.basis.z.length(), 0.58)
		or absf(expected_balcony_door_transform.origin.z - balcony_wall_z) >= 0.15
	):
		_fail("The single glass leaf must retract completely into the adjacent opaque wall pocket, away from the room window.")
		return
	if not balcony_collision_shapes[0].transform.is_equal_approx(expected_balcony_door_transform):
		_fail("The single balcony-door collision shape must follow the visible sliding panel into its wall pocket.")
		return
	factory.call("_handle_world_component_interaction", balcony_door_area, 0)
	factory.call("_set_balcony_door_visual_progress", 0.0, 0)
	balcony_player.global_position = balcony_doors.to_global(Vector3(
		balcony_center_x + 2.0, balcony_floor_y, balcony_wall_z + balcony_outward * 1.5
	))
	var right_side_open_succeeded := bool(factory.call("_handle_world_component_interaction", balcony_door_area, 0))
	balcony_slide_directions = factory.get("balcony_door_slide_directions")
	if not right_side_open_succeeded or not is_equal_approx(float(balcony_slide_directions.get(0, 0.0)), expected_pocket_direction):
		_fail("Approaching from the opposite side must not reverse the single panel's wall-pocket direction.")
		return
	factory.call("_set_balcony_door_visual_progress", 1.0, 0)
	var right_side_balcony_transform: Transform3D = factory.call("_get_balcony_door_leaf_transform", 0, 0, 1.0)
	if not right_side_balcony_transform.is_equal_approx(expected_balcony_door_transform) or not balcony_collision_shapes[0].transform.is_equal_approx(right_side_balcony_transform):
		_fail("The right-side approach must produce the same fully retracted door and matching collision transform.")
		return
	factory.call("_handle_world_component_interaction", balcony_door_area, 0)
	factory.call("_set_balcony_door_visual_progress", 0.0, 0)
	balcony_player.global_position = original_balcony_player_position
	var skyscraper_glazing := rebuilt_building.find_child("TestBuildingGlazing", true, false) as MeshInstance3D
	var skyscraper_windows := rebuilt_building.find_child("TestBuildingOpenableWindows", true, false) as MultiMeshInstance3D
	var skyscraper_awning_windows := rebuilt_building.find_child("TestBuildingSkyscraperAwningWindows", true, false) as MultiMeshInstance3D
	var skyscraper_awning_hardware := rebuilt_building.find_child("TestBuildingSkyscraperAwningWindowInteriorHardware", true, false) as MultiMeshInstance3D
	var skyscraper_shaft_walls := rebuilt_building.find_child("ElevatorShaftOpaqueWallPanels", true, false) as MeshInstance3D
	var fixed_glass_material := skyscraper_curtainwall.material_override as ShaderMaterial if skyscraper_curtainwall != null else null
	var shaft_wall_material := skyscraper_shaft_walls.material_override as StandardMaterial3D if skyscraper_shaft_walls != null else null
	var operable_glass_material := skyscraper_windows.material_override as StandardMaterial3D if skyscraper_windows != null else null
	var awning_glass_material := skyscraper_awning_windows.material_override as ShaderMaterial if skyscraper_awning_windows != null else null
	var curtainwall_material := skyscraper_curtainwall.material_override as ShaderMaterial if skyscraper_curtainwall != null else null
	var awning_multimesh: MultiMesh = skyscraper_awning_windows.multimesh if skyscraper_awning_windows != null else null
	var awning_records: Array = factory.get("skyscraper_awning_window_data")
	var awning_transforms: Array = factory.get("skyscraper_awning_window_transforms")
	var awning_interaction_shapes: Array = factory.get("skyscraper_awning_window_interaction_shapes")
	var awning_collision_shapes: Array = factory.get("skyscraper_awning_window_collision_shapes")
	var awning_interaction_area := factory.get("skyscraper_awning_window_interaction_area") as Area3D
	var awning_room_counts: Dictionary = rebuilt_building.get_meta("skyscraper_awning_window_room_panel_counts", {})
	var awning_minimum_per_room := int(rebuilt_building.get_meta("skyscraper_awning_window_minimum_panels_per_room", 0))
	var awning_maximum_per_room := int(rebuilt_building.get_meta("skyscraper_awning_window_maximum_panels_per_room", 0))
	var fixed_glass_matches_shared_blue_glass: bool = (
		fixed_glass_material != null
		and fixed_glass_material == SkyscraperFacadeBuilderScript.create_skyscraper_blue_glass_material()
		and fixed_glass_material.shader != null
		and fixed_glass_material.shader.code.contains("ALPHA =")
		and fixed_glass_material.get_shader_parameter("base_tint") == Color("#193B52", 0.24)
		and is_equal_approx(float(fixed_glass_material.get_shader_parameter("surface_roughness")), 0.22)
		and is_equal_approx(float(fixed_glass_material.get_shader_parameter("surface_metallic")), 0.16)
		and is_equal_approx(float(fixed_glass_material.get_shader_parameter("specular_strength")), 0.72)
		and is_equal_approx(float(fixed_glass_material.get_shader_parameter("fresnel_strength")), 0.82)
		and fixed_glass_material.get_shader_parameter("reflected_sky_tint") == Color("#5D7F94")
		and fixed_glass_material.get_shader_parameter("module_grid_enabled") == false
	)
	var shaft_wall_matches_opaque_interior_finish: bool = (
		shaft_wall_material != null
		and shaft_wall_material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
		and shaft_wall_material.albedo_color == Color("#E5E1D8")
		and is_equal_approx(shaft_wall_material.roughness, 0.84)
		and is_zero_approx(shaft_wall_material.metallic)
		and str(skyscraper_shaft_walls.get_meta("shaft_wall_finish_profile", "")) == "matte_painted_interior_plaster"
		and bool(skyscraper_shaft_walls.get_meta("glazing_replaced", false))
	)

	var awning_glass_matches_curtainwall: bool = (
		awning_glass_material != null
		and curtainwall_material != null
		and awning_glass_material == curtainwall_material
		and curtainwall_material == SkyscraperFacadeBuilderScript.create_skyscraper_blue_glass_material()
		and awning_glass_material.shader.code.contains("UV2") and awning_glass_material.shader.code.contains("MODEL_MATRIX[3].xyz - NODE_POSITION_WORLD") and awning_glass_material.shader.code.contains("sign(MODEL_MATRIX[0].x)") and awning_glass_material.shader.code.contains("world_vertex_coords")
		and awning_glass_material.get_shader_parameter("base_tint") == Color("#193B52", 0.24)
		and is_equal_approx(float(awning_glass_material.get_shader_parameter("surface_roughness")), 0.22)
		and is_equal_approx(float(awning_glass_material.get_shader_parameter("surface_metallic")), 0.16)
		and is_equal_approx(float(awning_glass_material.get_shader_parameter("specular_strength")), 0.72)
		and is_equal_approx(float(awning_glass_material.get_shader_parameter("fresnel_strength")), 0.82)
		and awning_glass_material.get_shader_parameter("reflected_sky_tint") == Color("#5D7F94")
		and awning_glass_material.get_shader_parameter("module_grid_enabled") == false
		and is_zero_approx(float(awning_glass_material.get_shader_parameter("panel_tint_variation")))
	)
	if skyscraper_glazing != null or not fixed_glass_matches_shared_blue_glass or skyscraper_windows != null or operable_glass_material != null or skyscraper_shaft_walls == null or rebuilt_building.find_child("ElevatorShaftSkyscraperMatchedGlazing", true, false) != null or not shaft_wall_matches_opaque_interior_finish or not bool(rebuilt_building.get_meta("front_entry_building_body_side_regions_are_continuous", false)) or not bool(rebuilt_building.get_meta("front_entry_building_body_above_door_is_continuous", false)):
		_fail("The skyscraper entrance must be integrated into the continuous curtain wall with no separate transom mesh; the elevator shaft remains opaque painted wall.")
		return
	if skyscraper_awning_windows == null or skyscraper_awning_hardware == null or not awning_glass_matches_curtainwall or awning_multimesh == null or awning_multimesh.instance_count != awning_records.size() or skyscraper_awning_hardware.multimesh.instance_count != awning_records.size():
		_fail("Skyscraper awning panes and interior handles must use two instanced render batches; the glass batch must reuse the exact curtain-wall shader material with instance-transform facade UV reconstruction.")
		return
	if not bool(rebuilt_building.get_meta("skyscraper_awning_window_room_coverage_complete", false)) or awning_minimum_per_room < 1 or awning_maximum_per_room > 3 or awning_room_counts.size() != int(rebuilt_building.get_meta("total_room_shells", -1)) or awning_records.size() != awning_transforms.size() or awning_records.size() != awning_collision_shapes.size() or awning_records.size() != awning_interaction_shapes.size() or not bool(skyscraper_awning_windows.get_meta("matches_static_grid_cell_dimensions", false)) or not bool(skyscraper_awning_windows.get_meta("replaces_static_facade_glass_in_same_cell", false)):
		_fail("Every skyscraper room must own between one and three operable awning panels, each with moving physical collision and an interaction target.")
		return
	if float(rebuilt_building.get_meta("window_closed_exterior_visual_difference", -1.0)) != 0.0 or not bool(rebuilt_building.get_meta("window_interior_hardware_only", false)) or int(rebuilt_building.get_meta("window_interior_handle_count", 0)) != awning_records.size() or not bool(skyscraper_awning_hardware.get_meta("mounting_side", "") == "interior_only"):
		_fail("Closed awning windows must have zero exterior signature and keep all handles and hinge hardware on the room side.")
		return
	var first_awning_record: Dictionary = awning_records[0]
	var expected_module_width := curtainwall_footprint.x / float(expected_long_columns)
	var expected_module_height := float(rebuilt_building.get_meta("floor_count", 0)) * 3.8 / float(expected_tile_rows)
	var first_module_column := int(first_awning_record.get("curtainwall_column_index", -1))
	var first_module_row := int(first_awning_record.get("curtainwall_row_index", -1))
	var first_module_left := -curtainwall_footprint.x * 0.5 + float(first_module_column) * expected_module_width
	var first_module_bottom := float(first_module_row) * expected_module_height
	var first_module_center := first_module_left + expected_module_width * 0.5
	var first_module_top := first_module_bottom + expected_module_height
	var first_module_plane := float(first_awning_record.get("fixed_plane_position", 0.0))
	if str(first_awning_record.get("panel_role", "")) != "full_size_operable_curtainwall_grid_module" or first_module_column < 0 or first_module_row < 0 or not is_equal_approx(float(first_awning_record.get("width", 0.0)), expected_module_width) or not is_equal_approx(float(first_awning_record.get("height", 0.0)), expected_module_height) or not is_equal_approx(float(first_awning_record.get("center_along_wall", 0.0)), first_module_center) or not is_equal_approx(float(first_awning_record.get("bottom_y", 0.0)), first_module_bottom) or not is_equal_approx(float(first_awning_record.get("top_y", 0.0)), first_module_top):
		_fail("Each skyscraper window must be the complete existing curtain-wall grid module, with exact module-aligned dimensions and boundaries—not a smaller pane inserted inside it.")
		return
	if str(rebuilt_building.get_meta("skyscraper_window_panel_role", "")) != "full_size_operable_shared_facade_panel" or not bool(rebuilt_building.get_meta("skyscraper_window_panels_match_grid_cell_dimensions", false)) or not bool(rebuilt_building.get_meta("skyscraper_window_panels_replace_static_glass", false)) or int(rebuilt_building.get_meta("skyscraper_window_static_glass_overlap_count", -1)) != 0:
		_fail("The operable facade modules must replace the static glass cells instead of being layered over them.")
		return
	var awning_pane_mesh := awning_multimesh.mesh as ArrayMesh
	var first_module_static_glass_overlap := false
	for vertex in skyscraper_curtainwall_vertices:
		if absf(vertex.z - first_module_plane) <= 0.002 and vertex.x > first_module_left + 0.02 and vertex.x < first_module_left + expected_module_width - 0.02 and vertex.y > first_module_bottom + 0.02 and vertex.y < first_module_top - 0.02:
			first_module_static_glass_overlap = true
			break
	if first_module_static_glass_overlap:
		_fail("A static curtain-wall glass surface still exists underneath the closed operable module.")
		return
	var first_module_mesh_bounds := awning_pane_mesh.get_aabb() if awning_pane_mesh != null else AABB()
	if awning_pane_mesh == null or not is_equal_approx(first_module_mesh_bounds.size.x, expected_module_width) or not is_equal_approx(first_module_mesh_bounds.size.y, expected_module_height):
		_fail("The moving glass mesh must occupy the full curtain-wall grid cell without a smaller inset border.")
		return
	var awning_pane_arrays: Array = awning_pane_mesh.surface_get_arrays(0) if awning_pane_mesh != null and awning_pane_mesh.get_surface_count() > 0 else []
	var awning_pane_vertices: PackedVector3Array = awning_pane_arrays[Mesh.ARRAY_VERTEX] if awning_pane_arrays.size() > Mesh.ARRAY_VERTEX and awning_pane_arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array else PackedVector3Array()
	var awning_pane_uvs: PackedVector2Array = awning_pane_arrays[Mesh.ARRAY_TEX_UV] if awning_pane_arrays.size() > Mesh.ARRAY_TEX_UV and awning_pane_arrays[Mesh.ARRAY_TEX_UV] is PackedVector2Array else PackedVector2Array()
	var awning_pane_uv2: PackedVector2Array = awning_pane_arrays[Mesh.ARRAY_TEX_UV2] if awning_pane_arrays.size() > Mesh.ARRAY_TEX_UV2 and awning_pane_arrays[Mesh.ARRAY_TEX_UV2] is PackedVector2Array else PackedVector2Array()
	var awning_uv2_markers_valid := not awning_pane_uv2.is_empty() and awning_pane_uv2.size() == awning_pane_vertices.size()
	for marker in awning_pane_uv2:
		awning_uv2_markers_valid = awning_uv2_markers_valid and is_equal_approx(marker.x, 1.0)
	var pane_uvs_are_module_local := not awning_pane_uvs.is_empty() and awning_pane_uvs.size() == awning_pane_vertices.size()
	if pane_uvs_are_module_local:
		var min_u := INF
		var max_u := -INF
		var min_v := INF
		var max_v := -INF
		for pane_uv in awning_pane_uvs:
			min_u = minf(min_u, pane_uv.x)
			max_u = maxf(max_u, pane_uv.x)
			min_v = minf(min_v, pane_uv.y)
			max_v = maxf(max_v, pane_uv.y)
		pane_uvs_are_module_local = is_equal_approx(min_u, -expected_module_width * 0.5) and is_equal_approx(max_u, expected_module_width * 0.5) and is_equal_approx(min_v, -expected_module_height) and is_equal_approx(max_v, 0.0)
	if not pane_uvs_are_module_local or not awning_uv2_markers_valid or curtainwall_material == null or not curtainwall_material.shader.code.contains("MODEL_MATRIX[3].xyz - NODE_POSITION_WORLD") or not curtainwall_material.shader.code.contains("sign(MODEL_MATRIX[0].x)") or not bool(skyscraper_awning_windows.get_meta("uses_model_matrix_facade_uv_reconstruction", false)):
		_fail("Movable glass panels must reconstruct their exact building-local facade UV origin and U direction from each MultiMesh instance transform.")
		return
	if awning_interaction_area == null or str(awning_interaction_area.get_meta("interaction_type", "")) != "skyscraper_awning_window" or str(factory.call("_get_world_interaction_action", awning_interaction_area, 0)) != "Open":
		_fail("An approaching player must receive the contextual Open action on a skyscraper awning window.")
		return
	factory.call("_handle_world_component_interaction", awning_interaction_area, 0)
	factory.call("_set_skyscraper_awning_window_progress", 1.0, 0)
	var opened_awning_transforms: Array = factory.get("skyscraper_awning_window_transforms")
	var opened_awning_transform: Transform3D = opened_awning_transforms[0]
	var base_awning_transforms: Array = factory.get("skyscraper_awning_window_base_transforms")
	var base_awning_transform: Transform3D = base_awning_transforms[0] if not base_awning_transforms.is_empty() else Transform3D.IDENTITY
	var actual_awning_open_angle := absf((base_awning_transform.basis.inverse() * opened_awning_transform.basis).get_euler().x)
	var awning_outward_normal: Vector3 = first_awning_record.get("outward_normal", Vector3.BACK)
	if not is_equal_approx(actual_awning_open_angle, deg_to_rad(30.0)):
		_fail("The operable skyscraper window must reach the full thirty-degree opening angle.")
		return
	var first_awning_height := float(first_awning_record.get("height", 1.05))
	var first_awning_collision := awning_collision_shapes[0] as CollisionShape3D
	var first_awning_interaction_shape := awning_interaction_shapes[0] as CollisionShape3D
	var expected_open_collision := opened_awning_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, -first_awning_height * 0.5, 0.0))
	var expected_open_interaction := opened_awning_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, -first_awning_height * 0.5, -0.065))
	if opened_awning_transform.basis.z.dot(awning_outward_normal) >= 0.99 or not first_awning_collision.transform.is_equal_approx(expected_open_collision) or not first_awning_interaction_shape.transform.is_equal_approx(expected_open_interaction) or str(factory.call("_get_world_interaction_action", awning_interaction_area, 0)) != "Close":
		_fail("Opening an awning panel must tilt its bottom outward, move its collision and interaction shapes with it, and change the action to Close.")
		return
	factory.call("_handle_world_component_interaction", awning_interaction_area, 0)
	factory.call("_set_skyscraper_awning_window_progress", 0.0, 0)
	var closed_awning_transforms: Array = factory.get("skyscraper_awning_window_transforms")
	if closed_awning_transforms[0].basis.z.dot(awning_outward_normal) < 0.999 or str(factory.call("_get_world_interaction_action", awning_interaction_area, 0)) != "Open":
		_fail("Closing an awning panel must return the original flush facade plane and restore the Open action.")
		return

	var original_door_design := str(factory.get("door_design"))
	factory.set("door_design", "Glass")
	var fixed_glass_door_profile: Dictionary = factory.call("_get_door_design_profile")
	var fixed_glass_door_frame_material := factory.call("_create_door_surface_material") as StandardMaterial3D
	var fixed_glass_shared_material := factory.call("_create_black_door_glass_material") as ShaderMaterial
	var fixed_glass_entrance_mesh := factory.call("_create_entrance_door_leaf_mesh", 1.10, 2.50) as ArrayMesh
	var fixed_glass_room_mesh := factory.call("_create_room_door_leaf_mesh") as ArrayMesh
	var fixed_glass_door_panel: Color = fixed_glass_door_profile.get("panel_color", Color.TRANSPARENT)
	if (
		fixed_glass_door_panel != Color("#193B52")
		or bool(fixed_glass_door_profile.get("transparent", true))
		or str(fixed_glass_door_profile.get("surface_finish_profile", "")).find("shared_transparent_dark_blue_architectural_glass") < 0
		or fixed_glass_door_frame_material == null
		or fixed_glass_door_frame_material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
		or fixed_glass_shared_material == null
		or fixed_glass_shared_material != SkyscraperFacadeBuilderScript.create_skyscraper_blue_glass_material()
		or fixed_glass_shared_material.shader == null
		or not fixed_glass_shared_material.shader.code.contains("ALPHA =")
		or fixed_glass_shared_material.get_shader_parameter("base_tint") != Color("#193B52", 0.24)
		or not is_equal_approx(float(fixed_glass_shared_material.get_shader_parameter("surface_roughness")), 0.22)
		or not is_equal_approx(float(fixed_glass_shared_material.get_shader_parameter("surface_metallic")), 0.16)
		or not is_equal_approx(float(fixed_glass_shared_material.get_shader_parameter("specular_strength")), 0.72)
		or not is_equal_approx(float(fixed_glass_shared_material.get_shader_parameter("fresnel_strength")), 0.82)
		or fixed_glass_shared_material.get_shader_parameter("reflected_sky_tint") != Color("#5D7F94")
		or str(fixed_glass_shared_material.get_meta("door_glass_material_profile", "")) != "transparent_dark_blue_reflective_architectural_glass_shared_game_wide"
		or bool(fixed_glass_shared_material.get_shader_parameter("module_grid_enabled"))
		or fixed_glass_entrance_mesh == null
		or fixed_glass_entrance_mesh.get_surface_count() != 2
		or fixed_glass_room_mesh == null
		or fixed_glass_room_mesh.get_surface_count() != 2
	):
		_fail("Glass entrance and room door panels must use a shared transparent dark-blue reflective architectural-glass material; their frames and hardware must remain separate from the glazing.")
		return
	if not _mesh_surface_triangles_are_xy_planes(fixed_glass_entrance_mesh, 1) or not _mesh_surface_triangles_are_xy_planes(fixed_glass_room_mesh, 1):
		_fail("Selectable Glass entrance and room door panes must also be planar glazing surfaces; frame and hardware meshes remain separate.")
		return
	var entrance_material_test_visual := MeshInstance3D.new()
	entrance_material_test_visual.mesh = fixed_glass_entrance_mesh
	factory.call("_apply_entrance_door_materials", entrance_material_test_visual, fixed_glass_door_frame_material)
	var assigned_entrance_frame := entrance_material_test_visual.get_surface_override_material(0) as StandardMaterial3D
	var assigned_entrance_glass := entrance_material_test_visual.get_surface_override_material(1) as ShaderMaterial
	if entrance_material_test_visual.material_override != null or assigned_entrance_frame != fixed_glass_door_frame_material or assigned_entrance_glass == null or assigned_entrance_glass.get_shader_parameter("base_tint") != Color("#193B52", 0.24) or str(assigned_entrance_glass.get_meta("door_glass_material_profile", "")) != "transparent_dark_blue_reflective_architectural_glass_shared_game_wide":
		_fail("The entrance Glass material assignment must keep the frame separate and apply the shared transparent architectural-glass shader directly to pane surface 1.")
		return
	entrance_material_test_visual.free()
	factory.set("door_design", original_door_design)
	if is_instance_valid(original_building) or is_instance_valid(original_elevator):
		_fail("The replaced building and its old elevator must be removed cleanly.")
		return
	if int(rebuilt_building.get_meta("floor_count", -1)) != 17 or int(factory.get_meta("building_floor_count", -1)) != 17:
		_fail("The rebuilt Test Factory must contain exactly 17 floors.")
		return
	if int(rebuilt_building.get_meta("rooms_per_floor", -1)) != small_footprint_room_count or int(factory.get_meta("rooms_per_floor", -1)) != small_footprint_room_count:
		_fail("The rebuilt Test Factory must retain the reduced room plan across the restored 60 × 48 m footprint. Actual: factory=%d, building=%d, capacity=%d, footprint=%s" % [int(factory.get_meta("rooms_per_floor", -1)), int(rebuilt_building.get_meta("rooms_per_floor", -1)), int(factory.get_meta("maximum_supported_rooms_per_floor", -1)), str(factory.get_meta("building_footprint_metres", Vector2.ZERO))])
		return
	if str(factory.get_meta("room_door_type", "")) != "Sliding" or str(rebuilt_building.get_meta("room_door_type", "")) != "Sliding" or str(rebuilt_building.get_meta("room_door_opening_style", "")) != "paired_center_split_horizontal_sliding_apart":
		_fail("The Test Factory preview must rebuild every interior room door using the selected Sliding type.")
		return
	var rebuilt_room_doors := rebuilt_building.find_child("AllRoomDoorsMultiMesh", true, false) as MultiMeshInstance3D
	var rebuilt_entrance_system := rebuilt_building.find_child("EntranceDoorSystem", true, false) as Node3D
	if str(factory.get_meta("door_design", "")) != "Wood" or str(rebuilt_building.get_meta("door_design", "")) != "Wood" or rebuilt_room_doors == null or str(rebuilt_room_doors.get_meta("door_design", "")) != "Wood" or rebuilt_entrance_system == null or str(rebuilt_entrance_system.get_meta("door_design", "")) != "Wood":
		_fail("The selected Wood system must be applied to every room door and the main entrance door in the Test Factory.")
		return
	if str(rebuilt_entrance_system.get_meta("door_type", "")) != "Sliding" or str(rebuilt_entrance_system.get_meta("opening_style", "")) != "paired_center_split_horizontal_sliding_apart":
		_fail("The main entrance door must adopt the same Sliding opening type as the room doors.")
		return
	var wooden_entrance_left := rebuilt_building.find_child("EntranceDoorLeafLeft", true, false) as AnimatableBody3D
	var wooden_entrance_visual := wooden_entrance_left.find_child("EntranceDoorLeafVisual", true, false) as MeshInstance3D if wooden_entrance_left != null else null
	var wooden_room_standard_material := rebuilt_room_doors.material_override as StandardMaterial3D if rebuilt_room_doors != null else null
	var wooden_room_shader_material := rebuilt_room_doors.material_override as ShaderMaterial if rebuilt_room_doors != null else null
	var wooden_entrance_material := wooden_entrance_visual.material_override as StandardMaterial3D if wooden_entrance_visual != null else null
	var wooden_room_roughness := -1.0
	var wooden_room_metallic := -1.0
	if wooden_room_shader_material != null:
		wooden_room_roughness = float(wooden_room_shader_material.get_shader_parameter("door_roughness"))
		wooden_room_metallic = float(wooden_room_shader_material.get_shader_parameter("door_metallic"))
	elif wooden_room_standard_material != null:
		wooden_room_roughness = wooden_room_standard_material.roughness
		wooden_room_metallic = wooden_room_standard_material.metallic
	if wooden_room_roughness < 0.0 or wooden_entrance_material == null or not is_equal_approx(wooden_room_roughness, 0.76) or not is_equal_approx(wooden_entrance_material.roughness, 0.76) or not is_equal_approx(wooden_room_metallic, 0.08) or not is_equal_approx(wooden_entrance_material.metallic, 0.08):
		_fail("The Wood system must change the actual material on both interior doors and the main entrance.")
		return
	if str(wooden_entrance_visual.get_meta("surface_finish_profile", "")) != "warm_satin_wood_panel_with_dark_bronze_hardware":
		_fail("The visible entrance leaves must carry the selected Wood finish profile.")
		return
	if str(rebuilt_building.get_meta("exterior_paint_color", "")) != "#58A6D6" or str(rebuilt_building.get_meta("interior_paint_color", "")) != "#D89A63":
		_fail("The Test Factory building must store both selected paint colors after the Building Engine rebuild.")
		return
	var exterior_paint_visual := rebuilt_building.find_child("TestBuildingMesh", true, false) as MeshInstance3D
	var interior_paint_visual := rebuilt_building.find_child("TestBuildingInteriorWalls", true, false) as MeshInstance3D
	var exterior_frame_material := exterior_paint_visual.get_surface_override_material(1) as StandardMaterial3D if exterior_paint_visual != null else null
	var painted_curtainwall := rebuilt_building.find_child("TestBuildingCurtainWallGlass", true, false) as MeshInstance3D
	var painted_curtainwall_material := painted_curtainwall.material_override as ShaderMaterial if painted_curtainwall != null else null
	var painted_curtainwall_tint: Color = painted_curtainwall_material.get_shader_parameter("base_tint") if painted_curtainwall_material != null else Color.TRANSPARENT
	var painted_curtainwall_metallic := float(painted_curtainwall_material.get_shader_parameter("surface_metallic")) if painted_curtainwall_material != null else -1.0
	var interior_paint_material := interior_paint_visual.get_surface_override_material(0) as ShaderMaterial if interior_paint_visual != null else null
	if exterior_frame_material == null or painted_curtainwall_material == null or interior_paint_material == null:
		_fail(
			"The Test Factory must expose shader-driven exterior and interior gradients separately from its curtain-wall glazing. "
			+ "body=%s exterior_node=%s exterior_surfaces=%d exterior_override=%s interior_node=%s interior_override=%s "
			+ "curtainwall_node=%s curtainwall_override=%s gradients=(%s,%s) building_meta=(%s,%s) engine_meta=(%s,%s)"
			% [
				str(rebuilt_building.get_meta("building_body_type", "")),
				str(exterior_paint_visual != null),
				exterior_paint_visual.mesh.get_surface_count() if exterior_paint_visual != null and exterior_paint_visual.mesh != null else -1,
				str(exterior_frame_material) if exterior_paint_visual != null else "null",
				str(interior_paint_visual != null),
				str(interior_paint_visual.material_override) if interior_paint_visual != null else "null",
				str(painted_curtainwall != null),
				str(painted_curtainwall.material_override) if painted_curtainwall != null else "null",
				str(factory.get("exterior_paint_gradient_enabled")),
				str(factory.get("interior_paint_gradient_enabled")),
				str(rebuilt_building.get_meta("exterior_paint_gradient_enabled", "missing")),
				str(rebuilt_building.get_meta("interior_paint_gradient_enabled", "missing")),
				str(factory.get_meta("building_engine_exterior_paint_gradient_enabled", "missing")),
				str(factory.get_meta("building_engine_interior_paint_gradient_enabled", "missing"))
			]
		)
		return
	var interior_gradient_base: Color = interior_paint_material.get_shader_parameter("solid_color")
	var interior_gradient_end: Color = interior_paint_material.get_shader_parameter("gradient_color")
	var interior_gradient_direction := int(interior_paint_material.get_shader_parameter("gradient_direction"))
	if (
		interior_paint_material.shader == null
		or not interior_paint_material.shader.code.contains("gradient_direction")
		or not interior_paint_material.shader.code.contains("surface_texture")
	):
		_fail("The interior wall must retain the shared gradient shader and its architectural finish texture.")
		return
	if (
		exterior_frame_material.albedo_color != Color("#000000")
		or not is_equal_approx(exterior_frame_material.metallic, 0.24)
		or not is_equal_approx(exterior_frame_material.roughness, 0.54)
		or str(exterior_paint_visual.get_meta("exterior_paint_color", "")) != "#000000"
		or int(exterior_paint_visual.get_meta("painted_surface_index", 0)) != -1
		or bool(exterior_paint_visual.get_meta("exterior_paint_gradient_enabled", true))
		or bool(exterior_paint_visual.get_meta("skyscraper_frame_uses_exterior_paint", true))
		or interior_gradient_base != Color("#D89A63")
		or interior_gradient_end != Color("#F27861")
		or interior_gradient_direction != 3
	):
		_fail("Skyscraper frames must remain black and ignore exterior solid/gradient paint while the interior gradient renders normally.")
		return
	if painted_curtainwall_material.shader == null or not painted_curtainwall_material.shader.code.contains("ALPHA =") or painted_curtainwall_tint != Color("#193B52", 0.24) or not is_equal_approx(painted_curtainwall_tint.a, 0.24) or not is_equal_approx(painted_curtainwall_metallic, 0.16):
		_fail("Enabling building gradients must not alter the shared transparent dark-blue reflective curtain-wall glazing finish.")
		return
	if str(rebuilt_building.get_meta("exterior_paint_color", "")) != "#58A6D6" or str(rebuilt_building.get_meta("interior_paint_color", "")) != "#D89A63":
		_fail("The rebuilt building must retain normalized HEX metadata for both paint selections.")
		return
	if str(rebuilt_building.get_meta("floor_design", "")) != "Brick Bond" or str(rebuilt_building.get_meta("floor_color", "")) != "#8FC6A4":
		_fail("The rebuilt Test Factory must store the selected floor pattern and independent HEX color.")
		return
	var merged_interior_visual := rebuilt_building.find_child("TestBuildingInteriorWalls", true, false) as MeshInstance3D
	if (
		merged_interior_visual == null
		or merged_interior_visual.mesh == null
		or merged_interior_visual.mesh.get_surface_count() != 2
		or not bool(merged_interior_visual.get_meta("wall_ceiling_merged_mesh", false))
		or not bool(merged_interior_visual.get_meta("flat_ceiling_integrated", false))
		or not bool(merged_interior_visual.get_meta("partition_top_joins_flat_ceiling", false))
		or float(merged_interior_visual.get_meta("partition_top_clearance_to_flat_ceiling_metres", INF)) > 0.001
	):
		_fail("Interior walls and the flat white ceiling must be combined in one two-surface mesh, with partitions reaching the ceiling.")
		return
	var flat_ceiling_material := merged_interior_visual.get_surface_override_material(1) as StandardMaterial3D
	if flat_ceiling_material == null or not flat_ceiling_material.albedo_color.is_equal_approx(Color("#FFFFFF")):
		_fail("The integrated flat ceiling surface must retain its plain matte white finish.")
		return
	var flat_ceiling_arrays: Array = merged_interior_visual.mesh.surface_get_arrays(1)
	var flat_ceiling_vertices := flat_ceiling_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	if flat_ceiling_vertices.is_empty():
		_fail("The combined interior mesh must contain real flat ceiling geometry.")
		return
	var ceiling_y_values: Dictionary = {}
	for vertex in flat_ceiling_vertices:
		ceiling_y_values[snappedf(vertex.y, 0.001)] = true
	var expected_ceiling_floor_count := int(merged_interior_visual.get_meta("ceiling_floor_count", 0))
	if expected_ceiling_floor_count != int(rebuilt_building.get_meta("floor_count", -1)):
		_fail("The merged ceiling mesh must report one ceiling plane for every generated floor.")
		return
	for ceiling_floor_index in range(expected_ceiling_floor_count):
		var expected_main_ceiling_y := snappedf(float(ceiling_floor_index) * 3.8 + 3.6, 0.001)
		if not ceiling_y_values.has(expected_main_ceiling_y):
			_fail("The merged ceiling mesh is missing the continuous main ceiling plane for floor %d." % (ceiling_floor_index + 1))
			return
	var floor_visual := rebuilt_building.find_child("TestBuildingInteriorFloors", true, false) as MeshInstance3D
	if floor_visual == null or str(floor_visual.get_meta("floor_design", "")) != "Brick Bond" or str(floor_visual.get_meta("floor_color", "")) != "#8FC6A4":
		_fail("The generated room, corridor and stair floor surfaces must adopt the selected pattern and color.")
		return
	var floor_structure_material := floor_visual.get_surface_override_material(0) as StandardMaterial3D
	var floor_structure_corridor_material := floor_visual.get_surface_override_material(1) as StandardMaterial3D
	var floor_room_material := floor_visual.get_surface_override_material(2) as ShaderMaterial
	var floor_corridor_material := floor_visual.get_surface_override_material(3) as ShaderMaterial
	var floor_stair_material := floor_visual.get_surface_override_material(4) as ShaderMaterial
	if floor_structure_material == null or floor_structure_corridor_material == null or floor_room_material == null or floor_corridor_material == null or floor_stair_material == null:
		_fail("The structural floor slabs and all patterned walking-surface materials must be generated.")
		return
	if floor_structure_material != floor_structure_corridor_material or floor_structure_material.albedo_texture != null or not floor_structure_material.albedo_color.is_equal_approx(Color("#8FC6A4")):
		_fail("Structural floor faces must retain the selected color without receiving a floor pattern.")
		return
	var brick_bond_texture := floor_room_material.get_shader_parameter("floor_pattern_texture") as Texture2D
	if brick_bond_texture == null or floor_corridor_material.get_shader_parameter("floor_pattern_texture") != brick_bond_texture or floor_stair_material.get_shader_parameter("floor_pattern_texture") != brick_bond_texture:
		_fail("Room floors, corridor, stair treads and landings must use the same selected design texture.")
		return
	if floor_room_material.get_shader_parameter("floor_base_color") != Color("#8FC6A4") or floor_corridor_material.get_shader_parameter("floor_base_color") != Color("#8FC6A4") or floor_stair_material.get_shader_parameter("floor_base_color") != Color("#8FC6A4"):
		_fail("The selected color must remain consistent across all patterned walking surfaces.")
		return
	var brick_profile: Dictionary = factory.call("_get_stage_5_3_floor_pattern_profile", "Brick Bond")
	var brick_width := float(brick_profile.get("width", 3.2))
	var brick_depth := float(brick_profile.get("depth", 1.6))
	var brick_scale := Vector2(1.0 / brick_width, 1.0 / brick_depth)
	if floor_room_material.get_shader_parameter("tile_uv_scale") != brick_scale or floor_corridor_material.get_shader_parameter("tile_uv_scale") != brick_scale or floor_stair_material.get_shader_parameter("tile_uv_scale") != brick_scale:
		_fail("Brick Bond must use one profile-based mapping scale across all building walking surfaces.")
		return
	if floor_visual.get_meta("pattern_surface_indices") != [2, 3, 4] or str(floor_visual.get_meta("pattern_scope", "")) != "all_room_corridor_and_stair_walkable_top_surfaces":
		_fail("The live Test Factory preview must apply the selected design to every walking-surface top.")
		return
	var all_floor_designs := [
		"Square Grid", "Seamless", "Straight Lay", "Brick Bond", "Diagonal Grid",
		"Herringbone", "Chevron", "Basket Weave", "Versailles Pattern", "Hexagonal"
	]
	var generated_floor_texture_ids: Array[int] = []
	for design_name in all_floor_designs:
		var generated_pattern := factory.call("_get_stage_5_3_floor_pattern_texture", design_name) as Texture2D
		if generated_pattern == null or generated_pattern.get_width() != 256 or generated_pattern.get_height() != 256:
			_fail("Every floor design must generate a valid 256 x 256 repeating texture: " + design_name)
			return
		if generated_floor_texture_ids.has(generated_pattern.get_instance_id()):
			_fail("Each floor design must use its own layout texture: " + design_name)
			return
		generated_floor_texture_ids.append(generated_pattern.get_instance_id())
		var design_profile: Dictionary = factory.call("_get_stage_5_3_floor_pattern_profile", design_name)
		var repeat_width := float(design_profile.get("width", 0.8))
		var repeat_depth := float(design_profile.get("depth", 0.8))
		var expected_scale := Vector2(1.0 / repeat_width, 1.0 / repeat_depth)
		var design_material := factory.call("_create_stage_5_3_floor_material", Color("#8FC6A4"), 0.82, design_name) as ShaderMaterial
		if design_material == null or design_material.get_shader_parameter("floor_pattern_texture") != generated_pattern or design_material.get_shader_parameter("tile_uv_scale") != expected_scale:
			_fail("Every floor design must have its own exact texture and intended building-space tile scale: " + design_name)
			return
	var sliding_doors := rebuilt_building.find_child("AllRoomDoorsMultiMesh", true, false) as MultiMeshInstance3D
	if sliding_doors == null or str(sliding_doors.get_meta("door_type", "")) != "Sliding" or int(sliding_doors.get_meta("hinge_count", -1)) != 0 or str(sliding_doors.get_meta("handle_profile", "")) != "recessed_flush_pull_pockets_on_both_faces" or str(sliding_doors.get_meta("hardware_finish_profile", "")) != "dark_metal_sliding_guides_and_recessed_flush_pull_handles" or int(sliding_doors.get_meta("recessed_pull_pocket_count_per_leaf", -1)) != 2:
		_fail("Sliding room doors must use recessed flush pull pockets on both faces and must not retain hinged hardware.")
		return
	var sliding_opening_targets := rebuilt_building.find_child("RoomDoorOpeningInteractionTargets", true, false) as Area3D
	if sliding_opening_targets == null or int(sliding_opening_targets.collision_layer) != 8 or int(sliding_opening_targets.collision_mask) != 0 or sliding_opening_targets.get_child_count() != expected_rebuilt_total_room_count or str(sliding_opening_targets.get_meta("interaction_target_profile", "")) != "fixed_doorway_aperture_for_open_and_closed_states":
		_fail("Every sliding doorway must keep one fixed contextual target in the actual opening.")
		return
	var sliding_tracks := rebuilt_building.find_child("AllRoomDoorSlidingTracks", true, false) as MeshInstance3D
	if sliding_tracks == null or sliding_tracks.mesh == null or sliding_tracks.mesh.get_surface_count() != 1 or int(sliding_tracks.get_meta("track_count", -1)) != expected_rebuilt_total_room_count or int(sliding_tracks.get_meta("rail_run_count", -1)) != expected_rebuilt_total_room_count * 2 or not is_equal_approx(float(sliding_tracks.get_meta("track_run_length_metres", 0.0)), 4.7):
		_fail("Sliding room doors must share one low-cost render batch containing fixed upper and lower guide tracks.")
		return
	var closed_left: Transform3D = factory.call("_get_room_door_leaf_transform", 0, 0, 0.0)
	var open_left: Transform3D = factory.call("_get_room_door_leaf_transform", 0, 0, 1.0)
	var closed_right: Transform3D = factory.call("_get_room_door_leaf_transform", 0, 1, 0.0)
	var open_right: Transform3D = factory.call("_get_room_door_leaf_transform", 0, 1, 1.0)
	if open_left.origin.x >= closed_left.origin.x - 1.0 or open_right.origin.x <= closed_right.origin.x + 1.0:
		_fail("Sliding door leaves must separate horizontally away from the centre when opened.")
		return
	if not open_left.basis.is_equal_approx(closed_left.basis) or not open_right.basis.is_equal_approx(closed_right.basis):
		_fail("Sliding room-door panels must retain their orientation throughout the opening movement.")
		return
	if str(factory.call("_get_world_interaction_action", sliding_opening_targets, 0)) != "Open":
		_fail("Looking at a closed sliding doorway must expose the Open control in the actual aperture.")
		return
	if not bool(factory.call("_handle_world_component_interaction", sliding_opening_targets, 0)):
		_fail("The fixed doorway target must open the sliding door without aiming at a moving panel.")
		return
	var active_sliding_door_tweens: Dictionary = factory.get("room_door_tweens")
	var active_sliding_door_tween := active_sliding_door_tweens.get(0) as Tween
	if is_instance_valid(active_sliding_door_tween) and active_sliding_door_tween.is_running():
		active_sliding_door_tween.kill()
	factory.call("_set_room_door_visual_progress", 1.0, 0)
	await process_frame
	var sliding_collision_shapes: Array = factory.get("room_door_collision_shapes")
	var sliding_left_collision := sliding_collision_shapes[0] as CollisionShape3D
	var expected_sliding_collision := open_left * Transform3D(Basis.IDENTITY, Vector3.UP * 1.2)
	var concealed_render_transform: Transform3D = factory.call("_get_room_door_render_transform", 0, 0, 1.0)
	var concealed_depth_scale := concealed_render_transform.basis.z.length()
	var sliding_wall_pocket_scale := float(sliding_doors.get_meta("wall_pocket_depth_scale", 1.0))
	if sliding_left_collision == null or not sliding_left_collision.transform.is_equal_approx(expected_sliding_collision) or not sliding_left_collision.disabled:
		_fail("A fully retracted sliding leaf must keep its correct travel transform but leave the wall pocket clear of physical collision.")
		return
	var sliding_open_action := str(factory.call("_get_world_interaction_action", sliding_opening_targets, 0))
	var sliding_visibility_profile := str(sliding_doors.get_meta("sliding_retracted_panel_visibility", ""))
	if concealed_depth_scale > 0.6 or concealed_depth_scale < 0.55 or not is_equal_approx(sliding_wall_pocket_scale, 0.58) or sliding_visibility_profile != "occluded_inside_adjacent_partition_wall_at_full_retraction":
		_fail("Fully retracted sliding panels must fit inside the 0.18 m wall partition so only the opaque wall remains visible. depth_scale=%.4f pocket_scale=%.4f profile=%s" % [concealed_depth_scale, sliding_wall_pocket_scale, sliding_visibility_profile])
		return
	if sliding_open_action != "Close":
		_fail("The fixed doorway target must show Close after the sliding panels retract; got " + sliding_open_action)
		return
	if not bool(factory.call("_handle_world_component_interaction", sliding_opening_targets, 0)):
		_fail("Looking through the open sliding doorway must still allow the Close control to operate.")
		return
	factory.call("_set_room_door_visual_progress", 0.0, 0)
	if str(factory.call("_get_world_interaction_action", sliding_opening_targets, 0)) != "Open":
		_fail("The same fixed doorway target must return to Open after the sliding panels close.")
		return
	if rebuilt_entrance_system == null:
		_fail("The entrance door system must remain installed during an interior door-type change.")
		return
	if str(rebuilt_entrance_system.get_meta("leaf_surface_finish_profile", "")) != "warm_satin_wood_panel_with_dark_bronze_hardware":
		_fail("The main entrance must adopt the selected Wood door finish along with the interior doors.")
		return
	var rebuilt_entrance_left := rebuilt_building.find_child("EntranceDoorLeafLeft", true, false) as AnimatableBody3D
	if rebuilt_entrance_left == null or not is_equal_approx(float(rebuilt_entrance_left.get_meta("open_center_x", -2.0)), original_entrance_open_center_x) or str(rebuilt_entrance_left.get_meta("door_type", "")) != "Sliding" or str(rebuilt_entrance_left.get_meta("door_design", "")) != "Wood":
		_fail("The entrance leaves must retain their safe travel and adopt the selected type and design.")
		return
	if int(rebuilt_building.get_meta("first_floor_room_count", -1)) != small_footprint_room_count or int(rebuilt_building.get_meta("total_room_shells", -1)) != expected_rebuilt_total_room_count or int(rebuilt_building.get_meta("room_door_count", -1)) != expected_rebuilt_total_room_count:
		_fail("The Building Engine must rebuild the selected room count across all 17 floors while reserving internal stair and elevator core space.")
		return
	if rebuilt_room_doors == null or rebuilt_room_doors.multimesh == null or rebuilt_room_doors.multimesh.instance_count != expected_rebuilt_total_room_count * 2:
		_fail("The live room-count update must rebuild two door leaves for every generated room.")
		return
	var room_catalogue: Array = rebuilt_building.get_meta("room_identity_catalogue", [])
	if room_catalogue.size() != expected_rebuilt_total_room_count or int(rebuilt_building.get_meta("room_identity_catalogue_count", -1)) != expected_rebuilt_total_room_count:
		_fail("Every generated room must receive a unique functional identity after rebuilding.")
		return
	if not is_equal_approx(float(rebuilt_building.get_meta("total_height_metres", 0.0)), 17.0 * 3.8):
		_fail("Building height must be recalculated from the selected floor count.")
		return
	if rebuilt_elevator == null or int(rebuilt_elevator.get_meta("floor_count", -1)) != 17:
		_fail("Both Test Factory elevators must be rebuilt to serve the selected 17 floors.")
		return
	if int(rebuilt_elevator.get_meta("landing_count", -1)) != 17 or int(rebuilt_elevator.get_meta("floor_selector_button_count", -1)) != 17:
		_fail("The single elevator landing doors and destination buttons must follow the new floor count.")
		return

	for required_node in [
		"TestBuildingMesh",
		"TestBuildingInteriorFloors",
		"TestBuildingInteriorWalls",
		"TestBuildingStairRailings",
		"AllRoomDoorsMultiMesh",
		"TestBuildingCollision"
	]:
		if rebuilt_building.find_child(required_node, true, false) == null:
			_fail("The existing Test Factory component is missing after the floor-count rebuild: " + required_node)
			return
	if rebuilt_elevator.find_child("ElevatorDestinationPanel3D", true, false) == null:
		_fail("The single elevator destination panel must remain in the Test Factory.")
		return
	if str(rebuilt_building.get_meta("finish_detail_stage", "")) != "5.6" or not bool(rebuilt_building.get_meta("stage_5_5_preserved", false)):
		_fail("The existing Test Factory finish stages must remain unchanged.")
		return
	var additional_rear_layout: Array = factory.call("_get_room_layout_for_floor", 16, false)
	if additional_rear_layout.is_empty():
		_fail("Additional floors must retain a generated rear room layout for stable room identity checks.")
		return
	var additional_rear_room: Dictionary = additional_rear_layout[0]
	var room_identity: Dictionary = factory.call("_get_room_identity_profile", 16, -1.6, float(additional_rear_room.get("center_x", 0.0)))
	if str(room_identity.get("floor_name", "")) != "Level 17 — Additional Floor" or str(room_identity.get("room_id", "")) != "L17-R01":
		_fail("Additional floors must assign stable, unique room IDs using their generated physical room positions.")
		return
	var previous_room_count := int(factory.get("rooms_per_floor"))
	factory.set("rooms_per_floor", 12)
	var repeated_front_layout: Array = factory.call("_get_room_layout_for_floor", 10, true)
	if repeated_front_layout.size() < 2:
		factory.set("rooms_per_floor", previous_room_count)
		_fail("The twelve-room catalogue must retain the expected front-row room slots on repeated higher floors.")
		return
	var repeated_front_room: Dictionary = repeated_front_layout[1]
	var repeated_ground_profile: Dictionary = factory.call("_get_room_identity_profile", 10, 1.6, float(repeated_front_room.get("center_x", 0.0)))
	factory.set("rooms_per_floor", previous_room_count)
	if int(repeated_ground_profile.get("room_number", -1)) != 8 or str(repeated_ground_profile.get("room_purpose", "")) != "Access Office":
		_fail("Repeated higher floors must safely use the configured three-room departmental catalogue while keeping the stairwell outside the room catalogue.")
		return

	var paint_only_engine := factory.get("building_engine") as RefCounted
	var paint_only_result: Dictionary = paint_only_engine.call("apply_configuration", factory, {
		"exterior_paint_color": "#B77C52",
		"interior_paint_color": "#B8C6A5",
		"exterior_paint_gradient_enabled": false,
		"interior_paint_gradient_enabled": false
	})
	await process_frame
	var paint_only_building := factory.find_child("TestBuilding01", true, false) as Node3D
	var paint_only_exterior := paint_only_building.find_child("TestBuildingMesh", true, false) as MeshInstance3D if paint_only_building != null else null
	var paint_only_interior := paint_only_building.find_child("TestBuildingInteriorWalls", true, false) as MeshInstance3D if paint_only_building != null else null
	if not bool(paint_only_result.get("ok", false)) or paint_only_building != rebuilt_building:
		_fail("A paint-only edit must update the current building without rebuilding its geometry.")
		return
	if paint_only_exterior == null or paint_only_interior == null:
		_fail("Paint-only preview updates must retain both painted surface batches.")
		return
	var paint_only_exterior_material := paint_only_exterior.get_surface_override_material(1) as StandardMaterial3D
	var paint_only_curtainwall := paint_only_building.find_child("TestBuildingCurtainWallGlass", true, false) as MeshInstance3D if paint_only_building != null else null
	var paint_only_glass_material := paint_only_curtainwall.material_override as ShaderMaterial if paint_only_curtainwall != null else null
	var paint_only_glass_tint: Color = paint_only_glass_material.get_shader_parameter("base_tint") if paint_only_glass_material != null else Color.TRANSPARENT
	var paint_only_interior_material := paint_only_interior.get_surface_override_material(0) as StandardMaterial3D
	var paint_only_frame_color := paint_only_exterior_material.albedo_color if paint_only_exterior_material != null else Color.TRANSPARENT
	var paint_only_wall_color := paint_only_interior_material.albedo_color if paint_only_interior_material != null else Color.TRANSPARENT
	var paint_only_glass_shader_code := paint_only_glass_material.shader.code if paint_only_glass_material != null and paint_only_glass_material.shader != null else ""
	if paint_only_exterior_material == null or paint_only_glass_material == null or paint_only_interior_material == null or paint_only_glass_material.shader == null or not paint_only_glass_shader_code.contains("ALPHA =") or paint_only_glass_tint != Color("#193B52", 0.24) or not is_equal_approx(paint_only_glass_tint.a, 0.24) or not paint_only_frame_color.is_equal_approx(Color("#000000")) or not paint_only_wall_color.is_equal_approx(Color("#B8C6A5")):
		_fail("A paint-only edit must preserve the Skyscraper Body curtain wall and black frame while recoloring only the interior walls. body=%s glass_node=%s glass_material=%s glass_shader_depth=%s glass_tint=%s frame_material=%s frame_color=%s interior_material=%s interior_color=%s interior_override=%s interior_active=%s interior_surfaces=%s building_gradient=%s factory_gradient=%s" % [str(paint_only_building.get_meta("building_body_type", "missing")) if paint_only_building != null else "missing_building", str(paint_only_curtainwall != null), str(paint_only_glass_material != null), str(paint_only_glass_shader_code.contains("ALPHA =")), str(paint_only_glass_tint), str(paint_only_exterior_material != null), str(paint_only_frame_color), str(paint_only_interior_material != null), str(paint_only_wall_color), str(paint_only_interior.get_surface_override_material(0)) if paint_only_interior != null else "missing_interior_node", str(paint_only_interior.get_active_material(0)) if paint_only_interior != null and paint_only_interior.mesh != null and paint_only_interior.mesh.get_surface_count() > 0 else "missing_active_material", str(paint_only_interior.mesh.get_surface_count()) if paint_only_interior != null and paint_only_interior.mesh != null else "missing_mesh", str(paint_only_building.get_meta("interior_paint_gradient_enabled", "missing")) if paint_only_building != null else "missing_building_meta", str(factory.get("interior_paint_gradient_enabled"))])
		return
	if str(paint_only_building.get_meta("exterior_paint_color", "")) != "#B77C52" or str(paint_only_building.get_meta("interior_paint_color", "")) != "#B8C6A5":
		_fail("Paint-only updates must persist the new normalized HEX colors on the existing building.")
		return

	var floor_only_result: Dictionary = paint_only_engine.call("apply_configuration", factory, {
		"floor_design": "Hexagonal",
		"floor_color": "#A9C5D8"
	})
	await process_frame
	var floor_only_building := factory.find_child("TestBuilding01", true, false) as Node3D
	var floor_only_visual := floor_only_building.find_child("TestBuildingInteriorFloors", true, false) as MeshInstance3D if floor_only_building != null else null
	var floor_only_room_material := floor_only_visual.get_surface_override_material(2) as ShaderMaterial if floor_only_visual != null else null
	if not bool(floor_only_result.get("ok", false)) or floor_only_building != rebuilt_building:
		_fail("A floor-only edit must update the existing preview without rebuilding the building structure.")
		return
	if floor_only_visual == null or floor_only_room_material == null:
		_fail("A floor-only edit must preserve the live floor visual and update its room material.")
		return
	if str(floor_only_visual.get_meta("floor_design", "")) != "Hexagonal" or str(floor_only_visual.get_meta("floor_color", "")) != "#A9C5D8":
		_fail("Floor-only edits must persist the new pattern and color on the live floor surface.")
		return
	var floor_only_corridor_material := floor_only_visual.get_surface_override_material(3) as ShaderMaterial
	var floor_only_stair_material := floor_only_visual.get_surface_override_material(4) as ShaderMaterial
	var floor_only_structure_material := floor_only_visual.get_surface_override_material(0) as StandardMaterial3D
	var hexagonal_texture := floor_only_room_material.get_shader_parameter("floor_pattern_texture") as Texture2D
	if hexagonal_texture == null or hexagonal_texture == brick_bond_texture or floor_only_corridor_material.get_shader_parameter("floor_pattern_texture") != hexagonal_texture or floor_only_stair_material.get_shader_parameter("floor_pattern_texture") != hexagonal_texture or floor_only_room_material.get_shader_parameter("floor_base_color") != Color("#A9C5D8") or floor_only_corridor_material.get_shader_parameter("floor_base_color") != Color("#A9C5D8") or floor_only_stair_material.get_shader_parameter("floor_base_color") != Color("#A9C5D8"):
		_fail("Floor-only edits must update the selected layout and color on every room, corridor, stair and landing top.")
		return
	if floor_only_structure_material == null or floor_only_structure_material.albedo_texture != null or not floor_only_structure_material.albedo_color.is_equal_approx(Color("#A9C5D8")):
		_fail("Floor-only edits must recolor the plain structural slab faces without applying the pattern to them.")
		return

	var facade_switch_result: Dictionary = paint_only_engine.call("apply_configuration", factory, {
		"building_body_type": "Conventional Body"
	})
	await process_frame
	var conventional_building := factory.find_child("TestBuilding01", true, false) as Node3D
	var conventional_facade := conventional_building.find_child("TestBuildingMesh", true, false) as MeshInstance3D if conventional_building != null else null
	var conventional_facade_material := conventional_facade.get_surface_override_material(0) as StandardMaterial3D if conventional_facade != null else null
	var conventional_shell_vertices: PackedVector3Array = conventional_facade.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if conventional_facade != null and conventional_facade.mesh != null else PackedVector3Array()
	var dark_windows := conventional_building.find_child("TestBuildingOpenableWindows", true, false) as MultiMeshInstance3D if conventional_building != null else null
	var dark_fixed_glazing := conventional_building.find_child("TestBuildingGlazing", true, false) as MeshInstance3D if conventional_building != null else null
	var dark_shaft_walls := conventional_building.find_child("ElevatorShaftOpaqueWallPanels", true, false) as MeshInstance3D if conventional_building != null else null
	if not bool(facade_switch_result.get("ok", false)) or conventional_building == floor_only_building or str(conventional_building.get_meta("building_body_type", "")) != "Conventional Body" or conventional_building.has_meta("glass_type"):
		_fail("Selecting Conventional Body must rebuild the normal block-and-window system without reviving a Glass Type setting.")
		return
	if conventional_facade_material == null or conventional_facade_material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or not conventional_facade_material.albedo_color.is_equal_approx(Color("#B77C52")) or not bool(conventional_building.get_meta("conventional_shell_visual_enabled", false)) or conventional_building.find_child("TestBuildingCurtainWallGlass", true, false) != null:
		_fail("Conventional Body must restore the opaque normal block-and-window shell and remove skyscraper curtain-wall geometry.")
		return
	if conventional_shell_vertices.size() <= skyscraper_core_vertices.size():
		_fail("The Conventional Body must regenerate its solid perimeter wall geometry; it cannot reuse the reduced skyscraper stair-core-only body mesh.")
		return
	var dark_window_frame_material := dark_windows.material_override as StandardMaterial3D if dark_windows != null else null
	var conventional_window_glass := conventional_building.find_child("TestBuildingOpenableWindowGlass", true, false) as MultiMeshInstance3D if conventional_building != null else null
	var conventional_window_glass_material := conventional_window_glass.material_override as ShaderMaterial if conventional_window_glass != null else null
	var dark_fixed_material := SkyscraperFacadeBuilderScript.create_vision_glass_material()
	var dark_shaft_material := dark_shaft_walls.material_override as StandardMaterial3D if dark_shaft_walls != null else null
	var shared_building_glass_material := SkyscraperFacadeBuilderScript.create_vision_glass_material()
	if (
		dark_windows == null or dark_window_frame_material == null
		or not dark_window_frame_material.vertex_color_use_as_albedo
		or not is_equal_approx(dark_window_frame_material.roughness, 0.42)
		or not is_equal_approx(dark_window_frame_material.metallic, 0.56)
		or conventional_window_glass == null or conventional_window_glass_material == null
		or conventional_window_glass_material != shared_building_glass_material
		or conventional_window_glass_material != dark_fixed_material
		or dark_fixed_glazing != null or dark_shaft_walls == null or dark_shaft_material == null
		or not bool(conventional_window_glass.get_meta("glazing_material_shared_across_all_building_glass", false))
		or conventional_window_glass_material.get_shader_parameter("base_tint") != Color("#193B52", 0.24)
		or not is_equal_approx(float(conventional_window_glass_material.get_shader_parameter("surface_roughness")), 0.22)
		or not is_equal_approx(float(conventional_window_glass_material.get_shader_parameter("surface_metallic")), 0.16)
		or not is_equal_approx(float(conventional_window_glass_material.get_shader_parameter("specular_strength")), 0.72)
		or not is_equal_approx(float(conventional_window_glass_material.get_shader_parameter("fresnel_strength")), 0.82)
		or conventional_window_glass_material.get_shader_parameter("reflected_sky_tint") != Color("#5D7F94")
		or conventional_window_glass_material.get_shader_parameter("module_grid_enabled") == true
		or dark_fixed_material == null or dark_fixed_material.get_shader_parameter("base_tint") != Color("#193B52", 0.24)
		or int(conventional_building.get_meta("front_entry_fixed_glass_panel_count", -1)) != 0
		or str(conventional_building.get_meta("front_entry_upper_panel_finish_profile", "")) != "continuous_building_body"
		or not bool(conventional_building.get_meta("front_entry_building_body_collision_included", false))
		or int(conventional_building.get_meta("front_entry_solid_side_panel_count", -1)) != 0
		or int(conventional_building.get_meta("front_entry_upper_body_panel_count", -1)) != 0
		or dark_shaft_material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
		or dark_shaft_material.albedo_color != Color("#E5E1D8")
		or not is_equal_approx(dark_shaft_material.roughness, 0.84)
		or not is_zero_approx(dark_shaft_material.metallic)
		or str(dark_shaft_walls.get_meta("shaft_wall_finish_profile", "")) != "matte_painted_interior_plaster"
		or not bool(dark_shaft_walls.get_meta("glazing_replaced", false))
	):
		_fail("Conventional windows retain shared transparent dark-blue reflective glass, while entrance infills use opaque body material and the elevator shaft remains painted wall.")
		return
	var conventional_window_pane_mesh := conventional_window_glass.multimesh.mesh as ArrayMesh if conventional_window_glass.multimesh != null else null
	if conventional_window_pane_mesh == null or not _mesh_surface_triangles_are_xy_planes(conventional_window_pane_mesh, 0):
		_fail("Every conventional operable window pane must be a planar glass surface, not a depth-bearing box mesh.")
		return
	if dark_fixed_glazing != null or int(conventional_building.get_meta("front_entry_upper_body_panel_count", -1)) != 0 or int(conventional_building.get_meta("front_entry_body_panel_count", -1)) != 0 or int(conventional_building.get_meta("front_entry_standalone_body_component_count", -1)) != 0 or not bool(conventional_building.get_meta("front_entry_building_body_side_regions_are_continuous", false)) or not bool(conventional_building.get_meta("front_entry_building_body_above_door_is_continuous", false)):
		_fail("The conventional facade must remain one continuous wall around and above the actual door opening, without separate side or header infills.")
		return

	var balcony_enable_result: Dictionary = paint_only_engine.call("apply_configuration", factory, {
		"balcony_enabled": true,
		"balcony_layout": "Continuous Perimeter"
	})
	await process_frame
	var dark_balcony_glass := factory.find_child("TestBuildingBalconyGlassRailings", true, false) as MeshInstance3D
	var dark_balcony_decks := factory.find_child("TestBuildingBalconyDecks", true, false) as MeshInstance3D
	var dark_balcony_metalwork := factory.find_child("TestBuildingBalconyMetalwork", true, false) as MeshInstance3D
	var dark_balcony_rail_material := dark_balcony_metalwork.material_override as StandardMaterial3D if dark_balcony_metalwork != null else null
	var dark_balcony_deck_material := dark_balcony_decks.material_override as StandardMaterial3D if dark_balcony_decks != null else null
	var dark_balcony_doors := factory.find_child("TestBuildingBalconyDoors", true, false) as MultiMeshInstance3D
	var dark_balcony_door_mesh: ArrayMesh = dark_balcony_doors.multimesh.mesh as ArrayMesh if dark_balcony_doors != null and dark_balcony_doors.multimesh != null else null
	var dark_balcony_door_glass_material := dark_balcony_door_mesh.surface_get_material(0) as ShaderMaterial if dark_balcony_door_mesh != null and dark_balcony_door_mesh.get_surface_count() > 0 else null
	var dark_balcony_door_frame_material := dark_balcony_door_mesh.surface_get_material(1) as StandardMaterial3D if dark_balcony_door_mesh != null and dark_balcony_door_mesh.get_surface_count() > 1 else null
	var selected_exterior_color := Color.from_string(str(conventional_building.get_meta("exterior_paint_color", "#FFFFFF")), Color.WHITE)
	if (
		not bool(balcony_enable_result.get("ok", false))
		or dark_balcony_glass != null
		or dark_balcony_decks == null
		or dark_balcony_metalwork == null
		or dark_balcony_rail_material == null
		or dark_balcony_rail_material.albedo_color != Color("#343A3D")
		or not is_equal_approx(dark_balcony_rail_material.roughness, 0.62)
		or not is_equal_approx(dark_balcony_rail_material.metallic, 0.22)
		or dark_balcony_deck_material == null
		or dark_balcony_deck_material.albedo_color != selected_exterior_color
		or int(conventional_building.get_meta("balcony_iron_baluster_count", 0)) <= 0
		or int(conventional_building.get_meta("balcony_guard_panel_count", -1)) != 0
		or str(conventional_building.get_meta("balcony_guardrail_profile", "")) != "matte_graphite_iron_vertical_balusters_with_top_and_bottom_rails"
	):
		_fail("Conventional balcony guards must be graphite iron balusters matching staircase rails, with no glass panels; the balcony fascia must match exterior paint.")
		return
	if dark_balcony_doors == null or dark_balcony_door_mesh == null or dark_balcony_door_mesh.get_surface_count() != 2 or not _mesh_surface_triangles_are_xy_planes(dark_balcony_door_mesh, 0) or dark_balcony_doors.material_override != null or dark_balcony_door_glass_material == null or dark_balcony_door_glass_material != shared_building_glass_material or dark_balcony_door_glass_material != conventional_window_glass_material or dark_balcony_door_glass_material.shader == null or not dark_balcony_door_glass_material.shader.code.contains("ALPHA =") or not dark_balcony_door_glass_material.shader.code.contains("CLEARCOAT = 0.0;") or dark_balcony_door_glass_material.get_shader_parameter("base_tint") != Color("#193B52", 0.24) or not is_equal_approx(float(dark_balcony_door_glass_material.get_shader_parameter("surface_roughness")), 0.22) or not is_equal_approx(float(dark_balcony_door_glass_material.get_shader_parameter("surface_metallic")), 0.16) or not is_equal_approx(float(dark_balcony_door_glass_material.get_shader_parameter("specular_strength")), 0.72) or not is_equal_approx(float(dark_balcony_door_glass_material.get_shader_parameter("fresnel_strength")), 0.82) or dark_balcony_door_glass_material.get_shader_parameter("reflected_sky_tint") != Color("#5D7F94") or dark_balcony_door_glass_material.get_shader_parameter("module_grid_enabled") == true or str(dark_balcony_doors.get_meta("glazing_material_profile", "")) != "transparent_dark_blue_reflective_architectural_glass_shared_game_wide" or not bool(dark_balcony_doors.get_meta("glass_material_shared_with_windows_and_balcony", false)) or not bool(dark_balcony_doors.get_meta("glazing_material_shared_across_all_building_glass", false)) or dark_balcony_doors.multimesh.instance_count != int(conventional_building.get_meta("balcony_door_count", -1)) or int(dark_balcony_doors.get_meta("panel_leaf_count", -1)) != int(conventional_building.get_meta("balcony_door_count", -2)) or not is_equal_approx(dark_balcony_door_mesh.get_aabb().size.x, 1.4):
		_fail("Each conventional balcony must have one 1.4 m sliding glass leaf while its glazing continues to share the established blue glass resource.")
		return
	if dark_balcony_door_frame_material == null or not dark_balcony_door_frame_material.vertex_color_use_as_albedo or dark_balcony_door_frame_material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or not is_equal_approx(dark_balcony_door_frame_material.roughness, 0.58) or not is_equal_approx(dark_balcony_door_frame_material.metallic, 0.22) or dark_balcony_door_frame_material.clearcoat_enabled:
		_fail("Balcony sliding-door aluminium, seals and hardware must use a separate low-reflection satin frame finish.")
		return

	var legacy_glass_type_building := factory.find_child("TestBuilding01", true, false) as Node3D
	var legacy_glass_type_visual := legacy_glass_type_building.find_child("TestBuildingGlazing", true, false) as MeshInstance3D if legacy_glass_type_building != null else null
	var legacy_glass_type_material := SkyscraperFacadeBuilderScript.create_vision_glass_material()
	var legacy_glass_type_ignored: Dictionary = paint_only_engine.call("apply_configuration", factory, {"glass_type": "Transparent"})
	await process_frame
	if not bool(legacy_glass_type_ignored.get("ok", false)) or factory.find_child("TestBuilding01", true, false) != legacy_glass_type_building or paint_only_engine.configuration.has("glass_type") or legacy_glass_type_building.has_meta("glass_type") or legacy_glass_type_visual != null or legacy_glass_type_material == null or legacy_glass_type_material.get_shader_parameter("base_tint") != Color("#193B52", 0.24) or not legacy_glass_type_material.shader.code.contains("ALPHA ="):
		_fail("Legacy Glass Type data must be ignored without rebuilding the current balcony-enabled building or recoloring its shared transparent dark-blue reflective windows.")
		return

	var skyscraper_reselect_result: Dictionary = paint_only_engine.call("apply_configuration", factory, {
		"floor_count": 17,
		"building_body_type": "Skyscraper Body"
	})
	await process_frame
	var reselected_skyscraper := factory.find_child("TestBuilding01", true, false) as Node3D
	var reselected_skyscraper_curtainwall := reselected_skyscraper.find_child("TestBuildingCurtainWallGlass", true, false) as MeshInstance3D if reselected_skyscraper != null else null
	var reselected_skyscraper_balcony_glass := reselected_skyscraper.find_child("TestBuildingBalconyGlassRailings", true, false) as MeshInstance3D if reselected_skyscraper != null else null
	var reselected_skyscraper_balcony_deck := reselected_skyscraper.find_child("TestBuildingBalconyDecks", true, false) as MeshInstance3D if reselected_skyscraper != null else null
	var reselected_body_glass_material := reselected_skyscraper_curtainwall.material_override as ShaderMaterial if reselected_skyscraper_curtainwall != null else null
	var reselected_balcony_panel_material := reselected_skyscraper_balcony_glass.material_override as ShaderMaterial if reselected_skyscraper_balcony_glass != null else null
	var reselected_balcony_deck_support_material := reselected_skyscraper_balcony_deck.material_override as StandardMaterial3D if reselected_skyscraper_balcony_deck != null else null
	var skyscraper_balcony_floor_panels := int(reselected_skyscraper.get_meta("balcony_glass_floor_panel_count", 0)) if reselected_skyscraper != null else 0
	var skyscraper_balcony_soffit_panels := int(reselected_skyscraper.get_meta("balcony_glass_soffit_panel_count", 0)) if reselected_skyscraper != null else 0
	var reselected_balcony_metalwork := reselected_skyscraper.find_child("TestBuildingBalconyMetalwork", true, false) as MeshInstance3D if reselected_skyscraper != null else null
	var reselected_balcony_metal_material := reselected_balcony_metalwork.material_override as StandardMaterial3D if reselected_balcony_metalwork != null else null
	if (
		not bool(skyscraper_reselect_result.get("ok", false))
		or reselected_skyscraper == null
		or str(reselected_skyscraper.get_meta("building_body_type", "")) != "Skyscraper Body"
		or reselected_body_glass_material == null
		or reselected_skyscraper_balcony_glass == null
		or reselected_skyscraper_balcony_deck == null
		or reselected_balcony_panel_material != reselected_body_glass_material
		or reselected_balcony_deck_support_material == null
		or reselected_balcony_deck_support_material.albedo_color != Color("#151B20")
		or str(reselected_skyscraper_balcony_deck.get_meta("finish_profile", "")) != "dark_skyscraper_structural_fascia_with_shared_blue_glass_top_and_soffit_panels"
		or not bool(reselected_skyscraper_balcony_deck.get_meta("glass_soffit_panels_share_exact_body_glass_material", false))
		or not bool(reselected_skyscraper_balcony_deck.get_meta("cantilevered_without_visible_vertical_supports", false))
		or reselected_balcony_metalwork == null
		or reselected_balcony_metal_material == null
		or reselected_balcony_metal_material.albedo_color != Color("#343A3D")
		or not is_equal_approx(reselected_balcony_metal_material.roughness, 0.62)
		or not is_equal_approx(reselected_balcony_metal_material.metallic, 0.22)
		or int(reselected_balcony_metalwork.get_meta("vertical_guard_post_count", -1)) != 0
		or int(reselected_skyscraper.get_meta("balcony_guard_vertical_post_count", -1)) != 0
		or int(reselected_skyscraper.get_meta("front_entry_side_panel_grid_member_count", -1)) != 0 or not bool(reselected_skyscraper.get_meta("front_entry_standard_curtainwall_grid_continues_across_door_reveals", false))
		or str(reselected_balcony_metalwork.get_meta("panel_grid_profile", "")) != "shared_skyscraper_curtainwall_grid"
		or int(reselected_balcony_metalwork.get_meta("panel_grid_joint_count", 0)) <= 0
		or int(reselected_balcony_metalwork.get_meta("panel_grid_joint_count", 0)) != int(reselected_skyscraper.get_meta("balcony_guard_panel_joint_count", -1))
		or not is_equal_approx(float(reselected_balcony_metalwork.get_meta("panel_grid_pitch_metres", 0.0)), SkyscraperFacadeBuilderScript.TILE_PITCH_METRES)
		or not bool(reselected_skyscraper_balcony_glass.get_meta("glazing_material_shared_with_skyscraper_body", false))
		or not bool(reselected_skyscraper_balcony_glass.get_meta("floor_panels_share_exact_skyscraper_body_glass", false))
		or not bool(reselected_skyscraper_balcony_deck.get_meta("glass_floor_panels_share_exact_body_glass_material", false))
		or skyscraper_balcony_floor_panels <= 0
		or int(reselected_skyscraper_balcony_glass.get_meta("glass_floor_panel_count", 0)) != skyscraper_balcony_floor_panels
		or skyscraper_balcony_soffit_panels <= 0
		or int(reselected_skyscraper_balcony_glass.get_meta("glass_underside_panel_count", 0)) != skyscraper_balcony_soffit_panels
		or not bool(reselected_skyscraper_balcony_glass.get_meta("soffit_panels_share_exact_skyscraper_body_glass", false))
		or not bool(reselected_skyscraper.get_meta("balcony_glass_floor_uses_shared_body_glass", false))
		or not bool(reselected_skyscraper.get_meta("balcony_glass_soffit_uses_shared_body_glass", false))
		or int(reselected_skyscraper.get_meta("balcony_iron_baluster_count", -1)) != 0
		or int(reselected_skyscraper.get_meta("balcony_guard_panel_count", 0)) <= 0
	):
		_fail("Skyscraper balcony guards and entrance-side infills must use the shared curtain-wall module grid and matching black graphite mullions; the cantilevered extension must remain support-free.")
		return
	var below_threshold_result: Dictionary = paint_only_engine.call("apply_configuration", factory, {
		"floor_count": 9,
		"building_body_type": "Skyscraper Body"
	})
	await process_frame
	var conventional_fallback_building := factory.find_child("TestBuilding01", true, false) as Node3D
	if not bool(below_threshold_result.get("ok", false)) or int(factory.get_meta("building_floor_count", -1)) != 9 or str(factory.get_meta("building_body_type", "")) != "Conventional Body" or conventional_fallback_building == null or str(conventional_fallback_building.get_meta("building_body_type", "")) != "Conventional Body" or conventional_fallback_building.find_child("TestBuildingCurtainWallGlass", true, false) != null or bool(conventional_fallback_building.get_meta("skyscraper_curtain_wall_enabled", true)):
		_fail("Reducing a Skyscraper Body below ten floors must automatically rebuild it as a Conventional Body.")
		return

	factory.call("_open_building_worksite")
	await process_frame
	var low_floor_worksite := factory.find_child("BuildingWorksite", true, false) as CanvasLayer
	var low_floor_body_button := low_floor_worksite.find_child("BuildingBodyTypeButton", true, false) as Button if low_floor_worksite != null else null
	if low_floor_body_button == null or low_floor_body_button.text != "BODY TYPE\nCONVENTIONAL BODY":
		_fail("A building below ten floors must display Conventional Body as its active body type.")
		return
	low_floor_body_button.pressed.emit()
	await process_frame
	var low_floor_body_grid := factory.find_child("BuildingBodyTypeGrid", true, false) as GridContainer
	var disabled_skyscraper_option := low_floor_body_grid.find_child("BuildingBodyTypeOption_Skyscraper", true, false) as Button if low_floor_body_grid != null else null
	if disabled_skyscraper_option == null or not disabled_skyscraper_option.disabled:
		_fail("The Worksite must disable Skyscraper Body when the selected building has fewer than ten floors.")
		return
	factory.call("_close_building_worksite")
	await process_frame

	var four_floor_roof_result: Dictionary = paint_only_engine.call("apply_configuration", factory, {
		"floor_count": 4,
		"building_body_type": "Conventional Body"
	})
	await process_frame
	var four_floor_building := factory.find_child("TestBuilding01", true, false) as Node3D
	if not bool(four_floor_roof_result.get("ok", false)) or four_floor_building == null or not bool(four_floor_building.get_meta("has_roof", false)) or not bool(four_floor_building.get_meta("roof_slab_present", false)) or int(four_floor_building.get_meta("roof_crown_segment_count", -1)) != 4:
		_fail("Conventional buildings from one through four floors must receive the roof slab and perimeter crown.")
		return

	var five_floor_roof_result: Dictionary = paint_only_engine.call("apply_configuration", factory, {
		"floor_count": 5,
		"building_body_type": "Conventional Body"
	})
	await process_frame
	var five_floor_building := factory.find_child("TestBuilding01", true, false) as Node3D
	if not bool(five_floor_roof_result.get("ok", false)) or five_floor_building == null or bool(five_floor_building.get_meta("has_roof", true)) or bool(five_floor_building.get_meta("roof_slab_present", true)) or int(five_floor_building.get_meta("roof_crown_segment_count", -1)) != 0:
		_fail("Buildings with five or more floors must not receive a roof slab or perimeter crown.")
		return

	var resized_engine := BuildingEngineScript.new()
	var resized_configuration: Dictionary = resized_engine.apply_configuration(factory, {
		"floor_count": int(factory.get("floor_count")),
		"building_width_metres": 60,
		"building_depth_metres": 48,
		"rooms_per_floor": 13
	})
	await process_frame
	var resized_building := factory.find_child("TestBuilding01", true, false) as Node3D
	var resized_footprint: Vector2 = resized_building.get_meta("footprint_metres", Vector2.ZERO) if resized_building != null else Vector2.ZERO
	if not bool(resized_configuration.get("ok", false)) or resized_building == null or not resized_footprint.is_equal_approx(Vector2(60.0, 48.0)) or int(resized_building.get_meta("rooms_per_floor", -1)) != 13 or int(resized_building.get_meta("maximum_supported_rooms_per_floor", -1)) < 13:
		_fail("Applying a 60 × 48 m footprint and thirteen rooms must rebuild the actual Test Factory shell and automatically calculate each room size.")
		return
	var expected_resized_room_count := int(factory.get("floor_count")) * 13
	var resized_mesh := resized_building.find_child("TestBuildingMesh", true, false) as MeshInstance3D
	var resized_mesh_bounds := resized_mesh.mesh.get_aabb() if resized_mesh != null and resized_mesh.mesh != null else AABB()
	var resized_pier_z: Array = resized_building.get_meta("short_facade_pier_z_positions", [])
	var resized_elevator := resized_building.find_child("TestFactoryElevatorSystem", true, false)
	var resized_map_dimensions: Vector2 = resized_building.get_meta("map_dimensions_metres", Vector2.ZERO)
	var resized_room_widths: Array = resized_building.get_meta("calculated_room_widths_metres", [])
	if resized_room_widths.size() != expected_resized_room_count or int(resized_building.get_meta("calculated_room_width_count", -1)) != expected_resized_room_count or not is_equal_approx(float(resized_building.get_meta("calculated_room_depth_metres", 0.0)), 22.2):
		_fail("Changing the footprint to 60 × 48 m must recalculate every room width and the room depth from the new dimensions.")
		return
	if not bool(resized_building.get_meta("window_room_coverage_complete", false)) or int(resized_building.get_meta("window_room_owner_count", -1)) != expected_resized_room_count or not bool(resized_building.get_meta("room_dimensions_auto_calculated", false)):
		_fail("The resized 13-room building must retain one room-owned window per room and automatically scaled room dimensions.")
		return
	if resized_mesh == null or resized_mesh_bounds.size.x < 59.9 or resized_mesh_bounds.size.z < 47.9 or resized_map_dimensions.y < 72.0:
		_fail("The generated shell mesh and surrounding worksite ground must use the full 60 × 48 m footprint.")
		return
	if int(resized_building.get_meta("interior_partition_count", -1)) != int(factory.get("floor_count")) * 13:
		_fail("Interior partition metadata must scale with the selected 13-room floor plan.")
		return
	# The metadata stores the three safe Z centres shared by both short elevations.
	# The generator places each centre on both sides, producing six physical piers.
	if resized_pier_z.size() * 2 != 6 or resized_elevator == null or not is_equal_approx(float(resized_elevator.get("_building_half_length")), 30.0):
		_fail("Short facade piers (three shared centres across both elevations) and the single passenger elevator must be rebuilt in alignment with the expanded footprint. centres=%d elevator_half_width=%s" % [resized_pier_z.size(), str(resized_elevator.get("_building_half_length")) if resized_elevator != null else "missing"])
		return

	# Regress the original failure and verify automatic room-count adaptation:
	# a 24 m footprint is requested with 27 rooms, so the engine normalizes it
	# to the maximum supported count before rebuilding.
	var compact_configuration: Dictionary = resized_engine.apply_configuration(factory, {
		"floor_count": int(factory.get("floor_count")),
		"building_width_metres": 24,
		"building_depth_metres": 32,
		"rooms_per_floor": 27
	})
	await process_frame
	var compact_building := factory.find_child("TestBuilding01", true, false) as Node3D
	var compact_footprint: Vector2 = compact_building.get_meta("footprint_metres", Vector2.ZERO) if compact_building != null else Vector2.ZERO
	var compact_elevator := compact_building.find_child("TestFactoryElevatorSystem", true, false) as Node3D if compact_building != null else null
	if not bool(compact_configuration.get("ok", false)) or compact_building == null or compact_elevator == null or not compact_footprint.is_equal_approx(Vector2(24.0, 32.0)):
		_fail("The Test Factory must accept a compact footprint and rebuild its single elevator system.")
		return
	var compact_effective_configuration: Dictionary = compact_configuration.get("configuration", {})
	var expected_compact_max_rooms := int(factory.call("get_max_supported_rooms_per_floor", 24.0, 32.0))
	var compact_maximum_is_supported := bool(factory.call("can_support_rooms_per_floor", expected_compact_max_rooms, 24.0, 32.0))
	var compact_next_room_count_is_rejected := not bool(factory.call("can_support_rooms_per_floor", expected_compact_max_rooms + 1, 24.0, 32.0))
	if expected_compact_max_rooms <= 0 or int(compact_effective_configuration.get("rooms_per_floor", -1)) != expected_compact_max_rooms or int(factory.get("rooms_per_floor")) != expected_compact_max_rooms or int(factory.get_meta("maximum_supported_rooms_per_floor", -1)) != expected_compact_max_rooms or not compact_maximum_is_supported or not compact_next_room_count_is_rejected:
		_fail("The Building Engine and Test Factory must normalize an over-capacity 27-room request to the exact supported maximum for the live 24 × 32 m footprint. expected=%d configured=%s factory=%s metadata=%s maximum_supported=%s next_count_rejected=%s" % [expected_compact_max_rooms, str(compact_effective_configuration.get("rooms_per_floor", -1)), str(factory.get("rooms_per_floor")), str(factory.get_meta("maximum_supported_rooms_per_floor", -1)), str(compact_maximum_is_supported), str(compact_next_room_count_is_rejected)])
		return
	var compact_elevator_room := compact_elevator.get_parent() as Node3D
	var compact_west_cabin := compact_elevator.find_child("ElevatorCabinBody_West", true, false) as AnimatableBody3D
	var compact_east_cabin := compact_elevator.find_child("ElevatorCabinBody_East", true, false) as AnimatableBody3D
	var expected_compact_cabin_x := float(compact_elevator.call("_get_shaft_center_x", -1.0)) if compact_elevator != null else INF
	var actual_compact_cabin_x := compact_west_cabin.position.x if compact_west_cabin != null else INF
	var compact_cabin_count := int(compact_elevator.get_meta("cabin_count", -1)) if compact_elevator != null else -1
	if compact_elevator_room == null or compact_elevator_room.get_parent() != compact_building or not bool(compact_elevator_room.get_meta("is_dedicated_elevator_shaft_room", false)) or not is_equal_approx(float(compact_elevator.get("_building_half_length")), 12.0) or not is_equal_approx(float(compact_elevator.get_meta("building_width_metres", 0.0)), 24.0) or str(compact_elevator.get_meta("shaft_mounting_mode", "")) != "internal_vertical_core":
		_fail("The elevator must remain inside its dedicated shaft room, attach to the rebuilt 24 m building footprint, and use the internal-core mounting mode.")
		return
	if compact_west_cabin == null or compact_east_cabin != null or compact_cabin_count != 1 or not is_equal_approx(actual_compact_cabin_x, expected_compact_cabin_x):
		_fail("The single west-designated passenger cabin must remain centred inside its dedicated shaft. west_cabin=%s east_cabin=%s cabin_count=%d expected_local_x=%.3f actual_local_x=%.3f" % [str(compact_west_cabin != null), str(compact_east_cabin != null), compact_cabin_count, expected_compact_cabin_x, actual_compact_cabin_x])
		return
	# Regress the narrow 18 x 16 m, ten-floor configuration that previously
	# lost room owners when the ground-floor lobby forced an extra odd bay.
	var narrow_four_room_result: Dictionary = resized_engine.apply_configuration(factory, {
		"floor_count": 10,
		"rooms_per_floor": 4,
		"building_width_metres": 18,
		"building_depth_metres": 16,
		"stairs_enabled": true,
		"staircase_count": 1,
		"elevators_enabled": true,
		"elevator_count": 2,
		"building_body_type": "Conventional Body",
		"balcony_enabled": false
	})
	await process_frame
	var narrow_four_room_building := factory.find_child("TestBuilding01", true, false) as Node3D
	var narrow_four_room_footprint: Vector2 = narrow_four_room_building.get_meta("footprint_metres", Vector2.ZERO) if narrow_four_room_building != null else Vector2.ZERO
	var narrow_four_room_doors: Array = factory.get("room_door_data")
	var narrow_four_room_opening_counts: Dictionary = narrow_four_room_building.get_meta("room_exterior_opening_counts", {}) if narrow_four_room_building != null else {}
	var every_narrow_room_has_an_exterior_opening := narrow_four_room_doors.size() == 40
	for narrow_room_record in narrow_four_room_doors:
		var narrow_room_id := str(narrow_room_record.get("room_id", ""))
		if narrow_room_id.is_empty() or int(narrow_four_room_opening_counts.get(narrow_room_id, 0)) < 1:
			every_narrow_room_has_an_exterior_opening = false
			break
	if not bool(narrow_four_room_result.get("ok", false)) or narrow_four_room_building == null or not narrow_four_room_footprint.is_equal_approx(Vector2(20.0, 16.0)) or int(factory.get("floor_count")) != 10 or int(factory.get("rooms_per_floor")) != 4 or int(narrow_four_room_building.get_meta("window_room_owner_count", -1)) != 40 or not bool(narrow_four_room_building.get_meta("window_room_coverage_complete", false)) or not every_narrow_room_has_an_exterior_opening:
		_fail("The original 18 x 16 m, ten-floor, four-room configuration must build with all 40 rooms owning aligned facade openings without reducing the selected room count.")
		return
	if narrow_four_room_footprint.x > 18.0 and not narrow_four_room_result.get("automatic_adjustments", []).any(func(adjustment: String) -> bool: return str(adjustment).contains("Building width automatically adjusted")):
		_fail("The Test Factory must explain the automatic two-metre footprint increase needed to preserve four rooms and the centred entrance lobby.")
		return

	# Regression: exterior and interior gradients must map in building-local space,
	# the stairwell enclosure must be interior-painted, and every window reveal
	# must share the same interior material as the room-facing wall cladding.
	var narrow_exterior_visual := narrow_four_room_building.find_child("TestBuildingMesh", true, false) as MeshInstance3D
	var narrow_interior_visual := narrow_four_room_building.find_child("TestBuildingInteriorWalls", true, false) as MeshInstance3D
	var narrow_stairwell_room := narrow_four_room_building.find_child("StairwellRoomCore", true, false) as Node3D
	var narrow_paint_applied := bool(factory.call(
		"_apply_building_paint_visuals",
		narrow_four_room_building,
		Color("#58A6D6"),
		Color("#D89A63"),
		true,
		Color("#3F5BCB"),
		2,
		true,
		Color("#F27861"),
		3
	))
	await process_frame
	var narrow_exterior_gradient := narrow_exterior_visual.get_surface_override_material(0) as ShaderMaterial if narrow_exterior_visual != null else null
	var narrow_interior_gradient := narrow_interior_visual.get_surface_override_material(0) as ShaderMaterial if narrow_interior_visual != null else null
	var narrow_window_records: Array = factory.get("window_data")
	if (
		not narrow_paint_applied
		or narrow_exterior_gradient == null
		or narrow_interior_gradient == null
		or narrow_exterior_gradient == narrow_interior_gradient
		or narrow_exterior_gradient.shader == null
		or narrow_interior_gradient.shader == null
		or not narrow_exterior_gradient.shader.code.contains("building_local_position")
		or not narrow_interior_gradient.shader.code.contains("building_local_position")
		or narrow_exterior_gradient.get_shader_parameter("solid_color") != Color("#58A6D6")
		or narrow_exterior_gradient.get_shader_parameter("gradient_color") != Color("#3F5BCB")
		or int(narrow_exterior_gradient.get_shader_parameter("gradient_direction")) != 2
		or narrow_interior_gradient.get_shader_parameter("solid_color") != Color("#D89A63")
		or narrow_interior_gradient.get_shader_parameter("gradient_color") != Color("#F27861")
		or int(narrow_interior_gradient.get_shader_parameter("gradient_direction")) != 3
	):
		_fail("Conventional exterior and interior gradients must render from independent building-local mappings with their exact selected colors and directions.")
		return
	if (
		narrow_stairwell_room == null
		or not bool(narrow_interior_visual.get_meta("stairwell_enclosure_walls_use_interior_paint", false))
		or int(narrow_interior_visual.get_meta("stairwell_enclosure_wall_face_count", -1)) != 30
	):
		_fail("All three enclosed stairwell walls on every floor must belong to the interior-painted wall batch.")
		return
	var narrow_perimeter_interior_material := narrow_exterior_visual.get_surface_override_material(2)
	var expected_window_reveals := narrow_window_records.size() * 4
	if (
		narrow_window_records.is_empty()
		or narrow_perimeter_interior_material != narrow_interior_gradient
		or not bool(narrow_exterior_visual.get_meta("interior_window_reveals_use_interior_paint", false))
		or int(narrow_exterior_visual.get_meta("interior_window_reveal_count", -1)) != expected_window_reveals
	):
		_fail("Every conventional window must have four generated interior reveal faces using the same independent interior paint material as the room walls.")
		return

	# Keep the factory alive for the final conventional-body balcony and
	# entrance-finish regression below.
	if not is_instance_valid(factory) or not factory.is_inside_tree():
		_fail("The factory must remain alive while the final conventional-body balcony and entrance-finish regression runs.")
		return
	# Rebuild the same preview as a conventional two-floor building to verify
	# the exterior paint binding, lobby-facing entrance returns and ground-floor
	# balcony exclusion on the masonry body as well as on the skyscraper above.
	if not bool(factory.call("apply_building_configuration", {
		"floor_count": 2,
		"building_body_type": "Conventional Body",
		"balcony_enabled": true,
		"exterior_paint_color": "#58A6D6",
		"interior_paint_color": "#D89A63"
	})):
		_fail("The conventional balcony and entrance-finish regression preview could not be generated.")
		return
	var conventional_regression_building := factory.find_child("TestBuilding01", true, false) as Node3D
	var conventional_shell := conventional_regression_building.find_child("TestBuildingMesh", true, false) as MeshInstance3D if conventional_regression_building != null else null
	var conventional_deck := conventional_regression_building.find_child("TestBuildingBalconyDecks", true, false) as MeshInstance3D if conventional_regression_building != null else null
	if conventional_regression_building == null or conventional_shell == null or conventional_deck == null or conventional_shell.mesh == null or conventional_shell.mesh.get_surface_count() < 3:
		_fail("The conventional building must retain its painted balcony deck and separately paintable room-facing perimeter shell.")
		return
	var conventional_exterior_material := conventional_shell.get_surface_override_material(0) as StandardMaterial3D
	var conventional_interior_material := conventional_shell.get_surface_override_material(2) as StandardMaterial3D
	var conventional_deck_material := conventional_deck.material_override as StandardMaterial3D
	if (
		conventional_exterior_material == null
		or conventional_interior_material == null
		or conventional_deck_material == null
		or conventional_exterior_material.albedo_color != Color("#58A6D6")
		or conventional_interior_material.albedo_color != Color("#D89A63")
		or conventional_deck_material != conventional_exterior_material
		or int(conventional_regression_building.get_meta("balcony_count", -1)) != 1
		or int(conventional_regression_building.get_meta("balcony_door_count", -1)) != int(conventional_regression_building.get_meta("rooms_per_floor", 0))
		or bool(conventional_regression_building.get_meta("balcony_ground_floor_deck_enabled", true))
		or int(conventional_regression_building.get_meta("front_entry_interior_side_panel_count", -1)) != 0
		or str(conventional_regression_building.get_meta("front_entry_interior_side_panel_finish_profile", "")) != "continuous_room_facing_perimeter_shell"
		or not bool(conventional_regression_building.get_meta("front_entry_building_body_side_regions_are_continuous", false))
		or not bool(conventional_regression_building.get_meta("front_entry_building_body_above_door_is_continuous", false))
	):
		_fail("The lobby side walls and door header must remain part of the normal continuous interior perimeter shell.")
		return
	var conventional_footprint: Vector2 = conventional_regression_building.get_meta("footprint_metres", Vector2.ZERO)
	var entrance_leaf_width := float(conventional_regression_building.get_meta("front_entry_door_leaf_width_metres", 0.0))
	var expected_interior_body_surface_z := float(conventional_regression_building.get_meta("front_entry_interior_body_surface_z_metres", conventional_footprint.y * 0.5))
	var expected_door_bottom := float(conventional_regression_building.get_meta("front_entry_door_leaf_bottom_metres", 0.0))
	var expected_door_top := float(conventional_regression_building.get_meta("front_entry_door_leaf_top_metres", 0.0))
	# The continuous wall is emitted as rectangular quads, whose vertices are
	# only at the corners. Probe the actual triangles beside the doorway rather
	# than requiring an impossible mid-height vertex on those quads.
	var side_wall_probe_offset := 0.15
	var side_wall_probe_y := (expected_door_bottom + expected_door_top) * 0.5
	var continuous_side_wall_found := (
		_mesh_surface_covers_point_on_z_plane(
			conventional_shell.mesh as ArrayMesh,
			2,
			expected_interior_body_surface_z,
			Vector2(-entrance_leaf_width - side_wall_probe_offset, side_wall_probe_y)
		)
		and _mesh_surface_covers_point_on_z_plane(
			conventional_shell.mesh as ArrayMesh,
			2,
			expected_interior_body_surface_z,
			Vector2(entrance_leaf_width + side_wall_probe_offset, side_wall_probe_y)
		)
	)
	var continuous_door_header_found := _mesh_surface_covers_point_on_z_plane(
		conventional_shell.mesh as ArrayMesh,
		2,
		expected_interior_body_surface_z,
		Vector2(0.0, expected_door_top + 0.10)
	)
	if not continuous_side_wall_found or not continuous_door_header_found:
		_fail("The interior perimeter shell must continue beside the door and above its head, with no separate entrance return panels.")
		return
	var deck_arrays: Array = conventional_deck.mesh.surface_get_arrays(0)
	var deck_vertices: PackedVector3Array = deck_arrays[Mesh.ARRAY_VERTEX]
	for vertex in deck_vertices:
		if vertex.y < 2.0:
			_fail("The conventional ground floor must not contain balcony deck, fascia or underside support geometry.")
			return
	if not bool(factory.call("apply_building_configuration", {
		"exterior_paint_color": "#7BA65A",
		"interior_paint_color": "#D89A63"
	})):
		_fail("The conventional exterior repaint could not be applied to the existing building.")
		return
	conventional_exterior_material = conventional_shell.get_surface_override_material(0) as StandardMaterial3D
	conventional_deck_material = conventional_deck.material_override as StandardMaterial3D
	if conventional_exterior_material == null or conventional_deck_material != conventional_exterior_material or conventional_deck_material.albedo_color != Color("#7BA65A"):
		_fail("Repainting the conventional exterior must immediately update the balcony extension to the same exterior material.")
		return

	print("BUILDING_WORKSITE_SMOKE_TEST: PASS")
	quit(0)


func _picker_buttons_are_compact(option_grid: GridContainer) -> bool:
	if option_grid == null:
		return false
	for child in option_grid.get_children():
		var option_button := child as Button
		if option_button == null or option_button.size.y <= 0.0 or option_button.size.y > 56.0:
			return false
	return true


func _mesh_surface_covers_point_on_z_plane(
	mesh: ArrayMesh,
	surface_index: int,
	plane_z: float,
	point: Vector2
) -> bool:
	if mesh == null or surface_index < 0 or surface_index >= mesh.get_surface_count():
		return false
	var arrays := mesh.surface_get_arrays(surface_index)
	if arrays.is_empty():
		return false
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if vertices.size() < 3:
		return false
	var triangle_vertex_count := indices.size() if not indices.is_empty() else vertices.size()
	if triangle_vertex_count < 3 or triangle_vertex_count % 3 != 0:
		return false
	for triangle_start in range(0, triangle_vertex_count, 3):
		var index_a := int(indices[triangle_start]) if not indices.is_empty() else triangle_start
		var index_b := int(indices[triangle_start + 1]) if not indices.is_empty() else triangle_start + 1
		var index_c := int(indices[triangle_start + 2]) if not indices.is_empty() else triangle_start + 2
		var a := vertices[index_a]
		var b := vertices[index_b]
		var c := vertices[index_c]
		if absf(a.z - plane_z) > 0.003 or absf(b.z - plane_z) > 0.003 or absf(c.z - plane_z) > 0.003:
			continue
		var a2 := Vector2(a.x, a.y)
		var b2 := Vector2(b.x, b.y)
		var c2 := Vector2(c.x, c.y)
		if absf((b2 - a2).cross(c2 - a2)) <= 0.000001:
			continue
		var edge_ab := (b2 - a2).cross(point - a2)
		var edge_bc := (c2 - b2).cross(point - b2)
		var edge_ca := (a2 - c2).cross(point - c2)
		var has_negative := edge_ab < -0.0001 or edge_bc < -0.0001 or edge_ca < -0.0001
		var has_positive := edge_ab > 0.0001 or edge_bc > 0.0001 or edge_ca > 0.0001
		if not (has_negative and has_positive):
			return true
	return false


func _mesh_vertex_color_matches(actual: Color, expected: Color) -> bool:
	# Mesh vertex colors may be stored in a normalized GPU color format.
	return (
		absf(actual.r - expected.r) <= 0.005
		and absf(actual.g - expected.g) <= 0.005
		and absf(actual.b - expected.b) <= 0.005
		and absf(actual.a - expected.a) <= 0.005
	)


func _fail(message: String) -> void:
	push_error("BUILDING_WORKSITE_SMOKE_TEST: FAIL: " + message)
	quit(1)


func _mesh_surface_triangles_are_xy_planes(mesh: ArrayMesh, surface_index: int) -> bool:
	if mesh == null or surface_index < 0 or surface_index >= mesh.get_surface_count():
		return false
	var arrays := mesh.surface_get_arrays(surface_index)
	if arrays.is_empty():
		return false
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if vertices.size() < 3:
		return false
	var triangle_vertex_count := indices.size() if not indices.is_empty() else vertices.size()
	if triangle_vertex_count < 3 or triangle_vertex_count % 3 != 0:
		return false
	for triangle_start in range(0, triangle_vertex_count, 3):
		var index_a := int(indices[triangle_start]) if not indices.is_empty() else triangle_start
		var index_b := int(indices[triangle_start + 1]) if not indices.is_empty() else triangle_start + 1
		var index_c := int(indices[triangle_start + 2]) if not indices.is_empty() else triangle_start + 2
		var a := vertices[index_a]
		var b := vertices[index_b]
		var c := vertices[index_c]
		if absf(a.z - b.z) > 0.0001 or absf(a.z - c.z) > 0.0001:
			return false
	return true


func _mesh_surface_triangles_are_vertical_planes(mesh: ArrayMesh, surface_index: int) -> bool:
	if mesh == null or surface_index < 0 or surface_index >= mesh.get_surface_count():
		return false
	var arrays := mesh.surface_get_arrays(surface_index)
	if arrays.is_empty():
		return false
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if vertices.size() < 3:
		return false
	var triangle_vertex_count := indices.size() if not indices.is_empty() else vertices.size()
	if triangle_vertex_count < 3 or triangle_vertex_count % 3 != 0:
		return false
	for triangle_start in range(0, triangle_vertex_count, 3):
		var index_a := int(indices[triangle_start]) if not indices.is_empty() else triangle_start
		var index_b := int(indices[triangle_start + 1]) if not indices.is_empty() else triangle_start + 1
		var index_c := int(indices[triangle_start + 2]) if not indices.is_empty() else triangle_start + 2
		var a := vertices[index_a]
		var b := vertices[index_b]
		var c := vertices[index_c]
		var face_normal := (b - a).cross(c - a)
		if face_normal.length_squared() <= 0.0000001:
			return false
		face_normal = face_normal.normalized()
		if absf(face_normal.y) > 0.001 or maxf(absf(face_normal.x), absf(face_normal.z)) < 0.999:
			return false
	return true

func _verify_humanoid_step_up_controller() -> bool:
	var test_root := Node3D.new()
	test_root.name = "HumanoidStepUpPhysicsTest"
	test_root.position = Vector3(1000.0, 0.0, 1000.0)
	root.add_child(test_root)

	var ground := StaticBody3D.new()
	ground.name = "TestGround"
	ground.position = Vector3(0.0, -0.1, 0.0)
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(10.0, 0.2, 4.0)
	ground_shape.shape = ground_box
	ground.add_child(ground_shape)
	test_root.add_child(ground)

	var low_step := StaticBody3D.new()
	low_step.name = "LowStep_16cm"
	low_step.position = Vector3(0.0, 0.08, -0.65)
	var low_step_shape := CollisionShape3D.new()
	var low_step_box := BoxShape3D.new()
	low_step_box.size = Vector3(2.0, 0.16, 0.45)
	low_step_shape.shape = low_step_box
	low_step.add_child(low_step_shape)
	test_root.add_child(low_step)

	var high_wall := StaticBody3D.new()
	high_wall.name = "Wall_90cm"
	high_wall.position = Vector3(3.0, 0.45, -0.65)
	var high_wall_shape := CollisionShape3D.new()
	var high_wall_box := BoxShape3D.new()
	high_wall_box.size = Vector3(0.8, 0.9, 0.45)
	high_wall_shape.shape = high_wall_box
	high_wall.add_child(high_wall_shape)
	test_root.add_child(high_wall)

	var character := CharacterBody3D.new()
	character.name = "StepUpTestCharacter"
	character.position = Vector3.ZERO
	character.floor_snap_length = HumanoidStepUpController.MAX_STEP_HEIGHT_METRES + HumanoidStepUpController.FLOOR_SNAP_PADDING_METRES
	character.floor_max_angle = deg_to_rad(48.0)
	character.safe_margin = 0.01
	var character_shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.29
	capsule.height = 1.84
	character_shape.shape = capsule
	character_shape.position.y = 0.92
	character.add_child(character_shape)
	test_root.add_child(character)

	var wall_character := CharacterBody3D.new()
	wall_character.name = "TallWallTestCharacter"
	wall_character.position = Vector3(3.0, 0.0, 0.0)
	wall_character.floor_snap_length = HumanoidStepUpController.MAX_STEP_HEIGHT_METRES + HumanoidStepUpController.FLOOR_SNAP_PADDING_METRES
	wall_character.floor_max_angle = deg_to_rad(48.0)
	wall_character.safe_margin = 0.01
	var wall_character_shape := CollisionShape3D.new()
	var wall_capsule := CapsuleShape3D.new()
	wall_capsule.radius = 0.29
	wall_capsule.height = 1.84
	wall_character_shape.shape = wall_capsule
	wall_character_shape.position.y = 0.92
	wall_character.add_child(wall_character_shape)
	test_root.add_child(wall_character)

	await physics_frame
	character.velocity = Vector3(0.0, -0.2, 0.0)
	character.move_and_slide()
	wall_character.velocity = Vector3(0.0, -0.2, 0.0)
	wall_character.move_and_slide()
	if not character.is_on_floor() or not wall_character.is_on_floor():
		test_root.queue_free()
		return false

	var low_step_climbed := HumanoidStepUpController.try_step_up(
		character,
		Vector3(0.0, 0.0, -0.75)
	)
	if not low_step_climbed or absf(character.global_position.y - 0.16) > 0.035:
		test_root.queue_free()
		return false

	var tall_wall_climbed := HumanoidStepUpController.try_step_up(
		wall_character,
		Vector3(0.0, 0.0, -0.75)
	)
	test_root.queue_free()
	return not tall_wall_climbed
