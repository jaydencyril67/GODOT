extends PanelContainer

signal hire_requested(candidate_id: String)

@onready var name_label: Label = $Margin/Body/CandidateName
@onready var position_label: Label = $Margin/Body/Position
@onready var country_label: Label = $Margin/Body/Country
@onready var department_label: Label = $Margin/Body/Department
@onready var age_experience_label: Label = $Margin/Body/AgeExperience
@onready var efficiency_label: Label = $Margin/Body/Efficiency
@onready var education_label: Label = $Margin/Body/Education
@onready var salary_label: Label = $Margin/Body/Actions/SalaryStack/Salary
@onready var hire_button: Button = $Margin/Body/Actions/HireButton
var candidate_id := ""

func _ready() -> void:
	hire_button.pressed.connect(_request_hire)

func configure(candidate: Dictionary, can_hire: bool) -> void:
	candidate_id = str(candidate.get("id", ""))
	name_label.text = str(candidate.get("full_name", "Candidate")).to_upper()
	position_label.text = str(candidate.get("position", "Specialist")).to_upper()
	country_label.text = str(candidate.get("country", "International")).to_upper()
	department_label.text = "DEPARTMENT  " + str(candidate.get("department", "Unassigned")).to_upper()
	age_experience_label.text = "AGE  %d YEARS  /  EXPERIENCE  %s YEARS" % [int(candidate.get("age", 0)), str(candidate.get("experience", 0))]
	efficiency_label.text = "EFFICIENCY  %d / 100" % int(candidate.get("efficiency", 0))
	education_label.text = "EDUCATION  " + str(candidate.get("education", "—"))
	salary_label.text = _money(float(candidate.get("monthly_salary", 0.0)))
	hire_button.disabled = not can_hire
	hire_button.text = "HIRE" if can_hire else "CAPACITY REACHED"

func _request_hire() -> void:
	if not candidate_id.is_empty() and not hire_button.disabled:
		hire_requested.emit(candidate_id)

func _money(amount: float) -> String:
	var digits := str(roundi(amount))
	var result := ""
	for index in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			result += ","
		result += digits.substr(index, 1)
	return "$" + result
