extends SceneTree

const STAFF_LAYER_PATH := "res://scenes/staff_worksites_layer.tscn"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := ResourceLoader.load(STAFF_LAYER_PATH, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
	var second_load := ResourceLoader.load(STAFF_LAYER_PATH, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
	if packed == null or second_load == null:
		_fail("Authored Staff Worksites Layer failed to load.")
		return
	if packed == second_load:
		_fail("Staff Worksites Layer resource must not be reused from the ResourceLoader cache.")
		return
	var layer := packed.instantiate() as CanvasLayer
	if layer == null:
		_fail("Authored Staff Worksites Layer failed to instantiate.")
		return
	root.add_child(layer)
	await process_frame

	var market := layer.get_node_or_null("StaffMarket") as Control
	var management := layer.get_node_or_null("StaffManagement") as Control
	if market == null or management == null:
		_fail("Staff Market and Staff Management must both be authored scene instances.")
		return

	var candidate := {
		"id": "candidate_smoke_001",
		"full_name": "Market Candidate",
		"country": "Nigeria",
		"department": "Marketing",
		"position": "Marketing Specialist",
		"age": 29,
		"experience": 5,
		"efficiency": 87,
		"education": "Bachelor's Degree",
		"monthly_salary": 145000
	}
	var employee := {
		"id": "employee_smoke_001",
		"full_name": "Current Employee",
		"country": "Nigeria",
		"department": "Marketing",
		"position": "Software Engineer",
		"age": 31,
		"experience": 7,
		"efficiency": 92,
		"education": "Master's Degree",
		"monthly_salary": 190000
	}
	market.call("open", "market", [candidate], [], -1, "Smoke Company", 900000)
	management.call("open", "management", [], [employee], -1, "Smoke Company", 900000)
	await process_frame

	var market_row := market.get_node("OuterMargin/Page/CardScroll/CardContainer") as HBoxContainer
	var management_row := management.get_node("OuterMargin/Page/CardScroll/CardContainer") as HBoxContainer
	if market_row.get_child_count() != 1:
		_fail("Staff Market did not instantiate its authored candidate-card scene.")
		return
	if management_row.get_child_count() != 1:
		_fail("Staff Management did not instantiate its authored employee-card scene.")
		return
	var candidate_name := market_row.get_child(0).get_node("Margin/Body/CandidateName") as Label
	var employee_name := management_row.get_child(0).get_node("Margin/Body/EmployeeName") as Label
	if candidate_name.text != "MARKET CANDIDATE" or employee_name.text != "CURRENT EMPLOYEE":
		_fail("Dynamic candidate or employee data was not applied to the authored card scenes.")
		return

	print("STAFF WORKSITES TSCN SMOKE TEST: PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	print("STAFF WORKSITES TSCN SMOKE TEST: FAIL")
	quit(1)
