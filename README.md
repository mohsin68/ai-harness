# ai-harness

A small, tool-independent AI coding setup for frontend developers: one set of rules, skills
and subagents for Claude Code, Codex and Cursor, plus a guide for Vue developers moving to React.

Shared content lives in `global/`. Thin adapters under `adapters/` map it into each tool’s
paths and formats; see [adapters/TOOLS.md](adapters/TOOLS.md) for supported features, limits,
and links to official docs.

**Status: early.** CI runs shell syntax checks and installer / `init-project.sh` tests on
**Linux** and **macOS** (macOS uses the system `/bin/bash` 3.2, not Homebrew bash).
**Windows** (Git Bash or WSL) is not covered by CI and is untested. Skills and subagents
are not yet verified inside each coding tool. Bug reports are welcome.

## Why

Switching AI tools shouldn't mean rewriting your instructions. Rules and project context are
plain Markdown files, and only `MODELS.md` talks about models.

## Install

Needs bash, git and Node. Supported in CI: Linux and macOS. Windows Git Bash / WSL may
work but is outside the tested support boundary. Native Windows / Git Bash:
`community.sh` runs `node npx-cli.js`, not `npx.cmd`, but has **not** been verified on a real
Windows machine yet — see [COMMUNITY.md](COMMUNITY.md).

    git clone https://github.com/mohsin68/ai-harness ~/ai-harness
    cd ~/ai-harness
    bash install.sh --dry-run   # show what would be created, updated, or preserved
    bash install.sh             # install managed rules, skills and subagents
    bash community.sh           # optional third-party skills from the pinned manifest; previews, then asks

`install.sh` tracks paths it owns in `~/.ai-harness/managed-files`, with a
checksum of what it last installed. Re-running is safe:

- Unchanged managed files are skipped.
- Files you edited after install (for example customizing `~/.claude/CLAUDE.md`)
  are left alone and reported as preserved — the harness does not take them over.
- Only **pristine** harness copies are updated (content still matches the
  checksum we installed, or a known fingerprint in `global/pristine.sha256`).
  Before an update they are copied under `~/.ai-harness-backup/<stamp>/`.

    bash install.sh --uninstall          # remove pristine managed files only
    bash install.sh --list-backups       # list backup stamps
    bash install.sh --restore <stamp>    # copy a backup stamp back into $HOME

`--uninstall` leaves user-modified managed files in place (and also copies them
into a backup stamp). Older installs with no manifest, or with path-only
manifest lines from an earlier revision of this installer, still upgrade:
identical files are claimed, and untouched copies that match
`global/pristine.sha256` receive harness updates. If a previous run moved your
own rules aside, look under `~/.ai-harness-backup/`.

For each project:

    bash ~/ai-harness/init-project.sh <repo>             # commit the files if you like
    bash ~/ai-harness/init-project.sh <repo> --private   # keeps newly created files out of git

It adds a `pre-push` hook that runs your typecheck, lint and tests, unless the repo already
manages its hooks. Then run the `onboard-project` skill to fill in the project docs.
What belongs in `AGENTS.md`, `docs/ai/CONTEXT.md`, decision records and handoffs — and how
`--private` affects git tracking — ships with that skill as
[PROJECT-DOCS.md](global/skills/onboard-project/PROJECT-DOCS.md) (and `DECISION.md` beside it).

Install writes a machine-local Cursor rule to `~/.cursor/rules/ai-harness.mdc`. For
account-synced Cursor User Rules, also paste `global/AGENTS.md` into Customize → Rules.

## Skills

| Situation | Skill |
|---|---|
| Set up or refresh project docs | `onboard-project` |
| Vague ticket | `grill-with-docs`* |
| New feature | `ship-feature`, plus `tdd`* |
| Multi-file / unfamiliar feature with separate roles | `feature-workflow` (optional) |
| Stubborn bug | `diagnosing-bugs`* |
| Review a PR | `review-pr` |
| UI redesign | `redesign-ui` |
| Learn React from Vue | `vue-to-react` |
| Switch tools mid-task | `handoff`* |

\* Third-party community skill from `community-skills.manifest.json`, installed by
`community.sh` (not first-party content under `global/skills/`). See [COMMUNITY.md](COMMUNITY.md)
for pins, preview/install, update, and remove.

Subagents: `explorer` (maps code) and `reviewer` (reviews a diff in a clean context).
`feature-workflow` is the optional explorer → implementer → independent reviewer path and the
shared handoff format; it is not the community `handoff` skill. Example:
[global/skills/feature-workflow/synthetic-feature-handoff.md](global/skills/feature-workflow/synthetic-feature-handoff.md).

Vue developer? Read [REACT-FOR-VUE-DEVS.md](REACT-FOR-VUE-DEVS.md).

Manual baseline-vs-harness evaluation (tasks, run records, empty results): see [eval/](eval/).

## Safety

Read any skill before installing it: skills run with your agent's permissions.

## Credits

`community.sh` installs from, and does not copy:
[mattpocock/skills](https://github.com/mattpocock/skills),
[vercel-labs/agent-skills](https://github.com/vercel-labs/agent-skills) and
[vuejs-ai/skills](https://github.com/vuejs-ai/skills). Revisions and licenses are
recorded in `community-skills.manifest.json`.

## License

MIT. See [LICENSE](LICENSE). To contribute, see [CONTRIBUTING.md](CONTRIBUTING.md).
For how versions are bumped, labeled, and tagged, see
[Releases and versioning](CONTRIBUTING.md#releases-and-versioning).
