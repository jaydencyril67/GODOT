extends RefCounted

const WIDTH_COST_PER_METRE := 2000
const DEPTH_COST_PER_METRE := 2000
const SLIDING_DOOR_UPGRADE_COST_PER_DOOR := 200
const DOOR_DESIGN_UPGRADE_COST_PER_DOOR := 300
const DEFAULT_DOOR_DESIGN := "Metal"
const ELEVATOR_COST_PER_FLOOR := 3000
const STAIRCASE_COST_PER_FLOOR := 2000
const BALCONY_COST_PER_SQUARE_METRE := 3.0
const SKYSCRAPER_BODY_COST_PER_SQUARE_METRE := 9.0

const FLOOR_COST_PER_SQUARE_METRE := 10
const FLOOR_DESIGN_COST_PER_SQUARE_METRE := 3
const FLOOR_COLOR_COST_PER_SQUARE_METRE := 1.0
const INTERIOR_PAINT_COST_PER_SQUARE_METRE := 1.0
const INTERIOR_PAINT_GRADIENT_COST_PER_SQUARE_METRE := 1.5
const EXTERIOR_PAINT_COST_PER_SQUARE_METRE := 0.5
const EXTERIOR_PAINT_GRADIENT_COST_PER_SQUARE_METRE := 1.0


static func get_total_floor_area(width_metres: float, depth_metres: float, floor_count: int) -> float:
	return maxf(0.0, width_metres) * maxf(0.0, depth_metres) * maxi(0, floor_count)


static func _get_area_cost_breakdown(
	width_metres: float,
	depth_metres: float,
	floor_count: int,
	rate_per_square_metre: float,
	gradient_enabled: bool = false
) -> Dictionary:
	var footprint_area := maxf(0.0, width_metres) * maxf(0.0, depth_metres)
	var total_floor_area := footprint_area * maxi(0, floor_count)
	return {
		"width_metres": width_metres,
		"depth_metres": depth_metres,
		"floor_count": maxi(0, floor_count),
		"footprint_area_square_metres": footprint_area,
		"total_floor_area_square_metres": total_floor_area,
		"rate_per_square_metre": rate_per_square_metre,
		"gradient_enabled": gradient_enabled,
		"total": roundi(total_floor_area * rate_per_square_metre),
	}


static func get_floor_color_cost_breakdown(width_metres: float, depth_metres: float, floor_count: int) -> Dictionary:
	return _get_area_cost_breakdown(width_metres, depth_metres, floor_count, FLOOR_COLOR_COST_PER_SQUARE_METRE)


static func get_interior_paint_cost_breakdown(width_metres: float, depth_metres: float, floor_count: int, gradient_enabled: bool = false) -> Dictionary:
	var rate: float = float(INTERIOR_PAINT_GRADIENT_COST_PER_SQUARE_METRE) if gradient_enabled else float(INTERIOR_PAINT_COST_PER_SQUARE_METRE)
	return _get_area_cost_breakdown(width_metres, depth_metres, floor_count, rate, gradient_enabled)


static func get_exterior_paint_cost_breakdown(width_metres: float, depth_metres: float, floor_count: int, gradient_enabled: bool = false) -> Dictionary:
	var rate: float = float(EXTERIOR_PAINT_GRADIENT_COST_PER_SQUARE_METRE) if gradient_enabled else float(EXTERIOR_PAINT_COST_PER_SQUARE_METRE)
	return _get_area_cost_breakdown(width_metres, depth_metres, floor_count, rate, gradient_enabled)


static func get_floor_color_cost(width_metres: float, depth_metres: float, floor_count: int) -> int:
	return int(get_floor_color_cost_breakdown(width_metres, depth_metres, floor_count)["total"])


static func get_interior_paint_cost(width_metres: float, depth_metres: float, floor_count: int, gradient_enabled: bool = false) -> int:
	return int(get_interior_paint_cost_breakdown(width_metres, depth_metres, floor_count, gradient_enabled)["total"])


