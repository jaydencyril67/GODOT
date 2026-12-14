extends Control

signal back_requested
signal hire_requested(candidate_id: String)
signal dismiss_requested(employee_id: String)
signal startup_progress(message: String, progress: float)

@export_storage var _defer_staff_body_build := false

const DEPARTMENTS := ["Development", "Marketing", "Research"]
const BG := Color("#111315")
const PANEL := Color(0.065, 0.070, 0.073, 0.94)
const BORDER := Color(0.58, 0.46, 0.29, 0.72)
const WHITE := Color("#EEE9DF")
const MUTED := Color("#AAA49A")

@export_storage var mode := "office"
@export_storage var candidates: Array = []
@export_storage var employees: Array = []
@export_storage var capacity := 0
@export_storage var company_name := "YOUR COMPANY"
@export_storage var company_balance := 0.0
@export_storage var content: VBoxContainer
@export_storage var company_balance_label: Label
var staff_horizontal_tween: Tween
@export_storage var department_view := "Marketing"
@export_storage var staff_horizontal_rows: Array[ScrollContainer] = []
@export_storage var staff_active_horizontal_scroll: ScrollContainer
@export_storage var staff_touch_index := -1
@export_storage var staff_touch_start := Vector2.ZERO
@export_storage var staff_touch_dragging := false
@export_storage var staff_touch_axis := ""
@export_storage var staff_touch_velocity := Vector2.ZERO


@export_storage var persistent_cache_snapshot := false

func open(screen_mode: String, candidate_data: Array, employee_data: Array, staff_capacity: int, business_name: String, balance: float) -> void:
	mode = screen_mode
	candidates = candidate_data.duplicate(true)
	employees = employee_data.duplicate(true)
	capacity = staff_capacity
	company_name = business_name
	company_balance = balance
	_build()


func open_batched(screen_mode: String, candidate_data: Array, employee_data: Array, staff_capacity: int, business_name: String, balance: float) -> bool:
	mode = screen_mode
	candidates = candidate_data.duplicate(true)
	employees = employee_data.duplicate(true)
	capacity = staff_capacity
	company_name = business_name
	company_balance = balance
	_defer_staff_body_build = true
	_build()
	_defer_staff_body_build = false
	startup_progress.emit("Building staff screen layout", 15.0)
	await get_tree().process_frame
	if mode == "market":
		await _build_market_batched()
	else:
		await _build_management_batched()
	startup_progress.emit("Building staff screen layout", 100.0)
	return true

func refresh_data(
	screen_mode: String,
	candidate_data: Array,
	employee_data: Array,
	staff_capacity: int,
	business_name: String,
	balance: float
) -> bool:
	var row_changed := _staff_row_data_changed(screen_mode, candidate_data, employee_data, staff_capacity)
	var header_changed := company_name != business_name or not is_equal_approx(company_balance, balance)
	mode = screen_mode
	candidates = candidate_data.duplicate(true)
	employees = employee_data.duplicate(true)
	capacity = staff_capacity
	company_name = business_name
	company_balance = balance
	_refresh_staff_header()
	if row_changed:
		_rebuild_department_body()
	return row_changed or header_changed


func refresh_data_batched(
	screen_mode: String,
	candidate_data: Array,
	employee_data: Array,
	staff_capacity: int,
	business_name: String,
	balance: float
) -> bool:
	var row_changed := _staff_row_data_changed(screen_mode, candidate_data, employee_data, staff_capacity)
	var header_changed := company_name != business_name or not is_equal_approx(company_balance, balance)
	mode = screen_mode
	candidates = candidate_data.duplicate(true)
	employees = employee_data.duplicate(true)
	capacity = staff_capacity
	company_name = business_name
	company_balance = balance
	_refresh_staff_header()
	if row_changed:
		_clear_department_body()
		if mode == "market":
			await _build_market_batched()
		else:
			await _build_management_batched()
	return row_changed or header_changed


func _staff_row_data_changed(
	screen_mode: String,
	candidate_data: Array,
	employee_data: Array,
	staff_capacity: int
) -> bool:
	if screen_mode != mode or staff_capacity != capacity:
		return true
	if screen_mode == "market":
		return candidate_data != candidates or employee_data.size() != employees.size()
	return employee_data != employees


