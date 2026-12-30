// Recheck the retained runs, or import matched campaign, opportunity and CPU logs.
// Command order and metric definitions are in docs/npc-behaviour-baseline.md.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { globSync, readFileSync, writeFileSync } from 'node:fs'
import { resolve } from 'node:path'

const report = name => new URL('../reports/npc-behaviour-' + name + '.jsonl', import.meta.url)
const read = path => readFileSync(path, 'utf8').split(/\r?\n/).filter(l => l.startsWith('{')).map(JSON.parse)
const write = (name, rows) => writeFileSync(report('b6-' + name), rows.map(r => JSON.stringify(r)).join('\n') + '\n')
const sum = (rows, key) => rows.reduce((n,r) => n + (r[key] ?? 0), 0)
const stages = ['B5','B6']
const args = process.argv.slice(2)
// Keep the published B5/B6 comparison intact when checking the memory fixes.
const replayWeeks = args[0] === '--replay' ? args.slice(1,3) : null
assert(replayWeeks ? args.length === 5 : [0,8].includes(args.length))
const [b5,b6,original,revised,...days] = replayWeeks ? [null,null,...args.slice(3)] : args
const controls = read(report('b0-opportunities'))
if (original) {
  const replay = read(original)
  for (const r of replay) for (const g of Object.values(r.behaviour)) delete g.kit_shortage
  assert.deepEqual(replay, controls)
}
const trials = read(revised ?? report('b6-opportunities'))
if (replayWeeks) assert.deepEqual(trials,read(report('b6-opportunities')))
assert.equal(trials.length, 210)
for (const [i,r] of trials.entries()) {
  const key = v => [v.seed,v.case,v.schedule]
  assert.deepEqual(key(r),key(controls[i]))
  assert.equal(r.policy, 'REVISED')
  if (r.schedule === 'ACTIVE') assert.deepEqual({...r,schedule:'LEGACY'},trials[i-1])
  if (r.case === 'remembered_patient') {
    assert.equal(controls[i].injections,0)
    assert.equal(r.injections,1)
    assert.equal(r.commands.move,6)
    assert.equal(r.commands.extract,1)
    assert(r.first_min.leave < r.first_min.extract && r.first_min.extract < r.first_min.revive)
    assert(r.inside && r.first_min.enter > r.first_min.revive)
  }
}

// Keep cohort flows separate from stocks, repeated visits and patient episodes.
const flows = ['tech_marker_arrivals','seeker_marker_arrivals','found_syringe','made_syringe',
  'syringes_consumed','marker_injections','patient_stands','patient_safe','awaiting_safety','died_before_safe']
function campaign(path,stage) {
  const saves = new Map()
  for (let i=0; i<4; i++) {
    const cwd = resolve(path).replace(/\.jsonl$/, '')+'_'+i
    const files = globSync('**/campaign.json',{cwd})
    assert.equal(files.length,1)
    const raw = readFileSync(resolve(cwd,files[0]))
    saves.set(createHash('sha256').update(raw).digest('hex'),JSON.parse(raw).actors.slice(1))
  }
  return read(path).map(r => {
    const groups = Object.values(r.behaviour)
    assert.equal(sum(groups,'actor_steps'),14400 * r.total * r.day)
    assert.equal(sum(groups,'opening_ap') + sum(groups,'earned_ap'),sum(groups,'spent_ap') + sum(groups,'unused_ap'))
    assert.equal(sum(groups,'xp'),r.xp_earned)
    // These campaigns open without syringes and the player makes no transfers.
    // Include stock on downed actors and zombies when reconciling consumption.
    if (replayWeeks) assert.equal(sum(groups,'found_syringe') + sum(groups,'made_syringe'),
      sum(groups,'retained_syringe') + sum(groups,'dropped_syringe') + r.injections)
    if (r.day === 7) {
      const actors = saves.get(r.save_sha256)
      assert(actors,`No matching final save for ${stage} ${r.mode} ${r.seed}`)
      assert.equal(actors.length,r.total)
      assert.equal(actors.filter(a => a.human && !a.down).length,r.humans)
      assert.equal(actors.filter(a => a.human && a.down).length,r.revivifying)
      if (replayWeeks) assert.equal(actors.flatMap(a => a.inventory).filter(x => x.kind === 'syringe').length,
        sum(groups,'retained_syringe'))
      const techs = actors.filter(a => a.human && !a.down && a.human_skills.includes('lab_experience'))
      assert.equal(techs.length,r.technicians)
      assert.equal(techs.flatMap(a => a.inventory).filter(x => x.kind === 'syringe').length,r.necrotech.syringes ?? 0)
      if (stage === 'B6') assert.equal(actors.filter(a => !a.human && a.wants_revive).length,r.revival.waiting ?? 0)
    }
    const fields = ['map','mode','seed','policy','whack_n_fak','day','total','humans','human_losses','seeking',
      'downed','revivifying','technicians','injections','returns','necrotech','revival','rng','actions','planner_calls','routes','save_sha256']
    return {stage,...Object.fromEntries(fields.map(k => [k,r[k]])),funded:r.cohort.lab_funded ?? 0,
      purchases:r.skills.lab_experience ?? 0,stocked:r.standing_inventory.stocked ?? 0,
      ...Object.fromEntries(flows.map(k => [k,sum(groups,k)]))}
  })
}

