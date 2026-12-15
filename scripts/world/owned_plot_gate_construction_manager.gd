extends Node3D

const AuthoredSceneLoader = preload("res://scripts/core/authored_scene_loader.gd")
## Separate installation controller for player-owned plot entrance gates.
## It never edits the campus's locked/unowned property gates and has no machinery.

const GateAssetsScript = preload("res://scripts/world/owned_plot_gate_assets.gd")
const REALISTIC_HUMAN_SCENE_PATH := "res://scenes/realistic_human_character.tscn"
const FenceWorkerActorScript = preload("res://scripts/world/fence_worker_actor.gd")
const FenceWorkerProfilesScript = preload("res://scripts/world/fence_worker_profiles.gd")

const CAMPUS_GRID_COLUMNS := 8
const SECTION_COLUMN_CENTERS := [-253.0, -347.0, -53.0, -147.0, 147.0, 53.0, 347.0, 253.0]
const SECTION_ROW_CENTERS := [225.0, 75.0, -75.0, -225.0]
const SECTION_HALF_WIDTH := 47.0
const SECTION_HALF_DEPTH := 69.0
const EXPECTED_WORKER_COUNT := 3
const WORKER_STANDOFF := 1.8
const GATE_TRANSITION_SECONDS := 0.62

var _installed_gates: Dictionary = {}
var _pending: Dictionary = {}
var _game_date_unix := 1577836800.0
var _clock_paused := false
var _asset_root: Node3D
var _worker_loader: Node3D
var _workers: Array[CharacterBody3D] = []
var _worker_profiles: Array[Dictionary] = []
var _workers_loading := false
var _workers_failed := false
var _active_plot_id := ""
var _gate_roots: Dictionary = {}
var _construction_gate_bodies: Dictionary = {}
var _construction_gate_models: Dictionary = {}
var _gate_worksite_roots: Dictionary = {}
var _construction_gate_body: StaticBody3D
var _construction_gate_model: Node3D
var _gate_worksite_root: Node3D
var _last_assembly_stage := -1
var _gate_tweens: Dictionary = {}


func initialize(installed_gates: Dictionary, pending_gate: Dictionary, game_date_unix: float) -> void:
	name = "Owned_Plot_Gate_Construction_Manager"
	_game_date_unix = game_date_unix
	_asset_root = Node3D.new()
	_asset_root.name = "Owned_Plot_Gate_Assets"
	add_child(_asset_root)
	set_meta("manager_version", "owned_plot_gate_installation_v1")
	set_meta("construction_target", "player_owned_plot_entrance_only")
	set_meta("expected_worker_count", EXPECTED_WORKER_COUNT)
	set_meta("worker_count", 0)
	set_meta("machinery_count", 0)
	set_meta("machinery_enabled", false)
	set_meta("installation_method", "three_worker_material_collection_carrying_positioning_and_tool_installation_no_machines")
	set_meta("worker_animation_source", "shared_fence_worker_actor_and_realistic_human_asset")
	configure_state(installed_gates, pending_gate, game_date_unix)


func configure_state(installed_gates: Dictionary, pending_gate: Dictionary, game_date_unix: float) -> void:
	var previous_installed_gates := _installed_gates.duplicate(true)
	var previous_pending := _pending.duplicate(true)
	var previous_pending_plot := str(_pending.get("plot_id", ""))
	_installed_gates = installed_gates.duplicate(true)
	_pending = pending_gate.duplicate(true)
	_game_date_unix = game_date_unix
	_active_plot_id = str(_pending.get("plot_id", "LAND-01")) if not _pending.is_empty() else ""

	if previous_installed_gates != _installed_gates or previous_pending != _pending:
		_sync_installed_gate_models()

	if not _pending.is_empty():
		if _workers.is_empty() and not _workers_loading and not _workers_failed:
			_begin_worker_loading()
		_sync_worker_presence()
	else:
		_sync_worker_presence()
		if previous_pending_plot != "":
			_clear_workers()
			_clear_gate_worksite()

	set_meta("active_plot_id", _active_plot_id)
	set_meta("pending_gate_design_id", str(_pending.get("design_id", "")))
	set_meta("construction_phase", "installation" if not _pending.is_empty() else "idle")
	set_meta("construction_progress", _get_progress_ratio())
	set_meta("gate_assembly_stage", GateAssetsScript.get_assembly_stage(_get_progress_ratio()) if not _pending.is_empty() else 6)
	set_meta("worker_count", _workers.size())
	set_meta("machinery_count", 0)
	set_meta("machinery_enabled", false)

func set_clock_paused(should_pause: bool) -> void:
	_clock_paused = should_pause
	for worker in _workers:
		if is_instance_valid(worker):
			worker.call("set_work_enabled", not _clock_paused and not _pending.is_empty())
	set_meta("clock_paused", _clock_paused)


func update_game_date(game_date_unix: float) -> void:
	_game_date_unix = game_date_unix
	var progress := _get_progress_ratio()
	set_meta("construction_progress", progress)
	set_meta("construction_progress_percent", roundi(progress * 100.0))
	set_meta("construction_days_remaining", _get_days_remaining())
	set_meta("construction_phase", "installation" if not _pending.is_empty() else "idle")
	_sync_construction_gate_model()
	_sync_worker_presence()


