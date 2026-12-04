"""Split the built affinity archive below the hosting limit, with a round-trip check."""
import hashlib
import json
import sys
from pathlib import Path

CHUNK_BYTES = 12 * 1024 * 1024


def split_asset(asset: Path) -> int:
    digest = hashlib.sha256()
    replay = hashlib.sha256()
    part_paths: list[Path] = []
    size = 0
    with asset.open("rb") as source:
        while chunk := source.read(CHUNK_BYTES):
            digest.update(chunk)
            size += len(chunk)
            path = asset.with_name(f"{asset.name}.part{len(part_paths)}")
            path.write_bytes(chunk)
            part_paths.append(path)
    if not part_paths:
        raise ValueError("L'archivio è vuoto")
    for p in part_paths:
        replay.update(p.read_bytes())
    if replay.digest() != digest.digest():
        raise ValueError("L'archivio ricostruito è diverso")
    asset.with_name(f"{asset.name}.chunks.json").write_text(
        json.dumps({"parti": len(part_paths), "byte": size, "sha256": digest.hexdigest()}) + "\n",
        encoding="utf-8",
    )
    asset.unlink()
    return len(part_paths)


if __name__ == "__main__":
    print(f"Archivio verificato e suddiviso in {split_asset(Path(sys.argv[1]))} parti.")
