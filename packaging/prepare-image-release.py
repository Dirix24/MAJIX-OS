#!/usr/bin/env python3
"""Package a tested ISO as numbered release assets and produce its manifest."""
import hashlib
import json
import re
import sys
from pathlib import Path

PART_SIZE = 1900 * 1024**2
CHUNK = 1024**2


def prepare(image, destination, index, part_size=PART_SIZE):
    run = index["run_number"]
    if type(run) is not int or run < 1:
        raise ValueError("Número de compilación inválido")
    if not re.fullmatch(r"[a-f0-9]{40}", index["commit"]):
        raise ValueError("Commit inválido")
    if index["version"] != f"0.1.0~alpha.{run}":
        raise ValueError("Versión incoherente")
    size = image.stat().st_size
    if not 0 < size <= 12 * 1024**3:
        raise ValueError("Tamaño ISO fuera del intervalo admitido")
    destination.mkdir()
    tag = f"alpha.{run}"
    name = f"majix-os-{tag}-amd64.iso"
    parts = []
    total_hash = hashlib.sha256()
    remaining = size
    with image.open("rb") as source:
        while remaining:
            part_name = name if size <= part_size else f"{name}.part{len(parts) + 1:02d}"
            part_hash = hashlib.sha256()
            length = min(part_size, remaining)
            pending = length
            with (destination / part_name).open("xb") as target:
                while pending:
                    block = source.read(min(CHUNK, pending))
                    if not block:
                        raise ValueError("ISO truncada durante el empaquetado")
                    target.write(block)
                    part_hash.update(block)
                    total_hash.update(block)
                    pending -= len(block)
            parts.append({"name": part_name, "size": length, "sha256": part_hash.hexdigest()})
            remaining -= length
        if source.read(1):
            raise ValueError("La ISO cambió durante el empaquetado")
    manifest = {
        "schema": 1,
        "architecture": "amd64",
        "channel": "alpha",
        "tag": tag,
        "version": index["version"],
        "run_number": run,
        "commit": index["commit"],
        "history": index["history"],
        "published_at": index["published_at"],
        "image": {"name": name, "size": size, "sha256": total_hash.hexdigest()},
        "parts": parts,
    }
    (destination / "image.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
                                           encoding="utf-8")
    return manifest


if __name__ == "__main__":
    image_path, destination_path, index_path = map(Path, sys.argv[1:])
    prepare(image_path, destination_path, json.loads(index_path.read_text(encoding="utf-8")))
