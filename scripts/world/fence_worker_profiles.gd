extends RefCounted
class_name FenceWorkerProfiles
## Ten gameplay roles and subtle body/skin variants for the shared complete
## Grab3D construction-worker mesh. This one source model has one face/hair set;
## variations here affect skin tint and stature/build only.

const CREW_PROFILES := [
	{"is_construction_worker":true,"id":"crew_01","node_name":"FenceWorker_01","label":"SITE SUPERVISOR","skin_tint":"#583927","height_scale":1.02,"width_scale":0.98,"build":"solid"},
	{"is_construction_worker":true,"id":"crew_02","node_name":"FenceWorker_02","label":"DEMOLITION HAND","skin_tint":"#77482F","height_scale":1.00,"width_scale":1.04,"build":"broad"},
	{"is_construction_worker":true,"id":"crew_03","node_name":"FenceWorker_03","label":"MATERIAL HANDLER","skin_tint":"#A66F4D","height_scale":1.04,"width_scale":0.94,"build":"lean"},
	{"is_construction_worker":true,"id":"crew_04","node_name":"FenceWorker_04","label":"FENCE TECHNICIAN","skin_tint":"#3F2922","height_scale":0.97,"width_scale":0.91,"build":"slim"},
	{"is_construction_worker":true,"id":"crew_05","node_name":"FenceWorker_05","label":"GROUND CREW","skin_tint":"#8D5A3B","height_scale":1.01,"width_scale":1.08,"build":"stocky"},
	{"is_construction_worker":true,"id":"crew_06","node_name":"FenceWorker_06","label":"POST INSTALLER","skin_tint":"#69432F","height_scale":0.95,"width_scale":1.07,"build":"compact"},
	{"is_construction_worker":true,"id":"crew_07","node_name":"FenceWorker_07","label":"SAFETY MARSHAL","skin_tint":"#B9825F","height_scale":1.05,"width_scale":0.97,"build":"tall"},
	{"is_construction_worker":true,"id":"crew_08","node_name":"FenceWorker_08","label":"PANEL CARRIER","skin_tint":"#4B3026","height_scale":1.02,"width_scale":1.02,"build":"athletic"},
	{"is_construction_worker":true,"id":"crew_09","node_name":"FenceWorker_09","label":"SITE FINISHER","skin_tint":"#9B6545","height_scale":0.98,"width_scale":0.96,"build":"average"},
	{"is_construction_worker":true,"id":"crew_10","node_name":"FenceWorker_10","label":"ALIGNMENT TECH","skin_tint":"#76503B","height_scale":1.06,"width_scale":0.93,"build":"tall-slim"}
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
