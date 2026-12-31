"""Build the installable ZIP from just the addon's manifest and runtime files."""
from pathlib import Path
import re
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parent
addon = ROOT / "FeralPilot"
toc = addon / "FeralPilot.toc"
lines = toc.read_text(encoding="utf-8").splitlines()
version, = [x.split(":", 1)[1].strip() for x in lines if x.startswith("## Version:")]
if not re.fullmatch(r"[0-9]+(?:\.[0-9]+){2}(?:-[a-z]+\.[0-9]+)?", version):
    raise ValueError("Unexpected TOC version")
units = [x.strip() for x in lines if x.strip() and not x.startswith("#")]
if not units or any(not re.fullmatch(r"[A-Za-z0-9_]+\.lua", x) for x in units):
    raise ValueError("Expected Lua module filenames only")
names = [toc.name, "Bindings.xml", *units]
if len(names) != len(set(names)):
    raise ValueError("Duplicate module")
payload = {}
for name in names:
    path = addon / name
    if path.is_symlink() or not path.is_file():
        raise ValueError(f"Missing file or symlink: {name}")
    payload[f"{addon.name}/{name}"] = path.read_bytes()

out = ROOT / "dist" / f"{addon.name}-{version}.zip"
out.parent.mkdir(exist_ok=True)
with ZipFile(out, "w") as z:
    for name, data in payload.items():
        info = ZipInfo(name, date_time=(2020, 1, 1, 0, 0, 0))
        info.create_system = 3
        info.external_attr = 0o100644 << 16
        z.writestr(info, data, compress_type=ZIP_DEFLATED, compresslevel=9)
with ZipFile(out) as z:
    if z.testzip() or z.namelist() != list(payload) or any(z.read(k) != v for k, v in payload.items()):
        raise ValueError("ZIP verification failed")
print(out.relative_to(ROOT))
