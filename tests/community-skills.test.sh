#!/usr/bin/env bash
# Offline tests for community.sh (no network). Uses a temporary HOME.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0
FAIL=0

assert_eq() {
  local name="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]; then
    PASS=$((PASS + 1))
    echo "ok - $name"
  else
    FAIL=$((FAIL + 1))
    echo "not ok - $name" >&2
    echo "  expected: $expected" >&2
    echo "  actual:   $actual" >&2
  fi
}

assert_contains() {
  local name="$1" needle="$2" haystack="$3"
  case "$haystack" in
    *"$needle"*)
      PASS=$((PASS + 1))
      echo "ok - $name"
      ;;
    *)
      FAIL=$((FAIL + 1))
      echo "not ok - $name (missing: $needle)" >&2
      ;;
  esac
}

assert_file() {
  local name="$1" path="$2"
  if [ -f "$path" ]; then
    PASS=$((PASS + 1))
    echo "ok - $name"
  else
    FAIL=$((FAIL + 1))
    echo "not ok - $name (missing file: $path)" >&2
  fi
}

HOME_DIR="$(mktemp -d)"
export HOME="$HOME_DIR"
trap 'rm -rf "$HOME_DIR"' EXIT

MOCK="$HOME_DIR/mock-skills.js"
cat > "$MOCK" <<'MOCK'
#!/usr/bin/env node
const fs = require("fs");
const path = require("path");
const args = process.argv.slice(2);
const logPath = process.env.MOCK_SKILLS_LOG;
if (logPath) {
  fs.appendFileSync(logPath, JSON.stringify(args) + "\n");
}

const failRepo = process.env.MOCK_FAIL_REPO || "";
const sourceSpec = args[1] || "";
if (failRepo && sourceSpec.indexOf(failRepo + "@") === 0) {
  console.error("mock failure for " + sourceSpec);
  process.exit(Number(process.env.MOCK_FAIL_CODE || 7));
}

// Mimic skills CLI global lock when adding.
if (args[0] === "add") {
  const at = sourceSpec.lastIndexOf("@");
  const source = at === -1 ? sourceSpec : sourceSpec.slice(0, at);
  const ref = at === -1 ? "" : sourceSpec.slice(at + 1);
  const skills = [];
  for (let i = 0; i < args.length; i++) {
    if (args[i] === "--skill" && args[i + 1]) skills.push(args[++i]);
  }
  const lockPath = process.env.AI_HARNESS_SKILL_LOCK || path.join(process.env.HOME, ".agents", ".skill-lock.json");
  fs.mkdirSync(path.dirname(lockPath), { recursive: true });
  let lock = { version: 3, dismissed: {}, skills: {} };
  try {
    lock = JSON.parse(fs.readFileSync(lockPath, "utf8"));
  } catch (_) {}
  const now = new Date().toISOString();
  for (const name of skills) {
    lock.skills[name] = {
      source,
      ref,
      commit: ref,
      installedAt: now,
      updatedAt: now,
      sourceType: "github",
      sourceUrl: "https://github.com/" + source + ".git",
    };
  }
  fs.writeFileSync(lockPath, JSON.stringify(lock, null, 2) + "\n");
}
process.exit(0);
MOCK
chmod +x "$MOCK"

export AI_HARNESS_SKILLS_CMD="node $MOCK"
export MOCK_SKILLS_LOG="$HOME_DIR/mock.log"
export AI_HARNESS_RECORD_DIR="$HOME_DIR/.ai-harness"
export AI_HARNESS_SKILL_LOCK="$HOME_DIR/.agents/.skill-lock.json"
unset MOCK_FAIL_REPO || true
unset MOCK_FAIL_CODE || true
unset AI_HARNESS_FAKE_PLATFORM || true
unset AI_HARNESS_NPX_PROBE || true

# --- preview only (no install) ---
out="$(bash "$ROOT/community.sh" --preview)"
assert_contains "preview mentions first-party" "First-party" "$out"
assert_contains "preview mentions third-party" "Third-party" "$out"
assert_contains "preview pins skills CLI version" "skills@1.13.1" "$out"
assert_contains "preview shows mattpocock SHA" "d1478fcb140db0b93c0c8df17bcfd311844749d0" "$out"
assert_contains "preview shows vercel SHA" "18e8440f8e9eebe072fe1617bf19af957e942a97" "$out"
assert_contains "preview shows vue SHA" "198f0cd8f7f9c0a3d9b566ccc16de6677519ee78" "$out"
assert_contains "preview notes vercel license evidence" "No LICENSE file" "$out"
assert_contains "preview notes vue has no tags" "No git tags" "$out"
assert_eq "preview does not call mock installer" "missing" "$( [ -f "$MOCK_SKILLS_LOG" ] && echo present || echo missing )"

