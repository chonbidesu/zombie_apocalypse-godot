// Run with no arguments to check the archive, or supply the three raw
// campaign summaries, B9 timing JSONL and both B9 opportunity matrices.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { globSync, readFileSync, writeFileSync } from 'node:fs'
import { resolve } from 'node:path'

const report = name => new URL('../reports/npc-behaviour-' + name + '.jsonl', import.meta.url)
const read = file => readFileSync(file, 'utf8').split(/\r?\n/).filter(l => l.startsWith('{')).map(JSON.parse)
const write = (name, rows) => writeFileSync(report('b9-' + name), rows.map(r => JSON.stringify(r)).join('\n') + '\n')
const sum = (rows, key) => rows.reduce((n,g) => n + (g[key] ?? 0), 0)
const total = d => Object.values(d).reduce((n,v) => n+v, 0)
const pick = (d, keys) => Object.fromEntries(keys.map(k => [k,d[k]]))
const args = process.argv.slice(2)
assert([0,6].includes(args.length))
const stages = ['ORIGINAL','B8','B9']
const baseline = read(new URL('../reports/world-simulation-stage-10-campaigns.jsonl',import.meta.url))
const before = read(report('b8-balance-campaigns')).filter(r => r.revision === 'after')
const keys = ['mode','map','preset','seed','policy','day','total','humans','zombies','seeking','dormant',
  'downed','revivifying','human_losses','returns','injections','ruins','human_skills','zombie_skills',
  'actions','routes','rng','save_sha256','xp_earned','human_xp','walls','undead','follow_up']

function reduce(file, index) {
  const rows = read(file)
  const saves = new Set()
  for (let i=0; i<6; i++) {
    const cwd = resolve(file).replace(/\.jsonl$/, '') + '_' + i
    const files = globSync('**/campaign.json',{cwd})
    assert.equal(files.length,1)
    saves.add(createHash('sha256').update(readFileSync(resolve(cwd,files[0]))).digest('hex'))
  }
  return rows.map(r => {
    const groups = Object.values(r.behaviour)
    if (r.save_sha256) assert(saves.delete(r.save_sha256))
    assert.equal(sum(groups,'actor_steps'),14400*r.total*r.day)
    assert.equal(sum(groups,'opening_ap') + sum(groups,'earned_ap'), sum(groups,'spent_ap') + sum(groups,'unused_ap'))
    assert.equal(sum(groups,'xp'),r.xp_earned)
    const exposure = {}
    for (const form of ['survivor','zombie','seeker','downed']) {
      const pairs = Object.entries(r.behaviour).filter(([k]) => k.endsWith('/'+form))
      const group = pairs.map(([,g]) => g)
      const strategic = pairs.filter(([k]) => k.includes('/STRATEGIC/')).map(([,g]) => g)
      const metrics = ['actor_steps','eligible','idle_cap_steps','spent_ap','attacks','hits','xp','ap_stand','seeker_marker_arrivals']
      exposure[form] = Object.fromEntries(metrics.map(k => [k,sum(group,k)]))
      for (const k of metrics.slice(0,4)) exposure[form]['strategic_'+k] = sum(strategic,k)
    }
    return {stage:stages[index],...pick(r,keys),exposure}
  })
}

const data = args.length ? args.slice(0,3).flatMap(reduce) : read(report('b9-campaigns'))
const times = args.length ? read(args[3]) : read(report('b9-performance'))
const trials = args.length ? read(args[5]) : read(report('b9-opportunities'))
if (args.length) {
  const original = read(args[4])
  for (const r of original) for (const g of Object.values(r.behaviour)) delete g.kit_shortage
  assert.deepEqual(original, read(report('b0-opportunities')))
}
assert.equal(trials.length,210)
assert(trials.every(r => r.policy === 'REVISED'))
for (const t of trials.filter(r => r.schedule === 'ACTIVE')) {
  const local = trials.find(u => u.schedule === 'LEGACY' && t.seed === u.seed && t.case === u.case)
  assert.deepEqual({...t,schedule:'LEGACY'},local)
}
assert.equal(times.length,2)
assert.equal(data.length,780)
for (const stage of stages) for (const mode of ['LEGACY','HYBRID']) {
  for (const [map,seed,days] of [['malton',4815,7],['random',307,60],['random',4815,60]]) {
    const run = data.filter(r => r.mode === mode && r.stage === stage && r.map === map && r.seed === seed)
    assert.deepEqual(run.map(r => r.day), Array.from({length:days+1},(_,i)=>i))
    for (const r of run) {
      assert.equal(r.policy,stage === 'ORIGINAL' ? stage : 'REVISED')
      assert.equal(r.total,map === 'malton' ? 4000 : 180)
      assert.equal(r.humans,r.total/2-r.human_losses+r.returns)
      assert.equal(r.total,r.humans+r.zombies+r.dormant+r.downed+r.revivifying)
      assert(r.seeking <= r.zombies)
      const {zombie,survivor,seeker,downed} = r.exposure
      const {hunter:h,seeker:q} = r.undead
      assert.equal(total(r.human_xp), survivor.xp)
      assert.equal((h.ap??0)+(q.ap??0), zombie.spent_ap + seeker.spent_ap + downed.spent_ap)
      assert.equal((h.stand_ap??0)+(q.stand_ap??0),downed.ap_stand)
      assert.equal((h.xp??0)+(q.xp??0)+survivor.xp,r.xp_earned)
      assert.equal((h.attack??0)+(h.bite??0), zombie.attacks)
      assert.equal(seeker.attacks,0)
      assert.equal((h.breach??0)+(q.breach??0),r.walls.lost??0)
      assert((h.productive_arrivals??0) <= (h.move??0))
      for (const [name,g] of Object.entries(r.follow_up)) {
        if (name.includes('/')) assert((g.prompt??0) <= (g.resumed??0) && (g.resumed??0) <= g.issued)
        else assert.equal(g.eligible, r.exposure[name].strategic_eligible)
      }
      if (stage === 'ORIGINAL' || (stage === 'B8' && map === 'malton')) {
        const ref = (stage === 'ORIGINAL' ? baseline : before).find(t => t.mode === mode && t.map === map && t.seed === seed && t.day === r.day && (!t.preset || t.preset === r.preset))
        for (const k of ['actions','rng','humans','save_sha256']) assert.equal(r[k],ref[k])
      }
    }
    const r = run.at(-1)
    assert.match(r.save_sha256,/^[0-9a-f]{64}$/)
    if (map === 'malton' && stage === 'B9') {
      const t = times.find(t => t.simulation_mode === mode)
      assert(t.cpu_s > 0 && t.policy === 'REVISED' && t.steps === 14400 && t.final.index_ok)
      for (const k of ['actions','routes','rng']) assert.equal(String(t[k]),String(run[1][k]))
    }
    const h = r.undead.hunter
    console.log(stage, mode, map, seed, 'standing', r.humans, r.zombies, 'hunter XP/AP',
      (h.xp/h.ap).toFixed(4), 'breaches',h.breach,'ruins',r.ruins)
  }
}
if (args.length) {
  write('campaigns',data)
  write('performance',times)
  write('opportunities',trials)
}
