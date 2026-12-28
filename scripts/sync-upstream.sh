#!/usr/bin/env bash
# Merge a newer upstream xezim, and the xezim-core revision that it pins, into
# this fork. Nothing is pushed.
#
#   scripts/sync-upstream.sh             # upstream main
#   scripts/sync-upstream.sh <revision>  # a tag, branch or commit of xezim
#   scripts/sync-upstream.sh --check     # only say how far behind we are
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")/.."
XEZIM_URL=${XEZIM_URL:-https://github.com/aionhw/xezim.git}
CORE_URL=${CORE_URL:-https://github.com/aionhw/xezim-core.git}
# shellcheck source=/dev/null
. fork/upstream.env

want=${1:-main}
check=0
[ "$want" = --check ] && { check=1; want=main; }

git fetch --quiet "$XEZIM_URL" "$want"
new_xezim=$(git rev-parse FETCH_HEAD)
new_core=$(git show "$new_xezim:Cargo.toml" | sed -nE 's/^xezim-core = .*rev = "([0-9a-f]{40})".*/\1/p')
[ -n "$new_core" ] || { echo "error: $new_xezim pins no xezim-core revision" >&2; exit 1; }

echo "xezim: $(git rev-list --count "$XEZIM_REV..$new_xezim") new commits (${XEZIM_REV:0:8} -> ${new_xezim:0:8})"
echo "core:  ${CORE_REV:0:8} -> ${new_core:0:8}"
[ "$check" = 1 ] && exit 0
[ -z "$(git status --porcelain)" ] || { echo "error: commit or stash your changes first" >&2; exit 1; }

# The core has its own history upstream, so its changes come in as a patch.
if [ "$new_core" != "$CORE_REV" ]; then
  git fetch --quiet "$CORE_URL" "$new_core" "$CORE_REV"
fi

git merge --no-commit --no-ff "$new_xezim" || echo "-- resolve the conflicts in xezim (keep the path dependency in Cargo.toml)"
if [ "$new_core" != "$CORE_REV" ]; then
  patch=$(mktemp)
  trap 'rm -f "$patch"' EXIT
  git diff --binary --full-index "$CORE_REV" "$new_core" > "$patch"
  git apply --3way --directory=xezim-core "$patch" ||
    echo "-- resolve the conflicts in xezim-core"
fi
sed -i "s/^XEZIM_REV=.*/XEZIM_REV=$new_xezim/; s/^CORE_REV=.*/CORE_REV=$new_core/" fork/upstream.env
git add fork/upstream.env

cat <<'EOF'
Next: resolve any conflicts, then
  cargo build --release && cargo test --release --test classes xez_problems
  git commit
EOF
