#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Check that the storage controller project was committed in the order its
# requirements fix. Run from anywhere inside the repository.
#
# Usage: scripts/nvme/check_order.sh
#
# Checks:
#   base   the tag nvme-base (the project's base_commit) exists and contains
#          notes/t5-q2.md, which the RAM_WAIT=1 base run depends on
#   specs  each written-subset document was first committed in a commit that
#          is a strict ancestor of the first commit adding controller RTL
#
# Exits 0 when every check that applies passes, 1 otherwise. Before any RTL
# exists, the specs check only requires the documents to be committed.

set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

BASE_TAG=nvme-base
RTL_DIR=5-soc/src/main/scala/mycpu/soc/nvme
SPECS=(
  docs/nvme/subset.md
  docs/nvme/compliance.md
  docs/nvme/identify.md
  docs/nvme/tests.md
)

failures=0

pass() { printf 'PASS %s\n' "$*"; }
fail() {
  printf 'FAIL %s\n' "$*"
  failures=$((failures + 1))
}

# The commit that first added a path, or nothing if it was never committed.
first_add() {
  git log --diff-filter=A --format=%H --reverse -- "$1" | head -n 1
}

# base
if ! base=$(git rev-parse --verify --quiet "${BASE_TAG}^{commit}"); then
  fail "base: tag ${BASE_TAG} not found"
elif git cat-file -e "${base}:notes/t5-q2.md" 2>/dev/null; then
  pass "base: ${BASE_TAG} (${base:0:7}) contains notes/t5-q2.md"
else
  fail "base: ${BASE_TAG} (${base:0:7}) lacks notes/t5-q2.md"
fi

# specs
rtl=$(first_add "$RTL_DIR")
if [ -n "$rtl" ]; then
  echo "first RTL commit: ${rtl:0:7} ($(git log -1 --format=%s "$rtl"))"
else
  echo "no RTL under ${RTL_DIR} yet"
fi

for spec in "${SPECS[@]}"; do
  c=$(first_add "$spec")
  if [ -z "$c" ]; then
    fail "specs: ${spec} is not committed"
  elif [ -z "$rtl" ]; then
    pass "specs: ${spec} committed in ${c:0:7}"
  elif [ "$c" != "$rtl" ] && git merge-base --is-ancestor "$c" "$rtl"; then
    pass "specs: ${spec} (${c:0:7}) precedes the RTL"
  else
    fail "specs: ${spec} (${c:0:7}) does not precede the RTL (${rtl:0:7})"
  fi
done

if [ "$failures" -gt 0 ]; then
  echo "check_order: ${failures} check(s) failed"
  exit 1
fi
echo "check_order: all checks passed"
