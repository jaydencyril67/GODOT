extends Node3D
## Procedural, textureless Standard swing-gate leaf.
## The root origin is the hinge pivot. The gate is deliberately built without support posts.
const GATE_WIDTH := 5.60
const GATE_HEIGHT := 2.45
const PICKET_COUNT := 36
const PICKET_FIRST_X := 0.34
const PICKET_LAST_X := 5.26

var _frame_material: StandardMaterial3D
var _face_material: StandardMaterial3D
var _highlight_material: StandardMaterial3D
var _recess_material: StandardMaterial3D
var _fastener_material: StandardMaterial3D
var _geometry_component_count := 0
var _batch_count := 0
var _beveled_box_mesh_cache: Dictionary = {}
var _cylinder_mesh_cache: Dictionary = {}

signal geometry_ready

func _ready() -> void:
	name = "Standard_Gate_Leaf"
	set_meta("gate_tier", "standard")
	set_meta("gate_leaf_only", true)
	set_meta("gate_has_support_posts", false)
	set_meta("gate_swing_leaf", true)
	set_meta("gate_swing_axis_local", Vector3.ZERO)
	set_meta("gate_geometry_only", true)
	set_meta("gate_textures_used", false)
	set_meta("gate_texture_count", 0)
	set_meta("gate_geometry_beveled_edges", true)
	set_meta("gate_geometry_detail_tier", "maximum_structural_gold_black")
	set_meta("gate_surface_material_style", "layered_gold_black_multi_gradient_finish")
	set_meta("gate_material_style", "layered_gold_black_multi_gradient_finish")
	set_meta("gate_leaf_width_metres", GATE_WIDTH)
	set_meta("gate_leaf_height_metres", GATE_HEIGHT)
	set_meta("gate_front_face_toward_camera", true)
	set_meta("gate_ready", false)
	set_meta("gate_build_mode", "frame_budgeted_geometry_batches")
	var stages := [
		{"name": "materials", "call": Callable(self, "_create_gate_materials")},
		{"name": "main_frame", "call": Callable(self, "_build_main_frame")},
		{"name": "centre_tie_rail", "call": Callable(self, "_build_centre_tie_rail")},
		{"name": "rail_joint_hardware", "call": Callable(self, "_build_rail_joint_hardware")},
		{"name": "pickets_and_sleeves", "call": Callable(self, "_build_pickets_and_sleeves")},
		{"name": "ornamental_diamond_lattice", "call": Callable(self, "_build_ornamental_diamond_lattice")},
		{"name": "rear_brace", "call": Callable(self, "_build_rear_brace")},
		{"name": "secondary_rear_brace", "call": Callable(self, "_build_secondary_rear_x_brace")},
		{"name": "hinges", "call": Callable(self, "_build_hinges")},
		{"name": "latch_hardware", "call": Callable(self, "_build_latch_hardware")},
		{"name": "corner_and_surface_details", "call": Callable(self, "_build_corner_and_surface_details")},
		{"name": "picket_joint_hardware", "call": Callable(self, "_build_picket_joint_hardware")},
		{"name": "frame_saddle_plates", "call": Callable(self, "_build_frame_saddle_plates")},
		{"name": "hinge_reinforcement", "call": Callable(self, "_build_hinge_reinforcement")},
		{"name": "diagonal_brace_joinery", "call": Callable(self, "_build_diagonal_brace_joinery")},
		{"name": "latch_guard", "call": Callable(self, "_build_latch_guard_geometry")},
		{"name": "collision", "call": Callable(self, "_build_collision")}
	]
	var completed_stages := 0
	for stage in stages:
		(stage["call"] as Callable).call()
		completed_stages += 1
		set_meta("gate_build_stage", str(stage["name"]))
		set_meta("gate_build_stages_completed", completed_stages)
		set_meta("gate_build_stage_count", stages.size())
		# Give rendering, input and physics a frame between geometry groups.
		await get_tree().process_frame
	set_meta("gate_geometry_component_count", _geometry_component_count)
	set_meta("gate_geometry_batch_count", _batch_count)
	set_meta("gate_structural_detail_level", "maximum_untextured_fabrication")
	set_meta("gate_cross_rail_count", 3)
	set_meta("gate_rear_x_brace_count", 2)
	set_meta("gate_picket_joint_count", PICKET_COUNT * 3)
	set_meta("gate_picket_fastener_count", PICKET_COUNT * 3 * 2)
	set_meta("gate_picket_count", PICKET_COUNT)
	set_meta("gate_ornamental_diamond_count", 17)
	set_meta("gate_ornamental_lattice_edge_count", 68)
	set_meta("gate_ornamental_design", "dual_field_gold_diamond_grille")
	set_meta("gate_ready", true)
	geometry_ready.emit()

func _create_gate_materials() -> void:
	# A layered architectural finish: blackened steel carries the structure,
	# while multiple gold alloys distinguish faces, edges and hardware.
	_frame_material = _gate_material("#17191C", 0.72, 0.48)
	_face_material = _gate_material("#B8872F", 0.62, 0.68)
	_highlight_material = _gate_material("#E7C36B", 0.42, 0.78)
	_recess_material = _gate_material("#090B0E", 0.82, 0.38)
	_fastener_material = _gate_material("#D5A94F", 0.34, 0.82)

func _gate_material(hex_colour: String, roughness_value: float, metallic_value: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex_colour)
	material.roughness = roughness_value
	material.metallic = metallic_value
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	return material

