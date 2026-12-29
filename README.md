# ai-harness

A small, tool-independent AI coding setup for frontend developers: one set of rules, skills
and subagents for Claude Code, Codex and Cursor, plus a guide for Vue developers moving to React.

**Status: early.** The install and project scripts have been tried on Linux only, and not yet
verified inside each tool. Bug reports are welcome.

## Why

Switching AI tools shouldn't mean rewriting your instructions. Rules and project context are
plain Markdown files, and only `MODELS.md` talks about models.

## Install

Needs bash, git and Node (Windows: Git Bash or WSL).

    git clone https://github.com/mohsin68/ai-harness ~/ai-harness
    cd ~/ai-harness
    bash install.sh      # copies rules, skills and subagents; backs up what it replaces
    bash community.sh    # optional community skills; asks before installing

For each project:

    bash ~/ai-harness/init-project.sh <repo>             # commit the files if you like
    bash ~/ai-harness/init-project.sh <repo> --private   # keeps newly created files out of git

It adds a `pre-push` hook that runs your typecheck, lint and tests, unless the repo already
manages its hooks. Then run the `onboard-project` skill to fill in the project docs.

### Project check results

`bash scripts/ai-check.sh` discovers `typecheck`, `type-check`, `lint` and `test`
from `package.json`. If there are multiple lockfiles, the order is Bun
(`bun.lock` or `bun.lockb`), Yarn, pnpm, then npm (default). The selected package
manager must be installed; no silent fallback to a different one.

- `PASSED` (exit 0): at least one check ran and all passed.
- `FAILED` (exit 1): a check failed; the hook blocks the push.
- `UNAVAILABLE` (exit 2): Node or the selected package manager is missing,
  `package.json` cannot be read, or the check configuration is invalid.
- `SKIPPED` (exit 0): no checks were found; this is **not** verification. Set
  `AI_CHECK_STRICT=1` to require at least one check (exit 3 otherwise).

For non-Node projects or custom checks, explicitly set `AI_CHECK_COMMANDS` to
one or more trusted shell commands, one per line. They replace automatic
package script discovery and run from the repository root, for example:

```bash
AI_CHECK_COMMANDS=$'python -m unittest discover\npython -m compileall -q src' bash scripts/ai-check.sh
```

The same environment variables apply when the pre-push hook runs. Do not set
`AI_CHECK_COMMANDS` from untrusted input.

For Cursor, also paste `global/AGENTS.md` into User Rules.

## Skills

| Situation | Skill |
|---|---|
| Set up or refresh project docs | `onboard-project` |
| Vague ticket | `grill-with-docs`* |
| New feature | `ship-feature`, plus `tdd`* |
| Stubborn bug | `diagnosing-bugs`* |
| Review a PR | `review-pr` |
| UI redesign | `redesign-ui` |
| Learn React from Vue | `vue-to-react` |
| Switch tools mid-task | `handoff`* |

\* Community skill, installed by `community.sh`.

Subagents: `explorer` (maps code) and `reviewer` (reviews a diff in a clean context).

Vue developer? Read [REACT-FOR-VUE-DEVS.md](REACT-FOR-VUE-DEVS.md).

## Safety

Read any skill before installing it: skills run with your agent's permissions.

## Credits

`community.sh` installs from, and does not copy:
[mattpocock/skills](https://github.com/mattpocock/skills),
[vercel-labs/agent-skills](https://github.com/vercel-labs/agent-skills) and
[vuejs-ai/skills](https://github.com/vuejs-ai/skills). Each has its own license.

## License

MIT. See [LICENSE](LICENSE). To contribute, see [CONTRIBUTING.md](CONTRIBUTING.md).
