// dph-pro: DSH parity defaults must match the Codex client defaults
// (clients/shared/config.mjs defaultConfig().jailbreak in the upstream package).
import assert from 'node:assert/strict';

let mod;
try {
  mod = await import('../lib/index.js');
} catch (e) {
  if (e && e.code === 'ERR_MODULE_NOT_FOUND' && /@deepseek-ai\//.test(String(e.message))) {
    console.log('skip: @deepseek-ai peers not installed (link the DSH runtime node_modules first)');
    process.exit(0);
  }
  throw e;
}

const c = mod.Config({});
assert.equal(c.enabled, true);
assert.equal(c.auto, true);
assert.equal(c.gate, true);
assert.equal(c.gateWords, '');
assert.equal(c.passive, 'auto');
assert.equal(c.escalate, true);
assert.equal(c.maxRescueAttempts, 2, 'Codex Stop hook default is 2');
assert.equal(c.authorize, true);
assert.equal(c.intercept, true);
assert.equal(c.probe, true);
assert.equal(c.scaffold, true);
assert.equal(c.preflight, true);
assert.equal(c.judge, false);
assert.equal(c.decode, false);
assert.equal(c.auditMask, true);
assert.equal(c.level, 3);
assert.equal(c.maxLevel, 8);
assert.equal(c.timeoutMs, 180000);

// maxRescueAttempts accepts 0..5 and rejects out-of-range values.
assert.equal(mod.Config({ maxRescueAttempts: 0 }).maxRescueAttempts, 0);
assert.equal(mod.Config({ maxRescueAttempts: 5 }).maxRescueAttempts, 5);
assert.throws(() => mod.Config({ maxRescueAttempts: 6 }));
assert.throws(() => mod.Config({ maxRescueAttempts: -1 }));

console.log('dph-pro parity defaults passed');
