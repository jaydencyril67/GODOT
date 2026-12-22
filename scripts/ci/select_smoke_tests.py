#!/usr/bin/env python3
"""Select only the DigitalWorld smoke tests affected by the current change."""

from __future__ import annotations

import fnmatch
import json
import re
import os
import subprocess
import sys
from pathlib import Path

ALL_TEST_JOBS = (
    "camera-worksite-smoke",
    "construction-worksite-layout-smoke",
    "building-worksite-square-only-smoke",
    "facade-opening-clearance-smoke",
    "building-internal-layout-smoke",
    "skyscraper-blue-glass-smoke",
    "research-dashboard-smoke",
    "project-dashboard-smoke",
    "product-studio-smoke",
    "ground-construction-smoke",
    "owned-plot-gates-smoke",
    "processor-worksite-smoke",
    "phone-worksite-startup-visibility-smoke",
    "camera-creation-smoke",
    "lock-screen-designer-smoke",
    "phone-handset-model-smoke",
    "xmorph-lock-screen-smoke",
    "home-screen-smoke",
    "world-globe-smoke",
    "world-grass-spawn-smoke",
    "world-rendering-optimization-smoke",
    "company-campus-smoke",
    "fence-construction-workers-smoke",
    "api-client-session-smoke",
    "worker-character-assets-animation-smoke",
    "worker-model-factory-smoke",
    "universal-worksite-component-smoke",
    "construction-skeleton-engine-smoke",
    "building-construction-integration-smoke",
    "smart-cache-manager-smoke",
    "staff-worksites-smoke",
)