static func get_exterior_paint_cost(width_metres: float, depth_metres: float, floor_count: int, gradient_enabled: bool = false) -> int:
	return int(get_exterior_paint_cost_breakdown(width_metres, depth_metres, floor_count, gradient_enabled)["total"])
const ROOM_COST_PER_ROOM_PER_FLOOR := 1500

static func get_floor_cost(width_metres: float, depth_metres: float, floor_count: int) -> int:
	var footprint_area := maxf(0.0, width_metres) * maxf(0.0, depth_metres)
	return roundi(footprint_area * maxi(0, floor_count) * FLOOR_COST_PER_SQUARE_METRE)


static func get_floor_cost_breakdown(width_metres: float, depth_metres: float, floor_count: int) -> Dictionary:
	var total_floors := maxi(0, floor_count)
	var footprint_area := maxf(0.0, width_metres) * maxf(0.0, depth_metres)
	var total_floor_area := footprint_area * total_floors
	var total_cost := roundi(total_floor_area * FLOOR_COST_PER_SQUARE_METRE)
	return {
		"width_metres": width_metres,
		"depth_metres": depth_metres,
		"floor_count": total_floors,
		"footprint_area_square_metres": footprint_area,
		"total_floor_area_square_metres": total_floor_area,
		"rate_per_square_metre_per_floor": FLOOR_COST_PER_SQUARE_METRE,
		"total": total_cost,
	}

static func get_floor_design_cost(width_metres: float, depth_metres: float, floor_count: int) -> int:
	var total_floor_area := maxf(0.0, width_metres) * maxf(0.0, depth_metres) * maxi(0, floor_count)
	return roundi(total_floor_area * FLOOR_DESIGN_COST_PER_SQUARE_METRE)


static func get_floor_design_cost_breakdown(width_metres: float, depth_metres: float, floor_count: int) -> Dictionary:
	var total_floors := maxi(0, floor_count)
	var footprint_area := maxf(0.0, width_metres) * maxf(0.0, depth_metres)
	var total_floor_area := footprint_area * total_floors
	return {
		"width_metres": width_metres,
		"depth_metres": depth_metres,
		"floor_count": total_floors,
		"footprint_area_square_metres": footprint_area,
		"total_floor_area_square_metres": total_floor_area,
		"rate_per_square_metre": FLOOR_DESIGN_COST_PER_SQUARE_METRE,
		"total": roundi(total_floor_area * FLOOR_DESIGN_COST_PER_SQUARE_METRE),
	}


static func get_rooms_per_floor_cost(floor_count: int, rooms_per_floor: int) -> int:
	return maxi(0, floor_count) * maxi(0, rooms_per_floor) * ROOM_COST_PER_ROOM_PER_FLOOR

static func get_rooms_per_floor_breakdown(floor_count: int, rooms_per_floor: int) -> Dictionary:
	var total_rooms := maxi(0, floor_count) * maxi(0, rooms_per_floor)
	var total_cost := total_rooms * ROOM_COST_PER_ROOM_PER_FLOOR
	return {
		"floor_count": maxi(0, floor_count),
		"rooms_per_floor": maxi(0, rooms_per_floor),
		"total_rooms": total_rooms,
		"rate_per_room": ROOM_COST_PER_ROOM_PER_FLOOR,
		"total": total_cost,
	}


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



static func get_elevator_cost(floor_count: int, elevator_count: int, enabled: bool = true) -> int:
	if not enabled:
		return 0
	return maxi(0, floor_count) * clampi(elevator_count, 0, 3) * ELEVATOR_COST_PER_FLOOR


static func get_staircase_cost(floor_count: int, staircase_count: int, enabled: bool = true) -> int:
	if not enabled:
		return 0
	return maxi(0, floor_count) * clampi(staircase_count, 0, 3) * STAIRCASE_COST_PER_FLOOR


