extends RefCounted
## Original, walk-in security buildings assembled from native Godot geometry.
## Every design has a real floor plan, doorway, collision walls, windows and fit-out.

const DESIGNS := [
	{"id":"standard_security_post","name":"Standard Security Post","descriptor":"LEVEL 1 COMPACT GUARDHOUSE","price":8000000,"duration_days":25,"width":4.8,"depth":4.2,"wall_height":2.65,"accent":"#B58A55","wall":"#C9C8C0","roof":"#30383D","description":"A small single-storey guardhouse with a sheltered entrance, viewing windows, a working desk and a hinged user-operated door."},
	{"id":"modern_security_post","name":"Modern Security Post","descriptor":"CONTEMPORARY GLASS & CONCRETE","price":15000000,"duration_days":35,"width":10.5,"depth":8.5,"wall_height":3.5,"accent":"#BD9A67","wall":"#D6D8D7","roof":"#28343A","description":"A contemporary guard post with a clean concrete shell, broad windows, reception workspace and a private staff room."},
	{"id":"executive_security_building","name":"Executive Security Building","descriptor":"PREMIUM ENTRANCE FACILITY","price":28000000,"duration_days":45,"width":13.0,"depth":10.0,"wall_height":3.8,"accent":"#C4A16A","wall":"#D9D2C5","roof":"#343B40","description":"A larger entrance facility with reception, supervisor office, staff rest area, secure storage and premium architectural finishes."},
	{"id":"high_security_facility","name":"High-Security Facility","descriptor":"REINFORCED ACCESS CONTROL","price":45000000,"duration_days":60,"width":15.0,"depth":11.5,"wall_height":4.0,"accent":"#8B9BA3","wall":"#9DA7AA","roof":"#263139","description":"A reinforced security facility with controlled-access lobby, protected operations room, secure doors and high-level perimeter glazing."},
	{"id":"advanced_surveillance_centre","name":"Advanced Surveillance Centre","descriptor":"CCTV & MONITORING OPERATIONS","price":65000000,"duration_days":75,"width":17.0,"depth":12.5,"wall_height":4.2,"accent":"#6FA7B2","wall":"#C4D0D1","roof":"#26343B","description":"A walk-in surveillance centre with a dedicated multi-screen monitoring wall, operator consoles, briefing desk and equipment room."},
	{"id":"command_control_centre","name":"Command & Control Centre","descriptor":"CAMPUS SECURITY HEADQUARTERS","price":95000000,"duration_days":90,"width":19.0,"depth":14.0,"wall_height":4.6,"accent":"#B59A70","wall":"#D3D2CA","roof":"#252E35","description":"A substantial command facility with a reception lobby, multi-operator control room, briefing area, secure equipment room and executive office."}
]

static func get_designs() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for design in DESIGNS:
		result.append(design.duplicate(true))
	return result


static func get_design(design_id: String) -> Dictionary:
	for design in DESIGNS:
		if str(design.get("id", "")) == design_id:
			return design.duplicate(true)
	return {}


