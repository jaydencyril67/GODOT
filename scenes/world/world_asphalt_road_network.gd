extends Node3D

const FLOATS_PER_3D_TRANSFORM: int = 12


func _ready() -> void:
	_apply_authored_multimesh_buffer($HorizontalRoads.multimesh)
	_apply_authored_multimesh_buffer($VerticalRoads.multimesh)


func _apply_authored_multimesh_buffer(multimesh: MultiMesh) -> void:
	if multimesh == null:
		push_error("World asphalt road network is missing an authored MultiMesh resource.")
		return

	if multimesh.transform_format != MultiMesh.TRANSFORM_3D:
		push_error("World asphalt road MultiMesh must use 3D transforms.")
		return

	var buffer: PackedFloat32Array = multimesh.buffer
	var expected_size: int = multimesh.instance_count * FLOATS_PER_3D_TRANSFORM
	if buffer.size() != expected_size:
		push_error(
			"World asphalt road MultiMesh buffer size mismatch: expected %d floats, got %d."
			% [expected_size, buffer.size()]
		)
		return

	for instance_index in range(multimesh.instance_count):
		var offset: int = instance_index * FLOATS_PER_3D_TRANSFORM

		# RenderingServer's 3D MultiMesh buffer is row-major. Rebuild each
		# Transform3D explicitly so scene-authored buffers are applied
		# consistently when the scene is instanced.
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