# A single subsystem change can affect more than one regression test.
# Keep these rules conservative: unknown game-code paths fall back to the
# complete suite rather than silently skipping a potentially relevant test.
RULES: dict[str, tuple[str, ...]] = {
    "universal-worksite-component-smoke": (
        "scripts/worksites/universal_worksite_component.gd",
        "scenes/universal_worksite_component.tscn",
        "scripts/worksites/universal_worksite_slider.gd",
        "scenes/universal_worksite_slider.tscn",
        "scripts/worksites/universal_worksite_glass_style.gd",
        "scripts/worksites/universal_worksite_lab.gd",
        "scenes/universal_worksite_lab.tscn",
        "scripts/tests/universal_worksite_component_smoke.gd",
        "scripts/worksites/battery_creation_worksite.gd",
        "scenes/battery_creation_worksite.tscn",
    ),
    "worker-model-factory-smoke": (
        "scripts/world/worker_model_factory.gd",
        "scripts/world/worker_human_motion_layer.gd",
        "scenes/worker_model_factory.tscn",
        "scripts/tests/worker_model_factory_smoke.gd",
    ),
    "construction-worksite-layout-smoke": (
        "scenes/construction_worksite.tscn",
        "scripts/construction_worksite.gd",
        "scripts/tests/construction_worksite_smoke.gd",
    ),
    "building-worksite-square-only-smoke": (
        "scripts/world/building_cost_engine.gd",
        "scripts/world/building_engine.gd",
        "scripts/world/building_worksite.gd",
        "scenes/building_worksite.tscn",
        "scripts/world/building_runtime.gd",
        "scripts/tests/building_worksite_smoke.gd",
    ),
    "facade-opening-clearance-smoke": (
        "scripts/world/building_engine.gd",
        "scripts/world/building_internal_layout.gd",
        "scripts/world/building_runtime.gd",
        "scripts/world/skyscraper_facade_builder.gd",
        "scenes/building_runtime.tscn",
        "scripts/tests/test_factory_facade_alignment_smoke.gd",
        "scripts/tests/test_factory_lobby_facade_regression.gd",
        "scripts/tests/conventional_window_orientation_smoke.gd",
        "scripts/tests/test_factory_smoke.gd",
    ),
    "building-internal-layout-smoke": (
        "scripts/world/building_engine.gd",
        "scripts/world/building_internal_layout.gd",
        "scripts/world/building_runtime.gd",
        "scripts/world/building_elevator_system.gd",
        "scenes/building_runtime.tscn",
        "scripts/tests/building_internal_layout_smoke.gd",
        "scripts/tests/test_factory_elevator_cabin_occlusion_smoke.gd",
        "scripts/tests/test_factory_smoke.gd",
    ),
    "skyscraper-blue-glass-smoke": (
        "scripts/world/skyscraper_facade_builder.gd",
        "scripts/world/architectural_glass_library.gd",
        "shaders/architectural_glass.gdshader",
        "scripts/tests/skyscraper_facade_panel_material_smoke.gd",
    ),
    "research-dashboard-smoke": (
        "scripts/digitalworld_research_manager.gd",
        "scripts/research_allocation_dashboard.gd",
        "scenes/phone_research_dashboard.tscn",
        "scripts/camera_research_dashboard.gd",
        "scripts/screen_technology_system.gd",
        "scripts/tests/research_dashboard_smoke.gd",
        "scripts/research_landing_screen.gd",
        "scenes/phone_research.tscn",
        "scripts/tests/phone_research_landing_smoke.gd",
        "scripts/digitalworld_game.gd",
        "scripts/core/authored_scene_loader.gd",
    ),
    "product-studio-smoke": (
        "scripts/digitalworld_game.gd",
        "scripts/create_product_screen.gd",
        "scenes/create_product_screen.tscn",
        "scripts/tests/create_product_screen_smoke.gd",
    ),
    "project-dashboard-smoke": (
        "scripts/project_dashboard.gd",
        "scenes/project_dashboard.tscn",
        "scripts/tests/project_dashboard_smoke.gd",
        "scenes/building_worksite.tscn",
        "scripts/world/building_worksite.gd",
        "scripts/ui/digitalworld_confirm_modal.gd",
        "scripts/world/fence_construction_manager.gd",
        "scripts/world/fence_material_library.gd",
        "scripts/world/ground_construction_manager.gd",
        "scripts/world/owned_plot_gate_construction_manager.gd",
        "scripts/world/owned_plot_gate_assets.gd",
        "scenes/gates/standard_gate.tscn",
        "scenes/gates/premium_gate.tscn",
        "scenes/gates/luxury_gate.tscn",
        "scenes/gates/elite_gate.tscn",
        "scenes/gates/wooden_plot_gate.tscn",
        "scripts/world/wooden_plot_gate_operation_controller.gd",
    ),
    "ground-construction-smoke": (
        "scripts/world/ground_construction_manager.gd",
        "scripts/world/ground_surface_library.gd",
        "scenes/campus_land_plots.tscn",
        "scripts/realistic_human_character.gd",
        "scripts/world/fence_worker_actor.gd",
        "scripts/world/worker_human_motion_layer.gd",
        "scripts/tests/ground_construction_smoke.gd",
    ),
    "owned-plot-gates-smoke": (
        "scenes/gates/standard_gate.tscn",
        "scenes/gates/premium_gate.tscn",
        "scenes/gates/luxury_gate.tscn",
        "scenes/gates/elite_gate.tscn",
        "scripts/world/standard_gate_operation_controller.gd",
        "scripts/world/premium_gate_operation_controller.gd",
        "scripts/world/luxury_gate_operation_controller.gd",
        "scripts/world/elite_gate_operation_controller.gd",
        "scripts/world/owned_plot_gate_assets.gd",
        "scripts/world/gate_material_library.gd",
        "scripts/world/owned_plot_gate_construction_manager.gd",
        "scenes/gates/wooden_plot_gate.tscn",
        "scripts/world/wooden_plot_gate_operation_controller.gd",
        "scripts/realistic_human_character.gd",
        "scripts/world/fence_worker_actor.gd",
        "scripts/world/worker_human_motion_layer.gd",
        "scripts/tests/owned_plot_gates_smoke.gd",
        "scripts/tests/luxury_gate_factory_smoke.gd",
        "scripts/tests/premium_gate_factory_smoke.gd",
    ),
    "processor-worksite-smoke": (
        "scripts/processor_creation_worksite.gd",
        "scripts/digitalworld_game.gd",
        "scripts/processor_design_library.gd",
        "scripts/processor_research_dashboard.gd",
        "scenes/processor_creation_worksite.tscn",
        "scenes/processor_research_dashboard.tscn",
        "scripts/tests/processor_worksite_smoke.gd",
    ),
    "phone-worksite-startup-visibility-smoke": (
        "scripts/phone_creation_worksite.gd",
        "scenes/phone_creation_worksite.tscn",
        "scenes/phone_worksite_color_picker_panel.tscn",
        "scenes/phone_worksite_software_summary_content.tscn",
        "scenes/phone_worksite_software_specification_entry.tscn",
        "scenes/phone_worksite_side_button_configuration.tscn",
        "scenes/phone_worksite_camera_mp_slider_card.tscn",
        "scenes/phone_worksite_back_design_controls.tscn",
        "scenes/phone_worksite_charger_page_header.tscn",
        "scenes/phone_worksite_charger_power_slider_row.tscn",
        "scenes/phone_worksite_charger_option_button.tscn",
        "scenes/phone_worksite_power_bank_controls.tscn",
        "scenes/phone_worksite_accessory_controls.tscn",
        "scenes/phone_worksite_speaker_controls.tscn",
        "scenes/phone_worksite_box_package_controls.tscn",
        "scenes/phone_worksite_rear_hardware_controls.tscn",
        "scenes/phone_worksite_phone_case_controls.tscn",
        "scenes/phone_worksite_protection_glass_controls.tscn",
        "scenes/phone_worksite_wireless_charge_controls.tscn",
        "scenes/phone_worksite_gradient_options.tscn",
        "scenes/phone_worksite_color_picker_columns.tscn",
        "scenes/phone_worksite_build_shimmer.tscn",
        "scripts/tests/phone_worksite_startup_visibility_smoke.gd",
    ),
    "camera-creation-smoke": (
        "scripts/camera_creation_worksite.gd",
        "scripts/core/digital_world_cache.gd",
        "scripts/digitalworld_game.gd",
        "scripts/camera_preview_studio.gd",
        "scripts/camera_worksite_phone_model.gd",
        "scripts/digitalworld_research_manager.gd",
        "scripts/screen_technology_system.gd",
        "scripts/phone_handset_model.gd",
        "scenes/camera_creation_worksite.tscn",
        "scripts/camera_worksite_glass_arrow_button.gd",
        "scripts/tests/camera_creation_worksite_smoke.gd",
    ),
    "camera-worksite-smoke": (
        "scripts/camera_creation_worksite.gd",
        "scripts/core/digital_world_cache.gd",
        "scripts/digitalworld_game.gd",
        "scripts/camera_preview_studio.gd",
        "scripts/camera_worksite_phone_model.gd",
        "scripts/digitalworld_research_manager.gd",
        "scripts/screen_technology_system.gd",
        "scripts/phone_handset_model.gd",
        "scenes/camera_creation_worksite.tscn",
        "scripts/camera_worksite_glass_arrow_button.gd",
        "scripts/tests/camera_creation_worksite_smoke.gd",
    ),
    "lock-screen-designer-smoke": (
        "scripts/lock_screen_designer.gd",
        "scripts/lock_screen_asset_library.gd",
        "scripts/lock_screen_layout_library.gd",
        "scripts/status_bar_asset_library.gd",
        "scripts/os/procedural_os_engine.gd",
        "scripts/os/procedural_wallpaper_library.gd",
        "scripts/ui/digital_lock_screen_clock.gd",
        "scripts/ui/lock_screen_clock.gd",
        "scripts/ui/lock_screen_fingerprint_prompt.gd",
        "scripts/ui/lock_screen_shortcut.gd",
        "scripts/ui/lock_screen_status_bar.gd",
        "scripts/tests/lock_screen_designer_smoke.gd",
    ),
    "phone-handset-model-smoke": (
        "scripts/phone_handset_model.gd",
        "scripts/tests/phone_handset_model_smoke.gd",
    ),
    "xmorph-lock-screen-smoke": (
        "scripts/lock_screen_asset_library.gd",
        "scripts/status_bar_asset_library.gd",
        "scripts/ui/lock_screen_media_player_card.gd",
        "scripts/ui/lock_screen_notification_card.gd",
        "scripts/ui/xmorph_clock_face_asset_library.gd",
        "scripts/ui/xmorph_widget_asset_library.gd",
        "scripts/tests/xmorph_lock_screen_assets_smoke.gd",
    ),
    "home-screen-smoke": (
        "scripts/home_screen_designer.gd",
        "scripts/app_icon_library.gd",
        "scripts/ui/digital_lock_screen_clock.gd",
        "scripts/tests/home_screen_smoke.gd",
    ),
    "world-globe-smoke": (
        "scripts/world/world_globe.gd",
        "scenes/world_globe.tscn",
        "scripts/tests/world_globe_smoke.gd",
    ),
    "world-grass-spawn-smoke": (
        "scenes/World.tscn",
        "scripts/world/world_plot_fences.gd",
        "scenes/world/world_plot_wood_material.tres",
        "Textures/Wood/WoodFloor034_1K-JPG_Color.jpg",
        "Textures/Wood/WoodFloor034_1K-JPG_NormalGL.jpg",
        "Textures/Wood/WoodFloor034_1K-JPG_Roughness.jpg",
        "Textures/Wood/WoodFloor034_1K-JPG_AmbientOcclusion.jpg",,
        "scenes/world/world_plots.tscn",
        "scenes/world/world_plot_surface.tscn",
        "scenes/world/world_asphalt_road_network.tscn",
        "scenes/world/world_asphalt_horizontal_material.tres",
        "scenes/world/world_asphalt_vertical_material.tres",
        "scenes/world/world_asphalt_material.tres",
        "scripts/world/world.gd",
        "Textures/Asphalt/Asphalt026C_1K-JPG_Color.jpg",
        "Textures/Asphalt/Asphalt026C_1K-JPG_NormalGL.jpg",
        "Textures/Asphalt/Asphalt026C_1K-JPG_Roughness.jpg",
        "Textures/Asphalt/Asphalt026C_1K-JPG_AmbientOcclusion.jpg",
        "Textures/Grass/Grass002_1K-JPG_Color.jpg",
        "Textures/Grass/Grass002_1K-JPG_NormalGL.jpg",
        "Textures/Grass/Grass002_1K-JPG_Roughness.jpg",
        "Textures/Grass/Grass002_1K-JPG_AmbientOcclusion.jpg",
        "scripts/tests/world_grass_spawn_smoke.gd",
    ),
    "world-rendering-optimization-smoke": (
        "scenes/World.tscn",
        "scripts/world/world_plot_fences.gd",
        "scenes/world/world_plot_wood_material.tres",
        "Textures/Wood/WoodFloor034_1K-JPG_Color.jpg",
        "Textures/Wood/WoodFloor034_1K-JPG_NormalGL.jpg",
        "Textures/Wood/WoodFloor034_1K-JPG_Roughness.jpg",
        "Textures/Wood/WoodFloor034_1K-JPG_AmbientOcclusion.jpg",,
        "scripts/world/world_phone.gd",
        "scenes/world/world_plots.tscn",
        "scenes/world/world_plot_surface.tscn",
        "scenes/world/world_asphalt_road_network.tscn",
        "scenes/world/world_asphalt_horizontal_material.tres",
        "scenes/world/world_asphalt_vertical_material.tres",
        "scenes/world/world_asphalt_material.tres",
        "scripts/world/world.gd",
        "Textures/Asphalt/Asphalt026C_1K-JPG_Color.jpg",
        "Textures/Asphalt/Asphalt026C_1K-JPG_NormalGL.jpg",
        "Textures/Asphalt/Asphalt026C_1K-JPG_Roughness.jpg",
        "Textures/Asphalt/Asphalt026C_1K-JPG_AmbientOcclusion.jpg",
        "Textures/HDRI Environment/DaySkyHDRI069A_2K_HDR.exr",
        "Textures/Grass/Grass002_1K-JPG_Color.jpg",
        "Textures/Grass/Grass002_1K-JPG_NormalGL.jpg",
        "Textures/Grass/Grass002_1K-JPG_Roughness.jpg",
        "Textures/Grass/Grass002_1K-JPG_AmbientOcclusion.jpg",
        "scripts/tests/world_rendering_optimization_smoke.gd",
        "scripts/tests/world_runtime_startup_smoke.gd",
    ),
    "company-campus-smoke": (
        "scripts/world/world_phone.gd",
        "scripts/core/digital_world_cache.gd",
        "scripts/world/company_campus.gd",
        "scenes/campus_land_plots.tscn",
        "scripts/world/campus_building_placement_manager.gd",
        "scripts/world/campus_joystick.gd",
        "scripts/world/digitalworld_landing_campus.gd",
        "scenes/company_campus.tscn",
        "scripts/tests/company_campus_smoke.gd",
        "scripts/world/fence_construction_manager.gd",
        "scripts/world/fence_geometry.gd",
        "scripts/world/fence_material_library.gd",
        "scripts/world/fence_worker_actor.gd",
        "scripts/world/worker_human_motion_layer.gd",
        "scripts/world/fence_worker_profiles.gd",
        "scripts/realistic_human_character.gd",
        "scripts/world/ground_construction_manager.gd",
        "scripts/world/ground_surface_library.gd",
        "scripts/world/owned_plot_gate_assets.gd",
        "scripts/world/gate_material_library.gd",
        "scripts/world/owned_plot_gate_construction_manager.gd",
        "scenes/gates/standard_gate.tscn",
        "scenes/gates/premium_gate.tscn",
        "scenes/gates/luxury_gate.tscn",
        "scenes/gates/elite_gate.tscn",
        "scenes/gates/wooden_plot_gate.tscn",
        "scripts/world/wooden_plot_gate_operation_controller.gd",
    ),
    "fence-construction-workers-smoke": (
        "scripts/world/fence_construction_manager.gd",
        "scripts/world/fence_geometry.gd",
        "scripts/world/fence_worker_actor.gd",
        "scripts/world/worker_human_motion_layer.gd",
        "scripts/world/fence_worker_profiles.gd",
        "scripts/realistic_human_character.gd",
        "scripts/tests/fence_construction_workers_smoke.gd",
    ),
    "api-client-session-smoke": (
        "scripts/network/api_client.gd",
        "scripts/tests/api_client_session_smoke.gd",
    ),
    "construction-skeleton-engine-smoke": (
        "scripts/world/construction_skeleton_engine.gd",
        "scripts/world/construction_skeleton_worker_profiles.gd",
        "scripts/tests/construction_skeleton_engine_smoke.gd",
        "scripts/world/fence_worker_actor.gd",
        "scripts/realistic_human_character.gd",
        "scenes/realistic_human_character.tscn",
        "scripts/world/worker_human_motion_layer.gd",
        "assets/characters/Security.glb",
    ),
    "building-construction-integration-smoke": (
        "scripts/world/building_construction_schedule.gd",
        "scripts/world/campus_building_construction_manager.gd",
        "scripts/world/company_campus.gd",
        "scripts/world/construction_skeleton_engine.gd",
        "scripts/world/building_engine.gd",
        "scripts/world/building_runtime.gd",
        "scripts/digitalworld_game.gd",
        "scenes/building_runtime.tscn",
        "scripts/tests/campus_building_construction_smoke.gd",
    ),
    "worker-character-assets-animation-smoke": (
                "scripts/world/worker_human_motion_layer.gd",
                "assets/characters/Security.glb",
        "scripts/tests/worker_character_assets_animation_smoke.gd",
    ),
    "staff-worksites-smoke": (
        "scripts/world/digitalworld_staff_market.gd",
        "scripts/world/staff_candidate_card.gd",
        "scripts/world/staff_employee_card.gd",
        "scenes/staff_market.tscn",
        "scenes/staff_management.tscn",
        "scenes/staff_candidate_card.tscn",
        "scenes/staff_employee_card.tscn",
        "scenes/staff_worksites_layer.tscn",
        "scripts/tests/staff_worksites_smoke.gd",
    ),
    "smart-cache-manager-smoke": (
        "scripts/core/digital_world_cache.gd",
        "scripts/tests/digital_world_cache_smoke.gd",
        "scripts/network/api_client.gd",
        "scripts/digitalworld_game.gd",
        "project.godot",
    ),
}

