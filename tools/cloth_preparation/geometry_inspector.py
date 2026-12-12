"""Geometry and transform inspection for GLB assets (standard library only)."""
from __future__ import annotations

import json
import math
import struct
from pathlib import Path
from typing import Any


class GeometryReadError(ValueError):
    pass


_COMPONENTS = {
    5120: ("b", 1),
    5121: ("B", 1),
    5122: ("h", 2),
    5123: ("H", 2),
    5125: ("I", 4),
    5126: ("f", 4),
}
_TYPE_SIZES = {
    "SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4,
    "MAT2": 4, "MAT3": 9, "MAT4": 16,
}


def _read_glb(path: str | Path) -> tuple[dict[str, Any], bytes]:
    data = Path(path).read_bytes()
    if len(data) < 20:
        raise GeometryReadError("File is too small to be a GLB.")
    magic, version, length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF" or version != 2 or length != len(data):
        raise GeometryReadError("Invalid GLB header or unsupported GLB version.")
    offset = 12
    document = None
    binary = b""
    while offset + 8 <= len(data):
        chunk_length, chunk_type = struct.unpack_from("<II", data, offset)
        offset += 8
        end = offset + chunk_length
        if end > len(data):
            raise GeometryReadError("GLB chunk extends beyond file end.")
        chunk = data[offset:end]
        if chunk_type == 0x4E4F534A:
            document = json.loads(chunk.decode("utf-8").rstrip("\x00 \t\r\n"))
        elif chunk_type == 0x004E4942:
            binary = chunk
        offset = end
    if not isinstance(document, dict):
        raise GeometryReadError("GLB JSON chunk is missing.")
    return document, binary


def _accessor_values(doc: dict[str, Any], binary: bytes, accessor_index: int) -> list[tuple[float, ...]]:
    accessors = doc.get("accessors", [])
    views = doc.get("bufferViews", [])
    if not isinstance(accessor_index, int) or accessor_index < 0 or accessor_index >= len(accessors):
        raise GeometryReadError(f"Invalid accessor index: {accessor_index}")
    accessor = accessors[accessor_index]
    if "sparse" in accessor:
        raise GeometryReadError("Sparse accessors are not supported by geometry inspection yet.")
    if "bufferView" not in accessor:
        raise GeometryReadError("Accessor has no buffer view.")
    view_index = accessor["bufferView"]
    if view_index < 0 or view_index >= len(views):
        raise GeometryReadError("Accessor refers to a missing buffer view.")
    view = views[view_index]
    if view.get("buffer", 0) != 0:
        raise GeometryReadError("Only the embedded GLB binary buffer is supported.")
    component_type = accessor.get("componentType")
    if component_type not in _COMPONENTS:
        raise GeometryReadError(f"Unsupported accessor component type: {component_type}")
    fmt, component_bytes = _COMPONENTS[component_type]
    components = _TYPE_SIZES.get(accessor.get("type"))
    if not components:
        raise GeometryReadError("Unsupported accessor type.")
    element_bytes = component_bytes * components
    stride = int(view.get("byteStride", element_bytes))
    if stride < element_bytes:
        raise GeometryReadError("Buffer view stride is smaller than the accessor element.")
    start = int(view.get("byteOffset", 0)) + int(accessor.get("byteOffset", 0))
    count = int(accessor.get("count", 0))
    if start < 0 or count < 0:
        raise GeometryReadError("Negative accessor offset or count.")
    normalized = bool(accessor.get("normalized", False))
    result = []
    for item_index in range(count):
        item_start = start + item_index * stride
        item_end = item_start + element_bytes
        if item_end > len(binary):
            raise GeometryReadError("Accessor data extends beyond the GLB binary chunk.")
        values = struct.unpack_from("<" + fmt * components, binary, item_start)
        if normalized and component_type != 5126:
            if component_type in (5120, 5122):
                max_value = float((1 << (component_bytes * 8 - 1)) - 1)
                values = tuple(max(-1.0, value / max_value) for value in values)
            else:
                max_value = float((1 << (component_bytes * 8)) - 1)
                values = tuple(value / max_value for value in values)
        result.append(tuple(float(value) for value in values))
    return result


