#!/usr/bin/env bash
# Legacy (old glibc) amd64 build via Docker — same toolchain CI uses on ubuntu-24.04 runners.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
IMAGE="${LEGACY_BUILD_IMAGE:-quay.io/pypa/manylinux2010_x86_64}"

if ! command -v docker >/dev/null 2>&1; then
  echo "docker is required for legacy glibc builds (image: ${IMAGE})" >&2
  exit 1
fi

if [[ ! -f "${ROOT}/upstream/Linux/laZagne.py" ]]; then
  echo "Missing upstream — run: git submodule update --init --recursive" >&2
  exit 1
fi

docker pull "${IMAGE}"
docker run --rm \
  -v "${ROOT}:/src:rw" \
  -w /src \
  "${IMAGE}" \
  bash /src/scripts/build-legacy-in-container.sh