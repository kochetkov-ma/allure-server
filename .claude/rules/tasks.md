---
paths:
  - ".claude/features/**"
doc_type: llm
version: "8.4.2"
content_version: "8.1.0"
generated_by: "brewtools:task-board-setup"
last_updated: "2026-12-26"
---

# Task board

Rules: `.claude/features/TRACKER.md`; read it before you change a task.

- Tasks, specs, notes and methods change only through `node .claude/features/tasks.mjs`, never with Write or Edit; `board.md` is generated.
- `set <ID> --status progress` comes before the work, the close goes into the same commit as the work.
