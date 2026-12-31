#!/usr/bin/env bash
# Install third-party community skills from the checked-in manifest.
# First-party harness skills live in global/skills/ and are installed by install.sh.
# This script never vendors third-party skill content into the repo.
#
# Usage:
#   bash community.sh              # preview, then ask before installing
#   bash community.sh --preview    # print the plan only
#   bash community.sh --yes        # install without the harness confirmation prompt
#
# Override the installer for tests:
#   AI_HARNESS_SKILLS_CMD='node mock-skills.js' bash community.sh --yes
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
MANIFEST="${AI_HARNESS_COMMUNITY_MANIFEST:-$ROOT/community-skills.manifest.json}"
RECORD_DIR="${AI_HARNESS_RECORD_DIR:-$HOME/.ai-harness}"
RECORD_FILE="$RECORD_DIR/community-skills-record.json"
LOCK_FILE="${AI_HARNESS_SKILL_LOCK:-$HOME/.agents/.skill-lock.json}"

PREVIEW_ONLY=0
ASSUME_YES=0
for arg in "$@"; do
  case "$arg" in
    --preview|-n) PREVIEW_ONLY=1 ;;
    --yes|-y) ASSUME_YES=1 ;;
    --help|-h)
      sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      echo "Usage: bash community.sh [--preview|--yes]" >&2
      exit 2
      ;;
  esac
done

if [ ! -f "$MANIFEST" ]; then
  echo "Manifest not found: $MANIFEST" >&2
  exit 1
fi

if ! command -v node >/dev/null 2>&1; then
  echo "Node is required to read community-skills.manifest.json." >&2
  exit 1
fi

# manifest_tool <preview|install-json|installer-spec|validate>
manifest_tool() {
  local mode="$1"
  MANIFEST_PATH="$MANIFEST" MODE="$mode" node <<'NODE'
const fs = require("fs");
const path = process.env.MANIFEST_PATH;
const mode = process.env.MODE;
let data;
try {
  data = JSON.parse(fs.readFileSync(path, "utf8"));
} catch (err) {
  console.error("Invalid JSON in manifest:", err.message);
  process.exit(1);
}

function fail(msg) {
  console.error(msg);
  process.exit(1);
}

if (!data || data.schemaVersion !== 1) fail("manifest schemaVersion must be 1");
if (!data.installer || !data.installer.npmPackage || !data.installer.version) {
  fail("manifest.installer needs npmPackage and version");
}
if (!Array.isArray(data.agents) || data.agents.length === 0) {
  fail("manifest.agents must be a non-empty array");
}
if (data.scope !== "global") {
  fail('manifest.scope must be "global" (community.sh installs user-level skills)');
}
if (!Array.isArray(data.sources) || data.sources.length === 0) {
  fail("manifest.sources must be a non-empty array");
}

for (const src of data.sources) {
  if (!src.repository || !src.revision || !Array.isArray(src.skills) || src.skills.length === 0) {
    fail("each source needs repository, revision, and a non-empty skills array");
  }
  if (!/^[0-9a-f]{40}$/i.test(src.revision)) {
    fail("revision must be a full 40-char commit SHA: " + src.repository);
  }
}

const pkg = data.installer.npmPackage;
const ver = data.installer.version;

if (mode === "validate") process.exit(0);

if (mode === "installer-spec") {
  process.stdout.write(pkg + "@" + ver + "\n");
  process.exit(0);
}

if (mode === "preview") {
  const lines = [];
  lines.push("Community skills install plan");
  lines.push("=============================");
  lines.push("");
  lines.push("First-party vs third-party:");
  lines.push("  - First-party: global/skills/ (copied by install.sh; owned by this repo).");
  lines.push("  - Third-party: listed below (installed by community.sh via the skills CLI; not copied into this repo).");
  lines.push("");
  lines.push("Installer: npx " + pkg + "@" + ver + " (pinned; not @latest)");
  lines.push("Scope: " + data.scope);
  lines.push("Agents: " + data.agents.join(", "));
  lines.push("");
  for (const src of data.sources) {
    lines.push("Source: " + src.repository);
    if (src.url) lines.push("  URL: " + src.url);
    lines.push("  Revision: " + src.revision);
    if (src.tag) lines.push("  Tag: " + src.tag + " (informational; install pins the commit SHA)");
    else lines.push("  Tag: (none — SHA pin only)");
    lines.push("  License: " + (src.license || "unknown"));
    if (src.licenseEvidence) lines.push("  License evidence: " + src.licenseEvidence);
    if (src.pinningNotes) lines.push("  Pinning notes: " + src.pinningNotes);
    lines.push("  Skills:");
    for (const skill of src.skills) lines.push("    - " + skill);
    lines.push("");
  }
  lines.push("After install, revisions are recorded in:");
  lines.push("  - ~/.agents/.skill-lock.json (skills CLI lock)");
  lines.push("  - ~/.ai-harness/community-skills-record.json (harness summary)");
  lines.push("");
  lines.push("See COMMUNITY.md for update and remove steps.");
  process.stdout.write(lines.join("\n") + "\n");
  process.exit(0);
}

if (mode === "install-json") {
  process.stdout.write(
    JSON.stringify({
      installer: data.installer,
      agents: data.agents,
      scope: data.scope,
      sources: data.sources,
    }) + "\n"
  );
  process.exit(0);
}

fail("unknown mode: " + mode);
NODE
}

