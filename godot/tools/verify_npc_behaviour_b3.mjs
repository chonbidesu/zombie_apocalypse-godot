// Recheck published B3 evidence, or audit and publish the three diagnostic
// batches and the two control logs. B0 and B2 reports are read only.
import assert from 'node:assert/strict'
import { readFileSync, writeFileSync } from 'node:fs'

const path = name => new URL('../reports/npc-behaviour-' + name + '.jsonl', import.meta.url)
function read(file) {
  const lines = readFileSync(file, 'utf8')
  assert.doesNotMatch(lines, /^ERROR:|SCRIPT ERROR/m)
  return lines.split(/\r?\n/).filter(line => line.startsWith('{')).map(JSON.parse)
}
const publish = (name, rows) => writeFileSync(path('b3-' + name), rows.map(r => JSON.stringify(r)).join('\n') + '\n')
const args = process.argv.slice(2)
assert([0, 5].includes(args.length))
const [original, b2, b3, originalLog, revisedLog] = args
const controls = read(path('b0-opportunities'))
if (originalLog) assert.deepEqual(read(originalLog), controls)
const trials = read(revisedLog ?? path('b3-opportunities'))
assert.equal(trials.length, 210)
for (const [i, r] of trials.entries()) {
  const key = row => [row.seed, row.case, row.schedule]
  assert.deepEqual(key(r), key(controls[i]))
  assert.equal(r.policy, 'REVISED')
  if (r.schedule === 'ACTIVE') assert.deepEqual({...r, schedule:'LEGACY'}, trials[i - 1])
  if (r.case.endsWith('patient')) assert.equal(r.injections, controls[i].injections)
  if (r.case === 'street') {
    assert(r.commands.attack > 0)
    assert(r.first_min.leave < r.first_min.attack && r.first_min.attack < r.first_min.enter)
  }
  if (r.case === 'empty_pistol') assert.equal(r.commands.reload, 1)
  if (r.case === 'live_untagged') assert.equal(r.commands.attack ?? 0, 0)
}

const sum = (rows, key) => rows.reduce((n, r) => n + (r[key] ?? 0), 0)
const match = (a, b) => a.seed === b.seed && a.mode === b.mode && a.day === b.day
function metrics(r, stage) {
  const all = Object.entries(r.behaviour)
  const humans = all.filter(([name]) => name.endsWith('/survivor')).map(([, g]) => g)
  const total = key => sum(Object.values(r.behaviour), key)
  const count = key => sum(humans, key)
  assert.equal(r.map, 'malton')
  assert.equal(r.policy, stage === 'B0' ? 'ORIGINAL' : 'REVISED')
  assert.equal(total('actors'), 4000)
  assert.equal(total('actor_steps'), 4000 * 14400 * r.day)
  assert.equal(total('opening_ap') + total('earned_ap'), total('unused_ap') + total('spent_ap'))
  assert.equal(total('xp'), r.xp_earned)
  assert.equal(count('actors'), r.humans)
  assert.equal(count('deaths'), r.human_losses)
  assert.equal(count('shots'), count('used_pistol') + count('used_shotgun'))
  assert.equal(count('xp_attack'), r.human_xp.attack ?? 0)
  assert.equal(count('attacks'), r.human_actions.attack ?? 0)
  assert.equal(count('attacks'), sum(r.by_level, 'attack'))
  assert.equal(count('used_unarmed'), sum(r.by_level, 'with_unarmed'))
  assert.equal(count('reloads'), r.human_actions.reload ?? 0)
  assert.equal(count('xp'), sum(r.by_level, 'xp'))
  const row = {
    stage, mode:r.mode, seed:r.seed, day:r.day, standing:r.humans,
    steps:count('actor_steps'), spent:count('spent_ap'), idle:count('idle_cap_steps'),
    xp:count('xp'), combat:count('xp_attack'), dna:count('xp_extract'), healing:count('xp_heal'),
    standingXp:r.cohort.standing_xp, standingCombat:r.cohort.standing_combat_xp,
    attacks:count('attacks'), unarmed:count('used_unarmed'), axe:count('used_fire_axe'),
    pistol:count('used_pistol'), shotgun:count('used_shotgun'), reloads:count('reloads'),
    clips:count('found_pistol_clip'), shells:count('found_shotgun_shell'), deaths:r.human_losses,
    outside:count('outside_deaths'), buyers:r.cohort.buyers ?? 0, purchases:r.human_skills,
    injections:r.injections, returns:r.returns, constructors:r.constructors,
    byLevel:r.by_level.map(group => group.attack ?? 0)
  }
  if (r.day === 7) row.hash = r.save_sha256
  return row
}