const rows = b6 ? [b5,b6].flatMap((p,i) => campaign(p,stages[i])) : read(report('b6-campaigns'))
const times = b6 ? days.flatMap((p,i) => read(p).map(t => ({stage:stages[Math.floor(i/2)],...t}))) : read(report('b6-performance'))
const reference = read(report('b0-campaigns')).filter(r => r.map === 'malton' && r.day === 7)
const prior = read(report('b5-campaigns')).filter(r => r.stage === 'B5')
assert.equal(reference.length,4)
assert.equal(rows.length,64)
assert.equal(times.length,4)
for (const mode of ['LEGACY','HYBRID']) {
  const originalWeeks = reference.filter(r => r.mode === mode)
  assert.equal(sum(originalWeeks,'injections'),0)
  assert.equal(sum(originalWeeks.flatMap(r => Object.values(r.behaviour)),'tech_marker_arrivals'),0)
  for (const stage of stages) {
    const time = times.find(t => t.simulation_mode === mode && t.stage === stage)
    assert(time.cpu_s > 0 && time.steps === 14400 && time.final.index_ok && time.policy === 'REVISED')
    if (stage === 'B6') assert.equal(time.save_sha256,times.find(t => t.simulation_mode === mode && t.stage === 'B5').save_sha256)
    const pair = []
    for (const seed of [4815,23]) {
      const match = r => r.mode === mode && r.seed === seed
      const week = rows.filter(r => match(r) && r.stage === stage)
      assert.deepEqual(week.map(r => r.day),[0,1,2,3,4,5,6,7])
      assert.equal(week[0].rng,prior.find(r => match(r) && r.day === 0).rng)
      for (const r of week) {
        assert(r.map === 'malton' && r.total === 4000 && r.policy === 'REVISED' && r.whack_n_fak)
        assert.equal(r.humans,2000 - r.human_losses + r.returns)
        assert.equal(r.technicians,r.necrotech.standing_techs ?? 0)
        assert.equal(r.necrotech.starters,r.necrotech.scanner_carriers)
        assert.equal(r.syringes_consumed,r.injections)
        assert.equal(r.patient_stands,r.returns)
        assert.equal(r.returns + r.revivifying,r.injections)
        assert.equal(r.patient_safe + r.awaiting_safety + r.died_before_safe,r.injections)
        if (stage === 'B6') {
          const f = r.revival
          assert.equal((f.still_standing ?? 0) + (f.redied ?? 0),r.returns)
          assert.equal((f.waits_served ?? 0) + (f.waiting ?? 0),f.new_waits ?? 0)
          assert((f.delivered ?? 0) <= r.marker_injections)
          assert((f.arrivals ?? 0) <= (f.departures ?? 0))
          assert((f.reentries ?? 0) <= (f.departures ?? 0))
          assert((f.survived_day ?? 0) <= (f.followed_day ?? 0) && (f.followed_day ?? 0) <= r.returns)
        } else {
          const control = prior.find(v => match(v) && v.day === r.day)
          for (const k of ['actions','rng','injections','returns','save_sha256']) assert.equal(r[k],control[k])
        }
        if (seed === 4815 && r.day === 1) for (const k of ['rng','actions','planner_calls','routes']) assert.equal(r[k],time[k])
      }
      const end = week.at(-1)
      assert.match(end.save_sha256,/^[0-9a-f]{64}$/)
      pair.push({...end,...end.necrotech,...end.revival})
    }
    const keys = new Set(pair.flatMap(r => Object.keys(r).filter(k => typeof r[k] === 'number')))
    keys.delete('seed')
    keys.delete('day')
    const totals = Object.fromEntries([...keys].map(k => [k,sum(pair,k)]))
    console.log(JSON.stringify({mode,stage,seeds:[4815,23],daysPerSeed:7,...totals,cpu:time.cpu_s}))
  }
}
if (b6) {
  write('campaigns',rows)
  write('performance',times)
  write('opportunities',trials)
}

if (replayWeeks) {
  const stage10 = read(new URL('../reports/world-simulation-stage-10-campaigns.jsonl',import.meta.url))
    .filter(r => r.map === 'malton')
  const endpoints = []
  for (const [index,path] of replayWeeks.entries()) {
    const policy = index ? 'REVISED' : 'ORIGINAL'
    const expected = index ? rows.filter(r => r.stage === 'B6') : stage10
    const actual = campaign(path, index ? 'B6' : 'Stage 10')
    assert.equal(actual.length,32)
    assert.equal(expected.length,32)
    for (const ref of expected) {
      const r = actual.find(v => v.mode === ref.mode && v.seed === ref.seed && v.day === ref.day)
      assert(r,`Missing ${policy} ${ref.mode} ${ref.seed} day ${ref.day}`)
      assert.equal(r.policy,policy)
      // B6 saves carry updated service observations. Compare every archived
      // funnel counter, including waits, censored stands and 24-hour outcomes.
      const keys = index ? Object.keys(ref).filter(k => k !== 'save_sha256') :
        ['actions','planner_calls','routes','rng','humans','human_losses','injections','returns','save_sha256']
      for (const k of keys) assert.deepEqual(r[k],ref[k],`${r.mode} ${r.seed} day ${r.day} ${k}`)
      if (r.day === 7) endpoints.push(r)
    }
  }
  write('verification-campaigns',endpoints)
  console.log('Matched 64 daily observations and 420 trials. Checked eight final saves.')
}