func _refresh_staff_header() -> void:
	if not is_instance_valid(company_balance_label):
		company_balance_label = find_child("StaffCompanyBalance", true, false) as Label
	if not is_instance_valid(company_balance_label):
		for label_value in find_children("*", "Label", true, false):
			var candidate := label_value as Label
			if is_instance_valid(candidate) and candidate.text.contains("AVAILABLE BALANCE"):
				company_balance_label = candidate
				break
	if is_instance_valid(company_balance_label):
		company_balance_label.text = company_name.to_upper() + "  /  AVAILABLE BALANCE  " + _money(company_balance)
	var title := find_child("StaffScreenTitle", true, false) as Label
	if is_instance_valid(title):
		title.text = "STAFF MARKET" if mode == "market" else "MY STAFF"

func _clear_department_body() -> void:
	if not is_instance_valid(content):
		content = find_child("StaffDataContent", true, false) as VBoxContainer
	if not is_instance_valid(content):
		return
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	staff_horizontal_rows.clear()
	staff_active_horizontal_scroll = null
	staff_touch_index = -1
	staff_touch_dragging = false
	staff_touch_axis = ""
	staff_touch_velocity = Vector2.ZERO


func _rebuild_department_body() -> void:
	if not is_instance_valid(content):
		content = find_child("StaffDataContent", true, false) as VBoxContainer
	if not is_instance_valid(content):
		_build()
		return
	_clear_department_body()
	if mode == "market":
		_build_market()
	else:
		_build_management()



func update_balance(amount: float) -> void:
	company_balance = amount
	_refresh_staff_header()

func _apply_staff_typography(control: Control, font_size: int) -> void:
	# Use the same STIX variable font and stronger weight as the other updated pages.
	var stix_font := FontVariation.new()
	stix_font.base_font = load("res://assets/fonts/STIXTwoText[wght].ttf")
	stix_font.variation_embolden = 0.7
	control.add_theme_font_override("font", stix_font)
	control.add_theme_font_size_override("font_size", font_size)


