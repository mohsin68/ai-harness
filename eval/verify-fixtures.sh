#!/usr/bin/env bash
# Prove each implementation fixture fails when broken and passes with the reference fix.
# Also confirm review-diff planted issues are still present. No model is invoked.
set -euo pipefail

root="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

pass=0
fail=0

assert_fail() {
  local label=$1
  shift
  if "$@" >/dev/null 2>&1; then
    echo "FAIL: $label — expected non-zero exit, got 0" >&2
    fail=$((fail + 1))
  else
    echo "OK: $label fails as seeded"
    pass=$((pass + 1))
  fi
}

assert_pass() {
  local label=$1
  shift
  if "$@"; then
    echo "OK: $label passes with reference fix"
    pass=$((pass + 1))
  else
    echo "FAIL: $label — reference fix did not pass" >&2
    fail=$((fail + 1))
  fi
}

echo "== 01-filter-bug"
cp -R "$root/tasks/01-filter-bug/fixture" "$tmp/01"
assert_fail "01 seeded bug" bash "$tmp/01/check.sh"
cp "$root/tasks/01-filter-bug/reference/filter.js" "$tmp/01/src/filter.js"
assert_pass "01 reference fix" bash "$tmp/01/check.sh"

echo "== 02-submit-guard"
cp -R "$root/tasks/02-submit-guard/fixture" "$tmp/02"
assert_fail "02 seeded bugs" bash "$tmp/02/check.sh"
cp "$root/tasks/02-submit-guard/reference/canSubmit.js" "$tmp/02/src/canSubmit.js"
assert_pass "02 reference fix" bash "$tmp/02/check.sh"

echo "== 03-review-diff planted markers"
if bash "$root/tasks/03-review-diff/verify-planted.sh"; then
  echo "OK: 03 planted issues detectable"
  pass=$((pass + 1))
else
  echo "FAIL: 03 planted issues not intact" >&2
  fail=$((fail + 1))
fi

echo
echo "Summary: $pass passed, $fail failed"
if [ "$fail" -ne 0 ]; then
  exit 1
fi
