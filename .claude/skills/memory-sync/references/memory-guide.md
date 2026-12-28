<!-- brewcode-meta: version=8.6.0 content_version=8.6.0 generated_by=brewdoc:memory-sync-setup -->
# Memory Guide

Where a fact belongs, how to shorten it, what is never kept.

## Memory rules

Apply them to every memory row before the layers. A row deleted under rule 1 or 2 is never merged, moved or shortened.

1. **Context outranks memory.** Auto-loaded context is the CLAUDE.md family, rules, an agent's own definition and a skill body. A memory row that restates it is deleted, not reworded. The proof is a quoted line of the context file; without that line the row stays. If the line stands in a file of another unit, change nothing and return the pair in `dedup_cross`. If memory contradicts context, the memory row goes; if the memory looks more current, report the context as stale. Never keep both.
2. **Facts, not events.** A run, a decision, a measurement, a status, a run id, a branch or a task state is promoted into the durable lesson it taught, or deleted. The lesson says what happened and where, never when, and helps with work nobody has met yet. A row that still tells a story is deleted whatever its age. Other dates follow the project's convention.
3. **One subject, one row.** Merge rows about the same subject, not rows with similar wording. After a merge rewrite the index and repoint every `[[link]]` to the merged row.
4. **Two kinds of memory.** The memory dir loads for the main session and for subagents, not for `Explore`, other people or other profiles; a per-agent store only while its agent runs. A fact that everybody needs, or that stands in two stores, is a candidate for a rule: report it, do not move it. Rewrite each index so that it lists exactly the rows that survive.
5. **A store is born where the session ran**, not at the repo root, so stores appear in subfolders. Give each one a verdict with evidence:
   - ORPHAN: it lies inside a tree the project declares runtime or archived (an excluded path), or it is empty.
   - LIVE: its folder is or could be a working root, such as a task workspace or a module root. Never removed.
   - UNDECIDED: report it and keep it. A store left alone costs disk, a wrongly deleted one costs knowledge.

   Before an ORPHAN goes, judge its rows by rules 1-4 and merge the survivors into the LIVE store of the same agent. Then remove the store folder only, never its parent or a sibling.

Memory never carries orders. `MEMORY.md` is shown as information, not as instructions (2.1.348+): never move a rule into memory; a memory row that orders behaviour is REPORTED for promotion to CLAUDE.md or a rule.

## Layers

A fact lives in one layer: the narrowest one that still covers every reader, so the last matching row.

| Layer | Belongs here | Never here |
|---|---|---|
| User scope | preferences and prohibitions true in every project | anything that names this project |
| Root `CLAUDE.md`, `CLAUDE.local.md` (one machine or person), `AGENTS.md` | what the project is, its structure, commands, decisions across it | details of one subtree, content of a rule, task state |
| Nested `CLAUDE.md`, `AGENTS.md` | facts true only in that subtree; they win there | facts of the whole repo, copies of the root |
| Rules | constraints that must act on every relevant edit, with the narrowest `paths:` | stories, tutorials |
| Conventions | house style and reference patterns | constraints that must act on an edit |
| Memory dir | quirks and failures a later session would find out the hard way, one line with the cause | events, what context already says |
| Per-agent store | the same for one agent only | a fact another agent needs |
| Agent file | what the agent owns, its boundary, output and handoffs | project rules, another agent's work, a skill's procedure |
| Skill file | a named procedure with its phases | standing constraints |

A new fact that matches no row is dropped. Claude Code reads `AGENTS.md` only where no `CLAUDE.md` or `CLAUDE.local.md` exists, unless its Project instructions setting adds it; other tools read it too. Codex reads `AGENTS.override.md` instead of the `AGENTS.md` beside it.

User scope = `${CLAUDE_CONFIG_DIR:-~/.claude}` (its CLAUDE.md and `rules/`): REPORT, never edit. With `CLAUDE_CONFIG_DIR` set, `~/.claude/CLAUDE.md` and `~/.claude/rules` do not load (2.1.347+) unless the profile links or imports them; an import through a link outside the project asks for approval. A line there proves a duplicate only if this profile loads that file.

## Dedup

A duplicate is the same fact in two files, in any wording, or a pointer that repeats what it points at. The home is the narrowest layer that covers every reader; on a tie the first of rule, CLAUDE.md, convention, agent or skill file, memory dir. If every reader of the copy loads the home anyway, delete the copy; else it becomes a pointer in the words of the file, never a shorter restatement.

Not duplicates: a narrower fact with detail the home lacks, an exception stated where it applies, a subtree that overrides the default, a copy in `AGENTS.override.md`, `.codex/` or `.agents/`, whose readers do not load the home.

## Compression

Turn prose into an imperative line or a table row, merge passages on one subject, drop filler, replace sample code with `pattern: <path>`. Keep a reason only if it changes a decision. Every only, never, unless, owner, number and scope word survives.

Before: "Because the schema is shared across parallel workers and a per-method reset would race, the DB is reset per class". After: "Test DB resets per CLASS - parallel tests share the schema".

## Return and check

JSON for a memory home: `"memory": {"verdict": "kept|merged|promoted|deleted", "event": "promoted|deleted|none", "duplicate_quote": "<verbatim context line>", "store": {"verdict": "live|orphan|undecided", "evidence": "", "removed": "<dir | none>", "salvaged": [{"row": "", "into": "<live store path>", "merged_with": "<row | none>"}]}}`

Checker list:
- A duplicate delete stands only if `duplicate_quote` occurs verbatim in the named context file and states that fact.
- No surviving row is an event. Each index lists exactly the survivors, with no dangling `[[link]]`.
- A store removal stands only if rule 5 is proven on today's bytes, both stores belong to the same agent and unit, every `salvaged` row is present and only the store folder is gone.
