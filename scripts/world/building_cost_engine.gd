extends RefCounted

const WIDTH_COST_PER_METRE := 1000
const DEPTH_COST_PER_METRE := 1200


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
