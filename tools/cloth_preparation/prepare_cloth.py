#!/usr/bin/env python3
"""Fit a Tencent clothing mesh to a Digital World character and transfer skin weights.

The source garment and source character are read-only. The output is a separate
GLB containing the target character and the prepared garment on the same skin.
"""
from __future__ import annotations

import argparse
import copy
import json
import math
import struct
import sys
from pathlib import Path
from typing import Any

from geometry_inspector import (
    GeometryReadError,
    _accessor_values,
    _all_mesh_positions,
    _bounds,
    _build_kd_tree,
    _nearest_distance_squared,
    _read_glb,
    _transform_point,
    _world_matrices,
)


class PreparationError(ValueError):
    pass


def _find_node_for_mesh(document: dict[str, Any], require_skin: bool) -> tuple[int, dict[str, Any]]:
    nodes = document.get("nodes", [])
    found = []
    for index, node in enumerate(nodes):
        if "mesh" in node and (not require_skin or isinstance(node.get("skin"), int)):
            found.append((index, node))
    if len(found) != 1:
        expected = "one skinned mesh node" if require_skin else "one garment mesh node"
        raise PreparationError(
            f"Expected {expected}, but found {len(found)}. "
            "This first fitter supports the current single-mesh character and garment assets."
        )
    return found[0]


def _accessor_data(
    document: dict[str, Any], binary: bytes | bytearray, accessor_index: int
) -> list[tuple[float, ...]]:
    try:
        return _accessor_values(document, bytes(binary), accessor_index)
    except (GeometryReadError, IndexError, KeyError, TypeError) as exc:
        raise PreparationError(f"Could not read mesh data: {exc}") from exc


def _normalise(values: list[float]) -> list[float]:
    length = math.sqrt(sum(value * value for value in values))
    if length <= 1e-12:
        return [0.0, 1.0, 0.0]
    return [value / length for value in values]


