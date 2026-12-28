---
name: memory-sync
description: "Syncs this project's instruction files with the code: corrects stale facts in CLAUDE.md, AGENTS.md, rules, skills, agents, commands and memory, removes duplicates, shortens; documentation only where the project allows it. Triggers: sync memory, update CLAUDE.md, memory drift, audit agents, обнови CLAUDE.md, синхронизируй память, память устарела, полная синхронизация."
user-invocable: true
argument-hint: "[prompt] [<full|all|hard|context>] [<session|branch|commit A..B>] [free-form focus]"
allowed-tools: Read, Edit, Bash, Agent
model: opus
---
<!-- brewcode-meta: version=8.6.0 content_version=8.6.0 generated_by=brewdoc:memory-sync-setup -->

# Memory sync

You make this project's instruction files true, then smaller. All together they never grow.

## Prompt contract

`$ARGUMENTS` is a free-form prompt in any language; words may stand anywhere in it and count by meaning. This skill never asks a question: what stays open goes into the report.

| The prompt says | Files it takes | Word for `start` |
|---|---|---|
| nothing | every instruction file not in sync: changed, never read, or naming something that changed | none |
| `session`, `branch`, a commit or a range | only those that this conversation, this branch or that range made stale | `named` |
| `all` | every instruction file, in sync or not | `all` |
| `hard`, "too much context" | as `all`; also deletes what every model knows and narrows the `paths:` of rules | `hard` |
| `full` | as nothing, and the documentation where this project includes it; beside `all` every document of it | `full` |
| the documentation, in clear words | as `full`, whatever the project says | `docs` |
| `context`, "without documentation" | no documentation in this run | `context` |
| a limit: "only rules", "leave the agents alone" | the kinds of files it leaves | `only=rule` or `out=agent,command` |
| single files: "only CLAUDE.md" | of the files above only these, also a document the project leaves out | `file=<path from the project folder>`, once per file |

- You start it yourself without words: `named`, no other word. Words you give count as if typed.
- `full` alone never becomes `docs`. With `POLICY context` say in the report: "Documentation was left alone. For one run: `/memory-sync full with documentation`; for good: `/brewdoc:memory-sync-setup upgrade, include documentation`."
- Kinds: `claude-md agents-md local rule skill command agent style convention team prompt review e2e own import memory agent-memory`, facts checked only: `settings hook workflow mcp ci board`, documents: `doc`.
- The rest of the prompt is the focus: it orders the work, never drops a file.

Start the final report with one line in the user's language: `<words> (<named in the prompt | by meaning | default | started by Claude>): <files, focus, limits>`.

## 1. Start

First list what changed: old and new names, paths, commands, env vars and values. `named`: from this conversation, or from `git diff <default branch>...HEAD`, `git show <commit>`, `git diff <a>..<b>`; else what this conversation did, if anything. Default branch: `git symbolic-ref --short refs/remotes/origin/HEAD`, without an answer the one `references/project.md` names, else the local `main` or `master`. Then one Bash call, one term per line:

```
bash "${CLAUDE_SKILL_DIR}/scripts/verify.sh" start <words> <<'TERMS'
src/old-name.ts
MAX_UPLOAD
5 MB
TERMS
```

Below `V` = `bash "${CLAUDE_SKILL_DIR}/scripts/verify.sh"` and `RUN` = the printed folder: write both out, one call per Bash call, no variable. Exit code 1 = rows to settle. No `RUN=` line, or exit code 2 of any call: stop and report the line.

| Row | What to do |
|---|---|
| `CHANGED <commit> <n> files` | code moved since the last sync, and only files that name those paths were found. Look before you call anything in sync: `git diff --stat <commit>`, then the diff of files that can hold a value, name, command, path or limit; above about 300 lines one `Explore` agent lists them, old -> new. **None** (tests, formatting, inner code): one look is enough, go on; without `SELF` or `UNIT` rows `V mark RUN`, report "in sync", end. **Some:** `V start seen=RUN <the same words>`, which drops RUN, with the old values as terms, as code and as prose write them (`30 min`, `30 minutes`) |
| `IN-SYNC` | `V mark RUN`, report "already in sync" with the `STALE-DOC` rows, end. If the row names other files that are due, say that only the limited part is in sync |
| `SELF` | few files: step 2a. Its rows, and those of `UNIT`: path, lines, treatment, reason |
| `UNIT <n> <owner>` | step 2b |
| `MORE` | until this row stays away: after `mark` run `V start` again, with only the `file=` words as printed, or, if it prints none, with the words of this run without `all`, `hard`, `seen=` and terms; focus, limits and Hard: yes stay in the briefs, and a hard run treats `SELF` as one unit of 2b. A `named` run ends here: report the rest, the next `/memory-sync` takes it. An interrupted run goes on the same way |
| `ROOT=` | the shell stands outside the project folder: paths count from the printed one, name it in every brief |
| `SKIP` | a file named with `file=` that is not taken, and why: say so |
| `NOTE` | a submodule or a repository inside this one changed: its content is not followed, say so. Files of it that you edit are committed there |
| `POLICY`, `NO-RECORD` | whether documents are taken; first sync on this machine, so everything counts as never read |
| `BROKEN`, `OVER`, `LINK`, `UNKNOWN`, `STALE-DOC` | dead reference; a `MEMORY.md` too long to load whole; dead link of an instruction file; folder below `.claude/` without a treatment; document that is out of date and not in this run. Fix `BROKEN` in files of this run, report the rest |

