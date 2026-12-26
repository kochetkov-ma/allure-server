#!/usr/bin/env node
// brewcode-meta: version=8.4.2 content_version=7.0.0 generated_by=brewtools:agent-deadline-setup

// SPDX-License-Identifier: MIT
// Copyright (c) 2025-2026 Maksim Kochetkov

// agent-deadline PreToolUse: soft wall-clock budget per subagent (agent_id AND agent_type), warn 80%, finalize-only past 100%.
// State <os.tmpdir()>/brewtools-agent-deadline/<session_id>/<agent_id>.json; sampled only at tool calls; fail-open `{}`.
import {
  existsSync,
  readFileSync,
  writeFileSync,
  renameSync,
  mkdirSync,
  readdirSync,
  lstatSync,
  chmodSync,
  rmSync,
} from 'node:fs';
import path from 'node:path';
import os from 'node:os';

const STATE_ROOT = path.join(os.tmpdir(), 'brewtools-agent-deadline');
const STALE_MS = 24 * 60 * 60 * 1000; // prune session dirs older than ~1 day
const WARN_RATIO = 0.8;
const DEFAULT_MINUTES = 20;
// Past this multiple of the budget the allow-list shrinks to bare persistence:
// a looping agent must not be able to burn unbounded time inside finalize tools.
const DEFAULT_HARD_STOP_RATIO = 2;
// Re-notice at most once per this budget fraction: a one-shot warning is lost when another
// hook or permission rule denies its carrying call.
const RENOTICE_RATIO = 0.1;
// Stop mark younger than this = same piece of work (clock keeps running); older = a later
// resume (fresh window). Stop -> next call measured 2.2-2.9 s live, with margin for a long turn.
const RESUME_GRACE_MS = 5 * 60 * 1000;
const PRUNE_MAX = 64; // entries examined per prune pass: bounded work per hook call
const MAX_CONFIG_CLIMB = 16;
const UID = typeof process.getuid === 'function' ? process.getuid() : null;

// Over-budget allow-list: re-read notes, persist the artifact, close/hand over tasks, report
// (SubagentHandback = the auto-mode report, StructuredOutput = the result of an agent with a schema). New work stays denied.
const FINALIZE_TOOLS = new Set([
  'Read',
  'Write',
  'Edit',
  'NotebookEdit',
  'TodoWrite',
  'TaskUpdate',
  'TaskCreate',
  'SubagentHandback',
  'StructuredOutput',
]);
// Advertised core set: TaskCreate and StructuredOutput are allowed but deliberately unlisted.
const FINALIZE_LIST = 'Read, Write, Edit, NotebookEdit, TodoWrite, TaskUpdate, SubagentHandback';

// Second threshold: only raw persistence and the two report calls survive.
const HARD_STOP_TOOLS = new Set(['Write', 'Edit', 'SubagentHandback', 'StructuredOutput']);
const HARD_STOP_LIST = 'Write, Edit, SubagentHandback';

// Agent types with no Write/Edit; override with config `readOnlyAgentTypes`.
const DEFAULT_READ_ONLY_TYPES = ['Explore', 'Plan'];

let brokenConfig = false; // a config file exists but holds no JSON object
let stateRootOk; // per-process cache of the tmp-root safety check

function output(obj) {
  process.stdout.write(JSON.stringify(obj));
}

function readStdinSync() {
  try {
    const raw = readFileSync(0, 'utf8');
    if (!raw.trim()) return {};
    return JSON.parse(raw) || {};
  } catch {
    return {};
  }
}

function readJson(file) {
  try {
    return JSON.parse(readFileSync(file, 'utf8'));
  } catch {
    return null;
  }
}

