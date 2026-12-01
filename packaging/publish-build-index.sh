#!/usr/bin/env bash
# Run only from the main workflow after the artifact and all its tests succeed.
set -euo pipefail

test "$GITHUB_REF" = refs/heads/main
test "$(git rev-parse HEAD)" = "$GITHUB_SHA"
export MAJIX_ARTIFACT_ID=${1:?}
export MAJIX_INDEX_DIR
MAJIX_INDEX_DIR=$(mktemp -d)
trap 'rm -rf -- "$MAJIX_INDEX_DIR"' EXIT

channel=refs/heads/majix-updates
parent=
if git ls-remote --exit-code origin "$channel" >/dev/null; then
    git fetch origin "$channel"
    parent=$(git rev-parse FETCH_HEAD)
    git show "$parent:latest.json" > "$MAJIX_INDEX_DIR/previous.json"
else
    status=$?
    test "$status" -eq 2
fi

gh api "repos/$GITHUB_REPOSITORY/actions/artifacts/$MAJIX_ARTIFACT_ID" > "$MAJIX_INDEX_DIR/artifact.json"
git log "$GITHUB_SHA" --first-parent -128 --format='%H%x09%s' > "$MAJIX_INDEX_DIR/commits"
python3 - <<'PY'
import json
import os
import re
import subprocess
from pathlib import Path

work = Path(os.environ["MAJIX_INDEX_DIR"])
artifact = json.loads((work / "artifact.json").read_text())
assert artifact["name"] == "majix-os-0.1-alpha-amd64" and not artifact["expired"]
assert artifact["workflow_run"]["head_sha"] == os.environ["GITHUB_SHA"]
assert str(artifact["workflow_run"]["id"]) == os.environ["GITHUB_RUN_ID"]
assert re.fullmatch(r"sha256:[a-f0-9]{64}", artifact["digest"])
run_number = int(os.environ["GITHUB_RUN_NUMBER"])
previous = work / "previous.json"
if previous.exists():
    published = json.loads(previous.read_text())
    if published["run_number"] > run_number or subprocess.run(
        ["git", "merge-base", "--is-ancestor", published["commit"], os.environ["GITHUB_SHA"]],
        check=False,
    ).returncode != 0:
        raise SystemExit(0)
history = [line.split("\t", 1) for line in (work / "commits").read_text().splitlines()]
index = {
    "schema": 1,
    "commit": os.environ["GITHUB_SHA"],
    "run_id": int(os.environ["GITHUB_RUN_ID"]),
    "run_number": run_number,
    "version": f"0.1.0~alpha.{run_number}",
    "channel": "alpha",
    "architecture": "amd64",
    "published_at": artifact["created_at"],
    "download_size": artifact["size_in_bytes"],
    "artifact_id": artifact["id"],
    "digest": artifact["digest"],
    "expires_at": artifact["expires_at"],
    "history": history,
}
(work / "latest.json").write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n")
PY
test -s "$MAJIX_INDEX_DIR/latest.json" || exit 0
if [[ $# -eq 2 ]]; then
    bash packaging/publish-image-release.sh "$2" "$MAJIX_INDEX_DIR/latest.json"
    python3 - "$MAJIX_INDEX_DIR/latest.json" <<'PYRELEASE'
import json
import os
from pathlib import Path
import sys

path = Path(sys.argv[1])
index = json.loads(path.read_text())
base = f"https://github.com/{os.environ['GITHUB_REPOSITORY']}/releases/download/alpha.{index['run_number']}"
index["release"] = {"manifest": f"{base}/image.json", "signature": f"{base}/image.json.sig"}
path.write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n")
PYRELEASE
fi
blob=$(git hash-object -w "$MAJIX_INDEX_DIR/latest.json")
tree=$(printf '100644 blob %s\tlatest.json\n' "$blob" | git mktree)
if [[ -n "$parent" ]]; then
    parents=(-p "$parent")
else
    parents=()
fi
commit=$(git -c user.name='github-actions[bot]' \
    -c user.email='41898282+github-actions[bot]@users.noreply.github.com' \
    commit-tree "$tree" "${parents[@]}" -m "Publicar imagen validada $GITHUB_SHA")
git push origin "$commit:$channel"
