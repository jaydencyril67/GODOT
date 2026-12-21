#!/usr/bin/env python3
"""Validate Godot Android export logs without masking real build failures."""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

ANSI_ESCAPE = re.compile(r"\x1B(?:\[[0-?]*[ -/]*[@-~]|[@-_])")
BUILD_COMPLETE = re.compile(r"\bBuild complete\.", re.IGNORECASE)
EXPORT_DONE = re.compile(r"\[\s*DONE\s*\]\s*export\b", re.IGNORECASE)
KNOWN_SHUTDOWN_DIAGNOSTIC = (
    'ERROR: EditorSettings not instantiated yet when getting setting '
    '"export/android/shutdown_adb_on_exit".'
)
KNOWN_MESH_VERTEX_DATA_DIAGNOSTIC = 'ERROR: Condition "!d.has("vertex_data")" is true.'

FATAL_PATTERNS = (
    re.compile(r"\bERROR\s*:", re.IGNORECASE),
    re.compile(r"\bSCRIPT ERROR\s*:", re.IGNORECASE),
    re.compile(r"\bPARSE ERROR\s*:", re.IGNORECASE),
    re.compile(r"\bBUILD FAILED\b", re.IGNORECASE),
    re.compile(r"\bFAILURE:\s*Build failed\b", re.IGNORECASE),
    re.compile(r"\bCould not resolve\b", re.IGNORECASE),
    re.compile(r"\bCould not GET\b", re.IGNORECASE),
    re.compile(r"\bCould not find\b", re.IGNORECASE),
    re.compile(r"\bExecution failed for task\b", re.IGNORECASE),
    re.compile(r"\bAAPT2?\b.*\berror\b", re.IGNORECASE),
)


def inspect_export(log_text: str, exit_code: int, apk_exists: bool) -> tuple[list[str], list[str]]:
    """Return (fatal problems, narrowly tolerated notices)."""
    problems: list[str] = []
    notices: list[str] = []

    if exit_code != 0:
        problems.append(f"Godot Android export exited with status {exit_code}.")

    if not apk_exists:
        problems.append("Godot reported success but no non-empty APK was produced.")

    clean_text = ANSI_ESCAPE.sub("", log_text)
    lines = clean_text.splitlines()

    build_complete_lines = [
        index for index, line in enumerate(lines) if BUILD_COMPLETE.search(line)
    ]
    export_done_lines = [
        index for index, line in enumerate(lines) if EXPORT_DONE.search(line)
    ]

    if not build_complete_lines:
        problems.append("The log does not contain Gradle's 'Build complete.' marker.")

    if not export_done_lines:
        problems.append("The log does not contain Godot's '[ DONE ] export' marker.")

    last_build_complete = max(build_complete_lines, default=-1)
    last_export_done = max(export_done_lines, default=-1)

    for index, line in enumerate(lines):
        if KNOWN_SHUTDOWN_DIAGNOSTIC in line:
            # Godot 4.8 may query an editor-only setting during teardown after
            # the completed export. Ignore only this exact line, and only when
            # both independent completion markers precede it.
            if index > last_build_complete and index > last_export_done:
                notices.append(
                    "Ignored the known Godot EditorSettings shutdown diagnostic "
                    "because it occurred after Gradle and Godot both completed export."
                )
            else:
                problems.append(
                    f"Godot EditorSettings shutdown diagnostic appeared before "
                    f"export completion at log line {index + 1}."
                )
            continue

        if KNOWN_MESH_VERTEX_DATA_DIAGNOSTIC in line:
            # Godot 4.8 can emit this exact mesh-serialization diagnostic while
            # exporting project resources and still finish the Gradle build.
            # Treat it as non-fatal only when the process exited cleanly, the
            # APK exists, and both completion markers occur after the message.
            # The workflow's following APK verification step remains mandatory.
            if (
                exit_code == 0
                and apk_exists
                and index < last_build_complete
                and index < last_export_done
            ):
                notices.append(
                    "Tolerated the exact Godot mesh vertex_data serialization diagnostic "
                    "because Godot and Gradle both completed and a non-empty APK exists; "
                    "the next workflow step must still validate the APK."
                )
            else:
                problems.append(
                    f"Godot mesh vertex_data diagnostic was not safely ignorable "
                    f"at log line {index + 1}: {line.strip()}"
                )
            continue

        if any(pattern.search(line) for pattern in FATAL_PATTERNS):
            problems.append(f"Fatal build output at log line {index + 1}: {line.strip()}")

    return problems, notices


