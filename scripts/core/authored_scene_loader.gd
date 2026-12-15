extends RefCounted
## Loads authored scene resources without retaining the scene or its dependencies.
## Use this for fixed TSCN assets; genuinely generated worlds use their own
## explicit snapshot pipeline instead.

static func instantiate_scene(scene_path: String, scene_label: String = "Authored scene") -> Node:
	if scene_path.is_empty():
		push_error("[AuthoredSceneLoader] %s has an empty scene path." % scene_label)
		return null
	var packed_scene := ResourceLoader.load(
		scene_path,
		"PackedScene",
		ResourceLoader.CACHE_MODE_IGNORE_DEEP
	) as PackedScene
	if packed_scene == null:
		push_error("[AuthoredSceneLoader] Could not load %s from %s." % [scene_label, scene_path])
		return null
	var instance := packed_scene.instantiate()
	if not is_instance_valid(instance):
		push_error("[AuthoredSceneLoader] Could not instantiate %s from %s." % [scene_label, scene_path])
		return null
	return instance