Treatments: `edit`; `check` = facts are checked and reported, the file is never edited; `people` and `model` = documents, by `references/docs-guide.md`.

## 2a. `SELF`: no agent

Read `references/project.md` below the tables you need, then the files. Per file: correct what is no longer true, delete what is gone, add only what a later session cannot see in the code. A second copy of a fact in these files goes. No rewording. The rules under "Edits" in `${CLAUDE_SKILL_DIR}/references/writer.md` bind you too: read that section first. Edited any: `V check RUN <files you edited>`, repair each `FAIL` and `GROW`. Then step 3.

## 2b. `UNIT`: one writer each, then one checker

All writers in one message. Write out paths; copy the rows as printed.

```
Agent(subagent_type="<owner>", model="opus", run_in_background=false, description="sync unit <n>", prompt="
GOAL: make these files true, then smaller. ROLE: only you edit them; others edit the other units now.
Read ${CLAUDE_SKILL_DIR}/references/writer.md and follow it. RUN: <RUN>. Hard: <yes | no>. Focus and limits: <text | none>.
FILES: <rows of the unit>
BROKEN: <rows for these files | none>
CHANGED: <the terms, old -> new | none: verify every fact>
DONE: the JSON of writer.md, nothing else.")
```

When a writer has reported: `V check RUN <its files>`. `OK` and `SAME` are done. These go back to a writer as one targeted fix: `FAIL`; `GROW`, unless a `paths:` repair or a salvaged memory row caused it, or lines that no writer reports: those somebody else typed meanwhile, leave them and name the file as open; `GONE`, unless `memory-guide.md` allows it. Then, unless it only shortened, one checker:

```
Agent(subagent_type="Explore", model="opus", run_in_background=false, description="check unit <n>", prompt="
GOAL: prove or disprove each change against the code. Read ${CLAUDE_SKILL_DIR}/references/checker.md and follow it.
RUN: <RUN>. Hard: <yes | no>. FILES: <rows>. REPORT OF THE WRITER: <its JSON>")
```

The reports may come as the result of the call, as a message or as a notification. Not there yet: end the turn with `[memory-sync] RUN=<RUN>, waiting for: <units>`. An agent that fails is started once more; then its files stay open. Never do a checker's work yourself.

## 3. Close

A limit of the prompt binds here too: a file it leaves out is named, never edited; what the `update_protocol:` of a file leaves alone stays, leftover copies too.

1. `dedup_cross` rows, only when no agent runs: read both places. In both: keep the home (`memory-guide.md`), cut the other. In none: restore the line from `RUN/base/<file>`.
2. `V final RUN '<old value>' '<old value>'` with every old value that was corrected or removed, each as the shortest text only this fact has. `FINAL` is its last row; `TOTAL` = lines before and after, instructions must not grow.
   - `COPY`: the old value still stands there. Correct it too, or say why it means something else.
   - `COPY-DOC`: a stale document outside this run: name it.
   - `LOST`: a backticked word, a number, a link or a limiting word (not, only, unless) of the old text is gone. It was false or stands elsewhere: name where. Else put the words back.
   - `LANG`: added words in another alphabet. `Language:` in `project.md` allows them, else rewrite them.
   - `OUTSIDE`: a file changed or disappeared that this run may not edit: say so, undo nothing.
3. Run the commands that `project.md` names for after an edit, no other build or test. You edited after a check: `V check` again and read `git diff -- <file>` of each such file; more than two files: one checker.
4. `V mark RUN <open files>` records the rest as in sync and sets `last_updated` in files read whole that have `update_every` or were edited; `MARKED` gives both numbers, a file read only for one term may stay unread. Open = a `FAIL`, a refused edit, a claim of the checker that nobody settled, a `check` file with a wrong fact that still stands. Dead scripts of the project and proposals are report lines, not open files. `OLD-TEXT <file>`: Git does not hold the text this run replaced, its copy lies there until the system clears its temporary folder: name it in the report.

A refused `Edit` whose text says how to send it again: do exactly that, once. Any other refused `Edit` is not repeated: the file stays open and the report gives the line. In `claude -p` add that edits below `.claude/` need `--permission-mode auto`.

The work of this conversation is committed already: commit the edits of this sync the same way, on their own. It is still to be committed: leave them, they go in with it. Nobody commits here: leave them and say so. A sync is no large task: never start another one because of it.

## 4. Report

In the chat, short: files changed with lines before and after; facts corrected, `old -> new`; removed and why; findings in `check` files with the setup that fixes them; open files; stale documents; unknown folders; what an agent or skill does wrong. Nothing to say: leave the line out.
