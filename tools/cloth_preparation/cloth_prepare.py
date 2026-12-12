#!/usr/bin/env python3
"""Inspect Tencent GLB clothing and compare it with a target character.

This first version is read-only. It does not edit, fit, skin, or export assets.
It deliberately reports those later steps as not yet performed.
"""
from __future__ import annotations

import argparse
import json
import struct
import sys
from pathlib import Path
from typing import Any

GLB_MAGIC = b"glTF"
GLB_VERSION = 2
JSON_CHUNK = 0x4E4F534A
BIN_CHUNK = 0x004E4942
DRACO_EXTENSION = "KHR_draco_mesh_compression"
WEBP_EXTENSION = "EXT_texture_webp"


class GLBInspectionError(Exception):
    """Raised when a GLB file is malformed or cannot be inspected."""


def _load_glb(path_value: str | Path) -> tuple[dict[str, Any], int, int]:
    path = Path(path_value)
    if not path.is_file():
        raise GLBInspectionError(f"File not found: {path}")

    try:
        data = path.read_bytes()
    except OSError as exc:
        raise GLBInspectionError(f"Cannot read {path}: {exc}") from exc

    if len(data) < 20:
        raise GLBInspectionError(f"File is too small to be a valid GLB: {path}")
    magic, version, declared_length = struct.unpack_from("<4sII", data, 0)
    if magic != GLB_MAGIC:
        raise GLBInspectionError(f"Not a GLB file (missing glTF header): {path}")
    if version != GLB_VERSION:
        raise GLBInspectionError(
            f"Unsupported GLB version {version}; this tool expects version 2."
        )
    if declared_length != len(data):
        raise GLBInspectionError(
            f"GLB length mismatch: header says {declared_length} bytes, "
            f"file contains {len(data)} bytes."
        )

    offset = 12
    chunk_index = 0
    document: dict[str, Any] | None = None
    binary_length = 0
    while offset < len(data):
        if len(data) - offset < 8:
            raise GLBInspectionError("GLB ends in the middle of a chunk header.")
        chunk_length, chunk_type = struct.unpack_from("<II", data, offset)
        offset += 8
        chunk_end = offset + chunk_length
        if chunk_length == 0 or chunk_length % 4 != 0 or chunk_end > len(data):
            raise GLBInspectionError("GLB contains an invalid or truncated chunk.")

        chunk_data = data[offset:chunk_end]
        if chunk_index == 0 and chunk_type != JSON_CHUNK:
            raise GLBInspectionError("The first GLB chunk must contain glTF JSON.")
        if chunk_type == JSON_CHUNK:
            if document is not None:
                raise GLBInspectionError("GLB contains more than one JSON chunk.")
            try:
                parsed = json.loads(chunk_data.decode("utf-8").rstrip("\x00 \t\r\n"))
            except (UnicodeDecodeError, json.JSONDecodeError) as exc:
                raise GLBInspectionError(f"GLB JSON is invalid: {exc}") from exc
            if not isinstance(parsed, dict):
                raise GLBInspectionError("The GLB JSON root must be an object.")
            document = parsed
        elif chunk_type == BIN_CHUNK:
            if binary_length:
                raise GLBInspectionError("GLB contains more than one binary chunk.")
            binary_length = chunk_length

        offset = chunk_end
        chunk_index += 1

    if document is None:
        raise GLBInspectionError("GLB JSON chunk was not found.")
    if document.get("asset", {}).get("version") != "2.0":
        raise GLBInspectionError("The glTF document does not declare asset version 2.0.")

    buffers = document.get("buffers", [])
    for index, buffer in enumerate(buffers):
        if not isinstance(buffer, dict):
            raise GLBInspectionError(f"Buffer {index} is not a valid object.")
        if "uri" not in buffer:
            if index != 0 or binary_length == 0:
                raise GLBInspectionError(
                    "A GLB buffer has no URI but its binary chunk is missing."
                )
            declared_buffer_length = int(buffer.get("byteLength", 0))
            if declared_buffer_length > binary_length or binary_length - declared_buffer_length > 3:
                raise GLBInspectionError(
                    "The GLB binary chunk length does not match its buffer declaration."
                )

    return document, len(data), binary_length


def _as_list(document: dict[str, Any], key: str) -> list[Any]:
    value = document.get(key, [])
    if not isinstance(value, list):
        raise GLBInspectionError(f"glTF field '{key}' must be an array.")
    return value


def _node_name(nodes: list[Any], index: int) -> str:
    if index < 0 or index >= len(nodes):
        return f"Invalid node {index}"
    value = nodes[index]
    return str(value.get("name") or f"Node {index}")


