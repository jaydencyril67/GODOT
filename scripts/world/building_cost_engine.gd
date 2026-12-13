extends RefCounted

const WIDTH_COST_PER_METRE := 2000
const DEPTH_COST_PER_METRE := 2000
const SLIDING_DOOR_UPGRADE_COST_PER_DOOR := 200
const DOOR_DESIGN_UPGRADE_COST_PER_DOOR := 300
const DEFAULT_DOOR_DESIGN := "Metal"


static func get_configurable_door_count(floor_count: int, rooms_per_floor: int) -> int:
	return maxi(1, floor_count) * maxi(0, rooms_per_floor) + 1


static func get_sliding_door_upgrade_cost(door_count: int) -> int:
	return maxi(0, door_count) * SLIDING_DOOR_UPGRADE_COST_PER_DOOR


static func get_door_design_upgrade_cost(door_count: int, door_design: String) -> int:
	if door_design == DEFAULT_DOOR_DESIGN:
		return 0
	return maxi(0, door_count) * DOOR_DESIGN_UPGRADE_COST_PER_DOOR


static func get_door_upgrade_breakdown(floor_count: int, rooms_per_floor: int, door_design: String = DEFAULT_DOOR_DESIGN) -> Dictionary:
	var room_door_count := maxi(1, floor_count) * maxi(0, rooms_per_floor)
	var entrance_door_count := 1
	var total_door_count := room_door_count + entrance_door_count
	var sliding_upgrade_cost := get_sliding_door_upgrade_cost(total_door_count)
	var design_upgrade_cost := get_door_design_upgrade_cost(total_door_count, door_design)
	return {
		"room_door_count": room_door_count,
		"entrance_door_count": entrance_door_count,
		"total_configurable_door_count": total_door_count,
		"sliding_upgrade_rate_per_door": SLIDING_DOOR_UPGRADE_COST_PER_DOOR,
		"sliding_upgrade_cost": sliding_upgrade_cost,
		"door_design": door_design,
		"door_design_upgrade_rate_per_door": DOOR_DESIGN_UPGRADE_COST_PER_DOOR,
		"door_design_upgrade_cost": design_upgrade_cost,
		"total_door_upgrade_cost": sliding_upgrade_cost + design_upgrade_cost,
	}


static func get_width_cost(width_metres: float) -> int:
	return maxi(0, roundi(width_metres)) * WIDTH_COST_PER_METRE


static func get_depth_cost(depth_metres: float) -> int:
	return maxi(0, roundi(depth_metres)) * DEPTH_COST_PER_METRE


static func get_dimensions_cost(width_metres: float, depth_metres: float) -> int:
	return get_width_cost(width_metres) + get_depth_cost(depth_metres)


static func get_dimensions_breakdown(width_metres: float, depth_metres: float) -> Dictionary:
	var width_cost := get_width_cost(width_metres)
	var depth_cost := get_depth_cost(depth_metres)
	return {
		"width_metres": roundi(width_metres),
		"width_rate_per_metre": WIDTH_COST_PER_METRE,
		"width_cost": width_cost,
		"depth_metres": roundi(depth_metres),
		"depth_rate_per_metre": DEPTH_COST_PER_METRE,
		"depth_cost": depth_cost,
		"total": width_cost + depth_cost,
	}
