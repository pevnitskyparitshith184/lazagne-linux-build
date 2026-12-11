#!/usr/bin/env bash
# Run inside a manylinux (glibc-old) image on amd64. Invoked by build-legacy-amd64.sh.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

if [[ "$(uname -m)" != "x86_64" ]]; then
  echo "Legacy glibc build is amd64-only (x86_64)." >&2
  exit 1
fi

# manylinux2010 (CentOS 6, glibc 2.12): lowest practical floor for PyInstaller on Linux x86_64.
# manylinux2014 still links GLIBC_2.14+ and does not help hosts missing that symbol.
if command -v yum >/dev/null 2>&1; then
  yum install -y -q libsecret-devel gcc libffi-devel openssl-devel pkgconfig
elif command -v dnf >/dev/null 2>&1; then
  dnf install -y -q libsecret-devel gcc libffi-devel openssl-devel pkgconfig
else
  apt-get update -qq
  apt-get install -y -qq libsecret-1-dev gcc libffi-dev libssl-dev pkg-config
fi

# cp310 in manylinux2010 is static-linked; PyInstaller needs libpython (cp39 has it).
PYTHON_BIN=""
for candidate in \
  /opt/python/cp39-cp39/bin/python \
  /opt/python/cp38-cp38/bin/python; do
  if [[ -x "${candidate}" ]]; then
    PYTHON_BIN="${candidate}"
    break
  fi
done
if [[ -z "${PYTHON_BIN}" ]]; then
  PYTHON_BIN="$(command -v python3)"
fi

echo "Using PYTHON_BIN=${PYTHON_BIN} ($("${PYTHON_BIN}" --version 2>&1))"
echo "Container libc: $(ldd --version 2>&1 | head -1)"

cd "${ROOT}"
rm -rf .venv
export ARCH_LABEL=amd64
export BUILD_FLAVOR=legacy-glibc
export ARCHIVE_SUFFIX=legacy-glibc
export PYTHON_BIN
export REQUIREMENTS_FILE="${ROOT}/requirements-linux-legacy.txt"
export PIP_INSTALL_ARGS="--only-binary=cryptography,cffi,psutil,pycryptodome"
# PyInstaller 6.x requires shared libpython (unavailable on manylinux2010 opt Pythons).
export PYINSTALLER_SPEC="pyinstaller==5.13.2"
bash scripts/build.sh

BIN="${ROOT}/dist/amd64/laZagne"
echo "--- glibc symbols (highest 5) ---"
strings "${BIN}" | grep -E '^GLIBC_' | sort -Vu | tail -5