static func create_building_model(design_id: String, progress_ratio: float = 1.0, under_construction: bool = false) -> Node3D:
	var design: Dictionary = get_design(design_id)
	if design.is_empty():
		return null
	if design_id == "standard_security_post":
		return _create_level_one_guardhouse(design, progress_ratio, under_construction)
	var root := Node3D.new()
	root.name = "SecurityBuilding_" + design_id
	root.set_meta("security_building_design_id", design_id)
	root.set_meta("security_building_name", str(design["name"]))
	root.set_meta("actual_walk_in_building", true)
	root.set_meta("real_floor_plan", true)
	root.set_meta("doorway_clear_width_metres", 1.55)
	root.set_meta("construction_state", "under_construction" if under_construction else "completed")
	root.set_meta("construction_progress", clampf(progress_ratio, 0.0, 1.0))
	root.set_meta("interior_accessible", progress_ratio >= 0.50)

	var width := float(design["width"])
	var depth := float(design["depth"])
	var wall_height := float(design["wall_height"])
	var wall_material := _material(Color(str(design["wall"])), 0.88)
	var accent_material := _material(Color(str(design["accent"])), 0.72, 0.12)
	var roof_material := _material(Color(str(design["roof"])), 0.84, 0.08)
	var dark_material := _material(Color("#20292E"), 0.48, 0.18)
	var glass_material := StandardMaterial3D.new()
	glass_material.albedo_color = Color("#17232D")
	glass_material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	glass_material.metallic = 0.78
	glass_material.roughness = 0.12
	glass_material.clearcoat_enabled = true
	glass_material.clearcoat = 0.92
	glass_material.clearcoat_roughness = 0.06
	glass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var floor_material := _material(Color("#777B78"), 0.94)
	var interior_material := _material(Color("#D9D3C8"), 0.92)

	var site := _stage(root, "Stage_SitePreparation")
	site.set_meta("construction_stage", "site_preparation")
	for x in [-width * 0.5 - 1.7, width * 0.5 + 1.7]:
		for z in [-depth * 0.5 - 1.7, depth * 0.5 + 1.7]:
			_add_box(site, "SurveyPeg", Vector3(0.12, 0.7, 0.12), Vector3(x, 0.35, z), accent_material)
	# Keep front survey cones inside the same fence stand-off as the building.
	_add_safety_cone(site, Vector3(-width * 0.5 - 2.4, 0.0, -depth * 0.5 - 1.3), accent_material)
	_add_safety_cone(site, Vector3(width * 0.5 + 2.4, 0.0, -depth * 0.5 - 1.3), accent_material)

	var foundation := _stage(root, "Stage_Foundations")
	foundation.set_meta("construction_stage", "foundation_and_floor")
	_add_solid_box(foundation, "ReinforcedFoundation", Vector3(width + 0.48, 0.06, depth + 0.48), Vector3(0.0, 0.03, 0.0), _material(Color("#777B7B"), 0.94))
	_add_solid_box(foundation, "InteriorFloor", Vector3(width - 0.30, 0.02, depth - 0.30), Vector3(0.0, 0.07, 0.0), floor_material)
	_add_box(foundation, "EntranceThreshold", Vector3(1.9, 0.02, 0.75), Vector3(0.0, 0.07, -depth * 0.5 - 0.32), accent_material)
	var entry_ramp := StaticBody3D.new()
	entry_ramp.name = "AccessibleEntryRamp_CollisionBody"
	entry_ramp.position = Vector3(0.0, 0.04, -depth * 0.5 - 0.56)
	entry_ramp.rotation.x = -atan(0.08 / 1.12)
	var ramp_visual := MeshInstance3D.new()
	ramp_visual.name = "AccessibleEntryRamp"
	var ramp_mesh := BoxMesh.new()
	ramp_mesh.size = Vector3(1.9, 0.08, 1.12)
	ramp_visual.mesh = ramp_mesh
	ramp_visual.material_override = accent_material
	entry_ramp.add_child(ramp_visual)
	var ramp_collision := CollisionShape3D.new()
	var ramp_shape := BoxShape3D.new()
	ramp_shape.size = Vector3(1.9, 0.08, 1.12)
	ramp_collision.shape = ramp_shape
	entry_ramp.add_child(ramp_collision)
	foundation.add_child(entry_ramp)

	var structure := _stage(root, "Stage_Structure")
	structure.set_meta("construction_stage", "frame_and_masonry")
	var wall_y := 0.08 + wall_height * 0.5
	var front_z := -depth * 0.5 + 0.12
	var back_z := depth * 0.5 - 0.12
	var side_x := width * 0.5 - 0.12
	var wall_thickness := 0.24
	var door_width := 1.55
	var side_width := (width - door_width) * 0.5
	_add_front_wall_section(structure, "FrontLeft", -width * 0.5, -door_width * 0.5, side_width, width * 0.5 - door_width * 0.5, wall_height, wall_thickness, front_z, wall_material, glass_material, accent_material)
	_add_front_wall_section(structure, "FrontRight", door_width * 0.5, width * 0.5, side_width, width * 0.5 - door_width * 0.5, wall_height, wall_thickness, front_z, wall_material, glass_material, accent_material)
	_add_solid_box(structure, "FrontDoorHeader", Vector3(door_width, 0.54, wall_thickness), Vector3(0.0, 0.08 + wall_height - 0.27, front_z), accent_material)
	_add_solid_box(structure, "RearWall", Vector3(width, wall_height, wall_thickness), Vector3(0.0, wall_y, back_z), wall_material)
	_add_side_wall_with_windows(structure, "West", -side_x, depth, wall_height, wall_thickness, wall_material, glass_material, accent_material)
	_add_side_wall_with_windows(structure, "East", side_x, depth, wall_height, wall_thickness, wall_material, glass_material, accent_material)
	for x in [-width * 0.5 + 0.35, width * 0.5 - 0.35]:
		_add_solid_box(structure, "FacadePier", Vector3(0.42, wall_height + 0.18, 0.42), Vector3(x, wall_y, front_z - 0.03), accent_material)
	_add_solid_box(structure, "InteriorPartitionLeft", Vector3(width * 0.40, 2.5, 0.16), Vector3(-width * 0.30, 1.33, 0.65), interior_material)
	_add_solid_box(structure, "InteriorPartitionRight", Vector3(width * 0.40, 2.5, 0.16), Vector3(width * 0.30, 1.33, 0.65), interior_material)
	_add_solid_box(structure, "InteriorPartitionHeader", Vector3(width * 0.20, 0.34, 0.16), Vector3(0.0, 2.81, 0.65), interior_material)

	var roof := _stage(root, "Stage_Roof")
	roof.set_meta("construction_stage", "roofing_and_canopy")
	_add_solid_box(roof, "RoofDeck", Vector3(width + 0.8, 0.32, depth + 0.8), Vector3(0.0, 0.08 + wall_height + 0.16, 0.0), roof_material)
	_add_box(roof, "FrontCanopy", Vector3(width * 0.58, 0.18, 1.8), Vector3(0.0, 0.08 + wall_height - 0.04, -depth * 0.5 - 0.82), accent_material)
	for x in [-width * 0.5, width * 0.5]:
		_add_box(roof, "RoofParapet", Vector3(0.24, 0.42, depth + 0.45), Vector3(x, 0.08 + wall_height + 0.48, 0.0), accent_material)
	_add_box(roof, "RearParapet", Vector3(width + 0.45, 0.42, 0.24), Vector3(0.0, 0.08 + wall_height + 0.48, depth * 0.5), accent_material)

	var finish := _stage(root, "Stage_Finishing")
	finish.set_meta("construction_stage", "glazing_doors_electrical_and_fitout")
	_add_box(finish, "OpenDoorFrameLeft", Vector3(0.12, 2.55, 0.16), Vector3(-0.77, 1.355, front_z - 0.06), accent_material)
	_add_box(finish, "OpenDoorFrameRight", Vector3(0.12, 2.55, 0.16), Vector3(0.77, 1.355, front_z - 0.06), accent_material)
	_add_box(finish, "DoorHead", Vector3(1.66, 0.12, 0.16), Vector3(0.0, 3.02, front_z - 0.06), accent_material)
	_add_reception_desk(finish, Vector3(-width * 0.23, 0.08, -depth * 0.02), width, accent_material, dark_material)
	_add_chair(finish, Vector3(-width * 0.23, 0.08, depth * 0.16), dark_material)
	_add_workstation(finish, Vector3(width * 0.23, 0.08, depth * 0.13), accent_material, dark_material)
	_add_box(finish, "InteriorSkirting", Vector3(width - 0.45, 0.12, 0.08), Vector3(0.0, 0.18, depth * 0.5 - 0.45), accent_material)
	_add_box(finish, "ExteriorFacadeBand", Vector3(width + 0.25, 0.24, 0.18), Vector3(0.0, 0.08 + wall_height - 0.26, front_z - 0.16), accent_material)
	_add_interior_lights(finish, width, depth, wall_height)
	if design_id in ["advanced_surveillance_centre", "command_control_centre"]:
		_add_monitor_wall(finish, Vector3(0.0, 0.08, depth * 0.5 - 0.75), width, dark_material, accent_material)
		_add_operator_console(finish, Vector3(0.0, 0.08, 1.3), width, dark_material, accent_material)
	if design_id in ["executive_security_building", "high_security_facility", "command_control_centre"]:
		_add_side_room_fitout(finish, Vector3(width * 0.27, 0.08, depth * 0.5 - 1.8), dark_material, accent_material)

	var handover := _stage(root, "Stage_Handover")
	handover.set_meta("construction_stage", "inspection_and_handover")
	_add_box(handover, "BuildingNameplate", Vector3(minf(width * 0.52, 6.0), 0.48, 0.08), Vector3(0.0, 2.7, front_z - 0.20), dark_material)
	_add_box(handover, "NameplateAccent", Vector3(minf(width * 0.52, 6.0) - 0.16, 0.06, 0.03), Vector3(0.0, 2.7, front_z - 0.25), accent_material)
	for x in [-width * 0.5 - 1.8, width * 0.5 + 1.8]:
		_add_box(handover, "EntranceBollard", Vector3(0.22, 0.82, 0.22), Vector3(x, 0.41, -depth * 0.5 - 1.3), accent_material)

	_apply_stage_visibility(root, progress_ratio)
	root.set_meta("construction_phase", get_phase_for_progress(progress_ratio))
	root.set_meta("walk_in_access_state", "open_doorway_no_leaf_or_collision_blocker")
	return root


