extends Control

signal back_requested
signal section_changed(section_name: String, section_index: int)
signal floor_surface_changed(surface_name: String, surface_index: int)
signal floor_surface_selected(surface_name: String, surface_index: int)
signal gate_type_changed(gate_name: String, gate_index: int)
signal gate_type_selected(gate_name: String, gate_index: int)
signal fence_type_changed(fence_name: String, fence_index: int)
signal fence_type_selected(fence_name: String, fence_index: int)

const SECTIONS: Array[String] = ["FENCE", "GATE", "FLOOR"]
const FLOOR_SURFACES: Array[String] = ["GRASS", "CONCRETE", "INTERLOCK"]
const GATE_TYPES: Array[String] = ["Wood", "Standard", "Premium", "Elite"]
const FENCE_TYPES: Array[String] = ["Wood", "Bricks", "Metal", "Glass"]
const IMPLEMENTED_GATE_TYPES: Array[String] = ["Wood", "Standard", "Premium", "Elite"]
const MAX_SELECTABLE_FENCE_INDEX := 3

@onready var _back_button: Button = $ContentMargin/PageLayout/HeaderRow/BackToWorld
@onready var _component_preview: Control = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotPreviewRegion/PlotPreviewRenderer
@onready var _section_header: Label = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotControlsRegion/PlotSectionHeaderRow/PlotSectionHeading
@onready var _section_counter: Label = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotControlsRegion/PlotSectionHeaderRow/PlotSectionCounter
@onready var _floor_surface_selector: HBoxContainer = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotControlsRegion/PlotSectionContentHost/FloorSurfaceSelector
@onready var _floor_surface_previous_button: Button = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotControlsRegion/PlotSectionContentHost/FloorSurfaceSelector/PreviousFloorSurfaceButton
@onready var _floor_surface_heading: Label = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotControlsRegion/PlotSectionContentHost/FloorSurfaceSelector/FloorSurfaceHeading
@onready var _floor_surface_next_button: Button = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotControlsRegion/PlotSectionContentHost/FloorSurfaceSelector/NextFloorSurfaceButton
@onready var _floor_surface_select_button: Button = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotControlsRegion/PlotSectionContentHost/SelectFloorSurfaceButton
@onready var _gate_type_selector: HBoxContainer = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotControlsRegion/PlotSectionContentHost/GateTypeSelector
@onready var _gate_type_previous_button: Button = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotControlsRegion/PlotSectionContentHost/GateTypeSelector/PreviousGateTypeButton
@onready var _gate_type_heading: Label = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotControlsRegion/PlotSectionContentHost/GateTypeSelector/GateTypeHeading
@onready var _gate_type_next_button: Button = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotControlsRegion/PlotSectionContentHost/GateTypeSelector/NextGateTypeButton
@onready var _gate_type_select_button: Button = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotControlsRegion/PlotSectionContentHost/SelectGateTypeButton
@onready var _fence_type_selector: HBoxContainer = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotControlsRegion/PlotSectionContentHost/FenceTypeSelector
@onready var _fence_type_previous_button: Button = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotControlsRegion/PlotSectionContentHost/FenceTypeSelector/PreviousFenceTypeButton
@onready var _fence_type_heading: Label = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotControlsRegion/PlotSectionContentHost/FenceTypeSelector/FenceTypeHeading
@onready var _fence_type_next_button: Button = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotControlsRegion/PlotSectionContentHost/FenceTypeSelector/NextFenceTypeButton
@onready var _fence_type_select_button: Button = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotControlsRegion/PlotSectionContentHost/SelectFenceTypeButton
@onready var _previous_button: Button = $ContentMargin/PageLayout/WorksiteFooter/PreviousSectionButton
@onready var _next_button: Button = $ContentMargin/PageLayout/WorksiteFooter/NextSectionButton

var current_section_index := 0
var current_floor_surface_index := 0
var current_gate_type_index := 0
var current_fence_type_index := 0


