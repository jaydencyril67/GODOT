extends Control

signal back_requested
signal hire_requested(candidate_id: String)
signal dismiss_requested(employee_id: String)
signal startup_progress(message: String, progress: float)

const CANDIDATE_CARD_SCENE_PATH := "res://scenes/staff_candidate_card.tscn"
const EMPLOYEE_CARD_SCENE_PATH := "res://scenes/staff_employee_card.tscn"

@export var default_mode := "market"
var mode := "market"
var candidates: Array = []
var employees: Array = []
var capacity := -1
var company_name := "YOUR COMPANY"
var company_balance := 0.0
var department_view := "Marketing"

@onready var screen_title: Label = $OuterMargin/Page/Header/Hero/Heading/StaffScreenTitle
@onready var balance_label: Label = $OuterMargin/Page/Header/Hero/Heading/StaffCompanyBalance
@onready var department_title: Label = $OuterMargin/Page/DepartmentHeading
@onready var card_container: HBoxContainer = $OuterMargin/Page/CardScroll/CardContainer
@onready var back_button: Button = $OuterMargin/Page/Header/Hero/BackButton
@onready var development_button: Button = $OuterMargin/Page/DepartmentTabs/DevelopmentButton
@onready var marketing_button: Button = $OuterMargin/Page/DepartmentTabs/MarketingButton
@onready var research_button: Button = $OuterMargin/Page/DepartmentTabs/ResearchButton
@onready var empty_state: Label = $OuterMargin/Page/EmptyState

func _ready() -> void:
	mode = default_mode
	back_button.pressed.connect(func(): back_requested.emit())
	development_button.pressed.connect(_select_development)
	marketing_button.pressed.connect(_select_marketing)
	research_button.pressed.connect(_select_research)
	_apply_typography()
	_refresh_header()
	_update_department_tabs()
	_render_department()

func open(screen_mode: String, candidate_data: Array, employee_data: Array, staff_capacity: int, business_name: String, balance: float) -> void:
	mode = screen_mode
	candidates = candidate_data.duplicate(true)
	employees = employee_data.duplicate(true)
	capacity = staff_capacity
	company_name = business_name
	company_balance = balance
	_refresh_header()
	_render_department()

func open_batched(screen_mode: String, candidate_data: Array, employee_data: Array, staff_capacity: int, business_name: String, balance: float) -> bool:
	startup_progress.emit("Preparing authored Staff screen", 20.0)
	open(screen_mode, candidate_data, employee_data, staff_capacity, business_name, balance)
	await get_tree().process_frame
	startup_progress.emit("Loading Staff records", 100.0)
	return true

func refresh_data(screen_mode: String, candidate_data: Array, employee_data: Array, staff_capacity: int, business_name: String, balance: float) -> bool:
	var changed := mode != screen_mode or candidates != candidate_data or employees != employee_data or capacity != staff_capacity
	var header_changed := company_name != business_name or not is_equal_approx(company_balance, balance)
	mode = screen_mode
	candidates = candidate_data.duplicate(true)
	employees = employee_data.duplicate(true)
	capacity = staff_capacity
	company_name = business_name
	company_balance = balance
	_refresh_header()
	if changed:
		_render_department()
	return changed or header_changed

func refresh_data_batched(screen_mode: String, candidate_data: Array, employee_data: Array, staff_capacity: int, business_name: String, balance: float) -> bool:
	await get_tree().process_frame
	return refresh_data(screen_mode, candidate_data, employee_data, staff_capacity, business_name, balance)

func update_balance(amount: float) -> void:
	company_balance = amount
	_refresh_header()

func _refresh_header() -> void:
	screen_title.text = "STAFF MARKET" if mode == "market" else "MY STAFF"
	balance_label.text = company_name.to_upper() + "  /  AVAILABLE BALANCE  " + _money(company_balance)

func _select_development() -> void:
	_select_department("Development")

func _select_marketing() -> void:
	_select_department("Marketing")

func _select_research() -> void:
	_select_department("Research")

func _select_department(department: String) -> void:
	if department_view == department:
		return
	department_view = department
	_update_department_tabs()
	_render_department()