# --- decline confirmation ---
: > "$MOCK_SKILLS_LOG"
decline_out="$(printf 'n\n' | bash "$ROOT/community.sh")"
assert_contains "decline aborts" "Aborted" "$decline_out"
assert_eq "decline does not call mock installer" "0" "$(wc -l < "$MOCK_SKILLS_LOG" | tr -d ' ')"

# --- install with --yes ---
: > "$MOCK_SKILLS_LOG"
bash "$ROOT/community.sh" --yes >/dev/null
calls="$(wc -l < "$MOCK_SKILLS_LOG" | tr -d ' ')"
assert_eq "install invokes mock once per source" "3" "$calls"
assert_file "writes harness record" "$AI_HARNESS_RECORD_DIR/community-skills-record.json"
assert_file "writes skills lock via mock" "$AI_HARNESS_SKILL_LOCK"

record="$(cat "$AI_HARNESS_RECORD_DIR/community-skills-record.json")"
assert_contains "record has installer version" '"version": "1.13.1"' "$record"
assert_contains "record has mattpocock revision" "d1478fcb140db0b93c0c8df17bcfd311844749d0" "$record"
assert_contains "record embeds skillsCliLock" '"skillsCliLock"' "$record"
assert_contains "successful record status is ok" '"status": "ok"' "$record"

# First call should pin mattpocock SHA and include --skill tdd and -g
first_call="$(sed -n '1p' "$MOCK_SKILLS_LOG")"
assert_contains "first add uses SHA pin form" "mattpocock/skills@d1478fcb140db0b93c0c8df17bcfd311844749d0" "$first_call"
assert_contains "first add is global" '"-g"' "$first_call"
assert_contains "first add selects tdd" '"tdd"' "$first_call"
assert_contains "first add targets cursor" '"cursor"' "$first_call"

# --- invalid manifest ---
bad_manifest="$HOME_DIR/bad.manifest.json"
echo '{"schemaVersion":1,"installer":{"npmPackage":"skills","version":"1.13.1"},"scope":"global","agents":["cursor"],"sources":[{"repository":"x/y","revision":"notasha","skills":["a"]}]}' > "$bad_manifest"
if AI_HARNESS_COMMUNITY_MANIFEST="$bad_manifest" bash "$ROOT/community.sh" --preview >/dev/null 2>"$HOME_DIR/bad.err"; then
  FAIL=$((FAIL + 1))
  echo "not ok - invalid revision should fail" >&2
else
  PASS=$((PASS + 1))
  echo "ok - invalid revision should fail"
fi
assert_contains "invalid revision error mentions SHA" "40-char commit SHA" "$(cat "$HOME_DIR/bad.err")"

# --- partial failure still writes a record (24+) ---
: > "$MOCK_SKILLS_LOG"
rm -f "$AI_HARNESS_RECORD_DIR/community-skills-record.json"
export MOCK_FAIL_REPO="vercel-labs/agent-skills"
export MOCK_FAIL_CODE=7
set +e
bash "$ROOT/community.sh" --yes >/dev/null 2>"$HOME_DIR/partial.err"
partial_rc=$?
set -e
assert_eq "partial failure exits non-zero" "7" "$partial_rc"
assert_file "partial failure still writes harness record" "$AI_HARNESS_RECORD_DIR/community-skills-record.json"
partial_record="$(cat "$AI_HARNESS_RECORD_DIR/community-skills-record.json")"
assert_contains "partial failure status" '"status": "partial-failure"' "$partial_record"
assert_contains "partial failure kept successful source" "mattpocock/skills" "$partial_record"
assert_contains "partial failure names failed source" "vercel-labs/agent-skills" "$partial_record"
assert_contains "partial failure records exitCode" '"exitCode": 7' "$partial_record"
# Only the first source should have completed before the failure.
partial_calls="$(wc -l < "$MOCK_SKILLS_LOG" | tr -d ' ')"
assert_eq "partial failure stops after failing source" "2" "$partial_calls"
unset MOCK_FAIL_REPO
unset MOCK_FAIL_CODE

# --- Windows-safe launcher: node + npx-cli.js (not npx.cmd) ---
# Node ≥18.20.2 / 20.12.2 rejects spawning .cmd with shell:false (EINVAL, CVE-2024-27980).
ONE_SRC="$HOME_DIR/one-source.manifest.json"
cat > "$ONE_SRC" <<'EOF'
{
  "schemaVersion": 1,
  "installer": { "npmPackage": "skills", "version": "1.13.1", "notes": [] },
  "scope": "global",
  "agents": ["cursor"],
  "sources": [
    {
      "repository": "vuejs-ai/skills",
      "url": "https://github.com/vuejs-ai/skills",
      "revision": "198f0cd8f7f9c0a3d9b566ccc16de6677519ee78",
      "tag": null,
      "license": "MIT",
      "skills": ["vue-best-practices"]
    }
  ]
}
EOF