static func get_vertical_access_breakdown(floor_count: int, elevator_count: int, elevators_enabled: bool, staircase_count: int, stairs_enabled: bool) -> Dictionary:
	var elevator_cost := get_elevator_cost(floor_count, elevator_count, elevators_enabled)
	var staircase_cost := get_staircase_cost(floor_count, staircase_count, stairs_enabled)
	return {
		"floor_count": maxi(0, floor_count),
		"elevators_enabled": elevators_enabled,
		"elevator_count": clampi(elevator_count, 0, 3) if elevators_enabled else 0,
		"elevator_rate_per_floor": ELEVATOR_COST_PER_FLOOR,
		"elevator_cost": elevator_cost,
		"stairs_enabled": stairs_enabled,
		"staircase_count": clampi(staircase_count, 0, 3) if stairs_enabled else 0,
		"staircase_rate_per_floor": STAIRCASE_COST_PER_FLOOR,
		"staircase_cost": staircase_cost,
		"total": elevator_cost + staircase_cost,
	}

static func get_skyscraper_body_cost(
	width_metres: float,
	depth_metres: float,
	floor_count: int,
	body_type: String
) -> int:
	return int(get_skyscraper_body_breakdown(width_metres, depth_metres, floor_count, body_type)["total"])


static func get_skyscraper_body_breakdown(
	width_metres: float,
	depth_metres: float,
	floor_count: int,
	body_type: String
) -> Dictionary:
	var eligible := floor_count >= 10
	var selected := body_type == "Skyscraper Body" and eligible
	var area_breakdown := _get_area_cost_breakdown(
		width_metres,
		depth_metres,
		floor_count,
		SKYSCRAPER_BODY_COST_PER_SQUARE_METRE
	)
	return {
		"body_type": body_type,
		"width_metres": width_metres,
		"depth_metres": depth_metres,
		"floor_count": maxi(0, floor_count),
		"minimum_floor_count": 10,
		"eligible": eligible,
		"selected": selected,
		"footprint_area_square_metres": area_breakdown["footprint_area_square_metres"],
		"total_floor_area_square_metres": area_breakdown["total_floor_area_square_metres"],
		"rate_per_square_metre": SKYSCRAPER_BODY_COST_PER_SQUARE_METRE,
		"total": int(area_breakdown["total"]) if selected else 0,
	}


static func get_balcony_floor_count(floor_count: int, enabled: bool = true) -> int:
	if not enabled:
		return 0
	# The ground floor has no balcony; only upper floors receive balcony levels.
	return maxi(0, floor_count - 1)


static func get_balcony_cost(
	width_metres: float,
	depth_metres: float,
	floor_count: int,
	enabled: bool = true
) -> int:
	return int(get_balcony_breakdown(width_metres, depth_metres, floor_count, enabled)["total"])