def _multiply(a: list[float], b: list[float]) -> list[float]:
    """Multiply column-major 4x4 matrices."""
    out = [0.0] * 16
    for column in range(4):
        for row in range(4):
            out[column * 4 + row] = sum(
                a[index * 4 + row] * b[column * 4 + index]
                for index in range(4)
            )
    return out


def _local_matrix(node: dict[str, Any]) -> list[float]:
    if "matrix" in node:
        matrix = [float(value) for value in node["matrix"]]
        if len(matrix) != 16:
            raise GeometryReadError("Node matrix must contain 16 values.")
        return matrix
    translation = [float(value) for value in node.get("translation", [0, 0, 0])]
    rotation = [float(value) for value in node.get("rotation", [0, 0, 0, 1])]
    scale = [float(value) for value in node.get("scale", [1, 1, 1])]
    if len(translation) != 3 or len(rotation) != 4 or len(scale) != 3:
        raise GeometryReadError("Node TRS has an invalid number of values.")
    x, y, z, w = rotation
    x2, y2, z2 = x + x, y + y, z + z
    xx, xy, xz = x * x2, x * y2, x * z2
    yy, yz, zz = y * y2, y * z2, z * z2
    wx, wy, wz = w * x2, w * y2, w * z2
    sx, sy, sz = scale
    # Matrix is stored column-major.
    return [
        (1.0 - (yy + zz)) * sx, (xy + wz) * sx, (xz - wy) * sx, 0.0,
        (xy - wz) * sy, (1.0 - (xx + zz)) * sy, (yz + wx) * sy, 0.0,
        (xz + wy) * sz, (yz - wx) * sz, (1.0 - (xx + yy)) * sz, 0.0,
        translation[0], translation[1], translation[2], 1.0,
    ]


def _world_matrices(nodes: list[dict[str, Any]]) -> list[list[float]]:
    parents: dict[int, int] = {}
    for parent_index, node in enumerate(nodes):
        for child in node.get("children", []):
            if child in parents and parents[child] != parent_index:
                raise GeometryReadError("A glTF node has more than one parent.")
            parents[child] = parent_index
    cache: dict[int, list[float]] = {}
    active: set[int] = set()

    def resolve(index: int) -> list[float]:
        if index in cache:
            return cache[index]
        if index in active:
            raise GeometryReadError("Node hierarchy contains a cycle.")
        if index < 0 or index >= len(nodes):
            raise GeometryReadError("Node hierarchy references a missing node.")
        active.add(index)
        local = _local_matrix(nodes[index])
        if index in parents:
            world = _multiply(resolve(parents[index]), local)
        else:
            world = local
        active.remove(index)
        cache[index] = world
        return world

    return [resolve(index) for index in range(len(nodes))]


def _transform_point(matrix: list[float], point: tuple[float, ...]) -> tuple[float, float, float]:
    x, y, z = point[:3]
    w = matrix[3] * x + matrix[7] * y + matrix[11] * z + matrix[15]
    if abs(w) < 1e-12:
        w = 1.0
    return (
        (matrix[0] * x + matrix[4] * y + matrix[8] * z + matrix[12]) / w,
        (matrix[1] * x + matrix[5] * y + matrix[9] * z + matrix[13]) / w,
        (matrix[2] * x + matrix[6] * y + matrix[10] * z + matrix[14]) / w,
    )


def _bounds(points: list[tuple[float, float, float]]) -> dict[str, Any] | None:
    if not points:
        return None
    minimum = [min(point[axis] for point in points) for axis in range(3)]
    maximum = [max(point[axis] for point in points) for axis in range(3)]
    dimensions = [maximum[i] - minimum[i] for i in range(3)]
    center = [(minimum[i] + maximum[i]) * 0.5 for i in range(3)]
    return {
        "minimum": [round(value, 6) for value in minimum],
        "maximum": [round(value, 6) for value in maximum],
        "dimensions": [round(value, 6) for value in dimensions],
        "center": [round(value, 6) for value in center],
    }


