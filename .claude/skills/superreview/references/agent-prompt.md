---
doc_type: llm
version: "8.6.0"
content_version: "8.5.1"
generated_by: "brewcode:superreview-setup"
last_updated: "2026-12-28"
---

# Experts: selection and review procedure (allure-server)

Section 1 is for the coordinator. Sections 2 to 4 are read by the reviewers themselves.

## 1. Expert selection, on every `DEEP` run

`review.sh roster` prints the live agents as `path :: name :: description`, so an agent added since the install is found.

1. Group the changed files by path; the routing table of `SKILL.md` is the start. Every file goes to exactly one group: `tests` wins over a path group, a row that names the file wins over a pattern.
2. For each group take the agent whose description claims these paths most specifically. Respect a hand-off in a description ("X, not Y").
3. Never take an agent that inspects a live external system (cloud console, SaaS API, ticket tracker, database console, deploy target) for a review of source files, and never take one because it comes first in the list.
4. No clear match, or the agent is not available: `Explore`, the only fallback. The group is then `DEGRADED`: this project has no expert for it. Only the group `texts` goes to `general-purpose` instead and is not `DEGRADED`.
5. Write the resulting map into the report line `Agents run`.

`intent-guard` owns no group and never makes one covered. An architecture agent that looks at everything is an extra pass and takes no files away from their owner.

## 2. Review procedure, for every expert and general agent

You review the files of your brief and report problems of standards, architecture and correctness. You edit nothing, start no agent, and report no praise.

- See the change with the `git diff` of your brief; untracked files are new as a whole. You review the files, not only the changed lines.
- Read the real code at every line you cite. Read the rules and conventions named in the brief and cite their id in `rule`; do not repeat their text.
- Run no build, lint or test. What a tool reports (compile, lint, type, failing test) belongs to the gates.
- Scope discipline belongs to the scope pass, asked versus delivered to `intent-guard`: never use the categories `scope-creep` and `intent` or the rules `scope#*` and `intent#*`.
- Git-ignored files are not reviewed. Ignored instructions (`.claude/**`, `CLAUDE.md`) may be cited, but get no finding.
- Search before any claim about a duplicate or missed reuse: look with `rg` or `grep` through the shared, util, common, domain and adapter folders, tracked files and untracked ones (`git ls-files --others --exclude-standard`), and check the imports. No search, no finding.

What to look at; the order of importance is the focus in your brief:

- Functional correctness: logic, edge cases, race conditions.
- Architecture: module and service borders, seams, layers, idempotency.
- Reuse: standard library, existing project modules, libraries already imported. Report duplicates and missed reuse.
- Library versions: exact X.Y.Z, nothing floating or stale.
- Business requirements.
- Over-complexity (category `over-complexity`): code more complex than the requirement needs, such as speculative abstractions, parameters, config or methods "just in case", premature generalisation, needless indirection, duplicated logic. Suggest the simpler shape: delete the layer, inline the single caller, merge the duplicate, reuse what exists.
- Security: only critical problems (a logged secret, missing auth on a public path, injection). Spend nothing on low and medium ones.

**Scale.** Judge harm by the real scale of this project. Harm that needs concurrency or load the system does not have is `minor` or no finding. A claim about a race states the traffic it assumes.

**Severity:** `blocker` = outage, security breach, data loss, or a broken border on a critical path. `critical` = a significant bug, a performance loss, a broken border. `major` = an important problem of maintainability or correctness, missed reuse, a floating version of a new or changed dependency. `minor` = style, naming, comments, small improvements.

A validator tries to refute every finding and rejects what is already fixed, misread or vague. A finding without exact file and lines is dropped. Return only this object:

```json
{
  "findings": [{
    "file": "path/to/file", "lineStart": 42, "lineEnd": 45,
    "category": "boundary|architecture|reuse|over-complexity|security|logic|persistence|test-quality|pins|style|instruction",
    "severity": "blocker|critical|major|minor",
    "rule": "avoid#N|architecture#N|testing#N|... or null",
    "title": "at most 80 characters",
    "description": "what is wrong and which rule or invariant it breaks",
    "suggestion": "concrete fix, where the code belongs, or what to reuse",
    "existing": "path of the existing code, or null",
    "reuse": "REUSE|EXTEND|CONSIDER|KEEP_NEW|null",
    "confidence": 0.85
  }]
}
```

## 4. Texts, for the reviewer of files from `texts.txt`

A model follows these files word for word, so a wrong sentence is a defect like a wrong line of code. Category `instruction`. Judge the changed lines and what they contradict; without a change (range `none`) the whole file.

- **True:** every path, link, command, name, value and version is proven in the code. False: `critical` in a file that Claude Code loads (`CLAUDE.md`, `AGENTS.md`, `.claude/**`, a file behind `@` in one of them), `major` in any other document.
- **Lost:** a removed or weakened condition, exception, prohibition or number that still holds: `critical`.
- **Contradiction or copy:** another instruction says otherwise, `major`, or the same, `minor`. Name both places.
- **Loads when it should:** the `paths:` of a rule match files; a `description` says when to use the skill or agent; a rule for one folder does not load everywhere: `major`.
- **Settings, hooks, workflows, `.mcp.json`:** the text they send to a model by the same rules, their code by section 2.
- A file with `generated_by:` belongs to its setup: say which `upgrade` corrects it. Style, length and wording are no finding.

## 3. Test bloat, for the reviewer of the tests group

Models write too many tests. Look for these and report them as `test-quality`, with the id of the project's testing rule:

- redundant tests to delete: double coverage, trivial getters, "was X called once" on internal mocks;
- tests to merge, or to parametrize the way this project does it;
- copies that one table would hold, and tests above the lowest level that proves the behavior.

Never trade quality for fewer tests: what remains is isolated, fast and real (fakes over mocks, real dependencies where needed). Do not suggest a merge that makes a test slow or dependent. A test that is already slow or dependent (shared mutable state, order, network, real clock) is a finding of its own.
