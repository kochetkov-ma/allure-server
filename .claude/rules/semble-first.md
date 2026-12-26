---
doc_type: llm
version: "8.4.2"
content_version: "8.1.0"
generated_by: "brewcode:semble-setup"
---

# semble-first

| Question | Tool |
|---|---|
| where, how or why is X done; words that may not occur in the code | ONE `mcp__semble_code__search` with `query` and `repo` = absolute project root; then read the hits at `start_line` |
| definition, references or callers of a symbol | LSP; no language server -> `rg` |
| literal, regex, path; "all / every / how many" | `rg` |

- Hits are a ranked sample, never a complete list. Do not repeat an answered question with `rg`.
- Not indexed, among others: `.json .json5 .jsonl .csv .tsv .mdx .txt .ipynb .svg .env`, files without a suffix or over 1 MB, build folders, whatever `.gitignore` or `.sembleignore` excludes -> `rg`.
- The search tool is missing (check ToolSearch once) or fails: tell the user once `semble search is off, run /brewcode:semble-setup status`, then use `rg`.
