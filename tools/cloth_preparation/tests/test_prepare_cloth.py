"""Tests for the cloth fitting and bone-weight transfer helpers."""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from prepare_cloth import _transfer_weights


class ClothWeightTransferTests(unittest.TestCase):
    def test_transferred_weights_are_normalised_and_use_valid_bones(self) -> None:
        body_positions = [
            (0.0, 0.0, 0.0),
            (1.0, 0.0, 0.0),
            (0.0, 1.0, 0.0),
            (1.0, 1.0, 0.0),
        ]
        body_weights = [
            {0: 1.0},
            {1: 1.0},
            {0: 0.5, 1: 0.5},
            {1: 1.0},
        ]
        garment_positions = [
            (0.05, 0.05, 0.01),
            (0.95, 0.05, 0.01),
            (0.05, 0.95, 0.01),
        ]
        joints, weights, report = _transfer_weights(
            garment_positions, body_positions, body_weights, 2
        )
        self.assertEqual(len(joints), len(garment_positions))
        self.assertEqual(len(weights), len(garment_positions))
        for joint_row, weight_row in zip(joints, weights):
            self.assertEqual(len(joint_row), 4)
            self.assertEqual(len(weight_row), 4)
            self.assertAlmostEqual(sum(weight_row), 1.0, places=6)
            self.assertTrue(all(0 <= joint < 2 for joint in joint_row))
            self.assertTrue(all(weight >= 0.0 for weight in weight_row))
        self.assertEqual(report["transferred_vertex_count"], 3)
        self.assertEqual(report["weight_influences_per_vertex"], 4)


if __name__ == "__main__":
    unittest.main()
