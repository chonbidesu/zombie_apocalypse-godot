// Audit the 48-hour Malton comparison. Optional inputs are campaign JSONL
// paths for pre-B4 REVISED, care alone and care plus Whack n' FAK.
import assert from 'node:assert/strict'
import { readFileSync, writeFileSync } from 'node:fs'

const report = name => new URL('../reports/npc-behaviour-' + name + '.jsonl', import.meta.url)
const read = path => readFileSync(path, 'utf8').trim().split(/\r?\n/).map(JSON.parse)
const sum = (rows, key) => rows.reduce((n, row) => n + (row[key] ?? 0), 0)
const stages = ['B3', 'care', 'B4']
const modes = ['LEGACY', 'HYBRID']
const args = process.argv.slice(2)
assert([0, 3].includes(args.length))
const file = report('b4-campaigns')
const runs = args.length ? args.flatMap((path, i) => read(path)
  .filter(r => r.map === 'malton' && r.day <= 2)
  .map(r => ({...r, stage:stages[i]}))) : read(file)
const b3 = read(report('b3-combat')).filter(r => r.stage === 'B3')
assert.equal(runs.length, 36)
const results = []
for (const mode of modes) for (const stage of stages) {
  const pair = []
  for (const seed of [4815, 23]) {
    const match = r => r.mode === mode && r.seed === seed
    const rows = runs.filter(r => r.stage === stage && match(r))
    assert.deepEqual(rows.map(r => r.day), [0, 1, 2])
    for (const r of rows) {
      assert.equal(r.policy, 'REVISED')
      assert.equal(r.map, 'malton')
      assert.equal(r.total, 4000)
      assert.equal(r.humans, 2000 - r.human_losses + r.returns)
      assert(r.treated_patients <= r.observed_patients)
      const groups = Object.entries(r.behaviour)
      const total = key => sum(Object.values(r.behaviour), key)
      assert.equal(total('actor_steps'), 4000 * 14400 * r.day)
      assert.equal(total('opening_ap') + total('earned_ap'), total('spent_ap') + total('unused_ap'))
      assert.equal(total('xp'), r.xp_earned)
      const human = groups.filter(([k]) => k.endsWith('/survivor'))
      const count = k => sum(human.map(([,g]) => g), k)
      assert.equal(count('actors'), r.humans)
      assert.equal(count('deaths'), r.human_losses)
      assert.equal(count('xp_attack'), r.human_xp.attack ?? 0)
      assert.equal(count('xp_heal'), r.human_xp.heal ?? 0)
      assert.equal(count('heals'), r.human_actions.heal ?? 0)
      assert.equal(count('heals'), count('survivor_care') + count('self_care') + count('zombie_care'))
      assert.equal(count('zombie_heal_xp'), count('zombie_care') * 5)
      assert(count('xp_heal') <= 5 * (count('heals') - count('self_care')))
      assert(count('kit_shortage') <= count('first_aid_need'))
      assert(count('followup_kits') <= Math.min(count('zombie_care'), count('whack_wounds')))
      assert(count('whack_wounds') + count('whack_kills') <= count('whacks'))
      if (stage !== 'B4') assert.equal(count('whacks'), 0)
      if (stage === 'B3') {
        const ref = b3.find(v => match(v) && v.day === r.day)
        assert.equal(count('xp_heal'), ref.healing)
        assert.equal(count('xp_attack'), ref.combat)
        assert.equal(count('attacks'), ref.attacks)
        assert.equal(count('xp'), ref.xp)
        assert.equal(r.human_losses, ref.deaths)
      } else {
        assert.equal(r.whack_n_fak, stage === 'B4')
        if (r.day === 2) assert.match(r.save_sha256, /^[0-9a-f]{64}$/)
        if (!r.day) assert.equal(r.rng, runs.find(v => match(v) && v.stage === 'B3' && !v.day).rng)
      }
      if (r.day !== 2) continue
      pair.push({
        ...Object.fromEntries(['heals','self_care','survivor_care','zombie_care','cures','hp_restored',
          'xp_heal','xp_attack','xp','whacks','whack_wounds','whack_kills','whack_xp','followup_kits',
          'kit_shortage','first_aid_need','found_first_aid_kit','deaths','actors'].map(k => [k,count(k)])),
        patients:r.observed_patients, treated:r.treated_patients,
        medicalDeaths:sum(human.filter(([k]) => /^(Doctor|Medic)\//.test(k)).map(([,g]) => g), 'deaths')
      })
    }
  }
  const row = {mode, stage, ...Object.fromEntries(Object.keys(pair[0]).map(k => [k,sum(pair,k)]))}
  row.perKit = (row.xp_heal / row.heals).toFixed(2)
  row.coverage = (100 * row.treated / row.patients).toFixed(1)
  row.shortage = (100 * row.kit_shortage / row.first_aid_need).toFixed(1)
  results.push(row)
}
if (args.length) writeFileSync(file, runs.map(r => JSON.stringify(r)).join('\n') + '\n')
else {
  const times = read(report('b4-performance'))
  assert.equal(times.length, 4)
  for (const mode of modes) for (const enabled of [true, false]) {
    const t = times.find(t => t.simulation_mode === mode && t.whack_n_fak === enabled)
    const r = runs.find(r => r.stage === (enabled ? 'B4' : 'care') && r.mode === mode && r.day === 1 && r.seed === 4815)
    for (const k of ['actions','rng','planner_calls','routes']) assert.equal(t[k], r[k])
    assert.equal(t.steps, 14400)
    assert(t.cpu_s > 0 && t.final.index_ok)
  }
}
for (const row of results) console.log(JSON.stringify(row))