def _fit_transform(
    garment_document: dict[str, Any],
    garment_binary: bytes,
    garment_node_index: int,
    character_document: dict[str, Any],
    character_binary: bytes,
    character_node_index: int,
) -> dict[str, Any]:
    character_nodes = character_document.get("nodes", [])
    skins = character_document.get("skins", [])
    if not skins:
        raise PreparationError("The target character does not contain a skeleton.")

    character_node = character_nodes[character_node_index]
    skin_index = character_node.get("skin")
    if not isinstance(skin_index, int) or skin_index < 0 or skin_index >= len(skins):
        raise PreparationError("The target character mesh is not connected to a valid skeleton.")

    skin = skins[skin_index]
    joint_nodes = skin.get("joints", [])
    character_matrices = _world_matrices(character_nodes)
    names: dict[str, tuple[int, tuple[float, float, float]]] = {}
    for joint_index, node_index in enumerate(joint_nodes):
        if not isinstance(node_index, int) or node_index < 0 or node_index >= len(character_nodes):
            continue
        node = character_nodes[node_index]
        name = str(node.get("name") or "").strip().lower()
        matrix = character_matrices[node_index]
        names[name] = (
            joint_index,
            (float(matrix[12]), float(matrix[13]), float(matrix[14])),
        )

    def bone_position(name: str) -> tuple[float, float, float]:
        if name not in names:
            raise PreparationError(
                f"The target character is missing the '{name}' bone needed for automatic fitting."
            )
        return names[name][1]

    pelvis = bone_position("pelvis")
    neck = bone_position("neck_01")
    upper_l = bone_position("upperarm_l")
    lower_l = bone_position("lowerarm_l")
    upper_r = bone_position("upperarm_r")
    lower_r = bone_position("lowerarm_r")

    # The shirt's lower edge is placed at the pelvis and its neckline just below the neck.
    target_bottom = pelvis[1] - 0.008
    target_top = neck[1] - 0.012
    target_height = target_top - target_bottom
    if target_height <= 0.05:
        raise PreparationError("The character's pelvis and neck positions are too close to fit a shirt.")

    left_sleeve_end = (upper_l[0] + lower_l[0]) * 0.5
    right_sleeve_end = (upper_r[0] + lower_r[0]) * 0.5
    target_center_x = (left_sleeve_end + right_sleeve_end) * 0.5
    target_width = abs(left_sleeve_end - right_sleeve_end) * 1.12

    character_mesh_positions = _all_mesh_positions_for_node(
        character_document, character_binary, character_node_index
    )
    torso_points = [
        point for point in character_mesh_positions
        if target_bottom - 0.025 <= point[1] <= target_top + 0.025
    ]
    if len(torso_points) < 20:
        raise PreparationError("Could not find enough body surface points around the character's torso.")
    body_z_min = min(point[2] for point in torso_points)
    body_z_max = max(point[2] for point in torso_points)
    target_center_z = (body_z_min + body_z_max) * 0.5
    target_depth = max(0.06, (body_z_max - body_z_min) * 1.12)

    garment_mesh_index, garment_node = _find_node_for_mesh(garment_document, False)
    garment_mesh = garment_document["meshes"][garment_node["mesh"]]
    all_garment_positions: list[tuple[float, float, float]] = []
    for primitive in garment_mesh.get("primitives", []):
        position_index = primitive.get("attributes", {}).get("POSITION")
        if not isinstance(position_index, int):
            raise PreparationError("A garment mesh part is missing its POSITION data.")
        all_garment_positions.extend(_accessor_data(garment_document, garment_binary, position_index))
    if not all_garment_positions:
        raise PreparationError("The garment contains no readable vertex positions.")

    garment_matrix = _world_matrices(garment_document.get("nodes", []))[garment_mesh_index]
    garment_world = [_transform_point(garment_matrix, p) for p in all_garment_positions]
    garment_bounds = _bounds(garment_world)
    if garment_bounds is None:
        raise PreparationError("Could not measure the garment.")
    source_min = garment_bounds["minimum"]
    source_max = garment_bounds["maximum"]
    source_center = garment_bounds["center"]
    source_dimensions = garment_bounds["dimensions"]
    if min(source_dimensions) <= 1e-6:
        raise PreparationError("The garment has a zero-size dimension and cannot be fitted.")

    scale_x = target_width / source_dimensions[0]
    scale_y = target_height / source_dimensions[1]
    scale_z = target_depth / source_dimensions[2]
    if not all(0.05 <= value <= 2.0 for value in (scale_x, scale_y, scale_z)):
        raise PreparationError(
            "The measured garment-to-body scale is outside the safe range. "
            "The engine will not force an extreme resize."
        )

    translation = [
        target_center_x - source_center[0] * scale_x,
        target_bottom - source_min[1] * scale_y,
        target_center_z - source_center[2] * scale_z,
    ]
    return {
        "scale": [scale_x, scale_y, scale_z],
        "translation": translation,
        "source_bounds": garment_bounds,
        "target_bounds": {
            "minimum": [
                round(target_center_x - target_width * 0.5, 6),
                round(target_bottom, 6),
                round(body_z_min - (target_depth - (body_z_max - body_z_min)) * 0.5, 6),
            ],
            "maximum": [
                round(target_center_x + target_width * 0.5, 6),
                round(target_top, 6),
                round(body_z_max + (target_depth - (body_z_max - body_z_min)) * 0.5, 6),
            ],
            "dimensions": [
                round(target_width, 6), round(target_height, 6), round(target_depth, 6)
            ],
        },
        "character_landmarks": {
            "pelvis": [round(v, 6) for v in pelvis],
            "neck": [round(v, 6) for v in neck],
            "upperarm_left": [round(v, 6) for v in upper_l],
            "lowerarm_left": [round(v, 6) for v in lower_l],
            "upperarm_right": [round(v, 6) for v in upper_r],
            "lowerarm_right": [round(v, 6) for v in lower_r],
        },
        "torso_depth_before_margin": round(body_z_max - body_z_min, 6),
        "target_skin_index": skin_index,
        "target_skin_joint_count": len(joint_nodes),
    }


def _all_mesh_positions_for_node(
    document: dict[str, Any], binary: bytes, target_node_index: int
) -> list[tuple[float, float, float]]:
    nodes = document.get("nodes", [])
    matrices = _world_matrices(nodes)
    node = nodes[target_node_index]
    mesh = document.get("meshes", [])[node["mesh"]]
    result: list[tuple[float, float, float]] = []
    for primitive in mesh.get("primitives", []):
        position_index = primitive.get("attributes", {}).get("POSITION")
        if not isinstance(position_index, int):
            continue
        values = _accessor_data(document, binary, position_index)
        result.extend(_transform_point(matrices[target_node_index], p) for p in values)
    return result


