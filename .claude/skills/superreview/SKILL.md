---
name: superreview
description: "Reviews allure-server changes, one report, changes no project file. Quick: gates and intent check. Deep: also domain experts, scope, validated findings. Triggers: review code, deep review, superreview, super review, quick review, validate changes, check architecture, check standards, check reuse, check scope, blast radius, scope creep, drift check, did I build what was asked."
user-invocable: true
argument-hint: "[prompt] [quick|deep] [<commit|branch|folder>]"
allowed-tools: Read, Bash, Agent, AskUserQuestion
doc_type: llm
version: "8.4.2"
content_version: "8.1.1"
generated_by: "brewcode:superreview-setup"
last_updated: "2026-12-26"
---

# Super Review (allure-server)

You coordinate one review and hand over one report: findings without duplicates, sorted P0 to P3, each with a verdict. The review is read-only: nobody edits project files, the board, an issue or a PR, and reviewers spawn no agents. If you run inside a subagent without the `Agent` tool, return the request to the main session.

## Prompt contract

`$ARGUMENTS` is a free-form prompt in any language; mode words and flags may stand anywhere in it.
A mode named as a command wins; else choose by meaning; else `QUICK`. The rest is input: take targets and options from it.

| Mode | What it does | Mutates? |
|---|---|---|
| `QUICK` | mechanical gates and the intent pass, one agent | only the report folder |
| `DEEP` | also domain experts, one scope pass and validation of every finding. For a request that asks for depth: deep, extended, thorough, audit, all experts, before merge or release | only the report folder |

- The mode is depth only: no flag, no question about it. A risky diff does not raise it: recommend a "deep review" at the end.
- What the prompt says about neither depth nor the scope to review is `{FOCUS}`.
- A run asks at most one question: the narrowing in step 1, or else the scope gate in step 4. Each stands alone and last in the reply. Nobody to ask (`-p`, subagent), or the prompt says to ask nothing (`auto`): go on and report the open point.

Start the final report with one line in the user's language: the first line of "Summary in the chat".

## Steps by depth — the ONE place the QUICK/DEEP fork is defined

| Step | QUICK | DEEP |
|---|---|---|
| 1 Scope of the review | yes | yes, with the scope baseline |
| 2 Route file groups to experts | — | yes |
| 3 Gates and `intent-guard` in one message | yes | yes, with experts, one scope pass and up to two general agents |
| 4 Validate every finding, scope gate | — | yes |
| 5 Merge, verdict, report, summary | yes, compact | yes |

A `—` step is skipped, and its fields in the report read `not run (QUICK)`. A small change may skip the general agents, never the scope pass: an edit in someone else's area hides best in a small diff.

**Validation invariant.** No finding ships without one of three verdicts: `CONFIRM` (from a validator), `CONFIRMED-BY-EXECUTION` (only gate rows, with command and output) or `CONFIRMED-BY-EVIDENCE` (only `intent-guard` rows, with the quote of what was asked, its tier and the delivered path or count). A finding that could not be validated is `UNVALIDATED` and makes the run `INCOMPLETE`, except your own at `QUICK`; report and summary give the number.

## Waiting for agents

Give every `Agent` call `run_in_background: false`. Result says `Async agent launched successfully` -> end the turn and go on when every agent has reported. Else the call waited: go on at once; the report stands in the result or, in auto mode, in the message of the agent that the result names.

Notifications come one by one, also for the gates. For each one keep its rows, print one line `<name> done, waiting for <names>`, for `intent-guard` also its verdict line, and end the turn again while anything of this step is out. Meanwhile do not poll, review or merge a part. The next step starts when the gates and every agent of this step have reported.

An agent that failed, or whose result is marked partial, is started once more while the others run. After a second failure its part counts as not reviewed: name it, and the verdict gets `INCOMPLETE (<n> of <N> agents returned)`.