const refs = stage => read(path(stage + '-campaigns')).filter(r => r.map === 'malton')
const reference = refs('b0')
const prev = refs('b2')
assert.equal(reference.length, 12)
assert.equal(prev.length, 12)
const rows = b3 ? read(b3) : refs('b3')
const series = b3 ? [read(original), read(b2), rows].flatMap((batch, i) => {
  assert.equal(batch.length, 32)
  for (const ref of i === 1 ? prev : reference) {
    const r = batch.find(row => match(row, ref))
    assert(r)
    if (i < 2 || !r.day) {
      for (const k of Object.keys(ref)) if (k !== 'policy') assert.deepEqual(r[k], ref[k], k)
    }
  }
  return batch.map(r => metrics(r, ['B0','B2','B3'][i]))
}) : read(path('b3-combat'))
assert.equal(series.length, 96)
for (const stage of ['B0','B2','B3']) {
  for (const ref of reference.filter(r => r.day === 7)) {
    const run = series.filter(r => r.stage === stage && r.mode === ref.mode && r.seed === ref.seed)
    assert.deepEqual(run.map(r => r.day), [0,1,2,3,4,5,6,7])
    const last = run.at(-1)
    assert.match(last.hash, /^[a-f0-9]{64}$/)
    if (stage !== 'B3') {
      const archived = (stage === 'B0' ? reference : prev).find(r => match(r, last))
      assert.equal(last.hash, archived.save_sha256)
      const groups = Object.entries(archived.behaviour).filter(([k]) => k.endsWith('/survivor')).map(([,g]) => g)
      assert.equal(last.combat, sum(groups, 'xp_attack'))
      assert.equal(last.unarmed, sum(groups, 'used_unarmed'))
    }
    for (const r of run) {
      assert.equal(r.standing, 2000 - r.deaths + r.returns)
      assert(r.standingCombat <= r.combat && r.standingXp <= r.xp && r.buyers <= r.purchases)
      assert.equal(r.byLevel.reduce((a,b) => a+b), r.attacks)
    }
  }
}
for (const r of rows) assert.deepEqual(metrics(r, 'B3'), series.find(c => c.stage === 'B3' && match(c,r)))
for (const ref of reference) {
  const current = rows.filter(r => match(r, ref))
  assert.equal(current.length, 1)
  if (ref.day === 0) {
    for (const k of Object.keys(ref)) if (k !== 'policy') assert.deepEqual(current[0][k], ref[k], k)
  }
}
const endpoints = series.filter(r => r.day === 7)
const combined = []
for (const mode of ['LEGACY','HYBRID']) {
  for (const stage of ['B0','B2','B3']) {
    const pair = endpoints.filter(r => r.stage === stage && r.mode === mode)
    const totals = { mode, stage }
    for (const k in pair[0]) if (typeof pair[0][k] === 'number' && !['seed','day'].includes(k)) totals[k] = sum(pair,k)
    const days = totals.steps / 14400
    Object.assign(totals, {
      days:days.toFixed(1), armedPct:(100 - 100 * totals.unarmed / totals.attacks).toFixed(2),
      attacksPerDay:(totals.attacks/days).toFixed(2), combatPerDay:(totals.combat/days).toFixed(2),
      xpPerDay:(totals.xp/days).toFixed(2), xpPerAttack:(totals.combat/totals.attacks).toFixed(3),
      deathsPer1000Days:(1000*totals.deaths/days).toFixed(2), idlePct:(100*totals.idle/totals.steps).toFixed(2)
    })
    combined.push(totals)
  }
}
console.table(combined, ['mode','stage','standing','days','xp','combat','standingXp','standingCombat','xpPerDay','combatPerDay','xpPerAttack','idlePct'])
console.table(combined, ['mode','stage','attacks','armedPct','attacksPerDay','axe','pistol','shotgun','reloads','clips','shells'])
console.table(combined, ['mode','stage','deaths','outside','deathsPer1000Days','buyers','purchases','constructors','dna','healing','injections','returns'])
if (b3) {
  publish('opportunities', trials)
  publish('combat', series)
  publish('campaigns', rows.filter(r => [0,1,7].includes(r.day)).map(({advance_us, load_us, static_bytes, ...rest}) => rest))
} else {
  assert.equal(rows.length, 12)
  const timings = read(path('b3-performance'))
  assert.equal(timings.length, 8)
  for (const ref of read(path('b0-performance'))) {
    const r = timings.find(t => t.policy === ref.policy && t.simulation_mode === ref.simulation_mode && t.seed === ref.seed)
    assert.deepEqual(r.initial, ref.initial)
    assert.equal(r.steps, 14400)
    assert(r.cpu_s > 0 && r.wall_us > 0)
    const day = rows.find(d => d.mode === r.simulation_mode && d.seed === r.seed && d.day === 1)
    if (r.policy === 'ORIGINAL') assert.equal(r.save_sha256, ref.save_sha256)
    for (const k of ['actions','rng','routes','planner_calls']) assert.equal(r[k], (r.policy === 'ORIGINAL' ? ref : day)[k])
    assert(r.session_actions <= r.session_workers && r.session_workers <= r.session_requests)
    if (r.policy === 'ORIGINAL' || r.simulation_mode === 'LEGACY') assert.equal(r.session_requests, 0)
    else assert(r.session_rounds > 0 && r.session_actions > 0)
  }
  console.log('Checked B3 paired timings, reference hashes, controls and campaign evidence.')
}
