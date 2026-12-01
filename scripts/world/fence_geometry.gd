extends RefCounted
## Shared edge-frame calculations for every plot fence and fence upgrade.
## Local +Z is always the outside-facing normal; local +X follows the edge axis.

static func get_outward_normal(
	start: Vector3,
	direction: Vector3,
	length: float,
	plot_center: Vector3
) -> Vector3:
	var horizontal_direction := Vector3(direction.x, 0.0, direction.z).normalized()
	if horizontal_direction.length_squared() <= 0.000001:
		return Vector3.BACK

	# The right-hand perpendicular is only a candidate. Use the plot centre
	# to choose the outward sign independently for each of the four edges.
	var candidate := Vector3(-horizontal_direction.z, 0.0, horizontal_direction.x).normalized()
	var midpoint := start + horizontal_direction * maxf(length, 0.0) * 0.5
	var away_from_plot := Vector3(midpoint.x - plot_center.x, 0.0, midpoint.z - plot_center.z)
	if away_from_plot.length_squared() > 0.000001 and candidate.dot(away_from_plot) < 0.0:
		candidate = -candidate
	return candidate


static func get_edge_basis(
	start: Vector3,
	direction: Vector3,
	length: float,
	plot_center: Vector3
) -> Basis:
	var outward := get_outward_normal(start, direction, length, plot_center)
	# Construct a right-handed frame whose +Z face points away from this plot.
	# The local X axis may oppose travel direction; fence geometry is symmetric
	# along its length, and this keeps the visible/front face consistent.
	var edge_axis := Vector3.UP.cross(outward).normalized()
	if edge_axis.length_squared() <= 0.000001:
		edge_axis = Vector3(direction.x, 0.0, direction.z).normalized()
	return Basis(edge_axis, Vector3.UP, outward)
