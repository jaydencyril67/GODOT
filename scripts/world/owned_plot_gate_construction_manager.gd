extends Node3D

const AuthoredSceneLoader = preload("res://scripts/core/authored_scene_loader.gd")

## Separate installation controller for player-owned plot entrance gates.
## It never edits the campus's locked/unowned property gates and has no machinery.

const GateAssetsScript = preload("res://scripts/world/owned_plot_gate_assets.gd")
const STARTER_PLOT_ID := "LAND-01"
const STARTER_GATE_DESIGN_ID := "wooden"
const WOODEN_GATE_SCENE_PATH := "res://scenes/gates/wooden_plot_gate.tscn"
const GATE_WORKSITE_SCENE_PATH := "res://scenes/gate_installation_worksite.tscn"
const REALISTIC_HUMAN_SCENE_PATH := "res://scenes/realistic_human_character.tscn"
const FenceWorkerActorScript = preload("res://scripts/world/fence_worker_actor.gd")
const FenceWorkerProfilesScript = preload("res://scripts/world/fence_worker_profiles.gd")

const CAMPUS_GRID_COLUMNS := 8
const SECTION_COLUMN_CENTERS := [-250.0, -350.0, -50.0, -150.0, 150.0, 50.0, 350.0, 250.0]
const SECTION_ROW_CENTERS := [225.0, 75.0, -75.0, -225.0]
const SECTION_HALF_WIDTH := 44.0
const SECTION_HALF_DEPTH := 69.0
const CAMPUS_HALF_WIDTH := 400.0
const CAMPUS_HALF_DEPTH := 300.0
const CAMPUS_EDGE_MARGIN := 6.0
const EXPECTED_WORKER_COUNT := 3
const WORKER_STANDOFF := 1.8

var _installed_gates: Dictionary = {}
var _pending: Dictionary = {}
var _accessible_plot_ids: Dictionary = {}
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


func initialize(installed_gates: Dictionary, pending_gate: Dictionary, game_date_unix: float, accessible_plot_ids: Array = []) -> void:
	name = "Owned_Plot_Gate_Construction_Manager"
	_game_date_unix = game_date_unix
	_asset_root = AuthoredSceneLoader.instantiate_scene("res://scenes/owned_plot_gate_assets_root.tscn", "Owned Plot Gate Asset Root") as Node3D
	if not is_instance_valid(_asset_root):
		push_error("[OwnedPlotGate] Authored gate asset root could not be instantiated.")
		return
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
	configure_state(installed_gates, pending_gate, game_date_unix, accessible_plot_ids)