func _build() -> void:
	if is_instance_valid(staff_horizontal_tween) and staff_horizontal_tween.is_running():
		staff_horizontal_tween.kill()
	staff_horizontal_rows.clear()
	staff_active_horizontal_scroll = null
	staff_touch_index = -1
	staff_touch_dragging = false
	staff_touch_axis = ""
	staff_touch_velocity = Vector2.ZERO
	for child in get_children():
		child.hide()
		child.queue_free()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var viewport_size := get_viewport().get_visible_rect().size
	var compact := viewport_size.x < 900.0

	var background := ColorRect.new()
	background.name = "DigitalWorld_Obsidian_Background"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = Color("#111315")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.008, 0.008, 0.008, 0.62)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var outer := MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("margin_left", 18 if compact else 42)
	outer.add_theme_constant_override("margin_right", 18 if compact else 42)
	outer.add_theme_constant_override("margin_top", 18 if compact else 28)
	outer.add_theme_constant_override("margin_bottom", 24)
	add_child(outer)

	var page := VBoxContainer.new()
	page.name = "StaffSceneContent"
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 15 if compact else 18)
	outer.add_child(page)

	var header := VBoxContainer.new()
	header.add_theme_constant_override("separation", 5)
	page.add_child(header)
	header.add_child(_label("DIGITALWORLD  /  STAFF", 11 if compact else 13, Color("#D2A15C")))

	var hero_row := HBoxContainer.new()
	hero_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_row.add_theme_constant_override("separation", 12)
	header.add_child(hero_row)
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_row.add_child(heading)
	var title_text := "STAFF MARKET" if mode == "market" else "MY STAFF"
	var title := _label(title_text, 27 if compact else 36, WHITE)
	title.name = "StaffScreenTitle"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	company_balance_label = _label(company_name.to_upper() + "  /  AVAILABLE BALANCE  " + _money(company_balance), 11 if compact else 12, Color("#CEC7BB"))
	company_balance_label.name = "StaffCompanyBalance"
	heading.add_child(company_balance_label)
	var back_button := Button.new()
	back_button.text = "BACK"
	back_button.custom_minimum_size = Vector2(104 if compact else 120, 46 if compact else 50)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	back_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_apply_staff_typography(back_button, 15 if compact else 16)
	_style_create_glass_button(back_button)
	back_button.pressed.connect(func(): back_requested.emit())
	hero_row.add_child(back_button)

	# Department selector switches between single horizontal rows. The page
	# itself never scrolls vertically.
	content = VBoxContainer.new()
	content.name = "StaffDataContent"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	page.add_child(content)

	# Dedicated screens: no navigation switcher between market and management.
	if _defer_staff_body_build:
		return
	if mode == "market":
		_build_market()
	else:
		_build_management()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	var viewport := get_viewport()

	if event is InputEventScreenTouch:
		if event.pressed:
			if get_global_rect().has_point(event.position):
				staff_touch_index = event.index
				staff_touch_start = event.position
				staff_touch_dragging = false
				staff_touch_axis = ""
				staff_touch_velocity = Vector2.ZERO
				staff_active_horizontal_scroll = _staff_horizontal_scroll_at(event.position)
		else:
			if event.index == staff_touch_index:
				if staff_touch_dragging and staff_touch_axis == "horizontal" and is_instance_valid(staff_active_horizontal_scroll):
					var horizontal_target := clampi(roundi(float(staff_active_horizontal_scroll.scroll_horizontal) - staff_touch_velocity.x * 0.10), 0, _staff_horizontal_max_scroll(staff_active_horizontal_scroll))
					_animate_staff_horizontal_scroll(staff_active_horizontal_scroll, horizontal_target, 0.24)
					viewport.set_input_as_handled()
				staff_touch_index = -1
				staff_touch_dragging = false
				staff_touch_axis = ""
				staff_touch_velocity = Vector2.ZERO
				staff_active_horizontal_scroll = null

	elif event is InputEventScreenDrag and event.index == staff_touch_index:
		var drag_delta: Vector2 = event.position - staff_touch_start
		if staff_touch_axis == "" and drag_delta.length() >= 9.0:
			if is_instance_valid(staff_active_horizontal_scroll) and absf(drag_delta.x) > absf(drag_delta.y):
				staff_touch_dragging = true
				staff_touch_axis = "horizontal"
		if staff_touch_dragging and staff_touch_axis == "horizontal" and is_instance_valid(staff_active_horizontal_scroll):
			staff_active_horizontal_scroll.scroll_horizontal = clampi(staff_active_horizontal_scroll.scroll_horizontal - roundi(event.relative.x), 0, _staff_horizontal_max_scroll(staff_active_horizontal_scroll))
			staff_touch_velocity = event.velocity
			viewport.set_input_as_handled()

	
func _staff_horizontal_scroll_at(screen_position: Vector2) -> ScrollContainer:
	for row in staff_horizontal_rows:
		if is_instance_valid(row) and row.get_global_rect().has_point(screen_position):
			return row
	return null


func _staff_horizontal_max_scroll(row: ScrollContainer) -> int:
	if not is_instance_valid(row):
		return 0
	var bar := row.get_h_scroll_bar()
	return maxi(0, roundi(bar.max_value - bar.page))


func _animate_staff_horizontal_scroll(row: ScrollContainer, target: int, duration: float) -> void:
	if not is_instance_valid(row):
		return
	if is_instance_valid(staff_horizontal_tween) and staff_horizontal_tween.is_running():
		staff_horizontal_tween.kill()
	staff_horizontal_tween = row.create_tween()
	staff_horizontal_tween.set_trans(Tween.TRANS_QUAD)
	staff_horizontal_tween.set_ease(Tween.EASE_OUT)
	staff_horizontal_tween.tween_property(row, "scroll_horizontal", target, duration)


func _build_market_batched() -> void:
	var compact := get_viewport().get_visible_rect().size.x < 900.0
	_build_department_selector(compact)
	startup_progress.emit("Building Staff Market", 25.0)
	await get_tree().process_frame
	await _build_department_candidate_row_batched(department_view, compact)


func _build_management_batched() -> void:
	var compact := get_viewport().get_visible_rect().size.x < 900.0
	_build_department_selector(compact)
	startup_progress.emit("Building Staff Management", 25.0)
	await get_tree().process_frame
	await _build_department_employee_row_batched(department_view, compact)


