extends SceneTree

const PhoneWorksiteScene: PackedScene = preload("res://scenes/phone_creation_worksite.tscn")
const PhoneWorksiteFeaturePanelScene: PackedScene = preload("res://scenes/phone_worksite_feature_panel.tscn")
const PhoneWorksiteOptionSelectionPanelScene: PackedScene = preload("res://scenes/phone_worksite_option_selection_panel.tscn")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var worksite := PhoneWorksiteScene.instantiate() as Node3D
	if worksite == null:
		_fail("Phone Creation Worksite could not be instantiated.")
		return

	# Match production: defer the initial build while the campus loading
	# overlay is displayed, with the 3D root hidden and processing disabled.
	worksite.call("set_defer_initial_setup", true)
	worksite.process_mode = Node.PROCESS_MODE_DISABLED
	worksite.hide()
	root.add_child(worksite)

	var setup_succeeded: bool = await worksite.call("prepare_for_initial_load")
	if not setup_succeeded or not bool(worksite.get("startup_setup_complete")):
		_fail("Phone Creation Worksite did not finish its deferred startup preparation.")
		worksite.free()
		return

	var interface_layer := worksite.get_node_or_null("PhoneCreationWorksiteInterface") as CanvasLayer
	if interface_layer == null or interface_layer.visible:
		_fail("Phone Creation Worksite CanvasLayer leaked through the hidden startup scene.")
		worksite.free()
		return
	var back_arrow := interface_layer.get_node("WorksiteRoot/WizardBackIconButton") as Button
	var next_arrow := interface_layer.get_node("WorksiteRoot/NextStepIconButton") as Button
	if back_arrow == null or next_arrow == null:
		_fail("Phone Creation Worksite wizard navigation arrows are not valid Button nodes.")
		worksite.free()
		return
	if back_arrow.get_script() == null or next_arrow.get_script() == null:
		_fail("Phone Creation Worksite wizard arrows are missing their reusable draw script.")
		worksite.free()
		return
	if bool(back_arrow.get("points_right")) or not bool(next_arrow.get("points_right")):
		_fail("Phone Creation Worksite wizard arrow directions are incorrect.")
		worksite.free()
		return

	var feature_panel := PhoneWorksiteFeaturePanelScene.instantiate() as VBoxContainer
	if feature_panel == null:
		_fail("Reusable Phone Worksite feature panel scene did not instantiate as a VBoxContainer.")
		worksite.free()
		return
	feature_panel.free()

	var option_selection_panel := PhoneWorksiteOptionSelectionPanelScene.instantiate() as VBoxContainer
	if option_selection_panel == null:
		_fail("Reusable Phone Worksite option-selection scene did not instantiate as a VBoxContainer.")
		worksite.free()
		return
	for template_path in ["Header", "Header/BackButton", "Header/Title", "Options"]:
		if option_selection_panel.get_node_or_null(template_path) == null:
			_fail("Reusable Phone Worksite option-selection scene is missing: " + template_path)
			option_selection_panel.free()
			worksite.free()
			return
	option_selection_panel.free()

	for required_path in [
		"WorksiteRoot/WorksiteBackdrop",
		"WorksiteRoot/WorksiteMainContent/PhonePreviewRegion",
		"WorksiteRoot/WorksiteBackButton",
		"WorksiteRoot/WorksiteProgress/ProgressNumber",
		"WorksiteRoot/WorksiteProgress/WizardProgressBar",
		"WorksiteRoot/WizardBackIconButton",
		"WorksiteRoot/NextStepIconButton",
		"WorksiteRoot/WorksiteMainContent/PhonePreviewRegion/SpecificationReadoutScroll/ProgressiveSpecificationReadout/SpecificationReadoutLeftColumn",
		"WorksiteRoot/WorksiteMainContent/PhonePreviewRegion/SpecificationReadoutScroll/ProgressiveSpecificationReadout/SpecificationReadoutRightColumn",
		"WorksiteRoot/WorksiteMainContent/PhoneCreationRightPanel/PhoneTypeSelectionScroll/PhoneTypeSelectionRegion/PhoneTypeSelectionStack/WorksiteFeatureBuilderHost",
		"WorksiteRoot/WorksiteMainContent/PhoneCreationRightPanel/PhoneTypeSelectionScroll/PhoneTypeSelectionRegion/PhoneTypeSelectionStack/PhoneTypeStepContent/PhoneTypeLevelControlsCenter/PhoneTypeLevelControls/DecreasePhoneTypeButton",
		"WorksiteRoot/WorksiteMainContent/PhoneCreationRightPanel/PhoneTypeSelectionScroll/PhoneTypeSelectionRegion/PhoneTypeSelectionStack/PhoneTypeStepContent/PhoneTypeLevelControlsCenter/PhoneTypeLevelControls/PhoneTypeValueLabel",
		"WorksiteRoot/WorksiteMainContent/PhoneCreationRightPanel/PhoneTypeSelectionScroll/PhoneTypeSelectionRegion/PhoneTypeSelectionStack/PhoneTypeStepContent/PhoneTypeLevelControlsCenter/PhoneTypeLevelControls/IncreasePhoneTypeButton",
		"WorksiteRoot/WorksiteMainContent/PhoneCreationRightPanel/TechnologyLevelSafeArea/TechnologyLevelPanel/TechnologyLevelRow/TechnologyLevelValue",
	]:
		if interface_layer.get_node_or_null(required_path) == null:
			_fail("Phone Creation Worksite scene shell is missing: " + required_path)
			worksite.free()
			return

	worksite.process_mode = Node.PROCESS_MODE_INHERIT
	worksite.show()
	interface_layer.show()
	await process_frame
	if not interface_layer.visible or not worksite.visible:
		_fail("Phone Creation Worksite interface did not reveal after startup preparation.")
		worksite.free()
		return

	worksite.queue_free()
	await process_frame
	print("PHONE_WORKSITE_STARTUP_VISIBILITY_SMOKE_TEST: PASS")
	quit()


func _fail(message: String) -> void:
	push_error(message)
	print("PHONE_WORKSITE_STARTUP_VISIBILITY_SMOKE_TEST: FAIL: " + message)
	quit(1)