func _ready() -> void:
	set_meta("standard_worksite_shell", true)
	set_meta("worksite_domain", "plot")
	set_meta("worksite_layout", "phone_creation_split_preview_controls")
	set_meta("worksite_sections", SECTIONS.duplicate())
	set_meta("worksite_floor_surfaces", FLOOR_SURFACES.duplicate())
	set_meta("worksite_gate_types", GATE_TYPES.duplicate())
	set_meta("implemented_gate_types", IMPLEMENTED_GATE_TYPES.duplicate())
	set_meta("worksite_fence_types", FENCE_TYPES.duplicate())

	_back_button.pressed.connect(_on_back_pressed)
	_previous_button.pressed.connect(_on_previous_section_pressed)
	_next_button.pressed.connect(_on_next_section_pressed)
	_floor_surface_previous_button.pressed.connect(_on_previous_floor_surface_pressed)
	_floor_surface_next_button.pressed.connect(_on_next_floor_surface_pressed)
	_floor_surface_select_button.pressed.connect(_on_floor_surface_select_pressed)
	_gate_type_previous_button.pressed.connect(_on_previous_gate_type_pressed)
	_gate_type_next_button.pressed.connect(_on_next_gate_type_pressed)
	_gate_type_select_button.pressed.connect(_on_gate_type_select_pressed)
	_fence_type_previous_button.pressed.connect(_on_previous_fence_type_pressed)
	_fence_type_next_button.pressed.connect(_on_next_fence_type_pressed)
	_fence_type_select_button.pressed.connect(_on_fence_type_select_pressed)
	_previous_button.set_meta("worksite_navigation_role", "previous_section")
	_next_button.set_meta("worksite_navigation_role", "next_section")

	_refresh_floor_surface_state()
	_refresh_gate_type_state()
	_refresh_fence_type_state()
	_refresh_section_state()


func get_current_section_name() -> String:
	return SECTIONS[current_section_index]


func get_current_floor_surface_name() -> String:
	return FLOOR_SURFACES[current_floor_surface_index]


func set_floor_surface_index(next_index: int) -> void:
	var safe_index := clampi(next_index, 0, FLOOR_SURFACES.size() - 1)
	if safe_index == current_floor_surface_index:
		return
	current_floor_surface_index = safe_index
	_refresh_floor_surface_state()
	floor_surface_changed.emit(get_current_floor_surface_name(), current_floor_surface_index)


func get_current_gate_type_name() -> String:
	return GATE_TYPES[current_gate_type_index]


func get_current_fence_type_name() -> String:
	return FENCE_TYPES[current_fence_type_index]


func set_gate_type_index(next_index: int) -> void:
	var safe_index := clampi(next_index, 0, GATE_TYPES.size() - 1)
	if safe_index == current_gate_type_index:
		return
	current_gate_type_index = safe_index
	_refresh_gate_type_state()
	gate_type_changed.emit(get_current_gate_type_name(), current_gate_type_index)


func set_fence_type_index(next_index: int) -> void:
	var safe_index := clampi(next_index, 0, FENCE_TYPES.size() - 1)
	if safe_index == current_fence_type_index:
		return
	current_fence_type_index = safe_index
	_refresh_fence_type_state()
	fence_type_changed.emit(get_current_fence_type_name(), current_fence_type_index)


func set_section_index(next_index: int) -> void:
	var safe_index := clampi(next_index, 0, SECTIONS.size() - 1)
	if safe_index == current_section_index:
		return
	current_section_index = safe_index
	_refresh_section_state()
	section_changed.emit(get_current_section_name(), current_section_index)


func _refresh_section_state() -> void:
	_section_header.text = SECTIONS[current_section_index]
	_section_counter.text = "%02d  /  %02d" % [current_section_index + 1, SECTIONS.size()]
	_previous_button.disabled = current_section_index == 0
	_next_button.disabled = current_section_index == SECTIONS.size() - 1
	_previous_button.modulate = Color(0.62, 0.62, 0.62, 0.60) if _previous_button.disabled else Color.WHITE
	_next_button.modulate = Color(0.62, 0.62, 0.62, 0.60) if _next_button.disabled else Color.WHITE
	set_meta("active_section", get_current_section_name())
	set_meta("active_section_index", current_section_index)
	_refresh_preview()
	_floor_surface_selector.visible = current_section_index == SECTIONS.find("FLOOR")
	_floor_surface_select_button.visible = current_section_index == SECTIONS.find("FLOOR")
	_gate_type_selector.visible = current_section_index == SECTIONS.find("GATE")
	_gate_type_select_button.visible = current_section_index == SECTIONS.find("GATE")
	_fence_type_selector.visible = current_section_index == SECTIONS.find("FENCE")
	_fence_type_select_button.visible = current_section_index == SECTIONS.find("FENCE")


func _refresh_floor_surface_state() -> void:
	_floor_surface_heading.text = get_current_floor_surface_name()
	_floor_surface_previous_button.disabled = current_floor_surface_index == 0
	_floor_surface_next_button.disabled = current_floor_surface_index == FLOOR_SURFACES.size() - 1
	_floor_surface_previous_button.modulate = Color(0.62, 0.62, 0.62, 0.60) if _floor_surface_previous_button.disabled else Color.WHITE
	_floor_surface_next_button.modulate = Color(0.62, 0.62, 0.62, 0.60) if _floor_surface_next_button.disabled else Color.WHITE
	set_meta("active_floor_surface", get_current_floor_surface_name())
	set_meta("active_floor_surface_index", current_floor_surface_index)
	_refresh_preview()


