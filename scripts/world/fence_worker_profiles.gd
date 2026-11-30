extends RefCounted
class_name FenceWorkerProfiles
## Fifteen distinct construction-worker appearance and PPE presets.
## Geometry remains shared; each worker has an independent rig and material set.

const CREW_PROFILES := [
	{"id":"crew_01","node_name":"FenceWorker_01","label":"SITE SUPERVISOR","skin_tint":"#583927","hair_tint":"#17110E","height_scale":1.02,"width_scale":0.98,"uniform_color":"#D96C1F","trouser_color":"#202B35","helmet_color":"#E6B83E","morphs":{"weight_min":0.70,"muscle_min":0.22,"face_jaw_width_incr":0.24,"face_nose_width_incr":0.12,"face_chin_incr":0.12}},
	{"id":"crew_02","node_name":"FenceWorker_02","label":"DEMOLITION HAND","skin_tint":"#77482F","hair_tint":"#21170F","height_scale":1.00,"width_scale":1.04,"uniform_color":"#E5A51F","trouser_color":"#26323B","helmet_color":"#F0D04B","morphs":{"muscle_max":0.82,"weight_min":0.12,"face_cheekbones_incr":0.22,"face_jaw_width_incr":0.16}},
	{"id":"crew_03","node_name":"FenceWorker_03","label":"MATERIAL HANDLER","skin_tint":"#A66F4D","hair_tint":"#3A2419","height_scale":1.04,"width_scale":0.94,"uniform_color":"#D97725","trouser_color":"#303A43","helmet_color":"#E7E9E4","morphs":{"weight_max":0.38,"muscle_min":0.18,"face_nose_width_incr":0.22,"face_lips_incr":0.12}},
	{"id":"crew_04","node_name":"FenceWorker_04","label":"FENCE TECHNICIAN","skin_tint":"#3F2922","hair_tint":"#171312","height_scale":0.97,"width_scale":0.91,"uniform_color":"#C96A22","trouser_color":"#1C2831","helmet_color":"#E7B83D","morphs":{"weight_min":0.52,"muscle_min":0.40,"face_forehead_incr":0.18,"face_eye_spacing_incr":0.12}},
	{"id":"crew_05","node_name":"FenceWorker_05","label":"GROUND CREW","skin_tint":"#8D5A3B","hair_tint":"#302018","height_scale":1.01,"width_scale":1.08,"uniform_color":"#D8A51F","trouser_color":"#27313B","helmet_color":"#FFFFFF","morphs":{"weight_max":0.32,"muscle_max":0.62,"face_chin_incr":0.18,"face_cheekbones_incr":0.18}},
	{"id":"crew_06","node_name":"FenceWorker_06","label":"POST INSTALLER","skin_tint":"#69432F","hair_tint":"#211710","height_scale":0.95,"width_scale":1.07,"uniform_color":"#D87526","trouser_color":"#222D37","helmet_color":"#F0C847","morphs":{"weight_max":0.58,"muscle_min":0.26,"face_nose_length_incr":0.16,"face_mouth_width_decr":0.15}},
	{"id":"crew_07","node_name":"FenceWorker_07","label":"SAFETY MARSHAL","skin_tint":"#B9825F","hair_tint":"#463024","height_scale":1.05,"width_scale":0.97,"uniform_color":"#D9A11C","trouser_color":"#2B343B","helmet_color":"#E7E9E4","morphs":{"weight_min":0.22,"muscle_min":0.18,"face_jaw_width_decr":0.20,"face_nose_width_decr":0.16}},
	{"id":"crew_08","node_name":"FenceWorker_08","label":"PANEL CARRIER","skin_tint":"#4B3026","hair_tint":"#151210","height_scale":1.02,"width_scale":1.02,"uniform_color":"#D9691E","trouser_color":"#1F2B35","helmet_color":"#E6B83E","morphs":{"muscle_max":0.90,"weight_min":0.08,"face_jaw_width_incr":0.20,"face_chin_incr":0.14}},
	{"id":"crew_09","node_name":"FenceWorker_09","label":"SITE FINISHER","skin_tint":"#9B6545","hair_tint":"#292019","height_scale":0.98,"width_scale":0.96,"uniform_color":"#D5A21F","trouser_color":"#313A41","helmet_color":"#FFFFFF","morphs":{"weight_max":0.45,"muscle_min":0.12,"face_nose_width_incr":0.12,"face_lips_incr":0.16}},
	{"id":"crew_10","node_name":"FenceWorker_10","label":"ALIGNMENT TECH","skin_tint":"#76503B","hair_tint":"#1D1713","height_scale":1.06,"width_scale":0.93,"uniform_color":"#D76F24","trouser_color":"#202B35","helmet_color":"#F0C847","morphs":{"weight_min":0.62,"muscle_min":0.28,"face_forehead_incr":0.12,"face_eye_spacing_decr":0.10,"face_chin_incr":0.10}},
	{"id":"crew_11","node_name":"FenceWorker_11","label":"DEMOLITION HAND","skin_tint":"#5D3829","hair_tint":"#211710","height_scale":0.99,"width_scale":1.10,"uniform_color":"#DEA01E","trouser_color":"#252F39","helmet_color":"#E7B83D","morphs":{"weight_max":0.42,"muscle_max":0.52,"face_cheekbones_incr":0.20,"face_mouth_width_incr":0.12}},
	{"id":"crew_12","node_name":"FenceWorker_12","label":"MATERIAL HANDLER","skin_tint":"#C08A68","hair_tint":"#4A3427","height_scale":1.03,"width_scale":0.99,"uniform_color":"#D87526","trouser_color":"#303B43","helmet_color":"#FFFFFF","morphs":{"weight_max":0.66,"muscle_min":0.14,"face_nose_length_incr":0.14,"face_jaw_width_decr":0.10}},
	{"id":"crew_13","node_name":"FenceWorker_13","label":"FENCE TECHNICIAN","skin_tint":"#3B2721","hair_tint":"#171312","height_scale":0.96,"width_scale":0.94,"uniform_color":"#D4A01D","trouser_color":"#202B35","helmet_color":"#E6B83E","morphs":{"weight_min":0.48,"muscle_min":0.48,"face_jaw_width_incr":0.12,"face_nose_width_decr":0.12}},
	{"id":"crew_14","node_name":"FenceWorker_14","label":"GROUND CREW","skin_tint":"#9A6748","hair_tint":"#302018","height_scale":1.00,"width_scale":1.05,"uniform_color":"#D96B20","trouser_color":"#26323B","helmet_color":"#E7E9E4","morphs":{"weight_max":0.30,"muscle_max":0.76,"face_cheekbones_incr":0.16,"face_lips_incr":0.10}},
	{"id":"crew_15","node_name":"FenceWorker_15","label":"FINAL INSPECTOR","skin_tint":"#855239","hair_tint":"#1D1612","height_scale":1.04,"width_scale":0.96,"uniform_color":"#D5A01F","trouser_color":"#222D37","helmet_color":"#F0C847","morphs":{"weight_min":0.32,"muscle_max":0.38,"face_jaw_width_decr":0.14,"face_nose_width_incr":0.16,"face_forehead_incr":0.12}}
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