func _build_main_frame() -> void:
	# Thick square-section perimeter stiles and rails.
	_add_box("Gate_Hinge_Side_Stile", Vector3(0.22, GATE_HEIGHT, 0.18), Vector3(0.12, GATE_HEIGHT * 0.5, 0.0), _frame_material)
	_add_box("Gate_Latch_Side_Stile", Vector3(0.22, GATE_HEIGHT, 0.18), Vector3(GATE_WIDTH - 0.12, GATE_HEIGHT * 0.5, 0.0), _frame_material)
	_add_box("Gate_Top_Perimeter_Rail", Vector3(GATE_WIDTH, 0.19, 0.18), Vector3(GATE_WIDTH * 0.5, GATE_HEIGHT - 0.095, 0.0), _frame_material)
	_add_box("Gate_Bottom_Perimeter_Rail", Vector3(GATE_WIDTH, 0.20, 0.18), Vector3(GATE_WIDTH * 0.5, 0.10, 0.0), _frame_material)

	# Two structural cross-rails divide and brace the open picket field.
	_add_box("Gate_Upper_Cross_Rail", Vector3(GATE_WIDTH - 0.42, 0.105, 0.135), Vector3(GATE_WIDTH * 0.5, 1.36, 0.0), _frame_material)
	_add_box("Gate_Lower_Cross_Rail", Vector3(GATE_WIDTH - 0.42, 0.105, 0.135), Vector3(GATE_WIDTH * 0.5, 0.65, 0.0), _frame_material)

	# Raised face beads create stepped edges without applying a finished material.
	for x_side in [0.12, GATE_WIDTH - 0.12]:
		for x_offset in [-0.069, 0.069]:
			_add_box("Gate_Stile_Front_Bead", Vector3(0.022, 2.22, 0.025), Vector3(x_side + x_offset, 1.225, 0.102), _highlight_material)
		_add_box("Gate_Stile_Back_Bead", Vector3(0.018, 2.18, 0.020), Vector3(x_side, 1.225, -0.102), _recess_material)

	_add_box("Gate_Top_Face_Inlay", Vector3(5.25, 0.025, 0.024), Vector3(2.80, 2.315, 0.104), _highlight_material)
	_add_box("Gate_Bottom_Face_Inlay", Vector3(5.23, 0.022, 0.024), Vector3(2.80, 0.135, 0.104), _highlight_material)
	_add_box("Gate_Upper_Rail_Face_Inlay", Vector3(5.12, 0.018, 0.020), Vector3(2.80, 1.385, 0.079), _highlight_material)
	_add_box("Gate_Lower_Rail_Face_Inlay", Vector3(5.12, 0.018, 0.020), Vector3(2.80, 0.675, 0.079), _highlight_material)

	# Fine round-over beads along the front-facing frame edges soften the square-tube silhouette.
	for x_edge in [0.025, 0.215, GATE_WIDTH - 0.215, GATE_WIDTH - 0.025]:
		_add_cylinder_y("Gate_Front_Stile_Rounded_Edge_Bead", 0.014, 2.16, Vector3(x_edge, 1.225, 0.086), _highlight_material)
	for y_edge in [0.025, 0.175, 2.28, 2.43]:
		_add_cylinder_x("Gate_Front_Perimeter_Rounded_Edge_Bead", 0.013, 5.28, Vector3(2.80, y_edge, 0.086), _highlight_material)
	for y_edge in [0.595, 0.705, 1.305, 1.415]:
		_add_cylinder_x("Gate_Front_Cross_Rail_Rounded_Edge_Bead", 0.010, 5.08, Vector3(2.80, y_edge, 0.067), _highlight_material)

	# Narrow stepped end caps and corner plates make the frame read as fabricated steelwork.
	for x_side in [0.12, GATE_WIDTH - 0.12]:
		_add_box("Gate_Top_Stile_Cap", Vector3(0.25, 0.045, 0.205), Vector3(x_side, 2.425, 0.0), _highlight_material)
		_add_box("Gate_Bottom_Stile_Foot", Vector3(0.25, 0.055, 0.205), Vector3(x_side, 0.028, 0.0), _recess_material)
		for y_pos in [0.31, 2.13]:
			_add_box("Gate_Corner_Gusset_Plate", Vector3(0.25, 0.19, 0.025), Vector3(x_side, y_pos, 0.105), _face_material)


func _build_centre_tie_rail() -> void:
	# A third boxed tie rail turns the picket field into a three-point captured
	# assembly. The recessed web and folded lips are separate raised geometry.
	_add_box("Gate_Centre_Tie_Rail_Core", Vector3(GATE_WIDTH - 0.42, 0.145, 0.17), Vector3(GATE_WIDTH * 0.5, 1.005, 0.0), _frame_material)
	for face_sign in [-1.0, 1.0]:
		var face_z: float = float(face_sign) * 0.096
		_add_box("Gate_Centre_Tie_Rail_Recessed_Face_Web", Vector3(4.88, 0.040, 0.018), Vector3(2.80, 1.005, face_z), _recess_material)
		for y_offset in [-0.064, 0.064]:
			_add_box("Gate_Centre_Tie_Rail_Folded_Face_Lip", Vector3(5.02, 0.018, 0.020), Vector3(2.80, 1.005 + y_offset, float(face_sign) * 0.097), _highlight_material)
		_add_box("Gate_Centre_Tie_Rail_End_Face_Gusset", Vector3(0.18, 0.24, 0.028), Vector3(0.255, 1.005, float(face_sign) * 0.105), _face_material)
		_add_box("Gate_Centre_Tie_Rail_End_Face_Gusset", Vector3(0.18, 0.24, 0.028), Vector3(GATE_WIDTH - 0.255, 1.005, float(face_sign) * 0.105), _face_material)

func _build_rail_joint_hardware() -> void:
	# Layered end plates physically reinforce each cross-rail-to-stile connection.
	for x_side in [0.255, GATE_WIDTH - 0.255]:
		for y_pos in [0.65, 1.005, 1.36]:
			for face_sign in [-1.0, 1.0]:
				var face_z: float = float(face_sign) * 0.092
				_add_box("Gate_Cross_Rail_End_Bridge_Plate", Vector3(0.10, 0.22, 0.032), Vector3(x_side, y_pos, face_z), _face_material)
				_add_box("Gate_Cross_Rail_End_Plate_Recess", Vector3(0.052, 0.13, 0.014), Vector3(x_side, y_pos, face_sign * 0.115), _recess_material)
				for bolt_x in [-0.026, 0.026]:
					for bolt_y in [-0.071, 0.071]:
						_add_cylinder_z("Gate_Cross_Rail_End_Plate_Bolt", 0.014, 0.020, Vector3(x_side + bolt_x, y_pos + bolt_y, face_sign * 0.132), _fastener_material)

	# A narrow formed rib follows each visible cross-rail edge and gives the steel section depth.
	for face_sign in [-1.0, 1.0]:
		var face_z: float = float(face_sign) * 0.078
		for y_pos in [0.595, 0.705, 1.305, 1.415]:
			_add_box("Gate_Cross_Rail_Folded_Lip", Vector3(4.96, 0.018, 0.018), Vector3(2.80, y_pos, face_z), _highlight_material)