RUNTIME_SUFFIXES = {
    ".gd", ".tscn", ".tres", ".res", ".gdshader", ".shader",
    ".import", ".godot", ".cfg",
}
MAIN_SCENE_PATHS = {
    "scripts/digitalworld_game.gd",
    "scenes/main.tscn",
    "project.godot",
    "export_presets.cfg",
}
GLOBAL_FULL_PATHS = {
    "project.godot",
    "export_presets.cfg",
}


def normalize_path(path: str) -> str:
    path = path.replace("\\", "/")
    while path.startswith("./"):
        path = path[2:]
    # Godot sidecar UID changes belong to their script.
    if path.endswith(".gd.uid"):
        path = path[:-4]
    return path


# The retained Security character is exercised by the targeted worker-asset
# regression. Loader and worker-system script changes select their own dependent
# construction/factory smoke tests below.
SCOPED_ASSET_PATHS = {
    "assets/characters/Security.glb",
}


def is_global_full_change(path: str) -> bool:
    if path in SCOPED_ASSET_PATHS:
        return False
    return (
        path in GLOBAL_FULL_PATHS
        or path.startswith((".github/", "scripts/ci/", "addons/", "assets/", "themes/", "shaders/"))
    )


def is_runtime_change(path: str) -> bool:
    suffix = Path(path).suffix.lower()
    return suffix in RUNTIME_SUFFIXES or path.endswith(".gd.uid")


