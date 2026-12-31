# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html)
(with pre-1.0 bump rules described in [CONTRIBUTING.md](CONTRIBUTING.md#releases-and-versioning)).

## [Unreleased]

## [0.2.0] - 2026-12-31

### Added

- Non-destructive, checksum-tracked global installation with dry-run, backups, restore, and uninstall that preserves user-edited managed files ([#15](https://github.com/mohsin68/ai-harness/pull/15)).
- Explicit tool adapters for Claude Code, Codex, and Cursor, with a support matrix in `adapters/TOOLS.md` ([#19](https://github.com/mohsin68/ai-harness/pull/19)).
- Structured project memory and decision-record guidance shipped with the `onboard-project` skill ([#13](https://github.com/mohsin68/ai-harness/pull/13)).
- Optional `feature-workflow` skill and shared explorer → implementer → reviewer handoff contract ([#14](https://github.com/mohsin68/ai-harness/pull/14)).
- Pinned community-skills manifest, preview-before-install flow, and install recording in `community.sh` ([#16](https://github.com/mohsin68/ai-harness/pull/16)).
- Manual-first evaluation suite under `eval/` for baseline vs harness comparison ([#12](https://github.com/mohsin68/ai-harness/pull/12)).
- Linux and macOS CI matrix for shell syntax checks and installer / `init-project.sh` tests ([#17](https://github.com/mohsin68/ai-harness/pull/17)).
- Semantic-versioned GitHub Releases: label-driven notes, tag workflow, and Keep a Changelog entries ([#21](https://github.com/mohsin68/ai-harness/pull/21)).

### Changed

- `MODELS.md` rewritten for task-based model routing (fast / standard / deep) with escalation and maintenance guidance ([#11](https://github.com/mohsin68/ai-harness/pull/11)).

## [0.1.0] - 2026-12-28

### Added

- Initial release: `install.sh`, `init-project.sh`, shared rules/skills/subagents under `global/`, Vue-to-React guide, and MIT license.

[Unreleased]: https://github.com/mohsin68/ai-harness/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/mohsin68/ai-harness/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/mohsin68/ai-harness/releases/tag/v0.1.0
