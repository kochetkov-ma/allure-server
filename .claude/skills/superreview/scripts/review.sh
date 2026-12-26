#!/usr/bin/env bash
# brewcode-meta: version=8.4.2 content_version=8.1.1 generated_by=brewcode:superreview-setup last_updated=2026-12-26
# Shell side of /superreview: review.sh scope [TOKEN|--all] | roster | baseline DIR | gates DIR | report DIR | append DIR
set -uo pipefail

PATHSPEC=('src/**' '*.gradle' 'gradle.properties' 'gradle/**' 'migration.sql' 'tailwind.config.js' '*Dockerfile' '.dockerignore' 'docker-compose*.yml' 'Dockerrun.aws.json' '.helm/**' '.github/**' 'config/**' ':(exclude)src/main/resources/static/js/*.min.js' ':(exclude)src/main/resources/plugins/**' ':(exclude).claude/reports/*_superreview/*')
BOARD=('.claude/features')
ID_RE='(T|BUG|M)-[A-Z0-9]+(-[A-Z0-9]+)*'
# Never reviewed, whatever a pattern says: run data of Claude Code, keys of the owner, the task board, this review unless it is the target.
SKIP=() self='skills/superreview/**'
case ${2:-} in *.claude/skills/superreview | *.claude/skills/superreview/*) self=skills/superreview/.baseline ;; esac
for p in 'reports/**' 'worktrees/**' 'scheduled*' 'scheduled/**' reminders.json 'agent-memory*/**' 'features/**' brewpage-history.md "$self"; do
  SKIP+=(":(exclude,glob)**/.claude/$p")
done
for b in ${BOARD[@]+"${BOARD[@]}"}; do
  case $b in none | . | /* | *..*) ;; *) SKIP+=(":(exclude)$b") ;; esac # git dies on a path outside the project
done
for p in "${PATHSPEC[@]}"; do # what the project excludes is no text either
  case ${p%%)*} in ':!'* | ':^'* | ':('*exclude*) SKIP+=("$p") ;; esac
done
PATHSPEC+=("${SKIP[@]}")
# Texts that a model or a person reads are always in the review; a whole project gives only the INSTRUCTION files of them.
TEXTS=(':(glob)**/*.md' ':(glob)**/*.mdx' ':(glob)**/.claude/**' .mcp.json "${SKIP[@]}"
  ':(exclude,glob,icase)**/CHANGELOG*' ':(exclude,glob,icase)**/RELEASE-NOTES*' ':(exclude,glob,icase)**/LICENSE*')
INSTRUCTION='(^|/)(CLAUDE|CLAUDE\.local|AGENTS|REVIEW)\.md$|(^|/)\.claude/|^\.mcp\.json$'

die() { printf 'ERROR %s\n' "$*" >&2; exit 1; }
g() { git -c core.quotePath=false "$@"; }
has() { git rev-parse -q --verify "$1^{commit}" >/dev/null; }

