# feax-gmsh

[Gmsh](https://gmsh.info) wheels for platforms the official `gmsh` package on PyPI has
none for, starting with **Linux on ARM (aarch64)**: NVIDIA DGX Spark / GB10, Jetson,
AWS Graviton.

`feax-gmsh` provides the same `gmsh` Python module as the official wheels, with two
differences:

- no GUI (built without FLTK), so no X11 or OpenGL libraries are needed; it runs on
  servers and in containers as is;
- OpenCASCADE (STEP/IGES/BREP import, the OCC geometry kernel) is linked in statically.

Install it **instead of** `gmsh`, not next to it (both provide `gmsh.py`).

## Install

The wheels are attached to the [releases](https://github.com/Naruki-Ichihara/feax-gmsh/releases),
not uploaded to PyPI:

```bash
pip install feax-gmsh --find-links https://github.com/Naruki-Ichihara/feax-gmsh/releases/expanded_assets/v5.0.0
# or
uv pip install feax-gmsh --find-links https://github.com/Naruki-Ichihara/feax-gmsh/releases/expanded_assets/v5.0.0
```

```python
import gmsh
gmsh.initialize()
print(gmsh.option.getString("General.Version"))
```

In a package that needs gmsh everywhere, pick the wheel by platform:

```toml
dependencies = [
  "gmsh>=4.12; sys_platform != 'linux' or platform_machine != 'aarch64'",
  "feax-gmsh>=5.0; sys_platform == 'linux' and platform_machine == 'aarch64'",
]
```

## Versions

The version follows gmsh's (feax-gmsh 5.0.0 is gmsh 5.0.0). OpenCASCADE: 7.8.1.

| Wheel | Built on | Runs on |
|---|---|---|
| `manylinux_2_39_aarch64` | Ubuntu 24.04 | glibc 2.39 or newer (Ubuntu 24.04, DGX OS 7) |

## Build

```bash
./build.sh            # wheels/feax_gmsh-<version>-...whl, about 30 min on 16 cores
GMSH_VERSION=5.0.0 OCCT_TAG=V7_8_1 JOBS=16 ./build.sh
```

Needs cmake, a C++ compiler, curl and [uv](https://docs.astral.sh/uv/).
`build.sh` downloads the sources, builds OpenCASCADE (static, modelling and data
exchange only) and the gmsh SDK (shared library, no GUI), packs them like the
official wheels (`make_wheel.py`) and tags the result with
[auditwheel](https://github.com/pypa/auditwheel).

## License

gmsh is GPL-2.0-or-later; OpenCASCADE is LGPL-2.1 with the Open CASCADE exception.
The wheels carry both license texts (`share/doc/gmsh`). Their sources are the
upstream releases that `build.sh` downloads:
`https://gmsh.info/src/gmsh-<version>-source.tgz` and
`https://github.com/Open-Cascade-SAS/OCCT/archive/refs/tags/<tag>.tar.gz`.
The build scripts in this repository are GPL-2.0-or-later (`LICENSE`).

This is not an official gmsh distribution. If gmsh starts publishing these wheels,
use those.