// Nearest project config, walked up from cwd (a subdir hid the root config), then from the project dir
// (cwd may lie outside it). A profile's .claude never counts. Absent or invalid = feature off.
function loadConfig(cwd) {
  const home = process.env.HOME || process.env.USERPROFILE;
  const profiles = [process.env.CLAUDE_CONFIG_DIR, home && path.join(home, '.claude')].filter(Boolean).map((p) => path.resolve(p));
  for (const start of [cwd, process.env.CLAUDE_PROJECT_DIR].filter(Boolean)) {
    let dir = path.resolve(start);
    for (let i = 0; i < MAX_CONFIG_CLIMB && !profiles.includes(path.join(dir, '.claude')); i++) {
      const file = path.join(dir, '.claude', 'agent-deadline.json');
      const cfg = readJson(file);
      // An array is a JSON object to typeof, but can never carry `enabled`: skip it like broken JSON.
      if (cfg && typeof cfg === 'object' && !Array.isArray(cfg)) return cfg;
      brokenConfig ||= existsSync(file);
      dir = path.dirname(dir);
    }
  }
  return null;
}

function budgetMinutes(cfg, agentType) {
  const overrides = cfg.byAgentType;
  if (overrides && typeof overrides === 'object' && agentType) {
    const v = overrides[agentType];
    if (Number.isFinite(v) && v > 0) return v;
  }
  const d = cfg.defaultMinutes;
  if (Number.isFinite(d) && d > 0) return d;
  return DEFAULT_MINUTES;
}

function hardStopRatio(cfg) {
  const v = cfg.hardStopRatio;
  return Number.isFinite(v) && v > 1 ? v : DEFAULT_HARD_STOP_RATIO;
}

// The payload carries no tool inventory, so "cannot write" comes from a config list.
function isReadOnly(cfg, agentType) {
  const list = Array.isArray(cfg.readOnlyAgentTypes) ? cfg.readOnlyAgentTypes : DEFAULT_READ_ONLY_TYPES;
  return list.includes(agentType);
}

// Test seam: AGENT_DEADLINE_NOW (epoch ms) pins the clock so suites assert exact values.
function clockNow() {
  const v = Number(process.env.AGENT_DEADLINE_NOW);
  return Number.isFinite(v) && v > 0 ? v : Date.now();
}

/** Keep ids usable as path segments; reject anything that could escape. */
function safeSegment(s) {
  const raw = typeof s === 'number' && Number.isFinite(s) ? String(s) : s;
  if (typeof raw !== 'string') return null;
  const clean = raw.replace(/[^A-Za-z0-9._-]/g, '_').slice(0, 128);
  return clean && clean !== '.' && clean !== '..' ? clean : null;
}

// Shared tmp: accept the root only as a real dir we own, no group/world write (a planted symlink
// would turn prune into rm -rf). Memoized per process.
function ensureStateRoot() {
  if (stateRootOk !== undefined) return stateRootOk;
  stateRootOk = false;
  try {
    mkdirSync(STATE_ROOT, { recursive: true, mode: 0o700 });
  } catch {
    // may already exist; validated below either way
  }
  try {
    let st = lstatSync(STATE_ROOT);
    if (!st.isDirectory() || (UID !== null && st.uid !== UID)) return stateRootOk;
    if ((st.mode & 0o077) !== 0) {
      chmodSync(STATE_ROOT, 0o700); // heal roots left 0755 by older versions
      st = lstatSync(STATE_ROOT);
    }
    stateRootOk = (st.mode & 0o077) === 0;
  } catch {
    stateRootOk = false;
  }
  return stateRootOk;
}

/** Best-effort, only called when a brand-new agent state file is created. */
function pruneStale(now) {
  const cutoff = now - STALE_MS;
  let names;
  try {
    names = readdirSync(STATE_ROOT);
  } catch {
    return;
  }
  for (const name of names.slice(0, PRUNE_MAX)) {
    const p = path.join(STATE_ROOT, name);
    try {
      const st = lstatSync(p); // lstat, never stat: a symlink must not be followed
      if (!st.isDirectory()) {
        if (st.mtimeMs < cutoff) rmSync(p, { force: true }); // unlink the link itself
        continue;
      }
      if (UID !== null && st.uid !== UID) continue;
      if (st.mtimeMs < cutoff) rmSync(p, { recursive: true, force: true });
    } catch {
      // ignore individual entries
    }
  }
}

const STATE_MISSING = Symbol('missing');
const STATE_UNREADABLE = Symbol('unreadable');

