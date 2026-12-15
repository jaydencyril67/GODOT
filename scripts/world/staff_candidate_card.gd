extends PanelContainer

signal hire_requested(candidate_id: String)

@onready var name_label: Label = $CardMargin/CardContent/CandidateName
@onready var position_label: Label = $CardMargin/CardContent/CandidatePosition
@onready var country_label: Label = $CardMargin/CardContent/CandidateCountry
@onready var department_label: Label = $CardMargin/CardContent/CandidateDepartment
@onready var age_experience_label: Label = $CardMargin/CardContent/CandidateAgeExperience
@onready var efficiency_label: Label = $CardMargin/CardContent/CandidateEfficiency
@onready var education_label: Label = $CardMargin/CardContent/CandidateEducation
@onready var salary_label: Label = $CardMargin/CardContent/ActionRow/SalaryStack/CandidateSalary
@onready var hire_button: Button = $CardMargin/CardContent/ActionRow/HireButton
@onready var status_label: Label = $CardMargin/CardContent/CandidateStatus

var candidate_id := ""


func configure(candidate: Dictionary, hiring_allowed: bool) -> void:
	candidate_id = str(candidate.get("id", ""))
	name_label.text = str(candidate.get("full_name", "Candidate")).to_upper()
	position_label.text = str(candidate.get("position", "Specialist")).to_upper()
	country_label.text = str(candidate.get("country", "International")).to_upper()
	department_label.text = "DEPARTMENT  " + str(candidate.get("department", "Unassigned")).to_upper()
	age_experience_label.text = "AGE  %d YEARS   /   EXPERIENCE  %s YEARS" % [int(candidate.get("age", 0)), str(candidate.get("experience", 0))]
	efficiency_label.text = "EFFICIENCY  %d / 100" % int(candidate.get("efficiency", 0))
	education_label.text = "EDUCATION  " + str(candidate.get("education", "—"))
	salary_label.text = _money(float(candidate.get("monthly_salary", 0.0)))
	hire_button.disabled = not hiring_allowed
	status_label.text = "" if hiring_allowed else "STAFF HIRING UNAVAILABLE" if hiring_allowed == false else "STAFF CAPACITY REACHED"


func _ready() -> void:
	hire_button.pressed.connect(func(): hire_requested.emit(candidate_id))


func _money(amount: float) -> String:
	var digits := str(roundi(amount))
	var result := ""
	for index in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			result += ","
		result += digits.substr(index, 1)
	return "$" + result