def _accessor_count(accessors: list[Any], index: Any) -> int:
    if not isinstance(index, int) or index < 0 or index >= len(accessors):
        return 0
    value = accessors[index]
    if not isinstance(value, dict):
        return 0
    return int(value.get("count", 0))


def _skeletons(document: dict[str, Any], nodes: list[Any]) -> list[dict[str, Any]]:
    result: list[dict[str, Any]] = []
    for skin_index, skin in enumerate(_as_list(document, "skins")):
        if not isinstance(skin, dict):
            continue
        joints = skin.get("joints", [])
        if not isinstance(joints, list):
            joints = []
        joint_names = [
            _node_name(nodes, joint)
            for joint in joints
            if isinstance(joint, int)
        ]
        result.append({
            "skin_index": skin_index,
            "name": str(skin.get("name") or f"Skin {skin_index + 1}"),
            "bone_count": len(joints),
            "joint_names": joint_names,
            "skeleton_root": (
                _node_name(nodes, skin["skeleton"])
                if isinstance(skin.get("skeleton"), int)
                else None
            ),
        })
    return result


def _model_summary(path: Path, document: dict[str, Any], size: int,
                   binary_length: int) -> dict[str, Any]:
    nodes = _as_list(document, "nodes")
    meshes = _as_list(document, "meshes")
    accessors = _as_list(document, "accessors")
    skins = _skeletons(document, nodes)

    mesh_nodes: list[dict[str, Any]] = []
    total_primitives = 0
    total_vertices = 0
    total_triangles = 0
    has_any_weights = False
    every_primitive_weighted = True
    every_mesh_node_bound = True
    garment_skin_indices: set[int] = set()

    for node_index, node in enumerate(nodes):
        if not isinstance(node, dict) or "mesh" not in node:
            continue
        mesh_index = node.get("mesh")
        if not isinstance(mesh_index, int) or mesh_index < 0 or mesh_index >= len(meshes):
            raise GLBInspectionError(f"Node {node_index} refers to a missing mesh.")
        mesh = meshes[mesh_index]
        primitives = mesh.get("primitives", []) if isinstance(mesh, dict) else []
        if not isinstance(primitives, list):
            raise GLBInspectionError(f"Mesh {mesh_index} has an invalid primitive list.")

        node_has_skin = isinstance(node.get("skin"), int)
        skin_index = node.get("skin") if node_has_skin else None
        if node_has_skin:
            if skin_index < 0 or skin_index >= len(skins):
                raise GLBInspectionError(f"Node {node_index} refers to a missing skin.")
            garment_skin_indices.add(skin_index)
        else:
            every_mesh_node_bound = False

        primitive_reports: list[dict[str, Any]] = []
        node_all_weighted = True
        for primitive_index, primitive in enumerate(primitives):
            if not isinstance(primitive, dict):
                continue
            attributes = primitive.get("attributes", {})
            if not isinstance(attributes, dict):
                attributes = {}
            joint_sets = {key.rsplit("_", 1)[-1] for key in attributes if key.startswith("JOINTS_")}
            weight_sets = {key.rsplit("_", 1)[-1] for key in attributes if key.startswith("WEIGHTS_")}
            has_joint_weights = bool(joint_sets) and joint_sets == weight_sets
            has_any_weights = has_any_weights or bool(joint_sets or weight_sets)
            if not has_joint_weights:
                node_all_weighted = False
                every_primitive_weighted = False

            vertex_count = _accessor_count(accessors, attributes.get("POSITION"))
            index_count = _accessor_count(accessors, primitive.get("indices"))
            effective_count = index_count or vertex_count
            mode = int(primitive.get("mode", 4))
            if mode == 4:
                triangle_count = effective_count // 3
            elif mode in (5, 6):
                triangle_count = max(0, effective_count - 2)
            else:
                triangle_count = 0

            total_primitives += 1
            total_vertices += vertex_count
            total_triangles += triangle_count
            primitive_reports.append({
                "primitive_index": primitive_index,
                "vertices": vertex_count,
                "indices": index_count,
                "triangles_estimated": triangle_count,
                "has_position_data": vertex_count > 0,
                "has_joint_weights": has_joint_weights,
                "joint_attribute_sets": sorted(joint_sets),
                "weight_attribute_sets": sorted(weight_sets),
                "material_index": primitive.get("material"),
            })

        if not node_all_weighted:
            every_primitive_weighted = False
        mesh_nodes.append({
            "node_index": node_index,
            "node_name": str(node.get("name") or f"Node {node_index}"),
            "mesh_index": mesh_index,
            "mesh_name": str(mesh.get("name") or f"Mesh {mesh_index + 1}"),
            "skin_index": skin_index,
            "has_skin_binding": node_has_skin,
            "all_primitives_have_weights": node_all_weighted,
            "primitives": primitive_reports,
        })

    attached_bone_names: set[str] = set()
    for skin_index in garment_skin_indices:
        attached_bone_names.update(skins[skin_index]["joint_names"])

    material_count = len(_as_list(document, "materials"))
    image_items = _as_list(document, "images")
    texture_items = _as_list(document, "textures")
    extensions_used = sorted(set(document.get("extensionsUsed", [])))
    extensions_required = sorted(set(document.get("extensionsRequired", [])))
    external_resources = [
        str(item.get("uri"))
        for item in image_items
        if isinstance(item, dict) and item.get("uri")
    ]
    external_resources.extend(
        str(item.get("uri"))
        for item in _as_list(document, "buffers")
        if isinstance(item, dict) and item.get("uri")
    )

    return {
        "file_name": path.name,
        "file_size_bytes": size,
        "glb_version": 2,
        "binary_chunk_bytes": binary_length,
        "mesh_count": len(meshes),
        "mesh_node_count": len(mesh_nodes),
        "primitive_count": total_primitives,
        "vertex_count_from_accessors": total_vertices,
        "estimated_triangle_count": total_triangles,
        "material_count": material_count,
        "texture_count": len(texture_items),
        "image_count": len(image_items),
        "image_mime_types": sorted({
            str(item.get("mimeType", "unspecified"))
            for item in image_items if isinstance(item, dict)
        }),
        "skeleton_count": len(skins),
        "skeletons": skins,
        "mesh_nodes": mesh_nodes,
        "has_any_joint_or_weight_attributes": has_any_weights,
        "all_mesh_nodes_bound_to_skeleton": bool(mesh_nodes) and every_mesh_node_bound,
        "all_primitives_have_joint_weights": bool(mesh_nodes) and every_primitive_weighted,
        "attached_bone_names": sorted(attached_bone_names),
        "extensions_used": extensions_used,
        "extensions_required": extensions_required,
        "needs_draco_or_webp_conversion": (
            DRACO_EXTENSION in extensions_used
            or DRACO_EXTENSION in extensions_required
            or WEBP_EXTENSION in extensions_used
            or WEBP_EXTENSION in extensions_required
            or any(mime == "image/webp" for mime in {
                str(item.get("mimeType", "")) for item in image_items if isinstance(item, dict)
            })
        ),
        "external_resources": external_resources,
    }