func _build_department_candidate_row_batched(department: String, compact: bool) -> void:
	var section := VBoxContainer.new()
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.add_theme_constant_override("separation", 6)
	content.add_child(section)
	var heading := _label(department.to_upper(), 16 if compact else 18, Color("#C8A36C"))
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.add_child(heading)
	var horizontal_scroll := ScrollContainer.new()
	horizontal_scroll.name = "Market_" + department.replace(" ", "") + "_HorizontalRow"
	horizontal_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	horizontal_scroll.custom_minimum_size.y = 366 if compact else 356
	horizontal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	horizontal_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	horizontal_scroll.follow_focus = false
	horizontal_scroll.clip_contents = true
	section.add_child(horizontal_scroll)
	staff_horizontal_rows.append(horizontal_scroll)
	var candidate_row := HBoxContainer.new()
	candidate_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	candidate_row.add_theme_constant_override("separation", 10)
	horizontal_scroll.add_child(candidate_row)
	var department_count := 0
	var matching_count := 0
	for candidate in candidates:
		if str(candidate.get("department", "")) == department:
			matching_count += 1
	var market_card_width := _market_candidate_card_width(compact)
	var built_count := 0
	for candidate in candidates:
		if str(candidate.get("department", "")) != department:
			continue
		var candidate_card := _candidate_card(candidate)
		candidate_card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		candidate_card.custom_minimum_size.x = market_card_width
		candidate_row.add_child(candidate_card)
		department_count += 1
		built_count += 1
		if built_count % 3 == 0 or built_count == matching_count:
			startup_progress.emit("Building Staff Market", 25.0 + 70.0 * float(built_count) / maxf(float(matching_count), 1.0))
			await get_tree().process_frame
	if department_count == 0:
		var empty_card := _glass_card_message("NO " + department.to_upper() + " CANDIDATES", "New candidates for this department will appear here.")
		empty_card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		empty_card.custom_minimum_size = Vector2(market_card_width, 340 if compact else 330)
		candidate_row.add_child(empty_card)
	startup_progress.emit("Building Staff Market", 100.0)
	await get_tree().process_frame


func _build_department_employee_row_batched(department: String, compact: bool) -> void:
	var section := VBoxContainer.new()
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.add_theme_constant_override("separation", 7)
	content.add_child(section)
	var heading := _label(department.to_upper(), 16 if compact else 18, Color("#C8A36C"))
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.add_child(heading)
	var horizontal_scroll := ScrollContainer.new()
	horizontal_scroll.name = "Staff_" + department.replace(" ", "") + "_HorizontalRow"
	horizontal_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	horizontal_scroll.custom_minimum_size.y = 366 if compact else 356
	horizontal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	horizontal_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	horizontal_scroll.follow_focus = false
	horizontal_scroll.clip_contents = true
	section.add_child(horizontal_scroll)
	staff_horizontal_rows.append(horizontal_scroll)
	var employee_row := HBoxContainer.new()
	employee_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	employee_row.add_theme_constant_override("separation", 10)
	horizontal_scroll.add_child(employee_row)
	var matching_count := 0
	for employee in employees:
		if str(employee.get("department", "")) == department:
			matching_count += 1
	var built_count := 0
	for employee in employees:
		if str(employee.get("department", "")) != department:
			continue
		var employee_card := _employee_card(employee)
		employee_card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		employee_card.custom_minimum_size.x = _market_candidate_card_width(compact)
		employee_row.add_child(employee_card)
		built_count += 1
		if built_count % 3 == 0 or built_count == matching_count:
			startup_progress.emit("Building Staff Management", 25.0 + 70.0 * float(built_count) / maxf(float(matching_count), 1.0))
			await get_tree().process_frame
	if built_count == 0:
		var empty_card := _glass_card_message("NO " + department.to_upper() + " STAFF", "Employees assigned to this department will appear here.")
		empty_card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		empty_card.custom_minimum_size = Vector2(_market_candidate_card_width(compact), 300 if compact else 290)
		employee_row.add_child(empty_card)
	startup_progress.emit("Building Staff Management", 100.0)
	await get_tree().process_frame


func _build_market() -> void:
	var compact := get_viewport().get_visible_rect().size.x < 900.0
	_build_department_selector(compact)
	_build_department_candidate_row(department_view, compact)


