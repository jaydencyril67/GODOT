#!/usr/bin/env bash
set -euo pipefail

SOURCE="assets/splash/Splash.jpg"
TARGET="assets/splash/Splash.png"

if [ ! -s "$SOURCE" ]; then
  echo "::error::Current splash source is missing: $SOURCE"
  exit 1
fi

is_png() {
  python3 - "$1" <<'PY'
from pathlib import Path
import struct
import sys

path = Path(sys.argv[1])
try:
    data = path.read_bytes()
except OSError:
    raise SystemExit(1)
if len(data) < 24 or data[:8] != bytes((137, 80, 78, 71, 13, 10, 26, 10)):
    raise SystemExit(1)
width, height = struct.unpack(">II", data[16:24])
raise SystemExit(0 if width > 0 and height > 0 else 1)
PY
}

if is_png "$TARGET"; then
  echo "BOOT_SPLASH_PNG: current PNG already exists."
  exit 0
fi

rm -f "$TARGET"
if command -v magick >/dev/null 2>&1; then
  magick "$SOURCE" -strip -define png:compression-level=9 "$TARGET"
elif command -v convert >/dev/null 2>&1; then
  convert "$SOURCE" -strip -define png:compression-level=9 "$TARGET"
else
  python3 -m pip install --user --quiet Pillow
  python3 - "$SOURCE" "$TARGET" <<'PY'
from PIL import Image
import sys

with Image.open(sys.argv[1]) as image:
    image.convert("RGB").save(sys.argv[2], format="PNG", optimize=True)
PY
fi

if ! is_png "$TARGET"; then
  echo "::error::Splash conversion did not create a valid PNG: $TARGET"
  exit 1
fi

echo "BOOT_SPLASH_PNG: generated a valid PNG from $SOURCE."