def _height_profile(points: list[tuple[float, float, float]], bands: int = 10) -> list[dict[str, Any]]:
    if not points:
        return []
    low = min(point[1] for point in points)
    high = max(point[1] for point in points)
    span = high - low
    if span <= 1e-9:
        return []
    result = []
    for band in range(bands):
        start = low + span * band / bands
        end = low + span * (band + 1) / bands
        selected = [
            point for point in points
            if start <= point[1] < end or (band == bands - 1 and start <= point[1] <= end)
        ]
        if not selected:
            result.append({"band": band, "vertex_count": 0})
            continue
        result.append({
            "band": band,
            "height_range": [round(start, 6), round(end, 6)],
            "vertex_count": len(selected),
            "x_range": [
                round(min(point[0] for point in selected), 6),
                round(max(point[0] for point in selected), 6),
            ],
            "z_range": [
                round(min(point[2] for point in selected), 6),
                round(max(point[2] for point in selected), 6),
            ],
        })
    return result


class _KDNode:
    __slots__ = ("point_index", "axis", "left", "right")

    def __init__(self, point_index: int, axis: int, left: Any = None, right: Any = None):
        self.point_index = point_index
        self.axis = axis
        self.left = left
        self.right = right


def _build_kd_tree(points: list[tuple[float, float, float]], indices: list[int], depth: int = 0) -> Any:
    if not indices:
        return None
    axis = depth % 3
    ordered = sorted(indices, key=lambda index: points[index][axis])
    middle = len(ordered) // 2
    return _KDNode(
        ordered[middle],
        axis,
        _build_kd_tree(points, ordered[:middle], depth + 1),
        _build_kd_tree(points, ordered[middle + 1:], depth + 1),
    )


def _nearest_distance_squared(
    query: tuple[float, float, float],
    points: list[tuple[float, float, float]],
    tree: Any,
    best: list[float],
) -> None:
    if tree is None:
        return
    candidate = points[tree.point_index]
    distance_squared = sum((query[axis] - candidate[axis]) ** 2 for axis in range(3))
    if distance_squared < best[0]:
        best[0] = distance_squared

    difference = query[tree.axis] - candidate[tree.axis]
    near = tree.left if difference < 0 else tree.right
    far = tree.right if difference < 0 else tree.left
    _nearest_distance_squared(query, points, near, best)
    if difference * difference < best[0]:
        _nearest_distance_squared(query, points, far, best)


def _all_mesh_positions(path: str | Path) -> list[tuple[float, float, float]]:
    doc, binary = _read_glb(path)
    nodes = doc.get("nodes", [])
    meshes = doc.get("meshes", [])
    matrices = _world_matrices(nodes)
    result: list[tuple[float, float, float]] = []
    for node_index, node in enumerate(nodes):
        if "mesh" not in node:
            continue
        mesh_index = node["mesh"]
        if not isinstance(mesh_index, int) or mesh_index < 0 or mesh_index >= len(meshes):
            continue
        for primitive in meshes[mesh_index].get("primitives", []):
            accessor_index = primitive.get("attributes", {}).get("POSITION")
            if accessor_index is None:
                continue
            values = _accessor_values(doc, binary, accessor_index)
            result.extend(_transform_point(matrices[node_index], point) for point in values)
    if not result:
        raise GeometryReadError(f"No readable POSITION data found in {Path(path).name}.")
    return result


def compare_surface_proximity(
    garment_path: str | Path,
    character_path: str | Path,
) -> dict[str, Any]:
    """Measure how close garment vertices are to the character body vertices.

    This is a diagnostic only; it does not alter either mesh.
    """
    garment_points = _all_mesh_positions(garment_path)
    character_points = _all_mesh_positions(character_path)
    tree = _build_kd_tree(character_points, list(range(len(character_points))))
    # A deterministic sample keeps this diagnostic quick on low-power devices
    # and CI runners while still checking points across the entire garment.
    sample_step = max(1, math.ceil(len(garment_points) / 2048))
    sampled_points = garment_points[::sample_step]
    distances = []
    for point in sampled_points:
        best = [float("inf")]
        _nearest_distance_squared(point, character_points, tree, best)
        distances.append(math.sqrt(best[0]))
    distances.sort()

    def percentile(value: float) -> float:
        index = min(len(distances) - 1, max(0, int(round((len(distances) - 1) * value))))
        return round(distances[index], 6)

    thresholds = (0.005, 0.01, 0.02, 0.05, 0.10)
    return {
        "garment_vertex_count": len(garment_points),
        "sampled_garment_vertex_count": len(sampled_points),
        "character_vertex_count": len(character_points),
        "nearest_character_vertex_distance": {
            "minimum": round(distances[0], 6),
            "median": percentile(0.50),
            "p90": percentile(0.90),
            "p95": percentile(0.95),
            "maximum": round(distances[-1], 6),
        },
        "garment_vertices_within_distance": {
            f"{threshold:.3f}m": round(
                sum(distance <= threshold for distance in distances) / len(distances),
                4,
            )
            for threshold in thresholds
        },
        "warning": (
            "This measures vertex-to-vertex distance, not clothing fit or surface penetration. "
            "It is only evidence for deciding what needs inspection next."
        ),
    }


