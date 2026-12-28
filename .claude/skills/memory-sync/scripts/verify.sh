#!/usr/bin/env bash
# Script side of /memory-sync; paths count from the project folder. Modes:
# list [docs] | start [named|all|hard] [full|docs|context] [seen=RUN] [only=KIND,..] [out=KIND,..] [file=PATH ..] < terms | check RUN FILE.. | final RUN [OLD-VALUE..] | mark RUN [OPEN-FILE..] | memory-dir
set -euo pipefail
export LC_ALL=C

MODE="${1:-}"
[ "$#" -gt 0 ] && shift
SELF=.claude/skills/memory-sync/
CARD="${SELF}references/project.md"
UNIT_LINES="${MEMORY_SYNC_UNIT_LINES:-800}" UNIT_FILES="${MEMORY_SYNC_UNIT_FILES:-20}" WAVE="${MEMORY_SYNC_WAVE:-6}"
SELF_LINES=250 SELF_FILES=5
TMPROOT="${TMPDIR:-/tmp}"; TMPROOT="${TMPROOT%/}"
TAB="$(printf '\t')" NEW=""
KITS='brewcode:superreview-setup|brewcode:semble-setup|brewtools:task-board-setup|brewtools:agent-deadline-setup|brewdoc:memory-sync-setup'
KINDS=' claude-md agents-md local rule skill command agent style convention team prompt review e2e own import memory agent-memory settings hook workflow mcp ci board doc '
SECRET_RE='AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{30,}|sk-[A-Za-z0-9_-]{20,}|xox[abpr]-[A-Za-z0-9-]{10,}|-----BEGIN [A-Z ]*PRIVATE KEY|eyJ[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{10,}|(password|passwd|secret|token|api[_-]?key)[[:space:]]*[:=][[:space:]]*["'"'"']?[A-Za-z0-9/+_-]{12,}'

# Rules and skills of other tools; their readers do not load `.claude/`.
OTHERS='(^|/)[.](codex|agents)/(rules|skills)/'

LOAD='function load(f, a,   l) { while ((getline l < f) > 0) a[l] = 1 }'

die() { echo "❌ FAILED: $*" >&2; exit 2; }
# No index refresh: another session may commit in this checkout right now.
g() { git --no-optional-locks -c core.quotePath=false "$@"; }
in_git() { git rev-parse --git-dir >/dev/null 2>&1; }
common() { git -C "$1" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true; }
lines() { awk 'END { print NR }' < "$1" || die "cannot count the lines of $1"; }
need_run() { case "${1:-}" in /*) [ -f "$1/list.tsv" ] && return 0 ;; esac; die "RUN must be the folder that start printed: '${1:-}'"; }
drop_run() { case "${1:-}" in "$TMPROOT"/memory-sync.*/*) ;; "$TMPROOT"/memory-sync.*) rm -rf -- "$1" ;; esac; }
# A path as awk operand: `a=b.md` would be read as an assignment.
at() { case "$1" in /*) printf '%s\n' "$1" ;; *) printf './%s\n' "$1" ;; esac; }
# The project is the one that holds this script, in the worktree where the shell stands; a copy elsewhere works on the current folder.
# What that worktree lacks is never taken from another one, but for project.md: Git may ignore it.
enter_root() {
  local d t
  ROOT=""; d=$(cd "$(dirname "$0")" && pwd)
  case "$d" in */"${SELF}scripts") d="${d%"/${SELF}scripts"}"
    if t=$(git rev-parse --show-toplevel 2>/dev/null) && [ "$(common .)" = "$(common "$d")" ]; then
      t="$t/$(git -C "$d" rev-parse --show-prefix)"; [ -d "$t" ] || die "this worktree does not have the project folder $t: nothing to sync here"
      if [ ! -f "$t/$CARD" ] && [ -f "$d/$CARD" ]; then CARD="$d/$CARD"; fi; d="$t"; fi
    if [ ! "$d" -ef . ]; then cd "$d"; ROOT=$(pwd -P); fi ;; esac
  cd -P .
  PFX=$(git rev-parse --show-prefix 2>/dev/null || true); TOP=$(git rev-parse --show-cdup 2>/dev/null || true)
}

# One record per repository and project folder, shared by its worktrees: commit=, day=, then crc:size<TAB>day<TAB>path.
# Day `-` = a changed source file seen, not read.
state_file() {
  local p
  if in_git; then p="${PFX%/}"; printf '%s/memory-sync%s.tsv\n' "$(common .)" "${p:+@${p//\//@}}"
  else echo "${SELF}.sync-state"; fi
}
# crc:size<TAB>path for the paths on stdin, GONE<TAB>path for one that does not exist.
sums() {
  local all p
  all=$(cat)
  printf '%s\n' "$all" | while IFS= read -r p; do if [ -f "$p" ]; then printf '%s\0' "$p"; fi; done | xargs -0 cksum -- \
    | awk 'NF > 2 { c = $1 ":" $2; sub(/^[0-9]+ [0-9]+ /, ""); print c "\t" $0 }' || die "cannot checksum the files"
  printf '%s\n' "$all" | while IFS= read -r p; do if [ -n "$p" ] && [ ! -e "$p" ]; then printf 'GONE\t%s\n' "$p"; fi; done
}
# The same for those files on stdin whose frontmatter has `last_updated`, without its value: a new date alone is no change. $1 = folder of the run.
undated() {
  local d="$1/undated"
  rm -rf -- "$d"; mkdir "$d"
  awk -v d="$d/" '{ f = $0; n = at = 0
      while ((getline s < f) > 0) { n++; if (n == 1 ? s !~ /^---[[:space:]]*$/ : s ~ /^---[[:space:]]*$/) break; if (s ~ /^last_updated:/) { at = n; break } }
      close(f); if (!at) next
      n = 0; while ((getline s < f) > 0) print (++n == at ? "last_updated:" : s) > (d NR)
      close(f); close(d NR); print NR "\t" f > (d "names") }' || die "awk cannot read the dates"
  if [ -f "$d/names" ]; then (cd "$d" && cut -f1 names | xargs cksum) | awk 'FILENAME == ARGV[1] { i = index($0, "\t"); name[substr($0, 1, i - 1)] = substr($0, i + 1); next } { print $1 ":" $2 "\t" name[$3] }' "$d/names" - || die "cannot checksum the files"; fi
}
# Those of the paths on stdin that Git ignores: one call, but one path in a submodule or behind a link stops it, then each is asked alone.
ignored() {
  local all p rc=0
  all=$(cat); p=$(printf '%s\n' "$all" | tr '\n' '\0' | g check-ignore -z --stdin 2>/dev/null | tr '\0' '\n') || rc=$?
  if [ "$rc" -le 1 ]; then if [ -n "$p" ]; then printf '%s\n' "$p"; fi; return 0; fi
  printf '%s\n' "$all" | while IFS= read -r p; do if [ -n "$p" ] && g check-ignore -q -- "$p" 2>/dev/null; then printf '%s\n' "$p"; fi; done
}
# Paths of dirty and untracked files, from the project folder; a rename gives both names.
dirty_paths() {
  local p
  in_git || return 0
  g status --porcelain=v1 --no-renames -uall -z | tr '\0' '\n' | sed 's/^...//' | while IFS= read -r p; do
    case "$p" in '') ;; "$PFX"*) printf '%s\n' "${p#"$PFX"}" ;; *) printf '%s\n' "$TOP$p" ;; esac; done | sort -u
}
memory_dir() {
  local m f b e cfg common four
  cfg="${CLAUDE_CONFIG_DIR:-${HOME:-}/.claude}"
  for f in .claude/settings.local.json .claude/settings.json "$cfg/settings.json"; do
    [ -f "$f" ] || continue
    m=$(tr '\n' ' ' < "$f" | sed -n 's/.*"autoMemoryDirectory"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
    case "$m" in '') continue ;; [~]/*) m="${HOME:-}/${m#??}" ;; esac
    printf '%s\n' "$m"; return 0
  done
  common=$(common .)
  case "$common" in /*/.git) set -- "${common%/.git}" "$PWD" ;; *) set -- "$PWD" ;; esac
  # Claude Code writes one dash per UTF-16 unit: a letter outside ASCII is one, an emoji two.
  four=$(printf '\360-\367')
  for b in "$@"; do b=$(printf '%s\n' "$b" | tr -d '\200-\277' | sed "s/[$four]/--/g"); for e in 's|/|-|g' 's|[/.]|-|g' 's|[^A-Za-z0-9]|-|g'; do
    m="$cfg/projects/$(printf '%s\n' "$b" | sed "$e")/memory"
    if [ -d "$m" ]; then printf '%s\n' "$m"; return 0; fi
  done; done
  echo none
}

