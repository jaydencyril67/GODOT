extends RefCounted
## Shared canonical edge frames for every plot fence, collision span and upgrade.
## Every edge uses local +X along its canonical start-to-end direction,
## local +Y vertical, and local +Z facing away from its own plot.

static func get_edge_frame(
	start: Vector3,
	direction: Vector3,
	length: float,
	plot_center: Vector3
) -> Dictionary:
	var horizontal_direction := Vector3(direction.x, 0.0, direction.z).normalized()
	var safe_length := maxf(length, 0.0)
	if horizontal_direction.length_squared() <= 0.000001 or safe_length <= 0.000001:
		return {
			"start": start,
			"direction": Vector3.RIGHT,
			"outward_normal": Vector3.BACK,
			"basis": Basis.IDENTITY
		}

	var midpoint := start + horizontal_direction * safe_length * 0.5
	var away_from_plot := Vector3(midpoint.x - plot_center.x, 0.0, midpoint.z - plot_center.z)
	if away_from_plot.length_squared() <= 0.000001:
		away_from_plot = Vector3(-horizontal_direction.z, 0.0, horizontal_direction.x)
	var outward := away_from_plot.normalized()
	var edge_axis := Vector3.UP.cross(outward).normalized()
	if edge_axis.length_squared() <= 0.000001:
		edge_axis = horizontal_direction

	# Keep the frame right-handed and outward-facing. If the caller supplied
	# the opposite endpoint order, reverse BOTH the direction and start point.
	# This keeps every position calculation consistent with local +X.
	var canonical_start := start
	var canonical_direction := horizontal_direction
	if edge_axis.dot(horizontal_direction) < 0.0:
		canonical_start = start + horizontal_direction * safe_length
		canonical_direction = -horizontal_direction

	var basis := Basis(edge_axis, Vector3.UP, outward).orthonormalized()
	return {
		"start": canonical_start,
		"direction": canonical_direction,
		"outward_normal": outward,
		"basis": basis
	}


static func get_outward_normal(
	start: Vector3,
	direction: Vector3,
	length: float,
	plot_center: Vector3
) -> Vector3:
	return get_edge_frame(start, direction, length, plot_center).get("outward_normal", Vector3.BACK)


static func get_edge_basis(
	start: Vector3,
	direction: Vector3,
	length: float,
	plot_center: Vector3
) -> Basis:
	return get_edge_frame(start, direction, length, plot_center).get("basis", Basis.IDENTITY)
