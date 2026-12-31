# Contributing

Small, focused changes are welcome. Open an issue first for anything big.

- Keep it small: a new skill needs a real, repeated use case that no existing skill covers.
- Skills live in `global/skills/<name>/SKILL.md` with `name` and `description` frontmatter.
- Keep rules tool-independent; tool packaging belongs in `adapters/` (see `adapters/TOOLS.md`).
- Run `bash -n` on any script you change, and try it in a throwaway `HOME`.
- Say which tool and OS you tested on. Adapter smoke tests do not prove a tool loads the files.
- No secrets, company code or copied third-party skills.

Good first contributions: test on macOS or Windows, verify skills in a specific tool,
improve the Vue to React guide.