func _build_pickets_and_sleeves() -> void:
	var spacing := (PICKET_LAST_X - PICKET_FIRST_X) / float(PICKET_COUNT - 1)
	var picket_mesh := CylinderMesh.new()
	picket_mesh.top_radius = 0.027
	picket_mesh.bottom_radius = 0.027
	picket_mesh.height = 1.91
	picket_mesh.radial_segments = 16
	picket_mesh.rings = 1
	picket_mesh.material = _face_material

	var sleeve_mesh := CylinderMesh.new()
	sleeve_mesh.top_radius = 0.039
	sleeve_mesh.bottom_radius = 0.039
	sleeve_mesh.height = 0.052
	sleeve_mesh.radial_segments = 12
	sleeve_mesh.rings = 1
	sleeve_mesh.material = _recess_material

	var collar_mesh := TorusMesh.new()
	collar_mesh.inner_radius = 0.038
	collar_mesh.outer_radius = 0.049
	collar_mesh.rings = 6
	collar_mesh.ring_segments = 16
	collar_mesh.material = _highlight_material

	var cap_mesh := SphereMesh.new()
	cap_mesh.radius = 0.5
	cap_mesh.height = 1.0
	cap_mesh.radial_segments = 16
	cap_mesh.rings = 8
	cap_mesh.material = _highlight_material

	var picket_transforms: Array[Transform3D] = []
	var sleeve_transforms: Array[Transform3D] = []
	var collar_transforms: Array[Transform3D] = []
	var cap_transforms: Array[Transform3D] = []
	for index in range(PICKET_COUNT):
		var x_pos := PICKET_FIRST_X + spacing * float(index)
		picket_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x_pos, 1.25, 0.0)))
		for y_pos in [0.65, 1.005, 1.36]:
			sleeve_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x_pos, y_pos, 0.0)))
			collar_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x_pos, y_pos, 0.0)))
		cap_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.072, 0.046, 0.072)), Vector3(x_pos, 2.225, 0.0)))
		cap_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.065, 0.035, 0.065)), Vector3(x_pos, 0.285, 0.0)))

	_add_multimesh_batch("Gate_Vertical_Round_Pickets_Batch", picket_mesh, picket_transforms)
	_add_multimesh_batch("Gate_Picket_Cross_Rail_Sleeves_Batch", sleeve_mesh, sleeve_transforms)
	_add_multimesh_batch("Gate_Picket_Collar_Beads_Batch", collar_mesh, collar_transforms)
	_add_multimesh_batch("Gate_Flat_Round_Picket_Caps_Batch", cap_mesh, cap_transforms)


func _build_ornamental_diamond_lattice() -> void:
	# A new authored grille detail sits in front of the existing pickets.
	# It is one MultiMesh per leaf, not dozens of independent draw calls.
	var lattice_mesh := BoxMesh.new()
	lattice_mesh.size = Vector3.ONE
	lattice_mesh.material = _highlight_material
	var lattice_transforms: Array[Transform3D] = []

	# Eight larger diamonds enrich the upper infill and eight smaller
	# diamonds balance the lower infill. The spacing keeps every motif
	# inside the existing perimeter and cross-rail boundaries.
	for index in range(8):
		var x_pos := 0.60 + float(index) * 0.63
		_append_diamond_edges(
			lattice_transforms, Vector2(x_pos, 1.85),
			0.24, 0.29, 0.145, 0.020, 0.026
		)
		_append_diamond_edges(
			lattice_transforms, Vector2(x_pos, 0.405),
			0.22, 0.13, 0.145, 0.018, 0.024
		)

	# A final, compact diamond boss is centred on the middle tie rail.
	_append_diamond_edges(
		lattice_transforms, Vector2(2.80, 1.005),
		0.18, 0.105, 0.151, 0.024, 0.030
	)
	_add_multimesh_batch("Gate_Ornamental_Diamond_Lattice_Batch", lattice_mesh, lattice_transforms)


func _append_diamond_edges(
	transforms: Array[Transform3D],
	centre: Vector2,
	half_width: float,
	half_height: float,
	z_depth: float,
	thickness: float,
	depth: float
) -> void:
	var points := [
		Vector2(centre.x, centre.y + half_height),
		Vector2(centre.x + half_width, centre.y),
		Vector2(centre.x, centre.y - half_height),
		Vector2(centre.x - half_width, centre.y)
	]
	for edge_index in range(4):
		var start: Vector2 = points[edge_index]
		var finish: Vector2 = points[(edge_index + 1) % 4]
		var direction := finish - start
		var rotation_basis: Basis = Basis(Vector3.BACK, direction.angle())
		var scaled_basis := rotation_basis.scaled(Vector3(direction.length(), thickness, depth))
		transforms.append(Transform3D(scaled_basis, Vector3((start.x + finish.x) * 0.5, (start.y + finish.y) * 0.5, z_depth)))

func _build_rear_brace() -> void:
	# A restrained diagonal brace sits on the reverse face; it is structural, not decorative texture.
	_add_beam_between(
		"Gate_Rear_Diagonal_Structural_Brace",
		Vector2(0.27, 0.30),
		Vector2(5.33, 2.17),
		0.075,
		0.075,
		_recess_material,
		-0.125
	)
	_add_box("Gate_Rear_Brace_Hinge_End_Pad", Vector3(0.24, 0.22, 0.025), Vector3(0.31, 0.34, -0.169), _frame_material)
	_add_box("Gate_Rear_Brace_Latch_End_Pad", Vector3(0.24, 0.22, 0.025), Vector3(5.29, 2.12, -0.169), _frame_material)

	# Reinforced reverse-face shoes distribute the diagonal brace load into both stiles.
	for shoe in [
		{"position": Vector3(0.31, 0.34, -0.190), "angle": -0.34},
		{"position": Vector3(5.29, 2.12, -0.190), "angle": -0.34}
	]:
		_add_box("Gate_Rear_Brace_Load_Shoe", Vector3(0.34, 0.24, 0.035), shoe["position"], _face_material)
		_add_box("Gate_Rear_Brace_Shoe_Recess", Vector3(0.23, 0.15, 0.014), Vector3(shoe["position"].x, shoe["position"].y, -0.213), _recess_material)
		for x_offset in [-0.115, 0.115]:
			for y_offset in [-0.065, 0.065]:
				_add_cylinder_z("Gate_Rear_Brace_Shoe_Fastener", 0.016, 0.020, Vector3(shoe["position"].x + x_offset, shoe["position"].y + y_offset, -0.229), _fastener_material)


