extends SceneTree
const WORLD := "res://scenes/World.tscn"
const TEXTURES := [
	"res://Textures/Grass/Grass002_1K-JPG_Color.jpg",
	"res://Textures/Grass/Grass002_1K-JPG_NormalGL.jpg",
	"res://Textures/Grass/Grass002_1K-JPG_Roughness.jpg",
	"res://Textures/Grass/Grass002_1K-JPG_AmbientOcclusion.jpg"
]
const REMOVED := [
	"res://scenes/world_ground_rocky.tscn",
	"res://scenes/world_ground_asphalt.tscn",
	"res://scenes/world_ground_interlocked.tscn",
	"res://shaders/world_ground_rocky.gdshader",
	"res://shaders/world_ground_asphalt.gdshader",
	"res://shaders/world_ground_interlocked.gdshader",
	"res://scenes/grass_shrub.tscn",
	"res://scenes/grass_shrub_field.tscn",
	"res://assets/world/grass_shrub_mesh.obj",
	"res://materials/grass_shrub_gradient_material.tres",
	"res://assets/world/ground/asphalt/asphalt_albedo.svg",
	"res://assets/world/ground/asphalt/asphalt_normal.svg"
]
var _world: Node3D
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	for path in REMOVED:
		if FileAccess.file_exists(path):
			_fail("Legacy World ground resource still exists: "+path)
			return
	for path in TEXTURES:
		if not FileAccess.file_exists(path) or load(path) == null:
			_fail("AmbientCG texture missing or failed to import: "+path)
			return
	var packed := load(WORLD) as PackedScene
	if packed == null:
		_fail("World.tscn failed to load.")
		return
	_world = packed.instantiate() as Node3D
	if _world == null:
		_fail("World.tscn failed to instantiate.")
		return
	root.add_child(_world)
	await process_frame
	await process_frame
	var body := _world.get_node_or_null("WorldGround") as StaticBody3D
	var ground := _world.get_node_or_null("WorldGround/GrassGround") as MeshInstance3D
	if body == null or ground == null or body.get_child_count() != 2:
		_fail("World must contain exactly one ground mesh and its collision.")
		return
	var mat := ground.material_override as StandardMaterial3D
	if mat == null or mat.albedo_texture != load(TEXTURES[0]) or mat.normal_texture != load(TEXTURES[1]) or mat.roughness_texture != load(TEXTURES[2]) or mat.ao_texture != load(TEXTURES[3]):
		_fail("World's StandardMaterial3D is not wired to all four AmbientCG maps.")
		return
	if not mat.normal_enabled or not mat.ao_enabled or mat.metallic != 0.0:
		_fail("The grass PBR material settings are incorrect.")
		return
	for path in ["GrassShrubField","RockyGround","GroundFloor","AsphaltGround","InterlockedGround"]:
		if _world.get_node_or_null(path) != null:
			_fail("Removed World ground/vegetation node remains: "+path)
			return
	print("WORLD_RENDERING_OPTIMIZATION_SMOKE_TEST: PASS (one authored grass PlaneMesh, AmbientCG 1K PBR maps, no legacy surfaces or shrubs)")
	_finish(0)
func _fail(reason: String) -> void:
	push_error("WORLD_RENDERING_OPTIMIZATION_SMOKE_TEST: FAIL - "+reason)
	_finish(1)
func _finish(code: int) -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		_world = null
	await process_frame
	await process_frame
	RenderingServer.force_sync()
	quit(code)
