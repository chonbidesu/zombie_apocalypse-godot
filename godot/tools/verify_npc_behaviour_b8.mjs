// With no arguments verify the published comparison. See the B8 baseline
// for the order of raw campaigns, opportunities and isolated timings.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { globSync, readFileSync, writeFileSync } from 'node:fs'
import { resolve } from 'node:path'

const report = name => new URL('../reports/npc-behaviour-' + name + '.jsonl', import.meta.url)
const read = path => readFileSync(path, 'utf8').split(/\r?\n/).filter(l => l.startsWith('{')).map(JSON.parse)
const write = (name, rows) => writeFileSync(report('b8-' + name), rows.map(r => JSON.stringify(r)).join('\n') + '\n')
const sum = (rows, key) => rows.reduce((n, r) => n + (r[key] ?? 0), 0)
const pick = (r, keys) => Object.fromEntries(keys.map(k => [k, r[k]]))
const args = process.argv.slice(2)
assert([0, 8].includes(args.length))
const prior = read(report('b7-campaigns')).filter(r => r.stage === 'B7')
const controls = read(report('b0-opportunities'))
const shelters = read(report('b8-shelters'))
assert.equal(shelters.length, 14)
for (const mode of ['legacy','active','neighbourhood','strategic']) {
  const sample = scenario => shelters.find(s => s.mode === mode && s.scenario === scenario)
  const pipe = sample('pipe')
  assert(pipe.searches && pipe.starts > 0 && pipe.starts < pipe.trials)
  const lab = sample('lab')
  assert(lab.powered && lab.strength === 10 && lab.commands.repair === 1)
  if (['legacy','active'].includes(mode)) continue
  const defence = sample('green_defence').suburb
  assert(defence.vsb_entries === 1 && defence.connected_refuges === 1 && defence.held_safehouses === 2)
  const collapse = sample('collapse')
  assert(collapse.commands.ransack === 5 && collapse.suburb.ruins === 1 && !collapse.suburb.survivors)
  const restored = sample('survivor_reclamation').suburb
  assert(restored.functional_labs && restored.functional_hospitals && restored.powered_resources)
}
if (args.length) {
  const original = read(args[2])
  for (const r of original) for (const g of Object.values(r.behaviour)) delete g.kit_shortage
  assert.deepEqual(original, controls)
}
const opportunities = read(args[3] ?? report('b8-opportunities'))
const last = read(report('b7-opportunities'))
assert.equal(opportunities.length, 210)
for (const [i, r] of opportunities.entries()) {
  for (const key of ['schedule', 'seed', 'case']) assert.equal(r[key], controls[i][key])
  assert.equal(r.policy, 'REVISED')
  if (r.schedule === 'ACTIVE') assert.deepEqual({...r, schedule:'LEGACY'}, opportunities[i-1])
  if (r.case === 'remembered_patient') assert(r.inside && r.injections === 1)
  if (r.case === 'pipe') assert.equal(r.strength, 1)
  if (['builder', 'funded'].includes(r.case)) assert.equal(r.strength, 10)
  else assert.deepEqual(r, last[i])
}

function campaign(path, stage) {
  const saves = new Map()
  for (let i=0; i<4; i++) {
    const cwd = resolve(path).replace(/\.jsonl$/, '') + '_' + i
    const files = globSync('**/campaign.json', {cwd})
    assert.equal(files.length, 1)
    const raw = readFileSync(resolve(cwd, files[0]))
    saves.set(createHash('sha256').update(raw).digest('hex'), JSON.parse(raw))
  }
  return read(path).map(r => {
    const groups = Object.values(r.behaviour)
    const humans = Object.entries(r.behaviour).filter(([k]) => k.endsWith('/survivor')).map(([,g]) => g)
    assert.equal(sum(groups,'actor_steps'), 14400 * r.total * r.day)
    assert.equal(sum(groups,'opening_ap') + sum(groups,'earned_ap'), sum(groups,'spent_ap') + sum(groups,'unused_ap'))
    assert.equal(sum(groups,'xp'), r.xp_earned)
    assert.equal(sum(humans,'xp'), Object.values(r.human_xp).reduce((n,xp) => n+xp, 0))
    if (r.day === 7) {
      const {actors, blocks} = saves.get(r.save_sha256)
      const living = actors.slice(1).filter(a => a.human && !a.down)
      assert.equal(living.length, r.humans)
      const rooms = new Map()
      for (const a of living.filter(a => a.inside)) {
        const id = a.y * 100 + a.x
        rooms.set(id, (rooms.get(id) ?? 0) + 1)
      }
      assert.equal(rooms.size, r.training.shelters)
      assert.equal([...rooms.keys()].filter(id => blocks[id].barricade > 0).length, r.defence.held_walls)
      assert.equal([...rooms.values()].filter(n => n > 1).reduce((n,x) => n+x,0), r.defence.sharing)
      assert.equal(living.filter(a => a.human_skills.includes('construction')).length, r.constructors)
    }
    const fields = ['mode','seed','map','policy','day','total','humans','human_losses','returns','injections',
      'constructors','running_constructors','equipped_constructors','training','survivors_inside',
      'human_xp','human_skills','walls','defence','barricades','accessible_safehouses','held_safehouses',
      'connected_refuges','vsb_entries','functional_hospitals','functional_labs','powered_resources',
      'ruins','classes','collapses','recoveries','actions','routes','rng','save_sha256']
    return {stage, ...pick(r, fields), earned:sum(humans,'xp'), search_ap:sum(humans,'ap_search'),
      build_ap:sum(humans,'ap_barricade'), fight_ap:sum(humans,'ap_fight'), spent:sum(humans,'spent_ap'),
      travel_ap:sum(humans,'ap_travel'), outside_deaths:sum(humans,'outside_deaths')}
  })
}

