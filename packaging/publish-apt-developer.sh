#!/usr/bin/env bash
# Publish one fast-forward commit on the existing GitHub Pages branch.
set -euo pipefail

[[ "$GITHUB_REF" == refs/heads/main ]]
[[ "${FINGERPRINT:?}" =~ ^[A-F0-9]{40}$ ]]
[[ "$GITHUB_RUN_NUMBER" =~ ^[1-9][0-9]*$ ]]
root=$(git rev-parse --show-toplevel)
trusted="$root/packaging/majix-archive-keyring.gpg"
test -s "$trusted"
work=$(mktemp -d)
cleanup() {
    git worktree remove --force "$work/pages" >/dev/null 2>&1 || true
    rm -rf -- "$work"
}
trap cleanup EXIT
git fetch origin refs/heads/gh-pages
git worktree add --detach "$work/pages" FETCH_HEAD
archive="$work/pages/apt"
mkdir -p "$archive/pool/main"
marker="$archive/developer-commit"
previous=
if [[ -f "$marker" ]]; then
    previous=$(cat "$marker")
    [[ "$previous" =~ ^[a-f0-9]{40}$ ]]
    # A queued or manually rerun workflow must not replace a newer snapshot.
    git merge-base --is-ancestor "$previous" HEAD || exit 0
fi
version="0.1.1~dev.$GITHUB_RUN_NUMBER"
if [[ -z "$previous" ]] || ! git diff --quiet "$previous" HEAD -- \
    bin developer branding config packaging/build-components.sh LICENSE; then
    sh packaging/build-components.sh "$archive/pool/main" "$version"
fi
if [[ -z "$previous" ]] || ! git diff --quiet "$previous" HEAD -- \
    packaging/majix-archive-keyring.gpg packaging/build-keyring.sh; then
    sh packaging/build-keyring.sh "$archive/pool/main" "$version" "$trusted"
fi
if [[ "$previous" != "$(git rev-parse HEAD)" ]]; then
    mkdir -p "$archive/changes"
    if [[ -n "$previous" ]]; then
        git log --format='%h %s' "$previous"..HEAD > "$archive/changes/$version.txt"
    else
        git log -1 --format='%h %s' HEAD > "$archive/changes/$version.txt"
    fi
fi
git rev-parse HEAD > "$marker"

export GNUPGHOME="$work/gnupg"
install -d -m 700 "$GNUPGHOME"
printf '%s' "${SIGNING_KEY:?}" | gpg --batch --import
unset SIGNING_KEY
sh packaging/sign-archive.sh "$archive" developer "$FINGERPRINT"
gpgv --keyring "$trusted" "$archive/dists/developer/InRelease"

# The old branch remains visible if signing, validation or the push fails.
git -C "$work/pages" add -- apt
if ! git -C "$work/pages" diff --cached --quiet; then
    git -C "$work/pages" -c user.name='github-actions[bot]' \
        -c user.email='41898282+github-actions[bot]@users.noreply.github.com' \
        commit -m "Actualizar archivo APT developer desde $(git rev-parse --short HEAD)"
    git -C "$work/pages" push origin HEAD:refs/heads/gh-pages
fi
if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
    digest=$(sha256sum "$archive/dists/developer/InRelease")
    printf 'index_sha256=%s\n' "${digest%% *}" >> "$GITHUB_OUTPUT"
fi
