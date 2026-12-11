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

# manylinux2010 /opt/python builds are static-only; PyInstaller needs libpython.so.
# Astral python-build-standalone ships a shared libpython on an older glibc baseline.
STANDALONE_PY_DIR="${ROOT}/.legacy-standalone-python"
STANDALONE_TARBALL_URL="${STANDALONE_PY_URL:-https://github.com/astral-sh/python-build-standalone/releases/download/20241016/cpython-3.9.20%2B20241016-x86_64-unknown-linux-gnu-install_only.tar.gz}"

if [[ ! -x "${STANDALONE_PY_DIR}/bin/python3" ]]; then
  rm -rf "${STANDALONE_PY_DIR}"
  mkdir -p "${STANDALONE_PY_DIR}"
  curl -fsSL "${STANDALONE_TARBALL_URL}" | tar -xz -C "${STANDALONE_PY_DIR}" --strip-components=1
fi

PYTHON_BIN="${STANDALONE_PY_DIR}/bin/python3"
export LD_LIBRARY_PATH="${STANDALONE_PY_DIR}/lib:${LD_LIBRARY_PATH:-}"

echo "Using PYTHON_BIN=${PYTHON_BIN} ($("${PYTHON_BIN}" --version 2>&1))"
echo "LD_LIBRARY_PATH=${LD_LIBRARY_PATH}"
echo "Container libc: $(ldd --version 2>&1 | head -1)"
ls -la "${STANDALONE_PY_DIR}/lib"/libpython* 2>/dev/null || true

cd "${ROOT}"
rm -rf .venv
export ARCH_LABEL=amd64
export BUILD_FLAVOR=legacy-glibc
export ARCHIVE_SUFFIX=legacy-glibc
export PYTHON_BIN
export REQUIREMENTS_FILE="${ROOT}/requirements-linux-legacy.txt"
export PIP_INSTALL_ARGS="--only-binary=cryptography,cffi,psutil,pycryptodome"
export PYINSTALLER_SPEC="pyinstaller==6.3.0"
bash scripts/build.sh

BIN="${ROOT}/dist/amd64/laZagne"
echo "--- glibc symbols (highest 5) ---"
strings "${BIN}" | grep -E '^GLIBC_' | sort -Vu | tail -5