#!/usr/bin/env bash
# Build this fork and install it in a directory of its own, so that any other
# xezim on this computer stays as it is.
#
#   scripts/install-xez.sh [directory]    # default: ~/.local/xez/bin
#
# Installs `xezim`. XEZ_LOW_MEMORY=1 builds without link-time optimization.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")/.."
dest=${1:-$HOME/.local/xez/bin}

if [ "${XEZ_LOW_MEMORY:-0}" = 1 ]; then
  export CARGO_PROFILE_RELEASE_LTO=false CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16 CARGO_PROFILE_RELEASE_DEBUG=0
fi
for tool in cargo clang clang++ llvm-ar llvm-ranlib; do
  command -v "$tool" >/dev/null || { echo "error: '$tool' is not on PATH (docs/building.md lists what is needed)" >&2; exit 1; }
done

cargo build --release
mkdir -p "$dest"
install -m 755 "${CARGO_TARGET_DIR:-target}/release/xezim" "$dest/xezim"
"$dest/xezim" --version