class _NearestNode:
    __slots__ = ("point_index", "axis", "left", "right")

    def __init__(self, point_index: int, axis: int, left: Any = None, right: Any = None):
        self.point_index = point_index
        self.axis = axis
        self.left = left
        self.right = right


def _build_nearest_tree(
    points: list[tuple[float, float, float]], indices: list[int], depth: int = 0
) -> Any:
    if not indices:
        return None
    axis = depth % 3
    ordered = sorted(indices, key=lambda index: points[index][axis])
    middle = len(ordered) // 2
    return _NearestNode(
        ordered[middle], axis,
        _build_nearest_tree(points, ordered[:middle], depth + 1),
        _build_nearest_tree(points, ordered[middle + 1:], depth + 1),
    )


def _nearest_k(
    query: tuple[float, float, float],
    points: list[tuple[float, float, float]],
    tree: Any,
    count: int = 3,
) -> list[tuple[float, int]]:
    best: list[tuple[float, int]] = []

    def visit(node: Any) -> None:
        if node is None:
            return
        candidate = points[node.point_index]
        distance = sum((query[axis] - candidate[axis]) ** 2 for axis in range(3))
        if len(best) < count:
            best.append((distance, node.point_index))
            best.sort()
        elif distance < best[-1][0]:
            best[-1] = (distance, node.point_index)
            best.sort()

        difference = query[node.axis] - candidate[node.axis]
        near = node.left if difference < 0 else node.right
        far = node.right if difference < 0 else node.left
        visit(near)
        if len(best) < count or difference * difference < best[-1][0]:
            visit(far)

    visit(tree)
    return best


def _read_body_weights(
    document: dict[str, Any], binary: bytes, body_node: dict[str, Any], vertex_count: int
) -> list[dict[int, float]]:
    mesh = document["meshes"][body_node["mesh"]]
    primitive_list = mesh.get("primitives", [])
    if len(primitive_list) != 1:
        raise PreparationError("The target body mesh must contain exactly one mesh part for weight transfer.")
    attributes = primitive_list[0].get("attributes", {})
    if "JOINTS_0" not in attributes or "WEIGHTS_0" not in attributes:
        raise PreparationError("The target body mesh does not contain bone movement weights.")

    joint_values = _accessor_data(document, binary, attributes["JOINTS_0"])
    weight_values = _accessor_data(document, binary, attributes["WEIGHTS_0"])
    if len(joint_values) != vertex_count or len(weight_values) != vertex_count:
        raise PreparationError("The character's movement weights do not match its vertex count.")

    weight_maps: list[dict[int, float]] = []
    for joints, weights in zip(joint_values, weight_values):
        combined: dict[int, float] = {}
        for joint, weight in zip(joints, weights):
            joint_index = int(joint)
            weight_value = max(0.0, float(weight))
            if weight_value > 0.0:
                combined[joint_index] = combined.get(joint_index, 0.0) + weight_value
        total = sum(combined.values())
        if total <= 1e-8:
            raise PreparationError("The character mesh contains a vertex with no usable bone weights.")
        weight_maps.append({joint: weight / total for joint, weight in combined.items()})
    return weight_maps