func _build_secondary_rear_x_brace() -> void:
	# The opposing rear diagonal completes a true X-braced leaf. It sits on a
	# second depth plane so the two structural members cross without occupying
	# the same volume.
	_add_beam_between(
		"Gate_Secondary_Rear_Diagonal_Structural_Brace",
		Vector2(0.27, 2.17),
		Vector2(5.33, 0.30),
		0.072,
		0.065,
		_frame_material,
		-0.205
	)

	# End shoes transfer the diagonal load into the hinge and latch stiles.
	_add_box("Gate_Secondary_X_Brace_Hinge_End_Shoe", Vector3(0.36, 0.24, 0.040), Vector3(0.31, 2.12, -0.252), _face_material)
	_add_box("Gate_Secondary_X_Brace_Hinge_End_Recess", Vector3(0.23, 0.13, 0.016), Vector3(0.31, 2.12, -0.281), _recess_material)
	_add_box("Gate_Secondary_X_Brace_Latch_End_Shoe", Vector3(0.36, 0.24, 0.040), Vector3(5.29, 0.34, -0.252), _face_material)
	_add_box("Gate_Secondary_X_Brace_Latch_End_Recess", Vector3(0.23, 0.13, 0.016), Vector3(5.29, 0.34, -0.281), _recess_material)

	# A layered crossing saddle locks the two brace planes together.
	_add_box("Gate_Rear_X_Brace_Crossing_Plate", Vector3(0.48, 0.42, 0.045), Vector3(2.80, 1.235, -0.255), _face_material)
	_add_box("Gate_Rear_X_Brace_Crossing_Hub", Vector3(0.30, 0.23, 0.024), Vector3(2.80, 1.235, -0.290), _frame_material)
	_add_box("Gate_Rear_X_Brace_Crossing_Horizontal_Rib", Vector3(0.38, 0.035, 0.020), Vector3(2.80, 1.235, -0.312), _highlight_material)
	_add_box("Gate_Rear_X_Brace_Crossing_Vertical_Rib", Vector3(0.035, 0.31, 0.020), Vector3(2.80, 1.235, -0.312), _highlight_material)

	var bolt_mesh := CylinderMesh.new()
	bolt_mesh.top_radius = 0.024
	bolt_mesh.bottom_radius = 0.024
	bolt_mesh.height = 0.026
	bolt_mesh.radial_segments = 6
	bolt_mesh.rings = 1
	bolt_mesh.material = _highlight_material
	var rear_axis := Basis(Vector3.RIGHT, -PI * 0.5)
	var rear_bolts: Array[Transform3D] = []
	for x_offset in [-0.17, 0.17]:
		for y_offset in [-0.145, 0.145]:
			rear_bolts.append(Transform3D(rear_axis, Vector3(2.80 + x_offset, 1.235 + y_offset, -0.291)))
	for x_offset in [-0.115, 0.115]:
		for y_offset in [-0.070, 0.070]:
			rear_bolts.append(Transform3D(rear_axis, Vector3(0.31 + x_offset, 2.12 + y_offset, -0.292)))
			rear_bolts.append(Transform3D(rear_axis, Vector3(5.29 + x_offset, 0.34 + y_offset, -0.292)))
	_add_multimesh_batch("Gate_Secondary_X_Brace_Anchor_Bolts_Batch", bolt_mesh, rear_bolts)

func _build_hinges() -> void:
	# Two gate-mounted, multi-knuckle hinges. The pin and every plate remain on the leaf.
	for hinge_index in range(2):
		var y_pos := 0.53 if hinge_index == 0 else 1.92
		_add_box("Gate_Hinge_Leaf_Plate_%02d" % hinge_index, Vector3(0.27, 0.36, 0.045), Vector3(0.105, y_pos, 0.115), _face_material)
		_add_box("Gate_Hinge_Plate_Recess_%02d" % hinge_index, Vector3(0.17, 0.25, 0.018), Vector3(0.105, y_pos, 0.145), _recess_material)
		for segment in range(5):
			var segment_offset := (float(segment) - 2.0) * 0.10
			_add_cylinder_y("Gate_Hinge_Knuckle_Segment_%02d" % segment, 0.058, 0.072, Vector3(-0.045, y_pos + segment_offset, 0.005), _frame_material)
		_add_cylinder_y("Gate_Hinge_Pivot_Pin_Core", 0.018, 0.59, Vector3(-0.045, y_pos, 0.005), _recess_material)
		for cap_offset in [-0.255, 0.255]:
			_add_cylinder_y("Gate_Hinge_Thrust_Washer", 0.071, 0.026, Vector3(-0.045, y_pos + cap_offset, 0.005), _highlight_material)
		for cap_offset in [-0.278, 0.278]:
			_add_cylinder_y("Gate_Hinge_Pin_End_Cap", 0.034, 0.030, Vector3(-0.045, y_pos + cap_offset, 0.005), _frame_material)
		_add_box("Gate_Hinge_Barrel_Seat_%02d" % hinge_index, Vector3(0.12, 0.20, 0.08), Vector3(0.005, y_pos, 0.02), _recess_material)
		for bolt_x in [-0.082, 0.082]:
			for bolt_y in [-0.115, 0.115]:
				_add_cylinder_z("Gate_Hinge_Leaf_Plate_Bolt", 0.017, 0.024, Vector3(0.105 + bolt_x, y_pos + bolt_y, 0.172), _fastener_material)

