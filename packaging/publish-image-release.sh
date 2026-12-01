#!/usr/bin/env bash
# Called from the serialized index publisher after all build checks pass.
set -euo pipefail

image=${1:?}
index=${2:?}
fingerprint=${MAJIX_IMAGE_SIGNING_FINGERPRINT:?}
[[ "$fingerprint" =~ ^[A-F0-9]{40}$ ]]
[[ "$GITHUB_RUN_NUMBER" =~ ^[1-9][0-9]*$ ]]
tag="alpha.$GITHUB_RUN_NUMBER"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export GNUPGHOME="$work/gnupg"
install -d -m 700 "$GNUPGHOME"
printf '%s' "${MAJIX_IMAGE_SIGNING_KEY:?}" | gpg --batch --import
unset MAJIX_IMAGE_SIGNING_KEY
gpg --batch --export "$fingerprint" > "$work/keyring.gpg"
test -s "$work/keyring.gpg"
python3 packaging/prepare-image-release.py "$image" "$work/assets" "$index"
gpg --batch --local-user "$fingerprint" --digest-algo SHA256 \
    --output "$work/assets/image.json.sig" --detach-sign "$work/assets/image.json"
gpgv --keyring "$work/keyring.gpg" "$work/assets/image.json.sig" "$work/assets/image.json"

# A retry can resume an incomplete draft. A public release is only accepted
# when its manifest and all ISO asset digests match this publication.
lookup_release() {
    gh api --paginate "repos/$GITHUB_REPOSITORY/releases" \
        --jq ".[] | select(.tag_name == \"$tag\") | .id"
}
release_id=$(lookup_release)
if [[ -z "$release_id" ]]; then
    gh release create "$tag" --target "$GITHUB_SHA" --draft --prerelease \
        --title "MAJIX OS Alpha $GITHUB_RUN_NUMBER" --notes "Compilación verificada de $GITHUB_SHA."
    release_id=$(lookup_release)
fi
[[ "$release_id" =~ ^[0-9]+$ ]]
endpoint="repos/$GITHUB_REPOSITORY/releases/$release_id"
draft=$(gh api "$endpoint" --jq .draft)
if [[ "$draft" == true ]]; then
    gh release upload "$tag" "$work/assets/"* --clobber
fi
gh api "$endpoint" > "$work/release.json"
signature_id=$(python3 - "$work" <<'PYVERIFY'
import hashlib
import json
from pathlib import Path
import sys

work = Path(sys.argv[1])
release = json.loads((work / "release.json").read_text())
manifest_path = work / "assets/image.json"
manifest = json.loads(manifest_path.read_text())
assets = {asset["name"]: asset for asset in release["assets"]}
expected = {part["name"]: part["sha256"] for part in manifest["parts"]}
expected["image.json"] = hashlib.sha256(manifest_path.read_bytes()).hexdigest()
for name, digest in expected.items():
    if assets[name]["state"] != "uploaded" or assets[name]["digest"] != f"sha256:{digest}":
        raise SystemExit(f"El archivo remoto no coincide: {name}")
if assets["image.json.sig"]["state"] != "uploaded":
    raise SystemExit("Falta la firma remota")
print(int(assets["image.json.sig"]["id"]))
PYVERIFY
)
gh api -H 'Accept: application/octet-stream' \
    "repos/$GITHUB_REPOSITORY/releases/assets/$signature_id" > "$work/remote.sig"
gpgv --keyring "$work/keyring.gpg" "$work/remote.sig" "$work/assets/image.json"
if [[ "$draft" == true ]]; then
    gh release edit "$tag" --draft=false
fi