def _transfer_weights(
    garment_positions: list[tuple[float, float, float]],
    body_positions: list[tuple[float, float, float]],
    body_weights: list[dict[int, float]],
    skin_joint_count: int,
) -> tuple[list[tuple[int, int, int, int]], list[tuple[float, float, float, float]], dict[str, Any]]:
    tree = _build_nearest_tree(body_positions, list(range(len(body_positions))))
    joint_output = []
    weight_output = []
    nearest_distances = []
    max_distance = 0.0

    for point in garment_positions:
        nearest = _nearest_k(point, body_positions, tree, 3)
        if not nearest:
            raise PreparationError("The character body does not contain vertices for weight transfer.")
        nearest_distances.append(math.sqrt(nearest[0][0]))
        max_distance = max(max_distance, nearest_distances[-1])

        if nearest[0][0] <= 1e-10:
            neighbours = [(1.0, nearest[0][1])]
        else:
            inverse = [(1.0 / (distance + 1e-8), index) for distance, index in nearest]
            total_inverse = sum(value for value, _ in inverse)
            neighbours = [(value / total_inverse, index) for value, index in inverse]

        combined: dict[int, float] = {}
        for spatial_weight, body_index in neighbours:
            for joint_index, bone_weight in body_weights[body_index].items():
                if joint_index < 0 or joint_index >= skin_joint_count:
                    raise PreparationError(
                        f"Body vertex refers to an invalid bone index ({joint_index})."
                    )
                combined[joint_index] = (
                    combined.get(joint_index, 0.0) + spatial_weight * bone_weight
                )

        strongest = sorted(combined.items(), key=lambda item: item[1], reverse=True)[:4]
        total = sum(weight for _, weight in strongest)
        if total <= 1e-8:
            raise PreparationError("Weight transfer produced an empty bone-weight set.")
        joints = [joint for joint, _ in strongest]
        weights = [weight / total for _, weight in strongest]
        while len(joints) < 4:
            joints.append(joints[0])
            weights.append(0.0)
        joint_output.append(tuple(joints[:4]))
        weight_output.append(tuple(weights[:4]))

    nearest_distances.sort()

    def percentile(value: float) -> float:
        index = min(len(nearest_distances) - 1, int(round((len(nearest_distances) - 1) * value)))
        return round(nearest_distances[index], 6)

    return joint_output, weight_output, {
        "transferred_vertex_count": len(garment_positions),
        "nearest_body_vertex_distance": {
            "minimum": round(nearest_distances[0], 6),
            "median": percentile(0.50),
            "p90": percentile(0.90),
            "p95": percentile(0.95),
            "maximum": round(max_distance, 6),
        },
        "weight_influences_per_vertex": 4,
    }


def _append_data(
    document: dict[str, Any],
    binary: bytearray,
    data: bytes,
    count: int,
    component_type: int,
    accessor_type: str,
    minimum: list[float] | None = None,
    maximum: list[float] | None = None,
) -> int:
    while len(binary) % 4:
        binary.append(0)
    buffer_views = document.setdefault("bufferViews", [])
    accessors = document.setdefault("accessors", [])
    view_index = len(buffer_views)
    buffer_views.append({
        "buffer": 0,
        "byteOffset": len(binary),
        "byteLength": len(data),
    })
    binary.extend(data)
    accessor: dict[str, Any] = {
        "bufferView": view_index,
        "byteOffset": 0,
        "componentType": component_type,
        "count": count,
        "type": accessor_type,
    }
    if minimum is not None:
        accessor["min"] = minimum
    if maximum is not None:
        accessor["max"] = maximum
    accessors.append(accessor)
    return len(accessors) - 1


