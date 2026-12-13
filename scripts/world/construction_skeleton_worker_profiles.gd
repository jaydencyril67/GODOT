extends RefCounted
class_name ConstructionSkeletonWorkerProfiles
## Four role variants for the standalone construction-skeleton crew.
## Appearance, clothing and animation remain sourced from the shared local Worker.glb.

const CREW_PROFILES: Array[Dictionary] = [
	{
		"id": "skeleton_crew_01",
		"node_name": "Skeleton_Site_Supervisor",
		"label": "SITE SUPERVISOR",
		"height_scale": 1.03,
		"width_scale": 1.18,
		"is_construction_worker": true
	},
	{
		"id": "skeleton_crew_02",
		"node_name": "Skeleton_Steel_Fixer",
		"label": "REINFORCEMENT FIXER",
		"height_scale": 0.99,
		"width_scale": 1.22,
		"is_construction_worker": true
	},
	{
		"id": "skeleton_crew_03",
		"node_name": "Skeleton_Formwork_Carpenter",
		"label": "FORMWORK CARPENTER",
		"height_scale": 1.01,
		"width_scale": 1.20,
		"is_construction_worker": true
	},
	{
		"id": "skeleton_crew_04",
		"node_name": "Skeleton_Concrete_Crew",
		"label": "CONCRETE CREW",
		"height_scale": 1.04,
		"width_scale": 1.19,
		"is_construction_worker": true
	}
]


static func get_profiles() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for profile in CREW_PROFILES:
		result.append(profile.duplicate(true))
	return result


static func get_profile(index: int) -> Dictionary:
	if index < 0 or index >= CREW_PROFILES.size():
		return {}
	return CREW_PROFILES[index].duplicate(true)
