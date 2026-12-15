extends Control

signal back_requested
signal hire_requested(candidate_id: String)
signal dismiss_requested(employee_id: String)
signal startup_progress(message: String, progress: float)

@export_enum("market", "management") var mode := "market"

const DEPARTMENTS := ["Development", "Marketing", "Research"]
const CANDIDATE_CARD_SCENE := "res://scenes/staff_candidate_card.tscn"
const EMPLOYEE_CARD_SCENE := "res://scenes/staff_employee_card.tscn"

@onready var screen_title: Label = $StaffPage/StaffHeader/StaffHeroRow/StaffHeading/StaffScreenTitle
@onready var balance_label: Label = $StaffPage/StaffHeader/StaffHeroRow/StaffHeading/StaffCompanyBalance
@onready var back_button: Button = $StaffPage/StaffHeader/StaffHeroRow/StaffBackButton
@onready var department_selector: HBoxContainer = $StaffPage/StaffContent/StaffDepartmentSelector
@onready var section_title: Label = $StaffPage/StaffContent/StaffSectionTitle
@onready var cards_row: HBoxContainer = $StaffPage/StaffContent/StaffCardsScroll/StaffCardsRow

var candidates: Array = []
var employees: Array = []
var capacity := -1
var company_name := "YOUR COMPANY"
var company_balance := 0.0
var department_view := "Marketing"
var horizontal_tween: Tween


func _ready() -> void:
	_connect_department_buttons()
	back_button.pressed.connect(func(): back_requested.emit())
	_refresh_header()
	_populate_department()


func open(screen_mode: String, candidate_data: Array, employee_data: Array, staff_capacity: int, business_name: String, balance: float) -> void:
	mode = "market" if screen_mode == "market" else "management"
	candidates = candidate_data.duplicate(true)
	employees = employee_data.duplicate(true)
	capacity = staff_capacity
	company_name = business_name
	company_balance = balance
	_refresh_header()
	_populate_department()


func open_batched(screen_mode: String, candidate_data: Array, employee_data: Array, staff_capacity: int, business_name: String, balance: float) -> bool:
	await get_tree().process_frame
	startup_progress.emit("Preparing " + ("Staff Market" if screen_mode == "market" else "Staff Management"), 20.0)
	open(screen_mode, candidate_data, employee_data, staff_capacity, business_name, balance)
	startup_progress.emit("Preparing staff data", 100.0)
	return true


func refresh_data(screen_mode: String, candidate_data: Array, employee_data: Array, staff_capacity: int, business_name: String, balance: float) -> bool:
	var changed := mode != screen_mode or candidates != candidate_data or employees != employee_data or capacity != staff_capacity
	var header_changed := company_name != business_name or not is_equal_approx(company_balance, balance)
	mode = "market" if screen_mode == "market" else "management"
	candidates = candidate_data.duplicate(true)
	employees = employee_data.duplicate(true)
	capacity = staff_capacity
	company_name = business_name
	company_balance = balance
	_refresh_header()
	if changed:
		_populate_department()
	return changed or header_changed


func refresh_data_batched(screen_mode: String, candidate_data: Array, employee_data: Array, staff_capacity: int, business_name: String, balance: float) -> bool:
	await get_tree().process_frame
	return refresh_data(screen_mode, candidate_data, employee_data, staff_capacity, business_name, balance)


func update_balance(amount: float) -> void:
	company_balance = amount
	_refresh_header()


func _refresh_header() -> void:
	if not is_node_ready():
		return
	screen_title.text = "STAFF MARKET" if mode == "market" else "MY STAFF"
	balance_label.text = company_name.to_upper() + "  /  AVAILABLE BALANCE  " + _money(company_balance)


func _connect_department_buttons() -> void:
	for child in department_selector.get_children():
		if child is Button:
			var department := str(child.get_meta("department", child.text.capitalize()))
			child.pressed.connect(_select_department.bind(department))


func _select_department(department: String) -> void:
	if department not in DEPARTMENTS:
		return
	department_view = department
	_populate_department()


func _populate_department() -> void:
	if not is_node_ready():
		return
	if is_instance_valid(horizontal_tween) and horizontal_tween.is_running():
		horizontal_tween.kill()
	for child in cards_row.get_children():
		cards_row.remove_child(child)
		child.queue_free()
	section_title.text = department_view.to_upper()
	_update_department_buttons()
	var scene_path := CANDIDATE_CARD_SCENE if mode == "market" else EMPLOYEE_CARD_SCENE
	var packed_scene := ResourceLoader.load(scene_path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
	if packed_scene == null:
		push_error("[Staff] Could not load authored card scene: " + scene_path)
		return
	var source: Array = candidates if mode == "market" else employees
	var count := 0
	for record_value in source:
		if not (record_value is Dictionary):
			continue
		var record: Dictionary = record_value
		if str(record.get("department", "")) != department_view:
			continue
		var card := packed_scene.instantiate() as Control
		if not is_instance_valid(card):
			continue
		cards_row.add_child(card)
		if mode == "market":
			var hiring_allowed := capacity != 0 and (capacity < 0 or employees.size() < capacity)
			card.call("configure", record, hiring_allowed)
			card.connect("hire_requested", func(candidate_id: String): hire_requested.emit(candidate_id))
		else:
			card.call("configure", record)
			card.connect("dismiss_requested", func(employee_id: String): dismiss_requested.emit(employee_id))
		card.custom_minimum_size.x = _card_width()
		count += 1
	if count == 0:
		$StaffPage/StaffContent/StaffEmptyState.visible = true
		$StaffPage/StaffContent/StaffEmptyState.text = "NO " + department_view.to_upper() + (" CANDIDATES" if mode == "market" else " STAFF")
	else:
		$StaffPage/StaffContent/StaffEmptyState.visible = false
	startup_progress.emit("Loaded " + department_view + " staff data", 100.0)


func _update_department_buttons() -> void:
	for child in department_selector.get_children():
		if child is Button:
			var department := str(child.get_meta("department", child.text.capitalize()))
			child.button_pressed = department == department_view


func _card_width() -> float:
	var viewport_width := get_viewport().get_visible_rect().size.x
	var page_margins := 36.0 if viewport_width < 900.0 else 84.0
	return maxf(1.0, (viewport_width - page_margins - 30.0) / 3.5)


func _input(event: InputEvent) -> void:
	if not visible or not is_node_ready():
		return
	if event is InputEventScreenDrag and $StaffPage/StaffContent/StaffCardsScroll.get_global_rect().has_point(event.position):
		var scroll := $StaffPage/StaffContent/StaffCardsScroll as ScrollContainer
		scroll.scroll_horizontal = clampi(scroll.scroll_horizontal - roundi(event.relative.x), 0, maxi(0, roundi(scroll.get_h_scroll_bar().max_value - scroll.get_h_scroll_bar().page)))
		get_viewport().set_input_as_handled()


func _money(amount: float) -> String:
	var digits := str(roundi(amount))
	var result := ""
	for index in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			result += ","
		result += digits.substr(index, 1)
	return "$" + result
