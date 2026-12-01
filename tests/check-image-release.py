"""Verify numbered assets, reconstruction, and OpenPGP tamper rejection."""
import hashlib
import json
from pathlib import Path
from runpy import run_path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
prepare = run_path(str(root / "packaging/prepare-image-release.py"))["prepare"]
payload = b"MAJIX-boot-fixture"
index = {
    "run_number": 6,
    "version": "0.1.0~alpha.6",
    "commit": "a" * 40,
    "history": [["a" * 40, "Nueva compilación"]],
    "published_at": "2026-01-01T00:00:00Z",
}
with tempfile.TemporaryDirectory() as temp:
    directory = Path(temp)
    image = directory / "fixture.iso"
    image.write_bytes(payload)
    assets = directory / "assets"
    single = prepare(image, directory / "single", index, 100)
    assert single["parts"] == [single["image"]]
    manifest = prepare(image, assets, index, 7)
    assert manifest["tag"] == "alpha.6"
    assert manifest["history"] == index["history"]
    parts = manifest["parts"]
    assert [part["size"] for part in parts] == [7, 7, len(payload) - 14]
    chunks = [(assets / part["name"]).read_bytes() for part in parts]
    assert b"".join(chunks) == payload
    for part, chunk in zip(parts, chunks, strict=True):
        assert part["sha256"] == hashlib.sha256(chunk).hexdigest()
    assert manifest["image"]["sha256"] == hashlib.sha256(payload).hexdigest()

    manifest_path = assets / "image.json"
    assert json.loads(manifest_path.read_text()) == manifest
    home = directory / "gnupg"
    home.mkdir(mode=0o700)
    gpg = ["gpg", "--homedir", str(home), "--batch", "--pinentry-mode", "loopback", "--passphrase", ""]
    identity = "MAJIX fixture <fixture@example.invalid>"
    subprocess.run([*gpg, "--quick-generate-key", identity, "ed25519", "sign", "0"], check=True)
    keyring = directory / "trusted.gpg"
    with keyring.open("wb") as file:
        subprocess.run([*gpg, "--export", identity], stdout=file, check=True)
    sig = assets / "image.json.sig"
    subprocess.run([*gpg, "--local-user", identity, "--digest-algo", "SHA256",
                    "--output", str(sig), "--detach-sign", str(manifest_path)], check=True)
    check_signature = ["gpgv", "--keyring", str(keyring), str(sig), str(manifest_path)]
    subprocess.run(check_signature, check=True)
    manifest_path.write_bytes(manifest_path.read_bytes().replace(b"alpha.6", b"alpha.7"))
    assert subprocess.run(check_signature, check=False, capture_output=True).returncode != 0

print("Publicación MAJIX: partes, reconstrucción, hashes y firma comprobados")
