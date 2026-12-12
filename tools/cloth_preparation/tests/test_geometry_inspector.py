"""Tests for mesh bounds and transform inspection."""
from __future__ import annotations

import json
import struct
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from geometry_inspector import compare_surface_proximity, inspect_mesh_geometry


def make_glb(path: Path) -> None:
    positions = b"".join(struct.pack("<3f", *point) for point in (
        (0.0, 0.0, 0.0), (1.0, 0.0, 0.0), (0.0, 2.0, 0.0)
    ))
    doc = {
        "asset": {"version": "2.0"},
        "buffers": [{"byteLength": len(positions)}],
        "bufferViews": [{"buffer": 0, "byteOffset": 0, "byteLength": len(positions)}],
        "accessors": [{
            "bufferView": 0, "componentType": 5126, "count": 3,
            "type": "VEC3",
        }],
        "meshes": [{
            "name": "Triangle",
            "primitives": [{"attributes": {"POSITION": 0}}],
        }],
        "nodes": [{"name": "TriangleNode", "mesh": 0, "translation": [4, 5, 6]}],
    }
    json_bytes = json.dumps(doc, separators=(",", ":")).encode("utf-8")
    json_bytes += b" " * ((4 - len(json_bytes) % 4) % 4)
    bin_bytes = positions + b"\x00" * ((4 - len(positions) % 4) % 4)
    total = 12 + 8 + len(json_bytes) + 8 + len(bin_bytes)
    header = struct.pack("<4sII", b"glTF", 2, total)
    json_chunk = struct.pack("<II", len(json_bytes), 0x4E4F534A) + json_bytes
    bin_chunk = struct.pack("<II", len(bin_bytes), 0x004E4942) + bin_bytes
    path.write_bytes(header + json_chunk + bin_chunk)


class GeometryInspectorTests(unittest.TestCase):
    def test_bounds_include_node_translation(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            file_path = Path(temp) / "triangle.glb"
            make_glb(file_path)
            report = inspect_mesh_geometry(file_path)
        self.assertEqual(report["total_vertex_count"], 3)
        bounds = report["overall_bounds"]
        self.assertEqual(bounds["minimum"], [4.0, 5.0, 6.0])
        self.assertEqual(bounds["maximum"], [5.0, 7.0, 6.0])
        self.assertEqual(bounds["dimensions"], [1.0, 2.0, 0.0])

    def test_surface_distance_is_zero_for_same_mesh(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            file_path = Path(temp) / "triangle.glb"
            make_glb(file_path)
            report = compare_surface_proximity(file_path, file_path)
        self.assertEqual(report["sampled_garment_vertex_count"], 3)
        self.assertEqual(report["nearest_character_vertex_distance"]["maximum"], 0.0)



if __name__ == "__main__":
    unittest.main()
