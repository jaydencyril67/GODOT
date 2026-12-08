extends RefCounted

const BuildingShapeProfiles = preload("res://scripts/world/building_shape_profiles.gd")
const BuildingInternalLayoutScript = preload("res://scripts/world/building_internal_layout.gd")
const DEFAULT_BUILDING_SHAPE := BuildingShapeProfiles.DEFAULT_SHAPE
const VALID_BUILDING_SHAPES: Array = BuildingShapeProfiles.SHAPES
## Reusable building configuration engine.
## The Test Factory is the first live preview target. Building-specific targets
## receive one validated configuration and rebuild their generated structure.

const MIN_FLOOR_COUNT := 1
const MAX_FLOOR_COUNT := 30
const MIN_ROOMS_PER_FLOOR := 2
const MAX_ROOMS_PER_FLOOR := 100
const MIN_BUILDING_WIDTH_METRES := 10
const MAX_BUILDING_WIDTH_METRES := 400
const MIN_BUILDING_DEPTH_METRES := 10
const MIN_MULTIFLOOR_VERTICAL_ACCESS_WIDTH_METRES := MIN_BUILDING_WIDTH_METRES
const MIN_MULTIFLOOR_VERTICAL_ACCESS_DEPTH_METRES := MIN_BUILDING_DEPTH_METRES
const MAX_VERTICAL_ACCESS_CORES := 3
const MAX_BUILDING_DEPTH_METRES := 400
const BUILDING_DIMENSION_STEP_METRES := 2
const VALID_DOOR_TYPES := ["Sliding", "Push/Pull"]
const VALID_DOOR_DESIGNS := ["Glass", "Metal", "Wood"]
const DEFAULT_DOOR_DESIGN := "Metal"
const MIN_SKYSCRAPER_FLOOR_COUNT := 10
const VALID_BUILDING_BODY_TYPES := ["Conventional Body", "Skyscraper Body"]
const DEFAULT_BUILDING_BODY_TYPE := "Conventional Body"
const DEFAULT_EXTERIOR_PAINT_COLOR := "#C4C1B8"
const DEFAULT_INTERIOR_PAINT_COLOR := "#E5E1D8"
const DEFAULT_PAINT_GRADIENT_COLOR := "#536DFE"
const DEFAULT_FLOOR_COLOR := "#C9C6BD"
const DEFAULT_FLOOR_DESIGN := "Square Grid"
const DEFAULT_CEILING_DESIGN := "Double-Step Cove Tray"
const VALID_BALCONY_DENSITIES := ["Low", "Medium", "High"]
const DEFAULT_BALCONY_DENSITY := "Medium"
const VALID_CEILING_DESIGNS := [
	"Double-Step Cove Tray", "Modern Coffered Grid", "Circular Medallion Feature"
]
const VALID_FLOOR_DESIGNS := [
	"Square Grid",
	"Seamless",
	"Straight Lay",
	"Brick Bond",
	"Diagonal Grid",
	"Herringbone",
	"Chevron",
	"Basket Weave",
	"Versailles Pattern",
	"Hexagonal"
]
const ROOM_EDGE_MARGIN_METRES := 0.2
const CORRIDOR_HALF_WIDTH_METRES := 1.6
const MIN_ROOM_WIDTH_METRES := 3.4
const MIN_ROOM_DEPTH_METRES := 3.2
const MIN_FRONT_ENTRY_CLEAR_WIDTH_METRES := 4.8
const MIN_FRONT_ENTRY_PIER_PAIR_METRES := 0.30


static func get_minimum_building_width_for_floor_count(requested_floor_count: int) -> int:
	return MIN_BUILDING_WIDTH_METRES if requested_floor_count <= 1 else MIN_MULTIFLOOR_VERTICAL_ACCESS_WIDTH_METRES


static func get_minimum_building_depth_for_floor_count(requested_floor_count: int) -> int:
	return MIN_BUILDING_DEPTH_METRES if requested_floor_count <= 1 else MIN_MULTIFLOOR_VERTICAL_ACCESS_DEPTH_METRES


