extends SceneTree

const WORLD_SCENE := "res://scenes/World.tscn"
const GRASS_NODE_NAMES := ["GrassClumpLeft", "GrassClumpRight"]
const EXPECTED_BLADE_COUNT := 24


func _initialize() -> void:
	call_deferred("_run_smoke_test")


func _run_smoke_test() -> void:
	var packed := load(WORLD_SCENE) as PackedScene
	if packed == null:
		_fail("World scene could not be loaded.")
		return

	var world := packed.instantiate()
	if world == null:
		_fail("World scene could not be instantiated.")
		return

	root.add_child(world)
	await process_frame

	if world.get_node_or_null("SingleTree") != null:
		_fail("The old tree is still present in the World scene.")
		return

	for clump_name in GRASS_NODE_NAMES:
		var clump := world.get_node_or_null(NodePath(clump_name)) as Node3D
		if clump == null:
			_fail("Missing spawn grass clump: " + clump_name)
			return
		if clump.position.z >= 0.0 or clump.position.length() > 3.5:
			_fail("Grass clump is not positioned in front of the spawn point: " + clump_name)
			return

		var blades := clump.get_children()
		if blades.size() != EXPECTED_BLADE_COUNT:
			_fail("%s has %d blades; expected %d." % [clump_name, blades.size(), EXPECTED_BLADE_COUNT])
			return

		for blade in blades:
			if not blade is MeshInstance3D:
				_fail("%s contains a non-mesh blade." % clump_name)
				return
			var mesh_instance := blade as MeshInstance3D
			if mesh_instance.mesh == null or mesh_instance.mesh.get_surface_count() < 1:
				_fail("%s has a blade with no renderable mesh." % clump_name)
				return
			if not mesh_instance.visible:
				_fail("%s contains an invisible blade." % clump_name)
				return
			var material := mesh_instance.material_override as StandardMaterial3D
			if material == null or material.albedo_color != Color(1, 1, 1, 1):
				_fail("%s contains a blade that is not plain white geometry." % clump_name)
				return

	print("WORLD_GRASS_SPAWN_SMOKE_TEST: PASS")
	quit(0)


func _fail(reason: String) -> void:
	push_error("WORLD_GRASS_SPAWN_SMOKE_TEST: FAIL - " + reason)
	quit(1)
