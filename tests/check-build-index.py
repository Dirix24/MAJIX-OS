"""Verify upgrade detection without an external network dependency."""
from datetime import datetime, timedelta, timezone
from io import BytesIO
import json
from pathlib import Path
from runpy import run_path

available = run_path(str(Path(__file__).resolve().parents[1] / "bin/majix-build-check"))["available"]
module = available.__globals__
current = "a" * 40
new = "b" * 40
index = {
    "schema": 1, "commit": new, "run_id": 42, "digest": "sha256:" + "a" * 64,
    "expires_at": (datetime.now(timezone.utc) + timedelta(days=1)).isoformat(),
    "history": [[new, "Nueva ISO"], [current, "Imagen instalada"]],
}
module["urlopen"] = lambda *_args, **_kwargs: BytesIO(json.dumps(index).encode())


def no_api(_path):
    raise AssertionError("Una imagen publicada en el índice no necesita la API.")


module["github"] = no_api
assert available(new)[0] is None
candidate, summary = available(current)
assert candidate == new and "Nueva ISO" in summary and summary.endswith("/runs/42")
assert "Imagen instalada" not in summary
index.update(version="0.1.0~alpha.42", published_at="2026-11-30T18:00:00Z",
             download_size=2 * 1024**3, channel="alpha", architecture="amd64")
candidate, summary = available(current)
assert candidate == new and "0.1.0~alpha.42" in summary
assert "2026-11-30" in summary and "2.00 GiB" in summary
index["architecture"] = "arm64"
module["github"] = lambda _path: {"workflow_runs": []}
assert available(current)[0] is None
index["architecture"] = "amd64"
older = "c" * 40
calls = []
def compare(path):
    calls.append(path)
    return {
        "status": "ahead", "merge_base_commit": {"sha": older}, "ahead_by": 2,
        "commits": [{"commit": {"message": "Actualización posterior"}}],
    }

module["github"] = compare
assert available(older)[0] == new
assert calls == [f"/compare/{older}...{new}?per_page=12"]
module["github"] = lambda _path: {"status": "diverged"}
assert available(older)[0] is None
module["github"] = lambda _path: {"status": "ahead", "merge_base_commit": {"sha": current}}
assert available(older)[0] is None
index["expires_at"] = "2020-01-01T00:00:00Z"
module["github"] = lambda _path: {"workflow_runs": []}
assert available(current)[0] is None
print("Índice MAJIX: versión instalada, actualización y caducidad comprobadas")
