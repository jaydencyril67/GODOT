extends Node3D
## Separate installation controller for player-owned plot entrance gates.
## It never edits the campus's locked/unowned property gates and has no machinery.

const GateAssetsScript = preload("res://scripts/world/owned_plot_gate_assets.gd")
const RealisticHumanScene: PackedScene = preload("res://scenes/realistic_human_character.tscn")
const FenceWorkerActorScript = preload("res://scripts/world/fence_worker_actor.gd")
const FenceWorkerProfilesScript = preload("res://scripts/world/fence_worker_profiles.gd")

const SECTION_COLUMN_CENTERS := [-300.0, -100.0, 100.0, 300.0]
const SECTION_ROW_CENTERS := [225.0, 75.0, -75.0, -225.0]
const SECTION_HALF_WIDTH := 94.0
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
		"assembly_stage": GateAssetsScript.get_assembly_stage(_get_progress_ratio())
	}


func get_expected_worker_count() -> int:
	return EXPECTED_WORKER_COUNT


func get_plot_entrance_transform(plot_id: String) -> Dictionary:
	var section_number := int(plot_id.get_slice("-", 1)) if plot_id.begins_with("LAND-") else 1
	var section_index := clampi(section_number - 1, 0, 15)
	var column_index := section_index % 4
	var row_index := floori(float(section_index) / 4.0)
	var centre := Vector3(SECTION_COLUMN_CENTERS[column_index], 0.0, SECTION_ROW_CENTERS[row_index])
	var side := "east" if column_index < 3 else ("west" if column_index > 0 else ("south" if row_index < 3 else "north"))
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
	return {
		"position": centre + offset,
		"rotation_y": yaw,
		"side": side,
		"outward": outward,
		"tangent": tangent,
		"section_index": section_index
	}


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
	_construction_gate_body = null
	_construction_gate_model = null
	_gate_worksite_root = null
	_last_assembly_stage = -1
	var pending_plot_id := str(_pending.get("plot_id", ""))

	for plot_id_value in _installed_gates.keys():
		var plot_id := str(plot_id_value)
		if not pending_plot_id.is_empty() and plot_id == pending_plot_id:
			# The old version is replaced visually by the in-progress assembly.
			continue
		var design_id := str(_installed_gates[plot_id_value])
		if GateAssetsScript.get_design(design_id).is_empty():
			push_warning("[OwnedPlotGate] Ignoring unknown installed gate '%s' for %s." % [design_id, plot_id])
			continue
		var gate_body := _create_gate_body(plot_id, design_id, false)
		_asset_root.add_child(gate_body)
		_gate_roots[plot_id] = gate_body

	if not _pending.is_empty():
		_sync_construction_gate_model()
	_sync_gate_leaf_collision_transforms()
	set_meta("installed_plot_gate_count", _gate_roots.size())


func _create_gate_body(plot_id: String, design_id: String, under_construction: bool) -> StaticBody3D:
	var frame: Dictionary = get_plot_entrance_transform(plot_id)
	var gate_body := StaticBody3D.new()
	gate_body.name = "OwnedPlotGate_" + plot_id
	gate_body.position = frame["position"]
	gate_body.rotation.y = float(frame["rotation_y"])
	gate_body.collision_layer = 1
	gate_body.collision_mask = 1
	gate_body.set_meta("gate_design_id", design_id)
	gate_body.set_meta("property_id", plot_id)
	gate_body.set_meta("entrance_side", str(frame["side"]))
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
		if under_construction:
			_gate_roots[plot_id] = gate_body
			_construction_gate_model = model
		else:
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

		# Keep the moving physics bodies separate from both the visual hinge
		# hierarchy and the gate's StaticBody3D. A physics body nested under a
		# rotating visual parent can render at the new pose while its physics
		# server transform remains at the old pose.
		var leaf_body := AnimatableBody3D.new()
		leaf_body.name = "GateLeafCollision_%s_%s" % [
			str(gate_body.get_meta("property_id", "UNKNOWN")),
			"Left" if is_left_leaf else "Right"
		]
		leaf_body.collision_layer = 1
		leaf_body.collision_mask = 1
		leaf_body.sync_to_physics = true
		leaf_body.set_meta("blocks_player", true)
		leaf_body.set_meta("gate_leaf_index", leaf_index)
		leaf_body.set_meta("gate_leaf_collision", true)
		leaf_body.set_meta("gate_leaf_plot_id", str(gate_body.get_meta("property_id", "")))
		leaf_body.set_meta("gate_leaf_pivot", pivot)
		pivot.set_meta("gate_leaf_collision_body", leaf_body)

		var collision := CollisionShape3D.new()
		collision.name = "GateLeafCollisionShape"
		var shape := BoxShape3D.new()
		shape.size = Vector3(3.35, 2.10, 0.26)
		collision.shape = shape
		collision.position = Vector3(1.675 if is_left_leaf else -1.675, 1.12, 0.0)
		leaf_body.add_child(collision)

		# The gate body and its moving leaf colliders are siblings under the
		# campus asset root. Seed the body transform in that shared local space;
		# _physics_process keeps it aligned with the live hinge transform.
		leaf_body.transform = gate_body.transform * model.transform * pivot.transform
		if is_instance_valid(_asset_root):
			_asset_root.add_child(leaf_body)
		else:
			push_error("[OwnedPlotGate] Cannot register a leaf collider without the campus asset root.")
			leaf_body.free()
			continue
		leaf_collision_count += 1

	gate_body.set_meta("gate_leaf_collision_body_count", leaf_collision_count)
	gate_body.set_meta("gate_leaf_collision_follows_hinge_animation", true)


