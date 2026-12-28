// Check archived B2 reports, or publish the matched subset of a new campaign
// and two full opportunity logs without modifying earlier reference files.
import assert from 'node:assert/strict'
import { readFileSync, writeFileSync } from 'node:fs'

const path = name => new URL('../reports/npc-behaviour-' + name + '.jsonl', import.meta.url)
const read = file => {
  const lines = readFileSync(file, 'utf8')
  assert.doesNotMatch(lines, /^ERROR:|SCRIPT ERROR/m)
  return lines.split(/\r?\n/).filter(line => line.startsWith('{')).map(JSON.parse)
}
const publish = (name, rows) => writeFileSync(path('b2-' + name), rows.map(r => JSON.stringify(r)).join('\n') + '\n')
const [batch, original, revised] = process.argv.slice(2)
assert([2, 5].includes(process.argv.length))
const controls = read(path('b0-opportunities'))
if (original) assert.deepEqual(read(original), controls)
const trials = read(revised ?? path('b2-opportunities'))
assert.equal(trials.length, 210)
const phase = { STRATEGIC:120, STRATEGIC_60:60, NEIGHBOURHOOD:15 }
for (const [i, r] of trials.entries()) {
  const key = row => [row.seed, row.case, row.schedule]
  assert.deepEqual(key(r), key(controls[i]))
  assert.equal(r.policy, 'REVISED')
  if (r.schedule === 'ACTIVE') assert.deepEqual({ ...r, schedule:'LEGACY' }, trials[i - 1])
  if (r.case.endsWith('patient')) assert.equal(r.injections, controls[i].injections)
  if (r.case !== 'adjacent_patient' || !phase[r.schedule]) continue
  const t = phase[r.schedule]
  const times = r.first_min
  assert.deepEqual([times.leave, times.move, times.extract, times.revive, times.enter], [t, t+3, t+6, t+9, t+15])
  assert(times.revive < controls[i].first_min.revive)
}

const reference = read(path('b0-campaigns')).filter(r => r.map === 'malton')
const rows = read(batch ?? path('b2-campaigns'))
const match = (a, b) => a.mode === b.mode && a.seed === b.seed && a.day === b.day
const sum = (groups, field) => groups.reduce((n, [, group]) => n + (group[field] ?? 0), 0)
function audit(r) {
  const groups = Object.entries(r.behaviour)
  const survivors = groups.filter(([k]) => k.endsWith('/survivor'))
  assert.equal(sum(groups, 'actors'), 4000)
  assert.equal(sum(groups, 'opening_ap') + sum(groups, 'earned_ap'), sum(groups, 'unused_ap') + sum(groups, 'spent_ap'))
  assert.equal(sum(groups, 'xp'), r.xp_earned)
  assert.equal(sum(survivors, 'actors'), r.humans)
  const days = sum(survivors, 'actor_steps') / 14400
  return {
    mode:r.mode, seed:r.seed, policy:r.policy, standing:r.humans, spent:sum(survivors, 'spent_ap'),
    earned:sum(survivors, 'earned_ap'), capped:sum(survivors, 'capped_ap'),
    idlePct:(sum(survivors, 'idle_cap_steps') / (144 * days)).toFixed(2),
    travel:sum(survivors, 'ap_travel'), searches:sum(survivors, 'ap_search'), fights:sum(survivors, 'ap_fight'),
    xp:sum(survivors, 'xp'), xpPerDay:(sum(survivors, 'xp') / days).toFixed(2), skills:r.human_skills,
    deaths:r.human_losses, injections:r.injections
  }
}
assert.equal(rows.length, batch ? 32 : 12)
for (const r of rows) {
  assert.equal(r.policy, 'REVISED')
  assert.equal(rows.filter(other => match(r, other)).length, 1)
  audit(r)
}
const checkpoints = reference.map(base => {
  const row = rows.find(r => match(r, base))
  assert(row)
  if (base.day === 0) {
    for (const field of Object.keys(base)) if (field !== 'policy') assert.deepEqual(row[field], base[field], field)
  }
  const fields = Object.keys(base)
  if (base.day === 7) {
    assert.match(row.save_sha256, /^[a-f0-9]{64}$/)
    fields.push('save_sha256')
  }
  return Object.fromEntries(fields.map(k => [k, row[k]]))
})
console.table([...reference, ...checkpoints].filter(r => r.day === 7).map(audit))
if (batch) {
  publish('opportunities', trials)
  publish('campaigns', checkpoints)
} else {
  const timings = read(path('b2-performance'))
  assert.equal(timings.length, 8)
  for (const b0 of read(path('b0-performance'))) {
    const row = timings.find(r => r.seed === b0.seed && r.simulation_mode === b0.simulation_mode && r.policy === b0.policy)
    assert.deepEqual(row.initial, b0.initial)
    assert.equal(row.steps, b0.steps)
    if (row.policy === 'ORIGINAL') {
      assert.equal(row.save_sha256, b0.save_sha256)
      for (const field of ['actions', 'planner_calls', 'strategic_actions', 'neighbourhood_actions', 'skipped_steps']) {
        assert.equal(row[field], b0[field])
      }
    } else {
      const day = checkpoints.find(r => r.day === 1 && r.seed === row.seed && r.mode === row.simulation_mode)
      for (const field of ['actions', 'planner_calls', 'rng', 'routes']) assert.equal(row[field], day[field])
    }
    assert(row.session_actions <= row.session_workers && row.session_workers <= row.session_requests)
    if (row.simulation_mode === 'LEGACY' || row.policy === 'ORIGINAL') assert.equal(row.session_requests, 0)
    else assert(row.session_rounds > 0 && row.session_actions > 0)
  }
  console.log('Verified all paired day workloads, ORIGINAL hashes and controlled treatments.')
}