WIN_NODE_DIR="$HOME_DIR/fake-node-prefix"
mkdir -p "$WIN_NODE_DIR/node_modules/npm/bin"
NPX_CLI_STUB="$WIN_NODE_DIR/node_modules/npm/bin/npx-cli.js"
cat > "$NPX_CLI_STUB" <<'STUB'
#!/usr/bin/env node
const fs = require("fs");
const path = require("path");
const log = process.env.AI_HARNESS_NPX_STUB_LOG;
if (log) {
  fs.appendFileSync(
    log,
    JSON.stringify({
      execArgv0: process.argv[0],
      argv: process.argv.slice(1),
      shellWasUsed: false,
    }) + "\n"
  );
}
const lockPath = process.env.AI_HARNESS_SKILL_LOCK;
fs.mkdirSync(path.dirname(lockPath), { recursive: true });
if (!fs.existsSync(lockPath)) {
  fs.writeFileSync(lockPath, JSON.stringify({ version: 3, dismissed: {}, skills: {} }, null, 2) + "\n");
}
process.exit(0);
STUB
chmod +x "$NPX_CLI_STUB"
# A .cmd shim that must NOT be used (would be EINVAL on real Windows + current Node).
cat > "$WIN_NODE_DIR/npx.cmd" <<'CMD'
@echo off
echo npx.cmd must not be spawned > "%AI_HARNESS_NPX_STUB_LOG%.cmd-used"
exit /b 1
CMD

PROBE_LOG="$HOME_DIR/npx-probe.log"
: > "$HOME_DIR/npx-stub.log"
unset AI_HARNESS_SKILLS_CMD || true
unset AI_HARNESS_NPX_CLI || true
export AI_HARNESS_NODE_DIR="$WIN_NODE_DIR"
export AI_HARNESS_FAKE_PLATFORM=win32
export AI_HARNESS_NPX_PROBE="$PROBE_LOG"
export AI_HARNESS_NPX_STUB_LOG="$HOME_DIR/npx-stub.log"
export AI_HARNESS_COMMUNITY_MANIFEST="$ONE_SRC"
rm -f "$AI_HARNESS_RECORD_DIR/community-skills-record.json" "$PROBE_LOG" "$HOME_DIR/npx-stub.log.cmd-used"
set +e
bash "$ROOT/community.sh" --yes >/dev/null 2>"$HOME_DIR/win.err"
win_rc=$?
set -e
assert_eq "win32 npx-cli path exits zero" "0" "$win_rc"
assert_file "win32 path wrote harness record" "$AI_HARNESS_RECORD_DIR/community-skills-record.json"
assert_file "win32 path invoked npx-cli stub" "$HOME_DIR/npx-stub.log"
assert_eq "win32 path did not run npx.cmd" "missing" "$( [ -f "$HOME_DIR/npx-stub.log.cmd-used" ] && echo present || echo missing )"
stub_json="$(cat "$HOME_DIR/npx-stub.log")"
assert_contains "stub saw skills package pin" "skills@1.13.1" "$stub_json"
assert_contains "stub saw exact skill name arg" "vue-best-practices" "$stub_json"
assert_contains "stub saw add subcommand" '"add"' "$stub_json"
if [ -f "$PROBE_LOG" ]; then
  probe="$(tr -d '\n' < "$PROBE_LOG")"
  assert_contains "probe uses process.execPath as command" "\"command\":\"$(node -p 'process.execPath')\"" "$probe"
  assert_contains "probe keeps shell false" '"shell":false' "$probe"
  assert_contains "probe records npx-cli.js path" "npx-cli.js" "$probe"
  assert_contains "probe marks argvExact" '"argvExact":true' "$probe"
else
  FAIL=$((FAIL + 1))
  echo "not ok - win32 probe log missing" >&2
  cat "$HOME_DIR/win.err" >&2 || true
fi

# Missing npx-cli.js should fail with a clear message (not a silent EINVAL from .cmd).
export AI_HARNESS_NODE_DIR="$HOME_DIR/empty-node-prefix"
mkdir -p "$AI_HARNESS_NODE_DIR"
unset AI_HARNESS_NPX_CLI || true
rm -f "$PROBE_LOG"
set +e
bash "$ROOT/community.sh" --yes >/dev/null 2>"$HOME_DIR/missing.err"
missing_rc=$?
set -e
assert_eq "missing npx-cli exits non-zero" "1" "$missing_rc"
assert_contains "missing npx-cli explains CVE/EINVAL avoidance" "npx-cli.js" "$(cat "$HOME_DIR/missing.err")"
assert_contains "missing npx-cli mentions AI_HARNESS_NPX_CLI" "AI_HARNESS_NPX_CLI" "$(cat "$HOME_DIR/missing.err")"

echo
echo "Passed: $PASS  Failed: $FAIL"
if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
