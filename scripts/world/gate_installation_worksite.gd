extends Node3D
## Authored gate installation worksite.
## Fixed station geometry lives in gate_installation_worksite.tscn;
## only plot/entrance placement is supplied at runtime.

const EXPECTED_STATION_COUNT := 3
const STATION_STANDOFF_METRES := 4.65


func configure_worksite(
	plot_id: String,
	entrance_id: String,
	entrance_side: String,
	gate_position: Vector3,
	outward: Vector3,
	tangent: Vector3,
	lane_offsets: Array
) -> bool:
	if plot_id.is_empty() or entrance_id.is_empty():
		push_error("[GateWorksite] Plot and entrance identifiers are required.")
		return false
	if lane_offsets.size() < EXPECTED_STATION_COUNT:
		push_error("[GateWorksite] Three station lane offsets are required.")
		return false

	set_meta("worksite_for_plot", plot_id)
	set_meta("worksite_for_entrance", entrance_id)
	set_meta("entrance_side", entrance_side)
	set_meta("worker_supply_stations", EXPECTED_STATION_COUNT)

	for station_index in range(EXPECTED_STATION_COUNT):
		var station := get_node_or_null("GateSupplyStation_%02d" % (station_index + 1)) as Node3D
		if not is_instance_valid(station):
			push_error("[GateWorksite] Authored station %d is missing." % (station_index + 1))
			return false
		station.global_position = gate_position + outward * STATION_STANDOFF_METRES + tangent * float(lane_offsets[station_index])

	return true
