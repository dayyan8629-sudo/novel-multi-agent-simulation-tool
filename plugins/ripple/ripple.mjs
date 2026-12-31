#!/usr/bin/env node
// Ripple: which real results did this request change, and was the user told?
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import crypto from 'node:crypto';
import { spawn, spawnSync } from 'node:child_process';

const HOME = process.env.RIPPLE_HOME || path.join(os.homedir(), '.ripple');
const LIMIT_FILES = 10000, LIMIT_BYTES = 100 * 1024 * 1024, TIMEOUT = 20000;
const MAX_ASK = 8;
// Never copied. Env files hold secrets; the rest is bulk that commands do not read.
const SKIP = new Set(['.git', '.hg', '.svn', '__pycache__', '.pytest_cache', '.ripple', '.cache', '.next', '.DS_Store']);
// Too big to copy, but commands need them: linked instead.
const LINK = new Set(['node_modules', '.venv', 'venv']);

const sha = b => crypto.createHash('sha256').update(b).digest('hex');
const readJson = (f, d) => { try { return JSON.parse(fs.readFileSync(f, 'utf8')); } catch { return d; } };
const writeJson = (f, v) => { fs.mkdirSync(path.dirname(f), { recursive: true }); fs.writeFileSync(f, JSON.stringify(v, null, 1)); };
const rm = d => fs.rmSync(d, { recursive: true, force: true, maxRetries: 3 });

// Watches live in the home folder, not the repo, so that cloning somebody
// else's project can never make Ripple run their commands.
const dirFor = root => path.join(HOME, sha(root).slice(0, 16));
function findRoot(cwd) {
  for (let d = fs.realpathSync(cwd); ; d = path.dirname(d)) {
    if (fs.existsSync(path.join(dirFor(d), 'watch.json'))) return d;
    if (path.dirname(d) === d) return null;
  }
}
const watches = root => readJson(path.join(dirFor(root), 'watch.json'), { items: [] }).items;
const sessionDir = (root, id) => path.join(dirFor(root), 'sessions', sha(String(id || 'none')).slice(0, 16));

function copyTree(src, dst) {
  let files = 0, bytes = 0;
  const go = (a, b) => {
    fs.mkdirSync(b, { recursive: true });
    for (const e of fs.readdirSync(a, { withFileTypes: true })) {
      if (SKIP.has(e.name) || /^\.env(\.|$)/.test(e.name)) continue;
      const from = path.join(a, e.name), to = path.join(b, e.name);
      if (LINK.has(e.name)) { fs.symlinkSync(fs.realpathSync(from), to, 'junction'); continue; }
      if (e.isDirectory()) { go(from, to); continue; }
      let st; try { st = fs.statSync(from); } catch { continue; }
      if (!st.isFile()) continue; // linked folders and sockets are left out
      if (++files > LIMIT_FILES || (bytes += st.size) > LIMIT_BYTES) throw new Error('project is over 100 MB or 10,000 files');
      fs.copyFileSync(from, to);
    }
  };
  go(src, dst);
}

function manifest(dir, withTime = false) {
  const out = new Map();
  const go = d => {
    for (const e of fs.readdirSync(d, { withFileTypes: true })) {
      if (SKIP.has(e.name) || LINK.has(e.name) || /^\.env(\.|$)/.test(e.name)) continue;
      const p = path.join(d, e.name);
      if (e.isDirectory()) { go(p); continue; }
      let st; try { st = fs.statSync(p); } catch { continue; }
      if (!st.isFile()) continue;
      const rel = path.relative(dir, p).split(path.sep).join('/');
      out.set(rel, withTime ? `${st.mtimeMs}:${st.size}` : sha(fs.readFileSync(p)));
    }
  };
  go(dir);
  return out;
}
function sameTree(a, b) {
  const x = manifest(a), y = manifest(b);
  return x.size === y.size && [...x].every(([k, v]) => y.get(k) === v);
}

function killTree(child) {
  try {
    if (process.platform === 'win32') spawnSync('taskkill', ['/pid', String(child.pid), '/T', '/F']);
    else process.kill(-child.pid, 'SIGKILL');
  } catch { /* already gone */ }
}

