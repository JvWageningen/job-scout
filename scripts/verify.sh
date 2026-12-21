#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --full ]]; then
  echo "Usage: bash scripts/verify.sh [--full]" >&2
  exit 2
fi
py=${PYTHON:-python3}
if ! command -v "$py" >/dev/null; then py=python; fi
"$py" - <<'PYTHON'
from pathlib import Path
import subprocess
import tomllib

def require(ok, message):
    if not ok:
        raise SystemExit(message)

for doc in ['README.md', 'CHANGELOG.md']:
    require(Path(doc).read_text(encoding="utf-8").strip(), f"Empty {doc}")
revision = subprocess.check_output(["git", "rev-parse", "--short", "HEAD"], text=True).strip()
print("Revision", revision)
project = tomllib.loads(Path("pyproject.toml").read_text(encoding="utf-8"))["project"]
version = project["version"]
require(version.strip(), "Missing project version")
print(project["name"], "package", version)
packages = tomllib.loads(Path("uv.lock").read_text(encoding="utf-8"))["package"]
require(any(p["name"] == project["name"] and p["version"] == version
            and "." in p["source"].values() for p in packages),
        "Local package metadata differs from uv.lock. Run uv lock and review the diff.")
files = subprocess.check_output(["git", "ls-files", "-z", "*.py", "*.pyw"]).decode().split("\0")
sources = [Path(f) for f in files if f and ("/" not in f or f.split("/")[0] in ['src', 'tests'])]
require(sources, "No tracked Python sources found")
for path in sources:
    compile(path.read_bytes(), str(path), "exec")
print("Syntax checked", len(sources), "files")
PYTHON
if [[ ${1:-} == --full ]]; then
  uv run --locked pytest -q
fi
