extends Node3D
## Campus-matched double swing gate built from two mirrored, textureless fabricated leaves.
const LeafGeometryScript = preload("res://scripts/world/standard_gate_geometry.gd")
const CAMPUS_LEAF_WIDTH := 3.35
const CAMPUS_LEAF_HEIGHT := 2.10
const SOURCE_LEAF_WIDTH := 5.60
const SOURCE_LEAF_HEIGHT := 2.45
const LEAF_SCALE := Vector3(CAMPUS_LEAF_WIDTH / SOURCE_LEAF_WIDTH, CAMPUS_LEAF_HEIGHT / SOURCE_LEAF_HEIGHT, 1.0)

func _ready() -> void:
	name = "Standard_Gate_Leaf"
	set_meta("gate_ready", true)
	set_meta("gate_design_id", "standard")
	set_meta("gate_leaf_count", 2)
	set_meta("gate_total_opening_width_metres", CAMPUS_LEAF_WIDTH * 2.0)
	set_meta("gate_leaf_width_metres", CAMPUS_LEAF_WIDTH)
	set_meta("gate_leaf_height_metres", CAMPUS_LEAF_HEIGHT)
	set_meta("gate_geometry_only", true)
	set_meta("gate_textures_used", false)
	set_meta("gate_texture_count", 0)
	set_meta("gate_geometry_beveled_edges", true)
	set_meta("gate_structural_detail_level", "maximum_untextured_fabrication")
	set_meta("gate_has_support_posts", true)
	_create_leaf("GateLeafPivot_Left", Vector3(-CAMPUS_LEAF_WIDTH, 0.0, 0.0), 1.0)
	_create_leaf("GateLeafPivot_Right", Vector3(CAMPUS_LEAF_WIDTH, 0.0, 0.0), -1.0)
	_create_support_piers()
	set_meta("gate_geometry_component_count", _sum_leaf_meta("gate_geometry_component_count"))
	set_meta("gate_geometry_batch_count", _sum_leaf_meta("gate_geometry_batch_count"))
	set_meta("gate_picket_count", _sum_leaf_meta("gate_picket_count"))
	set_meta("gate_picket_joint_count", _sum_leaf_meta("gate_picket_joint_count"))
	set_meta("gate_picket_fastener_count", _sum_leaf_meta("gate_picket_fastener_count"))
	set_meta("gate_cross_rail_count", 3)
	set_meta("gate_rear_x_brace_count", 2)
	set_meta("gate_double_leaf", true)
	set_meta("gate_ready", true)

func _create_leaf(pivot_name: String, pivot_position: Vector3, horizontal_sign: float) -> void:
	var pivot := Node3D.new()
	pivot.name = pivot_name
	pivot.position = pivot_position
	if horizontal_sign < 0.0:
		pivot.rotation.y = PI
	add_child(pivot)
	var leaf := LeafGeometryScript.new() as Node3D
	leaf.name = "Standard_Gate_Leaf"
	leaf.scale = LEAF_SCALE
	pivot.add_child(leaf)
	leaf.set_meta("gate_leaf_width_metres", CAMPUS_LEAF_WIDTH)
	leaf.set_meta("gate_leaf_height_metres", CAMPUS_LEAF_HEIGHT)
	leaf.set_meta("gate_double_leaf_member", true)
	pivot.set_meta("gate_swing_axis_local", Vector3.ZERO)
	pivot.set_meta("gate_leaf_width_metres", CAMPUS_LEAF_WIDTH)
	if horizontal_sign < 0.0:
		_remove_duplicate_latch(leaf)

func _sum_leaf_meta(meta_name: String) -> int:
	var total := 0
	for pivot_name in ["GateLeafPivot_Left", "GateLeafPivot_Right"]:
		var pivot := get_node_or_null(pivot_name) as Node3D
		var leaf := pivot.get_node_or_null("Standard_Gate_Leaf") as Node3D if pivot != null else null
		if leaf != null:
			total += int(leaf.get_meta(meta_name, 0))
	return total

func _remove_duplicate_latch(leaf: Node) -> void:
	for child in leaf.get_children():
		if child.name.contains("Latch") or child.name.contains("Key"):
			child.queue_free()
		else:
			_remove_duplicate_latch(child)

func _create_support_piers() -> void:
	var pier_material := StandardMaterial3D.new()
	pier_material.albedo_color = Color("#9DA8AF")
	pier_material.roughness = 0.88
	for side_value in [-1.0, 1.0]:
		var side: float = float(side_value)
		var x: float = side * 3.70
		var foundation := MeshInstance3D.new()
		foundation.name = "Gate_Pier_Foundation"
		var foundation_mesh := BoxMesh.new()
		foundation_mesh.size = Vector3(0.78, 0.24, 0.82)
		foundation_mesh.material = pier_material
		foundation.mesh = foundation_mesh
		foundation.position = Vector3(x, 0.12, 0.0)
		add_child(foundation)
		var pier := MeshInstance3D.new()
		pier.name = "Gate_Support_Pier"
		var pier_mesh := BoxMesh.new()
		pier_mesh.size = Vector3(0.54, 2.55, 0.62)
		pier_mesh.material = pier_material
		pier.mesh = pier_mesh
		pier.position = Vector3(x, 1.455, 0.0)
		add_child(pier)
		var body := StaticBody3D.new()
		body.name = "Gate_Pier_Collision"
		body.position = Vector3(x, 1.5, 0.0)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.60, 2.65, 0.68)
		shape.shape = box
		body.add_child(shape)
		add_child(body)
