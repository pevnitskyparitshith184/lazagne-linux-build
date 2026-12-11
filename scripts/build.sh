#!/usr/bin/env bash
# Build a single-file laZagne binary for the current machine architecture.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LINUX_SRC="${ROOT}/upstream/Linux"
DIST_NAME="${DIST_NAME:-laZagne}"
PYTHON_BIN="${PYTHON_BIN:-python3}"
BUILD_FLAVOR="${BUILD_FLAVOR:-modern}"
ARCHIVE_SUFFIX="${ARCHIVE_SUFFIX:-}"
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

"${PYTHON_BIN}" -m venv "${ROOT}/.venv"
# shellcheck disable=SC1091
source "${ROOT}/.venv/bin/activate"

pip install --upgrade pip
REQ_FILE="${REQUIREMENTS_FILE:-${ROOT}/requirements-linux.txt}"
# shellcheck disable=SC2086
PYINSTALLER_SPEC="${PYINSTALLER_SPEC:-pyinstaller}"
# shellcheck disable=SC2086
pip install ${PIP_INSTALL_ARGS:-} -r "${REQ_FILE}" ${PYINSTALLER_SPEC}

cd "${LINUX_SRC}"
HIDDEN_IMPORTS=()
mapfile -t HIDDEN_IMPORTS < <(python3 hook-sys.py | tr -d '\r')

PYI_ARGS=(--noconfirm --clean --additional-hooks-dir=. -F "--name=${DIST_NAME}")
for mod in "${HIDDEN_IMPORTS[@]}"; do
  [[ -n "${mod}" ]] && PYI_ARGS+=(--hidden-import="${mod}")
done
PYI_ARGS+=(laZagne.py)

pyinstaller "${PYI_ARGS[@]}"

mkdir -p "${OUT_DIR}" "${STAGING}"
cp -f "dist/${DIST_NAME}" "${OUT_DIR}/${DIST_NAME}"
chmod +x "${OUT_DIR}/${DIST_NAME}"

# Optional UPX compression (CI installs upx-ucl). Restore from backup on failure.
UPX_STATUS="not installed"
UPX_SIZE_BEFORE=""
UPX_SIZE_AFTER=""
UPX_NOTE=""

apply_upx() {
  local target="$1"
  local bak="${target}.pre-upx"
  local mode log ok=0

  if ! command -v upx >/dev/null 2>&1; then
    echo "UPX: upx not in PATH — skipping compression" >&2
    UPX_STATUS="skipped (upx not installed)"
    UPX_NOTE="Install \`upx-ucl\` (Debian/Ubuntu) to compress release binaries."
    return 0
  fi

  UPX_SIZE_BEFORE="$(stat -c%s "${target}")"
  cp -f "${target}" "${bak}"

  for mode in --best --lzma; do
    cp -f "${bak}" "${target}"
    chmod +x "${target}"
    echo "UPX: trying ${mode} on ${target} (${UPX_SIZE_BEFORE} bytes)..." >&2
    log="$(mktemp)"
    if upx "${mode}" "${target}" >"${log}" 2>&1; then
      cat "${log}" >&2
      rm -f "${log}" "${bak}"
      UPX_SIZE_AFTER="$(stat -c%s "${target}")"
      UPX_STATUS="applied (${mode})"
      ok=1
      break
    fi
    echo "UPX: ${mode} failed:" >&2
    cat "${log}" >&2
    rm -f "${log}"
  done

  if [[ "${ok}" -ne 1 ]]; then
    cp -f "${bak}" "${target}"
    chmod +x "${target}"
    rm -f "${bak}"
    UPX_SIZE_AFTER="${UPX_SIZE_BEFORE}"
    if [[ "${ARCH}" == arm64 ]]; then
      UPX_STATUS="skipped (arm64: UPX failed)"
      UPX_NOTE="UPX often fails on some arm64 ELF builds; this release keeps an uncompressed binary for that arch."
      echo "UPX: all modes failed on arm64 — shipping uncompressed binary (authorized builds only)." >&2
      return 0
    fi
    echo "UPX: compression required on ${ARCH} but all modes failed." >&2
    return 1
  fi
  return 0
}