static func supports_ground_floor_lobby_layout(
	room_count: int,
	building_width: float,
	building_depth: float,
	elevator_count: int,
	staircase_count: int,
	corridor_layout: String
) -> bool:
	if room_count <= 1:
		return true
	var front_segments := BuildingInternalLayoutScript.get_room_row_segments(
		building_width, building_depth, elevator_count, staircase_count, corridor_layout, true
	)
	if front_segments.size() != 1:
		return true
	var rear_segments := BuildingInternalLayoutScript.get_room_row_segments(
		building_width, building_depth, elevator_count, staircase_count, corridor_layout, false
	)
	var front_capacity := BuildingInternalLayoutScript.get_row_capacity(front_segments, MIN_ROOM_WIDTH_METRES)
	var rear_capacity := BuildingInternalLayoutScript.get_row_capacity(rear_segments, MIN_ROOM_WIDTH_METRES)
	var front_count := floori(float(room_count) * 0.5)
	if front_count % 2 == 0:
		front_count -= 1
	var minimum_front := maxi(0, room_count - rear_capacity)
	var maximum_front := mini(room_count, front_capacity)
	# Oversized room requests are normalized by the ordinary room-capacity
	# check later in apply_configuration; do not enlarge the footprint for a
	# count that the selected room rows cannot physically hold.
	if minimum_front > maximum_front:
		return true
	front_count = clampi(front_count, minimum_front, maximum_front)
	if front_count <= 1:
		return true
	var flank_count := front_count - 1
	var left_flank_count := floori(float(flank_count) * 0.5)
	var right_flank_count := flank_count - left_flank_count
	var maximum_flank_count := maxi(left_flank_count, right_flank_count)
	var usable_width := building_width - ROOM_EDGE_MARGIN_METRES * 2.0
	var maximum_lobby_width := usable_width - float(maximum_flank_count * 2) * MIN_ROOM_WIDTH_METRES
	return maximum_lobby_width + 0.001 >= MIN_FRONT_ENTRY_CLEAR_WIDTH_METRES + MIN_FRONT_ENTRY_PIER_PAIR_METRES


static func get_floor_function_availability(requested_floor_count: int) -> Dictionary:
	var safe_floor_count := clampi(requested_floor_count, MIN_FLOOR_COUNT, MAX_FLOOR_COUNT)
	return {
		"stairs": safe_floor_count > 1,
		"elevators": safe_floor_count > 1,
		"roof": safe_floor_count <= 4,
		"skyscraper_body": safe_floor_count >= MIN_SKYSCRAPER_FLOOR_COUNT
	}


static func _minimum_room_row_width(room_count: int, merge_lobby: bool, building_width: float) -> float:
	var usable_width := building_width - ROOM_EDGE_MARGIN_METRES * 2.0
	if room_count <= 0 or usable_width <= 0.0:
		return 0.0
	if merge_lobby and room_count > 1:
		return usable_width / float(room_count + 1)
	return usable_width / float(room_count)


static func _minimum_stair_reserved_room_row_width(room_count: int, building_width: float) -> float:
	if room_count <= 0:
		return INF
	var usable_after_core := building_width - ROOM_EDGE_MARGIN_METRES * 2.0 - BuildingShapeProfiles.STAIR_ROOM_WIDTH_METRES
	if usable_after_core <= 0.0:
		return 0.0
	var rooms_on_wider_side := ceili(float(room_count) * 0.5)
	return (usable_after_core * 0.5) / float(rooms_on_wider_side)


static func can_support_rooms_per_floor(
	room_count: int,
	building_width: float,
	building_depth: float,
	shape: String = DEFAULT_BUILDING_SHAPE,
	has_stairwell: bool = false,
	elevator_count: int = 0,
	staircase_count: int = -1,
	corridor_layout: String = "Straight"
) -> bool:
	if room_count < MIN_ROOMS_PER_FLOOR or room_count > MAX_ROOMS_PER_FLOOR:
		return false
	if building_width <= 0.0 or building_depth <= 0.0:
		return false
	var resolved_staircase_count := staircase_count if staircase_count >= 0 else (1 if has_stairwell else 0)
	var normalized_shape := BuildingShapeProfiles.normalise(shape)
	if normalized_shape != DEFAULT_BUILDING_SHAPE:
		return room_count <= BuildingShapeProfiles.get_max_supported_rooms_per_floor(
			normalized_shape, building_width, building_depth, MIN_ROOM_WIDTH_METRES, has_stairwell
		)
	return room_count <= BuildingInternalLayoutScript.get_max_supported_rooms_per_floor(
		building_width, building_depth, elevator_count, resolved_staircase_count,
		corridor_layout, MIN_ROOM_WIDTH_METRES
	)


