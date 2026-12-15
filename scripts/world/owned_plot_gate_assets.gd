extends RefCounted

const ArchitecturalGlassLibrary = preload("res://scripts/world/architectural_glass_library.gd")
## Four independent, original campus entrance gate designs.
## Geometry is authored with lightweight Godot meshes; no external packs or realtime shadows.

const DESIGNS := [
	{"id":"standard","name":"Standard Gate","descriptor":"COMMERCIAL STEEL ENTRANCE","description":"A practical double-leaf commercial entrance with powder-coated steel framing, close-spaced pickets and reinforced support pillars.","price":5000,"duration_days":15},
	{"id":"modern","name":"Modern Gate","descriptor":"CONTEMPORARY SLATTED ENTRANCE","description":"A contemporary steel entrance with horizontal blades, slim structural framing and integrated architectural lighting accents.","price":8000,"duration_days":20},
	{"id":"premium","name":"Premium Gate","descriptor":"ARCHITECTURAL CORPORATE ENTRANCE","description":"A custom architectural entrance with stone-clad piers, warm metal accents and refined horizontal gate panels.","price":12000,"duration_days":25},
	{"id":"high_security","name":"High-Security Gate","descriptor":"REINFORCED SECURITY ENTRANCE","description":"A reinforced industrial entrance with heavy steel framing, dense vertical security bars and robust support columns.","price":15000,"duration_days":30}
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


static func create_gate_model(design_id: String, leaves_open: bool = false) -> Node3D:
	var design := get_design(design_id)
	if design.is_empty():
		return null

	var root := Node3D.new()
	root.name = "GateModel_" + design_id
	root.set_meta("gate_design_id", design_id)
	root.set_meta("gate_design_name", str(design.get("name", "")))
	root.set_meta("gate_asset_geometry", "native_godot_low_overhead_architectural_meshes")
	root.set_meta("gate_leaves_open", leaves_open)
	root.set_meta("gate_leaf_count", 2)

	var steel := _material(Color("#35434A"), 0.42, 0.78)
	var steel_light := _material(Color("#718087"), 0.30, 0.84)
	var dark_steel := _material(Color("#202B30"), 0.48, 0.72)
	var concrete := _material(Color("#8B8C84"), 0.91, 0.0)
	var stone := _material(Color("#A59F91"), 0.86, 0.05)
	var bronze := _material(Color("#B58A53"), 0.30, 0.72)
	var glass: Material = ArchitecturalGlassLibrary.create_material()
	var dark_panel := _material(Color("#263238"), 0.48, 0.56)

	# Independent reinforced foundations and architectural piers.
	_box(root, "LeftFoundation", Vector3(0.78, 0.24, 0.82), Vector3(-3.61, 0.12, 0.0), concrete)
	_box(root, "RightFoundation", Vector3(0.78, 0.24, 0.82), Vector3(3.61, 0.12, 0.0), concrete)

	var pillar_material := concrete
	var pillar_size := Vector3(0.54, 2.55, 0.62)
	if design_id == "premium":
		pillar_material = stone
		pillar_size = Vector3(0.60, 2.75, 0.80)
	elif design_id == "high_security":
		pillar_material = dark_steel
		pillar_size = Vector3(0.58, 2.65, 0.72)
	_box(root, "LeftEntrancePillar", pillar_size, Vector3(-3.70, pillar_size.y * 0.5 + 0.18, 0.0), pillar_material)
	_box(root, "RightEntrancePillar", pillar_size, Vector3(3.70, pillar_size.y * 0.5 + 0.18, 0.0), pillar_material)

	if design_id == "premium":
		_box(root, "PremiumLeftCap", Vector3(0.60, 0.14, 0.90), Vector3(-3.70, 2.90, 0.0), bronze)
		_box(root, "PremiumRightCap", Vector3(0.60, 0.14, 0.90), Vector3(3.70, 2.90, 0.0), bronze)
		_box(root, "PremiumHeaderBeam", Vector3(7.98, 0.22, 0.42), Vector3(0.0, 2.92, 0.0), dark_steel)
	elif design_id == "high_security":
		_box(root, "SecurityLeftCap", Vector3(0.60, 0.18, 0.84), Vector3(-3.70, 2.92, 0.0), steel_light)
		_box(root, "SecurityRightCap", Vector3(0.60, 0.18, 0.84), Vector3(3.70, 2.92, 0.0), steel_light)

	var leaf_span := 3.35
	var leaf_depth := 0.16 if design_id != "high_security" else 0.22
	for leaf_index in range(2):
		var left_leaf := leaf_index == 0
		var pivot := Node3D.new()
		pivot.name = "GateLeafPivot_Left" if left_leaf else "GateLeafPivot_Right"
		pivot.position = Vector3(-3.35 if left_leaf else 3.35, 0.18, 0.0)
		if leaves_open:
			pivot.rotation.y = PI * 0.5 if left_leaf else -PI * 0.5
		root.add_child(pivot)
		var leaf := Node3D.new()
		leaf.name = "GateLeaf_Left" if left_leaf else "GateLeaf_Right"
		leaf.position.x = leaf_span * 0.5 if left_leaf else -leaf_span * 0.5
		pivot.add_child(leaf)

		var frame_material := steel if design_id != "premium" else dark_steel
		var rail_height := 0.12 if design_id != "high_security" else 0.18
		_box(leaf, "LeafTopRail", Vector3(leaf_span, rail_height, leaf_depth), Vector3(0.0, 2.12, 0.0), frame_material)
		_box(leaf, "LeafBottomRail", Vector3(leaf_span, rail_height, leaf_depth), Vector3(0.0, 0.12, 0.0), frame_material)
		_box(leaf, "LeafHingeStile", Vector3(0.13, 2.10, leaf_depth * 1.25), Vector3(-leaf_span * 0.5 + 0.08, 1.12, 0.0), steel_light)
		_box(leaf, "LeafMeetingStile", Vector3(0.13, 2.10, leaf_depth * 1.25), Vector3(leaf_span * 0.5 - 0.08, 1.12, 0.0), steel_light)

		match design_id:
			"standard":
				for bar_index in range(12):
					var x := -leaf_span * 0.5 + 0.24 + float(bar_index) * ((leaf_span - 0.48) / 11.0)
					_box(leaf, "StandardPicket_%02d" % bar_index, Vector3(0.075, 1.82, 0.09), Vector3(x, 1.12, 0.0), steel_light)
			"modern":
				for blade_index in range(7):
					var y := 0.43 + float(blade_index) * 0.255
					_box(leaf, "ModernHorizontalBlade_%02d" % blade_index, Vector3(leaf_span - 0.30, 0.13, 0.115), Vector3(0.0, y, 0.025), dark_steel if blade_index % 2 == 0 else steel_light)
				_box(leaf, "ModernCentreInlay", Vector3(0.035, 1.66, 0.04), Vector3(0.0, 1.12, 0.11), bronze)
			"premium":
				_box(leaf, "PremiumGlassInset", Vector3(leaf_span - 0.34, 1.62, 0.045), Vector3(0.0, 1.12, 0.055), glass)
				_box(leaf, "PremiumPanelCore", Vector3(leaf_span - 0.30, 1.70, 0.06), Vector3(0.0, 1.12, 0.0), dark_panel)
				for slat_index in range(9):
					var x := -leaf_span * 0.5 + 0.34 + float(slat_index) * ((leaf_span - 0.68) / 8.0)
					_box(leaf, "PremiumBronzeSlat_%02d" % slat_index, Vector3(0.055, 1.64, 0.12), Vector3(x, 1.12, 0.10), bronze)
				_box(leaf, "PremiumLowerRailAccent", Vector3(leaf_span - 0.26, 0.045, 0.18), Vector3(0.0, 0.36, 0.12), bronze)
			"high_security":
				for bar_index in range(19):
					var x := -leaf_span * 0.5 + 0.20 + float(bar_index) * ((leaf_span - 0.40) / 18.0)
					_box(leaf, "SecurityBar_%02d" % bar_index, Vector3(0.085, 1.95, 0.13), Vector3(x, 1.14, 0.0), steel_light)
					_box(leaf, "SecurityFinial_%02d" % bar_index, Vector3(0.12, 0.16, 0.15), Vector3(x, 2.20, 0.0), dark_steel)
				_box(leaf, "SecurityLowerInfill", Vector3(leaf_span - 0.26, 0.28, 0.18), Vector3(0.0, 0.32, 0.04), dark_steel)

	# A small control/hinge detail distinguishes an actual entrance system from a loose fence panel.
	_box(root, "LeftHingeBlock", Vector3(0.18, 0.42, 0.22), Vector3(-3.55, 1.0, 0.38), steel_light)
	_box(root, "RightHingeBlock", Vector3(0.18, 0.42, 0.22), Vector3(3.55, 1.0, 0.38), steel_light)
	if design_id in ["modern", "premium"]:
		var light_material := _material(Color("#E6C88F"), 0.3, 0.15)
		light_material.emission_enabled = true
		light_material.emission = Color("#C79C5A")
		light_material.emission_energy_multiplier = 0.55
		_box(root, "LeftPillarLight", Vector3(0.20, 0.09, 0.66), Vector3(-3.70, 2.25, 0.0), light_material)
		_box(root, "RightPillarLight", Vector3(0.20, 0.09, 0.66), Vector3(3.70, 2.25, 0.0), light_material)

	root.set_meta("gate_passage_clear_when_open", leaves_open)
	root.set_meta("gate_leaf_material_profile", design_id)
	return root


static func create_gate_model(design_id: String, leaves_open: bool = false) -> Node3D:
	var design := get_design(design_id)
	if design.is_empty():
		return null
	var gate_body := AuthoredSceneLoader.instantiate_scene(str(design.get("scene_path", "")), "Gate model " + design_id) as StaticBody3D
	if not is_instance_valid(gate_body):
		return null
	var model := gate_body.get_node_or_null("GateModel_" + design_id) as Node3D
	if not is_instance_valid(model):
		gate_body.free()
		return null
	gate_body.remove_child(model)
	gate_body.free()
	model.set_meta("gate_passage_clear_when_open", leaves_open)
	model.set_meta("gate_design_id", design_id)
	model.set_meta("gate_leaf_count", 2)
	model.set_meta("gate_leaves_open", leaves_open)
	if leaves_open:
		var left_pivot := model.get_node_or_null("GateLeafPivot_Left") as Node3D
		var right_pivot := model.get_node_or_null("GateLeafPivot_Right") as Node3D
		if is_instance_valid(left_pivot):
			left_pivot.rotation.y = PI * 0.5
		if is_instance_valid(right_pivot):
			right_pivot.rotation.y = -PI * 0.5
	return model


static func get_assembly_stage(progress_ratio: float) -> int:
	# Seven visible construction states: empty site, foundations, piers, caps,
	# leaf frames, infill panels, then finishing hardware.
	var progress := clampf(progress_ratio, 0.0, 1.0)
	var stage := 0
	for threshold in [0.06, 0.18, 0.34, 0.52, 0.72, 0.92]:
		if progress >= float(threshold):
			stage += 1
	return stage


static func apply_assembly_stage(model: Node3D, stage: int) -> void:
	if not is_instance_valid(model):
		return
	var safe_stage := clampi(stage, 0, 6)
	model.set_meta("gate_assembly_stage", safe_stage)
	model.set_meta("gate_assembly_is_complete", safe_stage >= 6)
	_apply_component_visibility(model, safe_stage)


static func _apply_component_visibility(node: Node, stage: int) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		var component_stage := _get_component_assembly_stage(mesh_instance.name)
		mesh_instance.visible = component_stage <= stage
		mesh_instance.set_meta("gate_assembly_stage", component_stage)
	elif node is Node3D and (node.name.begins_with("GateLeafPivot_") or node.name.begins_with("GateLeaf_")):
		(node as Node3D).visible = stage >= 4
	for child in node.get_children():
		_apply_component_visibility(child, stage)


static func _get_component_assembly_stage(component_name: String) -> int:
	if component_name.contains("Foundation"):
		return 1
	if component_name.contains("EntrancePillar"):
		return 2
	if component_name.contains("Cap") or component_name.contains("HeaderBeam"):
		return 3
	if component_name.contains("HingeBlock") or component_name.contains("PillarLight"):
		return 6
	if (
		component_name.contains("Picket")
		or component_name.contains("Blade")
		or component_name.contains("Inlay")
		or component_name.contains("Glass")
		or component_name.contains("PanelCore")
		or component_name.contains("BronzeSlat")
		or component_name.contains("LowerRailAccent")
		or component_name.contains("SecurityBar")
		or component_name.contains("SecurityFinial")
		or component_name.contains("SecurityLowerInfill")
	):
		return 5
	return 4


static func _box(parent: Node3D, node_name: String, size: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.position = position
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(instance)
	return instance


static func _material(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material