def inspect_pair(garment_path: str | Path,
                 character_path: str | Path) -> dict[str, Any]:
    garment_file = Path(garment_path)
    character_file = Path(character_path)
    garment_doc, garment_size, garment_bin = _load_glb(garment_file)
    character_doc, character_size, character_bin = _load_glb(character_file)

    garment = _model_summary(garment_file, garment_doc, garment_size, garment_bin)
    character = _model_summary(character_file, character_doc, character_size, character_bin)

    character_bones = {
        name
        for skin in character["skeletons"]
        for name in skin["joint_names"]
    }
    garment_bones = set(garment["attached_bone_names"])
    missing_bones = sorted(garment_bones - character_bones)

    if character["skeleton_count"] == 0:
        state = "character_not_rigged"
        explanation = "The selected character file does not contain a skeleton."
        next_steps = [
            "Use the rigged character model that Human Factory is meant to animate.",
        ]
    elif garment["mesh_node_count"] == 0 or garment["primitive_count"] == 0:
        state = "garment_has_no_mesh"
        explanation = "The garment file does not contain a usable mesh."
        next_steps = ["Choose a Tencent clothing file that contains a 3D mesh."]
    elif not garment["has_any_joint_or_weight_attributes"]:
        state = "needs_weight_transfer"
        explanation = (
            "The garment has a 3D mesh, but it has no bone movement weights. "
            "It cannot follow the character's animation yet."
        )
        next_steps = [
            "Fit the garment to the character's neutral standing pose.",
            "Transfer movement weights from the matching body area to the garment.",
            "Attach the garment to the character's skeleton and test its animations.",
        ]
    elif not garment["all_primitives_have_joint_weights"]:
        state = "incomplete_vertex_weights"
        explanation = "Some garment mesh parts are missing bone movement weights."
        next_steps = [
            "Complete the missing movement weights for every garment mesh part.",
            "Attach the garment to the character's skeleton and test its animations.",
        ]
    elif not garment["all_mesh_nodes_bound_to_skeleton"]:
        state = "needs_skeleton_binding"
        explanation = "The garment has movement weights, but is not attached to a skeleton."
        next_steps = [
            "Attach the garment mesh to the selected character's skeleton.",
            "Check the bone names and rest-pose setup, then test animations.",
        ]
    elif missing_bones:
        state = "bone_names_do_not_match"
        explanation = "The garment uses bone names that the selected character does not have."
        next_steps = [
            "Map the garment's bone names to the matching character bones.",
            "Verify the bind pose, then test the garment in motion.",
        ]
    else:
        state = "skinned_candidate_needs_animation_test"
        explanation = (
            "The garment has movement weights and matching bone names. "
            "It still needs a fit check and animation test before use."
        )
        next_steps = [
            "Check the garment's fit in the character's neutral standing pose.",
            "Test shoulder, arm, elbow and torso movement for stretching or body showing through.",
            "Only then export it for Human Factory.",
        ]

    return {
        "pipeline_version": "0.1.0",
        "read_only": True,
        "ready_for_human_factory": False,
        "garment": garment,
        "character": character,
        "comparison": {
            "character_bone_count": len(character_bones),
            "garment_attached_bone_count": len(garment_bones),
            "garment_bone_names_missing_from_character": missing_bones,
        },
        "result": {
            "state": state,
            "explanation": explanation,
            "next_steps": next_steps,
            "fitting_performed": False,
            "weight_transfer_performed": False,
            "skeleton_binding_performed": False,
            "animation_test_performed": False,
            "export_performed": False,
        },
    }


