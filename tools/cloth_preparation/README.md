# Cloth Preparation Engine

The Cloth Preparation Engine is a developer tool for preparing Tencent-made clothing for Digital World's Human Factory.

It lives in `tools/cloth_preparation/`. It runs as a separate preparation tool, not inside the mobile game, so it adds nothing to the Android APK.

## What version 0.2.0 does

The engine now has two jobs.

**Inspect**
- Check whether clothing and character files are valid GLB 2.0 files.
- Read mesh sizes, vertices, materials and textures.
- Check whether the clothing already has movement weights and a skeleton.
- Compare the clothing with the selected character.

**Prepare**
- Read the target character's hip, neck and arm positions.
- Resize and position a copy of the clothing around the character's upper body.
- Copy movement weights from nearby points on the character's body to the clothing.
- Connect the new clothing mesh to the same skeleton as the character.
- Save a new GLB containing the character and prepared clothing.
- Verify that the exported clothing has matching vertex, bone and weight data.

The original Tencent shirt and original character files are read-only inputs. The engine writes a new output file.

## Run it from Termux

Open Termux and go to your project folder:

```bash
cd ~/storage/shared/Download/GODOT-Git
```

Install Python if it is not already installed:

```bash
pkg install python
```

Create an output folder outside the game project:

```bash
mkdir -p ~/cloth-prep-output
```

Prepare the T-shirt for the male character:

```bash
python tools/cloth_preparation/prepare_cloth.py prepare \
  --garment assets/characters/realistic/T-shirt.glb \
  --character assets/characters/realistic/Male.glb \
  --output ~/cloth-prep-output/Male-Tshirt-candidate.glb
```

Prepare it for the female character:

```bash
python tools/cloth_preparation/prepare_cloth.py prepare \
  --garment assets/characters/realistic/T-shirt.glb \
  --character assets/characters/realistic/Woman.glb \
  --output ~/cloth-prep-output/Female-Tshirt-candidate.glb
```

Each command creates a new GLB and a JSON report next to it. The output is a test character with the prepared T-shirt attached to its skeleton. It includes the target character mesh so the first result can be checked in Godot without having to attach a separate clothing file by hand.

## Important limitations

This is the first automatic fitting and weight-transfer pass. It uses the target character's current neutral pose and nearby body points to estimate the clothing fit and movement weights. It will refuse extreme scale changes or a fit that remains too far from the body.

A successful export is **not yet proof of a perfect fit**. The candidate still needs to be opened in Godot and tested through walking, running, arm movement and other character animations. Check for stretching, clipping, bulges and exposed body parts before using it in Human Factory.

The initial output combines the character and clothing in one GLB for reliable first testing. This duplicates the character mesh in each test outfit; it is a validation format, not the final storage format for a full wardrobe.

## Tests

Run all automated tests:

```bash
python -m py_compile tools/cloth_preparation/cloth_prepare.py tools/cloth_preparation/prepare_cloth.py
python -m unittest discover -s tools/cloth_preparation/tests -v
```