func _set_gate_leaf_collision_rotation(
	rotation_y: float,
	pivot: Node3D,
	leaf_body: AnimatableBody3D
) -> void:
	if not is_instance_valid(pivot):
		return
	pivot.rotation.y = rotation_y
	if is_instance_valid(leaf_body):
		# Update visual and collision transforms from the same tween callback.
		# AnimatableBody3D then transfers this exact pose to PhysicsServer3D
		# on the next physics tick via sync_to_physics.
		leaf_body.global_transform = pivot.global_transform


func _sync_gate_leaf_collision_transforms() -> void:
	if not is_instance_valid(_asset_root):
		return
	for child in _asset_root.get_children():
		var leaf_body := child as AnimatableBody3D
		if not is_instance_valid(leaf_body) or not bool(leaf_body.get_meta("gate_leaf_collision", false)):
			continue
		var pivot := leaf_body.get_meta("gate_leaf_pivot") as Node3D
		if not is_instance_valid(pivot) or not pivot.is_inside_tree():
			continue
		var target_transform := pivot.global_transform
		if not leaf_body.global_transform.is_equal_approx(target_transform):
			leaf_body.global_transform = target_transform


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
	var plot_id := str(gate_body.get_meta("property_id", ""))
	if plot_id.is_empty() or _gate_roots.get(plot_id) != gate_body:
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
	var left_leaf_body := left_pivot.get_meta("gate_leaf_collision_body") as AnimatableBody3D
	var right_leaf_body := right_pivot.get_meta("gate_leaf_collision_body") as AnimatableBody3D
	if not is_instance_valid(left_leaf_body) or not is_instance_valid(right_leaf_body):
		push_error("[OwnedPlotGate] A moving gate leaf is missing its independent physics collider.")
		return false

	var tween := create_tween()
	_gate_tweens[gate_key] = tween
	tween.set_parallel(true)
	tween.tween_method(
		Callable(self, "_set_gate_leaf_collision_rotation").bind(left_pivot, left_leaf_body),
		left_pivot.rotation.y,
		left_target,
		GATE_TRANSITION_SECONDS
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(
		Callable(self, "_set_gate_leaf_collision_rotation").bind(right_pivot, right_leaf_body),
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
		return
	var plot_id := str(_pending.get("plot_id", _active_plot_id))
	var design_id := str(_pending.get("design_id", ""))
	if GateAssetsScript.get_design(design_id).is_empty():
		return
	if (
		not is_instance_valid(_construction_gate_body)
		or str(_construction_gate_body.get_meta("property_id", "")) != plot_id
		or str(_construction_gate_body.get_meta("gate_design_id", "")) != design_id
	):
		if is_instance_valid(_construction_gate_body):
			_asset_root.remove_child(_construction_gate_body)
			_construction_gate_body.queue_free()
		_gate_roots.erase(plot_id)
		_construction_gate_body = _create_gate_body(plot_id, design_id, true)
		_construction_gate_body.name = "OwnedPlotGate_" + plot_id
		_asset_root.add_child(_construction_gate_body)
		_gate_roots[plot_id] = _construction_gate_body
		_construction_gate_model = _construction_gate_body.get_node_or_null("GateModel_" + design_id)
		_last_assembly_stage = -1

	var progress := _get_progress_ratio()
	var assembly_stage := GateAssetsScript.get_assembly_stage(progress)
	_ensure_gate_worksite()
	if assembly_stage == _last_assembly_stage:
		return
	_last_assembly_stage = assembly_stage
	if is_instance_valid(_construction_gate_model):
		GateAssetsScript.apply_assembly_stage(_construction_gate_model, assembly_stage)

	# Pillar collision only comes online with the physical support piers. The
	# entrance stays clear while foundations and the upper assembly are absent.
	for child in _construction_gate_body.get_children():
		if child is CollisionShape3D and child.name == "GatePillarCollision":
			_construction_gate_body.remove_child(child)
			child.queue_free()
	if assembly_stage >= 2:
		_add_gate_pillar_collisions(_construction_gate_body)
	_construction_gate_body.set_meta("gate_assembly_stage", assembly_stage)
	_construction_gate_body.set_meta("gate_assembly_progress", progress)
	_construction_gate_body.set_meta("gate_assembly_state", [
		"site_preparation",
		"foundations",
		"support_piers",
		"caps_and_header",
		"leaf_frames",
		"gate_infill",
		"final_hardware"
	][assembly_stage])
	set_meta("gate_assembly_stage", assembly_stage)
	set_meta("gate_assembly_state", str(_construction_gate_body.get_meta("gate_assembly_state", "")))


func _ensure_gate_worksite() -> void:
	if _pending.is_empty() or not is_instance_valid(_asset_root):
		_clear_gate_worksite()
		return
	if is_instance_valid(_gate_worksite_root):
		return

	var frame := get_plot_entrance_transform(_active_plot_id)
	var gate_position: Vector3 = frame["position"]
	var outward: Vector3 = frame["outward"]
	var tangent: Vector3 = frame["tangent"]
	_gate_worksite_root = Node3D.new()
	_gate_worksite_root.name = "Gate_Installation_Worksite"
	_gate_worksite_root.set_meta("worksite_for_plot", _active_plot_id)
	_gate_worksite_root.set_meta("worker_supply_stations", EXPECTED_WORKER_COUNT)
	_asset_root.add_child(_gate_worksite_root)

	var steel := _gate_worksite_material(Color("#66757B"), 0.46, 0.72)
	var timber := _gate_worksite_material(Color("#91633D"), 0.88, 0.0)
	var safety := _gate_worksite_material(Color("#D58A26"), 0.78, 0.02)
	var lane_offsets := [-2.7, 0.0, 2.7]
	var worker_roles := ["RAIL & FRAME HANDLING", "HINGE & FASTENER INSTALLATION", "HARDWARE & FINISHING"]
	for worker_index in range(EXPECTED_WORKER_COUNT):
		var lane := float(lane_offsets[worker_index])
		var station := Node3D.new()
		station.name = "GateSupplyStation_%02d" % (worker_index + 1)
		_gate_worksite_root.add_child(station)
		station.global_position = gate_position + outward * 4.65 + tangent * lane
		station.set_meta("worker_supply_station", true)
		station.set_meta("assigned_worker_index", worker_index)
		station.set_meta("supply_role", worker_roles[worker_index])

		_gate_worksite_box(station, "GateMaterialPallet", Vector3(1.25, 0.13, 0.92), Vector3(0.0, 0.10, 0.0), timber)
		for runner_x in [-0.44, 0.0, 0.44]:
			_gate_worksite_box(station, "PalletRunner", Vector3(0.12, 0.18, 0.84), Vector3(runner_x, 0.02, 0.0), timber)
		_gate_worksite_box(station, "ToolCase", Vector3(0.52, 0.28, 0.34), Vector3(0.0, 0.31, -0.10), steel)
		_gate_worksite_box(station, "SafetyMarker", Vector3(0.16, 0.44, 0.16), Vector3(0.56, 0.22, 0.48), safety)

	_gate_worksite_root.set_meta("supply_station_count", _gate_worksite_root.get_child_count())
	set_meta("gate_worksite_enabled", true)
	set_meta("gate_worksite_station_count", _gate_worksite_root.get_child_count())


func _clear_gate_worksite() -> void:
	if is_instance_valid(_gate_worksite_root):
		if is_instance_valid(_asset_root) and _gate_worksite_root.get_parent() == _asset_root:
			_asset_root.remove_child(_gate_worksite_root)
		_gate_worksite_root.queue_free()
	_gate_worksite_root = null
	set_meta("gate_worksite_enabled", false)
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
	_worker_loader = RealisticHumanScene.instantiate() as Node3D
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
	var frame: Dictionary = get_plot_entrance_transform(_active_plot_id)
	var gate_position: Vector3 = frame["position"]
	var outward: Vector3 = frame["outward"]
	var tangent: Vector3 = frame["tangent"]
	var lane_offsets := [-2.7, 0.0, 2.7]
	var worker_roles := ["GATE INSTALLER", "GATE TECHNICIAN", "SITE OBSERVER"]
	for worker_index in range(_workers.size()):
		var worker := _workers[worker_index]
		if not is_instance_valid(worker):
			continue
		var along := float(lane_offsets[worker_index])
		var supply_station: Node3D = null
		if is_instance_valid(_gate_worksite_root):
			supply_station = _gate_worksite_root.get_node_or_null("GateSupplyStation_%02d" % (worker_index + 1)) as Node3D
		var standby_position: Vector3 = gate_position + outward * 3.55 + tangent * along
		var work_position: Vector3 = gate_position + outward * 1.05 + tangent * along
		var component_target: Vector3 = gate_position + tangent * along + Vector3.UP * 1.12
		worker.global_position = standby_position
		worker.reset_physics_interpolation()
		worker.call(
			"set_gate_work_cycle",
			work_position,
			standby_position,
			component_target,
			0.45 + float(worker_index) * 0.38,
			supply_station,
			_construction_gate_model,
			component_target,
			"gate",
			worker_roles[worker_index],
			worker_index
		)
		worker.call("set_work_enabled", not _clock_paused)
	set_meta("worker_patrol_mode", "three_independent_gate_lanes_with_random_walk_and_stand_intervals")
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
