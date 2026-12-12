"""Tests for the read-only Cloth Preparation inspector."""
from __future__ import annotations

import json
import struct
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from cloth_prepare import GLBInspectionError, inspect_pair


def write_glb(path: Path, document: dict) -> None:
    json_bytes = json.dumps(document, separators=(",", ":")).encode("utf-8")
    json_bytes += b" " * ((4 - len(json_bytes) % 4) % 4)
    total_length = 12 + 8 + len(json_bytes)
    data = struct.pack("<4sII", b"glTF", 2, total_length)
    data += struct.pack("<II", len(json_bytes), 0x4E4F534A)
    data += json_bytes
    path.write_bytes(data)


def character_document() -> dict:
    return {
        "asset": {"version": "2.0"},
        "nodes": [
            {"name": "Root"},
            {"name": "Spine", "children": []},
        ],
        "skins": [{"name": "HumanRig", "joints": [0, 1], "skeleton": 0}],
    }


def garment_document(skinned: bool = False) -> dict:
    attributes = {"POSITION": 0}
    if skinned:
        attributes["JOINTS_0"] = 2
        attributes["WEIGHTS_0"] = 3
    document = {
        "asset": {"version": "2.0"},
        "accessors": [
            {"count": 6},
            {"count": 6},
            {"count": 6},
            {"count": 6},
        ],
        "meshes": [{
            "name": "TShirt",
            "primitives": [{"attributes": attributes, "indices": 1, "mode": 4}],
        }],
        "nodes": [{"name": "TShirtNode", "mesh": 0}],
    }
    if skinned:
        document["nodes"][0]["skin"] = 0
        document["nodes"].extend([{"name": "Root"}, {"name": "Spine"}])
        document["skins"] = [{"name": "HumanRig", "joints": [1, 2], "skeleton": 1}]
    return document


class ClothPrepareTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.folder = Path(self.temp.name)
        self.garment = self.folder / "T-shirt.glb"
        self.character = self.folder / "Male.glb"
        write_glb(self.garment, garment_document())
        write_glb(self.character, character_document())

    def tearDown(self) -> None:
        self.temp.cleanup()

    def test_unskinned_tshirt_is_reported_as_needing_weight_transfer(self) -> None:
        report = inspect_pair(self.garment, self.character)
        self.assertEqual(report["result"]["state"], "needs_weight_transfer")
        self.assertFalse(report["ready_for_human_factory"])
        self.assertFalse(report["result"]["weight_transfer_performed"])
        self.assertEqual(report["garment"]["vertex_count_from_accessors"], 6)
        self.assertEqual(report["garment"]["estimated_triangle_count"], 2)

    def test_skinned_garment_with_matching_bones_is_only_a_candidate(self) -> None:
        write_glb(self.garment, garment_document(skinned=True))
        report = inspect_pair(self.garment, self.character)
        self.assertEqual(
            report["result"]["state"],
            "skinned_candidate_needs_animation_test",
        )
        self.assertFalse(report["ready_for_human_factory"])

    def test_missing_bone_names_are_reported(self) -> None:
        doc = garment_document(skinned=True)
        doc["nodes"][2]["name"] = "DifferentSpine"
        write_glb(self.garment, doc)
        report = inspect_pair(self.garment, self.character)
        self.assertEqual(report["result"]["state"], "bone_names_do_not_match")
        self.assertIn(
            "DifferentSpine",
            report["comparison"]["garment_bone_names_missing_from_character"],
        )

    def test_malformed_glb_is_rejected(self) -> None:
        self.garment.write_bytes(b"not a glb file")
        with self.assertRaises(GLBInspectionError):
            inspect_pair(self.garment, self.character)

    def test_inspection_does_not_change_source_files(self) -> None:
        before = self.garment.read_bytes()
        inspect_pair(self.garment, self.character)
        self.assertEqual(self.garment.read_bytes(), before)


if __name__ == "__main__":
    unittest.main()
