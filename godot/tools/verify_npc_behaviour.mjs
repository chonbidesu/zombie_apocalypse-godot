// B0 parity gate. No arguments rechecks the published checkpoints. Give a
// campaign batch, ORIGINAL log and REVISED log to verify and publish a replay.
import assert from 'node:assert/strict'
import { readFileSync, writeFileSync } from 'node:fs'

const report = name => new URL('../reports/' + name + '.jsonl', import.meta.url)
const read = file => readFileSync(file, 'utf8').trim().split(/\r?\n/).map(JSON.parse)
const output = name => report('npc-behaviour-b0-' + name)
const [batch, original, revised, medium] = process.argv.slice(2)
assert(process.argv.length === 2 || (original && revised && [5, 6].includes(process.argv.length)))
const key = r => [r.map, r.preset, r.seed, r.mode, r.day].join('/')
const reference = read(report('world-simulation-stage-10-campaigns'))
  .filter(r => r.map === 'malton' || r.preset === 'medium')
const checkpoints = reference.filter(r => [0, 1, 7, 30, 60].includes(r.day))
const byKey = rows => new Map(rows.map(r => [key(r), r]))

const perf = read(output('performance'))
const days = read(report('world-simulation-stage-10')).filter(r => r.mode === 'day')
assert.equal(perf.length, 8)
for (const base of days) {
  for (const policy of ['ORIGINAL', 'REVISED']) {
    const row = perf.find(r => r.seed === base.seed && r.simulation_mode === base.simulation_mode && r.policy === policy)
    for (const field of ['mode', 'npcs', 'clock_mode', 'steps', 'initial', 'final', 'rng', 'actions',
      'planner_calls', 'routes', 'ap_grants', 'save_bytes', 'save_sha256']) {
      assert.deepEqual(row[field], base[field], field)
    }
  }
}

function audit(r) {
  const groups = Object.entries(r.behaviour)
  const sum = (field, form = '') => groups.filter(([k]) => !form || k.endsWith('/' + form))
    .reduce((v, [, g]) => v + (g[field] ?? 0), 0)
  for (const [k, g] of groups) {
    assert.match(k, /^[^/]+\/(ACTIVE|NEIGHBOURHOOD|STRATEGIC)\/(survivor|zombie|seeker|downed|dormant|revivifying)$/)
    if (r.mode === 'LEGACY') assert(k.includes('/ACTIVE/'))
    assert((g.idle_cap_steps ?? 0) <= (g.cap_steps ?? 0) && (g.cap_steps ?? 0) <= (g.actor_steps ?? 0))
    const ap = Object.keys(g).filter(x => x.startsWith('ap_')).reduce((v, x) => v + g[x], 0)
    assert.equal(ap, g.spent_ap ?? 0, k)
    if (ap) assert(Math.abs(g.xp_per_ap - (g.xp ?? 0) / ap) < 1e-8)
    if (k.endsWith('/survivor') && g.actor_steps)
      assert(Math.abs(g.xp_per_survivor_day - (g.xp ?? 0) * 14400 / g.actor_steps) < 1e-8)
    assert((g.hits ?? 0) <= (g.attacks ?? 0))
  }
  assert.equal(sum('opening_ap') + sum('earned_ap'), sum('spent_ap') + sum('unused_ap'))
  assert.equal(sum('sessions'), sum('ends_recovery') + sum('ends_death') + sum('ends_injection') + sum('open_sessions'))
  assert.equal(sum('funded'), sum('funded_bought') + sum('funded_died') + sum('funding_changed') + sum('funded_waiting'))
  assert.equal(sum('syringes_consumed'), r.injections)
  assert.equal(sum('injections'), r.injections)
  assert.equal(sum('patient_safe') + sum('awaiting_safety') + sum('died_before_safe'), r.injections)
  if (r.case) return
  assert.equal(sum('actor_steps'), r.total * 14400 * r.day)
  assert.equal(sum('actors'), r.total)
  assert.equal(sum('actors', 'survivor'), r.humans)
  assert.equal(sum('actors', 'zombie') + sum('actors', 'seeker'), r.zombies)
  assert.equal(sum('actors', 'seeker'), r.seeking)
  for (const form of ['dormant', 'downed', 'revivifying']) assert.equal(sum('actors', form), r[form])
  assert.equal(sum('commands') + sum('purchases'), r.actions)
  assert.equal(sum('xp'), r.xp_earned)
  assert.equal(sum('deaths') + r.player_deaths, r.deaths)
  assert.equal(sum('deaths', 'survivor'), r.human_losses)
  assert.equal(sum('funded_bought'), r.human_skills)
  assert.equal(sum('patient_stands'), r.returns)
  if (r.human_xp) assert.equal(sum('xp', 'survivor'), Object.values(r.human_xp).reduce((a, b) => a + b, 0))
}

const trials = read(report('world-simulation-stage-10-opportunities'))
function verifyTrials(log, policy) {
  const data = readFileSync(log, 'utf8')
  assert.doesNotMatch(data, /SCRIPT ERROR|^ERROR:/m)
  const rows = data.split(/\r?\n/).filter(l => l.startsWith('{')).map(JSON.parse)
  assert.equal(rows.length, 210)
  return rows.map(({ behaviour, policy: label, ...r }, i) => {
    assert.equal(label, policy)
    assert.deepEqual(r, trials[i])
    audit({ ...r, behaviour })
    return { ...r, behaviour }
  })
}
const probes = verifyTrials(original ?? output('opportunities'), 'ORIGINAL')
if (batch) assert.deepEqual(verifyTrials(revised, 'REVISED'), probes)
const rows = read(batch ?? output('campaigns'))
const index = byKey(rows)
const expected = batch ? reference : checkpoints
assert.equal(rows.length, expected.length)
for (const base of expected) {
  const row = index.get(key(base))
  assert.equal(row.policy, 'ORIGINAL')
  for (const [field, value] of Object.entries(base)) {
    // Stage 10's offline summary adds a staff census from the final save.
    if (!['advance_us', 'static_bytes', 'load_us', 'medical'].includes(field))
      assert.deepEqual(row[field], value, key(base) + '/' + field)
  }
  audit(row)
}
if (medium) {
  const paired = byKey(read(medium))
  assert.equal(paired.size, 32)
  for (const base of rows.filter(r => r.preset === 'medium' && r.day <= 7)) {
    const trial = paired.get(key(base))
    assert.equal(trial.policy, 'REVISED')
    for (const [field, value] of Object.entries(base)) {
      if (!['advance_us', 'static_bytes', 'policy'].includes(field))
        assert.deepEqual(trial[field], value, key(base) + '/' + field)
    }
  }
  console.log('Matched all 32 Medium week observations between policies')
}
if (batch) {
  const write = (name, data) => writeFileSync(output(name), data.map(r => JSON.stringify(r)).join('\n') + '\n')
  write('opportunities', probes.map(r => ({ ...r, policy: 'ORIGINAL' })))
  write('campaigns', checkpoints.map(({ advance_us, static_bytes, load_us, medical, ...base }) => ({
    ...base, policy: 'ORIGINAL', behaviour: index.get(key(base)).behaviour
  })))
}
console.log('Verified', rows.length, 'campaign checkpoints, 8 final saves, 8 timings and',
  batch ? '420 paired trials' : '210 reference trials')
