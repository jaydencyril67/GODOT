extends Node

signal worksite_launch_requested(worksite_id: String)
signal research_launch_requested(research_id: String)
signal project_launch_requested
signal staff_launch_requested(staff_screen_id: String)

const PhoneHandsetModelScript = preload("res://scripts/phone_handset_model.gd")
const PHONE_BUTTON_SIZE := Vector2(54.0, 54.0)
const PHONE_BODY_ASPECT_RATIO := 1.45 / 2.92
const PHONE_BODY_HEIGHT_RATIO := 1.0
const PHONE_BODY_EDGE_MARGIN := 2.0
const PHONE_BODY_BUTTON_GAP := 26.0
const PHONE_BUTTON_STACK_GAP := 10.0
const PHONE_BODY_LEFT_CLEARANCE := 230.0
const CAMPUS_LAND_PARCEL_COUNT := 32
const WORLD_PLOT_COUNT := 30

var overlay_root: Control
var host: Node
var phone_button: Button
var phone_control_buttons: Array[Button] = []
var phone_device: SubViewportContainer
var phone_viewport: SubViewport
var phone_model: Node3D
var phone_screen_ui: Panel
var phone_home_view: Control
var explore_app_view: Control
var explore_status_label: Label
var explore_section_buttons: Array[Button] = []
var phone_app_views: Dictionary = {}
var career_company_name := "YOUR COMPANY"
var explore_section_count := WORLD_PLOT_COUNT
var _is_campus_host := false
var _setup_started := false


func setup(parent_control: Control, host_node: Node) -> void:
	if _setup_started or not is_instance_valid(parent_control) or not is_instance_valid(host_node):
		return
	_setup_started = true
	overlay_root = parent_control
	host = host_node
	_is_campus_host = host.has_method("_transport_to_campus_section")
	explore_section_count = CAMPUS_LAND_PARCEL_COUNT if _is_campus_host else WORLD_PLOT_COUNT
	var company_name_value: Variant = _get_host_property("career_company_name", "YOUR COMPANY")
	career_company_name = str(company_name_value) if company_name_value != null and not str(company_name_value).is_empty() else "YOUR COMPANY"
	overlay_root.resized.connect(_layout_phone_controls)
	await _build_phone_controls_batched(overlay_root)
	_layout_phone_controls()
	call_deferred("_layout_phone_controls")
	set_meta("phone_host_scene", "campus" if _is_campus_host else "world")


func _get_host_property(property_name: String, default_value: Variant = null) -> Variant:
	if not is_instance_valid(host):
		return default_value
	for property_info in host.get_property_list():
		if str(property_info.get("name", "")) == property_name:
			return host.get(property_name)
	return default_value


func _get_plot_display_name_for_plot(plot_index: int, short_name: bool) -> String:
	if _is_campus_host and host.has_method("_get_plot_display_name"):
		return str(host.call("_get_plot_display_name", plot_index, short_name))
	return "World Plot %02d" % (plot_index + 1)


func _refresh_explore_section_buttons() -> void:
	for section_index in range(explore_section_buttons.size()):
		var button := explore_section_buttons[section_index]
		var accessible := true
		var plot_id := "WORLD-%02d" % (section_index + 1)
		if _is_campus_host:
			accessible = bool(host.call("_is_section_accessible", section_index))
			plot_id = "LAND-%02d" % (section_index + 1)
		button.set_meta("property_access", "accessible" if accessible else "locked")
		button.set_meta("property_id", plot_id)
		button.text = "%02d   %s   %s" % [section_index + 1, _get_plot_display_name_for_plot(section_index, true), "OPEN" if accessible else "LOCKED"]
		button.tooltip_text = "%s - %s" % [plot_id, "Access available" if accessible else "Locked: acquire or rent this land"]