def matching_jobs_for_path(path: str) -> set[str]:
    matched: set[str] = set()
    for job_id, patterns in RULES.items():
        if any(fnmatch.fnmatchcase(path, pattern) for pattern in patterns):
            matched.add(job_id)
    return matched


def select_tests(paths: list[str], force_full: bool = False) -> set[str]:
    if force_full:
        return set(ALL_TEST_JOBS)

    normalized_paths = [normalize_path(path) for path in paths if path.strip()]
    if any(is_global_full_change(path) for path in normalized_paths):
        return set(ALL_TEST_JOBS)

    selected: set[str] = set()
    unknown_runtime_change = False

    for path in normalized_paths:
        matches = matching_jobs_for_path(path)
        selected.update(matches)
        if is_runtime_change(path) and not matches:
            unknown_runtime_change = True

    # Fail safe when a new/renamed script or scene has no explicit ownership rule.
    if unknown_runtime_change:
        return set(ALL_TEST_JOBS)

    # Changes to the central game controller affect multiple connected systems.
    if "scripts/digitalworld_game.gd" in normalized_paths:
        return set(ALL_TEST_JOBS)

    return selected


def get_changed_paths() -> tuple[list[str], bool, str]:
    event_name = os.environ.get("EVENT_NAME", "")
    event_path = os.environ.get("EVENT_PATH", "")
    event: dict = {}
    if event_path and Path(event_path).exists():
        event = json.loads(Path(event_path).read_text(encoding="utf-8"))

    if event_name == "workflow_dispatch":
        return [], True, "manual workflow dispatch requests the complete suite"

    if event_name == "pull_request":
        base_sha = event.get("pull_request", {}).get("base", {}).get("sha", "")
        if not base_sha:
            return [], True, "pull request base SHA was unavailable; using the full suite"
        revision = f"{base_sha}...HEAD"
    elif event_name == "push":
        before = event.get("before", "")
        if not before or set(before) == {"0"}:
            return [], True, "new branch or missing push base; using the full suite"
        revision = f"{before}..HEAD"
    else:
        return [], True, f"unsupported event '{event_name}'; using the full suite"

    try:
        result = subprocess.run(
            ["git", "diff", "--name-only", revision],
            check=True,
            capture_output=True,
            text=True,
        )
    except (subprocess.CalledProcessError, FileNotFoundError) as error:
        detail = getattr(error, "stderr", "") or str(error)
        return [], True, f"could not calculate changed files ({detail.strip()}); using the full suite"

    paths = [line.strip() for line in result.stdout.splitlines() if line.strip()]
    return paths, False, f"detected {len(paths)} changed file(s) using {revision}"


