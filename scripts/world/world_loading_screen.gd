extends CanvasLayer

@onready var _status_label: Label = get_node_or_null("Center/LoadingPanel/Content/StatusLabel") as Label
@onready var _progress_bar: ProgressBar = get_node_or_null("Center/LoadingPanel/Content/ProgressBar") as ProgressBar
@onready var _percent_label: Label = get_node_or_null("Center/LoadingPanel/Content/PercentLabel") as Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_progress(0.0, "Preparing your World...")


func set_progress(progress_percent: float, status_text: String) -> void:
	var bounded_progress := clampf(progress_percent, 0.0, 100.0)
	if is_instance_valid(_progress_bar):
		_progress_bar.value = bounded_progress
	if is_instance_valid(_status_label):
		_status_label.text = status_text
	if is_instance_valid(_percent_label):
		_percent_label.text = "%d%%" % roundi(bounded_progress)