func _request_plot(plot_index: int) -> void:
	if plot_index < 0 or plot_index >= explore_section_count or not is_instance_valid(host):
		return
	if _is_campus_host:
		var parcel_id := "LAND-%02d" % (plot_index + 1)
		if not bool(host.call("_is_section_accessible", plot_index)):
			host.set_meta("last_locked_land_request", parcel_id)
			if is_instance_valid(explore_status_label):
				explore_status_label.text = "ACCESS RESTRICTED: %s is not acquired. Its entrance gate is locked." % parcel_id
			return
		var destination_name := _get_plot_display_name_for_plot(plot_index, true)
		host.call("_transport_to_campus_section", plot_index)
		if is_instance_valid(explore_status_label):
			explore_status_label.text = "Arrived: " + destination_name
		return
	if host.has_method("transport_to_world_plot"):
		var arrived: Variant = host.call("transport_to_world_plot", plot_index)
		if arrived != false and is_instance_valid(explore_status_label):
			explore_status_label.text = "Arrived: " + _get_plot_display_name_for_plot(plot_index, true)


func _stop_host_sprinting() -> void:
	if not is_instance_valid(host):
		return
	if host.has_method("_set_sprint_pressed"):
		host.call("_set_sprint_pressed", false)
	elif host.has_method("set_running"):
		host.call("set_running", false)


func _build_phone_controls_batched(root: Control) -> void:
	phone_control_buttons.clear()

	var first_action_button := _create_phone_control_button(root, "PhoneActionButton1", "···")
	var second_action_button := _create_phone_control_button(root, "PhoneActionButton2", "···")
	phone_button = _create_phone_control_button(root, "PhoneButton", "")
	var fourth_action_button := _create_phone_control_button(root, "PhoneActionButton4", "···")

	first_action_button.set_meta("functionless", true)
	second_action_button.set_meta("functionless", true)
	fourth_action_button.set_meta("functionless", true)
	phone_button.tooltip_text = "Open phone"
	phone_button.set_meta("phone_toggle", true)
	_build_phone_button_icon(phone_button)
	phone_button.pressed.connect(_toggle_phone)

	phone_control_buttons.append(first_action_button)
	phone_control_buttons.append(second_action_button)
	phone_control_buttons.append(phone_button)
	phone_control_buttons.append(fourth_action_button)

	# Use the shared physical handset model, not a hand-drawn UI substitute.
	# The worksite model supplies its own fixed front-facing camera, metal chassis,
	# true rounded extrusion, inset bezel, dark glass, side keys and bottom hardware.
	phone_device = SubViewportContainer.new()
	phone_device.name = "PhoneDevice"
	phone_device.visible = false
	phone_device.mouse_filter = Control.MOUSE_FILTER_STOP
	phone_device.focus_mode = Control.FOCUS_NONE
	phone_device.stretch = true
	phone_device.set_meta("phone_design", "shared_phone_handset")
	phone_device.set_meta("screen_powered", true)
	phone_device.set_meta("phone_fixed", true)
	phone_device.z_index = 5
	root.add_child(phone_device)

	phone_viewport = SubViewport.new()
	phone_viewport.name = "CampusPhoneModelViewport"
	phone_viewport.size = Vector2i(700, 1400)
	phone_viewport.msaa_3d = Viewport.MSAA_DISABLED
	phone_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	phone_viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	phone_viewport.scaling_3d_scale = 1.0
	phone_viewport.own_world_3d = true
	phone_viewport.transparent_bg = true
	phone_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	phone_device.add_child(phone_viewport)

	phone_model = PhoneHandsetModelScript.new() as Node3D
	phone_model.name = "CampusPhoneHandsetModel"
	phone_model.set_meta("handset_source", "res://scripts/phone_handset_model.gd")
	phone_model.set_meta("rotation_locked", true)
	phone_viewport.add_child(phone_model)
	phone_model.call("build", _create_phone_screen_texture())
	phone_model.rotation = Vector3.ZERO
	await get_tree().process_frame
	await _build_phone_screen_ui_batched(root)


func _create_phone_control_button(root: Control, button_name: String, button_text: String) -> Button:
	var button := Button.new()
	button.name = button_name
	button.text = button_text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.custom_minimum_size = PHONE_BUTTON_SIZE
	button.size = PHONE_BUTTON_SIZE
	button.tooltip_text = "Reserved control" if button_name != "PhoneButton" else "Open phone"
	_style_phone_button(button)
	if not button_text.is_empty():
		button.add_theme_font_size_override("font_size", 17)
	root.add_child(button)
	return button


func _create_phone_screen_texture() -> Texture2D:
	var image := Image.create(32, 64, false, Image.FORMAT_RGBA8)
	for y in range(image.get_height()):
		var shade := lerpf(0.055, 0.105, float(y) / float(maxi(image.get_height() - 1, 1)))
		for x in range(image.get_width()):
			image.set_pixel(x, y, Color(shade * 0.78, shade, shade * 1.22, 1.0))
	return ImageTexture.create_from_image(image)


