extends RefCounted

## Shared gate catalogue. Every design points to the authored scene developed in Project Factory.
const AuthoredSceneLoader = preload("res://scripts/core/authored_scene_loader.gd")
const GateMaterialLibraryScript = preload("res://scripts/world/gate_material_library.gd")

const DESIGN_IDS := ["standard", "premium", "luxury", "elite"]
const LEGACY_DESIGN_IDS := {
	"modern": "luxury",
	"high_security": "elite"
}
const DESIGNS := [
	{"id":"standard","name":"Standard Gate","descriptor":"COMMERCIAL STEEL ENTRANCE","description":"A detailed double-leaf commercial steel entrance with layered graphite and silver finishes.","price":5000,"duration_days":15,"scene_path":"res://scenes/gates/standard_gate.tscn","model_root":"GateModel_standard","operation_mode":"double_leaf_hinged"},
	{"id":"premium","name":"Premium Gate","descriptor":"BLACK AND EMERALD ARCHITECTURAL ENTRANCE","description":"A sculpted double-leaf entrance with deep black structure, layered emerald paint and raised architectural detailing.","price":12000,"duration_days":25,"scene_path":"res://scenes/gates/premium_gate.tscn","model_root":"GateModel_premium","operation_mode":"double_leaf_hinged"},
	{"id":"luxury","name":"Luxury Gate","descriptor":"BLACK AND CRIMSON SLIDING ENTRANCE","description":"A full-width architectural sliding entrance with layered crimson metalwork and a sculpted crown.","price":8000,"duration_days":20,"scene_path":"res://scenes/gates/luxury_gate.tscn","model_root":"GateModel_luxury","operation_mode":"single_panel_sliding"},
	{"id":"elite","name":"Elite Gate","descriptor":"OBSIDIAN GOLD AND SAPPHIRE ENTRANCE","description":"A premium architectural sliding entrance with an obsidian body, gold detailing and sapphire accents.","price":15000,"duration_days":30,"scene_path":"res://scenes/gates/elite_gate.tscn","model_root":"GateModel_elite","operation_mode":"single_panel_sliding"}
]


static func normalize_design_id(design_id: String) -> String:
	var normalized := design_id.strip_edges().to_lower()
	return str(LEGACY_DESIGN_IDS.get(normalized, normalized))


static func get_designs() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for design in DESIGNS:
		result.append(design.duplicate(true))
	return result


static func get_design(design_id: String) -> Dictionary:
	var normalized := normalize_design_id(design_id)
	for design in DESIGNS:
		if str(design.get("id", "")) == normalized:
			return design.duplicate(true)
	return {}


static func create_gate_model(design_id: String, leaves_open: bool = false) -> Node3D:
	var normalized := normalize_design_id(design_id)
	var design := get_design(normalized)
	if design.is_empty():
		return null
	var gate_body := AuthoredSceneLoader.instantiate_scene(str(design.get("scene_path", "")), "Gate model " + normalized) as StaticBody3D
	if not is_instance_valid(gate_body):
		return null
	if not gate_body.has_method("configure_gate_operation") or not bool(gate_body.call("configure_gate_operation")):
		gate_body.free()
		return null
	var model := gate_body.get_node_or_null(str(design.get("model_root", ""))) as Node3D
	if not is_instance_valid(model):
		gate_body.free()
		return null
	gate_body.remove_child(model)
	gate_body.free()
	var finished_surface_count := GateMaterialLibraryScript.apply_project_factory_finish(model)
	model.set_meta("gate_material_pipeline", "project_factory_shared_mobile_surface_finish")
	model.set_meta("gate_factory_textured_surface_count", finished_surface_count)
	model.set_meta("gate_passage_clear_when_open", leaves_open)
	model.set_meta("gate_design_id", normalized)
	model.set_meta("gate_operation_mode", str(design.get("operation_mode", "")))
	model.set_meta("gate_leaves_open", leaves_open)
	if leaves_open:
		var left_pivot := model.get_node_or_null("GateLeafPivot_Left") as Node3D
		var right_pivot := model.get_node_or_null("GateLeafPivot_Right") as Node3D
		if is_instance_valid(left_pivot) and is_instance_valid(right_pivot):
			left_pivot.rotation.y = PI * 0.5
			right_pivot.rotation.y = -PI * 0.5
		else:
			var sliding_panel := model.get_node_or_null("GateSlidePanel") as Node3D
			if not is_instance_valid(sliding_panel):
				sliding_panel = model.get_node_or_null("GateSlidingPanel") as Node3D
			if is_instance_valid(sliding_panel):
				sliding_panel.position.x = float(gate_body.get_meta("gate_slide_travel_metres", 8.35))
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
	elif node is Area3D and stage < 6:
		node.monitoring = false
		node.monitorable = false
	elif node is Node3D and (node.name.begins_with("GateLeafPivot_") or node.name.begins_with("GateLeaf_")):
		node.visible = stage >= 4
	for child in node.get_children():
		_apply_component_visibility(child, stage)