func _build_latch_hardware() -> void:
	# Fabricated latch plate, lock housing, spindle, handle and projecting latch tongue.
	_add_box("Gate_Latch_Mounting_Plate", Vector3(0.25, 0.43, 0.045), Vector3(5.48, 1.24, 0.115), _face_material)
	_add_box("Gate_Latch_Recessed_Centre_Plate", Vector3(0.16, 0.31, 0.020), Vector3(5.48, 1.24, 0.145), _recess_material)
	_add_box("Gate_Latch_Lock_Housing", Vector3(0.13, 0.17, 0.085), Vector3(5.47, 1.22, 0.195), _frame_material)
	_add_cylinder_z("Gate_Latch_Spindle_Rosette", 0.064, 0.035, Vector3(5.47, 1.36, 0.245), _highlight_material)
	_add_cylinder_z("Gate_Latch_Spindle_Core", 0.027, 0.055, Vector3(5.47, 1.36, 0.280), _recess_material)
	_add_cylinder_x("Gate_Latch_Lever_Grip", 0.027, 0.25, Vector3(5.59, 1.36, 0.310), _highlight_material)
	_add_cylinder_x("Gate_Latch_Lever_End_Collar", 0.038, 0.045, Vector3(5.715, 1.36, 0.310), _recess_material)
	_add_box("Gate_Latch_Tongue", Vector3(0.21, 0.075, 0.075), Vector3(5.61, 1.21, 0.005), _frame_material)
	_add_box("Gate_Latch_Tongue_End", Vector3(0.045, 0.11, 0.09), Vector3(5.715, 1.21, 0.005), _highlight_material)
	_add_cylinder_z("Gate_Key_Cylinder", 0.028, 0.026, Vector3(5.47, 1.09, 0.250), _highlight_material)
	_add_cylinder_z("Gate_Keyhole_Recess", 0.010, 0.028, Vector3(5.47, 1.09, 0.270), _recess_material)

	# Reverse-face backing plate and through-bolted lock case make the latch a complete assembly.
	_add_box("Gate_Latch_Backface_Reinforcement_Plate", Vector3(0.29, 0.48, 0.035), Vector3(5.48, 1.24, -0.112), _face_material)
	_add_box("Gate_Latch_Backface_Recess", Vector3(0.17, 0.31, 0.014), Vector3(5.48, 1.24, -0.138), _recess_material)
	for bolt_x in [-0.095, 0.095]:
		for bolt_y in [-0.175, 0.175]:
			_add_cylinder_z("Gate_Latch_Backplate_Through_Bolt", 0.016, 0.022, Vector3(5.48 + bolt_x, 1.24 + bolt_y, -0.164), _fastener_material)
	_add_box("Gate_Latch_Bolt_Guide", Vector3(0.30, 0.10, 0.075), Vector3(5.42, 1.02, 0.015), _frame_material)
	_add_box("Gate_Latch_Bolt_Guide_Cover", Vector3(0.23, 0.035, 0.018), Vector3(5.42, 1.075, 0.065), _highlight_material)
	_add_cylinder_z("Gate_Latch_Lever_Pivot_Boss", 0.050, 0.030, Vector3(5.47, 1.36, 0.265), _frame_material)

func _build_corner_and_surface_details() -> void:
	var fastener_mesh := SphereMesh.new()
	fastener_mesh.radius = 0.5
	fastener_mesh.height = 1.0
	fastener_mesh.radial_segments = 12
	fastener_mesh.rings = 6
	fastener_mesh.material = _fastener_material
	var fastener_transforms: Array[Transform3D] = []

	# Four small headed fasteners on each corner plate.
	for x_side in [0.12, GATE_WIDTH - 0.12]:
		for y_pos in [0.31, 2.13]:
			for x_offset in [-0.075, 0.075]:
				for y_offset in [-0.045, 0.045]:
					fastener_transforms.append(
						Transform3D(
							Basis.IDENTITY.scaled(Vector3(0.038, 0.038, 0.018)),
							Vector3(x_side + x_offset, y_pos + y_offset, 0.124)
						)
					)

	# Small rail-end fasteners and hinge/latch plate bolts.
	for x_side in [0.34, GATE_WIDTH - 0.34]:
		for y_pos in [0.65, 1.005, 1.36]:
			fastener_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.026, 0.026, 0.014)), Vector3(x_side, y_pos, 0.086)))
	for y_pos in [0.40, 0.66, 1.79, 2.05]:
		fastener_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.036, 0.036, 0.018)), Vector3(0.105, y_pos, 0.145)))
	for y_pos in [1.08, 1.40]:
		fastener_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.036, 0.036, 0.018)), Vector3(5.48, y_pos, 0.145)))

	_add_multimesh_batch("Gate_Fabrication_Fasteners_Batch", fastener_mesh, fastener_transforms)

	# Fine seam bars along the face of the lower rail and around the latch edge.
	_add_box("Gate_Lower_Rail_Seam_Left", Vector3(2.20, 0.014, 0.012), Vector3(1.32, 0.185, 0.096), _recess_material)
	_add_box("Gate_Lower_Rail_Seam_Right", Vector3(2.20, 0.014, 0.012), Vector3(4.28, 0.185, 0.096), _recess_material)
	_add_box("Gate_Latch_Edge_Guard", Vector3(0.035, 1.55, 0.025), Vector3(5.595, 1.23, 0.106), _highlight_material)


func _build_picket_joint_hardware() -> void:
	# Each picket is mechanically captured at both cross-rails with front/rear
	# washer stacks and six-sided fastener heads. These are real raised meshes,
	# not painted-on marks or texture details.
	var washer_mesh := CylinderMesh.new()
	washer_mesh.top_radius = 0.047
	washer_mesh.bottom_radius = 0.047
	washer_mesh.height = 0.014
	washer_mesh.radial_segments = 24
	washer_mesh.rings = 3
	washer_mesh.material = _recess_material

	var bolt_mesh := CylinderMesh.new()
	bolt_mesh.top_radius = 0.024
	bolt_mesh.bottom_radius = 0.024
	bolt_mesh.height = 0.024
	bolt_mesh.radial_segments = 6
	bolt_mesh.rings = 1
	bolt_mesh.material = _highlight_material

	var washer_front: Array[Transform3D] = []
	var washer_rear: Array[Transform3D] = []
	var bolt_front: Array[Transform3D] = []
	var bolt_rear: Array[Transform3D] = []
	var front_axis := Basis(Vector3.RIGHT, PI * 0.5)
	var rear_axis := Basis(Vector3.RIGHT, -PI * 0.5)
	var spacing := (PICKET_LAST_X - PICKET_FIRST_X) / float(PICKET_COUNT - 1)

	for index in range(PICKET_COUNT):
		var x_pos := PICKET_FIRST_X + spacing * float(index)
		for y_pos in [0.65, 1.005, 1.36]:
			washer_front.append(Transform3D(front_axis, Vector3(x_pos, y_pos, 0.076)))
			washer_rear.append(Transform3D(rear_axis, Vector3(x_pos, y_pos, -0.076)))
			bolt_front.append(Transform3D(front_axis, Vector3(x_pos, y_pos, 0.093)))
			bolt_rear.append(Transform3D(rear_axis, Vector3(x_pos, y_pos, -0.093)))

	_add_multimesh_batch("Gate_Picket_Fixing_Washers_Front_Batch", washer_mesh, washer_front)
	_add_multimesh_batch("Gate_Picket_Fixing_Washers_Rear_Batch", washer_mesh, washer_rear)
	_add_multimesh_batch("Gate_Picket_Hex_Bolts_Front_Batch", bolt_mesh, bolt_front)
	_add_multimesh_batch("Gate_Picket_Hex_Bolts_Rear_Batch", bolt_mesh, bolt_rear)