def _write_glb(path: Path, document: dict[str, Any], binary: bytearray) -> None:
    if not document.get("buffers"):
        document["buffers"] = [{"byteLength": len(binary)}]
    else:
        document["buffers"][0]["byteLength"] = len(binary)
        for buffer in document["buffers"][1:]:
            raise PreparationError("Multiple binary buffers are not supported in the first exporter.")
    json_data = json.dumps(document, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    json_data += b" " * ((4 - len(json_data) % 4) % 4)
    binary_data = bytes(binary)
    binary_data += b"\x00" * ((4 - len(binary_data) % 4) % 4)
    total_length = 12 + 8 + len(json_data) + 8 + len(binary_data)
    output = bytearray(struct.pack("<4sII", b"glTF", 2, total_length))
    output.extend(struct.pack("<II", len(json_data), 0x4E4F534A))
    output.extend(json_data)
    output.extend(struct.pack("<II", len(binary_data), 0x004E4942))
    output.extend(binary_data)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(output)


def _remap_material_texture_indices(value: Any, texture_offset: int) -> None:
    if isinstance(value, dict):
        for key, child in value.items():
            if key.lower().endswith("texture") and isinstance(child, dict):
                if isinstance(child.get("index"), int):
                    child["index"] += texture_offset
            _remap_material_texture_indices(child, texture_offset)
    elif isinstance(value, list):
        for child in value:
            _remap_material_texture_indices(child, texture_offset)


def _merge_garment_resources(
    character_document: dict[str, Any],
    character_binary: bytearray,
    garment_document: dict[str, Any],
    garment_binary: bytes,
) -> tuple[int, int]:
    """Append garment buffers, accessors, textures, materials and mesh to character GLB."""
    char_view_offset = len(character_document.get("bufferViews", []))
    char_accessor_offset = len(character_document.get("accessors", []))
    char_image_offset = len(character_document.get("images", []))
    char_texture_offset = len(character_document.get("textures", []))
    char_sampler_offset = len(character_document.get("samplers", []))
    char_material_offset = len(character_document.get("materials", []))
    char_mesh_offset = len(character_document.get("meshes", []))

    for view in garment_document.get("bufferViews", []):
        if view.get("buffer", 0) != 0:
            raise PreparationError("The garment uses an external binary buffer.")
        start = int(view.get("byteOffset", 0))
        length = int(view.get("byteLength", 0))
        raw = garment_binary[start:start + length]
        if len(raw) != length:
            raise PreparationError("The garment contains an incomplete buffer view.")
        while len(character_binary) % 4:
            character_binary.append(0)
        new_view = copy.deepcopy(view)
        new_view["buffer"] = 0
        new_view["byteOffset"] = len(character_binary)
        character_binary.extend(raw)
        character_document.setdefault("bufferViews", []).append(new_view)

    for accessor in garment_document.get("accessors", []):
        new_accessor = copy.deepcopy(accessor)
        if "sparse" in new_accessor:
            raise PreparationError("Sparse garment accessors are not supported in this version.")
        if "bufferView" in new_accessor:
            new_accessor["bufferView"] += char_view_offset
        character_document.setdefault("accessors", []).append(new_accessor)

    for image in garment_document.get("images", []):
        if "uri" in image:
            raise PreparationError("The garment contains an external image. Embed its textures in the GLB first.")
        new_image = copy.deepcopy(image)
        if "bufferView" in new_image:
            new_image["bufferView"] += char_view_offset
        character_document.setdefault("images", []).append(new_image)

    for sampler in garment_document.get("samplers", []):
        character_document.setdefault("samplers", []).append(copy.deepcopy(sampler))

    for texture in garment_document.get("textures", []):
        new_texture = copy.deepcopy(texture)
        if isinstance(new_texture.get("source"), int):
            new_texture["source"] += char_image_offset
        if isinstance(new_texture.get("sampler"), int):
            new_texture["sampler"] += char_sampler_offset
        character_document.setdefault("textures", []).append(new_texture)

    for material in garment_document.get("materials", []):
        new_material = copy.deepcopy(material)
        _remap_material_texture_indices(new_material, char_texture_offset)
        character_document.setdefault("materials", []).append(new_material)

    garment_mesh = copy.deepcopy(garment_document["meshes"][0])
    for primitive in garment_mesh.get("primitives", []):
        primitive.pop("_prepared_normal_data", None)
        primitive.pop("_prepared_tangent_data", None)
        attributes = primitive.get("attributes", {})
        for key, accessor_index in list(attributes.items()):
            if isinstance(accessor_index, int):
                attributes[key] = accessor_index + char_accessor_offset
        for target in primitive.get("targets", []):
            for key, accessor_index in list(target.items()):
                if isinstance(accessor_index, int):
                    target[key] = accessor_index + char_accessor_offset
        if isinstance(primitive.get("indices"), int):
            primitive["indices"] += char_accessor_offset
        if isinstance(primitive.get("material"), int):
            primitive["material"] += char_material_offset

    character_document.setdefault("meshes", []).append(garment_mesh)

    extensions_used = set(character_document.get("extensionsUsed", []))
    extensions_used.update(garment_document.get("extensionsUsed", []))
    if extensions_used:
        character_document["extensionsUsed"] = sorted(extensions_used)
    extensions_required = set(character_document.get("extensionsRequired", []))
    extensions_required.update(garment_document.get("extensionsRequired", []))
    if extensions_required:
        character_document["extensionsRequired"] = sorted(extensions_required)

    return char_mesh_offset, char_accessor_offset


def _append_skinning_attributes(
    document: dict[str, Any],
    binary: bytearray,
    primitive: dict[str, Any],
    positions: list[tuple[float, float, float]],
    joints: list[tuple[int, int, int, int]],
    weights: list[tuple[float, float, float, float]],
) -> None:
    position_data = b"".join(struct.pack("<3f", *point) for point in positions)
    position_min = [min(point[axis] for point in positions) for axis in range(3)]
    position_max = [max(point[axis] for point in positions) for axis in range(3)]
    position_accessor = _append_data(
        document, binary, position_data, len(positions), 5126, "VEC3",
        position_min, position_max,
    )
    attributes = primitive.setdefault("attributes", {})
    attributes["POSITION"] = position_accessor

    joint_data = b"".join(struct.pack("<4H", *entry) for entry in joints)
    joint_accessor = _append_data(
        document, binary, joint_data, len(joints), 5123, "VEC4",
        [0, 0, 0, 0], [max(max(entry) for entry in joints)] * 4,
    )
    weight_data = b"".join(struct.pack("<4f", *entry) for entry in weights)
    weight_accessor = _append_data(
        document, binary, weight_data, len(weights), 5126, "VEC4",
        [0.0, 0.0, 0.0, 0.0], [1.0, 1.0, 1.0, 1.0],
    )
    attributes["JOINTS_0"] = joint_accessor
    attributes["WEIGHTS_0"] = weight_accessor


def _transform_positions_and_normals(
    garment_document: dict[str, Any],
    garment_binary: bytes,
    garment_node_index: int,
    fit: dict[str, Any],
) -> list[tuple[dict[str, Any], list[tuple[float, float, float]]]]:
    matrices = _world_matrices(garment_document.get("nodes", []))
    mesh_node = garment_document["nodes"][garment_node_index]
    mesh = garment_document["meshes"][mesh_node["mesh"]]
    scale = fit["scale"]
    translation = fit["translation"]
    transformed_primitives = []

    for primitive in mesh.get("primitives", []):
        attributes = primitive.get("attributes", {})
        position_index = attributes.get("POSITION")
        if not isinstance(position_index, int):
            raise PreparationError("Garment mesh part has no position data.")
        source_positions = _accessor_data(garment_document, garment_binary, position_index)
        transformed = []
        for point in source_positions:
            world = _transform_point(matrices[garment_node_index], point)
            transformed.append((
                world[0] * scale[0] + translation[0],
                world[1] * scale[1] + translation[1],
                world[2] * scale[2] + translation[2],
            ))

        tangent_index = attributes.get("TANGENT")
        if isinstance(tangent_index, int):
            tangents = _accessor_data(garment_document, garment_binary, tangent_index)
            if len(tangents) != len(transformed):
                raise PreparationError("Garment tangent count does not match its vertex count.")
            transformed_tangents = []
            for tangent in tangents:
                direction = _normalise([
                    tangent[0] / scale[0],
                    tangent[1] / scale[1],
                    tangent[2] / scale[2],
                ])
                transformed_tangents.append((direction[0], direction[1], direction[2], tangent[3]))
            tangent_bytes = b"".join(struct.pack("<4f", *tangent) for tangent in transformed_tangents)
            primitive["_prepared_tangent_data"] = tangent_bytes

        normal_index = attributes.get("NORMAL")
        if isinstance(normal_index, int):
            normals = _accessor_data(garment_document, garment_binary, normal_index)
            if len(normals) != len(transformed):
                raise PreparationError("Garment normal count does not match its vertex count.")
            transformed_normals = []
            for normal in normals:
                transformed_normals.append(tuple(_normalise([
                    normal[0] / scale[0],
                    normal[1] / scale[1],
                    normal[2] / scale[2],
                ])))
            normal_bytes = b"".join(struct.pack("<3f", *normal) for normal in transformed_normals)
            primitive["_prepared_normal_data"] = normal_bytes
        transformed_primitives.append((primitive, transformed))
    return transformed_primitives


def _validate_prepared_output(path: Path, expected_skin_index: int) -> dict[str, Any]:
    document, binary = _read_glb(path)
    nodes = document.get("nodes", [])
    prepared_nodes = [
        node for node in nodes
        if node.get("name") == "Prepared_TShirt"
        and node.get("skin") == expected_skin_index
        and isinstance(node.get("mesh"), int)
    ]
    if len(prepared_nodes) != 1:
        raise PreparationError("The exported GLB does not contain exactly one prepared, skinned T-shirt node.")
    mesh = document["meshes"][prepared_nodes[0]["mesh"]]
    if len(mesh.get("primitives", [])) < 1:
        raise PreparationError("The exported T-shirt mesh has no mesh parts.")

    vertex_count = 0
    for primitive in mesh["primitives"]:
        attributes = primitive.get("attributes", {})
        if not all(key in attributes for key in ("POSITION", "JOINTS_0", "WEIGHTS_0")):
            raise PreparationError("The exported T-shirt is missing positions or movement weights.")
        positions = _accessor_data(document, binary, attributes["POSITION"])
        joints = _accessor_data(document, binary, attributes["JOINTS_0"])
        weights = _accessor_data(document, binary, attributes["WEIGHTS_0"])
        if not (len(positions) == len(joints) == len(weights)):
            raise PreparationError("The exported T-shirt vertex, joint and weight counts do not match.")
        for row in weights:
            if abs(sum(row) - 1.0) > 1e-4:
                raise PreparationError("The exported T-shirt contains weights that do not add up to one.")
        vertex_count += len(positions)

    return {
        "prepared_garment_node_found": True,
        "garment_uses_character_skin": True,
        "garment_vertex_count": vertex_count,
        "character_mesh_count": len(document.get("meshes", [])),
        "skin_joint_count": len(document.get("skins", [])[expected_skin_index].get("joints", [])),
    }


def prepare_clothing(
    garment_path: str | Path,
    character_path: str | Path,
    output_path: str | Path,
) -> dict[str, Any]:
    garment_document, garment_binary = _read_glb(garment_path)
    character_document, character_binary_raw = _read_glb(character_path)
    character_binary = bytearray(character_binary_raw)

    garment_node_index, garment_node = _find_node_for_mesh(garment_document, False)
    character_node_index, character_node = _find_node_for_mesh(character_document, True)
    if len(garment_document.get("meshes", [])) != 1:
        raise PreparationError("This version supports one garment mesh.")
    if len(character_document.get("skins", [])) < 1:
        raise PreparationError("The selected character has no skin definition.")

    garment_matrix = _world_matrices(garment_document.get("nodes", []))[garment_node_index]
    character_matrix = _world_matrices(character_document.get("nodes", []))[character_node_index]
    identity = [1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0,
                0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0]
    if any(abs(a - b) > 1e-5 for a, b in zip(character_matrix, identity)):
        raise PreparationError(
            "The target character's body mesh has a non-identity world transform. "
            "This version will not guess how to rebind it."
        )
    if any(abs(a - b) > 1e-5 for a, b in zip(garment_matrix, identity)):
        raise PreparationError(
            "The garment has a non-identity world transform. "
            "This version will not guess how to rebind it."
        )

    fit = _fit_transform(
        garment_document, garment_binary, garment_node_index,
        character_document, character_binary_raw, character_node_index,
    )

    body_positions = _all_mesh_positions_for_node(
        character_document, character_binary_raw, character_node_index
    )
    garment_primitives = _transform_positions_and_normals(
        garment_document, garment_binary, garment_node_index, fit
    )
    all_fitted_positions = [
        point for _, positions in garment_primitives for point in positions
    ]

    # Fit check before any file is written. This avoids exporting a wildly
    # misplaced garment simply because weight transfer itself succeeded.
    body_tree = _build_nearest_tree(body_positions, list(range(len(body_positions))))
    sample_step = max(1, math.ceil(len(all_fitted_positions) / 2048))
    sample_distances = []
    for point in all_fitted_positions[::sample_step]:
        best = [float("inf")]
        _nearest_distance_squared(point, body_positions, body_tree, best)
        sample_distances.append(math.sqrt(best[0]))
    sample_distances.sort()
    median_distance = sample_distances[len(sample_distances) // 2]
    p90_distance = sample_distances[min(len(sample_distances) - 1, int(len(sample_distances) * 0.90))]
    fit["surface_check"] = {
        "sampled_vertices": len(sample_distances),
        "median_nearest_body_vertex_distance": round(median_distance, 6),
        "p90_nearest_body_vertex_distance": round(p90_distance, 6),
    }
    if median_distance > 0.10 or p90_distance > 0.22:
        raise PreparationError(
            "The automatic fit did not bring the shirt close enough to the body "
            f"(median {median_distance:.3f}m, p90 {p90_distance:.3f}m). "
            "No output file was written."
        )

    skin_index = fit["target_skin_index"]
    skin_joint_count = fit["target_skin_joint_count"]
    body_mesh = character_document["meshes"][character_node["mesh"]]
    if len(body_mesh.get("primitives", [])) != 1:
        raise PreparationError("The character body must contain one mesh part for weight transfer.")
    body_primitive = body_mesh["primitives"][0]
    body_vertex_count = len(body_positions)
    body_weights = _read_body_weights(
        character_document, character_binary_raw, character_node, body_vertex_count
    )
    total_transfer: dict[str, Any] | None = None

    prepared_character = copy.deepcopy(character_document)
    prepared_binary = bytearray(character_binary)
    garment_mesh_index, _ = _merge_garment_resources(
        prepared_character, prepared_binary, garment_document, garment_binary
    )
    new_garment_mesh = prepared_character["meshes"][garment_mesh_index]

    for primitive_index, (source_primitive, positions) in enumerate(garment_primitives):
        joints, weights, transfer_report = _transfer_weights(
            positions, body_positions, body_weights, skin_joint_count
        )
        _append_skinning_attributes(
            prepared_character, prepared_binary,
            new_garment_mesh["primitives"][primitive_index],
            positions, joints, weights,
        )

        normal_data = source_primitive.get("_prepared_normal_data")
        if normal_data:
            normal_accessor = _append_data(
                prepared_character, prepared_binary, normal_data,
                len(positions), 5126, "VEC3",
            )
            new_garment_mesh["primitives"][primitive_index]["attributes"]["NORMAL"] = normal_accessor
        tangent_data = source_primitive.get("_prepared_tangent_data")
        if tangent_data:
            tangent_accessor = _append_data(
                prepared_character, prepared_binary, tangent_data,
                len(positions), 5126, "VEC4",
            )
            new_garment_mesh["primitives"][primitive_index]["attributes"]["TANGENT"] = tangent_accessor
        total_transfer = transfer_report

    garment_output_node = {
        "name": "Prepared_TShirt",
        "mesh": garment_mesh_index,
        "skin": skin_index,
    }
    garment_output_node_index = len(prepared_character.setdefault("nodes", []))
    prepared_character["nodes"].append(garment_output_node)

    scenes = prepared_character.setdefault("scenes", [{"nodes": []}])
    scene_index = int(prepared_character.get("scene", 0))
    if scene_index < 0 or scene_index >= len(scenes):
        scene_index = 0
    scene_nodes = scenes[scene_index].setdefault("nodes", [])
    if garment_output_node_index not in scene_nodes:
        scene_nodes.append(garment_output_node_index)

    output = Path(output_path)
    original_paths = {Path(garment_path).resolve(), Path(character_path).resolve()}
    if output.resolve() in original_paths:
        raise PreparationError("Output path must be different from the original shirt and character files.")

    _write_glb(output, prepared_character, prepared_binary)
    try:
        output_validation = _validate_prepared_output(output, skin_index)
    except Exception:
        output.unlink(missing_ok=True)
        raise
    report = {
        "pipeline_version": "0.2.0",
        "output_file": str(output),
        "source_garment": str(garment_path),
        "target_character": str(character_path),
        "original_files_changed": False,
        "fit_method": "automatic torso fit using pelvis, neck and mid-upper-arm landmarks",
        "fit": fit,
        "weight_transfer": total_transfer,
        "output_validation": output_validation,
        "output": {
            "contains_target_character": True,
            "contains_original_character_mesh": True,
            "contains_prepared_garment_mesh": True,
            "garment_mesh_uses_character_skin": True,
            "garment_skin_index": skin_index,
            "garment_node_index": garment_output_node_index,
            "ready_for_animation_test": True,
        },
        "important_note": (
            "This is a first prepared candidate. It must still be visually checked "
            "and tested in the character's animations before Human Factory uses it."
        ),
    }
    report_path = output.with_suffix(output.suffix + ".report.json")
    report_path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return report


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Fit Tencent clothing to a Digital World character and transfer movement weights."
    )
    subparsers = parser.add_subparsers(dest="command", required=True)
    prepare_parser = subparsers.add_parser("prepare", help="Create a new character GLB with prepared clothing.")
    prepare_parser.add_argument("--garment", required=True, help="Path to the original clothing GLB.")
    prepare_parser.add_argument("--character", required=True, help="Path to the target character GLB.")
    prepare_parser.add_argument("--output", required=True, help="New output GLB path.")
    args = parser.parse_args(argv)

    try:
        report = prepare_clothing(args.garment, args.character, args.output)
        print(json.dumps(report, indent=2))
        print("\nCLOTH PREPARATION SUCCESS")
        print("A new candidate GLB was created. Original clothing and character files were not changed.")
        return 0
    except (PreparationError, GeometryReadError, OSError, ValueError, KeyError, IndexError) as exc:
        print(f"CLOTH PREPARATION FAILED: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