## Step 1: scope of the review

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/review.sh" scope
```

| The prompt names | Append | `MODE` |
|---|---|---|
| the whole project, in any language | `--all` | `FULL_PROJECT` |
| a commit, branch, folder or file | that name as one quoted word | `EXPLICIT` |
| nothing of this kind | nothing | `UNCOMMITTED`: working tree against `HEAD`; if nothing changed `LAST_COMMITS`: the last two commits |

It prints `WARN` lines for missing parts (go on without that part and say so in the report), then `MODE`, `BRANCH`, `REF`, `RANGE`, the exact `COUNT`, `TEXTS`, `REPORT_DIR` and the first files; all of them are in `{REPORT_DIR}/files.txt`. Reviewed are the files, untracked ones too, that the project's patterns name, and always the texts: Markdown, `.claude/**`, `.mcp.json`. `TEXTS` counts them, `{REPORT_DIR}/texts.txt` lists them. `WARN <n> ... are no part of the review` names what neither takes: say in the report and the summary that these files were not reviewed. Never reviewed are files that Git ignores, the task board, and the folder of this review unless it is the target; ignored instructions stay an authority to cite, the board is input for the baseline.

- `COUNT` 0: run the gates of step 3, report failures, and end with "Nothing to review for {MODE}", the files of the `WARN` line and, for `UNCOMMITTED`, that `/superreview HEAD` takes the last commit.
- `DEEP`, `COUNT` above 50 and not `FULL_PROJECT`: ask once whether to narrow by folder or commit, or to go on. `FULL_PROJECT` goes on; say that it is a large pass, and that it takes other documents than instruction files only if a pattern names them or the user their folder.
- `DEEP`: run `bash "${CLAUDE_SKILL_DIR}/scripts/review.sh" baseline "{REPORT_DIR}"` and judge its lines by `${CLAUDE_SKILL_DIR}/references/scope.md` section 1. The scope baseline is then in `{REPORT_DIR}/baseline.txt`.

`{CHANGE}` in the briefs is `git diff {RANGE}`; for `UNCOMMITTED` it is `git diff HEAD` plus the untracked files; with range `none` otherwise it is "the files as they are".

Keep as `{USER_REQUEST}` the prompt verbatim, then every earlier message of the user in this session that ordered, corrected or approved the work under review, quoted in order. Subagents do not see this conversation, and the intent pass judges against these words first.

## Focus

`{FOCUS}` from the prompt comes first, then this order. Give both to every expert and validator.

| Rank | Focus |
|---|---|
| 1 | Correctness |
| 2 | Architecture and borders |
| 3 | Reuse |
| 4 | Pinned versions |
| 5 | Business requirements |

Emphasis: small repository with one maintainer, prefer the smallest change.

Scope discipline has no rank here: at `DEEP` the scope pass always runs.

## Project rules

Reviewers read the files for their area and cite the rule id, such as `avoid#N`. Never copy rule text into a brief.

| File | What it decides |
|---|---|
| `AGENTS.md` | base branch, wrapper, generated files |
| `CONTRIBUTING.md` | build, form of tests, commits, pins, what is not accepted |
| `GOVERNANCE.md` | what outranks what when a change is weighed |
| `docs/COMPATIBILITY.md` | the published REST and configuration contract |
| `.claude/convention/reference-patterns.md` | which code to copy and which not |
| `.claude/convention/testing-conventions.md` | bases and helpers of tests |
| `.claude/convention/project-architecture.md` | where things live, build and migration traps |
| `.claude/rules/tasks.md` | how the task board is changed |

## Step 2: experts

Run `bash "${CLAUDE_SKILL_DIR}/scripts/review.sh" roster` and choose the agents by `${CLAUDE_SKILL_DIR}/references/agent-prompt.md` section 1. Where this table, made at install time, differs, the live roster wins.

| Group | Paths | Agent |
|---|---|---|
| web | `src/main/java/ru/iopump/qa/allure/web/**`, `src/test/java/ru/iopump/qa/allure/web/**`, `src/main/jte/**`, `src/main/frontend/**`, `src/main/resources/static/**`, `src/main/resources/icons/**`, `tailwind.config.js` | `allure-web` |
| build | `*.gradle`, `gradle.properties`, `gradle/**`, `config/**`, `Dockerfile`, `.dockerignore`, `docker-compose*.yml`, `Dockerrun.aws.json`, `.helm/**`, `.github/**`, `src/main/resources/loader.properties`, `README.md`, `docs/**` | `allure-build` |
| backend | the rest of `src/**`, `migration.sql` | `allure-backend` |
| other | every other path | DEGRADED -> Explore |

- Only groups with changed files get an agent. One agent takes at most about 20 files or 800 changed lines; split a larger group into disjoint parts in the same message.
- A group without its own expert goes to `Explore` and is `DEGRADED` in the report.
- Files of `texts.txt` that no row names, a row for all the rest aside, are one more group, `texts`: the project agent whose description claims instructions or documentation, else `general-purpose`, never `DEGRADED`.
- Up to two general agents may look at all files: `general-purpose` when the change crosses module borders or shared contracts, and a project reviewer for a second look at correctness.
- Pass no `model`, and `effort` only where step 4 says so.

## Step 3: gates and reviewers

Start all calls of this step in one message. If they did not wait, end the turn with this note in the user's language, where the user can check scope and depth:

```
Review started
Depth:  <QUICK | DEEP> (<named in the prompt | by meaning | default>)
Scope:  <{MODE}, branch, range, exact {COUNT}, first files; focus>
Runs:   <gates; intent pass, or why it cannot run; experts as group -> agent, DEGRADED groups; scope baseline; every WARN line>
Result: <one validated report in {REPORT_DIR}; at QUICK: "say 'deep review' for the expert pass">
```

**Gates:** one Bash call with `run_in_background: true` and `timeout: 7200000` (default in some sessions: 10 minutes), so they run beside the agents. If this session has no `AskUserQuestion` tool (`-p`, SDK), run it in the foreground with `timeout: 600000`: the notification of a background command ends the tool approval, and nobody could approve the searches and the report. If that limit moves it to the background, do not wait for it. The output is also in `{REPORT_DIR}/gates.txt`: read that before the verdict.

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/review.sh" gates "{REPORT_DIR}"
```

- The last line must be `GATES done`. Without it the gates were cut off: each one without a line is `not run (cut off)`, the run `INCOMPLETE`.
- Only `GATE <name> OK` is a pass. `not run` is neither pass nor failure. Never infer a result.
- A failed gate on a hard rule or module border is P0, any other failed build, lint, type or test is P1. Each failure is a finding with `source: gate`, verdict `CONFIRMED-BY-EXECUTION`, its command and output line.
- A failure is pre-existing only if the commit before the change fails the same way: `HEAD` for `UNCOMMITTED`, else the start of `{RANGE}`; for `A...B` a plain `git merge-base A B` prints it. Proof is the CI run of that commit, or the failed test there in one Bash call without variables: `git worktree add --detach <folder outside the project> <commit>`, the test, `git worktree remove --force <folder>`. A proven one goes under "Pre-existing gate failures" without a priority. Any other counts, also in a file outside `{REPORT_DIR}/files.txt`, with the note "not compared with the commit before". Exception: a folder, a file or the whole project (range `none`) has no commit before the change. There a failure that names only files outside that list goes below the gate table as "outside the reviewed files", without a priority, and does not change the verdict.

**Intent pass**, at both depths, unless a `WARN` called the agent unusable:

```
Agent(subagent_type="intent-guard", description="intent pass", prompt="
GOAL: tell whether the DELIVERED work is the work that was ASKED for.
ROLE: exactly the one in your agent file. Read-only. Correctness, security and style are not yours.
SCOPE: {MODE}, {CHANGE}; {COUNT} files, listed in {REPORT_DIR}/files.txt. The report folder itself is not a delivery.
The request, VERBATIM: {USER_REQUEST}
CONTEXT: depth {QUICK | DEEP}. Sanctioned baseline: {QUICK: not collected, resolve your own tiers | DEEP: {REPORT_DIR}/baseline.txt}. Gates run now: run no build and no test. Do not soften your verdict because other passes exist.
CONSUMER: the coordinator copies your verdict and rows unchanged, so each row must prove itself.
DONE: the output of your agent file, nothing after the JSON object.
")
```

**No request at `QUICK`:** when all are back, and `intent-guard` answered `not run — intent baseline unavailable` or its `Sources` name no request for this work (policy, T4, is none), read `{CHANGE}` yourself, up to 50 files, by sections 2 and 4 of `${CLAUDE_SKILL_DIR}/references/agent-prompt.md`. What you find goes into Findings as `UNVALIDATED`, source `coordinator`. Say that there was no request to judge against; that alone does not make this run `INCOMPLETE`.

**At `DEEP`** also one call per file group, and one per general agent with all files, and one scope pass.

```
Agent(subagent_type=<agent of the group>, description="review: <group>", prompt="
GOAL: one deep review of this allure-server change ({MODE}, {CHANGE}); each owner judges the code it knows.
ROLE: you own the group <group>. Read-only. Read ${CLAUDE_SKILL_DIR}/references/agent-prompt.md section 2 and follow it. <tests group: Follow section 3 too.> <with files of `texts.txt`: Follow section 4 too.>
SCOPE: <the files of this group, one per line>. All other files belong to other reviewers.
CONTEXT: focus {FOCUS}, then <the focus order>. Rules for your area: <files from the rule table>. In parallel run the gates, the other owners and a scope pass.
CONSUMER: a validator tries to refute each finding, then the coordinator merges them.
DONE: only the JSON object of section 2.
")
```

```
Agent(subagent_type="task-tracker", description="scope pass", prompt="
GOAL: find what this change does beyond its sanctioned scope, and what it leaves undone.
ROLE: read-only scope reviewer. Read ${CLAUDE_SKILL_DIR}/references/scope.md and follow section 6.
SCOPE: {MODE}, {CHANGE}; files listed in {REPORT_DIR}/files.txt.
CONTEXT: {REPORT_DIR}/baseline.txt holds task, issue, PR, commits and owners. Do not fetch tracker data again. The request, VERBATIM: {USER_REQUEST}
CONSUMER: a validator tries to refute each finding, then the coordinator merges them.
DONE: only the JSON object of section 6.
")
```

Fill every `{...}` and `<...>` in a brief, and add this line to its CONTEXT in steps 3 and 4: "Read with the Read tool, never with `cat`. Bash only as one plain command from the project root with literal paths, such as `rg -n 'words' src`: a variable, loop, script or `git -C` waits for an approval that nobody gives." Tag every finding with its agent as `source`.

## Step 4: validation and scope gate

Merge duplicates first: same file, at most 5 lines apart, same category is one row with the most detailed text, the highest severity and all sources; `instruction` rows only if they say the same. Drop a finding that repeats a gate row. Gate and intent rows have their verdict and are not validated again. Nothing left: go to step 5.

Split the rest by file into batches of at most 15, one validator each, at most 4 validators; with more findings the batches grow. Start all in one message, then wait for all:

```
Agent(subagent_type=<validator>, effort="high", description="validate <k>/<n>", prompt="
GOAL: no false finding reaches the report. Confirm or reject every candidate against the real code.
ROLE: adversarial validator, read-only. Read ${CLAUDE_SKILL_DIR}/references/validator.md and follow it exactly.
SCOPE: candidates <rows of this batch>. Files under review: {REPORT_DIR}/files.txt.
CONTEXT: your own earlier findings in this batch: <ids | none>. Focus {FOCUS}, then <the focus order>. Baseline: {REPORT_DIR}/baseline.txt.
CONSUMER: the coordinator merges the batches and ranks them.
DONE: only the JSON object of validator.md.
")
```

The validator is the first of these that owns no finding in the batch: `subagent_type="general-purpose"`, a domain expert, `general-purpose`, `Explore`. Name a generic one in the report. `intent-guard` never validates. A batch that fails is started again with the next agent of the list; if that fails too, its findings ship as `UNVALIDATED`, named and counted.

**Scope gate:** when all batches are back, follow `references/scope.md` section 5. It may ask one question and changes only the priority of existing scope rows.

## Step 5: merge, verdict, report

1. Put together validated findings, gate rows and intent rows. An intent row without quote, tier or evidence is dropped as `not-actionable`. Merge duplicates across batches and sources as in step 4. An intent row and a scope or expert row that say the same become one row: the verdict of the intent row, the more exact text, the higher priority, all sources.
2. Rank: gate rows as in step 3; intent rows and your own at `QUICK` blocker P0, critical P1, major P2, minor P3, without the cap of an unknown baseline; all others as the validator ranked them. Sort P0 to P3.
3. The numbers must add up: `candidates = confirmed + confirmedByExecution + confirmedByEvidence + unvalidated + dropped`; a row merged into another counts as dropped.
4. Verdict: `REWORK` with any P0; `CONDITIONAL` with any P1 or P2; `APPROVED` with only P3 or nothing. Add ` - INCOMPLETE (<reason>)` when a row is `UNVALIDATED`, the intent pass did not run or had no baseline, the gates were cut off, or an agent failed; with "No request at `QUICK`" only the last two count. An incomplete run is never a plain `APPROVED`. Without findings, `APPROVED` also needs at least one agent that returned and, except there, an intent verdict against a readable baseline; if every agent failed, write "INCOMPLETE — review did not run".
5. Write the report in the layout of `${CLAUDE_SKILL_DIR}/references/report-template.md`; at `QUICK` its compact form. Copy the intent verdict, and the question and answer of the scope gate, verbatim.

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/review.sh" report "{REPORT_DIR}" <<'SUPERREVIEW_REPORT'
<the report, or its first part>
SUPERREVIEW_REPORT
```

   Claude Code cannot check a command of 10,000 characters or more. Cut a longer report between two lines into parts below that, and send the others one after the other with `append` in place of `report`.

6. Collect setup drift. Never edit the files of this review; list what `upgrade` can correct in them as `SETUP DRIFT: <fact> -> /brewcode:superreview-setup upgrade "<fact>"`: an agent that is new, renamed or gone; a `DEGRADED` group; a gate whose program is not installed or whose folder is gone (missing dependencies such as `node_modules` are no drift); a missing rule file; a task board or tracker elsewhere than the baseline command looks; a shared surface that `scope.md` does not list. Files the setup does not write, such as adapters for other tools, are no drift.

## Summary in the chat

```
{QUICK | DEEP} ({named in the prompt | by meaning | default}): {MODE}, branch {BRANCH}, {COUNT} files, focus {FOCUS}, {N} agents

DRIFT: {verdict of intent-guard, verbatim | not run — <reason>}
       Sources: {its Sources line}
       {N} intent findings: {rule - title, highest first, at most 3}
VERDICT: {APPROVED | CONDITIONAL | REWORK}{ - INCOMPLETE (reason)}
Gates: {name OK | FAIL | not run (what)} / ...
Experts: {group -> agent, ...}{, DEGRADED: ...} | none (QUICK)
Validation: {all N validated | U of N UNVALIDATED} | not run (QUICK)
Scope: task {id | none} / issue {id | none | not reached}; {K} of {COUNT} files outside; {D} delivery gaps; gate {not triggered | answered | unavailable} | not run (QUICK)
P0 {N} / P1 {N} / P2 {N} / P3 {N}, of them scope {N}, intent {N}, over-complexity {N}; dropped {N}
{Not reviewed: {n} files, no pattern takes them: {names of the WARN line}}
Report: {REPORT_DIR}/REPORT.md
{SETUP DRIFT lines}

Next (this review fixes nothing):
{QUICK: No expert looked at this. For the expert pass say "deep review".}
- Fix P0 and P1 first, in a new session, with the experts of the routing table; then review again.
{over-complexity above 0: - Run /simplify on the over-complex places.}
```

## When something fails

| Case | Action |
|---|---|
| `intent-guard` is unusable (`WARN`) or fails twice | `intent: not run (<reason>)`, `INCOMPLETE`; the other results stand, at `QUICK` that is the gates only |
| `intent-guard` answers `not run — intent baseline unavailable` | copy that line, no intent rows; `DEEP`: `INCOMPLETE`, `QUICK`: "No request at `QUICK`" in step 3 |
| the live roster is empty | use the table of step 2 and say so in the report |
| an expert is not available | `Explore` with the same brief, group `DEGRADED` |
| nothing survives validation, or nothing was found | "No issues survived validation" or "No issues found"; the verdict rule still decides |
| git asks for trust or refuses | the user trusts the top folder of the repository |

<!-- Owned by this project after install. `/brewcode:superreview-setup upgrade` merges new template versions and keeps your edits. -->