func _update_department_tabs() -> void:
	_style_tab(development_button, department_view == "Development")
	_style_tab(marketing_button, department_view == "Marketing")
	_style_tab(research_button, department_view == "Research")

func _style_tab(button: Button, selected: bool) -> void:
	button.modulate = Color.WHITE if selected else Color(0.72, 0.72, 0.72, 0.78)
	button.button_pressed = selected

func _render_department() -> void:
	for child in card_container.get_children():
		card_container.remove_child(child)
		child.queue_free()
	department_title.text = department_view.to_upper()
	var compact := get_viewport_rect().size.x < 900.0
	var card_width := _card_width(compact)
	var visible_count := 0
	if mode == "market":
		var candidate_card_scene := ResourceLoader.load(CANDIDATE_CARD_SCENE_PATH, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
		if candidate_card_scene == null:
			push_error("[Staff] Candidate card scene could not be loaded: " + CANDIDATE_CARD_SCENE_PATH)
			return
		for candidate_value in candidates:
			if not (candidate_value is Dictionary):
				continue
			var candidate: Dictionary = candidate_value
			if str(candidate.get("department", "")) != department_view:
				continue
			var card := candidate_card_scene.instantiate() as Control
			if card == null:
				continue
			card.custom_minimum_size.x = card_width
			card_container.add_child(card)
			card.call("configure", candidate, capacity != 0 and (capacity < 0 or employees.size() < capacity))
			card.connect("hire_requested", Callable(self, "_on_candidate_hire_requested"))
			visible_count += 1
	else:
		var employee_card_scene := ResourceLoader.load(EMPLOYEE_CARD_SCENE_PATH, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
		if employee_card_scene == null:
			push_error("[Staff] Employee card scene could not be loaded: " + EMPLOYEE_CARD_SCENE_PATH)
			return
		for employee_value in employees:
			if not (employee_value is Dictionary):
				continue
			var employee: Dictionary = employee_value
			if str(employee.get("department", "")) != department_view:
				continue
			var card := employee_card_scene.instantiate() as Control
			if card == null:
				continue
			card.custom_minimum_size.x = card_width
			card_container.add_child(card)
			card.call("configure", employee)
			card.connect("dismiss_requested", Callable(self, "_on_employee_dismiss_requested"))
			visible_count += 1
	empty_state.visible = visible_count == 0
	empty_state.text = "NO " + department_view.to_upper() + (" CANDIDATES" if mode == "market" else " STAFF")
	startup_progress.emit("Loaded " + department_view + " staff data", 100.0)

func _input(event: InputEvent) -> void:
	if not visible or not is_node_ready():
		return
	var scroll := $OuterMargin/Page/CardScroll as ScrollContainer
	if event is InputEventScreenDrag and scroll.get_global_rect().has_point(event.position):
		var max_scroll := maxi(0, roundi(scroll.get_h_scroll_bar().max_value - scroll.get_h_scroll_bar().page))
		scroll.scroll_horizontal = clampi(scroll.scroll_horizontal - roundi(event.relative.x), 0, max_scroll)
		get_viewport().set_input_as_handled()

func _on_candidate_hire_requested(candidate_id: String) -> void:
	hire_requested.emit(candidate_id)

func _on_employee_dismiss_requested(employee_id: String) -> void:
	dismiss_requested.emit(employee_id)

func _card_width(compact: bool) -> float:
	var viewport_width := get_viewport_rect().size.x
	var page_margins := 36.0 if compact else 84.0
	return maxf(190.0, (viewport_width - page_margins - 30.0) / 3.5)

func _apply_typography() -> void:
	var font := FontVariation.new()
	font.base_font = load("res://assets/fonts/STIXTwoText[wght].ttf")
	font.variation_embolden = 0.7
	for control in find_children("*", "Control", true, false):
		if control is Label or control is Button:
			control.add_theme_font_override("font", font)

func _money(amount: float) -> String:
	var digits := str(roundi(amount))
	var result := ""
	for index in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			result += ","
		result += digits.substr(index, 1)
	return "$" + result