func _build_phone_screen_ui_batched(root: Control) -> void:
	phone_screen_ui = Panel.new()
	phone_screen_ui.name = "PhoneScreenUI"
	phone_screen_ui.visible = false
	phone_screen_ui.mouse_filter = Control.MOUSE_FILTER_STOP
	phone_screen_ui.focus_mode = Control.FOCUS_NONE
	phone_screen_ui.clip_contents = true
	phone_screen_ui.z_index = 8
	phone_screen_ui.set_meta("screen_powered", true)
	phone_screen_ui.set_meta("home_app_count", 10)
	phone_screen_ui.set_meta("active_app", "home")
	phone_screen_ui.add_theme_stylebox_override(
		"panel",
		_make_phone_style(Color("#101923"), Color("#273847"), 1, 34)
	)
	root.add_child(phone_screen_ui)

	phone_home_view = VBoxContainer.new()
	phone_home_view.name = "PhoneHomeScreen"
	phone_home_view.mouse_filter = Control.MOUSE_FILTER_PASS
	phone_home_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	phone_home_view.offset_left = 9.0
	phone_home_view.offset_top = 8.0
	phone_home_view.offset_right = -9.0
	phone_home_view.offset_bottom = -8.0
	phone_home_view.add_theme_constant_override("separation", 5)
	phone_screen_ui.add_child(phone_home_view)
	phone_home_view.add_child(_make_phone_status_bar("PhoneHomeStatusBar"))

	var home_heading := Label.new()
	home_heading.name = "PhoneHomeHeading"
	home_heading.text = "Campus"
	home_heading.add_theme_font_size_override("font_size", 18)
	home_heading.add_theme_color_override("font_color", Color("#F4F7FA"))
	phone_home_view.add_child(home_heading)

	var home_subtitle := Label.new()
	home_subtitle.name = "PhoneHomeSubtitle"
	home_subtitle.text = career_company_name
	home_subtitle.add_theme_font_size_override("font_size", 8)
	home_subtitle.add_theme_color_override("font_color", Color("#A9BAC8"))
	phone_home_view.add_child(home_subtitle)

	var app_grid := GridContainer.new()
	app_grid.name = "PhoneHomeAppGrid"
	app_grid.columns = 3
	app_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	app_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	app_grid.add_theme_constant_override("h_separation", 5)
	app_grid.add_theme_constant_override("v_separation", 3)
	phone_home_view.add_child(app_grid)

	_add_phone_home_app(app_grid, "Explore", "ExploreAppIcon", "⌖", Callable(self, "_launch_explore_app"))
	_add_phone_home_app(app_grid, "Project", "ProjectAppIcon", "▤", Callable(self, "_request_project_launch"))
	_add_phone_home_app(app_grid, "Worksite", "WorksiteAppIcon", "▦", Callable(self, "_launch_worksite_app"))
	_add_phone_home_app(app_grid, "Research", "ResearchAppIcon", "◈", Callable(self, "_launch_research_app"))
	_add_phone_home_app(app_grid, "Staffs", "StaffsAppIcon", "♙", Callable(self, "_launch_staffs_app"))
	_add_phone_home_app(app_grid, "Products", "ProductsAppIcon", "▣", Callable(self, "_launch_phone_feature_app").bind("products"))
	await get_tree().process_frame
	_add_phone_home_app(app_grid, "Marketing", "MarketingAppIcon", "↗", Callable(self, "_launch_phone_feature_app").bind("marketing"))
	_add_phone_home_app(app_grid, "Media", "MediaAppIcon", "▧", Callable(self, "_launch_phone_feature_app").bind("media"))
	_add_phone_home_app(app_grid, "Office", "OfficeAppIcon", "⌂", Callable(self, "_launch_office_shortcut"))
	_add_phone_home_app(app_grid, "Statistics", "StatisticsAppIcon", "▥", Callable(self, "_launch_phone_feature_app").bind("statistics"))
	await get_tree().process_frame

	var home_footer := Label.new()
	home_footer.name = "PhoneHomeFooter"
	home_footer.text = "DIGITALWORLD CAMPUS"
	home_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	home_footer.add_theme_font_size_override("font_size", 7)
	home_footer.add_theme_color_override("font_color", Color("#778B9B"))
	phone_home_view.add_child(home_footer)

	var explore_description := "Choose a campus section to travel there" if _is_campus_host else "Choose a world plot to travel there"
	var explore_page := _create_phone_app_page("ExploreAppScreen", "Explore", explore_description, "ExploreBackToHomeButton")
	explore_app_view = explore_page["page"]
	phone_screen_ui.add_child(explore_app_view)
	phone_app_views["explore"] = explore_app_view
	var explore_list: VBoxContainer = explore_page["list"]
	explore_section_buttons.clear()
	for section_index in range(explore_section_count):
		var section_button := _create_phone_destination_button(
			explore_list,
			"ExploreSectionButton_%02d" % (section_index + 1),
			"%02d   %s" % [section_index + 1, _get_plot_display_name_for_plot(section_index, true)],
			"",
			Callable(self, "_request_plot").bind(section_index)
		)
		section_button.tooltip_text = _get_plot_display_name_for_plot(section_index, false)
		section_button.custom_minimum_size.y = 34.0
		if _is_campus_host:
			section_button.set_meta("campus_section_index", section_index)
			section_button.set_meta("property_id", "LAND-%02d" % (section_index + 1))
		else:
			section_button.set_meta("world_plot_index", section_index)
			section_button.set_meta("property_id", "WORLD-%02d" % (section_index + 1))
		explore_section_buttons.append(section_button)
		_refresh_explore_section_buttons()
		if (section_index + 1) % 2 == 0 or section_index + 1 == explore_section_count:
			await get_tree().process_frame

	explore_status_label = Label.new()
	explore_status_label.name = "ExploreStatusLabel"
	explore_status_label.text = "Select a section to travel there"
	explore_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explore_status_label.custom_minimum_size.y = 24.0
	explore_status_label.add_theme_font_size_override("font_size", 8)
	explore_status_label.add_theme_color_override("font_color", Color("#8FD7D1"))
	explore_app_view.add_child(explore_status_label)

	# Worksite and Research now open their standalone gateway screens directly.
	await get_tree().process_frame

	# Staffs now opens the standalone Staff gateway instead of an in-phone list.
	await get_tree().process_frame

	_add_phone_feature_page("ProductsAppScreen", "Products", "Company product catalogue", "ProductsBackToHomeButton", "Your product catalogue will appear here.")
	_add_phone_feature_page("MarketingAppScreen", "Marketing", "Promote your company's products", "MarketingBackToHomeButton", "Marketing tools will appear here.")
	await get_tree().process_frame
	_add_phone_feature_page("MediaAppScreen", "Media", "Company media and campaigns", "MediaBackToHomeButton", "Media tools will appear here.")
	_add_phone_feature_page("StatisticsAppScreen", "Statistics", "Company performance overview", "StatisticsBackToHomeButton", "Company statistics will appear here.")
	await get_tree().process_frame