# ── what enters a model's context ─────────────────────────────────────────────
# kind<TAB>treatment<TAB>path<TAB>reason for the paths on stdin; no output = not of interest.
classify() {
  awk '
    function out(k, t, why) { print k "\t" t "\t" $0 "\t" why }
    { b = $0; sub(/.*\//, "", b); r = "" }
    /(^|\/)\.claude\// { r = $0; sub(/^(.*\/)?\.claude\//, "", r) }
    b == "CLAUDE.md" && (r == "" || r == b) { out("claude-md", "edit"); next }
    b == "CLAUDE.local.md" && r == "" { out("local", "edit"); next }
    (b == "AGENTS.md" || b == "AGENTS.override.md") && (r == "" || r == b) { out("agents-md", "edit"); next }
    b == "REVIEW.md" && r == "" { out("review", "edit"); next }
    $0 == ".mcp.json" { out("mcp", "check", "configuration"); next }
    /^\.github\/workflows\/[^\/]*\.ya?ml$/ { out("ci", "check", "CI code"); next }
    r == "" && match($0, /(^|\/)\.(codex|agents)\/(rules|skills)\/.*\.md$/) { out($0 ~ /\.(codex|agents)\/rules\// ? "rule" : "skill", "edit"); next }
    r == "" { next }
    r == "freshness.md" { out("prompt", "check", "kit of brewcode:freshness-setup"); next }
    r ~ /^skills\/memory-sync\// { if (r == "skills/memory-sync/references/project.md") out("own", "edit"); next }
    r == "brewpage-history.md" { out("secret", "out", "holds owner keys"); next }
    r ~ /^rules\/.*\.md$/ { out("rule", "edit"); next }
    r ~ /^skills\/[^\/]+\/.*\.md$/ { out("skill", "edit"); next }
    r ~ /^skills\/[^\/]+\// { out("code", "out", "code of a skill"); next }
    r ~ /^commands\/.*\.md$/ { out("command", "edit"); next }
    r ~ /^agents\/.*\.md$/ { out("agent", "edit"); next }
    r ~ /^output-styles\/[^\/]*\.md$/ { out("style", "edit"); next }
    r ~ /^convention\/.*\.md$/ { out("convention", "edit"); next }
    r ~ /^teams\/[^\/]+\/team\.md$/ { out("team", "edit"); next }
    r ~ /^(loop|claude-security-guidance|claude-security-guidance\.local)\.md$/ || r ~ /^(placeholders|brewtools\/manager\/prompts)\/.*\.md$/ { out("prompt", "edit"); next }
    r ~ /^e2e\// && r !~ /\/scenarios\// && r ~ /\.md$/ { out("e2e", "edit"); next }
    r ~ /^features\/archive\// { out("state", "out", "task state"); next }
    r ~ /^features\/.*\.md$/ { out("board", r ~ /((TRACKER|METHODOLOGY|_TEMPLATE)\.md|^features\/templates\/.*)$/ ? "check" : "state", "rules of the task board"); next }
    r ~ /^agent-memory(-local)?\/.*\.md$/ { out("agent-memory", "ask"); next }
    r ~ /^settings(\.local)?\.json$/ { out("settings", "check", "configuration"); next }
    r ~ /^workflows\/.*\.m?js$/ { out("workflow", "check", "code, its prompts are text"); next }
    r ~ /^hooks\// { out("hook", "check", "code, the text it sends is checked"); next }
    r ~ /^(features|scheduled|e2e|plans|tasks)\// { out("state", "out", "task state"); next }
    r ~ /\.md$/ && r !~ /^(reports|worktrees|logs|tmp|[^\/]*-state)\// { out("unknown", "name", "no pattern knows it"); next }
    { out("other", "out", "no instruction text") }'
}

# Files behind `@path`: from:line<TAB>path<TAB>token; $1 = root -> paths count from the project (skills, commands), else from the file.
imports_of() {
  awk -v how="$1" '
    function norm(p,   a, n, i, o, m, s) {
      n = split(p, a, "/"); m = 0
      for (i = 1; i <= n; i++) { if (a[i] == "" || a[i] == ".") continue; if (a[i] == ".." && m && o[m] != "..") m--; else o[++m] = a[i] }
      s = ""; for (i = 1; i <= m; i++) s = s (i > 1 ? "/" : "") o[i]
      return s
    }
    { f = $0; dir = f; if (!sub(/\/[^\/]*$/, "", dir)) dir = "."; nr = 0; fence = 0
      while ((getline s < f) > 0) {
        nr++
        if (s ~ /^[ \t>]*(```|~~~)/) { fence = !fence; continue }
        if (fence) continue
        gsub(/`[^`]*`/, " ", s); n = split(s, w, /[ \t]+/)
        for (i = 1; i <= n; i++) {
          t = w[i]; if (t !~ /^[(]?@[A-Za-z0-9_.~\/\200-\377-]/) continue
          sub(/^[(]?@/, "", t); sub(/[]),;:]+$/, "", t); if (t ~ /[^.]\.$/) sub(/\.$/, "", t)
          if (t ~ /^[~\/]/) p = t; else p = norm((how == "root" ? "" : dir "/") t)
          print f ":" nr "\t" p "\t@" t
        }
      }
      close(f) }'
}

# Adds the closure over `@` imports (four hops) to $1 and dead imports to $1.broken.
close_imports() {
  local at p q tok
  hop=0; cut -f3 "$1" > "$1.seen"
  awk -F'\t' '$1 ~ /^(claude-md|local|agents-md|rule|review)$/ { print $3 }' "$1" > "$1.from"
  awk -F'\t' '$1 ~ /^(skill|command)$/ { print $3 }' "$1" > "$1.from2"
  { imports_of file < "$1.from"; imports_of root < "$1.from2"; } > "$1.found"
  while [ -s "$1.found" ] && [ "$hop" -lt 4 ]; do
    hop=$((hop + 1)); : > "$1.from"; as_git "$1.found"
    while IFS="$TAB" read -r at p tok; do
      if grep -qxF -- "$p" "$1.seen"; then continue; fi
      case "$p" in [~]/*) q="${HOME:-}/${p#??}" ;; *) q="$p" ;; esac
      if [ -f "$q" ]; then
        printf '%s\n' "$p" >> "$1.seen"
        case "$p" in
          /*|../*|[~]*) printf 'import\tout\t%s\toutside the project, imported by %s\n' "$p" "$at" >> "$1" ;;
          *.md|*.mdx|*.markdown) printf 'import\tedit\t%s\timported by %s\n' "$p" "$at" >> "$1"; printf '%s\n' "$p" >> "$1.from" ;;
          *) printf 'import\tcheck\t%s\tno Markdown, imported by %s\n' "$p" "$at" >> "$1" ;;
        esac
      else case "$p" in *.md|*.mdx|*.txt|*.json) printf 'BROKEN\t%s\t%s\n' "$at" "$tok" >> "$1.broken" ;; esac; fi
    done < "$1.found"
    sort -u "$1.from" | imports_of file > "$1.found"
  done
}

# Class of a document by its name alone; a row of project.md wins.
class_docs() {
  awk '
    function out(t, why) { print "doc\t" t "\t" $0 "\t" why }
    { b = tolower($0); sub(/.*\//, "", b); p = "/" tolower($0) }
    b ~ /^(license|licence|copying|notice|changelog|changes|history|release[-_]?notes|releases)([-_.]|$)/ { out("out", "license or history"); next }
    p ~ /\/(archive|archived|_archive|reports?|vendor|third[-_]party|adrs?|decisions)\// { out("out", "archive, report, vendored or decision record"); next }
    b ~ /^(readme|contributing|code_of_conduct|security|support|governance|conventions)([-_.]|$)/ || b ~ /\.mdx$/ { out("people", ""); next }
    p ~ /\/(docs?|specs?|guides?|notes|rfcs?|design|architecture|runbooks?)\// || b ~ /^(architecture|design)\./ { out("model", ""); next }
    { out("people", "no class yet") }'
}

# The table of project.md: regex or kind=<name><TAB>treatment<TAB>owner<TAB>why<TAB>line<TAB>pattern, one line per pattern, first match wins.
card_rows() {
  [ -f "$CARD" ] || return 0
  awk '
    function rx(s,   i, c, o) {
      o = "^"; sub(/^\.\//, "", s)
      for (i = 1; i <= length(s); i++) { c = substr(s, i, 1)
        if (substr(s, i, 3) == "**/") { o = o "(.*/)?"; i += 2 } else if (substr(s, i, 2) == "**") { o = o ".*"; i++ }
        else if (c == "*") o = o "[^/]*"; else if (c == "?") o = o "[^/]"; else if (c ~ /[A-Za-z0-9_\/ -]/) o = o c; else o = o "[" c "]" }
      return o "$"
    }
    /^## / { on = ($0 ~ /^## Files/) }
    !on || !/^\|/ || /^\|[ :-]*-[ |:-]*$/ { next }
    { n = split($0, c, "|"); t = c[3]; own = c[4]; why = c[5]; gsub(/^[ `]+|[ `]+$/, "", t); gsub(/^[ `]+|[ `]+$/, "", own); gsub(/^ +| +$/, "", why)
      if (t !~ /^(edit|check|people|model|out)$/) next
      if (own == "-") own = ""
      s = c[2]; while (match(s, /`[^`]+`/)) { x = substr(s, RSTART + 1, RLENGTH - 2); s = substr(s, RSTART + RLENGTH); print (x ~ /^kind=/ ? x : rx(x)) "\t" t "\t" own "\t" why "\t" NR "\t" x } }' "$CARD"
}
card_line() { [ -f "$CARD" ] && sed -n "s/^$1:[[:space:]]*//p" "$CARD" | head -n 1 || true; }
policy() { case "$(card_line Documentation)" in included*) echo docs ;; *) echo context ;; esac; }

# The file behind a chain of links.
real() {
  local q t
  q="$1"; while [ -L "$q" ]; do t=$(readlink "$q"); case "$t" in /*) q="$t" ;; *) q="$(dirname "$q")/$t" ;; esac; done
  printf '%s/%s\n' "$(cd -P "$(dirname "$q")" && pwd)" "${q##*/}"
}

# Paths in these files as Git writes them: on macOS it may join a letter and its accent (й), find never does; on Linux those are two files.
# Git converts each part of a path alone and leaves one with an emoji, which iconv refuses.
as_git() {
  local f
  if [ "$(uname)" != Darwin ] || [ "$(g config --type=bool core.precomposeunicode 2>/dev/null)" != true ]; then return 0; fi
  for f in "$@"; do
    awk -F/ '{ for (i = 1; i <= NF; i++) print ($i ~ /[\360-\367]/ ? "" : $i) }' "$f" | iconv -f UTF-8-MAC -t UTF-8 > "$f.x" 2>/dev/null || continue
    awk -F/ -v parts="$f.x" '{ s = ""; for (i = 1; i <= NF; i++) { if ((getline p < parts) <= 0) exit 3; s = s (i > 1 ? "/" : "") ($i ~ /[\360-\367]/ ? $i : p) } print s }' "$f" > "$f.y" || die "awk cannot join the paths"
    mv "$f.y" "$f"
  done
}

# kind<TAB>treatment<TAB>path<TAB>reason<TAB>owner -> $1; $2 = docs adds the documentation.
make_list() {
  local m p q made=.git
  # Git knows which `build` and `dist` are products; without it both are left out. A skill may have any of these names.
  if ! in_git; then made=dist; fi
  find . '(' -name node_modules -o -name .git -o -path '*/.claude/reports' -o -path '*/.codex/reports' -o -path '*/.claude/worktrees' \
    -o '(' -name .next -o -name vendor -o -name .venv -o -name "$made" -o -name "${made/dist/build}" ')' ! -path '*/.claude/*' ! -path '*/.codex/skills/*' ! -path '*/.agents/skills/*' ')' -prune -o '(' -type f -o -type l ')' \
    '(' -name CLAUDE.md -o -name CLAUDE.local.md -o -name AGENTS.md -o -name AGENTS.override.md -o -name REVIEW.md -o -name .mcp.json -o -path '*/.claude/*' -o -name .claude -o -path './.github/workflows/*' \
      -o -type f -name '*.md' '(' -path '*/.codex/rules/*' -o -path '*/.codex/skills/*' -o -path '*/.agents/rules/*' -o -path '*/.agents/skills/*' ')' ')' -print \
    2> "$1.err" > "$1.find" || { [ -s "$1.err" ] && ! grep -qv 'Permission denied' "$1.err"; } || { cat "$1.err" >&2; die "find cannot list the project"; }
  if [ -s "$1.err" ]; then cat "$1.err" >&2; fi
  # A link to a folder is followed one level, a Markdown file behind a link counts at its own place; one that leads nowhere is a finding.
  : > "$1.links"; : > "$1.broken"
  sed 's|^\./||' "$1.find" | while IFS= read -r p; do
    if [ ! -L "$p" ]; then printf '%s\n' "$p"; elif [ -d "$p" ]; then find "$p/" -type f | sed 's|//*|/|g' | tee -a "$1.links"
    elif [ -e "$p" ]; then printf '%s\n' "$p" | tee -a "$1.links"; else printf 'LINK\t%s\n' "$p" >> "$1.broken"; fi; done | sort -u > "$1.all" || die "cannot follow the links"
  while IFS= read -r p; do q=$(real "$p"); case "$q" in "$PWD"/*.md) printf '%s\t%s\n' "$p" "${q#"$PWD"/}" ;; esac; done < "$1.links" \
    | awk -F'\t' '$2 ~ /(^|\/)\.(codex|agents)\/(rules|skills)\// || $2 !~ /(^|\/)\.(codex|agents|cursor|gemini)\/|(^|\/)GEMINI\.md$|(^|\/)copilot-instructions\.md$/' > "$1.targets"
  as_git "$1.all" "$1.links" "$1.targets"
  : > "$1.to"
  # A folder that Git ignores holds copies; `.claude` and its like do not count, a global ignore often names them.
  sed -nE -e 's#^(.*)/\.(claude|(codex|agents)/(rules|skills))/.*#\1#p' -e '/\.(claude|(codex|agents)\/(rules|skills))\//!s#^(.*)/[^/]*$#\1#p' "$1.all" | sort -u > "$1.dirs"; : > "$1.ignored"
  if in_git; then sed 's|$|/|' "$1.dirs" | ignored > "$1.ignored"; fi
  # What Git ignores in `.codex/` and `.agents/` was installed there; a link to it is only checked.
  : > "$1.foreign"; if in_git; then { grep -E "$OTHERS" "$1.all" || true; } | ignored > "$1.foreign"; fi
  awk -v ig="$1.ignored" 'BEGIN { while ((getline d < ig) > 0) bad[++n] = d }
    { for (i = 1; i <= n; i++) if (index($0, bad[i]) == 1) next; print }' "$1.all" | classify \
    | awk -F'\t' -v ff="$1.foreign" "$LOAD"'BEGIN { OFS = "\t"; load(ff, no) } $3 in no { $2 = "out"; $4 = "Git ignores it" } { print }' > "$1.raw"
  # The target takes the place of a row that nobody would read: Claude loads the text through the link.
  awk -F'\t' -v to="$1.to" -v ff="$1.foreign" "$LOAD"'BEGIN { load(ff, no) } FILENAME == ARGV[1] { row[++n] = $0; at[n] = $3; if ($1 == "secret" || $2 !~ /^(out|state|name)$/) have[$3] = 1; if ($2 == "edit") ed[$3] = 1; next }
    !($1 in ed) || ($2 in no) { next } { print $1 > to } !($2 in have) { have[$2] = now[$2] = 1; add[++m] = "import\tedit\t" $2 "\tlinked by " $1 }
    END { for (i = 1; i <= n; i++) if (!(at[i] in now)) print row[i]; for (i = 1; i <= m; i++) print add[i] }' "$1.raw" "$1.targets" > "$1.x" || die "awk cannot follow the links"; mv "$1.x" "$1.raw"
  # Links and our kits are checked, never edited; private memory counts only where Git holds it; a CI file only with a prompt.
  if in_git; then g ls-files -- '*agent-memory*'; fi > "$1.tracked"
  awk -F'\t' -v kits="$KITS" -v lf="$1.links" -v tf="$1.tracked" -v gf="$1.to" "$LOAD"'
    BEGIN { OFS = "\t"; load(lf, link); load(gf, listed); load(tf, tracked) }
    { k = $1; t = $2; p = $3; why = $4; n = 0; kit = a = z = ""; ci = 0
      if (k == "agent-memory") { if (p in tracked) { t = "edit" } else { t = "out"; why = "private memory, not in Git" } }
      if (p in link && t !~ /^(out|state|name)$/) { t = p in listed ? "out" : "check"; why = "link" (t == "out" ? ", its target counts" : "") }
      else if (k == "ci" || k == "board" || (t == "edit" && k != "own")) {
        while ((got = (getline s < p)) > 0) { n++
          if (n <= 40 && kit == "" && s ~ /generated_by/ && match(s, kits)) kit = substr(s, RSTART, RLENGTH)
          if (s ~ /[^ \t]/) { if (a == "") a = s; z = s } if (tolower(s) ~ /^[ \t]*-?[ \t]*prompt:|claude( |$)/) ci = 1 }
        if (got < 0) { print "cannot read " p > "/dev/stderr"; bad = 1; exit }
        close(p)
        if (k == "ci" && !ci) next
        if (t == "state" && kit == "") { k = "state"; t = "out"; why = "task state" }
        if (kit != "") { t = "check"; why = "kit of " kit } else if (t == "edit" && a ~ /<!-- BEGIN/ && z ~ /END.*-->/) { t = "check"; why = "another tool writes it" }
      }
      print k, t, p, why }
    END { if (bad) exit 3 }' "$1.raw" > "$1" || die "awk cannot read the files"
  close_imports "$1"
  m=$(memory_dir); if [ -d "$m" ]; then find "$m" -name '*.md' | sort | sed "s|.*|memory${TAB}out${TAB}&${TAB}private memory, not agreed|" >> "$1"; fi
  if [ "${2:-}" = docs ]; then
    if in_git; then g ls-files -co --exclude-standard; else find . -name .git -prune -o -type f -print | sed 's|^\./||'; fi > "$1.files" || die "cannot list the documents"
    awk 'tolower($0) ~ /\.(md|mdx|markdown|rst|adoc)$/ && !/(^|\/)\.(claude|codex|agents|cursor|gemini)\/|(^|\/)GEMINI\.md$|(^|\/)copilot-instructions\.md$/' "$1.files" | sort -u > "$1.md"
    # Git still names a deleted file; a link counts at its target.
    cut -f3 "$1" "$1.raw" | sort -u | comm -13 - "$1.md" | while IFS= read -r p; do if [ -f "$p" ] && [ ! -L "$p" ]; then printf '%s\n' "$p"; fi; done | class_docs > "$1.docs"
    awk -F'\t' '{ t = $2; w = $4; if (t != "out") { for (i = 0; i < 10 && (getline s < $3) > 0; i++) if (tolower(s) ~ /do not edit|auto-?generated|generated (by|from)/) { t = "out"; w = "generated" } close($3) } print $1 "\t" t "\t" $3 "\t" w }' "$1.docs" >> "$1"
  fi
  # Generated files and skills of skills-lock.json are only checked; an imported document for people keeps its tone; then the project's own rows win, the first that matches.
  card_rows > "$1.card"
  awk -F'\t' -v card="$1.card" '
    # A comment that says so, or a line that begins with it: a rule about generated files is none.
    function made(f,   s, i, r) {
      for (i = 0; i < 20 && (getline s < f) > 0; i++) { s = tolower(s); if (s ~ /generated_by/) continue
        if (s ~ /^[ \t]*<!--.*(generated|do not edit)/ || s ~ /^[ \t>*_#\/]*(this (file|document) (is|was) |auto-?|automatically )?generated (by|from) / || s ~ /^[ \t>*_#\/]*(generated.*do not edit|do not edit.*generated (by|from)|this (file|document) (is|was) (auto-?|automatically )?generated)/) { r = 1; break } }
      close(f); return r + 0 }
    function locked(f,   r, s, n) {
      if (f !~ /(^|\/)\.(claude|codex|agents)\/skills\/[^\/]+\//) return 0
      r = f; sub(/\.(claude|codex|agents)\/skills\/.*/, "", r); n = substr(f, length(r) + 1); sub(/^[^\/]*\/skills\//, "", n); sub(/\/.*/, "", n)
      if (!(r in lock)) { lock[r] = ""; while ((getline s < (r "skills-lock.json")) > 0) lock[r] = lock[r] s; close(r "skills-lock.json"); sub(/^.*"skills"[ \t]*:/, "", lock[r]); gsub(/"[ \t]*:[ \t]*\{/, "\":{", lock[r]) }
      return index(lock[r], "\"" n "\":{") }
    BEGIN { while ((getline l < card) > 0) { split(l, c, "\t"); rx[++n] = c[1]; tr[n] = c[2]; ow[n] = c[3]; wy[n] = c[4]; no[n] = "NOTE line " c[5] ": `" c[6] "` matches no file" } OFS = "\t" }
    { b = tolower($3); sub(/.*\//, "", b); own = ""
      if ($2 == "edit" && $1 !~ /^(own|doc)$/) { if (locked($3)) { $2 = "check"; $4 = "installed, skills-lock.json" } else if (made($3)) { $2 = "check"; $4 = "generated" } }
      if ($1 == "import" && $2 == "edit" && b ~ /^(readme|contributing)/) $2 = "people"
      for (i = n; i; i--) if (rx[i] == "kind=" $1 || (rx[i] !~ /^kind=/ && $3 ~ rx[i])) { hit[i] = f = i }
      if (f) { $2 = tr[f]; own = ow[f]; if (wy[f] != "") $4 = wy[f]; f = 0 }
      print $1, $2, $3, $4, own }
    END { for (i = 1; i <= n; i++) if (!hit[i] && rx[i] !~ /^kind=/) print no[i] > (card ".idle") }' "$1" > "$1.new" && mv "$1.new" "$1" || die "awk cannot apply the rows of $CARD"
}

# Markdown below `.claude/` that no pattern knows, one row per folder.
unknown() { awk -F'\t' '$2 == "name" { d = $3; sub(/\/[^\/]*$/, "", d); if (match(d, /\.claude\/[^\/]+/)) d = substr(d, 1, RSTART + RLENGTH - 1); if (!n[d]++) o[++m] = d } END { for (i = 1; i <= m; i++) print "UNKNOWN\t" o[i] "\t" n[o[i]] " files" }'; }

do_list() {
  local t
  t=$(mktemp -d "$TMPROOT/memory-sync.XXXXXX") || die "cannot create a folder under $TMPROOT"
  NEW="$t"; make_list "$t/list.tsv" "${1:-}"
  awk -F'\t' '$2 == "name" { next } $2 != "out" { print; next } { k = $1 "\t" $4; n[k]++; if (n[k] == 1) first[k] = $3 }
    END { for (k in n) { split(k, a, "\t"); print a[1] "\tout\t" first[k] (n[k] > 1 ? " +" n[k] - 1 : "") "\t" a[2] | "sort" } }' "$t/list.tsv"
  unknown < "$t/list.tsv"; cat "$t/list.tsv.broken"
  if [ "${1:-}" = docs ] && [ -f "$t/list.tsv.card.idle" ]; then cat "$t/list.tsv.card.idle"; fi
  sed "s|\$|${TAB}Git ignores this folder: copies|; s|^|copy${TAB}out${TAB}|" "$t/list.tsv.ignored"
}

# ── start ─────────────────────────────────────────────────────────────────────

# Dead references: backticked paths and Markdown links that resolve neither from the project nor from the file's folder.
# A path from `/` is a server path, a route or a site link unless it leads into this project.
broken_refs() {
  local ln tok how
  awk '/^[ \t>]*(```|~~~)/ { fence = !fence; next } fence { next }
       { s = $0; while (match(s, /`[^` ]+`/)) { t = substr(s, RSTART + 1, RLENGTH - 2); s = substr(s, RSTART + RLENGTH); sub(/^@/, "", t); if (t ~ /\//) print NR "\t" t }
         s = $0; gsub(/`[^`]*`/, "", s); while (match(s, /\]\([^) ]+\)/)) { t = substr(s, RSTART + 2, RLENGTH - 3); s = substr(s, RSTART + RLENGTH); sub(/#.*/, "", t); if (t != "") print NR "\t" t "\tlink" } }' < "$1" \
    | while IFS="$TAB" read -r ln tok how; do
        case "$tok" in "$PWD"/*) ;; /*|*'*'*|*'{'*|*'$'*|*'<'*|'~'*|*:*//*|mailto:*|-*|*'('*|*'|'*|*'='*|*'%'*) continue ;; esac
        tok="${tok%%::*}"; tok="${tok%%:[0-9]*}"; tok="${tok%[.,;]}"
        case "${tok##*/}" in *.*|'') ;; *) continue ;; esac
        # `disable` of a setup parks a file, `enable` brings it back.
        [ -e "$tok" ] || [ -e "$tok.disabled" ] || [ -e "$(dirname "$1")/$tok" ] || printf '%s:%s\t%s\t%s\n' "$1" "$ln" "$tok" "$how"
      done
}
# BROKEN rows of the dead references in $1/dead.tsv, but for paths that Git ignores (output, logs) and those written from inside a module:
# they end the path of a file of the project. A Markdown link has only one place it can mean.
broken_rows() {
  if [ ! -s "$1/dead.tsv" ]; then return 0; fi
  cut -f2 "$1/dead.tsv" | sed -e ':a' -e 's|^\.\{1,2\}/||' -e 'ta' > "$1/tails"
  : > "$1/off"; : > "$1/gone"
  if in_git; then
    g ls-files -d > "$1/gone"
    sort -u "$1/tails" | ignored > "$1/off"
  fi
  awk -F'\t' -v R="$1/" "$LOAD"'
    BEGIN { while ((getline l < (R "tails")) > 0) { tail[++n] = l; want[l] = 1 } load(R "off", off); load(R "gone", gone)
      while ((getline l < (R "list.tsv.files")) > 0) { if (l in gone) continue; m = split(l, a, "/"); for (i = 1; i <= m; i++) { s = ""; for (j = i; j <= m; j++) { s = s a[j]; if (s in want) end[s] = 1; s = s "/"; if (s in want) end[s] = 1 } } } }
    { t = tail[NR]; if (!(t in off) && ($3 == "link" || !(t in end))) print "BROKEN\t" $1 "\t" $2 }' "$1/dead.tsv" || die "awk cannot look up the paths"
}

do_start() {
  local a d run commit pick=""
  scope=default full=0 docs="" only="" skip="" look=""
  for a in "$@"; do case "$a" in
    named) [ "$scope" = all ] || scope=named ;; all|hard) scope=all ;; full) full=1 ;; docs) docs=docs full=1 ;; context) docs=context ;; seen=*) look="${a#seen=}"; need_run "$look" ;;
    only=*) only=",${a#only=}," ;; out=*) skip=",${a#out=}," ;;
    file=*) a="${a#file=}"; a="${a#"$PWD"/}"; a="${a#./}"; [ -n "$a" ] || die "file= names no file"; pick="$pick$a