func _build_frame_saddle_plates() -> void:
	# Reinforced end saddles visibly tie both cross-rails into the perimeter
	# stiles. Their bolt heads are separate geometry on both faces of the leaf.
	var front_bolts: Array[Transform3D] = []
	var rear_bolts: Array[Transform3D] = []
	var front_axis := Basis(Vector3.RIGHT, PI * 0.5)
	var rear_axis := Basis(Vector3.RIGHT, -PI * 0.5)
	var bolt_mesh := CylinderMesh.new()
	bolt_mesh.top_radius = 0.022
	bolt_mesh.bottom_radius = 0.022
	bolt_mesh.height = 0.020
	bolt_mesh.radial_segments = 6
	bolt_mesh.rings = 1
	bolt_mesh.material = _highlight_material

	for y_pos in [0.65, 1.005, 1.36]:
		for x_pos in [0.25, GATE_WIDTH - 0.25]:
			_add_box("Gate_Cross_Rail_End_Saddle_Front", Vector3(0.13, 0.23, 0.026), Vector3(x_pos, y_pos, 0.078), _face_material)
			_add_box("Gate_Cross_Rail_End_Saddle_Rear", Vector3(0.13, 0.23, 0.026), Vector3(x_pos, y_pos, -0.078), _face_material)
			for y_offset in [-0.071, 0.071]:
				front_bolts.append(Transform3D(front_axis, Vector3(x_pos, y_pos + y_offset, 0.101)))
				rear_bolts.append(Transform3D(rear_axis, Vector3(x_pos, y_pos + y_offset, -0.101)))

	_add_multimesh_batch("Gate_Cross_Rail_Saddle_Bolts_Front_Batch", bolt_mesh, front_bolts)
	_add_multimesh_batch("Gate_Cross_Rail_Saddle_Bolts_Rear_Batch", bolt_mesh, rear_bolts)

func _build_hinge_reinforcement() -> void:
	# Heavy backing plates spread hinge loads into the hinge stile. The raised
	# ribs, bearing collars and paired bolts remain visible from either side.
	var front_bolts: Array[Transform3D] = []
	var rear_bolts: Array[Transform3D] = []
	var front_axis := Basis(Vector3.RIGHT, PI * 0.5)
	var rear_axis := Basis(Vector3.RIGHT, -PI * 0.5)
	var bolt_mesh := CylinderMesh.new()
	bolt_mesh.top_radius = 0.026
	bolt_mesh.bottom_radius = 0.026
	bolt_mesh.height = 0.024
	bolt_mesh.radial_segments = 6
	bolt_mesh.rings = 1
	bolt_mesh.material = _highlight_material

	for y_pos in [0.53, 1.92]:
		_add_box("Gate_Hinge_Load_Spreading_Backplate_Front", Vector3(0.34, 0.44, 0.035), Vector3(0.12, y_pos, 0.145), _face_material)
		_add_box("Gate_Hinge_Load_Spreading_Backplate_Rear", Vector3(0.34, 0.44, 0.035), Vector3(0.12, y_pos, -0.145), _face_material)
		_add_box("Gate_Hinge_Stile_Shear_Rib", Vector3(0.055, 0.50, 0.038), Vector3(0.275, y_pos, 0.125), _frame_material)
		_add_box("Gate_Hinge_Backplate_Raised_Rib", Vector3(0.055, 0.50, 0.038), Vector3(0.275, y_pos, -0.125), _frame_material)
		for x_pos in [0.035, 0.205]:
			for y_offset in [-0.145, 0.145]:
				front_bolts.append(Transform3D(front_axis, Vector3(x_pos, y_pos + y_offset, 0.174)))
				rear_bolts.append(Transform3D(rear_axis, Vector3(x_pos, y_pos + y_offset, -0.174)))
		_add_cylinder_y("Gate_Hinge_Thrust_Bearing_Lower", 0.075, 0.034, Vector3(-0.045, y_pos - 0.255, 0.005), _recess_material)
		_add_cylinder_y("Gate_Hinge_Thrust_Bearing_Upper", 0.075, 0.034, Vector3(-0.045, y_pos + 0.255, 0.005), _highlight_material)

	_add_multimesh_batch("Gate_Hinge_Backplate_Bolts_Front_Batch", bolt_mesh, front_bolts)
	_add_multimesh_batch("Gate_Hinge_Backplate_Bolts_Rear_Batch", bolt_mesh, rear_bolts)

func _build_diagonal_brace_joinery() -> void:
	# The diagonal stays a single load path. End shoes and a centre saddle make
	# its connection to the frame legible as fabricated structure.
	_add_box("Gate_Diagonal_Brace_Hinge_Gusset", Vector3(0.30, 0.27, 0.045), Vector3(0.31, 0.34, -0.177), _face_material)
	_add_box("Gate_Diagonal_Brace_Latch_Gusset", Vector3(0.30, 0.27, 0.045), Vector3(5.29, 2.12, -0.177), _face_material)
	_add_box("Gate_Diagonal_Brace_Centre_Saddle", Vector3(0.36, 0.30, 0.050), Vector3(2.80, 1.235, -0.145), _frame_material)
	_add_box("Gate_Diagonal_Brace_Centre_Saddle_Raised_Flange", Vector3(0.27, 0.20, 0.028), Vector3(2.80, 1.235, -0.180), _highlight_material)
	for x_pos in [0.22, 0.40, 5.20, 5.38]:
		var y_pos: float = 0.30 + (float(x_pos) / GATE_WIDTH) * 1.87
		_add_cylinder_z("Gate_Diagonal_Brace_Gusset_Bolt", 0.026, 0.026, Vector3(x_pos, y_pos, -0.194), _highlight_material)
	for x_offset in [-0.105, 0.105]:
		for y_offset in [-0.075, 0.075]:
			_add_cylinder_z("Gate_Diagonal_Brace_Centre_Bolt", 0.025, 0.028, Vector3(2.80 + x_offset, 1.235 + y_offset, -0.194), _highlight_material)

