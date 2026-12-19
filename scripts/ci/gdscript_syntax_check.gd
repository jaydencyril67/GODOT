extends SceneTree

## Load each source as a Script resource so Godot parses it without running
## SceneTree test entry points or invoking their _initialize() functions.
func _initialize() -> void:
	call_deferred("_check_source")


func _check_source() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("GDSCRIPT_SYNTAX_CHECK: a res:// script path argument is required.")
		quit(2)
		return

	var source_path := str(args[0])
	if not source_path.begins_with("res://") or not source_path.ends_with(".gd"):
		push_error("GDSCRIPT_SYNTAX_CHECK: invalid script resource path: " + source_path)
		quit(2)
		return

	var script_resource := ResourceLoader.load(
		source_path,
		"Script",
		ResourceLoader.CACHE_MODE_IGNORE
	) as Script
	if script_resource == null:
		push_error("GDSCRIPT_SYNTAX_CHECK: Godot could not parse " + source_path)
		quit(1)
		return

	# ResourceLoader.load() compiles the source and returns null on parse errors.
	# Calling reload() here is unsafe when an autoload or scene already holds an
	# instance of this script ("Cannot reload script while instances exist").
	print("GDSCRIPT_PARSE_OK: " + source_path)
	quit(0)
