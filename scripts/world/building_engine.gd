extends RefCounted
## Reusable building configuration engine.
## The Test Factory is the first live preview target. Future building targets
## can implement apply_building_floor_count() using this same configuration contract.

const MIN_FLOOR_COUNT := 1
const MAX_FLOOR_COUNT := 100

var configuration: Dictionary = {"floor_count": 10}


func apply_configuration(preview_target: Node, incoming: Dictionary) -> Dictionary:
	if not is_instance_valid(preview_target):
		return {"ok": false, "error": "The building preview target is unavailable."}
	if not preview_target.has_method("apply_building_floor_count"):
		return {"ok": false, "error": "The preview target does not support floor-count updates."}

	var requested_floor_count := int(incoming.get("floor_count", configuration.get("floor_count", 10)))
	if requested_floor_count < MIN_FLOOR_COUNT or requested_floor_count > MAX_FLOOR_COUNT:
		return {"ok": false, "error": "Choose a floor count from 1 to 100."}

	var applied := bool(preview_target.call("apply_building_floor_count", requested_floor_count))
	if not applied:
		return {"ok": false, "error": "The Test Factory could not rebuild with the selected floor count."}

	configuration = {"floor_count": requested_floor_count}
	preview_target.set_meta("building_engine_configuration", configuration.duplicate(true))
	preview_target.set_meta("building_engine_floor_count", requested_floor_count)
	return {"ok": true, "configuration": configuration.duplicate(true)}