func get_construction_snapshot() -> Dictionary:
	return {
		"phase": "installation" if not _pending.is_empty() else "idle",
		"progress": _get_progress_ratio(),
		"progress_percent": roundi(_get_progress_ratio() * 100.0),
		"days_remaining": _get_days_remaining(),
		"worker_count": _workers.size(),
		"expected_worker_count": EXPECTED_WORKER_COUNT,
		"workers_loading": _workers_loading,
		"workers_failed": _workers_failed,
		"machinery_count": 0,
		"entrance_count": get_plot_entrance_count(str(_pending.get("plot_id", ""))) if not _pending.is_empty() else 0,
		"gate_count": _construction_gate_bodies.size(),
		"assembly_stage": GateAssetsScript.get_assembly_stage(_get_progress_ratio())
	}


func get_expected_worker_count() -> int:
	return EXPECTED_WORKER_COUNT


static func get_plot_entrance_sides(plot_id: String) -> Array[String]:
	var section_number := int(plot_id.get_slice("-", 1)) if plot_id.begins_with("LAND-") else 1
	var section_index := clampi(section_number - 1, 0, 31)
	var column_index := section_index % CAMPUS_GRID_COLUMNS
	var row_index := floori(float(section_index) / float(CAMPUS_GRID_COLUMNS))
	var sides: Array[String] = []
	# Preserve the former primary entrance first, then include every internal side.
	var primary_side := "east" if column_index % 2 == 0 and column_index < CAMPUS_GRID_COLUMNS - 2 else ("west" if column_index % 2 == 1 and column_index > 1 else ("south" if row_index < 3 else "north"))
	for side_value in ["west", "east", "north", "south"]:
		var side: String = str(side_value)
		var internal_side: bool = (side == "west" and column_index % 2 == 1 and column_index > 1) or (side == "east" and column_index % 2 == 0 and column_index < CAMPUS_GRID_COLUMNS - 2) or (side == "north" and row_index > 0) or (side == "south" and row_index < 3)
		if internal_side:
			sides.append(side)
	if sides.has(primary_side):
		sides.erase(primary_side)
		sides.push_front(primary_side)
	return sides


static func get_plot_entrance_count(plot_id: String) -> int:
	return get_plot_entrance_sides(plot_id).size()


func get_plot_entrance_transforms(plot_id: String) -> Array[Dictionary]:
	var section_number := int(plot_id.get_slice("-", 1)) if plot_id.begins_with("LAND-") else 1
	var section_index := clampi(section_number - 1, 0, 31)
	var column_index := section_index % CAMPUS_GRID_COLUMNS
	var row_index := floori(float(section_index) / float(CAMPUS_GRID_COLUMNS))
	var centre := Vector3(SECTION_COLUMN_CENTERS[column_index], 0.0, SECTION_ROW_CENTERS[row_index])
	var frames: Array[Dictionary] = []
	for side in get_plot_entrance_sides(plot_id):
		var offset := Vector3.ZERO
		var yaw := 0.0
		var outward := Vector3.ZERO
		var tangent := Vector3.ZERO
		match side:
			"east":
				offset = Vector3(SECTION_HALF_WIDTH, 0.0, 0.0)
				yaw = PI * 0.5
				outward = Vector3.RIGHT
				tangent = Vector3.BACK
			"west":
				offset = Vector3(-SECTION_HALF_WIDTH, 0.0, 0.0)
				yaw = -PI * 0.5
				outward = Vector3.LEFT
				tangent = Vector3.FORWARD
			"south":
				offset = Vector3(0.0, 0.0, -SECTION_HALF_DEPTH)
				yaw = PI
				outward = Vector3.BACK
				tangent = Vector3.RIGHT
			"north":
				offset = Vector3(0.0, 0.0, SECTION_HALF_DEPTH)
				yaw = 0.0
				outward = Vector3.FORWARD
				tangent = Vector3.RIGHT
		frames.append({"position": centre + offset, "rotation_y": yaw, "side": side, "outward": outward, "tangent": tangent, "section_index": section_index, "gate_id": "%s:%s" % [plot_id, side], "entrance_index": frames.size()})
	return frames


func get_plot_entrance_transform(plot_id: String) -> Dictionary:
	var frames := get_plot_entrance_transforms(plot_id)
	return frames[0] if not frames.is_empty() else {}


# A plot-level design always resolves to all physical entrances on its internal boundaries.
func get_plot_gates(plot_id: String) -> Array[StaticBody3D]:
	var gates: Array[StaticBody3D] = []
	for frame in get_plot_entrance_transforms(plot_id):
		var gate_id := str(frame.get("gate_id", ""))
		var gate := _gate_roots.get(gate_id) as StaticBody3D
		if is_instance_valid(gate):
			gates.append(gate)
	return gates


