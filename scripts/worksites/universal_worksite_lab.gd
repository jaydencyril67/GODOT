extends Control

signal back_requested

@onready var _shell: Control = $UniversalWorksiteComponent

var _active_section_id := "overview"
var _demo_running := false
var _demo_run_token := 0


func _ready() -> void:
	_shell.connect("back_requested", Callable(self, "_on_back_requested"))
	_shell.connect("section_selected", Callable(self, "_on_section_selected"))
	_shell.connect("primary_action_requested", Callable(self, "_run_lifecycle_demo"))
	_shell.connect("secondary_action_requested", Callable(self, "_reset_demo"))
	_shell.call("configure", {
		"title": "UNIVERSAL WORKSITE LAB",
		"subtitle": "Standalone component preview  •  no legacy worksite connections",
		"workspace_title": "WORKSPACE / OVERVIEW",
		"inspector_title": "COMPONENT INSPECTOR",
		"primary_action": "RUN SETUP DEMO",
		"secondary_action": "RESET",
		"status_text": "STANDALONE PREVIEW",
		"status_state": "ready",
		"active_section": "overview",
		"show_inspector": true,
		"sections": [
			{"id": "overview", "label": "Overview", "description": "The component structure and responsibilities."},
			{"id": "content_slots", "label": "Content Slots", "description": "How specialized content is hosted."},
			{"id": "lifecycle", "label": "Lifecycle", "description": "Initialization, progress, ready and busy states."},
			{"id": "navigation", "label": "Navigation", "description": "Shared section navigation and back handling."}
		]
	})
	_on_section_selected(str(_shell.call("get_active_section_id")))


func _on_back_requested() -> void:
	_reset_demo()
	back_requested.emit()


func _on_section_selected(section_id: String) -> void:
	_active_section_id = section_id
	var section_title := section_id.replace("_", " ").to_upper()
	_shell.call("set_workspace_title", "WORKSPACE / " + section_title)
	_shell.call("set_inspector_title", "COMPONENT INSPECTOR")
	_shell.call("set_workspace_content", _build_workspace_content(section_id))
	_shell.call("set_inspector_content", _build_inspector_content(section_id))


func _build_workspace_content(section_id: String) -> Control:
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	content.add_child(_make_label("UNIVERSAL WORKSITE SYSTEM  /  DEVELOPMENT PREVIEW", 9, Color("#D2A15C"), true))

	var title_text := "ONE SHARED FOUNDATION. DISTINCT WORKSITE EXPERIENCES."
	var description := "The shell owns common interface infrastructure. A worksite supplies its own specialized content, rules and data."
	match section_id:
		"content_slots":
			title_text = "SPECIALIZED CONTENT STAYS IN ITS OWN SLOT."
			description = "The workspace hosts the main tool or preview. The inspector hosts optional contextual controls, properties and values."
		"lifecycle":
			title_text = "A CONSISTENT LIFECYCLE FOR EVERY WORKSITE."
			description = "The shell exposes common setup, progress, busy, ready and error states without taking over each worksite's business logic."
		"navigation":
			title_text = "COMMON NAVIGATION WITHOUT FORCING IDENTICAL WORKFLOWS."
			description = "Sections are configuration-driven. A worksite can expose only the navigation that makes sense for its own process."
		_:
			pass

	var headline := _make_label(title_text, 19, Color("#F1EEE8"), true)
	headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(headline)
	var copy := _make_label(description, 12, Color("#B9B5AC"))
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(copy)

	var cards := GridContainer.new()
	cards.columns = 2
	cards.add_theme_constant_override("h_separation", 10)
	cards.add_theme_constant_override("v_separation", 10)
	content.add_child(cards)

	match section_id:
		"content_slots":
			cards.add_child(_make_feature_card("01  /  MAIN AREA", "Workspace slot", "Authored controls, custom editors or a SubViewportContainer for a 3D preview."))
			cards.add_child(_make_feature_card("02  /  OPTIONAL", "Inspector slot", "Per-worksite values, settings, selected-object properties and contextual tools."))
			cards.add_child(_make_feature_card("03  /  OWNERSHIP", "Specialized content", "Each worksite decides what belongs in its content scene."))
			cards.add_child(_make_feature_card("04  /  CLEANUP", "Slot replacement", "The shell replaces or clears hosted content without rebuilding its own layout."))
		"lifecycle":
			cards.add_child(_make_feature_card("01  /  INITIALIZE", "Setup progress", "A worksite can report setup messages and progress percentage."))
			cards.add_child(_make_feature_card("02  /  READY", "Ready state", "The shell presents a stable ready state when setup is complete."))
			cards.add_child(_make_feature_card("03  /  BUSY", "Busy state", "Shared actions and section controls can be locked while an operation runs."))
			cards.add_child(_make_feature_card("04  /  FAILURE", "Error state", "The status API can surface warning and failure states consistently."))
		"navigation":
			cards.add_child(_make_feature_card("01  /  BACK", "Back signal", "The component emits a back request; the host decides where navigation returns."))
			cards.add_child(_make_feature_card("02  /  SECTIONS", "Configurable sections", "Section ids and labels are supplied by the worksite configuration."))
			cards.add_child(_make_feature_card("03  /  COMPACT", "Responsive navigation", "On narrow screens the left rail becomes a compact section selector."))
			cards.add_child(_make_feature_card("04  /  MOBILE", "Inspector toggle", "On narrow screens the inspector can be opened without squeezing the workspace."))
		_:
			cards.add_child(_make_feature_card("01  /  SHARED", "Interface shell", "Header, navigation, workspace, inspector and action footer are handled once."))
			cards.add_child(_make_feature_card("02  /  CONFIGURABLE", "Worksite identity", "Title, subtitle, sections and action labels are supplied by configuration."))
			cards.add_child(_make_feature_card("03  /  REUSABLE", "Content hosting", "Each worksite injects its own authored workspace and inspector controls."))
			cards.add_child(_make_feature_card("04  /  ISOLATED", "Migration-safe", "This preview does not instantiate or modify any existing worksite."))

	var note := _make_label("THIS IS A STANDALONE PROTOTYPE. EXISTING WORKSITES HAVE NOT BEEN MIGRATED OR CONNECTED.", 10, Color("#D2A15C"), true)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(note)

	var demo_button := Button.new()
	demo_button.text = "RUN THE SETUP LIFECYCLE"
	demo_button.custom_minimum_size = Vector2(0, 42)
	demo_button.focus_mode = Control.FOCUS_NONE
	_style_demo_button(demo_button, true)
	demo_button.pressed.connect(_run_lifecycle_demo)
	content.add_child(demo_button)
	return content