def inspect_mesh_geometry(path: str | Path) -> dict[str, Any]:
    doc, binary = _read_glb(path)
    nodes = doc.get("nodes", [])
    meshes = doc.get("meshes", [])
    matrices = _world_matrices(nodes)
    accessors = doc.get("accessors", [])
    mesh_reports = []
    all_points = []

    for node_index, node in enumerate(nodes):
        if "mesh" not in node:
            continue
        mesh_index = node["mesh"]
        if not isinstance(mesh_index, int) or mesh_index < 0 or mesh_index >= len(meshes):
            raise GeometryReadError(f"Node {node_index} refers to a missing mesh.")
        mesh = meshes[mesh_index]
        local_points = []
        primitive_reports = []
        for primitive_index, primitive in enumerate(mesh.get("primitives", [])):
            attributes = primitive.get("attributes", {})
            position_accessor = attributes.get("POSITION")
            if position_accessor is None:
                primitive_reports.append({
                    "primitive_index": primitive_index,
                    "error": "POSITION attribute missing (possibly compressed geometry).",
                })
                continue
            try:
                positions = _accessor_values(doc, binary, position_accessor)
            except GeometryReadError as error:
                primitive_reports.append({"primitive_index": primitive_index, "error": str(error)})
                continue
            transformed = [_transform_point(matrices[node_index], point) for point in positions]
            local_points.extend(transformed)
            all_points.extend(transformed)
            primitive_reports.append({
                "primitive_index": primitive_index,
                "vertex_count": len(positions),
                "bounds": _bounds(transformed),
                "joint_sets": sorted(
                    key for key in attributes
                    if key.startswith("JOINTS_")
                ),
                "weight_sets": sorted(
                    key for key in attributes
                    if key.startswith("WEIGHTS_")
                ),
            })
        mesh_reports.append({
            "node_index": node_index,
            "node_name": str(node.get("name") or f"Node {node_index}"),
            "mesh_index": mesh_index,
            "mesh_name": str(mesh.get("name") or f"Mesh {mesh_index + 1}"),
            "skin_index": node.get("skin"),
            "local_transform_matrix": [round(value, 6) for value in matrices[node_index]],
            "bounds": _bounds(local_points),
            "height_profile": _height_profile(local_points),
            "primitives": primitive_reports,
        })

    skin_reports = []
    for skin_index, skin in enumerate(doc.get("skins", [])):
        joints = []
        for joint_index, node_index in enumerate(skin.get("joints", [])):
            if not isinstance(node_index, int) or node_index < 0 or node_index >= len(nodes):
                continue
            node = nodes[node_index]
            joints.append({
                "joint_index": joint_index,
                "node_index": node_index,
                "name": str(node.get("name") or f"Node {node_index}"),
                "translation": node.get("translation", [0.0, 0.0, 0.0]),
                "world_position": [
                    round(matrices[node_index][12], 6),
                    round(matrices[node_index][13], 6),
                    round(matrices[node_index][14], 6),
                ],
                "parent_index": next(
                    (parent_index for parent_index, parent in enumerate(nodes)
                     if node_index in parent.get("children", [])),
                    None,
                ),
            })
        skin_reports.append({
            "skin_index": skin_index,
            "name": str(skin.get("name") or f"Skin {skin_index + 1}"),
            "joint_count": len(joints),
            "joints": joints,
        })

    return {
        "file": Path(path).name,
        "mesh_node_count": len(mesh_reports),
        "total_vertex_count": len(all_points),
        "overall_bounds": _bounds(all_points),
        "height_profile": _height_profile(all_points),
        "skins": skin_reports,
        "mesh_nodes": mesh_reports,
    }