static func get_max_supported_rooms_per_floor(
	building_width: float,
	building_depth: float,
	shape: String = DEFAULT_BUILDING_SHAPE,
	has_stairwell: bool = false,
	elevator_count: int = 0,
	staircase_count: int = -1,
	corridor_layout: String = "Straight"
) -> int:
	if building_width <= 0.0 or building_depth <= 0.0:
		return 0
	var resolved_staircase_count := staircase_count if staircase_count >= 0 else (1 if has_stairwell else 0)
	var normalized_shape := BuildingShapeProfiles.normalise(shape)
	if normalized_shape != DEFAULT_BUILDING_SHAPE:
		return clampi(
			BuildingShapeProfiles.get_max_supported_rooms_per_floor(
				normalized_shape, building_width, building_depth, MIN_ROOM_WIDTH_METRES, has_stairwell
			),
			0,
			MAX_ROOMS_PER_FLOOR
		)
	return BuildingInternalLayoutScript.get_max_supported_rooms_per_floor(
		building_width, building_depth, elevator_count, resolved_staircase_count,
		corridor_layout, MIN_ROOM_WIDTH_METRES
	)


var configuration: Dictionary = {
	"building_shape": DEFAULT_BUILDING_SHAPE,
	"floor_count": 10,
	"rooms_per_floor": 12,
	"building_width_metres": 48,
	"building_depth_metres": 32,
	"door_type": "Push/Pull",
	"door_design": DEFAULT_DOOR_DESIGN,
	"building_body_type": DEFAULT_BUILDING_BODY_TYPE,
	"exterior_paint_color": DEFAULT_EXTERIOR_PAINT_COLOR,
	"interior_paint_color": DEFAULT_INTERIOR_PAINT_COLOR,
	"exterior_paint_gradient_enabled": false,
	"exterior_paint_gradient_color": DEFAULT_PAINT_GRADIENT_COLOR,
	"exterior_paint_gradient_direction": 0,
	"interior_paint_gradient_enabled": false,
	"interior_paint_gradient_color": DEFAULT_PAINT_GRADIENT_COLOR,
	"interior_paint_gradient_direction": 0,
	"floor_design": DEFAULT_FLOOR_DESIGN,
	"floor_color": DEFAULT_FLOOR_COLOR,
	"ceiling_design": DEFAULT_CEILING_DESIGN,
	"balcony_enabled": false,
	"balcony_density": DEFAULT_BALCONY_DENSITY,
	"stairs_enabled": true,
	"elevators_enabled": true,
	"staircase_count": 1,
	"elevator_count": 2,
	"corridor_layout": "Straight"
}


func _failure_result(message: String, stage: String, incoming: Dictionary, preview_target: Node = null) -> Dictionary:
	var lines: Array[String] = [
		"DIGITAL WORLD BUILDING CREATION DIAGNOSTICS",
		"Stage: " + stage,
		"Failure: " + message
	]
	var keys := incoming.keys()
	keys.sort()
	for key in keys:
		lines.append("Requested %s: %s" % [str(key), str(incoming[key])])
	if is_instance_valid(preview_target):
		var current_footprint: Variant = preview_target.get_meta("building_footprint_metres", Vector2.ZERO)
		if current_footprint is Vector2:
			lines.append("Current footprint: %.1f m × %.1f m" % [current_footprint.x, current_footprint.y])
		lines.append("Current floors: %s" % str(preview_target.get_meta("building_floor_count", "unknown")))
		lines.append("Current rooms per floor: %s" % str(preview_target.get_meta("rooms_per_floor", "unknown")))
		var target_failure := str(preview_target.get_meta("last_build_configuration_failure", ""))
		if not target_failure.is_empty():
			lines.append("")
			lines.append("TEST FACTORY DIAGNOSTICS:")
			lines.append(target_failure)
	return {
		"ok": false,
		"error": message,
		"stage": stage,
		"debug_log": "\n".join(lines)
	}