func _refresh_gate_type_state() -> void:
	_gate_type_heading.text = get_current_gate_type_name()
	_gate_type_previous_button.disabled = current_gate_type_index == 0
	_gate_type_next_button.disabled = current_gate_type_index == GATE_TYPES.size() - 1
	_gate_type_previous_button.modulate = Color(0.62, 0.62, 0.62, 0.60) if _gate_type_previous_button.disabled else Color.WHITE
	_gate_type_next_button.modulate = Color(0.62, 0.62, 0.62, 0.60) if _gate_type_next_button.disabled else Color.WHITE
	var active_gate_type_name := get_current_gate_type_name()
	var can_select_gate := IMPLEMENTED_GATE_TYPES.has(active_gate_type_name)
	set_meta("active_gate_type", active_gate_type_name)
	set_meta("active_gate_type_index", current_gate_type_index)
	_gate_type_select_button.disabled = not can_select_gate
	_gate_type_select_button.tooltip_text = "Select this gate for one plot." if can_select_gate else "This gate type will be available in a later stage."
	set_meta("active_gate_selection_available", can_select_gate)
	_refresh_preview()


func _refresh_fence_type_state() -> void:
	_fence_type_heading.text = get_current_fence_type_name()
	_fence_type_previous_button.disabled = current_fence_type_index == 0
	_fence_type_next_button.disabled = current_fence_type_index == FENCE_TYPES.size() - 1
	_fence_type_previous_button.modulate = Color(0.62, 0.62, 0.62, 0.60) if _fence_type_previous_button.disabled else Color.WHITE
	_fence_type_next_button.modulate = Color(0.62, 0.62, 0.62, 0.60) if _fence_type_next_button.disabled else Color.WHITE
	set_meta("active_fence_type", get_current_fence_type_name())
	set_meta("active_fence_type_index", current_fence_type_index)
	_fence_type_select_button.disabled = current_fence_type_index > MAX_SELECTABLE_FENCE_INDEX
	_fence_type_select_button.tooltip_text = "Select this fence for one plot." if current_fence_type_index <= MAX_SELECTABLE_FENCE_INDEX else "This fence type will be available in a later stage."
	set_meta("active_fence_selection_available", current_fence_type_index <= MAX_SELECTABLE_FENCE_INDEX)
	_refresh_preview()


func _refresh_preview() -> void:
	if not is_instance_valid(_component_preview):
		return
	var section_name := get_current_section_name()
	var component_name := ""
	match section_name:
		"FENCE":
			component_name = get_current_fence_type_name()
		"GATE":
			component_name = get_current_gate_type_name()
		"FLOOR":
			component_name = get_current_floor_surface_name()
	_component_preview.call(
		"show_component_preview",
		section_name,
		component_name,
		get_current_floor_surface_name()
	)
	set_meta("preview_section", section_name)
	set_meta("preview_component", component_name)
	set_meta("preview_floor_surface", get_current_floor_surface_name())
	set_meta("preview_scene_path", str(_component_preview.get_meta("preview_scene_path", "")))


func _on_previous_gate_type_pressed() -> void:
	set_gate_type_index(current_gate_type_index - 1)


func _on_next_gate_type_pressed() -> void:
	set_gate_type_index(current_gate_type_index + 1)


func _on_gate_type_select_pressed() -> void:
	if not IMPLEMENTED_GATE_TYPES.has(get_current_gate_type_name()):
		return
	gate_type_selected.emit(get_current_gate_type_name(), current_gate_type_index)


func _on_previous_fence_type_pressed() -> void:
	set_fence_type_index(current_fence_type_index - 1)


func _on_next_fence_type_pressed() -> void:
	set_fence_type_index(current_fence_type_index + 1)


func _on_fence_type_select_pressed() -> void:
	if current_fence_type_index > MAX_SELECTABLE_FENCE_INDEX:
		return
	fence_type_selected.emit(get_current_fence_type_name(), current_fence_type_index)


func _on_previous_floor_surface_pressed() -> void:
	set_floor_surface_index(current_floor_surface_index - 1)


func _on_next_floor_surface_pressed() -> void:
	set_floor_surface_index(current_floor_surface_index + 1)


func _on_floor_surface_select_pressed() -> void:
	floor_surface_selected.emit(get_current_floor_surface_name(), current_floor_surface_index)


func _on_previous_section_pressed() -> void:
	set_section_index(current_section_index - 1)


func _on_next_section_pressed() -> void:
	set_section_index(current_section_index + 1)


func _on_back_pressed() -> void:
	back_requested.emit()
