#!/usr/bin/env python3
"""Conservative preflight for the DigitalWorld HQ Godot 4.8 Android build profile.

This is deliberately not a replacement for Godot's internal class/resource scanner.
It permits only a reviewed list of SCons feature switches and fails closed if
tracked project resources begin referencing any excluded feature.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROFILE_PATH = ROOT / "build_profiles/digitalworld_android_arm64.gdbuild"
PROJECT_PATH = ROOT / "project.godot"

EXPECTED_OPTIONS = {
    "disable_navigation_2d": True,
    "disable_navigation_3d": True,
    "disable_physics_2d": True,
    "module_godot_physics_2d_enabled": False,
    "disable_xr": True,
    "module_openxr_enabled": False,
    "module_jolt_physics_enabled": False,
    "rendering_device": False,
    "forward_plus_renderer": False,
    "forward_mobile_renderer": False,
    "vulkan": False,
    "d3d12": False,
    "metal": False,
}

EXCLUDED_CLASSES = {
    # Navigation (2D and 3D).
    "NavigationAgent2D", "NavigationLink2D",
    "NavigationMeshSourceGeometryData2D", "NavigationObstacle2D",
    "NavigationPolygon", "NavigationRegion2D",
    "NavigationAgent3D", "NavigationLink3D",
    "NavigationMeshSourceGeometryData3D", "NavigationObstacle3D",
    "NavigationRegion3D",
    # 2D physics server and built-in 2D physics nodes.
    "CollisionObject2D", "CollisionPolygon2D", "CollisionShape2D",
    "Joint2D", "PhysicsServer2D", "PhysicsServer2DManager",
    "ShapeCast2D", "RayCast2D", "TouchScreenButton",
    "Area2D", "AnimatableBody2D", "CharacterBody2D",
    "RigidBody2D", "StaticBody2D",
    # XR classes.
    "XRBodyModifier3D", "XRBodyTracker", "XRControllerTracker",
    "XRFaceModifier3D", "XRFaceTracker", "XRHandModifier3D",
    "XRHandTracker", "XRInterface", "XRInterfaceExtension",
    "XRNode3D", "XROrigin3D", "XRPose", "XRPositionalTracker",
    "XRServer", "XRTracker", "XRVRS",
    # Renderer/physics backends intentionally not built.
    "RenderingDevice", "JoltPhysicsServer3D", "JoltPhysicsServer2D",
}

DYNAMIC_USE_PATTERNS = [
    re.compile(r"\bGDScript\s*\.\s*new\s*\("),
    re.compile(r"\bExpression\s*\.\s*(?:new|parse)\s*\("),
    re.compile(r"\bset_source_code\s*\("),
    re.compile(r"\bsource_code\s*="),
    re.compile(r"\bClassDB\s*\.\s*instantiate\s*\("),
    re.compile(r"\b(?:ProjectSettings|Engine)\s*\.\s*get_singleton\s*\("),
    re.compile(r"\b(?:load_resource_pack|PCKPacker)\b"),
]

TEXT_EXTENSIONS = {".gd", ".tscn", ".tres", ".cfg", ".godot"}
DYNAMIC_RESOURCE_EXTENSIONS = {
    ".gdextension", ".gdnlib", ".gdns", ".cs", ".csproj", ".pck"
}


def fail(message: str) -> None:
    print(f"PROFILE_PREFLIGHT: FAIL: {message}", file=sys.stderr)
    raise SystemExit(1)


def main() -> None:
    if not PROFILE_PATH.is_file() or not PROJECT_PATH.is_file():
        fail("The build profile or project.godot is missing.")

    try:
        profile = json.loads(PROFILE_PATH.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        fail(f"The build profile is not valid JSON: {exc}")

    if profile.get("type") != "build_profile":
        fail("The profile type must be 'build_profile'.")
    if profile.get("disabled_classes") != []:
        fail("The initial experiment must not disable individual engine classes.")
    if profile.get("disabled_build_options") != EXPECTED_OPTIONS:
        fail("The disabled build options differ from the reviewed allow-list.")

    project_text = PROJECT_PATH.read_text(encoding="utf-8")
    required_renderer_settings = (
        'renderer/rendering_method="gl_compatibility"',
        'renderer/rendering_method.mobile="gl_compatibility"',
    )
    for setting in required_renderer_settings:
        if setting not in project_text:
            fail(f"Expected GL Compatibility renderer setting is missing: {setting}")

    candidates: list[Path] = [PROJECT_PATH]
    for folder in ("scripts", "scenes", "addons"):
        base = ROOT / folder
        if base.exists():
            candidates.extend(
                p for p in base.rglob("*")
                if p.is_file() and p.suffix.lower() in TEXT_EXTENSIONS
            )

    excluded_pattern = re.compile(
        r"\b(?:" + "|".join(re.escape(name) for name in sorted(EXCLUDED_CLASSES)) + r")\b"
    )
    found_uses: list[str] = []
    dynamic_uses: list[str] = []

    for path in candidates:
        try:
            content = path.read_text(encoding="utf-8")
        except (UnicodeDecodeError, OSError):
            continue
        for match in excluded_pattern.finditer(content):
            line = content.count("\n", 0, match.start()) + 1
            found_uses.append(f"{path.relative_to(ROOT)}:{line}: {match.group(0)}")
        for pattern in DYNAMIC_USE_PATTERNS:
            match = pattern.search(content)
            if match:
                line = content.count("\n", 0, match.start()) + 1
                dynamic_uses.append(f"{path.relative_to(ROOT)}:{line}: {match.group(0)}")
        if re.search(r"(?m)^\s*script/source\s*=", content):
            line = content[:re.search(r"(?m)^\s*script/source\s*=", content).start()].count("\n") + 1
            dynamic_uses.append(f"{path.relative_to(ROOT)}:{line}: embedded built-in script")

    if found_uses:
        fail("A feature selected for exclusion is referenced:\n  " + "\n  ".join(found_uses[:30]))
    if dynamic_uses:
        fail(
            "Potential dynamic/built-in script use needs manual review before excluding features:\n  "
            + "\n  ".join(dynamic_uses[:30])
        )

    unsupported_files = []
    for path in ROOT.rglob("*"):
        if not path.is_file():
            continue
        if any(part in {".git", ".godot", "godot-source"} for part in path.parts):
            continue
        if path.suffix.lower() in DYNAMIC_RESOURCE_EXTENSIONS:
            unsupported_files.append(str(path.relative_to(ROOT)))
    if unsupported_files:
        fail(
            "The project contains external extensions, C# or PCK files that this conservative "
            "profile audit does not understand:\n  " + "\n  ".join(unsupported_files[:30])
        )

    print("PROFILE_PREFLIGHT: PASS")
    print(f"Checked {len(candidates)} project/config/resource files.")
    print("Individual engine classes excluded: 0 (deliberately conservative).")
    print("Reviewed exclusions: navigation 2D/3D, XR/OpenXR, 2D physics, Jolt, RenderingDevice-based renderers.")
    print("Kept: 2D UI, 3D, OpenGL Compatibility, Godot 3D physics, GLTF, fonts/text and networking.")


if __name__ == "__main__":
    main()