manifest_tool validate
manifest_tool preview

if [ "$PREVIEW_ONLY" -eq 1 ]; then
  exit 0
fi

if [ "$ASSUME_YES" -ne 1 ]; then
  printf "Install the third-party skills listed above? [y/N] "
  answer=""
  if ! read -r answer; then
    answer=""
  fi
  case "$answer" in
    y|Y|yes|YES) ;;
    *)
      echo "Aborted. No skills installed."
      exit 0
      ;;
  esac
fi

INSTALLER_SPEC="$(manifest_tool installer-spec | tr -d '\r\n')"
INSTALL_JSON="$(manifest_tool install-json)"

echo
if [ -n "${AI_HARNESS_SKILLS_CMD:-}" ]; then
  echo "Installing with override: $AI_HARNESS_SKILLS_CMD"
else
  echo "Installing with: npx --yes $INSTALLER_SPEC"
fi

# Drive installs from Node so skill/agent args stay correctly quoted on bash 3.2.
INSTALL_JSON="$INSTALL_JSON" \
INSTALLER_SPEC="$INSTALLER_SPEC" \
RECORD_DIR="$RECORD_DIR" \
RECORD_FILE="$RECORD_FILE" \
LOCK_FILE="$LOCK_FILE" \
MANIFEST_PATH="$MANIFEST" \
AI_HARNESS_SKILLS_CMD="${AI_HARNESS_SKILLS_CMD:-}" \
AI_HARNESS_NPX_CLI="${AI_HARNESS_NPX_CLI:-}" \
AI_HARNESS_NODE_DIR="${AI_HARNESS_NODE_DIR:-}" \
AI_HARNESS_FAKE_PLATFORM="${AI_HARNESS_FAKE_PLATFORM:-}" \
node <<'NODE'
const fs = require("fs");
const path = require("path");
const { spawnSync } = require("child_process");

const plan = JSON.parse(process.env.INSTALL_JSON);
const installerSpec = process.env.INSTALLER_SPEC;
const override = process.env.AI_HARNESS_SKILLS_CMD;
const lockFile = process.env.LOCK_FILE;
const recordFile = process.env.RECORD_FILE;
const recordDir = process.env.RECORD_DIR;
const manifest = JSON.parse(fs.readFileSync(process.env.MANIFEST_PATH, "utf8"));
const platform = process.env.AI_HARNESS_FAKE_PLATFORM || process.platform;

// Avoid spawning npx.cmd/.bat. Since CVE-2024-27980 (Node 18.20.2+ / 20.12.2+),
// child_process refuses .cmd/.bat with shell:false and returns EINVAL (see Node
// child_process docs: "Spawning .bat and .cmd files on Windows"). Using shell:true
// would re-parse args. Instead run npm's npx-cli.js with process.execPath so argv
// stays exact on Windows, macOS, and Linux.
function nodeInstallDir() {
  if (process.env.AI_HARNESS_NODE_DIR) return process.env.AI_HARNESS_NODE_DIR;
  try {
    return path.dirname(fs.realpathSync(process.execPath));
  } catch (_) {
    return path.dirname(process.execPath);
  }
}

function isNpxCliJs(filePath) {
  try {
    const real = fs.realpathSync(filePath);
    return /(^|[\\/])npx-cli\.js$/i.test(real) && fs.statSync(real).isFile();
  } catch (_) {
    return false;
  }
}

function resolveNpxCli() {
  if (process.env.AI_HARNESS_NPX_CLI) {
    const forced = path.resolve(process.env.AI_HARNESS_NPX_CLI);
    if (isNpxCliJs(forced)) return forced;
    return null;
  }

  const execDir = nodeInstallDir();
  const candidates = [
    // Official Windows Node layout: <prefix>\node.exe + <prefix>\node_modules\npm\...
    path.join(execDir, "node_modules", "npm", "bin", "npx-cli.js"),
    // Common Unix layout: <prefix>/bin/node + <prefix>/lib/node_modules/npm/...
    path.join(execDir, "..", "lib", "node_modules", "npm", "bin", "npx-cli.js"),
  ];

  // When AI_HARNESS_NODE_DIR is set (tests / explicit override), only search that
  // prefix so PATH cannot shadow a missing or stubbed install.
  if (!process.env.AI_HARNESS_NODE_DIR) {
    const pathEnv = process.env.PATH || "";
    for (const dir of pathEnv.split(path.delimiter)) {
      if (!dir) continue;
      for (const name of ["npx", "npx.cmd", "npx.ps1"]) {
        const candidate = path.join(dir, name);
        try {
          if (!fs.existsSync(candidate)) continue;
          const real = fs.realpathSync(candidate);
          if (isNpxCliJs(real)) candidates.push(real);
          candidates.push(path.join(dir, "node_modules", "npm", "bin", "npx-cli.js"));
        } catch (_) {
          // ignore unreadable PATH entries
        }
      }
    }
  }

  const seen = {};
  for (const c of candidates) {
    const resolved = path.resolve(c);
    if (seen[resolved]) continue;
    seen[resolved] = true;
    if (isNpxCliJs(resolved)) return resolved;
  }
  return null;
}

