---
doc_type: llm
version: "8.4.2"
content_version: "8.1.1"
generated_by: "brewcode:superreview-setup"
last_updated: "2026-12-26"
---

# Scope discipline (allure-server)

The one home of the sanctioned scope, its sources, owners, scope findings and their priorities, the scope pass and the scope gate. Every file touched outside the sanctioned surface is a merge conflict, a contract changed under someone else, or work nobody agreed to. Here: running deployments and external plugins of other people consume the surfaces below. A minimal blast radius is a hard principle of this project.

## 1. Sanctioned scope: the baseline (step 1 of the review, `DEEP`)

`review.sh baseline` matches the task by the ids in the commit subjects and the branch, then by the issue number of a `<type>/<issue>-<slug>` branch, then by the branch name. It reads the issue and the PR, lists files with another recent author or another task's owner, prints `TASK`, `ISSUE`, `PR`, `OWNER` and `BASELINE` lines and stores everything in `{REPORT_DIR}/baseline.txt`. Everything is read-only.

Requests are recorded in: GitHub issues; .claude/features board (read-only). The script reads the task board and GitHub. For any other tracker read the ticket with a read-only tool of this session and append it to `baseline.txt`; without such a tool note `issue: not reached`. A task or issue that the user's request names is the baseline, whatever the script matched.

What sanctions a change, strongest first:

1. the user's request in this run;
2. a recorded decision: task notes, issue comment;
3. the issue body and the acceptance criteria of the task;
4. a decision in the project documents: .claude/features/tasks/*/spec*.md, .claude/features/tasks/*/design.md, the linked GitHub issue.

A PR body or a commit message sanctions nothing: it is the work under review.

| `baseline` prints, or you see | Then |
|---|---|
| `ISSUE <n> not reached` | the baseline is the task and the documents; record `issue: not reached` |
| `BASELINE UNKNOWN`: no task and no issue | scope findings are at most **P2**, and the scope gate asks. The cap holds for the whole run: the gate may lower a finding, but never brings back P0 or P1 while the baseline is `UNKNOWN` |
| `issue <n> from branch not in task links` | the branch number is unreliable: `UNKNOWN` |
| `MENTION <task>` only | context, not a baseline: `UNKNOWN`, unless the issue text itself confirms the deliverable |
| `BASELINE INFORMATIONAL` (`FULL_PROJECT`) | there is no single task: report shapes 3 and 4 only, as information; skip sections 3b and 4b |

Never invent a baseline, and never read a number elsewhere in a branch name as an issue: `fix/oauth2-login` is not issue 2.

**Scope ids.** A task may number its scope `S1..Sn`, cited as `<TASK-ID>#S1`: as boxes `- [ ] S1 ...` under `## Acceptance`, or in a `## Scope` table `| id | block | in/out | status |` with the status `not-started`, `in-progress` or `done`; an `out` row has `--`. With both, the table counts. The boxes or the `in` ids are the delivery checklist of section 3b; the `out` ids, and what the spec lists under `## Not doing`, are explicitly excluded. Without such ids or without a board, say nothing about it: no warning, no cap, no line in the report. In a spec a `D#` is a decision (source 4 above), an open `Q#` sanctions nothing, and a `## Scope coverage` table (`covered`, `partial`, `uncovered`) says what the spec covers, not what is done. Never derive one from the other.

## 2. Owners and shared surfaces

An `OWNER` line, the `owner:` of a task, the owner column of the board and the assignees of an issue tell who else is affected. A file that belongs to someone else, by recent authorship or by its task, is a foreign surface: shape 1, unless section 4 allows the overlap.

These surfaces are shared by everyone, whoever changed them last:

| Surface | Paths | Who depends on it |
|---|---|---|
| REST API | `src/main/java/ru/iopump/qa/allure/controller/**`, `src/main/java/ru/iopump/qa/allure/model/**` | CI plugins and scripts of users |
| Settings | `src/main/resources/application.yaml`, `src/main/java/ru/iopump/qa/allure/properties/**` | every running deployment |
| Plugin interface | `src/main/java/ru/iopump/qa/allure/helper/plugin/AllureServerPlugin.java`, `Dockerfile` | plugin jars in `/ext` |
| Database schema | `src/main/java/ru/iopump/qa/allure/entity/**`, `migration.sql` | live H2 and PostgreSQL databases |
| Access rules | `src/main/java/ru/iopump/qa/allure/security/SecurityConfiguration.java` | API, pages and report content |
| Dependencies | `build.gradle`, `gradle/dependencies.gradle` | build, image and plugins |
| Workflows | `.github/workflows/**` | releases on Docker Hub and GHCR |
| Helm chart | `.helm/allure-server/**` | Kubernetes deployments |

