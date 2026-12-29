"""Pack a gmsh SDK install into the feax-gmsh wheel, laid out like the official gmsh ones.

feax-gmsh is gmsh for platforms PyPI's gmsh has no wheel for; it provides the same
`gmsh` module, so install either it or gmsh, not both.

    python make_wheel.py <gmsh-install> <version> <out-dir> [<occt-src> [<libgomp.so.1>]]

gmsh.py goes to the top level; libgmsh.so.X.Y to <name>.data/data/lib, which pip
installs as <prefix>/lib, where gmsh.py looks for it. The tag is linux_<arch>;
auditwheel turns it into a manylinux tag.
"""

import base64
import hashlib
import platform
import sys
import zipfile
from pathlib import Path

inst, version, out = Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3])
major_minor = ".".join(version.split(".")[:2])
lib = next(p for p in (inst / "lib").glob(f"libgmsh.so.{major_minor}*") if not p.is_symlink())
api = next((inst / "lib").glob("gmsh.py"), None) or next(inst.rglob("gmsh.py"))
docs = inst / "share" / "doc" / "gmsh"
occt_license = sorted(Path(sys.argv[4]).glob("*LGPL*")) + sorted(Path(sys.argv[4]).glob("OCCT_LGPL_EXCEPTION*")) if len(sys.argv) > 4 else []

name = f"feax_gmsh-{version}"
data = f"{name}.data/data"
tag = f"py2.py3-none-linux_{platform.machine()}"
files = {
    "gmsh.py": api.read_bytes(),
    f"{data}/lib/libgmsh.so.{major_minor}": lib.read_bytes(),
}
# OpenMP runtime next to libgmsh (whose rpath is $ORIGIN): pip puts both in <prefix>/lib,
# where auditwheel's own grafting (into site-packages) would not be found
gomp = Path(sys.argv[5]) if len(sys.argv) > 5 else None
if gomp:
    files[f"{data}/lib/libgomp.so.1"] = gomp.read_bytes()
for doc in ("LICENSE.txt", "CREDITS.txt", "README.txt"):
    if (docs / doc).exists():
        files[f"{data}/share/doc/gmsh/{doc}"] = (docs / doc).read_bytes()
for lic in dict.fromkeys(occt_license):  # OpenCASCADE is linked in
    files[f"{data}/share/doc/gmsh/opencascade/{lic.name}"] = lic.read_bytes()
dist = f"{name}.dist-info"
files[f"{dist}/METADATA"] = (
    "Metadata-Version: 2.1\n"
    f"Name: feax-gmsh\nVersion: {version}\n"
    "Summary: Gmsh (https://gmsh.info) built without the GUI, for platforms without an official wheel; provides the gmsh module\n"
    "Home-page: https://github.com/Naruki-Ichihara/feax-gmsh\n"
    "License: GPL-2.0-or-later (gmsh); OpenCASCADE linked in: LGPL-2.1 with exception\n"
).encode()
files[f"{dist}/WHEEL"] = f"Wheel-Version: 1.0\nGenerator: feax-gmsh make_wheel.py\nRoot-Is-Purelib: false\nTag: {tag}\n".encode()

record = []
for path, blob in files.items():
    digest = base64.urlsafe_b64encode(hashlib.sha256(blob).digest()).rstrip(b"=").decode()
    record.append(f"{path},sha256={digest},{len(blob)}")
record.append(f"{dist}/RECORD,,")
files[f"{dist}/RECORD"] = ("\n".join(record) + "\n").encode()

out.mkdir(parents=True, exist_ok=True)
whl = out / f"{name}-{tag}.whl"
with zipfile.ZipFile(whl, "w", zipfile.ZIP_DEFLATED) as z:
    for path, blob in files.items():
        info = zipfile.ZipInfo(path, date_time=(2026, 1, 1, 0, 0, 0))
        info.external_attr = (0o755 if ".so." in path else 0o644) << 16
        info.compress_type = zipfile.ZIP_DEFLATED
        z.writestr(info, blob)
print(whl)
