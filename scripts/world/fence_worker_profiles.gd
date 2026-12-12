extends RefCounted
class_name FenceWorkerProfiles
## Ten gameplay roles sharing the same complete Digital World Worker.glb asset.
## Role labels and modest scale offsets do not recolor or replace built-in clothing.

const CREW_PROFILES := [
	{"is_construction_worker":true,"id":"crew_01","node_name":"FenceWorker_01","label":"SITE SUPERVISOR","height_scale":1.02,"width_scale":0.98},
	{"is_construction_worker":true,"id":"crew_02","node_name":"FenceWorker_02","label":"DEMOLITION HAND","height_scale":1.00,"width_scale":1.04},
	{"is_construction_worker":true,"id":"crew_03","node_name":"FenceWorker_03","label":"MATERIAL HANDLER","height_scale":1.04,"width_scale":0.94},
	{"is_construction_worker":true,"id":"crew_04","node_name":"FenceWorker_04","label":"FENCE TECHNICIAN","height_scale":0.97,"width_scale":0.91},
	{"is_construction_worker":true,"id":"crew_05","node_name":"FenceWorker_05","label":"GROUND CREW","height_scale":1.01,"width_scale":1.08},
	{"is_construction_worker":true,"id":"crew_06","node_name":"FenceWorker_06","label":"POST INSTALLER","height_scale":0.95,"width_scale":1.07},
	{"is_construction_worker":true,"id":"crew_07","node_name":"FenceWorker_07","label":"SAFETY MARSHAL","height_scale":1.05,"width_scale":0.97},
	{"is_construction_worker":true,"id":"crew_08","node_name":"FenceWorker_08","label":"PANEL CARRIER","height_scale":1.02,"width_scale":1.02},
	{"is_construction_worker":true,"id":"crew_09","node_name":"FenceWorker_09","label":"SITE FINISHER","height_scale":0.98,"width_scale":0.96},
	{"is_construction_worker":true,"id":"crew_10","node_name":"FenceWorker_10","label":"ALIGNMENT TECH","height_scale":1.06,"width_scale":0.93}
]


static func get_profiles() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for profile in CREW_PROFILES:
		result.append(profile.duplicate(true))
	return result


static func get_profile_count() -> int:
	return CREW_PROFILES.size()


static func get_profile(index: int) -> Dictionary:
	if index < 0 or index >= CREW_PROFILES.size():
		return {}
	return CREW_PROFILES[index].duplicate(true)