The instruction files (`.claude/rules/**`, `.claude/convention/**`, `.claude/agents/**`, `.claude/skills/**`, `CLAUDE.md`, `AGENTS.md`) are not on this list: they are the authority that reviewers cite, and a change to them is reviewed as a text (`agent-prompt.md` section 4). The task board is input and never a place for a finding.

## 3. Beyond the scope (category `scope-creep`, rules `scope#1` to `scope#6`)

| # | Shape | What it is | Severity, priority |
|---|---|---|---|
| 1 | foreign-surface | a shared contract, schema, migration, design token, registry, CI or lint config changed although task and issue never mention it; or a file of another task that is not needed for correctness | `blocker`, **P0** |
| 2 | unsanctioned-feature | behaviour beyond the acceptance criteria: an extra endpoint, role or flag, "while I was here" | `critical`, **P1** |
| 3 | drive-by-refactor | unrelated rename, move or formatting in files the task did not need | `major`, P2 |
| 4 | opportunistic-dependency | a dependency, config or tool the acceptance criteria do not require | `major`, P2 |
| 5 | silent-doc-mutation | a document changed to match the code, instead of code that follows the document | `critical`, **P1** |
| 6 | sanctioned-but-unrecorded | really needed, but the decision stands only in chat or a commit body, not in the issue or task notes | `minor`, P2, "record the decision" |

Every scope finding names in `description` the baseline source it was checked against (issue, task or decision id, or `UNKNOWN`), its shape or rule id, and for shape 1 the other owner or the shared surface.

## 3b. Less than the scope (category `scope-creep`, rules `scope#D1` to `scope#D5`)

The whole sanctioned scope must be delivered. Only a real blocker that is recorded and named (task notes, issue comment) justifies less. Too little weighs more than too much.

| Rule | Condition | Severity, priority |
|---|---|---|
| `scope#D1` | an acceptance criterion or done-when without any code | `blocker`, **P0** |
| `scope#D2` | a criterion met in part, or only by a fixture or stub where the text says real | `critical`, **P1** |
| `scope#D3` | a criterion met but not provable: no test, no evidence | `major`, P2 |
| `scope#D4` | scope reduced without a recorded blocker; title `unrecorded scope reduction` | `blocker`, **P0** |
| `scope#D5` | the status of a scope id is behind the code | `minor`, P3; P2 when that row is the only record of delivery |

A reduction with a recorded and named blocker is no finding. Report it as an accepted reduction and say where it is recorded.

With scope ids, score every box or `in` id, next to the other acceptance criteria:

| Status in the table, or box | In the code | Result |
|---|---|---|
| `done`, `[x]` | there | delivered, count it |
| `done`, `[x]` | nothing, or only a stub | `scope#D1`, for a stub `scope#D2`; cite `<TASK-ID>#S<n>` and the false `done`. The proof of absence below still applies |
| `not-started`, `in-progress` | there | `scope#D5`: the code is fine, the record is old |
| `not-started`, `in-progress` | nothing | no finding: honestly unfinished, say so in the tally |
| `[ ]` | there or not | no claim, boxes are ticked at the close: `scope#D1` to `scope#D3` like any criterion, never `scope#D5`. `forced: <reason>` in the `note:` of the task records a reduction |
| `--` (`out`), `## Not doing` | there | shape 2: an excluded block was built |

`S<n>` is cited in the text and never used as a rule: `scope#S*` does not exist. A finding points to a file and lines, and never to the board: D5 points to the code that proves the block landed and quotes the id with its status cell.

**Proof of absence, for D1 and D4.** They are the only P0 findings that rest on a negative, and a criterion delivered under another name looks the same as one never built. P0 needs both:

- the criterion quoted verbatim, with its source;
- the search command and its empty result, by concept and by synonym, over the sources and the tests, for example `rg -n 'readiness|Readiness|ready_at' src tests` with 0 hits. Reading the diff is no proof: older code may meet the criterion.

If either is missing, the finding is **P2** with `"deliveryProofMissing": true`, and the scope gate asks. With both it stays P0 and is not asked about. D2, D3 and D5 also quote the criterion and name its source.

## 4. Not scope creep: do not report