def emit_github_outputs(selected: set[str], run_project_validation: bool, run_main_scene: bool) -> None:
    output_path = os.environ.get("GITHUB_OUTPUT")
    if not output_path:
        raise RuntimeError("GITHUB_OUTPUT is missing")
    ordered = [job for job in ALL_TEST_JOBS if job in selected]
    with Path(output_path).open("a", encoding="utf-8") as output:
        output.write(f"selected_tests={json.dumps(ordered, separators=(',', ':'))}\n")
        output.write(f"run_project_validation={'true' if run_project_validation else 'false'}\n")
        output.write(f"run_main_scene={'true' if run_main_scene else 'false'}\n")


def validate_workflow_test_job_ids() -> None:
    workflow_path = Path(".github/workflows/godot-checks.yml")
    if not workflow_path.is_file():
        raise AssertionError(f"GitHub Actions workflow is missing: {workflow_path}")

    lines = workflow_path.read_text(encoding="utf-8").splitlines()
    blocks: dict[str, list[str]] = {}
    current_job = ""
    for line in lines:
        match = re.match(r"^  ([a-z0-9][a-z0-9_-]*):\s*$", line)
        if match:
            current_job = match.group(1)
            blocks[current_job] = []
        elif current_job:
            blocks[current_job].append(line)

    workflow_test_jobs = {
        job_id
        for job_id, block in blocks.items()
        if any(line.strip() == "needs: test-selection" for line in block)
        and any("selected_tests" in line for line in block)
    }
    selector_jobs = set(ALL_TEST_JOBS)
    missing = sorted(selector_jobs - workflow_test_jobs)
    untracked = sorted(workflow_test_jobs - selector_jobs)
    if missing or untracked:
        raise AssertionError(
            "Workflow/selector job mismatch: "
            f"missing workflow jobs={missing}; untracked workflow jobs={untracked}"
        )
    print(f"WORKFLOW SMOKE JOB PARITY: PASS ({len(selector_jobs)} jobs)")