func _add_phone_feature_page(page_name: String, title_text: String, description_text: String, back_button_name: String, message: String) -> void:
	var page_data := _create_phone_app_page(page_name, title_text, description_text, back_button_name)
	phone_screen_ui.add_child(page_data["page"])
	phone_app_views[page_name.trim_suffix("AppScreen").to_lower()] = page_data["page"]
	var status := Label.new()
	status.name = page_name + "Status"
	status.text = message
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.size_flags_vertical = Control.SIZE_EXPAND_FILL
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", 9)
	status.add_theme_color_override("font_color", Color("#A9BAC8"))
	page_data["list"].add_child(status)


func _add_phone_home_app(parent: GridContainer, app_title: String, button_name: String, glyph: String, action: Callable) -> void:
	var tile := VBoxContainer.new()
	tile.name = app_title.replace(" ", "") + "Tile"
	tile.alignment = BoxContainer.ALIGNMENT_CENTER
	tile.add_theme_constant_override("separation", 3)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(tile)

	var app_icon := Button.new()
	app_icon.name = button_name
	app_icon.text = glyph
	app_icon.custom_minimum_size = Vector2(40.0, 40.0)
	app_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	app_icon.focus_mode = Control.FOCUS_NONE
	app_icon.tooltip_text = "Open " + app_title
	_style_phone_app_icon(app_icon)
	app_icon.add_theme_font_size_override("font_size", 20)
	app_icon.pressed.connect(action)
	tile.add_child(app_icon)

	var caption := Label.new()
	caption.name = button_name.replace("Icon", "Label")
	caption.text = app_title
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 8)
	caption.add_theme_color_override("font_color", Color("#F0F4F7"))
	tile.add_child(caption)


