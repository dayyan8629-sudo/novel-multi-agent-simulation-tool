import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const BIN = fileURLToPath(new URL('../ripple.mjs', import.meta.url));
function setup(files) {
  const base = fs.mkdtempSync(path.join(os.tmpdir(), 'ripple test-')), dir = path.join(base, 'my project');
  fs.mkdirSync(dir);
  const put = (f, s) => fs.writeFileSync(path.join(dir, f), s);
  for (const [f, s] of Object.entries(files)) put(f, s);
  const go = (args, input) => spawnSync('node', [BIN, ...args], { cwd: dir, input, encoding: 'utf8', env: { ...process.env, RIPPLE_HOME: path.join(base, 'home') } });
  const hook = (name, o) => { const r = go([name], JSON.stringify({ cwd: dir, session_id: 's', ...o })); return r.stdout ? JSON.parse(r.stdout) : null; };
  return { dir, put, go, read: f => fs.readFileSync(path.join(dir, f), 'utf8'),
    ask: (prompt, session_id = 's') => hook('hook-prompt', { prompt, session_id }),
    stop: (m, o = {}) => hook('hook-stop', { last_assistant_message: m, stop_hook_active: false, ...o }) };
}
const total = n => `console.log("November total: $${n}")`;

test('undisclosed change is raised once, then shown and logged', () => {
  const p = setup({ 'a.js': total('120.00') });
  assert.match(p.go(['watch', 'node a.js', '--name', 'Invoice']).stdout, /Watching/);
  p.ask('stop rounding');
  p.put('a.js', total('93.33'));
  const first = p.stop('Done, all tests pass.');
  assert.equal(first.decision, 'block');
  assert.match(first.reason, /120\.00.*93\.33/);
  const second = p.stop('Still done.', { stop_hook_active: true });
  assert.equal(second.decision, undefined);
  assert.match(second.systemMessage, /! November/);
  assert.match(p.go(['why', '93.33']).stdout, /stop rounding/);
});
test('disclosed change does not interrupt', () => {
  const p = setup({ 'a.js': total('1,120.00') });
  p.go(['watch', 'node a.js']); p.ask('x'); p.put('a.js', total('93.33'));
  const r = p.stop('The total moves from $1120 to $93.33.');
  assert.equal(r.decision, undefined); assert.doesNotMatch(r.systemMessage, /did not mention/);
});
test('silent when nothing changed, or results are the same', () => {
  const p = setup({ 'a.js': total(5) });
  p.go(['watch', 'node a.js']); p.ask('x'); assert.equal(p.stop('hi'), null);
  p.ask('y'); p.put('a.js', '// tidy\n' + total(5)); assert.equal(p.stop('tidied'), null);
});
test('clock and random noise is ignored but real change is caught', () => {
  const src = n => `console.log("at", process.hrtime.bigint().toString(), Math.random()); console.log("sum ${n}")`;
  const p = setup({ 'a.js': src(5) });
  p.go(['watch', 'node a.js']); p.ask('x'); p.put('a.js', '//\n' + src(5)); assert.equal(p.stop('x'), null);
  p.ask('x'); p.put('a.js', src(6)); assert.match(p.stop('x').reason, /sum 5 {2}-> {2}sum 6/);
});
test('real files are never touched by a watched command', () => {
  const p = setup({ 'n.txt': '6', 'a.js': 'const f=require("fs");const n=+f.readFileSync("n.txt")+1;f.writeFileSync("n.txt",""+n);console.log("no",n)' });
  p.go(['watch', 'node a.js']); p.ask('x'); p.put('b.js', ''); p.stop('x');
  assert.equal(p.read('n.txt'), '6');
});
test('generated files are compared and crashes are reported', () => {
  const src = n => `require("fs").writeFileSync("i.html","<table><tr><td>Total</td><td>${n}</td></tr></table>")`;
  const p = setup({ 'a.js': src(120) });
  p.go(['watch', 'node a.js', '--name', 'Page']); p.ask('x'); p.put('a.js', src(93));
  assert.match(p.stop('x').reason, /\[i\.html\] Total 120 {2}-> {2}Total 93/);
  p.stop('x', { stop_hook_active: true });
  p.ask('y'); p.put('a.js', 'throw new Error("boom")'); assert.match(p.stop('x').reason, /works {2}-> {2}fails/);
});
test('interrupted request keeps its starting point', () => {
  const p = setup({ 'a.js': total(1) });
  p.go(['watch', 'node a.js']); p.ask('first'); p.put('a.js', total(2)); p.ask('second');
  assert.match(p.stop('x').reason, /\$1 {2}-> /);
  p.stop('x', { stop_hook_active: true }); assert.match(p.go(['log']).stdout, /first \+ second/);
});
test('secrets are not copied; failing commands are refused', () => {
  const p = setup({ '.env': 'K=1', 'a.js': 'console.log(require("fs").readFileSync(".env","utf8"))' });
  const r = p.go(['watch', 'node a.js']); assert.equal(r.status, 1); assert.match(r.stderr, /not added/);
});
test('commands inside a repo are never run without a local watch', () => {
  const p = setup({ 'a.js': total(1) }); fs.mkdirSync(path.join(p.dir, '.ripple'));
  p.put('.ripple/watch.json', '{"items":[{"name":"x","cmd":"node a.js"}]}');
  assert.equal(p.ask('x'), null); p.put('a.js', total(2)); assert.equal(p.stop('x'), null);
});
test('a disclosed total covers its line items, other totals do not hide', () => {
  const src = (a, b) => `console.log("item ${a}\\nTotal A ${a}\\nTotal B ${b}")`;
  const p = setup({ 'a.js': src(10, 50) });
  p.go(['watch', 'node a.js']); p.ask('x'); p.put('a.js', src(20, 60));
  const r = p.stop('Total A went from 10 to 20.').reason;
  assert.match(r, /Total B 50/); assert.doesNotMatch(r, /item|Total A/);
});
test('random line order and second-resolution clocks are ignored', () => {
  const src = 'console.log(["x 1","y 2","z 3","w 4","v 5"].sort(()=>Math.random()-.5).join("\\n"));console.log("at",new Date().toISOString().slice(0,19))';
  const p = setup({ 'a.js': src });
  p.go(['watch', 'node a.js']);
  for (let i = 0; i < 4; i++) { p.ask('x'); p.put('a.js', src + '//' + i); assert.equal(p.stop('x')?.decision, undefined); }
});
