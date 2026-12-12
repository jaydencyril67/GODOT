# Cloth Preparation Engine

The Cloth Preparation Engine is a developer tool for preparing Tencent-made clothing for Digital World's Human Factory.

It lives in `tools/cloth_preparation/` and is separate from the running game. It does not add anything to the Android APK.

## First version: safe GLB inspection

Version 0.1.0 can:

- Check that the garment and character files are valid GLB 2.0 files.
- Read mesh, vertex, triangle, material and texture counts from the file metadata.
- Check whether the garment has bone movement weights.
- Check whether its mesh is attached to a skeleton.
- Compare garment bone names with the selected character's bone names.
- Report whether Draco or WebP conversion may be needed for Godot.
- Print a simple report and optionally save the same report as JSON.

**This version does not move, resize, reshape, skin, or export clothing.** It never changes the original GLB files. The report will not mark a garment as ready for Human Factory just because its bone names match.

## Run it from Termux

Open Termux and go to the project folder:

```bash
cd ~/storage/shared/Download/GODOT-Git
```

If Python is not installed:

```bash
pkg install python
```

Inspect the Tencent T-shirt against the male character:

```bash
python tools/cloth_preparation/cloth_prepare.py inspect \
  --garment assets/characters/realistic/T-shirt.glb \
  --character assets/characters/realistic/Male.glb
```

Inspect it against the female character:

```bash
python tools/cloth_preparation/cloth_prepare.py inspect \
  --garment assets/characters/realistic/T-shirt.glb \
  --character assets/characters/realistic/Woman.glb
```

To save a full machine-readable report:

```bash
python tools/cloth_preparation/cloth_prepare.py inspect \
  --garment assets/characters/realistic/T-shirt.glb \
  --character assets/characters/realistic/Male.glb \
  --report cloth-prep-male-report.json
```

The report file is created separately; the original clothing and character files are read-only inputs.

## Development stages

1. **Inspection (this version):** identify what the garment and target character contain.
2. **Fit preparation:** align a copy of the garment to the character's neutral standing pose without changing the original.
3. **Movement weights:** transfer suitable movement weights from the character body to the garment.
4. **Skeleton binding:** connect the garment to the correct skeleton and verify the bind pose.
5. **Motion checks:** test shoulders, arms, elbows and torso for stretching, clipping and exposed body parts.
6. **Export:** produce a separate prepared GLB for Human Factory.

Stages 2–6 are not implemented yet. They require real geometry and animation tests; this tool will report them honestly rather than pretending the work has been completed.

## Tests

Run the automated tests:

```bash
python -m unittest discover -s tools/cloth_preparation/tests -v
```
