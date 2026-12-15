extends PanelContainer

signal dismiss_requested(employee_id: String)

@onready var name_label: Label = $CardMargin/CardContent/EmployeeName
@onready var position_label: Label = $CardMargin/CardContent/EmployeePosition
@onready var country_label: Label = $CardMargin/CardContent/EmployeeCountry
@onready var department_label: Label = $CardMargin/CardContent/EmployeeDepartment
@onready var age_experience_label: Label = $CardMargin/CardContent/EmployeeAgeExperience
@onready var efficiency_label: Label = $CardMargin/CardContent/EmployeeEfficiency
@onready var education_label: Label = $CardMargin/CardContent/EmployeeEducation
@onready var salary_label: Label = $CardMargin/CardContent/ActionRow/SalaryStack/EmployeeSalary
@onready var dismiss_button: Button = $CardMargin/CardContent/ActionRow/DismissButton

var employee_id := ""


func configure(employee: Dictionary) -> void:
	employee_id = str(employee.get("id", ""))
	name_label.text = str(employee.get("full_name", "Employee")).to_upper()
	position_label.text = str(employee.get("position", "Staff")).to_upper()
	country_label.text = str(employee.get("country", "International")).to_upper()
	department_label.text = "DEPARTMENT  " + str(employee.get("department", "Unassigned")).to_upper()
	age_experience_label.text = "AGE  %d YEARS   /   EXPERIENCE  %s YEARS" % [int(employee.get("age", 0)), str(employee.get("experience", 0))]
	efficiency_label.text = "EFFICIENCY  %d / 100" % int(employee.get("efficiency", 0))
	education_label.text = "EDUCATION  " + str(employee.get("education", "—"))
	salary_label.text = _money(float(employee.get("monthly_salary", 0.0)))


func _ready() -> void:
	dismiss_button.pressed.connect(func(): dismiss_requested.emit(employee_id))


func _money(amount: float) -> String:
	var digits := str(roundi(amount))
	var result := ""
	for index in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			result += ","
		result += digits.substr(index, 1)
	return "$" + result
