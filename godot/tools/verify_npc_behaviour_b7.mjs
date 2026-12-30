// Run with no arguments to check the published evidence. For fresh runs
// see the command order in docs/npc-behaviour-baseline.md.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { globSync, readFileSync, writeFileSync } from 'node:fs'
import { resolve } from 'node:path'

const report = name => new URL('../reports/npc-behaviour-' + name + '.jsonl', import.meta.url)
const read = path => readFileSync(path, 'utf8').split(/\r?\n/).filter(l => l.startsWith('{')).map(JSON.parse)
const write = (name, rows) => writeFileSync(report('b7-' + name), rows.map(r => JSON.stringify(r)).join('\n') + '\n')
const sum = (rows, key) => rows.reduce((n,r) => n + (r[key] ?? 0), 0)
const args = process.argv.slice(2)
const stages = ['Stage 10', 'B6', 'B7']
const modes = ['LEGACY', 'HYBRID']
assert([0,9].includes(args.length))
const reference = read(report('b6-verification-campaigns'))
const controls = read(report('b0-opportunities'))
if (args.length) {
  const original = read(args[3])
  for (const r of original) for (const g of Object.values(r.behaviour)) delete g.kit_shortage
  assert.deepEqual(original, controls)
}
const opportunities = read(args[4] ?? report('b7-opportunities'))
const prior = read(report('b6-opportunities'))
assert.equal(opportunities.length,210)
for (const [i,r] of opportunities.entries()) {
  for (const key of ['schedule','seed','case']) assert.equal(r[key],controls[i][key])
  assert.equal(r.policy,'REVISED')
  if (r.schedule === 'ACTIVE') assert.deepEqual({...r,schedule:'LEGACY'},opportunities[i-1])
  if (r.case === 'remembered_patient') assert(r.inside && r.injections === 1)
  if (r.case === 'funded') {
    assert(r.purchases === 2 && r.xp_left === 0 && r.strength >= 9)
    assert.equal(sum(Object.values(r.behaviour),'funded_construction'),1)
  } else assert.deepEqual(r,prior[i])
}

function campaign(path,stage) {
  const saves = new Map()
  for (let i=0; i<4; i++) {
    const cwd = resolve(path).replace(/\.jsonl$/, '') + '_' + i
    const files = globSync('**/campaign.json',{cwd})
    assert.equal(files.length,1)
    const raw = readFileSync(resolve(cwd,files[0]))
    saves.set(createHash('sha256').update(raw).digest('hex'),JSON.parse(raw).actors.slice(1))
  }
  return read(path).map(r => {
    const groups = Object.values(r.behaviour)
    const humans = Object.entries(r.behaviour).filter(([k]) => k.endsWith('/survivor')).map(([,g]) => g)
    assert.equal(sum(groups,'actor_steps'),14400 * r.total * r.day)
    assert.equal(sum(groups,'opening_ap') + sum(groups,'earned_ap'),sum(groups,'spent_ap') + sum(groups,'unused_ap'))
    assert.equal(sum(groups,'xp'),r.xp_earned)
    assert.equal(sum(humans,'xp'),Object.values(r.human_xp).reduce((n,xp) => n+xp,0))
    assert.equal(sum(groups,'found_syringe') + sum(groups,'made_syringe'),
      sum(groups,'retained_syringe') + sum(groups,'dropped_syringe') + r.injections)
    if (r.day === 7) {
      const actors = saves.get(r.save_sha256)
      assert.equal(actors.length,r.total)
      const standing = actors.filter(a => a.human && !a.down)
      const shelters = list => new Set(list.filter(a => a.inside).map(a => [a.x,a.y].join(','))).size
      assert.equal(standing.length,r.humans)
      assert.equal(sum(standing,'xp'),r.training.unspent)
      assert.equal(shelters(standing),r.training.shelters)
      assert.equal(shelters(standing.filter(a => a.human_skills.includes('construction'))),r.training.covered)
      // Each of the eight natural Malton survivor occupations starts with
      // one skill. Appended skills retain their order through form changes.
      const starters = actors.filter(a => a.original_human)
      assert.equal(starters.length,2000)
      const firstByJob = {}
      for (const a of starters) {
        const first = a.human_skills[1]
        if (!first) continue
        const job = firstByJob[a.job] ??= {}
        job[first] = (job[first] ?? 0) + 1
      }
      r.training.first_by_job = firstByJob
      r.training.mobile_builders = standing.filter(a => a.human_skills.includes('construction') &&
        a.human_skills.includes('free_running')).length
      r.training.multiple = starters.filter(a => a.human_skills.length > 2).length
      if (stage === 'B7' && r.mode === 'HYBRID') {
        const techs = actors.filter(a => a.human_skills.includes('lab_experience'))
        r.training.max_tech_balance = Math.max(0,...techs.map(a => a.xp))
        r.training.tech_extra_purchases = techs.filter(a => a.human_skills.length > 2 || a.zombie_skills.length).length
      }
    }
    const fields = ['mode','seed','map','policy','day','total','humans','human_losses','returns','injections',
      'technicians','constructors','training','human_skills','zombie_skills','skills','cohort','human_xp',
      'walls','necrotech','revival','actions','routes','rng','save_sha256']
    return {stage,...Object.fromEntries(fields.map(k => [k,r[k]])),earned:sum(humans,'xp'),
      funded_died:sum(humans,'funded_died'),funded_bought:sum(humans,'funded_bought'),delay_steps:sum(humans,'delay_steps')}
  })
}

