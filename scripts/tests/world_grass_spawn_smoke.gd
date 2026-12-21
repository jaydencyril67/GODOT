extends SceneTree
const WORLD := "res://scenes/World.tscn"
const SIDE := 707.1067811865476
const WIDTH := SIDE
const DEPTH := SIDE
const EXPECTED_AREA_SQUARE_METRES := 500000.0
const COLOR := "res://Textures/Grass/Grass002_1K-JPG_Color.jpg"
const NORMAL := "res://Textures/Grass/Grass002_1K-JPG_NormalGL.jpg"
const ROUGHNESS := "res://Textures/Grass/Grass002_1K-JPG_Roughness.jpg"
const AO := "res://Textures/Grass/Grass002_1K-JPG_AmbientOcclusion.jpg"
var _world: Node3D
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var packed := load(WORLD) as PackedScene
	if packed == null:
		_fail("World.tscn did not load.")
		return
	_world = packed.instantiate() as Node3D
	if _world == null:
		_fail("World.tscn did not instantiate.")
		return
	root.add_child(_world)
	await process_frame
	await process_frame
	var body := _world.get_node_or_null("WorldGround") as StaticBody3D
	var ground := _world.get_node_or_null("WorldGround/GrassGround") as MeshInstance3D
	if body == null or ground == null or not (ground.mesh is PlaneMesh):
		_fail("The single authored grass PlaneMesh is missing.")
		return
	var plane := ground.mesh as PlaneMesh
	if plane.size != Vector2(WIDTH, DEPTH):
		_fail("The grass ground no longer covers the complete World.")
		return
	var material := ground.material_override as StandardMaterial3D
	if material == null or material.albedo_texture != load(COLOR):
		_fail("The AmbientCG color map is not on the World ground.")
		return
	if not material.normal_enabled or material.normal_texture != load(NORMAL):
		_fail("The AmbientCG NormalGL map is missing.")
		return
	if material.roughness_texture != load(ROUGHNESS) or not material.ao_enabled or material.ao_texture != load(AO):
		_fail("The AmbientCG roughness or AO map is missing.")
		return
	if material.uv1_scale.x < 200.0 or material.uv1_scale.y < 200.0 or not is_equal_approx(material.uv1_scale.x, material.uv1_scale.y):
		_fail("The grass texture is not tiled evenly across the square World.")
		return
	var collision := body.get_node_or_null("FloorCollision") as CollisionShape3D
	if collision == null or not (collision.shape is BoxShape3D) or (collision.shape as BoxShape3D).size != Vector3(WIDTH,0.5,DEPTH):
		_fail("The floor collision was not preserved.")
		return
	var world_dimensions: Vector2 = _world.get_meta("world_dimensions_metres", Vector2.ZERO)
	var world_area_square_metres := float(_world.get_meta("world_area_square_metres", 0.0))
	var world_area_hectares := float(_world.get_meta("world_area_hectares", 0.0))
	if world_dimensions != Vector2(SIDE, SIDE) or not is_equal_approx(world_area_square_metres, EXPECTED_AREA_SQUARE_METRES) or not is_equal_approx(world_area_hectares, 50.0):
		_fail("The World dimensions or area metadata do not describe a 50-hectare square.")
		return
	if body.get_child_count() != 2 or _world.get_node_or_null("GrassShrubField") != null:
		_fail("WorldGround must contain only the textured surface and collision, with no shrubs.")
		return
	for old_node in ["RockyGround","GroundTypeButton","GroundDebugPanel"]:
		if _world.get_node_or_null(old_node) != null:
			_fail("Legacy ground node remains: "+old_node)
			return
	print("WORLD_GRASS_SPAWN_SMOKE_TEST: PASS (707.106781 m square, 50 hectares, matching floor collision, even grass tiling, all four PBR maps loaded)")
	_finish(0)
func _fail(reason: String) -> void:
	push_error("WORLD_GRASS_SPAWN_SMOKE_TEST: FAIL - "+reason)
	_finish(1)
func _finish(code: int) -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		_world = null
	await process_frame
	await process_frame
	RenderingServer.force_sync()
	quit(code)