static func get_balcony_breakdown(
	width_metres: float,
	depth_metres: float,
	floor_count: int,
	enabled: bool = true
) -> Dictionary:
	var balcony_floors := get_balcony_floor_count(floor_count, enabled)
	var footprint_area := maxf(0.0, width_metres) * maxf(0.0, depth_metres)
	var total_balcony_area := footprint_area * balcony_floors
	return {
		"enabled": enabled,
		"layout": "Continuous Perimeter" if enabled else "Disabled",
		"width_metres": width_metres,
		"depth_metres": depth_metres,
		"floor_count": maxi(0, floor_count),
		"balcony_floor_count": balcony_floors,
		"footprint_area_square_metres": footprint_area,
		"total_balcony_area_square_metres": total_balcony_area,
		"rate_per_square_metre": BALCONY_COST_PER_SQUARE_METRE,
		"total": roundi(total_balcony_area * BALCONY_COST_PER_SQUARE_METRE),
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


static func get_building_total_cost_breakdown(configuration: Dictionary) -> Dictionary:
	var width_metres := maxf(0.0, float(configuration.get("building_width_metres", 0.0)))
	var depth_metres := maxf(0.0, float(configuration.get("building_depth_metres", 0.0)))
	var floor_count := maxi(0, int(configuration.get("floor_count", 0)))
	var rooms_per_floor := maxi(0, int(configuration.get("rooms_per_floor", 0)))
	var door_type := str(configuration.get("door_type", "Push/Pull"))
	var door_design := str(configuration.get("door_design", DEFAULT_DOOR_DESIGN))
	var building_body_type := str(configuration.get("building_body_type", "Conventional Body"))
	var balcony_enabled := bool(configuration.get("balcony_enabled", false))
	var stairs_enabled := bool(configuration.get("stairs_enabled", false))
	var elevators_enabled := bool(configuration.get("elevators_enabled", false))
	var staircase_count := int(configuration.get("staircase_count", 0))
	var elevator_count := int(configuration.get("elevator_count", 0))
	var exterior_gradient_enabled := bool(configuration.get("exterior_paint_gradient_enabled", false))
	var interior_gradient_enabled := bool(configuration.get("interior_paint_gradient_enabled", false))

	var dimensions_breakdown := get_dimensions_breakdown(width_metres, depth_metres)
	var floor_breakdown := get_floor_cost_breakdown(width_metres, depth_metres, floor_count)
	var floor_design_breakdown := get_floor_design_cost_breakdown(width_metres, depth_metres, floor_count)
	var floor_color_breakdown := get_floor_color_cost_breakdown(width_metres, depth_metres, floor_count)
	var rooms_breakdown := get_rooms_per_floor_breakdown(floor_count, rooms_per_floor)
	var door_breakdown := get_door_upgrade_breakdown(floor_count, rooms_per_floor, door_design)
	var sliding_door_cost := int(door_breakdown["sliding_upgrade_cost"]) if door_type.to_lower() == "sliding" else 0
	var door_design_cost := int(door_breakdown["door_design_upgrade_cost"])
	var total_door_cost := sliding_door_cost + door_design_cost
	door_breakdown["selected_door_type"] = door_type
	door_breakdown["sliding_upgrade_cost"] = sliding_door_cost
	door_breakdown["total_door_upgrade_cost"] = total_door_cost
	var body_breakdown := get_skyscraper_body_breakdown(width_metres, depth_metres, floor_count, building_body_type)
	var balcony_breakdown := get_balcony_breakdown(width_metres, depth_metres, floor_count, balcony_enabled)
	var exterior_paint_breakdown := get_exterior_paint_cost_breakdown(width_metres, depth_metres, floor_count, exterior_gradient_enabled)
	var interior_paint_breakdown := get_interior_paint_cost_breakdown(width_metres, depth_metres, floor_count, interior_gradient_enabled)
	var vertical_access_breakdown := get_vertical_access_breakdown(
		floor_count,
		elevator_count,
		elevators_enabled,
		staircase_count,
		stairs_enabled
	)

	var component_costs := {
		"Building Width": int(dimensions_breakdown["width_cost"]),
		"Building Depth": int(dimensions_breakdown["depth_cost"]),
		"Floor": int(floor_breakdown["total"]),
		"Rooms": int(rooms_breakdown["total"]),
		"Doors": total_door_cost,
		"Skyscraper Body": int(body_breakdown["total"]),
		"Balcony": int(balcony_breakdown["total"]),
		"Floor Design": int(floor_design_breakdown["total"]),
		"Floor Color": int(floor_color_breakdown["total"]),
		"Exterior Paint": int(exterior_paint_breakdown["total"]),
		"Interior Paint": int(interior_paint_breakdown["total"]),
		"Elevators": int(vertical_access_breakdown["elevator_cost"]),
		"Staircases": int(vertical_access_breakdown["staircase_cost"]),
	}
	var total_cost := 0
	for component_cost in component_costs.values():
		total_cost += int(component_cost)

	return {
		"currency": "USD",
		"component_costs": component_costs,
		"component_breakdowns": {
			"dimensions": dimensions_breakdown,
			"floor": floor_breakdown,
			"rooms": rooms_breakdown,
			"doors": door_breakdown,
			"building_body": body_breakdown,
			"balcony": balcony_breakdown,
			"floor_design": floor_design_breakdown,
			"floor_color": floor_color_breakdown,
			"exterior_paint": exterior_paint_breakdown,
			"interior_paint": interior_paint_breakdown,
			"vertical_access": vertical_access_breakdown,
		},
		"total": total_cost,
	}
