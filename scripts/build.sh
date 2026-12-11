#!/usr/bin/env bash
# Build a single-file laZagne binary for the current machine architecture.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LINUX_SRC="${ROOT}/upstream/Linux"
DIST_NAME="${DIST_NAME:-laZagne}"
UNAME_ARCH="$(uname -m)"
case "${ARCH_LABEL:-}" in
  amd64|arm64) ARCH="${ARCH_LABEL}" ;;
  "")
    case "${UNAME_ARCH}" in
      x86_64) ARCH=amd64 ;;
      aarch64|arm64) ARCH=arm64 ;;
      *) ARCH="${UNAME_ARCH}" ;;
    esac
    ;;
  *) ARCH="${ARCH_LABEL}" ;;
esac
OUT_DIR="${ROOT}/dist/${ARCH}"
STAGING="${ROOT}/release-staging/${ARCH}"

if [[ ! -f "${LINUX_SRC}/laZagne.py" ]]; then
  echo "Missing ${LINUX_SRC}/laZagne.py — run: git submodule update --init --recursive" >&2
  exit 1
fi

python3 -m venv "${ROOT}/.venv"
# shellcheck disable=SC1091
source "${ROOT}/.venv/bin/activate"

pip install --upgrade pip
pip install -r "${ROOT}/requirements-linux.txt" pyinstaller

cd "${LINUX_SRC}"
mapfile -t HIDDEN_IMPORTS < <(python3 hook-sys.py)

PYI_ARGS=(--noconfirm --clean --additional-hooks-dir=. -F "--name=${DIST_NAME}")
for mod in "${HIDDEN_IMPORTS[@]}"; do
  [[ -n "${mod}" ]] && PYI_ARGS+=(--hidden-import="${mod}")
done
PYI_ARGS+=(laZagne.py)

pyinstaller "${PYI_ARGS[@]}"

mkdir -p "${OUT_DIR}" "${STAGING}"
cp -f "dist/${DIST_NAME}" "${OUT_DIR}/${DIST_NAME}"
chmod +x "${OUT_DIR}/${DIST_NAME}"

UPSTREAM_SHA="$(git -C "${ROOT}/upstream" rev-parse HEAD)"
python3 -m pip freeze > "${OUT_DIR}/pip-freeze.txt"

cat > "${OUT_DIR}/BUILD.md" <<EOF
# Build metadata

| Field | Value |
| --- | --- |
| Upstream repo | https://github.com/AlessandroZ/LaZagne |
| Upstream commit | \`${UPSTREAM_SHA}\` |
| Build host | \`$(uname -s) ${ARCH}\` |
| Python | \`$(python3 --version 2>&1)\` |
| PyInstaller | \`$(pyinstaller --version 2>&1)\` |
| Binary | \`${DIST_NAME}\` (one-file ELF) |

## Bundled Python packages (pip freeze)

\`\`\`
$(cat "${OUT_DIR}/pip-freeze.txt")
\`\`\`

## Direct Linux requirements (from requirements-linux.txt)

$(sed 's/^/- /' "${ROOT}/requirements-linux.txt" | grep -v '^- #')
EOF

cp "${OUT_DIR}/BUILD.md" "${STAGING}/BUILD.md"
cp "${OUT_DIR}/${DIST_NAME}" "${STAGING}/${DIST_NAME}"

cd "${OUT_DIR}"
sha256sum "${DIST_NAME}" BUILD.md pip-freeze.txt > checksums.txt
cp checksums.txt "${STAGING}/"

ARCHIVE="lazagne-linux-${ARCH}.tar.gz"
tar -czf "${ROOT}/dist/${ARCHIVE}" -C "${OUT_DIR}" "${DIST_NAME}" BUILD.md pip-freeze.txt checksums.txt
cp "${ROOT}/dist/${ARCHIVE}" "${STAGING}/"

echo "Built ${OUT_DIR}/${DIST_NAME}"
ls -lh "${OUT_DIR}/${DIST_NAME}" "${ROOT}/dist/${ARCHIVE}"