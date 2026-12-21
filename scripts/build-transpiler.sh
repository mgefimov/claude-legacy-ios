#!/bin/bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TRANSPILE_DIR="${PROJECT_DIR}/packages/legacy-transpiler"
OUTPUT_FILE="${1:-${PROJECT_DIR}/build/generated/legacy-transpiler.js}"

if [ ! -f "${TRANSPILE_DIR}/package.json" ]; then
    echo "error: Initialize the transpiler first: git submodule update --init --recursive" >&2
    exit 1
fi

# Xcode does not inherit an interactive shell's Node/Yarn setup.
export PATH="${PATH}:/opt/homebrew/bin:/usr/local/bin"
if [ -n "${NODE_BINARY:-}" ]; then
    export PATH="$(dirname "${NODE_BINARY}"):${PATH}"
fi
if ! command -v node >/dev/null 2>&1; then
    NVM_SCRIPT="${NVM_DIR:-${HOME}/.nvm}/nvm.sh"
    if [ -f "${NVM_SCRIPT}" ]; then
        set +u
        . "${NVM_SCRIPT}" --no-use
        nvm use --silent default
        set -u
    fi
fi
if ! command -v node >/dev/null 2>&1; then
    echo "error: Node.js is required. Install Node or set NODE_BINARY to its executable." >&2
    exit 1
fi
if ! command -v yarn >/dev/null 2>&1; then
    echo "error: Yarn Classic is required. Install it with: npm install --global yarn@1" >&2
    exit 1
fi
case "$(yarn --version)" in
    1.*) ;;
    *) echo "error: This submodule uses Yarn Classic (1.x)." >&2; exit 1 ;;
esac

# Install once, then again only when the dependency manifest or lockfile changes.
DEPS_HASH="$(cat "${TRANSPILE_DIR}/package.json" "${TRANSPILE_DIR}/yarn.lock" | shasum -a 256 | awk '{print $1}')"
DEPS_STAMP="${TRANSPILE_DIR}/node_modules/.claude-legacy-dependencies"
if [ ! -x "${TRANSPILE_DIR}/node_modules/.bin/esbuild" ] ||
   [ ! -f "${DEPS_STAMP}" ] ||
   [ "$(cat "${DEPS_STAMP}")" != "${DEPS_HASH}" ]; then
    yarn --cwd "${TRANSPILE_DIR}" install --frozen-lockfile --non-interactive
    printf '%s\n' "${DEPS_HASH}" > "${DEPS_STAMP}"
fi

# Always rebuild from source, including uncommitted edits in the submodule.
yarn --cwd "${TRANSPILE_DIR}" run build
mkdir -p "$(dirname "${OUTPUT_FILE}")"
if ! cmp -s "${TRANSPILE_DIR}/dist/legacy-transpiler.js" "${OUTPUT_FILE}"; then
    cp "${TRANSPILE_DIR}/dist/legacy-transpiler.js" "${OUTPUT_FILE}"
fi
echo "Built legacy-transpiler from packages/legacy-transpiler -> ${OUTPUT_FILE}"
