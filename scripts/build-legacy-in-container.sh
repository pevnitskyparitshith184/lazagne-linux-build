#!/usr/bin/env bash
# Run inside a manylinux (old glibc) image on amd64. Invoked by build-legacy-amd64.sh.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

if [[ "$(uname -m)" != "x86_64" ]]; then
  echo "Legacy glibc build is amd64-only (x86_64)." >&2
  exit 1
fi

if command -v yum >/dev/null 2>&1; then
  yum install -y -q libsecret-devel gcc libffi-devel openssl-devel pkgconfig
elif command -v dnf >/dev/null 2>&1; then
  dnf install -y -q libsecret-devel gcc libffi-devel openssl-devel pkgconfig
else
  apt-get update -qq
  apt-get install -y -qq libsecret-1-dev gcc libffi-dev libssl-dev pkg-config
fi

# manylinux2014 (CentOS 7, glibc 2.17): practical legacy floor for PyInstaller + shared libpython.
# manylinux2010 opt Pythons are static-only; pre-GLIBC_2.14 targets need a custom image (see docker/README.md).
PYTHON_BIN=""
for candidate in \
  /opt/python/cp39-cp39/bin/python \
  /opt/python/cp310-cp310/bin/python \
  /opt/python/cp311-cp311/bin/python; do
  if [[ -x "${candidate}" ]]; then
    PYTHON_BIN="${candidate}"
    break
  fi
done
if [[ -z "${PYTHON_BIN}" ]]; then
  echo "No /opt/python cp39+ interpreter found in legacy build image." >&2
  exit 1
fi

PY_ROOT="$(cd "$(dirname "${PYTHON_BIN}")/.." && pwd)"
export LD_LIBRARY_PATH="${PY_ROOT}/lib:${LD_LIBRARY_PATH:-}"

echo "Using PYTHON_BIN=${PYTHON_BIN} ($("${PYTHON_BIN}" --version 2>&1))"
echo "Container libc: $(ldd --version 2>&1 | head -1)"
ls -la "${PY_ROOT}/lib"/libpython* 2>/dev/null || true

cd "${ROOT}"
rm -rf .venv .legacy-standalone-python
export ARCH_LABEL=amd64
export BUILD_FLAVOR=legacy-glibc
export ARCHIVE_SUFFIX=legacy-glibc
export PYTHON_BIN
export REQUIREMENTS_FILE="${ROOT}/requirements-linux-legacy.txt"
export PIP_INSTALL_ARGS="--only-binary=cryptography,cffi,psutil,pycryptodome"
export PYINSTALLER_SPEC="pyinstaller==5.13.2"
bash scripts/build.sh

BIN="${ROOT}/dist/amd64/laZagne"
echo "--- glibc symbols (highest 5) ---"
strings "${BIN}" | grep -E '^GLIBC_' | sort -Vu | tail -5