func _create_phone_app_page(page_name: String, title_text: String, description_text: String, back_button_name: String) -> Dictionary:
	var page := VBoxContainer.new()
	page.name = page_name
	page.visible = false
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.offset_left = 7.0
	page.offset_top = 7.0
	page.offset_right = -7.0
	page.offset_bottom = -7.0
	page.add_theme_constant_override("separation", 5)
	page.add_child(_make_phone_status_bar(page_name + "StatusBar"))

	var header := HBoxContainer.new()
	header.name = page_name + "Header"
	header.add_theme_constant_override("separation", 5)
	page.add_child(header)

	var back_button := Button.new()
	back_button.name = back_button_name
	back_button.text = "‹"
	back_button.custom_minimum_size = Vector2(27.0, 28.0)
	back_button.focus_mode = Control.FOCUS_NONE
	_style_phone_small_button(back_button)
	back_button.add_theme_font_size_override("font_size", 21)
	back_button.pressed.connect(_return_to_phone_home)
	header.add_child(back_button)

	var title := Label.new()
	title.name = page_name + "Title"
	title.text = title_text
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color("#F4F7FA"))
	header.add_child(title)

	var description := Label.new()
	description.name = page_name + "Description"
	description.text = description_text
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_font_size_override("font_size", 9)
	description.add_theme_color_override("font_color", Color("#A9BAC8"))
	page.add_child(description)

	var scroll := ScrollContainer.new()
	scroll.name = page_name + "Scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	page.add_child(scroll)

	var options_list := VBoxContainer.new()
	options_list.name = page_name + "Options"
	options_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options_list.add_theme_constant_override("separation", 4)
	scroll.add_child(options_list)
	return {"page": page, "list": options_list}


