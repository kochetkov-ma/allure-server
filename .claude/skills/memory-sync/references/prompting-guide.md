<!-- brewcode-meta: version=8.5.0 content_version=8.1.0 generated_by=brewdoc:memory-sync-setup -->
# Prompting Quality Guide

For instruction files only. `claude` = Claude instructions, `openai-only` = the Codex projection, `both` = either. Name models by alias (`opus`, `sonnet`, `haiku`, `fable`). Vendor pages in the legend (checked 2026-12-22) are evidence, not authority over house budgets, tests, review and consent.

| # | Rule | Applies | Detect | Rewrite | Source |
|---|---|---|---|---|---|
| 1 | Role and output contract first | both | unclear role or return shape | role, return shape, then limits; name every required report field; `sonnet` may drop unnamed ones | PEBP, SA |
| 2 | One directive per reader | both | said twice to one reader | keep one and a pointer; readers who cannot see it keep their copy | CCBP, PEBP, HOOK |
| 3 | Evidence settles contradictions | both | two instructions cannot both hold | the verified one; not checkable: leave both, report | O5, house policy |
| 4 | Say what to do | both | a prohibition hides the wanted action | "do Y"; safety, consent, ownership and incident-backed prohibitions stay | PEBP |
| 5 | No decorative capitals | both | MUST, NEVER, CRITICAL as emphasis | plain words of the same strength; hard stops stay | PEBP, house policy |
| 6 | Goals, not reasoning scripts | both | "think step by step" | outcome and checks; dependent steps stay | PEBP, O7 |
| 7 | Self-checks fit the model | claude | "double-check your work" | delete; for `haiku` below `effort: high` or `sonnet` at `low` one concrete check (command, pass or fail, what to report if it cannot run). Required tests, checkers and CI stay | OPUS5, SONNET55, HAIKU55, PEBP, O8 |
| 8 | Bounded delegation | both | no criterion, overlapping ownership | scope, consumer, acceptance; no invented spawn limit | SA, OPUS5 |
| 9 | Scope is explicit | both | one example stands for all cases | "every file matching X" | SONNET5 |
| 10 | Tables for data, steps for order | both | a procedure inside a table | numbered steps | CCBP, O9 |
| 11 | Concrete, not adjectives | both | "clean", "thorough", "good" | a file as the pattern, or before and after | PEBP, SONNET5 |
| 12 | House artifact budgets | both | SKILL.md body over 500 lines, agent `.md` over 1500 words, hook `additionalContext` over 9000 chars (session) or 500 chars (per prompt) | move overflow to `references/`; contracts stay whole | SKC, HOOK, house policy |
| 13 | Answer length follows the output contract | both | no length given | state it; inherited limits stay | PEBP, OPUS5, O6 |
| 14 | `[DICT: ...]` only where it pays | both | file under ~150 lines, or under 5 short forms used 3 times each | write the words out | house policy |
| 15 | Codex discovery | openai-only | re-read in mid-run assumed, chain near 32 KiB | read once per run; `project_doc_max_bytes` caps the sum, 32 KiB by default; `AGENTS.override.md` before `AGENTS.md`, nearer folders win | O1-O3 |
| 16 | Commands, style and conventions only | both | history, marketing, task state | move out | O4 |
| 17 | No claimed authority | both | a file claims system rank | delete the claim | O13, O1 |
| 18 | Done and stop are defined | both | "keep working until done" | done criteria; approval gates stay | O10 |
| 19 | Fossils | both | retired model or migration rule | today's rule; a line with a model id is REPORTED, never changed | house policy |
| 20 | Review scope stays | claude | advice that shifts the asked severity | the asked scope and its filter stage stay | OPUS5, SONNET5 |
| 21 | A style rule names its kind of text | both | 'be concise', 'drop articles', 'fragments are fine' with no artifact named | scope it ('in rule files: one line per rule') or delete it; an already scoped rule stays. `/doctor prompt-audit` flags the blanket form, in memory files too | CC 2.1.354 |

## Lossless guard

A rewrite never changes a path, flag, threshold, numeric limit, version, a pinned model id, a prohibition tied to a past failure, or a fixed list of modes or verbs. If it would, leave the line and report it as `uncertain`.

Return each rewrite, short and verbatim: `"prompt_quality": [{"rule": 1, "line": 1, "before": "", "after": ""}]`.

## Legend

PEBP, OPUS5, SONNET5, SONNET55, HAIKU55 = https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/ + `claude-prompting-best-practices` (links the page of each model), `prompting-claude-opus-5`, `prompting-claude-sonnet-5`, `prompting-claude-sonnet-5-5`, `prompting-claude-haiku-5-5`. CCBP, SA, SKC, HOOK = https://code.claude.com/docs/en/ + `best-practices`, `sub-agents`, `skills`, `hooks`. O1-O4 = https://learn.chatgpt.com/docs/agent-configuration/agents-md. O5, O6, O9, O13 = https://developers.openai.com/api/docs/guides/prompt-engineering; O7, O8, O10 = the same folder, `reasoning-best-practices`, `evaluation-best-practices`, `reasoning`.