static func get_phase_for_progress(progress_ratio: float) -> String:
	var p := clampf(progress_ratio, 0.0, 1.0)
	if p < 0.10:
		return "site_preparation"
	if p < 0.25:
		return "foundation"
	if p < 0.50:
		return "structure"
	if p < 0.65:
		return "roofing"
	if p < 0.90:
		return "finishing"
	return "inspection_and_handover"


static func apply_construction_progress(root: Node3D, progress_ratio: float) -> void:
	if not is_instance_valid(root):
		return
	_apply_stage_visibility(root, progress_ratio)
	root.set_meta("construction_progress", clampf(progress_ratio, 0.0, 1.0))
	root.set_meta("construction_phase", get_phase_for_progress(progress_ratio))
	root.set_meta("interior_accessible", progress_ratio >= 0.50)


static func _stage(root: Node3D, stage_name: String) -> Node3D:
	var stage := Node3D.new()
	stage.name = stage_name
	root.add_child(stage)
	return stage


static func _apply_stage_visibility(root: Node3D, progress_ratio: float) -> void:
	var p := clampf(progress_ratio, 0.0, 1.0)
	# Each stage owns an explicit slice of the overall schedule. Its components
	# are revealed in authored order throughout that slice, not popped in as a
	# single finished shell at one threshold.
	var stage_windows := {
		"Stage_SitePreparation": Vector2(0.00, 0.10),
		"Stage_Foundations": Vector2(0.10, 0.25),
		"Stage_Structure": Vector2(0.25, 0.50),
		"Stage_Roof": Vector2(0.50, 0.65),
		"Stage_Finishing": Vector2(0.65, 0.90),
		"Stage_Handover": Vector2(0.90, 1.00)
	}
	for stage_name in stage_windows:
		var stage := root.get_node_or_null(str(stage_name)) as Node3D
		if not is_instance_valid(stage):
			continue
		var window: Vector2 = stage_windows[stage_name]
		var local_progress := clampf((p - window.x) / maxf(window.y - window.x, 0.001), 0.0, 1.0)
		var is_transient_site_preparation := str(stage_name) == "Stage_SitePreparation"
		var stage_in_schedule := p >= window.x and (not is_transient_site_preparation or p < window.y)
		var stage_components: Array[Node3D] = []
		for stage_child in stage.get_children():
			var component := stage_child as Node3D
			if not is_instance_valid(component) or component.name == "SharedCollisionBody":
				continue
			stage_components.append(component)
		var visible_count := ceili(float(stage_components.size()) * local_progress) if stage_in_schedule else 0
		stage.visible = visible_count > 0
		for child_index in range(stage_components.size()):
			var child := stage_components[child_index]
			var component_visible := child_index < visible_count
			child.visible = component_visible
			var shared_collision: CollisionShape3D = null
			if child.has_meta("security_shared_collision_shape"):
				shared_collision = child.get_meta("security_shared_collision_shape") as CollisionShape3D
			if is_instance_valid(shared_collision):
				shared_collision.disabled = not component_visible
			else:
				_set_collision_enabled(child, component_visible)


static func _set_collision_enabled(node: Node, enabled: bool) -> void:
	if node is CollisionShape3D:
		(node as CollisionShape3D).disabled = not enabled
	for child in node.get_children():
		_set_collision_enabled(child, enabled)


static func _get_or_create_stage_collision_body(parent: Node3D) -> StaticBody3D:
	var existing := parent.get_node_or_null("SharedCollisionBody") as StaticBody3D
	if is_instance_valid(existing):
		return existing
	var body := StaticBody3D.new()
	body.name = "SharedCollisionBody"
	body.collision_layer = 1
	body.collision_mask = 1
	body.set_meta("shared_building_stage_collision", true)
	parent.add_child(body)
	return body


static func _add_solid_box(parent: Node3D, node_name: String, size: Vector3, position: Vector3, material: Material) -> void:
	# All fixed box geometry in a construction stage shares one StaticBody3D.
	# Each component retains its own CollisionShape3D so staged construction
	# can enable/disable it independently without creating dozens of physics bodies.
	var body := _get_or_create_stage_collision_body(parent)
	var visual := MeshInstance3D.new()
	visual.name = node_name
	visual.mesh = _get_shared_unit_box_mesh()
	visual.scale = size
	visual.position = position
	visual.material_override = material
	parent.add_child(visual)

	var collision := CollisionShape3D.new()
	collision.name = node_name + "_Collision"
	collision.shape = _get_shared_unit_box_shape()
	collision.scale = size
	collision.position = position
	body.add_child(collision)
	visual.set_meta("security_shared_collision_shape", collision)


