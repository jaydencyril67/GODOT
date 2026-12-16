extends RefCounted
class_name ConstructionSkeletonWorkerProfiles
## Four reusable role templates create an independently named construction crew.

const MIN_WORKER_COUNT := 1
const MAX_WORKER_COUNT := 50
const DEFAULT_WORKER_COUNT := 4
const MIN_PROJECT_WORKER_COUNT := 2
const PROJECT_AREA_PER_ADDITIONAL_WORKER_SQUARE_METRES := 5000.0

const CREW_PROFILES: Array[Dictionary] = [
	{"id": "skeleton_crew_01", "node_name": "Skeleton_Site_Supervisor", "label": "SITE SUPERVISOR", "height_scale": 1.03, "width_scale": 1.18, "is_construction_worker": true},
	{"id": "skeleton_crew_02", "node_name": "Skeleton_Steel_Fixer", "label": "REINFORCEMENT FIXER", "height_scale": 0.99, "width_scale": 1.22, "is_construction_worker": true},
	{"id": "skeleton_crew_03", "node_name": "Skeleton_Formwork_Carpenter", "label": "FORMWORK CARPENTER", "height_scale": 1.01, "width_scale": 1.20, "is_construction_worker": true},
	{"id": "skeleton_crew_04", "node_name": "Skeleton_Concrete_Crew", "label": "CONCRETE CREW", "height_scale": 1.04, "width_scale": 1.19, "is_construction_worker": true}
]


static func get_project_worker_count(width_metres: float, depth_metres: float, floor_count: int) -> int:
	var safe_width := maxf(width_metres, 0.0)
	var safe_depth := maxf(depth_metres, 0.0)
	var safe_floor_count := clampi(floor_count, 1, 30)
	var total_floor_area := safe_width * safe_depth * float(safe_floor_count)
	var scale_workers := floori(total_floor_area / PROJECT_AREA_PER_ADDITIONAL_WORKER_SQUARE_METRES)
	return clampi(MIN_PROJECT_WORKER_COUNT + scale_workers, MIN_PROJECT_WORKER_COUNT, MAX_WORKER_COUNT)


static func get_profiles(worker_count: int = DEFAULT_WORKER_COUNT) -> Array[Dictionary]:
	var profiles: Array[Dictionary] = []
	var safe_count := clampi(worker_count, MIN_WORKER_COUNT, MAX_WORKER_COUNT)
	for worker_index in range(safe_count):
		profiles.append(get_profile(worker_index, safe_count))
	return profiles


static func get_profile(worker_index: int, worker_count: int = DEFAULT_WORKER_COUNT) -> Dictionary:
	var safe_count := clampi(worker_count, MIN_WORKER_COUNT, MAX_WORKER_COUNT)
	if worker_index < 0 or worker_index >= safe_count or CREW_PROFILES.is_empty():
		return {}
	var profile: Dictionary = CREW_PROFILES[posmod(worker_index, CREW_PROFILES.size())].duplicate(true)
	var ordinal := worker_index + 1
	var scale_variation := float(posmod(worker_index * 7, 5) - 2) * 0.008
	profile["id"] = "skeleton_crew_%02d" % ordinal
	profile["node_name"] = "Construction_Worker_%02d" % ordinal
	profile["role_label"] = str(profile.get("label", "CONSTRUCTION CREW"))
	profile["label"] = "%s · %02d" % [str(profile["role_label"]), ordinal]
	profile["height_scale"] = clampf(float(profile.get("height_scale", 1.0)) + scale_variation, 0.96, 1.08)
	profile["width_scale"] = clampf(float(profile.get("width_scale", 1.0)) - scale_variation * 0.5, 1.14, 1.26)
	profile["crew_index"] = worker_index
	profile["crew_size"] = safe_count
	profile["is_construction_worker"] = true
	return profile
