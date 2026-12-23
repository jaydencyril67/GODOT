extends Control

signal back_requested
signal section_changed(section_name: String, section_index: int)

const SECTIONS: Array[String] = ["FENCE", "GATE", "FLOOR"]

@onready var _back_button: Button = $ContentMargin/PageLayout/HeaderRow/BackToWorld
@onready var _section_header: Label = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotControlsRegion/PlotSectionHeaderRow/PlotSectionHeading
@onready var _section_counter: Label = $ContentMargin/PageLayout/PlotWorksiteWorkspace/PlotControlsRegion/PlotSectionHeaderRow/PlotSectionCounter
@onready var _previous_button: Button = $ContentMargin/PageLayout/WorksiteFooter/PreviousSectionButton
@onready var _next_button: Button = $ContentMargin/PageLayout/WorksiteFooter/NextSectionButton

var current_section_index := 0


func _ready() -> void:
	set_meta("standard_worksite_shell", true)
	set_meta("worksite_domain", "plot")
	set_meta("worksite_layout", "phone_creation_split_preview_controls")
	set_meta("worksite_sections", SECTIONS.duplicate())

	_back_button.pressed.connect(_on_back_pressed)
	_previous_button.pressed.connect(_on_previous_section_pressed)
	_next_button.pressed.connect(_on_next_section_pressed)
	_previous_button.set_meta("worksite_navigation_role", "previous_section")
	_next_button.set_meta("worksite_navigation_role", "next_section")

	_refresh_section_state()


func get_current_section_name() -> String:
	return SECTIONS[current_section_index]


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


func _on_previous_section_pressed() -> void:
	set_section_index(current_section_index - 1)


func _on_next_section_pressed() -> void:
	set_section_index(current_section_index + 1)


func _on_back_pressed() -> void:
	back_requested.emit()