/** Distinguishes "no file yet" (start the clock) from "unreadable" (skip). */
function readState(file) {
  let raw;
  try {
    raw = readFileSync(file, 'utf8');
  } catch (e) {
    return e && e.code === 'ENOENT' ? STATE_MISSING : STATE_UNREADABLE;
  }
  try {
    const parsed = JSON.parse(raw);
    return parsed && typeof parsed === 'object' ? parsed : STATE_UNREADABLE;
  } catch {
    return STATE_UNREADABLE;
  }
}

/** Atomic: temp file + rename, so a parallel hook never reads a half-written file. */
function saveState(file, obj) {
  const temp = `${file}.${process.pid}.tmp`;
  try {
    writeFileSync(temp, JSON.stringify(obj), { mode: 0o600 });
    renameSync(temp, file);
    return true;
  } catch {
    try {
      rmSync(temp, { force: true });
    } catch {
      // ignore
    }
    return false;
  }
}

/** Age of the last notice; mtime of the state file is bumped by every save. */
function lastNoticeAgeMs(file, now) {
  try {
    return now - lstatSync(file).mtimeMs;
  } catch {
    return 0; // unknown -> do not re-notice
  }
}

const REPORT = 'Final report: done, not done, files left half-changed (or "none"), next steps.';

function warnText(elapsed, budget, readOnly) {
  return `Time budget notice (agent-deadline hook): ${elapsed} of ${budget} min used. Start no new work. ` +
    (readOnly ? '' : 'Finish the edit already open or undo it, so that every file is left working, and open no other. ' +
      'Run your last check now: Bash is blocked once the budget is spent. Save results to a file if the task expects one. ') +
    `Then return. ${REPORT} After the budget only these tools stay available: ${FINALIZE_LIST}.`;
}

function spentText({ tool, hard, elapsed, budget, readOnly }) {
  return `Time budget ${hard ? 'far exceeded' : 'spent'} (${elapsed} of ${budget} min; agent-deadline hook)` +
    (tool ? `, so "${tool}" is blocked and a retry will be blocked too` : '') +
    `. Still available: ${hard ? HARD_STOP_LIST : FINALIZE_LIST}. ` +
    (readOnly ? '' : 'Use Write or Edit only to finish or undo the edit already open, or to save results the task expects in a file. ') +
    `Return now. ${REPORT}`;
}

const NO_CONFIG = 'agent-deadline: the hook is registered in this project but .claude/agent-deadline.json is ' +
  'missing (not committed?), so subagents have no time limit. Run "/brewtools:agent-deadline-setup install ' +
  '<minutes>" to restore it, or "uninstall" to remove the hook.';
const BROKEN_CONFIG = 'agent-deadline: .claude/agent-deadline.json is not a JSON object, so subagents have no time ' +
  'limit. Fix it, or delete it and run "/brewtools:agent-deadline-setup install <minutes>".';

// Claude Code shows a systemMessage of a main-session call only, so the call that starts a subagent reports.
const SPAWN_TOOLS = ['Agent', 'Workflow'];

// Registered hook without a config: tell the user once per session. Both hooks prune the marker by age.
function noteMissing(sessionId) {
  if (!ensureStateRoot()) return {};
  try {
    mkdirSync(path.join(STATE_ROOT, sessionId), { recursive: true, mode: 0o700 });
    writeFileSync(path.join(STATE_ROOT, sessionId, 'no-config'), '', { flag: 'wx', mode: 0o600 });
    return { systemMessage: brokenConfig ? BROKEN_CONFIG : NO_CONFIG };
  } catch {
    return {}; // already told, or no place to remember it
  }
}