" ;; *) die "start does not know '$a'" ;; esac; done
  printf '%s\n' "$only$skip" | tr ',' '\n' | while IFS= read -r a; do case "$KINDS" in *" $a "*) ;; *) [ -z "$a" ] || die "no kind '$a', the kinds are:$KINDS" ;; esac; done
  run=$(mktemp -d "$TMPROOT/memory-sync.XXXXXX") || die "cannot create a folder under $TMPROOT"
  NEW="$run"; cat > "$run/terms.in"; sf=$(state_file); have=0; [ ! -f "$sf" ] || have=1
  echo "RUN=$run"; [ -z "$ROOT" ] || echo "ROOT=$ROOT"
  pol=$(policy); lifted=0
  case "$docs" in docs) if [ "$pol" = context ]; then lifted=1; fi; pol=docs ;; context) pol=context ;; esac
  make_list "$run/list.tsv" docs
  printf '%s' "$pick" > "$run/pick.in"; as_git "$run/pick.in"
  # A link whose target counts stands for its target.
  awk -F'\t' 'FILENAME == ARGV[1] { to[$1] = $2; next } FILENAME == ARGV[2] { if ($4 == "link, its target counts") link[$3]; next } { print ($0 in link) && ($0 in to) ? to[$0] : $0 }' \
    "$run/list.tsv.targets" "$run/list.tsv" "$run/pick.in" > "$run/pick.txt"
  awk -F'\t' 'FILENAME == ARGV[1] { t[$3] = $2; why[$3] = $4; next } !($0 in t) { print "SKIP\t" $0 "\tno such file or no instruction text" } t[$0] ~ /^(out|name)$/ { print "SKIP\t" $0 "\t" why[$0] }' "$run/list.tsv" "$run/pick.txt"
  if [ "$lifted" = 1 ]; then echo "POLICY context only, lifted for this run"; else echo "POLICY $pol"; fi
  commit=$(sed -n 's/^commit=//p' "$sf" 2>/dev/null | head -n 1 || true)
  { git rev-parse -q --verify HEAD 2>/dev/null || echo none; } > "$run/head"
  dirty_paths > "$run/dirty.txt"; sums < "$run/dirty.txt" | sort > "$run/dirty0.tsv"
  # After a look at the diff the state of that first run counts: what came in between is new to the next one.
  cp "${look:-$run}/dirty0.tsv" "$run/src0.tsv"; [ -z "$look" ] || cp "$look/head" "$run/head"
  cp "$run/dirty.txt" "$run/x"
  if [ "$have" = 0 ]; then echo "NO-RECORD first sync of this repository on this machine"
  elif in_git; then
    if git rev-parse -q --verify "$commit^{commit}" >/dev/null 2>&1; then
      # A value that was synced before its commit and then thrown away is in no diff: its recorded bytes tell.
      if [ "$scope" != named ]; then { g diff --relative --no-renames --name-only "$commit" HEAD; awk -F'\t' 'NF == 3 && $2 == "-" { print $3 }' "$sf"; } >> "$run/x"; fi
    else have=0; echo "NO-RECORD the recorded commit is gone"; fi
  fi
  # A folder is a submodule or a repository of its own: no byte count says whether it moved.
  sort -u "$run/x" | while IFS= read -r a; do if [ -d "$a" ]; then echo "NOTE changes inside $a are not followed" >&3; else printf '%s\n' "$a"; fi; done 3>&1 > "$run/changed.txt"
  # `named` and a limit look at a part only: the next plain run still compares with the older commit.
  : > "$run/part"; if [ "$have" = 1 ]; then case "$scope$only$skip$pick" in default|all) ;; *) echo "$commit" > "$run/part" ;; esac; fi
  # was = recorded bytes, seen = those that a sync has read; a path at recorded bytes did not move.
  : > "$run/was.tsv"; : > "$run/seen.tsv"
  if [ "$have" = 1 ]; then
    awk -F'\t' -v o="$run/seen.tsv" 'NF == 3 { print $1 "\t" $3; if ($2 != "-") print $1 "\t" $3 >> o }' "$sf" | sort > "$run/was.tsv"
  fi
  { cut -f3 "$run/list.tsv"; cat "$run/changed.txt"; } | sort -u > "$run/x"; { sums < "$run/x"; undated "$run" < "$run/x"; } | sort -u > "$run/is.tsv"
  comm -12 "$run/was.tsv" "$run/is.tsv" | cut -f2- | sort -u > "$run/still.txt"
  sort -u "$run/seen.tsv" | comm -12 - "$run/is.tsv" | cut -f2- | sort -u > "$run/same.txt"
  sort -u "$run/changed.txt" | comm -23 - "$run/still.txt" > "$run/moved.txt"
  # Names that every project has say nothing about a file, nor does a path of one or two letters; a given value counts at any length.
  { cat "$run/terms.in"; { cat "$run/moved.txt"; awk -F/ 'NF > 1 { print $NF }' "$run/terms.in" "$run/moved.txt"; } | awk 'length($0) >= 3' \
      | grep -vE '^((README|CLAUDE|AGENTS|AGENTS\.override|SKILL|MEMORY)\.md|index\.[a-z]+|package(-lock)?\.json|.*\.lock)$' || true; } \
    | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' | awk 'length($0) && !seen[$0]++' > "$run/terms.txt"
  # Every file that is due, with its reason; `due.tsv` is the whole truth, `take.tsv` what this run may do.
  # `names X` = one term to look at, so a file that nobody read whole yet never gets it in a run that reads files whole.
  sort -u "$run/moved.txt" "$run/terms.in" > "$run/hot.txt"
  awk -F'\t' -v R="$run/" -v full="$full" -v scope="$scope" "$LOAD$FACTS"'
    BEGIN { OFS = "\t"; load(R "hot.txt", hot); load(R "same.txt", same); load(R "pick.txt", pick)
      while ((getline l < (R "seen.tsv")) > 0) { sub(/^[^\t]*\t/, "", l); was[l] = 1 } while ((getline l < (R "terms.txt")) > 0) term[++n] = l }
    $2 == "out" || $2 == "name" { next }
    { p = $3; ln = 0; hit = ""; while ((got = (getline s < p)) > 0) { ln++; if (hit == "") for (i = 1; i <= n; i++) if (length(term[i]) < 3 ? has(s, term[i], 1) : index(s, term[i])) { hit = term[i]; break } }
      if (got < 0) { print "cannot read " p > "/dev/stderr"; bad = 1; exit } close(p)
      if (p in hot) r = "changed"
      else if ($1 == "doc" && !full && !(p in pick)) { r = hit == "" ? "" : "names " hit; if (r == "" && !(p in same)) unread++ }
      else if (scope == "all") r = "all"
      else if (!(p in same) && (p in was)) r = "changed"
      else if (!(p in same) && (scope != "named" || hit == "")) r = "never read"
      else r = hit == "" ? "" : "names " hit
      gsub(/\t/, " ", r); gsub(/\t/, " ", hit)
      if (r != "") print $1, $2, p, r, ($5 == "" ? "general-purpose" : $5), ln, hit }
    END { print unread + 0 > (R "unread"); if (bad) exit 3 }' "$run/list.tsv" > "$run/due.tsv" || die "awk cannot search the files"
  : > "$run/due.docs"; [ "$pol" = docs ] || { echo 0 > "$run/unread"; : > "$run/x"; awk -F'\t' -v R="$run/" "$LOAD"'BEGIN { load(R "pick.txt", pick) } { print > (R ($1 == "doc" && !($3 in pick) ? "due.docs" : "x")) }' "$run/due.tsv"; mv "$run/x" "$run/due.tsv"; }
  # limit.txt = instruction files that `only=`, `out=` and `file=` leave to this run, due or not: final allows an old copy or a moved fact there.
  : > "$run/limit.txt"
  awk -F'\t' -v s="$scope" -v only="$only" -v skip="$skip" -v R="$run/" -v some="${pick:+1}" "$LOAD"'
    BEGIN { load(R "pick.txt", pick) } some && !($3 in pick) { next }
    only != "" && !index(only, "," $1 ",") || skip != "" && index(skip, "," $1 ",") { next }
    FILENAME == ARGV[1] { if ($1 != "doc" && $2 == "edit") print $3 > (R "limit.txt"); next }
    s == "named" && ($4 == "never read" || $1 == "memory") { next } { print }' "$run/list.tsv" "$run/due.tsv" > "$run/take.tsv"
  unknown < "$run/list.tsv"
  awk '/^LINK\t/' "$run/list.tsv.broken"
  d="${CLAUDE_CONFIG_DIR:-${HOME:-}/.claude}/rules"; if [ -e "$d" ]; then find -H "$d" -type l ! -exec test -e {} \; -print | sed "s/^/LINK$TAB/"; fi
  if [ "$pol" = context ]; then stale_docs "$run" "$full"; fi
  # A new value in the code is in no file name: somebody has to look at the diff and say `seen=RUN` before anything is called in sync.
  # Named files that are all read whole need no such look.
  : > "$run/look.txt"; awk -F'\t' '$4 !~ /^names / { print $3 }' "$run/take.tsv" | sort -u > "$run/whole.txt"
  if [ "$have$scope$look" = 1default ] && { [ -z "$pick" ] || [ -n "$(sort -u "$run/pick.txt" | comm -23 - "$run/whole.txt")" ]; }; then
    awk -F'\t' '$1 !~ /^(code|other)$/ { print $3 }' "$run/list.tsv" | sort -u | comm -13 - "$run/moved.txt" | awk -v s="$SELF" 'index($0, s) != 1' > "$run/look.txt"
    awk -v c="$commit" 'NR <= 10 { l = l (NR > 1 ? ", " : "") $0 } END { if (NR) print "CHANGED\t" substr(c, 1, 12) "\t" NR " files\t" l (NR > 10 ? ", ..." : "") }' "$run/look.txt"
  fi
  pack "$run" "$scope" "$full"; NEW=""; drop_run "$look"
}

