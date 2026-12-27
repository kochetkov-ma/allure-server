<!-- brewcode-meta: version=8.5.0 content_version=8.1.0 generated_by=brewdoc:memory-sync-setup -->
# Hard Sync

Two deletion passes for a brief that says `Hard: yes`. Run A before B: a narrower glob changes which files a reader loads at all. Neither pass widens the write limits of the user.

## Pass A: `paths:` precision, rule files only

A rule without `paths:` loads into every context at launch, one with a broad glob in nearly every session. A glob that is too narrow is as bad: the rule silently stops applying. So the glob is the narrowest one that covers every file of the rule's real subject.

1. Name the subject in one phrase: what the rows constrain, not what the title says.
2. Derive the narrowest glob for it. Examples: test folders and suffixes, one module's path, a language's extensions inside its source folders, the config files one tool reads.
3. Compare each entry of `paths:` on its own. One dead entry does not condemn the rule.
4. Resolve the glob with both probes, and list the subject's files to find those it misses.

| Verdict | Meaning | Action |
|---|---|---|
| `OK` | narrowest, resolves, misses nothing | none |
| `TOO_BROAD` | loads where the subject does not reach | narrow it |
| `TOO_NARROW` | subject files match no entry | add entries for exactly those files |
| `DANGLING` | both probes find nothing | repoint; subject gone: drop the entry and report. Never delete the rule file |
| `MISSING` | no `paths:`, but the subject is one part of the repo | add the glob |
| `CORRECTLY_GLOBAL` | no `paths:` or `**/*`, and the subject is the whole repo (Git conventions, delegation) | none; never invent a glob, never remove an existing `paths:` key |

```bash
git ls-files -- ':(glob)src/**/*.kt' | wc -l   # :(glob) stops at '/' like paths:, plain '*' does not
find . -path ./.git -prune -o -path './src/*.kt' -print | head -5   # required: Git does not see ignored trees
git ls-files -- ':(glob)SUBJECT'   # compare with the files of the glob: one that is only here = TOO_NARROW
```

If the project gates loading with another frontmatter key, audit it the same way. Never invent a key.

## Pass B: what every model knows

Judge a whole rule, a numbered row with its continuation lines. Delete, do not shorten: a shorter obvious line is still waste.

- Would a competent model without access to this repo do it anyway? Delete: advice on code quality, how to use a mainstream feature, retold tool or framework docs, textbook patterns, general security or performance advice without a threshold or path of this project.
- Does it make sense only because somebody here decided it? Keep: a decision against the default, domain rules, local names, quirks of the environment, what broke before and why. Prohibitions against a mainstream default are the most valuable lines; never trim them for space.
- Neither: delete.

These rulings win over the questions above:
- A generic rule that the project keeps violating is still generic. Replace it with a narrow rule that names the path and the failure.
- A generic frame around a real exception, or a generic heading over domain rows: keep only the exception or the rows.
- A line with a concrete path, command, version or number stays.
- You cannot tell: keep it and report it. A lost fact costs a failure, an obvious line a few tokens.

Example: "Always write tests. Mock external dependencies. Note: only integration tests here, against a real DB, because every past bug lived in the ORM layer." becomes "No unit tests here - integration tests only, against a real DB: every past bug lived in the ORM layer."

## Return and check

Add under each file's key. Quote deleted lines verbatim: an ignored file has no diff to recover them from.

```
"hard": {"paths_verdict": [{"entry": "<glob>", "verdict": "<table above>"}], "globs_declared": ["<every glob the file declares now>"],
  "obvious_deleted": [{"line_no": 0, "line": "<verbatim>", "reason": ""}],
  "domain_kept": ["<line a shallow purge would cut>"], "discriminator_uncertain": ["<line left in place>"]}
```

Checker list: each `obvious_deleted` line was generic; each `globs_declared` entry resolves by both probes; each `domain_kept` line still stands; each `discriminator_uncertain` line gets KEEP or DELETE; a file cut below half of its lines is read again in full.
