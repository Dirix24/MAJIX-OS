#!/bin/sh
set -eu

source_dir=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
fixture=$(mktemp -d)
export GNUPGHOME="$fixture/gnupg"
trap 'gpgconf --kill gpg-agent; rm -rf -- "$fixture"' EXIT
mkdir -m 0700 "$GNUPGHOME"
gpg --batch --passphrase '' --quick-generate-key 'MAJIX CI test' ed25519 sign 1d
key=$(gpg --batch --with-colons --list-secret-keys | awk -F: '$1 == "fpr" {print $10; exit}')
gpg --batch --export "$key" > "$fixture/keyring.gpg"

archive="$fixture/archive"
"$source_dir/packaging/build-components.sh" "$archive/pool/main" 0.1.0~alpha2
for version in 1 2; do
    sh "$source_dir/packaging/build-keyring.sh" "$archive/pool/main" "$version" "$fixture/keyring.gpg"
done
"$source_dir/packaging/sign-archive.sh" "$archive" developer "$key"
grep -Fx 'Acquire-By-Hash: yes' "$archive/dists/developer/Release"
index="$archive/dists/developer/main/binary-amd64"
digest=$(sha256sum "$index/Packages.gz")
cmp "$index/Packages.gz" "$index/by-hash/SHA256/${digest%% *}"
gpgv --keyring "$fixture/keyring.gpg" "$archive/dists/developer/InRelease"
mkdir -p "$fixture/empty-config" "$fixture/lists/partial" "$fixture/cache/archives/partial" "$fixture/download"
cat > "$fixture/status" <<'STATUS'
Package: majix-keyring
Status: install ok installed
Architecture: all
Version: 1
Description: Test keyring

STATUS
printf 'Dir::Etc::Parts "-";
Dir::Etc::Main "-";
' > "$fixture/apt.conf"
printf 'deb [arch=amd64 signed-by=%s] file:%s developer main\n' "$fixture/keyring.gpg" "$archive" > "$fixture/majix.list"

apt_local() {
    APT_CONFIG="$fixture/apt.conf" apt-get -o APT::Architecture=amd64 -o APT::Sandbox::User="$(id -un)" \
        -o Dir::Etc::sourcelist="$fixture/majix.list" -o Dir::Etc::sourceparts=- \
        -o Dir::State::status="$fixture/status" -o Dir::State::lists="$fixture/lists" \
        -o Dir::Cache="$fixture/cache" -o Debug::NoLocking=true -o APT::Update::Error-Mode=any "$@"
}
apt_local update
LC_ALL=C apt_local --simulate --no-remove --only-upgrade install majix-keyring |
    grep -F 'Inst majix-keyring [1] (2 '
cd "$fixture/download"
apt_local download majix-desktop=0.1.0~alpha2
cmp ./majix-desktop_*.deb "$archive"/pool/main/majix-desktop_*.deb
dpkg-deb -x ./*.deb extracted
test -x extracted/usr/bin/majix-storage
test -x extracted/usr/bin/majix-update
test -x extracted/usr/bin/majix-control
test -x extracted/usr/bin/majix-studio
grep -Fx 'Exec=majix-session' extracted/etc/xdg/autostart/majix-session.desktop

apt_local download majix-keyring=1 majix-keyring=2
dpkg-deb -x majix-keyring_2_all.deb keyring
cmp keyring/usr/share/keyrings/majix-archive-keyring.gpg "$fixture/keyring.gpg"
root="$fixture/root"
mkdir -p "$root/var/lib/dpkg"
PATH="$PATH:/usr/sbin:/sbin" dpkg --root="$root" --force-not-root -i majix-keyring_1_all.deb majix-keyring_2_all.deb
test "$(dpkg-query --admindir="$root/var/lib/dpkg" -W -f='${Version}' majix-keyring)" = 2
cmp "$root/usr/share/keyrings/majix-archive-keyring.gpg" "$fixture/keyring.gpg"
rm -- ./*.deb
printf 'alterado\n' > "$archive/pool/main/majix-desktop_0.1.0~alpha2_all.deb"
if apt_local download majix-desktop=0.1.0~alpha2; then
    printf '%s\n' 'APT aceptó un paquete manipulado' >&2
    exit 1
fi

sed -i 's/Origin: MAJIX/Origin: Alterado/' "$archive/dists/developer/InRelease"
if gpgv --keyring "$fixture/keyring.gpg" "$archive/dists/developer/InRelease"; then
    printf '%s\n' 'GPG aceptó metadatos manipulados' >&2
    exit 1
fi