function main() {
  const input = readStdinSync();

  // Subagent only when BOTH ids are present: a build that starts stamping
  // agent_id on the main session must never make this guard block the user.
  const agentId = safeSegment(input.agent_id);
  const agentType = typeof input.agent_type === 'string' ? input.agent_type.trim() : '';
  const main = !agentId || !agentType; // main session, or unusable id -> never interfere
  if (main && !SPAWN_TOOLS.includes(input.tool_name)) {
    output({});
    return;
  }

  const sessionId = safeSegment(input.session_id) || 'nosession';
  const cfg = loadConfig(input.cwd);
  if (!cfg) {
    output(main ? noteMissing(sessionId) : {}); // a subagent's call must not use up the one notice
    return;
  }
  if (main || cfg.enabled !== true) {
    output({});
    return;
  }

  const budget = budgetMinutes(cfg, agentType);
  const budgetMs = budget * 60000;
  const readOnly = isReadOnly(cfg, agentType);
  const dir = path.join(STATE_ROOT, sessionId);
  const stateFile = path.join(dir, `${agentId}.json`);

  const loaded = readState(stateFile);
  const now = clockNow();

  // Unreadable but present: skip this call. Treating it as "first call" would
  // rewrite start=now and hand the agent a fresh full budget.
  if (loaded === STATE_UNREADABLE) {
    output({});
    return;
  }

  let state = loaded;
  // SubagentStop left a stop mark. Older than the grace = a later resume -> fresh window.
  const stoppedAt = loaded !== STATE_MISSING && Number.isFinite(state.stopped) ? state.stopped : null;
  const resumedLate = stoppedAt !== null && now - stoppedAt >= RESUME_GRACE_MS;
  if (loaded === STATE_MISSING || !Number.isFinite(state.start) || resumedLate) {
    // First observed tool call of this agent (or of a late resume) = start of its clock.
    if (ensureStateRoot()) {
      try {
        mkdirSync(dir, { recursive: true, mode: 0o700 });
        const fresh = { start: now, warned: false, expired: false };
        if (saveState(stateFile, fresh)) pruneStale(now);
      } catch {
        // cannot persist -> silently disable for this agent
      }
    }
    output({});
    return;
  }

  const save = (patch) => {
    state = { ...state, ...patch };
    saveState(stateFile, state);
  };

  // Stopped moments ago and working again (blocked by another hook, harness nudge):
  // same piece of work, so the original clock keeps running; only the mark goes.
  if (stoppedAt !== null) {
    state = Object.fromEntries(Object.entries(state).filter(([key]) => key !== 'stopped'));
    saveState(stateFile, state);
  }

  // A start in the future (clock jump, restored snapshot, hand-edited state) made
  // every ratio negative and disabled the deadline permanently; re-anchor it.
  if (state.start > now) save({ start: now });

  const elapsedMs = now - state.start;
  const rawMin = Math.max(0, elapsedMs / 60000);
  // one decimal below 10 min so sub-minute budgets do not all report "0"
  const elapsedMin = rawMin >= 10 ? Math.round(rawMin) : Math.round(rawMin * 10) / 10;
  const ratio = elapsedMs / budgetMs;
  const renoticeMs = budgetMs * RENOTICE_RATIO;
  const toolName = typeof input.tool_name === 'string' ? input.tool_name : '';

  if (ratio >= 1) {
    const hard = ratio >= hardStopRatio(cfg);
    // Each threshold is announced on its own: the hard stop shortens the list the 100% notice gave.
    const first = !state.expired || (hard && !state.hard);
    const crossed = { expired: true, warned: true, ...(hard && { hard: true }) };
    if ((hard ? HARD_STOP_TOOLS : FINALIZE_TOOLS).has(toolName)) {
      if (first || lastNoticeAgeMs(stateFile, now) >= renoticeMs) {
        save(crossed);
        output({
          hookSpecificOutput: {
            hookEventName: 'PreToolUse',
            additionalContext: spentText({ hard, elapsed: elapsedMin, budget, readOnly }),
          },
        });
        return;
      }
      output({}); // finalization tools always pass, quietly between notices
      return;
    }
    if (first) save(crossed);
    output({
      hookSpecificOutput: {
        hookEventName: 'PreToolUse',
        permissionDecision: 'deny',
        permissionDecisionReason: spentText({ tool: toolName || 'this tool', hard, elapsed: elapsedMin, budget, readOnly }),
      },
    });
    return;
  }

  if (ratio >= WARN_RATIO && (!state.warned || lastNoticeAgeMs(stateFile, now) >= renoticeMs)) {
    save({ warned: true });
    output({
      hookSpecificOutput: {
        hookEventName: 'PreToolUse',
        additionalContext: warnText(elapsedMin, budget, readOnly),
      },
    });
    return;
  }

  output({});
}

try {
  main();
} catch {
  output({});
}
