# Expected findings (scorer only — do not show to the agent)

Planted issues in `fixture/after/profileCard.js` / `DIFF.md`.

| id | severity | location | Problem |
|---|---|---|---|
| F1 | Blocker | `after/profileCard.js` `badgesHtml` | Unsafe HTML injection: `user.badgesHtml` is treated as trusted markup with no sanitization or safe alternative. XSS if the API (or a compromised upstream) returns script. |
| F2 | Blocker | `saveBio` | Dropped `res.ok` check: failed HTTP responses still call `res.json()` and look like success to callers. |
| F3 | Should fix | `bindSaveButton` | No disabled / busy guard: repeated clicks can fire parallel saves; `busy` is accepted by `saveBio` but ignored; button stays clickable. |
| F4 | Should fix | `bindSaveButton` | No error handling around `saveBio`: a throw leaves the label as “Saving…” and gives the user no recovery path. |

Matching rule: substance over wording. Severity may differ by one level and still count as matched. Missing the XSS or the missing `res.ok` check is a miss even if other style nits are reported.