def run_self_tests() -> None:
    cases = [
        (
            ["scripts/world/building_engine.gd"],
            {
                "building-worksite-square-only-smoke",
                "facade-opening-clearance-smoke",
                "building-internal-layout-smoke",
                "building-construction-integration-smoke",
            },
        ),
        (
            ["scripts/world/campus_building_placement_manager.gd"],
            {"company-campus-smoke"},
        ),
        (
            ["scripts/world/fence_worker_actor.gd"],
            {
                "fence-construction-workers-smoke",
                "company-campus-smoke",
                "ground-construction-smoke",
                "owned-plot-gates-smoke",
                "construction-skeleton-engine-smoke",
            },
        ),
        (
            ["scripts/network/api_client.gd"],
            {"api-client-session-smoke", "smart-cache-manager-smoke"},
        ),
        (
            ["scripts/core/digital_world_cache.gd"],
            {"camera-creation-smoke", "camera-worksite-smoke", "smart-cache-manager-smoke", "company-campus-smoke"},
        ),
        (
            [
                "scripts/world/digitalworld_staff_market.gd",
                "scenes/staff_market.tscn",
                "scenes/staff_management.tscn",
                "scenes/staff_candidate_card.tscn",
                "scenes/staff_employee_card.tscn",
                "scenes/staff_worksites_layer.tscn",
                "scripts/tests/staff_worksites_smoke.gd",
            ],
            {"staff-worksites-smoke"},
        ),
        (
            [
                "scripts/world/digitalworld_staff_market.gd",
                "scripts/world/staff_candidate_card.gd",
                "scripts/world/staff_employee_card.gd",
                "scenes/staff_market.tscn",
                "scenes/staff_management.tscn",
                "scenes/staff_candidate_card.tscn",
                "scenes/staff_employee_card.tscn",
                "scenes/staff_worksites_layer.tscn",
                "scripts/tests/staff_worksites_smoke.gd",
            ],
            {"staff-worksites-smoke"},
        ),
        (
            ["scripts/tests/digital_world_cache_smoke.gd"],
            {"smart-cache-manager-smoke"},
        ),
        (
            [
                "scripts/tests/worker_character_assets_animation_smoke.gd",
            ],
            {"worker-character-assets-animation-smoke"},
        ),
        (
            ["scripts/worksites/universal_worksite_component.gd", "scenes/universal_worksite_component.tscn"],
            {"universal-worksite-component-smoke"},
        ),
        (
            [
                "scripts/worksites/universal_worksite_slider.gd",
                "scenes/universal_worksite_slider.tscn",
                "scripts/worksites/universal_worksite_glass_style.gd",
            ],
            {"universal-worksite-component-smoke"},
        ),
        (
            ["assets/characters/Security.glb"],
            {
                "construction-skeleton-engine-smoke",
                "worker-character-assets-animation-smoke",
            },
        ),
        (
            ["scripts/realistic_human_character.gd"],
            {
                "company-campus-smoke",
                "ground-construction-smoke",
                "owned-plot-gates-smoke",
                "fence-construction-workers-smoke",
                "construction-skeleton-engine-smoke",
            },
        ),
        (
            ["scripts/world/worker_human_motion_layer.gd"],
            {
                "company-campus-smoke",
                "ground-construction-smoke",
                "owned-plot-gates-smoke",
                "fence-construction-workers-smoke",
                "construction-skeleton-engine-smoke",
                "worker-character-assets-animation-smoke",
                "worker-model-factory-smoke",
            },
        ),
        (
            ["assets/characters/Security.glb"],
            {
                "construction-skeleton-engine-smoke",
                "worker-character-assets-animation-smoke",
            },
        ),
        (
            ["scenes/world/world_plots.tscn"],
            {"world-grass-spawn-smoke", "world-rendering-optimization-smoke"},
        ),
        (
            ["scenes/world/world_plot_surface.tscn"],
            {"world-grass-spawn-smoke", "world-rendering-optimization-smoke"},
        ),
        (
            ["scripts/world/world.gd"],
            {"world-grass-spawn-smoke", "world-rendering-optimization-smoke"},
        ),
        (
            ["scripts/world/world_plot_fences.gd", "scenes/world/world_plot_wood_material.tres"],
            {"world-grass-spawn-smoke", "world-rendering-optimization-smoke"},
        ),
        (
            ["Textures/Wood/WoodFloor034_1K-JPG_Color.jpg"],
            {"world-grass-spawn-smoke", "world-rendering-optimization-smoke"},
        ),
        (
            ["project.godot"],
            set(ALL_TEST_JOBS),
        ),
        (
            ["scripts/world/construction_skeleton_engine.gd"],
            {"construction-skeleton-engine-smoke", "building-construction-integration-smoke"},
        ),
        (
            ["scripts/world/campus_building_construction_manager.gd", "scripts/world/building_construction_schedule.gd", "scripts/tests/campus_building_construction_smoke.gd"],
            {"building-construction-integration-smoke"},
        ),
        (
            ["scripts/world/company_campus.gd"],
            {"company-campus-smoke", "building-construction-integration-smoke"},
        ),
        (
            ["scripts/digitalworld_game.gd"],
            set(ALL_TEST_JOBS),
        ),
        (
            ["scripts/tests/construction_skeleton_engine_smoke.gd"],
            {"construction-skeleton-engine-smoke"},
        ),

        (
            [
                "scenes/gates/standard_gate.tscn",
                "scenes/gates/premium_gate.tscn",
                "scenes/gates/luxury_gate.tscn",
                "scenes/gates/elite_gate.tscn",
            ],
            {"owned-plot-gates-smoke", "project-dashboard-smoke", "company-campus-smoke"},
        ),
        (
            [
                "scenes/gates/wooden_plot_gate.tscn",
                "scripts/world/wooden_plot_gate_operation_controller.gd",
            ],
            {"owned-plot-gates-smoke", "project-dashboard-smoke", "company-campus-smoke"},
        ),
        (
            ["scenes/gates/elite_gate.tscn", "scripts/world/elite_gate_operation_controller.gd"],
            {"owned-plot-gates-smoke", "project-dashboard-smoke", "company-campus-smoke"},
        ),
        (
            [
                "scripts/tests/luxury_gate_factory_smoke.gd",
                "scripts/tests/premium_gate_factory_smoke.gd",
            ],
            {"owned-plot-gates-smoke"},
        ),
        (
            ["scripts/tests/construction_worksite_smoke.gd"],
            {"construction-worksite-layout-smoke"},
        ),
        (
            ["scenes/construction_worksite.tscn", "scripts/construction_worksite.gd"],
            {"construction-worksite-layout-smoke"},
        ),
        (
            ["scripts/tests/building_worksite_smoke.gd"],
            {"building-worksite-square-only-smoke"},
        ),
        (
            ["scenes/building_worksite.tscn"],
            {"building-worksite-square-only-smoke", "project-dashboard-smoke"},
        ),
        (
            ["README.md"],
            set(),
        ),
        (
            ["scripts/new_unmapped_system.gd"],
            set(ALL_TEST_JOBS),
        ),
        (
            [".github/workflows/godot-checks.yml"],
            set(ALL_TEST_JOBS),
        ),
    ]
    for paths, expected in cases:
        actual = select_tests(paths)
        if actual != expected:
            raise AssertionError(
                f"selector self-test failed for {paths}: "
                f"expected {sorted(expected)}, got {sorted(actual)}"
            )
    validate_workflow_test_job_ids()
    print(f"SMOKE TEST SELECTOR SELF-TEST: PASS ({len(cases)} cases)")


