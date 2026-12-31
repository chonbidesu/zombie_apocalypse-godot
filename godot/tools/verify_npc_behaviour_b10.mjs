// To refresh, supply the B9 and B10 campaign JSONL, then ORIGINAL and
// REVISED opportunity logs. With no arguments check the reduced archive.
import assert from 'node:assert/strict'
import { readFileSync, writeFileSync } from 'node:fs'

const report = name => new URL('../reports/npc-behaviour-' + name + '.jsonl', import.meta.url)
const read = file => readFileSync(file, 'utf8').split(/\r?\n/).filter(l => l.startsWith('{')).map(JSON.parse)
const write = (name, rows) => writeFileSync(report('b10-' + name), rows.map(r => JSON.stringify(r)).join('\n') + '\n')
const sum = (rows, key) => rows.reduce((n, r) => n + (r[key] ?? 0), 0)
const args = process.argv.slice(2)
assert([0, 4].includes(args.length))

function campaign(file, stage) {
  return read(file).map(r => {
    const groups = Object.values(r.behaviour)
    assert.equal(sum(groups, 'actor_steps'), 14400 * r.total * r.day)
    assert.equal(sum(groups, 'opening_ap') + sum(groups, 'earned_ap'), sum(groups, 'spent_ap') + sum(groups, 'unused_ap'))
    assert.equal(sum(groups, 'xp'), r.xp_earned)
    const humans = Object.entries(r.behaviour).filter(([key]) => key.endsWith('/survivor')).map(([, g]) => g)
    const exposure = Object.fromEntries(['actor_steps', 'spent_ap', 'sessions', 'ap_search', 'ap_travel', 'xp'].map(k => [k, sum(humans, k)]))
    const keys = ['mode', 'map', 'preset', 'policy', 'seed', 'day', 'total', 'humans', 'zombies', 'dormant',
      'downed', 'revivifying', 'human_losses', 'returns', 'injections', 'human_skills', 'human_xp', 'human_actions',
      'cooperation', 'revival', 'held_safehouses', 'actions', 'rng', 'save_sha256']
    return { stage, ...Object.fromEntries(keys.map(k => [k, r[k]])), exposure }
  })
}

const days = args.length ? [...campaign(args[0], 'B9'), ...campaign(args[1], 'B10')] : read(report('b10-campaigns'))
const trials = args.length ? read(args[3]) : read(report('b10-opportunities'))
if (args.length) {
  const original = read(args[2])
  for (const row of original) for (const group of Object.values(row.behaviour)) delete group.kit_shortage
  assert.deepEqual(original, read(report('b0-opportunities')))
}
assert.equal(trials.length, 210)
assert(trials.every(t => t.policy === 'REVISED'))
assert.equal(trials.filter(t => t.schedule === 'ACTIVE').length, 42)
for (const t of trials.filter(t => t.schedule === 'ACTIVE')) {
  const local = trials.find(u => u.schedule === 'LEGACY' && t.seed === u.seed && t.case === u.case)
  assert.deepEqual({ ...t, schedule:'LEGACY' }, local)
}

const times = read(report('b10-performance'))
const previous = read(report('b9-balance-performance'))
const tests = read(report('b10-regression'))
assert.equal(tests.length, 39)
assert(tests.every(t => t.ok))
assert.equal(times.length, 8)
assert.equal(days.length, 64)
for (const mode of ['LEGACY', 'HYBRID']) {
  for (const stage of ['B9', 'B10']) {
    const pair = times.filter(t => t.stage === stage && t.simulation_mode === mode)
    assert.deepEqual(pair.map(t => t.affinity_mask), [null, 4])
    assert(pair.every(t => t.seed === 4815 && t.npcs === 4000 && t.policy === 'REVISED' && t.final.index_ok))
    assert.equal(pair[0].save_sha256, pair[1].save_sha256)
    if (stage === 'B9') assert.equal(pair[0].save_sha256, previous.find(t => t.simulation_mode === mode).save_sha256)
    const rows = days.filter(r => r.stage === stage && r.mode === mode)
    for (const seed of [4815, 307]) {
      const run = rows.filter(r => r.seed === seed)
      assert.deepEqual(run.map(r => r.day), [0,1,2,3,4,5,6,7])
      assert.equal(run[0].rng, days.find(r => r.mode === mode && r.seed === seed && !r.day).rng)
      assert.match(run.at(-1).save_sha256, /^[0-9a-f]{64}$/)
      for (const r of run) {
        assert(r.map === 'random' && r.preset === 'medium' && r.total === 180 && r.policy === 'REVISED')
        assert.equal(r.humans, 90 - r.human_losses + r.returns)
        assert.equal(r.total, r.humans + r.zombies + r.dormant + r.downed + r.revivifying)
        assert.equal(r.exposure.xp, Object.values(r.human_xp).reduce((n, x) => n+x, 0))
      }
    }
    const end = rows.filter(r => r.day === 7)
    const metrics = {}
    for (const [field, keys] of Object.entries({
      city:['human_losses','returns','human_skills','held_safehouses'],
      human_actions:['give','search','attack'], exposure:['xp','spent_ap','sessions'], revival:['departures','empty']
    })) for (const key of keys) metrics[key] = sum(end.map(r => field === 'city' ? r : r[field]), key)
    console.log(mode, stage, metrics)
  }
}
if (args.length) {
  write('campaigns', days)
  write('opportunities', trials)
}
console.log('Verified 64 daily observations, eight terminal records, 42 active controls and eight timed replays.')