func configure_state(installed_gates: Dictionary, pending_gate: Dictionary, game_date_unix: float, accessible_plot_ids: Array = []) -> void:
	var previous_installed_gates := _installed_gates.duplicate(true)
	var previous_pending := _pending.duplicate(true)
	var previous_accessible_plot_ids := _accessible_plot_ids.duplicate(true)
	if not accessible_plot_ids.is_empty() or _accessible_plot_ids.is_empty():
		_accessible_plot_ids.clear()
		_accessible_plot_ids[STARTER_PLOT_ID] = true
		for plot_id_value in accessible_plot_ids:
			var plot_id := str(plot_id_value).strip_edges()
			if not plot_id.begins_with("LAND-"):
				continue
			var plot_number := int(plot_id.get_slice("-", 1))
			if plot_number >= 1 and plot_number <= 32:
				_accessible_plot_ids[plot_id] = true
	var previous_pending_plot := str(_pending.get("plot_id", ""))
	_installed_gates = installed_gates.duplicate(true)
	_pending = pending_gate.duplicate(true)
	_game_date_unix = game_date_unix
	_active_plot_id = str(_pending.get("plot_id", "LAND-01")) if not _pending.is_empty() else ""

	if previous_installed_gates != _installed_gates or previous_pending != _pending or previous_accessible_plot_ids != _accessible_plot_ids or (is_instance_valid(_asset_root) and _asset_root.get_child_count() == 0):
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
	var center_x := float(SECTION_COLUMN_CENTERS[column_index])
	var center_z := float(SECTION_ROW_CENTERS[row_index])
	# Select only edges which physically border another plot across an asphalt lane.
	if center_x - SECTION_HALF_WIDTH > -CAMPUS_HALF_WIDTH + CAMPUS_EDGE_MARGIN:
		sides.append("west")
	if center_x + SECTION_HALF_WIDTH < CAMPUS_HALF_WIDTH - CAMPUS_EDGE_MARGIN:
		sides.append("east")
	if center_z + SECTION_HALF_DEPTH < CAMPUS_HALF_DEPTH - CAMPUS_EDGE_MARGIN:
		sides.append("north")
	if center_z - SECTION_HALF_DEPTH > -CAMPUS_HALF_DEPTH + CAMPUS_EDGE_MARGIN:
		sides.append("south")
	# Keep the former preferred entrance first for saved-gate compatibility.
	var primary_side := "east" if column_index % 2 == 0 and column_index < CAMPUS_GRID_COLUMNS - 2 else ("west" if column_index % 2 == 1 and column_index > 1 else ("south" if row_index < 3 else "north"))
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

	# Every accessible plot receives its own Wooden Gate unless that exact
	# plot ID has a completed paid gate design saved against it.
	var rendered_gates: Dictionary = {}
	for plot_id_value in _accessible_plot_ids.keys():
		var plot_id := str(plot_id_value)
		rendered_gates[plot_id] = str(_installed_gates.get(plot_id, STARTER_GATE_DESIGN_ID))
	set_meta("starter_gate_default_design_id", STARTER_GATE_DESIGN_ID)
	set_meta("starter_wooden_gate_active", str(rendered_gates.get(STARTER_PLOT_ID, "")) == STARTER_GATE_DESIGN_ID and pending_plot_id != STARTER_PLOT_ID)
	set_meta("accessible_plot_gate_count", _accessible_plot_ids.size())

	for plot_id_value in rendered_gates.keys():
		var plot_id := str(plot_id_value)
		if not pending_plot_id.is_empty() and plot_id == pending_plot_id:
			# Replace all entrances on the pending plot as one project.
			continue
		var design_id := str(rendered_gates[plot_id_value])
		# Wooden is the free starter identity; the four catalogue tiers are paid upgrades.
		if design_id != "wooden" and GateAssetsScript.get_design(design_id).is_empty():
			push_warning("[OwnedPlotGate] Ignoring unknown installed gate '%s' for %s." % [design_id, plot_id])
			continue
		var frames := get_plot_entrance_transforms(plot_id)
		for entrance_index in range(frames.size()):
			var frame: Dictionary = frames[entrance_index]
			var gate_body := _create_gate_body(plot_id, frame, design_id, false, entrance_index == 0)
			if not is_instance_valid(gate_body):
				continue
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
	var scene_path := WOODEN_GATE_SCENE_PATH if design_id == "wooden" else ""
	var gate_body: StaticBody3D
	var model: Node3D
	var model_id := design_id
	if design_id == "wooden":
		gate_body = AuthoredSceneLoader.instantiate_scene(scene_path, "Owned Plot Wooden Gate") as StaticBody3D
		if not is_instance_valid(gate_body):
			push_error("[OwnedPlotGate] Could not instantiate the authored Wooden Gate scene: " + scene_path)
			return null
		if not bool(gate_body.call("configure_gate_operation", not under_construction)):
			gate_body.free()
			return null
		model = gate_body.get_node_or_null("GateModel_wooden") as Node3D
	else:
		var design := GateAssetsScript.get_design(design_id)
		scene_path = str(design.get("scene_path", ""))
		gate_body = GateAssetsScript.instantiate_gate_body(design_id)
		if not is_instance_valid(gate_body):
			push_error("[OwnedPlotGate] Could not instantiate Project Factory gate scene: " + scene_path)
			return null
		model = GateAssetsScript.configure_gate_body(gate_body, design_id, not under_construction, true)
		model_id = GateAssetsScript.get_model_id(design_id)
	if not is_instance_valid(model):
		gate_body.free()
		return null
	_apply_gate_render_budget(model)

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
	gate_body.set_meta("property_id", plot_id)
	gate_body.set_meta("entrance_side", entrance_side)
	gate_body.set_meta("gate_front_faces_internal_road", true)
	gate_body.set_meta("gate_locked", false)
	gate_body.set_meta("construction_target", "owned_plot_entrance_only")
	gate_body.set_meta("gate_design_id", design_id)
	gate_body.set_meta("gate_model_id", model_id)
	gate_body.set_meta("gate_asset_source", "authored_wooden_plot_gate_scene" if design_id == "wooden" else "project_factory_authored_gate_scene")
	gate_body.set_meta("gate_state", "under_construction" if under_construction else "open")
	gate_body.set_meta("gate_target_open", not under_construction)
	gate_body.set_meta("gate_passage_clear", not under_construction)
	gate_body.set_meta("gate_passage_clear_when_open", true)
	gate_body.set_meta("gate_leaf_collision_shape_count", int(gate_body.get_meta("gate_leaf_collision_shape_count", 0)))
	gate_body.set_meta("gate_leaf_collision_follows_hinge_animation", str(gate_body.get_meta("gate_operation_mode", "")) == "hinged_double_leaf")
	gate_body.set_meta("gate_panel_collision_follows_slide", str(gate_body.get_meta("gate_operation_mode", "")) == "single_panel_sliding")
	gate_body.set_meta("gate_interaction_enabled", not under_construction)
	gate_body.set_meta("gate_interaction_target_count", 2)
	gate_body.set_meta("gate_interaction_mode", "shared_camera_aimed_open_close")
	for interaction_name in ["GateInteractionFront", "GateInteractionRear"]:
		var interaction := gate_body.get_node_or_null(interaction_name) as Area3D
		if is_instance_valid(interaction):
			interaction.set_meta("interaction_type", "owned_plot_gate")
			interaction.set_meta("interaction_action", "Open" if under_construction else "Close")
			interaction.monitoring = not under_construction
			interaction.monitorable = not under_construction
	_set_gate_interaction_action(gate_body, "Open" if under_construction else "Close")
	for child in gate_body.get_children():
		var collision := child as CollisionShape3D
		if is_instance_valid(collision) and bool(collision.get_meta("gate_leaf_collision", false)):
			_update_gate_leaf_collision_transform(collision)
	var initial_assembly_stage := 7 if not under_construction else 0
	var initial_assembly_state := "commissioning" if not under_construction else "site_preparation"
	var initial_assembly_progress := 1.0 if not under_construction else 0.0
	GateAssetsScript.apply_assembly_stage(model, initial_assembly_stage)
	model.set_meta("gate_assembly_state", initial_assembly_state)
	model.set_meta("gate_assembly_progress", initial_assembly_progress)
	gate_body.set_meta("gate_assembly_stage", initial_assembly_stage)
	gate_body.set_meta("gate_assembly_state", initial_assembly_state)
	gate_body.set_meta("gate_assembly_progress", initial_assembly_progress)
	GateAssetsScript.apply_gate_render_budget(gate_body)
	return gate_body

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