func _normalise_paint_color(value: Variant) -> String:
	var hex_value := str(value).strip_edges().trim_prefix("#")
	if hex_value.length() != 6 or not Color.html_is_valid(hex_value):
		return ""
	return "#" + hex_value.to_upper()


func apply_configuration(preview_target: Node, incoming: Dictionary) -> Dictionary:
	if incoming.has("building_style"):
		return _failure_result("The retired Building Style field has been replaced by Building Body Type.", "configuration_validation", incoming)
	if not is_instance_valid(preview_target):
		return _failure_result("The building preview target is unavailable.", "preview_target_validation", incoming, preview_target)
	if not preview_target.has_method("apply_building_configuration"):
		return _failure_result("The preview target does not support complete building configuration updates.", "preview_target_validation", incoming, preview_target)

	# Old saved careers may still submit the retired Glass Type field. Treat a
	# legacy-only payload as a no-op instead of rebuilding the preview from defaults.
	var legacy_only_payload := incoming.has("glass_type") and incoming.size() == 1
	if legacy_only_payload:
		return {
			"ok": true,
			"configuration": configuration.duplicate(true),
			"automatic_adjustments": [],
			"ignored_legacy_fields": ["glass_type"]
		}

	var requested_building_shape := str(incoming.get("building_shape", configuration.get("building_shape", DEFAULT_BUILDING_SHAPE)))
	var requested_floor_count := int(incoming.get("floor_count", configuration.get("floor_count", 10)))
	var requested_rooms_per_floor := int(incoming.get("rooms_per_floor", configuration.get("rooms_per_floor", 12)))
	var requested_building_width := int(incoming.get("building_width_metres", configuration.get("building_width_metres", MIN_BUILDING_WIDTH_METRES)))
	var requested_building_depth := int(incoming.get("building_depth_metres", configuration.get("building_depth_metres", MIN_BUILDING_DEPTH_METRES)))
	var requested_door_type := str(incoming.get("door_type", configuration.get("door_type", "Push/Pull")))
	var requested_door_design := str(incoming.get("door_design", configuration.get("door_design", DEFAULT_DOOR_DESIGN)))
	var requested_building_body_type := str(incoming.get("building_body_type", configuration.get("building_body_type", DEFAULT_BUILDING_BODY_TYPE)))
	var requested_balcony_enabled := bool(incoming.get("balcony_enabled", configuration.get("balcony_enabled", false)))
	var requested_balcony_density := str(incoming.get("balcony_density", configuration.get("balcony_density", DEFAULT_BALCONY_DENSITY)))
	var requested_stairs_enabled := bool(incoming.get("stairs_enabled", configuration.get("stairs_enabled", true)))
	var requested_elevators_enabled := bool(incoming.get("elevators_enabled", configuration.get("elevators_enabled", true)))
	var requested_staircase_count := int(incoming.get("staircase_count", configuration.get("staircase_count", 1)))
	var requested_elevator_count := int(incoming.get("elevator_count", configuration.get("elevator_count", 2)))
	var requested_corridor_layout := BuildingInternalLayoutScript.normalise_corridor_layout(
		incoming.get("corridor_layout", configuration.get("corridor_layout", "Straight"))
	)
	var requested_exterior_paint_color := _normalise_paint_color(
		incoming.get("exterior_paint_color", configuration.get("exterior_paint_color", DEFAULT_EXTERIOR_PAINT_COLOR))
	)
	var requested_interior_paint_color := _normalise_paint_color(
		incoming.get("interior_paint_color", configuration.get("interior_paint_color", DEFAULT_INTERIOR_PAINT_COLOR))
	)
	var requested_exterior_gradient_enabled := bool(incoming.get(
		"exterior_paint_gradient_enabled", configuration.get("exterior_paint_gradient_enabled", false)
	))
	var requested_exterior_gradient_color := _normalise_paint_color(incoming.get(
		"exterior_paint_gradient_color", configuration.get("exterior_paint_gradient_color", DEFAULT_PAINT_GRADIENT_COLOR)
	))
	var requested_exterior_gradient_direction := int(incoming.get(
		"exterior_paint_gradient_direction", configuration.get("exterior_paint_gradient_direction", 0)
	))
	var requested_interior_gradient_enabled := bool(incoming.get(
		"interior_paint_gradient_enabled", configuration.get("interior_paint_gradient_enabled", false)
	))
	var requested_interior_gradient_color := _normalise_paint_color(incoming.get(
		"interior_paint_gradient_color", configuration.get("interior_paint_gradient_color", DEFAULT_PAINT_GRADIENT_COLOR)
	))
	var requested_interior_gradient_direction := int(incoming.get(
		"interior_paint_gradient_direction", configuration.get("interior_paint_gradient_direction", 0)
	))
	var requested_floor_design := str(incoming.get("floor_design", configuration.get("floor_design", DEFAULT_FLOOR_DESIGN)))
	var requested_floor_color := _normalise_paint_color(
		incoming.get("floor_color", configuration.get("floor_color", DEFAULT_FLOOR_COLOR))
	)
	var requested_ceiling_design := str(incoming.get("ceiling_design", configuration.get("ceiling_design", DEFAULT_CEILING_DESIGN)))

	if not VALID_BUILDING_SHAPES.has(requested_building_shape):
		return _failure_result("Choose one of the 15 supported building structural shapes.", "configuration_validation", incoming, preview_target)
	if preview_target.has_method("supports_building_shape") and not bool(preview_target.call("supports_building_shape", requested_building_shape)):
		return _failure_result(
			"The selected shape is listed in the Worksite picker, but this preview target does not yet generate shape-specific geometry.",
			"building_shape_generation",
			incoming,
			preview_target
		)
	if requested_floor_count < MIN_FLOOR_COUNT or requested_floor_count > MAX_FLOOR_COUNT:
		return _failure_result("Choose a floor count from 1 to 30.", "configuration_validation", incoming, preview_target)
	if requested_rooms_per_floor < MIN_ROOMS_PER_FLOOR or requested_rooms_per_floor > MAX_ROOMS_PER_FLOOR:
		return _failure_result("Choose between 2 and 100 rooms per floor.", "configuration_validation", incoming, preview_target)
	if requested_building_width < MIN_BUILDING_WIDTH_METRES or requested_building_width > MAX_BUILDING_WIDTH_METRES or posmod(requested_building_width, BUILDING_DIMENSION_STEP_METRES) != 0:
		return _failure_result("Building width must be between 10 and 400 metres in 2 metre increments.", "footprint_validation", incoming, preview_target)
	if requested_building_depth < MIN_BUILDING_DEPTH_METRES or requested_building_depth > MAX_BUILDING_DEPTH_METRES or posmod(requested_building_depth, BUILDING_DIMENSION_STEP_METRES) != 0:
		return _failure_result("Building depth must be between 10 and 400 metres in 2 metre increments.", "footprint_validation", incoming, preview_target)

	if (requested_floor_count <= 1):
		requested_stairs_enabled = false
		requested_elevators_enabled = false
		requested_staircase_count = 0
		requested_elevator_count = 0
	else:
		if not requested_stairs_enabled and not requested_elevators_enabled:
			return _failure_result(
				"A building with two or more floors must keep at least one vertical-access system enabled.",
				"vertical_access_validation", incoming, preview_target
			)
		if requested_stairs_enabled and (requested_staircase_count < 1 or requested_staircase_count > MAX_VERTICAL_ACCESS_CORES):
			return _failure_result("Choose between 1 and 3 internal staircase rooms, or disable stairs.", "vertical_access_validation", incoming, preview_target)
		if requested_elevators_enabled and (requested_elevator_count < 1 or requested_elevator_count > MAX_VERTICAL_ACCESS_CORES):
			return _failure_result("Choose between 1 and 3 internal elevator shafts, or disable elevators.", "vertical_access_validation", incoming, preview_target)
		if not requested_stairs_enabled:
			requested_staircase_count = 0
		if not requested_elevators_enabled:
			requested_elevator_count = 0

	var original_building_width := requested_building_width
	var original_building_depth := requested_building_depth
	var required_width := BuildingInternalLayoutScript.get_required_building_width_metres(
		requested_elevator_count, requested_staircase_count, requested_corridor_layout
	)
	var required_depth := BuildingInternalLayoutScript.get_required_building_depth_metres(
		requested_staircase_count, requested_elevator_count
	)
	requested_building_width = maxi(
		requested_building_width,
		ceili(required_width / float(BUILDING_DIMENSION_STEP_METRES)) * BUILDING_DIMENSION_STEP_METRES
	)
	requested_building_depth = maxi(
		requested_building_depth,
		ceili(required_depth / float(BUILDING_DIMENSION_STEP_METRES)) * BUILDING_DIMENSION_STEP_METRES
	)
	var can_support_requested_access := true
	if preview_target.has_method("can_support_vertical_access"):
		can_support_requested_access = bool(preview_target.call(
			"can_support_vertical_access", requested_floor_count, float(requested_building_depth),
			float(requested_building_width), requested_building_shape, requested_elevator_count,
			requested_staircase_count, requested_corridor_layout
		))
	while not can_support_requested_access and (
		requested_building_width < MAX_BUILDING_WIDTH_METRES
		or requested_building_depth < MAX_BUILDING_DEPTH_METRES
	):
		if requested_building_width < MAX_BUILDING_WIDTH_METRES:
			requested_building_width += BUILDING_DIMENSION_STEP_METRES
		if requested_building_depth < MAX_BUILDING_DEPTH_METRES:
			requested_building_depth += BUILDING_DIMENSION_STEP_METRES
		can_support_requested_access = bool(preview_target.call(
			"can_support_vertical_access", requested_floor_count, float(requested_building_depth),
			float(requested_building_width), requested_building_shape, requested_elevator_count,
			requested_staircase_count, requested_corridor_layout
		))
	if not can_support_requested_access:
		return _failure_result(
			"The selected internal elevator and staircase rooms do not fit within the building footprint.",
			"vertical_access_capacity", incoming, preview_target
		)

	# The conventional ground-floor lobby merges two standard bays. When an
	# even room count forces three or another odd number of flank rooms onto
	# one elevation, preserve the minimum room widths and entrance piers by
	# expanding the footprint before considering any room-count reduction.
	while not supports_ground_floor_lobby_layout(
		requested_rooms_per_floor, float(requested_building_width), float(requested_building_depth),
		requested_elevator_count, requested_staircase_count, requested_corridor_layout
	) and requested_building_width < MAX_BUILDING_WIDTH_METRES:
		requested_building_width += BUILDING_DIMENSION_STEP_METRES

	var automatic_adjustments: Array[String] = []
	if requested_building_width != original_building_width:
		automatic_adjustments.append(
			"Building width automatically adjusted from %d m to %d m for the selected internal core, corridor and ground-floor lobby layout."
			% [original_building_width, requested_building_width]
		)
	if requested_building_depth != original_building_depth:
		automatic_adjustments.append(
			"Building depth automatically adjusted from %d m to %d m for the selected internal access rooms."
			% [original_building_depth, requested_building_depth]
		)
	var floor_function_availability := get_floor_function_availability(requested_floor_count)
	var maximum_supported_rooms := get_max_supported_rooms_per_floor(
		float(requested_building_width), float(requested_building_depth), requested_building_shape,
		false, requested_elevator_count, requested_staircase_count, requested_corridor_layout
	)
	while maximum_supported_rooms < MIN_ROOMS_PER_FLOOR and (
		requested_building_width < MAX_BUILDING_WIDTH_METRES
		or requested_building_depth < MAX_BUILDING_DEPTH_METRES
	):
		if requested_building_width < MAX_BUILDING_WIDTH_METRES:
			requested_building_width += BUILDING_DIMENSION_STEP_METRES
		if requested_building_depth < MAX_BUILDING_DEPTH_METRES:
			requested_building_depth += BUILDING_DIMENSION_STEP_METRES
		maximum_supported_rooms = get_max_supported_rooms_per_floor(
			float(requested_building_width), float(requested_building_depth), requested_building_shape,
			false, requested_elevator_count, requested_staircase_count, requested_corridor_layout
		)
	if maximum_supported_rooms < MIN_ROOMS_PER_FLOOR:
		return _failure_result(
			"This building footprint cannot accommodate the minimum room dimensions and required circulation space.",
			"room_capacity_validation",
			incoming,
			preview_target
		)
	if requested_building_width != original_building_width and automatic_adjustments.is_empty():
		automatic_adjustments.append(
			"Building width automatically adjusted from %d m to %d m for vertical access and room capacity."
			% [original_building_width, requested_building_width]
		)
	elif requested_building_width != original_building_width and not automatic_adjustments[0].contains("Building width"):
		automatic_adjustments.append(
			"Building width further adjusted to %d m for minimum room capacity." % requested_building_width
		)
	if requested_building_depth != original_building_depth and not automatic_adjustments[0].contains("Building depth"):
		automatic_adjustments.append(
			"Building depth further adjusted to %d m for minimum room capacity." % requested_building_depth
		)
	requested_rooms_per_floor = mini(requested_rooms_per_floor, maximum_supported_rooms)
	if not VALID_DOOR_TYPES.has(requested_door_type):
		return _failure_result("Choose Sliding or Push/Pull for the door opening type.", "configuration_validation", incoming, preview_target)
	if not VALID_DOOR_DESIGNS.has(requested_door_design):
		return _failure_result("Choose Glass, Metal or Wood for the door system.", "configuration_validation", incoming, preview_target)
	if not VALID_BUILDING_BODY_TYPES.has(requested_building_body_type):
		return _failure_result("Choose Conventional Body or Skyscraper Body for the building body type.", "configuration_validation", incoming, preview_target)
	if requested_building_body_type == "Skyscraper Body" and requested_floor_count < MIN_SKYSCRAPER_FLOOR_COUNT:
		requested_building_body_type = DEFAULT_BUILDING_BODY_TYPE
	if not VALID_BALCONY_DENSITIES.has(requested_balcony_density):
		return _failure_result("Choose Low, Medium or High for balcony density.", "configuration_validation", incoming, preview_target)
	if requested_exterior_paint_color.is_empty() or requested_interior_paint_color.is_empty():
		return _failure_result("Choose valid six-digit HEX colors for both exterior and interior paint.", "configuration_validation", incoming, preview_target)
	if requested_exterior_gradient_color.is_empty() or requested_interior_gradient_color.is_empty():
		return _failure_result("Choose valid six-digit HEX colors for both gradient endpoints.", "configuration_validation", incoming, preview_target)
	if requested_exterior_gradient_direction < 0 or requested_exterior_gradient_direction > 3 or requested_interior_gradient_direction < 0 or requested_interior_gradient_direction > 3:
		return _failure_result("Gradient direction must be Vertical, Horizontal, Diagonal or Radial.", "configuration_validation", incoming, preview_target)
	if not VALID_FLOOR_DESIGNS.has(requested_floor_design):
		return _failure_result("Choose one of the ten supported floor designs.", "configuration_validation", incoming, preview_target)
	if requested_floor_color.is_empty():
		return _failure_result("Choose a valid six-digit HEX floor color.", "configuration_validation", incoming, preview_target)
	if not VALID_CEILING_DESIGNS.has(requested_ceiling_design):
		return _failure_result("Choose one of the three supported POP ceiling designs.", "configuration_validation", incoming, preview_target)

	var requested_configuration := {
		"building_shape": requested_building_shape,
		"floor_count": requested_floor_count,
		"rooms_per_floor": requested_rooms_per_floor,
		"building_width_metres": requested_building_width,
		"building_depth_metres": requested_building_depth,
		"door_type": requested_door_type,
		"door_design": requested_door_design,
		"building_body_type": requested_building_body_type,
		"balcony_enabled": requested_balcony_enabled,
		"balcony_density": requested_balcony_density,
		"stairs_enabled": requested_stairs_enabled,
		"elevators_enabled": requested_elevators_enabled,
		"staircase_count": requested_staircase_count,
		"elevator_count": requested_elevator_count,
		"corridor_layout": requested_corridor_layout,
		"exterior_paint_color": requested_exterior_paint_color,
		"interior_paint_color": requested_interior_paint_color,
		"exterior_paint_gradient_enabled": requested_exterior_gradient_enabled,
		"exterior_paint_gradient_color": requested_exterior_gradient_color,
		"exterior_paint_gradient_direction": requested_exterior_gradient_direction,
		"interior_paint_gradient_enabled": requested_interior_gradient_enabled,
		"interior_paint_gradient_color": requested_interior_gradient_color,
		"interior_paint_gradient_direction": requested_interior_gradient_direction,
		"floor_design": requested_floor_design,
		"floor_color": requested_floor_color,
		"ceiling_design": requested_ceiling_design,
		"floor_function_availability": floor_function_availability.duplicate(true),
		"roof_enabled": bool(floor_function_availability["roof"]),
		"automatic_roof_policy": "hip_roof_1_to_4_floors_roofless_5_plus",
		"single_floor_vertical_access": "no_stairs_no_elevator"
	}
	var applied := bool(preview_target.call("apply_building_configuration", requested_configuration))
	if not applied:
		var target_message := str(preview_target.get_meta("last_build_configuration_failure", ""))
		if target_message.is_empty():
			target_message = "The Test Factory returned false without a recorded failure reason."
		return _failure_result(
			"The Test Factory could not rebuild with the selected building configuration. " + target_message,
			"procedural_rebuild",
			incoming,
			preview_target
		)

	configuration = requested_configuration.duplicate(true)
	preview_target.set_meta("building_engine_configuration", configuration.duplicate(true))
	preview_target.set_meta("building_engine_building_shape", requested_building_shape)
	preview_target.set_meta("building_engine_floor_count", requested_floor_count)
	preview_target.set_meta("building_engine_rooms_per_floor", requested_rooms_per_floor)
	preview_target.set_meta("building_engine_building_width_metres", requested_building_width)
	preview_target.set_meta("building_engine_building_depth_metres", requested_building_depth)
	preview_target.set_meta("building_engine_maximum_rooms_per_floor", MAX_ROOMS_PER_FLOOR)
	preview_target.set_meta("building_engine_maximum_supported_rooms_per_floor", maximum_supported_rooms)
	preview_target.set_meta("building_engine_door_type", requested_door_type)
	preview_target.set_meta("building_engine_door_design", requested_door_design)
	preview_target.set_meta("building_engine_building_body_type", requested_building_body_type)
	preview_target.set_meta("building_engine_glazing_profile", "opaque_reflective_blue_architectural_glass_shared_across_all_buildings")
	preview_target.set_meta("building_engine_balcony_enabled", requested_balcony_enabled)
	preview_target.set_meta("building_engine_balcony_density", requested_balcony_density)
	preview_target.set_meta("building_engine_exterior_paint_color", requested_exterior_paint_color)
	preview_target.set_meta("building_engine_interior_paint_color", requested_interior_paint_color)
	preview_target.set_meta("building_engine_exterior_paint_gradient_enabled", requested_exterior_gradient_enabled)
	preview_target.set_meta("building_engine_exterior_paint_gradient_color", requested_exterior_gradient_color)
	preview_target.set_meta("building_engine_exterior_paint_gradient_direction", requested_exterior_gradient_direction)
	preview_target.set_meta("building_engine_interior_paint_gradient_enabled", requested_interior_gradient_enabled)
	preview_target.set_meta("building_engine_interior_paint_gradient_color", requested_interior_gradient_color)
	preview_target.set_meta("building_engine_interior_paint_gradient_direction", requested_interior_gradient_direction)
	preview_target.set_meta("building_engine_floor_design", requested_floor_design)
	preview_target.set_meta("building_engine_floor_color", requested_floor_color)
	preview_target.set_meta("building_engine_ceiling_design", requested_ceiling_design)
	preview_target.set_meta("building_engine_automatic_roof_policy", "hip_roof_1_to_4_floors_roofless_5_plus")
	preview_target.set_meta("building_engine_single_floor_vertical_access", "no_stairs_no_elevator")
	preview_target.set_meta("building_engine_automatic_adjustments", automatic_adjustments.duplicate())
	preview_target.set_meta("building_engine_floor_function_availability", floor_function_availability.duplicate(true))
	preview_target.set_meta("building_engine_stairs_enabled", requested_stairs_enabled)
	preview_target.set_meta("building_engine_elevators_enabled", requested_elevators_enabled)
	preview_target.set_meta("building_engine_staircase_count", requested_staircase_count)
	preview_target.set_meta("building_engine_elevator_count", requested_elevator_count)
	preview_target.set_meta("building_engine_corridor_layout", requested_corridor_layout)
	preview_target.set_meta("building_engine_roof_enabled", bool(floor_function_availability["roof"]))
	return {
		"ok": true,
		"configuration": configuration.duplicate(true),
		"automatic_adjustments": automatic_adjustments.duplicate()
	}