func _build_inspector_content(section_id: String) -> Control:
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(_make_label("LIVE COMPONENT PROFILE", 12, Color("#D2A15C"), true))
	_add_inspector_row(content, "ACTIVE SECTION", section_id.replace("_", " ").to_upper())
	_add_inspector_row(content, "COMPONENT", "UniversalWorksiteComponent")
	_add_inspector_row(content, "HOST MODE", "Standalone preview")
	_add_inspector_row(content, "LEGACY LINKS", "None")
	_add_inspector_row(content, "MIGRATED WORKSITES", "0")
	_add_inspector_row(content, "WORKSPACE SLOT", "Connected")
	_add_inspector_row(content, "INSPECTOR SLOT", "Connected")
	var note := _make_label("The inspector is optional. Worksites may supply their own content or hide this panel entirely.", 10, Color("#AAA69D"))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(note)
	return content


func _add_inspector_row(parent: VBoxContainer, key: String, value: String) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.add_child(_make_label(key, 9, Color("#8F9AA7"), true))
	var value_label := _make_label(value, 11, Color("#E4E0D7"))
	value_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(value_label)
	parent.add_child(row)
	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color("#343D48")
	parent.add_child(rule)


func _make_feature_card(eyebrow: String, title_text: String, body_text: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 94)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1A2028")
	style.border_color = Color("#3D4855")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", style)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 11)
	margin.add_theme_constant_override("margin_right", 11)
	margin.add_theme_constant_override("margin_top", 9)
	margin.add_theme_constant_override("margin_bottom", 9)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	margin.add_child(column)
	column.add_child(_make_label(eyebrow, 8, Color("#D2A15C"), true))
	column.add_child(_make_label(title_text, 13, Color("#F1EEE8"), true))
	var body := _make_label(body_text, 10, Color("#AAA69D"))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(body)
	return panel


func _make_label(text_value: String, font_size: int, font_color: Color, bold: bool = false) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", font_color)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if bold and font_color == Color("#D2A15C"):
		label.add_theme_color_override("font_color", Color("#F1EEE8"))
	return label


func _style_demo_button(button: Button, accent: bool) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#A66F32") if accent else Color("#20262E")
	normal.border_color = Color("#D9AA6B") if accent else Color("#4B5663")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(9)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#BD8545") if accent else Color("#303945")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", normal)
	button.add_theme_stylebox_override("focus", normal)
	button.add_theme_color_override("font_color", Color("#F1EEE8"))
	button.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	button.add_theme_font_size_override("font_size", 11)


func _run_lifecycle_demo() -> void:
	if _demo_running:
		return
	_demo_running = true
	_demo_run_token += 1
	var active_token := _demo_run_token
	_shell.call("set_busy", true, "INITIALIZING")
	var stages := [
		"Reading worksite configuration",
		"Preparing the workspace slot",
		"Preparing the inspector slot",
		"Connecting shared navigation",
		"Completing component setup"
	]
	for index in range(stages.size()):
		if active_token != _demo_run_token:
			return
		var percent := float(index + 1) / float(stages.size()) * 100.0
		_shell.call("set_setup_progress", stages[index], percent)
		await get_tree().create_timer(0.24).timeout
		if active_token != _demo_run_token:
			return
	_shell.call("set_status", "SETUP COMPLETE", "ready")
	_shell.call("set_busy", false)
	_shell.call("set_setup_progress", "SETUP COMPLETE", 100.0)
	_demo_running = false
	await get_tree().create_timer(0.7).timeout
	if active_token == _demo_run_token:
		_shell.call("set_setup_progress", "", -1.0)
		_shell.call("set_status", "STANDALONE PREVIEW", "ready")


func _reset_demo() -> void:
	_demo_run_token += 1
	_demo_running = false
	_shell.call("set_busy", false)
	_shell.call("set_setup_progress", "", -1.0)
	_shell.call("set_status", "STANDALONE PREVIEW", "ready")
