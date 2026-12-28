---
doc_type: llm
version: "8.6.0"
content_version: "8.5.1"
generated_by: "brewcode:superreview-setup"
last_updated: "2026-12-26"
---

# Report layout (allure-server)

`review.sh report` stores it as `{REPORT_DIR}/REPORT.md`. Priorities come from `validator.md` section 2, the verdict from step 5 of `SKILL.md`, scope shapes and rules from `scope.md`.

At `QUICK` write only the header, Intent, Gates, Findings, Verdict, Numbers and Next. Leave out every section marked `(DEEP)`: an empty table would read as "checked, nothing found".

````markdown
# Super Review — allure-server

**Generated:** {date and time}
**Mode:** {MODE} (branch {BRANCH}, range {RANGE})
**Depth:** {QUICK: intent pass and gates{, without a request the coordinator's own look}; experts, scope pass and validation not run | DEEP: experts, scope pass, validation and intent pass}
**Focus:** {focus order used}
**Files reviewed:** {COUNT}, {TEXTS} of them texts
**Not reviewed:** {the `WARN` line with the files that no pattern takes, verbatim | nothing}
**Sanctioned scope:** task {id | none} / issue {id | none | not reached} / decisions {ids | none}; {K} of {COUNT} files outside   (DEEP)
**Gates:** {name OK | FAIL | not run (what)} / ...
**Intent pass:** {ALIGNED | MINOR DRIFT | MAJOR DRIFT | not run (reason)}
**Validation:** {all N findings validated | U UNVALIDATED of N, run INCOMPLETE (reason) | not run (QUICK)}
**Agents run:** {group -> agent, ...}{, DEGRADED: group -> Explore} | intent-guard only (QUICK)
**Preflight:** {OK | every other WARN line}

| P0 | P1 | P2 | P3 |
|---|---|---|---|
| {N} | {N} | {N} | {N} |

## Intent: asked and delivered

**VERDICT: {verdict and clause of intent-guard, verbatim}**
{or: **INTENT PASS NOT RUN** — {reason, verbatim}. Nobody checked whether this is what was asked for; the run is INCOMPLETE, even with green gates and no findings.}
{or, at QUICK without a request: **NO REQUEST TO JUDGE AGAINST** — {missing sources}. The coordinator read the change; those findings are its own and UNVALIDATED.}

**Sources:** {its Sources line}
**Later corrections by the user:** {quoted in order | none}

| # | Asked (verbatim) | Source (tier) | Delivered (evidence) | Why drift | Rule | Severity | Correction |
|---|---|---|---|---|---|---|---|

## Scope discipline   (DEEP)

**Baseline:** {KNOWN | UNKNOWN (reason, findings capped at P2) | INFORMATIONAL}; task {id, file | none}, issue {id "title" | none | not reached}, decisions {ids | none}
**Acceptance criteria covered:** {c} of {total}
**Scope ids done as claimed:** {c} of {total boxes or `in` ids} ({u} honestly unfinished | not ticked)   {only if the task has scope ids `S#`}
**Delivery:** D1 {n} / D2 {n} / D3 {n}{ / D5 {n}, only with a `## Scope` table}; reductions: {none | accepted, recorded in {where} | unrecorded, D4}
**Closeout:** PR {id}: body {OK | C1}, `Closes`/`Refs` {OK | C2}, issue comments {OK | C3}, AI attribution {none | C4} | **PR: none**

| File:Line | Shape or rule | Sanctioned? | Who else is hit | Problem | Fix |
|---|---|---|---|---|---|

**Scope gate:** {not triggered | each question and answer, verbatim | not available, priorities kept, `unconfirmed-sanction`}

## Gates (verdict `CONFIRMED-BY-EXECUTION`)

| Gate | Result | First errors, or why it did not run |
|---|---|---|

{Pre-existing gate failures, each with its proof from the commit before the change; for a folder, a file or the whole project the failures "outside the reviewed files", without a priority}

## Findings, P0 to P3

Verdict of each row: `CONFIRM`, `CONFIRMED-BY-EXECUTION` (gate), `CONFIRMED-BY-EVIDENCE` (intent-guard) or `UNVALIDATED`. No other value and no blank.

| ID | Priority | Verdict | Source | File:Line | Category | Severity | Rule | Title | Suggestion |
|---|---|---|---|---|---|---|---|---|---|

## Architecture and borders   (DEEP)

| File:Line | Invariant | Problem | Fix |
|---|---|---|---|

## Reuse and duplicates   (DEEP)

| New code | Existing | Similarity | Action | Note |
|---|---|---|---|---|

Action: REUSE (90-100%, import it) | EXTEND (70-89%, add parameters) | CONSIDER (50-69%) | KEEP_NEW (below 50%, with the reason).

## Over-complexity   (DEEP)

| File:Line | What | Rule | Simpler shape |
|---|---|---|---|

## Dropped in validation   (DEEP)

| Title | Reason |
|---|---|

## VERDICT

**{APPROVED | CONDITIONAL | REWORK}{ - INCOMPLETE (reason)}**

## Numbers

Candidates {N} = confirmed {N} + by execution {N} + by evidence {N} + **UNVALIDATED {N}** + dropped {N}
Intent {N} / scope {N} / over-complexity {N}; agents {N}; files {COUNT}

## Next (this review fixes nothing)

- {MAJOR DRIFT: this is not what was asked for; settle that before any other finding | MINOR DRIFT: accept or correct {N} small deltas | ALIGNED: the findings below concern quality only | intent not run: get the request, then repeat the intent pass}
- {QUICK: no expert looked at this, nothing here says the code is good. For the expert pass say "deep review".}
- Fix P0 and P1 first, then P2 and P3, in a new session with the agents of the routing table. Run the gates again after the fix.
- {scope findings: move the unsanctioned work to its own task and PR, or record the decision on the task and issue}
- {over-complexity above 0: run `/simplify` in the fix session, then review again}
- Optional: `/code-review` for one more pass over the diff.
{SETUP DRIFT lines}
````