func _sync_installed_gate_models() -> void:
	if not is_instance_valid(_asset_root):
		return
	for tween_value in _gate_tweens.values():
		var active_tween := tween_value as Tween
		if is_instance_valid(active_tween) and active_tween.is_running():
			active_tween.kill()
	_gate_tweens.clear()
	for child in _asset_root.get_children():
		_asset_root.remove_child(child)
		child.queue_free()
	_gate_roots.clear()
	_construction_gate_bodies.clear()
	_construction_gate_models.clear()
	_gate_worksite_roots.clear()
	_construction_gate_body = null
	_construction_gate_model = null
	_gate_worksite_root = null
	_last_assembly_stage = -1
	var pending_plot_id := str(_pending.get("plot_id", ""))
	var installed_plot_count := 0
	for plot_id_value in _installed_gates.keys():
		var plot_id := str(plot_id_value)
		if not pending_plot_id.is_empty() and plot_id == pending_plot_id:
			# Replace all entrances on the pending plot as one project.
			continue
		var design_id := str(_installed_gates[plot_id_value])
		if GateAssetsScript.get_design(design_id).is_empty():
			push_warning("[OwnedPlotGate] Ignoring unknown installed gate '%s' for %s." % [design_id, plot_id])
			continue
		var frames := get_plot_entrance_transforms(plot_id)
		for entrance_index in range(frames.size()):
			var frame: Dictionary = frames[entrance_index]
			var gate_body := _create_gate_body(plot_id, frame, design_id, false, entrance_index == 0)
			_asset_root.add_child(gate_body)
			_gate_roots[str(frame["gate_id"])] = gate_body
		if not frames.is_empty():
			installed_plot_count += 1
	if not _pending.is_empty():
		_sync_construction_gate_model()
	_sync_gate_leaf_collision_transforms()
	set_meta("installed_plot_gate_count", installed_plot_count)
	set_meta("installed_entrance_gate_count", _gate_roots.size())
	set_meta("registered_gate_count", _gate_roots.size())


func _create_gate_body(plot_id: String, frame: Dictionary, design_id: String, under_construction: bool, primary_entrance: bool = false) -> StaticBody3D:
	var gate_body := StaticBody3D.new()
	var entrance_side := str(frame.get("side", ""))
	var gate_id := str(frame.get("gate_id", "%s:%s" % [plot_id, entrance_side]))
	gate_body.name = "OwnedPlotGate_" + plot_id if primary_entrance else "OwnedPlotGate_%s_%s" % [plot_id, entrance_side.capitalize()]
	gate_body.position = frame["position"]
	gate_body.rotation.y = float(frame["rotation_y"])
	gate_body.collision_layer = 1
	gate_body.collision_mask = 1
	gate_body.set_meta("gate_id", gate_id)
	gate_body.set_meta("entrance_id", gate_id)
	gate_body.set_meta("entrance_index", int(frame.get("entrance_index", 0)))
	gate_body.set_meta("is_primary_entrance", primary_entrance)
	gate_body.set_meta("gate_design_id", design_id)
	gate_body.set_meta("property_id", plot_id)
	gate_body.set_meta("entrance_side", entrance_side)
	gate_body.set_meta("gate_front_faces_internal_road", true)
	gate_body.set_meta("gate_state", "under_construction" if under_construction else "open")
	gate_body.set_meta("gate_target_open", true)
	gate_body.set_meta("gate_passage_clear", true)
	gate_body.set_meta("gate_passage_clear_when_open", true)
	gate_body.set_meta("gate_motion_duration_seconds", GATE_TRANSITION_SECONDS)
	gate_body.set_meta("construction_target", "owned_plot_entrance_only")
	var model := GateAssetsScript.create_gate_model(design_id, true)
	if is_instance_valid(model):
		gate_body.add_child(model)
		if not under_construction:
			GateAssetsScript.apply_assembly_stage(model, 6)
	if not under_construction:
		_add_gate_pillar_collisions(gate_body)
		_add_gate_leaf_collisions(gate_body, model)
		_add_gate_interaction_targets(gate_body)
	return gate_body

func _add_gate_leaf_collisions(gate_body: StaticBody3D, model: Node3D) -> void:
	var leaf_collision_count := 0
	for leaf_index in range(2):
		var is_left_leaf := leaf_index == 0
		var pivot_name := "GateLeafPivot_Left" if is_left_leaf else "GateLeafPivot_Right"
		var pivot := model.get_node_or_null(pivot_name) as Node3D
		if not is_instance_valid(pivot):
			push_error("[OwnedPlotGate] Missing moving gate hinge pivot: " + pivot_name)
			continue

		# Both moving leaves use collision shapes owned by the gate's single
		# StaticBody3D. No second body can remain behind at an earlier pose.
		var collision := CollisionShape3D.new()
		collision.name = "GateLeafCollision_Left" if is_left_leaf else "GateLeafCollision_Right"
		var shape := BoxShape3D.new()
		shape.size = Vector3(3.35, 2.10, 0.26)
		collision.shape = shape
		var centre_offset := Vector3(1.675 if is_left_leaf else -1.675, 1.12, 0.0)
		collision.set_meta("gate_leaf_collision", true)
		collision.set_meta("gate_leaf_index", leaf_index)
		collision.set_meta("gate_leaf_pivot", pivot)
		collision.set_meta("gate_leaf_centre_offset", centre_offset)
		pivot.set_meta("gate_leaf_collision_shape", collision)
		gate_body.add_child(collision)
		_update_gate_leaf_collision_transform(collision)
		leaf_collision_count += 1

	gate_body.set_meta("gate_leaf_collision_shape_count", leaf_collision_count)
	gate_body.set_meta("gate_leaf_collision_follows_hinge_animation", true)


