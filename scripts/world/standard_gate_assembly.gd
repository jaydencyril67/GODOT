extends Node3D
## Campus-matched double swing gate built from two mirrored, textureless fabricated leaves.
const LeafGeometryScript = preload("res://scripts/world/standard_gate_geometry.gd")
const CAMPUS_LEAF_WIDTH := 3.35
const CAMPUS_LEAF_HEIGHT := 2.10
const SOURCE_LEAF_WIDTH := 5.60
const SOURCE_LEAF_HEIGHT := 2.45
const LEAF_SCALE := Vector3(CAMPUS_LEAF_WIDTH / SOURCE_LEAF_WIDTH, CAMPUS_LEAF_HEIGHT / SOURCE_LEAF_HEIGHT, 1.0)

func _ready() -> void:
	name = "Standard_Gate_Assembly"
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
	set_meta("gate_has_support_posts", false)
	_create_leaf("GateLeafPivot_Left", Vector3(-CAMPUS_LEAF_WIDTH, 0.0, 0.0), 1.0)
	_create_leaf("GateLeafPivot_Right", Vector3(CAMPUS_LEAF_WIDTH, 0.0, 0.0), -1.0)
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
	add_child(pivot)
	var leaf := LeafGeometryScript.new() as Node3D
	leaf.name = "Standard_Gate_Leaf"
	leaf.scale = Vector3(LEAF_SCALE.x * horizontal_sign, LEAF_SCALE.y, LEAF_SCALE.z)
	pivot.add_child(leaf)
	leaf.set_meta("gate_leaf_width_metres", CAMPUS_LEAF_WIDTH)
	leaf.set_meta("gate_leaf_height_metres", CAMPUS_LEAF_HEIGHT)
	leaf.set_meta("gate_double_leaf_member", true)
	pivot.set_meta("gate_swing_axis_local", Vector3.ZERO)
	pivot.set_meta("gate_leaf_width_metres", CAMPUS_LEAF_WIDTH)

func _sum_leaf_meta(meta_name: String) -> int:
	var total := 0
	for pivot_name in ["GateLeafPivot_Left", "GateLeafPivot_Right"]:
		var pivot := get_node_or_null(pivot_name) as Node3D
		var leaf := pivot.get_node_or_null("Standard_Gate_Leaf") as Node3D if pivot != null else null
		if leaf != null:
			total += int(leaf.get_meta(meta_name, 0))
	return total