if [[ "${BUILD_FLAVOR}" != "legacy-glibc" ]]; then
  apply_upx "${OUT_DIR}/${DIST_NAME}"
else
  UPX_STATUS="skipped (legacy glibc build)"
  UPX_NOTE="Legacy glibc binaries are shipped uncompressed for compatibility."
fi

UPSTREAM_SHA="$(git -C "${ROOT}/upstream" rev-parse HEAD)"
python3 -m pip freeze > "${OUT_DIR}/pip-freeze.txt"

cat > "${OUT_DIR}/BUILD.md" <<EOF
# Build metadata

| Field | Value |
| --- | --- |
| Upstream repo | https://github.com/AlessandroZ/LaZagne |
| Upstream commit | \`${UPSTREAM_SHA}\` |
| Build flavor | \`${BUILD_FLAVOR}\` |
| Build host | \`$(uname -s) ${ARCH}\` |
| Python | \`$(python3 --version 2>&1)\` |
| PyInstaller | \`$(pyinstaller --version 2>&1)\` |
| Binary | \`${DIST_NAME}\` (one-file ELF) |
| UPX compression | ${UPX_STATUS} |
| Binary size (bytes, pre-UPX) | ${UPX_SIZE_BEFORE:-n/a} |
| Binary size (bytes, shipped) | ${UPX_SIZE_AFTER:-$(stat -c%s "${OUT_DIR}/${DIST_NAME}")} |

## UPX packing

Release binaries are compressed with [UPX](https://upx.github.io/) when the build host provides \`upx\` (e.g. \`upx --best\`, falling back to \`--lzma\`). This reduces download size; the binary self-decompresses at process start.

**Authorized use only.** Some antivirus and sandbox products flag UPX-packed executables as suspicious even when the payload is legitimate security tooling. Verify checksums and only deploy on systems you are authorized to assess.

${UPX_NOTE}

## Bundled Python packages (pip freeze)

\`\`\`
$(cat "${OUT_DIR}/pip-freeze.txt")
\`\`\`

## Direct Linux requirements (from requirements-linux.txt)

$(sed 's/^/- /' "${ROOT}/requirements-linux.txt" | grep -v '^- #')
EOF

if command -v strings >/dev/null 2>&1; then
  mapfile -t GLIBC_SYMS < <(strings "${OUT_DIR}/${DIST_NAME}" | grep -oE 'GLIBC_[0-9]+(\.[0-9]+)*' | sort -Vu)
  GLIBC_TAIL="$(printf '%s\n' "${GLIBC_SYMS[@]}" | tail -5 | tr '\n' ',' | sed 's/,$//')"
  {
    echo ""
    echo "## glibc symbol versions (ELF, \`strings\`)"
    echo ""
    echo "Highest five distinct \`GLIBC_*\` symbols: **${GLIBC_TAIL:-n/a}**"
    echo ""
    echo "<details><summary>All \`GLIBC_*\` symbols</summary>"
    echo ""
    echo "\`\`\`"
    printf '%s\n' "${GLIBC_SYMS[@]}"
    echo "\`\`\`"
    echo "</details>"
  } >> "${OUT_DIR}/BUILD.md"
fi

cp "${OUT_DIR}/BUILD.md" "${STAGING}/BUILD.md"
cp "${OUT_DIR}/${DIST_NAME}" "${STAGING}/${DIST_NAME}"

cd "${OUT_DIR}"
sha256sum "${DIST_NAME}" BUILD.md pip-freeze.txt > checksums.txt
cp checksums.txt "${STAGING}/"

if [[ -n "${ARCHIVE_SUFFIX}" ]]; then
  ARCHIVE="lazagne-linux-${ARCH}-${ARCHIVE_SUFFIX}.tar.gz"
else
  ARCHIVE="lazagne-linux-${ARCH}.tar.gz"
fi
tar -czf "${ROOT}/dist/${ARCHIVE}" -C "${OUT_DIR}" "${DIST_NAME}" BUILD.md pip-freeze.txt checksums.txt
cp "${ROOT}/dist/${ARCHIVE}" "${STAGING}/"

echo "Built ${OUT_DIR}/${DIST_NAME}"
ls -lh "${OUT_DIR}/${DIST_NAME}" "${ROOT}/dist/${ARCHIVE}"