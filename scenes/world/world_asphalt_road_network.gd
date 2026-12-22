extends Node3D

const FLOATS_PER_3D_TRANSFORM: int = 12
const TRANSFORM_ORIGIN_EPSILON: float = 0.001


func _ready() -> void:
	# Restore after the instanced scene and its MultiMesh children have entered
	# the active tree and their RenderingServer resources are initialized.
	call_deferred("_restore_authored_multimesh_buffers")


func _restore_authored_multimesh_buffers() -> void:
	var horizontal := $HorizontalRoads.multimesh as MultiMesh
	var vertical := $VerticalRoads.multimesh as MultiMesh
	_apply_authored_multimesh_buffer(horizontal, "HorizontalRoads")
	_apply_authored_multimesh_buffer(vertical, "VerticalRoads")
	set_meta("authored_multimesh_transforms_restored", true)


func _apply_authored_multimesh_buffer(multimesh: MultiMesh, node_name: String) -> void:
	if multimesh == null:
		push_error("World asphalt road network is missing its %s MultiMesh resource." % node_name)
		return

	if multimesh.transform_format != MultiMesh.TRANSFORM_3D:
		push_error("World asphalt road %s MultiMesh must use 3D transforms." % node_name)
		return

	var buffer: PackedFloat32Array = multimesh.buffer
	var expected_size: int = multimesh.instance_count * FLOATS_PER_3D_TRANSFORM
	if buffer.size() != expected_size:
		push_error(
			"World asphalt road %s buffer size mismatch: expected %d floats, got %d."
			% [node_name, expected_size, buffer.size()]
		)
		return

	for instance_index in range(multimesh.instance_count):
		var offset: int = instance_index * FLOATS_PER_3D_TRANSFORM
		# RenderingServer's 3D MultiMesh buffer is row-major.
		var basis := Basis(
			Vector3(buffer[offset], buffer[offset + 4], buffer[offset + 8]),
			Vector3(buffer[offset + 1], buffer[offset + 5], buffer[offset + 9]),
			Vector3(buffer[offset + 2], buffer[offset + 6], buffer[offset + 10])
		)
		var origin := Vector3(
			buffer[offset + 3],
			buffer[offset + 7],
			buffer[offset + 11]
		)
		multimesh.set_instance_transform(instance_index, Transform3D(basis, origin))
		var restored_origin := multimesh.get_instance_transform(instance_index).origin
		if restored_origin.distance_to(origin) > TRANSFORM_ORIGIN_EPSILON:
			push_error(
				"World asphalt road %s instance %d transform restore failed: expected %s, got %s."
				% [node_name, instance_index, str(origin), str(restored_origin)]
			)
			return