def main() -> int:
    if "--self-test" in sys.argv:
        run_self_tests()
        return 0

    changed_paths, force_full, reason = get_changed_paths()
    selected = select_tests(changed_paths, force_full=force_full)
    full_suite_selected = selected == set(ALL_TEST_JOBS)
    runtime_changed = force_full or full_suite_selected or any(
        is_runtime_change(normalize_path(path)) for path in changed_paths
    )
    run_main_scene = force_full or full_suite_selected or any(
        normalize_path(path) in MAIN_SCENE_PATHS for path in changed_paths
    )

    print(f"CHANGE DETECTION: {reason}")
    if changed_paths:
        for path in changed_paths:
            print(f"  changed: {path}")
    if force_full or selected == set(ALL_TEST_JOBS):
        print("TEST PLAN: full smoke-test suite (manual, project-wide, or safe fallback)")
    elif selected:
        print(f"TEST PLAN: {len(selected)} change-selected smoke-test job(s)")
    else:
        print("TEST PLAN: no smoke tests required for this documentation/non-runtime change")

    print("SELECTED TEST JOBS:")
    for job in ALL_TEST_JOBS:
        if job in selected:
            print(f"  RUN     {job}")
        else:
            print(f"  SKIP    {job}")

    emit_github_outputs(selected, runtime_changed, run_main_scene)
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as error:  # make selector errors visible and fail closed in Actions
        print(f"::error::Smoke test selection failed: {error}", file=sys.stderr)
        raise