func _update_gate_leaf_collision_transform(collision: CollisionShape3D) -> void:
	if not is_instance_valid(collision):
		return
	var gate_body := collision.get_parent() as StaticBody3D
	var pivot := collision.get_meta("gate_leaf_pivot") as Node3D
	if not is_instance_valid(gate_body) or not is_instance_valid(pivot):
		return
	var centre_offset: Vector3 = collision.get_meta("gate_leaf_centre_offset", Vector3.ZERO)
	var model := pivot.get_parent() as Node3D
	if not is_instance_valid(model) or model.get_parent() != gate_body:
		return
	# The visual model is a direct child of the gate body, so this local
	# transform is valid even while the gate is being assembled off-tree.
	var pivot_transform_in_gate := model.transform * pivot.transform
	collision.transform = pivot_transform_in_gate * Transform3D(Basis.IDENTITY, centre_offset)
	# Push the updated local transform through the CollisionObject shape owner as
	# well as the node. This keeps every entrance's PhysicsServer shape current.
	var physics_shape_index := 0
	for shape_owner_id in gate_body.get_shape_owners():
		var owner_shape_count: int = gate_body.shape_owner_get_shape_count(shape_owner_id)
		if gate_body.shape_owner_get_owner(shape_owner_id) == collision:
			gate_body.shape_owner_set_transform(shape_owner_id, collision.transform)
			if gate_body.is_inside_tree():
				PhysicsServer3D.body_set_shape_transform(gate_body.get_rid(), physics_shape_index, collision.transform)
			collision.set_meta("physics_shape_owner_synced", true)
			collision.set_meta("physics_server_shape_index", physics_shape_index)
			return
		physics_shape_index += owner_shape_count
	collision.set_meta("physics_shape_owner_synced", false)
	collision.set_meta("physics_server_shape_index", -1)


func _set_gate_leaf_collision_rotation(
	rotation_y: float,
	pivot: Node3D,
	collision: CollisionShape3D
) -> void:
	if not is_instance_valid(pivot):
		return
	pivot.rotation.y = rotation_y
	_update_gate_leaf_collision_transform(collision)


func _sync_gate_leaf_collision_transforms() -> void:
	if not is_instance_valid(_asset_root):
		return
	for gate_value in _asset_root.get_children():
		var gate_body := gate_value as StaticBody3D
		if not is_instance_valid(gate_body):
			continue
		for child in gate_body.get_children():
			var collision := child as CollisionShape3D
			if is_instance_valid(collision) and bool(collision.get_meta("gate_leaf_collision", false)):
				_update_gate_leaf_collision_transform(collision)


func _add_gate_interaction_targets(gate_body: StaticBody3D) -> void:
	var target_count := 0
	for face in ["Front", "Rear"]:
		var face_sign := 1.0 if face == "Front" else -1.0
		var target := Area3D.new()
		target.name = "GateInteraction" + face
		target.position = Vector3(0.0, 1.32, face_sign * 0.34)
		target.collision_layer = 1 << 3
		target.collision_mask = 0
		target.monitoring = false
		target.monitorable = true
		target.set_meta("interaction_type", "owned_plot_gate")
		target.set_meta("interaction_action", "Close")
		target.set_meta("interaction_target_profile", "two_sided_camera_aimed_gate_aperture")
		target.set_meta("gate_plot_id", str(gate_body.get_meta("property_id", "")))
		target.set_meta("gate_entrance_id", str(gate_body.get_meta("gate_id", "")))
		target.set_meta("gate_entrance_side", str(gate_body.get_meta("entrance_side", "")))
		var hit_shape := CollisionShape3D.new()
		hit_shape.name = "GateInteractionHitShape"
		var hit_box := BoxShape3D.new()
		hit_box.size = Vector3(7.05, 2.64, 0.38)
		hit_shape.shape = hit_box
		target.add_child(hit_shape)
		gate_body.add_child(target)
		target_count += 1
	gate_body.set_meta("gate_interaction_enabled", true)
	gate_body.set_meta("gate_interaction_target_count", target_count)
	gate_body.set_meta("gate_interaction_mode", "shared_camera_aimed_open_close")


func get_gate_interaction_action(gate_body: StaticBody3D) -> String:
	if not is_instance_valid(gate_body) or not bool(gate_body.get_meta("gate_interaction_enabled", false)):
		return ""
	return "Close" if bool(gate_body.get_meta("gate_target_open", true)) else "Open"


func toggle_gate(gate_body: StaticBody3D) -> bool:
	if not is_instance_valid(gate_body) or not gate_body.is_inside_tree():
		return false
	var gate_id := str(gate_body.get_meta("gate_id", ""))
	if gate_id.is_empty() or _gate_roots.get(gate_id) != gate_body:
		return false
	if str(gate_body.get_meta("gate_state", "")) == "under_construction":
		return false
	var target_open := not bool(gate_body.get_meta("gate_target_open", true))
	return _animate_gate(gate_body, target_open)


