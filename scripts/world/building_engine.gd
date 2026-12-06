extends RefCounted

const BuildingShapeProfiles = preload("res://scripts/world/building_shape_profiles.gd")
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
const MAX_BUILDING_DEPTH_METRES := 400
const BUILDING_DIMENSION_STEP_METRES := 2
const VALID_DOOR_TYPES := ["Sliding", "Push/Pull"]
const VALID_DOOR_DESIGNS := ["Glass", "Metal", "Wooden", "Composite", "Frosted Glass"]
const DEFAULT_DOOR_DESIGN := "Metal"
const MIN_SKYSCRAPER_FLOOR_COUNT := 10
const VALID_BUILDING_BODY_TYPES := ["Conventional Body", "Skyscraper Body"]
const DEFAULT_BUILDING_BODY_TYPE := "Conventional Body"
const VALID_GLASS_TYPES := ["Transparent", "Tinted"]
const DEFAULT_GLASS_TYPE := "Tinted"
const DEFAULT_EXTERIOR_PAINT_COLOR := "#C4C1B8"
const DEFAULT_INTERIOR_PAINT_COLOR := "#E5E1D8"
const DEFAULT_FLOOR_COLOR := "#C9C6BD"
const DEFAULT_FLOOR_DESIGN := "Square Grid"
const DEFAULT_CEILING_DESIGN := "Layered Rectangle"
const VALID_BALCONY_DENSITIES := ["Low", "Medium", "High"]
const DEFAULT_BALCONY_DENSITY := "Medium"
const VALID_CEILING_DESIGNS := [
	"Layered Rectangle", "Circular Medallion", "Wave Cove", "Geometric Coffers", "Floating Tray",
	"Classic Ornamental", "Linear Slats", "Diamond Geometry", "Stepped Perimeter", "Modern Shadow Reveal"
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

var configuration: Dictionary = {
	"building_shape": DEFAULT_BUILDING_SHAPE,
	"floor_count": 10,
	"rooms_per_floor": 12,
	"building_width_metres": 48,
	"building_depth_metres": 32,
	"door_type": "Push/Pull",
	"door_design": DEFAULT_DOOR_DESIGN,
	"building_body_type": DEFAULT_BUILDING_BODY_TYPE,
	"glass_type": DEFAULT_GLASS_TYPE,
	"exterior_paint_color": DEFAULT_EXTERIOR_PAINT_COLOR,
	"interior_paint_color": DEFAULT_INTERIOR_PAINT_COLOR,
	"floor_design": DEFAULT_FLOOR_DESIGN,
	"floor_color": DEFAULT_FLOOR_COLOR,
	"ceiling_design": DEFAULT_CEILING_DESIGN,
	"balcony_enabled": false,
	"balcony_density": DEFAULT_BALCONY_DENSITY
}


func _normalise_paint_color(value: Variant) -> String:
	var hex_value := str(value).strip_edges().trim_prefix("#")
	if hex_value.length() != 6 or not Color.html_is_valid(hex_value):
		return ""
	return "#" + hex_value.to_upper()


func apply_configuration(preview_target: Node, incoming: Dictionary) -> Dictionary:
	if incoming.has("building_style"):
		return {"ok": false, "error": "The retired Building Style field has been replaced by Building Body Type."}
	if not is_instance_valid(preview_target):
		return {"ok": false, "error": "The building preview target is unavailable."}
	if not preview_target.has_method("apply_building_configuration"):
		return {"ok": false, "error": "The preview target does not support complete building configuration updates."}

	var requested_building_shape := str(incoming.get("building_shape", configuration.get("building_shape", DEFAULT_BUILDING_SHAPE)))
	var requested_floor_count := int(incoming.get("floor_count", configuration.get("floor_count", 10)))
	var requested_rooms_per_floor := int(incoming.get("rooms_per_floor", configuration.get("rooms_per_floor", 12)))
	var requested_building_width := int(incoming.get("building_width_metres", configuration.get("building_width_metres", MIN_BUILDING_WIDTH_METRES)))
	var requested_building_depth := int(incoming.get("building_depth_metres", configuration.get("building_depth_metres", MIN_BUILDING_DEPTH_METRES)))
	var requested_door_type := str(incoming.get("door_type", configuration.get("door_type", "Push/Pull")))
	var requested_door_design := str(incoming.get("door_design", configuration.get("door_design", DEFAULT_DOOR_DESIGN)))
	var requested_building_body_type := str(incoming.get("building_body_type", configuration.get("building_body_type", DEFAULT_BUILDING_BODY_TYPE)))
	var requested_glass_type := str(incoming.get("glass_type", configuration.get("glass_type", DEFAULT_GLASS_TYPE)))
	var requested_balcony_enabled := bool(incoming.get("balcony_enabled", configuration.get("balcony_enabled", false)))
	var requested_balcony_density := str(incoming.get("balcony_density", configuration.get("balcony_density", DEFAULT_BALCONY_DENSITY)))
	var requested_exterior_paint_color := _normalise_paint_color(
		incoming.get("exterior_paint_color", configuration.get("exterior_paint_color", DEFAULT_EXTERIOR_PAINT_COLOR))
	)
	var requested_interior_paint_color := _normalise_paint_color(
		incoming.get("interior_paint_color", configuration.get("interior_paint_color", DEFAULT_INTERIOR_PAINT_COLOR))
	)
	var requested_floor_design := str(incoming.get("floor_design", configuration.get("floor_design", DEFAULT_FLOOR_DESIGN)))
	var requested_floor_color := _normalise_paint_color(
		incoming.get("floor_color", configuration.get("floor_color", DEFAULT_FLOOR_COLOR))
	)
	var requested_ceiling_design := str(incoming.get("ceiling_design", configuration.get("ceiling_design", DEFAULT_CEILING_DESIGN)))

	if not VALID_BUILDING_SHAPES.has(requested_building_shape):
		return {"ok": false, "error": "Choose one of the 15 supported building structural shapes."}
	if requested_floor_count < MIN_FLOOR_COUNT or requested_floor_count > MAX_FLOOR_COUNT:
		return {"ok": false, "error": "Choose a floor count from 1 to 30."}
	if requested_rooms_per_floor < MIN_ROOMS_PER_FLOOR or requested_rooms_per_floor > MAX_ROOMS_PER_FLOOR:
		return {"ok": false, "error": "Choose between 2 and 100 rooms per floor."}
	if requested_building_width < MIN_BUILDING_WIDTH_METRES or requested_building_width > MAX_BUILDING_WIDTH_METRES or posmod(requested_building_width, BUILDING_DIMENSION_STEP_METRES) != 0:
		return {"ok": false, "error": "Building width must be between 10 and 400 metres in 2 metre increments."}
	if requested_building_depth < MIN_BUILDING_DEPTH_METRES or requested_building_depth > MAX_BUILDING_DEPTH_METRES or posmod(requested_building_depth, BUILDING_DIMENSION_STEP_METRES) != 0:
		return {"ok": false, "error": "Building depth must be between 10 and 400 metres in 2 metre increments."}
	var maximum_supported_rooms := MAX_ROOMS_PER_FLOOR
	if preview_target.has_method("get_max_supported_rooms_per_floor"):
		maximum_supported_rooms = int(preview_target.call(
			"get_max_supported_rooms_per_floor",
			float(requested_building_width),
			float(requested_building_depth)
		))
	if requested_building_shape != DEFAULT_BUILDING_SHAPE:
		maximum_supported_rooms = mini(
			maximum_supported_rooms,
			int(BuildingShapeProfiles.get_max_supported_rooms_per_floor(
				requested_building_shape,
				float(requested_building_width),
				float(requested_building_depth)
			))
		)
	maximum_supported_rooms = clampi(maximum_supported_rooms, 0, MAX_ROOMS_PER_FLOOR)
	if maximum_supported_rooms < MIN_ROOMS_PER_FLOOR:
		return {"ok": false, "error": "This building footprint cannot fit the stairwell, paired elevator core and minimum room dimensions."}
	if requested_rooms_per_floor > maximum_supported_rooms:
		return {
			"ok": false,
			"error": "This building footprint supports up to %d rooms per floor while preserving the required room-owned window clearance." % maximum_supported_rooms
		}
	if not VALID_DOOR_TYPES.has(requested_door_type):
		return {"ok": false, "error": "Choose Sliding or Push/Pull for the door opening type."}
	if not VALID_DOOR_DESIGNS.has(requested_door_design):
		return {"ok": false, "error": "Choose Glass, Metal, Wooden, Composite or Frosted Glass for the door design."}
	if not VALID_BUILDING_BODY_TYPES.has(requested_building_body_type):
		return {"ok": false, "error": "Choose Conventional Body or Skyscraper Body for the building body type."}
	if requested_building_body_type == "Skyscraper Body" and requested_floor_count < MIN_SKYSCRAPER_FLOOR_COUNT:
		requested_building_body_type = DEFAULT_BUILDING_BODY_TYPE
	if not VALID_GLASS_TYPES.has(requested_glass_type):
		return {"ok": false, "error": "Choose Transparent or Tinted for the building glass type."}
	if not VALID_BALCONY_DENSITIES.has(requested_balcony_density):
		return {"ok": false, "error": "Choose Low, Medium or High for balcony density."}
	if requested_exterior_paint_color.is_empty() or requested_interior_paint_color.is_empty():
		return {"ok": false, "error": "Choose valid six-digit HEX colors for both exterior and interior paint."}
	if not VALID_FLOOR_DESIGNS.has(requested_floor_design):
		return {"ok": false, "error": "Choose one of the ten supported floor designs."}
	if requested_floor_color.is_empty():
		return {"ok": false, "error": "Choose a valid six-digit HEX floor color."}
	if not VALID_CEILING_DESIGNS.has(requested_ceiling_design):
		return {"ok": false, "error": "Choose one of the ten supported POP ceiling designs."}

	var requested_configuration := {
		"building_shape": requested_building_shape,
		"floor_count": requested_floor_count,
		"rooms_per_floor": requested_rooms_per_floor,
		"building_width_metres": requested_building_width,
		"building_depth_metres": requested_building_depth,
		"door_type": requested_door_type,
		"door_design": requested_door_design,
		"building_body_type": requested_building_body_type,
		"glass_type": requested_glass_type,
		"balcony_enabled": requested_balcony_enabled,
		"balcony_density": requested_balcony_density,
		"exterior_paint_color": requested_exterior_paint_color,
		"interior_paint_color": requested_interior_paint_color,
		"floor_design": requested_floor_design,
		"floor_color": requested_floor_color,
		"ceiling_design": requested_ceiling_design,
		"automatic_roof_policy": "hip_roof_1_to_4_floors_roofless_5_plus",
		"single_floor_vertical_access": "no_stairs_no_elevator"
	}
	var applied := bool(preview_target.call("apply_building_configuration", requested_configuration))
	if not applied:
		return {"ok": false, "error": "The Test Factory could not rebuild with the selected building configuration."}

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
	preview_target.set_meta("building_engine_glass_type", requested_glass_type)
	preview_target.set_meta("building_engine_balcony_enabled", requested_balcony_enabled)
	preview_target.set_meta("building_engine_balcony_density", requested_balcony_density)
	preview_target.set_meta("building_engine_exterior_paint_color", requested_exterior_paint_color)
	preview_target.set_meta("building_engine_interior_paint_color", requested_interior_paint_color)
	preview_target.set_meta("building_engine_floor_design", requested_floor_design)
	preview_target.set_meta("building_engine_floor_color", requested_floor_color)
	preview_target.set_meta("building_engine_ceiling_design", requested_ceiling_design)
	preview_target.set_meta("building_engine_automatic_roof_policy", "hip_roof_1_to_4_floors_roofless_5_plus")
	preview_target.set_meta("building_engine_single_floor_vertical_access", "no_stairs_no_elevator")
	return {"ok": true, "configuration": configuration.duplicate(true)}