SKILL=$(cd "$(dirname "$0")/.." && pwd -P) || exit 1
TOP=$(git rev-parse --show-toplevel) || exit 1
# The installed project, or in a worktree and behind a linked skill folder the tree we stand in.
ROOT=${SKILL%/.claude/skills/superreview}
case $ROOT/ in "$TOP"/*) ;; *) ROOT=$TOP ;; esac
cd "$ROOT" || exit 1

bytewise() { LC_ALL=C sort -u; }
fresh() { g ls-files --others --exclude-standard -- "$@"; }
# Files of the scope that the pathspecs take. SEE = `tree` (all files), HEAD (working tree against it) or a range; UNDER = a folder.
pick() {
  case $SEE in
    tree) g ls-files -- "$@"; fresh "$@" ;;
    HEAD) g diff --relative --name-only HEAD -- "$@"; fresh "$@" ;;
    *) g diff --relative --name-only "$SEE" -- "$@" ;;
  esac | P="$UNDER" awk 'substr($0, 1, length(ENVIRON["P"])) == ENVIRON["P"]' | bytewise
}
# FILES = what is reviewed; OUT collects what the scope holds and no pattern takes.
take() {
  only=''; [ "$MODE" != FULL_PROJECT ] || only=$INSTRUCTION
  FILES=$({ pick "${PATHSPEC[@]}"; pick "${TEXTS[@]}" | grep -E "$only"; } | bytewise)
  OUT=$({ printf '%s\n' "$OUT"; pick . "${SKIP[@]}"; } | bytewise | LC_ALL=C comm -23 - <(printf '%s\n' "$FILES"))
}

# First parent, so a merge commit shows what it brought in; a root commit is compared with the empty tree.
commit_range() { if has "$1^"; then RANGE="$1^..$1"; else RANGE="$(git hash-object -t tree /dev/null)..$1"; fi; }

base_ref() {
  main=$(git symbolic-ref -q --short refs/remotes/origin/HEAD) || main=origin/main
  for b in "$main" "${main#origin/}" origin/master master; do
    if has "$b"; then printf '%s\n' "$b"; return 0; fi
  done
  return 1
}

# rc 1 = the token names nothing in this repository.
explicit() {
  p=${1#"$ROOT"/}; p=${p#./}; p=${p%/}; ref=''
  if [ -d "$p" ]; then
    [ "$p" = . ] || UNDER="$p/"
    take
  elif [ -f "$p" ]; then
    FILES=$(pick ":(literal)$p" "${SKIP[@]}" 2>/dev/null)
  else
    for r in "refs/heads/$1" "refs/remotes/$1" "refs/remotes/origin/$1"; do
      if git show-ref -q --verify "$r"; then ref=${r#refs/*/}; break; fi
    done
    if [ -n "$ref" ]; then
      base=$(base_ref) || die "no base branch (origin/HEAD, main, master) to compare $1 with"
      # A branch cut from `develop` and not merged there yet is compared with it.
      case $ref in *develop) ;; *) for d in origin/develop develop; do
        ! has "$d" || git merge-base --is-ancestor "$ref" "$d" || ! git merge-base --is-ancestor "$(git merge-base "$base" "$ref")" "$d" 2>/dev/null || base=$d
      done ;; esac
      REF=${ref#origin/} RANGE="$base...$ref"
    elif has "$1"; then
      commit_range "$1"
      # A commit that is already in the base branch does not belong to the branch checked out now.
      if base=$(base_ref) && git merge-base --is-ancestor "$1" "$base"; then REF=none; fi
    else return 1; fi
    SEE=$RANGE; take
  fi
  MODE=EXPLICIT
  [ -n "$FILES$OUT" ] || echo "WARN $1 holds nothing to review: ignored by git, outside the project, a submodule, a link, task board, run data or this review itself"
}

preflight() {
  for f in agent-prompt scope validator report-template; do
    [ -s "$SKILL/references/$f.md" ] || echo "WARN missing references/$f.md: the step that reads it degrades"
  done
  grep -qs '^name:[[:space:]]*"\{0,1\}intent-guard"\{0,1\}[[:space:]]*$' "$SKILL/../../agents/intent-guard.md" ||
    echo "WARN no usable .claude/agents/intent-guard.md: intent pass not run, repair with /brewcode:superreview-setup"
  sed -n '/^## Project rules/,/^## /p' "$SKILL/SKILL.md" | awk -F'|' '/^\|/ { print $2 }' |
    grep -oE '`[^`*,;]+\.md`|[^] `,;|(){}<>[]+\.md' | tr -d '`' | grep -vF '*' | sort -u | while IFS= read -r f; do
      [ -e "$f" ] || echo "WARN missing rule file $f"
    done
}

cmd_scope() {
  MODE='' RANGE=none FILES='' OUT='' SEE=tree UNDER=''
  BRANCH=$(git symbolic-ref -q --short HEAD) || BRANCH=HEAD
  REF=$BRANCH
  case ${1:-} in
    '') ;;
    --all) MODE=FULL_PROJECT; take ;;
    *) explicit "$1" || echo "WARN '$1' is no folder, file, branch or commit: read it as focus" ;;
  esac
  if [ -z "$MODE" ]; then
    MODE=UNCOMMITTED
    ! has HEAD || SEE=HEAD
    take
    # An untracked file that nobody reviews may lie there for good; a changed tracked one is the work to look at.
    if [ -z "$FILES" ] && has HEAD && [ -z "$(g diff --relative --name-only HEAD -- . "${SKIP[@]}")" ]; then
      MODE=LAST_COMMITS
      if has HEAD~2; then RANGE=HEAD~2..HEAD; else commit_range HEAD; fi
      SEE=$RANGE; take
    fi
  fi
  COUNT=$(printf '%s\n' "$FILES" | grep -c .)
  mkdir -p "$ROOT/.claude/reports"
  DIR="$ROOT/.claude/reports/$(date +%Y%m%d-%H%M%S)_superreview"
  mkdir "$DIR" 2>/dev/null || { DIR="${DIR%_superreview}-$$_superreview"; mkdir "$DIR" || die "cannot create $DIR"; }
  preflight
  printf '%s\n' "$OUT" | awk '$0 != "" { if (++n <= 5) names = names (n > 1 ? ", " : "") $0 }
    END { if (n) print "WARN " n " files are no part of the review, no pattern takes them: " names (n > 5 ? ", ..." : "") }'
  printf '%s\n' "$FILES" > "$DIR/files.txt"
  pick "${TEXTS[@]}" | LC_ALL=C comm -12 - "$DIR/files.txt" > "$DIR/texts.txt"
  printf 'MODE %s\nBRANCH %s\nREF %s\nRANGE %s\nCOUNT %s\nTEXTS %s\nREPORT_DIR %s\n' \
    "$MODE" "$BRANCH" "$REF" "$RANGE" "$COUNT" "$(grep -c . "$DIR/texts.txt")" "$DIR" | tee "$DIR/scope.txt"
  head -n 50 "$DIR/files.txt"
  [ "$COUNT" -le 50 ] || echo "... $((COUNT - 50)) more in $DIR/files.txt"
}

