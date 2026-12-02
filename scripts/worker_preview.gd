extends Node3D
const MODEL_PATH := "res://assets/characters/worker_rigged_test.glb"
const BONES := ["Pelvis","Spine_01","Spine_02","Neck","Head","L_Clavicle","L_UpperArm","L_Forearm","L_Hand","R_Clavicle","R_UpperArm","R_Forearm","R_Hand","L_UpperLeg","L_LowerLeg","L_Foot","R_UpperLeg","R_LowerLeg","R_Foot"]
var skeleton: Skeleton3D
var rest := {}
var motion := "Idle"
var elapsed := 0.0
var model_root: Node3D
var status_label: Label
var picker: OptionButton

func _ready() -> void:
	_build_world()
	_build_ui()
	_load_model()

func _process(delta: float) -> void:
	elapsed += delta
	if not is_instance_valid(skeleton): return
	for bone_name in BONES:
		var i := skeleton.find_bone(bone_name)
		if i < 0: continue
		var r := Vector3.ZERO
		match motion:
			"Walk":
				if bone_name == "L_UpperArm": r.x = sin(elapsed*5.5)*0.38
				elif bone_name == "R_UpperArm": r.x = -sin(elapsed*5.5)*0.38
				elif bone_name == "L_UpperLeg": r.x = -sin(elapsed*5.5)*0.48
				elif bone_name == "R_UpperLeg": r.x = sin(elapsed*5.5)*0.48
				elif bone_name == "L_LowerLeg": r.x = maxf(0.0,sin(elapsed*5.5+1.4))*0.55
				elif bone_name == "R_LowerLeg": r.x = maxf(0.0,-sin(elapsed*5.5+1.4))*0.55
			"Arm Raise":
				if bone_name in ["L_UpperArm","R_UpperArm"]: r.z = -1.05
			"Wave":
				if bone_name == "R_UpperArm": r.z = -1.15
				elif bone_name == "R_Forearm": r.x = sin(elapsed*5.0)*0.75
			_:
				if bone_name == "Spine_01": r.x = sin(elapsed*1.8)*0.025
		skeleton.set_bone_pose_rotation(i, rest.get(bone_name,Quaternion.IDENTITY)*Quaternion.from_euler(r))
	if is_instance_valid(model_root):
		model_root.position.y = 0.025*absf(sin(elapsed*11.0)) if motion == "Walk" else 0.0

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#111820")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#8C9BAA")
	e.ambient_light_energy = 0.65
	env.environment = e
	add_child(env)
	var cam := Camera3D.new()
	cam.position = Vector3(2.6,1.25,3.2)
	cam.look_at(Vector3(0,0.62,0))
	cam.current = true
	add_child(cam)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35,-25,0)
	light.light_energy = 1.25
	add_child(light)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-2,2,1)
	fill.light_energy = 0.8
	add_child(fill)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8,8)
	ground.mesh = plane
	ground.position.y = -0.02
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#29343A")
	ground.material_override = mat
	add_child(ground)

func _load_model() -> void:
	if not ResourceLoader.exists(MODEL_PATH):
		status_label.text = "Model missing: add worker_rigged_test.glb to assets/characters/"
		return
	var packed := load(MODEL_PATH) as PackedScene
	if packed == null:
		status_label.text = "GLB import failed."
		return
	model_root = packed.instantiate() as Node3D
	add_child(model_root)
	skeleton = _find_skeleton(model_root)
	if skeleton == null:
		status_label.text = "No Skeleton3D found in GLB."
		return
	for name in BONES:
		var i := skeleton.find_bone(name)
		if i >= 0: rest[name] = skeleton.get_bone_pose_rotation(i)
	status_label.text = "Rig loaded · %d bones" % skeleton.get_bone_count()

func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D: return n
	for child in n.get_children():
		var found := _find_skeleton(child)
		if found != null: return found
	return null

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.02
	panel.anchor_top = 0.03
	panel.anchor_right = 0.98
	panel.anchor_bottom = 0.25
	layer.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := Label.new()
	title.text = "WORKER RIG PREVIEW"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	status_label = Label.new()
	status_label.text = "Loading..."
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(status_label)
	picker = OptionButton.new()
	for item in ["Idle","Walk","Arm Raise","Wave"]: picker.add_item(item)
	picker.item_selected.connect(func(i: int): motion = picker.get_item_text(i); elapsed = 0.0)
	box.add_child(picker)
	var back := Button.new()
	back.text = "BACK TO LANDING PAGE"
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	box.add_child(back)
