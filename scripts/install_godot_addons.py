"""Install the pinned Godot add-ons used by local builds and CI."""

from hashlib import sha256
from pathlib import Path, PurePosixPath
from shutil import copyfileobj
from tempfile import gettempdir
from urllib.request import Request, urlopen
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
PACKAGES = (
    (
        "sf-gdunit-6.2.3.zip",
        "https://codeload.github.com/godot-gdunit-labs/gdUnit4/zip/refs/tags/v6.2.3",
        "8fb1a298af110be6d73067af66132bf036049deb6d5929d4a16756e18d2228bb",
        "gdUnit4-6.2.3/addons/gdUnit4",
        "gdUnit4",
    ),
    (
        "sf-sqlite-4.8.zip",
        "https://github.com/2shady4u/godot-sqlite/releases/download/v4.8/addons.zip",
        "f81531b5b9f1d4f422e9f882c409701adf197a17f894ca65ee2fa25759c25270",
        "addons/godot-sqlite",
        "godot-sqlite",
    ),
)


def checksum(path: Path) -> str:
    with path.open("rb") as stream:
        digest = sha256()
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
        return digest.hexdigest()


def install(filename: str, url: str, expected: str, prefix: str, addon: str) -> None:
    target = ROOT / "addons" / addon
    marker = target / ".installed-sha256"
    if marker.is_file() and marker.read_text(encoding="ascii") == expected:
        print(f"{addon} is already installed")
        return

    archive_path = Path(gettempdir()) / filename
    if not archive_path.is_file() or checksum(archive_path) != expected:
        request = Request(url, headers={"User-Agent": "Safety-First-Godot-Setup"})
        with urlopen(request, timeout=60) as source, archive_path.open("wb") as output:
            copyfileobj(source, output)
    if checksum(archive_path) != expected:
        raise ValueError(f"Unexpected SHA-256 for {filename}")

    with ZipFile(archive_path) as archive:
        for member in archive.infolist():
            if member.is_dir() or not member.filename.startswith(prefix + "/"):
                continue
            relative = PurePosixPath(member.filename).relative_to(prefix)
            if ".." in relative.parts:
                raise ValueError(f"Invalid archive path: {member.filename}")
            output_path = target.joinpath(*relative.parts)
            output_path.parent.mkdir(parents=True, exist_ok=True)
            with archive.open(member) as source, output_path.open("wb") as output:
                copyfileobj(source, output)
    marker.write_text(expected, encoding="ascii")
    print(f"Installed {addon}")


if __name__ == "__main__":
    for package in PACKAGES:
        install(*package)