func _create_phone_destination_button(
	parent: VBoxContainer,
	button_name: String,
	title_text: String,
	detail_text: String,
	action: Callable
) -> Button:
	var button := Button.new()
	button.name = button_name
	button.text = title_text if detail_text.is_empty() else title_text + "\n" + detail_text
	button.custom_minimum_size = Vector2(0.0, 43.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_style_phone_small_button(button)
	button.add_theme_font_size_override("font_size", 9)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _make_phone_status_bar(node_name: String) -> Control:
	var status_bar := HBoxContainer.new()
	status_bar.name = node_name
	status_bar.custom_minimum_size.y = 15.0
	var clock := Label.new()
	clock.name = node_name + "Clock"
	clock.text = "%02d:%02d" % [
		int(Time.get_datetime_dict_from_system().get("hour", 9)),
		int(Time.get_datetime_dict_from_system().get("minute", 41))
	]
	clock.add_theme_font_size_override("font_size", 8)
	clock.add_theme_color_override("font_color", Color("#D5E0E8"))
	status_bar.add_child(clock)

	var status_spacer := Control.new()
	status_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_bar.add_child(status_spacer)

	var indicators := Label.new()
	indicators.name = node_name + "Indicators"
	indicators.text = "●  ▮  ▰"
	indicators.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	indicators.add_theme_font_size_override("font_size", 8)
	indicators.add_theme_color_override("font_color", Color("#D5E0E8"))
	status_bar.add_child(indicators)
	return status_bar


func _style_phone_app_icon(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#245E68")
		style.border_color = Color("#71CFCC")
		style.set_border_width_all(1)
		style.set_corner_radius_all(18)
		if state == "hover":
			style.bg_color = Color("#2E7880")
		elif state == "pressed":
			style.bg_color = Color("#174A54")
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color("#F0FFFF"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)


func _style_phone_small_button(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#1B2A37")
		style.border_color = Color("#34495A")
		style.set_border_width_all(1)
		style.set_corner_radius_all(8)
		if state == "hover":
			style.bg_color = Color("#263C4D")
		elif state == "pressed":
			style.bg_color = Color("#315268")
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color("#EDF4F8"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)


func _open_phone_app(app_id: String) -> void:
	if not is_instance_valid(phone_home_view) or not is_instance_valid(phone_screen_ui):
		return
	phone_home_view.visible = false
	for view_id in phone_app_views.keys():
		var app_view := phone_app_views[view_id] as Control
		if is_instance_valid(app_view):
			app_view.visible = str(view_id) == app_id
	phone_screen_ui.set_meta("active_app", app_id.capitalize())


func _launch_phone_feature_app(app_id: String) -> void:
	_open_phone_app(app_id)


func _launch_office_shortcut() -> void:
	_open_phone_app("explore")
	if not _is_campus_host:
		return
	const office_parcel_id := "LAND-02"
	var office_section_index := -1
	var parcels: Variant = _get_host_property("land_parcels", [])
	if parcels is Array:
		for parcel_value in parcels:
			if parcel_value is Dictionary and str(parcel_value.get("id", "")) == office_parcel_id:
				office_section_index = int(parcel_value.get("section_index", -1))
				break
	if office_section_index < 0 or not bool(host.call("_is_land_parcel_accessible", office_parcel_id)):
		host.set_meta("last_locked_land_request", office_parcel_id)
		if is_instance_valid(explore_status_label):
			explore_status_label.text = "ACCESS RESTRICTED: %s is not acquired. Its entrance gate is locked." % office_parcel_id
		return
	_request_plot(office_section_index)


func _launch_explore_app() -> void:
	_open_phone_app("explore")
	_refresh_explore_section_buttons()
	if not is_instance_valid(explore_status_label):
		return
	if _is_campus_host:
		explore_status_label.text = "LAND-01 is your starter compound. 31 other plots remain visible and gated."
	else:
		explore_status_label.text = "Select one of the thirty world plots to travel there."


func _launch_worksite_app() -> void:
	_request_worksite_launch("create")


func _launch_research_app() -> void:
	_request_research_launch("hub")


func _request_project_launch() -> void:
	_close_phone_for_external_scene()
	project_launch_requested.emit()


func _launch_staffs_app() -> void:
	_request_staff_launch("hub")


func _return_to_phone_home() -> void:
	if not is_instance_valid(phone_home_view) or not is_instance_valid(phone_screen_ui):
		return
	for view_id in phone_app_views.keys():
		var app_view := phone_app_views[view_id] as Control
		if is_instance_valid(app_view):
			app_view.visible = false
	phone_home_view.visible = true
	phone_screen_ui.set_meta("active_app", "home")


func _close_phone_for_external_scene() -> void:
	_return_to_phone_home()
	if is_instance_valid(phone_device):
		phone_device.visible = false
		phone_device.set_meta("phone_open", false)
	if is_instance_valid(phone_screen_ui):
		phone_screen_ui.visible = false
	if is_instance_valid(phone_button):
		phone_button.tooltip_text = "Open phone"
		phone_button.set_meta("phone_open", false)


func _request_worksite_launch(worksite_id: String) -> void:
	if worksite_id != "create":
		return
	_close_phone_for_external_scene()
	worksite_launch_requested.emit(worksite_id)


func _request_research_launch(research_id: String) -> void:
	if not ["hub", "phone", "camera", "processor"].has(research_id):
		return
	_close_phone_for_external_scene()
	research_launch_requested.emit(research_id)


func _request_staff_launch(staff_screen_id: String) -> void:
	if staff_screen_id != "hub":
		return
	_close_phone_for_external_scene()
	staff_launch_requested.emit(staff_screen_id)



func _build_phone_button_icon(button: Button) -> void:
	var icon_frame := Panel.new()
	icon_frame.name = "PhoneButtonIcon"
	icon_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_frame.position = Vector2(18.0, 11.0)
	icon_frame.size = Vector2(18.0, 32.0)
	icon_frame.add_theme_stylebox_override(
		"panel",
		_make_phone_style(Color("#171a1d"), Color("#e4e8e1"), 1, 4)
	)
	button.add_child(icon_frame)

	var icon_screen := Panel.new()
	icon_screen.name = "PhoneButtonIconScreen"
	icon_screen.position = Vector2(3.0, 4.0)
	icon_screen.size = Vector2(12.0, 23.0)
	icon_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_screen.add_theme_stylebox_override(
		"panel",
		_make_phone_style(Color("#050606"), Color("#050606"), 0, 2)
	)
	icon_frame.add_child(icon_screen)


func _style_phone_button(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.025, 0.035, 0.030, 0.84)
		style.border_color = Color(0.86, 0.90, 0.84, 0.64)
		style.set_border_width_all(1)
		style.set_corner_radius_all(14)
		if state == "hover":
			style.bg_color = Color(0.12, 0.16, 0.13, 0.96)
		elif state == "pressed":
			style.bg_color = Color(0.20, 0.24, 0.19, 0.98)
		button.add_theme_stylebox_override(state, style)


func _make_phone_style(
	background_color: Color,
	border_color: Color,
	border_width: int,
	corner_radius: int
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background_color
	style.border_color = border_color
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(corner_radius)
	return style


func _layout_phone_controls() -> void:
	if not is_instance_valid(overlay_root) or phone_control_buttons.size() != 4 or not is_instance_valid(phone_device):
		return

	var viewport_size := overlay_root.size
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		viewport_size = get_viewport().get_visible_rect().size
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		return

	# Let the handset nearly touch both landscape screen edges while
	# retaining a tiny two-pixel safety margin against clipping.
	var phone_height := minf(viewport_size.y * PHONE_BODY_HEIGHT_RATIO, viewport_size.y - PHONE_BODY_EDGE_MARGIN * 2.0)
	var desired_phone_width := phone_height * PHONE_BODY_ASPECT_RATIO
	var available_phone_width := maxf(
		96.0,
		viewport_size.x - PHONE_BODY_LEFT_CLEARANCE - PHONE_BUTTON_SIZE.x - PHONE_BODY_EDGE_MARGIN * 2.0 - PHONE_BODY_BUTTON_GAP
	)
	var phone_width := minf(desired_phone_width, available_phone_width)
	phone_height = phone_width / PHONE_BODY_ASPECT_RATIO

	var button_column_x := viewport_size.x - PHONE_BUTTON_SIZE.x - PHONE_BODY_EDGE_MARGIN
	var stack_gap := minf(
		PHONE_BUTTON_STACK_GAP,
		maxf(0.0, (viewport_size.y - PHONE_BUTTON_SIZE.y * 4.0 - PHONE_BODY_EDGE_MARGIN * 2.0) / 3.0)
	)
	var stack_height := PHONE_BUTTON_SIZE.y * 4.0 + stack_gap * 3.0
	var stack_top := (viewport_size.y - stack_height) * 0.5
	for button_index in range(phone_control_buttons.size()):
		var control_button := phone_control_buttons[button_index]
		control_button.size = PHONE_BUTTON_SIZE
		control_button.position = Vector2(
			button_column_x,
			stack_top + float(button_index) * (PHONE_BUTTON_SIZE.y + stack_gap)
		)

	phone_device.size = Vector2(phone_width, phone_height)
	phone_device.position = Vector2(
		button_column_x - PHONE_BODY_BUTTON_GAP - phone_width,
		(viewport_size.y - phone_height) * 0.5
	)
	if is_instance_valid(phone_screen_ui):
		phone_screen_ui.position = phone_device.position + Vector2(phone_width * 0.055, phone_height * 0.045)
		phone_screen_ui.size = Vector2(phone_width * 0.89, phone_height * 0.91)
		phone_screen_ui.add_theme_stylebox_override(
			"panel",
			_make_phone_style(Color("#101923"), Color("#273847"), 1, roundi(phone_screen_ui.size.y * 0.085))
		)
	phone_device.set_meta("phone_aspect_ratio", PHONE_BODY_ASPECT_RATIO)
	phone_device.set_meta("screen_height_ratio", phone_height / viewport_size.y)
	phone_device.set_meta("phone_left_of_control_stack", true)
	phone_device.set_meta("control_button_count", phone_control_buttons.size())


func _toggle_phone() -> void:
	if not is_instance_valid(phone_device):
		return
	_stop_host_sprinting()
	phone_device.visible = not phone_device.visible
	if is_instance_valid(phone_screen_ui):
		phone_screen_ui.visible = phone_device.visible
	phone_button.tooltip_text = "Close phone" if phone_device.visible else "Open phone"
	phone_button.set_meta("phone_open", phone_device.visible)
	phone_device.set_meta("screen_powered", true)
