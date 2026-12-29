#!/usr/bin/env bash
# Build feax-gmsh: a gmsh wheel for platforms PyPI's gmsh has none for (Linux aarch64: DGX Spark, Jetson,
# Graviton). Same layout as the official wheels (gmsh.py + lib/libgmsh.so.X.Y), so
# `import gmsh` works the same; differences: no GUI (FLTK) and no X11 dependency,
# OpenCASCADE linked in statically. auditwheel then bundles what is left (libgomp)
# and tags it manylinux for the glibc of the build machine.
#
#   ./build.sh [OUT_DIR]      (default: wheels/)
#
# Needs cmake, a C++ compiler, curl and uv. Takes ~30 min on 16 cores (mostly OCCT).
# Sources: gmsh (GPL-2.0-or-later, https://gmsh.info), OCCT (LGPL-2.1 with exception,
# https://github.com/Open-Cascade-SAS/OCCT): the URLs below are the sources of the wheel.
set -euo pipefail

GMSH_VERSION=${GMSH_VERSION:-5.0.0}
OCCT_TAG=${OCCT_TAG:-V7_8_1}
JOBS=${JOBS:-$(nproc)}
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=$(realpath -m "${1:-$HERE/wheels}")
WORK=${WORK:-$HERE/work}
mkdir -p "$WORK" "$OUT"
cd "$WORK"

echo "== sources"
[ -f gmsh.tgz ] || curl -fL -o gmsh.tgz "https://gmsh.info/src/gmsh-${GMSH_VERSION}-source.tgz"
[ -f occt.tgz ] || curl -fL -o occt.tgz "https://github.com/Open-Cascade-SAS/OCCT/archive/refs/tags/${OCCT_TAG}.tar.gz"
[ -d gmsh-src ] || { mkdir gmsh-src && tar -xzf gmsh.tgz -C gmsh-src --strip-components=1; }
[ -d occt-src ] || { mkdir occt-src && tar -xzf occt.tgz -C occt-src --strip-components=1; }

echo "== OCCT (static, modelling and data exchange only)"
if [ ! -f occt-install/.done ]; then
  cmake -S occt-src -B occt-build -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DCMAKE_INSTALL_PREFIX="$WORK/occt-install" \
    -DBUILD_LIBRARY_TYPE=Static -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
    -DBUILD_MODULE_Draw=OFF -DBUILD_MODULE_DETools=OFF -DBUILD_MODULE_Visualization=OFF -DBUILD_MODULE_ApplicationFramework=OFF \
    -DBUILD_MODULE_DataExchange=ON -DBUILD_MODULE_ModelingAlgorithms=ON -DBUILD_MODULE_ModelingData=ON \
    -DBUILD_DOC_Overview=OFF -DBUILD_SAMPLES_QT=OFF -DUSE_FREETYPE=OFF -DUSE_TK=OFF -DUSE_OPENGL=OFF -DUSE_XLIB=OFF
  cmake --build occt-build -j "$JOBS"
  cmake --install occt-build
  touch occt-install/.done
fi

echo "== gmsh SDK (shared library, no GUI)"
if [ ! -f gmsh-install/.done ]; then
  cmake -S gmsh-src -B gmsh-build -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DCMAKE_INSTALL_PREFIX="$WORK/gmsh-install" \
    -DCMAKE_PREFIX_PATH="$WORK/occt-install" -DENABLE_BUILD_DYNAMIC=ON -DENABLE_BUILD_SHARED=OFF \
    -DENABLE_FLTK=OFF -DENABLE_OCC=ON -DENABLE_OCC_STATIC=ON -DENABLE_OCC_CAF=OFF \
    -DENABLE_PETSC=OFF -DENABLE_SLEPC=OFF -DENABLE_MPI=OFF -DENABLE_MED=OFF -DENABLE_CGNS=OFF \
    -DENABLE_OPENMP=ON -DENABLE_OS_SPECIFIC_INSTALL=OFF -DENABLE_PRIVATE_API=OFF -DENABLE_TESTS=OFF \
    -DGMSH_RELEASE=1
  cmake --build gmsh-build -j "$JOBS"
  cmake --install gmsh-build
  touch gmsh-install/.done
fi

echo "== wheel"
# libgmsh finds its OpenMP runtime next to itself
LIB=$(ls "$WORK"/gmsh-install/lib/libgmsh.so.* | grep -v '\.so\.[0-9]*\.[0-9]*\.[0-9]' | head -1)
uvx patchelf --set-rpath '$ORIGIN' "$(readlink -f "$LIB")"
GOMP=$(readlink -f "$(${CXX:-g++} -print-file-name=libgomp.so.1)")
rm -rf "$WORK/raw" "$WORK/repaired"
uv run --no-project --python 3.12 python "$HERE/make_wheel.py" "$WORK/gmsh-install" "$GMSH_VERSION" "$WORK/raw" "$WORK/occt-src" "$GOMP"
# auditwheel only checks the remaining dependencies and sets the manylinux tag
uvx --from auditwheel --with patchelf auditwheel repair --exclude libgomp.so.1 -w "$WORK/repaired" "$WORK"/raw/feax_gmsh-"$GMSH_VERSION"-*.whl
cp "$WORK"/repaired/*.whl "$OUT/"
ls -la "$OUT"