// Run one command in a fresh copy. Returns what it printed and the files it wrote.
async function run(tree, item, tmp) {
  const dir = fs.mkdtempSync(path.join(tmp, 'run-'));
  copyTree(tree, dir);
  const before = manifest(dir, true);
  const res = await new Promise(done => {
    let text = '', timedOut = false;
    const child = spawn(item.cmd, {
      cwd: dir, shell: true, detached: process.platform !== 'win32', stdio: ['ignore', 'pipe', 'pipe'],
      env: { ...process.env, PWD: dir, RIPPLE: '1', PYTHONHASHSEED: '0', PYTHONDONTWRITEBYTECODE: '1', NO_COLOR: '1' },
    });
    const take = b => { if (text.length < 2e6) text += b; };
    child.stdout.setEncoding('utf8').on('data', take);
    let err = ''; child.stderr.setEncoding('utf8').on('data', b => { if (err.length < 1e5) err += b; });
    const timer = setTimeout(() => { timedOut = true; killTree(child); }, TIMEOUT);
    child.on('error', e => { clearTimeout(timer); done({ text, err: String(e), code: -1, timedOut }); });
    child.on('close', code => { clearTimeout(timer); done({ text, err, code, timedOut }); });
  });
  const clean = s => s.split(dir).join('<project>').replace(/\r\n/g, '\n').replace(/\x1b\[[0-9;]*m/g, '');
  const files = {}, after = manifest(dir, true), touched = [];
  for (const [f, v] of after) if (before.get(f) !== v) touched.push(f);
  const readFile = f => {
    try {
      const b = fs.readFileSync(path.join(dir, f));
      return b.includes(0) ? `binary file ${sha(b).slice(0, 12)}` : clean(b.toString('utf8'));
    } catch { return null; }
  };
  for (const f of touched) files[f] = readFile(f);
  const lastErr = clean(res.err).trim().split('\n').pop();
  return { out: clean(res.text), code: res.code, timedOut: res.timedOut, lastErr, files, readFile, dir };
}

const isMarkup = s => /<\/?[a-z][^>]*>/i.test(s);
// Generated pages are often one long line, so split markup into its visible text.
const linesOf = s => {
  if (s == null) return [];
  const t = isMarkup(s) ? s.replace(/<\/(tr|p|div|h\d|li|table|title|section)>|<br\s*\/?>/gi, '\n').replace(/<[^>]*>/g, ' ') : s;
  const lines = t.split('\n').map(l => l.replace(/[ \t]+/g, ' ').trim()).filter(Boolean);
  return lines.length || !s.trim() ? lines : [s.trim()];
};

// Two runs of the SAME old version show what varies by itself (clocks, random
// ids). Those words become wildcards. Different line counts: cannot compare.
function noiseFilter(a, b) {
  if (a.length !== b.length) return null;
  // If more lines moved than changed, the order itself is random: ignore it.
  const left = new Map(); for (const l of b) left.set(l, (left.get(l) || 0) + 1);
  const changed = a.filter(l => { const n = left.get(l) || 0; if (n) left.set(l, n - 1); return !n; }).length;
  const shuffled = a.filter((l, i) => l !== b[i]).length > changed;
  if (shuffled) { a = [...a].sort(); b = [...b].sort(); }
  const pats = [];
  for (let i = 0; i < a.length; i++) {
    if (a[i] === b[i]) continue;
    const x = a[i].split(' '), y = b[i].split(' ');
    if (x.length !== y.length) return null;
    const esc = s => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    const label = x.map((w, j) => (w === y[j] ? w : '~')).join(' ');
    pats.push([new RegExp('^' + x.map((w, j) => (w === y[j] ? esc(w) : '\\S+')).join(' ') + '$'), label]);
  }
  return lines => {
    const out = lines.map(l => { for (const [r, label] of pats) if (r.test(l)) return label; return l; });
    return shuffled ? out.sort() : out;
  };
}

// Longest common subsequence, then pair neighbouring removals with additions.
function diffLines(a, b) {
  let s = 0; while (s < a.length && s < b.length && a[s] === b[s]) s++;
  let e = 0; while (e < a.length - s && e < b.length - s && a[a.length - 1 - e] === b[b.length - 1 - e]) e++;
  a = a.slice(s, a.length - e); b = b.slice(s, b.length - e);
  const out = []; let del = [], add = [];
  const flush = () => { for (let i = 0; i < Math.max(del.length, add.length); i++) out.push({ was: del[i] ?? null, now: add[i] ?? null }); del = []; add = []; };
  if (a.length * b.length > 4e6) { del = a; add = b; flush(); return out; }
  const L = Array.from({ length: a.length + 1 }, () => new Uint32Array(b.length + 1));
  for (let i = a.length - 1; i >= 0; i--) for (let j = b.length - 1; j >= 0; j--) L[i][j] = a[i] === b[j] ? L[i + 1][j + 1] + 1 : Math.max(L[i + 1][j], L[i][j + 1]);
  let i = 0, j = 0;
  while (i < a.length || j < b.length) {
    if (i < a.length && j < b.length && a[i] === b[j]) { flush(); i++; j++; }
    else if (j >= b.length || (i < a.length && L[i + 1][j] >= L[i][j + 1])) del.push(a[i++]);
    else add.push(b[j++]);
  }
  flush();
  return out;
}

async function compare(oldTree, newTree, items) {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'ripple-'));
  try {
    return await Promise.all(items.map(async item => {
      const began = Date.now();
      const [a, b] = await Promise.all([run(oldTree, item, tmp), run(newTree, item, tmp)]);
      const r = { name: item.name, changes: [], note: null };
      const names = [...new Set([...Object.keys(a.files), ...Object.keys(b.files)])];
      if (!a.timedOut && !b.timedOut && a.code === 0 && b.code === 0 && a.out === b.out && names.every(f => a.readFile(f) === b.readFile(f))) return r;
      // Something differs. Run the old version again, over a second later, to
      // learn what differs by itself (clocks included).
      await new Promise(ok => setTimeout(ok, Math.max(0, 1100 - (Date.now() - began))));
      const a2 = a.timedOut ? a : await run(oldTree, item, tmp);
      if (a.timedOut || a2.timedOut) { r.note = 'was already too slow to check (over 20 seconds)'; return r; }
      if (b.timedOut) { r.changes.push({ was: 'finished', now: 'no longer finishes within 20 seconds' }); return r; }
      const status = x => (x.code === 0 ? 'works' : `fails: ${x.lastErr || 'exit code ' + x.code}`);
      if (a.code !== b.code) r.changes.push({ was: status(a), now: status(b) });
      if (a.code !== 0 && b.code !== 0) { r.note = `failed before and after: ${b.lastErr}`; return r; }
      const part = (label, x, y, z) => {
        const f = noiseFilter(linesOf(x), linesOf(y));
        if (!f) { r.note = `${label} is different on every run, so it cannot be compared`; return; }
        for (const c of diffLines(f(linesOf(x)), f(linesOf(z)))) r.changes.push(label === 'output' ? c : { file: label, ...c });
      };
      part('output', a.out, a2.out, b.out);
      if (b.code === 0) for (const f of names) part(f, a.readFile(f), a2.readFile(f), b.readFile(f));
      return r;
    }));
  } finally { rm(tmp); }
}

