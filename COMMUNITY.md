# Community skills

Third-party skills are **not** part of this repository. They are declared in
`community-skills.manifest.json` and installed into your user agent directories by
`community.sh` through the [skills](https://www.npmjs.com/package/skills) CLI.

## First-party vs third-party

| Kind | Where it lives | How it is installed |
|---|---|---|
| First-party | `global/skills/<name>/` in this repo | `bash install.sh` |
| Third-party | Upstream GitHub repos only (not vendored here) | `bash community.sh` |

README marks community skills with `*`. After install they appear beside first-party
skills in your agent, but their source of truth remains the upstream revision pinned
in the manifest.

## What is pinned

- **skills CLI:** `npx skills@1.13.1` (not `@latest`). Confirmed from the package help
  output for that version.
- **Git sources:** full 40-character commit SHAs in the manifest. `skills add`
  accepts `owner/repo@<tag-or-full-sha>` (verified against `skills@1.13.1 --help` and
  the upstream command docs). This harness always passes the full SHA.
- **Tags:** when an upstream repo publishes a useful tag (today: `mattpocock/skills`
  `v1.3.2`), the manifest records it for humans. Install still pins the commit SHA.
- **Cannot pin with a release tag:**
  - `vercel-labs/agent-skills` — no semver tags; SHA only. License stated as MIT in
    `README.md` at the pinned revision; there is no root `LICENSE` file and GitHub’s
    license API field is null.
  - `vuejs-ai/skills` — no git tags as of 2026-12-31; SHA only.

`skills add` has **no** `--dry-run` flag. Preview is the plan printed by `community.sh`
before you approve. (`skills install` / `sync` / `migrate` do support `--dry-run`;
those commands are not what this harness uses.)

## Install

```bash
bash community.sh           # shows the plan, then asks [y/N]
bash community.sh --preview # plan only
bash community.sh --yes     # skip the harness confirmation (skills CLI still gets -y)
```

`community.sh` launches the pinned skills CLI as `node <npx-cli.js> --yes skills@…`
(via `process.execPath`), not as `npx` / `npx.cmd`. That keeps skill names and flags
argv-exact on macOS and Linux, and avoids Windows `EINVAL` from spawning `.cmd` with
`shell: false` after [CVE-2024-27980](https://nodejs.org/en/blog/vulnerability/april-2024-security-releases-2)
(Node 18.20.2+ / 20.12.2+; see also the Node
[child_process docs](https://nodejs.org/api/child_process.html#spawning-bat-and-cmd-files-on-windows)
on `.bat`/`.cmd`). If `npx-cli.js` cannot be found next to Node, the script exits with
a clear error (set `AI_HARNESS_NPX_CLI` to override).

**Windows status:** intended to work on native Windows / Git Bash with current Node;
**not verified on a real Windows machine** in this change (only offline stubs on Linux).

After install (including a partial failure):

- `~/.agents/.skill-lock.json` — skills CLI lock with per-skill `commit` / `ref` / `source`
- `~/.ai-harness/community-skills-record.json` — harness summary of what this script
  actually installed (`status` is `ok`, `partial-failure`, or `failed`; successful
  sources are in `installLog`, and a failing source is in `failedSource`)

## Update

Updates are deliberate: change the manifest, review the diff, re-run install.

1. Look up a new commit (and tag, if any) on the upstream repo.
2. Confirm licenses and that the skill names you want still exist
   (`npx skills@1.13.1 add owner/repo@<sha> --list`).
3. Edit `community-skills.manifest.json` (`revision`, and `tag` / notes if needed).
4. Open a PR so the pin change is reviewable.
5. After merge: `bash community.sh` (or `--yes`) to install the new pins.

Avoid relying on `npx skills update` for harness-managed skills if you need the
manifest and your machine to stay aligned: `update` refreshes from the CLI lock and
does not edit this repo’s manifest. Prefer bumping the manifest SHA, then re-running
`community.sh`.

## Remove

Remove by skill name with the same pinned CLI version:

```bash
npx skills@1.13.1 remove <skill-name> -g -y
# example:
npx skills@1.13.1 remove tdd -g -y
npx skills@1.13.1 remove vue-best-practices -g -y
```

List what is installed globally:

```bash
npx skills@1.13.1 list -g
```

After removals, delete or edit `~/.ai-harness/community-skills-record.json` if you keep
local notes; the CLI updates `~/.agents/.skill-lock.json` itself.

To stop offering a skill to new installs, remove it from
`community-skills.manifest.json` (and open a PR). That does not uninstall copies
already on a machine.

## Safety

Read each upstream skill before approving install. Skills run with your agent’s
permissions. This repository does not copy third-party skill files.