func get_gate_interaction_action(gate_body: StaticBody3D) -> String:
	if not is_instance_valid(gate_body) or not bool(gate_body.get_meta("gate_interaction_enabled", false)):
		return ""
	var controller_action := str(gate_body.call("get_interaction_action")) if gate_body.has_method("get_interaction_action") else ""
	if not controller_action.is_empty():
		return controller_action
	return "Close" if bool(gate_body.get_meta("gate_target_open", false)) else "Open"


func toggle_gate(gate_body: StaticBody3D) -> bool:
	if not is_instance_valid(gate_body) or not gate_body.is_inside_tree():
		return false
	var gate_id := str(gate_body.get_meta("gate_id", ""))
	if gate_id.is_empty() or _gate_roots.get(gate_id) != gate_body:
		return false
	if str(gate_body.get_meta("gate_state", "")) == "under_construction":
		return false
	if not gate_body.has_method("toggle_gate"):
		return false
	return bool(gate_body.call("toggle_gate"))


func _animate_gate(gate_body: StaticBody3D, open: bool) -> bool:
	if not is_instance_valid(gate_body) or not gate_body.has_method("set_gate_open"):
		return false
	# Each transferred gate owns its own operation animation and matching collider.
	return bool(gate_body.call("set_gate_open", open))