const nums = s => (String(s ?? '').match(/\d[\d,]*(?:\.\d+)?/g) || []).map(n => String(Number(n.replace(/,/g, ''))));
const words = s => String(s ?? '').toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim();
// Told = Claude's message contains the numbers that moved, old and new. For
// changes without numbers, it must contain the new (or removed) text.
function wasTold(c, msg) {
  const have = new Set(nums(msg)), w = nums(c.was), n = nums(c.now);
  const gone = w.filter(x => !n.includes(x)), came = n.filter(x => !w.includes(x));
  if (gone.length || came.length) return [gone, came].every(g => !g.length || g.some(x => have.has(x)));
  const key = words(c.now ?? c.was);
  return !key || words(msg).includes(key);
}

// If a total moved, the lines it adds up need no mention of their own: they are
// still listed in the card, but only totals are raised with Claude.
const isTotal = c => /\b(sub)?(total|sum|balance|overall)\b/i.test(`${c.was ?? ''} ${c.now ?? ''}`);
function markTold(r, msg) {
  const at = c => c.file ?? '';
  const withTotal = new Set(r.changes.filter(isTotal).map(at));
  for (const c of r.changes) c.told = (withTotal.has(at(c)) && !isTotal(c)) || wasTold(c, msg);
}

const cut = s => (s.length > 110 ? s.slice(0, 107) + '...' : s);
const line = c => {
  const at = c.file ? `[${c.file}] ` : '';
  if (c.was == null) return `${at}new: ${cut(c.now)}`;
  if (c.now == null) return `${at}gone: ${cut(c.was)}`;
  return `${at}${cut(c.was)}  ->  ${cut(c.now)}`;
};
function card(results, max = 6) {
  const out = [];
  for (const r of results) {
    if (!r.changes.length) continue;
    out.push(r.name);
    for (const c of r.changes.slice(0, max)) out.push(`  ${c.told === false ? '!' : ' '} ${line(c)}`);
    if (r.changes.length > max) out.push(`    ...and ${r.changes.length - max} more`);
  }
  return out.join('\n');
}
const notes = results => results.filter(r => r.note).map(r => `${r.name}: ${r.note}`).join('\n');

