---
name: task-spec
description: "Writes the spec of a board task. Triggers: write the spec, spec this task, system design, design doc, architect this, design review, spec is stale, scope changed, спека, напиши спеку, спланируй задачу, системный дизайн, архитектура задачи, продумай архитектуру, дизайн-документ, привлеки архитекторов, скоуп поменялся."
argument-hint: "[prompt] [short|full] [auto] [task id]"
allowed-tools: [Bash]
model: opus
doc_type: llm
version: "8.4.2"
content_version: "8.1.0"
generated_by: "brewtools:task-board-setup"
last_updated: "2026-12-26"
---

# Task spec

Writes `tasks/<ID>/spec.md` on the board. Rules: @"${CLAUDE_SKILL_DIR}/../../features/TRACKER.md"

`tasks.mjs` in them is `node "${CLAUDE_SKILL_DIR}/../../features/tasks.mjs"`, from any folder.

## Prompt contract

`$ARGUMENTS` is a free-form prompt in any language; mode words and flags may stand anywhere in it.
A mode named as a command wins; else choose by meaning; else the task's `spec:` level, `short` if that is `none`. The rest is input: take targets and options from it.
At most one `AskUserQuestion` call before work, only if the answer changes what is written. Never guess a destructive mode: ask.
`auto`, or the same by meaning ("ask nothing"), or no `AskUserQuestion` tool -> no question at all: take the answer you would
recommend, finish the work, end the report with `Decided for you:` and `Open:`. A destructive mode still needs the user's yes, and `auto` is none: without it delete nothing.

Start the final report with one line in the user's language: `<mode> (<named in the prompt | by meaning | default>): <targets and options>`.

| Mode | What it does | Mutates? |
|---|---|---|
| `short` | you write the spec alone, no agents | yes |
| `full` | one architect per touched domain, your merge, one review | yes |

## 1. Task

`view <ID>` lists its files; without an id match the prompt to the tasks of `view`. No such task: `add` it first. The level changes, or there is no `spec.md`: `set <ID> --spec <mode>`. Read the task file, `spec.md`, an old `design.md`, the spec of its epic and the references that matter.

An existing spec is updated, not started again: S#, D# and Q# keep their numbers, a decision that no longer holds is marked superseded.

## 2. `short`

Read the code the task touches, choose the approach, go to 4.

## 3. `full`

| agent | domains | specialty |
|---|---|---|
| `allure-backend` | API | REST API, services, data, security, plugins |
| `allure-web` | WEB | pages, JTE templates, htmx, Tailwind |
| `allure-build` | BUILD | Gradle, Docker, Helm, workflows, user docs |

1. **Architects:** one per touched domain: its agent from a table above, else the project agent whose description owns that code, else the built-in `Plan`; at most 3, all in one message. More domains: join the closest ones and propose an epic in the report. Brief:

```
Design the <domain> part of <ID> "<title>". Read only, change nothing.
Read: <task file, spec, references>. Settled: <D#, answers of the user>. Other architects, now: <domains>.
Return at most 800 words in English, with file:line: how it works today; components, contracts, data, failures; what you need from the other domains; steps with checks; what you would not build; open questions. Name each S# you cover.
```

2. **Merge:** one text, not one per domain. Where they disagree, decide: a D# with the rejected option.
3. **Review:** save the draft (4), then one `general-purpose` agent: "Review <spec path> against <task file> and the code. Change nothing. Find: domains that do not fit together, an S# without a step, wrong claims about the code, anything not needed. Per finding: place, claim, file:line, fix."
4. **Fix once:** check each finding against the code and correct what is confirmed. What stays open becomes a Q#. No second round.

Every `Agent` call names `run_in_background: false` and `model: "opus"`, or the model of the agent's own file. The result says `Async agent launched successfully`, the default in a terminal: end the turn and go on when every agent has reported. Otherwise the call waited: go on at once; the report stands in the result or, in auto mode, in the agent's message that the result names.

## 4. Write

`put <ID> spec.md -` with the full text under the headings of the skeleton. Above 2,500 words a domain's design goes to `spec-<domain>.md`. Never invent an answer: an unknown is a Q#, `blocking` only if the task cannot be finished without it.

## 5. Report

The approach in 2-3 lines, decisions, agents used, then the open questions by number, blocking first. The user asked for the work too: go on with it, blocking questions first.