func _build_department_selector(compact: bool) -> void:
	var selector := HBoxContainer.new()
	selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selector.alignment = BoxContainer.ALIGNMENT_END
	selector.add_theme_constant_override("separation", 7 if compact else 10)
	content.add_child(selector)
	for department in ["Marketing", "Research", "Development"]:
		var tab := _button(department.to_upper(), department_view == department)
		tab.custom_minimum_size = Vector2(108 if compact else 142, 40 if compact else 46)
		_apply_staff_typography(tab, 13 if compact else 15)
		tab.pressed.connect(func(): _select_department_view(department))
		selector.add_child(tab)


func _select_department_view(department: String) -> void:
	if not DEPARTMENTS.has(department) or department_view == department:
		return
	department_view = department
	_rebuild_department_body()

func _build_department_candidate_row(department: String, compact: bool) -> void:
	var section := VBoxContainer.new()
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.add_theme_constant_override("separation", 6)
	content.add_child(section)

	var heading := _label(department.to_upper(), 16 if compact else 18, Color("#C8A36C"))
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.add_child(heading)

	var horizontal_scroll := ScrollContainer.new()
	horizontal_scroll.name = "Market_" + department.replace(" ", "") + "_HorizontalRow"
	horizontal_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	horizontal_scroll.custom_minimum_size.y = 366 if compact else 356
	horizontal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	horizontal_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	horizontal_scroll.follow_focus = false
	horizontal_scroll.clip_contents = true
	section.add_child(horizontal_scroll)
	staff_horizontal_rows.append(horizontal_scroll)

	var candidate_row := HBoxContainer.new()
	candidate_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	candidate_row.add_theme_constant_override("separation", 10)
	horizontal_scroll.add_child(candidate_row)

	var department_count := 0
	var market_card_width := _market_candidate_card_width(compact)
	for candidate in candidates:
		if str(candidate.get("department", "")) != department:
			continue
		var candidate_card := _candidate_card(candidate)
		candidate_card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		candidate_card.custom_minimum_size.x = market_card_width
		candidate_row.add_child(candidate_card)
		department_count += 1

	if department_count == 0:
		var empty_card := _glass_card_message("NO " + department.to_upper() + " CANDIDATES", "New candidates for this department will appear here.")
		empty_card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		empty_card.custom_minimum_size = Vector2(market_card_width, 340 if compact else 330)
		candidate_row.add_child(empty_card)


func _market_candidate_card_width(compact: bool) -> float:
	# Show three complete candidate cards and part of the fourth at the
	# initial leftmost position, so users can immediately discover swiping.
	var viewport_width := get_viewport().get_visible_rect().size.x
	var page_margins := 36.0 if compact else 84.0
	var row_gap_allowance := 30.0
	return maxf(1.0, (viewport_width - page_margins - row_gap_allowance) / 3.5)


func _candidate_card(candidate: Dictionary) -> Control:
	var compact := get_viewport().get_visible_rect().size.x < 900.0
	var card := _card()
	card.custom_minimum_size = Vector2(290 if compact else 320, 300 if compact else 290)
	var margin := _margin(card, 9, 9, 8, 8)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 7)
	margin.add_child(stack)

	stack.add_child(_label(str(candidate.get("full_name", "Candidate")).to_upper(), 18 if compact else 20, WHITE))
	stack.add_child(_label(str(candidate.get("position", "Specialist")).to_upper(), 13, Color("#C8A36C")))
	var identity_row := HBoxContainer.new()
	identity_row.add_theme_constant_override("separation", 8)
	stack.add_child(identity_row)
	var country_label := _label(str(candidate.get("country", "International")).to_upper(), 11, Color("#CEC7BB"))
	country_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity_row.add_child(country_label)

	# Flexible breathing room distributes the profile information through
	# the existing card height instead of leaving a large blank footer.
	var profile_spacer := Control.new()
	profile_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(profile_spacer)

	var divider := HSeparator.new()
	divider.add_theme_color_override("separator_color", Color(0.72, 0.62, 0.45, 0.38))
	stack.add_child(divider)
	stack.add_child(_label("DEPARTMENT  " + str(candidate.get("department", "Unassigned")).to_upper(), 12, WHITE))
	stack.add_child(_label("AGE  %d YEARS   /   EXPERIENCE  %s YEARS" % [int(candidate.get("age", 0)), str(candidate.get("experience", 0))], 12, MUTED))

	var metrics := GridContainer.new()
	metrics.columns = 2
	metrics.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	metrics.add_theme_constant_override("h_separation", 6)
	metrics.add_theme_constant_override("v_separation", 4)
	stack.add_child(metrics)
	_add_metric(metrics, "EFFICIENCY", int(candidate.get("efficiency", 0)))
	stack.add_child(_label("EDUCATION  " + str(candidate.get("education", "—")), 12, MUTED))

	var action_spacer := Control.new()
	action_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(action_spacer)

	var action_row := HBoxContainer.new()
	action_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_row.add_theme_constant_override("separation", 8)
	stack.add_child(action_row)
	var salary_stack := VBoxContainer.new()
	salary_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	salary_stack.add_theme_constant_override("separation", 1)
	action_row.add_child(salary_stack)
	salary_stack.add_child(_label("MONTHLY SALARY", 12, Color("#D2A15C")))
	salary_stack.add_child(_label(_money(float(candidate.get("monthly_salary", 0.0))), 21, WHITE))
	var hire := _button("HIRE", true)
	hire.custom_minimum_size = Vector2(104, 46)
	hire.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var hiring_allowed := capacity != 0
	var capacity_reached := capacity > 0 and employees.size() >= capacity
	hire.disabled = not hiring_allowed or capacity_reached
	hire.pressed.connect(func():
		if not hiring_allowed or capacity_reached:
			return
		hire_requested.emit(str(candidate.get("id", "")))
	)
	action_row.add_child(hire)
	if not hiring_allowed:
		stack.add_child(_label("STAFF HIRING UNAVAILABLE", 12, Color("#ffd0b8")))
	elif capacity_reached:
		stack.add_child(_label("STAFF CAPACITY REACHED", 12, Color("#ffd0b8")))
	return card


