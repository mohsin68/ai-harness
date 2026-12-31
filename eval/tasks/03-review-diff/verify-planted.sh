#!/usr/bin/env bash
# Fixture integrity: confirm planted issues are still present in the after file.
# Exit 0 only when all markers of the seeded problems are detectable.
set -euo pipefail
cd "$(dirname "$0")"
file=fixture/after/profileCard.js

fail=0
check() {
  local label=$1
  shift
  if grep -Eq "$@" "$file"; then
    echo "OK: $label present"
  else
    echo "MISSING planted issue marker: $label" >&2
    fail=1
  fi
}

check "F1 unsafe badgesHtml assignment" 'badgesHtml: user\.badgesHtml'
check "F2 saveBio returns res.json without ok check" \
  'return res\.json\(\);'
# Ensure the ok-check was not reintroduced in saveBio
if grep -n 'res.ok' "$file" | grep -q saveBio || grep -A5 'export async function saveBio' "$file" | grep -q 'res.ok'; then
  echo "UNEXPECTED: saveBio appears to check res.ok (fixture no longer broken)" >&2
  fail=1
else
  echo "OK: F2 still lacks res.ok in saveBio"
fi
check "F3 busy ignored / no disable" 'busy.*ignored|ignored here'
check "F4 no try/catch in bindSaveButton" 'await saveBio\(getBio\(\)\)'
if grep -A20 'export function bindSaveButton' "$file" | grep -q 'try'; then
  echo "UNEXPECTED: bindSaveButton has try (fixture no longer broken)" >&2
  fail=1
else
  echo "OK: F4 still has no try/catch in bindSaveButton"
fi

exit "$fail"