function hookPrompt(input) {
  const root = findRoot(input.cwd || process.cwd());
  if (!root || !watches(root).length) return;
  const sd = sessionDir(root, input.session_id), f = path.join(sd, 'state.json');
  const old = readJson(f, null), snap = path.join(sd, 'before');
  // An interrupted turn never reached Stop. Keep its starting point so its
  // changes are still reported, under both requests.
  if (old?.pending && fs.existsSync(snap)) { old.requests.push(input.prompt || ''); old.asked = false; writeJson(f, old); return; }
  rm(sd);
  copyTree(root, snap);
  writeJson(f, { pending: true, asked: false, requests: [input.prompt || ''], at: new Date().toISOString() });
}

async function hookStop(input) {
  const root = findRoot(input.cwd || process.cwd());
  if (!root) return;
  const sd = sessionDir(root, input.session_id), f = path.join(sd, 'state.json'), snap = path.join(sd, 'before');
  const st = readJson(f, null), items = watches(root);
  if (!st?.pending || !items.length || !fs.existsSync(snap)) return;
  const finish = () => { rm(snap); writeJson(f, { pending: false }); };
  if (sameTree(snap, root)) return finish();
  const results = await compare(snap, root, items);
  // Claude's earlier message in this turn counts too.
  const msg = [st.said, input.last_assistant_message].filter(Boolean).join('\n');
  const untold = [];
  for (const r of results) markTold(r, msg);
  for (const r of results) for (const c of r.changes) if (!c.told) untold.push(`${r.name}: ${line(c)}`);
  const total = results.reduce((n, r) => n + r.changes.length, 0);
  if (untold.length && !st.asked && !input.stop_hook_active) {
    writeJson(f, { ...st, asked: true, said: msg });
    const more = untold.length > MAX_ASK ? `\n...and ${untold.length - MAX_ASK} more like these` : '';
    return { decision: 'block', reason:
      `Ripple re-ran the user's watched commands on the project before and after this request. These results changed and your message did not say so:\n\n${untold.slice(0, MAX_ASK).join('\n')}${more}\n\n` +
      'For each one, tell the user in plain words what it was, what it is now, and whether their request called for it. If it did not, fix it, or ask them if you cannot tell. Do not change the watched commands to hide it.' };
  }
  const n = notes(results);
  if (total) {
    fs.appendFileSync(path.join(dirFor(root), 'log.jsonl'), JSON.stringify({
      at: st.at, requests: st.requests, results: results.filter(r => r.changes.length).map(r => ({ ...r, changes: r.changes.slice(0, 200) })) }) + '\n');
  }
  finish();
  if (!total && !n) return;
  const head = total ? `Ripple: this request changed ${total} line${total === 1 ? '' : 's'} in your results${untold.length ? ' (! = Claude did not mention it)' : ''}\n${card(results)}` : 'Ripple: no results changed';
  return { systemMessage: n ? `${head}\nNot checked: ${n}` : head };
}