func _build_management() -> void:
	var compact := get_viewport().get_visible_rect().size.x < 900.0
	_build_department_selector(compact)
	_build_department_employee_row(department_view, compact)


func _build_department_employee_row(department: String, compact: bool) -> void:
	var section := VBoxContainer.new()
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.add_theme_constant_override("separation", 7)
	content.add_child(section)

	var heading := _label(department.to_upper(), 16 if compact else 18, Color("#C8A36C"))
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.add_child(heading)

	var horizontal_scroll := ScrollContainer.new()
	horizontal_scroll.name = "Staff_" + department.replace(" ", "") + "_HorizontalRow"
	horizontal_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	horizontal_scroll.custom_minimum_size.y = 366 if compact else 356
	horizontal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	horizontal_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	horizontal_scroll.follow_focus = false
	horizontal_scroll.clip_contents = true
	section.add_child(horizontal_scroll)
	staff_horizontal_rows.append(horizontal_scroll)

	var employee_row := HBoxContainer.new()
	employee_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	employee_row.add_theme_constant_override("separation", 10)
	horizontal_scroll.add_child(employee_row)

	var department_count := 0
	for employee in employees:
		if str(employee.get("department", "")) != department:
			continue
		var employee_card := _employee_card(employee)
		employee_card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		employee_card.custom_minimum_size.x = _market_candidate_card_width(compact)
		employee_row.add_child(employee_card)
		department_count += 1

	if department_count == 0:
		var empty_card := _glass_card_message("NO " + department.to_upper() + " STAFF", "Employees assigned to this department will appear here.")
		empty_card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		empty_card.custom_minimum_size = Vector2(_market_candidate_card_width(compact), 300 if compact else 290)
		employee_row.add_child(empty_card)