def _format_size(size: int) -> str:
    return f"{size / (1024 * 1024):.2f} MB"


def print_report(report: dict[str, Any]) -> None:
    garment = report["garment"]
    character = report["character"]
    result = report["result"]

    print("\nCLOTH PREPARATION — INSPECTION REPORT")
    print("=" * 42)
    print(f"Garment:  {garment['file_name']} ({_format_size(garment['file_size_bytes'])})")
    print(f"Character: {character['file_name']} ({_format_size(character['file_size_bytes'])})")
    print("")
    print("GARMENT CHECK")
    print(f"  Meshes: {garment['mesh_count']} | Mesh parts: {garment['mesh_node_count']}")
    print(f"  Vertices: {garment['vertex_count_from_accessors']:,}")
    print(f"  Estimated triangles: {garment['estimated_triangle_count']:,}")
    print(f"  Materials: {garment['material_count']} | Textures: {character['texture_count']}")
    print(f"  Skeletons: {garment['skeleton_count']}")
    print(f"  Has movement weights: {'Yes' if garment['has_any_joint_or_weight_attributes'] else 'No'}")
    print("")
    print("CHARACTER CHECK")
    print(f"  Skeletons: {character['skeleton_count']}")
    print(f"  Available bones: {report['comparison']['character_bone_count']}")
    print("")
    print(f"RESULT: {result['state'].replace('_', ' ').upper()}")
    print(result["explanation"])
    print("")
    print("NEXT STEPS")
    for number, step in enumerate(result["next_steps"], start=1):
        print(f"  {number}. {step}")
    if garment["needs_draco_or_webp_conversion"] or character["needs_draco_or_webp_conversion"]:
        print("")
        print("NOTE: Draco or WebP data was found. Run the project's GLB compatibility")
        print("conversion before attempting to import the final file into Godot.")
    if garment["external_resources"] or character["external_resources"]:
        print("")
        print("NOTE: At least one image or buffer is stored outside its GLB file.")
    print("")
    print("No source file was changed. Fitting, weight transfer and export are not")
    print("part of this first inspection version.")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Inspect a Tencent clothing GLB against a Digital World character."
    )
    subparsers = parser.add_subparsers(dest="command", required=True)
    inspect_parser = subparsers.add_parser(
        "inspect", help="Read the garment and character files and create a report."
    )
    inspect_parser.add_argument("--garment", required=True, help="Path to the Tencent clothing .glb file.")
    inspect_parser.add_argument("--character", required=True, help="Path to the target character .glb file.")
    inspect_parser.add_argument("--report", help="Optional path for a saved JSON report.")

    args = parser.parse_args(argv)
    try:
        report = inspect_pair(args.garment, args.character)
        print_report(report)
        if args.report:
            output_path = Path(args.report)
            source_paths = {
                Path(args.garment).resolve(),
                Path(args.character).resolve(),
            }
            if output_path.resolve() in source_paths:
                raise GLBInspectionError("The report path must not overwrite either source GLB.")
            output_path.parent.mkdir(parents=True, exist_ok=True)
            output_path.write_text(
                json.dumps(report, indent=2, ensure_ascii=False) + "\n",
                encoding="utf-8",
            )
            print(f"JSON report saved to: {output_path}")
        return 0
    except (GLBInspectionError, OSError, ValueError) as exc:
        print(f"CLOTH PREPARATION ERROR: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
