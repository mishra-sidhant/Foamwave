"""Build the runtime addon ZIP from a checkout, including Godot import settings."""
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
ADDON = ROOT / "addons" / "foamwave"
OUTPUT = ROOT / "dist" / "foamwave-addon.zip"


def build():
    OUTPUT.parent.mkdir(exist_ok=True)
    temp = OUTPUT.with_suffix(".partial")
    with ZipFile(temp, "w") as bundle:
        for path in sorted(ADDON.rglob("*")):
            if not path.is_file() or any(part.startswith(".") for part in path.relative_to(ADDON).parts):
                continue
            name = path.relative_to(ROOT).as_posix()
            entry = ZipInfo(name, date_time=(2026, 1, 1, 0, 0, 0))
            entry.create_system = 3
            entry.external_attr = 0o100644 << 16
            data = path.read_bytes()
            if path.suffix != ".png":
                data = data.replace(b"\r\n", b"\n")
            bundle.writestr(entry, data, compress_type=ZIP_DEFLATED, compresslevel=9)
    temp.replace(OUTPUT)
    print(f"{OUTPUT.name}  {OUTPUT.stat().st_size:,} bytes")


if __name__ == "__main__":
    build()