# One line per project agent: path :: name :: description.
cmd_roster() {
  find -L .claude/agents -name '*.md' ! -name intent-guard.md 2>/dev/null | sort | while IFS= read -r f; do
    F=$f awk '
      /^---/ { if (++fence == 2) exit; next }
      fence != 1 { next }
      /^name:/ { name = $0; sub(/^name:[ \t]*/, "", name) }
      /^description:/ { desc = $0; sub(/^description:[ \t]*[|>]?[-+]?[ \t]*/, "", desc); more = (desc == ""); next }
      more && /^[ \t]/ { line = $0; sub(/^[ \t]+/, "", line); desc = desc line " "; next }
      { more = 0 }
      END { if (name != "") printf "%s :: %s :: %s\n", ENVIRON["F"], name, substr(desc, 1, 300) }' "$f"
  done
}

GATES=0
# gate <name> <folder> <needs> <command...>; needs = a path in the folder, a program, or "-". The exit code alone decides.
gate() {
  n=$1 d=$2 need=$3 miss=''; shift 3; GATES=$((GATES + 1))
  if [ ! -d "$d" ]; then miss=$d
  elif ! (cd "$d" && { [ "$need" = - ] || [ -e "$need" ] || command -v "$need" >/dev/null 2>&1; }); then miss=$need
  elif ! (cd "$d" && command -v "$1" >/dev/null 2>&1); then miss=$1; fi
  if [ -n "$miss" ]; then echo "GATE $n not run ($miss missing)"; return 0; fi
  log="$DIR/gate-$GATES-$(printf '%s' "$n" | tr -c 'A-Za-z0-9._-' _).log"
  (cd "$d" && "$@") > "$log" 2>&1 < /dev/null; rc=$?
  if [ "$rc" -eq 0 ]; then echo "GATE $n OK"; return 0; fi
  echo "GATE $n FAIL (exit $rc) $log: $*"; tail -n 30 "$log" | sed 's/^/    /'
}
cmd_gates() {
gate build . gradlew ./gradlew build
  [ "$GATES" -gt 0 ] || echo "GATE none not run (no gate configured)"
  echo "GATES done"
}

field() { sed -n "s/^$1 //p" "$DIR/scope.txt"; }
# In .claude/features, tasks/<ID>/ and archive/<ID>/ hold one task, <ID>.md; what lies beside it, templates, methods and rules are no tasks.
tasks() {
  find -L ${BOARD[@]+"${BOARD[@]}"} -type f -name '*.md' 2>/dev/null | awk '
    { path = "/" $0; at = index(path, "/.claude/features/") }
    at { n = split(substr(path, at + 18), part, "/")
      if (part[1] ~ /^(templates|commons|(TRACKER|PROGRESS|METHODOLOGY)[.]md)$/) next
      if (n > 2 && part[1] ~ /^(tasks|archive)$/ && (n > 3 || part[3] != part[2] ".md")) next }
    { print }'
}
# Issue numbers a task file records: in an "Issue:" or "Links:" line, in its frontmatter without `note:`, or as links to issues of this
# repository ($OWN) under "## References". awk stands last: under pipefail a grep without a match would fail the whole function.
links_of() {
  { grep -iE '^[^A-Za-z]*(issue|ticket|link)s?[^A-Za-z0-9]*[:|]' "$1"
    OWN=$OWN awk '
      NR == 1 && /^---/ { head = 1; next }
      head { if (/^---/) head = 0; else if (!/^note:/) print; next }
      /^##?[ \t]/ { refs = /^## References[ \t\r]*$/ }
      refs && /\/issues\/[0-9]/ && index(tolower($0), tolower("/" ENVIRON["OWN"] "/"))' "$1"
  } | grep -oiE '(#|/issues/|issues?"?[:|][] ["*]*)[0-9]+' | grep -oE '[0-9]+$' | sort -u
}
# JSON of an issue or PR, else rc 1 and one line with the reason.
gh_json() {
  command -v gh >/dev/null 2>&1 || { echo "gh is not installed"; return 1; }
  GH_PROMPT_DISABLED=1 gh "$1" view "$2" --json "$3" 2>"$DIR/gh.err" && return 0
  head -n 1 "$DIR/gh.err"; return 1
}
section() { printf '\n--- %s ---\n' "$1"; cat; }

