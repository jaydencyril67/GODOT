extends RefCounted

## Gate catalogue and construction-stage data. All gate geometry is authored in TSCN.
const AuthoredSceneLoader = preload("res://scripts/core/authored_scene_loader.gd")
const GateMaterialLibraryScript = preload("res://scripts/world/gate_material_library.gd")
const DESIGNS := [
	{"id":"standard","name":"Standard Gate","descriptor":"COMMERCIAL STEEL ENTRANCE","description":"A practical double-leaf commercial entrance with powder-coated steel framing and close-spaced pickets.","price":5000,"duration_days":15,"scene_path":"res://scenes/gates/standard_gate_baked.tscn"},
	{"id":"modern","name":"Modern Gate","descriptor":"CONTEMPORARY SLATTED ENTRANCE","description":"A contemporary steel entrance with horizontal blades and architectural accents.","price":8000,"duration_days":20,"scene_path":"res://scenes/gates/modern_gate.tscn"},
	{"id":"premium","name":"Premium Gate","descriptor":"BLACK AND EMERALD ARCHITECTURAL ENTRANCE","description":"A sculpted double-leaf entrance with deep black structure, layered emerald paint, raised diamond geometry and a matching architectural crown.","price":12000,"duration_days":25,"scene_path":"res://scenes/gates/premium_gate.tscn"},
	{"id":"high_security","name":"High-Security Gate","descriptor":"REINFORCED SECURITY ENTRANCE","description":"A reinforced industrial entrance with heavy framing and dense security bars.","price":15000,"duration_days":30,"scene_path":"res://scenes/gates/high_security_gate.tscn"}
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
	var gate_body := AuthoredSceneLoader.instantiate_scene(str(design.get("scene_path", "")), "Gate model " + design_id) as StaticBody3D
	if not is_instance_valid(gate_body):
		return null
	var model := gate_body.get_node_or_null("GateModel_" + design_id) as Node3D
	if not is_instance_valid(model):
		gate_body.free()
		return null
	gate_body.remove_child(model)
	gate_body.free()
	GateMaterialLibraryScript.apply_to_gate_model(model)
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
	var component_stage := int(node.get_meta("gate_assembly_stage", 4))
	if node is MeshInstance3D or node is MultiMeshInstance3D:
		node.visible = component_stage <= stage
	elif node is CollisionShape3D:
		node.disabled = component_stage > stage
	elif node is Node3D and (node.name.begins_with("GateLeafPivot_") or node.name.begins_with("GateLeaf_")):
		node.visible = stage >= 4
	for child in node.get_children():
		_apply_component_visibility(child, stage)
