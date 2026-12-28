#!/usr/bin/env bash
set -euo pipefail

SOURCE="assets/splash/Splash.png"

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

if ! is_png "$SOURCE"; then
  echo "::error::Current splash PNG is missing or invalid: $SOURCE"
  exit 1
fi

echo "BOOT_SPLASH_PNG: validated current PNG at $SOURCE."