cmd_baseline() {
  MODE=$(field MODE) REF=$(field REF) RANGE=$(field RANGE) state=UNKNOWN why='no task and no issue found' cited='' N=''
  if [ "$MODE" = FULL_PROJECT ]; then echo "BASELINE INFORMATIONAL (whole project: no single task)"; return 0; fi
  # git log A...B would also list the commits of the base branch.
  log() { [ "$RANGE" = none ] || git log --format="$1" "${RANGE/.../..}" --; }
  board=$(tasks); body="$DIR/baseline.tmp"; : > "$body"
  # Repository name, the same in a fork; without a remote it is empty and the "//" of every URL matches.
  OWN=$(git remote get-url origin 2>/dev/null); OWN=${OWN##*/} OWN=${OWN%.git}
  N=$(printf '%s\n' "$REF" | sed -nE 's|^[a-z]+/([0-9]+)(-.*)?$|\1|p')

  if [ "$ID_RE" != none ]; then
    cited=$({ log %s; printf '%s\n' "$REF"; } | grep -oE -e "$ID_RE" | awk '!seen[$0]++' | while IFS= read -r id; do
      printf '%s\n' "$board" | grep -iE "/$id([^A-Za-z0-9].*)?\.md\$"
    done | awk '!seen[$0]++')
  fi
  how='id in a commit subject or the branch name'
  if [ -z "$cited" ] && [ -n "$N" ] && [ -n "$board" ]; then
    how="records issue $N"
    hits=$(printf '%s\n' "$board" | tr '\n' '\0' | xargs -0 grep -lE "(#|/issues/|issues?\"?:.*[^0-9])$N([^0-9]|\$)" 2>/dev/null)
    cited=$(printf '%s\n' "$hits" | while IFS= read -r f; do
      [ -n "$f" ] && links_of "$f" | grep -qx "$N" && printf '%s\n' "$f"
    done)
    [ -n "$cited" ] || printf '%s\n' "$hits" | grep . | head -n 5 | sed 's/^/MENTION /; s/$/ (context only)/'
  fi
  slug=$(printf '%s\n' "$REF" | sed -E 's|^[^/]*/||; s|^[0-9]+-||')
  # The base branch names no task; only the file name counts, a folder may be called like a branch.
  base=$(base_ref); case $REF in master | "${base#origin/}") slug='' ;; esac
  # Neither does one word without a prefix, such as `develop` or `staging`; below only whole words count.
  case $REF in *[/_-]*) ;; *) slug='' ;; esac
  if [ -z "$cited" ] && [ "${#slug}" -gt 5 ]; then
    how='its name holds the branch name'
    cited=$(printf '%s\n' "$board" | S="$slug" awk -F/ '
      { n = "-" tolower($NF); s = "-" tolower(ENVIRON["S"]) "-"; gsub(/[-_. ]+/, "-", n); gsub(/[-_. ]+/, "-", s) } index(n, s)')
  fi

  issues=$N
  if [ -n "$cited" ]; then
    state=KNOWN why=task
    links=$(printf '%s\n' "$cited" | while IFS= read -r f; do links_of "$f"; done)
    if [ -n "$N" ] && [ -n "$links" ] && ! printf '%s\n' "$links" | grep -qx "$N"; then
      state=UNKNOWN why="issue $N from branch not in task links"
    fi
    issues=$(printf '%s\n' "$N" "$links" | grep . | awk '!seen[$0]++')
    while IFS= read -r f; do
      echo "TASK $f ($how)"; section "TASK $f" < "$f" >> "$body"
      # Our board keeps the decisions and notes of a task in files beside it.
      case /$f in */.claude/features/tasks/* | */.claude/features/archive/*)
        for n in "${f%/*}"/spec*.md "${f%/*}/design.md" "${f%/*}/notes.md"; do [ ! -f "$n" ] || section "BESIDE TASK $n" < "$n" >> "$body"; done ;;
      esac
    done <<< "$cited"
  else echo "TASK none"; fi

  pr=''
  if [ "$REF" = none ] || [ "$REF" = HEAD ]; then echo "PR none"
  elif pr=$(gh_json pr "$REF" number,title,state,url,body,author,comments); then
    echo "PR read"; printf '%s\n' "$pr" | section "PR (the work under review, sanctions nothing)" >> "$body"
    issues=$(printf '%s\n' "$issues" "$(printf '%s' "$pr" | grep -oiE '(clos|fix|resolv|ref)[a-z]* #[0-9]+' | grep -oE '[0-9]+$')" | grep . | awk '!seen[$0]++')
  else case $pr in *"no pull requests found"*) echo "PR none" ;; *) echo "PR not reached ($pr)" ;; esac; fi

  [ -n "$issues" ] || echo "ISSUE none"
  while IFS= read -r i; do
    [ -n "$i" ] || continue
    if json=$(gh_json issue "$i" number,title,state,url,body,assignees,labels,comments); then
      echo "ISSUE $i read"; printf '%s\n' "$json" | section "ISSUE $i" >> "$body"
      if [ "$i" = "$N" ] && [ -z "$cited" ]; then state=KNOWN why="issue $N from the branch"; fi
    else echo "ISSUE $i not reached ($json)"; fi
  done <<< "$(printf '%s\n' "$issues" | head -n 5)"

  if [ "$RANGE" = none ]; then echo "COMMITS not read (no commit range)"
  else log '%h %an: %s%n%b' | head -n 200 | section "COMMITS $RANGE" >> "$body"; fi

  # Ownership: other recent authors, and other open tasks with an owner that name the file.
  me=$(git config user.name) mail=$(git config user.email)
  open=$(printf '%s\n' "$board" | grep -vE '/(closed|done|archive)/' | grep -vxF -e "${cited:-none}")
  head -n 100 "$DIR/files.txt" | while IFS= read -r f; do
    [ -n "$f" ] || continue
    who=$(g log -5 --format='%aN%x09%aE' -- "$f" | ME="$me" MAIL="$mail" awk -F '\t' \
      '$1 != ENVIRON["ME"] && $2 != ENVIRON["MAIL"] && !seen[$1]++ { printf "%s%s", (n++ ? ", " : ""), $1 }')
    [ -z "$who" ] || echo "OWNER $f: recent author $who"
    [ -n "$open" ] || continue
    printf '%s\n' "$open" | tr '\n' '\0' | xargs -0 grep -lF -e "$f" 2>/dev/null | while IFS= read -r t; do
      case $(sed -n "s/^status:[[:space:]]*[\"']*//p" "$t" | head -n 1) in closed*) continue ;; esac
      owner=$(sed -n 's/^owner:[[:space:]]*//p' "$t" | head -n 1)
      [ -z "$owner" ] || echo "OWNER $f: task $t, owner $owner"
    done
  done
  [ "$(field COUNT)" -le 100 ] || echo "OWNER checked for the first 100 files only"
  echo "BASELINE $state ($why)"
  cat "$body"; rm -f "$body" "$DIR/gh.err"
}

cmd=${1:-}
case $cmd in
  scope) cmd_scope "${2:-}"; exit ;;
  roster) cmd_roster; exit ;;
  gates | baseline | report | append) ;;
  *) die "usage: review.sh scope [TOKEN|--all] | roster | baseline DIR | gates DIR | report DIR | append DIR" ;;
esac
DIR=${2:-}
[ -n "$DIR" ] && [ -s "$DIR/scope.txt" ] || die "$cmd needs the REPORT_DIR that scope printed, got '$DIR'"
case $cmd in
  gates) cmd_gates | tee "$DIR/gates.txt" ;;
  baseline) cmd_baseline > "$DIR/baseline.txt"; sed '/^--- /,$d' "$DIR/baseline.txt"; echo "SAVED $DIR/baseline.txt" ;;
  report)
    cat > "$DIR/REPORT.md"
    [ -s "$DIR/REPORT.md" ] || die "empty report on stdin"
    echo "REPORT $DIR/REPORT.md" ;;
  append)
    [ -s "$DIR/REPORT.md" ] || die "no report to append to, store its first part with 'report'"
    cat >> "$DIR/REPORT.md"
    echo "REPORT $DIR/REPORT.md" ;;
esac