static func _add_box(parent: Node3D, node_name: String, size: Vector3, position: Vector3, material: Material) -> void:
	var visual := MeshInstance3D.new()
	visual.name = node_name
	visual.mesh = _get_shared_unit_box_mesh()
	visual.scale = size
	visual.position = position
	visual.material_override = material
	parent.add_child(visual)


static func _add_front_wall_section(
	parent: Node3D,
	section_name: String,
	section_min_x: float,
	section_max_x: float,
	section_width: float,
	_full_width: float,
	wall_height: float,
	thickness: float,
	z: float,
	wall_material: Material,
	glass_material: Material,
	frame_material: Material
) -> void:
	var window_width := minf(1.45, section_width * 0.48)
	var window_height := 1.10
	var lower_height := 1.12
	var window_y := 0.08 + lower_height + window_height * 0.5
	var window_x := (section_min_x + section_max_x) * 0.5
	_add_solid_box(parent, section_name + "LowerWall", Vector3(section_width, lower_height, thickness), Vector3(window_x, 0.08 + lower_height * 0.5, z), wall_material)
	_add_solid_box(parent, section_name + "UpperWall", Vector3(section_width, wall_height - lower_height - window_height, thickness), Vector3(window_x, 0.08 + lower_height + window_height + (wall_height - lower_height - window_height) * 0.5, z), wall_material)
	var window_min := window_x - window_width * 0.5
	var window_max := window_x + window_width * 0.5
	var left_pier_width := window_min - section_min_x
	var right_pier_width := section_max_x - window_max
	if left_pier_width > 0.05:
		_add_solid_box(parent, section_name + "WindowLeftPier", Vector3(left_pier_width, window_height, thickness), Vector3((section_min_x + window_min) * 0.5, window_y, z), wall_material)
	if right_pier_width > 0.05:
		_add_solid_box(parent, section_name + "WindowRightPier", Vector3(right_pier_width, window_height, thickness), Vector3((window_max + section_max_x) * 0.5, window_y, z), wall_material)
	_add_window_frame(parent, window_x, window_y, z - 0.14, window_width, window_height, glass_material, frame_material)


static func _add_side_wall_with_windows(parent: Node3D, side_name: String, x: float, depth: float, wall_height: float, thickness: float, wall_material: Material, glass_material: Material, frame_material: Material) -> void:
	var z_min := -depth * 0.5 + 0.12
	var z_max := depth * 0.5 - 0.12
	var window_width := 1.35
	var window_centres := [-depth * 0.19, depth * 0.19]
	var bottom_height := 1.12
	var window_height := 1.08
	_add_solid_box(parent, side_name + "WallLower", Vector3(thickness, bottom_height, depth), Vector3(x, 0.08 + bottom_height * 0.5, 0.0), wall_material)
	_add_solid_box(parent, side_name + "WallUpper", Vector3(thickness, wall_height - (bottom_height + window_height), depth), Vector3(x, 0.08 + bottom_height + window_height + (wall_height - bottom_height - window_height) * 0.5, 0.0), wall_material)
	var remaining_start := z_min
	for window_index in range(window_centres.size()):
		var centre := float(window_centres[window_index])
		var left_edge := centre - window_width * 0.5
		var right_edge := centre + window_width * 0.5
		var segment_length := left_edge - remaining_start
		if segment_length > 0.05:
			_add_solid_box(parent, side_name + "WallPier", Vector3(thickness, window_height, segment_length), Vector3(x, 0.08 + bottom_height + window_height * 0.5, (remaining_start + left_edge) * 0.5), wall_material)
		_add_window_frame(parent, x, 0.08 + bottom_height + window_height * 0.5, centre, window_width, window_height, glass_material, frame_material, true)
		remaining_start = right_edge
	var final_length := z_max - remaining_start
	if final_length > 0.05:
		_add_solid_box(parent, side_name + "WallPierEnd", Vector3(thickness, window_height, final_length), Vector3(x, 0.08 + bottom_height + window_height * 0.5, (remaining_start + z_max) * 0.5), wall_material)


static func _add_window_frame(parent: Node3D, x: float, y: float, z: float, width: float, height: float, glass_material: Material, frame_material: Material, side_window: bool = false) -> void:
	var pane_size := Vector3(0.045, height - 0.12, width - 0.12) if side_window else Vector3(width - 0.12, height - 0.12, 0.045)
	_add_solid_box(parent, "GlazedWindow", pane_size, Vector3(x, y, z), glass_material)
	var frame_depth := 0.12
	if side_window:
		_add_box(parent, "WindowFrame", Vector3(frame_depth, 0.10, width), Vector3(x, y + height * 0.5, z), frame_material)
		_add_box(parent, "WindowFrame", Vector3(frame_depth, 0.10, width), Vector3(x, y - height * 0.5, z), frame_material)
		_add_box(parent, "WindowFrame", Vector3(frame_depth, height, 0.10), Vector3(x, y, z - width * 0.5), frame_material)
		_add_box(parent, "WindowFrame", Vector3(frame_depth, height, 0.10), Vector3(x, y, z + width * 0.5), frame_material)
	else:
		_add_box(parent, "WindowFrame", Vector3(width, 0.10, frame_depth), Vector3(x, y + height * 0.5, z), frame_material)
		_add_box(parent, "WindowFrame", Vector3(width, 0.10, frame_depth), Vector3(x, y - height * 0.5, z), frame_material)
		_add_box(parent, "WindowFrame", Vector3(0.10, height, frame_depth), Vector3(x - width * 0.5, y, z), frame_material)
		_add_box(parent, "WindowFrame", Vector3(0.10, height, frame_depth), Vector3(x + width * 0.5, y, z), frame_material)
	_add_box(parent, "WindowMullion", Vector3(0.045, height - 0.08, frame_depth + 0.02) if not side_window else Vector3(frame_depth + 0.02, height - 0.08, 0.045), Vector3(x, y, z), frame_material)