function spawnArgs(command, args) {
  return spawnSync(command, args, {
    stdio: "inherit",
    shell: false,
    env: process.env,
  });
}

function probeSpawn(info) {
  if (!process.env.AI_HARNESS_NPX_PROBE) return;
  fs.appendFileSync(process.env.AI_HARNESS_NPX_PROBE, JSON.stringify(info) + "\n");
}

function runSkills(args) {
  if (override) {
    // Split like a simple shell: honor a leading command path plus args.
    // Tests pass a single executable path or `node /path/to/mock.js`.
    const parts = override.match(/(?:[^\s"]+|"[^"]*")+/g) || [];
    const cmd = parts.map((p) => p.replace(/^"(.*)"$/, "$1"));
    return spawnArgs(cmd[0], cmd.slice(1).concat(args));
  }

  const npxCli = resolveNpxCli();
  if (!npxCli) {
    const msg =
      "Could not locate npm's npx-cli.js next to this Node install. " +
      "community.sh runs `node <npx-cli.js>` (not npx.cmd) so skill arguments stay " +
      "exact and Windows avoids CVE-2024-27980 EINVAL from spawning .cmd with shell:false. " +
      "Install Node.js with npm, or set AI_HARNESS_NPX_CLI to the full path of npx-cli.js.";
    console.error(msg);
    probeSpawn({
      platform,
      ok: false,
      reason: "npx-cli-missing",
      execPath: process.execPath,
      nodeDir: nodeInstallDir(),
    });
    return {
      error: Object.assign(new Error(msg), { code: "NPX_CLI_MISSING" }),
      status: 1,
    };
  }

  const npxArgs = [npxCli, "--yes", installerSpec].concat(args);
  probeSpawn({
    platform,
    ok: true,
    command: process.execPath,
    shell: false,
    npxCli,
    argvExact: true,
    argsPreview: npxArgs.slice(0, 6),
  });
  return spawnArgs(process.execPath, npxArgs);
}

function readLock() {
  try {
    return JSON.parse(fs.readFileSync(lockFile, "utf8"));
  } catch (_) {
    return null;
  }
}

function writeRecord(fields) {
  fs.mkdirSync(recordDir, { recursive: true });
  const lock = readLock();
  const record = {
    recordedAt: new Date().toISOString(),
    status: fields.status,
    installer: manifest.installer,
    scope: manifest.scope,
    agents: manifest.agents,
    sources: manifest.sources.map((src) => ({
      repository: src.repository,
      url: src.url || null,
      revision: src.revision,
      tag: src.tag || null,
      license: src.license || null,
      skills: src.skills,
    })),
    installLog: fields.installLog,
    failedSource: fields.failedSource || null,
    skillsCliLockPath: lockFile,
    skillsCliLock: lock,
  };
  fs.writeFileSync(recordFile, JSON.stringify(record, null, 2) + "\n");
  console.log("Recorded install summary at " + recordFile);
  if (lock) {
    console.log("Skills CLI lock present at " + lockFile);
  } else {
    console.log(
      "Warning: skills CLI lock not found at " +
        lockFile +
        " (install may have used --no-lockfile or a mock)."
    );
  }
}

const installLog = [];
for (const src of plan.sources) {
  const sourceSpec = src.repository + "@" + src.revision;
  const args = ["add", sourceSpec];
  for (const skill of src.skills) {
    args.push("--skill", skill);
  }
  for (const agent of plan.agents) {
    args.push("-a", agent);
  }
  if (plan.scope === "global") args.push("-g");
  else args.push("-p");
  args.push("-y");

  console.log("→ " + sourceSpec + " (" + src.skills.join(", ") + ")");
  const result = runSkills(args);
  if (result.error || result.status !== 0) {
    const exitCode =
      result.error && result.error.code === "ENOENT"
        ? 1
        : result.status == null
          ? 1
          : result.status;
    const failedSource = {
      repository: src.repository,
      revision: src.revision,
      skills: src.skills,
      exitCode,
      error: result.error ? String(result.error.message || result.error) : null,
    };
    writeRecord({
      status: installLog.length > 0 ? "partial-failure" : "failed",
      installLog,
      failedSource,
    });
    console.error(
      "Install failed for " +
        sourceSpec +
        (installLog.length
          ? " after installing " + installLog.length + " source(s); see record."
          : ".")
    );
    process.exit(exitCode);
  }

  installLog.push({
    repository: src.repository,
    revision: src.revision,
    skills: src.skills,
    status: "installed",
  });
}

writeRecord({ status: "ok", installLog, failedSource: null });
NODE

echo "Done. Third-party community skills installed at the pinned revisions above."
echo "First-party harness skills remain those under global/skills/ from install.sh."