# Documents that this run must not touch: those that name a change fact, at `full` also those older than a file they cite.
stale_docs() {
  awk -F'\t' '$4 != "changed" && $7 != "" { print "STALE-DOC\t" $3 "\tnames " $7 }' "$1/due.docs" > "$1/stale.tsv"
  if [ "$2" = 1 ] && in_git && git rev-parse -q --verify HEAD >/dev/null; then
    g ls-files > "$1/tracked.txt"; g log --relative --since='400 days ago' --no-merges --format='@%cs' --name-only > "$1/log.txt"
    awk -F'\t' '$1 == "doc" && $2 != "out" { print $3 }' "$1/list.tsv" > "$1/docs.txt"
    awk 'FILENAME == ARGV[1] { tracked[$0] = 1; next } FILENAME == ARGV[2] { if (/^@/) day = substr($0, 2); else if (day > at[$0]) at[$0] = day; next }
      { f = $0; upd = (f in at) ? at[f] : "0"; n = 0; top = ""; split("", seen)
        while ((getline s < f) > 0) { if (s ~ /^last_updated:/ && match(s, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/)) upd = substr(s, RSTART, 10)
          while (match(s, /`[^`]+`/)) { p = substr(s, RSTART + 1, RLENGTH - 2); s = substr(s, RSTART + RLENGTH); sub(/^\.\//, "", p); sub(/:[0-9].*$/, "", p)
            if (p ~ /\.md$/ || !(p in tracked) || (p in seen) || at[p] <= upd) continue
            seen[p] = 1; n++; if (top == "" || at[p] > at[top]) top = p } }
        close(f); if (n) print "STALE-DOC\t" f "\tolder than " n " cited files, newest " top " " at[top] }' "$1/tracked.txt" "$1/log.txt" "$1/docs.txt" >> "$1/stale.tsv"
  fi
  awk -F'\t' '!s[$2]++ { n++; if (n <= 20) print } END { if (n > 20) print "STALE-DOC\t+" n - 20 " more" }' "$1/stale.tsv"
}

# Copies and rows of what is taken: SELF, or up to WAVE units; the rest comes with the next start after mark.
pack() {
  local n l p c ln u part
  n=$(awk 'END { print NR }' "$1/take.tsv"); l=$(awk -F'\t' '{ s += $6 } END { print s + 0 }' "$1/take.tsv")
  if [ "$n" -eq 0 ]; then
    : > "$1/units.tsv"; : > "$1/base.txt"; : > "$1/base.tsv"; p=$(awk 'END { print NR }' "$1/due.tsv"); u=$(cat "$1/unread")
    if [ -s "$1/look.txt" ]; then return 0; fi
    if [ "$p" -gt 0 ]; then echo "IN-SYNC nothing to do in these limits, $p other files are due"; elif [ "$u" -gt 0 ]; then echo "IN-SYNC nothing to do; $u documents were never read: full"
    elif in_git; then echo "IN-SYNC nothing to do"; else echo "IN-SYNC nothing to do; without Git a change in the code is not seen"; fi
    return 0
  fi
  if [ "$2" != all ] && [ "$3" = 0 ] && [ "$n" -le "$SELF_FILES" ] && [ "$l" -le "$SELF_LINES" ] && ! grep -q "^memory$TAB" "$1/take.tsv"; then
    echo "SELF $n files, $l lines"; awk -F'\t' '{ print "0\t" $0 }' "$1/take.tsv" > "$1/units.tsv"
  else
    # One unit if everything fits, else per owner; instructions first, a memory folder is never split from its index.
    awk -F'\t' -v ml="$UNIT_LINES" -v mf="$UNIT_FILES" -v one="$(( n <= UNIT_FILES && l <= UNIT_LINES ))" '
      { key = one ? "1\tgeneral-purpose\tx" : ($1 == "doc" ? "2" : "1") "\t" $5 "\t" ($1 ~ /memory$/ ? "m" : "x"); if (!(key in seen)) { seen[key] = 1; ord[++nk] = key } row[key, ++c[key]] = $0; ln[key, c[key]] = $6 }
      END { for (pass = 1; pass <= 2; pass++) for (i = 1; i <= nk; i++) { k = ord[i]; if (substr(k, 1, 1) != pass) continue
          u++; cl = cf = 0; mem = (k ~ /m$/)
          for (j = 1; j <= c[k]; j++) { if (cf && !mem && (cl + ln[k, j] > ml || cf >= mf)) { u++; cl = cf = 0 } print u "\t" row[k, j]; cl += ln[k, j]; cf++ } } }' "$1/take.tsv" > "$1/all-units.tsv"
    awk -F'\t' -v w="$WAVE" '$1 <= w' "$1/all-units.tsv" > "$1/units.tsv"
  fi
  # The copies: every instruction file for `lost`, and each file of this wave.
  awk -F'\t' '$2 != "out" && $1 != "doc" { print $3 }' "$1/list.tsv" > "$1/base.txt"; cut -f4 "$1/units.tsv" >> "$1/base.txt"
  sort -u "$1/base.txt" | while IFS= read -r p; do if [ -f "$p" ]; then mkdir -p "$1/base/$(dirname "$p")"; cp "$p" "$1/base/$p" || exit 2; fi; done || die "cannot copy the files"
  sort -u "$1/base.txt" | sums > "$1/base.tsv"
  awk -F'\t' -v run="$1" '$1 != u { u = $1; if (u) print "UNIT " u " " $6 } { print "  " $4 "\t" $7 " lines\t" $3 "\t" $5 }' "$1/units.tsv"
  # freshness.md names folders that a project may lack.
  cut -f4 "$1/units.tsv" | sort -u | while IFS= read -r p; do case "/$p" in */.claude/freshness.md) ;; *.md|*.mdx) broken_refs "$p" || die "cannot scan $p" ;; esac; done > "$1/dead.tsv"
  broken_rows "$1"
  awk '/^BROKEN\t/' "$1/list.tsv.broken"
  cut -f4 "$1/units.tsv" | while IFS= read -r p; do case "$p" in MEMORY.md|*/MEMORY.md) c=$(wc -c < "$p" | tr -d ' '); ln=$(lines "$p"); if [ "$ln" -gt 200 ] || [ "$c" -gt 25000 ]; then printf 'OVER\t%s\t%s/%s\n' "$p" "$ln" "$c"; fi ;; esac; done
  # A run on a part keeps the older commit, so the files it has done would be due again: it names what is left, quoted for the shell.
  case "$2$only$skip$pick" in default|all) part="" ;; *) part=1 ;; esac
  if [ -f "$1/all-units.tsv" ]; then awk -F'\t' -v w="$WAVE" -v part="$part" '
    $1 > w { n++; u = $1; p = "file=" $4; if (p !~ /^[A-Za-z0-9_.\/@%+,:=\200-\377-]+$/) { gsub(/\047/, "\047\\\047\047", p); p = "\047" p "\047" } left = left " " p }
    END { if (n) print "MORE " u - w " units, " n " files: after mark start again " (part ? "with only" left : "without all, hard, seen= and terms") }' "$1/all-units.tsv"; fi
}

# ── check, final, mark ────────────────────────────────────────────────────────
# Breaks that the edit made: an order the old table did not have, a row whose old text had another id.
id_problems() {
  awk -F'|' '
    FILENAME == ARGV[1] {
      if (!/^\|/) t++
      else if ($0 ~ /^\|[ \t]*[0-9]+[ \t]*\|/) { id = $2 + 0; b = $0; sub(/^\|[^|]*\|/, "", b); old[b] = id; had[b, id] = 1; hi[t + 0, id] = FNR; if (!((t + 0, id) in lo)) lo[t + 0, id] = FNR }
      next }
    !/^\|/ { prev = -1; next }
    /^\|[ \t]*[0-9]+[ \t]*\|/ { id = $2 + 0; b = $0; sub(/^\|[^|]*\|/, "", b)
      if (prev >= 0 && id <= prev) { was = 0; for (k = 0; k <= t; k++) if (((k, prev) in lo) && ((k, id) in hi) && lo[k, prev] < hi[k, id]) was = 1
        if (!was) print "id-order " prev " before " id " (line " FNR ")" }
      if ((b in old) && !((b, id) in had)) print "renumbered " old[b] " -> " id " (line " FNR ")"
      prev = id }' "$1" "$2"
}
added() { awk 'FILENAME == ARGV[1] { c[$0]++; next } { if (c[$0] > 0) c[$0]--; else print FNR "\t" $0 }' "$1" "$2"; }
# Added lines that end with a whole old line which is gone: an Edit with an empty new_string took the line break too.
joined() {
  awk 'FILENAME == ARGV[1] { old[$0]++; next } { new[++m] = $0; have[$0]++ }
    END { for (j = 1; j <= m; j++) { l = new[j]; if (l in old) continue
      for (b in old) { i = length(l) - length(b); if (i < 1 || length(b) < 6 || old[b] <= have[b] + 0 || substr(l, i + 1) != b) continue
        if (b ~ /^[ \t]*([-*+#|]|[0-9]+[.)])/ || substr(l, i, 1) !~ /[ \t]/) { print j; break } } } }' "$1" "$2"
}
# Added lines with letters outside ASCII (first bytes of UTF-8 letters), up to three words; not where half of the old text is like that.
foreign() {
  P="$3" awk 'BEGIN { L = "[\303-\341\343-\355]" }
    FILENAME == ARGV[1] { c[$0]++; if (NF) { n++; if ($0 ~ L) f++ } next }
    c[$0] > 0 { c[$0]--; next } $0 !~ L || (n && f * 2 >= n) { next }
    { m = split($0, w, /[ \t]+/); s = ""; k = 0; for (i = 1; i <= m && k < 3; i++) if (w[i] ~ L) s = s (k++ ? " " : "") w[i]; print "LANG\t" ENVIRON["P"] ":" FNR "\t" s }' "$1" "$2"
}
# Lines of the body; Claude Code itself rewrites the frontmatter of a private memory file, the only kind with an absolute path.
size_of() { case "$1" in /*) awk 'NR == 1 && /^---$/ { fm = 1; next } fm && /^---$/ { fm = 0; next } !fm && NF { n++ } END { print n + 0 }' "$2" ;; *) lines "$2" ;; esac; }

do_check() {
  local run f now base a b m ln
  run="$1"; need_run "$run"; shift; [ "$#" -gt 0 ] || die "check takes the files of a unit"; rc=0
  for f in "$@"; do
    f="${f#./}"; now=$(at "$f"); base="$run/base/$f"; bad=0; fail() { printf 'FAIL\t%s\t%s\n' "$f" "$*"; bad=1; }
    [ -f "$base" ] || { fail "not taken by this run"; rc=1; continue; }
    [ -f "$f" ] || { printf 'GONE\t%s\n' "$f"; continue; }
    cmp -s "$base" "$f" && { printf 'SAME\t%s\n' "$f"; continue; }
    a=$(size_of "$f" "$base"); b=$(size_of "$f" "$f")
    [ "$b" -le "$a" ] || { printf 'GROW\t%s\t%s->%s\n' "$f" "$a" "$b"; bad=1; }
    if [ "$(head -1 "$base")" = "---" ] && ! awk 'NR == 1 && $0 != "---" { exit 1 } NR > 1 && /^---[[:space:]]*$/ { ok = 1; exit } END { exit !ok }' "$now"; then fail "frontmatter open/close broken"; fi
    [ "$(grep -c '\[DICT:' "$f" || true)" -ge "$(grep -c '\[DICT:' "$base" || true)" ] || fail "[DICT:] header lost"
    case "${f##*/}" in CLAUDE.md|AGENTS.md) s=/memory-sync ;; *) s='finished large task run `/memory-sync`' ;; esac
    if grep -qF "$s" "$base" && ! grep -qF /memory-sync "$f"; then fail "the /memory-sync line is gone"; fi
    m=$(grep -m 1 '^Before you create or edit an agent, skill, .*freshness\.md`.* once per session and follow it\.' "$base" || true)
    if [ -n "$m" ] && ! grep -qxF -- "$m" "$f"; then fail "the line about freshness.md is gone or changed"; fi
    id_problems "$base" "$now" > "$run/x"; while IFS= read -r m; do fail "$m"; done < "$run/x"
    joined "$base" "$now" > "$run/x"; while IFS= read -r m; do fail "line $m holds two lines of the old text"; done < "$run/x"
    added "$base" "$now" > "$run/added"
    s=0; grep -E -- "$SECRET_RE" "$run/added" > "$run/x" || s=$?; [ "$s" -le 1 ] || die "secret scan failed on $f"
    while IFS="$TAB" read -r ln _; do fail "line $ln: secret-shaped value added (not printed)"; done < "$run/x"
    if [ "$bad" -eq 0 ]; then printf 'OK\t%s\t%s->%s\n' "$f" "$a" "$b"; else rc=1; fi
  done
  return "$rc"
}

# Facts of one text file: backticked words, numbers with their unit, link targets. Numbers of a list or a line position are layout.
FACTS='
  function facts(s,   t) {
    split("", F); nf = 0; r = s
    while (match(r, /`[^`]+`/)) { F[++nf] = substr(r, RSTART + 1, RLENGTH - 2); r = substr(r, 1, RSTART - 1) " " substr(r, RSTART + RLENGTH) }
    while (match(r, /https?:\/\/[^] )>"]+|\]\([^) ]+\)/)) { t = substr(r, RSTART, RLENGTH); r = substr(r, 1, RSTART - 1) " " substr(r, RSTART + RLENGTH); gsub(/^\]\(|\)$|[.,;:]$/, "", t); F[++nf] = t }
    sub(/^[ \t]*[0-9]+[.)][ \t]/, "", r); sub(/^\|[ \t]*[0-9]+[ \t]*\|/, "|", r)
    while (match(r, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]|[0-9]+([.:][0-9]+)*( ?(%|ms|s|min|h|d|days?|hours?|minutes?|seconds?|[KMGT]?B|[kKM]|px|lines?|files?))?/)) { t = substr(r, RSTART, RLENGTH); c = substr(r, RSTART - 1, 1); r = substr(r, RSTART + RLENGTH); if (c !~ /[A-Za-z_#-]/ && t !~ /^[0-9]$/) F[++nf] = t }
  }
  # t in s, a number never as a part of a longer one; with w the same for a word.
  function has(s, t, w,   a, z, i, o, l) {
    if (!index(s, t)) return 0
    if (w) while ((i = index(s, t)) > 0) { if ((t !~ /^[A-Za-z]/ || substr(" " s, i, 1) !~ /[A-Za-z0-9_]/) && (t !~ /[A-Za-z]$/ || substr(s, i + length(t), 2) !~ /^([A-Za-z0-9_]|:[A-Za-z])/)) { w = 0; break } s = substr(s, i + 1) }
    if (w) return 0
    a = t ~ /^[0-9]/; z = t ~ /[0-9]$/; if (!a && !z) return 1
    l = length(t); o = 0
    while ((i = index(substr(s, o + 1), t)) > 0) { i += o; if (!(a && substr(" " s, i, 1) ~ /[0-9]/) && !(a && i > 2 && substr(s, i - 2, 2) ~ /[0-9][.]/) && !(z && substr(s, i + l, 2) ~ /^([0-9]|[.][0-9])/)) return 1; o = i }
    return 0
  }
  function limits(s,   n, k) { s = " " tolower(s) " "; gsub(/n(\047|\342\200\231)t/, "n not ", s); gsub(/[^a-z\200-\377]+/, "  ", s); n = 0; while (match(s, / (not|never|no|only|unless|except|without|must|cannot|не|нет|нельзя|никогда|только|кроме|без) /)) { n++; s = substr(s, RSTART + RLENGTH - 1) } return n }
'
do_final() {
  local run p k w a b n x tag
  run="$1"; need_run "$run"; shift; rc=0
  # OUTSIDE: a file that changed during this run and that this run may not edit.
  awk -F'\t' '$3 ~ /^(edit|people|model)$/ { print $4 }' "$run/units.tsv" | sort -u - "$run/limit.txt" > "$run/may.txt"
  awk -F'\t' '$2 ~ /memory$/ { d = $4; sub(/[^\/]*$/, "", d); print d }' "$run/units.tsv" | sort -u > "$run/homes.txt"
  { cut -f2- "$run/dirty0.tsv"; dirty_paths; cat "$run/base.txt"; } | sort -u | sums | sort > "$run/now.tsv"
  sort -u "$run/dirty0.tsv" "$run/base.tsv" > "$run/then.tsv"
  comm -23 "$run/now.tsv" "$run/then.tsv" | cut -f2- | sort -u | while IFS= read -r p; do
    if [ "$p" = "${SELF}.sync-state" ] || grep -qxF -- "$p" "$run/may.txt" || { [ -s "$run/homes.txt" ] && printf '%s\n' "${p%/*}/" | grep -qxF -f "$run/homes.txt"; }; then continue; fi
    printf 'OUTSIDE\t%s\n' "$p"; done > "$run/outside.txt"
  if [ -s "$run/outside.txt" ]; then cat "$run/outside.txt"; rc=1; fi
  # Lines before and after, instructions and documents apart; a file that is new in a memory folder counts, Git does not show it.
  cut -f3 "$run/list.tsv" | sort -u > "$run/known.txt"
  while IFS= read -r p; do find "${p%/}" -maxdepth 1 -type f -name '*.md'; done < "$run/homes.txt" | sort -u | comm -13 "$run/known.txt" - > "$run/new.txt"
  for w in instructions documents; do
    b=0; a=0; while IFS="$TAB" read -r _ k _ p _; do
      if [ "$w" = documents ]; then [ "$k" = doc ] || continue; else [ "$k" != doc ] || continue; fi
      n=$(size_of "$p" "$run/base/$p"); b=$((b + n)); if [ -f "$p" ]; then n=$(size_of "$p" "$p"); a=$((a + n)); fi
    done < "$run/units.tsv"
    if [ "$w" = instructions ]; then while IFS= read -r p; do n=$(size_of "$p" "$p"); a=$((a + n)); done < "$run/new.txt"; if [ "$a" -gt "$b" ]; then rc=1; fi; fi
    [ "$b" -eq 0 ] || printf 'TOTAL\t%s\t%s -> %s\n' "$w" "$b" "$a"
  done
  cut -f4 "$run/units.tsv" | sort -u | while IFS= read -r p; do if [ -f "$p" ]; then foreign "$run/base/$p" "$(at "$p")" "$p" || die "language scan failed on $p"; fi; done
  # COPY: an old value that still stands anywhere; in a document this run may not touch it is only named.
  printf '%s\n' "$@" | awk 'NF' > "$run/old.txt"
  { awk -F'\t' '$1 != "doc" && $2 != "out" { print "COPY\t" $3 } $1 == "doc" && $2 != "out" { print "COPY-DOC\t" $3 }' "$run/list.tsv"; } | while IFS="$TAB" read -r tag p; do if [ -f "$p" ]; then printf '%s\t%s\n' "$tag" "$p"; fi; done > "$run/surface.tsv"
  awk -F'\t' -v old="$run/old.txt" "$FACTS"'BEGIN { while ((getline l < old) > 0) { v[++n] = l; low[n] = tolower(l) } }
    { f = $2; nr = 0; while ((got = (getline s < f)) > 0) { nr++; l = tolower(s); for (i = 1; i <= n; i++) if (has(l, low[i], 1)) print $1 "\t" v[i] "\t" f ":" nr "\t" s } if (got < 0) exit 3; close(f) }' "$run/surface.tsv" > "$run/copies.txt" || die "old-value search failed"
  cat "$run/copies.txt"; ! grep -q "^COPY$TAB" "$run/copies.txt" || rc=1
  # LOST: a fact of the old text that no instruction file holds now, for a document: that this document no longer holds.
  awk -F'\t' '$1 != "doc" && $2 != "out" { print $3 }' "$run/list.tsv" | cat - "$run/new.txt" > "$run/pool.txt"
  # A copy in `.codex/` or `.agents/` is no home for a fact of the others.
  B="$run/base/" awk -F'\t' -v old="$run/old.txt" -v others="$OTHERS" "$FACTS"'
    BEGIN { while ((getline l < old) > 0) gone = gone "\n" l }
    FILENAME == ARGV[1] { f = $0; np++; other[np] = f ~ others; while ((getline s < f) > 0) pool[np] = pool[np] "\n" s; close(f); next }
    { p = $4; own = ""; while ((getline s < p) > 0) { own = own "\n" s; na += limits(s) } close(p)
      b = ENVIRON["B"] p; nr = nb = 0; split("", seen)
      while ((got = (getline s < b)) > 0) { nr++; if (s ~ /^last_updated:/) continue; nb += limits(s); facts(s)
        for (i = 1; i <= nf; i++) { t = F[i]; if (t in seen) continue; seen[t] = 1; n++; ok = has(own, t) || has(gone, t); for (j = 1; !ok && $2 != "doc" && j <= np; j++) ok = (!other[j] || p ~ others) && has(pool[j], t); if (ok) continue; lost++; print "LOST\t" t "\t" p ":" nr } }
      if (got < 0) { bad = 1; exit } close(b)
      if (na < nb) { lost++; print "LOST\tlimits (not, only, unless ...) " nb " -> " na "\t" p } na = 0 }
    END { if (bad) exit 3; printf "FINAL\tfacts=%d\tlost=%d\n", n, lost; exit lost > 0 }' "$run/pool.txt" "$run/units.tsv" || { x=$?; [ "$x" -eq 1 ] || die "lost-fact scan failed (rc $x)"; rc=1; }
  return "$rc"
}

# `last_updated` of file $1 = $day: always beside `update_every`, else only if this run edited the file. $2 = folder of the run.
set_day() {
  local n ed=0
  if grep -qxF -- "$1" "$2/replaced.txt"; then ed=1; fi
  # First the number of the line that goes, then the text for its place.
  awk -v d="$day" -v ed="$ed" 'NR == 1 && !/^---[[:space:]]*$/ { exit }
    NR > 1 && /^---[[:space:]]*$/ { if (!every && !(ed && at)) exit
      s = at ? old : key; cr = s ~ /\r$/ ? "\r" : ""; new = "last_updated: \"" d "\"" cr
      if (!at) { print every; print new; print key } else { if (sub(/[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/, d, s)) new = s; print at; print new }
      exit }
    /^last_updated:/ && !at { at = NR; old = $0 } /^update_every:/ && !every { every = NR; key = $0 }' "$(at "$1")" > "$2/day" || die "awk cannot read $1"
  if [ ! -s "$2/day" ]; then return 0; fi
  n=$(head -n 1 "$2/day"); { head -n $((n - 1)) "$1"; tail -n +2 "$2/day"; tail -n "+$((n + 1))" "$1"; } > "$2/dated"
  cmp -s "$2/dated" "$1" || cp "$2/dated" "$1" || die "cannot write the date into $1"
}

# Records what this run read whole, except the open files named here; what is due and not done loses its record and comes again.
do_mark() {
  local run f p part head
  run="$1"; need_run "$run"; shift; sf=$(state_file); day=$(date +%F); mkdir -p "$(dirname "$sf")"; part=$(cat "$run/part"); head=$(cat "$run/head")
  cut -f4 "$run/units.tsv" | sort -u > "$run/unit.txt"
  for f in "$@"; do grep -qxF -- "${f#./}" "$run/unit.txt" || die "mark: '$f' was not taken by this run"; done
  for f in "$@"; do printf '%s\n' "${f#./}"; done | sort -u > "$run/open.txt"
  # Read for one term only and never whole: such a file stays unread.
  awk -F'\t' '$5 ~ /^names / { print $4 }' "$run/units.tsv" | sort -u | comm -23 - "$run/same.txt" | sort -u - "$run/open.txt" | comm -23 "$run/unit.txt" - > "$run/done.txt"
  # Before the checksums; a file that was read for a term keeps its date, and one that only gets a date is no replaced text.
  sort -u "$run/base.tsv" > "$run/x"; sort -u "$run/base.txt" | sums | sort | comm -13 - "$run/x" | cut -f2- | sort > "$run/replaced.txt"
  awk -F'\t' '$3 ~ /^(edit|people|model)$/ && $5 !~ /^names / { print $4 }' "$run/units.tsv" | sort -u | comm -12 - "$run/done.txt" | while IFS= read -r p; do if [ -f "$p" ]; then set_day "$p" "$run"; fi; done
  # A run on a part leaves the record of files it did not take: the next plain run compares them with the same commit as before.
  awk -F'\t' -v part="$part" -v R="$run/" "$LOAD"'BEGIN { load(R "done.txt", done); while ((getline l < (R "take.tsv")) > 0) { split(l, c, "\t"); take[c[3]] = 1 } }
    $3 in done { next } !part || ($3 in take) { print $3 > (R "notdone.txt") } !part || ($3 in take) || $4 != "all" || $7 != "" { n++ } END { printf "" > (R "notdone.txt"); print n + 0 }' "$run/due.tsv" > "$run/count"
  cut -f3 "$run/due.docs" > "$run/unread.txt"
  { printf 'commit=%s\nday=%s\n' "${part:-$head}" "$day"
    # A changed source file counts as seen with the bytes of the start or of the run before `seen=`; a run on a part has seen none:
    # `?` matches no bytes, so the next plain run looks at such a file even if its change was thrown away.
    { { undated "$run" < "$run/done.txt"; sums < "$run/done.txt"; } | awk -F'\t' -v day="$day" '{ print "R\t" $1 "\t" day "\t" $2 }'
      # The commit moves on: what this worktree does not have stays unread for the others.
      if [ -f "$sf" ]; then awk -F'\t' -v part="$part" 'FILENAME == ARGV[1] { here[$3]; next } NF == 3 && $2 != "-" && (part != "" || $3 in here) { print "R\t" $0 }' "$run/list.tsv" "$sf"; fi
      if [ -z "$part" ]; then awk -F'\t' '{ print "S\t" $1 "\t-\t" $2 }' "$run/src0.tsv"; else
        comm -23 "$run/src0.tsv" "$run/was.tsv" | awk -F'\t' '{ print "S\t?\t-\t" $2 }'; awk -F'\t' '$2 == "-" { print "S\t" $0 }' "$sf"; fi; } | awk -F'\t' -v nd="$run/notdone.txt" -v ur="$run/unread.txt" "$LOAD"'
      BEGIN { load(nd, no); load(ur, un) }
      !($4 in no) && !($1 == "R" && ($4 in un)) && !seen[$4]++ { print $2 "\t" $3 "\t" $4 }'; } > "$sf.$$" && mv "$sf.$$" "$sf" || die "cannot write $sf"
  printf 'MARKED\t%s in sync\t%s not read yet or open\n' "$(awk 'END { print NR }' "$run/done.txt")" "$(cat "$run/count")"
  # Old text that this run replaced and the commit of its start does not hold stays in the folder of the run, all else goes.
  while IFS= read -r p; do
    case "$p" in /*) ;; *) if in_git && git cat-file --filters "$head:./$p" 2>/dev/null | cmp -s - "$run/base/$p"; then continue; fi ;; esac
    mkdir -p "$run/old/$(dirname "$p")" && cp "$run/base/$p" "$run/old/$p" && printf 'OLD-TEXT\t%s\n' "$run/old/$p" || die "cannot keep the old text of $p"; done < "$run/replaced.txt"
  if [ -d "$run/old" ]; then find "$run" -mindepth 1 -maxdepth 1 ! -name old -exec rm -rf -- {} +; else drop_run "$run"; fi
}

trap 'drop_run "$NEW"' EXIT
enter_root
case "$MODE" in
  list) do_list "${1:-}" ;;
  start) do_start "$@" ;;
  check|final|mark) "do_$MODE" "${@:-}" ;;
  memory-dir) memory_dir ;;
  *) sed -n 3p "$0" | sed 's/^# //'; exit 2 ;;
esac