static func _add_reception_desk(parent: Node3D, position: Vector3, width: float, accent: Material, dark: Material) -> void:
	var desk_width := minf(3.2, width * 0.34)
	_add_solid_box(parent, "ReceptionDeskBase", Vector3(desk_width, 0.88, 0.72), position + Vector3(0.0, 0.44, 0.0), dark)
	_add_box(parent, "ReceptionDeskCounter", Vector3(desk_width + 0.16, 0.10, 0.82), position + Vector3(0.0, 0.94, 0.0), accent)


static func _add_chair(parent: Node3D, position: Vector3, dark: Material) -> void:
	_add_solid_box(parent, "OfficeChairSeat", Vector3(0.62, 0.14, 0.62), position + Vector3(0.0, 0.58, 0.0), dark)
	_add_solid_box(parent, "OfficeChairBack", Vector3(0.62, 0.72, 0.14), position + Vector3(0.0, 0.95, 0.26), dark)
	_add_box(parent, "OfficeChairStem", Vector3(0.10, 0.44, 0.10), position + Vector3(0.0, 0.28, 0.0), dark)


static func _add_workstation(parent: Node3D, position: Vector3, accent: Material, dark: Material) -> void:
	_add_solid_box(parent, "WorkstationDesk", Vector3(1.8, 0.12, 0.82), position + Vector3(0.0, 0.82, 0.0), accent)
	_add_box(parent, "WorkstationLeg", Vector3(0.10, 0.78, 0.10), position + Vector3(-0.72, 0.39, 0.0), dark)
	_add_box(parent, "WorkstationLeg", Vector3(0.10, 0.78, 0.10), position + Vector3(0.72, 0.39, 0.0), dark)
	_add_box(parent, "MonitorScreen", Vector3(0.95, 0.58, 0.075), position + Vector3(0.0, 1.23, -0.18), dark)
	_add_box(parent, "MonitorStand", Vector3(0.10, 0.30, 0.10), position + Vector3(0.0, 1.02, -0.18), dark)


static func _add_monitor_wall(parent: Node3D, position: Vector3, width: float, dark: Material, accent: Material) -> void:
	var panel_width := minf(width * 0.72, 10.0)
	_add_box(parent, "SecurityMonitorWallBacking", Vector3(panel_width, 1.55, 0.18), position + Vector3(0.0, 2.0, 0.0), dark)
	for index in range(6):
		var col := index % 3
		var row := floori(float(index) / 3.0)
		var screen := MeshInstance3D.new()
		screen.name = "CCTVMonitor"
		var mesh := BoxMesh.new()
		mesh.size = Vector3(panel_width * 0.28, 0.55, 0.05)
		screen.mesh = mesh
		screen.position = position + Vector3((float(col) - 1.0) * panel_width * 0.32, 1.7 + float(1 - row) * 0.66, -0.12)
		screen.material_override = dark if index % 2 == 0 else accent
		parent.add_child(screen)


static func _add_operator_console(parent: Node3D, position: Vector3, width: float, dark: Material, accent: Material) -> void:
	_add_solid_box(parent, "ControlRoomConsole", Vector3(minf(width * 0.72, 9.0), 0.95, 1.0), position + Vector3(0.0, 0.08, 0.0), dark)
	for index in range(4):
		_add_box(parent, "OperatorDisplay", Vector3(1.1, 0.62, 0.08), position + Vector3((float(index) - 1.5) * 1.5, 1.35, -0.20), accent)


static func _add_side_room_fitout(parent: Node3D, position: Vector3, dark: Material, accent: Material) -> void:
	_add_solid_box(parent, "SecureStorageCabinet", Vector3(1.3, 2.0, 0.62), position + Vector3(1.7, 1.0, 0.0), dark)
	_add_solid_box(parent, "StaffLocker", Vector3(0.82, 1.8, 0.55), position + Vector3(-0.7, 0.9, 0.0), accent)


static func _add_interior_lights(parent: Node3D, width: float, depth: float, wall_height: float) -> void:
	for index in range(2):
		var light := OmniLight3D.new()
		light.name = "InteriorCeilingLight"
		light.position = Vector3((float(index) - 0.5) * width * 0.38, wall_height - 0.2, 0.0)
		light.light_color = Color("#FFF0D6")
		light.light_energy = 0.45
		light.omni_range = minf(width, depth) * 0.85
		light.shadow_enabled = false
		parent.add_child(light)


static func _add_safety_cone(parent: Node3D, position: Vector3, material: Material) -> void:
	var cone := MeshInstance3D.new()
	cone.name = "WorksiteCone"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.08
	mesh.bottom_radius = 0.24
	mesh.height = 0.62
	cone.mesh = mesh
	cone.position = position + Vector3.UP * 0.31
	cone.material_override = material
	parent.add_child(cone)


