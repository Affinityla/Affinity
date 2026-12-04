"""Esporta dal build Flutter soltanto il runtime. Wrangler aggiunge gli asset sorgente."""
import shutil
import sys
from pathlib import Path

source, dest = map(Path, sys.argv[1:])
if not (source / "main.dart.js").is_file() or not (source / "assets/AssetManifest.bin.json").is_file():
    raise SystemExit("Build Flutter web incompleta")
dest.mkdir(parents=True, exist_ok=True)
for path in source.rglob("*"):
    if not path.is_file():
        continue
    name = path.relative_to(source)
    if name.parts[:2] == ("assets", "assets") or path.suffix in {".symbols", ".map"}:
        continue
    if name.name.startswith(".") or name.name == "flutter_service_worker.js":
        continue
    if name.parts[0] == "canvaskit" and (name.name.startswith(("skwasm", "wimp")) or "webparagraph" in name.parts):
        continue
    target = dest / name
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(path, target)