func _employee_card(employee: Dictionary) -> Control:
	var compact := get_viewport().get_visible_rect().size.x < 900.0
	var card := _card()
	card.custom_minimum_size = Vector2(_market_candidate_card_width(compact), 300 if compact else 290)
	var margin := _margin(card, 9, 9, 8, 8)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 7)
	margin.add_child(stack)

	# Keep the employee profile in the same order and visual language as
	# Staff Market: identity, department, age/experience, core metrics,
	# education, then compensation and the management actions.
	stack.add_child(_label(str(employee.get("full_name", "Employee")).to_upper(), 18 if compact else 20, WHITE))
	stack.add_child(_label(str(employee.get("position", "Staff")).to_upper(), 13, Color("#C8A36C")))
	var identity_row := HBoxContainer.new()
	identity_row.add_theme_constant_override("separation", 8)
	stack.add_child(identity_row)
	var country_label := _label(str(employee.get("country", "International")).to_upper(), 11, Color("#CEC7BB"))
	country_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity_row.add_child(country_label)

	var profile_spacer := Control.new()
	profile_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(profile_spacer)

	var divider := HSeparator.new()
	divider.add_theme_color_override("separator_color", Color(0.62, 0.52, 0.36, 0.40))
	stack.add_child(divider)
	stack.add_child(_label("DEPARTMENT  " + str(employee.get("department", "Unassigned")).to_upper(), 12, WHITE))
	stack.add_child(_label("AGE  %d YEARS   /   EXPERIENCE  %s YEARS" % [int(employee.get("age", 0)), str(employee.get("experience", 0))], 12, MUTED))

	var metrics := GridContainer.new()
	metrics.columns = 2
	metrics.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	metrics.add_theme_constant_override("h_separation", 6)
	metrics.add_theme_constant_override("v_separation", 4)
	stack.add_child(metrics)
	_add_metric(metrics, "EFFICIENCY", int(employee.get("efficiency", 0)))
	stack.add_child(_label("EDUCATION  " + str(employee.get("education", "—")), 12, MUTED))

	var action_spacer := Control.new()
	action_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(action_spacer)

	var action_row := HBoxContainer.new()
	action_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_row.add_theme_constant_override("separation", 8)
	stack.add_child(action_row)
	var salary_stack := VBoxContainer.new()
	salary_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	salary_stack.add_theme_constant_override("separation", 1)
	action_row.add_child(salary_stack)
	salary_stack.add_child(_label("MONTHLY SALARY", 12, Color("#D2A15C")))
	salary_stack.add_child(_label(_money(float(employee.get("monthly_salary", 0.0))), 21, WHITE))

	# Department selector removed from employee cards. Keep Dismiss in its
	# former top position, directly beside the salary information.
	var dismiss := _button("DISMISS", false)
	dismiss.custom_minimum_size = Vector2(126, 42)
	dismiss.size_flags_horizontal = Control.SIZE_SHRINK_END
	dismiss.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dismiss.pressed.connect(func(): dismiss_requested.emit(str(employee.get("id", ""))))
	action_row.add_child(dismiss)
	return card

func _add_stat_card(caption: String, value: String, detail: String) -> void:
	_add_stat_card_to(content, caption, value, detail)


func _add_stat_card_to(parent: Control, caption: String, value: String, detail: String) -> void:
	var card := _card()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var margin := _margin(card, 12, 12, 10, 10)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 4)
	margin.add_child(stack)
	stack.add_child(_label(caption, 10, Color("#D2A15C")))
	stack.add_child(_label(value, 21, WHITE))
	stack.add_child(_label(detail, 9, MUTED))
	parent.add_child(card)


func _card() -> PanelContainer:
	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#202326")
	style.border_color = Color(0.48, 0.39, 0.26, 0.62)
	style.set_border_width_all(1)
	style.set_corner_radius_all(18)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.46)
	style.shadow_size = 16
	style.shadow_offset = Vector2(0, 5)
	style.anti_aliasing = true
	card.add_theme_stylebox_override("panel", style)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var glass_gradient := Gradient.new()
	glass_gradient.set_color(0, Color(0.94, 0.86, 0.72, 0.14))
	glass_gradient.set_color(1, Color(0.94, 0.86, 0.72, 0.0))
	var glass_texture := GradientTexture2D.new()
	glass_texture.gradient = glass_gradient
	glass_texture.fill_from = Vector2(0.0, 0.0)
	glass_texture.fill_to = Vector2(0.0, 1.0)
	var reflection := TextureRect.new()
	reflection.name = "Glass_Reflection"
	reflection.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	reflection.offset_bottom = 70.0
	reflection.texture = glass_texture
	reflection.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	reflection.stretch_mode = TextureRect.STRETCH_SCALE
	reflection.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(reflection)
	return card

