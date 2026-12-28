// Recheck archived results or build them from two campaign batches, two
// opportunity logs and four single-day timings. See npc-behaviour-baseline.md.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { globSync, readFileSync, writeFileSync } from 'node:fs'
import { resolve } from 'node:path'

const report = name => new URL('../reports/npc-behaviour-' + name + '.jsonl', import.meta.url)
const read = path => readFileSync(path, 'utf8').split(/\r?\n/).filter(l => l.startsWith('{')).map(JSON.parse)
const write = (name, rows) => writeFileSync(report('b5-' + name), rows.map(r => JSON.stringify(r)).join('\n') + '\n')
const sum = (rows, key) => rows.reduce((n,r) => n + (r[key] ?? 0), 0)
const stages = ['B4','B5']
const args = process.argv.slice(2)
assert([0,8].includes(args.length))
const [b4,b5,original,revised,...days] = args
const controls = read(report('b0-opportunities'))
if (original) {
  const replay = read(original)
  for (const r of replay) for (const g of Object.values(r.behaviour)) delete g.kit_shortage
  assert.deepEqual(replay, controls)
}
const trials = read(revised ?? report('b5-opportunities'))
assert.equal(trials.length, 210)
for (const [i, r] of trials.entries()) {
  const key = v => [v.seed,v.case,v.schedule]
  assert.deepEqual(key(r), key(controls[i]))
  assert.equal(r.policy, 'REVISED')
  if (r.schedule === 'ACTIVE') assert.deepEqual({...r,schedule:'LEGACY'}, trials[i-1])
  if (r.case === 'remembered_patient') assert(!r.commands.leave && !r.injections)
  if (r.case === 'sample') assert(r.commands.extract === 1 && r.inside && r.xp_left === 4)
  if (r.case.startsWith('lab_')) assert(r.commands.search >= 8 && !r.commands.manufacture)
}

// Keep the raw daily counters used here. Verify endpoint stock directly
// against the saved inventories and attach knowledge counts by identity.
function campaign(path, stage) {
  const rows = read(path)
  const saves = new Map()
  const stem = resolve(path).replace(/\.jsonl$/, '')
  for (let i=0; i<4; i++) {
    const cwd = stem+'_'+i
    const files = globSync('**/campaign.json', {cwd})
    assert.equal(files.length,1)
    const data = readFileSync(resolve(cwd,files[0]))
    const people = JSON.parse(data).actors.filter(a => a.id && a.human && !a.down && a.human_skills.includes('lab_experience'))
    saves.set(createHash('sha256').update(data).digest('hex'), people)
  }
  return rows.map(r => {
    const groups = Object.values(r.behaviour)
    const survivors = Object.entries(r.behaviour).filter(([k]) => k.endsWith('/survivor')).map(([,g]) => g)
    assert.equal(sum(groups,'actor_steps'), r.total * 14400 * r.day)
    assert.equal(sum(groups,'opening_ap') + sum(groups,'earned_ap'), sum(groups,'spent_ap') + sum(groups,'unused_ap'))
    assert.equal(sum(groups,'xp'), r.xp_earned)
    assert.equal(sum(survivors,'actors'), r.humans)
    assert.equal(sum(survivors,'technicians'), r.technicians)
    const n = r.necrotech
    if (r.day === 7) {
      const people = saves.get(r.save_sha256)
      const stock = people.map(a => a.inventory.filter(i => i.kind === 'syringe').length)
      assert.equal(people.length, n.standing_techs ?? 0)
      assert.equal(stock.reduce((a,b) => a+b,0), n.syringes ?? 0)
      assert.equal(stock.filter(x => x>=3).length, n.at_least_three ?? 0)
      assert.equal(stock.filter(x => x>=8).length, n.at_least_eight ?? 0)
      n.known_lab = people.filter(a => a.npc_known_clinics?.length).length
    }
    const keys = ['map','total','seed','mode','policy','whack_n_fak','day','humans','human_losses','returns',
      'injections','technicians','skills','cohort','human_xp','medicine','standing_inventory','necrotech',
      'rng','actions','planner_calls','routes','save_sha256']
    return {stage,...Object.fromEntries(keys.map(k => [k,r[k]])),human_earned:sum(survivors,'xp'),
      made:sum(survivors,'made_syringe'),consumed:sum(survivors,'syringes_consumed')}
  })
}

const rows = b5 ? [b4,b5].flatMap((p,i) => campaign(p,stages[i])) : read(report('b5-campaigns'))
const times = b5 ? days.flatMap((p,i) => read(p).map(t => ({stage:stages[Math.floor(i/2)],...t}))) : read(report('b5-performance'))
const archive = read(report('b4-performance'))
assert.equal(rows.length,64)
assert.equal(times.length,4)
for (const mode of ['LEGACY','HYBRID']) for (const stage of stages) {
  const pair = []
  const time = times.find(t => t.simulation_mode === mode && t.stage === stage)
  assert(time.cpu_s > 0 && time.steps === 14400 && time.final.index_ok && time.policy === 'REVISED')
  if (stage === 'B4') assert.equal(time.save_sha256, archive.find(t => t.simulation_mode === mode && t.whack_n_fak).save_sha256)
  for (const seed of [4815,23]) {
    const match = r => r.mode === mode && r.seed === seed
    const week = rows.filter(r => match(r) && r.stage === stage)
    assert.deepEqual(week.map(r => r.day), [0,1,2,3,4,5,6,7])
    assert.equal(week[0].rng,rows.find(r => match(r) && !r.day).rng)
    for (const r of week) {
      const n = r.necrotech
      assert(r.map === 'malton' && r.total === 4000 && r.policy === 'REVISED' && r.whack_n_fak)
      assert.equal(r.humans,2000 - r.human_losses + r.returns)
      assert.equal(n.starters,r.medicine.assistants)
      assert.equal(n.starters,n.scanner_carriers)
      assert.equal(n.standing_techs ?? 0,r.technicians)
      assert.equal(n.searches ?? 0,r.medicine.trained_lab_search ?? 0)
      assert((n.found ?? 0) <= (n.searches ?? 0))
      assert((n.qualified_before_death ?? 0) <= (n.qualified ?? 0))
      assert((n.qualified ?? 0) <= (r.skills.lab_experience ?? 0))
      assert((n.empty_steps ?? 0) <= (n.tech_steps ?? 0))
      assert.equal(r.consumed,r.injections)
      if (seed === 4815 && r.day === 1) for (const k of ['rng','actions','planner_calls','routes']) assert.equal(r[k],time[k])
    }
    const r = week.at(-1)
    assert.match(r.save_sha256,/^[0-9a-f]{64}$/)
    pair.push({...r.necrotech, purchases:r.skills.lab_experience, funded:r.cohort.lab_funded,
      carriers:r.standing_inventory.stocked, dna:r.human_xp.extract, losses:r.human_losses,
      humanXP:r.human_earned, made:r.made, injections:r.injections, returns:r.returns})
  }
  const keys = new Set(pair.flatMap(r => Object.keys(r)))
  const totals = Object.fromEntries([...keys].map(k => [k,sum(pair,k)]))
  console.log(JSON.stringify({mode,stage,...totals,cpu:time.cpu_s,
    perTech:totals.syringes/totals.standing_techs, cost:totals.search_ap/totals.found,
    emptyShare:totals.empty_steps/totals.tech_steps, delay:totals.purchase_delay_steps/10/totals.qualified}))
}
if (b5) {
  write('campaigns',rows)
  write('performance',times)
  write('opportunities',trials)
}
