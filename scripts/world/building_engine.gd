extends RefCounted
## Reusable building configuration engine.
## The Test Factory is the first live preview target. Building-specific targets
## receive one validated configuration and rebuild their generated structure.

const MIN_FLOOR_COUNT := 1
const MAX_FLOOR_COUNT := 100
const MIN_ROOMS_PER_FLOOR := 2
const MAX_ROOMS_PER_FLOOR := 12

var configuration: Dictionary = {
	"floor_count": 10,
	"rooms_per_floor": 12
}


func apply_configuration(preview_target: Node, incoming: Dictionary) -> Dictionary:
	if not is_instance_valid(preview_target):
		return {"ok": false, "error": "The building preview target is unavailable."}
	if not preview_target.has_method("apply_building_configuration"):
		return {"ok": false, "error": "The preview target does not support complete building configuration updates."}

	var requested_floor_count := int(incoming.get("floor_count", configuration.get("floor_count", 10)))
	var requested_rooms_per_floor := int(incoming.get("rooms_per_floor", configuration.get("rooms_per_floor", 12)))

	if requested_floor_count < MIN_FLOOR_COUNT or requested_floor_count > MAX_FLOOR_COUNT:
		return {"ok": false, "error": "Choose a floor count from 1 to 100."}
	if requested_rooms_per_floor < MIN_ROOMS_PER_FLOOR or requested_rooms_per_floor > MAX_ROOMS_PER_FLOOR:
		return {"ok": false, "error": "Choose between 2 and 12 rooms per floor."}

	var requested_configuration := {
		"floor_count": requested_floor_count,
		"rooms_per_floor": requested_rooms_per_floor
	}
	var applied := bool(preview_target.call("apply_building_configuration", requested_configuration))
	if not applied:
		return {"ok": false, "error": "The Test Factory could not rebuild with the selected building configuration."}

	configuration = requested_configuration.duplicate(true)
	preview_target.set_meta("building_engine_configuration", configuration.duplicate(true))
	preview_target.set_meta("building_engine_floor_count", requested_floor_count)
	preview_target.set_meta("building_engine_rooms_per_floor", requested_rooms_per_floor)
	return {"ok": true, "configuration": configuration.duplicate(true)}