const rows = args.length ? stages.flatMap((stage,i) => campaign(args[i],stage)) : read(report('b7-campaigns'))
const times = args.length ? args.slice(5).flatMap((path,i) => read(path).map(t => ({stage:i<2?'B6':'B7',...t})))
  : read(report('b7-performance'))
assert.equal(rows.length,96)
assert.equal(times.length,4)
for (const mode of modes) for (const stage of stages) {
  const runs = rows.filter(r => r.mode === mode && r.stage === stage)
  for (const seed of [4815,23]) {
    const run = runs.filter(r => r.seed === seed)
    assert.deepEqual(run.map(r => r.day),[0,1,2,3,4,5,6,7])
    for (const r of run) {
      assert.equal(r.policy,stage === 'Stage 10' ? 'ORIGINAL' : 'REVISED')
      assert.equal(r.total,4000)
      assert.equal(r.humans,2000-r.human_losses+r.returns)
      assert.equal(r.constructors,r.training.builders)
      assert(r.training.covered <= Math.min(r.training.shelters,r.training.builders))
      assert.equal(Object.values(r.training.first_skills).reduce((a,b)=>a+b,0),r.cohort.buyers ?? 0)
      assert((r.cohort.buyers ?? 0) <= r.human_skills)
      assert(r.training.first_steps <= (r.cohort.buyers ?? 0)*r.day*14400)
    }
    const training = run[7].training
    const bySkill = {}
    for (const job of Object.values(training.first_by_job))
      for (const [skill,n] of Object.entries(job)) bySkill[skill] = (bySkill[skill] ?? 0) + n
    assert.deepEqual(bySkill,training.first_skills)
    assert(training.mobile_builders <= training.builders)
    if (stage !== 'B7') assert.equal(run[7].save_sha256,
      reference.find(r => r.stage === stage && r.mode === mode && r.seed === seed).save_sha256)
    if (seed === 4815 && stage !== 'Stage 10') {
      const t = times.find(t => t.stage === stage && t.simulation_mode === mode)
      assert(t.cpu_s > 0 && t.steps === 14400 && t.final.index_ok && t.policy === 'REVISED')
      for (const k of ['actions','routes','rng']) assert.equal(String(t[k]),String(run[1][k]))
    }
  }
  const endpoints = runs.filter(r => r.day === 7)
  const training = endpoints.map(r => r.training)
  const skills = {}
  for (const t of training) for (const [skill,n] of Object.entries(t.first_skills)) skills[skill] = (skills[skill] ?? 0)+n
  const buyers = sum(endpoints.map(r => r.cohort),'buyers')
  console.log(mode,stage,JSON.stringify({buyers,meanDays:sum(training,'first_steps')/14400/buyers,skills,
    unspent:sum(training,'unspent'),funded:sum(training,'funded'),builders:sum(training,'builders'),
    covered:sum(training,'covered'),shelters:sum(training,'shelters'),standing:sum(endpoints,'humans'),
    mobile:sum(training,'mobile_builders'),multiple:sum(training,'multiple'),
    losses:sum(endpoints,'human_losses'),injections:sum(endpoints,'injections'),earned:sum(endpoints,'earned'),
    fundedDeaths:sum(endpoints,'funded_died'),delayMinutes:sum(endpoints,'delay_steps')/10/sum(endpoints,'funded_bought')}))
}
if (args.length) {
  write('campaigns',rows)
  write('performance',times)
  write('opportunities',opportunities)
}
