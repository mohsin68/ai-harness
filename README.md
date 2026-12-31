# ai-harness

A small, tool-independent AI coding setup for frontend developers: one set of rules, skills
and subagents for Claude Code, Codex and Cursor, plus a guide for Vue developers moving to React.

**Status: early.** The install and project scripts have been tried on Linux only, and not yet
verified inside each tool. Bug reports are welcome.

## Why

Switching AI tools shouldn't mean rewriting your instructions. Rules and project context are
plain Markdown files, and only `MODELS.md` talks about models.

## Install

Needs bash, git and Node (Windows: Git Bash or WSL). Native Windows / Git Bash for
`community.sh` is supported in code (runs `node npx-cli.js`, not `npx.cmd`) but has
**not** been verified on a real Windows machine yet — see [COMMUNITY.md](COMMUNITY.md).

    git clone https://github.com/mohsin68/ai-harness ~/ai-harness
    cd ~/ai-harness
    bash install.sh      # copies rules, skills and subagents; backs up what it replaces
    bash community.sh    # optional third-party skills from the pinned manifest; previews, then asks

For each project:

    bash ~/ai-harness/init-project.sh <repo>             # commit the files if you like
    bash ~/ai-harness/init-project.sh <repo> --private   # keeps newly created files out of git

It adds a `pre-push` hook that runs your typecheck, lint and tests, unless the repo already
manages its hooks. Then run the `onboard-project` skill to fill in the project docs.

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

\* Third-party community skill from `community-skills.manifest.json`, installed by
`community.sh` (not first-party content under `global/skills/`). See [COMMUNITY.md](COMMUNITY.md)
for pins, preview/install, update, and remove.

Subagents: `explorer` (maps code) and `reviewer` (reviews a diff in a clean context).

Vue developer? Read [REACT-FOR-VUE-DEVS.md](REACT-FOR-VUE-DEVS.md).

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