func _build_latch_guard_geometry() -> void:
	# A rear lock-case plate, raised edge guards and tongue guides protect the
	# working latch. No receiver post or second leaf is introduced.
	_add_box("Gate_Latch_Rear_Load_Plate", Vector3(0.36, 0.58, 0.045), Vector3(5.47, 1.24, -0.139), _face_material)
	_add_box("Gate_Latch_Case_Upper_Shoulder", Vector3(0.22, 0.055, 0.085), Vector3(5.47, 1.40, 0.185), _frame_material)
	_add_box("Gate_Latch_Case_Lower_Shoulder", Vector3(0.22, 0.055, 0.085), Vector3(5.47, 1.08, 0.185), _frame_material)
	_add_box("Gate_Latch_Tongue_Upper_Guide", Vector3(0.18, 0.075, 0.11), Vector3(5.53, 1.285, 0.005), _recess_material)
	_add_box("Gate_Latch_Tongue_Lower_Guide", Vector3(0.18, 0.075, 0.11), Vector3(5.53, 1.135, 0.005), _recess_material)
	_add_box("Gate_Latch_Lever_Protection_Rib", Vector3(0.045, 0.34, 0.045), Vector3(5.30, 1.24, 0.205), _highlight_material)
	_add_cylinder_z("Gate_Latch_Outer_Bearing_Ring", 0.086, 0.028, Vector3(5.47, 1.36, 0.258), _recess_material)
	_add_cylinder_z("Gate_Latch_Inner_Bearing_Ring", 0.061, 0.032, Vector3(5.47, 1.36, 0.278), _highlight_material)

func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "Gate_Leaf_Collision"
	body.collision_layer = 1
	body.collision_mask = 1
	var collision := CollisionShape3D.new()
	collision.name = "Gate_Leaf_Bounds"
	var shape := BoxShape3D.new()
	shape.size = Vector3(GATE_WIDTH, GATE_HEIGHT, 0.24)
	collision.shape = shape
	collision.position = Vector3(GATE_WIDTH * 0.5, GATE_HEIGHT * 0.5, 0.0)
	body.add_child(collision)
	add_child(body)

func _add_box(node_name: String, dimensions: Vector3, location: Vector3, material: Material) -> void:
	var mesh := _create_beveled_box_mesh(dimensions, material)
	var visual := MeshInstance3D.new()
	visual.name = node_name
	visual.mesh = mesh
	visual.position = location
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(visual)
	_geometry_component_count += 1

func _create_beveled_box_mesh(dimensions: Vector3, material: Material) -> ArrayMesh:
	# Identical static fabricated parts share one immutable mesh resource.
	var cache_key := "%s:%d" % [str(dimensions), material.get_instance_id()]
	var cached_mesh := _beveled_box_mesh_cache.get(cache_key) as ArrayMesh
	if cached_mesh != null:
		return cached_mesh
	# Build six planar faces, twelve chamfer strips and eight corner facets as real geometry.
	var half_x := dimensions.x * 0.5
	var half_y := dimensions.y * 0.5
	var half_z := dimensions.z * 0.5
	var smallest := minf(dimensions.x, minf(dimensions.y, dimensions.z))
	var bevel := maxf(0.001, minf(0.024, smallest * 0.18))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)

	# Six inset face planes.
	for sx_face_value in [-1.0, 1.0]:
		var sx_face := float(sx_face_value)
		_append_quad(surface,
			Vector3(sx_face * half_x, -half_y + bevel, -half_z + bevel),
			Vector3(sx_face * half_x, half_y - bevel, -half_z + bevel),
			Vector3(sx_face * half_x, half_y - bevel, half_z - bevel),
			Vector3(sx_face * half_x, -half_y + bevel, half_z - bevel),
			Vector3(sx_face, 0.0, 0.0))
	for sy_face_value in [-1.0, 1.0]:
		var sy_face := float(sy_face_value)
		_append_quad(surface,
			Vector3(-half_x + bevel, sy_face * half_y, -half_z + bevel),
			Vector3(half_x - bevel, sy_face * half_y, -half_z + bevel),
			Vector3(half_x - bevel, sy_face * half_y, half_z - bevel),
			Vector3(-half_x + bevel, sy_face * half_y, half_z - bevel),
			Vector3(0.0, sy_face, 0.0))
	for sz_face_value in [-1.0, 1.0]:
		var sz_face := float(sz_face_value)
		_append_quad(surface,
			Vector3(-half_x + bevel, -half_y + bevel, sz_face * half_z),
			Vector3(half_x - bevel, -half_y + bevel, sz_face * half_z),
			Vector3(half_x - bevel, half_y - bevel, sz_face * half_z),
			Vector3(-half_x + bevel, half_y - bevel, sz_face * half_z),
			Vector3(0.0, 0.0, sz_face))

	# Four chamfers parallel to each of the three box axes.
	for sx_xy_value in [-1.0, 1.0]:
		var sx_xy := float(sx_xy_value)
		for sy_xy_value in [-1.0, 1.0]:
			var sy_xy := float(sy_xy_value)
			_append_quad(surface,
				Vector3(sx_xy * half_x, sy_xy * (half_y - bevel), -half_z + bevel),
				Vector3(sx_xy * half_x, sy_xy * (half_y - bevel), half_z - bevel),
				Vector3(sx_xy * (half_x - bevel), sy_xy * half_y, half_z - bevel),
				Vector3(sx_xy * (half_x - bevel), sy_xy * half_y, -half_z + bevel),
				Vector3(sx_xy, sy_xy, 0.0).normalized())

	for sx_xz_value in [-1.0, 1.0]:
		var sx_xz := float(sx_xz_value)
		for sz_xz_value in [-1.0, 1.0]:
			var sz_xz := float(sz_xz_value)
			_append_quad(surface,
				Vector3(sx_xz * half_x, -half_y + bevel, sz_xz * (half_z - bevel)),
				Vector3(sx_xz * half_x, half_y - bevel, sz_xz * (half_z - bevel)),
				Vector3(sx_xz * (half_x - bevel), half_y - bevel, sz_xz * half_z),
				Vector3(sx_xz * (half_x - bevel), -half_y + bevel, sz_xz * half_z),
				Vector3(sx_xz, 0.0, sz_xz).normalized())

	for sy_yz_value in [-1.0, 1.0]:
		var sy_yz := float(sy_yz_value)
		for sz_yz_value in [-1.0, 1.0]:
			var sz_yz := float(sz_yz_value)
			_append_quad(surface,
				Vector3(-half_x + bevel, sy_yz * half_y, sz_yz * (half_z - bevel)),
				Vector3(half_x - bevel, sy_yz * half_y, sz_yz * (half_z - bevel)),
				Vector3(half_x - bevel, sy_yz * (half_y - bevel), sz_yz * half_z),
				Vector3(-half_x + bevel, sy_yz * (half_y - bevel), sz_yz * half_z),
				Vector3(0.0, sy_yz, sz_yz).normalized())

	# Eight triangular corner facets close every chamfer without duplicated faces.
	for sx_corner_value in [-1.0, 1.0]:
		var sx_corner := float(sx_corner_value)
		for sy_corner_value in [-1.0, 1.0]:
			var sy_corner := float(sy_corner_value)
			for sz_corner_value in [-1.0, 1.0]:
				var sz_corner := float(sz_corner_value)
				_append_triangle(surface,
					Vector3(sx_corner * half_x, sy_corner * (half_y - bevel), sz_corner * (half_z - bevel)),
					Vector3(sx_corner * (half_x - bevel), sy_corner * half_y, sz_corner * (half_z - bevel)),
					Vector3(sx_corner * (half_x - bevel), sy_corner * (half_y - bevel), sz_corner * half_z),
					Vector3(sx_corner, sy_corner, sz_corner).normalized())

	var built_mesh := surface.commit()
	_beveled_box_mesh_cache[cache_key] = built_mesh
	return built_mesh

