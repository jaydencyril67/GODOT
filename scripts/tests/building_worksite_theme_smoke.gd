extends SceneTree

const TestFactoryScene = preload("res://scenes/building_runtime.tscn")


func _initialize() -> void:
	call_deferred("_run_worksite_theme_smoke_test")


func _run_worksite_theme_smoke_test() -> void:
	print("BUILDING_WORKSITE_THEME_SMOKE_TEST: START")
	var factory := TestFactoryScene.instantiate() as Node3D
	if factory == null:
		_fail("The Test Factory scene could not be instantiated.")
		return
	root.add_child(factory)
	await process_frame

	var navigation_button := factory.find_child("TestFactoryBuildingWorksiteButton", true, false) as Button
	if navigation_button == null:
		_fail("The Test Factory is missing its Building Worksite navigation button.")
		return
	navigation_button.pressed.emit()
	await process_frame

	var worksite := factory.find_child("BuildingWorksite", true, false) as CanvasLayer
	var screen := worksite.find_child("BuildingWorksiteScreen", true, false) as Control if worksite != null else null
	if worksite == null or screen == null:
		_fail("The Building Worksite did not open from the Test Factory.")
		return

	# The Building Worksite keeps its existing building controls but now uses
	# the same outer shell roles as the Phone/OS/Camera/Processor Worksites.
	var shell_root := worksite.find_child("WorksiteRoot", true, false) as Control
	var backdrop := worksite.find_child("WorksiteBackdrop", true, false) as ColorRect
	var main_content := worksite.find_child("WorksiteMainContent", true, false) as VBoxContainer
	var progress_region := worksite.find_child("WorksiteProgress", true, false) as VBoxContainer
	var footer := worksite.find_child("WorksiteFooter", true, false) as VBoxContainer
	var back_control := worksite.find_child("BuildingWorksiteBackButton", true, false) as Button
	var frame_container := worksite.find_child("BuildingWorksiteFrame", true, false) as MarginContainer
	var actions := worksite.find_child("BuildingWorksiteActions", true, false) as BoxContainer
	var header := worksite.find_child("WorksiteHeader", true, false) as HBoxContainer
	var workspace := worksite.find_child("BuildingWorksiteWorkspace", true, false) as BoxContainer
	var preview_region := worksite.find_child("BuildingPreviewRegion", true, false) as Control
	var preview_viewport := worksite.find_child("BuildingPreviewViewport", true, false) as SubViewport
	var configuration_scroll := worksite.find_child("BuildingConfigurationScroll", true, false) as ScrollContainer
	var configuration_grid := worksite.find_child("BuildingConfigurationGrid", true, false) as GridContainer
	if shell_root == null or backdrop == null or main_content == null or progress_region == null or footer == null or back_control == null or frame_container == null or actions == null or header == null or workspace == null or preview_region == null or preview_viewport == null or configuration_scroll == null or configuration_grid == null:
		_fail("The Building Worksite must expose the shared root, backdrop, progress context, main content and footer containers.")
		return
	if screen.get_parent() != shell_root or backdrop.get_parent() != shell_root:
		_fail("The themed Building Worksite screen and shared backdrop must belong to the common Worksite root.")
		return
	if not bool(shell_root.get_meta("standard_worksite_shell", false)) or str(shell_root.get_meta("worksite_layout", "")) != "phone_creation_split_preview_controls" or str(progress_region.get_meta("worksite_mode", "")) != "single_stage_configuration":
		_fail("The Building Worksite must identify its Phone Creation-style shell while remaining a single-stage configurator.")
		return
	if header.get_child_count() != 3 or header.get_child(0) != back_control or header.get_child(2) != progress_region or not bool((header.get_child(1) as Control).size_flags_horizontal & Control.SIZE_EXPAND_FILL) or workspace.get_child_count() != 2 or not bool(preview_region.get_meta("configuration_preview_only", false)) or configuration_scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_AUTO or worksite.find_child("BuildingConfigurationRegion", true, false) == null:
		_fail("The page must retain the Phone Creation header, split preview/control workspace and scrollable control column.")
		return
	if str(back_control.get_meta("worksite_navigation_role", "")) != "back" or actions.get_parent() != footer or frame_container.mouse_filter != Control.MOUSE_FILTER_IGNORE or not bool(frame_container.get_meta("worksite_navigation_passthrough", false)):
		_fail("The standard Worksite navigation and footer roles must retain the existing Back and Cancel actions.")
		return
	var create_action := worksite.find_child("CreateBuildingButton", true, false) as Button
	var footer_back_action := footer.find_child("BuildingWorksiteCancelButton", true, false) as Button
	if main_content.find_child("BuildingConfigurationControls", true, false) == null or create_action == null or create_action.text != "CREATE BUILDING" or create_action.get_parent() != configuration_grid or configuration_grid.columns != 2 or configuration_grid.get_child_count() != 13 or configuration_grid.get_child(12) != create_action or footer.find_child("CreateBuildingButton", true, false) != null or footer_back_action == null or footer_back_action.text != "BACK" or worksite.find_child("BuildingPreviewViewportContainer", true, false) == null or worksite.find_child("BuildingPreviewModel", true, false) == null:
		_fail("The twelve building settings and Create action must fill all thirteen two-column grid slots; Back remains in the footer.")
		return

	var custom_theme := screen.theme
	if custom_theme == null or not bool(screen.get_meta("custom_worksite_theme_applied", false)):
		_fail("The Worksite must attach its own theme directly to its root, independent of project.godot.")
		return
	if custom_theme.default_font == null:
		_fail("The Worksite theme must supply its own font.")
		return

	var required_styles := [
		["normal", "Button"],
		["hover", "Button"],
		["pressed", "Button"],
		["focus", "Button"],
		["disabled", "Button"],
		["slider", "HSlider"],
		["grabber_area", "HSlider"],
		["normal", "LineEdit"],
		["focus", "LineEdit"],
		["disabled", "LineEdit"],
		["normal", "TextEdit"],
		["panel", "PanelContainer"],
		["panel", "PopupPanel"],
		["panel", "PopupMenu"]
	]
	for style_entry in required_styles:
		if not custom_theme.has_stylebox(str(style_entry[0]), str(style_entry[1])):
			_fail("The Worksite theme is missing its %s style for %s." % [style_entry[0], style_entry[1]])
			return
	for icon_entry in [
		["checked", "CheckButton"],
		["unchecked", "CheckButton"],
		["checked_disabled", "CheckButton"],
		["unchecked_disabled", "CheckButton"],
		["arrow", "OptionButton"],
		["grabber", "HSlider"],
		["grabber_highlight", "HSlider"]
	]:
		if not custom_theme.has_icon(str(icon_entry[0]), str(icon_entry[1])):
			_fail("The Worksite theme is missing its %s icon for %s." % [icon_entry[0], icon_entry[1]])
			return

	var screen_buttons := screen.find_children("*", "Button", true, false)
	if screen_buttons.is_empty():
		_fail("The Worksite did not create its configuration buttons.")
		return
	for node in screen_buttons:
		var button := node as Button
		if button == null or button.get_theme_stylebox("normal") == null or button.get_theme_stylebox("hover") == null or button.get_theme_stylebox("pressed") == null or button.get_theme_stylebox("disabled") == null:
			_fail("Every visible Worksite button/card must have custom normal, hover, pressed and disabled states.")
			return

	var modal := factory.find_child("TestFactory_Confirm_Modal", true, false) as CanvasLayer
	if modal == null:
		modal = root.find_child("DigitalWorld_Confirm_Modal", true, false) as CanvasLayer
	if modal == null or not modal.has_method("show_fullscreen_custom_prompt"):
		_fail("The Worksite must use the shared game-designed confirmation modal.")
		return

	# Shared modal footer regression: two actions must stretch evenly, while a
	# one-action notice must not leave an empty second-button slot.
	modal.call("show_confirmation", "LAYOUT TEST", "Two actions", "CONFIRM", Callable())
	await process_frame
	var shared_actions := modal.get("_actions") as BoxContainer
	var shared_confirm := modal.get("_confirm_button") as Button
	var shared_cancel := modal.get("_cancel_button") as Button
	if shared_actions == null or shared_confirm == null or shared_cancel == null or shared_actions.alignment != BoxContainer.ALIGNMENT_BEGIN:
		_fail("Shared modal action rows must use full-width leading alignment.")
		return
	if not bool(shared_confirm.size_flags_horizontal & Control.SIZE_EXPAND_FILL) or not bool(shared_cancel.size_flags_horizontal & Control.SIZE_EXPAND_FILL):
		_fail("Both shared modal actions must expand to fill their available width.")
		return
	var third_action := modal.call("add_action_button", "THIRD", Callable(), false) as Button
	await process_frame
	var visible_action_count := 0
	for action_child in shared_actions.get_children():
		if action_child is Button and action_child.visible:
			visible_action_count += 1
	if third_action == null or visible_action_count != 3 or third_action.size_flags_stretch_ratio != 1.0 or shared_confirm.size_flags_stretch_ratio != 1.0 or shared_cancel.size_flags_stretch_ratio != 1.0:
		_fail("Three visible modal actions must share one full-width row equally.")
		return
	third_action.queue_free()
	await process_frame
	modal.call("show_notice", "LAYOUT TEST", "One action only")
	await process_frame
	if shared_cancel.visible or not shared_confirm.visible or not bool(shared_confirm.size_flags_horizontal & Control.SIZE_EXPAND_FILL):
		_fail("One-action notices must hide the unused button and let the remaining action fill the footer.")
		return
	modal.call("show_close_notice", "CAMPUS PLACEMENT", "Close this placement alert.")
	await process_frame
	if shared_cancel.visible or not shared_confirm.visible or shared_confirm.text != "CLOSE":
		_fail("Campus placement alerts must use one visible CLOSE action in the shared modal.")
		return
	modal.call("dismiss")
	await process_frame

	var floor_button := worksite.find_child("BuildingFloorCountButton", true, false) as Button
	if floor_button == null:
		_fail("The Worksite is missing its floor-count card.")
		return
	floor_button.pressed.emit()
	await process_frame
	var floor_content := modal.find_child("BuildingFloorCountPickerContent", true, false) as Control
	var floor_slider := modal.find_child("BuildingFloorCountSlider", true, false) as HSlider
	var prompt_panel := modal.find_child("SelectionPromptPanel", true, false) as PanelContainer
	var apply_button := modal.find_child("SelectionPromptApplyButton", true, false) as Button
	var close_button := modal.find_child("SelectionPromptCloseButton", true, false) as Button
	if floor_content == null or floor_slider == null or prompt_panel == null or apply_button == null or close_button == null:
		_fail("The numeric picker must use the custom slider, framed modal card and custom Apply/Close buttons.")
		return
	if floor_content.theme != custom_theme or not bool(floor_content.get_meta("custom_worksite_theme_applied", false)):
		_fail("Numeric picker controls must retain the Worksite theme inside the shared modal.")
		return
	if floor_slider.get_theme_stylebox("slider") == null or floor_slider.get_theme_icon("grabber") == null:
		_fail("The floor slider must use custom track and grabber artwork.")
		return
	if prompt_panel.get_theme_stylebox("panel") == null or apply_button.get_theme_stylebox("normal") == null or close_button.get_theme_stylebox("normal") == null:
		_fail("The shared modal card and both action buttons must have custom styles.")
		return
	modal.call("_cancel")
	await process_frame

	var vertical_access_button := worksite.find_child("BuildingVerticalAccessButton", true, false) as Button
	if vertical_access_button == null:
		_fail("The Worksite is missing its vertical-access control.")
		return
	vertical_access_button.pressed.emit()
	await process_frame
	var elevator_toggle := modal.find_child("BuildingElevatorsEnabledToggle", true, false) as CheckButton
	var access_slider := modal.find_child("BuildingElevatorShaftCount", true, false) as HSlider
	if elevator_toggle == null or access_slider == null or elevator_toggle.get_theme_icon("checked") == null or elevator_toggle.get_theme_icon("unchecked") == null:
		_fail("Vertical-access toggles and count sliders must use the Worksite's custom controls.")
		return
	modal.call("_cancel")
	await process_frame

	var paint_button := worksite.find_child("BuildingPaintButton", true, false) as Button
	if paint_button == null:
		_fail("The Worksite is missing its Paint card.")
		return
	paint_button.pressed.emit()
	await process_frame
	var paint_picker := modal.find_child("BuildingPaintPickerContent", true, false) as Control
	var hex_input := modal.find_child("BuildingPaintHexInput", true, false) as LineEdit
	var gradient_toggle := modal.find_child("BuildingPaintGradientToggle", true, false) as CheckButton
	var direction_selector := modal.find_child("BuildingPaintGradientDirection", true, false) as OptionButton
	if paint_picker == null or hex_input == null or gradient_toggle == null or direction_selector == null:
		_fail("The Paint editor must expose its custom text field, toggle and direction dropdown.")
		return
	if paint_picker.theme != custom_theme or hex_input.get_theme_stylebox("normal") == null or hex_input.get_theme_stylebox("focus") == null:
		_fail("Paint text inputs must use the Worksite field styling.")
		return
	if gradient_toggle.get_theme_icon("checked") == null or direction_selector.get_theme_icon("arrow") == null:
		_fail("Paint toggles and dropdown arrows must use custom artwork.")
		return
	modal.call("_cancel")
	await process_frame

	var roof_button := worksite.find_child("BuildingAutomaticRoofAccessButton", true, false) as Button
	if roof_button == null:
		_fail("The Worksite is missing its automatic roof information card.")
		return
	roof_button.pressed.emit()
	await process_frame
	var modal_message := modal.get("_message") as Label
	if not modal.visible or modal_message == null or not modal_message.text.contains("1–4 FLOORS") or not modal_message.text.contains("5+ FLOORS"):
		_fail("Information notices must open in the custom game modal, not a native Godot dialog.")
		return
	if worksite.find_child("BuildingAutomaticRoofAccessInfo", true, false) != null:
		_fail("No native AcceptDialog may be created by the Building Worksite.")
		return
	var notice_button := modal.get("_confirm_button") as Button
	if notice_button == null or notice_button.get_theme_stylebox("normal") == null:
		_fail("The notice modal action must use the shared custom button style.")
		return
	modal.call("_confirm")
	await process_frame

	# Exercise the visible header Back control through the same signal route
	# used by the live Test Factory scene.
	back_control.pressed.emit()
	await process_frame
	if factory.find_child("BuildingWorksite", true, false) != null or bool(factory.get_meta("building_worksite_open", true)):
		_fail("Pressing Worksite Back must close the overlay and return control to the Test Factory.")
		return

	factory.queue_free()
	await process_frame
	print("BUILDING_WORKSITE_THEME_SMOKE_TEST: PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error("BUILDING_WORKSITE_THEME_SMOKE_TEST: FAIL: " + message)
	quit(1)
