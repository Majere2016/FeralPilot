"""Run from the repository root. Python 3 with lupa or a Lua 5.1 interpreter."""
from pathlib import Path
from xml.etree import ElementTree
import shutil
import subprocess

root = Path("FeralPilot")
manifest = (root / "FeralPilot.toc").read_text().splitlines()
units = [line for line in manifest if line.endswith(".lua")]
assert set(units) == {p.name for p in root.glob("*.lua")}
bindings = ElementTree.parse(root / "Bindings.xml").getroot()
names = [b.attrib["name"] for b in bindings]
assert len(names) == len(set(names)) == 15
assert sum("header" in b.attrib for b in bindings) == 1
assert {n.split(":")[0] for n in names if n.startswith("CLICK ")} == {
    "CLICK FeralPilot_" + k for k in
    "cat prowl attack chain rake claw shred rip bite rejuv regrowth touch".split()
}
print("Manifest and binding checks passed.", flush=True)
lua = shutil.which("lua5.1")
for f in sorted(Path("tests").glob("*.lua")):
    if lua:
        subprocess.run([lua, str(f)], check=True)
    else:
        from lupa.lua51 import LuaRuntime
        LuaRuntime().execute(f.read_text())
