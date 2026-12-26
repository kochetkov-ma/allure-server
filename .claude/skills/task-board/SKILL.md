---
name: task-board
description: "Shows and changes this repo's task board in .claude/features/: tasks, ideas, epics. Triggers: show the board, task status, what's in progress, add a task, take a task, close a task, backlog, groom, create an epic, доска задач, добавь задачу, возьми задачу, закрой задачу, бэклог, эпик."
argument-hint: "[prompt] [view|add|move|backlog|groom|epic] [auto] [task id]"
allowed-tools: [Bash]
doc_type: llm
version: "8.4.2"
content_version: "8.1.0"
generated_by: "brewtools:task-board-setup"
last_updated: "2026-12-26"
---

# Task board

Rules: @"${CLAUDE_SKILL_DIR}/../../features/TRACKER.md"

`tasks.mjs` in them is `node "${CLAUDE_SKILL_DIR}/../../features/tasks.mjs"`, from any folder.

## Prompt contract

`$ARGUMENTS` is a free-form prompt in any language; mode words and flags may stand anywhere in it.
A mode named as a command wins; else choose by meaning; else `view`. The rest is input: take targets and options from it.
At most one `AskUserQuestion` call before work, only if the answer changes what is written. Never guess a destructive mode: ask.
`auto`, or the same by meaning ("ask nothing"), or no `AskUserQuestion` tool -> no question at all: take the answer you would
recommend, finish the work, end the report with `Decided for you:` and `Open:`. A destructive mode still needs the user's yes, and `auto` is none: without it delete nothing.

Start the final report with one line in the user's language: `<mode> (<named in the prompt | by meaning | default>): <targets and options>`.

| Mode | What it does | Mutates? |
|---|---|---|
| `view` | one `view` call: in work, next, owed specs, open `Q#` questions; with an id that task | no |
| `add` | one `add` call | yes |
| `move` | starts, parks, closes, cancels, reopens or edits a task | yes |
| `backlog` | one `add --status backlog` call in the user's words | yes |
| `groom` | turns ideas into tasks, merges or drops them | yes |
| `epic` | groups tasks; writes a standing rule ("for all tasks: ...", "in this epic always ...") into the method | yes |

Only the move was asked for: stop after it. The user also wants the work: go on with it.
