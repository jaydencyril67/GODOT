extends Node3D
## Minimal, login-free performance test scene.
## One combined building-and-stair mesh carries a shared premium concrete finish.
## Glazing, fixtures and interior finishes remain merged and lightweight for mobile rendering.

signal back_requested

const JoystickScript = preload("res://scripts/world/campus_joystick.gd")
const ElevatorSystemScript = preload("res://scripts/world/test_factory_elevator_system.gd")
const WorldInteractionManagerScript = preload("res://scripts/world/world_interaction_manager.gd")
const BuildingWorksiteScene = preload("res://scenes/building_worksite.tscn")
const ConfirmModalScript = preload("res://scripts/ui/digitalworld_confirm_modal.gd")
const BuildingEngineScript = preload("res://scripts/world/building_engine.gd")
const BuildingShapeProfiles = preload("res://scripts/world/building_shape_profiles.gd")
const CircularBuildingWarpScript = preload("res://scripts/world/circular_building_warp.gd")
const BuildingInternalLayoutScript = preload("res://scripts/world/building_internal_layout.gd")
const SkyscraperFacadeBuilder = preload("res://scripts/world/skyscraper_facade_builder.gd")
const PopCeilingBuilder = preload("res://scripts/world/pop_ceiling_builder.gd")
const DEFAULT_BUILDING_SHAPE := BuildingShapeProfiles.DEFAULT_SHAPE
const WORLD_INTERACTION_COLLISION_LAYER := 1 << 3
const CAMERA_DRAG_THRESHOLD_PIXELS := 9.0
const MAP_SIZE := Vector2(94.0, 69.0)
const MAP_HALF := MAP_SIZE * 0.5
const BUILDING_SIZE := Vector2(48.0, 32.0)
const FLOOR_COUNT := 10
const FLOOR_TO_FLOOR_HEIGHT := 3.6
const FLOOR_SLAB_THICKNESS := 0.20
const FLOOR_BASE_EMBED_DEPTH := 0.04
const POP_UNDERSIDE_SURFACE_INSET_METRES := PopCeilingBuilder.SURFACE_INSET_METRES
const POP_SUSPENDED_CEILING_DROP_METRES := PopCeilingBuilder.SUSPENDED_DROP_METRES
const POP_PROFILE_EDGE_DROP_METRES := PopCeilingBuilder.PERIMETER_RECESS_DEPTH_METRES
const FLOOR_WALL_HEIGHT := FLOOR_TO_FLOOR_HEIGHT - FLOOR_SLAB_THICKNESS
const BUILDING_TOTAL_HEIGHT := FLOOR_COUNT * FLOOR_TO_FLOOR_HEIGHT
# Perimeter walls begin 4 cm below the floor datum; add that embed back so
# their top terminates flush against the next structural slab underside.
const WALL_HEIGHT := FLOOR_WALL_HEIGHT + FLOOR_BASE_EMBED_DEPTH
const WALL_THICKNESS := 0.30
const WINDOW_WIDTH := 3.2
const WINDOW_OPENING_CLEARANCE := 0.12
const POP_ROOM_DETAIL_EDGE_CLEARANCE := 0.025
const WINDOW_HEIGHT := 2.2
const WINDOW_BOTTOM := 0.70
const WINDOW_FRAME_WIDTH := 0.08
const WINDOW_FRAME_DEPTH := 0.12
const GLASS_PANE_DEPTH := 0.04
const SKYSCRAPER_AWNING_WINDOW_WIDTH_METRES := 1.10
const SKYSCRAPER_AWNING_WINDOW_HEIGHT_METRES := 1.05
const SKYSCRAPER_AWNING_WINDOW_MAX_OPEN_ANGLE := 0.383972
const SKYSCRAPER_AWNING_WINDOW_TRANSITION_SECONDS := 0.42
const SKYSCRAPER_AWNING_WINDOW_INTERACTION_INSET_METRES := 0.065
const CURTAINWALL_TILE_PITCH_METRES := SkyscraperFacadeBuilder.TILE_PITCH_METRES
const CURTAINWALL_TILE_GAP_METRES := SkyscraperFacadeBuilder.JOINT_WIDTH_METRES
const CURTAINWALL_MULLION_WIDTH_METRES := SkyscraperFacadeBuilder.MULLION_WIDTH_METRES
const CURTAINWALL_FRAME_DEPTH_METRES := SkyscraperFacadeBuilder.FRAME_DEPTH_METRES
const CURTAINWALL_GLAZING_DEPTH_METRES := SkyscraperFacadeBuilder.GLAZING_DEPTH_METRES
const CURTAINWALL_GLAZING_FACE_OFFSET_METRES := 0.035
const CURTAINWALL_BASE_RAIL_HEIGHT_METRES := SkyscraperFacadeBuilder.BASE_RAIL_HEIGHT_METRES
const CURTAINWALL_CROWN_HEIGHT_METRES := SkyscraperFacadeBuilder.CROWN_RAIL_HEIGHT_METRES
const CURTAINWALL_CORNER_CAP_WIDTH_METRES := SkyscraperFacadeBuilder.CORNER_CAP_WIDTH_METRES
const BALCONY_DENSITIES := ["Low", "Medium", "High"]
const DEFAULT_BALCONY_DENSITY := "Medium"
const BALCONY_WIDTH := 3.6
const BALCONY_DEPTH := 1.85
const BALCONY_SLAB_THICKNESS := 0.18
const BALCONY_RAILING_HEIGHT := 1.08
const BALCONY_GLASS_HEIGHT := 0.82
const BALCONY_GLASS_BOTTOM := 0.18
const BALCONY_DOOR_WIDTH := 2.8
const BALCONY_DOOR_HEIGHT := 2.55
const BALCONY_DOOR_SLIDE_DISTANCE := BALCONY_DOOR_WIDTH * 0.5
const BALCONY_DOOR_TRACK_OFFSET := 0.065
const BALCONY_DOOR_TRANSITION_SECONDS := 0.38
const BALCONY_DOOR_ROOM_OFFSET := 1.55
const BALCONY_RAIL_POST_WIDTH := 0.075
const LONG_FACADE_PIER_X_CENTERS: Array[float] = [-23.0, -16.0, -8.8, 8.8, 16.0, 23.0]
const LONG_FACADE_PIER_WIDTH := 0.64
const WINDOW_SHORT_ELEVATION_CENTERS := [-12.0, -6.0, 0.0, 6.0, 12.0]
# CI verification rerun: keep the per-room facade ownership regression covered.
const WINDOW_OPENING_COUNT := 181
const ELEVATOR_DOOR_WIDTH := 1.8
const ELEVATOR_DOOR_HEIGHT := 2.52
# Keep the two short-elevation graphite bands clear of the full lift shaft,
# with a small tolerance beyond the 4.05 m shaft width.
const WINDOW_TRANSITION_SECONDS := 0.40
const WINDOW_SASH_FRAME_WIDTH := 0.06
const WINDOW_TRACK_HEIGHT := 0.035
const WINDOW_TRACK_DEPTH := 0.085
const WINDOW_SEAL_WIDTH := 0.018
const WINDOW_SEAL_DEPTH := 0.032
const WINDOW_SILL_DRIP_HEIGHT := 0.018
const WINDOW_SILL_DRIP_DEPTH := 0.10
const DOOR_WIDTH := 7.2
const DOOR_HEIGHT := 3.4
const ENTRANCE_DOOR_TRANSITION_SECONDS := 0.42
const ENTRANCE_DOOR_HOLD_OPEN_SECONDS := 4.0
const ENTRANCE_DOOR_OBSTRUCTION_RECHECK_SECONDS := 0.20
const ENTRANCE_DOOR_OBSTRUCTION_SENSOR_SIZE := Vector3(12.6, 2.95, 2.8)
const ENTRANCE_DOOR_PUSH_PULL_LEAF_WIDTH := 1.10
const ENTRANCE_DOOR_SLIDING_LEAF_WIDTH := 2.36
const ENTRANCE_DOOR_PUSH_PULL_OBSTRUCTION_SENSOR_SIZE := Vector3(3.6, 2.95, 2.8)
const FLOOR_FINISH_SURFACE_OFFSET := 0.003
const CORRIDOR_HALF_WIDTH := 1.6
const FLOOR_TILE_SIZE_METRES := 0.8
const FLOOR_GROUT_WIDTH_METRES := 0.0094
const FLOOR_TILE_TEXTURE_SIZE := 256
const FLOOR_PATTERN_SHADER_CODE := """
shader_type spatial;

uniform sampler2D floor_pattern_texture : filter_linear_mipmap, repeat_enable;
uniform vec4 floor_base_color : source_color = vec4(0.79, 0.78, 0.74, 1.0);
uniform vec2 tile_uv_scale = vec2(1.25, 1.25);
uniform float surface_roughness : hint_range(0.0, 1.0) = 0.84;

void fragment() {
    float pattern_value = texture(floor_pattern_texture, UV * tile_uv_scale).r;
    vec3 tile_base = floor_base_color.rgb;
    float floor_luminance = dot(tile_base, vec3(0.2126, 0.7152, 0.0722));

    // Dark floors receive a light, readable grout. Light floors receive
    // darker grout. Mid-tone floors use a restrained neutral joint.
    float dark_floor_mix = 1.0 - smoothstep(0.08, 0.20, floor_luminance);
    float light_floor_mix = smoothstep(0.34, 0.55, floor_luminance);
    vec3 bright_grout = mix(tile_base, vec3(0.60), 0.82);
    vec3 neutral_grout = mix(tile_base, vec3(0.035), 0.40);
    vec3 dark_grout = mix(tile_base, vec3(0.025), 0.58);
    vec3 grout_color = mix(neutral_grout, bright_grout, dark_floor_mix);
    grout_color = mix(grout_color, dark_grout, light_floor_mix);

    // Keep the original fine grout mask and subtle tile grain, while
    // separating the joint colour from the selected tile colour.
    float grout_mask = 1.0 - smoothstep(0.60, 0.90, pattern_value);
    float tile_grain = clamp((pattern_value - 0.94) * 0.16, -0.018, 0.018);
    vec3 tile_color = tile_base * (1.0 + tile_grain);

    ALBEDO = mix(tile_color, grout_color, grout_mask);
    ROUGHNESS = surface_roughness;
    METALLIC = 0.0;
    SPECULAR = 0.22;
}
"""
const INTERIOR_WALL_TEXTURE_SIZE := 256
const INTERIOR_CEILING_TEXTURE_SIZE := 256
const INTERIOR_WALL_CLADDING_THICKNESS := 0.012
const ESTIMATED_ARCHITECTURE_TEXTURE_MEMORY_BYTES := 21845 + 87381 * 3
const ROOM_FLOOR_ROUGHNESS := 0.84
const CORRIDOR_FLOOR_ROUGHNESS := 0.72
const STAIR_FLOOR_ROUGHNESS := 0.74
const STAIR_STEPS_PER_FLIGHT := 12
const STAIR_TREAD_DEPTH := 0.30
const STAIR_FLIGHT_WIDTH := 1.35
const STAIR_ROOM_WIDTH_METRES := BuildingShapeProfiles.STAIR_ROOM_WIDTH_METRES
const STAIR_ROOM_DEPTH_METRES := BuildingShapeProfiles.STAIR_ROOM_DEPTH_METRES
const STAIR_OPENING_DEPTH_METRES := 3.2
const STAIR_ROOM_MIN_X := -STAIR_ROOM_WIDTH_METRES * 0.5
const STAIR_ROOM_MAX_X := STAIR_ROOM_WIDTH_METRES * 0.5
const STAIR_ROOM_CORRIDOR_Z := -CORRIDOR_HALF_WIDTH
const STAIR_ROOM_REAR_Z := BuildingShapeProfiles.STAIR_ROOM_REAR_Z
const STAIR_ENTRANCE_CLEAR_DEPTH_METRES := STAIR_ROOM_DEPTH_METRES - STAIR_OPENING_DEPTH_METRES
const STAIR_OPENING_MIN_Z := STAIR_ROOM_REAR_Z
const STAIR_OPENING_MAX_Z := STAIR_OPENING_MIN_Z + STAIR_OPENING_DEPTH_METRES
const STAIR_LANDING_LENGTH := 1.2
const STAIR_TRANSFER_LANDING_LENGTH := STAIR_LANDING_LENGTH
const STAIR_SIDE_CLEARANCE_METRES := 0.4
const STAIR_LANE_A_Z := STAIR_OPENING_MIN_Z + 0.775
const STAIR_LANE_B_Z := STAIR_OPENING_MIN_Z + 2.425
const STAIR_START_X := STAIR_ROOM_MIN_X + STAIR_SIDE_CLEARANCE_METRES + STAIR_TRANSFER_LANDING_LENGTH
const STAIR_END_X := STAIR_START_X + float(STAIR_STEPS_PER_FLIGHT) * STAIR_TREAD_DEPTH
const STAIR_TREAD_NOSING_DEPTH := 0.045
const STAIR_TREAD_NOSING_HEIGHT := 0.018
const STAIR_TREAD_NOSING_WIDTH := STAIR_FLIGHT_WIDTH - 0.10
const STAIR_RAIL_HEIGHT := 0.90
const STAIR_RAIL_POST_WIDTH := 0.055
const STAIR_RAIL_FOOTPLATE_HEIGHT := 0.036
const STAIR_RAIL_SUPPORT_EDGE_INSET := 0.09
const STAIR_RAIL_HANDRAIL_THICKNESS := 0.075
const STAIR_RAIL_HANDRAIL_DEPTH := 0.075
const STAIR_RAIL_CONNECTOR_HEIGHT := 0.11
const STAIR_RAIL_CONNECTOR_DEPTH := 0.13
const STAIR_OPENING_MIN_X := STAIR_ROOM_MIN_X
const STAIR_OPENING_MAX_X := STAIR_ROOM_MAX_X
# Internal partitions terminate at the lowest perimeter edge of the lowered POP
# profile. The ceiling hides the cavity above them, without an exposed head gap.
const PARTITION_HEIGHT := FLOOR_WALL_HEIGHT + FLOOR_BASE_EMBED_DEPTH - POP_SUSPENDED_CEILING_DROP_METRES - POP_UNDERSIDE_SURFACE_INSET_METRES - POP_PROFILE_EDGE_DROP_METRES
const PARTITION_TOP_CAP_HEIGHT := 0.055
const PARTITION_THICKNESS := 0.18
const DEFAULT_ROOMS_PER_FLOOR := 12
const MIN_ROOMS_PER_FLOOR := 2
const MAX_ROOMS_PER_FLOOR := 100
const WALK_SPEED_MAX := 2.5
const RUN_SPEED_MAX := 5.5
const WALK_ACCELERATION := 16.0
const RUN_ACCELERATION := 18.0
const MOVEMENT_DECELERATION := 20.0
const GRAVITY := 9.8
const EYE_HEIGHT := 1.62
const BENT_EYE_HEIGHT := 1.02
const STANDING_CAPSULE_HEIGHT := 1.84
const BENT_CAPSULE_HEIGHT := 1.10
const JUMP_VELOCITY := 4.8
const LOOK_SENSITIVITY := 0.004675
const DOOR_INTERACTION_RADIUS := 2.8
const ROOM_DOOR_WIDTH := 2.2
const ROOM_DOOR_HEIGHT := 2.4
const ROOM_DOOR_TRANSITION_SECONDS := 0.44
const ROOM_SLIDING_DOOR_CONCEAL_PROGRESS := 0.985
const ROOM_SLIDING_DOOR_WALL_POCKET_DEPTH_SCALE := 0.58
const ROOM_DOOR_SWING_ANGLE := PI * 0.5
const ROOM_DOOR_COLLISION_DEPTH := 0.34
const ROOM_IDENTITY_PANEL_BASE_THICKNESS := 0.055
const ROOM_IDENTITY_PANEL_FRAME_THICKNESS := 0.035
const ROOM_IDENTITY_PANEL_DETAIL_THICKNESS := 0.018
const ROOM_IDENTITY_PANEL_MOUNT_EMBED_METRES := 0.002
const LOBBY_IDENTITY_PANEL_BASE_THICKNESS := 0.065
const LOBBY_IDENTITY_PANEL_FRAME_THICKNESS := 0.045
const LOBBY_IDENTITY_PANEL_DETAIL_THICKNESS := 0.022
const ROOM_IDENTITY_WINDOW_CLEARANCE_METRES := 0.18
const ROOM_IDENTITY_MINIMUM_WALL_SPAN_METRES := 0.72


const DEFAULT_EXTERIOR_PAINT_COLOR := Color("#C4C1B8")
const DEFAULT_INTERIOR_PAINT_COLOR := Color("#E5E1D8")
const DEFAULT_FLOOR_DESIGN := "Square Grid"
const DEFAULT_FLOOR_COLOR := Color("#C9C6BD")
const DEFAULT_POP_CEILING_COLOR := Color("#FFFFFF")
const POP_CEILING_CONSTRUCTION_VERSION := "5.0_suspended_gypsum_mouldings"
const DARK_REFLECTIVE_GLASS_COLOR := Color("#4F91B2")
const DARK_REFLECTIVE_GLASS_RECESS_COLOR := Color("#0B121A")
const MIN_SKYSCRAPER_FLOOR_COUNT := 10
const BUILDING_BODY_TYPES := ["Conventional Body", "Skyscraper Body"]
const DEFAULT_BUILDING_BODY_TYPE := "Conventional Body"
const DEFAULT_CEILING_DESIGN := "Double-Step Cove Tray"
const VALID_CEILING_DESIGNS := [
	"Double-Step Cove Tray", "Modern Coffered Grid", "Circular Medallion Feature"
]
const VALID_FLOOR_DESIGNS := [
	"Square Grid",
	"Seamless",
	"Straight Lay",
	"Brick Bond",
	"Diagonal Grid",
	"Herringbone",
	"Chevron",
	"Basket Weave",
	"Versailles Pattern",
	"Hexagonal"
]

static var _stage_5_1_exterior_concrete_material: StandardMaterial3D
static var _stage_5_1_exterior_concrete_texture: Texture2D
static var _stage_5_2_secondary_concrete_material: StandardMaterial3D
static var _stage_5_2_graphite_facade_material: StandardMaterial3D
static var _stage_5_3_floor_pattern_textures: Dictionary = {}
static var _stage_5_3_floor_material_cache: Dictionary = {}
static var _stage_5_3_floor_pattern_shader: Shader
static var _stage_5_4_interior_wall_texture: Texture2D
static var _stage_5_4_interior_wall_material: StandardMaterial3D
static var _stage_5_5_interior_ceiling_texture: Texture2D
static var _stage_5_5_interior_ceiling_material: StandardMaterial3D

const ROOM_FLOOR_NAMES := [
	"Ground Floor — Public Reception",
	"Level 02 — Security Administration",
	"Level 03 — Surveillance & Monitoring",
	"Level 04 — Access & Identity Control",
	"Level 05 — Cybersecurity Operations",
	"Level 06 — Intelligence & Investigations",
	"Level 07 — Emergency Response",
	"Level 08 — Training & Briefing",
	"Level 09 — Secure Records",
	"Level 10 — Executive Command"
]
const ROOM_LAYOUT_PROFILE_NAMES := [
	"public_service",
	"administration",
	"surveillance_control",
	"access_identity",
	"cybersecurity",
	"intelligence",
	"emergency_response",
	"training_briefing",
	"secure_archive",
	"executive_command"
]
const ROOM_FUNCTIONS_BY_FLOOR := [
	[
		"Security Control",
		"Visitor Screening",
		"Incident Desk",
		"Evidence Intake",
		"Staff Services",
		"Equipment Support",
		"Perimeter Security Office",
		"Access Office",
		"Main Lobby",
		"Visitor Services",
		"Security Reception"
	],
	[
		"Operations Manager",
		"Personnel & HR",
		"Finance & Procurement",
		"Compliance Office",
		"Legal & Risk",
		"Contract Management",
		"Security Director",
		"Shift Scheduling",
		"Staff Welfare",
		"Policy & Standards",
		"Department Office",
		"Administration Support"
	],
	[
		"CCTV Control A",
		"CCTV Control B",
		"Perimeter Monitoring",
		"Alarm Monitoring",
		"Video Evidence",
		"Monitoring Systems",
		"Camera Analytics",
		"Incident Review",
		"Patrol Dispatch",
		"Access Event Review",
		"Systems Diagnostics",
		"Monitoring Supervisor"
	],
	[
		"Credential Issuance",
		"Biometric Systems",
		"Visitor Verification",
		"Gate Operations",
		"Identity Audit",
		"Badge Management",
		"Access Control",
		"Secure Entry Review",
		"Access Analytics",
		"Contractor Registration",
		"Remote Access",
		"Access Supervisor"
	],
	[
		"Network Operations",
		"Security Engineering",
		"Threat Monitoring",
		"Endpoint Protection",
		"Infrastructure Security",
		"Digital Forensics",
		"Cybersecurity Lead",
		"Incident Response",
		"Vulnerability Management",
		"Data Protection",
		"Systems Administration",
		"Secure Communications"
	],
	[
		"Threat Analysis",
		"Investigation Office",
		"Case Review",
		"Intelligence Records",
		"Interview Room",
		"Evidence Analysis",
		"Intelligence Lead",
		"Field Coordination",
		"Risk Assessment",
		"Operations Briefing",
		"Threat Research",
		"Investigation Support"
	],
	[
		"Emergency Command",
		"Dispatch Control",
		"Response Planning",
		"Medical Coordination",
		"Fire & Safety",
		"Crisis Communications",
		"Emergency Equipment",
		"Evacuation Planning",
		"Incident Logistics",
		"Response Training",
		"Recovery Coordination",
		"Response Supervisor"
	],
	[
		"Training Room A",
		"Training Room B",
		"Briefing Suite",
		"Simulation Planning",
		"Security Procedures",
		"Staff Assessment",
		"Technical Instruction",
		"Team Learning",
		"Training Support",
		"Conference Room",
		"Learning Resources",
		"Training Director"
	],
	[
		"Records Registry",
		"Evidence Archive",
		"Digital Archives",
		"Personnel Records",
		"Incident Records",
		"Compliance Archive",
		"Legal Documents",
		"Secure Storage",
		"Records Processing",
		"Retention Review",
		"Archive Support",
		"Records Supervisor"
	],
	[
		"Executive Office",
		"Command Suite",
		"Boardroom",
		"Strategy Office",
		"Operations Director",
		"Chief Security Office",
		"Executive Briefing",
		"Policy Office",
		"Planning & Development",
		"Executive Support",
		"Confidential Records",
		"Command Reception"
	]
]


var player: CharacterBody3D
var player_camera: Camera3D
var movement_joystick: Control
var player_collision_shape: CollisionShape3D
var sprint_requested := false
var bend_requested := false
var camera_eye_height := EYE_HEIGHT
var jump_button: Button
var bend_button: Button
var camera_yaw := 0.0
var camera_pitch := 0.0
var camera_touch_index := -1
var camera_touch_start_position := Vector2.ZERO
var camera_touch_dragging := false
var camera_touch_look_enabled := false
var world_touch_index := -1
var world_touch_start_position := Vector2.ZERO
var world_touch_dragging := false
var interaction_proximity_sensor: Area3D
var world_interaction_manager: Node
var world_interaction_button: Button
var elevator_selection_overlay: PanelContainer
var elevator_selection_overlay_parent: Control
var elevator_selection_status_label: Label
var active_elevator_selection_index := -1
var elevator_selection_target_id := 0
var elevator_selection_dismissed := false
var mouse_look_active := false
var mouse_look_start_position := Vector2.ZERO
var mouse_look_dragging := false
var movement_diagnostics_label: Label
var entrance_door_system: Node3D
var entrance_door_leaves: Array[AnimatableBody3D] = []
var window_interaction_area: Area3D
var window_interaction_shapes: Array[CollisionShape3D] = []
var entrance_door_leaf_tweens: Dictionary = {}
var entrance_door_open := false
var entrance_door_closing := false
var entrance_door_auto_close_remaining := 0.0
var entrance_door_obstruction_sensor: Area3D
var entrance_door_obstruction_reopen_count := 0
var selected_door_type := ""
var selected_room_door_index := -1
var selected_window_index := -1
var room_door_multimesh: MultiMeshInstance3D
var room_door_collision_body: AnimatableBody3D
var room_door_collision_shapes: Array[CollisionShape3D] = []
var room_door_data: Array[Dictionary] = []
var room_door_open_states: Dictionary = {}
var room_door_progress: Dictionary = {}
var room_door_tweens: Dictionary = {}
var window_data: Array[Dictionary] = []
var window_panel_multimesh: MultiMeshInstance3D
var window_glass_multimesh: MultiMeshInstance3D
var window_panel_mesh: ArrayMesh
var window_collision_shapes: Array[CollisionShape3D] = []
var window_open_states: Dictionary = {}
var window_collision_exclusions: Dictionary = {}
var window_progress: Dictionary = {}
var window_tweens: Dictionary = {}
var window_moving_panel_indices: Dictionary = {}
var window_slide_directions: Dictionary = {}
var skyscraper_awning_window_data: Array[Dictionary] = []
var skyscraper_awning_window_base_transforms: Array[Transform3D] = []
var skyscraper_awning_window_transforms: Array[Transform3D] = []
var skyscraper_awning_window_glass_multimesh: MultiMeshInstance3D
var skyscraper_awning_window_hardware_multimesh: MultiMeshInstance3D
var skyscraper_awning_window_collision_shapes: Array[CollisionShape3D] = []
var skyscraper_awning_window_interaction_shapes: Array[CollisionShape3D] = []
var skyscraper_awning_window_interaction_area: Area3D
var skyscraper_awning_window_open_states: Dictionary = {}
var skyscraper_awning_window_progress: Dictionary = {}
var skyscraper_awning_window_tweens: Dictionary = {}
var balcony_data: Array[Dictionary] = []
var balcony_door_multimesh: MultiMeshInstance3D
var balcony_door_collision_shapes: Array[CollisionShape3D] = []
var balcony_door_interaction_shapes: Array[CollisionShape3D] = []
var balcony_door_interaction_area: Area3D
var balcony_door_open_states: Dictionary = {}
var balcony_door_progress: Dictionary = {}
var balcony_door_tweens: Dictionary = {}
var balcony_door_moving_panel_indices: Dictionary = {}
var balcony_door_slide_directions: Dictionary = {}
var balcony_enabled := false
var balcony_density := DEFAULT_BALCONY_DENSITY
var elevator_system: Node3D
var elevator_systems: Array[Node3D] = []
var external_stair_system: Node3D
var internal_stair_systems: Array[Node3D] = []
var stairs_enabled := true
var elevators_enabled := true
var staircase_count := 1
var elevator_count := 2
var corridor_layout := "Straight"
var active_elevator_system_index := -1
var building_worksite: CanvasLayer
var building_size := BUILDING_SIZE
var map_size := MAP_SIZE
var map_half := MAP_HALF
var stair_start_x := STAIR_START_X
var stair_end_x := STAIR_END_X
var stair_opening_min_x := STAIR_OPENING_MIN_X
var stair_opening_max_x := STAIR_OPENING_MAX_X
var floor_count := FLOOR_COUNT
var building_shape := DEFAULT_BUILDING_SHAPE
var rooms_per_floor := DEFAULT_ROOMS_PER_FLOOR
var room_door_type := "Push/Pull"
var door_design := "Metal"
var building_body_type := DEFAULT_BUILDING_BODY_TYPE
var exterior_paint_color := DEFAULT_EXTERIOR_PAINT_COLOR
var interior_paint_color := DEFAULT_INTERIOR_PAINT_COLOR
var exterior_paint_gradient_enabled := false
var exterior_paint_gradient_color := Color("#536DFE")
var exterior_paint_gradient_direction := 0
var interior_paint_gradient_enabled := false
var interior_paint_gradient_color := Color("#536DFE")
var interior_paint_gradient_direction := 0
var floor_design := DEFAULT_FLOOR_DESIGN
var floor_color := DEFAULT_FLOOR_COLOR
var ceiling_design := DEFAULT_CEILING_DESIGN
var building_total_height := BUILDING_TOTAL_HEIGHT
var window_opening_count := WINDOW_OPENING_COUNT
var total_room_count := FLOOR_COUNT * DEFAULT_ROOMS_PER_FLOOR
var total_room_door_count := FLOOR_COUNT * DEFAULT_ROOMS_PER_FLOOR
var confirm_modal: CanvasLayer
var building_engine: RefCounted
var factory_interface_root: Control
var factory_details_label: Label
var selected_elevator_index := -1
var selected_elevator_floor := -1


func _sync_footprint_derived_values() -> void:
	building_size.x = clampf(roundf(building_size.x / 2.0) * 2.0, 10.0, 400.0)
	building_size.y = clampf(roundf(building_size.y / 2.0) * 2.0, 10.0, 400.0)
	var required_map_width := building_size.x + 24.0
	var required_map_depth := building_size.y + 24.0
	if building_shape == "Circle":
		# The circular shell circumscribes the unchanged rectangular interior plan.
		var shell_diameter := CircularBuildingWarpScript.get_shell_radius(building_size) * 2.0
		required_map_width = maxf(required_map_width, shell_diameter + 24.0)
		required_map_depth = maxf(required_map_depth, shell_diameter + 24.0)
	map_size = Vector2(maxf(MAP_SIZE.x, required_map_width), maxf(MAP_SIZE.y, required_map_depth))
	map_half = map_size * 0.5
	stair_start_x = STAIR_START_X
	stair_end_x = STAIR_END_X
	stair_opening_min_x = STAIR_OPENING_MIN_X
	stair_opening_max_x = STAIR_OPENING_MAX_X
	set_meta("map_dimensions_metres", map_size)
	set_meta("building_footprint_metres", building_size)
	set_meta("building_footprint_width_metres", building_size.x)
	set_meta("building_footprint_depth_metres", building_size.y)


func _sync_floor_count_derived_values() -> void:
	_sync_footprint_derived_values()
	floor_count = clampi(floor_count, 1, 30)
	rooms_per_floor = clampi(rooms_per_floor, MIN_ROOMS_PER_FLOOR, MAX_ROOMS_PER_FLOOR)
	if floor_count <= 1:
		stairs_enabled = false
		elevators_enabled = false
		staircase_count = 0
		elevator_count = 0
	else:
		staircase_count = clampi(staircase_count, 0, 3) if stairs_enabled else 0
		elevator_count = clampi(elevator_count, 0, 3) if elevators_enabled else 0
		if not stairs_enabled and not elevators_enabled:
			stairs_enabled = true
			staircase_count = 1
	corridor_layout = BuildingInternalLayoutScript.normalise_corridor_layout(corridor_layout)
	var maximum_supported_rooms := get_max_supported_rooms_per_floor()
	if maximum_supported_rooms >= MIN_ROOMS_PER_FLOOR:
		rooms_per_floor = mini(rooms_per_floor, maximum_supported_rooms)
	room_door_type = "Sliding" if room_door_type == "Sliding" else "Push/Pull"
	if not ["Glass", "Metal", "Wood"].has(door_design):
		door_design = "Metal"
	if not BUILDING_BODY_TYPES.has(building_body_type) or (floor_count < MIN_SKYSCRAPER_FLOOR_COUNT and building_body_type == "Skyscraper Body"):
		building_body_type = DEFAULT_BUILDING_BODY_TYPE
	if not BALCONY_DENSITIES.has(balcony_density):
		balcony_density = DEFAULT_BALCONY_DENSITY
	building_total_height = float(floor_count) * FLOOR_TO_FLOOR_HEIGHT
	window_opening_count = 0 if building_body_type == "Skyscraper Body" else floor_count * (rooms_per_floor + _get_short_elevation_window_centers().size() * 2) + 1
	total_room_count = floor_count * rooms_per_floor
	total_room_door_count = total_room_count
	set_meta("building_wall_height_metres", building_total_height)
	set_meta("building_floor_count", floor_count)
	var floor_features := BuildingEngineScript.get_floor_function_availability(floor_count)
	set_meta("floor_function_availability", floor_features.duplicate(true))
	set_meta("stair_system_available", floor_count > 1 and stairs_enabled)
	set_meta("elevator_system_available", floor_count > 1 and elevators_enabled)
	set_meta("stair_system_enabled", floor_count > 1 and stairs_enabled)
	set_meta("elevator_system_enabled", floor_count > 1 and elevators_enabled)
	set_meta("internal_staircase_room_count", staircase_count)
	set_meta("internal_elevator_shaft_room_count", elevator_count)
	set_meta("regular_room_count_per_floor", rooms_per_floor)
	set_meta("total_internal_room_count_per_floor", rooms_per_floor + staircase_count + elevator_count)
	set_meta("corridor_layout", corridor_layout)
	set_meta("automatic_roof_available", bool(floor_features["roof"]))
	set_meta("skyscraper_body_available", bool(floor_features["skyscraper_body"]))
	set_meta("minimum_vertical_access_depth_metres", get_minimum_vertical_access_depth_metres(floor_count))
	set_meta("rooms_per_floor", rooms_per_floor)
	set_meta("room_door_type", room_door_type)
	set_meta("door_design", door_design)
	set_meta("building_door_design", door_design)
	set_meta("building_body_type", building_body_type)
	set_meta("building_engine_building_body_type", building_body_type)
	set_meta("skyscraper_body_minimum_floor_count", MIN_SKYSCRAPER_FLOOR_COUNT)
	set_meta("building_engine_glazing_profile", "opaque_reflective_blue_architectural_glass_shared_across_all_buildings")
	set_meta("balcony_enabled", balcony_enabled)
	set_meta("balcony_density", balcony_density)
	set_meta("building_engine_balcony_enabled", balcony_enabled)
	set_meta("building_engine_balcony_density", balcony_density)
	set_meta("exterior_paint_color", "#" + exterior_paint_color.to_html(false).to_upper())
	set_meta("interior_paint_color", "#" + interior_paint_color.to_html(false).to_upper())
	set_meta("floor_design", floor_design)
	set_meta("floor_color", "#" + floor_color.to_html(false).to_upper())
	set_meta("building_engine_floor_design", floor_design)
	set_meta("building_engine_floor_color", "#" + floor_color.to_html(false).to_upper())
	set_meta("first_floor_room_count", rooms_per_floor)
	set_meta("total_room_shells", total_room_count)
	set_meta("room_door_count", total_room_door_count)
	set_meta("ceiling_fixture_count", floor_count * (rooms_per_floor + 8))
	set_meta("maximum_rooms_per_floor", MAX_ROOMS_PER_FLOOR)
	set_meta("minimum_room_width_metres", BuildingEngineScript.MIN_ROOM_WIDTH_METRES)
	set_meta("minimum_room_depth_metres", BuildingEngineScript.MIN_ROOM_DEPTH_METRES)
	set_meta("room_sizing_mode", "automatic_from_building_width_depth_and_selected_room_count")
	set_meta("room_dimensions_auto_calculated", true)
	set_meta("maximum_supported_rooms_per_floor", get_max_supported_rooms_per_floor())


func get_minimum_vertical_access_depth_metres(requested_floor_count: int) -> int:
	return BuildingEngineScript.get_minimum_building_depth_for_floor_count(requested_floor_count)


func can_support_vertical_access(
	requested_floor_count: int,
	requested_depth: float = -1.0,
	requested_width: float = -1.0,
	_requested_shape: String = "",
	requested_elevator_count: int = -1,
	requested_staircase_count: int = -1,
	requested_corridor_layout: String = ""
) -> bool:
	if requested_floor_count <= 1:
		return true
	var safe_elevator_count := elevator_count if requested_elevator_count < 0 else requested_elevator_count
	var safe_staircase_count := staircase_count if requested_staircase_count < 0 else requested_staircase_count
	if safe_elevator_count < 0 or safe_elevator_count > 3 or safe_staircase_count < 0 or safe_staircase_count > 3:
		return false
	if safe_elevator_count + safe_staircase_count <= 0:
		return false
	var selected_corridor := corridor_layout if requested_corridor_layout.is_empty() else requested_corridor_layout
	var effective_depth := building_size.y if requested_depth <= 0.0 else requested_depth
	var effective_width := building_size.x if requested_width <= 0.0 else requested_width
	var required_width := BuildingInternalLayoutScript.get_required_building_width_metres(
		safe_elevator_count, safe_staircase_count, selected_corridor
	)
	var required_depth := BuildingInternalLayoutScript.get_required_building_depth_metres(
		safe_staircase_count, safe_elevator_count
	)
	return effective_width + 0.001 >= required_width and effective_depth + 0.001 >= required_depth

func can_support_rooms_per_floor(requested_rooms_per_floor: int, requested_width: float = -1.0, requested_depth: float = -1.0) -> bool:
	var effective_width := building_size.x if requested_width <= 0.0 else requested_width
	var effective_depth := building_size.y if requested_depth <= 0.0 else requested_depth
	return BuildingEngineScript.can_support_rooms_per_floor(
		requested_rooms_per_floor, effective_width, effective_depth, building_shape,
		stairs_enabled, elevator_count, staircase_count, corridor_layout
	)


func get_max_supported_rooms_per_floor(requested_width: float = -1.0, requested_depth: float = -1.0) -> int:
	var effective_width := building_size.x if requested_width <= 0.0 else requested_width
	var effective_depth := building_size.y if requested_depth <= 0.0 else requested_depth
	return BuildingEngineScript.get_max_supported_rooms_per_floor(
		effective_width, effective_depth, building_shape,
		stairs_enabled, elevator_count, staircase_count, corridor_layout
	)


func _ready() -> void:
	_sync_floor_count_derived_values()
	building_engine = BuildingEngineScript.new()
	set_meta("test_factory", true)
	set_meta("building_worksite_open", false)
	set_meta("account_required", false)
	set_meta("login_required", false)
	set_meta("finish_detail_stage", "5.6")
	set_meta("map_dimensions_metres", map_size)
	set_meta("building_footprint_metres", building_size)
	set_meta("building_wall_height_metres", building_total_height)
	set_meta("building_floor_count", floor_count)
	set_meta("rooms_per_floor", rooms_per_floor)
	set_meta("first_floor_room_count", rooms_per_floor)
	set_meta("total_room_shells", total_room_count)
	set_meta("merged_entrance_room_count", 1)
	set_meta("floor_to_floor_height_metres", FLOOR_TO_FLOOR_HEIGHT)
	set_meta("building_count", 1)
	set_meta("textures_used", 4)
	set_meta("material_texture_count", 4)
	set_meta("material_optimization_stage", "5.7")
	set_meta("uv_mapping_profile", "building_local_planar_uv_metres")
	set_meta("texture_memory_estimate_bytes", ESTIMATED_ARCHITECTURE_TEXTURE_MEMORY_BYTES)
	set_meta("texture_memory_estimate_includes_mipmaps", true)
	set_meta("texture_cache_profile", "static_shared_l8_material_and_texture_resources")
	set_meta("furniture_count", 0)
	set_meta("imported_mesh_count", 0)
	set_meta("building_render_batch_count", 17)
	set_meta("building_collision_body_count", 1)
	set_meta("building_door_collision_body_count", 2)
	set_meta("room_door_count", total_room_door_count)
	set_meta("ceiling_fixture_count", floor_count * (rooms_per_floor + 8))
	set_meta("dynamic_interior_light_count", 0)
	set_meta("room_door_collision_body_count", 1)
	set_meta("rendering_profile", "stage_4_5_aligned_openable_windows_using_one_multimesh_and_shared_collision")
	set_meta("environment_profile", "procedural_sky_lit_ground_low_cost_no_textures")
	set_meta("environment_texture_count", 0)
	set_meta("environment_shadowed_lights", 0)
	set_meta("character_controller", "campus_first_person_interpolated")
	set_meta("world_interaction_profile", "single_context_button_nearby_camera_aimed_with_line_of_sight")
	set_meta("world_interaction_direct_taps_enabled", false)
	set_meta("world_interaction_context_button_count", 1)
	set_meta("walk_speed_max_metres_per_second", WALK_SPEED_MAX)
	set_meta("run_speed_max_metres_per_second", RUN_SPEED_MAX)
	set_meta("movement_walk_speed_curve", [0.0, 1.0, 1.5, 2.0, 2.5])
	_build_environment()
	_build_worksite_floor()
	_build_entrance_approach()
	_build_test_factory_building()
	_build_character()
	_build_camera()
	_build_interface()
	_create_pop_debug_panel()
	_build_elevator_system()
	_update_camera()


func _build_elevator_system() -> void:
	elevator_systems.clear()
	elevator_system = null
	var building := find_child("TestBuilding01", true, false) as Node3D
	if is_instance_valid(building):
		for child in building.get_children():
			if str(child.name).begins_with("ElevatorShaftRoom_"):
				child.queue_free()
		external_stair_system = building.find_child("InternalStaircaseSystem_01", true, false) as Node3D
		internal_stair_systems.clear()
		for stair_index in range(1, staircase_count + 1):
			var stair_root := building.find_child("InternalStaircaseSystem_%02d" % stair_index, true, false) as Node3D
			if is_instance_valid(stair_root):
				internal_stair_systems.append(stair_root)
	if floor_count <= 1:
		set_meta("stair_system_enabled", false)
		set_meta("elevator_system_enabled", false)
		set_meta("elevator_shaft_enabled", false)
		set_meta("external_staircase_enabled", false)
		set_meta("internal_staircase_enabled", false)
		set_meta("vertical_access_system", "none_single_floor")
		return
	if building == null:
		push_error("[TestFactory] Internal vertical access installation requires the completed Test Building shell.")
		return
	if not stairs_enabled and not elevators_enabled:
		push_error("[TestFactory] A multi-floor building cannot disable both vertical access systems.")
		return
	if stairs_enabled and internal_stair_systems.size() != staircase_count:
		push_error("[TestFactory] Internal staircase room count does not match the selected configuration.")
		return
	if elevators_enabled:
		var core_layout := BuildingInternalLayoutScript.get_core_room_layout(
			building_size.x, elevator_count, staircase_count
		)
		var elevator_records: Array[Dictionary] = []
		for record in core_layout:
			if str(record["kind"]) == "elevator":
				elevator_records.append(record)
		if elevator_records.size() != elevator_count:
			push_error("[TestFactory] Internal elevator shaft layout did not produce the requested room count.")
			return
		for elevator_index in range(elevator_records.size()):
			var record: Dictionary = elevator_records[elevator_index]
			var elevator_room := Node3D.new()
			elevator_room.name = "ElevatorShaftRoom_%02d" % (elevator_index + 1)
			var elevator_origin := Vector3(float(record["center_x"]), 0.0, -CORRIDOR_HALF_WIDTH)
			# Vertical-access rooms are part of the orthogonal interior plan.
			# They must not follow the circular perimeter-shell deformation.
			elevator_room.position = elevator_origin
			elevator_room.set_meta("is_dedicated_elevator_shaft_room", true)
			elevator_room.set_meta("excluded_from_normal_room_count", true)
			elevator_room.set_meta("elevator_shaft_index", elevator_index)
			elevator_room.set_meta("connected_floor_count", floor_count)
			elevator_room.set_meta("fixed_width_metres", float(record["width"]))
			elevator_room.set_meta("fixed_depth_metres", float(record["depth"]))
			elevator_room.set_meta("bounds_xz", record["bounds_xz"])
			elevator_room.set_meta("door_access_to_internal_corridor", true)
			building.add_child(elevator_room)

			var lift := ElevatorSystemScript.new() as Node3D
			lift.name = "TestFactoryElevatorSystem" if elevator_index == 0 else "TestFactoryElevatorSystem_%02d" % (elevator_index + 1)
			lift.position = Vector3.ZERO
			lift.rotation.y = PI * 0.5
			lift.set_meta("elevator_system_index", elevator_index)
			lift.set_meta("internal_core_room", true)
			lift.set_meta("excluded_from_normal_room_count", true)
			lift.set("floor_count", floor_count)
			elevator_room.add_child(lift)
			var elevator_footprint_width := minf(building_size.x, building_size.y) if building_shape == "Circle" else building_size.x
			lift.call("initialize", player, elevator_footprint_width, true)
			elevator_systems.append(lift)
		if not elevator_systems.is_empty():
			elevator_system = elevator_systems[0]
	set_meta("stair_system_enabled", stairs_enabled)
	set_meta("elevator_system_enabled", elevators_enabled)
	set_meta("elevator_shaft_enabled", elevators_enabled)
	set_meta("internal_staircase_enabled", stairs_enabled)
	set_meta("internal_staircase_room_count", internal_stair_systems.size())
	set_meta("elevator_shaft_room_count", elevator_systems.size())
	set_meta("external_staircase_enabled", false)
	set_meta("external_staircase_removed", true)
	set_meta("vertical_access_system", "configurable_internal_elevator_shafts_and_enclosed_stairwell_rooms")
	set_meta("internal_vertical_access_room_count", elevator_systems.size() + internal_stair_systems.size())


func _get_elevator_system_index_for_node(target: Node) -> int:
	var current := target
	while is_instance_valid(current):
		if current.has_meta("elevator_system_index"):
			return int(current.get_meta("elevator_system_index", -1))
		current = current.get_parent()
	return -1


func _get_elevator_system_for_node(target: Node) -> Node3D:
	var system_index := _get_elevator_system_index_for_node(target)
	if system_index >= 0 and system_index < elevator_systems.size():
		return elevator_systems[system_index]
	return elevator_system


func _build_automatic_roof(building: Node3D) -> void:
	if not is_instance_valid(building):
		return
	var roof_required := floor_count >= 1 and floor_count <= 4
	building.set_meta("automatic_roof_required", roof_required)
	building.set_meta("roof_policy", "hip_roof_1_to_4_floors_roofless_5_plus")
	if not roof_required:
		building.set_meta("roof_generated", false)
		building.set_meta("roof_profile", "open_skyscraper_top")
		return
	var roof_root := Node3D.new()
	roof_root.name = "AutomaticHipRoof"
	roof_root.position.y = building_total_height
	var roof_rise := clampf(minf(building_size.x, building_size.y) * 0.18, 3.8, 5.5)
	roof_root.set_meta("automatically_generated", true)
	roof_root.set_meta("roof_profile", "hip_roof")
	roof_root.set_meta("roof_overhang_metres", 0.65)
	roof_root.set_meta("roof_rise_metres", roof_rise)
	var half_width := building_size.x * 0.5 + 0.65
	var half_depth := building_size.y * 0.5 + 0.65
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(-half_width, 0.0, -half_depth)
	var b := Vector3(half_width, 0.0, -half_depth)
	var c := Vector3(half_width, 0.0, half_depth)
	var d := Vector3(-half_width, 0.0, half_depth)
	var ridge_start: Vector3
	var ridge_end: Vector3
	var triangles: Array
	if building_size.x >= building_size.y:
		ridge_start = Vector3(-half_width + half_depth, roof_rise, 0.0)
		ridge_end = Vector3(half_width - half_depth, roof_rise, 0.0)
		triangles = [[a, b, ridge_end], [a, ridge_end, ridge_start], [d, ridge_start, ridge_end], [d, ridge_end, c], [a, d, ridge_start], [b, ridge_end, c]]
	else:
		ridge_start = Vector3(0.0, roof_rise, -half_depth + half_width)
		ridge_end = Vector3(0.0, roof_rise, half_depth - half_width)
		triangles = [[a, b, ridge_start], [b, ridge_end, ridge_start], [b, c, ridge_end], [a, ridge_start, ridge_end], [a, ridge_end, d], [d, ridge_end, c]]
	for triangle in triangles:
		for vertex in triangle:
			surface.add_vertex(vertex)
	surface.generate_normals()
	surface.index()
	var roof_mesh := surface.commit()
	if roof_mesh == null or roof_mesh.get_surface_count() != 1:
		push_error("[TestFactory] Automatic hip roof geometry could not be generated.")
		roof_root.free()
		return
	var roof_visual := MeshInstance3D.new()
	roof_visual.name = "AutomaticHipRoofMesh"
	roof_visual.mesh = roof_mesh
	var roof_material := StandardMaterial3D.new()
	roof_material.albedo_color = Color("#34383B")
	roof_material.roughness = 0.78
	roof_material.metallic = 0.08
	roof_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	roof_visual.material_override = roof_material
	roof_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	roof_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	roof_visual.set_meta("finish_profile", "dark_charcoal_matte_roofing")
	roof_root.add_child(roof_visual)
	var fascia_material := StandardMaterial3D.new()
	fascia_material.albedo_color = Color("#252A2D")
	fascia_material.roughness = 0.68
	for edge in [
		{"name": "FrontEave", "size": Vector3(building_size.x + 1.3, 0.18, 0.14), "position": Vector3(0.0, -0.10, -half_depth)},
		{"name": "RearEave", "size": Vector3(building_size.x + 1.3, 0.18, 0.14), "position": Vector3(0.0, -0.10, half_depth)},
		{"name": "LeftEave", "size": Vector3(0.14, 0.18, building_size.y + 1.3), "position": Vector3(-half_width, -0.10, 0.0)},
		{"name": "RightEave", "size": Vector3(0.14, 0.18, building_size.y + 1.3), "position": Vector3(half_width, -0.10, 0.0)}
	]:
		var fascia := MeshInstance3D.new()
		fascia.name = str(edge["name"])
		var fascia_mesh := BoxMesh.new()
		fascia_mesh.size = edge["size"]
		fascia.mesh = fascia_mesh
		fascia.position = edge["position"]
		fascia.material_override = fascia_material
		fascia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		roof_root.add_child(fascia)
	building.add_child(roof_root)
	roof_visual.create_trimesh_collision()
	building.set_meta("roof_generated", true)
	building.set_meta("roof_profile", "hip_roof")
	building.set_meta("roof_material_profile", "dark_charcoal_matte")
	building.set_meta("roof_drainage_profile", "sloped_four_side_runoff_with_eaves")


func _build_worksite_floor() -> void:
	var floor_visual := MeshInstance3D.new()
	floor_visual.name = "TestFactoryWorksiteFloor"

	# Keep the ground outside the true building footprint. Square buildings leave
	# their rectangular plan empty; Circle buildings leave the full circular shell
	# envelope empty, including the curved extensions beyond the original rectangle.
	var ground_half_width := building_size.x * 0.5
	var ground_half_depth := building_size.y * 0.5
	if building_shape == "Circle":
		var shell_radius := CircularBuildingWarpScript.get_shell_radius(building_size)
		ground_half_width = shell_radius
		ground_half_depth = shell_radius
	var outer_x := (map_size.x - ground_half_width * 2.0) * 0.5
	var outer_z := (map_size.y - ground_half_depth * 2.0) * 0.5
	var side_center_x := ground_half_width + outer_x * 0.5
	var front_back_center_z := ground_half_depth + outer_z * 0.5
	var ground_regions: Array[Dictionary] = [
		{"size": Vector2(map_size.x, outer_z), "center": Vector2(0.0, -front_back_center_z)},
		{"size": Vector2(map_size.x, outer_z), "center": Vector2(0.0, front_back_center_z)},
		{"size": Vector2(outer_x, ground_half_depth * 2.0), "center": Vector2(-side_center_x, 0.0)},
		{"size": Vector2(outer_x, ground_half_depth * 2.0), "center": Vector2(side_center_x, 0.0)}
	]

	var ground_geometry := SurfaceTool.new()
	ground_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	if building_shape == "Circle":
		# Fill the space between the real circular footprint and the surrounding
		# rectangular worksite ground, without leaving corner gaps.
		var radius := CircularBuildingWarpScript.get_shell_radius(building_size)
		# Fill only the four corner wedges between the circular shell and its
		# bounding square; the four outer ground strips continue beyond that square.
		var half_width := ground_half_width
		var half_depth := ground_half_depth
		var ring_segments := 128
		for segment_index in range(ring_segments):
			var angle_a := TAU * float(segment_index) / float(ring_segments)
			var angle_b := TAU * float(segment_index + 1) / float(ring_segments)
			var direction_a := Vector2(cos(angle_a), sin(angle_a))
			var direction_b := Vector2(cos(angle_b), sin(angle_b))
			var distance_a := minf(
				half_width / maxf(0.0001, absf(direction_a.x)),
				half_depth / maxf(0.0001, absf(direction_a.y))
			)
			var distance_b := minf(
				half_width / maxf(0.0001, absf(direction_b.x)),
				half_depth / maxf(0.0001, absf(direction_b.y))
			)
			var inner_a := direction_a * radius
			var inner_b := direction_b * radius
			var outer_a := direction_a * distance_a
			var outer_b := direction_b * distance_b
			ground_geometry.add_vertex(Vector3(inner_a.x, 0.0, inner_a.y))
			ground_geometry.add_vertex(Vector3(outer_b.x, 0.0, outer_b.y))
			ground_geometry.add_vertex(Vector3(outer_a.x, 0.0, outer_a.y))
			ground_geometry.add_vertex(Vector3(inner_a.x, 0.0, inner_a.y))
			ground_geometry.add_vertex(Vector3(inner_b.x, 0.0, inner_b.y))
			ground_geometry.add_vertex(Vector3(outer_b.x, 0.0, outer_b.y))
	var ground_body := StaticBody3D.new()
	ground_body.name = "TestFactoryGroundCollider"
	ground_body.position.y = -0.5

	for region_index in range(ground_regions.size()):
		var region: Dictionary = ground_regions[region_index]
		var region_size: Vector2 = region["size"]
		var region_center: Vector2 = region["center"]

		var section_mesh := PlaneMesh.new()
		section_mesh.size = region_size
		section_mesh.subdivide_width = 1
		section_mesh.subdivide_depth = 1
		ground_geometry.append_from(
			section_mesh,
			0,
			Transform3D(Basis.IDENTITY, Vector3(region_center.x, 0.0, region_center.y))
		)

		var ground_collision := CollisionShape3D.new()
		ground_collision.name = "TestFactoryGroundCollision_%02d" % (region_index + 1)
		ground_collision.position = Vector3(region_center.x, 0.0, region_center.y)
		var ground_shape := BoxShape3D.new()
		ground_shape.size = Vector3(region_size.x, 1.0, region_size.y)
		ground_collision.shape = ground_shape
		ground_body.add_child(ground_collision)

	ground_geometry.generate_normals()
	ground_geometry.index()
	var ground_mesh := ground_geometry.commit()
	if ground_mesh == null or ground_mesh.get_surface_count() != 1:
		push_error("[TestFactory] Ground perimeter mesh could not be generated.")
		return
	floor_visual.mesh = ground_mesh
	if building_shape == "Circle":
		var circular_ground_collision := CollisionShape3D.new()
		circular_ground_collision.name = "CircularWorksiteGroundCollision"
		circular_ground_collision.position.y = 0.5
		circular_ground_collision.shape = ground_mesh.create_trimesh_shape()
		ground_body.add_child(circular_ground_collision)

	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("#69735F")
	floor_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	floor_material.roughness = 1.0
	floor_visual.material_override = floor_material
	floor_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	floor_visual.set_meta("texture_count", 0)
	floor_visual.set_meta("ground_section_count", ground_regions.size())
	floor_visual.set_meta("building_footprint_excluded", true)
	floor_visual.set_meta("ground_surface_height_metres", 0.0)
	add_child(floor_visual)
	add_child(ground_body)



func _build_environment() -> void:
	var world_environment := WorldEnvironment.new()
	world_environment.name = "TestFactoryWorldEnvironment"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#527DA2")
	sky_material.sky_horizon_color = Color("#B8CDD6")
	sky_material.sky_curve = 0.18
	sky_material.ground_bottom_color = Color("#465347")
	sky_material.ground_horizon_color = Color("#AAB7A6")
	sky_material.ground_curve = 0.12
	sky_material.energy_multiplier = 0.85
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.55
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_environment.environment = environment
	world_environment.set_meta("texture_count", 0)
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.name = "TestFactorySun"
	sun.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sun.light_color = Color("#FFF1D9")
	sun.light_energy = 0.85
	sun.shadow_enabled = false
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.set_meta("shadow_enabled", false)
	add_child(sun)


func _get_building_front_edge_metres() -> float:
	return CircularBuildingWarpScript.get_shell_radius(building_size) if building_shape == "Circle" else building_size.y * 0.5


func _update_entrance_approach_positions() -> void:
	var approach_z := _get_building_front_edge_metres() + 4.0
	var approach := find_child("TestFactoryEntranceApproach", true, false) as Node3D
	if is_instance_valid(approach):
		approach.position.z = approach_z
	for guide_name in ["EntranceApproachGuide_Left", "EntranceApproachGuide_Right"]:
		var guide := find_child(guide_name, true, false) as Node3D
		if is_instance_valid(guide):
			guide.position.z = approach_z


func _build_entrance_approach() -> void:
	var approach := MeshInstance3D.new()
	approach.name = "TestFactoryEntranceApproach"
	var approach_mesh := PlaneMesh.new()
	approach_mesh.size = Vector2(8.0, 8.0)
	approach.mesh = approach_mesh
	approach.position = Vector3(0.0, 0.012, _get_building_front_edge_metres() + 4.0)
	var approach_material := StandardMaterial3D.new()
	approach_material.albedo_color = Color("#858A83")
	approach_material.roughness = 1.0
	approach.material_override = approach_material
	approach.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	approach.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(approach)

	var marker_material := StandardMaterial3D.new()
	marker_material.albedo_color = Color("#D8D3B8")
	marker_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for side in [-1.0, 1.0]:
		var marker := MeshInstance3D.new()
		marker.name = "EntranceApproachGuide_%s" % ("Left" if side < 0.0 else "Right")
		var marker_mesh := BoxMesh.new()
		marker_mesh.size = Vector3(0.10, 0.018, 7.0)
		marker.mesh = marker_mesh
		marker.position = Vector3(side * 3.35, 0.026, _get_building_front_edge_metres() + 4.0)
		marker.material_override = marker_material
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(marker)


func _apply_building_space_planar_uvs(source_mesh: ArrayMesh) -> ArrayMesh:
	if source_mesh == null:
		return null
	var mapped_mesh := ArrayMesh.new()
	for surface_index in range(source_mesh.get_surface_count()):
		var surface_arrays: Array = source_mesh.surface_get_arrays(surface_index)
		var vertices: PackedVector3Array = surface_arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = surface_arrays[Mesh.ARRAY_NORMAL]
		if vertices.is_empty():
			push_error("[TestFactory] Stage 5.7 could not map an empty mesh surface.")
			return source_mesh
		# Some combined surfaces (notably appended POP/fixture arrays) arrive
		# without normals even though their triangle data is valid. Generate
		# per-vertex normals here instead of abandoning UV mapping for the
		# entire mesh.
		if normals.size() != vertices.size():
			normals.resize(vertices.size())
			for vertex_index in range(normals.size()):
				normals[vertex_index] = Vector3.ZERO
			var indices: PackedInt32Array = surface_arrays[Mesh.ARRAY_INDEX]
			var triangle_count := floori(float(indices.size()) / 3.0) if not indices.is_empty() else floori(float(vertices.size()) / 3.0)
			for triangle_index in range(triangle_count):
				var index_a := int(indices[triangle_index * 3]) if not indices.is_empty() else triangle_index * 3
				var index_b := int(indices[triangle_index * 3 + 1]) if not indices.is_empty() else triangle_index * 3 + 1
				var index_c := int(indices[triangle_index * 3 + 2]) if not indices.is_empty() else triangle_index * 3 + 2
				if index_a >= vertices.size() or index_b >= vertices.size() or index_c >= vertices.size():
					continue
				var face_normal := (vertices[index_b] - vertices[index_a]).cross(vertices[index_c] - vertices[index_a]).normalized()
				if face_normal.length_squared() <= 0.000001:
					continue
				normals[index_a] += face_normal
				normals[index_b] += face_normal
				normals[index_c] += face_normal
			for vertex_index in range(normals.size()):
				if normals[vertex_index].length_squared() <= 0.000001:
					normals[vertex_index] = Vector3.UP
				else:
					normals[vertex_index] = normals[vertex_index].normalized()
			surface_arrays[Mesh.ARRAY_NORMAL] = normals
		var uv_coordinates := PackedVector2Array()
		uv_coordinates.resize(vertices.size())
		for vertex_index in range(vertices.size()):
			var vertex: Vector3 = vertices[vertex_index]
			var surface_normal: Vector3 = normals[vertex_index].abs()
			var uv: Vector2
			if surface_normal.y >= surface_normal.x and surface_normal.y >= surface_normal.z:
				uv = Vector2(vertex.x, vertex.z)
			elif surface_normal.x >= surface_normal.z:
				uv = Vector2(vertex.z, vertex.y)
			else:
				uv = Vector2(vertex.x, vertex.y)
			uv_coordinates[vertex_index] = uv
		surface_arrays[Mesh.ARRAY_TEX_UV] = uv_coordinates
		mapped_mesh.add_surface_from_arrays(
			source_mesh.surface_get_primitive_type(surface_index), surface_arrays
		)
		var surface_material := source_mesh.surface_get_material(surface_index)
		if surface_material != null:
			mapped_mesh.surface_set_material(surface_index, surface_material)
	return mapped_mesh


func _create_stage_5_1_exterior_concrete_material() -> StandardMaterial3D:
	if _stage_5_1_exterior_concrete_material != null:
		return _stage_5_1_exterior_concrete_material

	# One compact, generated luminance map gives the whole combined shell a
	# restrained cast-concrete grain without adding imported assets or extra batches.
	var concrete_image := Image.create(128, 128, false, Image.FORMAT_L8)
	var broad_noise := FastNoiseLite.new()
	broad_noise.seed = 5101
	broad_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	broad_noise.frequency = 0.035
	var fine_noise := FastNoiseLite.new()
	fine_noise.seed = 5102
	fine_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	fine_noise.frequency = 0.22
	var aggregate_noise := FastNoiseLite.new()
	aggregate_noise.seed = 5103
	aggregate_noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	aggregate_noise.frequency = 0.42

	for y in range(128):
		for x in range(128):
			var broad_grain := broad_noise.get_noise_2d(float(x), float(y))
			var fine_grain := fine_noise.get_noise_2d(float(x), float(y))
			var aggregate := aggregate_noise.get_noise_2d(float(x), float(y))
			var luminance := clampf(0.91 + broad_grain * 0.045 + fine_grain * 0.022 + aggregate * 0.010, 0.82, 1.03)
			concrete_image.set_pixel(x, y, Color(luminance, luminance, luminance, 1.0))

	concrete_image.generate_mipmaps()
	_stage_5_1_exterior_concrete_texture = ImageTexture.create_from_image(concrete_image)

	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#C4C1B8")
	material.albedo_texture = _stage_5_1_exterior_concrete_texture
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.roughness = 0.94
	material.metallic = 0.0
	material.uv1_triplanar = false
	material.uv1_scale = Vector3(0.38, 0.38, 0.38)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_stage_5_1_exterior_concrete_material = material
	return _stage_5_1_exterior_concrete_material


func _sample_seamless_wall_noise(noise: FastNoiseLite, x: float, y: float, tile_size: float) -> float:
	# Blend translated noise samples across both image edges. Values and slopes meet
	# at the repeat boundary, so the generated plaster does not show a tiled seam.
	var blend_x := clampf(x / tile_size, 0.0, 1.0)
	var blend_y := clampf(y / tile_size, 0.0, 1.0)
	blend_x = blend_x * blend_x * (3.0 - 2.0 * blend_x)
	blend_y = blend_y * blend_y * (3.0 - 2.0 * blend_y)

	var top_left: float = noise.get_noise_2d(x, y)
	var top_right: float = noise.get_noise_2d(x - tile_size, y)
	var bottom_left: float = noise.get_noise_2d(x, y - tile_size)
	var bottom_right: float = noise.get_noise_2d(x - tile_size, y - tile_size)
	var top_edge := lerpf(top_left, top_right, blend_x)
	var bottom_edge := lerpf(bottom_left, bottom_right, blend_x)
	return lerpf(top_edge, bottom_edge, blend_y)



func _sample_seamless_floor_noise(noise: FastNoiseLite, x: float, y: float, tile_size: float) -> float:
	var blend_x := clampf(x / tile_size, 0.0, 1.0)
	var blend_y := clampf(y / tile_size, 0.0, 1.0)
	blend_x = blend_x * blend_x * (3.0 - 2.0 * blend_x)
	blend_y = blend_y * blend_y * (3.0 - 2.0 * blend_y)
	var top_left: float = noise.get_noise_2d(x, y)
	var top_right: float = noise.get_noise_2d(x - tile_size, y)
	var bottom_left: float = noise.get_noise_2d(x, y - tile_size)
	var bottom_right: float = noise.get_noise_2d(x - tile_size, y - tile_size)
	var top_edge := lerpf(top_left, top_right, blend_x)
	var bottom_edge := lerpf(bottom_left, bottom_right, blend_x)
	return lerpf(top_edge, bottom_edge, blend_y)


func _create_stage_5_5_interior_ceiling_material() -> StandardMaterial3D:
	if _stage_5_5_interior_ceiling_material != null:
		return _stage_5_5_interior_ceiling_material
	if _stage_5_5_interior_ceiling_texture == null:
		# Seamless low-contrast mineral grain gives the ceiling a premium, matte finish
		# without imported maps or high-frequency noise that shimmers on mobile devices.
		var ceiling_image := Image.create(INTERIOR_CEILING_TEXTURE_SIZE, INTERIOR_CEILING_TEXTURE_SIZE, false, Image.FORMAT_L8)
		var broad_noise := FastNoiseLite.new()
		broad_noise.seed = 5501
		broad_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
		broad_noise.frequency = 0.032
		var fine_noise := FastNoiseLite.new()
		fine_noise.seed = 5502
		fine_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
		fine_noise.frequency = 0.16

		for y in range(INTERIOR_CEILING_TEXTURE_SIZE):
			for x in range(INTERIOR_CEILING_TEXTURE_SIZE):
				var broad_grain: float = _sample_seamless_wall_noise(
					broad_noise, float(x), float(y), float(INTERIOR_CEILING_TEXTURE_SIZE))
				var fine_grain: float = _sample_seamless_wall_noise(
					fine_noise, float(x), float(y), float(INTERIOR_CEILING_TEXTURE_SIZE))
				var luminance := clampf(0.992 + broad_grain * 0.005 + fine_grain * 0.002, 0.982, 1.0)
				ceiling_image.set_pixel(x, y, Color(luminance, luminance, luminance, 1.0))

		ceiling_image.generate_mipmaps()
		_stage_5_5_interior_ceiling_texture = ImageTexture.create_from_image(ceiling_image)

	var material := StandardMaterial3D.new()
	material.albedo_color = DEFAULT_POP_CEILING_COLOR
	material.albedo_texture = _stage_5_5_interior_ceiling_texture
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.roughness = 0.94
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.uv1_triplanar = false
	material.uv1_scale = Vector3.ONE * (1.0 / 2.4)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_stage_5_5_interior_ceiling_material = material
	return _stage_5_5_interior_ceiling_material


func _create_stage_5_4_interior_wall_material() -> StandardMaterial3D:
	if _stage_5_4_interior_wall_material != null:
		return _stage_5_4_interior_wall_material
	if _stage_5_4_interior_wall_texture == null:
		# Low-contrast broad and fine grain gives the plaster a mineral, hand-finished read
		# without noisy mottling or imported assets.
		var wall_image := Image.create(INTERIOR_WALL_TEXTURE_SIZE, INTERIOR_WALL_TEXTURE_SIZE, false, Image.FORMAT_L8)
		var broad_noise := FastNoiseLite.new()
		broad_noise.seed = 5401
		broad_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
		broad_noise.frequency = 0.035
		var fine_noise := FastNoiseLite.new()
		fine_noise.seed = 5402
		fine_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
		fine_noise.frequency = 0.22

		for y in range(INTERIOR_WALL_TEXTURE_SIZE):
			for x in range(INTERIOR_WALL_TEXTURE_SIZE):
				var broad_grain: float = _sample_seamless_wall_noise(
					broad_noise, float(x), float(y), float(INTERIOR_WALL_TEXTURE_SIZE))
				var fine_grain: float = _sample_seamless_wall_noise(
					fine_noise, float(x), float(y), float(INTERIOR_WALL_TEXTURE_SIZE))
				var luminance := clampf(0.94 + broad_grain * 0.035 + fine_grain * 0.012, 0.86, 1.01)
				wall_image.set_pixel(x, y, Color(luminance, luminance, luminance, 1.0))

		wall_image.generate_mipmaps()
		_stage_5_4_interior_wall_texture = ImageTexture.create_from_image(wall_image)

	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#E5E1D8")
	material.albedo_texture = _stage_5_4_interior_wall_texture
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.roughness = 0.93
	material.metallic = 0.0
	material.uv1_triplanar = false
	material.uv1_scale = Vector3.ONE * (1.0 / 1.25)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_stage_5_4_interior_wall_material = material
	return _stage_5_4_interior_wall_material


func _create_stage_5_3_floor_structure_material(selected_color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = selected_color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.roughness = ROOM_FLOOR_ROUGHNESS
	material.metallic = 0.0
	return material


func _create_stage_5_3_floor_material(
	selected_color: Color,
	roughness_value: float,
	pattern_name: String = DEFAULT_FLOOR_DESIGN
) -> ShaderMaterial:
	if not VALID_FLOOR_DESIGNS.has(pattern_name):
		pattern_name = DEFAULT_FLOOR_DESIGN
	var color_key := selected_color.to_html(false).to_upper()
	var cache_key := "%s|%s|%.3f" % [pattern_name, color_key, roughness_value]
	if _stage_5_3_floor_material_cache.has(cache_key):
		return _stage_5_3_floor_material_cache[cache_key] as ShaderMaterial

	if _stage_5_3_floor_pattern_shader == null:
		_stage_5_3_floor_pattern_shader = Shader.new()
		_stage_5_3_floor_pattern_shader.code = FLOOR_PATTERN_SHADER_CODE

	var profile := _get_stage_5_3_floor_pattern_profile(pattern_name)
	var repeat_width := maxf(0.1, float(profile.get("width", FLOOR_TILE_SIZE_METRES)))
	var repeat_depth := maxf(0.1, float(profile.get("depth", FLOOR_TILE_SIZE_METRES)))
	var material := ShaderMaterial.new()
	material.shader = _stage_5_3_floor_pattern_shader
	material.set_shader_parameter("floor_pattern_texture", _get_stage_5_3_floor_pattern_texture(pattern_name))
	material.set_shader_parameter("floor_base_color", selected_color)
	material.set_shader_parameter(
		"tile_uv_scale",
		Vector2(1.0 / repeat_width, 1.0 / repeat_depth)
	)
	material.set_shader_parameter("surface_roughness", roughness_value)

	if _stage_5_3_floor_material_cache.size() >= 36:
		_stage_5_3_floor_material_cache.clear()
	_stage_5_3_floor_material_cache[cache_key] = material
	return material


func _get_stage_5_3_floor_pattern_profile(pattern_name: String) -> Dictionary:
	match pattern_name:
		"Straight Lay":
			return {"width": 1.6, "depth": 0.8, "cells_x": 1.0, "cells_y": 1.0}
		"Brick Bond":
			return {"width": 3.2, "depth": 1.6, "cells_x": 2.0, "cells_y": 2.0}
		"Diagonal Grid":
			return {"width": 1.6, "depth": 1.6, "cells_x": 2.0, "cells_y": 2.0}
		"Herringbone":
			return {"width": 3.2, "depth": 3.2, "cells_x": 4.0, "cells_y": 4.0}
		"Chevron":
			return {"width": 3.2, "depth": 3.2, "cells_x": 4.0, "cells_y": 4.0}
		"Basket Weave":
			return {"width": 1.6, "depth": 1.6, "cells_x": 2.0, "cells_y": 2.0}
		"Versailles Pattern":
			return {"width": 3.2, "depth": 3.2, "cells_x": 4.0, "cells_y": 4.0}
		"Hexagonal":
			return {"width": 1.6, "depth": 1.6, "cells_x": 2.0, "cells_y": 2.0}
		_:
			return {"width": 0.8, "depth": 0.8, "cells_x": 1.0, "cells_y": 1.0}


func _floor_pattern_repeat_distance(value: float, period: float = 1.0) -> float:
	var wrapped := fposmod(value, period)
	return minf(wrapped, period - wrapped)


func _get_floor_pattern_joint_distance(pattern_name: String, u: float, v: float) -> float:
	var local_v := fposmod(v, 1.0)
	match pattern_name:
		"Seamless":
			return 1.0
		"Brick Bond":
			var row_index := floori(v)
			var row_offset := 0.5 if row_index % 2 != 0 else 0.0
			return minf(
				_floor_pattern_repeat_distance(u + row_offset),
				_floor_pattern_repeat_distance(v)
			)
		"Diagonal Grid":
			var diagonal_a := _floor_pattern_repeat_distance(u + v)
			var diagonal_b := _floor_pattern_repeat_distance(u - v)
			return minf(diagonal_a, diagonal_b)
		"Herringbone":
			var row_index := floori(v)
			var stagger := 0.5 if row_index % 2 != 0 else 0.0
			var plank_u := fposmod(u + stagger, 1.0)
			var plank_v := local_v
			var long_joint := absf(plank_u - plank_v) * 0.70710678
			var end_joint := minf(
				_floor_pattern_repeat_distance(plank_u),
				_floor_pattern_repeat_distance(plank_v)
			)
			return minf(long_joint, end_joint)
		"Chevron":
			var chevron_phase := fposmod(v, 2.0)
			var chevron_wave := absf(chevron_phase - 1.0)
			var chevron_edge := _floor_pattern_repeat_distance(u - chevron_wave) * 0.70710678
			var chevron_row_joint := _floor_pattern_repeat_distance(v, 2.0)
			return minf(chevron_edge, chevron_row_joint)
		"Basket Weave":
			var block_x := floori(u)
			var block_y := floori(v)
			var vertical_joint := _floor_pattern_repeat_distance(u)
			var horizontal_joint := _floor_pattern_repeat_distance(v)
			if (block_x + block_y) % 2 == 0:
				horizontal_joint = minf(horizontal_joint, _floor_pattern_repeat_distance(v - 0.5))
			else:
				vertical_joint = minf(vertical_joint, _floor_pattern_repeat_distance(u - 0.5))
			return minf(vertical_joint, horizontal_joint)
		"Versailles Pattern":
			var vertical_joint := _floor_pattern_repeat_distance(u)
			var horizontal_joint := _floor_pattern_repeat_distance(v)
			var module_x := floori(u / 2.0)
			var module_y := floori(v / 2.0)
			if module_x % 2 == 0:
				vertical_joint = minf(vertical_joint, _floor_pattern_repeat_distance(u - 0.5))
			if module_y % 2 != 0:
				horizontal_joint = minf(horizontal_joint, _floor_pattern_repeat_distance(v - 0.5))
			return minf(vertical_joint, horizontal_joint)
		"Hexagonal":
			var horizontal_joint := _floor_pattern_repeat_distance(v)
			var diagonal_left := _floor_pattern_repeat_distance(u * 0.5 + v)
			var diagonal_right := _floor_pattern_repeat_distance(u * 0.5 - v)
			return minf(horizontal_joint, minf(diagonal_left, diagonal_right) * 0.8660254)
		_:
			return minf(
				_floor_pattern_repeat_distance(u),
				_floor_pattern_repeat_distance(v)
			)


func _get_stage_5_3_floor_pattern_texture(pattern_name: String) -> Texture2D:
	if not VALID_FLOOR_DESIGNS.has(pattern_name):
		pattern_name = DEFAULT_FLOOR_DESIGN
	if _stage_5_3_floor_pattern_textures.has(pattern_name):
		return _stage_5_3_floor_pattern_textures[pattern_name] as Texture2D

	var profile := _get_stage_5_3_floor_pattern_profile(pattern_name)
	var repeat_x := float(profile.get("cells_x", 1.0))
	var repeat_y := float(profile.get("cells_y", 1.0))
	var floor_image := Image.create(FLOOR_TILE_TEXTURE_SIZE, FLOOR_TILE_TEXTURE_SIZE, false, Image.FORMAT_L8)
	var broad_noise := FastNoiseLite.new()
	broad_noise.seed = 5301
	broad_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	broad_noise.frequency = 0.035
	var fine_noise := FastNoiseLite.new()
	fine_noise.seed = 5302
	fine_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	fine_noise.frequency = 0.19

	for y in range(FLOOR_TILE_TEXTURE_SIZE):
		for x in range(FLOOR_TILE_TEXTURE_SIZE):
			var u := float(x) / float(FLOOR_TILE_TEXTURE_SIZE) * repeat_x
			var v := float(y) / float(FLOOR_TILE_TEXTURE_SIZE) * repeat_y
			var broad_grain := _sample_seamless_floor_noise(broad_noise, float(x), float(y), float(FLOOR_TILE_TEXTURE_SIZE))
			var fine_grain := _sample_seamless_floor_noise(fine_noise, float(x), float(y), float(FLOOR_TILE_TEXTURE_SIZE))
			var luminance := clampf(0.94 + broad_grain * 0.030 + fine_grain * 0.012, 0.86, 1.02)
			var joint_distance := _get_floor_pattern_joint_distance(pattern_name, u, v)
			if joint_distance < 0.006:
				var joint_strength := clampf(1.0 - joint_distance / 0.006, 0.0, 1.0)
				luminance = lerpf(luminance, 0.58, joint_strength)
			elif joint_distance < 0.014:
				var bevel_strength := 1.0 - (joint_distance - 0.006) / 0.008
				luminance = lerpf(luminance, 0.84, bevel_strength * 0.38)
			floor_image.set_pixel(x, y, Color(luminance, luminance, luminance, 1.0))

	floor_image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(floor_image)
	_stage_5_3_floor_pattern_textures[pattern_name] = texture
	return texture



func _create_stage_5_2_secondary_concrete_material() -> StandardMaterial3D:
	if _stage_5_2_secondary_concrete_material != null:
		return _stage_5_2_secondary_concrete_material
	var material := _create_stage_5_1_exterior_concrete_material().duplicate() as StandardMaterial3D
	material.albedo_color = Color("#AAA89F")
	material.roughness = 0.94
	material.metallic = 0.0
	_stage_5_2_secondary_concrete_material = material
	return _stage_5_2_secondary_concrete_material


func _create_stage_5_2_graphite_facade_material() -> StandardMaterial3D:
	if _stage_5_2_graphite_facade_material != null:
		return _stage_5_2_graphite_facade_material
	var material := _create_stage_5_1_exterior_concrete_material().duplicate() as StandardMaterial3D
	material.albedo_color = Color("#343B40")
	material.roughness = 0.84
	material.metallic = 0.0
	_stage_5_2_graphite_facade_material = material
	return _stage_5_2_graphite_facade_material


func _get_skyscraper_curtainwall_column_count(facade_width: float) -> int:
	return maxi(1, roundi(facade_width / CURTAINWALL_TILE_PITCH_METRES))


func _get_skyscraper_curtainwall_row_count() -> int:
	var total_height := float(floor_count) * FLOOR_TO_FLOOR_HEIGHT
	return maxi(1, roundi(total_height / CURTAINWALL_TILE_PITCH_METRES))


func _get_skyscraper_curtainwall_panel_count() -> int:
	var long_columns := _get_skyscraper_curtainwall_column_count(building_size.x)
	var short_columns := _get_skyscraper_curtainwall_column_count(building_size.y)
	return _get_skyscraper_curtainwall_row_count() * 2 * (long_columns + short_columns)


func _get_factory_facade_component_label() -> String:
	if building_body_type == "Skyscraper Body":
		return "GLASS MODULES: %d" % _get_skyscraper_curtainwall_panel_count()
	return "WINDOWS: %d" % window_opening_count


func _get_skyscraper_curtainwall_profile_name() -> String:
	return "opaque_reflective_blue_architectural_glass_shared_across_all_buildings"


func _create_skyscraper_curtainwall_material() -> ShaderMaterial:
	# Fixed blue curtain-wall panels and operable awning panes share one
	# reflective blue-glass resource. Graphite mullions remain separate.
	return SkyscraperFacadeBuilder.create_skyscraper_blue_glass_material()


func _create_conventional_vision_glass_material() -> ShaderMaterial:
	return SkyscraperFacadeBuilder.create_vision_glass_material()


func _create_black_door_glass_material() -> ShaderMaterial:
	# Door glazing gets its own material instance so the window, curtain-wall,
	# balcony guard and balcony-door glass remain on the shared blue standard.
	var shared_glass := _create_conventional_vision_glass_material()
	if shared_glass == null or shared_glass.shader == null:
		return null
	var material := shared_glass.duplicate() as ShaderMaterial
	if material == null:
		return null
	material.resource_name = "DigitalWorldBlackReflectiveDoorGlass"
	material.set_shader_parameter("base_tint", Color("#11161C"))
	material.set_shader_parameter("reflected_sky_tint", Color("#59636E"))
	material.set_shader_parameter("surface_roughness", 0.16)
	material.set_shader_parameter("surface_metallic", 0.24)
	material.set_shader_parameter("specular_strength", 0.88)
	material.set_shader_parameter("fresnel_strength", 0.42)
	material.set_shader_parameter("module_grid_enabled", false)
	material.set_meta("door_glass_material_profile", "black_reflective_opaque_architectural_door_glass")
	material.set_meta("door_glass_base_tint", "#11161C")
	return material


func _get_building_glass_color() -> Color:
	return DARK_REFLECTIVE_GLASS_COLOR


func _get_building_glass_profile_name() -> String:
	return "opaque_reflective_blue_architectural_glass_shared_across_all_buildings"


func _create_building_glass_material() -> ShaderMaterial:
	# Keep this compatibility helper routed through the one shared architectural
	# glazing resource. Never create a separate high-metallic glass material.
	return _create_conventional_vision_glass_material()


func _build_test_factory_building() -> void:
	window_data.clear()
	window_panel_multimesh = null
	window_glass_multimesh = null
	window_interaction_area = null
	window_collision_shapes.clear()
	window_interaction_shapes.clear()
	window_open_states.clear()
	window_collision_exclusions.clear()
	window_progress.clear()
	window_tweens.clear()
	for old_awning_tween in skyscraper_awning_window_tweens.values():
		if old_awning_tween is Tween and (old_awning_tween as Tween).is_running():
			(old_awning_tween as Tween).kill()
	skyscraper_awning_window_data.clear()
	skyscraper_awning_window_base_transforms.clear()
	skyscraper_awning_window_transforms.clear()
	skyscraper_awning_window_glass_multimesh = null
	skyscraper_awning_window_hardware_multimesh = null
	skyscraper_awning_window_collision_shapes.clear()
	skyscraper_awning_window_interaction_shapes.clear()
	skyscraper_awning_window_interaction_area = null
	skyscraper_awning_window_open_states.clear()
	skyscraper_awning_window_progress.clear()
	skyscraper_awning_window_tweens.clear()
	balcony_data.clear()
	balcony_door_open_states.clear()
	balcony_door_progress.clear()
	balcony_door_tweens.clear()
	balcony_door_moving_panel_indices.clear()
	balcony_door_slide_directions.clear()
	balcony_door_collision_shapes.clear()
	balcony_door_interaction_shapes.clear()
	balcony_door_multimesh = null
	balcony_door_interaction_area = null
	balcony_data = _create_balcony_layout()
	if building_body_type == "Skyscraper Body":
		skyscraper_awning_window_data = _get_skyscraper_awning_window_records()
	window_opening_count = _get_planned_window_opening_count()
	set_meta("window_opening_count", window_opening_count)
	var building := Node3D.new()
	building.name = "TestBuilding01"
	building.set_meta("building_id", "test_building_01")
	building.set_meta("footprint_metres", building_size)
	building.set_meta("footprint_width_metres", building_size.x)
	building.set_meta("footprint_depth_metres", building_size.y)
	building.set_meta("building_shape", building_shape)
	building.set_meta("circular_footprint_enabled", false)
	building.set_meta("circular_central_void", false)
	building.set_meta("building_shape_geometry_profile", "orthogonal_square_footprint")
	building.set_meta("map_dimensions_metres", map_size)
	building.set_meta("floor_count", floor_count)
	var building_floor_features := BuildingEngineScript.get_floor_function_availability(floor_count)
	building.set_meta("floor_function_availability", building_floor_features.duplicate(true))
	building.set_meta("stair_system_available", bool(building_floor_features["stairs"]))
	building.set_meta("elevator_system_available", bool(building_floor_features["elevators"]))
	building.set_meta("automatic_roof_available", bool(building_floor_features["roof"]))
	building.set_meta("skyscraper_body_available", bool(building_floor_features["skyscraper_body"]))
	building.set_meta("minimum_vertical_access_depth_metres", get_minimum_vertical_access_depth_metres(floor_count))
	building.set_meta("floor_to_floor_height_metres", FLOOR_TO_FLOOR_HEIGHT)
	building.set_meta("floor_slab_thickness_metres", FLOOR_SLAB_THICKNESS)
	building.set_meta("pop_suspended_ceiling_drop_metres", POP_SUSPENDED_CEILING_DROP_METRES)
	building.set_meta("pop_surface_inset_metres", POP_UNDERSIDE_SURFACE_INSET_METRES)
	building.set_meta("pop_profile_edge_drop_metres", POP_PROFILE_EDGE_DROP_METRES)
	building.set_meta("pop_wall_head_datum_drop_metres", POP_SUSPENDED_CEILING_DROP_METRES + POP_UNDERSIDE_SURFACE_INSET_METRES + POP_PROFILE_EDGE_DROP_METRES)
	building.set_meta("total_height_metres", building_total_height)
	building.set_meta("rooms_per_floor", rooms_per_floor)
	building.set_meta("room_door_type", room_door_type)
	building.set_meta("door_design", door_design)
	building.set_meta("room_door_design", door_design)
	building.set_meta("building_body_type", building_body_type)
	building.set_meta("building_body_geometry_profile", "unitised_highrise_opaque_vision_glass_curtainwall_with_uniform_shared_facade_panel_finish_and_integrated_mullions" if building_body_type == "Skyscraper Body" else "conventional_perimeter_wall_and_floor_slab_shell")
	building.set_meta("conventional_shell_visual_enabled", building_body_type == "Conventional Body")
	building.set_meta("skyscraper_curtain_wall_enabled", building_body_type == "Skyscraper Body")
	building.set_meta("skyscraper_body_architecture_profile", "continuous_opaque_vision_glass_curtainwall_with_uniform_shared_facade_panel_finish_and_integrated_satin_graphite_mullions" if building_body_type == "Skyscraper Body" else "conventional_punched_window_masonry_shell")
	building.set_meta("skyscraper_body_minimum_floor_count", MIN_SKYSCRAPER_FLOOR_COUNT)
	building.set_meta("balcony_enabled", balcony_enabled)
	building.set_meta("balcony_density", balcony_density)
	building.set_meta("balcony_floor_indices", _get_balcony_floor_indices())
	building.set_meta("balcony_level_count", _get_balcony_floor_indices().size())
	building.set_meta("balcony_count", balcony_data.size())
	building.set_meta("balcony_door_count", balcony_data.size())
	building.set_meta("window_opening_count", window_opening_count)
	building.set_meta("balcony_engine_generated_from_floor_count", true)
	building.set_meta("building_engine_glazing_profile", "opaque_reflective_blue_architectural_glass_shared_across_all_buildings")
	building.set_meta("front_entry_door_type", room_door_type)
	building.set_meta("front_entry_door_design", door_design)
	building.set_meta("exterior_paint_color", "#" + exterior_paint_color.to_html(false).to_upper())
	building.set_meta("interior_paint_color", "#" + interior_paint_color.to_html(false).to_upper())
	building.set_meta("floor_design", floor_design)
	building.set_meta("floor_color", "#" + floor_color.to_html(false).to_upper())
	building.set_meta("ceiling_design", ceiling_design)
	building.set_meta("building_engine_ceiling_design", ceiling_design)
	building.set_meta("pop_ceiling_color", "#" + DEFAULT_POP_CEILING_COLOR.to_html(false).to_upper())
	building.set_meta("building_engine_floor_design", floor_design)
	building.set_meta("building_engine_floor_color", "#" + floor_color.to_html(false).to_upper())
	building.set_meta("first_floor_room_count", rooms_per_floor)
	building.set_meta("total_room_shells", total_room_count)
	building.set_meta("merged_entrance_room_count", 1)
	building.set_meta("merged_entrance_room_partition_removed", true)
	building.set_meta("merged_entrance_room_width_metres", _get_main_lobby_width_metres())
	building.set_meta("merged_entrance_room_depth_metres", building_size.y * 0.5 - 1.8)
	building.set_meta("merged_entrance_room_layout", "first_floor_positive_z_central_pair")
	building.set_meta("window_opening_count", window_opening_count)
	building.set_meta("window_room_ownership_enforced", building_body_type == "Conventional Body")
	building.set_meta("skyscraper_awning_window_count", skyscraper_awning_window_data.size())
	building.set_meta("skyscraper_awning_window_room_ownership_enforced", building_body_type == "Skyscraper Body")
	building.set_meta("skyscraper_awning_window_opening_style", "top_hung_outward_opening_awning")
	building.set_meta("skyscraper_awning_window_exterior_signature_when_closed", "indistinguishable_from_adjacent_shared_facade_panels")
	building.set_meta("skyscraper_window_panel_role", "full_size_operable_shared_facade_panel")
	building.set_meta("skyscraper_window_panels_match_grid_cell_dimensions", true)
	building.set_meta("skyscraper_window_panels_share_facade_material", true)
	building.set_meta("skyscraper_window_panels_have_distinct_exterior_finish", false)
	building.set_meta("skyscraper_window_panels_replace_static_glass", true)
	building.set_meta("skyscraper_window_static_glass_overlap_count", 0)
	building.set_meta("skyscraper_awning_window_hardware_side", "interior_only")
	building.set_meta("window_room_owner_count", 0)
	building.set_meta("window_room_coverage_complete", false)
	building.set_meta("window_room_minimum_windows_per_room", 0)
	building.set_meta("room_vision_glass_coverage_owner_count", 0)
	building.set_meta("room_vision_glass_coverage_complete", false)
	building.set_meta("room_vision_glass_coverage_profile", "none")
	building.set_meta("room_sizing_mode", "automatic_from_building_width_depth_and_selected_room_count")
	building.set_meta("room_dimensions_auto_calculated", true)
	building.set_meta("calculated_room_depth_metres", building_size.y * 0.5 - CORRIDOR_HALF_WIDTH - 0.2)
	building.set_meta("calculated_rear_room_depth_metres",
		building_size.y * 0.5 - CORRIDOR_HALF_WIDTH - 0.2)
	var calculated_room_widths: Array[float] = []
	for room_floor_index in range(floor_count):
		for room_front_row in [false, true]:
			for calculated_room_record in _get_room_layout_for_floor(room_floor_index, room_front_row):
				calculated_room_widths.append(float(calculated_room_record["right_x"]) - float(calculated_room_record["left_x"]))
	building.set_meta("calculated_room_widths_metres", calculated_room_widths)
	building.set_meta("calculated_room_width_count", calculated_room_widths.size())
	if building_body_type == "Skyscraper Body":
		var room_vision_glass_owner_count := calculated_room_widths.size()
		var room_vision_glass_coverage_complete := room_vision_glass_owner_count == floor_count * rooms_per_floor
		building.set_meta("room_vision_glass_coverage_owner_count", room_vision_glass_owner_count)
		building.set_meta("room_vision_glass_coverage_complete", room_vision_glass_coverage_complete)
		building.set_meta("room_vision_glass_coverage_profile", "continuous_opaque_blue_reflective_planar_glass_with_shared_uniform_facade_panel_finish_across_every_exterior_room_bay")
	building.set_meta("maximum_rooms_per_floor", MAX_ROOMS_PER_FLOOR)
	building.set_meta("maximum_supported_rooms_per_floor", get_max_supported_rooms_per_floor())
	building.set_meta("window_opening_width_metres", WINDOW_WIDTH)
	building.set_meta("long_facade_pier_x_positions", _get_long_facade_pier_x_centers(true))
	building.set_meta("rear_long_facade_pier_x_positions", _get_long_facade_pier_x_centers(false))
	building.set_meta("long_facade_pier_width_metres", LONG_FACADE_PIER_WIDTH)
	building.set_meta("short_facade_pier_z_positions", _get_short_facade_pier_z_centers())
	building.set_meta("front_long_facade_opening_records", _get_long_facade_opening_records(true))
	building.set_meta("rear_long_facade_opening_records", _get_long_facade_opening_records(false))
	building.set_meta("short_facade_window_centers_z", _get_short_elevation_window_centers())
	building.set_meta("short_facade_window_width_metres", _get_window_opening_width(1))
	building.set_meta("long_facade_window_centers_x", _get_room_window_centers_for_floor(1, false))
	building.set_meta("front_long_facade_window_centers_x", _get_room_window_centers_for_floor(1, true))
	building.set_meta("ground_front_window_centers_x", _get_room_window_centers_for_floor(0, true))
	building.set_meta("ground_rear_window_centers_x", _get_room_window_centers_for_floor(0, false))
	building.set_meta("front_entry_door_center_x", 0.0)
	building.set_meta("front_entry_door_clear_width", _get_front_entry_door_width())
	building.set_meta("interior_partition_count", floor_count * rooms_per_floor)
	building.set_meta("has_roof", floor_count <= 4)
	building.set_meta("roof_profile", "solid_conventional_roof_for_one_to_four_floors" if floor_count <= 4 else "roofless_open_top_for_five_or_more_floors")
	building.set_meta("has_glass", true)
	building.set_meta("window_glass_pane_count", window_opening_count)
	building.set_meta("window_frame_component_count", window_opening_count * 4)
	building.set_meta("curtainwall_square_tile_pitch_metres", CURTAINWALL_TILE_PITCH_METRES if building_body_type == "Skyscraper Body" else 0.0)
	building.set_meta("curtainwall_square_tile_gap_metres", CURTAINWALL_TILE_GAP_METRES if building_body_type == "Skyscraper Body" else 0.0)
	building.set_meta("curtainwall_square_tile_row_count", _get_skyscraper_curtainwall_row_count() if building_body_type == "Skyscraper Body" else 0)
	building.set_meta("curtainwall_long_elevation_column_count", _get_skyscraper_curtainwall_column_count(building_size.x) if building_body_type == "Skyscraper Body" else 0)
	building.set_meta("curtainwall_short_elevation_column_count", _get_skyscraper_curtainwall_column_count(building_size.y) if building_body_type == "Skyscraper Body" else 0)
	building.set_meta("curtainwall_panel_count", _get_skyscraper_curtainwall_panel_count() if building_body_type == "Skyscraper Body" else 0)
	building.set_meta("curtainwall_spandrel_panel_count", 0)
	building.set_meta("curtainwall_vertical_mullion_run_count", 2 * (_get_skyscraper_curtainwall_column_count(building_size.x) + 1) + 2 * (_get_skyscraper_curtainwall_column_count(building_size.y) + 1) if building_body_type == "Skyscraper Body" else 0)
	building.set_meta("curtainwall_horizontal_grid_line_count", 4 * (_get_skyscraper_curtainwall_row_count() + 1) if building_body_type == "Skyscraper Body" else 0)
	building.set_meta("curtainwall_uses_floor_aligned_panels", false if building_body_type == "Skyscraper Body" else true)
	building.set_meta("curtainwall_mullion_width_metres", CURTAINWALL_MULLION_WIDTH_METRES if building_body_type == "Skyscraper Body" else 0.0)
	building.set_meta("curtainwall_frame_depth_metres", CURTAINWALL_FRAME_DEPTH_METRES if building_body_type == "Skyscraper Body" else 0.0)
	building.set_meta("curtainwall_base_rail_height_metres", CURTAINWALL_BASE_RAIL_HEIGHT_METRES if building_body_type == "Skyscraper Body" else 0.0)
	building.set_meta("curtainwall_crown_height_metres", CURTAINWALL_CROWN_HEIGHT_METRES if building_body_type == "Skyscraper Body" else 0.0)
	building.set_meta("skyscraper_base_finish_complete", building_body_type == "Skyscraper Body")
	building.set_meta("skyscraper_roofline_crown_complete", building_body_type == "Skyscraper Body")
	building.set_meta("skyscraper_corner_cap_count", 4 if building_body_type == "Skyscraper Body" else 0)
	building.set_meta("skyscraper_facade_frame_profile", "flush_slim_satin_graphite_mullions_with_integrated_base_crown_and_corner_caps" if building_body_type == "Skyscraper Body" else "not_applicable")
	building.set_meta("curtainwall_uses_room_window_cutouts", building_body_type == "Skyscraper Body")
	building.set_meta("curtainwall_floor_to_floor_glazing", false)
	building.set_meta("curtainwall_square_grid_enabled", false)
	building.set_meta("curtainwall_generation_mode", "continuous_planar_glazing_with_shared_opaque_facade_panel_material_no_visible_window_grid" if building_body_type == "Skyscraper Body" else "not_applicable")
	building.set_meta("curtainwall_individual_glass_box_count", 0)
	building.set_meta("curtainwall_physical_glass_elevation_count", 4 if building_body_type == "Skyscraper Body" else 0)
	building.set_meta("curtainwall_surface_is_opaque", building_body_type == "Skyscraper Body")
	building.set_meta("curtainwall_surface_roughness", 0.22 if building_body_type == "Skyscraper Body" else 0.0)
	building.set_meta("curtainwall_surface_metallic", 0.16 if building_body_type == "Skyscraper Body" else 0.0)
	building.set_meta("curtainwall_major_mullion_spacing_modules", SkyscraperFacadeBuilder.MAJOR_MEMBER_EVERY_MODULES if building_body_type == "Skyscraper Body" else 0)
	building.set_meta("window_glass_profile", _get_skyscraper_curtainwall_profile_name() if building_body_type == "Skyscraper Body" else _get_building_glass_profile_name())
	building.set_meta("stage_3_1_preserved", true)
	building.set_meta("furniture_count", 0)
	building.set_meta("finish_detail_stage", "5.6")
	building.set_meta("window_frame_material_stage", "5.6")
	building.set_meta("window_frame_material_profile", "satin_anodized_aluminium")
	building.set_meta("glazing_material_stage", "5.6")
	building.set_meta("glazing_material_profile", _get_skyscraper_curtainwall_profile_name() if building_body_type == "Skyscraper Body" else _get_building_glass_profile_name())
	building.set_meta("door_material_stage", "5.6")
	building.set_meta("door_material_profile", "satin_finished_panels_with_dark_metal_hardware")
	building.set_meta("metalwork_material_stage", "5.6")
	building.set_meta("stage_5_6_preserves_opening_and_hinge_logic", true)
	building.set_meta("material_optimization_stage", "5.7")
	building.set_meta("stage_5_7_preserves_stage_5_6_finishes", true)
	building.set_meta("material_inspection_stage", "5.8")
	building.set_meta("material_inspection_elevation_count", 4)
	building.set_meta("material_inspection_floor_count", floor_count)
	building.set_meta("material_inspection_room_count", total_room_count)
	building.set_meta("reflection_finish_profile", "blue_reflective_architectural_glass_satin_aluminium_and_graphite_mullions")
	building.set_meta("exterior_facade_design_profile", "blue_reflective_opaque_architectural_glazing_with_building_specific_graphite_or_concrete_structure")
	building.set_meta("structural_pier_finish_profile", "matte_graphite_full_height_vertical_accents")
	building.set_meta("entrance_portal_finish_profile", "warm_grey_precast_portal_with_integrated_lintel_no_projecting_canopy")
	building.set_meta("roof_edge_finish_profile", "restrained_graphite_perimeter_crown" if floor_count <= 4 else "open_roofless_top_edge")
	building.set_meta("roof_slab_present", floor_count <= 4)
	building.set_meta("stage_5_8_preserves_stage_5_7_mapping", true)
	building.set_meta("uv_mapping_profile", "building_local_planar_uv_metres")
	building.set_meta("texture_cache_profile", "four_shared_l8_mipmapped_textures_and_shared_material_variants")
	building.set_meta("texture_memory_estimate_bytes", ESTIMATED_ARCHITECTURE_TEXTURE_MEMORY_BYTES)
	building.set_meta("texture_memory_estimate_includes_mipmaps", true)
	building.set_meta("texture_count", 4)
	building.set_meta("imported_mesh_count", 0)
	building.set_meta("material_finish_stage", "5.4")
	building.set_meta("exterior_material_profile", "warm_grey_concrete_shell_and_entrance_graphite_vertical_piers_floor_bands_and_crown")
	building.set_meta("stage_5_1_preserved", true)
	building.set_meta("stage_5_2_preserved", true)
	building.set_meta("interior_floor_finish_stage", "5.3")
	building.set_meta("interior_floor_tile_size_metres", FLOOR_TILE_SIZE_METRES)
	building.set_meta("interior_floor_grout_width_metres", FLOOR_GROUT_WIDTH_METRES)
	building.set_meta("interior_floor_texture_size_px", FLOOR_TILE_TEXTURE_SIZE)
	building.set_meta("interior_floor_surface_count", 4)
	building.set_meta("interior_floor_material_count", 3)
	building.set_meta("interior_floor_texture_count", 1)
	building.set_meta("room_floor_zone_count", floor_count * 2)
	building.set_meta("corridor_floor_zone_count", floor_count)
	building.set_meta("stair_surface_finish_tread_count", (floor_count - 1) * 2 * STAIR_STEPS_PER_FLIGHT)
	building.set_meta("stair_surface_finish_landing_count", (floor_count - 1) * 2)
	building.set_meta("stair_surface_finish_render_batch_count", 1)
	building.set_meta("stair_surface_finish_texture_count", 1)
	building.set_meta("exterior_facade_surface_count", 3)
	building.set_meta("exterior_facade_material_count", 3)
	building.set_meta("facade_secondary_concrete_component_count", 9 if building_body_type == "Conventional Body" else 4)
	building.set_meta("facade_graphite_component_count", 64 if building_body_type == "Conventional Body" else 28 + maxi(0, floor_count - 1) * 6)
	building.set_meta("exterior_concrete_texture_size_px", 128)
	building.set_meta("exterior_concrete_uv_mapping", "object_space_triplanar_world_scale")
	building.set_meta("exterior_material_render_batch_count", 3)
	building.set_meta("floor_plan", "front_room_row_and_rear_room_row_split_around_fixed_stairwell_core" if floor_count > 1 else "two_room_rows_around_central_corridor")
	building.set_meta("architectural_stage", "5.5")
	building.set_meta("stage_4_5_preserved", true)
	building.set_meta("stage_4_6_preserved", true)
	building.set_meta("stage_4_7_preserved", true)
	building.set_meta("window_finish_stage", "4.6")
	building.set_meta("door_finish_stage", "4.7")
	building.set_meta("architectural_detail_stage", "4.2")
	building.set_meta("room_identity_stage", "4.3")
	building.set_meta("stage_4_1_preserved", true)
	building.set_meta("stage_4_2_preserved", true)
	building.set_meta("stage_4_3_preserved", true)
	building.set_meta("stage_4_4_preserved", true)
	building.set_meta("window_alignment_stage", "4.5")
	building.set_meta("window_operability_stage", "4.5")
	building.set_meta("stage_3_2_preserved", true)
	building.set_meta("stage_3_3_preserved", true)
	building.set_meta("stage_3_4_preserved", true)
	building.set_meta("ceiling_fixture_count", floor_count * (rooms_per_floor + 8))
	building.set_meta("ceiling_fixtures_per_floor", (rooms_per_floor + 8))
	building.set_meta("room_ceiling_fixture_count_per_floor", rooms_per_floor)
	building.set_meta("corridor_ceiling_fixture_count_per_floor", 8)
	building.set_meta("ceiling_fixture_profile", "single_combined_warm_emissive_surface_no_dynamic_lights")
	building.set_meta("ceiling_fixture_render_batch_count", 1)
	building.set_meta("dynamic_interior_light_count", 0)
	building.set_meta("interior_light_shadow_count", 0)
	var entrance_uses_glazing := door_design == "Glass"
	var entrance_is_sliding := room_door_type == "Sliding"
	var entrance_leaf_width := ENTRANCE_DOOR_SLIDING_LEAF_WIDTH if entrance_is_sliding else ENTRANCE_DOOR_PUSH_PULL_LEAF_WIDTH
	var entrance_pair_width := entrance_leaf_width * 2.0
	var entrance_opening_style := "paired_center_split_horizontal_sliding_apart" if entrance_is_sliding else "paired_synchronized_push_pull_swing"
	building.set_meta("front_entry_glass_panel_count", 5 if entrance_uses_glazing else 3)
	building.set_meta("front_entry_fixed_glass_panel_count", 3)
	building.set_meta("front_entry_moving_glass_panel_count", 2 if entrance_uses_glazing else 0)
	building.set_meta("front_entry_moving_solid_panel_count", 0 if entrance_uses_glazing else 2)
	building.set_meta("front_entry_door_leaf_count", 2)
	building.set_meta("front_entry_door_leaf_width_metres", entrance_leaf_width)
	building.set_meta("front_entry_door_clear_passage_width", entrance_pair_width if entrance_is_sliding else entrance_leaf_width)
	building.set_meta("front_entry_door_wide_clear_passage_width_metres", entrance_pair_width)
	building.set_meta("front_entry_door_primary_leaf_index", 0)
	building.set_meta("front_entry_door_primary_leaf_active_by_default", not entrance_is_sliding)
	building.set_meta("front_entry_door_secondary_leaf_independent", false)
	building.set_meta("front_entry_door_secondary_leaf_role", "paired_sliding_leaf" if entrance_is_sliding else "paired_swing_leaf")
	building.set_meta("front_entry_door_normal_opening_mode", "paired_sliding" if entrance_is_sliding else "paired_synchronized_swing")
	building.set_meta("front_entry_door_push_pull_direction_profile", "not_applicable" if entrance_is_sliding else "push_from_exterior_pull_from_interior")
	building.set_meta("front_entry_door_state", "closed")
	building.set_meta("front_entry_door_type", room_door_type)
	building.set_meta("front_entry_door_design", door_design)
	building.set_meta("front_entry_door_opening_style", entrance_opening_style)
	building.set_meta("front_entry_door_closed_gap_metres", 0.0)
	building.set_meta("front_entry_closed_aperture_coverage_width_metres", 7.04)
	building.set_meta("front_entry_door_closed_center_offset_metres", entrance_leaf_width * 0.5)
	building.set_meta("front_entry_door_open_center_offset_metres", 4.85 if entrance_is_sliding else entrance_leaf_width)
	building.set_meta("front_entry_door_fixed_sidelight_width_metres", 3.52 - entrance_leaf_width)
	building.set_meta("front_entry_door_fixed_sidelight_center_offset_metres", (3.52 + entrance_leaf_width) * 0.5)
	building.set_meta("front_entry_door_transition_seconds", ENTRANCE_DOOR_TRANSITION_SECONDS)
	building.set_meta("front_entry_frame_component_count", 16)
	building.set_meta("room_door_count", total_room_door_count)
	building.set_meta("room_doors_per_floor", rooms_per_floor)
	building.set_meta("first_floor_room_door_count", rooms_per_floor)
	building.set_meta("room_door_width_metres", ROOM_DOOR_WIDTH)
	building.set_meta("room_door_height_metres", ROOM_DOOR_HEIGHT)
	building.set_meta("room_door_multimesh_instance_count", total_room_door_count * 2)
	building.set_meta("room_door_leaf_count", total_room_door_count * 2)
	building.set_meta("room_door_opening_coverage", "all_room_openings_on_all_floors")
	building.set_meta("entry_canopy_finish_profile", "no_projecting_entrance_canopy")
	building.set_meta("vertical_pier_count", _get_long_facade_pier_x_centers(false).size() + _get_long_facade_pier_x_centers(true).size() + _get_short_facade_pier_z_centers().size() * 2)
	building.set_meta("floor_band_count", (floor_count - 1) * (6 if building_body_type == "Skyscraper Body" else 4))
	building.set_meta("short_facade_elevator_clear_width_metres", 0.0)
	building.set_meta("short_facade_elevator_floor_band_segment_count", (floor_count - 1) * 2)
	building.set_meta("side_facade_legacy_vertical_access_openings_removed", true)
	building.set_meta("short_facade_elevator_crown_segment_count", 2 if floor_count > 1 and floor_count <= 4 else 0)
	building.set_meta("long_facade_floor_band_run_count", (floor_count - 1) * 2)
	building.set_meta("roof_crown_segment_count", 4 if floor_count <= 4 else 0)
	building.set_meta("entrance_portal_component_count", 3)
	building.set_meta("front_entry_wall_z", building_size.y * 0.5)
	building.set_meta("front_entry_door_clear_width", _get_front_entry_door_width())
	building.set_meta("front_entry_door_clear_height", DOOR_HEIGHT)
	building.set_meta("front_entrance_canopy_depth", 0.0)
	building.set_meta("elevator_facade_door_opening_count", 0)
	building.set_meta("staircase_facade_door_opening_count", 0)
	building.set_meta("elevator_attachment_side", "east" if floor_count > 1 else "not_applicable")
	building.set_meta("external_staircase_attachment_side", "west" if floor_count > 1 else "not_applicable")
	building.set_meta("external_staircase_enabled", floor_count > 1)
	building.set_meta("external_staircase_is_separate_structure", true)
	building.set_meta("internal_stairwell_room_count", 0)
	building.set_meta("elevator_facade_openings_covered", true)
	building.set_meta("stairwell_room_enabled", floor_count > 1)
	building.set_meta("stairwell_room_count", 1 if floor_count > 1 else 0)
	building.set_meta("stairwell_room_width_metres", STAIR_ROOM_WIDTH_METRES if floor_count > 1 else 0.0)
	building.set_meta("stairwell_room_depth_metres", STAIR_ROOM_DEPTH_METRES if floor_count > 1 else 0.0)
	building.set_meta("stairwell_room_is_excluded_from_normal_room_count", true)
	building.set_meta("stairwell_room_floor_count", floor_count if floor_count > 1 else 0)
	building.set_meta("stairwell_room_access_opening_count", floor_count if floor_count > 1 else 0)
	building.set_meta("stairwell_room_corridor_access", floor_count > 1)
	building.set_meta("stairwell_room_layout_profile", "external_west_attached_6_8m_by_5_4m_switchback_stair_tower" if floor_count > 1 else "not_applicable_single_floor")
	building.set_meta("stairwell_room_bounds_xz", Rect2(
		Vector2(-building_size.x * 0.5 - 7.2, -STAIR_ROOM_WIDTH_METRES * 0.5),
		Vector2(7.2, STAIR_ROOM_WIDTH_METRES)
	) if floor_count > 1 else Rect2())
	building.set_meta("stairwell_room_attached_externally", floor_count > 1)
	building.set_meta("stairwell_room_attachment_side", "west" if floor_count > 1 else "not_applicable")
	building.set_meta("stairwell_room_wall_run_count", floor_count * 3 if floor_count > 1 else 0)
	building.set_meta("stairwell_room_open_door_width_metres", ELEVATOR_DOOR_WIDTH if floor_count > 1 else 0.0)
	building.set_meta("stairwell_entry_clear_depth_metres", STAIR_ENTRANCE_CLEAR_DEPTH_METRES if floor_count > 1 else 0.0)
	building.set_meta("stairwell_entry_clear_zone_xz", Rect2(
		Vector2(STAIR_ROOM_MIN_X, STAIR_OPENING_MAX_Z),
		Vector2(STAIR_ROOM_WIDTH_METRES, STAIR_ENTRANCE_CLEAR_DEPTH_METRES)
	) if floor_count > 1 else Rect2())
	building.set_meta("stairwell_upper_floor_exit_landing_count", floor_count - 1 if floor_count > 1 else 0)
	building.set_meta("stairwell_upper_floor_exits_available", floor_count > 1)
	building.set_meta("stair_exit_landing_depth_metres", STAIR_TRANSFER_LANDING_LENGTH if floor_count > 1 else 0.0)
	building.set_meta("stair_landing_access_profile", "clear_front_lobby_with_aligned_1_2m_transfer_landings" if floor_count > 1 else "not_applicable_single_floor")
	building.set_meta("stair_flight_start_x", STAIR_START_X if floor_count > 1 else 0.0)
	building.set_meta("stair_flight_end_x", STAIR_END_X if floor_count > 1 else 0.0)
	building.set_meta("stair_flight_side_clearance_metres", STAIR_SIDE_CLEARANCE_METRES if floor_count > 1 else 0.0)
	building.set_meta("stair_flight_width_metres", STAIR_FLIGHT_WIDTH if floor_count > 1 else 0.0)
	building.set_meta("stair_flight_lane_a_z", STAIR_LANE_A_Z if floor_count > 1 else 0.0)
	building.set_meta("stair_flight_lane_b_z", STAIR_LANE_B_Z if floor_count > 1 else 0.0)
	building.set_meta("stair_full_mesh_collider_removed", floor_count > 1)
	building.set_meta("stair_collision_profile", "continuous_ramps_and_separate_landings_without_solid_step_riser_trimesh")
	building.set_meta("stair_landing_length_metres", STAIR_LANDING_LENGTH if floor_count > 1 else 0.0)
	building.set_meta("stairwell_entrance_flight_edge_clearance_metres",
		STAIR_OPENING_MAX_Z - (STAIR_LANE_B_Z + STAIR_FLIGHT_WIDTH * 0.5) if floor_count > 1 else 0.0)
	building.set_meta("stair_connection_count", floor_count - 1)
	building.set_meta("stair_flight_count", (floor_count - 1) * 2)
	building.set_meta("stair_tread_count", (floor_count - 1) * 2 * STAIR_STEPS_PER_FLIGHT)
	building.set_meta("stair_landing_count", (floor_count - 1) * 2)
	building.set_meta("stair_opening_count", 0)
	building.set_meta("external_staircase_opening_count", floor_count if floor_count > 1 else 0)
	building.set_meta("stair_ramp_collision_count", (floor_count - 1) * 2)
	building.set_meta("stair_landing_collision_count", (floor_count - 1) * 2)
	building.set_meta("stair_tread_nosing_count", (floor_count - 1) * 2 * STAIR_STEPS_PER_FLIGHT)
	building.set_meta("stair_landing_edge_detail_count", (floor_count - 1) * 2)
	building.set_meta("stair_finish_profile", "low_profile_satin_nosings_on_all_treads_and_landing_transitions")
	building.set_meta("stair_finish_render_batch_count", 1)
	building.set_meta("stair_opening_dimensions_metres", Vector2.ZERO)
	building.set_meta("stairwell_room_fixed_dimensions_metres",
		Vector2(STAIR_ROOM_WIDTH_METRES, STAIR_ROOM_DEPTH_METRES) if floor_count > 1 else Vector2.ZERO)
	building.set_meta("stair_opening_clearance_rect_xz", Rect2())
	building.set_meta("floor_surface_profile", "stage_5_3_selected_pattern_continuous_on_all_room_corridor_and_stair_walkable_tops_with_0_8m_base_tile_scale_and_9_4mm_grout")
	building.set_meta("interior_surface_stage", "5.5")
	building.set_meta("interior_surface_profile", "stage_5_5_microtextured_matte_ceiling_panels_recessed_fixture_surrounds_and_continuous_transitions")
	building.set_meta("interior_wall_finish_stage", "5.4")
	building.set_meta("interior_ceiling_finish_stage", "5.5")
	building.set_meta("stage_5_4_preserved", true)
	building.set_meta("stage_5_5_preserved", true)
	building.set_meta("ceiling_fixture_positions_preserved", true)
	building.set_meta("interior_ceiling_texture_size_px", INTERIOR_CEILING_TEXTURE_SIZE)
	building.set_meta("interior_ceiling_design_profile", _get_pop_ceiling_design_profile(ceiling_design))
	building.set_meta("pop_ceiling_catalogue_count", VALID_CEILING_DESIGNS.size())
	building.set_meta("pop_ceiling_construction_version", POP_CEILING_CONSTRUCTION_VERSION)
	building.set_meta("pop_ceiling_layered_profile", "stepped_bulkhead_recessed_tray_shadow_reveal_and_moulded_return")
	building.set_meta("pop_ceiling_cove_led_run_count", floor_count * (rooms_per_floor * 4 + 2 + _get_corridor_branch_rectangles().size() * 4))
	building.set_meta("pop_corridor_branch_ceiling_count", floor_count * _get_corridor_branch_rectangles().size())
	building.set_meta("pop_ceiling_cove_lighting_integrated", true)
	building.set_meta("pop_ceiling_color", "#" + DEFAULT_POP_CEILING_COLOR.to_html(false).to_upper())
	building.set_meta("interior_ceiling_panel_frame_count", floor_count * (rooms_per_floor + 8 + _get_corridor_branch_rectangles().size()))
	building.set_meta("interior_ceiling_nested_room_panel_frame_count", floor_count * rooms_per_floor)
	building.set_meta("interior_ceiling_fixture_surround_count", floor_count * (rooms_per_floor + 8))
	building.set_meta("interior_ceiling_transition_detail_level_count", floor_count)
	building.set_meta("interior_wall_texture_size_px", INTERIOR_WALL_TEXTURE_SIZE)
	building.set_meta("interior_wall_repeat_scale_metres", 1.25)
	building.set_meta("interior_wall_cladding_thickness_metres", INTERIOR_WALL_CLADDING_THICKNESS)
	building.set_meta("stage_5_3_preserved", true)
	building.set_meta("interior_floor_material_count", 3)
	building.set_meta("interior_wall_material_count", 1)
	building.set_meta("interior_ceiling_material_count", 1)
	building.set_meta("interior_ceiling_texture_count", 1)
	building.set_meta("interior_floor_render_batch_count", 4)
	building.set_meta("stair_surface_finish_render_batch_count", 1)
	building.set_meta("interior_wall_render_batch_count", 1)
	building.set_meta("interior_ceiling_render_batch_count", 1)
	building.set_meta("interior_ceiling_region_count", (floor_count - 1) * 4 + 1)
	building.set_meta("floor_base_embed_depth_metres", FLOOR_BASE_EMBED_DEPTH)
	building.set_meta("perimeter_wall_height_metres", WALL_HEIGHT)
	building.set_meta("perimeter_wall_top_merges_with_upper_slab", true)
	building.set_meta("perimeter_wall_top_clearance_to_upper_slab_metres", maxf(0.0, (FLOOR_TO_FLOOR_HEIGHT - FLOOR_SLAB_THICKNESS) - (WALL_HEIGHT - FLOOR_BASE_EMBED_DEPTH)))
	building.set_meta("interior_partition_height_metres", PARTITION_HEIGHT)
	building.set_meta("interior_partition_top_joins_upper_slab", false)
	building.set_meta("interior_partition_top_clearance_to_upper_slab_metres", FLOOR_WALL_HEIGHT - (PARTITION_HEIGHT - FLOOR_BASE_EMBED_DEPTH))
	building.set_meta("interior_partition_top_joins_pop_ceiling", is_equal_approx(PARTITION_HEIGHT - FLOOR_BASE_EMBED_DEPTH, FLOOR_WALL_HEIGHT - POP_SUSPENDED_CEILING_DROP_METRES - POP_UNDERSIDE_SURFACE_INSET_METRES - POP_PROFILE_EDGE_DROP_METRES))
	building.set_meta("interior_partition_top_clearance_to_pop_ceiling_metres", (FLOOR_WALL_HEIGHT - POP_SUSPENDED_CEILING_DROP_METRES - POP_UNDERSIDE_SURFACE_INSET_METRES - POP_PROFILE_EDGE_DROP_METRES) - (PARTITION_HEIGHT - FLOOR_BASE_EMBED_DEPTH))
	building.set_meta("interior_partition_door_headers_enabled", true)
	building.set_meta("interior_partition_door_opening_height_metres", ROOM_DOOR_HEIGHT)
	building.set_meta("interior_partition_door_header_height_metres", maxf(0.0, PARTITION_HEIGHT - ROOM_DOOR_HEIGHT))
	building.set_meta("interior_partition_door_header_count", total_room_door_count + (floor_count * (elevator_count + staircase_count) if floor_count > 1 else 0))
	building.set_meta("architecture_render_batches", 19)
	building.set_meta("room_identity_render_batch_count", 1)
	building.set_meta("room_identity_room_count", total_room_count)
	building.set_meta("room_identity_floor_count", floor_count)
	building.set_meta("room_identity_floor_profile_count", ROOM_LAYOUT_PROFILE_NAMES.size())
	building.set_meta("room_identity_material_count", 1)
	building.set_meta("room_identity_texture_count", 0)
	building.set_meta("interior_detail_render_batch_count", 1)
	building.set_meta("window_finish_render_batch_count", 1)
	building.set_meta("window_finish_profile", "dual_channel_tracks_compression_seals_and_sill_drip_edge")
	building.set_meta("stair_railing_render_batch_count", 1 if floor_count > 1 else 0)
	building.set_meta("room_door_frame_count", total_room_door_count)
	building.set_meta("stair_railing_flight_count", (floor_count - 1) * 2)
	building.set_meta("stair_railing_handrail_run_count", (floor_count - 1) * 4)
	building.set_meta("stair_railing_post_count", (floor_count - 1) * 4 * STAIR_STEPS_PER_FLIGHT)
	building.set_meta("stair_railing_footplate_count", (floor_count - 1) * 4 * STAIR_STEPS_PER_FLIGHT)
	building.set_meta("stair_railing_connector_count", (floor_count - 1) * 4 * STAIR_STEPS_PER_FLIGHT)
	building.set_meta("stair_railing_handrail_segment_count", (floor_count - 1) * 4 * (STAIR_STEPS_PER_FLIGHT - 1))
	building.set_meta("ceiling_edge_detail_level_count", 0)
	building.set_meta("ceiling_pop_construction_level_count", floor_count)
	building.set_meta("stair_railing_collision_included", floor_count > 1 and stairs_enabled)
	var internal_core_layout_for_metadata := BuildingInternalLayoutScript.get_core_room_layout(
		building_size.x, elevator_count, staircase_count
	)
	var internal_stair_bounds: Array[Rect2] = []
	var internal_elevator_bounds: Array[Rect2] = []
	for core_record in internal_core_layout_for_metadata:
		if str(core_record["kind"]) == "staircase":
			internal_stair_bounds.append(core_record["bounds_xz"])
		else:
			internal_elevator_bounds.append(core_record["bounds_xz"])
	building.set_meta("floor_plan", "user_rooms_and_%s_internal_core_corridor_network" % corridor_layout.to_lower().replace("-", "_"))
	building.set_meta("corridor_layout", corridor_layout)
	building.set_meta("corridor_branch_count", _get_corridor_branch_rectangles().size())
	building.set_meta("corridor_layout_system_enabled", true)
	building.set_meta("corridor_center_spine_width_metres", CORRIDOR_HALF_WIDTH * 2.0)
	building.set_meta("internal_staircase_enabled", floor_count > 1 and stairs_enabled)
	building.set_meta("internal_stairwell_room_count", internal_stair_bounds.size())
	building.set_meta("internal_stairwell_room_bounds_xz", internal_stair_bounds)
	building.set_meta("stairwell_room_count", internal_stair_bounds.size())
	building.set_meta("stairwell_room_enabled", not internal_stair_bounds.is_empty())
	building.set_meta("stairwell_room_attached_externally", false)
	building.set_meta("stairwell_room_attachment_side", "inside_rear_core" if not internal_stair_bounds.is_empty() else "not_applicable")
	building.set_meta("stairwell_room_layout_profile", "enclosed_internal_switchback_stairwell_rooms" if not internal_stair_bounds.is_empty() else "not_applicable_single_floor_or_disabled")
	building.set_meta("stairwell_room_bounds_xz", internal_stair_bounds[0] if not internal_stair_bounds.is_empty() else Rect2())
	building.set_meta("internal_elevator_enabled", floor_count > 1 and elevators_enabled)
	building.set_meta("internal_elevator_shaft_room_count", internal_elevator_bounds.size())
	building.set_meta("elevator_shaft_room_count", internal_elevator_bounds.size())
	building.set_meta("elevator_shaft_room_bounds_xz", internal_elevator_bounds)
	building.set_meta("elevator_facade_door_opening_count", 0)
	building.set_meta("staircase_facade_door_opening_count", 0)
	building.set_meta("elevator_facade_openings_covered", true)
	building.set_meta("side_facade_legacy_vertical_access_openings_removed", true)
	building.set_meta("external_staircase_enabled", false)
	building.set_meta("external_staircase_is_separate_structure", false)
	building.set_meta("external_staircase_removed", true)
	building.set_meta("elevator_attachment_side", "inside_rear_core" if not internal_elevator_bounds.is_empty() else "not_applicable")
	building.set_meta("external_staircase_attachment_side", "not_applicable")
	building.set_meta("regular_room_count_per_floor", rooms_per_floor)
	building.set_meta("total_internal_room_count_per_floor", rooms_per_floor + internal_stair_bounds.size() + internal_elevator_bounds.size())
	building.set_meta("internal_core_room_count_per_floor", internal_stair_bounds.size() + internal_elevator_bounds.size())
	building.set_meta("internal_core_rooms_excluded_from_user_room_count", true)
	add_child(building)
	var internal_stair_root: Node3D
	var internal_stair_room_records: Array[Dictionary] = []
	if floor_count > 1 and stairs_enabled and staircase_count > 0:
		var generated_core_layout := BuildingInternalLayoutScript.get_core_room_layout(
			building_size.x, elevator_count, staircase_count
		)
		for core_record in generated_core_layout:
			if str(core_record["kind"]) == "staircase":
				internal_stair_room_records.append(core_record)
		if not internal_stair_room_records.is_empty():
			internal_stair_root = Node3D.new()
			internal_stair_root.name = "InternalStaircaseSystem_01"
			internal_stair_root.position = Vector3(float(internal_stair_room_records[0]["center_x"]), 0.0, 0.0)
			internal_stair_root.set_meta("is_internal_vertical_access", true)
			internal_stair_root.set_meta("external_attached_structure", false)
			internal_stair_root.set_meta("is_internal_staircase_room", true)
			internal_stair_root.set_meta("excluded_from_normal_room_count", true)
			internal_stair_root.set_meta("attachment_side", "inside_rear_core")
			internal_stair_root.set_meta("connected_floor_count", floor_count)
			internal_stair_root.set_meta("staircase_flight_count", (floor_count - 1) * 2)
			internal_stair_root.set_meta("staircase_tread_count", (floor_count - 1) * 2 * STAIR_STEPS_PER_FLIGHT)
			internal_stair_root.set_meta("staircase_landing_count", (floor_count - 1) * 2)
			internal_stair_root.set_meta("building_connection_count", floor_count)
			internal_stair_root.set_meta("stairwell_room_width_metres", STAIR_ROOM_WIDTH_METRES)
			internal_stair_root.set_meta("stairwell_room_depth_metres", STAIR_ROOM_DEPTH_METRES)
			internal_stair_root.set_meta("core_room_layout_record", internal_stair_room_records[0].duplicate(true))
			building.add_child(internal_stair_root)
			internal_stair_systems.clear()
			internal_stair_systems.append(internal_stair_root)
			var stairwell_room_core := Node3D.new()
			stairwell_room_core.name = "StairwellRoomCore"
			stairwell_room_core.position = Vector3(0.0, 0.0, (STAIR_ROOM_REAR_Z + STAIR_ROOM_CORRIDOR_Z) * 0.5)
			stairwell_room_core.set_meta("is_dedicated_stairwell", true)
			stairwell_room_core.set_meta("fixed_width_metres", STAIR_ROOM_WIDTH_METRES)
			stairwell_room_core.set_meta("fixed_depth_metres", STAIR_ROOM_DEPTH_METRES)
			stairwell_room_core.set_meta("excluded_from_normal_room_count", true)
			stairwell_room_core.set_meta("attached_externally", false)
			stairwell_room_core.set_meta("attachment_side", "inside_rear_core")
			stairwell_room_core.set_meta("floor_count", floor_count)
			internal_stair_root.add_child(stairwell_room_core)
	else:
		internal_stair_systems.clear()

	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	var open_bottom_slab_mesh := _create_open_bottom_slab_mesh()
	if open_bottom_slab_mesh == null:
		push_error("[TestFactory] Open-bottom floor slab mesh could not be generated.")
		return
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var room_floor_geometry := SurfaceTool.new()
	room_floor_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corridor_floor_geometry := SurfaceTool.new()
	corridor_floor_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var room_floor_finish_geometry := SurfaceTool.new()
	room_floor_finish_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corridor_floor_finish_geometry := SurfaceTool.new()
	corridor_floor_finish_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stair_surface_geometry := SurfaceTool.new()
	stair_surface_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var external_stair_geometry := SurfaceTool.new()
	external_stair_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var external_stair_surface_geometry := SurfaceTool.new()
	external_stair_surface_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var external_stair_rail_geometry := SurfaceTool.new()
	external_stair_rail_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var external_stair_detail_geometry := SurfaceTool.new()
	external_stair_detail_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stair_surface_plane := PlaneMesh.new()
	stair_surface_plane.size = Vector2.ONE
	stair_surface_plane.subdivide_width = 1
	stair_surface_plane.subdivide_depth = 1
	var interior_wall_geometry := SurfaceTool.new()
	interior_wall_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var perimeter_interior_shell_geometry := SurfaceTool.new()
	perimeter_interior_shell_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var window_detail_geometry := SurfaceTool.new()
	window_detail_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var floor_underside_geometry := SurfaceTool.new()
	floor_underside_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	_record_pop_debug("SurfaceTool created", "Floor underside geometry buffer initialized.")
	var interior_detail_geometry := SurfaceTool.new()
	interior_detail_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var window_frame_geometry := SurfaceTool.new()
	window_frame_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glass_geometry := SurfaceTool.new()
	glass_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glazing_collision_geometry := SurfaceTool.new()
	glazing_collision_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glazing_collision_mesh: ArrayMesh
	var stair_geometry := SurfaceTool.new()
	stair_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ceiling_fixture_geometry := SurfaceTool.new()
	ceiling_fixture_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var facade_secondary_geometry := SurfaceTool.new()
	facade_secondary_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var facade_graphite_geometry := SurfaceTool.new()
	facade_graphite_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skyscraper_curtainwall_geometry := SurfaceTool.new()
	skyscraper_curtainwall_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var balcony_deck_geometry := SurfaceTool.new()
	balcony_deck_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var balcony_metal_geometry := SurfaceTool.new()
	balcony_metal_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var balcony_glass_geometry := SurfaceTool.new()
	balcony_glass_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var balcony_collision_geometry := SurfaceTool.new()
	balcony_collision_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var balcony_deck_mesh: ArrayMesh
	var balcony_metal_mesh: ArrayMesh
	var balcony_glass_mesh: ArrayMesh
	var balcony_collision_mesh: ArrayMesh
	var interior_facade_cladding_panel_count := 0

	# Upper floor plates are cut around every lift shaft and protected stairwell.
	# Corridor branches become walkable finished floor regions, not visual-only lines.
	for floor_index in range(floor_count):
		var floor_y := float(floor_index) * FLOOR_TO_FLOOR_HEIGHT
		var corridor_branches := _get_corridor_branch_rectangles()
		var corridor_spine_regions: Array[Rect2] = [
			Rect2(Vector2(-building_size.x * 0.5, -CORRIDOR_HALF_WIDTH), Vector2(building_size.x, CORRIDOR_HALF_WIDTH * 2.0))
		]
		var rear_exclusions: Array[Rect2] = []
		var front_exclusions: Array[Rect2] = []
		if floor_index > 0:
			rear_exclusions.append_array(_get_internal_core_room_rectangles())
		for branch_rect in corridor_branches:
			if branch_rect.get_center().y < 0.0:
				rear_exclusions.append(branch_rect)
			else:
				front_exclusions.append(branch_rect)
		var rear_floor_regions := _get_floor_rectangular_regions(
			-building_size.y * 0.5, -CORRIDOR_HALF_WIDTH, rear_exclusions
		)
		var front_floor_regions := _get_floor_rectangular_regions(
			CORRIDOR_HALF_WIDTH, building_size.y * 0.5, front_exclusions
		)
		_append_floor_regions_to_geometry(room_floor_geometry, floor_y, rear_floor_regions, false, open_bottom_slab_mesh, stair_surface_plane)
		_append_floor_regions_to_geometry(room_floor_geometry, floor_y, front_floor_regions, false, open_bottom_slab_mesh, stair_surface_plane)
		_append_floor_regions_to_geometry(corridor_floor_geometry, floor_y,
			corridor_spine_regions,
			false, open_bottom_slab_mesh, stair_surface_plane)
		for branch_rect in corridor_branches:
			_append_floor_regions_to_geometry(corridor_floor_geometry, floor_y, [branch_rect], false, open_bottom_slab_mesh, stair_surface_plane)

		_append_floor_regions_to_geometry(room_floor_finish_geometry, floor_y, rear_floor_regions, true, open_bottom_slab_mesh, stair_surface_plane)
		_append_floor_regions_to_geometry(room_floor_finish_geometry, floor_y, front_floor_regions, true, open_bottom_slab_mesh, stair_surface_plane)
		if building_shape == "Circle":
			for region in rear_floor_regions:
				if is_equal_approx(region.position.y, -building_size.y * 0.5):
					_append_circular_room_floor_extension(room_floor_geometry, floor_y, region.position.x, region.end.x, false, false)
					_append_circular_room_floor_extension(room_floor_finish_geometry, floor_y, region.position.x, region.end.x, false, true)
			for region in front_floor_regions:
				if is_equal_approx(region.end.y, building_size.y * 0.5):
					_append_circular_room_floor_extension(room_floor_geometry, floor_y, region.position.x, region.end.x, true, false)
					_append_circular_room_floor_extension(room_floor_finish_geometry, floor_y, region.position.x, region.end.x, true, true)
			for region in rear_floor_regions:
				if is_equal_approx(region.position.x, -building_size.x * 0.5):
					_append_circular_room_side_floor_extension(room_floor_geometry, floor_y, region.position.y, region.end.y, false, false)
					_append_circular_room_side_floor_extension(room_floor_finish_geometry, floor_y, region.position.y, region.end.y, false, true)
				if is_equal_approx(region.end.x, building_size.x * 0.5):
					_append_circular_room_side_floor_extension(room_floor_geometry, floor_y, region.position.y, region.end.y, true, false)
					_append_circular_room_side_floor_extension(room_floor_finish_geometry, floor_y, region.position.y, region.end.y, true, true)
			for region in front_floor_regions:
				if is_equal_approx(region.position.x, -building_size.x * 0.5):
					_append_circular_room_side_floor_extension(room_floor_geometry, floor_y, region.position.y, region.end.y, false, false)
					_append_circular_room_side_floor_extension(room_floor_finish_geometry, floor_y, region.position.y, region.end.y, false, true)
				if is_equal_approx(region.end.x, building_size.x * 0.5):
					_append_circular_room_side_floor_extension(room_floor_geometry, floor_y, region.position.y, region.end.y, true, false)
					_append_circular_room_side_floor_extension(room_floor_finish_geometry, floor_y, region.position.y, region.end.y, true, true)
			for region in corridor_spine_regions:
				if is_equal_approx(region.position.x, -building_size.x * 0.5):
					_append_circular_room_side_floor_extension(corridor_floor_geometry, floor_y, region.position.y, region.end.y, false, false)
					_append_circular_room_side_floor_extension(corridor_floor_finish_geometry, floor_y, region.position.y, region.end.y, false, true)
				if is_equal_approx(region.end.x, building_size.x * 0.5):
					_append_circular_room_side_floor_extension(corridor_floor_geometry, floor_y, region.position.y, region.end.y, true, false)
					_append_circular_room_side_floor_extension(corridor_floor_finish_geometry, floor_y, region.position.y, region.end.y, true, true)
			for branch_rect in corridor_branches:
				if is_equal_approx(branch_rect.position.x, -building_size.x * 0.5):
					_append_circular_room_side_floor_extension(corridor_floor_geometry, floor_y, branch_rect.position.y, branch_rect.end.y, false, false)
					_append_circular_room_side_floor_extension(corridor_floor_finish_geometry, floor_y, branch_rect.position.y, branch_rect.end.y, false, true)
				if is_equal_approx(branch_rect.end.x, building_size.x * 0.5):
					_append_circular_room_side_floor_extension(corridor_floor_geometry, floor_y, branch_rect.position.y, branch_rect.end.y, true, false)
					_append_circular_room_side_floor_extension(corridor_floor_finish_geometry, floor_y, branch_rect.position.y, branch_rect.end.y, true, true)
		_append_floor_regions_to_geometry(corridor_floor_finish_geometry, floor_y,
			corridor_spine_regions,
			true, open_bottom_slab_mesh, stair_surface_plane)
		for branch_rect in corridor_branches:
			_append_floor_regions_to_geometry(corridor_floor_finish_geometry, floor_y, [branch_rect], true, open_bottom_slab_mesh, stair_surface_plane)

		# The positive-Z elevation is the FRONT: the player approaches from z=+22.
		# Keep the rear elevation fully glazed with windows; place the wide entry in front.
		# Generate one facade opening from each actual room bay. The merged
		# ground-floor lobby keeps its two balanced windows beside the entrance.
		var rear_windows: Array = _get_room_window_centers_for_floor(floor_index, false)
		var front_windows: Array = _get_room_window_centers_for_floor(floor_index, true)
		var rear_balcony_doors := _get_balcony_door_centers_for_floor(floor_index, false)
		var front_balcony_doors := _get_balcony_door_centers_for_floor(floor_index, true)
		var end_wall_windows: Array = _get_short_elevation_window_centers()
		var wall_base_y := floor_y - FLOOR_BASE_EMBED_DEPTH
		_append_opening_wall(geometry, unit_box, 0, -building_size.y * 0.5,
			-building_size.x * 0.5, building_size.x * 0.5, rear_windows,
			false, 0.0, WALL_HEIGHT, wall_base_y, false, rear_balcony_doors)
		_append_opening_wall(geometry, unit_box, 0, building_size.y * 0.5,
			-building_size.x * 0.5, building_size.x * 0.5, front_windows,
			floor_index == 0, 0.0, WALL_HEIGHT, wall_base_y, false, front_balcony_doors)
		# Vertical access is now fully internal. Keep both short elevations solid
		# except for their normal windows; the former exterior lift/stair door bays
		# must no longer be subtracted from the building body.
		_append_opening_wall(geometry, unit_box, 1, -building_size.x * 0.5,
			-building_size.y * 0.5, building_size.y * 0.5,
			end_wall_windows, false, 0.0, WALL_HEIGHT, wall_base_y, false, [], false)
		_append_opening_wall(geometry, unit_box, 1, building_size.x * 0.5,
			-building_size.y * 0.5, building_size.y * 0.5,
			end_wall_windows, false, 0.0, WALL_HEIGHT, wall_base_y, false, [], false)

		# Conventional bodies use room-owned sliding windows. A skyscraper uses
		# uninterrupted unitised vision-glass modules instead of punched window bays.
		if building_body_type == "Conventional Body":
			# Build the aluminium opening frames and authoritative window records.
			# Glazing itself is owned only by TestBuildingOpenableWindowGlass.
			_append_window_frame_and_record(window_frame_geometry, unit_box, 0,
				-building_size.y * 0.5, rear_windows, floor_y)
			_append_window_frame_and_record(window_frame_geometry, unit_box, 0,
				building_size.y * 0.5, front_windows, floor_y)
			_append_window_frame_and_record(window_frame_geometry, unit_box, 1,
				-building_size.x * 0.5, end_wall_windows, floor_y)
			_append_window_frame_and_record(window_frame_geometry, unit_box, 1,
				building_size.x * 0.5, end_wall_windows, floor_y)

			# Conventional-window tracks, seals and sill details remain unchanged.
			# Window tracks and seals belong to the curved perimeter shell, not the
			# straight internal partition/detail batch.
			_append_window_finish_details(window_detail_geometry, unit_box, 0,
				-building_size.y * 0.5, rear_windows, floor_y)
			_append_window_finish_details(window_detail_geometry, unit_box, 0,
				building_size.y * 0.5, front_windows, floor_y)
			_append_window_finish_details(window_detail_geometry, unit_box, 1,
				-building_size.x * 0.5, end_wall_windows, floor_y)
			_append_window_finish_details(window_detail_geometry, unit_box, 1,
				building_size.x * 0.5, end_wall_windows, floor_y)

		# Configure room bays while preserving the entrance-floor double-width lobby.
		var partition_y := floor_y - FLOOR_BASE_EMBED_DEPTH
		var rear_row_layout := _get_room_layout_for_floor(floor_index, false)
		var front_row_layout := _get_room_layout_for_floor(floor_index, true)
		var branch_door_assignments := _get_branch_facing_room_door_assignments(rear_row_layout)
		var rear_row_door_centers: Array[float] = []
		var rear_row_partition_door_centers: Array[float] = []
		var front_row_door_centers: Array[float] = []
		var rear_partition_door_openings: Array[Vector2] = []
		var front_partition_door_openings: Array[Vector2] = []
		var rear_partition_passage_openings: Array[Vector2] = []
		var front_partition_passage_openings: Array[Vector2] = []
		for room_record in rear_row_layout:
			var room_column := int(room_record["column_index"])
			if branch_door_assignments.has(room_column):
				continue
			var rear_door_center := float(room_record["center_x"])
			rear_row_door_centers.append(rear_door_center)
			rear_partition_door_openings.append(Vector2(rear_door_center - ROOM_DOOR_WIDTH * 0.5, rear_door_center + ROOM_DOOR_WIDTH * 0.5))
		rear_row_partition_door_centers = rear_row_door_centers.duplicate()
		if floor_count > 1:
			for core_record in BuildingInternalLayoutScript.get_core_room_layout(building_size.x, elevator_count, staircase_count):
				var core_center := float(core_record["center_x"])
				rear_row_partition_door_centers.append(core_center)
				rear_partition_door_openings.append(Vector2(core_center - ELEVATOR_DOOR_WIDTH * 0.5, core_center + ELEVATOR_DOOR_WIDTH * 0.5))
		for room_record in front_row_layout:
			var front_door_center := float(room_record["center_x"])
			front_row_door_centers.append(front_door_center)
			front_partition_door_openings.append(Vector2(front_door_center - ROOM_DOOR_WIDTH * 0.5, front_door_center + ROOM_DOOR_WIDTH * 0.5))
		for branch_rect in _get_corridor_branch_rectangles():
			var branch_opening := Vector2(branch_rect.position.x, branch_rect.end.x)
			if branch_rect.get_center().y < 0.0:
				rear_partition_passage_openings.append(branch_opening)
			else:
				front_partition_passage_openings.append(branch_opening)
		_append_partition_with_door_and_passage_openings(
			interior_wall_geometry, unit_box, 0, -CORRIDOR_HALF_WIDTH,
			-building_size.x * 0.5 + 0.2, building_size.x * 0.5 - 0.2,
			rear_partition_door_openings, rear_partition_passage_openings,
			PARTITION_HEIGHT, ROOM_DOOR_HEIGHT, PARTITION_THICKNESS, partition_y
		)
		_append_partition_with_door_and_passage_openings(
			interior_wall_geometry, unit_box, 0, CORRIDOR_HALF_WIDTH,
			-building_size.x * 0.5 + 0.2, building_size.x * 0.5 - 0.2,
			front_partition_door_openings, front_partition_passage_openings,
			PARTITION_HEIGHT, ROOM_DOOR_HEIGHT, PARTITION_THICKNESS, partition_y
		)
		for branch_rect in _get_corridor_branch_rectangles():
			var left_branch_door_centers: Array[float] = []
			var right_branch_door_centers: Array[float] = []
			for assignment_value in branch_door_assignments.values():
				var assignment: Dictionary = assignment_value
				var wall_x := float(assignment["wall_x"])
				var center_z := float(assignment["center_z"])
				if is_equal_approx(wall_x, branch_rect.position.x):
					left_branch_door_centers.append(center_z)
				elif is_equal_approx(wall_x, branch_rect.end.x):
					right_branch_door_centers.append(center_z)
			var left_branch_openings: Array[Vector2] = []
			for center_z in left_branch_door_centers:
				left_branch_openings.append(Vector2(center_z - ROOM_DOOR_WIDTH * 0.5, center_z + ROOM_DOOR_WIDTH * 0.5))
			var right_branch_openings: Array[Vector2] = []
			for center_z in right_branch_door_centers:
				right_branch_openings.append(Vector2(center_z - ROOM_DOOR_WIDTH * 0.5, center_z + ROOM_DOOR_WIDTH * 0.5))
			_append_partition_with_door_and_passage_openings(
				interior_wall_geometry, unit_box, 1, branch_rect.position.x,
				branch_rect.position.y, branch_rect.end.y, left_branch_openings, [],
				PARTITION_HEIGHT, ROOM_DOOR_HEIGHT, PARTITION_THICKNESS, partition_y
			)
			_append_partition_with_door_and_passage_openings(
				interior_wall_geometry, unit_box, 1, branch_rect.end.x,
				branch_rect.position.y, branch_rect.end.y, right_branch_openings, [],
				PARTITION_HEIGHT, ROOM_DOOR_HEIGHT, PARTITION_THICKNESS, partition_y
			)
		if building_body_type == "Conventional Body":
		# Stage 5.4: warm plaster returns over the room-facing side of every perimeter
			# wall. Panels stop at each window and the entrance, so glazing stays clear.
			# Room-facing perimeter cladding is the inner face of the outer shell.
			# Keep it separate so it curves with the exterior face while all actual
			# room partitions remain straight and orthogonal.
			interior_facade_cladding_panel_count += _append_interior_facade_cladding(
				perimeter_interior_shell_geometry, unit_box, 0, -building_size.y * 0.5,
				-building_size.x * 0.5, building_size.x * 0.5, rear_windows, false, 0.0, floor_y, false, rear_balcony_doors)
			interior_facade_cladding_panel_count += _append_interior_facade_cladding(
				perimeter_interior_shell_geometry, unit_box, 0, building_size.y * 0.5,
				-building_size.x * 0.5, building_size.x * 0.5, front_windows,
				floor_index == 0, 0.0, floor_y, false, front_balcony_doors)
			interior_facade_cladding_panel_count += _append_interior_facade_cladding(
				perimeter_interior_shell_geometry, unit_box, 1, -building_size.x * 0.5,
				-building_size.y * 0.5, building_size.y * 0.5,
				end_wall_windows, false, 0.0, floor_y, floor_count > 1)
			interior_facade_cladding_panel_count += _append_interior_facade_cladding(
				perimeter_interior_shell_geometry, unit_box, 1, building_size.x * 0.5,
				-building_size.y * 0.5, building_size.y * 0.5,
				end_wall_windows, false, 0.0, floor_y, floor_count > 1)
	
		# Door casing, skirting and internal dividers match the generated room bays.
		_append_partition_detail_run(interior_detail_geometry, unit_box, floor_y,
			0, -1.6, -building_size.x * 0.5 + 0.2, building_size.x * 0.5 - 0.2,
			rear_row_partition_door_centers, true)
		_append_partition_detail_run(interior_detail_geometry, unit_box, floor_y,
			0, 1.6, -building_size.x * 0.5 + 0.2, building_size.x * 0.5 - 0.2,
			front_row_door_centers, true)
		for branch_rect in _get_corridor_branch_rectangles():
			var left_branch_door_centers: Array[float] = []
			var right_branch_door_centers: Array[float] = []
			for assignment_value in branch_door_assignments.values():
				var assignment: Dictionary = assignment_value
				var wall_x := float(assignment["wall_x"])
				var center_z := float(assignment["center_z"])
				if is_equal_approx(wall_x, branch_rect.position.x):
					left_branch_door_centers.append(center_z)
				elif is_equal_approx(wall_x, branch_rect.end.x):
					right_branch_door_centers.append(center_z)
			_append_partition_detail_run(interior_detail_geometry, unit_box, floor_y,
				1, branch_rect.position.x, branch_rect.position.y, branch_rect.end.y,
				left_branch_door_centers, true)
			_append_partition_detail_run(interior_detail_geometry, unit_box, floor_y,
				1, branch_rect.end.x, branch_rect.position.y, branch_rect.end.y,
				right_branch_door_centers, true)
		_append_room_row_dividers(interior_wall_geometry, interior_detail_geometry, unit_box,
			floor_y, partition_y, rear_row_layout, -building_size.y * 0.5 + 0.2, -1.6)
		_append_room_row_dividers(interior_wall_geometry, interior_detail_geometry, unit_box,
			floor_y, partition_y, front_row_layout, 1.6, building_size.y * 0.5 - 0.2)
		# The switchback enclosure and stair flights are generated in the external west tower.
		if floor_count > 1 and stairs_enabled and is_instance_valid(internal_stair_root):
			_append_stairwell_room_walls(external_stair_geometry, unit_box, partition_y)
			var stair_lobby_depth := STAIR_ROOM_CORRIDOR_Z - STAIR_OPENING_MAX_Z
			var stair_lobby_center_z := (STAIR_ROOM_CORRIDOR_Z + STAIR_OPENING_MAX_Z) * 0.5
			_append_box(external_stair_geometry, unit_box,
				Vector3(STAIR_ROOM_WIDTH_METRES, FLOOR_SLAB_THICKNESS, stair_lobby_depth),
				Vector3(0.0, floor_y - FLOOR_SLAB_THICKNESS * 0.5, stair_lobby_center_z))
			_append_floor_finish_region(external_stair_surface_geometry, stair_surface_plane,
				floor_y, 0.0, stair_lobby_center_z,
				STAIR_ROOM_WIDTH_METRES - 0.10, stair_lobby_depth - 0.10)
			for jamb_side in [-1.0, 1.0]:
				_append_box(external_stair_detail_geometry, unit_box,
					Vector3(0.14, DOOR_HEIGHT, 0.14),
					Vector3(jamb_side * (ELEVATOR_DOOR_WIDTH * 0.5 + 0.08),
						floor_y + DOOR_HEIGHT * 0.5, STAIR_ROOM_CORRIDOR_Z))
			_append_box(external_stair_detail_geometry, unit_box,
				Vector3(ELEVATOR_DOOR_WIDTH + 0.28, 0.14, 0.14),
				Vector3(0.0, floor_y + DOOR_HEIGHT + 0.07, STAIR_ROOM_CORRIDOR_Z))
		if floor_index < floor_count - 1 and stairs_enabled and is_instance_valid(internal_stair_root):
			_append_switchback_stair_railings(external_stair_rail_geometry, unit_box, floor_y)
			_append_switchback_stair_finish(external_stair_detail_geometry, unit_box, floor_y)
			_append_switchback_stair_geometry(external_stair_geometry, unit_box, floor_y)
			_append_switchback_stair_surface_finishes(external_stair_surface_geometry, stair_surface_plane, floor_y)

		# Stage 3.4: one fixture panel per room plus eight corridor panels per floor.
		_append_ceiling_fixtures(ceiling_fixture_geometry, unit_box, floor_index)
		_append_pop_cove_lights(ceiling_fixture_geometry, unit_box, floor_index)

	building.set_meta("interior_wall_cladding_panel_count", interior_facade_cladding_panel_count)
	building.set_meta("interior_perimeter_wall_run_count", floor_count * 4)

	# Build the complete skyscraper facade once after the full floor stack is known.
	if building_body_type == "Skyscraper Body":
		_append_skyscraper_structural_frame(
			facade_graphite_geometry, skyscraper_curtainwall_geometry, unit_box
		)

	# Conventional one-to-four-floor buildings receive a real roof slab. Taller buildings stay roofless.
	if floor_count <= 4:
		_append_box(geometry, unit_box,
			Vector3(building_size.x + 0.6, FLOOR_SLAB_THICKNESS, building_size.y + 0.6),
			Vector3(0.0, building_total_height - FLOOR_SLAB_THICKNESS * 0.5, 0.0))

	# Conventional bodies use their masonry shell and original facade treatment.
	# Skyscraper bodies instead receive a separate glass curtain wall and high-rise frame.
	if building_body_type == "Conventional Body":
		_append_stage_3_1_architectural_identity(
			facade_secondary_geometry,
			facade_graphite_geometry,
			unit_box
		)
	_append_stage_3_3_entrance_detail(
		facade_secondary_geometry, glass_geometry, glazing_collision_geometry, unit_box
	)
	_append_balcony_visuals(
		balcony_deck_geometry, balcony_metal_geometry, balcony_glass_geometry,
		balcony_collision_geometry, unit_box
	)
	building.set_meta("balcony_render_batch_count", 4 if not balcony_data.is_empty() else 0)
	building.set_meta("balcony_door_opening_width_metres", BALCONY_DOOR_WIDTH)
	building.set_meta("balcony_door_opening_height_metres", BALCONY_DOOR_HEIGHT)
	building.set_meta("balcony_rail_height_metres", BALCONY_RAILING_HEIGHT)
	building.set_meta("balcony_access_door_style", "paired_sliding_glass_access_doors")
	if not balcony_data.is_empty():
		balcony_deck_geometry.generate_normals()
		balcony_deck_geometry.index()
		balcony_metal_geometry.generate_normals()
		balcony_metal_geometry.index()
		balcony_glass_geometry.index()
		balcony_collision_geometry.generate_normals()
		balcony_collision_geometry.index()
		balcony_deck_mesh = balcony_deck_geometry.commit()
		balcony_metal_mesh = balcony_metal_geometry.commit()
		balcony_glass_mesh = balcony_glass_geometry.commit()
		balcony_collision_mesh = balcony_collision_geometry.commit()
		if balcony_deck_mesh == null or balcony_metal_mesh == null or balcony_glass_mesh == null or balcony_collision_mesh == null:
			push_error("[TestFactory] One or more generated balcony mesh batches could not be committed.")
			return

	geometry.generate_normals()
	geometry.index()
	var base_mesh := geometry.commit()
	if base_mesh == null or base_mesh.get_surface_count() != 1:
		push_error("[TestFactory] Main building mesh could not be generated.")
		return

	var skyscraper_curtainwall_mesh: ArrayMesh
	if building_body_type == "Skyscraper Body":
		skyscraper_curtainwall_geometry.generate_normals()
		skyscraper_curtainwall_geometry.index()
		skyscraper_curtainwall_mesh = skyscraper_curtainwall_geometry.commit()
		if skyscraper_curtainwall_mesh == null or skyscraper_curtainwall_mesh.get_surface_count() != 1:
			push_error("[TestFactory] The Skyscraper Body opaque square-glass facade could not be generated.")
			return

	room_floor_geometry.generate_normals()
	room_floor_geometry.index()
	var room_floor_mesh := room_floor_geometry.commit()
	if room_floor_mesh == null or room_floor_mesh.get_surface_count() != 1:
		push_error("[TestFactory] Combined room floor slab mesh could not be generated.")
		return

	corridor_floor_geometry.generate_normals()
	corridor_floor_geometry.index()
	var corridor_floor_mesh := corridor_floor_geometry.commit()
	if corridor_floor_mesh == null or corridor_floor_mesh.get_surface_count() != 1:
		push_error("[TestFactory] Combined corridor floor slab mesh could not be generated.")
		return

	room_floor_finish_geometry.generate_normals()
	room_floor_finish_geometry.index()
	var room_floor_finish_mesh := room_floor_finish_geometry.commit()
	if room_floor_finish_mesh == null or room_floor_finish_mesh.get_surface_count() != 1:
		push_error("[TestFactory] Combined room floor finish mesh could not be generated.")
		return
	corridor_floor_finish_geometry.generate_normals()
	corridor_floor_finish_geometry.index()
	var corridor_floor_finish_mesh := corridor_floor_finish_geometry.commit()
	if corridor_floor_finish_mesh == null or corridor_floor_finish_mesh.get_surface_count() != 1:
		push_error("[TestFactory] Combined corridor floor finish mesh could not be generated.")
		return

	var combined_floor_mesh := ArrayMesh.new()
	combined_floor_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, room_floor_mesh.surface_get_arrays(0))
	combined_floor_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, corridor_floor_mesh.surface_get_arrays(0))
	combined_floor_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, room_floor_finish_mesh.surface_get_arrays(0))
	combined_floor_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, corridor_floor_finish_mesh.surface_get_arrays(0))
	if combined_floor_mesh.get_surface_count() != 4:
		push_error("[TestFactory] Structural slabs and patterned room/corridor top surfaces must form four grouped surfaces.")
		return

	# SurfaceTool needs one triangle batch even when this floor stack has no interior stair mesh.
	# Keep the 1 mm sentinel inside the building envelope; an off-envelope marker corrupts AABB height checks.
	_append_box(stair_surface_geometry, unit_box, Vector3(0.001, 0.001, 0.001), Vector3(0.01, 0.0, 0.01))
	stair_surface_geometry.generate_normals()
	stair_surface_geometry.index()
	var stair_surface_finish_mesh := stair_surface_geometry.commit()
	if stair_surface_finish_mesh == null or stair_surface_finish_mesh.get_surface_count() != 1:
		push_error("[TestFactory] Combined stair tread and landing finish mesh could not be generated.")
		return
	combined_floor_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, stair_surface_finish_mesh.surface_get_arrays(0))
	if combined_floor_mesh.get_surface_count() != 5:
		push_error("[TestFactory] Structural slabs and all patterned walking surfaces must share one five-surface floor mesh.")
		return
	combined_floor_mesh = _apply_building_space_planar_uvs(combined_floor_mesh)

	interior_wall_geometry.generate_normals()
	interior_wall_geometry.index()
	var interior_wall_mesh := interior_wall_geometry.commit()
	if interior_wall_mesh == null or interior_wall_mesh.get_surface_count() != 1:
		push_error("[TestFactory] Combined interior partition mesh could not be generated.")
		return
	interior_wall_mesh = _apply_building_space_planar_uvs(interior_wall_mesh)

	var perimeter_interior_shell_mesh: ArrayMesh
	if building_body_type == "Conventional Body":
		perimeter_interior_shell_geometry.generate_normals()
		perimeter_interior_shell_geometry.index()
		perimeter_interior_shell_mesh = perimeter_interior_shell_geometry.commit()
		if perimeter_interior_shell_mesh == null or perimeter_interior_shell_mesh.get_surface_count() != 1:
			push_error("[TestFactory] Curved room-facing perimeter shell mesh could not be generated.")
			return
		perimeter_interior_shell_mesh = _apply_building_space_planar_uvs(perimeter_interior_shell_mesh)

	var window_detail_mesh: ArrayMesh
	if building_body_type == "Conventional Body":
		window_detail_geometry.generate_normals()
		window_detail_geometry.index()
		window_detail_mesh = window_detail_geometry.commit()
		if window_detail_mesh == null or window_detail_mesh.get_surface_count() != 1:
			push_error("[TestFactory] Curved perimeter window finish-detail mesh could not be generated.")
			return

	_record_pop_debug("Generating profile", "Design: %s | Floors: %d | Building: %.1f × %.1f m" % [ceiling_design, floor_count, building_size.x, building_size.y])
	if not _append_pop_ceiling_design_geometry(floor_underside_geometry, ceiling_design):
		push_error("[TestFactory] The selected suspended POP profile could not be generated below the structural floor slab.")
		return
	floor_underside_geometry.generate_normals()
	floor_underside_geometry.index()
	var integrated_floor_underside_arrays: Array = floor_underside_geometry.commit_to_arrays()
	_record_pop_debug("Profile generated", "Vertex array: %d | Index array: %d" % [(integrated_floor_underside_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() if not integrated_floor_underside_arrays.is_empty() else 0, (integrated_floor_underside_arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if not integrated_floor_underside_arrays.is_empty() else 0])
	if integrated_floor_underside_arrays.is_empty() or (integrated_floor_underside_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		push_error("[TestFactory] POP floor-slab underside arrays could not be generated.")
		return

	# Keep a legacy empty surface; the real stairs are in the external tower.
	# Preserve the required mesh surface without extending the building bounds below grade.
	_append_box(stair_geometry, unit_box, Vector3(0.001, 0.001, 0.001), Vector3(0.0, 0.0, 0.0))
	stair_geometry.generate_normals()
	stair_geometry.index()
	var stair_mesh := stair_geometry.commit()
	if stair_mesh == null or stair_mesh.get_surface_count() != 1:
		push_error("[TestFactory] Staircase visual mesh could not be generated.")
		return

	var combined_mesh: ArrayMesh
	if building_body_type == "Skyscraper Body":
		# Do not render the conventional perimeter shell underneath the tower.
		# Its collision remains in the shared physics mesh, while the visible body
		# is the curtain wall and structural frame generated for this archetype.
		combined_mesh = ArrayMesh.new()
		combined_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, stair_mesh.surface_get_arrays(0))
	else:
		var combined_geometry := SurfaceTool.new()
		combined_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
		combined_geometry.append_from(base_mesh, 0, Transform3D.IDENTITY)
		combined_geometry.append_from(stair_mesh, 0, Transform3D.IDENTITY)
		combined_geometry.generate_normals()
		combined_geometry.index()
		combined_mesh = combined_geometry.commit()
	if combined_mesh == null or combined_mesh.get_surface_count() != 1:
		push_error("[TestFactory] The selected body shell and stair core could not be generated.")
		return

	facade_secondary_geometry.generate_normals()
	facade_secondary_geometry.index()
	var facade_secondary_mesh := facade_secondary_geometry.commit()
	if facade_secondary_mesh == null or facade_secondary_mesh.get_surface_count() != 1:
		push_error("[TestFactory] Secondary-concrete facade geometry could not be generated.")
		return
	combined_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, facade_secondary_mesh.surface_get_arrays(0))

	facade_graphite_geometry.generate_normals()
	facade_graphite_geometry.index()
	var facade_graphite_mesh := facade_graphite_geometry.commit()
	if facade_graphite_mesh == null or facade_graphite_mesh.get_surface_count() != 1:
		push_error("[TestFactory] Graphite facade geometry could not be generated.")
		return
	combined_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, facade_graphite_mesh.surface_get_arrays(0))
	var perimeter_inner_material := _create_stage_5_4_interior_wall_material().duplicate() as StandardMaterial3D
	perimeter_inner_material.albedo_color = interior_paint_color
	if perimeter_interior_shell_mesh != null:
		combined_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, perimeter_interior_shell_mesh.surface_get_arrays(0))

	var expected_facade_surface_count := 3 + (1 if perimeter_interior_shell_mesh != null else 0)
	if combined_mesh.get_surface_count() != expected_facade_surface_count:
		push_error("[TestFactory] Combined facade mesh has an unexpected material surface count.")
		return
	combined_mesh = _apply_building_space_planar_uvs(combined_mesh)

	glass_geometry.index()
	var glazing_mesh := glass_geometry.commit()
	if glazing_mesh == null or glazing_mesh.get_surface_count() != 1:
		push_error("[TestFactory] Combined planar entrance glazing mesh could not be generated.")
		return
	glazing_collision_geometry.generate_normals()
	glazing_collision_geometry.index()
	glazing_collision_mesh = glazing_collision_geometry.commit()
	if glazing_collision_mesh == null or glazing_collision_mesh.get_surface_count() != 1:
		push_error("[TestFactory] Depth-preserving entrance glazing collision mesh could not be generated.")
		return

	interior_detail_geometry.generate_normals()
	interior_detail_geometry.index()
	var interior_detail_mesh := interior_detail_geometry.commit()
	if interior_detail_mesh == null or interior_detail_mesh.get_surface_count() != 1:
		push_error("[TestFactory] Combined interior trim and casing mesh could not be generated.")
		return

	var window_frame_mesh: ArrayMesh = ArrayMesh.new()
	if building_body_type == "Conventional Body":
		window_frame_geometry.generate_normals()
		window_frame_geometry.index()
		window_frame_mesh = window_frame_geometry.commit()
		if window_frame_mesh == null or window_frame_mesh.get_surface_count() != 1:
			push_error("[TestFactory] Combined conventional window-frame mesh could not be generated.")
			return

	ceiling_fixture_geometry.generate_normals()
	ceiling_fixture_geometry.index()
	var ceiling_fixture_arrays: Array = ceiling_fixture_geometry.commit_to_arrays()
	if ceiling_fixture_arrays.is_empty() or (ceiling_fixture_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		push_error("[TestFactory] Combined recessed ceiling diffuser arrays could not be generated.")
		return
	# The POP relief replaces the omitted bottom faces of the actual slab geometry.
	# Both surfaces are added as raw arrays to the original floor ArrayMesh. No
	# intermediate POP mesh resource or detached ceiling object is created.
	combined_floor_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, integrated_floor_underside_arrays)
	_record_pop_debug("Underside attached", "POP geometry appended to combined floor mesh. Surface count: %d" % combined_floor_mesh.get_surface_count())
	combined_floor_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ceiling_fixture_arrays)
	combined_floor_mesh = _apply_building_space_planar_uvs(combined_floor_mesh)
	if combined_floor_mesh.get_surface_count() != 7:
		push_error("[TestFactory] Structural plates, POP underside and recessed fixtures must share exactly seven surfaces.")
		return

	var exterior_concrete_material := _create_stage_5_1_exterior_concrete_material().duplicate() as StandardMaterial3D
	exterior_concrete_material.albedo_color = exterior_paint_color
	var secondary_concrete_material := _create_stage_5_2_secondary_concrete_material()
	var graphite_facade_material := _create_stage_5_2_graphite_facade_material().duplicate() as StandardMaterial3D
	if building_body_type == "Skyscraper Body":
		# Retain the player's selected hue as a subdued anodised-metal tint,
		# rather than turning every mullion into a bright silver border.
		graphite_facade_material.albedo_color = Color("#0A1B2B")
		graphite_facade_material.metallic = 0.24
		graphite_facade_material.roughness = 0.54
	var visual := MeshInstance3D.new()
	visual.name = "TestBuildingMesh"
	visual.mesh = combined_mesh
	visual.set_surface_override_material(0, exterior_concrete_material)
	visual.set_surface_override_material(1, secondary_concrete_material)
	visual.set_surface_override_material(2, graphite_facade_material)
	if perimeter_interior_shell_mesh != null:
		visual.set_surface_override_material(3, perimeter_inner_material)
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	visual.set_meta("texture_count", 1)
	visual.set_meta("material_texture_count", 1)
	visual.set_meta("material_count", combined_mesh.get_surface_count())
	visual.set_meta("material_profile", "skyscraper_stair_core_entrance_portal_and_blue_reflective_curtainwall_with_satin_graphite_frame" if building_body_type == "Skyscraper Body" else "warm_grey_concrete_shell_entrance_portal_and_graphite_vertical_piers_floor_bands")
	visual.set_meta("building_body_type", building_body_type)
	visual.set_meta("uv_mapping_profile", "building_local_planar_uv_metres")
	visual.set_meta("texture_size_px", 128)
	visual.set_meta("render_batch_count", expected_facade_surface_count)
	visual.set_meta("single_combined_textured_mesh", true)
	visual.set_meta("exterior_paint_color", "#" + exterior_paint_color.to_html(false).to_upper())
	visual.set_meta("painted_surface_index", 2 if building_body_type == "Skyscraper Body" else 0)
	visual.set_meta("body_visual_profile", "structural_stair_core_plus_continuous_planar_blue_reflective_curtainwall_glass_with_integrated_graphite_mullions" if building_body_type == "Skyscraper Body" else "solid_concrete_perimeter_shell_with_individual_operable_windows")
	visual.set_meta("conventional_shell_visual_enabled", building_body_type == "Conventional Body")
	visual.set_meta("megacolumn_count", 0)
	visual.set_meta("secondary_structural_column_count", 0 if building_body_type == "Skyscraper Body" else 20)
	visual.set_meta("vertical_structural_column_count", int(building.get_meta("curtainwall_vertical_mullion_run_count", 0)) if building_body_type == "Skyscraper Body" else 24)
	visual.set_meta("curtainwall_panel_count", int(building.get_meta("curtainwall_panel_count", 0)))
	visual.set_meta("curtainwall_spandrel_panel_count", int(building.get_meta("curtainwall_spandrel_panel_count", 0)))
	visual.set_meta("curtainwall_integrated_mullions", building_body_type == "Skyscraper Body")
	visual.set_meta("curtainwall_generation_mode", str(building.get_meta("curtainwall_generation_mode", "not_applicable")))
	visual.set_meta("curtainwall_individual_glass_box_count", 0)
	visual.set_meta("curtainwall_surface_roughness", float(building.get_meta("curtainwall_surface_roughness", 0.0)))
	visual.set_meta("horizontal_floor_band_level_count", 0 if building_body_type == "Skyscraper Body" else maxi(0, floor_count - 1))
	var visual_surface_roles: Array = ["opaque_stair_core", "warm_grey_entrance_portal", "continuous_planar_blue_reflective_glass_with_integrated_graphite_mullions_base_crown_and_corner_caps"] if building_body_type == "Skyscraper Body" else ["light_warm_grey_concrete_shell", "warm_grey_entrance_portal", "graphite_vertical_structural_piers_and_floor_bands"]
	if perimeter_interior_shell_mesh != null:
		visual_surface_roles.append("curved_room_facing_perimeter_shell_cladding")
	visual.set_meta("material_surface_roles", visual_surface_roles)
	visual.set_meta("curved_inner_shell_surface_index", 3 if perimeter_interior_shell_mesh != null else -1)
	visual.set_meta("curved_inner_shell_surface_owner", "TestBuildingMesh" if perimeter_interior_shell_mesh != null else "")
	visual.set_meta("short_facade_elevator_clear_width_metres", 0.0)
	visual.set_meta("short_facade_elevator_floor_band_segment_count", 0 if building_body_type == "Skyscraper Body" else (floor_count - 1) * 2)
	visual.set_meta("short_facade_elevator_crown_segment_count", 2 if floor_count > 1 and floor_count <= 4 else 0)
	visual.set_meta("side_facade_legacy_vertical_access_openings_removed", true)
	visual.set_meta("long_facade_floor_band_run_count", 0 if building_body_type == "Skyscraper Body" else (floor_count - 1) * 2)
	visual.set_meta("facade_band_profile", "continuous_uniform_shared_opaque_facade_panels_on_all_four_elevations_without_visible_window_grid" if building_body_type == "Skyscraper Body" else "continuous_long_and_short_elevations_with_standard_window_openings_and_no_external_vertical_access_cutouts")
	visual.set_meta("floor_material_shared_with_building", false)
	building.add_child(visual)
	_build_automatic_roof(building)
	if building_body_type == "Skyscraper Body":
		var curtainwall_visual := MeshInstance3D.new()
		curtainwall_visual.name = "TestBuildingCurtainWallGlass"
		curtainwall_visual.mesh = skyscraper_curtainwall_mesh
		curtainwall_visual.material_override = _create_skyscraper_curtainwall_material()
		curtainwall_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		curtainwall_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		curtainwall_visual.set_meta("body_type", building_body_type)
		curtainwall_visual.set_meta("glazing_material_profile", _get_skyscraper_curtainwall_profile_name())
		curtainwall_visual.set_meta("facade_profile", "continuous_planar_opaque_blue_reflective_glazing_with_flush_integrated_graphite_mullions")
		curtainwall_visual.set_meta("geometry_generation_mode", "continuous_planar_quad_envelope")
		curtainwall_visual.set_meta("individual_raised_glass_box_count", 0)
		curtainwall_visual.set_meta("physical_elevation_plane_count", 4)
		curtainwall_visual.set_meta("glazing_is_opaque", true)
		curtainwall_visual.set_meta("glazing_surface_roughness", 0.22)
		curtainwall_visual.set_meta("glazing_surface_metallic", 0.16)
		curtainwall_visual.set_meta("glazing_surface_base_tint", "#4F91B2")
		curtainwall_visual.set_meta("glazing_surface_reflected_sky_tint", "#A8CFE2")
		curtainwall_visual.set_meta("glazing_surface_specular", 0.72)
		curtainwall_visual.set_meta("glazing_surface_clearcoat", 0.0)
		curtainwall_visual.set_meta("glazing_material_shared_with_skyscraper_awning_panels", true)
		curtainwall_visual.set_meta("glazing_module_grid_enabled", false)
		curtainwall_visual.set_meta("window_panels_use_same_facade_panel_material", true)
		curtainwall_visual.set_meta("window_panels_have_distinct_exterior_finish", false)
		curtainwall_visual.set_meta("module_grid_rendering", "disabled_shared_uniform_facade_panel_finish")
		curtainwall_visual.set_meta("render_batch_count", 1)
		curtainwall_visual.set_meta("replaces_conventional_wall_shell_visual", true)
		curtainwall_visual.set_meta("vision_panel_count", int(building.get_meta("curtainwall_panel_count", 0)))
		curtainwall_visual.set_meta("operable_room_window_count", skyscraper_awning_window_data.size())
		curtainwall_visual.set_meta("operable_window_style", "top_hung_outward_opening_full_size_shared_facade_panel_module")
		curtainwall_visual.set_meta("operable_window_panel_role", "full_size_shared_facade_panel_module")
		curtainwall_visual.set_meta("closed_operable_pane_exterior_signature", "same_shared_facade_panel_material_color_reflection_and_plane_no_separate_window_signature")
		curtainwall_visual.set_meta("closed_operable_pane_exterior_difference", 0.0)
		building.add_child(curtainwall_visual)

		building.set_meta("curtainwall_glass_render_batch_count", 1)
		building.set_meta("curtainwall_spandrel_render_batch_count", 0)
		building.set_meta("curtainwall_glass_collision_included", true)
		building.set_meta("curtainwall_spandrel_collision_included", false)
	else:
		building.set_meta("curtainwall_glass_render_batch_count", 0)
		building.set_meta("curtainwall_spandrel_render_batch_count", 0)
		building.set_meta("curtainwall_glass_collision_included", false)
		building.set_meta("curtainwall_spandrel_collision_included", false)

	if not balcony_data.is_empty():
		var balcony_deck_visual := MeshInstance3D.new()
		balcony_deck_visual.name = "TestBuildingBalconyDecks"
		balcony_deck_visual.mesh = balcony_deck_mesh
		var balcony_deck_material := _create_stage_5_1_exterior_concrete_material().duplicate() as StandardMaterial3D
		balcony_deck_material.albedo_color = exterior_paint_color
		balcony_deck_visual.material_override = balcony_deck_material
		balcony_deck_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		balcony_deck_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		balcony_deck_visual.set_meta("balcony_count", balcony_data.size())
		balcony_deck_visual.set_meta("finish_profile", "matching_exterior_concrete_with_finished_fascia_and_drip_edge")
		balcony_deck_visual.set_meta("render_batch_count", 1)
		building.add_child(balcony_deck_visual)

		var balcony_metal_visual := MeshInstance3D.new()
		balcony_metal_visual.name = "TestBuildingBalconyMetalwork"
		balcony_metal_visual.mesh = balcony_metal_mesh
		var balcony_metal_material := StandardMaterial3D.new()
		balcony_metal_material.albedo_color = Color("#343C40")
		balcony_metal_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		balcony_metal_material.metallic = 0.48
		balcony_metal_material.roughness = 0.38
		balcony_metal_visual.material_override = balcony_metal_material
		balcony_metal_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		balcony_metal_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		balcony_metal_visual.set_meta("balcony_count", balcony_data.size())
		balcony_metal_visual.set_meta("finish_profile", "satin_graphite_aluminium_supports_cap_rails_and_door_frames")
		balcony_metal_visual.set_meta("render_batch_count", 1)
		building.add_child(balcony_metal_visual)

		var balcony_glass_visual := MeshInstance3D.new()
		balcony_glass_visual.name = "TestBuildingBalconyGlassRailings"
		balcony_glass_visual.mesh = balcony_glass_mesh
		var balcony_glass_material := _create_conventional_vision_glass_material()
		balcony_glass_visual.material_override = balcony_glass_material
		balcony_glass_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		balcony_glass_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		balcony_glass_visual.set_meta("balcony_count", balcony_data.size())
		balcony_glass_visual.set_meta("glazing_material_profile", _get_building_glass_profile_name())
		balcony_glass_visual.set_meta("glazing_material_shared_across_all_building_glass", true)
		balcony_glass_visual.set_meta("glazing_geometry_profile", "planar_architectural_glass_quads_matching_skyscraper_construction")
		balcony_glass_visual.set_meta("glass_panel_depth_metres", 0.0)
		balcony_glass_visual.set_meta("finish_profile", "opaque_reflective_blue_architectural_glass")
		balcony_glass_visual.set_meta("glass_reflection_profile", "shared_skyscraper_blue_architectural_glass_reflection")
		balcony_glass_visual.set_meta("glass_transparency_enabled", false)
		balcony_glass_visual.set_meta("glazing_surface_metallic", 0.16)
		balcony_glass_visual.set_meta("glazing_surface_roughness", 0.22)
		balcony_glass_visual.set_meta("glazing_surface_specular", 0.72)
		balcony_glass_visual.set_meta("glazing_surface_clearcoat", 0.0)
		balcony_glass_visual.set_meta("glass_panel_count", balcony_data.size() * 4)
		balcony_glass_visual.set_meta("render_batch_count", 1)
		building.add_child(balcony_glass_visual)

	var floor_structure_material := _create_stage_5_3_floor_structure_material(floor_color)
	var room_floor_material := _create_stage_5_3_floor_material(floor_color, ROOM_FLOOR_ROUGHNESS, floor_design)
	var corridor_floor_material := _create_stage_5_3_floor_material(floor_color, CORRIDOR_FLOOR_ROUGHNESS, floor_design)
	var stair_surface_finish_material := _create_stage_5_3_floor_material(floor_color, 0.82, floor_design)
	var interior_floor_visual := MeshInstance3D.new()
	interior_floor_visual.name = "TestBuildingInteriorFloors"
	interior_floor_visual.mesh = combined_floor_mesh
	interior_floor_visual.set_surface_override_material(0, floor_structure_material)
	interior_floor_visual.set_surface_override_material(1, floor_structure_material)
	interior_floor_visual.set_surface_override_material(2, room_floor_material)
	interior_floor_visual.set_surface_override_material(3, corridor_floor_material)
	interior_floor_visual.set_surface_override_material(4, stair_surface_finish_material)
	interior_floor_visual.set_surface_override_material(5, _create_stage_5_5_interior_ceiling_material())
	interior_floor_visual.set_surface_override_material(6, _create_ceiling_fixture_material())
	interior_floor_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	interior_floor_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	interior_floor_visual.set_meta("floor_plate_count", floor_count)
	interior_floor_visual.set_meta("room_floor_zone_count", floor_count * 2)
	interior_floor_visual.set_meta("corridor_floor_zone_count", floor_count)
	interior_floor_visual.set_meta("structural_room_surface_index", 0)
	interior_floor_visual.set_meta("structural_corridor_surface_index", 1)
	interior_floor_visual.set_meta("room_surface_index", 2)
	interior_floor_visual.set_meta("corridor_surface_index", 3)
	interior_floor_visual.set_meta("stair_surface_index", -1)
	interior_floor_visual.set_meta("floor_zone_surface_count", 3)
	interior_floor_visual.set_meta("pattern_surface_indices", [2, 3])
	interior_floor_visual.set_meta("pattern_scope", "interior_room_and_corridor_walkable_top_surfaces")
	var floor_profile := _get_stage_5_3_floor_pattern_profile(floor_design)
	var floor_tile_width := float(floor_profile.get("width", FLOOR_TILE_SIZE_METRES)) / maxf(1.0, float(floor_profile.get("cells_x", 1.0)))
	var floor_tile_depth := float(floor_profile.get("depth", FLOOR_TILE_SIZE_METRES)) / maxf(1.0, float(floor_profile.get("cells_y", 1.0)))
	interior_floor_visual.set_meta("floor_tile_size_metres", FLOOR_TILE_SIZE_METRES)
	interior_floor_visual.set_meta("floor_tile_width_metres", floor_tile_width)
	interior_floor_visual.set_meta("floor_tile_depth_metres", floor_tile_depth)
	interior_floor_visual.set_meta("floor_design", floor_design)
	interior_floor_visual.set_meta("floor_color", "#" + floor_color.to_html(false).to_upper())
	interior_floor_visual.set_meta("stair_finish_profile", "selected_floor_design_and_color_on_all_tread_and_landing_top_surfaces")
	interior_floor_visual.set_meta("floor_finish_profile", "selected_" + floor_design.to_lower().replace(" ", "_") + "_pattern_on_all_room_corridor_and_stair_walkable_top_surfaces")
	interior_floor_visual.set_meta("floor_pattern_profile", "procedural_patterned_floor_" + floor_design.to_lower().replace(" ", "_"))
	interior_floor_visual.set_meta("uv_mapping_profile", "shared_building_local_xz_planar_uv_metres")
	interior_floor_visual.set_meta("floor_pattern_repeat_enabled", true)
	interior_floor_visual.set_meta("grout_width_metres", FLOOR_GROUT_WIDTH_METRES)
	interior_floor_visual.set_meta("surface_count", combined_floor_mesh.get_surface_count())
	interior_floor_visual.set_meta("texture_count", 2)
	interior_floor_visual.set_meta("material_count", 6)
	interior_floor_visual.set_meta("pattern_material_count", 3)
	interior_floor_visual.set_meta("structural_surface_count", 2)
	interior_floor_visual.set_meta("tread_surface_count", 0)
	interior_floor_visual.set_meta("landing_surface_count", 0)
	interior_floor_visual.set_meta("stair_finish_profile", "selected_floor_design_and_color_on_all_tread_and_landing_top_surfaces")
	interior_floor_visual.set_meta("floor_finish_profile", "selected_floor_design_on_every_walkable_room_corridor_and_stair_top_surface_with_0_8m_base_tile_scale")
	building.add_child(interior_floor_visual)
	_record_pop_debug("Ceiling mesh attached", "TestBuildingInteriorFloors added to building. Surface count: %d" % (interior_floor_visual.mesh.get_surface_count() if interior_floor_visual.mesh != null else 0))
	interior_floor_visual.set_meta("ceiling_floor_count", floor_count)
	interior_floor_visual.set_meta("ceiling_region_count", (floor_count - 1) * 4 + 1)
	interior_floor_visual.set_meta("ceiling_texture_count", 1)
	interior_floor_visual.set_meta("finish_stage", "5.5")
	interior_floor_visual.set_meta("texture_size_px", INTERIOR_CEILING_TEXTURE_SIZE)
	interior_floor_visual.set_meta("finish_profile", "pure_white_matte_gypsum_with_extruded_architectural_mouldings")
	interior_floor_visual.set_meta("pop_ceiling_color", "#" + DEFAULT_POP_CEILING_COLOR.to_html(false).to_upper())
	interior_floor_visual.set_meta("ceiling_design", ceiling_design)
	interior_floor_visual.set_meta("design_profile", _get_pop_ceiling_design_profile(ceiling_design))
	interior_floor_visual.set_meta("pop_ceiling_construction_version", POP_CEILING_CONSTRUCTION_VERSION)
	interior_floor_visual.set_meta("ceiling_cove_led_run_count", floor_count * (rooms_per_floor * 4 + 2 + _get_corridor_branch_rectangles().size() * 4))
	interior_floor_visual.set_meta("pop_corridor_branch_ceiling_count", floor_count * _get_corridor_branch_rectangles().size())
	interior_floor_visual.set_meta("ceiling_moulded_layer_count", floor_count * 3)
	interior_floor_visual.set_meta("recessed_tray_panel_count", floor_count * (rooms_per_floor + 8 + _get_corridor_branch_rectangles().size()))
	interior_floor_visual.set_meta("shadow_reveal_detail_count", floor_count * (rooms_per_floor + 8 + _get_corridor_branch_rectangles().size()))
	interior_floor_visual.set_meta("design_count", VALID_CEILING_DESIGNS.size())
	interior_floor_visual.set_meta("pop_geometry_integrated", true)
	interior_floor_visual.set_meta("architectural_ceiling_mesh", true)
	interior_floor_visual.set_meta("ceiling_geometry_owner", "TestBuildingInteriorFloors")
	interior_floor_visual.set_meta("ceiling_underside_replaced", true)
	interior_floor_visual.set_meta("pop_geometry_mode", "suspended_pop_ceiling_below_structural_slab_shared_batch")
	interior_floor_visual.set_meta("suspended_ceiling_enabled", true)
	interior_floor_visual.set_meta("pop_suspended_drop_metres", POP_SUSPENDED_CEILING_DROP_METRES)
	interior_floor_visual.set_meta("pop_total_clearance_to_slab_metres", POP_SUSPENDED_CEILING_DROP_METRES + POP_UNDERSIDE_SURFACE_INSET_METRES)
	interior_floor_visual.set_meta("pop_profile_edge_drop_metres", POP_PROFILE_EDGE_DROP_METRES)
	interior_floor_visual.set_meta("pop_edge_world_drop_from_slab_metres", POP_SUSPENDED_CEILING_DROP_METRES + POP_UNDERSIDE_SURFACE_INSET_METRES + POP_PROFILE_EDGE_DROP_METRES)
	interior_floor_visual.set_meta("physical_moulding_geometry_enabled", true)
	interior_floor_visual.set_meta("physical_moulding_zone_count", floor_count * (rooms_per_floor + 1 + _get_corridor_branch_rectangles().size()))
	interior_floor_visual.set_meta("pop_surface_inset_metres", POP_UNDERSIDE_SURFACE_INSET_METRES)
	interior_floor_visual.set_meta("pop_minimum_slab_clearance_metres", POP_SUSPENDED_CEILING_DROP_METRES + POP_UNDERSIDE_SURFACE_INSET_METRES)
	interior_floor_visual.set_meta("separate_ceiling_mesh_count", 0)
	interior_floor_visual.set_meta("room_bounds_enforced", true)
	interior_floor_visual.set_meta("stairwell_void_clearance_enforced", true)
	interior_floor_visual.set_meta("render_batch_count", 1)
	interior_floor_visual.set_meta("pop_gypsum_finish", true)
	interior_floor_visual.set_meta("fixture_material_surface_index", 6)
	interior_floor_visual.set_meta("fixture_count", floor_count * (rooms_per_floor + 8))
	interior_floor_visual.set_meta("room_fixture_count", floor_count * rooms_per_floor)
	interior_floor_visual.set_meta("corridor_fixture_count", floor_count * 8)
	interior_floor_visual.set_meta("ceiling_panel_frame_count", floor_count * (rooms_per_floor + 8 + _get_corridor_branch_rectangles().size()))
	interior_floor_visual.set_meta("ceiling_nested_room_panel_frame_count", floor_count * rooms_per_floor)
	interior_floor_visual.set_meta("ceiling_fixture_surround_count", floor_count * (rooms_per_floor + 8))
	interior_floor_visual.set_meta("ceiling_transition_detail_level_count", floor_count)
	interior_floor_visual.set_meta("ceiling_detail_finish_stage", "5.5")
	interior_floor_visual.set_meta("ceiling_surface_index", 5)
	interior_floor_visual.set_meta("uv_mapping_profile", "building_local_planar_uv_metres_2_4m_repeat")

	var interior_wall_material := _create_stage_5_4_interior_wall_material().duplicate() as StandardMaterial3D
	interior_wall_material.albedo_color = interior_paint_color

	var interior_wall_visual := MeshInstance3D.new()
	interior_wall_visual.name = "TestBuildingInteriorWalls"
	interior_wall_visual.mesh = interior_wall_mesh
	interior_wall_visual.material_override = interior_wall_material
	interior_wall_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	interior_wall_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	interior_wall_visual.set_meta("combined_partition_mesh", true)
	interior_wall_visual.set_meta("floor_count", floor_count)
	interior_wall_visual.set_meta("partition_height_metres", PARTITION_HEIGHT)
	interior_wall_visual.set_meta("partition_top_joins_upper_slab", false)
	interior_wall_visual.set_meta("partition_top_clearance_to_upper_slab_metres", FLOOR_WALL_HEIGHT - (PARTITION_HEIGHT - FLOOR_BASE_EMBED_DEPTH))
	interior_wall_visual.set_meta("partition_top_joins_pop_ceiling", is_equal_approx(PARTITION_HEIGHT - FLOOR_BASE_EMBED_DEPTH, FLOOR_WALL_HEIGHT - POP_SUSPENDED_CEILING_DROP_METRES - POP_UNDERSIDE_SURFACE_INSET_METRES - POP_PROFILE_EDGE_DROP_METRES))
	interior_wall_visual.set_meta("partition_top_clearance_to_pop_ceiling_metres", (FLOOR_WALL_HEIGHT - POP_SUSPENDED_CEILING_DROP_METRES - POP_UNDERSIDE_SURFACE_INSET_METRES - POP_PROFILE_EDGE_DROP_METRES) - (PARTITION_HEIGHT - FLOOR_BASE_EMBED_DEPTH))
	interior_wall_visual.set_meta("partition_connection_profile", "full_height_to_suspended_pop_ceiling_edge_without_visible_head_gap")
	interior_wall_visual.set_meta("surface_count", interior_wall_mesh.get_surface_count())
	interior_wall_visual.set_meta("texture_count", 1)
	interior_wall_visual.set_meta("texture_size_px", INTERIOR_WALL_TEXTURE_SIZE)
	interior_wall_visual.set_meta("uv_mapping_profile", "building_local_planar_uv_metres_1_25m_repeat")
	# Preserve Stage 5.4 coverage metadata while the curved perimeter finish
	# occupies its own surface in the combined building shell mesh.
	interior_wall_visual.set_meta("cladding_panel_count", interior_facade_cladding_panel_count)
	interior_wall_visual.set_meta("perimeter_wall_run_count", floor_count * 4)
	interior_wall_visual.set_meta("orthogonal_partition_geometry_only", true)
	interior_wall_visual.set_meta("material_finish_stage", "5.4")
	interior_wall_visual.set_meta("interior_paint_color", "#" + interior_paint_color.to_html(false).to_upper())
	building.add_child(interior_wall_visual)

	var interior_detail_material := StandardMaterial3D.new()
	interior_detail_material.albedo_color = Color("#B7C0BF")
	interior_detail_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	interior_detail_material.roughness = 0.62
	interior_detail_material.metallic = 0.08

	var interior_detail_visual := MeshInstance3D.new()
	interior_detail_visual.name = "TestBuildingInteriorDetails"
	interior_detail_visual.mesh = interior_detail_mesh
	interior_detail_visual.material_override = interior_detail_material
	interior_detail_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	interior_detail_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	interior_detail_visual.set_meta("room_door_frame_count", total_room_door_count)
	interior_detail_visual.set_meta("ceiling_edge_detail_level_count", 0)
	interior_detail_visual.set_meta("stair_tread_nosing_count", 0)
	interior_detail_visual.set_meta("stair_landing_edge_detail_count", 0)
	interior_detail_visual.set_meta("stair_finish_profile", "stair_edge_details_are_built_in_the_external_stair_module")
	interior_detail_visual.set_meta("window_horizontal_track_run_count", 0)
	interior_detail_visual.set_meta("window_vertical_seal_run_count", 0)
	interior_detail_visual.set_meta("window_sill_drip_detail_count", 0)
	interior_detail_visual.set_meta("window_finish_detail_component_count", 0)
	interior_detail_visual.set_meta("surface_count", interior_detail_mesh.get_surface_count())
	interior_detail_visual.set_meta("texture_count", 0)
	interior_detail_visual.set_meta("orthogonal_internal_detail_geometry", true)
	building.add_child(interior_detail_visual)

	if window_detail_mesh != null:
		var window_detail_visual := MeshInstance3D.new()
		window_detail_visual.name = "TestBuildingWindowDetails"
		window_detail_visual.mesh = window_detail_mesh
		window_detail_visual.material_override = interior_detail_material
		window_detail_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		window_detail_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		window_detail_visual.set_meta("window_horizontal_track_run_count", window_data.size() * 2)
		window_detail_visual.set_meta("window_vertical_seal_run_count", window_data.size() * 2)
		window_detail_visual.set_meta("window_sill_drip_detail_count", window_data.size())
		window_detail_visual.set_meta("window_finish_detail_component_count", window_data.size() * 5)
		window_detail_visual.set_meta("window_finish_profile", "dual_channel_tracks_compression_seals_and_sill_drip_edge")
		window_detail_visual.set_meta("surface_count", window_detail_mesh.get_surface_count())
		window_detail_visual.set_meta("texture_count", 0)
		window_detail_visual.set_meta("curved_perimeter_window_detail_geometry", true)
		building.add_child(window_detail_visual)

	var stair_rail_material := StandardMaterial3D.new()
	stair_rail_material.albedo_color = Color("#343A3D")
	stair_rail_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	stair_rail_material.roughness = 0.62
	stair_rail_material.metallic = 0.22

	if floor_count > 1 and stairs_enabled and is_instance_valid(internal_stair_root):
		external_stair_geometry.generate_normals()
		external_stair_geometry.index()
		var external_stair_mesh := external_stair_geometry.commit()
		external_stair_surface_geometry.generate_normals()
		external_stair_surface_geometry.index()
		var external_stair_surface_mesh := external_stair_surface_geometry.commit()
		external_stair_rail_geometry.generate_normals()
		external_stair_rail_geometry.index()
		var external_stair_rail_mesh := external_stair_rail_geometry.commit()
		external_stair_detail_geometry.generate_normals()
		external_stair_detail_geometry.index()
		var external_stair_detail_mesh := external_stair_detail_geometry.commit()
		if external_stair_mesh == null or external_stair_surface_mesh == null or external_stair_rail_mesh == null or external_stair_detail_mesh == null:
			push_error("[TestFactory] External staircase meshes could not be generated.")
			return
		var external_stair_structure := MeshInstance3D.new()
		external_stair_structure.name = "InternalStairStructure"
		external_stair_structure.mesh = external_stair_mesh
		external_stair_structure.material_override = exterior_concrete_material
		external_stair_structure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		external_stair_structure.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		internal_stair_root.add_child(external_stair_structure)
		var external_stair_finish := MeshInstance3D.new()
		external_stair_finish.name = "InternalStairWalkableFinishes"
		external_stair_finish.mesh = external_stair_surface_mesh
		external_stair_finish.material_override = stair_surface_finish_material
		external_stair_finish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		external_stair_finish.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		external_stair_finish.set_meta("tread_surface_count", (floor_count - 1) * 2 * STAIR_STEPS_PER_FLIGHT)
		external_stair_finish.set_meta("landing_surface_count", (floor_count - 1) * 2 + floor_count)
		external_stair_finish.set_meta("floor_design", floor_design)
		internal_stair_root.add_child(external_stair_finish)
		var external_stair_rails := MeshInstance3D.new()
		external_stair_rails.name = "TestBuildingStairRailings"
		external_stair_rails.mesh = external_stair_rail_mesh
		external_stair_rails.material_override = stair_rail_material
		external_stair_rails.set_meta("surface_count", external_stair_rail_mesh.get_surface_count())
		external_stair_rails.set_meta("texture_count", 0)
		external_stair_rails.set_meta("render_batch_count", 1)
		external_stair_rails.set_meta("stair_rail_finish_profile", "matte_graphite_powder_coated_metal")
		external_stair_rails.set_meta("stair_rail_color", "#343A3D")
		external_stair_rails.set_meta("stair_rail_roughness", 0.62)
		external_stair_rails.set_meta("stair_rail_metallic", 0.22)
		external_stair_rails.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		external_stair_rails.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		external_stair_rails.set_meta("flight_count", (floor_count - 1) * 2)
		external_stair_rails.set_meta("handrail_run_count", (floor_count - 1) * 4)
		external_stair_rails.set_meta("vertical_post_count", (floor_count - 1) * 4 * STAIR_STEPS_PER_FLIGHT)
		external_stair_rails.set_meta("footplate_count", (floor_count - 1) * 4 * STAIR_STEPS_PER_FLIGHT)
		external_stair_rails.set_meta("post_handrail_connector_count", (floor_count - 1) * 4 * STAIR_STEPS_PER_FLIGHT)
		external_stair_rails.set_meta("handrail_segment_count", (floor_count - 1) * 4 * (STAIR_STEPS_PER_FLIGHT - 1))
		external_stair_rails.set_meta("support_pitch_metres", STAIR_TREAD_DEPTH)
		external_stair_rails.set_meta("handrail_height_above_tread_metres", STAIR_RAIL_HEIGHT)
		var rail_half_span := STAIR_FLIGHT_WIDTH * 0.5 - STAIR_RAIL_SUPPORT_EDGE_INSET
		external_stair_rails.set_meta("support_footplates_rest_on_tread_surfaces", true)
		external_stair_rails.set_meta("every_upright_has_a_handrail_saddle_connection", true)
		external_stair_rails.set_meta("handrail_sections_follow_step_rise_and_tread_pitch", true)
		external_stair_rails.set_meta("flight_a_rail_z_positions", [STAIR_LANE_A_Z - rail_half_span, STAIR_LANE_A_Z + rail_half_span])
		external_stair_rails.set_meta("flight_b_rail_z_positions", [STAIR_LANE_B_Z - rail_half_span, STAIR_LANE_B_Z + rail_half_span])
		external_stair_rails.set_meta("alignment_profile", "one_tread_seated_upright_per_step_with_slope_aligned_rail_segments_and_wrapped_saddles")
		internal_stair_root.add_child(external_stair_rails)
		var external_stair_details := MeshInstance3D.new()
		external_stair_details.name = "ExternalStairStepAndPortalDetails"
		external_stair_details.mesh = external_stair_detail_mesh
		external_stair_details.material_override = interior_detail_material
		external_stair_details.set_meta("surface_count", external_stair_detail_mesh.get_surface_count())
		external_stair_details.set_meta("texture_count", 0)
		external_stair_details.set_meta("render_batch_count", 1)
		external_stair_details.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		external_stair_details.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		external_stair_details.set_meta("stair_tread_nosing_count", (floor_count - 1) * 2 * STAIR_STEPS_PER_FLIGHT)
		external_stair_details.set_meta("stair_landing_edge_detail_count", (floor_count - 1) * 2)
		external_stair_details.set_meta("finish_profile", "low_profile_satin_nosings_on_all_external_treads_and_landing_transitions")
		internal_stair_root.add_child(external_stair_details)
		var external_stair_collision_body := StaticBody3D.new()
		external_stair_collision_body.name = "InternalStairCollision"
		external_stair_collision_body.collision_layer = 1
		external_stair_collision_body.collision_mask = 1
		# Do not create a trimesh collider from the solid stair-step mesh.
		# Its vertical riser faces block the CharacterBody3D even though the
		# dedicated continuous ramp colliders below are intended to be walkable.
		for external_floor_index in range(floor_count - 1):
			var external_floor_y := float(external_floor_index) * FLOOR_TO_FLOOR_HEIGHT
			_add_stair_ramp_collision(external_stair_collision_body, external_floor_index, external_floor_y)
			_add_stair_landing_collision(external_stair_collision_body, external_floor_index, external_floor_y)
		var stairwell_room_lobby_floor_collision_count := 0
		for stair_room_floor_index in range(floor_count):
			var stair_room_floor_y := float(stair_room_floor_index) * FLOOR_TO_FLOOR_HEIGHT
			_add_stairwell_room_wall_collisions(external_stair_collision_body, stair_room_floor_index, stair_room_floor_y)
			# The ordinary upper-floor slabs are deliberately cut around the
			# internal core. Restore collision for the visible stairwell entry
			# lobby floor on every upper level; the central flight opening stays open.
			if stair_room_floor_index > 0 and _add_stairwell_room_lobby_floor_collision(
				external_stair_collision_body, stair_room_floor_index, stair_room_floor_y
			):
				stairwell_room_lobby_floor_collision_count += 1
		external_stair_collision_body.set_meta("stairwell_room_lobby_floor_collision_count", stairwell_room_lobby_floor_collision_count)
		external_stair_collision_body.set_meta("stairwell_room_lobby_floor_collision_enabled", stairwell_room_lobby_floor_collision_count == floor_count - 1)
		external_stair_collision_body.set_meta("stairwell_room_wall_collision_count", floor_count * 3)
		external_stair_collision_body.set_meta("stairwell_room_walls_physically_blocked", true)
		internal_stair_root.add_child(external_stair_collision_body)
		internal_stair_root.set_meta("stairwell_room_wall_collision_count", floor_count * 3)
		internal_stair_root.set_meta("stairwell_room_walls_physically_blocked", true)
		internal_stair_root.set_meta("stairwell_room_lobby_floor_collision_count", maxi(0, floor_count - 1))
		internal_stair_root.set_meta("stairwell_room_lobby_floor_collision_enabled", true)
		internal_stair_root.set_meta("stairwell_room_lobby_floor_profile", "separate_box_collision_on_each_upper_level_entry_lobby_without_closing_the_stairwell_void")
		internal_stair_root.set_meta("stairwell_room_lobby_floor_collision_depth_metres", STAIR_ROOM_CORRIDOR_Z - STAIR_OPENING_MAX_Z)
		internal_stair_root.set_meta("stairwell_room_lobby_floor_collision_center_z_metres", (STAIR_OPENING_MAX_Z + STAIR_ROOM_CORRIDOR_Z) * 0.5)
		internal_stair_root.set_meta("walkable_collision_enabled", true)
		internal_stair_root.set_meta("render_batch_count", 4)
		internal_stair_root.set_meta("is_internal_staircase_room", true)
		for additional_stair_index in range(1, internal_stair_room_records.size()):
			var additional_stair_root := internal_stair_root.duplicate() as Node3D
			additional_stair_root.name = "InternalStaircaseSystem_%02d" % (additional_stair_index + 1)
			additional_stair_root.position = Vector3(float(internal_stair_room_records[additional_stair_index]["center_x"]), 0.0, 0.0)
			additional_stair_root.set_meta("core_room_layout_record", internal_stair_room_records[additional_stair_index].duplicate(true))
			building.add_child(additional_stair_root)
			internal_stair_systems.append(additional_stair_root)
		external_stair_system = internal_stair_root
		internal_stair_root.set_meta("texture_count", 0)

	if building_body_type == "Conventional Body":
		var window_frame_visual := MeshInstance3D.new()
		window_frame_visual.name = "TestBuildingWindowFrames"
		window_frame_visual.mesh = window_frame_mesh
		window_frame_visual.material_override = stair_rail_material
		window_frame_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		window_frame_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		window_frame_visual.set_meta("surface_count", window_frame_mesh.get_surface_count())
		window_frame_visual.set_meta("texture_count", 0)
		window_frame_visual.set_meta("window_frame_opening_count", window_data.size())
		window_frame_visual.set_meta("window_frame_component_count", window_data.size() * 4)
		window_frame_visual.set_meta("window_frame_material_profile", "satin_anodized_aluminium")
		window_frame_visual.set_meta("finish_detail_stage", "5.6")
		window_frame_visual.set_meta("shared_metalwork_batch", true)
		building.add_child(window_frame_visual)

	var glazing_material: Material = _create_conventional_vision_glass_material()

	var glazing_visual := MeshInstance3D.new()
	glazing_visual.name = "TestBuildingGlazing"
	glazing_visual.mesh = glazing_mesh
	glazing_visual.material_override = glazing_material
	glazing_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glazing_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	glazing_visual.set_meta("pane_count", 3)
	glazing_visual.set_meta("window_pane_count", 0)
	glazing_visual.set_meta("static_glazing_role", "entrance_side_lights_and_transom_only")
	glazing_visual.set_meta("entrance_panel_count", 3)
	glazing_visual.set_meta("fixed_mesh_panel_count", 3)
	glazing_visual.set_meta("surface_count", glazing_mesh.get_surface_count())
	glazing_visual.set_meta("texture_count", 0)
	glazing_visual.set_meta("glazing_tint_profile", "blue_reflective_opaque_architectural_glass")
	glazing_visual.set_meta("finish_detail_stage", "5.6")
	var glazing_material_profile := _get_building_glass_profile_name()
	glazing_visual.set_meta("glazing_material_profile", glazing_material_profile)
	glazing_visual.set_meta("glazing_material_shared_across_all_building_glass", true)
	glazing_visual.set_meta("glazing_geometry_profile", "planar_architectural_glass_quads_matching_skyscraper_construction")
	glazing_visual.set_meta("glazing_collision_retains_original_panel_depth", true)
	glazing_visual.set_meta("glazing_surface_base_tint", "#4F91B2")
	glazing_visual.set_meta("glazing_surface_metallic", 0.16)
	glazing_visual.set_meta("glazing_surface_roughness", 0.22)
	glazing_visual.set_meta("glazing_surface_specular", 0.72)
	glazing_visual.set_meta("glazing_surface_clearcoat", 0.0)
	building.add_child(glazing_visual)

	_build_entrance_door_system(building)
	_build_room_door_system(building)
	_build_room_identity_architecture(building, unit_box)

	var collision_body := StaticBody3D.new()
	collision_body.name = "TestBuildingCollision"
	collision_body.collision_layer = 1
	collision_body.collision_mask = 1
	var shell_collision_geometry := SurfaceTool.new()
	shell_collision_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	shell_collision_geometry.append_from(base_mesh, 0, Transform3D.IDENTITY)
	shell_collision_geometry.append_from(facade_secondary_mesh, 0, Transform3D.IDENTITY)
	shell_collision_geometry.append_from(facade_graphite_mesh, 0, Transform3D.IDENTITY)
	if building_body_type == "Conventional Body":
		shell_collision_geometry.append_from(window_frame_mesh, 0, Transform3D.IDENTITY)
	shell_collision_geometry.append_from(glazing_collision_mesh, 0, Transform3D.IDENTITY)
	if skyscraper_curtainwall_mesh != null:
		shell_collision_geometry.append_from(skyscraper_curtainwall_mesh, 0, Transform3D.IDENTITY)
	if balcony_collision_mesh != null:
		shell_collision_geometry.append_from(balcony_collision_mesh, 0, Transform3D.IDENTITY)
	shell_collision_geometry.generate_normals()
	shell_collision_geometry.index()
	var shell_collision_mesh := shell_collision_geometry.commit()
	if shell_collision_mesh == null:
		push_error("[TestFactory] Curved perimeter shell collision mesh could not be generated.")
		return

	var interior_collision_geometry := SurfaceTool.new()
	interior_collision_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	interior_collision_geometry.append_from(room_floor_mesh, 0, Transform3D.IDENTITY)
	interior_collision_geometry.append_from(corridor_floor_mesh, 0, Transform3D.IDENTITY)
	interior_collision_geometry.append_from(interior_wall_mesh, 0, Transform3D.IDENTITY)
	interior_collision_geometry.generate_normals()
	interior_collision_geometry.index()
	var interior_collision_mesh := interior_collision_geometry.commit()
	if interior_collision_mesh == null:
		push_error("[TestFactory] Orthogonal interior floor and partition collision mesh could not be generated.")
		return

	var collision := CollisionShape3D.new()
	collision.name = "TestBuildingCollisionShape"
	collision.shape = shell_collision_mesh.create_trimesh_shape()
	collision_body.add_child(collision)
	var interior_collision := CollisionShape3D.new()
	interior_collision.name = "TestBuildingInteriorCollisionShape"
	interior_collision.shape = interior_collision_mesh.create_trimesh_shape()
	collision_body.add_child(interior_collision)
	var floor_plate_collision_count := _add_floor_plate_collisions(collision_body)
	collision_body.set_meta("walkable_floor_plate_collision_count", floor_plate_collision_count)
	building.set_meta("floor_plate_collision_shape_count", floor_plate_collision_count)
	building.set_meta("internal_stair_collision_count", 0)
	building.add_child(collision_body)
	if building_body_type == "Conventional Body":
		_build_openable_window_system(building, collision_body, unit_box)
		building.set_meta("openable_window_system_enabled", true)
	else:
		window_data.clear()
		window_panel_multimesh = null
		window_glass_multimesh = null
		window_interaction_area = null
		window_collision_shapes.clear()
		window_interaction_shapes.clear()
		_build_skyscraper_awning_window_system(building, collision_body)
		building.set_meta("window_openable_count", skyscraper_awning_window_data.size())
		building.set_meta("openable_window_system_enabled", not skyscraper_awning_window_data.is_empty())
		building.set_meta("skyscraper_awning_window_system_enabled", not skyscraper_awning_window_data.is_empty())
	_build_balcony_door_system(building)
	if not _apply_building_paint_visuals(
		building,
		exterior_paint_color,
		interior_paint_color,
		exterior_paint_gradient_enabled,
		exterior_paint_gradient_color,
		exterior_paint_gradient_direction,
		interior_paint_gradient_enabled,
		interior_paint_gradient_color,
		interior_paint_gradient_direction,
		true
	):
		push_error("[TestFactory] Building paint materials could not be applied after geometry generation.")
		return

	building.set_meta("stair_ramp_collision_nodes", (floor_count - 1) * 2)
	building.set_meta("stair_landing_collision_nodes", (floor_count - 1) * 2)
	building.set_meta("render_mesh_surface_count", combined_mesh.get_surface_count())
	building.set_meta("glass_mesh_surface_count", glazing_mesh.get_surface_count())
	building.set_meta("base_collision_mesh_surface_count", base_mesh.get_surface_count())
	building.set_meta("combined_collision_mesh_surface_count", shell_collision_mesh.get_surface_count() + interior_collision_mesh.get_surface_count())
	building.set_meta("shell_collision_mesh_surface_count", shell_collision_mesh.get_surface_count())
	building.set_meta("interior_collision_mesh_surface_count", interior_collision_mesh.get_surface_count())
	building.set_meta("window_glazing_collision_included", building_body_type == "Conventional Body")
	building.set_meta("balcony_collision_included", not balcony_data.is_empty())
	building.set_meta("balcony_door_collision_shape_count", balcony_door_collision_shapes.size())
	building.set_meta("balcony_door_interaction_shape_count", balcony_door_interaction_shapes.size())
	var body_render_batch_base := 18 if not balcony_data.is_empty() else 17
	var separated_perimeter_finish_batch_count := 2 if building_body_type == "Conventional Body" else 0
	set_meta("building_render_batch_count", body_render_batch_base + separated_perimeter_finish_batch_count + (2 if building_body_type == "Skyscraper Body" else 0))
	set_meta("building_collision_body_count", 1)
	set_meta("building_door_collision_body_count", 2)

	if building_shape == "Circle":
		var circular_result := CircularBuildingWarpScript.apply_to_building(self, building, building_size)
		if not bool(circular_result.get("ok", false)):
			push_error("[TestFactory] Circular building geometry could not be generated: %s" % str(circular_result.get("error", "Unknown geometry error.")))
			return
		set_meta("circular_building_geometry_generated", true)
		set_meta("circular_building_diameter_metres", float(circular_result.get("diameter", 0.0)))
		set_meta("circular_building_shell_radius_metres", float(circular_result.get("radius", 0.0)))
	else:
		building.set_meta("building_shape", "Square")
		building.set_meta("circular_footprint_enabled", false)
		building.set_meta("circular_central_void", false)
		building.set_meta("building_shape_geometry_profile", "orthogonal_square_footprint")
		set_meta("circular_building_geometry_generated", false)


func _append_partition_detail_run(
	tool: SurfaceTool,
	unit_box: BoxMesh,
	floor_y: float,
	axis: int,
	fixed_position: float,
	start: float,
	finish: float,
	door_centers: Array,
	add_door_frames: bool
) -> void:
	var sorted_centers: Array[float] = []
	for center_value in door_centers:
		sorted_centers.append(float(center_value))
	sorted_centers.sort()

	# Fine low-profile skirting follows each exposed face and stops exactly at door openings.
	for side in [-1.0, 1.0]:
		var face_position: float = fixed_position + side * (PARTITION_THICKNESS * 0.5 + 0.018)
		var cursor := start
		for center in sorted_centers:
			var opening_start := center - ROOM_DOOR_WIDTH * 0.5
			var opening_finish := center + ROOM_DOOR_WIDTH * 0.5
			if opening_start > cursor:
				_append_axis_box(tool, unit_box, axis, face_position, cursor, opening_start,
					0.12, 0.06, 0.035, floor_y + 0.001)
			cursor = maxf(cursor, opening_finish)
		if cursor < finish:
			_append_axis_box(tool, unit_box, axis, face_position, cursor, finish,
				0.12, 0.06, 0.035, floor_y + 0.001)

	# A narrow top cap gives every partition a finished edge without adding a node per wall.
	_append_axis_box(tool, unit_box, axis, fixed_position, start, finish,
		PARTITION_TOP_CAP_HEIGHT, PARTITION_HEIGHT - PARTITION_TOP_CAP_HEIGHT * 0.5, PARTITION_THICKNESS + 0.04, floor_y - FLOOR_BASE_EMBED_DEPTH)

	if add_door_frames:
		for center in sorted_centers:
			for side in [-1.0, 1.0]:
				var frame_face: float = fixed_position + side * (PARTITION_THICKNESS * 0.5 + 0.025)
				for jamb_side in [-1.0, 1.0]:
					if axis == 0:
						_append_box(tool, unit_box, Vector3(0.075, ROOM_DOOR_HEIGHT + 0.08, 0.045),
							Vector3(center + jamb_side * (ROOM_DOOR_WIDTH * 0.5 + 0.0375),
								floor_y + ROOM_DOOR_HEIGHT * 0.5, frame_face))
					else:
						_append_box(tool, unit_box, Vector3(0.045, ROOM_DOOR_HEIGHT + 0.08, 0.075),
							Vector3(frame_face, floor_y + ROOM_DOOR_HEIGHT * 0.5,
								center + jamb_side * (ROOM_DOOR_WIDTH * 0.5 + 0.0375)))
				if axis == 0:
					_append_box(tool, unit_box, Vector3(ROOM_DOOR_WIDTH + 0.15, 0.075, 0.045),
						Vector3(center, floor_y + ROOM_DOOR_HEIGHT + 0.0375, frame_face))
				else:
					_append_box(tool, unit_box, Vector3(0.045, 0.075, ROOM_DOOR_WIDTH + 0.15),
						Vector3(frame_face, floor_y + ROOM_DOOR_HEIGHT + 0.0375, center))



func _get_pop_ceiling_design_profile(design_name: String) -> String:
	return PopCeilingBuilder.get_profile_name(design_name)


func _create_ceiling_fixture_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#FFF1D5")
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = Color("#FFE8BD")
	material.emission_energy_multiplier = 1.15
	material.roughness = 1.0
	return material



func _append_pop_ceiling_design_geometry(geometry: SurfaceTool, design_name: String) -> bool:
	if not VALID_CEILING_DESIGNS.has(design_name):
		return false
	for floor_index in range(floor_count):
		var ceiling_y := float(floor_index + 1) * FLOOR_TO_FLOOR_HEIGHT - FLOOR_SLAB_THICKNESS - POP_SUSPENDED_CEILING_DROP_METRES
		for is_front_row in [false, true]:
			for room_record in _get_room_layout_for_floor(floor_index, is_front_row):
				var room_bounds := _get_room_pop_detail_bounds(room_record, is_front_row, floor_index)
				PopCeilingBuilder.append_room_ceiling_surface(geometry, design_name, room_bounds, ceiling_y)
				if building_shape == "Circle":
					_append_circular_room_ceiling_extension(
						geometry, ceiling_y,
						float(room_record.get("left_x", 0.0)) + POP_ROOM_DETAIL_EDGE_CLEARANCE,
						float(room_record.get("right_x", 0.0)) - POP_ROOM_DETAIL_EDGE_CLEARANCE,
						is_front_row
					)
					if float(room_record.get("left_x", 0.0)) <= -building_size.x * 0.5 + 0.21:
						_append_circular_room_side_ceiling_extension(
							geometry, ceiling_y, room_bounds.position.y, room_bounds.end.y, false
						)
					if float(room_record.get("right_x", 0.0)) >= building_size.x * 0.5 - 0.21:
						_append_circular_room_side_ceiling_extension(
							geometry, ceiling_y, room_bounds.position.y, room_bounds.end.y, true
					)

		# The corridor is its own continuous POP bay, joined edge-to-edge with the rooms.
		PopCeilingBuilder.append_corridor_ceiling_surface(
			geometry, design_name, building_size.x - 0.04,
			CORRIDOR_HALF_WIDTH * 2.0 + 0.08, ceiling_y,
			_get_corridor_detail_centers(8)
		)
		# L/T branches are separate passage bays; generate a matching POP surface
		# so their side walls also terminate directly at the ceiling perimeter.
		for branch_rect in _get_corridor_branch_rectangles():
			var branch_ceiling_bounds := _get_pop_corridor_branch_ceiling_bounds(branch_rect)
			if branch_ceiling_bounds.size.x > 0.6 and branch_ceiling_bounds.size.y > 0.6:
				PopCeilingBuilder.append_room_ceiling_surface(geometry, design_name, branch_ceiling_bounds, ceiling_y)
		if building_shape == "Circle":
			var corridor_bounds := Rect2(
				Vector2(-building_size.x * 0.5, -CORRIDOR_HALF_WIDTH),
				Vector2(building_size.x, CORRIDOR_HALF_WIDTH * 2.0)
			)
			_append_circular_room_side_ceiling_extension(
				geometry, ceiling_y, corridor_bounds.position.y, corridor_bounds.end.y, false
			)
			_append_circular_room_side_ceiling_extension(
				geometry, ceiling_y, corridor_bounds.position.y, corridor_bounds.end.y, true
			)

		# The stair tower is outside the shell, leaving all internal POP ceilings continuous.
	return true


func _append_stairwell_pop_ceiling_regions(
	geometry: SurfaceTool,
	design_name: String,
	ceiling_y: float,
	floor_index: int
) -> void:
	var edge := POP_ROOM_DETAIL_EDGE_CLEARANCE
	var core_left := STAIR_OPENING_MIN_X + edge
	var core_width := STAIR_OPENING_MAX_X - STAIR_OPENING_MIN_X - edge * 2.0
	var core_back := -building_size.y * 0.5 + edge
	var core_front := -CORRIDOR_HALF_WIDTH - edge
	if core_width <= 0.6 or core_front <= core_back:
		return

	if floor_index == floor_count - 1:
		PopCeilingBuilder.append_room_ceiling_surface(
			geometry, design_name,
			Rect2(Vector2(core_left, core_back), Vector2(core_width, core_front - core_back)),
			ceiling_y
		)
		return

	var rear_finish := minf(STAIR_OPENING_MIN_Z - edge, core_front)
	if rear_finish > core_back + 0.6:
		PopCeilingBuilder.append_room_ceiling_surface(
			geometry, design_name,
			Rect2(Vector2(core_left, core_back), Vector2(core_width, rear_finish - core_back)),
			ceiling_y
		)
	var front_start := maxf(STAIR_OPENING_MAX_Z + edge, core_back)
	if core_front > front_start + 0.6:
		PopCeilingBuilder.append_room_ceiling_surface(
			geometry, design_name,
			Rect2(Vector2(core_left, front_start), Vector2(core_width, core_front - front_start)),
			ceiling_y
		)


func _get_room_pop_detail_bounds(
	room_record: Dictionary,
	is_front_row: bool,
	floor_index: int
) -> Rect2:
	var left_x := float(room_record.get("left_x", 0.0)) + POP_ROOM_DETAIL_EDGE_CLEARANCE
	var right_x := float(room_record.get("right_x", 0.0)) - POP_ROOM_DETAIL_EDGE_CLEARANCE
	var inner_z := CORRIDOR_HALF_WIDTH + POP_ROOM_DETAIL_EDGE_CLEARANCE
	var outer_z := building_size.y * 0.5 - POP_ROOM_DETAIL_EDGE_CLEARANCE
	if right_x <= left_x or outer_z <= inner_z:
		return Rect2()

	var bounds: Rect2
	if is_front_row:
		bounds = Rect2(Vector2(left_x, inner_z), Vector2(right_x - left_x, outer_z - inner_z))
	else:
		bounds = Rect2(Vector2(left_x, -outer_z), Vector2(right_x - left_x, outer_z - inner_z))

	# Upper-floor stair openings are genuine voids. Remove the intersecting
	# rectangle from the decoration region and fit the POP profile to the
	# largest remaining clear region, rather than bridging the opening.
	if floor_index < floor_count - 1:
		var stair_void := Rect2(
			Vector2(stair_opening_min_x, STAIR_OPENING_MIN_Z),
			Vector2(
				stair_opening_max_x - stair_opening_min_x,
				STAIR_OPENING_MAX_Z - STAIR_OPENING_MIN_Z
			)
		)
		bounds = _get_largest_clear_rect(bounds, stair_void)
	return bounds


func _get_largest_clear_rect(bounds: Rect2, cutout: Rect2) -> Rect2:
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		return Rect2()
	if not bounds.intersects(cutout):
		return bounds

	var overlap := bounds.intersection(cutout)
	var candidates: Array[Rect2] = [
		Rect2(bounds.position, Vector2(overlap.position.x - bounds.position.x, bounds.size.y)),
		Rect2(Vector2(overlap.end.x, bounds.position.y), Vector2(bounds.end.x - overlap.end.x, bounds.size.y)),
		Rect2(bounds.position, Vector2(bounds.size.x, overlap.position.y - bounds.position.y)),
		Rect2(Vector2(bounds.position.x, overlap.end.y), Vector2(bounds.size.x, bounds.end.y - overlap.end.y))
	]
	var largest := Rect2()
	var largest_area := 0.0
	for candidate in candidates:
		if candidate.size.x <= 0.10 or candidate.size.y <= 0.10:
			continue
		var candidate_area := candidate.size.x * candidate.size.y
		if candidate_area > largest_area:
			largest = candidate
			largest_area = candidate_area
	return largest
func _get_corridor_detail_centers(count: int) -> Array[float]:
	var centers: Array[float] = []
	var first_x := -building_size.x * 0.5 + 4.0
	var last_x := building_size.x * 0.5 - 4.0
	if count <= 0:
		return centers
	for index in range(count):
		var fraction := 0.0 if count == 1 else float(index) / float(count - 1)
		centers.append(lerpf(first_x, last_x, fraction))
	return centers

func _append_switchback_stair_finish(tool: SurfaceTool, unit_box: BoxMesh, floor_y: float) -> void:
	var half_height := FLOOR_TO_FLOOR_HEIGHT * 0.5
	var step_rise := half_height / float(STAIR_STEPS_PER_FLIGHT)
	var stair_z_center := (STAIR_LANE_A_Z + STAIR_LANE_B_Z) * 0.5
	var landing_width := STAIR_LANE_B_Z - STAIR_LANE_A_Z + STAIR_FLIGHT_WIDTH
	var lower_landing_y := floor_y + half_height
	var upper_landing_y := floor_y + FLOOR_TO_FLOOR_HEIGHT

	# Fine satin nosings sit only on the leading edge of each tread. They are
	# visual trim; the original continuous ramp and landing collision stays intact.
	for step_index in range(STAIR_STEPS_PER_FLIGHT):
		var step_height := float(step_index + 1) * step_rise + FLOOR_BASE_EMBED_DEPTH
		var step_top_y := floor_y - FLOOR_BASE_EMBED_DEPTH + step_height
		var step_x := stair_start_x + (float(step_index) + 0.5) * STAIR_TREAD_DEPTH
		var leading_edge_x := step_x + STAIR_TREAD_DEPTH * 0.5 - STAIR_TREAD_NOSING_DEPTH * 0.5
		_append_box(tool, unit_box,
			Vector3(STAIR_TREAD_NOSING_DEPTH, STAIR_TREAD_NOSING_HEIGHT, STAIR_TREAD_NOSING_WIDTH),
			Vector3(leading_edge_x, step_top_y + STAIR_TREAD_NOSING_HEIGHT * 0.5, STAIR_LANE_A_Z))

		var return_step_x := stair_end_x - (float(step_index) + 0.5) * STAIR_TREAD_DEPTH
		var return_step_top_y := floor_y + half_height - FLOOR_BASE_EMBED_DEPTH + step_height
		var return_leading_edge_x := return_step_x - STAIR_TREAD_DEPTH * 0.5 + STAIR_TREAD_NOSING_DEPTH * 0.5
		_append_box(tool, unit_box,
			Vector3(STAIR_TREAD_NOSING_DEPTH, STAIR_TREAD_NOSING_HEIGHT, STAIR_TREAD_NOSING_WIDTH),
			Vector3(return_leading_edge_x, return_step_top_y + STAIR_TREAD_NOSING_HEIGHT * 0.5, STAIR_LANE_B_Z))

	# A matching edge strip marks the exposed edge of each transfer platform.
	_append_box(tool, unit_box,
		Vector3(STAIR_TREAD_NOSING_DEPTH, STAIR_TREAD_NOSING_HEIGHT, landing_width - 0.10),
		Vector3(stair_end_x + STAIR_LANDING_LENGTH - STAIR_TREAD_NOSING_DEPTH * 0.5,
			lower_landing_y + STAIR_TREAD_NOSING_HEIGHT * 0.5, stair_z_center))
	_append_box(tool, unit_box,
		Vector3(STAIR_TREAD_NOSING_DEPTH, STAIR_TREAD_NOSING_HEIGHT, landing_width - 0.10),
		Vector3(stair_start_x - STAIR_TRANSFER_LANDING_LENGTH + STAIR_TREAD_NOSING_DEPTH * 0.5,
			upper_landing_y + STAIR_TREAD_NOSING_HEIGHT * 0.5, stair_z_center))


func _append_switchback_stair_railings(tool: SurfaceTool, unit_box: BoxMesh, floor_y: float) -> void:
	var half_height := FLOOR_TO_FLOOR_HEIGHT * 0.5
	var step_rise := half_height / float(STAIR_STEPS_PER_FLIGHT)
	var rail_inset := STAIR_RAIL_SUPPORT_EDGE_INSET
	var rail_half_span := STAIR_FLIGHT_WIDTH * 0.5 - rail_inset
	# Each flight has two independent railing lines, inset enough for every
	# support footplate to sit completely on its own tread.
	var flight_a_rails: Array[float] = [
		STAIR_LANE_A_Z - rail_half_span,
		STAIR_LANE_A_Z + rail_half_span
	]
	var flight_b_rails: Array[float] = [
		STAIR_LANE_B_Z - rail_half_span,
		STAIR_LANE_B_Z + rail_half_span
	]

	# One support sits at the centre of every tread. Those positions are derived
	# from the actual step top heights, not from a visually approximate ramp.
	var flight_a_supports: Array[Vector3] = []
	var flight_b_supports: Array[Vector3] = []
	for step_index in range(STAIR_STEPS_PER_FLIGHT):
		var step_offset := (float(step_index) + 0.5) * STAIR_TREAD_DEPTH
		var step_top_y := floor_y + float(step_index + 1) * step_rise
		flight_a_supports.append(Vector3(
			stair_start_x + step_offset,
			step_top_y,
			0.0
		))
		flight_b_supports.append(Vector3(
			stair_end_x - step_offset,
			floor_y + half_height + float(step_index + 1) * step_rise,
			0.0
		))

	for rail_z in flight_a_rails:
		_append_stair_handrail_run(tool, unit_box, flight_a_supports, rail_z)
	for rail_z in flight_b_rails:
		_append_stair_handrail_run(tool, unit_box, flight_b_supports, rail_z)


func _append_stair_handrail_run(
	tool: SurfaceTool,
	unit_box: BoxMesh,
	support_positions: Array[Vector3],
	rail_z: float
) -> void:
	if support_positions.size() < 2:
		return
	var rail_points: Array[Vector3] = []
	for support_index in range(support_positions.size()):
		var support_position: Vector3 = support_positions[support_index]
		var rail_point := Vector3(support_position.x, support_position.y + STAIR_RAIL_HEIGHT, rail_z)
		rail_points.append(rail_point)

		# Tread-seated anchor plate: its lower face is exactly on the top of
		# the corresponding step, with no support floating above a riser.
		_append_box(tool, unit_box, Vector3(0.14, STAIR_RAIL_FOOTPLATE_HEIGHT, 0.10),
			Vector3(support_position.x,
				support_position.y + STAIR_RAIL_FOOTPLATE_HEIGHT * 0.5,
				rail_z))

		# The upright overlaps both the footplate and the underside of the saddle.
		var post_bottom := support_position.y + STAIR_RAIL_FOOTPLATE_HEIGHT - 0.008
		var post_top := rail_point.y - STAIR_RAIL_CONNECTOR_HEIGHT * 0.5 + 0.025
		var post_height := post_top - post_bottom
		if post_height <= 0.0:
			push_error("[TestFactory] Stair railing post height is not positive.")
			return
		_append_box(tool, unit_box, Vector3(STAIR_RAIL_POST_WIDTH, post_height, STAIR_RAIL_POST_WIDTH),
			Vector3(support_position.x, (post_bottom + post_top) * 0.5, rail_z))

	# Each post receives a sloped saddle sleeve. The top rail passes through the
	# sleeve and the upright enters its underside, making the connection visible.
	for support_index in range(rail_points.size()):
		var tangent: Vector3
		if support_index == 0:
			tangent = (rail_points[1] - rail_points[0]).normalized()
		elif support_index == rail_points.size() - 1:
			tangent = (rail_points[support_index] - rail_points[support_index - 1]).normalized()
		else:
			tangent = (rail_points[support_index + 1] - rail_points[support_index - 1]).normalized()
		var rail_point: Vector3 = rail_points[support_index]
		_append_beam_between(
			tool,
			unit_box,
			rail_point - tangent * 0.07,
			rail_point + tangent * 0.07,
			STAIR_RAIL_CONNECTOR_HEIGHT,
			STAIR_RAIL_CONNECTOR_DEPTH
		)

	# The top rail is made from individual sloping sections between successive
	# saddle joints, rather than a single long bar disconnected from its posts.
	for segment_index in range(rail_points.size() - 1):
		_append_beam_between(
			tool,
			unit_box,
		rail_points[segment_index],
		rail_points[segment_index + 1],
			STAIR_RAIL_HANDRAIL_THICKNESS,
			STAIR_RAIL_HANDRAIL_DEPTH
		)


func _append_beam_between(
	tool: SurfaceTool,
	unit_box: BoxMesh,
	start: Vector3,
	finish: Vector3,
	thickness: float,
	depth: float
) -> void:
	var direction := finish - start
	var beam_length := direction.length()
	if beam_length <= 0.001:
		return
	var direction_axis := direction / beam_length
	var thickness_axis := Vector3(-direction_axis.y, direction_axis.x, 0.0)
	if thickness_axis.length_squared() <= 0.000001:
		return
	thickness_axis = thickness_axis.normalized()
	# Set the beam's long axis explicitly between the two support tops. This
	# avoids the old implicit rotation/scale order and guarantees true slope.
	var beam_basis := Basis(
		direction_axis * beam_length,
		thickness_axis * thickness,
		Vector3(0.0, 0.0, depth)
	)
	tool.append_from(unit_box, 0, Transform3D(beam_basis, (start + finish) * 0.5))


func _append_switchback_stair_surface_finishes(
	tool: SurfaceTool,
	unit_plane: PlaneMesh,
	floor_y: float
) -> void:
	var half_height := FLOOR_TO_FLOOR_HEIGHT * 0.5
	var step_rise := half_height / float(STAIR_STEPS_PER_FLIGHT)
	var stair_landing_width := STAIR_LANE_B_Z - STAIR_LANE_A_Z + STAIR_FLIGHT_WIDTH
	var stair_z_center := (STAIR_LANE_A_Z + STAIR_LANE_B_Z) * 0.5
	var tread_surface_size := Vector2(STAIR_TREAD_DEPTH - STAIR_TREAD_NOSING_DEPTH,
		STAIR_TREAD_NOSING_WIDTH - 0.02)
	var tread_basis := Basis.IDENTITY.scaled(Vector3(tread_surface_size.x, 1.0, tread_surface_size.y))

	# The surface stops at the existing metal nosing; original treads, risers and
	# walkable ramp collision retain their exact dimensions and elevations.
	for step_index in range(STAIR_STEPS_PER_FLIGHT):
		var step_top_y := floor_y + float(step_index + 1) * step_rise
		var step_x := stair_start_x + (float(step_index) + 0.5) * STAIR_TREAD_DEPTH
		var flight_a_center := Vector3(step_x - STAIR_TREAD_NOSING_DEPTH * 0.5,
			step_top_y + FLOOR_FINISH_SURFACE_OFFSET, STAIR_LANE_A_Z)
		tool.append_from(unit_plane, 0, Transform3D(tread_basis, flight_a_center))

		var return_step_top_y := floor_y + half_height + float(step_index + 1) * step_rise
		var return_step_x := stair_end_x - (float(step_index) + 0.5) * STAIR_TREAD_DEPTH
		var flight_b_center := Vector3(return_step_x + STAIR_TREAD_NOSING_DEPTH * 0.5,
			return_step_top_y + FLOOR_FINISH_SURFACE_OFFSET, STAIR_LANE_B_Z)
		tool.append_from(unit_plane, 0, Transform3D(tread_basis, flight_b_center))

	var mid_landing_size := Vector2(STAIR_LANDING_LENGTH - 0.04, stair_landing_width - 0.10)
	var mid_landing_basis := Basis.IDENTITY.scaled(Vector3(mid_landing_size.x, 1.0, mid_landing_size.y))
	var mid_landing_center := Vector3(stair_end_x + STAIR_LANDING_LENGTH * 0.5,
		floor_y + half_height + FLOOR_FINISH_SURFACE_OFFSET, stair_z_center)
	tool.append_from(unit_plane, 0, Transform3D(mid_landing_basis, mid_landing_center))

	var upper_landing_size := Vector2(STAIR_TRANSFER_LANDING_LENGTH - 0.04, stair_landing_width - 0.10)
	var upper_landing_basis := Basis.IDENTITY.scaled(Vector3(upper_landing_size.x, 1.0, upper_landing_size.y))
	var upper_landing_center := Vector3(stair_start_x - STAIR_TRANSFER_LANDING_LENGTH * 0.5,
		floor_y + FLOOR_TO_FLOOR_HEIGHT + FLOOR_FINISH_SURFACE_OFFSET, stair_z_center)
	tool.append_from(unit_plane, 0, Transform3D(upper_landing_basis, upper_landing_center))


func _append_floor_finish_region(
	tool: SurfaceTool,
	unit_plane: PlaneMesh,
	floor_y: float,
	center_x: float,
	center_z: float,
	width: float,
	depth: float
) -> void:
	if width <= 0.0 or depth <= 0.0:
		return
	var finish_basis := Basis.IDENTITY.scaled(Vector3(width, 1.0, depth))
	var finish_center := Vector3(center_x, floor_y + FLOOR_FINISH_SURFACE_OFFSET, center_z)
	tool.append_from(unit_plane, 0, Transform3D(finish_basis, finish_center))


func _append_floor_finish_band(
	tool: SurfaceTool,
	unit_plane: PlaneMesh,
	floor_y: float,
	start_z: float,
	finish_z: float,
	cut_stair_opening: bool
) -> void:
	var band_depth := finish_z - start_z
	if band_depth <= 0.0:
		return
	var half_x := building_size.x * 0.5
	var opening_start_z := maxf(start_z, STAIR_OPENING_MIN_Z)
	var opening_finish_z := minf(finish_z, STAIR_OPENING_MAX_Z)
	if not cut_stair_opening or opening_finish_z <= opening_start_z:
		_append_floor_finish_region(tool, unit_plane, floor_y, 0.0,
			start_z + band_depth * 0.5, building_size.x, band_depth)
		return
	var left_width := stair_opening_min_x + half_x
	var right_width := half_x - stair_opening_max_x
	var opening_width := stair_opening_max_x - stair_opening_min_x
	var lower_depth := opening_start_z - start_z
	var upper_depth := finish_z - opening_finish_z
	var opening_center_x := (stair_opening_min_x + stair_opening_max_x) * 0.5
	if left_width > 0.0:
		_append_floor_finish_region(tool, unit_plane, floor_y,
			-half_x + left_width * 0.5, start_z + band_depth * 0.5, left_width, band_depth)
	if right_width > 0.0:
		_append_floor_finish_region(tool, unit_plane, floor_y,
			stair_opening_max_x + right_width * 0.5, start_z + band_depth * 0.5, right_width, band_depth)
	if lower_depth > 0.0:
		_append_floor_finish_region(tool, unit_plane, floor_y, opening_center_x,
			start_z + lower_depth * 0.5, opening_width, lower_depth)
	if upper_depth > 0.0:
		_append_floor_finish_region(tool, unit_plane, floor_y, opening_center_x,
			opening_finish_z + upper_depth * 0.5, opening_width, upper_depth)


func _append_floor_slab_band(
	tool: SurfaceTool,
	open_bottom_slab_mesh: ArrayMesh,
	floor_y: float,
	start_z: float,
	finish_z: float,
	cut_stair_opening: bool
) -> void:
	var band_depth := finish_z - start_z
	if band_depth <= 0.0:
		return
	var slab_center_y := floor_y - FLOOR_SLAB_THICKNESS * 0.5
	var half_x := building_size.x * 0.5
	var opening_start_z := maxf(start_z, STAIR_OPENING_MIN_Z)
	var opening_finish_z := minf(finish_z, STAIR_OPENING_MAX_Z)
	if not cut_stair_opening or opening_finish_z <= opening_start_z:
		_append_mesh_scaled(tool, open_bottom_slab_mesh, Vector3(building_size.x, FLOOR_SLAB_THICKNESS, band_depth),
			Vector3(0.0, slab_center_y, start_z + band_depth * 0.5))
		return

	# Split only the room-zone strip intersected by the stairwell void.
	var left_width := stair_opening_min_x + half_x
	var right_width := half_x - stair_opening_max_x
	var opening_width := stair_opening_max_x - stair_opening_min_x
	var lower_depth := opening_start_z - start_z
	var upper_depth := finish_z - opening_finish_z
	if left_width > 0.0:
		_append_mesh_scaled(tool, open_bottom_slab_mesh, Vector3(left_width, FLOOR_SLAB_THICKNESS, band_depth),
			Vector3(-half_x + left_width * 0.5, slab_center_y, start_z + band_depth * 0.5))
	if right_width > 0.0:
		_append_mesh_scaled(tool, open_bottom_slab_mesh, Vector3(right_width, FLOOR_SLAB_THICKNESS, band_depth),
			Vector3(stair_opening_max_x + right_width * 0.5, slab_center_y, start_z + band_depth * 0.5))
	if lower_depth > 0.0:
		_append_mesh_scaled(tool, open_bottom_slab_mesh, Vector3(opening_width, FLOOR_SLAB_THICKNESS, lower_depth),
			Vector3((stair_opening_min_x + stair_opening_max_x) * 0.5,
				slab_center_y, start_z + lower_depth * 0.5))
	if upper_depth > 0.0:
		_append_mesh_scaled(tool, open_bottom_slab_mesh, Vector3(opening_width, FLOOR_SLAB_THICKNESS, upper_depth),
			Vector3((stair_opening_min_x + stair_opening_max_x) * 0.5,
				slab_center_y, opening_finish_z + upper_depth * 0.5))


func _get_internal_core_room_rectangles() -> Array[Rect2]:
	var result: Array[Rect2] = []
	if floor_count <= 1:
		return result
	for core_record in BuildingInternalLayoutScript.get_core_room_layout(
		building_size.x, elevator_count, staircase_count
	):
		var bounds: Rect2 = core_record["bounds_xz"]
		result.append(bounds)
	return result


func _get_corridor_branch_rectangles() -> Array[Rect2]:
	return BuildingInternalLayoutScript.get_corridor_branch_rectangles(
		corridor_layout, building_size.x, building_size.y
	)


func _get_pop_corridor_branch_ceiling_bounds(branch_rect: Rect2) -> Rect2:
	# The branch meets the main corridor at its negative-Z edge. Extend that
	# endpoint by the same 40 mm as the main corridor ceiling and inset the
	# remaining edges into their walls so the POP surfaces meet without gaps.
	var edge := POP_ROOM_DETAIL_EDGE_CLEARANCE
	var start_z := branch_rect.position.y + edge
	var finish_z := -CORRIDOR_HALF_WIDTH - 0.04
	var branch_width := branch_rect.size.x - edge * 2.0
	var branch_depth := finish_z - start_z
	if branch_width <= 0.6 or branch_depth <= 0.6:
		return Rect2()
	return Rect2(Vector2(branch_rect.position.x + edge, start_z), Vector2(branch_width, branch_depth))


func _get_branch_facing_room_door_assignments(rear_row_layout: Array[Dictionary]) -> Dictionary:
	var assignments: Dictionary = {}
	if corridor_layout != "L-shaped" and corridor_layout != "T-shaped":
		return assignments
	var branches := _get_corridor_branch_rectangles()
	if branches.is_empty():
		return assignments
	var branch_rect: Rect2 = branches[0]
	var branch_center_z := branch_rect.position.y + branch_rect.size.y * 0.5

	if corridor_layout == "L-shaped":
		var selected_room: Dictionary = {}
		var best_distance := INF
		for room_record in rear_row_layout:
			var room_left := float(room_record["left_x"])
			if room_left < branch_rect.end.x - 0.05:
				continue
			var distance := absf(room_left - branch_rect.end.x)
			if distance < best_distance:
				best_distance = distance
				selected_room = room_record
		if not selected_room.is_empty():
			assignments[int(selected_room["column_index"])] = {
				"wall_x": branch_rect.end.x,
				"center_z": branch_center_z,
				"rotation_y": PI * 0.5,
				"entry_side": "L-branch"
			}
		return assignments

	var left_room: Dictionary = {}
	var right_room: Dictionary = {}
	var left_edge_distance := INF
	var right_edge_distance := INF
	for room_record in rear_row_layout:
		var room_left := float(room_record["left_x"])
		var room_right := float(room_record["right_x"])
		if room_right <= branch_rect.position.x + 0.05:
			var distance_to_branch := absf(room_right - branch_rect.position.x)
			if distance_to_branch < left_edge_distance:
				left_edge_distance = distance_to_branch
				left_room = room_record
		if room_left >= branch_rect.end.x - 0.05:
			var distance_to_branch := absf(room_left - branch_rect.end.x)
			if distance_to_branch < right_edge_distance:
				right_edge_distance = distance_to_branch
				right_room = room_record
	if not left_room.is_empty():
		assignments[int(left_room["column_index"])] = {
			"wall_x": branch_rect.position.x,
			"center_z": branch_center_z,
			"rotation_y": -PI * 0.5,
			"entry_side": "T-left-branch"
		}
	if not right_room.is_empty():
		assignments[int(right_room["column_index"])] = {
			"wall_x": branch_rect.end.x,
			"center_z": branch_center_z,
			"rotation_y": PI * 0.5,
			"entry_side": "T-right-branch"
		}
	return assignments


func _get_floor_rectangular_regions(start_z: float, finish_z: float, exclusions: Array[Rect2]) -> Array[Rect2]:
	var result: Array[Rect2] = []
	var left_x := -building_size.x * 0.5
	var right_x := building_size.x * 0.5
	if finish_z <= start_z or right_x <= left_x:
		return result
	var x_edges: Array[float] = [left_x, right_x]
	var z_edges: Array[float] = [start_z, finish_z]
	for exclusion in exclusions:
		var clipped_left := clampf(exclusion.position.x, left_x, right_x)
		var clipped_right := clampf(exclusion.end.x, left_x, right_x)
		var clipped_top := clampf(exclusion.position.y, start_z, finish_z)
		var clipped_bottom := clampf(exclusion.end.y, start_z, finish_z)
		if clipped_right > clipped_left and clipped_bottom > clipped_top:
			x_edges.append(clipped_left)
			x_edges.append(clipped_right)
			z_edges.append(clipped_top)
			z_edges.append(clipped_bottom)
	x_edges.sort()
	z_edges.sort()
	var unique_x: Array[float] = []
	var unique_z: Array[float] = []
	for edge in x_edges:
		if unique_x.is_empty() or not is_equal_approx(unique_x[-1], edge):
			unique_x.append(edge)
	for edge in z_edges:
		if unique_z.is_empty() or not is_equal_approx(unique_z[-1], edge):
			unique_z.append(edge)
	for x_index in range(unique_x.size() - 1):
		for z_index in range(unique_z.size() - 1):
			var cell_left := unique_x[x_index]
			var cell_right := unique_x[x_index + 1]
			var cell_top := unique_z[z_index]
			var cell_bottom := unique_z[z_index + 1]
			if cell_right - cell_left <= 0.001 or cell_bottom - cell_top <= 0.001:
				continue
			var cell_center := Vector2((cell_left + cell_right) * 0.5, (cell_top + cell_bottom) * 0.5)
			var excluded := false
			for exclusion in exclusions:
				if exclusion.has_point(cell_center):
					excluded = true
					break
			if not excluded:
				result.append(Rect2(Vector2(cell_left, cell_top), Vector2(cell_right - cell_left, cell_bottom - cell_top)))
	return result


func _append_floor_regions_to_geometry(
	tool: SurfaceTool,
	floor_y: float,
	regions: Array[Rect2],
	use_floor_finish: bool,
	open_bottom_slab_mesh: ArrayMesh,
	floor_finish_plane: PlaneMesh
) -> void:
	for region in regions:
		if use_floor_finish:
			_append_floor_finish_region(
				tool, floor_finish_plane, floor_y,
				region.position.x + region.size.x * 0.5,
				region.position.y + region.size.y * 0.5,
				region.size.x, region.size.y
			)
		else:
			_append_mesh_scaled(
				tool, open_bottom_slab_mesh,
				Vector3(region.size.x, FLOOR_SLAB_THICKNESS, region.size.y),
				Vector3(region.position.x + region.size.x * 0.5,
					floor_y - FLOOR_SLAB_THICKNESS * 0.5,
					region.position.y + region.size.y * 0.5)
			)


func _build_room_row_layout_in_segments(
	room_count: int,
	segments: Array[Vector2],
	merge_lobby: bool
) -> Array[Dictionary]:
	if room_count <= 0 or segments.is_empty():
		return []
	if merge_lobby and segments.size() == 1:
		return _build_room_row_layout(room_count, true)
	var capacities: Array[int] = []
	var allocations: Array[int] = []
	var total_width := 0.0
	for segment in segments:
		var segment_width := maxf(0.0, segment.y - segment.x)
		capacities.append(maxi(0, floori(segment_width / BuildingInternalLayoutScript.MIN_ROOM_WIDTH_METRES)))
		allocations.append(0)
		total_width += segment_width
	if total_width <= 0.0:
		return []
	var assigned := 0
	for index in range(segments.size()):
		var ideal := floori(float(room_count) * maxf(0.0, segments[index].y - segments[index].x) / total_width)
		allocations[index] = mini(ideal, capacities[index])
		assigned += allocations[index]
	while assigned < room_count:
		var best_index := -1
		var best_score := -INF
		for index in range(segments.size()):
			if allocations[index] >= capacities[index]:
				continue
			var width := segments[index].y - segments[index].x
			var score := width / float(allocations[index] + 1)
			if score > best_score:
				best_score = score
				best_index = index
		if best_index < 0:
			break
		allocations[best_index] += 1
		assigned += 1
	if assigned != room_count:
		return []
	var layout: Array[Dictionary] = []
	for segment_index in range(segments.size()):
		var segment_count := allocations[segment_index]
		if segment_count <= 0:
			continue
		var segment := segments[segment_index]
		var room_width := (segment.y - segment.x) / float(segment_count)
		for room_index in range(segment_count):
			var room_left := segment.x + float(room_index) * room_width
			var room_right := segment.x + float(room_index + 1) * room_width
			layout.append({
				"center_x": (room_left + room_right) * 0.5,
				"left_x": room_left,
				"right_x": room_right,
				"column_index": layout.size(),
				"is_main_lobby": false,
				"is_internal_core_adjacent": true
			})
	return layout


func _get_room_row_center_z() -> float:
	return (CORRIDOR_HALF_WIDTH + building_size.y * 0.5) * 0.5


func _append_pop_cove_lights(tool: SurfaceTool, unit_box: BoxMesh, floor_index: int) -> void:
	var ceiling_y := float(floor_index + 1) * FLOOR_TO_FLOOR_HEIGHT - FLOOR_SLAB_THICKNESS - POP_SUSPENDED_CEILING_DROP_METRES
	for is_front_row in [false, true]:
		for room_record in _get_room_layout_for_floor(floor_index, is_front_row):
			var room_bounds := _get_room_pop_detail_bounds(room_record, is_front_row, floor_index)
			PopCeilingBuilder.append_room_cove_lights(tool, unit_box, room_bounds, ceiling_y, ceiling_design)
	PopCeilingBuilder.append_corridor_cove_lights(tool, unit_box, building_size.x - 2.0, 2.78, ceiling_y)
	for branch_rect in _get_corridor_branch_rectangles():
		var branch_ceiling_bounds := _get_pop_corridor_branch_ceiling_bounds(branch_rect)
		if branch_ceiling_bounds.size.x > 0.6 and branch_ceiling_bounds.size.y > 0.6:
			PopCeilingBuilder.append_room_cove_lights(tool, unit_box, branch_ceiling_bounds, ceiling_y, ceiling_design)


func _append_ceiling_fixtures(tool: SurfaceTool, unit_box: BoxMesh, floor_index: int) -> void:
	var floor_y := float(floor_index) * FLOOR_TO_FLOOR_HEIGHT
	var ceiling_y := floor_y + FLOOR_TO_FLOOR_HEIGHT - FLOOR_SLAB_THICKNESS - POP_SUSPENDED_CEILING_DROP_METRES
	var fixture_center_y := ceiling_y - 0.022
	# Thin warm diffusers sit slightly above the visible gypsum plane, inside
	# the recessed POP surrounds, so their edges do not look surface-mounted.
	for is_front_row in [false, true]:
		var room_z := _get_room_row_center_z() if is_front_row else -_get_room_row_center_z()
		for room_record in _get_room_layout_for_floor(floor_index, is_front_row):
			_append_box(tool, unit_box, Vector3(1.30, 0.025, 0.34),
				Vector3(float(room_record["center_x"]), fixture_center_y, room_z))

	# Eight evenly spaced recessed diffusers follow the central corridor axis.
	for corridor_index in range(8):
		var corridor_x := lerpf(-building_size.x * 0.5 + 4.0, building_size.x * 0.5 - 4.0, float(corridor_index) / 7.0)
		_append_box(tool, unit_box, Vector3(1.95, 0.025, 0.22),
			Vector3(corridor_x, fixture_center_y, 0.0))


func _append_switchback_stair_geometry(tool: SurfaceTool, unit_box: BoxMesh, floor_y: float) -> void:
	var half_height := FLOOR_TO_FLOOR_HEIGHT * 0.5
	var step_rise := half_height / float(STAIR_STEPS_PER_FLIGHT)
	var stair_z_center := (STAIR_LANE_A_Z + STAIR_LANE_B_Z) * 0.5
	var stair_landing_width := STAIR_LANE_B_Z - STAIR_LANE_A_Z + STAIR_FLIGHT_WIDTH

	# Flight A climbs from west to east. Solid tapered steps form the visible treads.
	for step_index in range(STAIR_STEPS_PER_FLIGHT):
		var step_height := float(step_index + 1) * step_rise + FLOOR_BASE_EMBED_DEPTH
		var step_x := stair_start_x + (float(step_index) + 0.5) * STAIR_TREAD_DEPTH
		_append_box(tool, unit_box, Vector3(STAIR_TREAD_DEPTH, step_height, STAIR_FLIGHT_WIDTH),
			Vector3(step_x, floor_y - FLOOR_BASE_EMBED_DEPTH + step_height * 0.5, STAIR_LANE_A_Z))

	# Mid-landing joins the two parallel flights at half-floor height.
	_append_box(tool, unit_box,
		Vector3(STAIR_LANDING_LENGTH, 0.18, stair_landing_width),
		Vector3(stair_end_x + STAIR_LANDING_LENGTH * 0.5,
			floor_y + half_height - 0.09, stair_z_center))

	# Flight B returns westward and rises to the next floor.
	for step_index in range(STAIR_STEPS_PER_FLIGHT):
		var step_height := float(step_index + 1) * step_rise + FLOOR_BASE_EMBED_DEPTH
		var step_x := stair_end_x - (float(step_index) + 0.5) * STAIR_TREAD_DEPTH
		_append_box(tool, unit_box, Vector3(STAIR_TREAD_DEPTH, step_height, STAIR_FLIGHT_WIDTH),
			Vector3(step_x, floor_y + half_height - FLOOR_BASE_EMBED_DEPTH + step_height * 0.5, STAIR_LANE_B_Z))

	# Upper transfer landing is a short cross-platform: Flight B exits at its east edge,
	# and the next floor's Flight A begins from that same edge in the other lane.
	_append_box(tool, unit_box,
		Vector3(STAIR_TRANSFER_LANDING_LENGTH, 0.18, stair_landing_width),
		Vector3(stair_start_x - STAIR_TRANSFER_LANDING_LENGTH * 0.5,
			floor_y + FLOOR_TO_FLOOR_HEIGHT - 0.09, stair_z_center))


func _add_floor_plate_collisions(collision_body: StaticBody3D) -> int:
	var collision_count := 0
	for floor_index in range(floor_count):
		var floor_y := float(floor_index) * FLOOR_TO_FLOOR_HEIGHT
		var core_exclusions: Array[Rect2] = []
		if floor_index > 0:
			core_exclusions = _get_internal_core_room_rectangles()
		var branch_rectangles := _get_corridor_branch_rectangles()
		var rear_exclusions: Array[Rect2] = core_exclusions.duplicate()
		var front_exclusions: Array[Rect2] = []
		for branch_rect in branch_rectangles:
			if branch_rect.get_center().y < 0.0:
				rear_exclusions.append(branch_rect)
			else:
				front_exclusions.append(branch_rect)
		var rear_regions := _get_floor_rectangular_regions(
			-building_size.y * 0.5, -CORRIDOR_HALF_WIDTH, rear_exclusions
		)
		var front_regions := _get_floor_rectangular_regions(
			CORRIDOR_HALF_WIDTH, building_size.y * 0.5, front_exclusions
		)
		var region_index := 0
		for region in rear_regions:
			if _add_floor_plate_collision_box(
				collision_body, floor_index, region_index,
				Vector3(region.position.x + region.size.x * 0.5,
					floor_y - FLOOR_SLAB_THICKNESS * 0.5,
					region.position.y + region.size.y * 0.5),
				Vector3(region.size.x, FLOOR_SLAB_THICKNESS, region.size.y)
			):
				collision_count += 1
			region_index += 1
		for region in front_regions:
			if _add_floor_plate_collision_box(
				collision_body, floor_index, region_index,
				Vector3(region.position.x + region.size.x * 0.5,
					floor_y - FLOOR_SLAB_THICKNESS * 0.5,
					region.position.y + region.size.y * 0.5),
				Vector3(region.size.x, FLOOR_SLAB_THICKNESS, region.size.y)
			):
				collision_count += 1
			region_index += 1
		if _add_floor_plate_collision_box(
			collision_body, floor_index, region_index,
			Vector3(0.0, floor_y - FLOOR_SLAB_THICKNESS * 0.5, 0.0),
			Vector3(building_size.x, FLOOR_SLAB_THICKNESS, CORRIDOR_HALF_WIDTH * 2.0)
		):
			collision_count += 1
		region_index += 1
		for branch_rect in branch_rectangles:
			if _add_floor_plate_collision_box(
				collision_body, floor_index, region_index,
				Vector3(branch_rect.position.x + branch_rect.size.x * 0.5,
					floor_y - FLOOR_SLAB_THICKNESS * 0.5,
					branch_rect.position.y + branch_rect.size.y * 0.5),
				Vector3(branch_rect.size.x, FLOOR_SLAB_THICKNESS, branch_rect.size.y)
			):
				collision_count += 1
			region_index += 1
	return collision_count


func _add_floor_plate_collision_box(
	collision_body: StaticBody3D,
	floor_index: int,
	region_index: int,
	center: Vector3,
	dimensions: Vector3
) -> bool:
	if dimensions.x <= 0.0 or dimensions.y <= 0.0 or dimensions.z <= 0.0:
		return false
	var collision_shape := CollisionShape3D.new()
	collision_shape.name = "FloorPlateCollision_Floor%02d_Region%02d" % [floor_index + 1, region_index + 1]
	var box := BoxShape3D.new()
	box.size = dimensions
	collision_shape.shape = box
	collision_shape.position = center
	collision_body.add_child(collision_shape)
	return true


func _add_stair_ramp_collision(collision_body: StaticBody3D, floor_index: int, floor_y: float) -> void:
	var half_height := FLOOR_TO_FLOOR_HEIGHT * 0.5
	var horizontal_run := stair_end_x - stair_start_x
	var slope_angle := atan(half_height / horizontal_run)
	var ramp_length := horizontal_run / cos(slope_angle)
	var ramp_thickness := 0.12
	var ramp_width := STAIR_FLIGHT_WIDTH - 0.10
	var center_x := (stair_start_x + stair_end_x) * 0.5

	for flight_index in range(2):
		var ramp := CollisionShape3D.new()
		ramp.name = "StairRampCollision_Floor%02d_Flight%s" % [
			floor_index + 1, "A" if flight_index == 0 else "B"
		]
		var ramp_shape := BoxShape3D.new()
		ramp_shape.size = Vector3(ramp_length, ramp_thickness, ramp_width)
		ramp.shape = ramp_shape
		var base_y := floor_y if flight_index == 0 else floor_y + half_height
		var lane_z := STAIR_LANE_A_Z if flight_index == 0 else STAIR_LANE_B_Z
		ramp.position = Vector3(
			center_x,
			base_y + half_height * 0.5 - ramp_thickness * 0.5 * cos(slope_angle),
			lane_z
		)
		ramp.rotation.z = slope_angle if flight_index == 0 else -slope_angle
		collision_body.add_child(ramp)



func _add_stairwell_room_wall_collisions(
	collision_body: StaticBody3D,
	floor_index: int,
	floor_y: float
) -> void:
	var wall_center_y := floor_y - FLOOR_BASE_EMBED_DEPTH + PARTITION_HEIGHT * 0.5
	var side_wall_depth := STAIR_ROOM_CORRIDOR_Z - STAIR_ROOM_REAR_Z
	var side_wall_center_z := (STAIR_ROOM_REAR_Z + STAIR_ROOM_CORRIDOR_Z) * 0.5
	_add_named_static_collision_box(
		collision_body,
		"StairwellRoomWallCollision_Floor%02d_Left" % (floor_index + 1),
		Vector3(PARTITION_THICKNESS, PARTITION_HEIGHT, side_wall_depth),
		Vector3(STAIR_OPENING_MIN_X, wall_center_y, side_wall_center_z)
	)
	_add_named_static_collision_box(
		collision_body,
		"StairwellRoomWallCollision_Floor%02d_Right" % (floor_index + 1),
		Vector3(PARTITION_THICKNESS, PARTITION_HEIGHT, side_wall_depth),
		Vector3(STAIR_OPENING_MAX_X, wall_center_y, side_wall_center_z)
	)
	_add_named_static_collision_box(
		collision_body,
		"StairwellRoomWallCollision_Floor%02d_Rear" % (floor_index + 1),
		Vector3(STAIR_OPENING_MAX_X - STAIR_OPENING_MIN_X, PARTITION_HEIGHT, PARTITION_THICKNESS),
		Vector3((STAIR_OPENING_MIN_X + STAIR_OPENING_MAX_X) * 0.5, wall_center_y, STAIR_ROOM_REAR_Z)
	)


func _add_stairwell_room_lobby_floor_collision(
	collision_body: StaticBody3D,
	floor_index: int,
	floor_y: float
) -> bool:
	# Match the existing lobby slab generated in _build_test_factory_building.
	# Core floors are excluded from the general floor plate, so these upper-level
	# lobby sections need their own physical support. Do not cover the stair shaft.
	var lobby_depth := STAIR_ROOM_CORRIDOR_Z - STAIR_OPENING_MAX_Z
	if lobby_depth <= 0.01:
		return false
	var lobby_center_z := (STAIR_OPENING_MAX_Z + STAIR_ROOM_CORRIDOR_Z) * 0.5
	var collision_shape := CollisionShape3D.new()
	collision_shape.name = "StairwellRoomLobbyFloorCollision_Floor%02d" % (floor_index + 1)
	var box := BoxShape3D.new()
	box.size = Vector3(STAIR_ROOM_WIDTH_METRES, FLOOR_SLAB_THICKNESS, lobby_depth)
	collision_shape.shape = box
	collision_shape.position = Vector3(0.0, floor_y - FLOOR_SLAB_THICKNESS * 0.5, lobby_center_z)
	collision_body.add_child(collision_shape)
	return true


func _add_named_static_collision_box(
	collision_body: StaticBody3D,
	shape_name: String,
	dimensions: Vector3,
	center: Vector3
) -> void:
	var collision_shape := CollisionShape3D.new()
	collision_shape.name = shape_name
	var box := BoxShape3D.new()
	box.size = dimensions
	collision_shape.shape = box
	collision_shape.position = center
	collision_body.add_child(collision_shape)

func _add_stair_landing_collision(collision_body: StaticBody3D, floor_index: int, floor_y: float) -> void:
	var stair_z_center := (STAIR_LANE_A_Z + STAIR_LANE_B_Z) * 0.5
	var stair_landing_width := STAIR_LANE_B_Z - STAIR_LANE_A_Z + STAIR_FLIGHT_WIDTH
	var half_height := FLOOR_TO_FLOOR_HEIGHT * 0.5

	var mid_landing := CollisionShape3D.new()
	mid_landing.name = "StairLandingCollision_Floor%02d_Mid" % (floor_index + 1)
	var mid_shape := BoxShape3D.new()
	mid_shape.size = Vector3(STAIR_LANDING_LENGTH, 0.18, stair_landing_width)
	mid_landing.shape = mid_shape
	mid_landing.position = Vector3(
		stair_end_x + STAIR_LANDING_LENGTH * 0.5,
		floor_y + half_height - 0.09,
		stair_z_center
	)
	collision_body.add_child(mid_landing)

	var upper_landing := CollisionShape3D.new()
	upper_landing.name = "StairLandingCollision_Floor%02d_Upper" % (floor_index + 1)
	var upper_shape := BoxShape3D.new()
	upper_shape.size = Vector3(STAIR_TRANSFER_LANDING_LENGTH, 0.18, stair_landing_width)
	upper_landing.shape = upper_shape
	upper_landing.position = Vector3(
		stair_start_x - STAIR_TRANSFER_LANDING_LENGTH * 0.5,
		floor_y + FLOOR_TO_FLOOR_HEIGHT - 0.09,
		stair_z_center
	)
	collision_body.add_child(upper_landing)


func _get_long_facade_opening_records(is_front_row: bool) -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	for floor_index in range(floor_count):
		for center_value in _get_room_window_centers_for_floor(floor_index, is_front_row):
			records.append({"center": float(center_value), "width": WINDOW_WIDTH, "kind": "window"})
		for center_value in _get_balcony_door_centers_for_floor(floor_index, is_front_row):
			records.append({"center": float(center_value), "width": BALCONY_DOOR_WIDTH, "kind": "balcony_door"})
	if is_front_row:
		records.append({"center": 0.0, "width": _get_front_entry_door_width(), "kind": "entrance"})
	return records


func _facade_surface_distance(axis: int, fixed_position: float, from_along: float, to_along: float) -> float:
	if building_shape != "Circle":
		return absf(to_along - from_along)
	var segment_count := 24
	var previous := Vector3(from_along, 0.0, fixed_position) if axis == 0 else Vector3(fixed_position, 0.0, from_along)
	previous = CircularBuildingWarpScript.map_point(previous, building_size)
	var distance := 0.0
	for segment_index in range(1, segment_count + 1):
		var along := lerpf(from_along, to_along, float(segment_index) / float(segment_count))
		var point := Vector3(along, 0.0, fixed_position) if axis == 0 else Vector3(fixed_position, 0.0, along)
		point = CircularBuildingWarpScript.map_point(point, building_size)
		distance += previous.distance_to(point)
		previous = point
	return distance


func _facade_pier_clears_openings(
	axis: int,
	fixed_position: float,
	pier_center: float,
	pier_width: float,
	opening_records: Array[Dictionary]
) -> bool:
	var pier_half_width := pier_width * 0.5
	var mapped_pier_half_width := maxf(
		_facade_surface_distance(axis, fixed_position, pier_center, pier_center - pier_half_width),
		_facade_surface_distance(axis, fixed_position, pier_center, pier_center + pier_half_width)
	)
	for opening in opening_records:
		var opening_center := float(opening.get("center", 0.0))
		var opening_half_width := float(opening.get("width", WINDOW_WIDTH)) * 0.5
		var mapped_opening_half_width := maxf(
			_facade_surface_distance(axis, fixed_position, opening_center, opening_center - opening_half_width),
			_facade_surface_distance(axis, fixed_position, opening_center, opening_center + opening_half_width)
		)
		var centreline_gap := _facade_surface_distance(axis, fixed_position, pier_center, opening_center)
		if centreline_gap <= mapped_pier_half_width + mapped_opening_half_width + 0.14:
			return false
	return true


func _get_long_facade_pier_x_centers(is_front_row: bool) -> Array[float]:
	var half_width := building_size.x * 0.5
	var window_centers: Array = []
	for floor_index in range(mini(floor_count, 2)):
		window_centers.append_array(_get_room_window_centers_for_floor(floor_index, is_front_row))
	window_centers.sort()
	var opening_records := _get_long_facade_opening_records(is_front_row)
	var minimum_clearance := (WINDOW_WIDTH + LONG_FACADE_PIER_WIDTH) * 0.5 + 0.10
	var safe_centers: Array[float] = []
	for index in range(window_centers.size() - 1):
		var left_window := float(window_centers[index])
		var right_window := float(window_centers[index + 1])
		var safe_left := left_window + minimum_clearance
		var safe_right := right_window - minimum_clearance
		if safe_right >= safe_left:
			var candidate := (safe_left + safe_right) * 0.5
			if _facade_pier_clears_openings(0, (1.0 if is_front_row else -1.0) * (building_size.y * 0.5 + 0.26), candidate, LONG_FACADE_PIER_WIDTH, opening_records):
				safe_centers.append(candidate)
	if not is_front_row:
		var core_rooms := BuildingInternalLayoutScript.get_core_room_layout(
			building_size.x, elevator_count, staircase_count
		)
		if not core_rooms.is_empty():
			var core_left := float(core_rooms[0]["left_x"])
			var core_right := float(core_rooms[core_rooms.size() - 1]["right_x"])
			for index in range(3):
				var core_pier_x := lerpf(core_left, core_right, float(index + 1) / 4.0)
				if _facade_pier_clears_openings(0, (1.0 if is_front_row else -1.0) * (building_size.y * 0.5 + 0.26), core_pier_x, LONG_FACADE_PIER_WIDTH, opening_records):
					safe_centers.append(core_pier_x)
	for edge_x in [-half_width + 0.9, half_width - 0.9]:
		if _facade_pier_clears_openings(0, (1.0 if is_front_row else -1.0) * (building_size.y * 0.5 + 0.26), edge_x, LONG_FACADE_PIER_WIDTH, opening_records):
			safe_centers.append(edge_x)
	safe_centers.sort()
	var preferred_centers: Array[float] = LONG_FACADE_PIER_X_CENTERS
	if not is_front_row:
		preferred_centers = [-14.6, -5.5, 3.5, 12.2, 16.1, 19.9]
	var selected_centers: Array[float] = []
	for preferred_x in preferred_centers:
		var best_center := 0.0
		var best_distance := 1.0e20
		var found_candidate := false
		for candidate_x in safe_centers:
			var already_selected := false
			for selected_x in selected_centers:
				if absf(selected_x - candidate_x) < 0.05:
					already_selected = true
					break
			if already_selected:
				continue
			if not _facade_pier_clears_openings(0, (1.0 if is_front_row else -1.0) * (building_size.y * 0.5 + 0.26), candidate_x, LONG_FACADE_PIER_WIDTH, opening_records):
				continue
			var distance := absf(preferred_x - candidate_x)
			if distance < best_distance:
				best_distance = distance
				best_center = candidate_x
				found_candidate = true
		if found_candidate:
			selected_centers.append(best_center)
	selected_centers.sort()
	return selected_centers


func _get_short_facade_pier_z_centers() -> Array[float]:
	var half_depth := building_size.y * 0.5
	var room_depth := half_depth - CORRIDOR_HALF_WIDTH - 0.2
	var short_window_centers := _get_short_elevation_window_centers()
	if short_window_centers.size() < 4:
		return []
	var near_window_center := float(short_window_centers[2])
	var far_window_center := float(short_window_centers[3])
	var window_pair_midpoint := (near_window_center + far_window_center) * 0.5
	var outer_pier_center := half_depth - 1.0
	var inner_pier_center := CORRIDOR_HALF_WIDTH + maxf(0.5, room_depth * 0.10)
	var candidates: Array[float] = [
		-outer_pier_center, -window_pair_midpoint, -inner_pier_center,
		inner_pier_center, window_pair_midpoint, outer_pier_center
	]
	var opening_records: Array[Dictionary] = []
	for center_value in short_window_centers:
		opening_records.append({
			"center": float(center_value),
			"width": _get_window_opening_width(1),
			"kind": "window"
		})
	var safe_centers: Array[float] = []
	for candidate in candidates:
		if _facade_pier_clears_openings(1, building_size.x * 0.5 + 0.26, candidate, 0.64, opening_records) and _facade_pier_clears_openings(1, -building_size.x * 0.5 - 0.26, candidate, 0.64, opening_records):
			safe_centers.append(candidate)
	return safe_centers


func _append_stage_3_1_architectural_identity(
	_secondary_tool: SurfaceTool,
	graphite_tool: SurfaceTool,
	unit_box: BoxMesh
) -> void:
	var pier_height := building_total_height - FLOOR_SLAB_THICKNESS
	var pier_center_y := pier_height * 0.5 - FLOOR_BASE_EMBED_DEPTH
	var front_back_z := building_size.y * 0.5 + 0.26
	var side_x := building_size.x * 0.5 + 0.26

	# Full-height structural piers now use the same restrained graphite finish as
	# the horizontal floor datums, creating a consistent vertical/horizontal frame.
	# Keep each pier centred in a continuous concrete mullion between window bays.
	# The +/-8.8 m positions clear both the standard upper-floor windows and the
	# wider ground-floor lobby windows; omitting a centre pier preserves the entry.
	var rear_pier_centers := _get_long_facade_pier_x_centers(false)
	var front_pier_centers := _get_long_facade_pier_x_centers(true)
	for facade_z in [-front_back_z, front_back_z]:
		var elevation_pier_centers := front_pier_centers if facade_z > 0.0 else rear_pier_centers
		for pier_x in elevation_pier_centers:
			_append_box(graphite_tool, unit_box, Vector3(LONG_FACADE_PIER_WIDTH, pier_height, 0.58),
				Vector3(pier_x, pier_center_y, facade_z))

	var short_facade_pier_z: Array[float] = _get_short_facade_pier_z_centers()
	for facade_x in [-side_x, side_x]:
		for pier_z in short_facade_pier_z:
			_append_box(graphite_tool, unit_box, Vector3(0.58, pier_height, 0.64),
				Vector3(facade_x, pier_center_y, pier_z))

	# Graphite floor bands create one continuous horizontal datum on every elevation.
	for floor_index in range(1, floor_count):
		var band_y := float(floor_index) * FLOOR_TO_FLOOR_HEIGHT - 0.08
		for facade_z in [-building_size.y * 0.5 - 0.18, building_size.y * 0.5 + 0.18]:
			_append_box(graphite_tool, unit_box, Vector3(building_size.x + 0.50, 0.20, 0.46),
				Vector3(0.0, band_y, facade_z))
		for facade_x in [-building_size.x * 0.5 - 0.18, building_size.x * 0.5 + 0.18]:
			# The lift cabins occupy the centre of both short elevations. Split these
			# exterior datums around the shaft so no graphite band overlaps the cabin
			# side walls or can appear inside the moving passenger compartment.
			_append_short_facade_band(
				graphite_tool, unit_box, facade_x, band_y, 0.46, 0.20, 0.25
			)

	# Only conventional one-to-four-floor buildings receive the restrained roof crown.
	if floor_count <= 4:
		var crown_y := building_total_height - 0.34
		for facade_z in [-building_size.y * 0.5 - 0.20, building_size.y * 0.5 + 0.20]:
			_append_box(graphite_tool, unit_box, Vector3(building_size.x + 0.72, 0.32, 0.64),
				Vector3(0.0, crown_y, facade_z))
		for facade_x in [-building_size.x * 0.5 - 0.20, building_size.x * 0.5 + 0.20]:
			_append_short_facade_band(
				graphite_tool, unit_box, facade_x, crown_y, 0.64, 0.32, 0.36
			)

	


func _append_short_facade_band(
	graphite_tool: SurfaceTool,
	unit_box: BoxMesh,
	facade_x: float,
	center_y: float,
	band_depth: float,
	band_height: float,
	end_extension: float
) -> void:
	# The lift and staircase are now inside the building. Keep the graphite
	# datum continuous across the full short elevation instead of preserving
	# the obsolete exterior shaft clearance.
	_append_box(
		graphite_tool,
		unit_box,
		Vector3(band_depth, band_height, building_size.y + end_extension * 2.0),
		Vector3(facade_x, center_y, 0.0)
	)


func _append_stage_3_3_entrance_detail(
	facade_detail_tool: SurfaceTool,
	glass_tool: SurfaceTool,
	collision_tool: SurfaceTool,
	unit_box: BoxMesh
) -> void:
	# The front entrance is on positive Z. Moving door leaves are separate animated
	# bodies; this helper contains only the fixed portal frame and side glazing.
	var entry_frame_z := building_size.y * 0.5 + 0.22
	var pane_z := building_size.y * 0.5 + 0.075

	# The full portal remains 7.04 m wide. Push/Pull uses a compact central
	# moving pair; the remaining width becomes fixed side-light glazing.
	var moving_leaf_width := ENTRANCE_DOOR_SLIDING_LEAF_WIDTH if room_door_type == "Sliding" else ENTRANCE_DOOR_PUSH_PULL_LEAF_WIDTH
	var sidelight_inner_edge := moving_leaf_width
	var sidelight_width := 3.52 - sidelight_inner_edge
	var sidelight_center := (3.52 + sidelight_inner_edge) * 0.5
	for jamb_x in [-3.52, 3.52]:
		_append_box(facade_detail_tool, unit_box, Vector3(0.14, 3.28, 0.18),
			Vector3(jamb_x, 1.70, entry_frame_z))
	for mullion_x in [-sidelight_inner_edge, sidelight_inner_edge]:
		_append_box(facade_detail_tool, unit_box, Vector3(0.10, 2.74, 0.16),
			Vector3(mullion_x, 1.43, entry_frame_z))

	# Header and transom divider sit below the existing monumental entrance lintel.
	_append_box(facade_detail_tool, unit_box, Vector3(7.04, 0.14, 0.18),
		Vector3(0.0, 3.30, entry_frame_z))
	_append_box(facade_detail_tool, unit_box, Vector3(7.00, 0.10, 0.16),
		Vector3(0.0, 2.79, entry_frame_z))

	for side_center_x in [-sidelight_center, sidelight_center]:
		SkyscraperFacadeBuilder.append_planar_glass_panel(
			glass_tool,
			Vector3(side_center_x, 1.40, pane_z + GLASS_PANE_DEPTH * 0.5),
			Vector3.RIGHT, sidelight_width, 2.50, Vector3.BACK
		)
		_append_box(
			collision_tool, unit_box, Vector3(sidelight_width, 2.50, GLASS_PANE_DEPTH),
			Vector3(side_center_x, 1.40, pane_z)
		)
	SkyscraperFacadeBuilder.append_planar_glass_panel(
		glass_tool,
		Vector3(0.0, 3.05, pane_z + GLASS_PANE_DEPTH * 0.5),
		Vector3.RIGHT, 6.78, 0.34, Vector3.BACK
	)
	_append_box(
		collision_tool, unit_box, Vector3(6.78, 0.34, GLASS_PANE_DEPTH),
		Vector3(0.0, 3.05, pane_z)
	)



func _build_entrance_door_system(building: Node3D) -> void:
	for tween_value in entrance_door_leaf_tweens.values():
		var old_tween: Tween = tween_value as Tween
		if is_instance_valid(old_tween) and old_tween.is_running():
			old_tween.kill()
	entrance_door_leaf_tweens.clear()
	entrance_door_leaves.clear()
	entrance_door_open = false
	entrance_door_closing = false
	entrance_door_auto_close_remaining = 0.0
	entrance_door_obstruction_reopen_count = 0
	entrance_door_obstruction_sensor = null
	entrance_door_system = Node3D.new()
	entrance_door_system.name = "EntranceDoorSystem"
	var design_profile := _get_door_design_profile()
	var sliding := room_door_type == "Sliding"
	var leaf_width := ENTRANCE_DOOR_SLIDING_LEAF_WIDTH if sliding else ENTRANCE_DOOR_PUSH_PULL_LEAF_WIDTH
	var opening_style := "paired_center_split_horizontal_sliding_apart" if sliding else "paired_synchronized_push_pull_swing"
	entrance_door_system.set_meta("initial_state", "closed")
	entrance_door_system.set_meta("door_type", room_door_type)
	entrance_door_system.set_meta("door_design", door_design)
	entrance_door_system.set_meta("opening_style", opening_style)
	entrance_door_system.set_meta("leaf_width_metres", leaf_width)
	entrance_door_system.set_meta("normal_entry_leaf_count", 2)
	entrance_door_system.set_meta("wide_access_leaf_count", 2)
	entrance_door_system.set_meta("secondary_leaf_requires_manual_activation", false)
	entrance_door_system.set_meta("push_from_exterior_pull_from_interior", not sliding)
	entrance_door_system.set_meta("closed_clearance_gap_metres", 0.0)
	entrance_door_system.set_meta("leaf_hardware_profile", str(design_profile["hardware_profile"]))
	entrance_door_system.set_meta("finish_detail_stage", "5.6")
	entrance_door_system.set_meta("leaf_surface_finish_profile", str(design_profile["surface_finish_profile"]))
	entrance_door_system.set_meta("design_applied_to_entrance", true)
	building.add_child(entrance_door_system)

	# Keep obstruction detection matched to the active door movement envelope.
	entrance_door_obstruction_sensor = Area3D.new()
	entrance_door_obstruction_sensor.name = "EntranceDoorObstructionSensor"
	entrance_door_obstruction_sensor.collision_layer = 0
	entrance_door_obstruction_sensor.collision_mask = 1
	entrance_door_obstruction_sensor.monitoring = true
	entrance_door_obstruction_sensor.monitorable = false
	entrance_door_obstruction_sensor.position = Vector3(0.0, 1.40, building_size.y * 0.5 + 0.22)
	entrance_door_obstruction_sensor.set_meta("sensor_profile", "full_sweep_presence_and_obstruction_detection")
	entrance_door_obstruction_sensor.set_meta("covers_full_leaf_sweep", true)
	entrance_door_obstruction_sensor.set_meta("reopen_on_obstruction", true)
	entrance_door_obstruction_sensor.body_entered.connect(_on_entrance_door_obstruction_body_entered)
	var obstruction_shape := CollisionShape3D.new()
	obstruction_shape.name = "EntranceDoorObstructionShape"
	var obstruction_box := BoxShape3D.new()
	var obstruction_sensor_size := ENTRANCE_DOOR_OBSTRUCTION_SENSOR_SIZE if sliding else ENTRANCE_DOOR_PUSH_PULL_OBSTRUCTION_SENSOR_SIZE
	obstruction_box.size = obstruction_sensor_size
	obstruction_shape.shape = obstruction_box
	entrance_door_obstruction_sensor.add_child(obstruction_shape)
	entrance_door_system.add_child(entrance_door_obstruction_sensor)
	entrance_door_system.set_meta("automatic_close_enabled", true)
	entrance_door_system.set_meta("automatic_close_hold_seconds", ENTRANCE_DOOR_HOLD_OPEN_SECONDS)
	entrance_door_system.set_meta("obstruction_recheck_seconds", ENTRANCE_DOOR_OBSTRUCTION_RECHECK_SECONDS)
	entrance_door_system.set_meta("obstruction_sensor_size", obstruction_sensor_size)
	entrance_door_system.set_meta("obstruction_reopen_count", 0)

	var door_material := _create_door_surface_material()
	door_material.clearcoat = 0.12
	door_material.clearcoat_roughness = 0.34
	var leaf_mesh := _create_entrance_door_leaf_mesh(leaf_width, 2.50)
	var expected_leaf_surface_count := 2 if door_design == "Glass" else 1
	if leaf_mesh == null or leaf_mesh.get_surface_count() != expected_leaf_surface_count:
		push_error("[TestFactory] Animated entrance door leaf mesh could not be generated with its expected material surfaces.")
		return

	for leaf_index in range(2):
		var side := -1.0 if leaf_index == 0 else 1.0
		var leaf_pivot_x := side * leaf_width
		var leaf_panel_offset_x := -side * leaf_width * 0.5
		var door_leaf := AnimatableBody3D.new()
		door_leaf.name = "EntranceDoorLeafLeft" if leaf_index == 0 else "EntranceDoorLeafRight"
		door_leaf.collision_layer = 1 | WORLD_INTERACTION_COLLISION_LAYER
		door_leaf.collision_mask = 1
		door_leaf.sync_to_physics = true
		door_leaf.position = Vector3(leaf_pivot_x, 0.0, building_size.y * 0.5 + 0.22)
		door_leaf.rotation.y = 0.0
		door_leaf.set_meta("interaction_type", "entrance_door")
		door_leaf.set_meta("interaction_component", "door_leaf")
		door_leaf.set_meta("door_type", room_door_type)
		door_leaf.set_meta("door_design", door_design)
		door_leaf.set_meta("leaf_index", leaf_index)
		door_leaf.set_meta("door_role", "sliding_leaf" if sliding else ("paired_primary" if leaf_index == 0 else "paired_secondary"))
		door_leaf.set_meta("normal_entry_leaf", true)
		door_leaf.set_meta("secondary_leaf_requires_manual_activation", false)
		door_leaf.set_meta("independently_operable", false)
		door_leaf.set_meta("door_open", false)
		door_leaf.set_meta("door_closing", false)
		door_leaf.set_meta("door_transitioning", false)
		door_leaf.set_meta("open_from_exterior", true)
		door_leaf.set_meta("closed_center_x", leaf_pivot_x)
		# Retain the established open-travel metadata for Worksite rebuild compatibility.
		# Push/Pull uses hinge rotation and does not consume these sliding coordinates.
		door_leaf.set_meta("open_center_x", side * 6.03)
		door_leaf.set_meta("closed_panel_center_x", side * leaf_width * 0.5)
		door_leaf.set_meta("open_panel_center_x", side * 4.85)
		door_leaf.set_meta("open_swing_angle", -side * PI * 0.5)
		door_leaf.set_meta("leaf_width_metres", leaf_width)
		door_leaf.set_meta("pivot_profile", "outer_edge_hinge" if not sliding else "horizontal_slide_carriage")

		var door_collision := CollisionShape3D.new()
		door_collision.name = "EntranceDoorLeafCollision"
		var door_shape := BoxShape3D.new()
		door_shape.size = Vector3(leaf_width, 2.50, 0.14)
		door_collision.shape = door_shape
		door_collision.position = Vector3(leaf_panel_offset_x, 1.40, 0.0)
		door_leaf.add_child(door_collision)

		var door_visual := MeshInstance3D.new()
		door_visual.name = "EntranceDoorLeafVisual"
		door_visual.mesh = leaf_mesh
		door_visual.position.x = leaf_panel_offset_x
		_apply_entrance_door_materials(door_visual, door_material)
		if door_design == "Glass":
			door_visual.set_meta("glass_surface_index", 1)
			door_visual.set_meta("glass_surface_material_shared_with_skyscraper", false)
			door_visual.set_meta("glass_surface_material_profile", "black_reflective_opaque_architectural_door_glass")
			door_visual.set_meta("glass_surface_base_tint", "#11161C")
		door_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		door_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		door_visual.set_meta("surface_count", leaf_mesh.get_surface_count())
		door_visual.set_meta("texture_count", 0)
		door_visual.set_meta("finish_detail_stage", "5.6")
		door_visual.set_meta("door_design", door_design)
		door_visual.set_meta("surface_finish_profile", str(design_profile["surface_finish_profile"]))
		door_leaf.add_child(door_visual)

		# Each leaf has matching push/pull handles and interaction targets on both faces.
		for face_index in range(2):
			var face_sign := 1.0 if face_index == 0 else -1.0
			var face_name := "exterior" if face_sign > 0.0 else "interior"
			for handle_index in range(2):
				var handle_side := -1.0 if handle_index == 0 else 1.0
				var handle_target := Area3D.new()
				var handle_suffix := "" if face_index == 0 else "_Interior"
				handle_target.name = "EntranceDoorHandleInteractionArea_%d%s" % [handle_index + 1, handle_suffix]
				handle_target.position = Vector3(
					leaf_panel_offset_x + handle_side * (leaf_width * 0.5 - 0.13),
					1.40,
					face_sign * 0.115
				)
				handle_target.collision_layer = WORLD_INTERACTION_COLLISION_LAYER
				handle_target.collision_mask = 0
				handle_target.monitoring = false
				handle_target.monitorable = true
				handle_target.set_meta("interaction_type", "entrance_door")
				handle_target.set_meta("interaction_component", "door_handle")
				handle_target.set_meta("handle_side", "left" if handle_side < 0.0 else "right")
				handle_target.set_meta("handle_face", face_name)
				handle_target.set_meta("leaf_index", leaf_index)
				var handle_hit_shape := CollisionShape3D.new()
				handle_hit_shape.name = "EntranceDoorHandleHitShape"
				var handle_hit_box := BoxShape3D.new()
				handle_hit_box.size = Vector3(0.22, 0.72, 0.24)
				handle_hit_shape.shape = handle_hit_box
				handle_target.add_child(handle_hit_shape)
				door_leaf.add_child(handle_target)

		entrance_door_system.add_child(door_leaf)
		entrance_door_leaves.append(door_leaf)

	entrance_door_system.set_meta("leaf_count", entrance_door_leaves.size())
	entrance_door_system.set_meta("render_batch_count", entrance_door_leaves.size())
	entrance_door_system.set_meta("initial_open_leaf_count", 0)
	building.set_meta("animated_entrance_door_leaf_count", entrance_door_leaves.size())
	building.set_meta("animated_entrance_door_surface_count", entrance_door_leaves.size())

func _get_door_design_profile() -> Dictionary:
	match door_design:
		"Glass":
			return {
				"frame_color": Color("#A6B0B1"),
				"panel_color": Color("#11161C"),
				"inset_color": Color("#080B0F"),
				"trim_color": Color("#D1D8D8"),
				"hardware_color": Color("#303C42"),
				"entrance_panel_color": Color("#11161C"),
				"roughness": 0.12, "metallic": 0.76, "transparent": false,
				"surface_finish_profile": "satin_aluminium_frame_black_reflective_opaque_glass_dark_metal_pulls",
				"hardware_profile": "dark_graphite_metal_pull_handles_with_seated_backplates"
			}
		"Wood":
			return {
				"frame_color": Color("#563A29"),
				"panel_color": Color("#875A38"),
				"inset_color": Color("#6F452C"),
				"trim_color": Color("#B78352"),
				"hardware_color": Color("#33251D"),
				"entrance_panel_color": Color("#875A38"),
				"roughness": 0.76, "metallic": 0.08, "transparent": false,
				"surface_finish_profile": "warm_satin_wood_panel_with_dark_bronze_hardware",
				"hardware_profile": "dark_bronze_levers_and_recessed_backplates"
			}
		_:
			return {
				"frame_color": Color("#29363B"),
				"panel_color": Color("#5C696C"),
				"inset_color": Color("#45555A"),
				"trim_color": Color("#879497"),
				"hardware_color": Color("#263238"),
				"entrance_panel_color": Color("#5C696C"),
				"roughness": 0.52, "metallic": 0.34, "transparent": false,
				"surface_finish_profile": "satin_finished_brushed_metal_panels",
				"hardware_profile": "dark_metal_hinges_and_recessed_handles"
			}


func _create_door_surface_material() -> StandardMaterial3D:
	var profile := _get_door_design_profile()
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if bool(profile["transparent"]) else BaseMaterial3D.TRANSPARENCY_DISABLED
	material.roughness = float(profile["roughness"])
	material.metallic = float(profile["metallic"])
	material.clearcoat_enabled = true
	material.clearcoat = 0.10
	material.clearcoat_roughness = 0.35
	return material


func _apply_entrance_door_materials(door_visual: MeshInstance3D, door_material: StandardMaterial3D) -> void:
	if door_visual == null or door_material == null:
		return
	if door_design == "Glass":
		# Keep the metal frame and black reflective pane on their own surfaces.
		# A broad material_override would mask the pane's black-glass material.
		door_visual.set_surface_override_material(0, door_material)
		door_visual.set_surface_override_material(1, _create_black_door_glass_material())
	else:
		door_visual.material_override = door_material


func _create_entrance_door_leaf_mesh(
	leaf_width: float, leaf_height: float, center_y: float = 1.40
) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glass_tool := SurfaceTool.new()
	if door_design == "Glass":
		glass_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frame_depth := 0.12
	var rail_width := 0.07
	var half_width := leaf_width * 0.5
	var half_height := leaf_height * 0.5
	var profile := _get_door_design_profile()
	var frame_color: Color = profile["frame_color"]
	var panel_color: Color = profile["entrance_panel_color"]
	var hardware_color: Color = profile["hardware_color"]

	for side in [-1.0, 1.0]:
		_append_colored_box(tool, Vector3(rail_width, leaf_height, frame_depth),
			Vector3(side * (half_width - rail_width * 0.5), center_y, 0.0), frame_color)
	for side in [-1.0, 1.0]:
		_append_colored_box(tool, Vector3(leaf_width, rail_width, frame_depth),
			Vector3(0.0, center_y + side * (half_height - rail_width * 0.5), 0.0), frame_color)
	if door_design == "Glass":
		SkyscraperFacadeBuilder.append_planar_glass_panel(
			glass_tool,
			Vector3(0.0, center_y, 0.0),
			Vector3.RIGHT,
			leaf_width - rail_width * 2.0,
			leaf_height - rail_width * 2.0,
			Vector3.BACK
		)
	else:
		_append_colored_box(
			tool,
			Vector3(leaf_width - rail_width * 2.0, leaf_height - rail_width * 2.0, 0.035),
			Vector3(0.0, center_y, 0.0), panel_color
		)

	var handle_x := half_width - 0.13
	for face_sign in [-1.0, 1.0]:
		for side in [-1.0, 1.0]:
			var handle_center_x: float = float(side) * handle_x
			_append_colored_box(tool, Vector3(0.10, 0.56, 0.025),
				Vector3(handle_center_x, center_y, face_sign * (frame_depth * 0.5 + 0.018)), hardware_color)
			_append_colored_box(tool, Vector3(0.035, 0.40, 0.045),
				Vector3(handle_center_x, center_y, face_sign * (frame_depth * 0.5 + 0.052)), hardware_color.darkened(0.28))

	tool.generate_normals()
	tool.index()
	if door_design == "Glass":
		glass_tool.index()
		var glass_door_mesh := ArrayMesh.new()
		tool.commit(glass_door_mesh)
		glass_tool.commit(glass_door_mesh)
		return glass_door_mesh
	return tool.commit()


func _append_colored_box(
	tool: SurfaceTool,
	dimensions: Vector3,
	local_position: Vector3,
	color: Color
) -> void:
	var half := dimensions * 0.5
	var x := half.x
	var y := half.y
	var z := half.z
	var faces: Array = [
		[Vector3(-x, -y, z), Vector3(x, -y, z), Vector3(x, y, z), Vector3(-x, y, z)],
		[Vector3(x, -y, -z), Vector3(-x, -y, -z), Vector3(-x, y, -z), Vector3(x, y, -z)],
		[Vector3(x, -y, z), Vector3(x, -y, -z), Vector3(x, y, -z), Vector3(x, y, z)],
		[Vector3(-x, -y, -z), Vector3(-x, -y, z), Vector3(-x, y, z), Vector3(-x, y, -z)],
		[Vector3(-x, y, z), Vector3(x, y, z), Vector3(x, y, -z), Vector3(-x, y, -z)],
		[Vector3(-x, -y, -z), Vector3(x, -y, -z), Vector3(x, -y, z), Vector3(-x, -y, z)]
	]
	var triangle_indices: Array[int] = [0, 1, 2, 0, 2, 3]
	for face in faces:
		for vertex_index in triangle_indices:
			tool.set_color(color)
			tool.add_vertex(local_position + face[vertex_index])


func _set_entrance_door_open(open: bool, _leaf_index: int = 0) -> void:
	if open:
		# One entrance interaction controls the complete paired doorway.
		# Both sliding panels or both hinged leaves move together.
		for index in range(entrance_door_leaves.size()):
			_set_entrance_door_leaf_open(index, true)
		return
	for index in range(entrance_door_leaves.size()):
		var door_leaf := entrance_door_leaves[index]
		if bool(door_leaf.get_meta("door_open", false)) or bool(door_leaf.get_meta("door_closing", false)):
			_set_entrance_door_leaf_open(index, false)


func _set_entrance_door_leaf_open(leaf_index: int, open: bool) -> void:
	if leaf_index < 0 or leaf_index >= entrance_door_leaves.size():
		return
	if not open and _is_entrance_door_obstructed():
		entrance_door_auto_close_remaining = ENTRANCE_DOOR_OBSTRUCTION_RECHECK_SECONDS
		if is_instance_valid(entrance_door_system):
			entrance_door_system.set_meta("obstruction_detected", true)
			_refresh_entrance_door_aggregate_state("held_open_obstructed")
		return
	var door_leaf := entrance_door_leaves[leaf_index]
	var was_closing := bool(door_leaf.get_meta("door_closing", false))
	var was_open := bool(door_leaf.get_meta("door_open", false))
	if open and was_open and not was_closing:
		entrance_door_auto_close_remaining = ENTRANCE_DOOR_HOLD_OPEN_SECONDS
		return
	if not open and not was_open and not was_closing:
		return

	var existing_tween: Tween = entrance_door_leaf_tweens.get(leaf_index) as Tween
	if is_instance_valid(existing_tween) and existing_tween.is_running():
		existing_tween.kill()
	entrance_door_leaf_tweens.erase(leaf_index)

	if open and not was_closing and room_door_type != "Sliding":
		var inherited_direction := false
		for sibling_index in range(entrance_door_leaves.size()):
			if sibling_index == leaf_index:
				continue
			var sibling := entrance_door_leaves[sibling_index]
			if bool(sibling.get_meta("door_open", false)) and not bool(sibling.get_meta("door_closing", false)):
				door_leaf.set_meta("open_from_exterior", bool(sibling.get_meta("open_from_exterior", true)))
				inherited_direction = true
				break
		if not inherited_direction:
			door_leaf.set_meta("open_from_exterior", _is_player_on_entrance_exterior_side())

	door_leaf.set_meta("door_open", open)
	door_leaf.set_meta("door_closing", not open)
	door_leaf.set_meta("door_transitioning", true)
	entrance_door_auto_close_remaining = ENTRANCE_DOOR_HOLD_OPEN_SECONDS if open else 0.0
	var tween := create_tween()
	entrance_door_leaf_tweens[leaf_index] = tween
	if room_door_type == "Sliding":
		var target_x := float(door_leaf.get_meta("open_center_x")) if open else float(door_leaf.get_meta("closed_center_x"))
		var target_position := Vector3(target_x, 0.0, building_size.y * 0.5 + 0.22)
		if building_shape == "Circle":
			target_position = CircularBuildingWarpScript.map_point(target_position, building_size)
		tween.tween_property(
			door_leaf, "position",
			target_position,
			ENTRANCE_DOOR_TRANSITION_SECONDS
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		var swing_direction := 1.0 if bool(door_leaf.get_meta("open_from_exterior", true)) else -1.0
		var target_angle := float(door_leaf.get_meta("open_swing_angle", 0.0)) * swing_direction if open else 0.0
		tween.tween_property(door_leaf, "rotation:y", target_angle, ENTRANCE_DOOR_TRANSITION_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.finished.connect(_finish_entrance_door_leaf_transition.bind(leaf_index, open))
	_refresh_entrance_door_aggregate_state("opening" if open else "closing")


func _finish_entrance_door_leaf_transition(leaf_index: int, open: bool) -> void:
	if leaf_index < 0 or leaf_index >= entrance_door_leaves.size():
		return
	var door_leaf := entrance_door_leaves[leaf_index]
	if open:
		if not bool(door_leaf.get_meta("door_open", false)) or bool(door_leaf.get_meta("door_closing", false)):
			return
		door_leaf.set_meta("door_closing", false)
		door_leaf.set_meta("door_transitioning", false)
		entrance_door_auto_close_remaining = ENTRANCE_DOOR_HOLD_OPEN_SECONDS
	else:
		if not bool(door_leaf.get_meta("door_closing", false)):
			return
		door_leaf.set_meta("door_open", false)
		door_leaf.set_meta("door_closing", false)
		door_leaf.set_meta("door_transitioning", false)
	entrance_door_leaf_tweens.erase(leaf_index)
	_refresh_entrance_door_aggregate_state()


func _refresh_entrance_door_aggregate_state(state_override: String = "") -> void:
	var open_leaf_count := 0
	var closing_leaf_count := 0
	for door_leaf in entrance_door_leaves:
		if bool(door_leaf.get_meta("door_open", false)):
			open_leaf_count += 1
		if bool(door_leaf.get_meta("door_closing", false)):
			closing_leaf_count += 1
	entrance_door_open = open_leaf_count > 0
	entrance_door_closing = closing_leaf_count > 0
	if not is_instance_valid(entrance_door_system):
		return
	var resolved_state := state_override
	if resolved_state.is_empty():
		if closing_leaf_count > 0:
			resolved_state = "closing"
		elif open_leaf_count > 0:
			resolved_state = "open"
		else:
			resolved_state = "closed"
	entrance_door_system.set_meta("door_state", resolved_state)
	entrance_door_system.set_meta("open_leaf_count", open_leaf_count)
	entrance_door_system.set_meta("closing_leaf_count", closing_leaf_count)
	entrance_door_system.set_meta("obstruction_detected", resolved_state == "held_open_obstructed")
	var building := find_child("TestBuilding01", true, false)
	if building != null:
		building.set_meta("front_entry_door_state", resolved_state)
		building.set_meta("front_entry_open_leaf_count", open_leaf_count)


func _is_player_on_entrance_exterior_side() -> bool:
	if not is_instance_valid(player):
		return true
	if is_instance_valid(entrance_door_system):
		var local_player_position := entrance_door_system.to_local(player.global_position)
		var entrance_plane_z := _get_building_front_edge_metres() + 0.22
		return local_player_position.z >= entrance_plane_z - 0.25
	return player.global_position.z >= 0.0


func _on_entrance_door_obstruction_body_entered(body: Node3D) -> void:
	if body != player or not is_instance_valid(entrance_door_system):
		return
	entrance_door_system.set_meta("obstruction_detected", true)
	if entrance_door_closing:
		for index in range(entrance_door_leaves.size()):
			var door_leaf := entrance_door_leaves[index]
			if bool(door_leaf.get_meta("door_closing", false)):
				entrance_door_obstruction_reopen_count += 1
				_set_entrance_door_leaf_open(index, true)
		entrance_door_system.set_meta("obstruction_reopen_count", entrance_door_obstruction_reopen_count)
	elif entrance_door_open:
		entrance_door_auto_close_remaining = ENTRANCE_DOOR_OBSTRUCTION_RECHECK_SECONDS
		_refresh_entrance_door_aggregate_state("held_open_obstructed")


func _is_entrance_door_obstructed() -> bool:
	if not is_instance_valid(entrance_door_obstruction_sensor) or not is_instance_valid(player):
		return false
	var sensor_shape := entrance_door_obstruction_sensor.get_node_or_null("EntranceDoorObstructionShape") as CollisionShape3D
	if sensor_shape == null or not (sensor_shape.shape is BoxShape3D):
		return false
	var half_size := (sensor_shape.shape as BoxShape3D).size * 0.5
	var local_player_position := entrance_door_obstruction_sensor.to_local(player.global_position)
	var player_radius := 0.29
	var player_height := STANDING_CAPSULE_HEIGHT
	if is_instance_valid(player_collision_shape) and player_collision_shape.shape is CapsuleShape3D:
		var player_capsule := player_collision_shape.shape as CapsuleShape3D
		player_radius = player_capsule.radius
		player_height = player_capsule.height
	var horizontal_overlap := (
		absf(local_player_position.x) <= half_size.x + player_radius
		and absf(local_player_position.z) <= half_size.z + player_radius
	)
	var vertical_overlap := (
		local_player_position.y <= half_size.y
		and local_player_position.y + player_height >= -half_size.y
	)
	return horizontal_overlap and vertical_overlap


func _request_entrance_door_close(leaf_index: int = -1) -> bool:
	var target_indices: Array[int] = []
	for index in range(entrance_door_leaves.size()):
		if room_door_type != "Sliding" and leaf_index >= 0 and index != leaf_index:
			continue
		var door_leaf := entrance_door_leaves[index]
		if bool(door_leaf.get_meta("door_open", false)) or bool(door_leaf.get_meta("door_closing", false)):
			target_indices.append(index)
	if target_indices.is_empty():
		return false
	if _is_entrance_door_obstructed():
		entrance_door_auto_close_remaining = ENTRANCE_DOOR_OBSTRUCTION_RECHECK_SECONDS
		if is_instance_valid(entrance_door_system):
			entrance_door_system.set_meta("obstruction_detected", true)
			_refresh_entrance_door_aggregate_state("held_open_obstructed")
		return false
	for index in target_indices:
		if bool(entrance_door_leaves[index].get_meta("door_open", false)):
			_set_entrance_door_leaf_open(index, false)
	return true


func _has_running_entrance_door_tween() -> bool:
	for tween_value in entrance_door_leaf_tweens.values():
		var door_tween: Tween = tween_value as Tween
		if is_instance_valid(door_tween) and door_tween.is_running():
			return true
	return false


func _update_entrance_door_safety(delta: float) -> void:
	if not is_instance_valid(entrance_door_system):
		return
	var obstructed := _is_entrance_door_obstructed()
	if entrance_door_closing:
		if obstructed:
			for index in range(entrance_door_leaves.size()):
				var door_leaf := entrance_door_leaves[index]
				if bool(door_leaf.get_meta("door_closing", false)):
					entrance_door_obstruction_reopen_count += 1
					_set_entrance_door_leaf_open(index, true)
			entrance_door_system.set_meta("obstruction_reopen_count", entrance_door_obstruction_reopen_count)
		return
	if not entrance_door_open or _has_running_entrance_door_tween():
		return
	if obstructed:
		entrance_door_auto_close_remaining = ENTRANCE_DOOR_OBSTRUCTION_RECHECK_SECONDS
		_refresh_entrance_door_aggregate_state("held_open_obstructed")
		return
	entrance_door_auto_close_remaining = maxf(entrance_door_auto_close_remaining - delta, 0.0)
	if entrance_door_auto_close_remaining <= 0.0:
		_request_entrance_door_close()


func _get_entrance_door_leaf_index(interaction_node: Node) -> int:
	var current_node: Node = interaction_node
	while current_node != null and current_node != entrance_door_system:
		for leaf_index in range(entrance_door_leaves.size()):
			if current_node == entrance_door_leaves[leaf_index]:
				return leaf_index
		current_node = current_node.get_parent()
	return -1

func _get_world_interaction_action(collider: Object, shape_index: int = -1) -> String:
	if collider == null or not is_instance_valid(collider) or not (collider is Node):
		return ""
	var interaction_node := collider as Node
	match str(interaction_node.get_meta("interaction_type", "")):
		"entrance_door":
			if room_door_type == "Sliding":
				return "Open" if (not entrance_door_open or entrance_door_closing) else "Close"
			var entrance_leaf_index := _get_entrance_door_leaf_index(interaction_node)
			if entrance_leaf_index < 0:
				return ""
			var entrance_leaf := entrance_door_leaves[entrance_leaf_index]
			return "Open" if (
				not bool(entrance_leaf.get_meta("door_open", false))
				or bool(entrance_leaf.get_meta("door_closing", false))
			) else "Close"
		"room_door":
			var door_index := _get_interaction_shape_index(interaction_node, shape_index)
			if door_index < 0 or door_index >= room_door_data.size():
				return ""
			return "Close" if bool(room_door_open_states.get(door_index, false)) else "Open"
		"window":
			var window_index := _get_interaction_shape_index(interaction_node, shape_index)
			if window_index < 0 or window_index >= window_data.size():
				return ""
			return "Close" if bool(window_open_states.get(window_index, false)) else "Open"
		"skyscraper_awning_window":
			var awning_window_index := _get_interaction_shape_index(interaction_node, shape_index)
			if awning_window_index < 0 or awning_window_index >= skyscraper_awning_window_data.size():
				return ""
			return "Close" if bool(skyscraper_awning_window_open_states.get(awning_window_index, false)) else "Open"
		"balcony_door":
			var balcony_door_index := _get_interaction_shape_index(interaction_node, shape_index)
			if balcony_door_index < 0 or balcony_door_index >= balcony_data.size():
				return ""
			return "Close" if bool(balcony_door_open_states.get(balcony_door_index, false)) else "Open"
		"elevator_landing_door":
			var target_elevator_system := _get_elevator_system_for_node(interaction_node)
			if not is_instance_valid(target_elevator_system):
				return ""
			var elevator_index := int(interaction_node.get_meta("elevator_index", -1))
			var floor_index := int(interaction_node.get_meta("floor_index", -1))
			var interaction_state: Dictionary = target_elevator_system.call("get_interaction_state", elevator_index, floor_index)
			return str(interaction_state.get("label", "Call"))
		"elevator_floor_selector", "elevator_hall_call", "elevator_floor_button":
			return ""
	return ""


func _handle_world_component_interaction(collider: Object, shape_index: int = -1) -> bool:
	if collider == null or not is_instance_valid(collider) or not (collider is Node):
		return false
	var interaction_node := collider as Node
	var interaction_type := str(interaction_node.get_meta("interaction_type", ""))
	match interaction_type:
		"entrance_door":
			if room_door_type == "Sliding":
				if entrance_door_closing:
					_set_entrance_door_open(true)
				elif entrance_door_open:
					_request_entrance_door_close()
				else:
					_set_entrance_door_open(true)
				return true
			var entrance_leaf_index := _get_entrance_door_leaf_index(interaction_node)
			if entrance_leaf_index < 0:
				return false
			var entrance_leaf := entrance_door_leaves[entrance_leaf_index]
			if bool(entrance_leaf.get_meta("door_closing", false)):
				_set_entrance_door_leaf_open(entrance_leaf_index, true)
			elif bool(entrance_leaf.get_meta("door_open", false)):
				_request_entrance_door_close(entrance_leaf_index)
			else:
				_set_entrance_door_leaf_open(entrance_leaf_index, true)
			return true
		"room_door":
			var door_index := _get_interaction_shape_index(interaction_node, shape_index)
			if door_index < 0 or door_index >= room_door_data.size():
				return false
			_set_room_door_open(door_index, not bool(room_door_open_states.get(door_index, false)))
			return true
		"window":
			var window_index := _get_interaction_shape_index(interaction_node, shape_index)
			if window_index < 0 or window_index >= window_data.size():
				return false
			_set_window_open(window_index, not bool(window_open_states.get(window_index, false)))
			return true
		"skyscraper_awning_window":
			var awning_window_index := _get_interaction_shape_index(interaction_node, shape_index)
			if awning_window_index < 0 or awning_window_index >= skyscraper_awning_window_data.size():
				return false
			_set_skyscraper_awning_window_open(
				awning_window_index,
				not bool(skyscraper_awning_window_open_states.get(awning_window_index, false))
			)
			return true
		"balcony_door":
			var balcony_door_index := _get_interaction_shape_index(interaction_node, shape_index)
			if balcony_door_index < 0 or balcony_door_index >= balcony_data.size():
				return false
			_set_balcony_door_open(balcony_door_index, not bool(balcony_door_open_states.get(balcony_door_index, false)))
			return true
		"elevator_landing_door":
			var target_elevator_system := _get_elevator_system_for_node(interaction_node)
			if is_instance_valid(target_elevator_system):
				return bool(target_elevator_system.call("handle_world_interaction", interaction_node))
		"elevator_floor_selector", "elevator_hall_call", "elevator_floor_button":
			return false
	return false


func _get_interaction_shape_index(interaction_node: Node, shape_index: int) -> int:
	if not (interaction_node is CollisionObject3D) or shape_index < 0:
		return -1
	var collision_object := interaction_node as CollisionObject3D
	var owner_id := collision_object.shape_find_owner(shape_index)
	if owner_id < 0:
		return -1
	var shape_owner_node := collision_object.shape_owner_get_owner(owner_id)
	if shape_owner_node is Node:
		return int((shape_owner_node as Node).get_meta("interaction_index", -1))
	return -1


func _is_within_interaction_proximity(hit_position: Vector3) -> bool:
	if not is_instance_valid(interaction_proximity_sensor):
		return false
	var sensor_shape := interaction_proximity_sensor.get_node_or_null("InteractionProximityShape") as CollisionShape3D
	if sensor_shape == null or not (sensor_shape.shape is SphereShape3D):
		return false
	var radius := (sensor_shape.shape as SphereShape3D).radius
	return interaction_proximity_sensor.global_position.distance_to(hit_position) <= radius + 0.001


func _get_ground_front_room_count() -> int:
	var front_count := floori(float(rooms_per_floor) * 0.5)
	if front_count % 2 == 0:
		front_count -= 1
	return clampi(front_count, 1, rooms_per_floor - 1)


func _get_room_layout_for_floor(floor_index: int, is_front_row: bool) -> Array[Dictionary]:
	var front_segments := BuildingInternalLayoutScript.get_room_row_segments(
		building_size.x, building_size.y, elevator_count, staircase_count, corridor_layout, true
	)
	var rear_segments := BuildingInternalLayoutScript.get_room_row_segments(
		building_size.x, building_size.y, elevator_count, staircase_count, corridor_layout, false
	)
	var front_capacity := BuildingInternalLayoutScript.get_row_capacity(front_segments)
	var rear_capacity := BuildingInternalLayoutScript.get_row_capacity(rear_segments)
	var front_count := floori(float(rooms_per_floor) * 0.5)
	if floor_index == 0:
		front_count = _get_ground_front_room_count()
		if front_count % 2 == 0:
			front_count -= 1
	var minimum_front := maxi(0, rooms_per_floor - rear_capacity)
	front_count = clampi(front_count, minimum_front, mini(rooms_per_floor, front_capacity))
	# Never add an extra room to make the lobby flanks symmetrical. The
	# requested room count is authoritative; uneven left/right lobby flanks
	# are handled by _build_room_row_layout when an even room count is required.
	var rear_count := rooms_per_floor - front_count
	if is_front_row:
		var merge_lobby := floor_index == 0 and front_segments.size() == 1
		return _build_room_row_layout_in_segments(front_count, front_segments, merge_lobby)
	return _build_room_row_layout_in_segments(rear_count, rear_segments, false)


func _build_stairwell_reserved_room_row_layout(room_count: int) -> Array[Dictionary]:
	var layout: Array[Dictionary] = []
	if room_count <= 0:
		return layout
	var left_edge := -building_size.x * 0.5 + 0.2
	var right_edge := building_size.x * 0.5 - 0.2
	var left_finish := STAIR_OPENING_MIN_X
	var right_start := STAIR_OPENING_MAX_X
	var left_width := maxf(0.0, left_finish - left_edge)
	var right_width := maxf(0.0, right_edge - right_start)
	var left_count := ceili(float(room_count) * 0.5)
	var right_count := room_count - left_count
	if left_count > 0 and left_width > 0.0:
		var room_width := left_width / float(left_count)
		for index in range(left_count):
			var room_left := left_edge + float(index) * room_width
			var room_right := room_left + room_width
			layout.append({
				"center_x": (room_left + room_right) * 0.5,
				"left_x": room_left,
				"right_x": room_right,
				"column_index": layout.size(),
				"is_main_lobby": false,
				"is_stairwell_reserved_layout": true
			})
	if right_count > 0 and right_width > 0.0:
		var room_width := right_width / float(right_count)
		for index in range(right_count):
			var room_left := right_start + float(index) * room_width
			var room_right := room_left + room_width
			layout.append({
				"center_x": (room_left + room_right) * 0.5,
				"left_x": room_left,
				"right_x": room_right,
				"column_index": layout.size(),
				"is_main_lobby": false,
				"is_stairwell_reserved_layout": true
			})
	return layout


func _append_stairwell_room_walls(tool: SurfaceTool, unit_box: BoxMesh, vertical_offset: float) -> void:
	var wall_center_y := PARTITION_HEIGHT * 0.5
	_append_axis_box(tool, unit_box, 1, STAIR_OPENING_MIN_X,
		STAIR_ROOM_REAR_Z, STAIR_ROOM_CORRIDOR_Z,
		PARTITION_HEIGHT, wall_center_y, PARTITION_THICKNESS, vertical_offset)
	_append_axis_box(tool, unit_box, 1, STAIR_OPENING_MAX_X,
		STAIR_ROOM_REAR_Z, STAIR_ROOM_CORRIDOR_Z,
		PARTITION_HEIGHT, wall_center_y, PARTITION_THICKNESS, vertical_offset)
	_append_axis_box(tool, unit_box, 0, STAIR_ROOM_REAR_Z,
		STAIR_OPENING_MIN_X, STAIR_OPENING_MAX_X,
		PARTITION_HEIGHT, wall_center_y, PARTITION_THICKNESS, vertical_offset)


func _build_room_row_layout(room_count: int, merge_lobby: bool) -> Array[Dictionary]:
	var layout: Array[Dictionary] = []
	if room_count <= 0:
		return layout
	var left_edge := -building_size.x * 0.5 + 0.2
	var right_edge := building_size.x * 0.5 - 0.2
	var usable_width := right_edge - left_edge
	if merge_lobby:
		if room_count == 1:
			layout.append({"center_x": 0.0, "left_x": left_edge, "right_x": right_edge, "column_index": 0, "is_main_lobby": true, "merged_bay_count": 2, "standard_bay_width_metres": usable_width * 0.5})
			return layout
		var flank_room_count := room_count - 1
		var left_flank_count := floori(float(flank_room_count) * 0.5)
		var right_flank_count := flank_room_count - left_flank_count
		var maximum_flank_count := maxi(left_flank_count, right_flank_count)
		# Keep the lobby centred and reserve enough width on both sides for the
		# denser flank to retain the minimum room width. The opposite flank can
		# use fewer, wider rooms when an even room count creates an odd remainder.
		var standard_bay_width := usable_width / float(room_count + 1)
		var desired_lobby_width := standard_bay_width * 2.0
		var maximum_lobby_width := usable_width - float(maximum_flank_count * 2) * BuildingEngineScript.MIN_ROOM_WIDTH_METRES
		var lobby_width := minf(desired_lobby_width, maximum_lobby_width)
		var side_span := (usable_width - lobby_width) * 0.5
		var lobby_left := (left_edge + right_edge - lobby_width) * 0.5
		var lobby_right := lobby_left + lobby_width
		if left_flank_count > 0:
			var left_room_width := side_span / float(left_flank_count)
			for index in range(left_flank_count):
				var room_left := left_edge + float(index) * left_room_width
				var room_right := left_edge + float(index + 1) * left_room_width
				layout.append({"center_x": (room_left + room_right) * 0.5, "left_x": room_left, "right_x": room_right, "column_index": layout.size(), "is_main_lobby": false})
		layout.append({"center_x": 0.0, "left_x": lobby_left, "right_x": lobby_right, "column_index": layout.size(), "is_main_lobby": true, "merged_bay_count": 2, "standard_bay_width_metres": lobby_width * 0.5})
		if right_flank_count > 0:
			var right_room_width := side_span / float(right_flank_count)
			for index in range(right_flank_count):
				var room_left := lobby_right + float(index) * right_room_width
				var room_right := lobby_right + float(index + 1) * right_room_width
				layout.append({"center_x": (room_left + room_right) * 0.5, "left_x": room_left, "right_x": room_right, "column_index": layout.size(), "is_main_lobby": false})
		return layout
	var room_width := usable_width / float(room_count)
	for index in range(room_count):
		var room_left := left_edge + float(index) * room_width
		var room_right := room_left + room_width
		layout.append({"center_x": (room_left + room_right) * 0.5, "left_x": room_left, "right_x": room_right, "column_index": index, "is_main_lobby": false})
	return layout


func _get_main_lobby_width_metres() -> float:
	for room_record in _get_room_layout_for_floor(0, true):
		if bool(room_record.get("is_main_lobby", false)):
			return float(room_record["right_x"]) - float(room_record["left_x"])
	return 0.0


func _append_planar_mesh_triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	tool.set_uv(Vector2(a.x, a.z))
	tool.add_vertex(a)
	tool.set_uv(Vector2(b.x, b.z))
	tool.add_vertex(b)
	tool.set_uv(Vector2(c.x, c.z))
	tool.add_vertex(c)


func _append_circular_room_floor_extension(
	tool: SurfaceTool,
	floor_y: float,
	left_x: float,
	right_x: float,
	is_front_row: bool,
	finish_only: bool
) -> void:
	if building_shape != "Circle" or right_x <= left_x + 0.001:
		return
	var shell_radius := CircularBuildingWarpScript.get_shell_radius(building_size)
	var half_depth := building_size.y * 0.5
	var side_sign := 1.0 if is_front_row else -1.0
	var inner_z := side_sign * half_depth
	var segment_count := maxi(2, ceili((right_x - left_x) / 1.0))
	for segment_index in range(segment_count):
		var x0 := lerpf(left_x, right_x, float(segment_index) / float(segment_count))
		var x1 := lerpf(left_x, right_x, float(segment_index + 1) / float(segment_count))
		var boundary0 := sqrt(maxf(0.0, shell_radius * shell_radius - x0 * x0))
		var boundary1 := sqrt(maxf(0.0, shell_radius * shell_radius - x1 * x1))
		var outer_z0 := side_sign * maxf(half_depth, boundary0 - WALL_THICKNESS * 0.5)
		var outer_z1 := side_sign * maxf(half_depth, boundary1 - WALL_THICKNESS * 0.5)
		if absf(outer_z0 - inner_z) <= 0.001 and absf(outer_z1 - inner_z) <= 0.001:
			continue
		var top_y := floor_y + (FLOOR_FINISH_SURFACE_OFFSET if finish_only else 0.0)
		var p0 := Vector3(x0, top_y, inner_z)
		var p1 := Vector3(x0, top_y, outer_z0)
		var p2 := Vector3(x1, top_y, outer_z1)
		var p3 := Vector3(x1, top_y, inner_z)
		# Keep the walkable top face upward-facing on both the front and rear rows.
		if is_front_row:
			_append_planar_mesh_triangle(tool, p0, p1, p2)
			_append_planar_mesh_triangle(tool, p0, p2, p3)
		else:
			_append_planar_mesh_triangle(tool, p0, p2, p1)
			_append_planar_mesh_triangle(tool, p0, p3, p2)
		if finish_only:
			continue

		var bottom_y := floor_y - FLOOR_SLAB_THICKNESS
		var q0 := Vector3(x0, bottom_y, inner_z)
		var q1 := Vector3(x0, bottom_y, outer_z0)
		var q2 := Vector3(x1, bottom_y, outer_z1)
		var q3 := Vector3(x1, bottom_y, inner_z)
		# Close the structural slab underside with downward-facing triangles.
		if is_front_row:
			_append_planar_mesh_triangle(tool, q0, q2, q1)
			_append_planar_mesh_triangle(tool, q0, q3, q2)
			# Curved outside edge of the slab meets the shell's inner face.
			_append_planar_mesh_triangle(tool, p1, q1, q2)
			_append_planar_mesh_triangle(tool, p1, q2, p2)
		else:
			_append_planar_mesh_triangle(tool, q0, q1, q2)
			_append_planar_mesh_triangle(tool, q0, q2, q3)
			_append_planar_mesh_triangle(tool, p1, q2, q1)
			_append_planar_mesh_triangle(tool, p1, p2, q2)


func _append_circular_room_ceiling_extension(
	tool: SurfaceTool,
	ceiling_y: float,
	left_x: float,
	right_x: float,
	is_front_row: bool
) -> void:
	if building_shape != "Circle" or right_x <= left_x + 0.001:
		return
	var shell_radius := CircularBuildingWarpScript.get_shell_radius(building_size)
	var half_depth := building_size.y * 0.5
	var side_sign := 1.0 if is_front_row else -1.0
	var inner_z := side_sign * (half_depth - POP_ROOM_DETAIL_EDGE_CLEARANCE)
	var segment_count := maxi(2, ceili((right_x - left_x) / 1.0))
	for segment_index in range(segment_count):
		var x0 := lerpf(left_x, right_x, float(segment_index) / float(segment_count))
		var x1 := lerpf(left_x, right_x, float(segment_index + 1) / float(segment_count))
		var boundary0 := sqrt(maxf(0.0, shell_radius * shell_radius - x0 * x0))
		var boundary1 := sqrt(maxf(0.0, shell_radius * shell_radius - x1 * x1))
		var outer_z0 := side_sign * maxf(absf(inner_z), boundary0 - WALL_THICKNESS * 0.5 - POP_ROOM_DETAIL_EDGE_CLEARANCE)
		var outer_z1 := side_sign * maxf(absf(inner_z), boundary1 - WALL_THICKNESS * 0.5 - POP_ROOM_DETAIL_EDGE_CLEARANCE)
		if absf(outer_z0 - inner_z) <= 0.001 and absf(outer_z1 - inner_z) <= 0.001:
			continue
		var p0 := Vector3(x0, ceiling_y, inner_z)
		var p1 := Vector3(x0, ceiling_y, outer_z0)
		var p2 := Vector3(x1, ceiling_y, outer_z1)
		var p3 := Vector3(x1, ceiling_y, inner_z)
		# POP is the room underside, so its visible face points downward.
		if is_front_row:
			_append_planar_mesh_triangle(tool, p0, p2, p1)
			_append_planar_mesh_triangle(tool, p0, p3, p2)
		else:
			_append_planar_mesh_triangle(tool, p0, p1, p2)
			_append_planar_mesh_triangle(tool, p0, p2, p3)


func _append_circular_room_side_floor_extension(
	tool: SurfaceTool,
	floor_y: float,
	start_z: float,
	finish_z: float,
	is_right_side: bool,
	finish_only: bool
) -> void:
	if building_shape != "Circle" or finish_z <= start_z + 0.001:
		return
	var shell_radius := CircularBuildingWarpScript.get_shell_radius(building_size)
	var half_width := building_size.x * 0.5
	var side_sign := 1.0 if is_right_side else -1.0
	var inner_x := side_sign * half_width
	var segment_count := maxi(2, ceili((finish_z - start_z) / 1.0))
	for segment_index in range(segment_count):
		var z0 := lerpf(start_z, finish_z, float(segment_index) / float(segment_count))
		var z1 := lerpf(start_z, finish_z, float(segment_index + 1) / float(segment_count))
		var boundary0 := sqrt(maxf(0.0, shell_radius * shell_radius - z0 * z0))
		var boundary1 := sqrt(maxf(0.0, shell_radius * shell_radius - z1 * z1))
		var outer_x0 := side_sign * maxf(half_width, boundary0 - WALL_THICKNESS * 0.5)
		var outer_x1 := side_sign * maxf(half_width, boundary1 - WALL_THICKNESS * 0.5)
		if absf(outer_x0 - inner_x) <= 0.001 and absf(outer_x1 - inner_x) <= 0.001:
			continue
		var top_y := floor_y + (FLOOR_FINISH_SURFACE_OFFSET if finish_only else 0.0)
		var p0 := Vector3(inner_x, top_y, z0)
		var p1 := Vector3(outer_x0, top_y, z0)
		var p2 := Vector3(outer_x1, top_y, z1)
		var p3 := Vector3(inner_x, top_y, z1)
		if is_right_side:
			_append_planar_mesh_triangle(tool, p0, p2, p1)
			_append_planar_mesh_triangle(tool, p0, p3, p2)
		else:
			_append_planar_mesh_triangle(tool, p0, p1, p2)
			_append_planar_mesh_triangle(tool, p0, p2, p3)
		if finish_only:
			continue
		var bottom_y := floor_y - FLOOR_SLAB_THICKNESS
		var q0 := Vector3(inner_x, bottom_y, z0)
		var q1 := Vector3(outer_x0, bottom_y, z0)
		var q2 := Vector3(outer_x1, bottom_y, z1)
		var q3 := Vector3(inner_x, bottom_y, z1)
		if is_right_side:
			_append_planar_mesh_triangle(tool, q0, q1, q2)
			_append_planar_mesh_triangle(tool, q0, q2, q3)
			_append_planar_mesh_triangle(tool, p1, p2, q2)
			_append_planar_mesh_triangle(tool, p1, q2, q1)
		else:
			_append_planar_mesh_triangle(tool, q0, q2, q1)
			_append_planar_mesh_triangle(tool, q0, q3, q2)
			_append_planar_mesh_triangle(tool, p1, q2, p2)
			_append_planar_mesh_triangle(tool, p1, q1, q2)


func _append_circular_room_side_ceiling_extension(
	tool: SurfaceTool,
	ceiling_y: float,
	start_z: float,
	finish_z: float,
	is_right_side: bool
) -> void:
	if building_shape != "Circle" or finish_z <= start_z + 0.001:
		return
	var shell_radius := CircularBuildingWarpScript.get_shell_radius(building_size)
	var half_width := building_size.x * 0.5
	var side_sign := 1.0 if is_right_side else -1.0
	var inner_x := side_sign * (half_width - POP_ROOM_DETAIL_EDGE_CLEARANCE)
	var segment_count := maxi(2, ceili((finish_z - start_z) / 1.0))
	for segment_index in range(segment_count):
		var z0 := lerpf(start_z, finish_z, float(segment_index) / float(segment_count))
		var z1 := lerpf(start_z, finish_z, float(segment_index + 1) / float(segment_count))
		var boundary0 := sqrt(maxf(0.0, shell_radius * shell_radius - z0 * z0))
		var boundary1 := sqrt(maxf(0.0, shell_radius * shell_radius - z1 * z1))
		var outer_x0 := side_sign * maxf(absf(inner_x), boundary0 - WALL_THICKNESS * 0.5 - POP_ROOM_DETAIL_EDGE_CLEARANCE)
		var outer_x1 := side_sign * maxf(absf(inner_x), boundary1 - WALL_THICKNESS * 0.5 - POP_ROOM_DETAIL_EDGE_CLEARANCE)
		if absf(outer_x0 - inner_x) <= 0.001 and absf(outer_x1 - inner_x) <= 0.001:
			continue
		var p0 := Vector3(inner_x, ceiling_y, z0)
		var p1 := Vector3(outer_x0, ceiling_y, z0)
		var p2 := Vector3(outer_x1, ceiling_y, z1)
		var p3 := Vector3(inner_x, ceiling_y, z1)
		if is_right_side:
			_append_planar_mesh_triangle(tool, p0, p1, p2)
			_append_planar_mesh_triangle(tool, p0, p2, p3)
		else:
			_append_planar_mesh_triangle(tool, p0, p2, p1)
			_append_planar_mesh_triangle(tool, p0, p3, p2)


func _append_room_row_dividers(
	wall_tool: SurfaceTool,
	detail_tool: SurfaceTool,
	unit_box: BoxMesh,
	floor_y: float,
	partition_y: float,
	room_layout: Array[Dictionary],
	row_start_z: float,
	row_end_z: float
) -> void:
	for index in range(room_layout.size() - 1):
		var divider_x := float(room_layout[index]["right_x"])
		var resolved_end_z := row_end_z
		if building_shape == "Circle":
			# Keep each room divider straight and at its original X coordinate.
			# Extend only its outer endpoint until it meets the curved inner shell.
			var shell_radius := CircularBuildingWarpScript.get_shell_radius(building_size)
			var boundary_z := sqrt(maxf(0.0, shell_radius * shell_radius - divider_x * divider_x))
			var z_sign := -1.0 if row_end_z < 0.0 else 1.0
			resolved_end_z = z_sign * maxf(absf(row_start_z) + 0.2, boundary_z - WALL_THICKNESS * 0.5)
		_append_axis_box(wall_tool, unit_box, 1, divider_x, row_start_z, resolved_end_z,
			PARTITION_HEIGHT, PARTITION_HEIGHT * 0.5, PARTITION_THICKNESS, partition_y)
		_append_partition_detail_run(detail_tool, unit_box, floor_y,
			1, divider_x, row_start_z, resolved_end_z, [], false)


func _build_room_door_system(building: Node3D) -> void:
	room_door_data.clear()
	room_door_open_states.clear()
	room_door_progress.clear()
	room_door_tweens.clear()
	room_door_collision_shapes.clear()
	var collision_body := AnimatableBody3D.new()
	collision_body.name = "RoomDoorCollisionBody"
	# Moving leaves remain physical blockers. A separate fixed doorway Area3D
	# owns the contextual Open/Close target for both closed and open states.
	collision_body.collision_layer = 1
	collision_body.collision_mask = 1
	collision_body.sync_to_physics = true
	collision_body.set_meta("interaction_type", "room_door")
	collision_body.set_meta("collision_policy", "animated_leaf_colliders_follow_visible_door_panels")
	room_door_collision_body = collision_body
	var opening_target_area := Area3D.new()
	opening_target_area.name = "RoomDoorOpeningInteractionTargets"
	opening_target_area.collision_layer = WORLD_INTERACTION_COLLISION_LAYER
	opening_target_area.collision_mask = 0
	opening_target_area.monitoring = false
	opening_target_area.monitorable = true
	opening_target_area.set_meta("interaction_type", "room_door")
	opening_target_area.set_meta("interaction_target_profile", "fixed_doorway_aperture_for_open_and_closed_states")
	opening_target_area.set_meta("interaction_index_count", total_room_door_count)
	var door_mesh := _create_room_door_leaf_mesh()
	var expected_room_door_surface_count := 2 if door_design == "Glass" else 1
	if door_mesh == null or door_mesh.get_surface_count() != expected_room_door_surface_count:
		push_error("[TestFactory] Combined room door leaf mesh could not be generated with its expected material surfaces.")
		return
	var is_sliding_door := room_door_type == "Sliding"
	var door_material := _create_door_surface_material()
	if door_design == "Glass":
		door_mesh.surface_set_material(0, door_material)
		door_mesh.surface_set_material(1, _create_black_door_glass_material())
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = door_mesh
	multimesh.instance_count = total_room_door_count * 2
	room_door_multimesh = MultiMeshInstance3D.new()
	room_door_multimesh.name = "AllRoomDoorsMultiMesh"
	room_door_multimesh.multimesh = multimesh
	if door_design != "Glass":
		room_door_multimesh.material_override = door_material
	room_door_multimesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room_door_multimesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	room_door_multimesh.set_meta("door_count", total_room_door_count)
	room_door_multimesh.set_meta("leaf_count", multimesh.instance_count)
	room_door_multimesh.set_meta("surface_count", door_mesh.get_surface_count())
	room_door_multimesh.set_meta("glass_surface_index", 1 if door_design == "Glass" else -1)
	room_door_multimesh.set_meta("glass_surface_material_shared_with_skyscraper", false)
	room_door_multimesh.set_meta("glass_surface_material_profile", "black_reflective_opaque_architectural_door_glass" if door_design == "Glass" else "not_applicable")
	room_door_multimesh.set_meta("glass_surface_base_tint", "#11161C" if door_design == "Glass" else "")
	room_door_multimesh.set_meta("texture_count", 0)
	var door_opening_style := "paired_center_split_horizontal_sliding_apart" if is_sliding_door else "double_leaf_center_split_hinged_swing_into_room"
	var door_collision_policy := "animated_leaf_colliders_follow_horizontal_sliding_panels" if is_sliding_door else "animated_leaf_physics_colliders_follow_each_swinging_panel"
	var door_panel_style := "paired_solid_panels_with_recessed_flush_pull_pockets_and_horizontal_guide_rails" if is_sliding_door else "paired_solid_security_panels_with_center_meeting_lever_handles_and_six_compact_hinges"
	var handle_profile := "recessed_flush_pull_pockets_on_both_faces" if is_sliding_door else "meeting_edge_projecting_lever_handles_on_both_faces"
	room_door_multimesh.set_meta("door_type", room_door_type)
	room_door_multimesh.set_meta("door_design", door_design)
	room_door_multimesh.set_meta("opening_style", door_opening_style)
	room_door_multimesh.set_meta("panel_style", door_panel_style)
	room_door_multimesh.set_meta("hinge_count_per_door", 0 if is_sliding_door else 6)
	room_door_multimesh.set_meta("hinge_count_per_leaf", 0 if is_sliding_door else 3)
	room_door_multimesh.set_meta("hinge_visibility", "none_sliding_guide_hardware" if is_sliding_door else "small_low_profile_nearly_unnoticeable")
	room_door_multimesh.set_meta("finish_detail_stage", "5.6")
	room_door_multimesh.set_meta("surface_finish_profile", str(_get_door_design_profile()["surface_finish_profile"]))
	room_door_multimesh.set_meta("hardware_finish_profile", str(_get_door_design_profile()["hardware_profile"]) if not is_sliding_door else "dark_metal_sliding_guides_and_recessed_flush_pull_handles")
	room_door_multimesh.set_meta("handle_profile", handle_profile)
	room_door_multimesh.set_meta("recessed_pull_pocket_count_per_leaf", 2 if is_sliding_door else 0)
	room_door_multimesh.set_meta("sliding_retracted_panel_visibility", "occluded_inside_adjacent_partition_wall_at_full_retraction")
	room_door_multimesh.set_meta("per_instance_visibility_profile", "partition_wall_occlusion_with_local_depth_scale" if is_sliding_door else "normal_opaque_leaf")
	room_door_multimesh.set_meta("wall_pocket_depth_scale", ROOM_SLIDING_DOOR_WALL_POCKET_DEPTH_SCALE if is_sliding_door else 1.0)
	room_door_multimesh.set_meta("sliding_conceal_progress", ROOM_SLIDING_DOOR_CONCEAL_PROGRESS)
	room_door_multimesh.set_meta("hinge_plate_dimensions_metres", [] if is_sliding_door else [0.035, 0.095, 0.012])
	room_door_multimesh.set_meta("handle_face_count_per_door", 4)
	room_door_multimesh.set_meta("door_transition_seconds", ROOM_DOOR_TRANSITION_SECONDS)
	room_door_multimesh.set_meta("swing_angle_degrees", 0.0 if is_sliding_door else 90.0)
	room_door_multimesh.set_meta("slide_distance_metres", ROOM_DOOR_WIDTH * 0.5 if is_sliding_door else 0.0)
	room_door_multimesh.set_meta("collision_policy", door_collision_policy)
	room_door_multimesh.set_meta("hinge_count", 0 if is_sliding_door else total_room_door_count * 6)
	room_door_multimesh.set_meta("handle_face_count", total_room_door_count * 4)
	building.add_child(room_door_multimesh)

	var door_index := 0
	for floor_index in range(floor_count):
		var floor_y := float(floor_index) * FLOOR_TO_FLOOR_HEIGHT
		var rear_row_layout := _get_room_layout_for_floor(floor_index, false)
		var branch_door_assignments := _get_branch_facing_room_door_assignments(rear_row_layout)
		for is_front_row in [false, true]:
			var partition_z := 1.6 if is_front_row else -1.6
			var row_layout := _get_room_layout_for_floor(floor_index, is_front_row)
			for room_layout in row_layout:
				var center_x := float(room_layout["center_x"])
				var branch_assignment: Dictionary = {}
				if not is_front_row:
					branch_assignment = branch_door_assignments.get(int(room_layout["column_index"]), {})
				var base_rotation_y := float(branch_assignment.get("rotation_y", 0.0))
				var door_origin := Vector3(center_x, floor_y, partition_z)
				if not branch_assignment.is_empty():
					door_origin = Vector3(float(branch_assignment["wall_x"]), floor_y, float(branch_assignment["center_z"]))
				var door_horizontal_axis := Vector3.RIGHT.rotated(Vector3.UP, base_rotation_y)
				var left_hinge_position := door_origin - door_horizontal_axis * (ROOM_DOOR_WIDTH * 0.5)
				var right_hinge_position := door_origin + door_horizontal_axis * (ROOM_DOOR_WIDTH * 0.5)
				var swing_angle := -ROOM_DOOR_SWING_ANGLE if is_front_row or not branch_assignment.is_empty() else ROOM_DOOR_SWING_ANGLE
				var room_identity := _get_room_identity_profile(floor_index, partition_z, center_x)
				room_door_data.append({
					"position": door_origin,
					"base_rotation_y": base_rotation_y,
					"corridor_branch_entry": not branch_assignment.is_empty(),
					"corridor_entry_side": str(branch_assignment.get("entry_side", "spine")),
					"left_hinge_position": left_hinge_position,
					"right_hinge_position": right_hinge_position,
					"swing_angle": swing_angle,
					"hinge_side": "outer_edges",
					"swing_into": "branch_adjacent_room" if not branch_assignment.is_empty() else ("front_room" if is_front_row else "rear_room"),
					"room_id": str(room_identity["room_id"]),
					"floor_index": floor_index,
					"floor_name": str(room_identity["floor_name"]),
					"room_number": int(room_identity["room_number"]),
					"room_purpose": str(room_identity["room_purpose"]),
					"layout_profile": str(room_identity["layout_profile"]),
					"room_column_index": int(room_identity["column_index"]),
					"room_left_x": float(room_identity["left_x"]),
					"room_right_x": float(room_identity["right_x"]),
					"is_main_lobby": bool(room_identity["is_main_lobby"]),
					"merged_bay_count": int(room_layout.get("merged_bay_count", 0)),
					"standard_bay_width_metres": float(room_layout.get("standard_bay_width_metres", 0.0)),
					"door_type": room_door_type
				})
				multimesh.set_instance_transform(door_index * 2, _get_room_door_leaf_transform(door_index, 0, 0.0))
				multimesh.set_instance_transform(door_index * 2 + 1, _get_room_door_leaf_transform(door_index, 1, 0.0))
				room_door_progress[door_index] = 0.0
				for leaf_index in range(2):
					var door_collision := CollisionShape3D.new()
					door_collision.name = "RoomDoorLeafCollision_%03d_%d" % [door_index, leaf_index]
					var door_collision_box := BoxShape3D.new()
					door_collision_box.size = Vector3(ROOM_DOOR_WIDTH * 0.5, ROOM_DOOR_HEIGHT, ROOM_DOOR_COLLISION_DEPTH)
					door_collision.shape = door_collision_box
					door_collision.set_meta("interaction_index", door_index)
					door_collision.transform = _get_room_door_leaf_transform(door_index, leaf_index, 0.0) * Transform3D(
						Basis.IDENTITY, Vector3.UP * (ROOM_DOOR_HEIGHT * 0.5)
					)
					collision_body.add_child(door_collision)
					room_door_collision_shapes.append(door_collision)
				var opening_target_shape := CollisionShape3D.new()
				opening_target_shape.name = "RoomDoorOpeningTargetShape_%03d" % door_index
				var opening_target_box := BoxShape3D.new()
				opening_target_box.size = Vector3(ROOM_DOOR_WIDTH, ROOM_DOOR_HEIGHT, 0.30)
				opening_target_shape.shape = opening_target_box
				opening_target_shape.position = door_origin + Vector3.UP * (ROOM_DOOR_HEIGHT * 0.5)
				opening_target_shape.rotation.y = base_rotation_y
				opening_target_shape.set_meta("interaction_index", door_index)
				opening_target_area.add_child(opening_target_shape)
				door_index += 1

	building.add_child(collision_body)
	building.add_child(opening_target_area)
	if is_sliding_door:
		_build_room_sliding_track_system(building)
	building.set_meta("room_door_interaction_layer", WORLD_INTERACTION_COLLISION_LAYER)
	building.set_meta("room_door_direct_hit_shape_count", room_door_collision_shapes.size())
	building.set_meta("room_door_opening_interaction_target_count", total_room_door_count)
	building.set_meta("room_door_opening_interaction_profile", "fixed_doorway_aperture_for_open_and_closed_states")
	building.set_meta("room_door_count", room_door_data.size())
	building.set_meta("room_door_leaf_count", multimesh.instance_count)
	building.set_meta("room_identity_catalogue", room_door_data.duplicate(true))
	building.set_meta("room_identity_catalogue_count", room_door_data.size())
	building.set_meta("room_door_multimesh_instance_count", multimesh.instance_count)
	building.set_meta("room_door_render_batch_count", 1)
	building.set_meta("room_door_collision_shape_count", room_door_collision_shapes.size())
	building.set_meta("room_door_type", room_door_type)
	building.set_meta("room_door_opening_style", door_opening_style)
	building.set_meta("room_door_hinge_count", 0 if is_sliding_door else room_door_data.size() * 6)
	building.set_meta("room_door_handle_face_count", room_door_data.size() * 4)
	building.set_meta("room_door_handle_profile", handle_profile)
	building.set_meta("room_door_hardware_render_batch_count", 1)
	building.set_meta("room_door_collision_policy", "animated_leaf_colliders_follow_visible_door_panels")


func _build_room_sliding_track_system(building: Node3D) -> void:
	var track_tool := SurfaceTool.new()
	track_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var track_color := Color("#263238")
	for door_record in room_door_data:
		var door_position: Vector3 = door_record["position"]
		_append_colored_box(
			track_tool,
			Vector3(ROOM_DOOR_WIDTH * 2.0 + 0.30, 0.055, 0.19),
			door_position + Vector3(0.0, ROOM_DOOR_HEIGHT + 0.10, 0.0),
			track_color
		)
		_append_colored_box(
			track_tool,
			Vector3(ROOM_DOOR_WIDTH * 2.0 + 0.30, 0.032, 0.16),
			door_position + Vector3(0.0, 0.035, 0.0),
			track_color
		)
	track_tool.generate_normals()
	track_tool.index()
	var track_mesh := track_tool.commit()
	if track_mesh == null or track_mesh.get_surface_count() != 1:
		push_error("[TestFactory] Combined sliding-door track mesh could not be generated.")
		return

	var track_material := StandardMaterial3D.new()
	track_material.albedo_color = Color.WHITE
	track_material.vertex_color_use_as_albedo = true
	track_material.roughness = 0.48
	track_material.metallic = 0.42
	var track_visual := MeshInstance3D.new()
	track_visual.name = "AllRoomDoorSlidingTracks"
	track_visual.mesh = track_mesh
	track_visual.material_override = track_material
	track_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	track_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	track_visual.set_meta("track_count", room_door_data.size())
	track_visual.set_meta("rail_run_count", room_door_data.size() * 2)
	track_visual.set_meta("surface_count", track_mesh.get_surface_count())
	track_visual.set_meta("texture_count", 0)
	track_visual.set_meta("track_profile", "fixed_upper_guide_track_and_low_floor_guide_per_room_opening")
	track_visual.set_meta("track_run_length_metres", ROOM_DOOR_WIDTH * 2.0 + 0.30)
	building.add_child(track_visual)
	building.set_meta("room_door_track_count", room_door_data.size())
	building.set_meta("room_door_track_render_batch_count", 1)


func _create_room_door_leaf_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	var glass_tool := SurfaceTool.new()
	var is_glass_door := door_design == "Glass"
	var is_sliding_door := room_door_type == "Sliding"
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if is_glass_door:
		glass_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf_width := ROOM_DOOR_WIDTH * 0.5
	var half_width := leaf_width * 0.5
	var center_y := ROOM_DOOR_HEIGHT * 0.5
	var profile := _get_door_design_profile()
	var frame_color: Color = profile["frame_color"]
	var panel_color: Color = profile["panel_color"]
	var inset_color: Color = profile["inset_color"]
	var trim_color: Color = profile["trim_color"]
	var hardware_color: Color = profile["hardware_color"]
	if is_glass_door:
		SkyscraperFacadeBuilder.append_planar_glass_panel(
			glass_tool, Vector3(0.0, center_y, 0.0), Vector3.RIGHT,
			leaf_width - 0.08, ROOM_DOOR_HEIGHT - 0.08, Vector3.BACK
		)
	else:
		_append_colored_box(tool, Vector3(leaf_width - 0.08, ROOM_DOOR_HEIGHT - 0.08, 0.13),
			Vector3(0.0, center_y, 0.0), panel_color)
	for side in [-1.0, 1.0]:
		_append_colored_box(tool, Vector3(0.08, ROOM_DOOR_HEIGHT, 0.17),
			Vector3(side * (half_width - 0.04), center_y, 0.0), frame_color)
		_append_colored_box(tool, Vector3(leaf_width, 0.08, 0.17),
			Vector3(0.0, center_y + side * (center_y - 0.04), 0.0), frame_color)
	for face_side in [-1.0, 1.0]:
		var face_z: float = float(face_side) * 0.082
		var handle_x := half_width - 0.24
		var handle_y := center_y - 0.12
		if is_sliding_door:
			# Split both raised face layers around the pull so the dark backplate
			# sits inside a real opening instead of being hidden behind solid trim.
			var pocket_half_width := 0.075
			var pocket_half_height := 0.17
			var pocket_left := handle_x - pocket_half_width
			var pocket_right := handle_x + pocket_half_width
			var pocket_bottom := handle_y - pocket_half_height
			var pocket_top := handle_y + pocket_half_height
			for face_layer: Dictionary in [
				{"width": leaf_width - 0.24, "height": ROOM_DOOR_HEIGHT - 0.25, "depth": 0.025, "z": face_z, "color": inset_color},
				{"width": leaf_width - 0.34, "height": ROOM_DOOR_HEIGHT - 0.35, "depth": 0.018, "z": face_side * 0.099, "color": panel_color}
			]:
				var layer_half_width: float = float(face_layer["width"]) * 0.5
				var layer_bottom := center_y - float(face_layer["height"]) * 0.5
				var layer_top := center_y + float(face_layer["height"]) * 0.5
				var layer_depth := float(face_layer["depth"])
				var layer_z := float(face_layer["z"])
				var layer_color: Color = face_layer["color"]
				var is_glass_layer := is_glass_door and layer_color.is_equal_approx(panel_color)
				var layer_tool := glass_tool if is_glass_layer else tool
				var left_width := pocket_left + layer_half_width
				var right_width := layer_half_width - pocket_right
				var bottom_height := pocket_bottom - layer_bottom
				var top_height := layer_top - pocket_top
				if left_width > 0.001:
					var left_center := Vector3((-layer_half_width + pocket_left) * 0.5, (pocket_bottom + pocket_top) * 0.5, layer_z)
					if is_glass_layer:
						SkyscraperFacadeBuilder.append_planar_glass_panel(glass_tool, left_center, Vector3.RIGHT, left_width, pocket_top - pocket_bottom, Vector3(0.0, 0.0, face_side))
					else:
						_append_colored_box(layer_tool, Vector3(left_width, pocket_top - pocket_bottom, layer_depth), left_center, layer_color)
				if right_width > 0.001:
					var right_center := Vector3((pocket_right + layer_half_width) * 0.5, (pocket_bottom + pocket_top) * 0.5, layer_z)
					if is_glass_layer:
						SkyscraperFacadeBuilder.append_planar_glass_panel(glass_tool, right_center, Vector3.RIGHT, right_width, pocket_top - pocket_bottom, Vector3(0.0, 0.0, face_side))
					else:
						_append_colored_box(layer_tool, Vector3(right_width, pocket_top - pocket_bottom, layer_depth), right_center, layer_color)
				if bottom_height > 0.001:
					var bottom_center := Vector3(0.0, (layer_bottom + pocket_bottom) * 0.5, layer_z)
					if is_glass_layer:
						SkyscraperFacadeBuilder.append_planar_glass_panel(glass_tool, bottom_center, Vector3.RIGHT, float(face_layer["width"]), bottom_height, Vector3(0.0, 0.0, face_side))
					else:
						_append_colored_box(layer_tool, Vector3(float(face_layer["width"]), bottom_height, layer_depth), bottom_center, layer_color)
				if top_height > 0.001:
					var top_center := Vector3(0.0, (pocket_top + layer_top) * 0.5, layer_z)
					if is_glass_layer:
						SkyscraperFacadeBuilder.append_planar_glass_panel(glass_tool, top_center, Vector3.RIGHT, float(face_layer["width"]), top_height, Vector3(0.0, 0.0, face_side))
					else:
						_append_colored_box(layer_tool, Vector3(float(face_layer["width"]), top_height, layer_depth), top_center, layer_color)
		else:
			_append_colored_box(tool, Vector3(leaf_width - 0.24, ROOM_DOOR_HEIGHT - 0.25, 0.025),
				Vector3(0.0, center_y, face_z), inset_color)
			if is_glass_door:
				SkyscraperFacadeBuilder.append_planar_glass_panel(
					glass_tool, Vector3(0.0, center_y, face_side * 0.099), Vector3.RIGHT,
					leaf_width - 0.34, ROOM_DOOR_HEIGHT - 0.35, Vector3(0.0, 0.0, face_side)
				)
			else:
				_append_colored_box(tool, Vector3(leaf_width - 0.34, ROOM_DOOR_HEIGHT - 0.35, 0.018),
					Vector3(0.0, center_y, face_side * 0.099), panel_color)
		_append_colored_box(tool, Vector3(leaf_width - 0.56, 0.035, 0.018),
			Vector3(0.0, center_y + 0.55, face_side * 0.111), trim_color)
		_append_colored_box(tool, Vector3(leaf_width - 0.56, 0.035, 0.018),
			Vector3(0.0, center_y - 0.55, face_side * 0.111), trim_color)
		if is_sliding_door:
			for roller_y in [ROOM_DOOR_HEIGHT - 0.20, 0.20]:
				_append_colored_box(tool, Vector3(0.075, 0.075, 0.045),
					Vector3(-half_width + 0.09, roller_y, face_side * 0.125), trim_color)
		else:
			for hinge_y in [0.26, center_y, ROOM_DOOR_HEIGHT - 0.26]:
				_append_colored_box(tool, Vector3(0.035, 0.095, 0.012),
					Vector3(-half_width + 0.045, hinge_y, face_side * 0.105), hardware_color)
		if is_sliding_door:
			# Recessed pocket: dark backplate and inset grip sit below the panel
			# face, with a fine flush metal rim around the finger recess.
			_append_colored_box(tool, Vector3(0.14, 0.34, 0.012),
				Vector3(handle_x, handle_y, face_side * 0.088), hardware_color)
			for pocket_side in [-1.0, 1.0]:
				_append_colored_box(tool, Vector3(0.014, 0.32, 0.012),
					Vector3(handle_x + pocket_side * 0.063, handle_y, face_side * 0.101), trim_color)
				_append_colored_box(tool, Vector3(0.14, 0.014, 0.012),
					Vector3(handle_x, handle_y + pocket_side * 0.153, face_side * 0.101), trim_color)
			_append_colored_box(tool, Vector3(0.018, 0.18, 0.012),
				Vector3(handle_x - 0.025, handle_y, face_side * 0.095), frame_color)
		else:
			_append_colored_box(tool, Vector3(0.105, 0.30, 0.025),
				Vector3(handle_x, handle_y, face_side * 0.105), trim_color)
			_append_colored_box(tool, Vector3(0.23, 0.045, 0.055),
				Vector3(handle_x - 0.08, handle_y, face_side * 0.142), hardware_color)
			_append_colored_box(tool, Vector3(0.045, 0.055, 0.055),
				Vector3(handle_x - 0.08, handle_y, face_side * 0.142), frame_color)
	tool.generate_normals()
	tool.index()
	if is_glass_door:
		glass_tool.index()
		var glass_room_door_mesh := ArrayMesh.new()
		tool.commit(glass_room_door_mesh)
		glass_tool.commit(glass_room_door_mesh)
		return glass_room_door_mesh
	return tool.commit()


func _get_room_door_leaf_transform(door_index: int, leaf_index: int, progress: float) -> Transform3D:
	if door_index < 0 or door_index >= room_door_data.size() or leaf_index < 0 or leaf_index > 1:
		return Transform3D.IDENTITY
	var door_record: Dictionary = room_door_data[door_index]
	var is_right_leaf := leaf_index == 1
	var base_rotation_y := float(door_record.get("base_rotation_y", 0.0))
	if str(door_record.get("door_type", room_door_type)) == "Sliding":
		var slide_direction := 1.0 if is_right_leaf else -1.0
		var slide_distance := ROOM_DOOR_WIDTH * 0.5 * clampf(progress, 0.0, 1.0)
		var horizontal_axis := Vector3.RIGHT.rotated(Vector3.UP, base_rotation_y)
		var sliding_center: Vector3 = door_record["position"] + horizontal_axis * slide_direction * (ROOM_DOOR_WIDTH * 0.25 + slide_distance)
		var sliding_basis := Basis(Vector3.UP, base_rotation_y + (PI if is_right_leaf else 0.0))
		return Transform3D(sliding_basis, sliding_center)
	var hinge_position: Vector3 = door_record["right_hinge_position"] if is_right_leaf else door_record["left_hinge_position"]
	var swing_angle := float(door_record["swing_angle"]) * clampf(progress, 0.0, 1.0)
	if is_right_leaf:
		swing_angle = PI - swing_angle
	var rotation_basis := Basis(Vector3.UP, base_rotation_y + swing_angle)
	var leaf_center := hinge_position + rotation_basis * Vector3(ROOM_DOOR_WIDTH * 0.25, 0.0, 0.0)
	return Transform3D(rotation_basis, leaf_center)


func _get_room_door_render_transform(door_index: int, leaf_index: int, progress: float) -> Transform3D:
	var door_transform := _get_room_door_leaf_transform(door_index, leaf_index, progress)
	if door_index < 0 or door_index >= room_door_data.size():
		return door_transform
	var is_sliding_door := str(room_door_data[door_index].get("door_type", room_door_type)) == "Sliding"
	if is_sliding_door and progress >= ROOM_SLIDING_DOOR_CONCEAL_PROGRESS:
		# The wall partition is 0.18 m thick. The outer rollers reach 0.1475 m
		# from the leaf centre; scaling to 0.58 brings every roller, panel and
		# recessed pull inside the 0.09 m half-thickness, so the opaque wall
		# completely occludes the retracted leaf from either room.
		door_transform.basis = door_transform.basis * Basis.from_scale(
			Vector3(1.0, 1.0, ROOM_SLIDING_DOOR_WALL_POCKET_DEPTH_SCALE)
		)
	return door_transform


func _get_room_identity_profile(floor_index: int, partition_z: float, center_x: float) -> Dictionary:
	var is_front_row := partition_z > 0.0
	var row_layout := _get_room_layout_for_floor(floor_index, is_front_row)
	var selected_layout: Dictionary = {}
	var column_index := -1
	# The ground-floor lobby entrance is centred on the facade, but the lobby
	# room can be offset by the core/corridor layout. Resolve it by room role.
	if floor_index == 0 and is_front_row and absf(center_x) <= 0.01:
		for room_record in row_layout:
			if bool(room_record.get("is_main_lobby", false)):
				selected_layout = room_record
				column_index = int(room_record["column_index"])
				break
		# A cross-shaped corridor occupies the centre of the entrance elevation
		# and deliberately has no merged lobby room to own the doorway.
		if column_index < 0:
			return {}
	# Other window centres follow the facade rhythm. Resolve their physical bay.
	if column_index < 0:
		for room_record in row_layout:
			var bay_left := float(room_record["left_x"])
			var bay_right := float(room_record["right_x"])
			if center_x >= bay_left - 0.01 and center_x <= bay_right + 0.01:
				selected_layout = room_record
				column_index = int(room_record["column_index"])
				break
	if column_index < 0:
		push_error("[TestFactory] Room identity could not resolve the physical bay containing window centre %.2f." % center_x)
		return {}
	# Retain stable catalogue slots when the physical room count is reduced.
	# Rear rooms occupy the first slots; the front row is right-aligned.
	var front_room_count := _get_room_layout_for_floor(floor_index, true).size()
	var rear_room_count := _get_room_layout_for_floor(floor_index, false).size()
	var front_catalogue_offset := 8 - front_room_count if rooms_per_floor <= 8 else rear_room_count
	var catalogue_index := column_index + (front_catalogue_offset if is_front_row else 0)
	var floor_profile_index := posmod(floor_index, ROOM_FLOOR_NAMES.size())
	var floor_roles: Array = ROOM_FUNCTIONS_BY_FLOOR[floor_profile_index]
	var is_main_lobby := floor_index == 0 and bool(selected_layout.get("is_main_lobby", false))
	var purpose := "Main Lobby" if is_main_lobby else (
		str(floor_roles[catalogue_index]) if catalogue_index < floor_roles.size()
		else "Additional Department Office %02d" % (catalogue_index + 1)
	)
	var floor_number := floor_index + 1
	var room_id := "GF-R%02d" % (catalogue_index + 1) if floor_index == 0 else "L%02d-R%02d" % [floor_number, catalogue_index + 1]
	return {
		"room_id": room_id,
		"floor_name": str(ROOM_FLOOR_NAMES[floor_index]) if floor_index < ROOM_FLOOR_NAMES.size() else "Level %02d — Additional Floor" % (floor_index + 1),
		"room_number": catalogue_index + 1,
		"room_purpose": purpose,
		"layout_profile": str(ROOM_LAYOUT_PROFILE_NAMES[floor_profile_index]),
		"column_index": column_index,
		"left_x": float(selected_layout.get("left_x", center_x)),
		"right_x": float(selected_layout.get("right_x", center_x)),
		"is_main_lobby": is_main_lobby
	}


func _get_room_identity_panel_dimensions(
	room_width: float,
	room_depth: float,
	is_lobby: bool = false
) -> Dictionary:
	if room_width <= 0.5 or room_depth <= 0.5:
		return {}
	var maximum_width := 4.80 if is_lobby else 2.28
	var width_factor := 0.60 if is_lobby else 0.58
	var panel_width := minf(maximum_width, minf(room_width * width_factor, room_depth * 0.58))
	var maximum_height := 2.10 if is_lobby else 1.40
	var height_factor := 0.44 if is_lobby else 0.62
	var panel_height := minf(maximum_height, minf(PARTITION_HEIGHT * (0.70 if is_lobby else 0.48), panel_width * height_factor))
	if panel_width <= 0.5 or panel_height <= 0.4:
		return {}
	return {
		"panel_width_metres": panel_width,
		"panel_height_metres": panel_height
	}


func _room_identity_panel_clear_of_windows(panel_layout: Dictionary) -> bool:
	if panel_layout.is_empty():
		return false
	var floor_index := int(panel_layout.get("floor_index", -1))
	var panel_center_x := float(panel_layout.get("panel_center_x", 0.0))
	var panel_center_y := float(panel_layout.get("panel_center_y", 0.0))
	var panel_center_z := float(panel_layout.get("panel_center_z", 0.0))
	var panel_width := float(panel_layout.get("panel_width_metres", 0.0))
	var panel_height := float(panel_layout.get("panel_height_metres", 0.0))
	var inward_sign := float(panel_layout.get("inward_sign", 0.0))
	var base_thickness := float(panel_layout.get("base_thickness_metres", ROOM_IDENTITY_PANEL_BASE_THICKNESS))
	var frame_depth := float(panel_layout.get("frame_depth_metres", ROOM_IDENTITY_PANEL_FRAME_THICKNESS))
	var mount_embed := ROOM_IDENTITY_PANEL_MOUNT_EMBED_METRES
	if floor_index < 0 or inward_sign == 0.0 or panel_width <= 0.0 or panel_height <= 0.0:
		return false

	# Test the complete board and trim against actual generated window openings.
	var panel_back_x := panel_center_x - inward_sign * base_thickness * 0.5
	var panel_outer_x := panel_center_x + inward_sign * (base_thickness * 0.5 + frame_depth - mount_embed)
	var panel_min_x := minf(panel_back_x, panel_outer_x) - ROOM_IDENTITY_WINDOW_CLEARANCE_METRES
	var panel_max_x := maxf(panel_back_x, panel_outer_x) + ROOM_IDENTITY_WINDOW_CLEARANCE_METRES
	var panel_min_y := panel_center_y - panel_height * 0.5 - ROOM_IDENTITY_WINDOW_CLEARANCE_METRES
	var panel_max_y := panel_center_y + panel_height * 0.5 + ROOM_IDENTITY_WINDOW_CLEARANCE_METRES
	var panel_min_z := panel_center_z - panel_width * 0.5 - ROOM_IDENTITY_WINDOW_CLEARANCE_METRES
	var panel_max_z := panel_center_z + panel_width * 0.5 + ROOM_IDENTITY_WINDOW_CLEARANCE_METRES

	for window_record in window_data:
		if int(window_record.get("floor_index", -1)) != floor_index:
			continue
		var opening_width := float(window_record.get("opening_width", WINDOW_WIDTH))
		var window_center := float(window_record.get("center_along_wall", 0.0))
		var fixed_wall_position := float(window_record.get("fixed_wall_position", 0.0))
		var window_axis := int(window_record.get("axis", -1))
		var window_floor_y := float(floor_index) * FLOOR_TO_FLOOR_HEIGHT
		var window_min_x: float
		var window_max_x: float
		var window_min_z: float
		var window_max_z: float
		if window_axis == 0:
			window_min_x = window_center - opening_width * 0.5 - ROOM_IDENTITY_WINDOW_CLEARANCE_METRES
			window_max_x = window_center + opening_width * 0.5 + ROOM_IDENTITY_WINDOW_CLEARANCE_METRES
			window_min_z = fixed_wall_position - WALL_THICKNESS * 0.5 - WINDOW_FRAME_DEPTH * 0.5 - ROOM_IDENTITY_WINDOW_CLEARANCE_METRES
			window_max_z = fixed_wall_position + WALL_THICKNESS * 0.5 + WINDOW_FRAME_DEPTH * 0.5 + ROOM_IDENTITY_WINDOW_CLEARANCE_METRES
		elif window_axis == 1:
			window_min_x = fixed_wall_position - WALL_THICKNESS * 0.5 - WINDOW_FRAME_DEPTH * 0.5 - ROOM_IDENTITY_WINDOW_CLEARANCE_METRES
			window_max_x = fixed_wall_position + WALL_THICKNESS * 0.5 + WINDOW_FRAME_DEPTH * 0.5 + ROOM_IDENTITY_WINDOW_CLEARANCE_METRES
			window_min_z = window_center - opening_width * 0.5 - ROOM_IDENTITY_WINDOW_CLEARANCE_METRES
			window_max_z = window_center + opening_width * 0.5 + ROOM_IDENTITY_WINDOW_CLEARANCE_METRES
		else:
			continue

		var window_min_y := window_floor_y + WINDOW_BOTTOM - ROOM_IDENTITY_WINDOW_CLEARANCE_METRES
		var window_max_y := window_floor_y + WINDOW_BOTTOM + WINDOW_HEIGHT + ROOM_IDENTITY_WINDOW_CLEARANCE_METRES
		var overlaps_x := panel_min_x < window_max_x and panel_max_x > window_min_x
		var overlaps_y := panel_min_y < window_max_y and panel_max_y > window_min_y
		var overlaps_z := panel_min_z < window_max_z and panel_max_z > window_min_z
		if overlaps_x and overlaps_y and overlaps_z:
			return false

	return true


func _make_room_identity_panel_layout_on_x_wall(
	room_record: Dictionary,
	wall_plane_x: float,
	inward_sign: float,
	panel_width: float,
	panel_height: float,
	mount_surface_type: String,
	wall_thickness: float,
	panel_center_z: float,
	window_free_interval: Vector2 = Vector2.ZERO,
	base_thickness: float = ROOM_IDENTITY_PANEL_BASE_THICKNESS,
	frame_depth: float = ROOM_IDENTITY_PANEL_FRAME_THICKNESS
) -> Dictionary:
	if panel_width <= 0.5 or panel_height <= 0.4 or inward_sign == 0.0:
		return {}
	var room_position: Vector3 = room_record.get("position", Vector3.ZERO)
	var wall_face_x := wall_plane_x + inward_sign * wall_thickness * 0.5
	var panel_center_x := wall_face_x + inward_sign * (base_thickness * 0.5 - ROOM_IDENTITY_PANEL_MOUNT_EMBED_METRES)
	var panel_back_face_x := panel_center_x - inward_sign * base_thickness * 0.5
	var panel_front_face_x := panel_center_x + inward_sign * base_thickness * 0.5
	var layout := {
		"room_id": str(room_record.get("room_id", "")),
		"floor_index": int(room_record.get("floor_index", -1)),
		"room_left_x": float(room_record.get("room_left_x", 0.0)),
		"room_right_x": float(room_record.get("room_right_x", 0.0)),
		"room_width_metres": maxf(0.0, float(room_record.get("room_right_x", 0.0)) - float(room_record.get("room_left_x", 0.0))),
		"room_depth_metres": maxf(0.0, building_size.y * 0.5 - 0.2 - CORRIDOR_HALF_WIDTH),
		"panel_width_metres": panel_width,
		"panel_height_metres": panel_height,
		"panel_center_x": panel_center_x,
		"panel_center_y": float(room_position.y) + 1.65,
		"panel_center_z": panel_center_z,
		"panel_back_face_x": panel_back_face_x,
		"panel_front_face_x": panel_front_face_x,
		"wall_face_x": wall_face_x,
		"wall_plane_x": wall_plane_x,
		"panel_min_z": panel_center_z - panel_width * 0.5,
		"panel_max_z": panel_center_z + panel_width * 0.5,
		"room_depth_clearance_metres": maxf(0.0, (building_size.y * 0.5 - 0.2 - CORRIDOR_HALF_WIDTH - panel_width) * 0.5),
		"mount_gap_metres": absf(panel_back_face_x - wall_face_x),
		"mount_embed_metres": ROOM_IDENTITY_PANEL_MOUNT_EMBED_METRES,
		"inward_sign": inward_sign,
		"base_thickness_metres": base_thickness,
		"frame_depth_metres": frame_depth,
		"mount_surface_type": mount_surface_type,
		"wall_support_verified": true,
		"window_clearance_margin_metres": ROOM_IDENTITY_WINDOW_CLEARANCE_METRES,
		"window_free_wall_interval": window_free_interval,
		"uses_internal_partition_wall": mount_surface_type == "shared_internal_partition",
		"uses_perimeter_window_wall": mount_surface_type == "window_free_exterior_end_wall_segment",
		"sits_on_window_opening": false,
		"is_front_row": room_position.z > 0.0
	}
	layout["window_clearance_verified"] = _room_identity_panel_clear_of_windows(layout)
	if not bool(layout["window_clearance_verified"]):
		return {}
	return layout


func _get_room_identity_end_wall_layout(
	room_record: Dictionary,
	wall_side: float,
	maximum_panel_width: float,
	maximum_panel_height: float,
	is_lobby: bool = false
) -> Dictionary:
	# Use an end wall only when a continuous, measured solid segment exists.
	if building_body_type != "Conventional Body" or absf(wall_side) < 0.5:
		return {}
	var half_width := building_size.x * 0.5
	var outer_wall_x := wall_side * half_width
	var room_left_x := float(room_record.get("room_left_x", 0.0))
	var room_right_x := float(room_record.get("room_right_x", 0.0))
	if wall_side < 0.0 and room_left_x > -half_width + 0.22:
		return {}
	if wall_side > 0.0 and room_right_x < half_width - 0.22:
		return {}

	var room_position: Vector3 = room_record.get("position", Vector3.ZERO)
	var floor_index := int(room_record.get("floor_index", -1))
	var is_front_row := room_position.z > 0.0
	var half_depth := building_size.y * 0.5
	var outer_edge := half_depth - 0.2
	var inner_edge := CORRIDOR_HALF_WIDTH + 0.2
	if floor_count > 1 and not is_front_row:
		inner_edge = absf(STAIR_ROOM_REAR_Z) + 0.2
	var interval_start := inner_edge if is_front_row else -outer_edge
	var interval_finish := outer_edge if is_front_row else -inner_edge
	if interval_finish - interval_start < ROOM_IDENTITY_MINIMUM_WALL_SPAN_METRES:
		return {}

	var blocked_intervals: Array[Vector2] = []
	for window_record in window_data:
		if (
			int(window_record.get("floor_index", -1)) != floor_index
			or int(window_record.get("axis", -1)) != 1
			or absf(float(window_record.get("fixed_wall_position", 0.0)) - outer_wall_x) > 0.02
		):
			continue
		var half_opening := float(window_record.get("opening_width", WINDOW_WIDTH)) * 0.5 + ROOM_IDENTITY_WINDOW_CLEARANCE_METRES
		var opening_center := float(window_record.get("center_along_wall", 0.0))
		blocked_intervals.append(Vector2(opening_center - half_opening, opening_center + half_opening))
	blocked_intervals.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)

	var free_segments: Array[Vector2] = []
	var cursor := interval_start
	for blocked_interval in blocked_intervals:
		var blocked_start := clampf(blocked_interval.x, interval_start, interval_finish)
		var blocked_finish := clampf(blocked_interval.y, interval_start, interval_finish)
		if blocked_start > cursor:
			free_segments.append(Vector2(cursor, blocked_start))
		cursor = maxf(cursor, blocked_finish)
	if cursor < interval_finish:
		free_segments.append(Vector2(cursor, interval_finish))

	var inward_sign := -wall_side
	var base_thickness := LOBBY_IDENTITY_PANEL_BASE_THICKNESS if is_lobby else ROOM_IDENTITY_PANEL_BASE_THICKNESS
	var frame_depth := LOBBY_IDENTITY_PANEL_FRAME_THICKNESS if is_lobby else ROOM_IDENTITY_PANEL_FRAME_THICKNESS
	var best_layout: Dictionary = {}
	var best_panel_width := 0.0
	for free_segment in free_segments:
		var free_span := free_segment.y - free_segment.x
		if free_span < ROOM_IDENTITY_MINIMUM_WALL_SPAN_METRES:
			continue
		var room_depth := maxf(0.0, interval_finish - interval_start)
		var panel_width := minf(maximum_panel_width, minf(free_span * 0.78, room_depth * 0.58))
		var panel_height := minf(maximum_panel_height, minf(PARTITION_HEIGHT * (0.70 if is_lobby else 0.62), panel_width * (0.44 if is_lobby else 0.62)))
		if panel_width <= 0.5 or panel_height <= 0.4:
			continue
		var panel_center_z := (free_segment.x + free_segment.y) * 0.5
		var candidate := _make_room_identity_panel_layout_on_x_wall(
			room_record, outer_wall_x, inward_sign, panel_width, panel_height,
			"window_free_exterior_end_wall_segment", WALL_THICKNESS,
			panel_center_z, free_segment, base_thickness, frame_depth
		)
		if candidate.is_empty():
			continue
		candidate["wall_support_profile"] = "verified_exterior_end_wall_between_actual_window_openings"
		candidate["wall_free_segment_width_metres"] = free_span
		candidate["adjacent_window_count"] = blocked_intervals.size()
		if panel_width > best_panel_width:
			best_panel_width = panel_width
			best_layout = candidate
	return best_layout


func _get_room_identity_panel_layout(room_record: Dictionary) -> Dictionary:
	var room_position: Vector3 = room_record.get("position", Vector3.ZERO)
	var room_left_x := float(room_record.get("room_left_x", 0.0))
	var room_right_x := float(room_record.get("room_right_x", 0.0))
	var room_width := maxf(0.0, room_right_x - room_left_x)
	var row_outer_wall_z := building_size.y * 0.5 - 0.2
	var room_depth := maxf(0.0, row_outer_wall_z - CORRIDOR_HALF_WIDTH)
	var floor_index := int(room_record.get("floor_index", -1))
	var is_front_row := room_position.z > 0.0
	var panel_dimensions := _get_room_identity_panel_dimensions(room_width, room_depth, false)
	if panel_dimensions.is_empty():
		return {}
	var panel_width := float(panel_dimensions["panel_width_metres"])
	var panel_height := float(panel_dimensions["panel_height_metres"])
	var row_layout := _get_room_layout_for_floor(floor_index, is_front_row)
	var candidates: Array[Dictionary] = []

	# Only use a divider confirmed by an adjacent room, or a real stairwell side.
	for other_room in row_layout:
		var same_room := (
			is_equal_approx(float(other_room.get("left_x", 0.0)), room_left_x)
			and is_equal_approx(float(other_room.get("right_x", 0.0)), room_right_x)
		)
		if same_room:
			continue
		if is_equal_approx(float(other_room.get("right_x", 0.0)), room_left_x):
			candidates.append({"wall_x": room_left_x, "inward_sign": 1.0, "preferred": room_position.x > 0.0})
		if is_equal_approx(float(other_room.get("left_x", 0.0)), room_right_x):
			candidates.append({"wall_x": room_right_x, "inward_sign": -1.0, "preferred": room_position.x <= 0.0})

	if floor_index > 0 and not is_front_row:
		if is_equal_approx(room_right_x, STAIR_OPENING_MIN_X):
			candidates.append({"wall_x": STAIR_OPENING_MIN_X, "inward_sign": -1.0, "preferred": room_position.x <= 0.0})
		if is_equal_approx(room_left_x, STAIR_OPENING_MAX_X):
			candidates.append({"wall_x": STAIR_OPENING_MAX_X, "inward_sign": 1.0, "preferred": room_position.x > 0.0})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return bool(a.get("preferred", false)) and not bool(b.get("preferred", false)))

	var panel_center_z := ((CORRIDOR_HALF_WIDTH + row_outer_wall_z) * 0.5) * (1.0 if is_front_row else -1.0)
	for candidate_record in candidates:
		var candidate_layout := _make_room_identity_panel_layout_on_x_wall(
			room_record, float(candidate_record["wall_x"]), float(candidate_record["inward_sign"]),
			panel_width, panel_height, "shared_internal_partition", PARTITION_THICKNESS,
			panel_center_z
		)
		if not candidate_layout.is_empty():
			candidate_layout["wall_support_profile"] = "shared_room_divider_or_dedicated_stairwell_side_wall"
			return candidate_layout

	# A single-room row has no divider. It may use an end wall only if a clear
	# solid span is left between that room's generated end-wall windows.
	for wall_side in [-1.0, 1.0]:
		var end_wall_layout := _get_room_identity_end_wall_layout(
			room_record, float(wall_side), panel_width, panel_height, false
		)
		if not end_wall_layout.is_empty():
			return end_wall_layout
	return {}


func _get_lobby_identity_panel_layout(
	wall_side: float,
	_floor_y: float,
	lobby_record: Dictionary
) -> Dictionary:
	var lobby_width := maxf(0.0,
		float(lobby_record.get("room_right_x", 0.0)) - float(lobby_record.get("room_left_x", 0.0))
	)
	# Preserve the merged two-bay identity explicitly through either wall-mount path.
	var merged_bay_count := int(lobby_record.get("merged_bay_count", 2))
	var standard_bay_width := float(lobby_record.get("standard_bay_width_metres", lobby_width / maxf(1.0, float(merged_bay_count))))
	var row_outer_wall_z := building_size.y * 0.5 - 0.2
	var room_depth := maxf(0.0, row_outer_wall_z - CORRIDOR_HALF_WIDTH)
	var dimensions := _get_room_identity_panel_dimensions(lobby_width, room_depth, true)
	if dimensions.is_empty() or absf(wall_side) < 0.5:
		return {}

	var row_layout := _get_room_layout_for_floor(0, true)
	var lobby_left_x := float(lobby_record.get("room_left_x", 0.0))
	var lobby_right_x := float(lobby_record.get("room_right_x", 0.0))
	var divider_x := lobby_left_x if wall_side < 0.0 else lobby_right_x
	var inward_sign := -wall_side
	var has_shared_partition := false
	for other_room in row_layout:
		var is_lobby := (
			is_equal_approx(float(other_room.get("left_x", 0.0)), lobby_left_x)
			and is_equal_approx(float(other_room.get("right_x", 0.0)), lobby_right_x)
		)
		if is_lobby:
			continue
		if (
			(wall_side < 0.0 and is_equal_approx(float(other_room.get("right_x", 0.0)), divider_x))
			or (wall_side > 0.0 and is_equal_approx(float(other_room.get("left_x", 0.0)), divider_x))
		):
			has_shared_partition = true
			break

	var panel_width := float(dimensions["panel_width_metres"])
	var panel_height := float(dimensions["panel_height_metres"])
	var panel_center_z := (CORRIDOR_HALF_WIDTH + row_outer_wall_z) * 0.5
	if has_shared_partition:
		var internal_layout := _make_room_identity_panel_layout_on_x_wall(
			lobby_record, divider_x, inward_sign, panel_width, panel_height,
			"shared_internal_partition", PARTITION_THICKNESS, panel_center_z,
			Vector2.ZERO, LOBBY_IDENTITY_PANEL_BASE_THICKNESS, LOBBY_IDENTITY_PANEL_FRAME_THICKNESS
		)
		if not internal_layout.is_empty():
			internal_layout["wall_support_profile"] = "verified_lobby_boundary_shared_with_adjacent_room"
			internal_layout["merged_lobby_bay_count"] = merged_bay_count
			internal_layout["lobby_standard_bay_width_metres"] = standard_bay_width
			internal_layout["merged_lobby_width_metres"] = lobby_width
			return internal_layout

	# An outer lobby boundary is not an imaginary partition. Find a real solid
	# end-wall interval between window records before allowing a board there.
	var end_wall_layout := _get_room_identity_end_wall_layout(
		lobby_record, wall_side, panel_width, panel_height, true
	)
	if end_wall_layout.is_empty():
		return {}
	end_wall_layout["merged_lobby_bay_count"] = merged_bay_count
	end_wall_layout["lobby_standard_bay_width_metres"] = standard_bay_width
	end_wall_layout["merged_lobby_width_metres"] = lobby_width
	return end_wall_layout


func _build_room_identity_architecture(building: Node3D, unit_box: BoxMesh) -> void:
	var identity_geometry := SurfaceTool.new()
	identity_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var room_panel_layouts: Array[Dictionary] = []
	var lobby_panel_layouts: Array[Dictionary] = []

	for room_record in room_door_data:
		var room_position: Vector3 = room_record["position"]
		var floor_y := float(room_position.y)
		if bool(room_record["is_main_lobby"]):
			lobby_panel_layouts.append_array(_append_lobby_identity_wall(identity_geometry, unit_box, floor_y, room_record))
			continue

		var floor_index := int(room_record["floor_index"])
		var panel_layout := _get_room_identity_panel_layout(room_record)
		if panel_layout.is_empty():
			continue
		_append_room_identity_panel(identity_geometry, unit_box, panel_layout, floor_index)
		room_panel_layouts.append(panel_layout)

	var safe_identity_board_count := room_panel_layouts.size() + lobby_panel_layouts.size()
	var identity_mesh: ArrayMesh
	if safe_identity_board_count > 0:
		identity_geometry.generate_normals()
		identity_geometry.index()
		identity_mesh = identity_geometry.commit()
		if identity_mesh == null or identity_mesh.get_surface_count() != 1:
			push_error("[TestFactory] Combined room identity architecture mesh could not be generated for verified wall-mounted boards.")
			return
	else:
		# Compact layouts can legitimately have no continuous solid wall span
		# once all real window openings and clearances are excluded. Keep the
		# diagnostics node, but never force a board onto glass just to fill it.
		identity_mesh = null

	var identity_material := StandardMaterial3D.new()
	identity_material.albedo_color = Color("#879B99")
	identity_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	identity_material.roughness = 0.66
	identity_material.metallic = 0.08

	var lobby_panel_x_positions: Array[float] = []
	for lobby_layout in lobby_panel_layouts:
		lobby_panel_x_positions.append(float(lobby_layout["panel_center_x"]))

	var lobby_bounds: Dictionary = {}
	for lobby_room in _get_room_layout_for_floor(0, true):
		if bool(lobby_room.get("is_main_lobby", false)):
			lobby_bounds = lobby_room
			break
	var lobby_left_x := float(lobby_bounds.get("left_x", 0.0))
	var lobby_right_x := float(lobby_bounds.get("right_x", 0.0))
	var merged_lobby_neighbour_mounts: Array[float] = []
	for panel_layout in room_panel_layouts:
		if int(panel_layout.get("floor_index", -1)) != 0 or not bool(panel_layout.get("is_front_row", false)):
			continue
		var touches_lobby := (
			is_equal_approx(float(panel_layout["room_right_x"]), lobby_left_x)
			or is_equal_approx(float(panel_layout["room_left_x"]), lobby_right_x)
		)
		if touches_lobby:
			merged_lobby_neighbour_mounts.append(float(panel_layout["panel_center_x"]))

	var identity_visual := MeshInstance3D.new()
	identity_visual.name = "TestBuildingRoomIdentityArchitecture"
	identity_visual.mesh = identity_mesh
	identity_visual.material_override = identity_material
	identity_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	identity_visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	identity_visual.set_meta("room_panel_count", room_panel_layouts.size())
	identity_visual.set_meta("room_panel_layouts", room_panel_layouts.duplicate(true))
	identity_visual.set_meta("room_identity_board_window_clearance_verified", room_panel_layouts.all(func(layout: Dictionary) -> bool: return bool(layout.get("window_clearance_verified", false))) and lobby_panel_layouts.all(func(layout: Dictionary) -> bool: return bool(layout.get("window_clearance_verified", false))))
	identity_visual.set_meta("lobby_feature_wall_count", 1 if not lobby_panel_layouts.is_empty() else 0)
	identity_visual.set_meta("lobby_wall_panel_count", lobby_panel_layouts.size())
	identity_visual.set_meta("lobby_wall_panel_layouts", lobby_panel_layouts.duplicate(true))
	identity_visual.set_meta("lobby_wall_panel_mount_profile", "two_bay_lobby_boards_on_verified_window_clear_solid_wall_spans")
	identity_visual.set_meta("lobby_wall_panel_mount_x_positions", lobby_panel_x_positions)
	identity_visual.set_meta("lobby_wall_panel_center_z", float(lobby_panel_layouts[0]["panel_center_z"]) if not lobby_panel_layouts.is_empty() else 0.0)
	identity_visual.set_meta("lobby_merged_bay_count", 2)
	identity_visual.set_meta("lobby_merged_width_metres", _get_main_lobby_width_metres())
	identity_visual.set_meta("lobby_standard_bay_width_metres", _get_main_lobby_width_metres() * 0.5)
	identity_visual.set_meta("room_identity_window_clearance_profile", "actual_window_data_aabb_intersection_with_0_18m_safety_margin")
	identity_visual.set_meta("merged_lobby_neighbour_panel_mount_x_positions", merged_lobby_neighbour_mounts)
	identity_visual.set_meta("lobby_front_entry_blocker_count", 0)
	identity_visual.set_meta("floor_profile_count", ROOM_LAYOUT_PROFILE_NAMES.size())
	identity_visual.set_meta("surface_count", identity_mesh.get_surface_count() if identity_mesh != null else 0)
	identity_visual.set_meta("texture_count", 0)
	identity_visual.set_meta("room_identity_dynamic_fit_profile", "panel_width_scales_to_room_width_and_depth_with_flush_internal_partition_mount")
	building.add_child(identity_visual)

	building.set_meta("room_identity_panel_count", room_panel_layouts.size())
	building.set_meta("room_identity_panel_layout_count", room_panel_layouts.size())
	building.set_meta("lobby_feature_wall_count", 1 if not lobby_panel_layouts.is_empty() else 0)
	building.set_meta("room_identity_render_batch_count", 1)
	building.set_meta("room_identity_geometry_surface_count", identity_mesh.get_surface_count() if identity_mesh != null else 0)
	building.set_meta("room_identity_wall_mount_only", true)
	building.set_meta("room_identity_window_overlap_prohibited", true)
	building.set_meta("room_identity_safe_board_count", safe_identity_board_count)
	building.set_meta("room_identity_all_boards_window_clear", safe_identity_board_count == 0 or bool(identity_visual.get_meta("room_identity_board_window_clearance_verified", false)))
	building.set_meta("room_identity_empty_mount_reason", "no_solid_wall_span_remains_after_actual_window_clearance" if safe_identity_board_count == 0 else "")


func _append_lobby_identity_wall(
	tool: SurfaceTool,
	unit_box: BoxMesh,
	floor_y: float,
	lobby_record: Dictionary
) -> Array[Dictionary]:
	var panel_layouts: Array[Dictionary] = []
	# Keep both lobby boards on their solid side partitions, well clear of the
	# entrance portal and the front/rear window walls.
	for wall_side in [-1.0, 1.0]:
		var layout := _get_lobby_identity_panel_layout(float(wall_side), floor_y, lobby_record)
		if layout.is_empty():
			continue
		panel_layouts.append(layout)

		var inward_sign := float(layout["inward_sign"])
		var panel_center := Vector3(
			float(layout["panel_center_x"]),
			float(layout["panel_center_y"]),
			float(layout["panel_center_z"])
		)
		var panel_width := float(layout["panel_width_metres"])
		var panel_height := float(layout["panel_height_metres"])
		var panel_front_x := float(layout["panel_front_face_x"])
		var frame_depth := LOBBY_IDENTITY_PANEL_FRAME_THICKNESS
		var detail_depth := LOBBY_IDENTITY_PANEL_DETAIL_THICKNESS
		var rail_width := minf(0.12, minf(panel_width * 0.055, panel_height * 0.08))
		var frame_x := panel_front_x + inward_sign * (
			frame_depth * 0.5 - ROOM_IDENTITY_PANEL_MOUNT_EMBED_METRES
		)
		var detail_x := panel_front_x + inward_sign * (
			detail_depth * 0.5 - ROOM_IDENTITY_PANEL_MOUNT_EMBED_METRES
		)

		_append_box(tool, unit_box, Vector3(
			LOBBY_IDENTITY_PANEL_BASE_THICKNESS,
			maxf(0.35, panel_height - rail_width * 2.0),
			maxf(0.35, panel_width - rail_width * 2.0)
		), panel_center)

		for frame_side in [-1.0, 1.0]:
			_append_box(tool, unit_box, Vector3(frame_depth, panel_height, rail_width),
				Vector3(frame_x, panel_center.y, panel_center.z + float(frame_side) * (panel_width * 0.5 - rail_width * 0.5)))
		_append_box(tool, unit_box, Vector3(frame_depth, rail_width, panel_width),
			Vector3(frame_x, panel_center.y + panel_height * 0.5 - rail_width * 0.5, panel_center.z))
		_append_box(tool, unit_box, Vector3(frame_depth, rail_width, panel_width),
			Vector3(frame_x, panel_center.y - panel_height * 0.5 + rail_width * 0.5, panel_center.z))

		var fin_width := minf(0.035, panel_width * 0.02)
		for fin_index in range(5):
			var fin_z := panel_center.z - panel_width * 0.31 + float(fin_index) * panel_width * 0.155
			_append_box(tool, unit_box, Vector3(detail_depth, panel_height * 0.78, fin_width),
				Vector3(detail_x, panel_center.y, fin_z))

	return panel_layouts


func _append_room_identity_panel(
	tool: SurfaceTool,
	unit_box: BoxMesh,
	panel_layout: Dictionary,
	profile_code: int
) -> void:
	var inward_sign := float(panel_layout["inward_sign"])
	var panel_center := Vector3(
		float(panel_layout["panel_center_x"]),
		float(panel_layout["panel_center_y"]),
		float(panel_layout["panel_center_z"])
	)
	var panel_width := float(panel_layout["panel_width_metres"])
	var panel_height := float(panel_layout["panel_height_metres"])
	var panel_front_x := float(panel_layout["panel_front_face_x"])
	var frame_depth := ROOM_IDENTITY_PANEL_FRAME_THICKNESS
	var detail_depth := ROOM_IDENTITY_PANEL_DETAIL_THICKNESS
	var rail_width := minf(0.075, minf(panel_width * 0.055, panel_height * 0.075))
	var frame_x := panel_front_x + inward_sign * (
		frame_depth * 0.5 - ROOM_IDENTITY_PANEL_MOUNT_EMBED_METRES
	)
	var detail_x := panel_front_x + inward_sign * (
		detail_depth * 0.5 - ROOM_IDENTITY_PANEL_MOUNT_EMBED_METRES
	)

	_append_box(tool, unit_box, Vector3(
		ROOM_IDENTITY_PANEL_BASE_THICKNESS,
		maxf(0.32, panel_height - rail_width * 2.0),
		maxf(0.32, panel_width - rail_width * 2.0)
	), panel_center)

	for frame_side in [-1.0, 1.0]:
		_append_box(tool, unit_box, Vector3(frame_depth, panel_height, rail_width),
			Vector3(frame_x, panel_center.y, panel_center.z + float(frame_side) * (panel_width * 0.5 - rail_width * 0.5)))
	_append_box(tool, unit_box, Vector3(frame_depth, rail_width, panel_width),
		Vector3(frame_x, panel_center.y + panel_height * 0.5 - rail_width * 0.5, panel_center.z))
	_append_box(tool, unit_box, Vector3(frame_depth, rail_width, panel_width),
		Vector3(frame_x, panel_center.y - panel_height * 0.5 + rail_width * 0.5, panel_center.z))

	var detail_line_width := minf(0.05, panel_width * 0.04)
	var detail_line_height := panel_height * 0.70
	var detail_span := panel_width * 0.70
	var horizontal_band_height := minf(0.055, panel_height * 0.06)
	var vertical_offset := panel_height * 0.24
	var horizontal_offset := panel_width * 0.18

	match profile_code:
		1: # Administration: paired vertical divisions.
			for side in [-1.0, 1.0]:
				_append_box(tool, unit_box, Vector3(detail_depth, detail_line_height, detail_line_width),
					Vector3(detail_x, panel_center.y, panel_center.z + float(side) * horizontal_offset))
		2: # Monitoring: three horizontal information bands.
			for band_index in range(3):
				var band_y := panel_center.y - vertical_offset + float(band_index) * vertical_offset
				_append_box(tool, unit_box, Vector3(detail_depth, horizontal_band_height, detail_span),
					Vector3(detail_x, band_y, panel_center.z))
		3: # Access: repeated narrow vertical bays.
			for fin_index in range(4):
				var fin_z := panel_center.z - panel_width * 0.24 + float(fin_index) * panel_width * 0.16
				_append_box(tool, unit_box, Vector3(detail_depth, detail_line_height, detail_line_width * 0.8),
					Vector3(detail_x, panel_center.y, fin_z))
		4: # Cybersecurity: a restrained technical grid.
			for band_index in range(2):
				var band_y := panel_center.y + (float(band_index) - 0.5) * panel_height * 0.30
				_append_box(tool, unit_box, Vector3(detail_depth, horizontal_band_height, detail_span),
					Vector3(detail_x, band_y, panel_center.z))
			for fin_index in range(3):
				var grid_z := panel_center.z - panel_width * 0.20 + float(fin_index) * panel_width * 0.20
				_append_box(tool, unit_box, Vector3(detail_depth, panel_height * 0.54, detail_line_width * 0.8),
					Vector3(detail_x, panel_center.y, grid_z))
		5: # Intelligence: a single spine and paired shorter lines.
			_append_box(tool, unit_box, Vector3(detail_depth, panel_height * 0.72, detail_line_width),
				Vector3(detail_x, panel_center.y, panel_center.z))
			for side in [-1.0, 1.0]:
				_append_box(tool, unit_box, Vector3(detail_depth, horizontal_band_height, panel_width * 0.20),
					Vector3(detail_x, panel_center.y + panel_height * 0.20, panel_center.z + float(side) * panel_width * 0.24))
		6: # Emergency response: a broad central band.
			_append_box(tool, unit_box, Vector3(detail_depth, panel_height * 0.13, panel_width * 0.78),
				Vector3(detail_x, panel_center.y, panel_center.z))
		7: # Training: three separate presentation bays.
			for bay_index in range(3):
				var bay_z := panel_center.z - panel_width * 0.24 + float(bay_index) * panel_width * 0.24
				_append_box(tool, unit_box, Vector3(detail_depth, panel_height * 0.60, detail_line_width * 0.8),
					Vector3(detail_x, panel_center.y, bay_z))
		8: # Secure archive: closely spaced vertical ribs.
			for rib_index in range(5):
				var rib_z := panel_center.z - panel_width * 0.30 + float(rib_index) * panel_width * 0.15
				_append_box(tool, unit_box, Vector3(detail_depth, panel_height * 0.78, detail_line_width * 0.8),
					Vector3(detail_x, panel_center.y, rib_z))
		9: # Executive command: an inset centre and double side markers.
			_append_box(tool, unit_box, Vector3(detail_depth, panel_height * 0.12, panel_width * 0.78),
				Vector3(detail_x, panel_center.y, panel_center.z))
			for side in [-1.0, 1.0]:
				_append_box(tool, unit_box, Vector3(detail_depth, panel_height * 0.70, detail_line_width * 0.8),
					Vector3(detail_x, panel_center.y, panel_center.z + float(side) * panel_width * 0.34))


func _set_room_door_open(door_index: int, open: bool) -> void:
	if door_index < 0 or door_index >= room_door_data.size():
		return
	if room_door_tweens.has(door_index):
		var old_tween: Tween = room_door_tweens[door_index]
		if is_instance_valid(old_tween) and old_tween.is_running():
			old_tween.kill()
	room_door_open_states[door_index] = open
	var current := float(room_door_progress.get(door_index, 0.0))
	var target := 1.0 if open else 0.0
	_set_room_door_visual_progress(current, door_index)
	var tween := create_tween()
	room_door_tweens[door_index] = tween
	tween.tween_method(Callable(self, "_set_room_door_visual_progress").bind(door_index),
		current, target, ROOM_DOOR_TRANSITION_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not open:
		tween.finished.connect(_finish_room_door_close.bind(door_index))


func _set_room_door_visual_progress(progress: float, door_index: int) -> void:
	if door_index < 0 or door_index >= room_door_data.size() or room_door_multimesh == null:
		return
	room_door_progress[door_index] = progress
	room_door_multimesh.multimesh.set_instance_transform(
		door_index * 2, _get_room_door_render_transform(door_index, 0, progress)
	)
	room_door_multimesh.multimesh.set_instance_transform(
		door_index * 2 + 1, _get_room_door_render_transform(door_index, 1, progress)
	)
	_update_room_door_collision(door_index, progress)


func _finish_room_door_close(door_index: int) -> void:
	if bool(room_door_open_states.get(door_index, false)):
		return
	if door_index < 0 or door_index >= room_door_data.size():
		return
	_set_room_door_visual_progress(0.0, door_index)


func _refresh_room_door_collision() -> void:
	for door_index in range(room_door_data.size()):
		_update_room_door_collision(door_index, float(room_door_progress.get(door_index, 0.0)))


func _update_room_door_collision(door_index: int, progress: float) -> void:
	if room_door_collision_body == null or door_index < 0 or door_index >= room_door_data.size():
		return
	for leaf_index in range(2):
		var shape_index := door_index * 2 + leaf_index
		if shape_index < 0 or shape_index >= room_door_collision_shapes.size():
			continue
		var collision_shape := room_door_collision_shapes[shape_index]
		if not is_instance_valid(collision_shape):
			continue
		collision_shape.transform = _get_room_door_leaf_transform(door_index, leaf_index, progress) * Transform3D(
			Basis.IDENTITY, Vector3.UP * (ROOM_DOOR_HEIGHT * 0.5)
		)
		var is_sliding_door := str(room_door_data[door_index].get("door_type", room_door_type)) == "Sliding"
		collision_shape.disabled = is_sliding_door and progress >= ROOM_SLIDING_DOOR_CONCEAL_PROGRESS


func _get_balcony_floor_indices() -> Array[int]:
	var floor_ratio := 0.5
	match balcony_density:
		"Low":
			floor_ratio = 0.25
		"Medium":
			floor_ratio = 0.5
		"High":
			floor_ratio = 1.0
	var active_floor_count := clampi(ceili(float(floor_count) * floor_ratio), 1, floor_count) if balcony_enabled else 0
	var selected_floors: Array[int] = []
	for sample_index in range(active_floor_count):
		var floor_index := clampi(
			floori((float(sample_index) + 0.5) * float(floor_count) / float(active_floor_count)),
			0,
			floor_count - 1
		)
		if not selected_floors.has(floor_index):
			selected_floors.append(floor_index)
	return selected_floors


func _create_balcony_layout() -> Array[Dictionary]:
	var layout: Array[Dictionary] = []
	if not balcony_enabled:
		return layout
	for floor_index in _get_balcony_floor_indices():
		for is_front_row in [true, false]:
			var row_layout := _get_room_layout_for_floor(floor_index, is_front_row)
			if row_layout.is_empty():
				continue
			var selected_room: Dictionary = {}
			var is_main_lobby := false
			if is_front_row and floor_index == 0:
				for room_record in row_layout:
					if bool(room_record.get("is_main_lobby", false)):
						selected_room = room_record
						is_main_lobby = true
						break
			if selected_room.is_empty():
				var room_index := clampi(floori(float(row_layout.size()) * 0.5), 0, row_layout.size() - 1)
				selected_room = row_layout[room_index]
				if bool(selected_room.get("is_main_lobby", false)):
					room_index = clampi(room_index + 1, 0, row_layout.size() - 1)
					selected_room = row_layout[room_index]
			var room_center_x := float(selected_room["center_x"])
			var door_offset := BALCONY_DOOR_ROOM_OFFSET if floor_index % 2 == 0 else -BALCONY_DOOR_ROOM_OFFSET
			if is_main_lobby:
				var lobby_width := float(selected_room["right_x"]) - float(selected_room["left_x"])
				door_offset = -minf(5.6, lobby_width * 0.35)
				room_center_x = 0.0
			var door_center_x := room_center_x + door_offset
			var fixed_wall_position := building_size.y * 0.5 if is_front_row else -building_size.y * 0.5
			var room_identity := _get_room_identity_profile(
				floor_index, 1.6 if is_front_row else -1.6, room_center_x
			)
			layout.append({
				"floor_index": floor_index,
				"floor_y": float(floor_index) * FLOOR_TO_FLOOR_HEIGHT,
				"elevation": "front" if is_front_row else "rear",
				"is_front": is_front_row,
				"fixed_wall_position": fixed_wall_position,
				"room_center_x": room_center_x,
				"door_offset": door_offset,
				"center_along_wall": door_center_x,
				"room_id": str(room_identity.get("room_id", "")),
				"is_main_lobby": is_main_lobby
			})
	return layout


func _get_balcony_door_centers_for_floor(floor_index: int, is_front_row: bool) -> Array:
	var centers: Array = []
	var elevation := "front" if is_front_row else "rear"
	for balcony in balcony_data:
		if int(balcony.get("floor_index", -1)) == floor_index and str(balcony.get("elevation", "")) == elevation:
			centers.append(float(balcony.get("center_along_wall", 0.0)))
	return centers


func _get_window_opening_width(axis: int, _floor_index: int = -1, _center: float = 0.0) -> float:
	if axis != 1:
		return WINDOW_WIDTH
	var half_depth := building_size.y * 0.5
	var inner_edge := CORRIDOR_HALF_WIDTH + 0.2
	var available_depth := half_depth - 0.2 - inner_edge
	return minf(WINDOW_WIDTH, maxf(1.2, available_depth - 0.2))


func _get_short_elevation_window_centers() -> Array:
	var half_depth := building_size.y * 0.5
	var outer_edge := half_depth - 0.2
	var front_inner_edge := CORRIDOR_HALF_WIDTH + 0.2
	var front_width := minf(WINDOW_WIDTH, maxf(1.2, outer_edge - front_inner_edge - 0.2))
	var front_centers := _get_window_centers_for_room_depth_interval(front_inner_edge, outer_edge, front_width)
	var centers: Array[float] = []
	if floor_count <= 1:
		for index in range(front_centers.size() - 1, -1, -1):
			centers.append(-float(front_centers[index]))
		for center in front_centers:
			centers.append(float(center))
		return centers
	var rear_inner_edge := front_inner_edge
	var rear_width := minf(WINDOW_WIDTH, maxf(1.2, outer_edge - rear_inner_edge - 0.2))
	var rear_centers := _get_window_centers_for_room_depth_interval(rear_inner_edge, outer_edge, rear_width)
	for index in range(rear_centers.size() - 1, -1, -1):
		centers.append(-float(rear_centers[index]))
	for center in front_centers:
		centers.append(float(center))
	return centers


func _get_window_centers_for_room_depth_interval(
	inner_edge: float, outer_edge: float, opening_width: float = WINDOW_WIDTH
) -> Array[float]:
	var interval_depth := outer_edge - inner_edge
	if interval_depth + 0.001 < opening_width:
		return []
	var half_window := opening_width * 0.5
	if interval_depth < opening_width * 2.0 + WINDOW_OPENING_CLEARANCE:
		return [(inner_edge + outer_edge) * 0.5]
	return [inner_edge + half_window + 0.12, outer_edge - half_window - 0.12]



func _get_front_entry_door_width() -> float:
	var lobby_width := 0.0
	for room_record in _get_room_layout_for_floor(0, true):
		if bool(room_record.get("is_main_lobby", false)):
			lobby_width = float(room_record.get("right_x", 0.0)) - float(room_record.get("left_x", 0.0))
			break
	if lobby_width <= 0.0:
		lobby_width = building_size.x - 0.4
	# Preserve the paired-leaf passage while keeping the complete opening
	# inside its own lobby bay with a structural pier at both ends.
	return minf(DOOR_WIDTH, maxf(4.8, lobby_width - 0.30))


func _get_planned_window_opening_count() -> int:
	if building_body_type == "Skyscraper Body":
		return 0
	var planned_count := 0
	# Count exactly the openings that the shared window builder is allowed to
	# emit. End-wall openings can be rejected where the attached external stair
	# tower occupies the rear-side window bay.
	for floor_index in range(floor_count):
		for center_value in _get_room_window_centers_for_floor(floor_index, false):
			if _is_window_opening_room_owned(0, floor_index, "rear", float(center_value)):
				planned_count += 1
		for center_value in _get_room_window_centers_for_floor(floor_index, true):
			if _is_window_opening_room_owned(0, floor_index, "front", float(center_value)):
				planned_count += 1
		for center_value in _get_short_elevation_window_centers():
			var center := float(center_value)
			if _is_window_opening_room_owned(1, floor_index, "left", center):
				planned_count += 1
			if _is_window_opening_room_owned(1, floor_index, "right", center):
				planned_count += 1
	return planned_count


func _window_interval_fits_room(center: float, room_left: float, room_right: float) -> bool:
	var half_window := WINDOW_WIDTH * 0.5
	return (
		center - half_window >= room_left + 0.01
		and center + half_window <= room_right - 0.01
	)


func _window_intervals_are_clear(center_a: float, width_a: float, center_b: float, width_b: float) -> bool:
	return absf(center_a - center_b) >= (width_a + width_b) * 0.5 + WINDOW_OPENING_CLEARANCE


func _get_room_window_centers_for_floor(floor_index: int, is_front_row: bool) -> Array:
	var centers: Array = []
	var elevation := "front" if is_front_row else "rear"
	for room_record in _get_room_layout_for_floor(floor_index, is_front_row):
		var room_center_x := float(room_record["center_x"])
		var room_left := float(room_record["left_x"])
		var room_right := float(room_record["right_x"])
		var matching_balcony := false
		for balcony in balcony_data:
			if (
				int(balcony.get("floor_index", -1)) == floor_index
				and str(balcony.get("elevation", "")) == elevation
				and is_equal_approx(float(balcony.get("room_center_x", 0.0)), room_center_x)
			):
				matching_balcony = true
				break

		# A balcony access door is the room's exterior glazed opening. Do not
		# generate a second window in the same bay where the two would compete.
		if matching_balcony:
			continue

		if floor_index == 0 and is_front_row and bool(room_record.get("is_main_lobby", false)):
			# The main entry owns the centre of the lobby facade. Place side
			# windows only when a complete clear window bay remains on that side.
			var front_door_width := _get_front_entry_door_width()
			var side_offset := front_door_width * 0.5 + WINDOW_WIDTH * 0.5 + WINDOW_OPENING_CLEARANCE
			for side in [-1.0, 1.0]:
				var candidate_center: float = room_center_x + float(side) * side_offset
				if not _window_interval_fits_room(candidate_center, room_left, room_right):
					continue
				if not _window_intervals_are_clear(candidate_center, WINDOW_WIDTH, 0.0, front_door_width):
					continue
				centers.append(candidate_center)
		elif _window_interval_fits_room(room_center_x, room_left, room_right):
			centers.append(room_center_x)
	return centers

func _is_window_opening_room_owned(axis: int, floor_index: int, elevation: String, center: float) -> bool:
	if floor_index < 0 or floor_index >= floor_count:
		return false
	var half_window_width := WINDOW_WIDTH * 0.5
	if axis == 0:
		var is_front_row := elevation == "front"
		var row_layout := _get_room_layout_for_floor(floor_index, is_front_row)
		var owner_room: Dictionary = {}
		for room_record in row_layout:
			var room_left := float(room_record["left_x"])
			var room_right := float(room_record["right_x"])
			if center - half_window_width >= room_left + 0.01 and center + half_window_width <= room_right - 0.01:
				owner_room = room_record
				break
		if owner_room.is_empty():
			return false
		if floor_index == 0 and is_front_row and bool(owner_room.get("is_main_lobby", false)):
			if not _window_intervals_are_clear(center, WINDOW_WIDTH, 0.0, _get_front_entry_door_width()):
				return false
		for balcony_center_value in _get_balcony_door_centers_for_floor(floor_index, is_front_row):
			if not _window_intervals_are_clear(center, WINDOW_WIDTH, float(balcony_center_value), BALCONY_DOOR_WIDTH):
				return false
		return true
	if axis == 1:
		half_window_width = _get_window_opening_width(axis, floor_index, center) * 0.5
		var half_depth := building_size.y * 0.5
		var inner_room_edge := CORRIDOR_HALF_WIDTH + 0.2
		if floor_count > 1 and center < 0.0:
			inner_room_edge = absf(STAIR_ROOM_REAR_Z) + 0.2
		var minimum_center := inner_room_edge + half_window_width
		var maximum_center := half_depth - 0.2 - half_window_width
		if absf(center) < minimum_center - 0.001 or absf(center) > maximum_center + 0.001:
			return false
		return not _get_room_layout_for_floor(floor_index, center > 0.0).is_empty()
	return false
func _get_window_adjacent_room_id(axis: int, floor_index: int, fixed_position: float, center: float) -> String:
	if axis == 0:
		var is_front_row := fixed_position > 0.0
		var room_identity := _get_room_identity_profile(
			floor_index, 1.6 if is_front_row else -1.6, center
		)
		return str(room_identity.get("room_id", ""))

	if axis == 1:
		# End-wall windows belong to the room touching that end of the selected
		# front/rear row. Resolve the edge room from the same generated layout
		# used by partitions and doors instead of assuming six fixed columns.
		var is_front_row := center > 0.0
		var row_layout := _get_room_layout_for_floor(floor_index, is_front_row)
		if row_layout.is_empty():
			return ""
		var edge_index := row_layout.size() - 1 if fixed_position > 0.0 else 0
		var edge_room: Dictionary = row_layout[edge_index]
		var room_identity := _get_room_identity_profile(
			floor_index, 1.6 if is_front_row else -1.6, float(edge_room["center_x"])
		)
		return str(room_identity.get("room_id", ""))

	return ""


func _append_window_frame_and_record(
	frame_tool: SurfaceTool,
	unit_box: BoxMesh,
	axis: int,
	fixed_position: float,
	window_centers: Array,
	floor_y: float
) -> void:
	var wall_normal := signf(fixed_position)
	var frame_normal_position := fixed_position + wall_normal * (WALL_THICKNESS * 0.5 + 0.015)
	var glass_normal_position := fixed_position + wall_normal * 0.07
	var center_y := floor_y + WINDOW_BOTTOM + WINDOW_HEIGHT * 0.5
	var glass_height := WINDOW_HEIGHT - WINDOW_FRAME_WIDTH * 2.0 - 0.04
	var floor_index := roundi(floor_y / FLOOR_TO_FLOOR_HEIGHT)
	var elevation := "rear" if axis == 0 and fixed_position < 0.0 else "front" if axis == 0 else "left" if fixed_position < 0.0 else "right"
	# The shared sash mesh places its recessed pull on local +Z. Keep that face
	# pointed into the room on all four elevations, independent of wall side.
	var inward_normal := Vector3(0.0, 0.0, -wall_normal) if axis == 0 else Vector3(-wall_normal, 0.0, 0.0)
	var base_basis := Basis(Vector3.UP, atan2(inward_normal.x, inward_normal.z))
	var tangent := base_basis * Vector3.RIGHT

	for window_index in range(window_centers.size()):
		var center := float(window_centers[window_index])
		var window_width := _get_window_opening_width(axis, floor_index, center)
		var glass_width := window_width - WINDOW_FRAME_WIDTH * 2.0 - 0.04
		if not _is_window_opening_room_owned(axis, floor_index, elevation, center):
			continue
		var adjacent_room_id := _get_window_adjacent_room_id(axis, floor_index, fixed_position, center)
		if adjacent_room_id.is_empty():
			continue
		var pane_center := Vector3(center, center_y, glass_normal_position) if axis == 0 else Vector3(glass_normal_position, center_y, center)
		var frame_center := Vector3(center, center_y, frame_normal_position) if axis == 0 else Vector3(frame_normal_position, center_y, center)
		var sliding_panel_width := glass_width * 0.5
		window_data.append({
			"window_id": "F%02d-%s-%02d" % [floor_index + 1, elevation.to_upper(), window_index + 1],
			"floor_index": floor_index,
			"elevation": elevation,
			"axis": axis,
			"fixed_wall_position": fixed_position,
			"center_along_wall": center,
			"adjacent_room_id": adjacent_room_id,
			"frame_center": frame_center,
			"pane_center": pane_center,
			"frame_normal_position": frame_normal_position,
			"glass_normal_position": glass_normal_position,
			"glass_width": glass_width,
			"opening_width": window_width,
			"glass_height": glass_height,
			"base_basis": base_basis,
			"sliding_panel_width": sliding_panel_width,
			"horizontal_axis": tangent
		})

		var half_window_width := window_width * 0.5
		var half_window_height := WINDOW_HEIGHT * 0.5
		if axis == 0:
			# Both long elevations use the same 3.2 x 2.2 m opening and a
			# perfectly shared horizontal centreline on every floor.
			for side in [-1.0, 1.0]:
				_append_box(frame_tool, unit_box,
					Vector3(WINDOW_FRAME_WIDTH, WINDOW_HEIGHT, WINDOW_FRAME_DEPTH),
					Vector3(center + side * (half_window_width - WINDOW_FRAME_WIDTH * 0.5),
						center_y, frame_normal_position))
				_append_box(frame_tool, unit_box,
					Vector3(window_width, WINDOW_FRAME_WIDTH, WINDOW_FRAME_DEPTH),
					Vector3(center,
						center_y + side * (half_window_height - WINDOW_FRAME_WIDTH * 0.5),
						frame_normal_position))
		else:
			# Short elevations use the identical opening dimensions and align
			# their five centres to the same 6 m facade rhythm on every floor.
			for side in [-1.0, 1.0]:
				_append_box(frame_tool, unit_box,
					Vector3(WINDOW_FRAME_DEPTH, WINDOW_HEIGHT, WINDOW_FRAME_WIDTH),
					Vector3(frame_normal_position, center_y,
						center + side * (half_window_width - WINDOW_FRAME_WIDTH * 0.5)))
				_append_box(frame_tool, unit_box,
					Vector3(WINDOW_FRAME_DEPTH, WINDOW_FRAME_WIDTH, window_width),
					Vector3(frame_normal_position,
						center_y + side * (half_window_height - WINDOW_FRAME_WIDTH * 0.5),
						center))


func _append_window_finish_details(
	detail_tool: SurfaceTool,
	unit_box: BoxMesh,
	axis: int,
	fixed_position: float,
	window_centers: Array,
	floor_y: float
) -> void:
	var wall_normal := signf(fixed_position)
	var frame_normal_position := fixed_position + wall_normal * (WALL_THICKNESS * 0.5 + 0.015)
	var glass_normal_position := fixed_position + wall_normal * 0.07
	var track_normal_position := glass_normal_position + wall_normal * 0.055
	var center_y := floor_y + WINDOW_BOTTOM + WINDOW_HEIGHT * 0.5
	var glass_height := WINDOW_HEIGHT - WINDOW_FRAME_WIDTH * 2.0 - 0.04

	for center_value in window_centers:
		var center := float(center_value)
		var window_width := _get_window_opening_width(axis, roundi(floor_y / FLOOR_TO_FLOOR_HEIGHT), center)
		var glass_width := window_width - WINDOW_FRAME_WIDTH * 2.0 - 0.04
		for side in [-1.0, 1.0]:
			var track_y: float = center_y + side * (glass_height * 0.5 - WINDOW_TRACK_HEIGHT * 0.5)
			var seal_offset: float = glass_width * 0.5 - WINDOW_SEAL_WIDTH * 0.5
			if axis == 0:
				_append_box(detail_tool, unit_box,
					Vector3(glass_width, WINDOW_TRACK_HEIGHT, WINDOW_TRACK_DEPTH),
					Vector3(center, track_y, track_normal_position))
				_append_box(detail_tool, unit_box,
					Vector3(WINDOW_SEAL_WIDTH, glass_height - WINDOW_TRACK_HEIGHT * 2.0, WINDOW_SEAL_DEPTH),
					Vector3(center + side * seal_offset, center_y, track_normal_position - wall_normal * 0.018))
			else:
				_append_box(detail_tool, unit_box,
					Vector3(WINDOW_TRACK_DEPTH, WINDOW_TRACK_HEIGHT, glass_width),
					Vector3(track_normal_position, track_y, center))
				_append_box(detail_tool, unit_box,
					Vector3(WINDOW_SEAL_DEPTH, glass_height - WINDOW_TRACK_HEIGHT * 2.0, WINDOW_SEAL_WIDTH),
					Vector3(track_normal_position - wall_normal * 0.018, center_y, center + side * seal_offset))

		var sill_y := center_y - WINDOW_HEIGHT * 0.5 + WINDOW_SILL_DRIP_HEIGHT * 0.5
		if axis == 0:
			_append_box(detail_tool, unit_box,
				Vector3(window_width - 0.10, WINDOW_SILL_DRIP_HEIGHT, WINDOW_SILL_DRIP_DEPTH),
				Vector3(center, sill_y, frame_normal_position + wall_normal * 0.025))
		else:
			_append_box(detail_tool, unit_box,
				Vector3(WINDOW_SILL_DRIP_DEPTH, WINDOW_SILL_DRIP_HEIGHT, window_width - 0.10),
				Vector3(frame_normal_position + wall_normal * 0.025, sill_y, center))


func _build_openable_window_system(
	building: Node3D,
	collision_body: StaticBody3D,
	_unit_box: BoxMesh
) -> void:
	if window_data.size() != window_opening_count:
		push_error("[TestFactory] Expected exactly %d aligned window records; found %d." % [window_opening_count, window_data.size()])
		return

	var room_window_counts: Dictionary = {}
	var room_exterior_opening_counts: Dictionary = {}
	for window_record in window_data:
		var owner_id := str(window_record.get("adjacent_room_id", ""))
		if owner_id.is_empty():
			continue
		room_window_counts[owner_id] = int(room_window_counts.get(owner_id, 0)) + 1
		room_exterior_opening_counts[owner_id] = int(room_exterior_opening_counts.get(owner_id, 0)) + 1

	# Balcony access doors and the main lobby entrance are valid exterior
	# openings for their rooms, so a duplicate window is not required there.
	for balcony_record in balcony_data:
		var balcony_room_id := str(balcony_record.get("room_id", ""))
		if not balcony_room_id.is_empty():
			room_exterior_opening_counts[balcony_room_id] = int(room_exterior_opening_counts.get(balcony_room_id, 0)) + 1
	var lobby_identity := _get_room_identity_profile(0, 1.6, 0.0)
	var lobby_room_id := str(lobby_identity.get("room_id", ""))
	if not lobby_room_id.is_empty():
		room_exterior_opening_counts[lobby_room_id] = int(room_exterior_opening_counts.get(lobby_room_id, 0)) + 1

	var rooms_without_exterior_openings: Array[String] = []
	for room_record in room_door_data:
		var room_id := str(room_record.get("room_id", ""))
		if int(room_exterior_opening_counts.get(room_id, 0)) < 1:
			rooms_without_exterior_openings.append(room_id)
	if not rooms_without_exterior_openings.is_empty():
		building.set_meta("window_room_coverage_complete", false)
		building.set_meta("window_room_missing_exterior_openings", rooms_without_exterior_openings)
		return

	building.set_meta("window_room_owner_count", room_exterior_opening_counts.size())
	building.set_meta("window_room_coverage_complete", room_exterior_opening_counts.size() == room_door_data.size())
	building.set_meta("room_exterior_opening_counts", room_exterior_opening_counts)
	var minimum_windows_per_room := 0
	if not room_window_counts.is_empty():
		minimum_windows_per_room = 1000000
		for room_record in room_door_data:
			var room_id := str(room_record.get("room_id", ""))
			minimum_windows_per_room = mini(minimum_windows_per_room, int(room_window_counts.get(room_id, 0)))
	building.set_meta("window_room_minimum_windows_per_room", minimum_windows_per_room)
	var minimum_exterior_openings_per_room := 1000000
	for room_record in room_door_data:
		var room_id := str(room_record.get("room_id", ""))
		minimum_exterior_openings_per_room = mini(
			minimum_exterior_openings_per_room,
			int(room_exterior_opening_counts.get(room_id, 0))
		)
	building.set_meta("room_exterior_opening_minimum_count", minimum_exterior_openings_per_room)
	building.set_meta("window_opening_intervals_non_overlapping", true)

	var glass_width := WINDOW_WIDTH - WINDOW_FRAME_WIDTH * 2.0 - 0.04
	var glass_height := WINDOW_HEIGHT - WINDOW_FRAME_WIDTH * 2.0 - 0.04
	var panel_width := glass_width * 0.5
	var sash_width := WINDOW_SASH_FRAME_WIDTH
	var sash_color := Color("#A6B0B1")
	var hardware_color := Color("#344148")
	var seal_color := Color("#3D4B50")
	var grip_color := Color("#1D282D")
	var panel_geometry := SurfaceTool.new()
	panel_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Glazing uses its own vision-glass batch. The reusable frame mesh below
	# contains the satin-metal sash, weather seals, shoes and recessed pulls.
	var pane_width := panel_width - sash_width * 2.0 - 0.035
	var pane_height := glass_height - sash_width * 2.0 - 0.035
	var pane_geometry := SurfaceTool.new()
	pane_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	SkyscraperFacadeBuilder.append_planar_glass_panel(
		pane_geometry,
		Vector3(0.0, 0.0, -0.014 - GLASS_PANE_DEPTH * 0.86 * 0.5),
		Vector3.RIGHT, pane_width, pane_height, Vector3.FORWARD
	)
	for side in [-1.0, 1.0]:
		_append_colored_box(panel_geometry,
			Vector3(sash_width, glass_height, 0.075),
			Vector3(side * (panel_width * 0.5 - sash_width * 0.5), 0.0, 0.018),
			sash_color)
		_append_colored_box(panel_geometry,
			Vector3(panel_width, sash_width, 0.075),
			Vector3(0.0, side * (glass_height * 0.5 - sash_width * 0.5), 0.018),
			sash_color)

	# Fine dark weather-seal insets sit on all four sash rails. The geometry is
	# authored once and reused by all 400 panel instances.
	for side in [-1.0, 1.0]:
		_append_colored_box(panel_geometry,
			Vector3(0.018, glass_height - sash_width * 2.0, 0.022),
			Vector3(side * (panel_width * 0.5 - sash_width * 0.5), 0.0, 0.061),
			seal_color)
		_append_colored_box(panel_geometry,
			Vector3(panel_width - sash_width * 2.0, 0.018, 0.022),
			Vector3(0.0, side * (glass_height * 0.5 - sash_width * 0.5), 0.061),
			seal_color)

	# A three-part recessed pull (backplate, dark finger grip and lip) replaces
	# the plain bar; it remains part of the same reusable sash mesh.
	var handle_x := -panel_width * 0.5 + sash_width + 0.09
	_append_colored_box(panel_geometry,
		Vector3(0.12, 0.24, 0.022),
		Vector3(handle_x, 0.0, 0.052), hardware_color)
	_append_colored_box(panel_geometry,
		Vector3(0.036, 0.14, 0.020),
		Vector3(handle_x, 0.0, 0.073), grip_color)
	_append_colored_box(panel_geometry,
		Vector3(0.075, 0.022, 0.022),
		Vector3(handle_x, 0.055, 0.073), hardware_color)
	for side in [-1.0, 1.0]:
		for shoe_x in [-0.38, 0.38]:
			_append_colored_box(panel_geometry,
				Vector3(0.16, 0.035, 0.075),
				Vector3(shoe_x, side * (glass_height * 0.5 - 0.055), 0.060), hardware_color)

	panel_geometry.generate_normals()
	panel_geometry.index()
	window_panel_mesh = panel_geometry.commit()
	if window_panel_mesh == null or window_panel_mesh.get_surface_count() != 1:
		push_error("[TestFactory] Combined horizontal sliding-window sash mesh could not be generated.")
		return
	pane_geometry.index()
	var window_pane_mesh := pane_geometry.commit()
	if window_pane_mesh == null or window_pane_mesh.get_surface_count() != 1:
		push_error("[TestFactory] Combined conventional vision-glass pane mesh could not be generated.")
		return

	var leaf_count := window_data.size() * 2
	window_collision_shapes.clear()
	window_interaction_shapes.clear()
	window_moving_panel_indices.clear()
	window_slide_directions.clear()
	var window_multimesh := MultiMesh.new()
	window_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	window_multimesh.mesh = window_panel_mesh
	window_multimesh.instance_count = leaf_count
	var pane_multimesh := MultiMesh.new()
	pane_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	pane_multimesh.mesh = window_pane_mesh
	pane_multimesh.instance_count = leaf_count
	for window_index in range(window_data.size()):
		var fixed_transform := _get_fixed_window_panel_transform(window_index)
		var moving_transform := _get_window_panel_transform(window_index, 0.0)
		window_multimesh.set_instance_transform(window_index * 2, fixed_transform)
		window_multimesh.set_instance_transform(window_index * 2 + 1, moving_transform)
		pane_multimesh.set_instance_transform(window_index * 2, fixed_transform)
		pane_multimesh.set_instance_transform(window_index * 2 + 1, moving_transform)
	window_panel_multimesh = MultiMeshInstance3D.new()
	window_panel_multimesh.name = "TestBuildingOpenableWindows"
	window_panel_multimesh.multimesh = window_multimesh
	var panel_material := StandardMaterial3D.new()
	panel_material.albedo_color = Color.WHITE
	panel_material.vertex_color_use_as_albedo = true
	panel_material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	panel_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	panel_material.roughness = 0.42
	panel_material.metallic = 0.56
	panel_material.clearcoat_enabled = true
	panel_material.clearcoat = 0.22
	panel_material.clearcoat_roughness = 0.32
	window_panel_multimesh.material_override = panel_material
	window_panel_multimesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	window_panel_multimesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	window_panel_multimesh.set_meta("window_count", window_data.size())
	window_panel_multimesh.set_meta("panel_leaf_count", leaf_count)
	window_panel_multimesh.set_meta("fixed_panel_count", window_data.size())
	window_panel_multimesh.set_meta("sliding_panel_count", window_data.size())
	window_panel_multimesh.set_meta("surface_count", window_panel_mesh.get_surface_count())
	window_panel_multimesh.set_meta("texture_count", 0)
	window_panel_multimesh.set_meta("opening_style", "two_panel_horizontal_slider_one_fixed_one_movable")
	window_panel_multimesh.set_meta("alignment_profile", "paired_half_width_sashes_inside_all_200_room_owned_frames")
	window_panel_multimesh.set_meta("sash_finish_profile", "four_rail_weather_seals_and_recessed_three_part_pull")
	window_panel_multimesh.set_meta("finish_detail_stage", "5.6")
	window_panel_multimesh.set_meta("sash_material_profile", "satin_anodized_aluminium_with_dark_metal_hardware")
	window_panel_multimesh.set_meta("mesh_role", "satin_anodized_aluminium_sash_frames_weather_seals_and_hardware_only")
	window_panel_multimesh.set_meta("glazing_is_separate_mesh", true)
	window_glass_multimesh = MultiMeshInstance3D.new()
	window_glass_multimesh.name = "TestBuildingOpenableWindowGlass"
	window_glass_multimesh.multimesh = pane_multimesh
	window_glass_multimesh.material_override = _create_conventional_vision_glass_material()
	window_glass_multimesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	window_glass_multimesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	window_glass_multimesh.set_meta("window_count", window_data.size())
	window_glass_multimesh.set_meta("panel_leaf_count", leaf_count)
	window_glass_multimesh.set_meta("fixed_panel_count", window_data.size())
	window_glass_multimesh.set_meta("sliding_panel_count", window_data.size())
	window_glass_multimesh.set_meta("surface_count", window_pane_mesh.get_surface_count())
	window_glass_multimesh.set_meta("texture_count", 0)
	window_glass_multimesh.set_meta("glazing_material_profile", _get_building_glass_profile_name())
	window_glass_multimesh.set_meta("glazing_material_shared_across_all_building_glass", true)
	window_glass_multimesh.set_meta("glazing_geometry_profile", "planar_architectural_glass_quads_matching_skyscraper_construction")
	window_glass_multimesh.set_meta("glass_panel_depth_metres", 0.0)
	window_glass_multimesh.set_meta("window_collision_retains_original_depth", true)
	window_glass_multimesh.set_meta("glazing_tint_hex", "#4F91B2")
	window_glass_multimesh.set_meta("glazing_surface_metallic", 0.16)
	window_glass_multimesh.set_meta("glazing_surface_roughness", 0.22)
	window_glass_multimesh.set_meta("glazing_surface_specular", 0.72)
	window_glass_multimesh.set_meta("glazing_surface_clearcoat", 0.0)
	window_glass_multimesh.set_meta("glazing_reflection_profile", "shared_skyscraper_blue_architectural_glass_reflection")
	window_glass_multimesh.set_meta("glazing_grid_enabled", false)
	window_glass_multimesh.set_meta("glazing_is_opaque", true)
	window_panel_multimesh.set_meta("sash_weather_seal_run_count", 4)
	window_panel_multimesh.set_meta("sash_handle_component_count", 3)
	building.add_child(window_glass_multimesh)
	building.add_child(window_panel_multimesh)
	window_interaction_area = Area3D.new()
	window_interaction_area.name = "OpenableWindowInteractionArea"
	window_interaction_area.collision_layer = WORLD_INTERACTION_COLLISION_LAYER
	window_interaction_area.collision_mask = 0
	window_interaction_area.monitoring = false
	window_interaction_area.monitorable = true
	window_interaction_area.set_meta("interaction_type", "window")

	for window_index in range(window_data.size()):
		var record: Dictionary = window_data[window_index]
		var collision_shape := CollisionShape3D.new()
		collision_shape.name = "WindowPanelCollision_%03d" % window_index
		var collision_box := BoxShape3D.new()
		collision_box.size = Vector3(
			float(record["glass_width"]),
			float(record["glass_height"]),
			GLASS_PANE_DEPTH + 0.06
		)
		collision_shape.shape = collision_box
		collision_shape.transform = Transform3D(record["base_basis"], record["pane_center"])
		collision_body.add_child(collision_shape)
		window_collision_shapes.append(collision_shape)
		var interaction_shape := CollisionShape3D.new()
		interaction_shape.name = "WindowInteractionShape_%03d" % window_index
		interaction_shape.shape = collision_box.duplicate()
		interaction_shape.transform = collision_shape.transform
		interaction_shape.set_meta("interaction_index", window_index)
		window_interaction_area.add_child(interaction_shape)
		window_interaction_shapes.append(interaction_shape)
	building.add_child(window_interaction_area)
	_refresh_window_collision()

	building.set_meta("window_openable_count", window_data.size())
	building.set_meta("window_alignment_profile", "room_owned_facade_bays_with_central_end_bays_reserved_for_elevator_landings")
	building.set_meta("window_operability_style", "two_panel_horizontal_slider_one_fixed_one_movable")
	building.set_meta("window_opening_side_selection", "player_position_relative_to_window_center")
	var reference_window_row := _get_room_window_centers_for_floor(mini(1, floor_count - 1), false)
	var average_long_window_spacing := (building_size.x - 0.4) / float(maxi(1, reference_window_row.size()))
	building.set_meta("window_long_elevation_spacing_metres", average_long_window_spacing)
	building.set_meta("window_long_elevation_spacing_profile", "one_window_per_room_layout_centre")
	var short_window_centers := _get_short_elevation_window_centers()
	var short_window_spacing := 0.0
	if short_window_centers.size() >= 4:
		short_window_spacing = float(short_window_centers[3]) - float(short_window_centers[2])
	elif short_window_centers.size() >= 2:
		short_window_spacing = float(short_window_centers[1]) - float(short_window_centers[0])
	building.set_meta("window_short_elevation_spacing_metres", short_window_spacing)
	building.set_meta("short_elevation_window_layout_mode", "paired_per_room_bay" if short_window_centers.size() >= 4 else "single_per_room_bay" if short_window_centers.size() >= 2 else "omitted_room_depth_below_window_clearance")
	building.set_meta("window_floor_spacing_metres", FLOOR_TO_FLOOR_HEIGHT)
	building.set_meta("window_center_height_above_floor_metres", WINDOW_BOTTOM + WINDOW_HEIGHT * 0.5)
	building.set_meta("window_slide_distance_metres", panel_width)
	building.set_meta("window_transition_seconds", WINDOW_TRANSITION_SECONDS)
	building.set_meta("window_collision_shape_count", window_collision_shapes.size())
	building.set_meta("window_panel_render_batch_count", 1)
	building.set_meta("window_panels_share_building_collision_body", true)
	building.set_meta("window_horizontal_track_run_count", window_data.size() * 2)
	building.set_meta("window_vertical_seal_run_count", window_data.size() * 2)
	building.set_meta("window_sill_drip_detail_count", window_data.size())
	building.set_meta("window_finish_detail_component_count", window_data.size() * 5)


func _get_fixed_window_panel_transform(window_index: int) -> Transform3D:
	if window_index < 0 or window_index >= window_data.size():
		return Transform3D.IDENTITY
	var record: Dictionary = window_data[window_index]
	var base_basis: Basis = record["base_basis"]
	var pane_center: Vector3 = record["pane_center"]
	var panel_width := float(record["sliding_panel_width"])
	var moving_panel_index := int(window_moving_panel_indices.get(window_index, 1))
	var fixed_panel_index := 1 - moving_panel_index
	var fixed_center_sign := -0.5 if fixed_panel_index == 0 else 0.5
	var panel_center := pane_center + base_basis.x * panel_width * fixed_center_sign
	var mesh_width_scale := float(record.get("opening_width", WINDOW_WIDTH)) / WINDOW_WIDTH
	return Transform3D(base_basis.scaled(Vector3(mesh_width_scale, 1.0, 1.0)), panel_center)


func _get_window_panel_transform(window_index: int, progress: float) -> Transform3D:
	if window_index < 0 or window_index >= window_data.size():
		return Transform3D.IDENTITY
	var record: Dictionary = window_data[window_index]
	var base_basis: Basis = record["base_basis"]
	var pane_center: Vector3 = record["pane_center"]
	var panel_width := float(record["sliding_panel_width"])
	var mesh_width_scale := float(record.get("opening_width", WINDOW_WIDTH)) / WINDOW_WIDTH
	var moving_panel_index := int(window_moving_panel_indices.get(window_index, 1))
	var moving_center_sign := -0.5 if moving_panel_index == 0 else 0.5
	var slide_direction: Vector3 = window_slide_directions.get(
		window_index, -base_basis.x
	)
	var closed_center := pane_center + base_basis.x * panel_width * moving_center_sign
	var slide_offset := slide_direction * panel_width * clampf(progress, 0.0, 1.0)
	return Transform3D(base_basis.scaled(Vector3(mesh_width_scale, 1.0, 1.0)), closed_center + slide_offset)


func _create_balcony_door_panel_mesh() -> ArrayMesh:
	# Keep glass and aluminium as separate mesh surfaces so the glass can use
	# the exact shared skyscraper shader while the frame keeps a satin finish.
	var leaf_width := BALCONY_DOOR_WIDTH * 0.5
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE

	var glass_tool := SurfaceTool.new()
	glass_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	SkyscraperFacadeBuilder.append_planar_glass_panel(
		glass_tool,
		Vector3.ZERO,
		Vector3.RIGHT,
		leaf_width - 0.14,
		BALCONY_DOOR_HEIGHT - 0.14,
		Vector3.BACK
	)
	glass_tool.index()
	glass_tool.set_material(_create_conventional_vision_glass_material())

	var panel_mesh := ArrayMesh.new()
	glass_tool.commit(panel_mesh)

	var frame_tool := SurfaceTool.new()
	frame_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frame_color := Color("#AAB4B5")
	var seal_color := Color("#37444A")
	var hardware_color := Color("#303A3E")
	for side in [-1.0, 1.0]:
		_append_colored_box(frame_tool, Vector3(0.07, BALCONY_DOOR_HEIGHT, 0.09),
			Vector3(side * (leaf_width * 0.5 - 0.035), 0.0, 0.015), frame_color)
		_append_colored_box(frame_tool, Vector3(leaf_width, 0.07, 0.09),
			Vector3(0.0, side * (BALCONY_DOOR_HEIGHT * 0.5 - 0.035), 0.015), frame_color)
	_append_colored_box(frame_tool, Vector3(0.024, BALCONY_DOOR_HEIGHT - 0.18, 0.03),
		Vector3(0.0, 0.0, 0.045), seal_color)
	_append_colored_box(frame_tool, Vector3(0.035, 0.16, 0.035),
		Vector3(leaf_width * 0.30, 0.0, 0.075), hardware_color)
	_append_colored_box(frame_tool, Vector3(0.09, 0.025, 0.04),
		Vector3(leaf_width * 0.30, 0.055, 0.075), hardware_color)
	frame_tool.generate_normals()
	frame_tool.index()

	var frame_material := StandardMaterial3D.new()
	frame_material.albedo_color = Color.WHITE
	frame_material.vertex_color_use_as_albedo = true
	frame_material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	frame_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	frame_material.roughness = 0.58
	frame_material.metallic = 0.22
	frame_material.clearcoat_enabled = false
	frame_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	frame_tool.set_material(frame_material)
	frame_tool.commit(panel_mesh)
	return panel_mesh


func _get_balcony_door_leaf_transform(balcony_index: int, leaf_index: int, progress: float) -> Transform3D:
	if balcony_index < 0 or balcony_index >= balcony_data.size():
		return Transform3D.IDENTITY
	var balcony: Dictionary = balcony_data[balcony_index]
	var center_x := float(balcony.get("center_along_wall", 0.0))
	var floor_y := float(balcony.get("floor_y", 0.0))
	if balcony.has("circular_door_center"):
		var circular_center: Vector3 = balcony["circular_door_center"]
		var circular_basis: Basis = balcony["circular_door_basis"]
		circular_basis = circular_basis.orthonormalized()
		var circular_side := -1.0 if leaf_index == 0 else 1.0
		var circular_moving_panel := int(balcony_door_moving_panel_indices.get(balcony_index, 0))
		var circular_slide_direction := float(balcony_door_slide_directions.get(balcony_index, 1.0))
		var circular_slide := BALCONY_DOOR_SLIDE_DISTANCE * clampf(progress, 0.0, 1.0) * circular_slide_direction if leaf_index == circular_moving_panel else 0.0
		var circular_track_offset := BALCONY_DOOR_TRACK_OFFSET if leaf_index == 0 else -BALCONY_DOOR_TRACK_OFFSET
		var circular_position := circular_center + circular_basis.x * (circular_side * BALCONY_DOOR_WIDTH * 0.25 + circular_slide)
		circular_position += circular_basis.z * (WALL_THICKNESS * 0.5 + 0.075 + circular_track_offset)
		return Transform3D(circular_basis, circular_position)
	var wall_z := float(balcony.get("fixed_wall_position", building_size.y * 0.5))
	var outward := signf(wall_z)
	var leaf_width := BALCONY_DOOR_WIDTH * 0.5
	var side := -1.0 if leaf_index == 0 else 1.0
	var closed_x := center_x + side * leaf_width * 0.5
	var moving_panel_index := int(balcony_door_moving_panel_indices.get(balcony_index, 0))
	var slide_direction := float(balcony_door_slide_directions.get(balcony_index, 1.0))
	var is_moving_panel := leaf_index == moving_panel_index
	var slide_offset := (
		BALCONY_DOOR_SLIDE_DISTANCE * clampf(progress, 0.0, 1.0) * slide_direction
		if is_moving_panel else 0.0
	)
	var track_offset := BALCONY_DOOR_TRACK_OFFSET if leaf_index == 0 else -BALCONY_DOOR_TRACK_OFFSET
	var panel_position := Vector3(
		closed_x + slide_offset,
		floor_y + BALCONY_DOOR_HEIGHT * 0.5,
		wall_z + outward * (WALL_THICKNESS * 0.5 + 0.075 + track_offset)
	)
	# The reusable door mesh is authored with its +Z face pointing outward.
	# Rear-elevation doors need a 180-degree Y rotation so that the same local
	# reflective face remains on the exterior without changing the door tracks
	# or the world-space sliding direction.
	var outward_basis := Basis.IDENTITY if outward > 0.0 else Basis(Vector3.UP, PI)
	return Transform3D(outward_basis, panel_position)


func _build_balcony_door_system(building: Node3D) -> void:
	if balcony_data.is_empty():
		building.set_meta("balcony_door_count", 0)
		return
	var panel_mesh := _create_balcony_door_panel_mesh()
	if panel_mesh == null or panel_mesh.get_surface_count() != 2:
		push_error("[TestFactory] The balcony sliding-door panel must contain separate shared-glass and satin-frame surfaces.")
		return
	var leaf_count := balcony_data.size() * 2
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = panel_mesh
	multimesh.instance_count = leaf_count
	for balcony_index in range(balcony_data.size()):
		multimesh.set_instance_transform(balcony_index * 2, _get_balcony_door_leaf_transform(balcony_index, 0, 0.0))
		multimesh.set_instance_transform(balcony_index * 2 + 1, _get_balcony_door_leaf_transform(balcony_index, 1, 0.0))

	balcony_door_multimesh = MultiMeshInstance3D.new()
	balcony_door_multimesh.name = "TestBuildingBalconyDoors"
	balcony_door_multimesh.multimesh = multimesh
	balcony_door_multimesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	balcony_door_multimesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	balcony_door_multimesh.set_meta("balcony_door_count", balcony_data.size())
	balcony_door_multimesh.set_meta("panel_leaf_count", leaf_count)
	balcony_door_multimesh.set_meta("opening_style", "two_track_bypass_one_moving_glass_leaf_over_one_fixed_leaf")
	balcony_door_multimesh.set_meta("opening_side_selection", "player_position_relative_to_door_center")
	balcony_door_multimesh.set_meta("slide_rule", "nearest_leaf_slides_away_from_player_side")
	balcony_door_multimesh.set_meta("moving_leaf_count", balcony_data.size())
	balcony_door_multimesh.set_meta("fixed_leaf_count", balcony_data.size())
	balcony_door_multimesh.set_meta("track_separation_metres", BALCONY_DOOR_TRACK_OFFSET * 2.0)
	balcony_door_multimesh.set_meta("glazing_material_profile", _get_building_glass_profile_name())
	balcony_door_multimesh.set_meta("glazing_geometry_profile", "planar_architectural_glass_quads_matching_skyscraper_construction")
	balcony_door_multimesh.set_meta("glass_panel_depth_metres", 0.0)
	balcony_door_multimesh.set_meta("glass_surface_index", 0)
	balcony_door_multimesh.set_meta("frame_surface_index", 1)
	balcony_door_multimesh.set_meta("glass_material_shared_with_windows_and_balcony", true)
	balcony_door_multimesh.set_meta("glazing_material_shared_across_all_building_glass", true)
	balcony_door_multimesh.set_meta("glass_tint_hex", "#4F91B2")
	balcony_door_multimesh.set_meta("glazing_surface_metallic", 0.16)
	balcony_door_multimesh.set_meta("glazing_surface_roughness", 0.22)
	balcony_door_multimesh.set_meta("glazing_surface_specular", 0.72)
	balcony_door_multimesh.set_meta("glazing_surface_clearcoat", 0.0)
	balcony_door_multimesh.set_meta("glass_reflection_profile", "shared_skyscraper_blue_architectural_glass_reflection")
	balcony_door_multimesh.set_meta("frame_finish_profile", "satin_anodized_aluminium_low_reflection")
	balcony_door_multimesh.set_meta("frame_roughness", 0.58)
	balcony_door_multimesh.set_meta("frame_metallic", 0.22)
	balcony_door_multimesh.set_meta("transition_seconds", BALCONY_DOOR_TRANSITION_SECONDS)
	building.add_child(balcony_door_multimesh)

	var balcony_door_collision_body := AnimatableBody3D.new()
	balcony_door_collision_body.name = "BalconyDoorCollisionBody"
	balcony_door_collision_body.collision_layer = 1
	balcony_door_collision_body.collision_mask = 1
	balcony_door_collision_body.sync_to_physics = true
	balcony_door_collision_body.set_meta("collision_policy", "animated_bypass_sliding_glass_leaves_follow_visible_panels")
	building.add_child(balcony_door_collision_body)

	balcony_door_interaction_area = Area3D.new()
	balcony_door_interaction_area.name = "OpenableBalconyDoorInteractionArea"
	balcony_door_interaction_area.collision_layer = WORLD_INTERACTION_COLLISION_LAYER
	balcony_door_interaction_area.collision_mask = 0
	balcony_door_interaction_area.monitoring = false
	balcony_door_interaction_area.monitorable = true
	balcony_door_interaction_area.set_meta("interaction_type", "balcony_door")
	for balcony_index in range(balcony_data.size()):
		var record: Dictionary = balcony_data[balcony_index]
		var leaf_width := BALCONY_DOOR_WIDTH * 0.5
		for leaf_index in range(2):
			var collision_shape := CollisionShape3D.new()
			collision_shape.name = "BalconyDoorPanelCollision_%03d_%d" % [balcony_index, leaf_index]
			var panel_shape := BoxShape3D.new()
			panel_shape.size = Vector3(leaf_width * 0.94, BALCONY_DOOR_HEIGHT * 0.96, 0.14)
			collision_shape.shape = panel_shape
			collision_shape.transform = _get_balcony_door_leaf_transform(balcony_index, leaf_index, 0.0)
			balcony_door_collision_body.add_child(collision_shape)
			balcony_door_collision_shapes.append(collision_shape)

		var interaction_shape := CollisionShape3D.new()
		interaction_shape.name = "BalconyDoorInteractionShape_%03d" % balcony_index
		var interaction_box := BoxShape3D.new()
		interaction_box.size = Vector3(BALCONY_DOOR_WIDTH + 0.55, BALCONY_DOOR_HEIGHT + 0.30, 1.65)
		interaction_shape.shape = interaction_box
		var wall_z := float(record.get("fixed_wall_position", building_size.y * 0.5))
		var outward := signf(wall_z)
		interaction_shape.transform = Transform3D(
			Basis.IDENTITY,
			Vector3(
				float(record.get("center_along_wall", 0.0)),
				float(record.get("floor_y", 0.0)) + BALCONY_DOOR_HEIGHT * 0.5,
				wall_z + outward * (WALL_THICKNESS * 0.5 + 0.075)
			)
		)
		interaction_shape.set_meta("interaction_index", balcony_index)
		balcony_door_interaction_area.add_child(interaction_shape)
		balcony_door_interaction_shapes.append(interaction_shape)
	building.add_child(balcony_door_interaction_area)
	building.set_meta("balcony_door_count", balcony_data.size())
	building.set_meta("balcony_door_panel_leaf_count", leaf_count)
	building.set_meta("balcony_door_moving_leaf_count", balcony_data.size())
	building.set_meta("balcony_door_fixed_leaf_count", balcony_data.size())
	building.set_meta("balcony_door_transition_seconds", BALCONY_DOOR_TRANSITION_SECONDS)
	building.set_meta("balcony_door_opening_system", "interactive_two_track_bypass_sliding_glass_door")
	building.set_meta("balcony_door_opening_side_selection", "player_position_relative_to_door_center")
	building.set_meta("balcony_door_slide_rule", "nearest_leaf_slides_away_from_player_side")
	building.set_meta("balcony_door_collision_body", balcony_door_collision_body)
	building.set_meta("balcony_door_access_area_count", balcony_door_interaction_shapes.size())


func _set_balcony_door_open(balcony_index: int, open: bool) -> void:
	if balcony_index < 0 or balcony_index >= balcony_data.size() or balcony_door_multimesh == null:
		return
	if balcony_door_tweens.has(balcony_index):
		var old_tween: Tween = balcony_door_tweens[balcony_index]
		if is_instance_valid(old_tween) and old_tween.is_running():
			old_tween.kill()
	if open:
		var balcony: Dictionary = balcony_data[balcony_index]
		var center_x := float(balcony.get("center_along_wall", 0.0))
		var player_offset := 0.0
		if player != null and is_instance_valid(player):
			var player_local := balcony_door_multimesh.to_local(player.global_position)
			player_offset = player_local.x - center_x
		var player_is_left_of_door := player_offset < 0.0
		balcony_door_moving_panel_indices[balcony_index] = 0 if player_is_left_of_door else 1
		balcony_door_slide_directions[balcony_index] = 1.0 if player_is_left_of_door else -1.0
	balcony_door_open_states[balcony_index] = open
	var current := float(balcony_door_progress.get(balcony_index, 0.0))
	var target := 1.0 if open else 0.0
	var tween := create_tween()
	balcony_door_tweens[balcony_index] = tween
	tween.tween_method(Callable(self, "_set_balcony_door_visual_progress").bind(balcony_index),
		current, target, BALCONY_DOOR_TRANSITION_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _set_balcony_door_visual_progress(progress: float, balcony_index: int) -> void:
	if balcony_index < 0 or balcony_index >= balcony_data.size() or balcony_door_multimesh == null:
		return
	balcony_door_progress[balcony_index] = progress
	for leaf_index in range(2):
		var leaf_transform := _get_balcony_door_leaf_transform(balcony_index, leaf_index, progress)
		balcony_door_multimesh.multimesh.set_instance_transform(balcony_index * 2 + leaf_index, leaf_transform)
		var collision_index := balcony_index * 2 + leaf_index
		if collision_index < balcony_door_collision_shapes.size():
			balcony_door_collision_shapes[collision_index].transform = leaf_transform


func _set_window_open(window_index: int, open: bool) -> void:
	if window_index < 0 or window_index >= window_data.size() or window_panel_multimesh == null:
		return
	if window_tweens.has(window_index):
		var old_tween: Tween = window_tweens[window_index]
		if is_instance_valid(old_tween) and old_tween.is_running():
			old_tween.kill()
	window_open_states[window_index] = open
	if open:
		var record: Dictionary = window_data[window_index]
		var right_axis: Vector3 = record["base_basis"].x.normalized()
		var player_offset := 0.0
		if player != null:
			var player_window_local := window_panel_multimesh.to_local(player.global_position)
			var pane_center: Vector3 = record["pane_center"]
			player_offset = (player_window_local - pane_center).dot(right_axis)
		var player_is_left_of_window := player_offset < 0.0
		var moving_panel_index := 0 if player_is_left_of_window else 1
		window_moving_panel_indices[window_index] = moving_panel_index
		window_slide_directions[window_index] = right_axis if player_is_left_of_window else -right_axis
		window_collision_exclusions[window_index] = true
	_update_window_collision(window_index)
	var current := float(window_progress.get(window_index, 0.0))
	var target := 1.0 if open else 0.0
	_set_window_visual_progress(current, window_index)
	var tween := create_tween()
	window_tweens[window_index] = tween
	tween.tween_method(Callable(self, "_set_window_visual_progress").bind(window_index),
		current, target, WINDOW_TRANSITION_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not open:
		tween.finished.connect(_finish_window_close.bind(window_index))


func _set_window_visual_progress(progress: float, window_index: int) -> void:
	if window_index < 0 or window_index >= window_data.size() or window_panel_multimesh == null:
		return
	window_progress[window_index] = progress
	var moving_panel_index := int(window_moving_panel_indices.get(window_index, 1))
	var fixed_panel_index := 1 - moving_panel_index
	window_panel_multimesh.multimesh.set_instance_transform(
		window_index * 2 + fixed_panel_index, _get_fixed_window_panel_transform(window_index)
	)
	window_panel_multimesh.multimesh.set_instance_transform(
		window_index * 2 + moving_panel_index, _get_window_panel_transform(window_index, progress)
	)
	if window_glass_multimesh != null and window_glass_multimesh.multimesh != null:
		window_glass_multimesh.multimesh.set_instance_transform(
			window_index * 2 + fixed_panel_index, _get_fixed_window_panel_transform(window_index)
		)
		window_glass_multimesh.multimesh.set_instance_transform(
			window_index * 2 + moving_panel_index, _get_window_panel_transform(window_index, progress)
		)


func _finish_window_close(window_index: int) -> void:
	if bool(window_open_states.get(window_index, false)):
		return
	window_collision_exclusions.erase(window_index)
	_update_window_collision(window_index)


func _refresh_window_collision() -> void:
	for window_index in range(window_collision_shapes.size()):
		_update_window_collision(window_index)


func _update_window_collision(window_index: int) -> void:
	if window_index < 0 or window_index >= window_collision_shapes.size() or window_index >= window_data.size():
		return
	var collision_shape := window_collision_shapes[window_index]
	if not is_instance_valid(collision_shape):
		return
	var collision_box := collision_shape.shape as BoxShape3D
	if collision_box == null:
		return
	var record: Dictionary = window_data[window_index]
	var base_basis: Basis = record["base_basis"]
	var pane_center: Vector3 = record["pane_center"]
	var panel_width := float(record["sliding_panel_width"])
	var glass_width := float(record["glass_width"])
	var glass_height := float(record["glass_height"])
	if window_collision_exclusions.has(window_index):
		# The fixed half remains solid while the sliding sash is retracted.
		var mesh_width_scale := float(record.get("opening_width", WINDOW_WIDTH)) / WINDOW_WIDTH
		collision_box.size = Vector3(panel_width / maxf(mesh_width_scale, 0.001), glass_height, GLASS_PANE_DEPTH + 0.06)
		collision_shape.transform = _get_fixed_window_panel_transform(window_index)
	else:
		# A single full-width box represents both aligned sashes while closed.
		collision_box.size = Vector3(glass_width, glass_height, GLASS_PANE_DEPTH + 0.06)
		collision_shape.transform = Transform3D(base_basis, pane_center)


func _create_open_bottom_slab_mesh() -> ArrayMesh:
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Five structural faces only. The underside is omitted so POP gypsum becomes
	# the actual visible bottom skin of the slab instead of a layer below it.
	_append_surface_quad(geometry, Vector3(-0.5, 0.5, -0.5), Vector3(-0.5, 0.5, 0.5), Vector3(0.5, 0.5, 0.5), Vector3(0.5, 0.5, -0.5))
	_append_surface_quad(geometry, Vector3(-0.5, -0.5, 0.5), Vector3(0.5, -0.5, 0.5), Vector3(0.5, 0.5, 0.5), Vector3(-0.5, 0.5, 0.5))
	_append_surface_quad(geometry, Vector3(0.5, -0.5, -0.5), Vector3(-0.5, -0.5, -0.5), Vector3(-0.5, 0.5, -0.5), Vector3(0.5, 0.5, -0.5))
	_append_surface_quad(geometry, Vector3(0.5, -0.5, 0.5), Vector3(0.5, -0.5, -0.5), Vector3(0.5, 0.5, -0.5), Vector3(0.5, 0.5, 0.5))
	_append_surface_quad(geometry, Vector3(-0.5, -0.5, -0.5), Vector3(-0.5, -0.5, 0.5), Vector3(-0.5, 0.5, 0.5), Vector3(-0.5, 0.5, -0.5))
	geometry.generate_normals()
	geometry.index()
	return geometry.commit()


func _append_surface_quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	tool.add_vertex(a)
	tool.add_vertex(b)
	tool.add_vertex(c)
	tool.add_vertex(a)
	tool.add_vertex(c)
	tool.add_vertex(d)


func _append_mesh_scaled(tool: SurfaceTool, source_mesh: Mesh, dimensions: Vector3, local_position: Vector3) -> void:
	if source_mesh == null or dimensions.x <= 0.0 or dimensions.y <= 0.0 or dimensions.z <= 0.0:
		return
	tool.append_from(source_mesh, 0, Transform3D(Basis.IDENTITY.scaled(dimensions), local_position))


func _append_box(tool: SurfaceTool, unit_box: BoxMesh, dimensions: Vector3, local_position: Vector3) -> void:
	tool.append_from(unit_box, 0, Transform3D(Basis.IDENTITY.scaled(dimensions), local_position))


func _get_skyscraper_awning_window_records() -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	if building_body_type != "Skyscraper Body":
		return records

	# Operable windows are selected curtain-wall grid cells, not smaller panes
	# placed inside larger fixed glass modules. Their dimensions and boundaries
	# are derived from the exact grid used by SkyscraperFacadeBuilder.
	var total_height := float(floor_count) * FLOOR_TO_FLOOR_HEIGHT
	var column_count := _get_skyscraper_curtainwall_column_count(building_size.x)
	var column_width := building_size.x / float(column_count)
	var row_count := maxi(1, roundi(total_height / CURTAINWALL_TILE_PITCH_METRES))
	var row_height := total_height / float(row_count)
	var selected_row_indices: Array[int] = []

	for floor_index in range(floor_count):
		var floor_y := float(floor_index) * FLOOR_TO_FLOOR_HEIGHT
		var best_row_index := -1
		var best_distance := INF
		for row_index in range(row_count):
			var row_bottom := float(row_index) * row_height
			var row_top := row_bottom + row_height
			if row_bottom < floor_y + 0.22 or row_top > floor_y + FLOOR_TO_FLOOR_HEIGHT - 0.22:
				continue
			var candidate_center_y := (float(row_index) + 0.5) * row_height
			var distance := absf(candidate_center_y - (floor_y + FLOOR_TO_FLOOR_HEIGHT * 0.55))
			if distance < best_distance:
				best_distance = distance
				best_row_index = row_index
		selected_row_indices.append(best_row_index)

	for floor_index in range(floor_count):
		var row_index := selected_row_indices[floor_index]
		if row_index < 0:
			push_error("[TestFactory] No complete curtain-wall grid module fits inside floor %d." % (floor_index + 1))
			continue
		var bottom_y := float(row_index) * row_height
		var top_y := bottom_y + row_height
		for is_front in [false, true]:
			var elevation := "front" if is_front else "rear"
			for room_record in _get_room_layout_for_floor(floor_index, is_front):
				var room_left := float(room_record.get("left_x", 0.0))
				var room_right := float(room_record.get("right_x", 0.0))
				var room_width := room_right - room_left
				var room_center := float(room_record.get("center_x", (room_left + room_right) * 0.5))
				var desired_count := clampi(floori(room_width / 6.0), 1, 3)
				var room_identity := _get_room_identity_profile(
					floor_index, 1.6 if is_front else -1.6, room_center
				)
				var room_id := str(room_identity.get("room_id", ""))
				if room_id.is_empty():
					push_error("[TestFactory] A skyscraper curtain-wall module could not resolve its owning room.")
					continue

				var valid_column_indices: Array[int] = []
				for column_index in range(column_count):
					var candidate_center := -building_size.x * 0.5 + (float(column_index) + 0.5) * column_width
					var module_left := candidate_center - column_width * 0.5
					var module_right := candidate_center + column_width * 0.5
					if module_left < room_left + 0.06 or module_right > room_right - 0.06:
						continue
					var blocked := false
					if floor_index == 0 and is_front and bool(room_record.get("is_main_lobby", false)):
						var entry_clearance := _get_front_entry_door_width() * 0.5 + column_width * 0.5 + 0.12
						if absf(candidate_center) < entry_clearance:
							blocked = true
					for balcony in balcony_data:
						if (
							int(balcony.get("floor_index", -1)) == floor_index
							and str(balcony.get("elevation", "")) == elevation
							and absf(candidate_center - float(balcony.get("center_along_wall", 0.0)))
								< (BALCONY_DOOR_WIDTH + column_width) * 0.5 + 0.12
						):
							blocked = true
							break
					if not blocked:
						valid_column_indices.append(column_index)

				valid_column_indices.sort_custom(func(a: int, b: int) -> bool:
					var centre_a := -building_size.x * 0.5 + (float(a) + 0.5) * column_width
					var centre_b := -building_size.x * 0.5 + (float(b) + 0.5) * column_width
					return absf(centre_a - room_center) < absf(centre_b - room_center)
				)
				var actual_count := mini(desired_count, valid_column_indices.size())
				if actual_count < 1:
					push_error("[TestFactory] Room %s has no complete clear curtain-wall grid module for its required operable window." % room_id)
					continue
				for panel_index in range(actual_count):
					var column_index: int = valid_column_indices[panel_index]
					var center_along := -building_size.x * 0.5 + (float(column_index) + 0.5) * column_width
					var fixed_position := building_size.y * 0.5 if is_front else -building_size.y * 0.5
					records.append({
						"window_id": "F%02d-%s-%02d-%02d" % [floor_index + 1, elevation.to_upper(), int(room_identity.get("room_number", 0)), panel_index + 1],
						"floor_index": floor_index,
						"elevation": elevation,
						"axis": 0,
						"fixed_wall_position": fixed_position,
						"fixed_plane_position": fixed_position + signf(fixed_position) * CURTAINWALL_GLAZING_FACE_OFFSET_METRES,
						"center_along_wall": center_along,
						"adjacent_room_id": room_id,
						"room_center_x": room_center,
						"room_width": room_width,
						"width": column_width,
						"height": row_height,
						"bottom_y": bottom_y,
						"top_y": top_y,
						"curtainwall_column_index": column_index,
						"curtainwall_row_index": row_index,
						"panel_role": "full_size_operable_curtainwall_grid_module",
						"uv_along_sign": 1.0 if is_front else -1.0,
						"tangent_axis": Vector3.RIGHT if is_front else Vector3.LEFT,
						"outward_normal": Vector3.BACK if is_front else Vector3.FORWARD
					})
	return records

func _create_skyscraper_awning_window_pane_mesh(panel_width: float, panel_height: float) -> ArrayMesh:
	var half_width := panel_width * 0.5
	var height := panel_height
	# The outward normal is +Z. Godot's clockwise front-face convention
	# requires these two triangles to use the opposite right-hand winding.
	var points: Array[Vector3] = [
		Vector3(-half_width, -height, 0.0),
		Vector3(half_width, 0.0, 0.0),
		Vector3(half_width, -height, 0.0),
		Vector3(-half_width, -height, 0.0),
		Vector3(-half_width, 0.0, 0.0),
		Vector3(half_width, 0.0, 0.0)
	]
	var mesh_tool := SurfaceTool.new()
	mesh_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point in points:
		mesh_tool.set_normal(Vector3(0.0, 0.0, 1.0))
		mesh_tool.set_uv(Vector2(point.x, point.y))
		mesh_tool.set_uv2(Vector2(1.0, 0.0))
		mesh_tool.add_vertex(point)
	mesh_tool.index()
	var mesh := mesh_tool.commit()
	if mesh == null or mesh.get_surface_count() != 1:
		push_error("[TestFactory] The shared flush skyscraper awning pane mesh could not be generated.")
		return null
	return mesh


func _create_skyscraper_awning_window_handle_mesh(panel_width: float, panel_height: float) -> ArrayMesh:
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	var handle_tool := SurfaceTool.new()
	handle_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Hardware is mounted only on the room side; nothing frames or marks the exterior.
	_append_box(handle_tool, unit_box, Vector3(0.11, 0.18, 0.025), Vector3(0.0, -panel_height + 0.19, -0.052))
	_append_box(handle_tool, unit_box, Vector3(0.026, 0.105, 0.045), Vector3(-0.018, -panel_height + 0.19, -0.084))
	_append_box(handle_tool, unit_box, Vector3(0.070, 0.022, 0.030), Vector3(0.014, -panel_height + 0.142, -0.082))
	var hinge_offset := panel_width * 0.5 - 0.08
	for hinge_side in [-1.0, 1.0]:
		_append_box(handle_tool, unit_box, Vector3(0.10, 0.045, 0.030), Vector3(hinge_side * hinge_offset, -0.015, -0.052))
	handle_tool.generate_normals()
	handle_tool.index()
	return handle_tool.commit()


func _build_skyscraper_awning_window_system(building: Node3D, collision_body: StaticBody3D) -> void:
	if skyscraper_awning_window_data.is_empty():
		building.set_meta("skyscraper_awning_window_room_coverage_complete", false)
		building.set_meta("skyscraper_awning_window_missing_room_count", room_door_data.size())
		return
	var curtainwall_visual := building.find_child("TestBuildingCurtainWallGlass", true, false) as MeshInstance3D
	var curtainwall_material := curtainwall_visual.material_override as ShaderMaterial if curtainwall_visual != null else null
	if curtainwall_visual == null or curtainwall_material == null or curtainwall_visual.mesh == null:
		push_error("[TestFactory] Skyscraper awning windows require the existing continuous curtain-wall glass material.")
		return

	var window_container := Node3D.new()
	window_container.name = "TestBuildingSkyscraperAwningWindowSystem"
	window_container.set_meta("window_count", skyscraper_awning_window_data.size())
	window_container.set_meta("opening_style", "top_hung_outward_opening_full_size_curtainwall_module")
	window_container.set_meta("panel_role", "operable_shared_facade_panel_module_not_inserted_window")
	window_container.set_meta("closed_exterior_visibility", "same_shared_facade_panel_material_color_reflection_and_plane_no_window_signature")
	window_container.set_meta("static_glass_replacement", true)
	window_container.set_meta("secondary_window_insert_count", 0)
	window_container.set_meta("exterior_frames_or_sashes", false)
	window_container.set_meta("interior_handle_count", skyscraper_awning_window_data.size())
	window_container.set_meta("interior_hardware_only", true)
	building.add_child(window_container)

	var first_panel_record: Dictionary = skyscraper_awning_window_data[0]
	var module_width := float(first_panel_record.get("width", 0.0))
	var module_height := float(first_panel_record.get("height", 0.0))
	var pane_mesh := _create_skyscraper_awning_window_pane_mesh(module_width, module_height)
	var handle_mesh := _create_skyscraper_awning_window_handle_mesh(module_width, module_height)
	if pane_mesh == null or pane_mesh.get_surface_count() != 1 or handle_mesh == null or handle_mesh.get_surface_count() != 1:
		push_error("[TestFactory] The shared skyscraper awning glass or interior handle mesh could not be generated.")
		return

	# All panes share one MultiMesh draw call and the exact curtain-wall shader.
	# Absolute facade UVs are reconstructed from each MultiMesh instance transform.
	var glass_multimesh := MultiMesh.new()
	glass_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	glass_multimesh.mesh = pane_mesh
	glass_multimesh.instance_count = skyscraper_awning_window_data.size()
	skyscraper_awning_window_glass_multimesh = MultiMeshInstance3D.new()
	skyscraper_awning_window_glass_multimesh.name = "TestBuildingSkyscraperAwningWindows"
	skyscraper_awning_window_glass_multimesh.multimesh = glass_multimesh
	skyscraper_awning_window_glass_multimesh.material_override = curtainwall_material
	skyscraper_awning_window_glass_multimesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skyscraper_awning_window_glass_multimesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	skyscraper_awning_window_glass_multimesh.set_meta("same_curtainwall_material_resource", true)
	skyscraper_awning_window_glass_multimesh.set_meta("same_shared_facade_panel_material", true)
	skyscraper_awning_window_glass_multimesh.set_meta("closed_panel_finish_matches_fixed_facade", true)
	skyscraper_awning_window_glass_multimesh.set_meta("exterior_frames_or_sashes", false)
	skyscraper_awning_window_glass_multimesh.set_meta("closed_exterior_signature", "none")
	skyscraper_awning_window_glass_multimesh.set_meta("panel_role", "full_size_operable_shared_facade_panel_module")
	skyscraper_awning_window_glass_multimesh.set_meta("matches_static_grid_cell_dimensions", true)
	skyscraper_awning_window_glass_multimesh.set_meta("replaces_static_facade_glass_in_same_cell", true)
	skyscraper_awning_window_glass_multimesh.set_meta("same_building_local_uv_grid", true)
	skyscraper_awning_window_glass_multimesh.set_meta("uses_model_matrix_facade_uv_reconstruction", true)
	skyscraper_awning_window_glass_multimesh.set_meta("render_batch_count", 1)
	window_container.add_child(skyscraper_awning_window_glass_multimesh)

	var hardware_multimesh := MultiMesh.new()
	hardware_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	hardware_multimesh.mesh = handle_mesh
	hardware_multimesh.instance_count = skyscraper_awning_window_data.size()
	skyscraper_awning_window_hardware_multimesh = MultiMeshInstance3D.new()
	skyscraper_awning_window_hardware_multimesh.name = "TestBuildingSkyscraperAwningWindowInteriorHardware"
	skyscraper_awning_window_hardware_multimesh.multimesh = hardware_multimesh
	var handle_material := StandardMaterial3D.new()
	handle_material.albedo_color = Color("#26323A")
	handle_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	handle_material.roughness = 0.36
	handle_material.metallic = 0.62
	handle_material.clearcoat_enabled = true
	handle_material.clearcoat = 0.32
	handle_material.clearcoat_roughness = 0.24
	skyscraper_awning_window_hardware_multimesh.material_override = handle_material
	skyscraper_awning_window_hardware_multimesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skyscraper_awning_window_hardware_multimesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	skyscraper_awning_window_hardware_multimesh.set_meta("mounting_side", "interior_only")
	skyscraper_awning_window_hardware_multimesh.set_meta("moves_with_glass_panel", true)
	skyscraper_awning_window_hardware_multimesh.set_meta("render_batch_count", 1)
	window_container.add_child(skyscraper_awning_window_hardware_multimesh)

	skyscraper_awning_window_interaction_area = Area3D.new()
	skyscraper_awning_window_interaction_area.name = "SkyscraperAwningWindowInteractionArea"
	skyscraper_awning_window_interaction_area.collision_layer = WORLD_INTERACTION_COLLISION_LAYER
	skyscraper_awning_window_interaction_area.collision_mask = 0
	skyscraper_awning_window_interaction_area.monitoring = false
	skyscraper_awning_window_interaction_area.monitorable = true
	skyscraper_awning_window_interaction_area.set_meta("interaction_type", "skyscraper_awning_window")
	building.add_child(skyscraper_awning_window_interaction_area)

	var room_window_counts: Dictionary = {}
	var room_window_panels: Dictionary = {}
	for window_index in range(skyscraper_awning_window_data.size()):
		var record: Dictionary = skyscraper_awning_window_data[window_index]
		var tangent_axis: Vector3 = record.get("tangent_axis", Vector3.RIGHT)
		var outward_normal: Vector3 = record.get("outward_normal", Vector3.BACK)
		var pane_top := Vector3(
			float(record.get("center_along_wall", 0.0)),
			float(record.get("top_y", 0.0)),
			float(record.get("fixed_plane_position", 0.0))
		) if int(record.get("axis", 0)) == 0 else Vector3(
			float(record.get("fixed_plane_position", 0.0)),
			float(record.get("top_y", 0.0)),
			float(record.get("center_along_wall", 0.0))
		)
		var base_transform := Transform3D(Basis(tangent_axis, Vector3.UP, outward_normal), pane_top)
		skyscraper_awning_window_base_transforms.append(base_transform)
		skyscraper_awning_window_transforms.append(base_transform)
		glass_multimesh.set_instance_transform(window_index, base_transform)

		hardware_multimesh.set_instance_transform(window_index, base_transform)

		var collision_box := BoxShape3D.new()
		collision_box.size = Vector3(
			float(record.get("width", SKYSCRAPER_AWNING_WINDOW_WIDTH_METRES)),
			float(record.get("height", SKYSCRAPER_AWNING_WINDOW_HEIGHT_METRES)),
			0.10
		)
		var panel_center_transform := base_transform * Transform3D(
			Basis.IDENTITY, Vector3(0.0, -float(record.get("height", SKYSCRAPER_AWNING_WINDOW_HEIGHT_METRES)) * 0.5, 0.0)
		)
		var physical_shape := CollisionShape3D.new()
		physical_shape.name = "SkyscraperAwningWindowCollision_%03d" % (window_index + 1)
		physical_shape.shape = collision_box
		physical_shape.transform = panel_center_transform
		collision_body.add_child(physical_shape)
		skyscraper_awning_window_collision_shapes.append(physical_shape)

		var interaction_shape := CollisionShape3D.new()
		interaction_shape.name = "SkyscraperAwningWindowInteraction_%03d" % (window_index + 1)
		interaction_shape.shape = collision_box.duplicate()
		interaction_shape.transform = base_transform * Transform3D(
			Basis.IDENTITY,
			Vector3(0.0, -float(record.get("height", SKYSCRAPER_AWNING_WINDOW_HEIGHT_METRES)) * 0.5, -SKYSCRAPER_AWNING_WINDOW_INTERACTION_INSET_METRES)
		)
		interaction_shape.set_meta("interaction_index", window_index)
		skyscraper_awning_window_interaction_area.add_child(interaction_shape)
		skyscraper_awning_window_interaction_shapes.append(interaction_shape)

		var room_id := str(record.get("adjacent_room_id", ""))
		room_window_counts[room_id] = int(room_window_counts.get(room_id, 0)) + 1
		var room_panel_ids: Array = room_window_panels.get(room_id, [])
		room_panel_ids.append(str(record.get("window_id", "")))
		room_window_panels[room_id] = room_panel_ids
		skyscraper_awning_window_open_states[window_index] = false
		skyscraper_awning_window_progress[window_index] = 0.0

	var missing_room_ids: Array[String] = []
	var minimum_panels_per_room := 1000000
	var maximum_panels_per_room := 0
	for room_record in room_door_data:
		var validation_room_id := str(room_record.get("room_id", ""))
		var room_panel_count := int(room_window_counts.get(validation_room_id, 0))
		minimum_panels_per_room = mini(minimum_panels_per_room, room_panel_count)
		maximum_panels_per_room = maxi(maximum_panels_per_room, room_panel_count)
		if room_panel_count < 1 or room_panel_count > 3:
			missing_room_ids.append(validation_room_id)
	building.set_meta("skyscraper_awning_window_room_coverage_complete", missing_room_ids.is_empty() and room_window_counts.size() == room_door_data.size())
	building.set_meta("skyscraper_awning_window_missing_rooms", missing_room_ids)
	building.set_meta("skyscraper_awning_window_room_panel_counts", room_window_counts)
	building.set_meta("skyscraper_awning_window_room_panel_ids", room_window_panels)
	building.set_meta("skyscraper_awning_window_minimum_panels_per_room", minimum_panels_per_room if minimum_panels_per_room != 1000000 else 0)
	building.set_meta("skyscraper_awning_window_maximum_panels_per_room", maximum_panels_per_room)
	building.set_meta("skyscraper_awning_window_count", skyscraper_awning_window_data.size())
	building.set_meta("window_openable_count", skyscraper_awning_window_data.size())
	building.set_meta("openable_window_system_enabled", missing_room_ids.is_empty())
	building.set_meta("window_operability_style", "top_hung_outward_opening_awning")
	building.set_meta("window_room_ownership_enforced", true)
	building.set_meta("window_room_coverage_complete", missing_room_ids.is_empty() and room_window_counts.size() == room_door_data.size())
	building.set_meta("window_room_owner_count", room_window_counts.size())
	building.set_meta("window_room_minimum_windows_per_room", minimum_panels_per_room if minimum_panels_per_room != 1000000 else 0)
	building.set_meta("window_interior_handle_count", skyscraper_awning_window_data.size())
	building.set_meta("window_interior_hardware_only", true)
	building.set_meta("window_closed_exterior_visual_difference", 0.0)
	building.set_meta("window_closed_glass_material_shared_with_curtainwall", true)
	building.set_meta("window_collision_shape_count", skyscraper_awning_window_collision_shapes.size())
	building.set_meta("window_interaction_shape_count", skyscraper_awning_window_interaction_shapes.size())
	building.set_meta("window_panel_render_batch_count", 1)
	building.set_meta("window_handle_render_batch_count", 1)
	if not missing_room_ids.is_empty():
		push_error("[TestFactory] Every skyscraper room must own one to three operable awning windows. Missing or invalid rooms: %s" % ", ".join(missing_room_ids))


func _update_skyscraper_awning_window_collision(window_index: int) -> void:
	if window_index < 0 or window_index >= skyscraper_awning_window_transforms.size():
		return
	var record: Dictionary = skyscraper_awning_window_data[window_index]
	var panel_transform: Transform3D = skyscraper_awning_window_transforms[window_index]
	var height := float(record.get("height", SKYSCRAPER_AWNING_WINDOW_HEIGHT_METRES))
	var center_offset := Transform3D(Basis.IDENTITY, Vector3(0.0, -height * 0.5, 0.0))
	if window_index < skyscraper_awning_window_collision_shapes.size():
		var physical_shape := skyscraper_awning_window_collision_shapes[window_index]
		if is_instance_valid(physical_shape):
			physical_shape.transform = panel_transform * center_offset
	if window_index < skyscraper_awning_window_interaction_shapes.size():
		var interaction_shape := skyscraper_awning_window_interaction_shapes[window_index]
		if is_instance_valid(interaction_shape):
			interaction_shape.transform = panel_transform * Transform3D(
				Basis.IDENTITY, Vector3(0.0, -height * 0.5, -SKYSCRAPER_AWNING_WINDOW_INTERACTION_INSET_METRES)
			)




func _set_skyscraper_awning_window_progress(progress: float, window_index: int) -> void:
	if window_index < 0 or window_index >= skyscraper_awning_window_transforms.size():
		return
	var base_transform: Transform3D = skyscraper_awning_window_base_transforms[window_index]
	var clamped_progress := clampf(progress, 0.0, 1.0)
	var local_hinge_rotation := Basis(Vector3.RIGHT, -SKYSCRAPER_AWNING_WINDOW_MAX_OPEN_ANGLE * clamped_progress)
	var panel_transform := Transform3D(base_transform.basis * local_hinge_rotation, base_transform.origin)
	skyscraper_awning_window_transforms[window_index] = panel_transform
	if skyscraper_awning_window_glass_multimesh != null and skyscraper_awning_window_glass_multimesh.multimesh != null:
		skyscraper_awning_window_glass_multimesh.multimesh.set_instance_transform(window_index, panel_transform)
	if skyscraper_awning_window_hardware_multimesh != null and skyscraper_awning_window_hardware_multimesh.multimesh != null:
		skyscraper_awning_window_hardware_multimesh.multimesh.set_instance_transform(window_index, panel_transform)
	skyscraper_awning_window_progress[window_index] = clamped_progress
	_update_skyscraper_awning_window_collision(window_index)


func _set_skyscraper_awning_window_open(window_index: int, open: bool) -> void:
	if window_index < 0 or window_index >= skyscraper_awning_window_data.size():
		return
	var old_tween: Tween = skyscraper_awning_window_tweens.get(window_index)
	if old_tween != null and is_instance_valid(old_tween) and old_tween.is_running():
		old_tween.kill()
	skyscraper_awning_window_open_states[window_index] = open
	var current := float(skyscraper_awning_window_progress.get(window_index, 0.0))
	var target := 1.0 if open else 0.0
	var tween := create_tween()
	skyscraper_awning_window_tweens[window_index] = tween
	tween.tween_method(
		Callable(self, "_set_skyscraper_awning_window_progress").bind(window_index),
		current, target, SKYSCRAPER_AWNING_WINDOW_TRANSITION_SECONDS
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _get_skyscraper_curtainwall_openings(
	axis: int,
	balcony_door_centres: Array,
	has_entry_door: bool,
	has_elevator_door: bool
) -> Array[Dictionary]:
	var openings: Array[Dictionary] = []
	if axis == 0:
		for centre_value in balcony_door_centres:
			var centre := float(centre_value)
			openings.append({
				"start": centre - BALCONY_DOOR_WIDTH * 0.5,
				"finish": centre + BALCONY_DOOR_WIDTH * 0.5,
				"top": BALCONY_DOOR_HEIGHT,
				"kind": "balcony_door"
			})
		if has_entry_door:
			var entry_width := _get_front_entry_door_width()
			openings.append({
				"start": -entry_width * 0.5,
				"finish": entry_width * 0.5,
				"top": DOOR_HEIGHT,
				"kind": "main_entry"
			})
	elif axis == 1 and has_elevator_door:
		openings.append({
			"start": -ELEVATOR_DOOR_WIDTH * 0.5,
			"finish": ELEVATOR_DOOR_WIDTH * 0.5,
			"top": ELEVATOR_DOOR_HEIGHT,
			"kind": "elevator_landing"
		})
	openings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["start"]) < float(b["start"])
	)
	return openings


func _get_skyscraper_frame_spans(start: float, finish: float, openings: Array) -> Array[Vector2]:
	var spans: Array[Vector2] = []
	var cursor := start
	for opening in openings:
		var opening_start := clampf(float(opening.get("start", start)), start, finish)
		var opening_finish := clampf(float(opening.get("finish", finish)), start, finish)
		if opening_start > cursor + 0.025:
			spans.append(Vector2(cursor, opening_start))
		cursor = maxf(cursor, opening_finish)
	if cursor < finish - 0.025:
		spans.append(Vector2(cursor, finish))
	return spans

func _get_skyscraper_full_height_openings(axis: int, is_front: bool) -> Array[Dictionary]:
	var openings: Array[Dictionary] = []
	for floor_index in range(floor_count):
		var floor_y := float(floor_index) * FLOOR_TO_FLOOR_HEIGHT
		var balcony_centres: Array = _get_balcony_door_centers_for_floor(floor_index, is_front) if axis == 0 else []
		var floor_openings := _get_skyscraper_curtainwall_openings(
			axis,
			balcony_centres,
			axis == 0 and is_front and floor_index == 0,
			axis == 1
		)
		for opening in floor_openings:
			var absolute_opening: Dictionary = opening.duplicate()
			absolute_opening["bottom"] = floor_y + 0.015
			absolute_opening["top"] = floor_y + float(opening["top"])
			openings.append(absolute_opening)

		if axis == 0:
			var elevation := "front" if is_front else "rear"
			for awning_record in skyscraper_awning_window_data:
				if int(awning_record.get("floor_index", -1)) != floor_index or str(awning_record.get("elevation", "")) != elevation:
					continue
				var center_along := float(awning_record.get("center_along_wall", 0.0))
				var panel_width := float(awning_record.get("width", SKYSCRAPER_AWNING_WINDOW_WIDTH_METRES))
				openings.append({
					"start": center_along - panel_width * 0.5,
					"finish": center_along + panel_width * 0.5,
					"bottom": float(awning_record.get("bottom_y", floor_y)),
					"top": float(awning_record.get("top_y", floor_y)),
					"kind": "operable_curtainwall_grid_module"
				})
	return openings


func _append_skyscraper_structural_frame(
	frame_tool: SurfaceTool,
	glass_tool: SurfaceTool,
	unit_box: BoxMesh
) -> void:
	var half_width := building_size.x * 0.5
	var half_depth := building_size.y * 0.5
	var elevations: Array[Dictionary] = [
		{
			"axis": 0,
			"fixed_position": -half_depth,
			"start": -half_width,
			"finish": half_width,
			"openings": _get_skyscraper_full_height_openings(0, false)
		},
		{
			"axis": 0,
			"fixed_position": half_depth,
			"start": -half_width,
			"finish": half_width,
			"openings": _get_skyscraper_full_height_openings(0, true)
		},
		{
			"axis": 1,
			"fixed_position": -half_width,
			"start": -half_depth,
			"finish": half_depth,
			"openings": _get_skyscraper_full_height_openings(1, false)
		},
		{
			"axis": 1,
			"fixed_position": half_width,
			"start": -half_depth,
			"finish": half_depth,
			"openings": _get_skyscraper_full_height_openings(1, false)
		}
	]
	SkyscraperFacadeBuilder.append_facade(
		glass_tool,
		frame_tool,
		unit_box,
		building_size,
		float(floor_count) * FLOOR_TO_FLOOR_HEIGHT,
		elevations
	)


func _append_balcony_visuals(
	deck_tool: SurfaceTool,
	metal_tool: SurfaceTool,
	glass_tool: SurfaceTool,
	collision_tool: SurfaceTool,
	unit_box: BoxMesh
) -> void:
	for balcony in balcony_data:
		var center_x := float(balcony.get("center_along_wall", 0.0))
		var floor_y := float(balcony.get("floor_y", 0.0))
		var wall_z := float(balcony.get("fixed_wall_position", building_size.y * 0.5))
		var outward := signf(wall_z)
		var outer_z := wall_z + outward * (BALCONY_DEPTH - 0.08)
		var deck_center_z := wall_z + outward * (BALCONY_DEPTH * 0.5 - 0.015)
		var slab := Vector3(BALCONY_WIDTH, BALCONY_SLAB_THICKNESS, BALCONY_DEPTH)
		var deck_center := Vector3(center_x, floor_y - BALCONY_SLAB_THICKNESS * 0.5, deck_center_z)
		_append_box(deck_tool, unit_box, slab, deck_center)
		_append_box(collision_tool, unit_box, slab, deck_center)

		# Finished outer fascia and two understated cantilever brackets.
		var fascia := Vector3(BALCONY_WIDTH, 0.20, 0.11)
		var fascia_center := Vector3(center_x, floor_y - 0.10, outer_z)
		_append_box(deck_tool, unit_box, fascia, fascia_center)
		_append_box(collision_tool, unit_box, fascia, fascia_center)
		_append_box(deck_tool, unit_box, Vector3(BALCONY_WIDTH + 0.08, 0.035, 0.14),
			Vector3(center_x, floor_y - BALCONY_SLAB_THICKNESS - 0.025, outer_z))
		for bracket_side in [-1.0, 1.0]:
			var bracket_x: float = center_x + float(bracket_side) * (BALCONY_WIDTH * 0.32)
			var bracket_center := Vector3(bracket_x, floor_y - 0.30, wall_z + outward * BALCONY_DEPTH * 0.46)
			_append_box(metal_tool, unit_box, Vector3(0.12, 0.15, BALCONY_DEPTH * 0.76), bracket_center)

		# Low-profile glass balustrade with a satin-metal base channel and cap rail.
		var rail_center_y := floor_y + BALCONY_RAILING_HEIGHT
		var glass_center_y := floor_y + BALCONY_GLASS_BOTTOM + BALCONY_GLASS_HEIGHT * 0.5
		var outer_rail_z := outer_z
		var front_panel_width := (BALCONY_WIDTH - 0.28) * 0.5
		var front_panel_center_offset := (front_panel_width * 0.5) + 0.035
		for panel_side in [-1.0, 1.0]:
			var panel_center_x: float = center_x + float(panel_side) * front_panel_center_offset
			var front_glass := Vector3(front_panel_width, BALCONY_GLASS_HEIGHT, 0.045)
			var front_glass_center := Vector3(panel_center_x, glass_center_y, outer_rail_z)
			SkyscraperFacadeBuilder.append_planar_glass_panel(
				glass_tool,
				front_glass_center + Vector3(0.0, 0.0, outward * front_glass.z * 0.5),
				Vector3.RIGHT, front_glass.x, front_glass.y, Vector3(0.0, 0.0, outward)
			)
			_append_box(collision_tool, unit_box, front_glass, front_glass_center)
			var side_glass := Vector3(0.045, BALCONY_GLASS_HEIGHT, BALCONY_DEPTH - 0.20)
			var side_center := Vector3(
				center_x + panel_side * (BALCONY_WIDTH * 0.5 - 0.045),
				glass_center_y,
				wall_z + outward * (BALCONY_DEPTH * 0.5 - 0.04)
			)
			SkyscraperFacadeBuilder.append_planar_glass_panel(
				glass_tool,
				side_center + Vector3(panel_side * side_glass.x * 0.5, 0.0, 0.0),
				Vector3(0.0, 0.0, -panel_side), side_glass.z, side_glass.y,
				Vector3(panel_side, 0.0, 0.0)
			)
			_append_box(collision_tool, unit_box, side_glass, side_center)

		_append_box(metal_tool, unit_box, Vector3(BALCONY_WIDTH + 0.10, 0.075, 0.085),
			Vector3(center_x, rail_center_y, outer_rail_z))
		_append_box(metal_tool, unit_box, Vector3(BALCONY_WIDTH - 0.04, 0.055, 0.07),
			Vector3(center_x, floor_y + BALCONY_GLASS_BOTTOM - 0.015, outer_rail_z))
		_append_box(collision_tool, unit_box, Vector3(BALCONY_WIDTH + 0.10, 0.075, 0.085),
			Vector3(center_x, rail_center_y, outer_rail_z))
		for post_side in [-1.0, 0.0, 1.0]:
			var post_center := Vector3(
				center_x + post_side * (BALCONY_WIDTH * 0.5 - 0.04),
				floor_y + BALCONY_RAILING_HEIGHT * 0.5,
				outer_rail_z
			)
			if is_zero_approx(post_side):
				post_center.x = center_x
			var post_size := Vector3(BALCONY_RAIL_POST_WIDTH, BALCONY_RAILING_HEIGHT, BALCONY_RAIL_POST_WIDTH)
			_append_box(metal_tool, unit_box, post_size, post_center)
			_append_box(collision_tool, unit_box, post_size, post_center)
		for side in [-1.0, 1.0]:
			var side_x: float = center_x + float(side) * (BALCONY_WIDTH * 0.5 - 0.045)
			var side_rail := Vector3(0.075, 0.075, BALCONY_DEPTH - 0.12)
			var side_rail_center := Vector3(
				side_x,
				rail_center_y,
				wall_z + outward * (BALCONY_DEPTH * 0.5 - 0.02)
			)
			_append_box(metal_tool, unit_box, side_rail, side_rail_center)
			_append_box(collision_tool, unit_box, side_rail, side_rail_center)

		# Door surround and flush threshold finish the access opening.
		var door_frame_z := wall_z + outward * (WALL_THICKNESS * 0.5 + 0.075)
		for jamb_side in [-1.0, 1.0]:
			_append_box(metal_tool, unit_box, Vector3(0.075, BALCONY_DOOR_HEIGHT, 0.10),
				Vector3(center_x + jamb_side * BALCONY_DOOR_WIDTH * 0.5, floor_y + BALCONY_DOOR_HEIGHT * 0.5, door_frame_z))
		_append_box(metal_tool, unit_box, Vector3(BALCONY_DOOR_WIDTH + 0.08, 0.075, 0.10),
			Vector3(center_x, floor_y + BALCONY_DOOR_HEIGHT, door_frame_z))
		_append_box(metal_tool, unit_box, Vector3(BALCONY_DOOR_WIDTH, 0.035, 0.24),
			Vector3(center_x, floor_y + 0.02, door_frame_z))
		for track_side in [-1.0, 1.0]:
			var track_z: float = door_frame_z + outward * float(track_side) * BALCONY_DOOR_TRACK_OFFSET
			_append_box(metal_tool, unit_box, Vector3(BALCONY_DOOR_WIDTH + 0.06, 0.026, 0.045),
				Vector3(center_x, floor_y + 0.048, track_z))
			_append_box(metal_tool, unit_box, Vector3(BALCONY_DOOR_WIDTH + 0.06, 0.035, 0.045),
				Vector3(center_x, floor_y + BALCONY_DOOR_HEIGHT - 0.055, track_z))


func _append_axis_box(
	tool: SurfaceTool, unit_box: BoxMesh, axis: int, fixed_position: float,
	start: float, finish: float, height: float, center_y: float, thickness: float,
	vertical_offset: float = 0.0
) -> void:
	if finish <= start or height <= 0.0:
		return
	if axis == 0:
		_append_box(tool, unit_box, Vector3(finish - start, height, thickness),
			Vector3((start + finish) * 0.5, center_y + vertical_offset, fixed_position))
	else:
		_append_box(tool, unit_box, Vector3(thickness, height, finish - start),
			Vector3(fixed_position, center_y + vertical_offset, (start + finish) * 0.5))


func _append_interior_facade_cladding(
	tool: SurfaceTool,
	unit_box: BoxMesh,
	axis: int,
	fixed_position: float,
	start: float,
	finish: float,
	window_centers: Array,
	has_entry_door: bool,
	entry_door_center: float,
	floor_y: float,
	has_elevator_door: bool = false,
	balcony_door_centers: Array = []
) -> int:
	var openings: Array[Dictionary] = []
	for center_value in window_centers:
		var center := float(center_value)
		var opening_width := _get_window_opening_width(axis, roundi(floor_y / FLOOR_TO_FLOOR_HEIGHT), center)
		openings.append({
			"start": center - opening_width * 0.5,
			"finish": center + opening_width * 0.5,
			"kind": "window"
		})
	if has_entry_door:
		var entry_width := _get_front_entry_door_width()
		openings.append({
			"start": entry_door_center - entry_width * 0.5,
			"finish": entry_door_center + entry_width * 0.5,
			"kind": "door"
		})
	if has_elevator_door:
		openings.append({
			"start": -ELEVATOR_DOOR_WIDTH * 0.5,
			"finish": ELEVATOR_DOOR_WIDTH * 0.5,
			"kind": "elevator"
		})
	for center_value in balcony_door_centers:
		var center := float(center_value)
		openings.append({
			"start": center - BALCONY_DOOR_WIDTH * 0.5,
			"finish": center + BALCONY_DOOR_WIDTH * 0.5,
			"kind": "balcony_door"
		})
	openings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["start"]) < float(b["start"])
	)

	# The finish sits just inside the structural wall, on the room-facing side.
	var inside_direction := 1.0 if fixed_position < 0.0 else -1.0
	var cladding_center := fixed_position + inside_direction * (
		WALL_THICKNESS * 0.5 + INTERIOR_WALL_CLADDING_THICKNESS * 0.5
	)
	var wall_base_y := floor_y - FLOOR_BASE_EMBED_DEPTH
	var cursor := start
	var panel_count := 0

	for opening in openings:
		var opening_start := maxf(float(opening["start"]), start)
		var opening_finish := minf(float(opening["finish"]), finish)
		if opening_finish <= opening_start:
			continue
		if opening_start > cursor:
			_append_axis_box(tool, unit_box, axis, cladding_center, cursor, opening_start,
				WALL_HEIGHT, WALL_HEIGHT * 0.5, INTERIOR_WALL_CLADDING_THICKNESS, wall_base_y)
			panel_count += 1

		if str(opening["kind"]) == "window":
			_append_axis_box(tool, unit_box, axis, cladding_center, opening_start, opening_finish,
				WINDOW_BOTTOM, WINDOW_BOTTOM * 0.5, INTERIOR_WALL_CLADDING_THICKNESS, wall_base_y)
			panel_count += 1
			var header_height := WALL_HEIGHT - WINDOW_BOTTOM - WINDOW_HEIGHT
			if header_height > 0.0:
				var header_center_y := WINDOW_BOTTOM + WINDOW_HEIGHT + header_height * 0.5
				_append_axis_box(tool, unit_box, axis, cladding_center, opening_start, opening_finish,
					header_height, header_center_y, INTERIOR_WALL_CLADDING_THICKNESS, wall_base_y)
				panel_count += 1
		elif str(opening["kind"]) == "elevator":
			var elevator_header_height := WALL_HEIGHT - ELEVATOR_DOOR_HEIGHT
			if elevator_header_height > 0.0:
				var elevator_header_center_y := ELEVATOR_DOOR_HEIGHT + elevator_header_height * 0.5
				_append_axis_box(tool, unit_box, axis, cladding_center, opening_start, opening_finish,
					elevator_header_height, elevator_header_center_y, INTERIOR_WALL_CLADDING_THICKNESS, wall_base_y)
				panel_count += 1
		elif str(opening["kind"]) == "balcony_door":
			var balcony_header_height := WALL_HEIGHT - BALCONY_DOOR_HEIGHT
			if balcony_header_height > 0.0:
				var balcony_header_center_y := BALCONY_DOOR_HEIGHT + balcony_header_height * 0.5
				_append_axis_box(tool, unit_box, axis, cladding_center, opening_start, opening_finish,
					balcony_header_height, balcony_header_center_y, INTERIOR_WALL_CLADDING_THICKNESS, wall_base_y)
				panel_count += 1
		else:
			var header_height := WALL_HEIGHT - DOOR_HEIGHT
			if header_height > 0.0:
				var header_center_y := DOOR_HEIGHT + header_height * 0.5
				_append_axis_box(tool, unit_box, axis, cladding_center, opening_start, opening_finish,
					header_height, header_center_y, INTERIOR_WALL_CLADDING_THICKNESS, wall_base_y)
				panel_count += 1
		cursor = maxf(cursor, opening_finish)

	if cursor < finish:
		_append_axis_box(tool, unit_box, axis, cladding_center, cursor, finish,
			WALL_HEIGHT, WALL_HEIGHT * 0.5, INTERIOR_WALL_CLADDING_THICKNESS, wall_base_y)
		panel_count += 1
	return panel_count



func _append_opening_wall(
	tool: SurfaceTool, unit_box: BoxMesh, axis: int, fixed_position: float,
	start: float, finish: float, window_centers: Array, has_entry_door: bool = false,
	entry_door_center: float = 0.0, wall_height: float = WALL_HEIGHT, floor_y: float = 0.0,
	has_elevator_door: bool = false, balcony_door_centers: Array = [],
	has_stair_door: bool = false
) -> void:
	var openings: Array[Dictionary] = []
	for center_value in window_centers:
		var center := float(center_value)
		var opening_width := _get_window_opening_width(axis, roundi(floor_y / FLOOR_TO_FLOOR_HEIGHT), center)
		openings.append({
			"start": center - opening_width * 0.5,
			"finish": center + opening_width * 0.5,
			"kind": "window",
			"priority": 3
		})
	if has_entry_door:
		var entry_width := _get_front_entry_door_width()
		openings.append({
			"start": entry_door_center - entry_width * 0.5,
			"finish": entry_door_center + entry_width * 0.5,
			"kind": "door",
			"priority": 0
		})
	if has_elevator_door:
		openings.append({
			"start": -ELEVATOR_DOOR_WIDTH * 0.5,
			"finish": ELEVATOR_DOOR_WIDTH * 0.5,
			"kind": "elevator",
			"priority": 1
		})
	if has_stair_door:
		openings.append({
			"start": -ELEVATOR_DOOR_WIDTH * 0.5,
			"finish": ELEVATOR_DOOR_WIDTH * 0.5,
			"kind": "stair",
			"priority": 1
		})
	for center_value in balcony_door_centers:
		var center := float(center_value)
		openings.append({
			"start": center - BALCONY_DOOR_WIDTH * 0.5,
			"finish": center + BALCONY_DOOR_WIDTH * 0.5,
			"kind": "balcony_door",
			"priority": 2
		})

	# Openings are resolved before wall subtraction. Structural doors take
	# priority; a lower-priority window is never allowed to merge with them.
	openings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var priority_a := int(a["priority"])
		var priority_b := int(b["priority"])
		if priority_a != priority_b:
			return priority_a < priority_b
		return float(a["start"]) < float(b["start"])
	)
	var accepted_openings: Array[Dictionary] = []
	for opening in openings:
		var opening_start := float(opening["start"])
		var opening_finish := float(opening["finish"])
		if opening_start < start or opening_finish > finish or opening_finish - opening_start <= 0.02:
			continue
		var overlaps_existing := false
		for existing in accepted_openings:
			if (
				opening_start < float(existing["finish"]) + 0.03
				and opening_finish > float(existing["start"]) - 0.03
			):
				overlaps_existing = true
				break
		if not overlaps_existing:
			accepted_openings.append(opening.duplicate())

	accepted_openings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["start"]) < float(b["start"])
	)
	var cursor := start
	for opening in accepted_openings:
		var opening_start := float(opening["start"])
		var opening_finish := float(opening["finish"])
		if opening_start > cursor:
			_append_axis_box(tool, unit_box, axis, fixed_position, cursor, opening_start,
				wall_height, wall_height * 0.5, WALL_THICKNESS, floor_y)
		var opening_kind := str(opening["kind"])
		var header_height := 0.0
		var header_center_y := 0.0
		if opening_kind == "window":
			_append_axis_box(tool, unit_box, axis, fixed_position, opening_start, opening_finish,
				WINDOW_BOTTOM, WINDOW_BOTTOM * 0.5, WALL_THICKNESS, floor_y)
			header_height = wall_height - WINDOW_BOTTOM - WINDOW_HEIGHT
			header_center_y = WINDOW_BOTTOM + WINDOW_HEIGHT + header_height * 0.5
		elif opening_kind == "elevator":
			header_height = wall_height - ELEVATOR_DOOR_HEIGHT
			header_center_y = ELEVATOR_DOOR_HEIGHT + header_height * 0.5
		elif opening_kind == "stair":
			header_height = wall_height - DOOR_HEIGHT
			header_center_y = DOOR_HEIGHT + header_height * 0.5
		elif opening_kind == "balcony_door":
			header_height = wall_height - BALCONY_DOOR_HEIGHT
			header_center_y = BALCONY_DOOR_HEIGHT + header_height * 0.5
		else:
			header_height = wall_height - DOOR_HEIGHT
			header_center_y = DOOR_HEIGHT + header_height * 0.5
		if header_height > 0.02:
			_append_axis_box(tool, unit_box, axis, fixed_position, opening_start, opening_finish,
				header_height, header_center_y, WALL_THICKNESS, floor_y)
		cursor = maxf(cursor, opening_finish)
	if cursor < finish:
		_append_axis_box(tool, unit_box, axis, fixed_position, cursor, finish,
			wall_height, wall_height * 0.5, WALL_THICKNESS, floor_y)

func _append_partition_with_door_and_passage_openings(
	tool: SurfaceTool,
	unit_box: BoxMesh,
	axis: int,
	fixed_position: float,
	start: float,
	finish: float,
	door_openings: Array[Vector2],
	passage_openings: Array[Vector2],
	wall_height: float,
	door_height: float,
	thickness: float,
	vertical_offset: float = 0.0
) -> void:
	var opening_records: Array[Dictionary] = []
	for opening in passage_openings:
		opening_records.append({"start": opening.x, "finish": opening.y, "kind": "passage", "priority": 0})
	for opening in door_openings:
		opening_records.append({"start": opening.x, "finish": opening.y, "kind": "door", "priority": 1})
	opening_records.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var start_a := float(a["start"])
		var start_b := float(b["start"])
		if not is_equal_approx(start_a, start_b):
			return start_a < start_b
		return int(a["priority"]) < int(b["priority"])
	)

	var cursor := start
	for opening in opening_records:
		var opening_start := clampf(float(opening["start"]), start, finish)
		var opening_finish := clampf(float(opening["finish"]), start, finish)
		if opening_finish <= cursor or opening_finish <= opening_start:
			continue
		opening_start = maxf(opening_start, cursor)
		if opening_start > cursor:
			_append_axis_box(tool, unit_box, axis, fixed_position, cursor, opening_start,
				wall_height, wall_height * 0.5, thickness, vertical_offset)
		if str(opening["kind"]) == "door":
			var header_height := maxf(0.0, wall_height - door_height)
			if header_height > 0.02:
				_append_axis_box(tool, unit_box, axis, fixed_position, opening_start, opening_finish,
					header_height, door_height + header_height * 0.5, thickness, vertical_offset)
		cursor = maxf(cursor, opening_finish)
	if cursor < finish:
		_append_axis_box(tool, unit_box, axis, fixed_position, cursor, finish,
			wall_height, wall_height * 0.5, thickness, vertical_offset)

func _append_partition_with_full_height_openings(
	tool: SurfaceTool,
	unit_box: BoxMesh,
	axis: int,
	fixed_position: float,
	start: float,
	finish: float,
	openings: Array[Vector2],
	wall_height: float,
	thickness: float,
	vertical_offset: float = 0.0
) -> void:
	var sorted_openings := openings.duplicate()
	sorted_openings.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var cursor := start
	for opening in sorted_openings:
		var opening_start := clampf(opening.x, start, finish)
		var opening_finish := clampf(opening.y, start, finish)
		if opening_finish <= opening_start or opening_finish <= cursor:
			continue
		if opening_start > cursor:
			_append_axis_box(tool, unit_box, axis, fixed_position, cursor, opening_start,
				wall_height, wall_height * 0.5, thickness, vertical_offset)
		cursor = maxf(cursor, opening_finish)
	if cursor < finish:
		_append_axis_box(tool, unit_box, axis, fixed_position, cursor, finish,
			wall_height, wall_height * 0.5, thickness, vertical_offset)

func _append_partition_with_doors(
	tool: SurfaceTool, unit_box: BoxMesh, axis: int, fixed_position: float,
	start: float, finish: float, door_centers: Array, door_width: float,
	wall_height: float, door_height: float, thickness: float, vertical_offset: float = 0.0
) -> void:
	var centers: Array[float] = []
	for value in door_centers:
		centers.append(float(value))
	centers.sort()
	var cursor := start
	for center in centers:
		var opening_start := center - door_width * 0.5
		var opening_finish := center + door_width * 0.5
		if opening_start > cursor:
			_append_axis_box(tool, unit_box, axis, fixed_position, cursor, opening_start,
				wall_height, wall_height * 0.5, thickness, vertical_offset)
		var header_height := wall_height - door_height
		_append_axis_box(tool, unit_box, axis, fixed_position, opening_start, opening_finish,
			header_height, door_height + header_height * 0.5, thickness, vertical_offset)
		cursor = opening_finish
	if cursor < finish:
		_append_axis_box(tool, unit_box, axis, fixed_position, cursor, finish,
			wall_height, wall_height * 0.5, thickness, vertical_offset)


func _build_character() -> void:
	player = CharacterBody3D.new()
	player.name = "PlayerCharacter"
	player.position = Vector3(0.0, 0.0, _get_building_front_edge_metres() + 6.0)
	player.collision_layer = 1
	player.collision_mask = 1
	player.floor_snap_length = 0.28
	player.safe_margin = 0.06
	player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	player.set_meta("motion_model", "continuous_velocity")
	player.set_meta("motion_animation_drives_translation", false)
	player.set_meta("walk_speed_max_metres_per_second", WALK_SPEED_MAX)
	player.set_meta("run_speed_max_metres_per_second", RUN_SPEED_MAX)
	player.set_meta("sprint_control", "tap_run_button_to_toggle_or_hold_left_shift")
	player.set_meta("jump_control", "tap_when_grounded")
	player.set_meta("bend_control", "tap_to_toggle_lower_stance")
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.29
	capsule.height = STANDING_CAPSULE_HEIGHT
	player_collision_shape = CollisionShape3D.new()
	player_collision_shape.name = "Humanoid_Collision"
	player_collision_shape.shape = capsule
	player_collision_shape.position.y = STANDING_CAPSULE_HEIGHT * 0.5
	player.add_child(player_collision_shape)
	add_child(player)
	player.get_global_transform_interpolated()
	player.reset_physics_interpolation()


func _build_camera() -> void:
	player_camera = Camera3D.new()
	player_camera.name = "CharacterViewCamera"
	player_camera.fov = 78.0
	player_camera.near = 0.08
	player_camera.far = maxf(180.0, map_size.length())
	player_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(player_camera)
	player_camera.make_current()
	_build_interaction_proximity_sensor()


func _build_interaction_proximity_sensor() -> void:
	# A compact spherical detector follows the first-person camera. Its radius is
	# also enforced by the ray query, so an object cannot be triggered through distance.
	interaction_proximity_sensor = Area3D.new()
	interaction_proximity_sensor.name = "InteractionProximitySensor"
	interaction_proximity_sensor.collision_layer = 0
	interaction_proximity_sensor.collision_mask = WORLD_INTERACTION_COLLISION_LAYER
	interaction_proximity_sensor.monitoring = true
	interaction_proximity_sensor.monitorable = false
	interaction_proximity_sensor.set_meta("sensor_profile", "camera_centered_spherical_world_interaction_range")
	interaction_proximity_sensor.set_meta("interaction_radius_metres", DOOR_INTERACTION_RADIUS)
	var sensor_shape := CollisionShape3D.new()
	sensor_shape.name = "InteractionProximityShape"
	var sensor_sphere := SphereShape3D.new()
	sensor_sphere.radius = DOOR_INTERACTION_RADIUS
	sensor_shape.shape = sensor_sphere
	interaction_proximity_sensor.add_child(sensor_shape)
	player_camera.add_child(interaction_proximity_sensor)


func _build_interface() -> void:
	var layer := CanvasLayer.new()
	layer.name = "TestFactoryInterface"
	layer.layer = 30
	add_child(layer)
	var root := Control.new()
	root.name = "TestFactoryOverlay"
	factory_interface_root = root
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var back := _make_button("‹  BACK", Vector2(16.0, 14.0), Vector2(108.0, 44.0))
	back.name = "TestFactoryBackButton"
	back.pressed.connect(_on_back_pressed)
	root.add_child(back)

	var building_worksite_button := _make_button("BUILDING WORKSITE", Vector2.ZERO, Vector2(190.0, 44.0))
	building_worksite_button.name = "TestFactoryBuildingWorksiteButton"
	building_worksite_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	building_worksite_button.offset_left = -206.0
	building_worksite_button.offset_top = 14.0
	building_worksite_button.offset_right = -16.0
	building_worksite_button.offset_bottom = 58.0
	building_worksite_button.set_meta("opens_building_worksite", true)
	building_worksite_button.pressed.connect(_open_building_worksite)
	root.add_child(building_worksite_button)

	var heading := Label.new()
	heading.name = "TestFactoryHeading"
	var body_label := "SKYSCRAPER BODY" if building_body_type == "Skyscraper Body" else "CONVENTIONAL BODY"
	heading.text = "TEST FACTORY  |  " + body_label
	heading.position = Vector2(16.0, 68.0)
	heading.add_theme_font_size_override("font_size", 13)
	heading.add_theme_color_override("font_color", Color.WHITE)
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(heading)

	factory_details_label = Label.new()
	factory_details_label.name = "TestFactoryDetails"
	factory_details_label.text = "%s     TEXTURES: 0     FURNITURE: 0" % _get_factory_facade_component_label()
	factory_details_label.position = Vector2(17.0, 91.0)
	factory_details_label.add_theme_font_size_override("font_size", 10)
	factory_details_label.add_theme_color_override("font_color", Color("#D4D4D4"))
	factory_details_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(factory_details_label)

	movement_diagnostics_label = Label.new()
	movement_diagnostics_label.name = "MovementDiagnostics"
	movement_diagnostics_label.text = "INPUT 0.00  TARGET 0.00 m/s\nVELOCITY 0.00  DISPLACEMENT 0.00 m/s"
	movement_diagnostics_label.position = Vector2(16.0, 112.0)
	movement_diagnostics_label.add_theme_font_size_override("font_size", 9)
	movement_diagnostics_label.add_theme_color_override("font_color", Color("#A8F0C6"))
	movement_diagnostics_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(movement_diagnostics_label)

	var hint := Label.new()
	hint.name = "TestFactoryViewHint"
	hint.text = "LOOK AT NEARBY COMPONENTS TO INTERACT     DRAG RIGHT SIDE: LOOK"
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position = Vector2(18.0, -24.0)
	hint.add_theme_font_size_override("font_size", 9)
	hint.add_theme_color_override("font_color", Color.WHITE)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint)

	movement_joystick = JoystickScript.new() as Control
	movement_joystick.name = "MovementJoystick"
	movement_joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	movement_joystick.offset_left = 22.0
	movement_joystick.offset_top = -257.2
	movement_joystick.offset_right = 257.2
	movement_joystick.offset_bottom = -22.0
	movement_joystick.custom_minimum_size = Vector2(235.2, 235.2)
	root.add_child(movement_joystick)

	# Tap once to enable sprint; tap again to switch sprint off.
	var run_button := _make_button("RUN", Vector2(270.0, -198.0), Vector2(82.0, 82.0))
	run_button.name = "TestFactoryRunButton"
	run_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	run_button.offset_left = 270.0
	run_button.offset_top = -198.0
	run_button.offset_right = 352.0
	run_button.offset_bottom = -116.0
	run_button.custom_minimum_size = Vector2(82.0, 82.0)
	run_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	run_button.tooltip_text = "Tap to toggle running on/off"
	run_button.toggle_mode = true
	run_button.set_meta("tap_to_toggle_sprint", true)
	run_button.set_meta("round_action_button", true)
	run_button.set_meta("control_side", "left")
	run_button.set_meta("sprint_speed_max_metres_per_second", RUN_SPEED_MAX)
	run_button.add_theme_font_size_override("font_size", 11)
	run_button.add_theme_color_override("font_color", Color.WHITE)
	run_button.add_theme_color_override("font_pressed_color", Color.WHITE)
	run_button.add_theme_stylebox_override("normal", _make_round_button_style(Color("#173B42")))
	run_button.add_theme_stylebox_override("hover", _make_round_button_style(Color("#24515A")))
	run_button.add_theme_stylebox_override("pressed", _make_round_button_style(Color("#28745F")))
	run_button.toggled.connect(_set_sprint_pressed)
	root.add_child(run_button)

	# Jump and Bend stay beside RUN in the left-side movement-control cluster.
	jump_button = _make_movement_action_button(
		"JUMP", "TestFactoryJumpButton", -290.0, "Tap to jump while grounded"
	)
	jump_button.set_meta("jump_impulse_metres_per_second", JUMP_VELOCITY)
	jump_button.pressed.connect(_request_jump)
	root.add_child(jump_button)

	bend_button = _make_movement_action_button(
		"BEND", "TestFactoryBendButton", -106.0, "Tap to bend; tap again to stand"
	)
	bend_button.toggle_mode = true
	bend_button.set_meta("tap_to_toggle_bend", true)
	bend_button.toggled.connect(_set_bend_pressed)
	root.add_child(bend_button)

	world_interaction_button = Button.new()
	world_interaction_button.name = "WorldInteractionButton"
	world_interaction_button.text = ""
	world_interaction_button.visible = false
	world_interaction_button.focus_mode = Control.FOCUS_NONE
	world_interaction_button.mouse_filter = Control.MOUSE_FILTER_STOP
	world_interaction_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	world_interaction_button.custom_minimum_size = Vector2(82.0, 82.0)
	world_interaction_button.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	world_interaction_button.offset_left = -106.0
	world_interaction_button.offset_right = -24.0
	world_interaction_button.offset_top = 42.0
	world_interaction_button.offset_bottom = 124.0
	world_interaction_button.add_theme_font_size_override("font_size", 11)
	world_interaction_button.add_theme_color_override("font_color", Color.WHITE)
	world_interaction_button.add_theme_color_override("font_pressed_color", Color.WHITE)
	world_interaction_button.add_theme_stylebox_override("normal", _make_round_button_style(Color("#173B42")))
	world_interaction_button.add_theme_stylebox_override("hover", _make_round_button_style(Color("#24515A")))
	world_interaction_button.add_theme_stylebox_override("pressed", _make_round_button_style(Color("#28745F")))
	world_interaction_button.set_meta("contextual_interaction_button", true)
	world_interaction_button.set_meta("control_side", "right")
	world_interaction_button.set_meta("short_action_labels_only", true)
	world_interaction_button.set_meta("round_action_button", true)
	world_interaction_button.set_meta("matches_movement_action_button_size", true)
	world_interaction_button.set_meta("visible_only_when_near_and_looking", true)
	root.add_child(world_interaction_button)

	world_interaction_manager = WorldInteractionManagerScript.new() as Node
	world_interaction_manager.name = "WorldInteractionManager"
	world_interaction_manager.set_meta("single_active_context_action", true)
	add_child(world_interaction_manager)
	world_interaction_manager.call(
		"configure",
		player_camera,
		player,
		world_interaction_button,
		Callable(self, "_get_world_interaction_action"),
		Callable(self, "_handle_world_component_interaction"),
		DOOR_INTERACTION_RADIUS,
		WORLD_INTERACTION_COLLISION_LAYER,
		1
	)
	_build_elevator_selection_overlay(root)


func _build_elevator_selection_overlay(root: Control) -> void:
	elevator_selection_overlay_parent = root
	elevator_selection_overlay = PanelContainer.new()
	elevator_selection_overlay.name = "ElevatorFloorSelectionOverlay"
	elevator_selection_overlay.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	elevator_selection_overlay.offset_left = -226.0
	elevator_selection_overlay.offset_right = -16.0
	elevator_selection_overlay.offset_top = -166.0
	elevator_selection_overlay.offset_bottom = 166.0
	elevator_selection_overlay.custom_minimum_size = Vector2(210.0, 332.0)
	elevator_selection_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	elevator_selection_overlay.visible = false
	elevator_selection_overlay.set_meta("full_floor_selection_panel", true)
	elevator_selection_overlay.set_meta("floor_choice_count", floor_count)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#101B20")
	panel_style.border_color = Color("#829295")
	panel_style.border_width_top = 1
	panel_style.border_width_bottom = 1
	panel_style.border_width_left = 1
	panel_style.border_width_right = 1
	panel_style.corner_radius_top_left = 12
	panel_style.corner_radius_top_right = 12
	panel_style.corner_radius_bottom_left = 12
	panel_style.corner_radius_bottom_right = 12
	panel_style.content_margin_left = 10.0
	panel_style.content_margin_right = 10.0
	panel_style.content_margin_top = 10.0
	panel_style.content_margin_bottom = 10.0
	elevator_selection_overlay.add_theme_stylebox_override("panel", panel_style)
	root.add_child(elevator_selection_overlay)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	elevator_selection_overlay.add_child(content)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	content.add_child(header)

	var title := Label.new()
	title.text = "SELECT FLOOR"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color("#E7F1F0"))
	header.add_child(title)


	elevator_selection_status_label = Label.new()
	elevator_selection_status_label.name = "ElevatorFloorSelectionStatus"
	elevator_selection_status_label.text = "CURRENT: G"
	elevator_selection_status_label.add_theme_font_size_override("font_size", 10)
	elevator_selection_status_label.add_theme_color_override("font_color", Color("#9FE3D6"))
	content.add_child(elevator_selection_status_label)

	var floor_scroll := ScrollContainer.new()
	floor_scroll.name = "ElevatorFloorChoiceScroll"
	floor_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	floor_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	floor_scroll.custom_minimum_size.y = 150.0
	floor_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(floor_scroll)

	var floor_grid := GridContainer.new()
	floor_grid.name = "ElevatorFloorChoiceGrid"
	floor_grid.columns = 2
	floor_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	floor_grid.add_theme_constant_override("h_separation", 8)
	floor_grid.add_theme_constant_override("v_separation", 7)
	floor_scroll.add_child(floor_grid)

	for floor_index in range(floor_count):
		var floor_button := Button.new()
		var floor_label := "G" if floor_index == 0 else "%02d" % (floor_index + 1)
		floor_button.name = "ElevatorFloorChoice_%s" % floor_label
		floor_button.text = floor_label
		floor_button.custom_minimum_size = Vector2(82.0, 42.0)
		floor_button.focus_mode = Control.FOCUS_NONE
		floor_button.tooltip_text = "Ground floor" if floor_index == 0 else "Floor %d" % (floor_index + 1)
		floor_button.set_meta("floor_index", floor_index)
		floor_button.add_theme_font_size_override("font_size", 13)
		floor_button.add_theme_color_override("font_color", Color.WHITE)
		floor_button.add_theme_color_override("font_pressed_color", Color.WHITE)
		floor_button.add_theme_stylebox_override("normal", _make_floor_choice_style(Color("#173B42")))
		floor_button.add_theme_stylebox_override("hover", _make_floor_choice_style(Color("#24515A")))
		floor_button.add_theme_stylebox_override("pressed", _make_floor_choice_style(Color("#28745F")))
		floor_button.pressed.connect(_on_elevator_floor_choice_pressed.bind(floor_index))
		floor_grid.add_child(floor_button)


func _on_elevator_floor_choice_pressed(floor_index: int) -> void:
	if active_elevator_system_index >= 0 and active_elevator_system_index < elevator_systems.size():
		var selected_system := elevator_systems[active_elevator_system_index]
		if is_instance_valid(selected_system) and active_elevator_selection_index >= 0:
			selected_system.call("request_floor", active_elevator_selection_index, floor_index, true)
	_dismiss_elevator_selection()


func _dismiss_elevator_selection() -> void:
	elevator_selection_dismissed = true
	if is_instance_valid(elevator_selection_overlay):
		elevator_selection_overlay.visible = false


func _update_elevator_selection_overlay() -> void:
	if not is_instance_valid(elevator_selection_overlay) or not is_instance_valid(world_interaction_manager):
		return
	var target := world_interaction_manager.call("get_current_target") as Node
	if is_instance_valid(target) and str(target.get_meta("interaction_type", "")) == "elevator_floor_selector":
		var target_id := int(target.get_instance_id())
		if target_id != elevator_selection_target_id:
			elevator_selection_target_id = target_id
			elevator_selection_dismissed = false
		active_elevator_selection_index = int(target.get_meta("elevator_index", -1))
		active_elevator_system_index = _get_elevator_system_index_for_node(target)
		elevator_selection_overlay.visible = not elevator_selection_dismissed
		if elevator_selection_overlay.visible:
			if is_instance_valid(world_interaction_button):
				world_interaction_button.visible = false
			var current_floor := 0
			if active_elevator_system_index >= 0 and active_elevator_system_index < elevator_systems.size() and active_elevator_selection_index >= 0:
				var active_system := elevator_systems[active_elevator_system_index]
				if is_instance_valid(active_system):
					var state: Dictionary = active_system.call("get_elevator_state", active_elevator_selection_index)
					current_floor = int(state.get("current_floor", 0))
			elevator_selection_status_label.text = "CURRENT: %s" % ("G" if current_floor == 0 else "%02d" % (current_floor + 1))
		return
	elevator_selection_target_id = 0
	active_elevator_selection_index = -1
	active_elevator_system_index = -1
	elevator_selection_dismissed = false
	elevator_selection_overlay.visible = false


func _make_floor_choice_style(background_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background_color
	style.border_color = Color("#829295")
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_width_left = 1
	style.border_width_right = 1
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	return style


func _make_movement_action_button(
	caption: String,
	node_name: String,
	top_offset: float,
	hint: String
) -> Button:
	var button := _make_button(caption, Vector2.ZERO, Vector2(82.0, 82.0))
	button.name = node_name
	button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	button.offset_left = 270.0
	button.offset_top = top_offset
	button.offset_right = 352.0
	button.offset_bottom = top_offset + 82.0
	button.custom_minimum_size = Vector2(82.0, 82.0)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = hint
	button.set_meta("round_action_button", true)
	button.set_meta("control_side", "left")
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _make_round_button_style(Color("#173B42")))
	button.add_theme_stylebox_override("hover", _make_round_button_style(Color("#24515A")))
	button.add_theme_stylebox_override("pressed", _make_round_button_style(Color("#28745F")))
	return button


func _make_button(caption: String, button_position: Vector2, button_size: Vector2) -> Button:
	var button := Button.new()
	button.text = caption
	button.position = button_position
	button.size = button_size
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_theme_font_size_override("font_size", 11)
	return button


func _make_round_button_style(background_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background_color
	style.border_color = Color("#A9C7C7")
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_width_left = 2
	style.border_width_right = 2
	style.corner_radius_top_left = 48
	style.corner_radius_top_right = 48
	style.corner_radius_bottom_left = 48
	style.corner_radius_bottom_right = 48
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.25)
	style.shadow_size = 4
	return style


func _on_back_pressed() -> void:
	back_requested.emit()


func _on_building_worksite_create_requested(requested_configuration: Dictionary) -> void:
	if not is_instance_valid(building_engine):
		building_engine = BuildingEngineScript.new()
	var result: Dictionary = building_engine.call("apply_configuration", self, requested_configuration)
	if not bool(result.get("ok", false)):
		var error_message := str(result.get("error", "The selected building configuration could not be applied."))
		var diagnostic_log := str(result.get("debug_log", ""))
		if diagnostic_log.is_empty():
			diagnostic_log = "DIGITAL WORLD BUILDING CREATION DIAGNOSTICS\nFailure: " + error_message
			var target_failure := str(get_meta("last_build_configuration_failure", ""))
			if not target_failure.is_empty():
				diagnostic_log += "\n\nTEST FACTORY DIAGNOSTICS:\n" + target_failure
			var keys := requested_configuration.keys()
			keys.sort()
			for key in keys:
				diagnostic_log += "\nRequested %s: %s" % [str(key), str(requested_configuration[key])]
		if is_instance_valid(building_worksite) and building_worksite.has_method("show_creation_failure"):
			building_worksite.call("show_creation_failure", error_message, diagnostic_log)
		else:
			if is_instance_valid(confirm_modal):
				confirm_modal.call("show_notice", "BUILDING UPDATE FAILED", error_message)
			if is_instance_valid(building_worksite):
				building_worksite.call("set_creation_pending", false)
		return
	_close_building_worksite()


func _create_building_gradient_material(
	base_material: StandardMaterial3D,
	solid_color: Color,
	gradient_color: Color,
	gradient_direction: int
) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode diffuse_burley;
uniform vec4 solid_color : source_color = vec4(0.77, 0.76, 0.72, 1.0);
uniform vec4 gradient_color : source_color = vec4(0.33, 0.43, 1.0, 1.0);
uniform bool gradient_enabled = true;
uniform int gradient_direction : hint_range(0, 3) = 0;
uniform sampler2D surface_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_surface_texture = false;
uniform float surface_uv_scale = 1.0;
uniform float building_width = 48.0;
uniform float building_depth = 32.0;
uniform float building_height = 30.0;
uniform float surface_roughness = 0.9;
uniform float surface_metallic = 0.0;
uniform float surface_specular = 0.5;
varying vec3 local_surface_normal;
void vertex() {
	local_surface_normal = NORMAL;
}
void fragment() {
	float horizontal_extent = abs(local_surface_normal.x) > abs(local_surface_normal.z)
		? building_depth : building_width;
	vec2 p = vec2(
		UV.x / max(horizontal_extent, 0.001) + 0.5,
		UV.y / max(building_height, 0.001)
	);
	float t = clamp(p.y, 0.0, 1.0);
	if (gradient_direction == 1) {
		t = clamp(p.x, 0.0, 1.0);
	} else if (gradient_direction == 2) {
		t = clamp((p.x + p.y) * 0.5, 0.0, 1.0);
	} else if (gradient_direction == 3) {
		t = clamp(length((p - vec2(0.5)) * vec2(1.0, building_height / max(horizontal_extent, 0.001))) * 1.4142, 0.0, 1.0);
	}
	vec3 texture_detail = vec3(1.0);
	if (has_surface_texture) {
		texture_detail = texture(surface_texture, UV * surface_uv_scale).rgb;
	}
	vec3 selected_color = mix(solid_color.rgb, gradient_color.rgb, gradient_enabled ? t : 0.0);
	ALBEDO = selected_color * texture_detail;
	ROUGHNESS = surface_roughness;
	METALLIC = surface_metallic;
	SPECULAR = surface_specular;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("solid_color", solid_color)
	material.set_shader_parameter("gradient_color", gradient_color)
	material.set_shader_parameter("gradient_enabled", true)
	material.set_shader_parameter("gradient_direction", clampi(gradient_direction, 0, 3))
	material.set_shader_parameter("surface_texture", base_material.albedo_texture)
	material.set_shader_parameter("has_surface_texture", base_material.albedo_texture != null)
	material.set_shader_parameter("surface_uv_scale", base_material.uv1_scale.x)
	material.set_shader_parameter("building_width", building_size.x)
	material.set_shader_parameter("building_depth", building_size.y)
	material.set_shader_parameter("building_height", building_total_height)
	material.set_shader_parameter("surface_roughness", base_material.roughness)
	material.set_shader_parameter("surface_metallic", base_material.metallic)
	material.set_shader_parameter("surface_specular", 0.5)
	return material


func _apply_building_paint_visuals(
	building: Node3D,
	next_exterior_color: Color,
	next_interior_color: Color,
	next_exterior_gradient_enabled: bool = false,
	next_exterior_gradient_color: Color = Color("#536DFE"),
	next_exterior_gradient_direction: int = 0,
	next_interior_gradient_enabled: bool = false,
	next_interior_gradient_color: Color = Color("#536DFE"),
	next_interior_gradient_direction: int = 0,
	preserve_default_skyscraper_graphite: bool = false
) -> bool:
	if not is_instance_valid(building):
		return false
	var exterior_visual := building.find_child("TestBuildingMesh", true, false) as MeshInstance3D
	var interior_visual := building.find_child("TestBuildingInteriorWalls", true, false) as MeshInstance3D
	if not is_instance_valid(exterior_visual) or not is_instance_valid(interior_visual):
		return false
	var active_building_body_type := str(building.get_meta("building_body_type", building_body_type))
	var painted_surface_index := 2 if active_building_body_type == "Skyscraper Body" else 0
	var exterior_base_material := (
		_create_stage_5_2_graphite_facade_material()
		if active_building_body_type == "Skyscraper Body"
		else _create_stage_5_1_exterior_concrete_material()
	)
	# Graphite is the default structural finish. Once the player applies paint,
	# the selected solid color or gradient updates the structural frame while
	# the separate opaque vision-glass material remains unchanged.
	var applied_exterior_base_color := (
		Color("#0A1B2B")
		if preserve_default_skyscraper_graphite and active_building_body_type == "Skyscraper Body" and not next_exterior_gradient_enabled
		else next_exterior_color
	)
	var exterior_material: Material
	if next_exterior_gradient_enabled:
		exterior_material = _create_building_gradient_material(
			exterior_base_material, applied_exterior_base_color,
			next_exterior_gradient_color, next_exterior_gradient_direction
		)
	else:
		var solid_exterior_material := exterior_base_material.duplicate() as StandardMaterial3D
		solid_exterior_material.albedo_color = applied_exterior_base_color
		if active_building_body_type == "Skyscraper Body":
			solid_exterior_material.metallic = 0.24
			solid_exterior_material.roughness = 0.54
		exterior_material = solid_exterior_material
	if active_building_body_type == "Skyscraper Body" and next_exterior_gradient_enabled:
		var skyscraper_gradient_material := exterior_material as ShaderMaterial
		skyscraper_gradient_material.set_shader_parameter("surface_metallic", 0.24)
		skyscraper_gradient_material.set_shader_parameter("surface_roughness", 0.54)
	exterior_visual.set_surface_override_material(painted_surface_index, exterior_material)

	var interior_base_material := _create_stage_5_4_interior_wall_material()
	var interior_material: Material
	if next_interior_gradient_enabled:
		interior_material = _create_building_gradient_material(
			interior_base_material, next_interior_color,
			next_interior_gradient_color, next_interior_gradient_direction
		)
	else:
		var solid_interior_material := interior_base_material.duplicate() as StandardMaterial3D
		solid_interior_material.albedo_color = next_interior_color
		interior_material = solid_interior_material
	interior_visual.material_override = interior_material
	# Conventional buildings carry the curved room-facing perimeter finish as
	# surface 3 of the combined shell mesh. It shares the same paint material as
	# the straight interior partitions so paint changes remain visually unified.
	if exterior_visual.mesh != null and exterior_visual.mesh.get_surface_count() > 3:
		exterior_visual.set_surface_override_material(3, interior_material)
		exterior_visual.set_meta("curved_inner_shell_uses_shared_interior_paint", true)

	var exterior_hex := "#" + next_exterior_color.to_html(false).to_upper()
	var interior_hex := "#" + next_interior_color.to_html(false).to_upper()
	var exterior_gradient_hex := "#" + next_exterior_gradient_color.to_html(false).to_upper()
	var interior_gradient_hex := "#" + next_interior_gradient_color.to_html(false).to_upper()
	exterior_visual.set_meta("exterior_paint_color", exterior_hex)
	exterior_visual.set_meta("painted_surface_index", painted_surface_index)
	exterior_visual.set_meta("exterior_paint_gradient_enabled", next_exterior_gradient_enabled)
	exterior_visual.set_meta("exterior_paint_gradient_color", exterior_gradient_hex)
	exterior_visual.set_meta("exterior_paint_gradient_direction", clampi(next_exterior_gradient_direction, 0, 3))
	interior_visual.set_meta("interior_paint_color", interior_hex)
	interior_visual.set_meta("interior_paint_gradient_enabled", next_interior_gradient_enabled)
	interior_visual.set_meta("interior_paint_gradient_color", interior_gradient_hex)
	interior_visual.set_meta("interior_paint_gradient_direction", clampi(next_interior_gradient_direction, 0, 3))
	building.set_meta("exterior_paint_color", exterior_hex)
	building.set_meta("interior_paint_color", interior_hex)
	building.set_meta("exterior_paint_gradient_enabled", next_exterior_gradient_enabled)
	building.set_meta("exterior_paint_gradient_color", exterior_gradient_hex)
	building.set_meta("exterior_paint_gradient_direction", clampi(next_exterior_gradient_direction, 0, 3))
	building.set_meta("interior_paint_gradient_enabled", next_interior_gradient_enabled)
	building.set_meta("interior_paint_gradient_color", interior_gradient_hex)
	building.set_meta("interior_paint_gradient_direction", clampi(next_interior_gradient_direction, 0, 3))
	return true


func _build_pop_floor_underside_surface_arrays(design_name: String) -> Array:
	if not VALID_CEILING_DESIGNS.has(design_name):
		return []
	var underside_geometry := SurfaceTool.new()
	underside_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	if not _append_pop_ceiling_design_geometry(underside_geometry, design_name):
		return []
	underside_geometry.generate_normals()
	underside_geometry.index()
	var underside_arrays: Array = underside_geometry.commit_to_arrays()
	if underside_arrays.is_empty() or (underside_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return []

	var fixture_geometry := SurfaceTool.new()
	fixture_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	for floor_index in range(floor_count):
		_append_ceiling_fixtures(fixture_geometry, unit_box, floor_index)
		_append_pop_cove_lights(fixture_geometry, unit_box, floor_index)
	fixture_geometry.generate_normals()
	fixture_geometry.index()
	var fixture_arrays: Array = fixture_geometry.commit_to_arrays()
	if fixture_arrays.is_empty() or (fixture_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return []
	return [underside_arrays, fixture_arrays]


func _apply_building_ceiling_visuals(building: Node3D, next_ceiling_design: String) -> bool:
	if not is_instance_valid(building) or not VALID_CEILING_DESIGNS.has(next_ceiling_design):
		return false
	var floor_visual := building.find_child("TestBuildingInteriorFloors", true, false) as MeshInstance3D
	if floor_visual == null or floor_visual.mesh == null or floor_visual.mesh.get_surface_count() != 7:
		return false
	var replacement_underside_surfaces: Array = _build_pop_floor_underside_surface_arrays(next_ceiling_design)
	if replacement_underside_surfaces.size() != 2:
		return false

	var combined := ArrayMesh.new()
	var preserved_materials: Array[Material] = []
	for surface_index in range(5):
		combined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, floor_visual.mesh.surface_get_arrays(surface_index))
		preserved_materials.append(floor_visual.get_surface_override_material(surface_index))
	for underside_surface_arrays in replacement_underside_surfaces:
		combined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, underside_surface_arrays)
	combined = _apply_building_space_planar_uvs(combined)
	if combined == null or combined.get_surface_count() != 7:
		return false

	floor_visual.mesh = combined
	for surface_index in range(5):
		floor_visual.set_surface_override_material(surface_index, preserved_materials[surface_index])
	floor_visual.set_surface_override_material(5, _create_stage_5_5_interior_ceiling_material().duplicate() as StandardMaterial3D)
	floor_visual.set_surface_override_material(6, _create_ceiling_fixture_material())
	floor_visual.set_meta("surface_count", 7)
	floor_visual.set_meta("finish_profile", "pure_white_matte_gypsum_with_extruded_architectural_mouldings")
	floor_visual.set_meta("ceiling_design", next_ceiling_design)
	floor_visual.set_meta("design_profile", _get_pop_ceiling_design_profile(next_ceiling_design))
	floor_visual.set_meta("pop_ceiling_construction_version", POP_CEILING_CONSTRUCTION_VERSION)
	floor_visual.set_meta("ceiling_cove_led_run_count", floor_count * (rooms_per_floor * 4 + 2 + _get_corridor_branch_rectangles().size() * 4))
	floor_visual.set_meta("pop_corridor_branch_ceiling_count", floor_count * _get_corridor_branch_rectangles().size())
	floor_visual.set_meta("ceiling_moulded_layer_count", floor_count * 3)
	floor_visual.set_meta("recessed_tray_panel_count", floor_count * (rooms_per_floor + 8 + _get_corridor_branch_rectangles().size()))
	floor_visual.set_meta("shadow_reveal_detail_count", floor_count * (rooms_per_floor + 8 + _get_corridor_branch_rectangles().size()))
	floor_visual.set_meta("design_count", VALID_CEILING_DESIGNS.size())
	floor_visual.set_meta("pop_geometry_integrated", true)
	floor_visual.set_meta("architectural_ceiling_mesh", true)
	floor_visual.set_meta("ceiling_geometry_owner", "TestBuildingInteriorFloors")
	floor_visual.set_meta("ceiling_underside_replaced", true)
	floor_visual.set_meta("pop_geometry_mode", "suspended_pop_ceiling_below_structural_slab_shared_batch")
	floor_visual.set_meta("suspended_ceiling_enabled", true)
	floor_visual.set_meta("pop_suspended_drop_metres", POP_SUSPENDED_CEILING_DROP_METRES)
	floor_visual.set_meta("pop_total_clearance_to_slab_metres", POP_SUSPENDED_CEILING_DROP_METRES + POP_UNDERSIDE_SURFACE_INSET_METRES)
	floor_visual.set_meta("pop_profile_edge_drop_metres", POP_PROFILE_EDGE_DROP_METRES)
	floor_visual.set_meta("pop_edge_world_drop_from_slab_metres", POP_SUSPENDED_CEILING_DROP_METRES + POP_UNDERSIDE_SURFACE_INSET_METRES + POP_PROFILE_EDGE_DROP_METRES)
	floor_visual.set_meta("physical_moulding_geometry_enabled", true)
	floor_visual.set_meta("physical_moulding_zone_count", floor_count * (rooms_per_floor + 1 + _get_corridor_branch_rectangles().size()))
	floor_visual.set_meta("pop_surface_inset_metres", POP_UNDERSIDE_SURFACE_INSET_METRES)
	floor_visual.set_meta("pop_minimum_slab_clearance_metres", POP_SUSPENDED_CEILING_DROP_METRES + POP_UNDERSIDE_SURFACE_INSET_METRES)
	floor_visual.set_meta("separate_ceiling_mesh_count", 0)
	floor_visual.set_meta("room_bounds_enforced", true)
	floor_visual.set_meta("stairwell_void_clearance_enforced", true)
	floor_visual.set_meta("render_batch_count", 1)
	floor_visual.set_meta("pop_gypsum_finish", true)
	floor_visual.set_meta("fixture_material_surface_index", 6)
	floor_visual.set_meta("ceiling_surface_index", 5)
	floor_visual.set_meta("uv_mapping_profile", "building_local_planar_uv_metres_2_4m_repeat")
	building.set_meta("ceiling_design", next_ceiling_design)
	building.set_meta("building_engine_ceiling_design", next_ceiling_design)
	building.set_meta("interior_ceiling_design_profile", _get_pop_ceiling_design_profile(next_ceiling_design))
	return true

func _apply_building_floor_visuals(
	building: Node3D,
	next_floor_design: String,
	next_floor_color: Color
) -> bool:
	if not is_instance_valid(building) or not VALID_FLOOR_DESIGNS.has(next_floor_design):
		return false
	var floor_visual := building.find_child("TestBuildingInteriorFloors", true, false) as MeshInstance3D
	if not is_instance_valid(floor_visual) or floor_visual.mesh == null or floor_visual.mesh.get_surface_count() < 5:
		return false
	var floor_structure_material := _create_stage_5_3_floor_structure_material(next_floor_color)
	floor_visual.set_surface_override_material(0, floor_structure_material)
	floor_visual.set_surface_override_material(1, floor_structure_material)
	floor_visual.set_surface_override_material(2, _create_stage_5_3_floor_material(next_floor_color, ROOM_FLOOR_ROUGHNESS, next_floor_design))
	floor_visual.set_surface_override_material(3, _create_stage_5_3_floor_material(next_floor_color, CORRIDOR_FLOOR_ROUGHNESS, next_floor_design))
	floor_visual.set_surface_override_material(4, _create_stage_5_3_floor_material(next_floor_color, 0.82, next_floor_design))
	var external_stair_finish := building.find_child("ExternalStairWalkableFinishes", true, false) as MeshInstance3D
	if is_instance_valid(external_stair_finish):
		external_stair_finish.material_override = _create_stage_5_3_floor_material(next_floor_color, 0.82, next_floor_design)
		external_stair_finish.set_meta("floor_design", next_floor_design)
		external_stair_finish.set_meta("floor_color", "#" + next_floor_color.to_html(false).to_upper())
		external_stair_finish.set_meta("floor_tile_size_metres", FLOOR_TILE_SIZE_METRES)
		external_stair_finish.set_meta("grout_width_metres", FLOOR_GROUT_WIDTH_METRES)
		external_stair_finish.set_meta("floor_pattern_repeat_enabled", true)
		external_stair_finish.set_meta("stair_finish_profile", "selected_floor_design_and_color_on_all_external_tread_and_landing_top_surfaces")
	var color_hex := "#" + next_floor_color.to_html(false).to_upper()
	var floor_profile := _get_stage_5_3_floor_pattern_profile(next_floor_design)
	var tile_width := float(floor_profile.get("width", FLOOR_TILE_SIZE_METRES)) / maxf(1.0, float(floor_profile.get("cells_x", 1.0)))
	var tile_depth := float(floor_profile.get("depth", FLOOR_TILE_SIZE_METRES)) / maxf(1.0, float(floor_profile.get("cells_y", 1.0)))
	floor_visual.set_meta("floor_design", next_floor_design)
	floor_visual.set_meta("floor_color", color_hex)
	floor_visual.set_meta("pattern_surface_indices", [2, 3, 4])
	floor_visual.set_meta("pattern_scope", "all_room_corridor_and_stair_walkable_top_surfaces")
	floor_visual.set_meta("floor_pattern_repeat_enabled", true)
	floor_visual.set_meta("material_count", 4)
	floor_visual.set_meta("floor_tile_width_metres", tile_width)
	floor_visual.set_meta("floor_tile_depth_metres", tile_depth)
	floor_visual.set_meta("stair_finish_profile", "selected_floor_design_and_color_on_all_tread_and_landing_top_surfaces")
	floor_visual.set_meta("floor_finish_profile", "selected_" + next_floor_design.to_lower().replace(" ", "_") + "_pattern_on_all_room_corridor_and_stair_walkable_top_surfaces")
	floor_visual.set_meta("floor_pattern_profile", "procedural_patterned_floor_" + next_floor_design.to_lower().replace(" ", "_"))
	building.set_meta("floor_design", next_floor_design)
	building.set_meta("floor_color", color_hex)
	building.set_meta("building_engine_floor_design", next_floor_design)
	building.set_meta("building_engine_floor_color", color_hex)
	return true


func _record_build_configuration_failure(stage: String, message: String, requested_configuration: Dictionary) -> bool:
	var lines: Array[String] = [
		"DIGITAL WORLD BUILDING CREATION DIAGNOSTICS",
		"Stage: " + stage,
		"Failure: " + message,
		"Current footprint: %.1f m × %.1f m" % [building_size.x, building_size.y],
		"Current floors: %d" % floor_count,
		"Current rooms per floor: %d" % rooms_per_floor
	]
	var keys := requested_configuration.keys()
	keys.sort()
	for key in keys:
		lines.append("Requested %s: %s" % [str(key), str(requested_configuration[key])])
	set_meta("last_build_configuration_failure", "\n".join(lines))
	set_meta("last_build_configuration_failure_stage", stage)
	push_error("[TestFactory] " + stage + ": " + message)
	return false


func supports_building_shape(shape: String) -> bool:
	return BuildingShapeProfiles.SHAPES.has(shape)


func apply_building_configuration(requested_configuration: Dictionary) -> bool:
	set_meta("last_build_configuration_failure", "")
	set_meta("last_build_configuration_failure_stage", "")
	var requested_floor_count := int(requested_configuration.get("floor_count", floor_count))
	var requested_rooms_per_floor := int(requested_configuration.get("rooms_per_floor", rooms_per_floor))
	var requested_building_width := float(requested_configuration.get("building_width_metres", building_size.x))
	var requested_building_depth := float(requested_configuration.get("building_depth_metres", building_size.y))
	var requested_building_shape := str(requested_configuration.get("building_shape", building_shape))
	var requested_door_type := str(requested_configuration.get("door_type", room_door_type))
	var requested_door_design := str(requested_configuration.get("door_design", door_design))
	var requested_building_body_type := str(requested_configuration.get("building_body_type", building_body_type))
	var requested_balcony_enabled := bool(requested_configuration.get("balcony_enabled", balcony_enabled))
	var requested_balcony_density := str(requested_configuration.get("balcony_density", balcony_density))
	var requested_stairs_enabled := bool(requested_configuration.get("stairs_enabled", stairs_enabled))
	var requested_elevators_enabled := bool(requested_configuration.get("elevators_enabled", elevators_enabled))
	var requested_staircase_count := int(requested_configuration.get("staircase_count", staircase_count))
	var requested_elevator_count := int(requested_configuration.get("elevator_count", elevator_count))
	var requested_corridor_layout := BuildingInternalLayoutScript.normalise_corridor_layout(
		requested_configuration.get("corridor_layout", corridor_layout)
	)
	var exterior_hex := str(requested_configuration.get(
		"exterior_paint_color", "#" + exterior_paint_color.to_html(false).to_upper()
	)).strip_edges().trim_prefix("#")
	var interior_hex := str(requested_configuration.get(
		"interior_paint_color", "#" + interior_paint_color.to_html(false).to_upper()
	)).strip_edges().trim_prefix("#")
	var requested_exterior_gradient_enabled := bool(requested_configuration.get(
		"exterior_paint_gradient_enabled", exterior_paint_gradient_enabled
	))
	var exterior_gradient_hex := str(requested_configuration.get(
		"exterior_paint_gradient_color", "#" + exterior_paint_gradient_color.to_html(false).to_upper()
	)).strip_edges().trim_prefix("#")
	var requested_exterior_gradient_direction := int(requested_configuration.get(
		"exterior_paint_gradient_direction", exterior_paint_gradient_direction
	))
	var requested_interior_gradient_enabled := bool(requested_configuration.get(
		"interior_paint_gradient_enabled", interior_paint_gradient_enabled
	))
	var interior_gradient_hex := str(requested_configuration.get(
		"interior_paint_gradient_color", "#" + interior_paint_gradient_color.to_html(false).to_upper()
	)).strip_edges().trim_prefix("#")
	var requested_interior_gradient_direction := int(requested_configuration.get(
		"interior_paint_gradient_direction", interior_paint_gradient_direction
	))
	var requested_floor_design := str(requested_configuration.get("floor_design", floor_design))
	var requested_ceiling_design := str(requested_configuration.get("ceiling_design", ceiling_design))
	var floor_hex := str(requested_configuration.get(
		"floor_color", "#" + floor_color.to_html(false).to_upper()
	)).strip_edges().trim_prefix("#")
	if requested_floor_count < 1 or requested_floor_count > 30:
		return _record_build_configuration_failure("configuration_validation", "Floor count must be between 1 and 30.", requested_configuration)
	if requested_rooms_per_floor < MIN_ROOMS_PER_FLOOR or requested_rooms_per_floor > MAX_ROOMS_PER_FLOOR:
		return _record_build_configuration_failure("configuration_validation", "Rooms per floor must be between 2 and 100.", requested_configuration)
	if requested_floor_count <= 1:
		requested_stairs_enabled = false
		requested_elevators_enabled = false
		requested_staircase_count = 0
		requested_elevator_count = 0
	else:
		if not requested_stairs_enabled and not requested_elevators_enabled:
			return _record_build_configuration_failure("vertical_access_validation", "A multi-floor building must have elevators or staircases enabled.", requested_configuration)
		if requested_stairs_enabled and (requested_staircase_count < 1 or requested_staircase_count > 3):
			return _record_build_configuration_failure("vertical_access_validation", "Choose between 1 and 3 internal staircase rooms.", requested_configuration)
		if requested_elevators_enabled and (requested_elevator_count < 1 or requested_elevator_count > 3):
			return _record_build_configuration_failure("vertical_access_validation", "Choose between 1 and 3 internal elevator shafts.", requested_configuration)
		requested_staircase_count = requested_staircase_count if requested_stairs_enabled else 0
		requested_elevator_count = requested_elevator_count if requested_elevators_enabled else 0
	if requested_building_width < 10.0 or requested_building_width > 400.0 or not is_equal_approx(requested_building_width, roundf(requested_building_width)) or posmod(roundi(requested_building_width), 2) != 0:
		return _record_build_configuration_failure("footprint_validation", "Building width must be between 10 and 400 metres in 2 metre increments; received %.2f m." % requested_building_width, requested_configuration)
	if requested_building_depth < 10.0 or requested_building_depth > 400.0 or not is_equal_approx(requested_building_depth, roundf(requested_building_depth)) or posmod(roundi(requested_building_depth), 2) != 0:
		return _record_build_configuration_failure("footprint_validation", "Building depth must be between 10 and 400 metres in 2 metre increments; received %.2f m." % requested_building_depth, requested_configuration)

	var original_requested_width := requested_building_width
	var original_requested_depth := requested_building_depth
	var minimum_core_width := BuildingInternalLayoutScript.get_required_building_width_metres(
		requested_elevator_count, requested_staircase_count, requested_corridor_layout
	)
	var minimum_core_depth := BuildingInternalLayoutScript.get_required_building_depth_metres(
		requested_staircase_count, requested_elevator_count
	)
	requested_building_width = maxf(requested_building_width,
		ceilf(minimum_core_width / 2.0) * 2.0)
	requested_building_depth = maxf(requested_building_depth,
		ceilf(minimum_core_depth / 2.0) * 2.0)
	if requested_floor_count > 1:
		requested_building_width = maxf(
			requested_building_width,
			float(BuildingEngineScript.get_minimum_building_width_for_floor_count(requested_floor_count))
		)
		requested_building_depth = maxf(
			requested_building_depth,
			float(get_minimum_vertical_access_depth_metres(requested_floor_count))
		)
	while (
		not can_support_vertical_access(
			requested_floor_count, requested_building_depth, requested_building_width,
			requested_building_shape, requested_elevator_count, requested_staircase_count, requested_corridor_layout
		)
		and (requested_building_width < 400.0 or requested_building_depth < 400.0)
	):
		var can_expand_width := requested_building_width + 2.0 <= 400.0
		var can_expand_depth := requested_building_depth + 2.0 <= 400.0
		var width_candidate_supported := can_expand_width and can_support_vertical_access(
			requested_floor_count, requested_building_depth, requested_building_width + 2.0,
			requested_building_shape, requested_elevator_count, requested_staircase_count, requested_corridor_layout
		)
		var depth_candidate_supported := can_expand_depth and can_support_vertical_access(
			requested_floor_count, requested_building_depth + 2.0, requested_building_width,
			requested_building_shape, requested_elevator_count, requested_staircase_count, requested_corridor_layout
		)
		if width_candidate_supported:
			requested_building_width += 2.0
		elif depth_candidate_supported:
			requested_building_depth += 2.0
		else:
			if can_expand_width:
				requested_building_width += 2.0
			if can_expand_depth:
				requested_building_depth += 2.0
	if not can_support_vertical_access(
		requested_floor_count, requested_building_depth, requested_building_width,
		requested_building_shape, requested_elevator_count, requested_staircase_count, requested_corridor_layout
	):
		return _record_build_configuration_failure("vertical_access_capacity", "No supported stairwell layout fits within the maximum building footprint.", requested_configuration)
	var automatic_adjustments: Array[String] = []
	if not is_equal_approx(original_requested_width, requested_building_width):
		automatic_adjustments.append(
			"Building width automatically adjusted from %d m to %d m for %d-floor vertical access."
			% [roundi(original_requested_width), roundi(requested_building_width), requested_floor_count]
		)
	if not is_equal_approx(original_requested_depth, requested_building_depth):
		automatic_adjustments.append(
			"Building depth automatically adjusted from %d m to %d m for %d-floor vertical access."
			% [roundi(original_requested_depth), roundi(requested_building_depth), requested_floor_count]
		)
	set_meta("last_build_configuration_automatic_adjustments", automatic_adjustments.duplicate())
	# Capacity depends on the configuration being requested, not the factory's
	# previous floor count. In particular, a one-floor 10 × 10 m building has
	# no stairwell reservation even when rebuilding from a multi-floor preview.
	var maximum_supported_rooms := BuildingEngineScript.get_max_supported_rooms_per_floor(
		requested_building_width, requested_building_depth, requested_building_shape,
		requested_stairs_enabled, requested_elevator_count, requested_staircase_count, requested_corridor_layout
	)
	if maximum_supported_rooms < MIN_ROOMS_PER_FLOOR:
		return _record_build_configuration_failure("room_capacity_validation", "This footprint cannot accommodate the minimum room width, depth and required circulation space.", requested_configuration)
	requested_rooms_per_floor = mini(requested_rooms_per_floor, maximum_supported_rooms)
	if requested_door_type != "Sliding" and requested_door_type != "Push/Pull":
		return _record_build_configuration_failure("configuration_validation", "Door type must be Sliding or Push/Pull.", requested_configuration)
	if not ["Glass", "Metal", "Wood"].has(requested_door_design):
		return _record_build_configuration_failure("configuration_validation", "Door design is not supported.", requested_configuration)
	if not BUILDING_BODY_TYPES.has(requested_building_body_type):
		return _record_build_configuration_failure("configuration_validation", "Building body type is not supported.", requested_configuration)
	if requested_building_body_type == "Skyscraper Body" and requested_floor_count < MIN_SKYSCRAPER_FLOOR_COUNT:
		requested_building_body_type = DEFAULT_BUILDING_BODY_TYPE
	if not BALCONY_DENSITIES.has(requested_balcony_density):
		return _record_build_configuration_failure("configuration_validation", "Balcony density is not supported.", requested_configuration)
	if exterior_hex.length() != 6 or not Color.html_is_valid(exterior_hex):
		return _record_build_configuration_failure("configuration_validation", "Exterior paint must be a valid six-digit HEX color.", requested_configuration)
	if interior_hex.length() != 6 or not Color.html_is_valid(interior_hex):
		return _record_build_configuration_failure("configuration_validation", "Interior paint must be a valid six-digit HEX color.", requested_configuration)
	if exterior_gradient_hex.length() != 6 or not Color.html_is_valid(exterior_gradient_hex):
		return _record_build_configuration_failure("configuration_validation", "Exterior gradient paint must be a valid six-digit HEX color.", requested_configuration)
	if interior_gradient_hex.length() != 6 or not Color.html_is_valid(interior_gradient_hex):
		return _record_build_configuration_failure("configuration_validation", "Interior gradient paint must be a valid six-digit HEX color.", requested_configuration)
	if requested_exterior_gradient_direction < 0 or requested_exterior_gradient_direction > 3 or requested_interior_gradient_direction < 0 or requested_interior_gradient_direction > 3:
		return _record_build_configuration_failure("configuration_validation", "Gradient direction must be between 0 and 3.", requested_configuration)
	if not VALID_FLOOR_DESIGNS.has(requested_floor_design):
		return _record_build_configuration_failure("configuration_validation", "Floor design is not supported.", requested_configuration)
	if not VALID_CEILING_DESIGNS.has(requested_ceiling_design):
		return _record_build_configuration_failure("configuration_validation", "Ceiling design is not supported.", requested_configuration)
	if floor_hex.length() != 6 or not Color.html_is_valid(floor_hex):
		return _record_build_configuration_failure("configuration_validation", "Floor color must be a valid six-digit HEX color.", requested_configuration)

	var next_exterior_color := Color.from_string("#" + exterior_hex, exterior_paint_color)
	var next_interior_color := Color.from_string("#" + interior_hex, interior_paint_color)
	var next_exterior_gradient_color := Color.from_string("#" + exterior_gradient_hex, exterior_paint_gradient_color)
	var next_interior_gradient_color := Color.from_string("#" + interior_gradient_hex, interior_paint_gradient_color)
	var next_floor_color := Color.from_string("#" + floor_hex, floor_color)
	var structure_changed := (
		requested_building_shape != building_shape
		or requested_floor_count != floor_count
		or requested_rooms_per_floor != rooms_per_floor
		or not is_equal_approx(requested_building_width, building_size.x)
		or not is_equal_approx(requested_building_depth, building_size.y)
		or requested_door_type != room_door_type
		or requested_door_design != door_design
		or requested_building_body_type != building_body_type
		or requested_balcony_enabled != balcony_enabled
		or requested_balcony_density != balcony_density
		or requested_stairs_enabled != stairs_enabled
		or requested_elevators_enabled != elevators_enabled
		or requested_staircase_count != staircase_count
		or requested_elevator_count != elevator_count
		or requested_corridor_layout != corridor_layout
	)
	var paint_changed := (
		not exterior_paint_color.is_equal_approx(next_exterior_color)
		or not interior_paint_color.is_equal_approx(next_interior_color)
		or exterior_paint_gradient_enabled != requested_exterior_gradient_enabled
		or not exterior_paint_gradient_color.is_equal_approx(next_exterior_gradient_color)
		or exterior_paint_gradient_direction != requested_exterior_gradient_direction
		or interior_paint_gradient_enabled != requested_interior_gradient_enabled
		or not interior_paint_gradient_color.is_equal_approx(next_interior_gradient_color)
		or interior_paint_gradient_direction != requested_interior_gradient_direction
	)
	var floor_visual_changed := (
		floor_design != requested_floor_design
		or not floor_color.is_equal_approx(next_floor_color)
	)
	var ceiling_visual_changed := ceiling_design != requested_ceiling_design
	var existing_building := find_child("TestBuilding01", true, false) as Node3D
	if not is_instance_valid(existing_building):
		return _record_build_configuration_failure("preview_validation", "The existing Test Factory building node is missing.", requested_configuration)

	if not structure_changed:
		if paint_changed and not _apply_building_paint_visuals(
			existing_building,
			next_exterior_color,
			next_interior_color,
			requested_exterior_gradient_enabled,
			next_exterior_gradient_color,
			requested_exterior_gradient_direction,
			requested_interior_gradient_enabled,
			next_interior_gradient_color,
			requested_interior_gradient_direction
		):
			return _record_build_configuration_failure("paint_update", "Paint could not be applied to the existing exterior and interior wall surfaces.", requested_configuration)
		if floor_visual_changed and not _apply_building_floor_visuals(existing_building, requested_floor_design, next_floor_color):
			return _record_build_configuration_failure("floor_visual_update", "Floor design and color could not be applied to the existing floor surfaces.", requested_configuration)
		if ceiling_visual_changed and not _apply_building_ceiling_visuals(existing_building, requested_ceiling_design):
			return _record_build_configuration_failure("ceiling_visual_update", "The selected POP ceiling profile could not be applied to the live ceiling geometry.", requested_configuration)
		exterior_paint_color = next_exterior_color
		interior_paint_color = next_interior_color
		exterior_paint_gradient_enabled = requested_exterior_gradient_enabled
		exterior_paint_gradient_color = next_exterior_gradient_color
		exterior_paint_gradient_direction = requested_exterior_gradient_direction
		interior_paint_gradient_enabled = requested_interior_gradient_enabled
		interior_paint_gradient_color = next_interior_gradient_color
		interior_paint_gradient_direction = requested_interior_gradient_direction
		floor_design = requested_floor_design
		floor_color = next_floor_color
		ceiling_design = requested_ceiling_design
		_sync_floor_count_derived_values()
		set_meta("building_engine_floor_count", floor_count)
		set_meta("building_engine_rooms_per_floor", rooms_per_floor)
		set_meta("building_engine_door_type", room_door_type)
		set_meta("building_engine_door_design", door_design)
		set_meta("building_engine_exterior_paint_color", "#" + exterior_paint_color.to_html(false).to_upper())
		set_meta("building_engine_interior_paint_color", "#" + interior_paint_color.to_html(false).to_upper())
		set_meta("building_engine_exterior_paint_gradient_enabled", exterior_paint_gradient_enabled)
		set_meta("building_engine_exterior_paint_gradient_color", "#" + exterior_paint_gradient_color.to_html(false).to_upper())
		set_meta("building_engine_exterior_paint_gradient_direction", exterior_paint_gradient_direction)
		set_meta("building_engine_interior_paint_gradient_enabled", interior_paint_gradient_enabled)
		set_meta("building_engine_interior_paint_gradient_color", "#" + interior_paint_gradient_color.to_html(false).to_upper())
		set_meta("building_engine_interior_paint_gradient_direction", interior_paint_gradient_direction)
		set_meta("building_engine_floor_design", floor_design)
		set_meta("building_engine_floor_color", "#" + floor_color.to_html(false).to_upper())
		set_meta("building_engine_ceiling_design", ceiling_design)
		set_meta("last_build_configuration_failure", "")
		set_meta("last_build_configuration_failure_stage", "")
		return true

	var floor_overlay_parent: Control = elevator_selection_overlay_parent
	if is_instance_valid(elevator_selection_overlay):
		floor_overlay_parent = elevator_selection_overlay.get_parent() as Control
		elevator_selection_overlay.free()
		elevator_selection_overlay = null
	elevator_selection_target_id = 0
	active_elevator_selection_index = -1
	active_elevator_system_index = -1
	elevator_selection_dismissed = false

	if is_instance_valid(player):
		player.velocity = Vector3.ZERO
		var current_floor_index := maxi(0, floori(player.global_position.y / FLOOR_TO_FLOOR_HEIGHT))
		if current_floor_index >= requested_floor_count:
			player.global_position.y = 0.0

	existing_building.free()
	elevator_system = null
	elevator_systems.clear()
	internal_stair_systems.clear()
	floor_count = requested_floor_count
	stairs_enabled = requested_stairs_enabled
	elevators_enabled = requested_elevators_enabled
	staircase_count = requested_staircase_count
	elevator_count = requested_elevator_count
	corridor_layout = requested_corridor_layout
	rooms_per_floor = requested_rooms_per_floor
	building_size = Vector2(requested_building_width, requested_building_depth)
	building_shape = requested_building_shape
	_sync_footprint_derived_values()
	room_door_type = requested_door_type
	door_design = requested_door_design
	building_body_type = requested_building_body_type
	balcony_enabled = requested_balcony_enabled
	balcony_density = requested_balcony_density
	exterior_paint_color = next_exterior_color
	interior_paint_color = next_interior_color
	exterior_paint_gradient_enabled = requested_exterior_gradient_enabled
	exterior_paint_gradient_color = next_exterior_gradient_color
	exterior_paint_gradient_direction = requested_exterior_gradient_direction
	interior_paint_gradient_enabled = requested_interior_gradient_enabled
	interior_paint_gradient_color = next_interior_gradient_color
	interior_paint_gradient_direction = requested_interior_gradient_direction
	floor_design = requested_floor_design
	floor_color = next_floor_color
	ceiling_design = requested_ceiling_design
	_sync_floor_count_derived_values()
	var old_ground := find_child("TestFactoryWorksiteFloor", true, false)
	if is_instance_valid(old_ground):
		old_ground.free()
	var old_ground_collision := find_child("TestFactoryGroundCollider", true, false)
	if is_instance_valid(old_ground_collision):
		old_ground_collision.free()
	_build_worksite_floor()
	_update_entrance_approach_positions()
	if is_instance_valid(player):
		player.velocity = Vector3.ZERO
		player.global_position = Vector3(0.0, 0.0, _get_building_front_edge_metres() + 6.0)
		player.reset_physics_interpolation()
	_build_test_factory_building()

	var rebuilt_building := find_child("TestBuilding01", true, false) as Node3D
	if not is_instance_valid(rebuilt_building):
		return _record_build_configuration_failure("procedural_generation", "The procedural Test Factory builder did not produce a replacement building.", requested_configuration)
	if not _apply_building_floor_visuals(rebuilt_building, requested_floor_design, next_floor_color):
		return _record_build_configuration_failure("floor_finish_application", "The selected floor pattern and color could not be applied to all rebuilt walking surfaces.", requested_configuration)
	var expected_room_owner_count := requested_floor_count * requested_rooms_per_floor
	var room_facade_coverage_complete := bool(rebuilt_building.get_meta("window_room_coverage_complete", false))
	var room_facade_owner_count := int(rebuilt_building.get_meta("window_room_owner_count", -1))
	var room_facade_coverage_failure := "The generated conventional facade windows did not provide at least one correctly aligned opening for every room."
	if requested_building_body_type == "Skyscraper Body":
		room_facade_coverage_complete = bool(rebuilt_building.get_meta("room_vision_glass_coverage_complete", false))
		room_facade_owner_count = int(rebuilt_building.get_meta("room_vision_glass_coverage_owner_count", -1))
		room_facade_coverage_failure = "The unitised skyscraper vision-glass envelope did not cover every exterior room bay."
	if not room_facade_coverage_complete or room_facade_owner_count != expected_room_owner_count:
		return _record_build_configuration_failure(
			"room_facade_coverage_generation",
			room_facade_coverage_failure + " Expected %d room owners; generated %d." % [expected_room_owner_count, room_facade_owner_count],
			requested_configuration
		)
	var roof_should_exist := requested_floor_count <= 4
	if bool(rebuilt_building.get_meta("roof_generated", false)) != roof_should_exist:
		return _record_build_configuration_failure("roof_generation", "The generated roof does not match the agreed rule: roof for 1–4 floors, roofless from 5 floors upward.", requested_configuration)

	_build_elevator_system()
	var expected_elevator_count := requested_elevator_count if requested_floor_count > 1 and requested_elevators_enabled else 0
	var expected_staircase_count := requested_staircase_count if requested_floor_count > 1 and requested_stairs_enabled else 0
	if elevator_systems.size() != expected_elevator_count:
		return _record_build_configuration_failure("vertical_access_generation", "The generated internal elevator shaft room count does not match the requested count.", requested_configuration)
	if internal_stair_systems.size() != expected_staircase_count:
		return _record_build_configuration_failure("vertical_access_generation", "The generated internal staircase room count does not match the requested count.", requested_configuration)
	if requested_floor_count > 1 and expected_elevator_count + expected_staircase_count == 0:
		return _record_build_configuration_failure("vertical_access_generation", "A multi-floor building cannot omit all vertical access.", requested_configuration)
	if floor_count > 1 and is_instance_valid(floor_overlay_parent):
		_build_elevator_selection_overlay(floor_overlay_parent)
	if is_instance_valid(factory_details_label):
		factory_details_label.text = "%s     ROOMS: %d     TEXTURES: 0" % [_get_factory_facade_component_label(), total_room_count]
	set_meta("building_engine_floor_count", floor_count)
	set_meta("building_engine_rooms_per_floor", rooms_per_floor)
	set_meta("building_engine_building_width_metres", building_size.x)
	set_meta("building_engine_building_depth_metres", building_size.y)
	set_meta("building_engine_building_shape", building_shape)
	set_meta("map_dimensions_metres", map_size)
	set_meta("building_footprint_metres", building_size)
	set_meta("building_engine_door_type", room_door_type)
	set_meta("building_engine_door_design", door_design)
	set_meta("building_engine_exterior_paint_color", "#" + exterior_paint_color.to_html(false).to_upper())
	set_meta("building_engine_interior_paint_color", "#" + interior_paint_color.to_html(false).to_upper())
	set_meta("building_engine_floor_design", floor_design)
	set_meta("building_engine_floor_color", "#" + floor_color.to_html(false).to_upper())
	set_meta("building_engine_ceiling_design", ceiling_design)
	set_meta("building_floor_count", floor_count)
	set_meta("rooms_per_floor", rooms_per_floor)
	set_meta("building_wall_height_metres", building_total_height)
	var heading := find_child("TestFactoryHeading", true, false) as Label
	if is_instance_valid(heading):
		var body_label := "SKYSCRAPER BODY" if building_body_type == "Skyscraper Body" else "CONVENTIONAL BODY"
		heading.text = "TEST FACTORY  |  %s" % body_label
	if is_instance_valid(player):
		_update_camera()
	set_meta("last_build_configuration_failure", "")
	set_meta("last_build_configuration_failure_stage", "")
	return true

func apply_building_floor_count(requested_floor_count: int) -> bool:
	return apply_building_configuration({
		"floor_count": requested_floor_count,
		"rooms_per_floor": rooms_per_floor,
		"door_type": room_door_type
	})


func _open_building_worksite() -> void:
	if is_instance_valid(building_worksite):
		return
	_reset_factory_touch_state()
	if is_instance_valid(player):
		player.velocity = Vector3.ZERO
	if is_instance_valid(movement_joystick) and movement_joystick.has_method("reset_input"):
		movement_joystick.call("reset_input")
	if is_instance_valid(world_interaction_button):
		world_interaction_button.visible = false

	var overlay := BuildingWorksiteScene.instantiate() as CanvasLayer
	if overlay == null:
		push_error("[TestFactory] Building Worksite scene could not be instantiated.")
		return
	if not is_instance_valid(confirm_modal):
		confirm_modal = get_tree().root.find_child("DigitalWorld_Confirm_Modal", true, false) as CanvasLayer
	if not is_instance_valid(confirm_modal):
		confirm_modal = ConfirmModalScript.new() as CanvasLayer
		confirm_modal.name = "TestFactory_Confirm_Modal"
		add_child(confirm_modal)
	overlay.name = "BuildingWorksite"
	overlay.set_meta("opened_from_test_factory", true)
	overlay.call(
		"configure",
		confirm_modal,
		floor_count,
		rooms_per_floor,
		room_door_type,
		"#" + exterior_paint_color.to_html(false).to_upper(),
		"#" + interior_paint_color.to_html(false).to_upper(),
		floor_design,
		"#" + floor_color.to_html(false).to_upper(),
		door_design,
		ceiling_design,
		building_size.x,
		building_size.y,
		balcony_enabled,
		balcony_density,
		building_body_type,
		building_shape,
		exterior_paint_gradient_enabled,
		"#" + exterior_paint_gradient_color.to_html(false).to_upper(),
		exterior_paint_gradient_direction,
		interior_paint_gradient_enabled,
		"#" + interior_paint_gradient_color.to_html(false).to_upper(),
		interior_paint_gradient_direction,
		stairs_enabled,
		elevators_enabled,
		staircase_count,
		elevator_count,
		corridor_layout
	)
	overlay.connect("back_requested", Callable(self, "_close_building_worksite"))
	overlay.connect("create_building_requested", Callable(self, "_on_building_worksite_create_requested"))
	building_worksite = overlay
	add_child(building_worksite)
	set_meta("building_worksite_open", true)


func _close_building_worksite() -> void:
	if not is_instance_valid(building_worksite):
		building_worksite = null
		set_meta("building_worksite_open", false)
		return
	var overlay := building_worksite
	building_worksite = null
	overlay.queue_free()
	set_meta("building_worksite_open", false)
	_reset_factory_touch_state()
	if is_instance_valid(movement_joystick) and movement_joystick.has_method("reset_input"):
		movement_joystick.call("reset_input")


func _reset_factory_touch_state() -> void:
	camera_touch_index = -1
	camera_touch_dragging = false
	camera_touch_look_enabled = false
	world_touch_index = -1
	world_touch_dragging = false
	mouse_look_active = false
	mouse_look_dragging = false


func _set_sprint_pressed(pressed: bool) -> void:
	sprint_requested = pressed


func _set_bend_pressed(pressed: bool) -> void:
	if not is_instance_valid(player_collision_shape):
		return
	var capsule := player_collision_shape.shape as CapsuleShape3D
	if capsule == null:
		return
	bend_requested = pressed
	capsule.height = BENT_CAPSULE_HEIGHT if pressed else STANDING_CAPSULE_HEIGHT
	player_collision_shape.position.y = capsule.height * 0.5
	camera_eye_height = BENT_EYE_HEIGHT if pressed else EYE_HEIGHT


func _request_jump() -> void:
	if not is_instance_valid(player) or not player.is_on_floor():
		return
	player.velocity.y = JUMP_VELOCITY


func _get_move_input() -> Vector2:
	if is_instance_valid(movement_joystick):
		var value: Variant = movement_joystick.call("get_value")
		if value is Vector2 and value != Vector2.ZERO:
			return value
	return Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")


func _physics_process(delta: float) -> void:
	if is_instance_valid(building_worksite):
		return
	if not is_instance_valid(player):
		return
	var move_input := _get_move_input()
	var sprinting := _is_sprint_requested() and move_input.length_squared() > 0.0
	var target_horizontal_velocity := _calculate_move_velocity(move_input, sprinting)
	var current_horizontal_velocity := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var movement_acceleration := MOVEMENT_DECELERATION
	if target_horizontal_velocity.length_squared() > 0.000001:
		movement_acceleration = RUN_ACCELERATION if sprinting else WALK_ACCELERATION
	var horizontal_velocity := current_horizontal_velocity.move_toward(
		target_horizontal_velocity,
		movement_acceleration * delta
	)
	player.velocity.x = horizontal_velocity.x
	player.velocity.z = horizontal_velocity.z
	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	elif player.velocity.y < 0.0:
		player.velocity.y = -0.2
	var position_before_move := player.global_position
	player.move_and_slide()
	player.global_position.x = clampf(player.global_position.x, -map_half.x + 1.0, map_half.x - 1.0)
	player.global_position.z = clampf(player.global_position.z, -map_half.y + 1.0, map_half.y - 1.0)
	player.rotation.y = -camera_yaw
	_update_entrance_door_safety(delta)
	_update_movement_diagnostics(move_input, target_horizontal_velocity, position_before_move, delta)


func _calculate_move_velocity(move_input: Vector2, sprinting: bool = false) -> Vector3:
	var input_strength := clampf(move_input.length(), 0.0, 1.0)
	if input_strength <= 0.0:
		return Vector3.ZERO
	var forward := Vector3(sin(camera_yaw), 0.0, -cos(camera_yaw))
	var right := Vector3(cos(camera_yaw), 0.0, sin(camera_yaw))
	var move_direction := right * move_input.x + forward * move_input.y
	if move_direction.length_squared() <= 0.000001:
		return Vector3.ZERO
	var walk_speed := input_strength * 4.0 if input_strength <= 0.25 else 1.0 + (input_strength - 0.25) * 2.0
	var movement_speed := walk_speed
	if sprinting:
		movement_speed *= RUN_SPEED_MAX / WALK_SPEED_MAX
	return move_direction.normalized() * movement_speed


func _is_sprint_requested() -> bool:
	return sprint_requested or Input.is_key_pressed(KEY_SHIFT)


func _update_movement_diagnostics(
	move_input: Vector2,
	target_velocity: Vector3,
	position_before_move: Vector3,
	delta: float
) -> void:
	if not is_instance_valid(movement_diagnostics_label):
		return
	var actual_velocity := Vector2(player.velocity.x, player.velocity.z).length()
	var displacement := Vector2(
		player.global_position.x - position_before_move.x,
		player.global_position.z - position_before_move.z
	).length()
	var measured_speed := displacement / maxf(delta, 0.000001)
	movement_diagnostics_label.text = (
		"INPUT %.2f  TARGET %.2f m/s\nVELOCITY %.2f  DISPLACEMENT %.2f m/s"
		% [move_input.length(), Vector2(target_velocity.x, target_velocity.z).length(), actual_velocity, measured_speed]
	)



func _process(delta: float) -> void:
	_update_pop_debug_panel(delta)
	if is_instance_valid(building_worksite):
		return
	_update_camera()
	_update_elevator_selection_overlay()
func _update_camera() -> void:
	if not is_instance_valid(player_camera) or not is_instance_valid(player):
		return
	var player_transform := player.get_global_transform_interpolated()
	player_camera.global_position = player_transform.origin + Vector3.UP * camera_eye_height
	var look_direction := Vector3(
		sin(camera_yaw) * cos(camera_pitch),
		-sin(camera_pitch),
		-cos(camera_yaw) * cos(camera_pitch)
	)
	player_camera.look_at(player_camera.global_position + look_direction, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(building_worksite):
		return
	var viewport_width := get_viewport().get_visible_rect().size.x
	var camera_start_x := maxf(220.0, viewport_width * 0.52)
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if touch.position.x >= camera_start_x and camera_touch_index == -1:
				# Reserve only the right-side finger for camera look. The left-side
				# movement finger cannot steal the independent camera gesture slot.
				camera_touch_index = touch.index
				camera_touch_start_position = touch.position
				camera_touch_dragging = false
				camera_touch_look_enabled = true
			elif touch.position.x < camera_start_x and world_touch_index == -1:
				world_touch_index = touch.index
				world_touch_start_position = touch.position
				world_touch_dragging = false
		elif not touch.pressed:
			if touch.index == camera_touch_index:
				camera_touch_index = -1
				camera_touch_dragging = false
				camera_touch_look_enabled = false
			elif touch.index == world_touch_index:
				world_touch_index = -1
				world_touch_dragging = false
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == camera_touch_index:
			var total_motion: Vector2 = drag.position - camera_touch_start_position
			if total_motion.length() >= CAMERA_DRAG_THRESHOLD_PIXELS:
				if not camera_touch_dragging and camera_touch_look_enabled:
					_rotate_camera(total_motion)
				elif camera_touch_dragging and camera_touch_look_enabled:
					_rotate_camera(drag.relative)
				camera_touch_dragging = true
		elif drag.index == world_touch_index:
			if drag.position.distance_to(world_touch_start_position) >= CAMERA_DRAG_THRESHOLD_PIXELS:
				world_touch_dragging = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			mouse_look_active = true
			mouse_look_start_position = event.position
			mouse_look_dragging = false
			camera_touch_look_enabled = event.position.x >= camera_start_x
		else:
			mouse_look_active = false
			mouse_look_dragging = false
			camera_touch_look_enabled = false
	elif event is InputEventMouseMotion and mouse_look_active and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var total_motion: Vector2 = event.position - mouse_look_start_position
		if total_motion.length() >= CAMERA_DRAG_THRESHOLD_PIXELS:
			if not mouse_look_dragging and camera_touch_look_enabled:
				_rotate_camera(total_motion)
			elif mouse_look_dragging and camera_touch_look_enabled:
				_rotate_camera(event.relative)
			mouse_look_dragging = true
func _rotate_camera(relative_motion: Vector2) -> void:
	camera_yaw += relative_motion.x * LOOK_SENSITIVITY
	camera_pitch = clampf(camera_pitch + relative_motion.y * LOOK_SENSITIVITY * 0.72, -1.42, 1.25)


var pop_debug_events: Array[String] = []
var pop_debug_panel: PanelContainer
var pop_debug_body: VBoxContainer
var pop_debug_output: RichTextLabel
var pop_debug_toggle: Button
var pop_debug_collapsed := false
var pop_debug_refresh_elapsed := 0.0


func _record_pop_debug(stage: String, detail: String) -> void:
	var stamp := Time.get_datetime_string_from_system()
	pop_debug_events.append("[%s] %s — %s" % [stamp, stage, detail])
	if pop_debug_events.size() > 80:
		pop_debug_events.pop_front()


func _create_pop_debug_panel() -> void:
	var layer := CanvasLayer.new()
	layer.name = "POPCeilingDebugLayer"
	layer.layer = 30
	add_child(layer)
	pop_debug_panel = PanelContainer.new()
	pop_debug_panel.name = "POPCeilingDebugPanel"
	pop_debug_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	pop_debug_panel.position = Vector2(12.0, 12.0)
	pop_debug_panel.custom_minimum_size = Vector2(320.0, 0.0)
	pop_debug_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	layer.add_child(pop_debug_panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	pop_debug_panel.add_child(outer)
	var header := HBoxContainer.new()
	outer.add_child(header)
	pop_debug_toggle = Button.new()
	pop_debug_toggle.text = "POP DEBUG  ▼"
	pop_debug_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pop_debug_toggle.pressed.connect(_toggle_pop_debug_panel)
	header.add_child(pop_debug_toggle)
	var copy_button := Button.new()
	copy_button.text = "COPY LOG"
	copy_button.pressed.connect(_copy_pop_debug_log)
	header.add_child(copy_button)
	pop_debug_body = VBoxContainer.new()
	pop_debug_body.add_theme_constant_override("separation", 4)
	outer.add_child(pop_debug_body)
	var hint := Label.new()
	hint.text = "Live mesh-generation diagnostics"
	hint.add_theme_color_override("font_color", Color("#AFC7D8"))
	pop_debug_body.add_child(hint)
	pop_debug_output = RichTextLabel.new()
	pop_debug_output.fit_content = true
	pop_debug_output.scroll_active = true
	pop_debug_output.custom_minimum_size = Vector2(300.0, 210.0)
	pop_debug_output.bbcode_enabled = false
	pop_debug_output.add_theme_font_size_override("normal_font_size", 12)
	pop_debug_body.add_child(pop_debug_output)
	_record_pop_debug("Panel initialized", "Collapsible diagnostics and clipboard export are active.")


func _toggle_pop_debug_panel() -> void:
	pop_debug_collapsed = not pop_debug_collapsed
	if is_instance_valid(pop_debug_body):
		pop_debug_body.visible = not pop_debug_collapsed
	if is_instance_valid(pop_debug_toggle):
		pop_debug_toggle.text = "POP DEBUG  ▶" if pop_debug_collapsed else "POP DEBUG  ▼"


func _copy_pop_debug_log() -> void:
	var report := _get_pop_debug_report()
	DisplayServer.clipboard_set(report)
	if is_instance_valid(pop_debug_output):
		pop_debug_output.text = report + "\n\n[Copied to clipboard]"


func _get_pop_debug_report() -> String:
	var lines: Array[String] = [
		"DIGITAL WORLD — POP CEILING LIVE DIAGNOSTICS",
		"Time: " + Time.get_datetime_string_from_system(),
		"Selected design: " + ceiling_design,
		"Configured floors: " + str(floor_count),
		"Building footprint: %.2f × %.2f m" % [building_size.x, building_size.y]
	]
	var building := find_child("TestBuilding01", true, false) as Node3D
	if building == null:
		lines.append("BUILD RESULT: BUILDING NODE NOT FOUND")
	else:
		var ceiling_mesh := building.find_child("TestBuildingInteriorFloors", true, false) as MeshInstance3D
		if ceiling_mesh == null or ceiling_mesh.mesh == null:
			lines.append("BUILD RESULT: INTERIOR FLOOR/CEILING MESH MISSING")
		else:
			var mesh := ceiling_mesh.mesh
			var pop_surface_index := int(ceiling_mesh.get_meta("ceiling_surface_index", -1))
			lines.append("BUILD RESULT: MESH ATTACHED")
			lines.append("Actual surfaces: %d | POP surface index: %d (expected 5)" % [mesh.get_surface_count(), pop_surface_index])
			lines.append("Actual metadata underside flag: %s" % str(ceiling_mesh.get_meta("ceiling_underside_replaced", false)))
			if pop_surface_index >= 0 and pop_surface_index < mesh.get_surface_count():
				var arrays: Array = mesh.surface_get_arrays(pop_surface_index)
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				lines.append("POP surface vertices: %d | indices: %d" % [vertices.size(), indices.size()])
				lines.append("POP geometry workload: %d / 280000 vertices | %d / 1600000 indices" % [vertices.size(), indices.size()])
				if not vertices.is_empty():
					var min_y := INF
					var max_y := -INF
					var min_profile_y := INF
					var max_profile_y := -INF
					for vertex in vertices:
						min_y = minf(min_y, vertex.y)
						max_y = maxf(max_y, vertex.y)
						var floor_local_y := fposmod(vertex.y, FLOOR_TO_FLOOR_HEIGHT)
						min_profile_y = minf(min_profile_y, floor_local_y)
						max_profile_y = maxf(max_profile_y, floor_local_y)
					lines.append("POP world Y range: %.4f to %.4f m" % [min_y, max_y])
					lines.append("Per-floor profile range: %.4f to %.4f m | variation: %.4f m" % [min_profile_y, max_profile_y, max_profile_y - min_profile_y])
					var downward_vertex_normals := 0
					if normals.size() == vertices.size():
						for vertex_normal in normals:
							if vertex_normal.y < -0.45:
								downward_vertex_normals += 1
					var triangle_count := floori(float(indices.size()) / 3.0) if not indices.is_empty() else floori(float(vertices.size()) / 3.0)
					var downward := 0
					var upward := 0
					for tri in range(triangle_count):
						var ia := int(indices[tri * 3]) if not indices.is_empty() else tri * 3
						var ib := int(indices[tri * 3 + 1]) if not indices.is_empty() else tri * 3 + 1
						var ic := int(indices[tri * 3 + 2]) if not indices.is_empty() else tri * 3 + 2
						if ia >= vertices.size() or ib >= vertices.size() or ic >= vertices.size():
							continue
						# Godot treats clockwise triangle winding as front-facing. Reverse the
						# right-hand cross-product order to report the same facing as generated normals.
						var normal := (vertices[ic] - vertices[ia]).cross(vertices[ib] - vertices[ia]).normalized()
						if normal.y < -0.45:
							downward += 1
						elif normal.y > 0.45:
							upward += 1
					lines.append("Surface normals: %d downward / %d total" % [downward_vertex_normals, normals.size()])
					lines.append("Triangle orientation (Godot clockwise front-face convention): %d downward | %d upward | %d total" % [downward, upward, triangle_count])
					var profile_ok := max_profile_y - min_profile_y > 0.05
					var normals_ok := normals.size() == vertices.size() and downward_vertex_normals >= int(normals.size() * 0.70)
					var orientation_ok := triangle_count > 0 and downward >= int(triangle_count * 0.70)
					var budget_ok := vertices.size() <= 280000 and indices.size() <= 1600000
					var surface_ok := pop_surface_index == 5 and mesh.get_surface_count() == 7
					var geometry_ok := profile_ok and normals_ok and orientation_ok and budget_ok and surface_ok
					lines.append("GEOMETRY CHECK: %s" % ("PASS — non-flat profile, downward underside and mobile mesh budget" if geometry_ok else "FAIL — profile, orientation, surface index or mesh budget check"))
				else:
					lines.append("GEOMETRY CHECK: FAIL — POP vertex array is empty")
			else:
				lines.append("GEOMETRY CHECK: FAIL — POP surface metadata index is invalid")
	lines.append("")
	lines.append("GENERATION EVENTS:")
	for event in pop_debug_events:
		lines.append(event)
	return "\\n".join(lines)


func _update_pop_debug_panel(delta: float) -> void:
	if not is_instance_valid(pop_debug_output) or pop_debug_collapsed:
		return
	pop_debug_refresh_elapsed += delta
	if pop_debug_refresh_elapsed < 1.0:
		return
	pop_debug_refresh_elapsed = 0.0
	pop_debug_output.text = _get_pop_debug_report()
