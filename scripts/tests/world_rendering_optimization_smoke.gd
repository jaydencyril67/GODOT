extends SceneTree

const WORLD_SCENE := "res://scenes/World.tscn"
const WORLD_WIDTH := 790.569415
const WORLD_DEPTH := 632.455532

var _world_under_test: Node3D


func _initialize() -> void:
	call_deferred("_run_smoke_test")


func _run_smoke_test() -> void:
	var packed := load(WORLD_SCENE) as PackedScene
	if packed == null:
		_fail("World scene could not be loaded.")
		return
	_world_under_test = packed.instantiate() as Node3D
	if _world_under_test == null:
		_fail("World scene did not instantiate as Node3D.")
		return
	root.add_child(_world_under_test)
	await process_frame
	await process_frame

	var rocky_ground := _world_under_test.get_node_or_null("RockyGround/GroundFloor") as MeshInstance3D
	var asphalt_ground := _world_under_test.get_node_or_null("RockyGround/AsphaltGround") as MeshInstance3D
	var interlocked_ground := _world_under_test.get_node_or_null("RockyGround/InterlockedGround") as MeshInstance3D
	if not _verify_authored_ground(rocky_ground, "res://scenes/world_ground_rocky.tscn", "rocky_green", 1, 1, false):
		return
	if not _verify_authored_ground(asphalt_ground, "res://scenes/world_ground_asphalt.tscn", "asphalt", 0, 0, true):
		return
	if not _verify_authored_ground(interlocked_ground, "res://scenes/world_ground_interlocked.tscn", "interlocked_pavers", 1, 1, false):
		return

	if rocky_ground.visible or asphalt_ground.visible or not interlocked_ground.visible:
		_fail("World must start with only its interlocking ground visible.")
		return

	var floor_collision := _world_under_test.get_node_or_null("RockyGround/FloorCollision") as CollisionShape3D
	if floor_collision == null or not (floor_collision.shape is BoxShape3D):
		_fail("World's scene-authored floor collision must remain present.")
		return
	var floor_box := floor_collision.shape as BoxShape3D
	if floor_box.size != Vector3(WORLD_WIDTH, 0.5, WORLD_DEPTH):
		_fail("World floor collision no longer matches the ground dimensions.")
		return

	var grass_field := _world_under_test.get_node_or_null("GrassShrubField") as Node3D
	if grass_field == null or grass_field.scene_file_path != "res://scenes/grass_shrub_field.tscn" or grass_field.get_script() != null:
		_fail("World grass must remain an authored grass_shrub_field.tscn instance.")
		return

	var ground_button := _world_under_test.get_node_or_null("WorldControlsLayer/WorldControls/GroundTypeButton") as Button
	if ground_button == null or ground_button.text != "GROUND: INTERLOCK":
		_fail("World ground selector must retain interlock as its default option.")
		return
	if ground_button.action_mode != BaseButton.ACTION_MODE_BUTTON_PRESS:
		_fail("World ground selector must respond immediately to a mobile touch press.")
		return
	var ground_toggle_callable := Callable(_world_under_test, "_toggle_ground_type")
	if not ground_button.button_down.is_connected(ground_toggle_callable):
		_fail("World ground selector is not connected to its direct button-down signal.")
		return
	var button_center := ground_button.get_global_rect().get_center()
	if not bool(_world_under_test.call("_is_world_control_at_position", button_center)):
		_fail("World ground selector must be excluded from camera-look input.")
		return
	var button_touch := InputEventScreenTouch.new()
	button_touch.position = button_center
	button_touch.pressed = true
	_world_under_test.call("_input", button_touch)
	if int(_world_under_test.get("look_touch_index")) != -1:
		_fail("Touching the ground selector must not start a camera-look gesture.")
		return

	var original_mesh_ids := [
		rocky_ground.mesh.get_instance_id(),
		asphalt_ground.mesh.get_instance_id(),
		interlocked_ground.mesh.get_instance_id()
	]
	ground_button.emit_signal("button_down")
	if not rocky_ground.visible or asphalt_ground.visible or interlocked_ground.visible or ground_button.text != "GROUND: ROCKY":
		_fail("Ground selector did not switch interlock -> rocky.")
		return
	ground_button.emit_signal("button_down")
	if rocky_ground.visible or not asphalt_ground.visible or interlocked_ground.visible or ground_button.text != "GROUND: ASPHALT":
		_fail("Ground selector did not switch rocky -> asphalt.")
		return
	ground_button.emit_signal("button_down")
	if rocky_ground.visible or asphalt_ground.visible or not interlocked_ground.visible or ground_button.text != "GROUND: INTERLOCK":
		_fail("Ground selector did not switch asphalt -> interlock.")
		return

	var current_mesh_ids := [
		rocky_ground.mesh.get_instance_id(),
		asphalt_ground.mesh.get_instance_id(),
		interlocked_ground.mesh.get_instance_id()
	]
	if current_mesh_ids != original_mesh_ids:
		_fail("Changing ground options replaced a pre-authored mesh resource.")
		return

	# Simulate a build whose World parent scene omitted its asphalt child.
	# The World script must restore the exact authored ground TSCN and keep its selector functional.
	asphalt_ground.queue_free()
	await process_frame
	_world_under_test.call("_ensure_ground_references")
	var restored_asphalt := _world_under_test.get_node_or_null("RockyGround/AsphaltGround") as MeshInstance3D
	if restored_asphalt == null or restored_asphalt.scene_file_path != "res://scenes/world_ground_asphalt.tscn":
		_fail("A missing AsphaltGround node must be restored from its authored TSCN scene.")
		return
	ground_button.emit_signal("button_down")
	ground_button.emit_signal("button_down")
	if not restored_asphalt.visible or ground_button.text != "GROUND: ASPHALT":
		_fail("The restored authored asphalt ground must become visible when selected.")
		return

	print("WORLD_RENDERING_OPTIMIZATION_SMOKE_TEST: PASS (static TSCN grounds; asphalt uses two mipmapped PBR textures; missing asphalt scene instance recovers from authored TSCN; no runtime mesh generation)")
	call_deferred("_cleanup_and_exit", 0)