func _set_gate_interaction_action(gate_body: StaticBody3D, action: String) -> void:
	for child in gate_body.get_children():
		if child is Area3D and str(child.get_meta("interaction_type", "")) == "owned_plot_gate":
			child.set_meta("interaction_action", action)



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
			if not is_instance_valid(gate_body):
				continue
			_asset_root.add_child(gate_body)
			gate_model = gate_body.get_node_or_null("GateModel_" + GateAssetsScript.get_model_id(design_id)) as Node3D
			_construction_gate_bodies[gate_id] = gate_body
			_construction_gate_models[gate_id] = gate_model
			_gate_roots[gate_id] = gate_body
			rebuilt_gate = true
		elif not is_instance_valid(gate_model):
			gate_model = gate_body.get_node_or_null("GateModel_" + GateAssetsScript.get_model_id(design_id)) as Node3D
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
	# Re-apply the current stage to every entrance. An entrance can be rebuilt
	# while the plot remains on the same progress stage; skipping here would
	# leave that new gate at its initial stage while its siblings have advanced.
	_last_assembly_stage = assembly_stage
	var assembly_states: Array[String] = ["site_preparation", "foundations", "support_piers", "caps_and_header", "leaf_frames", "gate_infill", "final_hardware", "commissioning"]
	var assembly_state: String = assembly_states[assembly_stage]
	for frame in frames:
		var gate_id := str(frame.get("gate_id", ""))
		var gate_body := _construction_gate_bodies.get(gate_id) as StaticBody3D
		var gate_model := _construction_gate_models.get(gate_id) as Node3D
		if not is_instance_valid(gate_body):
			continue
		if is_instance_valid(gate_model):
			GateAssetsScript.apply_assembly_stage(gate_model, assembly_stage)
			gate_model.set_meta("gate_assembly_progress", progress)
			gate_model.set_meta("gate_assembly_state", assembly_state)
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
	var lane_offsets := [-2.7, 0.0, 2.7]
	var total_station_count := 0
	for entrance_index in range(frames.size()):
		var frame: Dictionary = frames[entrance_index]
		var gate_id := str(frame.get("gate_id", ""))
		desired_gate_ids[gate_id] = true
		var worksite := _gate_worksite_roots.get(gate_id) as Node3D
		if not is_instance_valid(worksite):
			# Instantiate the checked-in TSCN through the shared deep no-cache loader.
			# All fixed geometry and station nodes are authored in the scene; runtime
			# code supplies only plot/entrance placement data.
			worksite = AuthoredSceneLoader.instantiate_scene(
				GATE_WORKSITE_SCENE_PATH,
				"Gate installation worksite"
			) as Node3D
			if not is_instance_valid(worksite):
				push_error("[OwnedPlotGate] Authored gate worksite TSCN could not be instantiated without caching.")
				continue
			worksite.name = "Gate_Installation_Worksite" if entrance_index == 0 else "Gate_Installation_Worksite_" + str(frame.get("side", "")).capitalize()
			_asset_root.add_child(worksite)
			_gate_worksite_roots[gate_id] = worksite
		var gate_position: Vector3 = frame["position"]
		var outward: Vector3 = frame["outward"]
		var tangent: Vector3 = frame["tangent"]
		for worker_index in range(EXPECTED_WORKER_COUNT):
			var station := worksite.get_node_or_null("GateSupplyStation_%02d" % (worker_index + 1)) as Node3D
			if not is_instance_valid(station):
				push_error("[OwnedPlotGate] Authored worksite is missing supply station %d." % (worker_index + 1))
				continue
			station.global_position = gate_position + outward * 4.65 + tangent * float(lane_offsets[worker_index])
			total_station_count += 1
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


func _apply_gate_render_budget(root: Node) -> void:
	if not is_instance_valid(root):
		return
	# Godot already frustum-culls VisualInstance3D nodes. This adds a conservative
	# distance cutoff without hiding collision or interaction nodes.
	if root is GeometryInstance3D:
		var geometry := root as GeometryInstance3D
		geometry.visibility_range_begin = 0.0
		geometry.visibility_range_end = 180.0
		geometry.visibility_range_begin_margin = 8.0
		geometry.visibility_range_end_margin = 12.0
		geometry.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	for child in root.get_children():
		_apply_gate_render_budget(child)