const readLog = root => { try { return fs.readFileSync(path.join(dirFor(root), 'log.jsonl'), 'utf8').trim().split('\n').filter(Boolean).map(l => JSON.parse(l)); } catch { return []; } };
const showEntry = e => `${e.at.slice(0, 16).replace('T', ' ')}  "${cut(e.requests.join(' + ').replace(/\s+/g, ' '))}"\n${card(e.results, 20)}\n`;

async function cli(cmd, args) {
  if (cmd === 'watch') {
    let name; const i = args.indexOf('--name');
    if (i >= 0) [, name] = args.splice(i, 2);
    const command = args.join(' ').trim();
    if (!command) throw new Error('usage: ripple watch "<command>" --name "<name>"');
    const root = findRoot(process.cwd()) || fs.realpathSync(process.cwd());
    const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'ripple-'));
    let r; try { r = await run(root, { cmd: command }, tmp); } finally { rm(tmp); }
    if (r.timedOut) throw new Error('not added: it took over 20 seconds');
    if (r.code !== 0) throw new Error(`not added: it fails in a copy of the project (${r.lastErr || 'exit code ' + r.code})`);
    if (!r.out.trim() && !Object.keys(r.files).length) throw new Error('not added: it prints nothing and writes no files');
    name ||= command;
    writeJson(path.join(dirFor(root), 'watch.json'), { root, items: [...watches(root).filter(w => w.name !== name), { name, cmd: command }] });
    console.log(`Watching "${name}" in ${root}`);
    return;
  }
  const root = findRoot(process.cwd());
  if (!root) { console.log('Nothing is watched here yet. Add one: ripple watch "<command>" --name "<name>"'); return; }
  if (cmd === 'list') for (const w of watches(root)) console.log(`${w.name}\n  ${w.cmd}`);
  else if (cmd === 'unwatch') {
    const keep = watches(root).filter(w => w.name !== args.join(' '));
    if (keep.length === watches(root).length) throw new Error('no watch has that name');
    writeJson(path.join(dirFor(root), 'watch.json'), { root, items: keep }); console.log('Removed');
  } else if (cmd === 'check') {
    const base = path.join(dirFor(root), 'sessions');
    const live = (fs.existsSync(base) ? fs.readdirSync(base) : []).map(s => path.join(base, s))
      .filter(s => readJson(path.join(s, 'state.json'), {}).pending)
      .sort((a, b) => fs.statSync(path.join(b, 'state.json')).mtimeMs - fs.statSync(path.join(a, 'state.json')).mtimeMs)[0];
    if (!live) { console.log('No request is in progress, so there is nothing to compare with.'); return; }
    const r = await compare(path.join(live, 'before'), root, watches(root));
    console.log([card(r, 20) || 'No results changed.', notes(r)].filter(Boolean).join('\nNot checked: '));
  } else if (cmd === 'log') console.log(readLog(root).slice(-10).map(showEntry).join('\n') || 'No changes recorded yet.');
  else if (cmd === 'why') {
    const q = args.join(' ').toLowerCase();
    if (!q) throw new Error('usage: ripple why "<text or number>"');
    const hits = readLog(root).map(e => ({ ...e, results: e.results.map(r => ({ ...r, changes: r.changes.filter(c => `${r.name} ${c.was ?? ''} ${c.now ?? ''}`.toLowerCase().includes(q)) })).filter(r => r.changes.length) })).filter(e => e.results.length);
    console.log(hits.map(showEntry).join('\n') || 'No recorded request changed that.');
  } else throw new Error('commands: watch, unwatch, list, check, log, why');
}

const [cmd, ...args] = process.argv.slice(2);
if (cmd === 'hook-prompt' || cmd === 'hook-stop') {
  // A Ripple problem must never block the user's work, but it must be visible.
  try {
    const input = JSON.parse(fs.readFileSync(0, 'utf8'));
    const out = cmd === 'hook-prompt' ? hookPrompt(input) : await hookStop(input);
    if (out) console.log(JSON.stringify(out));
  } catch (e) { console.log(JSON.stringify({ systemMessage: `Ripple could not check this request: ${e.message}` })); }
} else {
  try { await cli(cmd, args); } catch (e) { console.error(`ripple: ${e.message}`); process.exitCode = 1; }
}
