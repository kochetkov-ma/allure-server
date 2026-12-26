---
doc_type: llm
version: "8.4.2"
content_version: "8.1.0"
generated_by: "brewtools:task-board-setup"
last_updated: "2026-12-26"
---

# allure-server task board

A script does the mechanical steps; you write only content, in English.

## Files

Every task has its own folder `tasks/<ID>/`:

- `<ID>.md`: goal, reasons, Acceptance. It changes as little as possible.
- `spec.md`: the solution. `notes.md`: findings, progress. Scripts and other artifacts beside them.
- `local/`: what the user gave you, private or large files. Never in Git.

`board.md` is generated. No second list such as `TODO.md`. Other agents write only in the folder of their own task.

## Script

`tasks.mjs` below means `node .claude/features/tasks.mjs`, run from the project root. `add`, `set` and `put` write, `view [<ID>|<status>|archive]` shows, `check` repairs. A wrong call prints the usage.

- Write task files, specs, notes and methods only with it, never with Write or Edit.
- Text goes in through `<<'EOF'`, quoted. A command stays below 10,000 characters; send the rest with `put ... - --append`. `put` alone replaces the file.
- Tell the user about `FAILED`, `PROBLEM`, `DELETED`, `WAITS`, `LOCAL ONLY` and `OVER CAP`.

## Add

One call from what the user said. Read, search and ask nothing first; then report and stop.

```
tasks.mjs add <ID> '<title>' --priority <P> --spec <level> --body - <<'EOF'
## Context
<what and why, 1-5 lines>
Open: <what is not clear yet>

## Acceptance
- [ ] S1 <a result that can be checked>
EOF
```

- Id in capitals, such as `BUG-API-LOGIN-LOOP`: `T-` feature, `BUG-` defect or `M-` maintenance, then a domain if one fits (`API`, `WEB`, `BUILD`), then a short slug.
- P1 now, P2 soon (default), P3 nice to have.
- What the user did not say is an `Open:` line, never a guess.
- Files and links the user gave: one `--ref <path or URL>` each. Pasted text: next `put <ID> local/<name>.md -`, word for word.
- A raw idea: `--status backlog`, without `--spec`; the body is the user's words, untranslated.

## Spec level

- `none`: the request already says what to do, as in most fixes and small changes.
- `short`: one domain, but an approach must be chosen; also when in doubt.
- `full`: two or more domains; users of an API, a schema or stored data must adapt to the change; a new external dependency; or the user wants architects.

`OWED spec`: run `/task-spec <ID>` before any code; write no spec without it.

## Start, work, close

- Start, also a task that is already in progress: first `set <ID> --status progress --owner '<Git user name, or name of the agent>'`, then read the files it prints and settle the `Open:` lines. Of several `METHOD` files the first wins. `ALREADY progress`: compare the printed time with `date`. Changed in the last 30 minutes, not by this session: someone is at work, even under the same owner; ask first, under `auto` only report. Else carry on. Take over: `set <ID> --owner '<name>'`.
- Work: `put <ID> notes.md - --append` keeps what the next session needs. Other work you find goes to the backlog.
- Park: `set <ID> --status todo --note '<why>'`.
- Close: tick only what you saw proven. One command closes and commits:

```
tasks.mjs set <ID> --status closed --done S1,S2 --note '<result>' && git add <files of the work> .claude/features && git commit -m '<message>'
```

Stay on the current branch, also on `main`: create none. No `COMMIT` line in the output: Git ignores the board, commit only the work.

- Cancel: `set <ID> --status closed --force '<reason>'`, committed like every close.

Open boxes and blocking questions refuse the close: finish or ask. `--force` only if the user cancels the task or accepts the gap; the word `auto` is neither.

Add and start need no commit. Uncommitted changes below `.claude/features/` are usually theirs: no reason to stop, the next close takes them along.

## Backlog

Groom only when asked: `view backlog`, then per idea

- a task: `put <ID> <ID>.md -` with Context and Acceptance, `set <ID> --status todo --spec <level>`;
- a duplicate, or done already: only with the user's yes save what is new in the other task's `notes.md`, then `set <ID> --status dropped`, which deletes it; without one name it in the report;
- unclear: it stays, ask what it means.

## Epics and methods

Only when the user asks.

- Epic: `add EPIC-<SLUG> '<title>' --tasks <ID>,<ID> --body -`. Shared parts stand once, in its task file, `spec.md` or `notes.md`: the start of its tasks prints them.
- Method: `put project METHODOLOGY.md - --append` for all tasks (in `commons/`), `put <ID> METHODOLOGY.md - --append` for an epic or a task; without `--append` the rules already there are lost. In the user's words, only what differs from the wider one.

## Limits

The user sets the limits of the board and its archive in `.kit.json`: `cap`, `archive`. `OVER CAP`: propose which to close or set back to `backlog`. After a merge or edits by hand: `check`.