func _verify_authored_ground(
	ground: MeshInstance3D,
	expected_scene_path: String,
	expected_surface_type: String,
	expected_subdivide_width: int,
	expected_subdivide_depth: int,
	expected_uses_texture: bool
) -> bool:
	if ground == null:
		_fail("A World ground scene instance is missing: " + expected_surface_type)
		return false
	if ground.scene_file_path != expected_scene_path:
		_fail("Ground is not an instance of its dedicated authored scene: " + expected_scene_path)
		return false
	if ground.get_script() != null:
		_fail("Ground scene has a runtime generator script attached: " + expected_surface_type)
		return false
	if ground.get_child_count() != 0:
		_fail("Ground scene unexpectedly creates child nodes: " + expected_surface_type)
		return false
	if not (ground.mesh is PlaneMesh):
		_fail("Ground must use a PlaneMesh resource authored in its TSCN: " + expected_surface_type)
		return false

	var plane := ground.mesh as PlaneMesh
	if plane.size != Vector2(WORLD_WIDTH, WORLD_DEPTH):
		_fail("Ground PlaneMesh dimensions changed: " + expected_surface_type)
		return false
	if plane.subdivide_width != expected_subdivide_width or plane.subdivide_depth != expected_subdivide_depth:
		_fail("Ground PlaneMesh subdivisions changed: " + expected_surface_type)
		return false

	var material := ground.material_override as ShaderMaterial
	if material == null or material.shader == null:
		_fail("Ground must use its scene-authored ShaderMaterial: " + expected_surface_type)
		return false
	var shader_code := material.shader.code
	var shader_uses_textures := shader_code.contains("sampler2D") and shader_code.contains("texture(")
	if shader_uses_textures != expected_uses_texture:
		_fail("Ground texture usage does not match its authored material: " + expected_surface_type)
		return false
	if expected_uses_texture:
		var albedo_texture := material.get_shader_parameter("asphalt_albedo_texture") as Texture2D
		var normal_texture := material.get_shader_parameter("asphalt_normal_texture") as Texture2D
		if albedo_texture == null or normal_texture == null:
			_fail("Asphalt must have both scene-assigned albedo and normal textures.")
			return false
		if albedo_texture.get_width() != 512 or albedo_texture.get_height() != 512 or normal_texture.get_width() != 512 or normal_texture.get_height() != 512:
			_fail("Asphalt PBR textures must both import at 512 x 512.")
			return false
	if str(ground.get_meta("ground_surface_type", "")) != expected_surface_type:
		_fail("Ground scene metadata does not identify the surface: " + expected_surface_type)
		return false
	var expected_strategy := "authored_tscn_plane_mipmapped_texture_shader_no_runtime_mesh_generation" if expected_uses_texture else "authored_tscn_plane_shader_colour_no_runtime_mesh_generation"
	if str(ground.get_meta("ground_render_strategy", "")) != expected_strategy:
		_fail("Ground scene must declare its authored render strategy: " + expected_surface_type)
		return false
	if bool(ground.get_meta("ground_uses_texture", not expected_uses_texture)) != expected_uses_texture:
		_fail("Ground scene texture metadata does not match its material: " + expected_surface_type)
		return false
	if bool(ground.get_meta("ground_runtime_mesh_generation", true)):
		_fail("Ground scenes must not generate geometry at runtime: " + expected_surface_type)
		return false
	if ground.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		_fail("World ground must not cast expensive terrain shadows: " + expected_surface_type)
		return false
	return true


func _fail(reason: String) -> void:
	push_error("WORLD_RENDERING_OPTIMIZATION_SMOKE_TEST: FAIL - " + reason)
	call_deferred("_cleanup_and_exit", 1)


func _cleanup_and_exit(exit_code: int) -> void:
	if is_instance_valid(_world_under_test):
		_world_under_test.queue_free()
		_world_under_test = null
	await process_frame
	await process_frame
	quit(exit_code)
