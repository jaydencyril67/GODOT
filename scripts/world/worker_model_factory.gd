extends Node3D
## Minimal studio for inspecting the local worker asset.
## The preview is intentionally static: no actor controller, animation player,
## procedural motion layer, movement input, or roaming behaviour is attached.

signal back_requested

@onready var worker_asset_loader: Node3D = $WorkerAssetLoader
@onready var worker_display: Node3D = $WorkerDisplay
@onready var studio_camera: Camera3D = $StudioCamera
@onready var back_button: Button = $FactoryControlsLayer/WorkerFactoryHUD/HeaderPanel/HeaderRow/BackButton
@onready var status_label: Label = $FactoryControlsLayer/WorkerFactoryHUD/HeaderPanel/HeaderRow/FactoryHeadingStack/FactoryStatus

var worker_model: Node3D
var worker_spawned := false


func _ready() -> void:
	set_meta("worker_model_factory_requires_account", false)
	set_meta("worker_model_factory_training_stage", "static_preview_only_training_not_started")
	set_meta("worker_model_factory_view", "static_studio_preview")
	set_meta("worker_model_factory_movement", "disabled_static_asset_preview")
	set_meta("worker_model_factory_animated", false)
	set_meta("worker_model_factory_procedural_motion_disabled", true)
	set_meta("worker_model_source", "res://assets/characters/realistic/Worker.glb")
	set_meta("worker_animation_source", "disabled_for_static_factory_preview")

	studio_camera.look_at(Vector3(0.0, 1.05, 0.0), Vector3.UP)
	studio_camera.make_current()
	back_button.pressed.connect(_on_back_pressed)
	_style_header()

	if bool(worker_asset_loader.call("is_loaded")):
		_on_worker_load_completed()
	else:
		if not worker_asset_loader.is_connected("load_completed", Callable(self, "_on_worker_load_completed")):
			worker_asset_loader.connect("load_completed", Callable(self, "_on_worker_load_completed"))
		if not worker_asset_loader.is_connected("load_failed", Callable(self, "_on_worker_load_failed")):
			worker_asset_loader.connect("load_failed", Callable(self, "_on_worker_load_failed"))
		status_label.text = "LOADING LOCAL WORKER MODEL..."


func _style_header() -> void:
	var panel := $FactoryControlsLayer/WorkerFactoryHUD/HeaderPanel as PanelContainer
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#202528")
	panel_style.border_color = Color("#596266")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(10)
	panel_style.content_margin_left = 12.0
	panel_style.content_margin_right = 12.0
	panel_style.content_margin_top = 8.0
	panel_style.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", panel_style)

	var back_style := StyleBoxFlat.new()
	back_style.bg_color = Color("#343B3E")
	back_style.border_color = Color("#6B767B")
	back_style.set_border_width_all(1)
	back_style.set_corner_radius_all(8)
	back_button.add_theme_stylebox_override("normal", back_style)
	back_button.add_theme_stylebox_override("hover", back_style)
	back_button.add_theme_stylebox_override("pressed", back_style)
	back_button.add_theme_color_override("font_color", Color("#F1F3F3"))
	back_button.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	back_button.add_theme_color_override("font_pressed_color", Color("#FFFFFF"))


func _on_worker_load_completed() -> void:
	if worker_spawned or not is_instance_valid(worker_asset_loader):
		return

	var profile := {
		"id": "worker_model_factory_static_preview",
		"node_name": "StaticWorkerPreview",
		"label": "WORKER MODEL PREVIEW",
		"height_scale": 1.0,
		"width_scale": 1.0
	}
	worker_model = worker_asset_loader.call("create_variant", profile) as Node3D
	if not is_instance_valid(worker_model):
		_on_worker_load_failed("The local worker model could not create an independent rig instance.")
		return

	worker_model.name = "StaticWorkerPreview"
	_disable_animation_nodes(worker_model)
	worker_model.process_mode = Node.PROCESS_MODE_DISABLED
	worker_model.set_meta("worker_factory_static_preview", true)
	worker_model.set_meta("worker_animation_playback_enabled", false)
	worker_model.set_meta("worker_procedural_motion_disabled", true)
	worker_model.set_meta("worker_builtin_animation_playback_enabled", false)
	worker_display.add_child(worker_model)
	worker_model.position = Vector3.ZERO
	worker_model.rotation = Vector3.ZERO

	worker_spawned = true
	set_meta("worker_model_factory_worker_spawned", true)
	set_meta("worker_model_factory_worker_count", 1)
	set_meta("worker_model_factory_worker_uses_imported_animation_clips", false)
	set_meta("worker_model_factory_worker_uses_procedural_motion", false)
	set_meta("worker_model_factory_animation_player_count", _count_animation_players(worker_model))
	set_meta("worker_model_factory_worker_process_mode", worker_model.process_mode)
	status_label.text = "WORKER READY  ·  STATIC MODEL  ·  NO ANIMATION"


func _disable_animation_nodes(node: Node) -> void:
	if node is AnimationPlayer:
		var animation_player := node as AnimationPlayer
		animation_player.stop()
		animation_player.active = false
		animation_player.process_mode = Node.PROCESS_MODE_DISABLED
	elif node is AnimationTree:
		var animation_tree := node as AnimationTree
		animation_tree.active = false
		animation_tree.process_mode = Node.PROCESS_MODE_DISABLED

	for child in node.get_children():
		_disable_animation_nodes(child)


func _count_animation_players(node: Node) -> int:
	var count := 1 if node is AnimationPlayer else 0
	for child in node.get_children():
		count += _count_animation_players(child)
	return count


func _on_worker_load_failed(message: String) -> void:
	status_label.text = "WORKER MODEL UNAVAILABLE  ·  " + message
	status_label.add_theme_color_override("font_color", Color("#C97878"))
	push_error("[WorkerModelFactory] " + message)


func _on_back_pressed() -> void:
	back_requested.emit()