func _animate_gate(gate_body: StaticBody3D, open: bool) -> bool:
	var design_id := str(gate_body.get_meta("gate_design_id", ""))
	var model := gate_body.get_node_or_null("GateModel_" + design_id) as Node3D
	if not is_instance_valid(model):
		return false
	var left_pivot := model.get_node_or_null("GateLeafPivot_Left") as Node3D
	var right_pivot := model.get_node_or_null("GateLeafPivot_Right") as Node3D
	if not is_instance_valid(left_pivot) or not is_instance_valid(right_pivot):
		return false
	var gate_key := gate_body.get_instance_id()
	if _gate_tweens.has(gate_key):
		var previous_tween := _gate_tweens[gate_key] as Tween
		if is_instance_valid(previous_tween) and previous_tween.is_running():
			previous_tween.kill()
	var left_target := PI * 0.5 if open else 0.0
	var right_target := -PI * 0.5 if open else 0.0
	gate_body.set_meta("gate_target_open", open)
	gate_body.set_meta("gate_state", "opening" if open else "closing")
	gate_body.set_meta("gate_passage_clear", false)
	_set_gate_interaction_action(gate_body, "Close" if open else "Open")
	var left_collision := left_pivot.get_meta("gate_leaf_collision_shape") as CollisionShape3D
	var right_collision := right_pivot.get_meta("gate_leaf_collision_shape") as CollisionShape3D
	if not is_instance_valid(left_collision) or not is_instance_valid(right_collision):
		push_error("[OwnedPlotGate] A moving gate leaf is missing its collision shape.")
		return false

	var tween := create_tween()
	_gate_tweens[gate_key] = tween
	tween.set_parallel(true)
	tween.tween_method(
		Callable(self, "_set_gate_leaf_collision_rotation").bind(left_pivot, left_collision),
		left_pivot.rotation.y,
		left_target,
		GATE_TRANSITION_SECONDS
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(
		Callable(self, "_set_gate_leaf_collision_rotation").bind(right_pivot, right_collision),
		right_pivot.rotation.y,
		right_target,
		GATE_TRANSITION_SECONDS
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.finished.connect(_finish_gate_transition.bind(gate_body, open, tween))
	return true


func _finish_gate_transition(gate_body: StaticBody3D, open: bool, tween: Tween) -> void:
	if not is_instance_valid(gate_body):
		return
	var gate_key := gate_body.get_instance_id()
	if _gate_tweens.get(gate_key) != tween:
		return
	_gate_tweens.erase(gate_key)
	gate_body.set_meta("gate_state", "open" if open else "closed")
	gate_body.set_meta("gate_target_open", open)
	gate_body.set_meta("gate_passage_clear", open)
	_set_gate_interaction_action(gate_body, "Close" if open else "Open")


func _set_gate_interaction_action(gate_body: StaticBody3D, action: String) -> void:
	for child in gate_body.get_children():
		if child is Area3D and str(child.get_meta("interaction_type", "")) == "owned_plot_gate":
			child.set_meta("interaction_action", action)


func _add_gate_pillar_collisions(gate_body: StaticBody3D) -> void:
	for post_x in [-3.70, 3.70]:
		var collision := CollisionShape3D.new()
		collision.name = "GatePillarCollision"
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.60, 2.65, 0.68)
		collision.shape = shape
		collision.position = Vector3(post_x, 1.5, 0.0)
		gate_body.add_child(collision)


func _sync_construction_gate_model() -> void:
	if _pending.is_empty() or not is_instance_valid(_asset_root):
		_clear_gate_worksite()
		return
	var plot_id := str(_pending.get("plot_id", _active_plot_id))
	var design_id := str(_pending.get("design_id", ""))
	if GateAssetsScript.get_design(design_id).is_empty():
		return
	var frames := get_plot_entrance_transforms(plot_id)
	if frames.is_empty():
		push_warning("[OwnedPlotGate] No internal entrances were found for %s." % plot_id)
		return
	var desired_gate_ids: Dictionary = {}
	var rebuilt_gate := false
	for entrance_index in range(frames.size()):
		var frame: Dictionary = frames[entrance_index]
		var gate_id := str(frame.get("gate_id", ""))
		desired_gate_ids[gate_id] = true
		var gate_body := _construction_gate_bodies.get(gate_id) as StaticBody3D
		var gate_model := _construction_gate_models.get(gate_id) as Node3D
		if not is_instance_valid(gate_body) or str(gate_body.get_meta("gate_design_id", "")) != design_id:
			if is_instance_valid(gate_body):
				_gate_roots.erase(gate_id)
				if gate_body.get_parent() == _asset_root:
					_asset_root.remove_child(gate_body)
				gate_body.queue_free()
			gate_body = _create_gate_body(plot_id, frame, design_id, true, entrance_index == 0)
			_asset_root.add_child(gate_body)
			gate_model = gate_body.get_node_or_null("GateModel_" + design_id) as Node3D
			_construction_gate_bodies[gate_id] = gate_body
			_construction_gate_models[gate_id] = gate_model
			_gate_roots[gate_id] = gate_body
			rebuilt_gate = true
		elif not is_instance_valid(gate_model):
			gate_model = gate_body.get_node_or_null("GateModel_" + design_id) as Node3D
			_construction_gate_models[gate_id] = gate_model
	for existing_gate_id_value in _construction_gate_bodies.keys():
		var existing_gate_id := str(existing_gate_id_value)
		if desired_gate_ids.has(existing_gate_id):
			continue
		var obsolete_gate := _construction_gate_bodies[existing_gate_id] as StaticBody3D
		_gate_roots.erase(existing_gate_id)
		if is_instance_valid(obsolete_gate):
			if obsolete_gate.get_parent() == _asset_root:
				_asset_root.remove_child(obsolete_gate)
			obsolete_gate.queue_free()
		_construction_gate_bodies.erase(existing_gate_id)
		_construction_gate_models.erase(existing_gate_id)
		rebuilt_gate = true
	var primary_gate_id := str(frames[0].get("gate_id", ""))
	_construction_gate_body = _construction_gate_bodies.get(primary_gate_id) as StaticBody3D
	_construction_gate_model = _construction_gate_models.get(primary_gate_id) as Node3D
	if rebuilt_gate:
		_last_assembly_stage = -1
	var progress := _get_progress_ratio()
	var assembly_stage := GateAssetsScript.get_assembly_stage(progress)
	_ensure_gate_worksite()
	if assembly_stage == _last_assembly_stage:
		return
	_last_assembly_stage = assembly_stage
	var assembly_states: Array[String] = ["site_preparation", "foundations", "support_piers", "caps_and_header", "leaf_frames", "gate_infill", "final_hardware"]
	var assembly_state: String = assembly_states[assembly_stage]
	for frame in frames:
		var gate_id := str(frame.get("gate_id", ""))
		var gate_body := _construction_gate_bodies.get(gate_id) as StaticBody3D
		var gate_model := _construction_gate_models.get(gate_id) as Node3D
		if not is_instance_valid(gate_body):
			continue
		if is_instance_valid(gate_model):
			GateAssetsScript.apply_assembly_stage(gate_model, assembly_stage)
		for child in gate_body.get_children():
			if child is CollisionShape3D and child.name == "GatePillarCollision":
				gate_body.remove_child(child)
				child.queue_free()
		if assembly_stage >= 2:
			_add_gate_pillar_collisions(gate_body)
		gate_body.set_meta("gate_assembly_stage", assembly_stage)
		gate_body.set_meta("gate_assembly_progress", progress)
		gate_body.set_meta("gate_assembly_state", assembly_state)
	set_meta("gate_assembly_stage", assembly_stage)
	set_meta("gate_assembly_state", assembly_state)
	set_meta("active_plot_entrance_count", frames.size())
	set_meta("active_plot_gate_count", frames.size())
	set_meta("construction_gate_count", _construction_gate_bodies.size())


func _ensure_gate_worksite() -> void:
	if _pending.is_empty() or not is_instance_valid(_asset_root):
		_clear_gate_worksite()
		return
	var frames := get_plot_entrance_transforms(_active_plot_id)
	var desired_gate_ids: Dictionary = {}
	var steel := _gate_worksite_material(Color("#66757B"), 0.46, 0.72)
	var timber := _gate_worksite_material(Color("#91633D"), 0.88, 0.0)
	var safety := _gate_worksite_material(Color("#D58A26"), 0.78, 0.02)
	var lane_offsets := [-2.7, 0.0, 2.7]
	var worker_roles := ["RAIL & FRAME HANDLING", "HINGE & FASTENER INSTALLATION", "HARDWARE & FINISHING"]
	var total_station_count := 0
	for entrance_index in range(frames.size()):
		var frame: Dictionary = frames[entrance_index]
		var gate_id := str(frame.get("gate_id", ""))
		desired_gate_ids[gate_id] = true
		var worksite := _gate_worksite_roots.get(gate_id) as Node3D
		if not is_instance_valid(worksite):
			worksite = Node3D.new()
			worksite.name = "Gate_Installation_Worksite" if entrance_index == 0 else "Gate_Installation_Worksite_" + str(frame.get("side", "")).capitalize()
			worksite.set_meta("worksite_for_plot", _active_plot_id)
			worksite.set_meta("worksite_for_entrance", gate_id)
			worksite.set_meta("entrance_side", str(frame.get("side", "")))
			worksite.set_meta("worker_supply_stations", EXPECTED_WORKER_COUNT)
			_asset_root.add_child(worksite)
			_gate_worksite_roots[gate_id] = worksite
			var gate_position: Vector3 = frame["position"]
			var outward: Vector3 = frame["outward"]
			var tangent: Vector3 = frame["tangent"]
			for worker_index in range(EXPECTED_WORKER_COUNT):
				var lane := float(lane_offsets[worker_index])
				var station := Node3D.new()
				station.name = "GateSupplyStation_%02d" % (worker_index + 1)
				worksite.add_child(station)
				station.global_position = gate_position + outward * 4.65 + tangent * lane
				station.set_meta("worker_supply_station", true)
				station.set_meta("assigned_worker_index", worker_index)
				station.set_meta("supply_role", worker_roles[worker_index])
				_gate_worksite_box(station, "GateMaterialPallet", Vector3(1.25, 0.13, 0.92), Vector3(0.0, 0.10, 0.0), timber)
				for runner_x in [-0.44, 0.0, 0.44]:
					_gate_worksite_box(station, "PalletRunner", Vector3(0.12, 0.18, 0.84), Vector3(runner_x, 0.02, 0.0), timber)
				_gate_worksite_box(station, "ToolCase", Vector3(0.52, 0.28, 0.34), Vector3(0.0, 0.31, -0.10), steel)
				_gate_worksite_box(station, "SafetyMarker", Vector3(0.16, 0.44, 0.16), Vector3(0.56, 0.22, 0.48), safety)
		total_station_count += worksite.get_child_count()
	for existing_gate_id_value in _gate_worksite_roots.keys():
		var existing_gate_id := str(existing_gate_id_value)
		if desired_gate_ids.has(existing_gate_id):
			continue
		var obsolete_worksite := _gate_worksite_roots[existing_gate_id] as Node3D
		if is_instance_valid(obsolete_worksite):
			if obsolete_worksite.get_parent() == _asset_root:
				_asset_root.remove_child(obsolete_worksite)
			obsolete_worksite.queue_free()
		_gate_worksite_roots.erase(existing_gate_id)
	var primary_gate_id := str(frames[0].get("gate_id", "")) if not frames.is_empty() else ""
	_gate_worksite_root = _gate_worksite_roots.get(primary_gate_id) as Node3D
	set_meta("gate_worksite_enabled", not _gate_worksite_roots.is_empty())
	set_meta("gate_worksite_entrance_count", _gate_worksite_roots.size())
	set_meta("gate_worksite_station_count", total_station_count)


func _clear_gate_worksite() -> void:
	for worksite_value in _gate_worksite_roots.values():
		var worksite := worksite_value as Node3D
		if not is_instance_valid(worksite):
			continue
		if is_instance_valid(_asset_root) and worksite.get_parent() == _asset_root:
			_asset_root.remove_child(worksite)
		worksite.queue_free()
	_gate_worksite_roots.clear()
	_gate_worksite_root = null
	set_meta("gate_worksite_enabled", false)
	set_meta("gate_worksite_entrance_count", 0)
	set_meta("gate_worksite_station_count", 0)

func _gate_worksite_box(parent: Node3D, node_name: String, size: Vector3, local_position: Vector3, material: Material) -> void:
	var visual := MeshInstance3D.new()
	visual.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.position = local_position
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)