const rows = args.length ? [...campaign(args[0],'B7'), ...campaign(args[1],'B8')] : read(report('b8-campaigns'))
const times = args.length ? args.slice(4).flatMap((p,i) => read(p).map(t => ({stage:i<2?'B7':'B8',...t})))
  : read(report('b8-performance'))
assert.equal(rows.length, 64)
assert.equal(times.length, 4)
for (const mode of ['LEGACY','HYBRID']) for (const stage of ['B7','B8']) {
  const runs = rows.filter(r => r.mode === mode && r.stage === stage)
  for (const seed of [4815,23]) {
    const run = runs.filter(r => r.seed === seed)
    assert.deepEqual(run.map(r => r.day), [0,1,2,3,4,5,6,7])
    let exposure = 0
    for (const r of run) {
      const w = r.walls, d = r.defence
      const starts = (w.pipe_start ?? 0) + (w.builder_start ?? 0)
      assert.equal(r.policy,'REVISED')
      assert.equal(r.map,'malton')
      assert.equal(r.total,4000)
      assert.equal(r.humans,2000-r.human_losses+r.returns)
      assert.equal(r.constructors,r.training.builders)
      assert.equal(starts - (w.lost ?? 0),r.barricades.slice(1).reduce((n,x) => n+x,0))
      assert(d.held_walls <= starts - (w.lost ?? 0) && d.unique_sites <= starts && d.day_holds <= starts)
      assert(r.held_safehouses <= r.accessible_safehouses && r.held_safehouses <= r.training.shelters)
      assert(r.running_constructors <= r.constructors && r.equipped_constructors <= r.constructors)
      assert(r.training.covered <= r.constructors && r.recoveries <= r.collapses)
      assert(d.sharing <= r.survivors_inside && d.builder_suburbs <= r.constructors)
      assert(d.lost_steps + d.open_steps >= exposure)
      exposure = d.lost_steps + d.open_steps
      assert(d.reinforced_steps <= exposure && d.day_holds * 14400 <= exposure)
      if (stage === 'B7') {
        const ref = prior.find(p => p.mode === mode && p.seed === seed && p.day === r.day)
        for (const k of ['walls','rng','actions','save_sha256']) assert.deepEqual(r[k],ref[k])
      }
    }
    if (seed === 4815) {
      const t = times.find(t => t.stage === stage && t.simulation_mode === mode)
      assert(t.cpu_s > 0 && t.steps === 14400 && t.final.index_ok && t.policy === 'REVISED')
      for (const k of ['actions','routes','rng']) assert.equal(String(t[k]),String(run[1][k]))
    }
  }
  for (const day of [1,7]) {
    const pair = runs.filter(r => r.day === day)
    const flat = pair.map(r => ({...r, ...r.walls, ...r.defence, ...r.training}))
    const totals = Object.fromEntries(Object.keys({...flat[0],...flat[1]}).filter(k =>
      !['seed','day'].includes(k) && typeof (flat[0][k] ?? flat[1][k]) === 'number')
      .map(k => [k,sum(flat,k)]))
    totals.starts = sum(flat,'builder_start') + sum(flat,'pipe_start')
    totals.reinforcements = sum(flat,'builder_success') - sum(flat,'builder_start')
    totals.retained = totals.starts - sum(flat,'lost')
    totals.siteDays = (totals.lost_steps + totals.open_steps)/14400
    totals.strongDays = totals.reinforced_steps/14400
    totals.meanLostHours = totals.lost_steps / (600 * totals.lost)
    totals.meanOpenHours = totals.open_steps / (600 * totals.retained)
    console.log(mode,stage,day,JSON.stringify(totals))
  }
}
if (args.length) {
  write('campaigns',rows)
  write('performance',times)
  write('opportunities',opportunities)
}
