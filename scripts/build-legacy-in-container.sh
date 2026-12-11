#!/usr/bin/env bash
# Run inside a manylinux (old glibc) image on amd64. Invoked by build-legacy-amd64.sh.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

if [[ "$(uname -m)" != "x86_64" ]]; then
  echo "Legacy glibc build is amd64-only (x86_64)." >&2
  exit 1
fi

if command -v yum >/dev/null 2>&1; then
  yum install -y -q libsecret-devel gcc libffi-devel openssl-devel pkgconfig \
    zlib-devel bzip2-devel readline-devel sqlite-devel xz-devel
elif command -v dnf >/dev/null 2>&1; then
  dnf install -y -q libsecret-devel gcc libffi-devel openssl-devel pkgconfig \
    zlib-devel bzip2-devel readline-devel sqlite-devel xz-devel
else
  apt-get update -qq
  apt-get install -y -qq libsecret-1-dev gcc libffi-dev libssl-dev pkg-config \
    zlib1g-dev libbz2-dev libreadline-dev libsqlite3-dev liblzma-dev
fi

# /opt/python in manylinux images is static-only; build shared libpython on CentOS 7 toolchain (glibc 2.17).
LEGACY_PY_PREFIX="${ROOT}/.cache/legacy-python39"
PY_SOURCE_VERSION="${LEGACY_PY_SOURCE_VERSION:-3.9.18}"

if [[ ! -x "${LEGACY_PY_PREFIX}/bin/python3" ]]; then
  rm -rf "${LEGACY_PY_PREFIX}"
  mkdir -p "${ROOT}/.cache"
  curl -fsSL "https://www.python.org/ftp/python/${PY_SOURCE_VERSION}/Python-${PY_SOURCE_VERSION}.tgz" \
    -o "/tmp/Python-${PY_SOURCE_VERSION}.tgz"
  rm -rf "/tmp/Python-${PY_SOURCE_VERSION}"
  tar -xzf "/tmp/Python-${PY_SOURCE_VERSION}.tgz" -C /tmp
  pushd "/tmp/Python-${PY_SOURCE_VERSION}" >/dev/null
  ./configure --prefix="${LEGACY_PY_PREFIX}" --enable-shared "LDFLAGS=-Wl,-rpath,${LEGACY_PY_PREFIX}/lib"
  make -j"$(nproc)"
  make install
  popd >/dev/null
fi

PYTHON_BIN="${LEGACY_PY_PREFIX}/bin/python3"
export LD_LIBRARY_PATH="${LEGACY_PY_PREFIX}/lib:${LD_LIBRARY_PATH:-}"

echo "Using PYTHON_BIN=${PYTHON_BIN} ($("${PYTHON_BIN}" --version 2>&1))"
echo "Container libc: $(ldd --version 2>&1 | head -1)"
ls -la "${LEGACY_PY_PREFIX}/lib"/libpython* 2>/dev/null || true

cd "${ROOT}"
git config --global --add safe.directory "${ROOT}"
git config --global --add safe.directory "${ROOT}/upstream"
rm -rf .venv
export ARCH_LABEL=amd64
export BUILD_FLAVOR=legacy-glibc
export ARCHIVE_SUFFIX=legacy-glibc
export PYTHON_BIN
export REQUIREMENTS_FILE="${ROOT}/requirements-linux-legacy.txt"
export PIP_INSTALL_ARGS="--only-binary=cryptography,cffi,psutil,pycryptodome"
bash scripts/build.sh

BIN="${ROOT}/dist/amd64/laZagne"
echo "--- glibc symbols (highest 5) ---"
strings "${BIN}" | grep -E '^GLIBC_' | sort -Vu | tail -5