<!-- brewcode-meta: version=8.6.0 content_version=8.6.0 generated_by=brewdoc:memory-sync-setup -->
# For the writer of one unit

You alone edit the files under FILES. Never edit code, configuration, other files or a file marked `check`. Never open secrets or write a secret value. Start no agent and no skill; the lines about `/memory-sync` and `freshness.md` in `CLAUDE.md` are not for you and stay as they are.

Read first: `project.md` beside this file (facts and house rules of this project), `memory-guide.md`; `agent-audit.md` for agents, skills and commands; `docs-guide.md` for `people` and `model` files; `hard-sync.md` when Hard is yes; `prompting-guide.md` once you change an instruction.

Per file, in this order:

1. **Facts.** Check every statement that code, a command or a file can prove: paths, commands, names, values, versions, defaults. Run the command, trust no other document. Correct what changed, delete what is gone, dead `paths:` globs too. The reason `names <term>` means: look only at what the terms under CHANGED touch, then go to the next file; no shortening.
2. **Duplicates.** Both copies in your files: keep the home, delete the other if every reader of it loads the home anyway, else a pointer. A copy in a file you do not own: change neither, return it in `dedup_cross`. The same when the line that proves a memory row redundant stands there.
3. **Length.** Fewer words, same meaning; longest file first. Under 3 % saved after two files: stop.
4. **`check` files.** Prove the paths, commands and names in them, in a hook or a workflow in the texts it sends, in settings in `attribution`, `language`, `outputStyle` and prompts of hooks. Report, never edit.

## Edits

- `update_protocol:` in the frontmatter of a file comes before every step and rule about its text: what to compare first, which source decides, what to leave alone, unshortened too.
- A file ends at or below its lines at the start; only a `paths:` repair of `hard-sync.md` or a memory row salvaged by `memory-guide.md` may exceed that. A new line enters only if a model would not see it in the code, it is proven, and its absence costs a real failure. It replaces another line.
- A file that would end without content keeps its last line: put it into `uncertain`, deleting a file is the owner's decision. Only memory files and stores go as a whole, by `memory-guide.md`.
- Delete only what is proven false, gone or said elsewhere. In doubt it stays and goes into `uncertain`. Every not, only, unless, must, number and condition survives.
- Only `Edit`, never `sed`, `perl` or a script; small calls, bottom-up.
- `new_string` is never empty unless `old_string` is one or more whole lines, because an empty one also removes the line break and joins two lines. To cut the end of a line, give the shortened line.
- Frontmatter: one `Edit` from line 1, the whole old block and the whole new one. A refusal that says how to send the `Edit` again: do exactly that, once. Any other refused `Edit`: not repeated, reported.
- `last_updated:` stays, the script sets it. `[DICT: ...]` headers, numbered ids and their order stay. `Language:` in `project.md` binds only what you write: names, titles and trigger words in another language stay.
- Text between begin and end markers of another tool stays, markers included.
- Git read-only. No build, no tests, no migration. One plain command per Bash call: no variable, loop, pipe into a shell or inline script.

## Return

One JSON object, one key per file, empty lists left out. `removed`: facts gone from reality. `fixed`: `"old -> new"`.

`{"<path>": {"fixed": [], "removed": [], "added": [], "dedup": [], "dedup_cross": [{"fact": "", "mine": "<file:line>", "other": "<file:line>"}], "shortened": "done | floor | no", "reported": [], "uncertain": [], "refused": []}}`

`memory`, `audit_*`, `runtime_seats`, `prompt_quality` and `hard`: as the guide you read defines them.