func _append_quad(surface: SurfaceTool, first: Vector3, second: Vector3, third: Vector3, fourth: Vector3, normal: Vector3) -> void:
	var ordered_second := second
	var ordered_fourth := fourth
	# Godot front faces use clockwise winding, so keep the face normal and winding aligned.
	if (ordered_second - first).cross(third - first).dot(normal) > 0.0:
		ordered_second = fourth
		ordered_fourth = second
	_append_vertex(surface, first, normal)
	_append_vertex(surface, ordered_second, normal)
	_append_vertex(surface, third, normal)
	_append_vertex(surface, first, normal)
	_append_vertex(surface, third, normal)
	_append_vertex(surface, ordered_fourth, normal)

func _append_triangle(surface: SurfaceTool, first: Vector3, second: Vector3, third: Vector3, normal: Vector3) -> void:
	var ordered_second := second
	var ordered_third := third
	if (ordered_second - first).cross(ordered_third - first).dot(normal) > 0.0:
		ordered_second = third
		ordered_third = second
	_append_vertex(surface, first, normal)
	_append_vertex(surface, ordered_second, normal)
	_append_vertex(surface, ordered_third, normal)

func _append_vertex(surface: SurfaceTool, point: Vector3, normal: Vector3) -> void:
	surface.set_normal(normal)
	surface.add_vertex(point)

func _get_cached_cylinder_mesh(radius: float, height: float, material: Material) -> CylinderMesh:
	var cache_key := "%.5f:%.5f:%d" % [radius, height, material.get_instance_id()]
	var cached_mesh := _cylinder_mesh_cache.get(cache_key) as CylinderMesh
	if cached_mesh != null:
		return cached_mesh
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	# Small fabrication cylinders do not need the default high radial count.
	# Keep enough sides for clean silhouettes while reducing repeated detail cost.
	mesh.radial_segments = 24 if radius > 0.04 else 12
	mesh.rings = 1
	mesh.material = material
	_cylinder_mesh_cache[cache_key] = mesh
	return mesh

func _add_cylinder_y(node_name: String, radius: float, height: float, location: Vector3, material: Material) -> void:
	var mesh := _get_cached_cylinder_mesh(radius, height, material)
	var visual := MeshInstance3D.new()
	visual.name = node_name
	visual.mesh = mesh
	visual.position = location
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(visual)
	_geometry_component_count += 1

func _add_cylinder_x(node_name: String, radius: float, height: float, location: Vector3, material: Material) -> void:
	var mesh := _get_cached_cylinder_mesh(radius, height, material)
	var visual := MeshInstance3D.new()
	visual.name = node_name
	visual.mesh = mesh
	visual.position = location
	visual.rotation.z = -PI * 0.5
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(visual)
	_geometry_component_count += 1

func _add_cylinder_z(node_name: String, radius: float, height: float, location: Vector3, material: Material) -> void:
	var mesh := _get_cached_cylinder_mesh(radius, height, material)
	var visual := MeshInstance3D.new()
	visual.name = node_name
	visual.mesh = mesh
	visual.position = location
	visual.rotation.x = PI * 0.5
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(visual)
	_geometry_component_count += 1

func _add_multimesh_batch(node_name: String, mesh: Mesh, transforms: Array[Transform3D]) -> void:
	if transforms.is_empty():
		return
	var multi_mesh := MultiMesh.new()
	multi_mesh.transform_format = MultiMesh.TRANSFORM_3D
	multi_mesh.mesh = mesh
	multi_mesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		multi_mesh.set_instance_transform(index, transforms[index])
	var visual := MultiMeshInstance3D.new()
	visual.name = node_name
	visual.multimesh = multi_mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(visual)
	_geometry_component_count += 1
	_batch_count += 1

func _add_beam_between(node_name: String, start: Vector2, finish: Vector2, thickness: float, depth: float, material: Material, z_depth: float) -> void:
	var direction := finish - start
	var mesh := _create_beveled_box_mesh(Vector3(direction.length(), thickness, depth), material)
	var visual := MeshInstance3D.new()
	visual.name = node_name
	visual.mesh = mesh
	visual.position = Vector3((start.x + finish.x) * 0.5, (start.y + finish.y) * 0.5, z_depth)
	visual.rotation.z = direction.angle()
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(visual)
	_geometry_component_count += 1
