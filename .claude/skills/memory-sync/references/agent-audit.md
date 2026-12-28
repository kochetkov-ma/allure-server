<!-- brewcode-meta: version=8.6.0 content_version=8.6.0 generated_by=brewdoc:memory-sync-setup -->
# Agent and Skill Audit

For every agent, skill and command file in your unit, also when its facts are right. Checks that only this project has stand in the House rules of `project.md`.

Read the whole file. List what the body does: tools it uses, paths it claims, agents it names. Check that list against the file system, never against the file's own claims. `git ls-files` misses ignored trees, and in a Git pathspec `*` crosses `/`.

```bash
find -H .claude/agents -name '*.md'   # roster, three calls
find -H .claude/skills -mindepth 2 -maxdepth 2 -name SKILL.md
find -H .claude/skills -mindepth 3 -maxdepth 3 -path '*/references/*.md'
grep -oE 'mcp__[a-z0-9_]+__' "<file>" | sort -u   # MCP servers it names
grep -rnE 'subagent_type|agent\(|<agent name>' --include='*.js' --include='*.mjs' --include='*.py' --include='*.md' . | grep -vF "<agent file>"   # call sites
```

## Agents

| # | Check | Pass | Otherwise |
|---|---|---|---|
| 1 | `name:` | equals the file name without `.md` | fix the key, never the file name: others cite the path |
| 2 | `description:` | role first, then triggers | rewrite with the triggers its callers use |
| 3 | triggers | phrases a user types, not the role again | replace |
| 4 | `tools:` | exactly what the body uses | remove a tool the body never uses; `Write` or `Edit` on a read-only agent is a defect. A tool only implied by the prose (`Agent`, `Skill`, `WebFetch`): report |
| 5 | search | a body that searches declares `Bash` (`rg`, `find`), or `Grep, Glob` without `Bash`: next to `Bash` both are dropped. No `tools:` key: passes | neither declared: add `Grep, Glob` to a read-only agent, `Bash` to one that already writes. Never strip a declared `Grep`/`Glob` |
| 6 | `model:` | set only when the work needs it | drop it, or give the reason in one clause |
| 7 | owned paths | each resolves today | repoint; surface gone: report a dead agent |
| 8 | `mcp__<server>__*` | a configured server | repoint or remove; tool names inside a live server cannot be checked offline |
| 9 | handoffs | the named agent exists; a skill in `skills:` lacks `disable-model-invocation: true`, which blocks the preload | repoint or delete |
| 10 | scope | says what it does not own, fits its neighbours | add the exclusion; two agents claim one area: report |
| 11 | output | the return shape is stated | report |
| 12 | restated rule | none | DEDUP: pointer to the rule; if the rule is in a file of another unit, `dedup_cross` |
| 13 | prompting | no open row of `prompting-guide.md` | rewrite and cite the row |
| 14 | seat sources | all four read before any edit | read them first; without them no edit |
| 15 | seat contradiction | the body agrees with every call site and keeps each contract line: return field, tool name, command, id, threshold, status string | quote both texts and report; fix alone only a side that names something gone, and say which |

A runtime seat is an agent that a program spawns: a workflow, a script, a skill with `subagent_type`. Its four sources are the body, the prompt text of each call site, the constant blocks the caller inserts, and every other call site of the same seat.

## Skills

Other tools read a skill in `.codex/` or `.agents/`: only checks 1, 2, 5, 6, 8 and 9 count there.

| # | Check | Pass | Otherwise |
|---|---|---|---|
| 1 | `name:` | equals the folder name | fix the key |
| 2 | `description:` | one line, action first, with triggers | rewrite |
| 3 | `allowed-tools:` | only what the body uses | trim |
| 4 | `argument-hint:` | exactly the modes the body has | correct the hint |
| 5 | paths | each exists | repoint or delete |
| 6 | commands | each runs here today | replace; not checkable here (CI only, another machine): report, never delete the step |
| 7 | agents | each is in `.claude/agents/` or is `Explore`, `Plan`, `general-purpose` | use a real name |
| 8 | references | each cited file exists, each file is cited | fix the citation; not cited: cite or report |
| 9 | reference use | a named phase reads it, for a stated reason | report as dead weight |
| 10 | placeholders | none, except tokens the skill fills at run time | report: its setup did not finish |

Frontmatter keys change between Claude Code versions. Judge them by the project's own files, never from memory. Unknown key: report, never strip; `last_updated` and `update_*` belong to `.claude/freshness.md`, leave them. Add a missing key only if the other files of that kind have it; a key in 1 of 20 files is a candidate for deletion.

## Fix or report

Fix: agent checks 1-9, 12 and 13, skill checks 1-8, dates, wording. Report every change of what an agent owns or does: scope, ownership moved to another subsystem, agents merged, split or deleted, two owners of one area, a missing output shape, an implied tool, a seat contradiction. That is a design decision of the user.

## Reporting shape

```
"audit_fixed": [{"check": "agent-5", "was": "", "now": ""}],
"audit_reported": [{"check": "agent-10", "finding": "", "evidence": "<command or path>"}],
"runtime_seats": [{"seat": "", "sources_read": [], "contradictions": [{"a": "", "b": "", "where": ""}]}]
```
