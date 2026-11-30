"""Exercise slot publication with a disposable archive and filesystem."""
import hashlib
from pathlib import Path
from runpy import run_path
import tempfile
from zipfile import ZipFile

checker = run_path(str(Path(__file__).resolve().parents[1] / "bin/majix-stage-update"))
stage = checker["stage"]
image_name = checker["IMAGE"]


def checksum(data):
    return hashlib.sha256(data).hexdigest()


with tempfile.TemporaryDirectory() as temp:
    base = Path(temp)
    archive = base / "artifact.zip"
    directory = base / "slots"
    directory.mkdir()
    fixture = b"portable-image-fixture"
    with ZipFile(archive, "w") as package:
        package.writestr(image_name, fixture)
        package.writestr("SHA256SUMS", f"{checksum(fixture)}  {image_name}\n")
    digest = checksum(archive.read_bytes())
    target = stage(archive, directory, "A", digest)
    assert target.read_bytes() == fixture

    for slot, expected in (("A", digest), ("B", "0" * 64)):
        try:
            stage(archive, directory, slot, expected)
        except ValueError:
            pass
        else:
            raise AssertionError("Se aceptó una ranura ocupada o un ZIP alterado")
    assert sorted(path.name for path in directory.iterdir()) == ["slot-A.iso"]
    assert target.read_bytes() == fixture

    with ZipFile(archive, "w") as package:
        package.writestr(image_name, fixture + b"-changed")
        package.writestr("SHA256SUMS", f"{checksum(fixture)}  {image_name}\n")
    try:
        stage(archive, directory, "B", checksum(archive.read_bytes()))
    except ValueError:
        pass
    else:
        raise AssertionError("Se aceptó una ISO que contradice el manifiesto")
    assert sorted(path.name for path in directory.iterdir()) == ["slot-A.iso"]

print("Ranuras MAJIX: escritura verificada, sin sobrescritura ni archivos parciales")
