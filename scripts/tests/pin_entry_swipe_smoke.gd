extends SceneTree

const LockScreenDesignerScript = preload("res://scripts/lock_screen_designer.gd")
const AppIconLibrary = preload("res://scripts/app_icon_library.gd")
const WorksiteScene = preload("res://scenes/os_creation_worksite.tscn")
const PIN_BACKSPACE_PATH := "res://assets/system-ui/godot/pin-entry/pin_backspace.svg"
const LOCK_TO_UNLOCK_ANIMATION := "res://assets/lock-screen/aosp/Animations/lock_to_unlock.json"


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	for asset_path in [
		PIN_BACKSPACE_PATH,
		LOCK_TO_UNLOCK_ANIMATION,
		"res://assets/lock-screen/aosp/SVG/ic_lock_locked.svg",
		"res://assets/lock-screen/aosp/SVG/ic_unlocked.svg",
		"res://assets/lock-screen/aosp/SVG/ic_fingerprint.svg"
	]:
		if not FileAccess.file_exists(asset_path):
			_fail("A required AOSP lock-screen asset is missing: " + asset_path)
			return

	var designer: Control = LockScreenDesignerScript.new()
	designer.name = "PinEntryDesignerSmokeTest"
	designer.size = Vector2(680.0, 1360.0)
	root.add_child(designer)
	await process_frame
	if (designer.call("generate_new_design") as Dictionary).is_empty():
		_fail("The lock-screen designer did not create a screen for PIN entry.")
		return
	if not bool(designer.call("show_pin_entry")):
		_fail("The PIN entry screen did not open.")
		return
	if not bool(designer.call("is_pin_entry_visible")):
		_fail("The PIN entry overlay is not visible.")
		return
	await process_frame

	var dot_nodes := designer.find_children("PinDigitIndicator_*", "Panel", true, false)
	if dot_nodes.size() != 6:
		_fail("The PIN entry screen does not have six digit indicators.")
		return
	for dot_node in dot_nodes:
		var dot := dot_node as Panel
		if dot == null or not is_equal_approx(dot.custom_minimum_size.x, dot.custom_minimum_size.y):
			_fail("A PIN digit indicator does not have a square minimum size.")
			return
		if dot.size.x <= 0.0 or dot.size.y <= 0.0 or absf(dot.size.x - dot.size.y) > 1.0:
			_fail("A PIN digit indicator rendered as an oval instead of a circle: %s" % (dot.size if dot != null else Vector2.ZERO))
			return

	var backspace_icon := designer.find_child("PinBackspaceIcon", true, false) as TextureRect
	if backspace_icon == null or backspace_icon.texture == null:
		_fail("The AOSP backspace asset did not load into the PIN keypad.")
		return
	var lock_icon := designer.find_child("PinLockStateIcon", true, false) as TextureRect
	if lock_icon == null or lock_icon.texture == null:
		_fail("The AOSP lock-state asset did not load into the PIN screen.")
		return
	for digit in range(10):
		if designer.find_child("PinDigit%d" % digit, true, false) == null:
			_fail("The numeric keypad is missing digit %d." % digit)
			return

	for digit in [1, 2, 3, 4, 5, 6]:
		designer.call("press_pin_digit", digit)
	if int(designer.call("get_pin_digit_count")) != 6 or not bool(designer.call("is_pin_unlocked")):
		_fail("A complete six-digit PIN did not finish the preview unlock.")
		return
	designer.call("erase_pin_digit")
	if int(designer.call("get_pin_digit_count")) != 5 or bool(designer.call("is_pin_unlocked")):
		_fail("PIN backspace did not clear one digit and return to PIN entry.")
		return
	designer.call("hide_pin_entry")
	if bool(designer.call("is_pin_entry_visible")):
		_fail("The PIN overlay did not close cleanly.")
		return
	designer.free()

	var worksite: Node = WorksiteScene.instantiate()
	worksite.name = "PinEntrySwipeWorksiteSmokeTest"
	var authored_interface := worksite.get_node_or_null("OSCreationWorksiteInterface") as CanvasLayer
	var authored_phone_preview := worksite.find_child("OSPhone3DPreview", true, false) as SubViewportContainer
	var authored_lock_screen := worksite.find_child("AutonomousLockScreenDesignerPreview", true, false) as Control
	if authored_interface == null or authored_phone_preview == null or authored_lock_screen == null:
		_fail("PIN swipe smoke test requires the authored OS Worksite interface, handset preview, and lock-screen designer.")
		worksite.free()
		return
	root.add_child(worksite)
	for _frame_index in range(1200):
		if bool(worksite.get("setup_complete")):
			break
		await process_frame
	if not bool(worksite.get("setup_complete")):
		_fail("The OS Worksite did not finish its staged startup preparation.")
		return
	var phone_frame := worksite.get("phone_frame") as SubViewportContainer
	var screen_viewport := worksite.get("phone_screen_interface_viewport") as SubViewport
	var lock_screen := worksite.get("lock_screen_designer") as Control
	if phone_frame == null or screen_viewport == null or lock_screen == null:
		_fail("The OS worksite did not expose its handset screen input bridge.")
		return
	if phone_frame.mouse_filter != Control.MOUSE_FILTER_STOP:
		_fail("The handset preview is not receiving screen gestures.")
		return
	phone_frame.size = Vector2(250.0, 500.0)
	worksite.set("screen_powered", true)
	worksite.set("boot_sequence_complete", true)
	worksite.call("_update_phone_preview_mode")

	var screen_center: Vector2 = worksite.call("_map_phone_preview_position_to_screen", phone_frame.size * 0.5)
	if screen_center.distance_to(Vector2(340.0, 680.0)) > 1.0:
		_fail("Phone preview touch coordinates are not mapped to the screen viewport: %s" % screen_center)
		return

	var swipe_start := Vector2(phone_frame.size.x * 0.5, phone_frame.size.y * 0.80)
	var swipe_end := Vector2(phone_frame.size.x * 0.5, phone_frame.size.y * 0.28)
	_send_touch(worksite, swipe_start, true)
	_send_touch(worksite, swipe_end, false)
	if not bool(lock_screen.call("is_pin_entry_visible")):
		_fail("Swiping upward on the lock screen did not reveal PIN entry.")
		return

	swipe_start = Vector2(phone_frame.size.x * 0.5, phone_frame.size.y * 0.28)
	swipe_end = Vector2(phone_frame.size.x * 0.5, phone_frame.size.y * 0.80)
	_send_touch(worksite, swipe_start, true)
	_send_touch(worksite, swipe_end, false)
	if bool(lock_screen.call("is_pin_entry_visible")):
		_fail("Swiping down from PIN entry did not return to the lock screen.")
		return

	# Reopen PIN entry and complete six digits. The real worksite must hand
	# the handset display over to its launcher only after the PIN is complete.
	swipe_start = Vector2(phone_frame.size.x * 0.5, phone_frame.size.y * 0.80)
	swipe_end = Vector2(phone_frame.size.x * 0.5, phone_frame.size.y * 0.28)
	_send_touch(worksite, swipe_start, true)
	_send_touch(worksite, swipe_end, false)
	if not bool(lock_screen.call("is_pin_entry_visible")):
		_fail("The PIN entry screen did not reopen for the unlock handoff.")
		return
	for digit in [1, 2, 3, 4, 5, 6]:
		lock_screen.call("press_pin_digit", digit)

	var home_screen := worksite.get("home_screen_designer") as Control
	if home_screen == null or not home_screen.visible:
		_fail("Completing the six-digit PIN did not reveal the home screen.")
		return
	if lock_screen.visible or bool(lock_screen.call("is_pin_entry_visible")):
		_fail("The lock screen or PIN overlay remained visible after successful unlock.")
		return
	if int(home_screen.call("get_loaded_app_count")) != AppIconLibrary.EXPECTED_APP_COUNT:
		_fail("The unlocked home screen did not load exactly 50 Papirus app icons.")

	# Horizontal swipes move between launcher pages; an upward swipe opens
	# the all-apps drawer, and a downward swipe from its top closes it.
	swipe_start = Vector2(phone_frame.size.x * 0.80, phone_frame.size.y * 0.52)
	swipe_end = Vector2(phone_frame.size.x * 0.20, phone_frame.size.y * 0.52)
	_send_touch(worksite, swipe_start, true)
	_send_touch(worksite, swipe_end, false)
	if int(home_screen.call("get_home_page_index")) != 1:
		_fail("A horizontal home-screen swipe did not advance to the second page.")
		return

	swipe_start = Vector2(phone_frame.size.x * 0.5, phone_frame.size.y * 0.80)
	swipe_end = Vector2(phone_frame.size.x * 0.5, phone_frame.size.y * 0.28)
	_send_touch(worksite, swipe_start, true)
	_send_touch(worksite, swipe_end, false)
	if not bool(home_screen.call("is_app_drawer_visible")):
		_fail("Swiping up from the home screen did not open the app drawer.")
		return

	swipe_start = Vector2(phone_frame.size.x * 0.5, phone_frame.size.y * 0.20)
	swipe_end = Vector2(phone_frame.size.x * 0.5, phone_frame.size.y * 0.80)
	_send_touch(worksite, swipe_start, true)
	_send_touch(worksite, swipe_end, false)
	if bool(home_screen.call("is_app_drawer_visible")):
		_fail("Swiping down from the top of the app drawer did not close it.")
		return

	worksite.call("_on_power_pressed")
	if home_screen.visible or lock_screen.visible:
		_fail("Powering off did not hide both the home screen and lock screen.")
		return

	worksite.queue_free()
	await process_frame
	print("PIN_ENTRY_SWIPE_SMOKE_TEST: PASS")
	quit()


func _send_touch(worksite: Node, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = position
	event.pressed = pressed
	worksite.call("_on_phone_preview_gui_input", event)


func _fail(message: String) -> void:
	push_error(message)
	print("PIN_ENTRY_SWIPE_SMOKE_TEST: FAIL: " + message)
	quit(1)