func _gate_worksite_material(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material

func _begin_worker_loading() -> void:
	_worker_profiles = FenceWorkerProfilesScript.get_profiles()
	if _worker_profiles.size() < EXPECTED_WORKER_COUNT:
		_workers_failed = true
		set_meta("worker_asset_status", "worker_profiles_unavailable")
		push_warning("[OwnedPlotGate] The shared construction worker profiles are incomplete.")
		return
	_worker_loader = AuthoredSceneLoader.instantiate_scene(REALISTIC_HUMAN_SCENE_PATH, "Realistic Worker Loader") as Node3D
	if not is_instance_valid(_worker_loader):
		_workers_failed = true
		set_meta("worker_asset_status", "worker_asset_loader_unavailable")
		push_warning("[OwnedPlotGate] The local Worker.glb loader could not be created.")
		return
	_worker_loader.name = "Shared_Gate_Installation_Worker_Loader"
	_worker_loader.set("start_on_ready", false)
	_worker_loader.connect("load_completed", Callable(self, "_on_workers_loaded"))
	_worker_loader.connect("load_failed", Callable(self, "_on_workers_failed"))
	_worker_loader.connect("status_changed", Callable(self, "_on_worker_asset_status"))
	add_child(_worker_loader)
	_workers_loading = true
	set_meta("worker_asset_status", "loading_shared_realistic_worker_model")
	_worker_loader.call("begin_loading")


func _on_worker_asset_status(message: String) -> void:
	set_meta("worker_asset_status_message", message)


func _on_workers_failed(message: String) -> void:
	_workers_loading = false
	_workers_failed = true
	set_meta("worker_asset_status", "asset_load_failed")
	set_meta("worker_asset_error", message)
	push_warning("[OwnedPlotGate] Gate installation worker assets failed: " + message)


func _on_workers_loaded() -> void:
	if not is_instance_valid(_worker_loader):
		_workers_loading = false
		_workers_failed = true
		return
	# The local character scene can finish loading after a short installation has
	# already completed or the pending project has otherwise been cleared.
	# Never leave late-arriving workers on the campus after that hand-off.
	if _pending.is_empty():
		_workers_loading = false
		_worker_loader.queue_free()
		_worker_loader = null
		set_meta("worker_asset_status", "loaded_after_installation_completed")
		return
	var loader := _worker_loader
	for worker_index in range(EXPECTED_WORKER_COUNT):
		var profile: Dictionary = _worker_profiles[worker_index].duplicate(true)
		profile["node_name"] = "GateWorker_%02d" % (worker_index + 1)
		profile["label"] = ["GATE INSTALLER", "GATE TECHNICIAN", "SITE OBSERVER"][worker_index]
		var human_model := loader.call("create_variant", profile) as Node3D
		if not is_instance_valid(human_model):
			continue
		_create_worker_actor(human_model, profile, worker_index)
	_workers_loading = false
	_worker_loader.queue_free()
	_worker_loader = null
	set_meta("worker_count", _workers.size())
	set_meta("worker_asset_status", "ready" if _workers.size() == EXPECTED_WORKER_COUNT else "partial")
	_assign_workers_to_gate()
	_sync_worker_presence()


func _create_worker_actor(human_model: Node3D, profile: Dictionary, worker_index: int) -> CharacterBody3D:
	if not is_instance_valid(human_model):
		return null
	var worker := FenceWorkerActorScript.new() as CharacterBody3D
	if not is_instance_valid(worker):
		human_model.queue_free()
		return null
	worker.call("initialize", human_model, profile, worker_index, self)
	worker.name = "GateWorker_%02d" % (worker_index + 1)
	# Reuse the fence actor's stand/look/walk animation, not its fence crew identity.
	worker.remove_from_group("campus_fence_workers")
	worker.add_to_group("campus_gate_workers")
	worker.set_meta("construction_assignment", "owned_plot_gate_site_roamer")
	worker.set_meta("worker_interaction_mode", "hands_off_site_roaming_only")
	worker.set_meta("worker_patrol_states", "standing_walking_independent_random_loop")
	worker.set_meta("worker_collision_with_gate_crew", true)
	worker.collision_mask = 1 | 4
	worker.set_meta("gate_installation_worker", true)
	add_child(worker)
	_workers.append(worker)
	set_meta("worker_count", _workers.size())
	return worker


func _assign_workers_to_gate() -> void:
	if _workers.is_empty() or _pending.is_empty():
		return
	_ensure_gate_worksite()
	var frames := get_plot_entrance_transforms(_active_plot_id)
	if frames.is_empty():
		return
	var lane_offsets := [-2.7, 0.0, 2.7]
	var worker_roles := ["GATE INSTALLER", "GATE TECHNICIAN", "SITE OBSERVER"]
	var workers_per_entrance: Dictionary = {}
	for worker_index in range(_workers.size()):
		var worker := _workers[worker_index]
		if not is_instance_valid(worker):
			continue
		var entrance_index := worker_index % frames.size()
		var frame: Dictionary = frames[entrance_index]
		var gate_id := str(frame.get("gate_id", ""))
		var local_worker_index := int(workers_per_entrance.get(gate_id, 0))
		workers_per_entrance[gate_id] = local_worker_index + 1
		var lane_index := mini(local_worker_index, lane_offsets.size() - 1)
		var along := float(lane_offsets[lane_index])
		var gate_position: Vector3 = frame["position"]
		var outward: Vector3 = frame["outward"]
		var tangent: Vector3 = frame["tangent"]
		var worksite := _gate_worksite_roots.get(gate_id) as Node3D
		var supply_station: Node3D = null
		if is_instance_valid(worksite):
			supply_station = worksite.get_node_or_null("GateSupplyStation_%02d" % (local_worker_index + 1)) as Node3D
		var construction_model := _construction_gate_models.get(gate_id) as Node3D
		var standby_position: Vector3 = gate_position + outward * 3.55 + tangent * along
		var work_position: Vector3 = gate_position + outward * 1.05 + tangent * along
		var component_target: Vector3 = gate_position + tangent * along + Vector3.UP * 1.12
		worker.set_meta("assigned_gate_entrance_id", gate_id)
		worker.set_meta("assigned_gate_entrance_side", str(frame.get("side", "")))
		worker.global_position = standby_position
		worker.reset_physics_interpolation()
		worker.call("set_gate_work_cycle", work_position, standby_position, component_target, 0.45 + float(worker_index) * 0.38, supply_station, construction_model, component_target, "gate", worker_roles[worker_index % worker_roles.size()], worker_index)
		worker.call("set_work_enabled", not _clock_paused)
	set_meta("worker_patrol_mode", "shared_three_person_crew_distributed_across_plot_entrances")
	set_meta("worker_distribution_mode", "entrance_round_robin")
	set_meta("worker_work_standoff_metres", 1.05)
	set_meta("worker_lane_separation_metres", 2.7)
	set_meta("worker_mutual_collision_enabled", true)
	set_meta("worker_tool_and_material_interaction_enabled", false)

func _sync_worker_presence() -> void:
	var should_be_present := not _pending.is_empty()
	for worker in _workers:
		if not is_instance_valid(worker):
			continue
		worker.visible = should_be_present
		worker.call("set_work_enabled", should_be_present and not _clock_paused)


func _clear_workers() -> void:
	for worker in _workers:
		if is_instance_valid(worker):
			worker.queue_free()
	_workers.clear()
	set_meta("worker_count", 0)


func _get_progress_ratio() -> float:
	if _pending.is_empty():
		return 0.0
	var duration_days := maxf(float(_pending.get("duration_days", 1.0)), 1.0)
	var start_date := float(_pending.get("started_at_game_date_unix", _game_date_unix))
	return clampf((_game_date_unix - start_date) / (duration_days * 86400.0), 0.0, 1.0)


func _get_days_remaining() -> float:
	if _pending.is_empty():
		return 0.0
	var duration_days := maxf(float(_pending.get("duration_days", 1.0)), 1.0)
	var start_date := float(_pending.get("started_at_game_date_unix", _game_date_unix))
	return maxf(duration_days - maxf((_game_date_unix - start_date) / 86400.0, 0.0), 0.0)
