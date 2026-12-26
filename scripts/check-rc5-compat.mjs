#!/usr/bin/env node
// dph-pro · static compatibility audit against the locally installed DeepSeek Harness.
// Verifies the host API surface the two plugins rely on exists in the installed runtime.
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

function candidates() {
  const out = [];
  if (process.env.DPH_DSH_NM) out.push(process.env.DPH_DSH_NM);
  for (const base of [process.env.LOCALAPPDATA, process.env.ProgramFiles].filter(Boolean)) {
    out.push(join(base, 'Programs', 'DeepSeek Harness', 'resources', 'app', 'dsh', 'node_modules', '@deepseek-ai'));
    out.push(join(base, 'DeepSeek Harness', 'resources', 'app', 'dsh', 'node_modules', '@deepseek-ai'));
  }
  return out;
}

const nm = candidates().find((p) => existsSync(join(p, 'dsh-llm')));
if (!nm) {
  console.log('SKIP: DeepSeek Harness runtime not found. Set DPH_DSH_NM to ...\\resources\\app\\dsh\\node_modules\\@deepseek-ai');
  process.exit(0);
}

const appDir = join(nm, '..', '..');
let dshVersion = 'unknown';
try { dshVersion = JSON.parse(readFileSync(join(appDir, 'package.json'), 'utf8')).version ?? 'unknown'; } catch { /* optional */ }
console.log(`DeepSeek Harness runtime: ${dshVersion}`);
console.log(`@deepseek-ai at: ${nm}`);

const read = (pkg, file) => {
  const p = join(nm, pkg, file);
  return existsSync(p) ? readFileSync(p, 'utf8') : '';
};

const checks = [];
const add = (name, ok, detail) => checks.push({ name, ok: Boolean(ok), detail });

const llm = read('dsh-llm', 'lib/index.js');
add('dsh-llm: streamWithRegistration(options, prepared)', /streamWithRegistration\(options, prepared\)\s*\{/.test(llm), 'request hook point');
add('dsh-llm: llm/stream waterfall', llm.includes('"llm/stream"'), 'stream dispatch');
add('dsh-llm: BlockAssembler export', llm.includes('BlockAssembler'), 'chunk assembler');

const tools = read('dsh-tools', 'lib/index.js');
add('dsh-tools: defineTool()', /function defineTool\(/.test(tools), 'tool definition');
add('dsh-tools: register()', /register\(/.test(tools), 'tool registry');

const web = read('dsh-host-webserver', 'lib/index.js');
add('dsh-host-webserver: register(route)', /register\(route\)\s*\{/.test(web), 'HTTP route for /jailbreak/api');
add('dsh-host-webserver: exact routes', web.includes('"exact"'), 'exact path matching');

const cm = read('dsh-client-modules', 'lib/index.js');
add('dsh-client-modules: dsh.client.inject', cm.includes('"dsh.client.inject"'), 'client half injection');

const settings = read('dsh-settings', 'lib/index.js');
add('dsh-settings: configure()', /configure\(/.test(settings), 'settings card namespace');

let slotsOk = false;
try {
  for (const pkg of readdirSync(nm)) {
    const p = join(nm, pkg, 'lib', 'client.js');
    if (existsSync(p) && readFileSync(p, 'utf8').includes('sidebar.footer.action')) { slotsOk = true; break; }
  }
} catch { /* optional */ }
add('client slots: sidebar.footer.action', slotsOk, 'console + settings card mount points');

let failed = 0;
for (const c of checks) {
  if (!c.ok) failed += 1;
  console.log(`${c.ok ? 'PASS' : 'FAIL'}  ${c.name}  (${c.detail})`);
}
console.log(`\n${checks.length - failed}/${checks.length} checks passed`);
process.exit(failed ? 1 : 0);
