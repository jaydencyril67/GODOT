# Construction Skeleton Engine — Step One

## Purpose

The Construction Skeleton Engine is an isolated, visual-only generator for a temporary construction frame. It creates its own runtime root and owns every node beneath that root. It does not edit or replace a finished building.

This step deliberately does not connect to the Building Worksite, Building Engine, campus placement manager, payment confirmation, flag pinning, persistence, or the campus construction timeline.

## Configuration contract

Call configure_from_snapshot(snapshot) with a read-only dictionary:

| Key | Type | Meaning |
| --- | --- | --- |
| width_m | number | Configured building width in metres |
| depth_m | number | Configured building depth in metres |
| floor_count | integer | Configured floor count |
| floor_height_m | number | Configured floor-to-floor height; currently 3.8 m |
| spawn_workers | boolean | Optional; defaults to true |

The engine clamps dimensions to the supported Worksite range (2–400 m), floors to 1–30, and floor height to 2–8 m. The configured 3.8 m value is preserved exactly.

## Construction sequence

1. Isolated pad footings, grade beams and starter reinforcement.
2. Concrete columns for the first level.
3. Structural beams for that level.
4. Reinforced-concrete slab for that level.
5. Repeat columns, beams and slab level-by-level until the configured floor count is reached.

The scaffold standards, ledgers, working platforms and mesh-pattern safety netting rise alongside the active structural level. The last level's slab completes the temporary structural frame.

## Realistic construction crew

The module uses the existing local Worker.glb asset loader and animation-ready worker actor. It creates four independent role profiles and puts them in the construction_skeleton_workers group. It explicitly removes the shared actor from campus_fence_workers, so the temporary crew cannot be mistaken for fence patrol workers.

## API

- configure_from_snapshot(snapshot: Dictionary) -> bool
- set_progress(value: float) -> void
- start_construction(duration_seconds: float = 90.0) -> bool
- pause_construction(paused: bool) -> void
- is_running() -> bool
- get_snapshot() -> Dictionary
- reset() -> void

Signals:

- progress_changed(progress, stage)
- construction_completed
- workers_ready(worker_count)

The optional internal clock is only a local visual demonstration. A later campus integration should drive set_progress() from the chosen persistent construction schedule, and should only instantiate this engine after the user's flag pinning has been confirmed.

## Completion boundary

At 100%, the engine stops its optional clock and emits construction_completed. It does not swap any mesh or place a building. Step two will own that integration and will reveal the existing finished building after the temporary skeleton is removed.