func _margin(parent: Control, left: int, right: int, top: int, bottom: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", left)
	margin.add_theme_constant_override("margin_right", right)
	margin.add_theme_constant_override("margin_top", top)
	margin.add_theme_constant_override("margin_bottom", bottom)
	parent.add_child(margin)
	return margin


func _add_metric(parent: GridContainer, caption: String, value: int) -> void:
	var metric := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.15, 0.13, 0.36)
	style.border_color = Color(0.48, 0.41, 0.31, 0.38)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 9
	style.content_margin_right = 9
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	metric.add_theme_stylebox_override("panel", style)
	metric.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var metric_stack := VBoxContainer.new()
	metric_stack.add_theme_constant_override("separation", 1)
	metric.add_child(metric_stack)
	metric_stack.add_child(_label(caption, 8, Color("#D2A15C")))
	metric_stack.add_child(_label("%d / 100" % value, 11, WHITE))
	parent.add_child(metric)

func _glass_card_message(title_text: String, detail: String) -> Control:
	var card := _card()
	var margin := _margin(card, 18, 18, 16, 16)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 5)
	margin.add_child(stack)
	stack.add_child(_label(title_text, 14, WHITE))
	stack.add_child(_label(detail, 11, MUTED))
	return card


func _button(caption: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 42
	_apply_staff_typography(button, 20)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#805821") if primary else Color("#292D2F")
		if state == "hover":
			style.bg_color = Color("#956A2E") if primary else Color("#373B3D")
		elif state == "pressed":
			style.bg_color = Color("#61431C") if primary else Color("#202325")
		elif state == "disabled":
			style.bg_color = Color("#34302A")
		style.border_color = Color("#A17A42") if primary else Color("#515456")
		style.set_border_width_all(1)
		style.set_corner_radius_all(11)
		style.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
		style.shadow_size = 7
		style.shadow_offset = Vector2(0, 2)
		style.anti_aliasing = true
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", WHITE)
	button.add_theme_color_override("font_hover_color", WHITE)
	button.add_theme_color_override("font_pressed_color", WHITE)
	button.add_theme_color_override("font_disabled_color", MUTED)
	return button

func _style_create_glass_button(button: Button) -> void:
	# Secondary control: satin graphite with a restrained steel border.
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#292D2F")
		if state == "hover":
			style.bg_color = Color("#373B3D")
		elif state == "pressed":
			style.bg_color = Color("#202325")
		style.border_color = Color("#55524A")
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

func _style_option_button(button: OptionButton) -> void:
	button.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#24282A")
		style.border_color = Color("#6B5637")
		style.set_border_width_all(1)
		style.set_corner_radius_all(10)
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", WHITE)
	button.add_theme_color_override("font_hover_color", WHITE)
	button.add_theme_color_override("font_pressed_color", WHITE)
	button.add_theme_color_override("font_focus_color", WHITE)
	var popup := button.get_popup()
	popup.min_size = Vector2i(maxi(roundi(button.custom_minimum_size.x), 260), 0)
	popup.add_theme_font_size_override("font_size", 16)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("#1B1E20")
	panel.border_color = Color("#C58A3A")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(9)
	popup.add_theme_stylebox_override("panel", panel)
	var item_idle := StyleBoxFlat.new()
	item_idle.bg_color = Color("#1B1E20")
	item_idle.set_corner_radius_all(5)
	item_idle.content_margin_left = 12
	item_idle.content_margin_right = 12
	item_idle.content_margin_top = 10
	item_idle.content_margin_bottom = 10
	popup.add_theme_stylebox_override("hover", item_idle)
	popup.add_theme_stylebox_override("pressed", item_idle)
	popup.add_theme_stylebox_override("focus", item_idle)
	popup.add_theme_color_override("font_color", Color("#EEE9DF"))
	popup.add_theme_color_override("font_hover_color", WHITE)
	popup.add_theme_color_override("font_pressed_color", WHITE)
	popup.add_theme_color_override("font_focus_color", WHITE)
	popup.add_theme_constant_override("v_separation", 10)
	popup.add_theme_constant_override("outline_size", 1)
	popup.add_theme_color_override("font_outline_color", Color("#101214"))

func _label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	_apply_staff_typography(label, maxi(roundi(float(font_size) * 1.18) + 2, 17))
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _total_payroll() -> float:
	var total := 0.0
	for employee in employees:
		total += float(employee.get("monthly_salary", 0.0))
	return total


func _money(amount: float) -> String:
	return _format_money(roundi(amount))


func _format_money(amount: int) -> String:
	var digits := str(amount)
	var result := ""
	for i in range(digits.length()):
		if i > 0 and (digits.length() - i) % 3 == 0:
			result += ","
		result += digits.substr(i, 1)
	return "$" + result
