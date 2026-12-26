extends Control

signal back_requested


func _ready() -> void:
	set_meta("standard_worksite_shell", true)
	set_meta("worksite_domain", "building")
	set_meta("worksite_layout", "phone_creation_split_preview_controls")
	set_meta("worksite_stage", "empty_shell")
	$ContentMargin/PageLayout/HeaderRow/BackToConstruction.pressed.connect(_on_back_pressed)


func _on_back_pressed() -> void:
	back_requested.emit()
