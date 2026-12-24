extends SceneTree
## Regression coverage for the authored wooden gate visuals and moving physics.

const GATE_SCENE := "res://scenes/world/wood_gate_step_1.tscn"
const WOOD_MATERIAL := "res://scenes/world/world_wood_fence_material.tres"

var _gate: Node3D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load(GATE_SCENE) as PackedScene
	if packed == null:
		_fail("The authored wood gate scene could not be loaded.")
		return

	_gate = packed.instantiate() as Node3D
	if _gate == null:
		_fail("The wood gate scene did not instantiate as Node3D.")
		return
	root.add_child(_gate)
	await process_frame
	await physics_frame

	var wood_material := load(WOOD_MATERIAL) as StandardMaterial3D
	if wood_material == null:
		_fail("The shared WoodFloor034 material could not be loaded.")
		return

	var left := _gate.get_node_or_null("LeftLeaf") as AnimatableBody3D
	var right := _gate.get_node_or_null("RightLeaf") as AnimatableBody3D
	if left == null or right == null:
		_fail("Both gate leaves must be their own AnimatableBody3D physics bodies.")
		return
	if not left.sync_to_physics or not right.sync_to_physics:
		_fail("Both gate leaves must synchronize their transforms with physics.")
		return
	if left.collision_layer != 1 or right.collision_layer != 1:
		_fail("Both gate leaves must block the World/player collision layer.")
		return

	for leaf in [left, right]:
		var collision := leaf.get_node_or_null("LeafCollision") as CollisionShape3D
		var box := collision.shape as BoxShape3D if collision != null else null
		if box == null or box.size != Vector3(3.82, 1.86, 0.18):
			_fail("Each leaf needs a correctly fitted 3.82 x 1.86 m collision shape.")
			return
		var board_count := 0
		var wood_mesh_count := 0
		for child in leaf.get_children():
			if child is MeshInstance3D:
				var mesh_instance := child as MeshInstance3D
				if mesh_instance.name.begins_with("Board_"):
					board_count += 1
				var material := mesh_instance.mesh.surface_get_material(0) as StandardMaterial3D if mesh_instance.mesh != null else null
				if material != wood_material:
					_fail("Every visible gate component must use the existing shared wood PBR material.")
					return
				wood_mesh_count += 1
		if board_count != 20 or wood_mesh_count != 26:
			_fail("Each leaf must contain 20 boards, three rails, two stiles and one wood brace.")
			return

	for mesh_instance in _gate.find_children("*", "MeshInstance3D", true, false):
		var lower_name := mesh_instance.name.to_lower()
		if lower_name.contains("lock") or lower_name.contains("hardware") or lower_name.contains("hinge") or lower_name.contains("strap"):
			_fail("The wood gate must not contain a lock or dark hardware mesh.")
			return

	if _gate.get_node_or_null("OutsideInteractionTarget") == null or _gate.get_node_or_null("InsideInteractionTarget") == null:
		_fail("The existing inside/outside gate interaction targets must remain available.")
		return

	var world := _gate.get_world_3d()
	if world == null:
		_fail("The gate does not have an active physics world.")
		return
	var closed_query := PhysicsRayQueryParameters3D.create(
		Vector3(-1.5, 1.0, -2.0),
		Vector3(-1.5, 1.0, 2.0)
	)
	closed_query.collision_mask = 1
	var closed_hit := world.direct_space_state.intersect_ray(closed_query)
	if closed_hit.is_empty() or closed_hit.get("collider") != left:
		_fail("A closed leaf must block the gate opening with its own physics body.")
		return

	if str(_gate.call("get_interaction_action")) != "Open":
		_fail("A closed wooden gate must advertise the Open action.")
		return

	_gate.call("set_gate_open", true)
	if str(_gate.call("get_interaction_action")) != "Close":
		_fail("As soon as opening is requested, the expected next action must become Close.")
		return
	await create_timer(0.325).timeout
	await physics_frame
	var left_open_rotation := Quaternion(Vector3.UP, -PI * 0.5)
	var right_open_rotation := Quaternion(Vector3.UP, PI * 1.5)
	var left_open_midpoint := Quaternion(Vector3.UP, 0.0).slerp(left_open_rotation, 0.5)
	var right_open_midpoint := Quaternion(Vector3.UP, PI).slerp(right_open_rotation, 0.5)
	if left.quaternion.angle_to(left_open_midpoint) > 0.22 or right.quaternion.angle_to(right_open_midpoint) > 0.22:
		_fail("Both leaves must follow the smooth shortest 90-degree opening arc at mid-transition.")
		return
	await create_timer(0.4).timeout
	await physics_frame
	if left.quaternion.angle_to(left_open_rotation) > 0.02 or right.quaternion.angle_to(right_open_rotation) > 0.02:
		_fail("Both gate leaves must complete the expected open swing without a long rotation.")
		return

	var open_left_query := PhysicsRayQueryParameters3D.create(
		Vector3(-5.0, 1.0, 1.9),
		Vector3(-2.0, 1.0, 1.9)
	)
	open_left_query.collision_mask = 1
	var open_left_hit := world.direct_space_state.intersect_ray(open_left_query)
	if open_left_hit.is_empty() or open_left_hit.get("collider") != left:
		_fail("The left leaf's physics must move to its open position with the visual leaf.")
		return

	var open_right_query := PhysicsRayQueryParameters3D.create(
		Vector3(2.0, 1.0, 1.9),
		Vector3(5.0, 1.0, 1.9)
	)
	open_right_query.collision_mask = 1
	var open_right_hit := world.direct_space_state.intersect_ray(open_right_query)
	if open_right_hit.is_empty() or open_right_hit.get("collider") != right:
		_fail("The right leaf's physics must move to its open position with the visual leaf.")
		return

	var cleared_opening_query := PhysicsRayQueryParameters3D.create(
		Vector3(-1.5, 1.0, -2.0),
		Vector3(-1.5, 1.0, 2.0)
	)
	cleared_opening_query.collision_mask = 1
	if not world.direct_space_state.intersect_ray(cleared_opening_query).is_empty():
		_fail("The open gate leaves must clear the original entrance passage.")
		return

	_gate.call("set_gate_open", false)
	if str(_gate.call("get_interaction_action")) != "Open":
		_fail("As soon as closing is requested, the expected next action must become Open.")
		return
	await create_timer(0.325).timeout
	await physics_frame
	var left_close_midpoint := left_open_rotation.slerp(Quaternion(Vector3.UP, 0.0), 0.5)
	var right_close_midpoint := right_open_rotation.slerp(Quaternion(Vector3.UP, PI), 0.5)
	if left.quaternion.angle_to(left_close_midpoint) > 0.22 or right.quaternion.angle_to(right_close_midpoint) > 0.22:
		_fail("Both leaves must follow the smooth shortest 90-degree closing arc at mid-transition.")
		return
	await create_timer(0.4).timeout
	await physics_frame
	var reclosed_hit := world.direct_space_state.intersect_ray(closed_query)
	if reclosed_hit.is_empty() or reclosed_hit.get("collider") != left:
		_fail("Closing the gate must return its physics collision to the closed position.")
		return

	print("WOOD_GATE_PHYSICS_SMOKE_TEST: PASS (all-wood geometry, fitted per-leaf meshes, no lock hardware, synchronized moving collision)")
	quit(0)


func _fail(reason: String) -> void:
	push_error("WOOD_GATE_PHYSICS_SMOKE_TEST: FAIL - " + reason)
	quit(1)
