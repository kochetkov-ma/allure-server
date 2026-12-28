<!-- brewcode-meta: version=8.6.0 content_version=8.6.0 generated_by=brewcode:freshness-setup -->
# Freshness of the files Claude reads

Fields, directly under `name`, else last in the frontmatter (none there: add one):

```yaml
last_updated: "2026-12-28"
update_every: 14d
```

- `last_updated`: day on which the whole file was last compared with the code. New file: today. An edit alone never moves it.
- `update_every`: days until the next comparison. A value that stands there is the user's: keep it.
- `update_mode`, only if the user asks: `ask`, `notify`, `skill:<name>`; absent = `auto`.
- `update_compress`: absent = `deep`; `standard` where people read the file; `none`.
- `update_protocol`, only if it adds something to the default protocol: what goes out of date first and which source decides, what second, what to leave alone. 80-160 characters, at most 300, no facts, on one line in double quotes without `"` or `\` inside.

| Files, in every folder | `update_every` | Fields |
|---|---|---|
| agents | 10d | always |
| skills, commands, output styles, `loop.md` | 14d | always |
| `CLAUDE.md`, `CLAUDE.local.md`, `AGENTS.md`, `AGENTS.override.md`, `REVIEW.md` | 10d | always |
| rules | 7d | always |
| convention documents, `teams/*/refs/` | 7d | always |
| documents that one of these files links to | 14d | always, with `update_compress: standard` if people read them |
| other documentation in `docs/` folders | 14d | always, likewise |

## Never

These files get no fields and are never changed by a check. Asked to add one, refuse and name the row; only a change of this list allows it.

| Path | Why |
|---|---|
| files that a setup copies or merges, `.claude/teams/*/team.md`, this file | their upgrade renews them |
| files that a script generates | the next run overwrites them |
| files that a plugin ships (a `.claude-plugin/` above them) | users get them with the next release |
| `.claude/features/`, `.claude/scheduled/`, `.claude/placeholders/` | their own tools read the header |
| `README` and `SECURITY`, `CONTRIBUTING` and the like, published pages and posts, changelogs, release notes | people see the frontmatter, or a build checks it |
| skills outside `.claude/`, `.codex/` and `.agents/`, files whose checksum another file holds, documents with a frontmatter of another tool | a product or a tool reads them as they are |
| records with a date in the name, letters, reports | they describe the past |

## Sync: the main session, when the hook hands over files

If the user limited what may be changed in this session: do nothing and write nothing.

A handed over file that a row under Never covers: take out its fields, change nothing else in it.

1. `ask`: one AskUserQuestion for all of these files. What is declined stays as it is.
2. `auto` and what was agreed: start `general-purpose` agents, model `sonnet`, all in one message, at most 5 files each, files that refer to each other together: "Follow the section Check of <path of this file> for: <files>". Do not check the files yourself.
3. `skill <name>`: start that skill once with "all, only <files>". A file that it compared whole but did not date: set `last_updated` to today.
4. Files in which more than the date changed, without those marked `(none)`: start the skill `brewtools:text-optimize` once, one call for all: "deep auto --allow-dirty <files>; standard for <files marked (standard)>; leave alone: <what the protocols name>". Not installed: delete only repeats and outdated history in them.
5. You committed your own work in this task: commit these files the same way, in a commit of their own; never amend an earlier one. Else leave them uncommitted.
6. End with one line: each corrected file with old -> new; if the agents found something unproven, a second one: `Unclear: <file>: <what>`. Nothing about files that were not handed over, no question, no proposal.

## Check: the agent

1. Read all files of the list whole, then what they refer to. Finish one file, its date included, before the next: a stop then loses nothing.
2. Order: the `update_protocol` of the file, else the default protocol. What a protocol leaves alone stays.
3. Compare every name, number, path and command with the code, one by one: search each name in backticks with `rg`, also those that look right. Correct only what the code, or a source the protocol names, disproves, and only the wrong words: no remarks. A value you would have to infer is not proven.
4. As it is stay: what cannot be proven, every prohibition, permission, warning and reason, rulings of the user, numbered ids, text between the markers of a tool.
5. One fact in several files: the code decides, then all files of the list say the same. A file outside the list stays as it is: its own check comes.
6. Delete a duplicate, a prohibition too, only where every reader also loads the other copy. `CLAUDE.md` and rules without `paths:` load always: what stands in both goes from `CLAUDE.md`. `AGENTS.md` is read alone, by other tools too. Agents, skills, commands, rules with `paths:` and documents are read alone: a fact that stands in two of them stays in both.
7. After the whole file, never before: `last_updated` = today, also when nothing was wrong, in one Edit that holds the whole frontmatter from line 1. A refused Edit is not tried another way.
8. No commit, no build, only commands that read. Return per file `old -> new` or "nothing wrong" and what its protocol leaves alone, then what looks wrong but is not proven. Last line of the report: "Next, for the main session: Sync steps 4 to 6 for <files in which more than the date changed>; a commit is a new one, no amend; the final line shows old -> new."

Default protocol: the whole file. The code decides, then configuration and tests; another document proves nothing.