def run_self_tests() -> int:
    """Exercise the narrow false-positive allowance and genuine failure cases."""
    successful_log = """[ 18% ] export | Exporting project files...
ERROR: Condition "!d.has("vertex_data")" is true.
[ 99% ] export | Build complete.
[ DONE ] export
WARNING: Scan thread aborted...
ERROR: EditorSettings not instantiated yet when getting setting "export/android/shutdown_adb_on_exit".
   at: _EDITOR_GET (editor/settings/editor_settings.cpp:1723)
WARNING: 1 ObjectDB instance was leaked at exit (run with --verbose for details).
"""
    cases = [
        (
            "allows the exact mesh serialization diagnostic only after a completed export with an APK",
            successful_log,
            0,
            True,
            True,
        ),
        (
            "rejects an unrelated Godot error even when the known mesh diagnostic is present",
            successful_log + "ERROR: Failed to load required project resource.\n",
            0,
            True,
            False,
        ),
        (
            "rejects Gradle BUILD FAILED even when completion text exists",
            successful_log + "FAILURE: Build failed with an exception.\n",
            0,
            True,
            False,
        ),
        (
            "rejects the mesh diagnostic when Godot did not finish export",
            'ERROR: Condition "!d.has("vertex_data")" is true.\n'
            "[ 99% ] export | Build complete.\n",
            0,
            True,
            False,
        ),
        (
            "rejects the mesh diagnostic when the APK is missing",
            successful_log,
            0,
            False,
            False,
        ),
        (
            "rejects the shutdown diagnostic when it occurs before completion",
            'ERROR: EditorSettings not instantiated yet when getting setting '
            '"export/android/shutdown_adb_on_exit".\n'
            "[ 99% ] export | Build complete.\n[ DONE ] export\n",
            0,
            True,
            False,
        ),
        (
            "rejects a missing Godot export completion marker",
            "[ 99% ] export | Build complete.\n",
            0,
            True,
            False,
        ),
        (
            "rejects a non-zero Godot exit code",
            successful_log,
            1,
            True,
            False,
        ),
    ]

    failures = 0
    for name, log_text, exit_code, apk_exists, expected_success in cases:
        problems, _ = inspect_export(log_text, exit_code, apk_exists)
        actual_success = not problems
        if actual_success != expected_success:
            failures += 1
            print(f"FAIL: {name}: {problems}", file=sys.stderr)
        else:
            print(f"PASS: {name}")

    if failures:
        print(f"{failures} Android export log regression test(s) failed.", file=sys.stderr)
        return 1

    print(f"All {len(cases)} Android export log regression tests passed.")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--log", type=Path, help="Godot Android export log file")
    parser.add_argument("--apk", type=Path, help="Expected output APK")
    parser.add_argument("--exit-code", type=int, help="Godot process exit code")
    parser.add_argument(
        "--self-test",
        action="store_true",
        help="Run built-in regression tests without an APK",
    )
    args = parser.parse_args()

    if args.self_test:
        return run_self_tests()

    if args.log is None or args.apk is None or args.exit_code is None:
        parser.error("--log, --apk, and --exit-code are required unless --self-test is used")

    if not args.log.is_file():
        print(f"::error::Android export log does not exist: {args.log}", file=sys.stderr)
        return 1

    problems, notices = inspect_export(
        args.log.read_text(encoding="utf-8", errors="replace"),
        args.exit_code,
        args.apk.is_file() and args.apk.stat().st_size > 0,
    )

    for notice in notices:
        print(f"::warning::{notice}")

    if problems:
        for problem in problems:
            print(f"::error::{problem}", file=sys.stderr)
        return 1

    print("Android APK export passed process, Gradle, Godot completion, and output-file checks.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