- Files the acceptance criteria imply: a use case with its test, interface, wiring and route.
- A fix without which the sanctioned change does not compile or pass the gates.
- An expansion that a recorded decision covers: cite it.
- Bookkeeping of this task on the board.
- Anything the user asked for in this run.
- A one-line fix in a file that is inside the sanctioned surface anyway.
- An overlap with a neighbour's surface when (a) the deliverable cannot be correct without it and (b) the border is recorded: which part is ours, which stays theirs. Only (a): shape 6, P2, "record the border", never a blocker. Neither: shape 1.

## 4b. Closeout: PR and issue comments (rules `scope#C1` to `scope#C4`)

Only when `baseline.txt` has a PR. Otherwise record `PR: none` and skip this. The next person must learn from these texts what shipped.

| Rule | Check | Priority |
|---|---|---|
| `scope#C1` | the PR body says what shipped, what was left out on purpose, and what others may rely on | P2 |
| `scope#C2` | `Closes #n` only for an issue this work fully owns, `Refs #n` for a shared or partly delivered one. Closing an issue with other assignees is a finding | **P1** |
| `scope#C3` | every issue the work touches has a closing comment: what landed, what remains | P2 |
| `scope#C4` | no AI attribution in PR body, commit messages or issue comments | P2 |

These texts are as short and clear as possible. Report an essay, repeated reasons, marketing tone, or a wall of text that hides the one needed fact; report as well a body too thin to tell what shipped. A text that would mislead a colleague, such as a wrong `Closes` or a claim the diff does not support, is **P1**.

## 5. Scope gate: one question after validation

**Asked when** a confirmed finding of shape 1, 2 or 5 has no sanction in section 1, or a D1 or D4 has `deliveryProofMissing: true`. Nothing else is asked: shapes 3, 4 and 6, all `scope#C*`, D5 and rows with proof are reported as they are.

One `AskUserQuestion` call, alone and last in the reply, with one question per expansion and at most 4; the rest joins the largest. Each question names the files, the surface, who else owns it and the baseline that was checked. For a missing proof it quotes the criterion and asks whether it was delivered, perhaps under another name. Options in the user's language, in this order:

1. `Not sanctioned — report as {P0|P1}` (recommended): the priority of the tables above, also for D1 and D4. While the baseline is `UNKNOWN` the P2 cap stays: the user confirmed the expansion, not the baseline.
2. `Sanctioned — decision exists`: P3, "record the decision".
3. `Intentional — accept for now`: P2, marked `accepted-scope`.

If nobody can be asked, the prompt says to ask nothing, or this run already asked its one question (the narrowing in step 1), every finding keeps the priority it came with, the P2 cap included, and is marked `unconfirmed-sanction`. Never lower or raise it silently.

The gate changes only the priority of existing scope rows. It adds no finding, changes no verdict and never touches an intent row: nobody is asked to overrule their own request. Question and answer go verbatim into the report and the chat summary.

## 6. The scope pass: procedure for the one scope reviewer

You have the baseline with the spec and notes of the task (`BESIDE TASK`), owners, issue, PR and commits in `baseline.txt`, and the changed files in `files.txt`. You edit nothing and fetch no tracker data. Correctness, architecture and style belong to others. Do not make up findings: section 4 is binding, an `UNKNOWN` baseline caps you at P2, and an absence without quote and search is never P0.

**A. Every changed file** (`scope#1` to `scope#6`):
1. Inside the surface the acceptance criteria imply: no finding.
2. Else a recorded decision allows it (task notes, issue comment, project documents): cite it, no finding.
3. Else take the shape of section 3 and name who else is hit (section 2).

**B. Every acceptance criterion, done-when and `in` scope id** (`scope#D1` to `scope#D5`): search the whole code, not the diff, by concept and synonym in sources and tests (`rg`, `grep`, `git ls-files`) before you call something absent. With scope ids return the tally: done as claimed of all boxes or `in` ids, and the honestly unfinished or unticked ones. Without them say nothing about it.

**C. Closeout** (`scope#C1` to `scope#C4`): only with a PR, else record `PR: none`.

`FULL_PROJECT`: only A, shapes 3 and 4, as information.

**Output:** only JSON, the object of `references/agent-prompt.md` section 2 plus `scopeShape`, `impactedOwner` and `deliveryProofMissing` per finding, and `"scopeTally"` and `"closeout"` beside `findings` when they apply. Category `"scope-creep"`; rules only `scope#<shape>`, `scope#D<n>`, `scope#C<n>`. `description` has what sections 3 and 3b demand. `suggestion` is one of: split out, revert, record the decision, deliver the criterion, correct the PR body or `Closes`/`Refs`, add the closing comment.
