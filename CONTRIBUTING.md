# Contributing

Small, focused changes are welcome. Open an issue first for anything big.

- Keep it small: a new skill needs a real, repeated use case that no existing skill covers.
- Skills live in `global/skills/<name>/SKILL.md` with `name` and `description` frontmatter.
- Keep rules tool-independent; tool packaging belongs in `adapters/` (see `adapters/TOOLS.md`).
- Run `bash -n` on any script you change, and try it in a throwaway `HOME`.
- Add behaviour coverage as `tests/<name>-test.sh` (CI auto-discovers that pattern).
- Say which tool and OS you tested on. CI covers Linux and macOS only. Adapter smoke tests do not prove a tool loads the files.
- No secrets, company code or copied third-party skills.

Good first contributions: test on macOS or Windows, verify skills in a specific tool,
improve the Vue to React guide.

## Releases and versioning

Releases use [Semantic Versioning](https://semver.org/) tags (`vX.Y.Z`). Generated release notes are grouped by PR labels via [`.github/release.yml`](.github/release.yml).

### Picking the bump

**Before 1.0.0** (current):

| Kind of change | Bump |
|---|---|
| Breaking change | **minor** (e.g. `0.2.0` → `0.3.0`) |
| Feature / addition | **minor** |
| Bug fix | **patch** (e.g. `0.2.0` → `0.2.1`) |

**From 1.0.0 onward**, use standard SemVer: breaking → major, feature → minor, fix → patch.

Pre-release tags like `v1.0.0-rc.1` are published as GitHub pre-releases.

### PR labels

Add one of these labels to every PR that should appear in release notes:

| Label | Release-notes section |
|---|---|
| `breaking` | Breaking changes |
| `feature` | Features |
| `bug` | Bug fixes |
| `docs` | Documentation |
| `skip-changelog` | Excluded from notes |

A lightweight workflow comments if none of these are present; it does not block merge.

### Updating CHANGELOG.md

Keep [CHANGELOG.md](CHANGELOG.md) in [Keep a Changelog](https://keepachangelog.com/) style. Under `[Unreleased]`, add bullets under `Added` / `Changed` / `Fixed` (and friends) as you merge. When cutting a release, move those bullets into a new `## [X.Y.Z] - YYYY-MM-DD` section and refresh the compare links at the bottom.

### Cutting a release

1. Ensure `main` is green and `CHANGELOG.md` has the new version section.
2. From `main`: `git tag vX.Y.Z` then `git push origin vX.Y.Z`.
3. The [Release](.github/workflows/release.yml) workflow validates the tag, runs the test suite, and creates the GitHub Release with generated notes.