static func _material(color: Color, roughness: float = 0.84, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


static var _shared_unit_box_mesh: BoxMesh
static var _shared_unit_box_shape: BoxShape3D


static func _create_level_one_guardhouse(design: Dictionary, progress_ratio: float, under_construction: bool) -> Node3D:
	var width := float(design.get("width", 4.8))
	var depth := float(design.get("depth", 4.2))
	var wall_height := float(design.get("wall_height", 2.65))
	var progress := clampf(progress_ratio, 0.0, 1.0)
	var door_width := 0.96
	var door_height := 2.12
	var wall_thickness := 0.18
	var front_z := -depth * 0.5 + wall_thickness * 0.5
	var back_z := depth * 0.5 - wall_thickness * 0.5
	var side_x := width * 0.5 - wall_thickness * 0.5

	var wall_material := _material(Color("#C9C8C0"), 0.92)
	var trim_material := _material(Color("#B58A55"), 0.78, 0.08)
	var roof_material := _material(Color("#30383D"), 0.88)
	var dark_material := _material(Color("#252D32"), 0.68, 0.12)
	var glass_material := StandardMaterial3D.new()
	glass_material.albedo_color = Color("#17232D")
	glass_material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	glass_material.roughness = 0.12
	glass_material.metallic = 0.78
	glass_material.clearcoat_enabled = true
	glass_material.clearcoat = 0.92
	glass_material.clearcoat_roughness = 0.06
	glass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var floor_material := _material(Color("#777B78"), 0.96)

	var root := Node3D.new()
	root.name = "SecurityBuilding_standard_security_post"
	root.set_meta("security_building_design_id", "standard_security_post")
	root.set_meta("security_building_name", str(design.get("name", "Standard Security Post")))
	root.set_meta("security_building_level", 1)
	root.set_meta("blueprint_type", "compact_single_room_guardhouse")
	root.set_meta("actual_walk_in_building", true)
	root.set_meta("real_floor_plan", true)
	root.set_meta("doorway_clear_width_metres", door_width)
	root.set_meta("construction_state", "under_construction" if under_construction else "completed")
	root.set_meta("construction_progress", progress)
	root.set_meta("interior_accessible", progress >= 0.50)
	root.set_meta("shared_unit_box_mesh_reuse", true)
	root.set_meta("mesh_reuse_strategy", "one_cached_unit_box_mesh_for_guardhouse_boxes")
	root.set_meta("camera_lod_strategy", "near_detail_0_to_38m_far_silhouette_34_to_145m")
	root.set_meta("camera_lod_near_end_metres", 38.0)
	root.set_meta("camera_lod_far_begin_metres", 34.0)
	root.set_meta("camera_lod_far_end_metres", 145.0)
	root.set_meta("door_interaction_enabled", true)
	root.set_meta("door_open", false)

	var site := _stage(root, "Stage_SitePreparation")
	site.set_meta("construction_stage", "site_preparation")
	_add_level_one_box(site, "SurveyMarkerLeft", Vector3(0.08, 0.36, 0.08), Vector3(-width * 0.5 - 0.35, 0.18, -depth * 0.5 - 0.35), trim_material, true)
	_add_level_one_box(site, "SurveyMarkerRight", Vector3(0.08, 0.36, 0.08), Vector3(width * 0.5 + 0.35, 0.18, -depth * 0.5 - 0.35), trim_material, true)

	var foundation := _stage(root, "Stage_Foundations")
	foundation.set_meta("construction_stage", "foundation_and_floor")
	_add_level_one_solid_box(foundation, "ReinforcedFoundation", Vector3(width + 0.22, 0.12, depth + 0.22), Vector3(0.0, 0.02, 0.0), _material(Color("#777B7B"), 0.96), true)
	_add_level_one_solid_box(foundation, "InteriorFloor", Vector3(width - 0.20, 0.08, depth - 0.20), Vector3(0.0, 0.09, 0.0), floor_material, true)
	_add_level_one_solid_box(foundation, "AccessibleEntryRamp", Vector3(1.28, 0.07, 0.72), Vector3(0.0, 0.045, -depth * 0.5 - 0.34), trim_material, true)
	_add_level_one_box(foundation, "EntranceThreshold", Vector3(1.08, 0.035, 0.20), Vector3(0.0, 0.12, front_z - 0.10), dark_material, true)

	var structure := _stage(root, "Stage_Structure")
	structure.set_meta("construction_stage", "frame_and_masonry")
	var wall_bottom_y := 0.13
	var door_half := door_width * 0.5
	var front_side_width := (width - door_width) * 0.5
	var front_left_x := -width * 0.5 + front_side_width * 0.5
	var front_right_x := width * 0.5 - front_side_width * 0.5
	var lower_height := 0.98
	var window_height := 0.98
	var window_bottom_y := wall_bottom_y + lower_height
	var window_center_y := window_bottom_y + window_height * 0.5
	var upper_height := wall_height - lower_height - window_height
	var upper_center_y := wall_bottom_y + lower_height + window_height + upper_height * 0.5
	for side in ["Left", "Right"]:
		var centre_x := front_left_x if side == "Left" else front_right_x
		_add_level_one_solid_box(structure, "Front%sLowerWall" % side, Vector3(front_side_width, lower_height, wall_thickness), Vector3(centre_x, wall_bottom_y + lower_height * 0.5, front_z), wall_material, true)
		_add_level_one_solid_box(structure, "Front%sUpperWall" % side, Vector3(front_side_width, upper_height, wall_thickness), Vector3(centre_x, upper_center_y, front_z), wall_material, true)
		_add_level_one_window(structure, "Front%sWindow" % side, Vector3(minf(0.78, front_side_width - 0.28), 0.82, 0.055), Vector3(centre_x, window_center_y, front_z - 0.015), glass_material, trim_material)
	_add_level_one_solid_box(structure, "FrontDoorHeader", Vector3(door_width + 0.12, wall_height - door_height - 0.13, wall_thickness), Vector3(0.0, wall_bottom_y + door_height + (wall_height - door_height - 0.13) * 0.5, front_z), wall_material, true)
	_add_level_one_solid_box(structure, "RearWall", Vector3(width, wall_height, wall_thickness), Vector3(0.0, wall_bottom_y + wall_height * 0.5, back_z), wall_material, true)
	_add_level_one_solid_box(structure, "WestWall", Vector3(wall_thickness, wall_height, depth), Vector3(-side_x, wall_bottom_y + wall_height * 0.5, 0.0), wall_material, true)
	_add_level_one_solid_box(structure, "EastWall", Vector3(wall_thickness, wall_height, depth), Vector3(side_x, wall_bottom_y + wall_height * 0.5, 0.0), wall_material, true)
	_add_level_one_box(structure, "FrontFacadeBand", Vector3(width + 0.12, 0.16, 0.13), Vector3(0.0, wall_bottom_y + wall_height - 0.15, front_z - 0.12), trim_material, true)
	_add_level_one_box(structure, "SideWindowShade", Vector3(1.15, 0.10, 0.28), Vector3(side_x + 0.12, 1.78, 0.45), trim_material, true)

	# A deliberately plain, low-polygon far silhouette replaces close façade detail
	# when the camera moves away. Both LODs share the same cached unit box mesh.
	var far_lod := _stage(structure, "Far_LOD_Silhouette")
	far_lod.set_meta("camera_lod_role", "simplified_guardhouse_shell")
	far_lod.set_meta("visibility_range_begin_metres", 34.0)
	far_lod.set_meta("visibility_range_end_metres", 145.0)
	_add_level_one_box(far_lod, "FarFrontWall", Vector3(width, wall_height, wall_thickness), Vector3(0.0, wall_bottom_y + wall_height * 0.5, front_z), wall_material, false, 34.0, 145.0)
	_add_level_one_box(far_lod, "FarWestWall", Vector3(wall_thickness, wall_height, depth), Vector3(-side_x, wall_bottom_y + wall_height * 0.5, 0.0), wall_material, false, 34.0, 145.0)
	_add_level_one_box(far_lod, "FarEastWall", Vector3(wall_thickness, wall_height, depth), Vector3(side_x, wall_bottom_y + wall_height * 0.5, 0.0), wall_material, false, 34.0, 145.0)
	_add_level_one_box(far_lod, "FarRearWall", Vector3(width, wall_height, wall_thickness), Vector3(0.0, wall_bottom_y + wall_height * 0.5, back_z), wall_material, false, 34.0, 145.0)

	var roof := _stage(root, "Stage_Roof")
	roof.set_meta("construction_stage", "roofing_and_canopy")
	_add_level_one_solid_box(roof, "FlatRoofDeck", Vector3(width + 0.34, 0.18, depth + 0.34), Vector3(0.0, wall_bottom_y + wall_height + 0.10, 0.0), roof_material, true)
	_add_level_one_box(roof, "FrontCanopy", Vector3(2.10, 0.13, 0.82), Vector3(0.0, wall_bottom_y + wall_height - 0.03, -depth * 0.5 - 0.38), trim_material, true)
	_add_level_one_box(roof, "RoofFrontLip", Vector3(width + 0.28, 0.10, 0.12), Vector3(0.0, wall_bottom_y + wall_height + 0.18, -depth * 0.5 - 0.06), dark_material, true)
	_add_level_one_box(far_lod, "FarRoof", Vector3(width + 0.34, 0.18, depth + 0.34), Vector3(0.0, wall_bottom_y + wall_height + 0.10, 0.0), roof_material, false, 34.0, 145.0)

	var finish := _stage(root, "Stage_Finishing")
	finish.set_meta("construction_stage", "glazing_doors_electrical_and_fitout")
	_add_level_one_box(finish, "OpenDoorFrameLeft", Vector3(0.09, door_height + 0.08, 0.18), Vector3(-door_half - 0.045, wall_bottom_y + (door_height + 0.08) * 0.5, front_z - 0.035), trim_material, true)
	_add_level_one_box(finish, "OpenDoorFrameRight", Vector3(0.09, door_height + 0.08, 0.18), Vector3(door_half + 0.045, wall_bottom_y + (door_height + 0.08) * 0.5, front_z - 0.035), trim_material, true)
	_add_level_one_box(finish, "DoorHead", Vector3(door_width + 0.18, 0.09, 0.18), Vector3(0.0, wall_bottom_y + door_height + 0.04, front_z - 0.035), trim_material, true)

	var hinge := Node3D.new()
	hinge.name = "DoorHinge"
	hinge.position = Vector3(-door_half, wall_bottom_y, front_z - 0.12)
	hinge.set_meta("door_open", false)
	hinge.set_meta("door_open_angle_radians", -PI * 0.5)
	hinge.set_meta("door_closed_angle_radians", 0.0)
	hinge.set_meta("door_swings_inward", true)
	hinge.set_meta("door_animation_seconds", 0.32)
	var door_leaf := AnimatableBody3D.new()
	door_leaf.name = "DoorLeaf"
	door_leaf.position = Vector3(door_half, door_height * 0.5, 0.0)
	door_leaf.collision_layer = 1
	door_leaf.collision_mask = 1
	var door_mesh := MeshInstance3D.new()
	door_mesh.name = "DoorPanel"
	door_mesh.mesh = _get_shared_unit_box_mesh()
	door_mesh.scale = Vector3(door_width, door_height, 0.075)
	door_mesh.material_override = dark_material
	door_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	door_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	door_mesh.visibility_range_end = 38.0
	door_leaf.add_child(door_mesh)
	var door_collision := CollisionShape3D.new()
	door_collision.name = "DoorCollision"
	door_collision.shape = _get_shared_unit_box_shape()
	door_collision.scale = Vector3(door_width, door_height, 0.075)
	door_leaf.add_child(door_collision)
	hinge.add_child(door_leaf)
	finish.add_child(hinge)

	_add_level_one_box(finish, "InteriorSecurityDesk", Vector3(1.22, 0.76, 0.52), Vector3(-0.82, 0.53, 0.30), trim_material, true)
	_add_level_one_box(finish, "DeskWorkSurface", Vector3(1.30, 0.07, 0.56), Vector3(-0.82, 0.94, 0.30), dark_material, true)
	_add_level_one_box(finish, "GuardChairSeat", Vector3(0.46, 0.12, 0.46), Vector3(-0.82, 0.56, 1.15), dark_material, true)
	_add_level_one_box(finish, "GuardChairBack", Vector3(0.46, 0.58, 0.10), Vector3(-0.82, 0.88, 1.34), dark_material, true)
	_add_level_one_box(finish, "SecurityMonitor", Vector3(0.32, 0.22, 0.055), Vector3(-0.82, 1.10, 0.10), dark_material, true)
	_add_level_one_box(finish, "ExteriorCameraHousingFront", Vector3(0.20, 0.13, 0.22), Vector3(width * 0.5 - 0.20, wall_bottom_y + wall_height - 0.42, front_z - 0.18), dark_material, true)
	_add_level_one_box(finish, "ExteriorCameraLensFront", Vector3(0.08, 0.08, 0.05), Vector3(width * 0.5 - 0.20, wall_bottom_y + wall_height - 0.42, front_z - 0.30), glass_material, true)
	_add_level_one_box(finish, "ExteriorWallLight", Vector3(0.16, 0.22, 0.12), Vector3(-width * 0.5 + 0.20, wall_bottom_y + wall_height - 0.42, front_z - 0.18), trim_material, true)
	_add_level_one_box(finish, "InteriorSkirting", Vector3(width - 0.40, 0.08, 0.06), Vector3(0.0, 0.17, back_z - 0.10), trim_material, true)
	var interior_light := OmniLight3D.new()
	interior_light.name = "GuardhouseInteriorLight"
	interior_light.position = Vector3(0.0, wall_bottom_y + wall_height - 0.12, 0.35)
	interior_light.light_color = Color("#FFF0D6")
	interior_light.light_energy = 0.34
	interior_light.omni_range = 5.5
	interior_light.shadow_enabled = false
	finish.add_child(interior_light)

	var handover := _stage(root, "Stage_Handover")
	handover.set_meta("construction_stage", "inspection_and_handover")
	_add_level_one_box(handover, "BuildingNameplate", Vector3(1.55, 0.22, 0.045), Vector3(0.0, 2.35, front_z - 0.16), dark_material, true)
	_add_level_one_box(handover, "NameplateTrim", Vector3(1.36, 0.035, 0.025), Vector3(0.0, 2.20, front_z - 0.18), trim_material, true)

	_apply_stage_visibility(root, progress)
	root.set_meta("construction_phase", get_phase_for_progress(progress))
	root.set_meta("walk_in_access_state", "operable_hinged_door")
	root.set_meta("interactive_door_node_path", NodePath("Stage_Finishing/DoorHinge"))
	root.set_meta("far_lod_node_path", NodePath("Stage_Structure/Far_LOD_Silhouette"))
	root.set_meta("guardhouse_mesh_instance_count", root.find_children("*", "MeshInstance3D", true, false).size())
	return root


static func _get_shared_unit_box_mesh() -> BoxMesh:
	if _shared_unit_box_mesh == null:
		_shared_unit_box_mesh = BoxMesh.new()
		_shared_unit_box_mesh.size = Vector3.ONE
		_shared_unit_box_mesh.subdivide_depth = 0
		_shared_unit_box_mesh.subdivide_height = 0
		_shared_unit_box_mesh.subdivide_width = 0
	return _shared_unit_box_mesh


static func _get_shared_unit_box_shape() -> BoxShape3D:
	if _shared_unit_box_shape == null:
		_shared_unit_box_shape = BoxShape3D.new()
		_shared_unit_box_shape.size = Vector3.ONE
	return _shared_unit_box_shape


static func _add_level_one_box(
	parent: Node3D,
	node_name: String,
	size: Vector3,
	position: Vector3,
	material: Material,
	near_detail: bool = true,
	lod_begin: float = 0.0,
	lod_end: float = 38.0
) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	mesh_instance.mesh = _get_shared_unit_box_mesh()
	mesh_instance.scale = size
	mesh_instance.position = position
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mesh_instance.visibility_range_begin = lod_begin if not near_detail else 0.0
	mesh_instance.visibility_range_end = lod_end if not near_detail else 38.0
	parent.add_child(mesh_instance)
	return mesh_instance


static func _add_level_one_solid_box(
	parent: Node3D,
	node_name: String,
	size: Vector3,
	position: Vector3,
	material: Material,
	near_detail: bool = true
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name + "_CollisionBody"
	body.position = position
	body.collision_layer = 1
	body.collision_mask = 1
	_add_level_one_box(body, node_name, size, Vector3.ZERO, material, near_detail)
	var collision := CollisionShape3D.new()
	collision.name = node_name + "_Collision"
	collision.shape = _get_shared_unit_box_shape()
	collision.scale = size
	body.add_child(collision)
	parent.add_child(body)
	return body


static func _add_level_one_window(
	parent: Node3D,
	window_name: String,
	pane_size: Vector3,
	position: Vector3,
	glass_material: Material,
	frame_material: Material
) -> void:
	var glass_body := StaticBody3D.new()
	glass_body.name = "GlazedWindow_CollisionBody" if window_name == "FrontLeftWindow" else window_name + "_Glazing_CollisionBody"
	glass_body.position = position
	glass_body.collision_layer = 1
	glass_body.collision_mask = 1
	_add_level_one_box(glass_body, window_name + "Pane", pane_size, Vector3.ZERO, glass_material, true)
	var glass_collision := CollisionShape3D.new()
	glass_collision.name = "GlazingCollision"
	glass_collision.shape = _get_shared_unit_box_shape()
	glass_collision.scale = pane_size
	glass_body.add_child(glass_collision)
	parent.add_child(glass_body)
	var x_offset := pane_size.x * 0.5 + 0.055
	var y_offset := pane_size.y * 0.5 + 0.055
	_add_level_one_box(parent, window_name + "FrameTop", Vector3(pane_size.x + 0.14, 0.07, 0.12), position + Vector3(0.0, y_offset, 0.0), frame_material)
	_add_level_one_box(parent, window_name + "FrameBottom", Vector3(pane_size.x + 0.14, 0.07, 0.12), position - Vector3(0.0, y_offset, 0.0), frame_material)
	_add_level_one_box(parent, window_name + "FrameLeft", Vector3(0.07, pane_size.y + 0.14, 0.12), position - Vector3(x_offset, 0.0, 0.0), frame_material)
	_add_level_one_box(parent, window_name + "FrameRight", Vector3(0.07, pane_size.y + 0.14, 0.12), position + Vector3(x_offset, 0.0, 0.0), frame_material)
