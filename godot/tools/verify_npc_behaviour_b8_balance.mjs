// Run without arguments to check the published evidence. Fresh reduction
// additionally reads the terminal saves and the observer's full ledgers.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { globSync, readFileSync, writeFileSync } from 'node:fs'
import { resolve } from 'node:path'

const report = name => new URL('../reports/npc-behaviour-' + name + '.jsonl', import.meta.url)
const read = path => readFileSync(path, 'utf8').split(/\r?\n/).filter(l => l.startsWith('{')).map(JSON.parse)
const write = (name, rows) => writeFileSync(report('b8-balance-' + name), rows.map(r => JSON.stringify(r)).join('\n') + '\n')
const sum = (rows, key) => rows.reduce((n, r) => n + (r[key] ?? 0), 0)
const total = dict => Object.values(dict).reduce((n, x) => n + x, 0)
const args = process.argv.slice(2)
assert([0, 10].includes(args.length))
const prior = read(report('b8-campaigns')).filter(r => r.stage === 'B8')
const opportunities = read(report('b8-opportunities'))
if (args.length) {
  const original = read(args[2])
  for (const r of original) for (const g of Object.values(r.behaviour)) delete g.kit_shortage
  assert.deepEqual(original, read(report('b0-opportunities')))
  assert.deepEqual(read(args[3]), opportunities)
}
assert.equal(opportunities.length, 210)

const trials = args.length ? args.slice(8).flatMap((p,i) => read(p).map(r => ({stage:'B8',revision:i?'after':'before',...r})))
  : read(report('b8-balance-trials'))
assert.equal(trials.length,320)
assert(trials.every(r => r.stage === 'B8'))
for (const revision of ['before','after']) for (const scenario of ['bare','breach','siege','approach']) {
  const group = schedule => trials.filter(r => r.revision === revision && r.scenario === scenario && r.schedule === schedule)
  for (const schedule of ['legacy','active','neighbourhood','strategic','strategic60']) {
    const sample = group(schedule)
    assert.deepEqual(sample.map(r => r.seed), [1,2,3,4,5,6,7,8])
    assert(sample.every(r => r.opening_survivors_ap > 0 && r.opening_zombies_ap > 0))
    if (schedule === 'active') assert.deepEqual(sample.map(r => ({...r,schedule:'legacy'})), group('legacy'))
    if (scenario === 'bare' && schedule === 'legacy') assert.equal(sum(sample,'standing'),revision === 'before'?0:8)
    if (scenario === 'siege' && revision === 'after') {
      const walls = sample.filter(r => r.wall > 0).length
      assert.equal(walls, {legacy:8,active:8,neighbourhood:1,strategic:7,strategic60:4}[schedule])
    }
  }
}

const levels = ['ACTIVE', 'NEIGHBOURHOOD', 'STRATEGIC']
const measures = ['actor_steps','idle_cap_steps','capped_ap','eligible','eligible_full','commands',
  'attacks','hits','xp','xp_attack','spent_ap','ap_search','ap_barricade','ap_break','ap_fight',
  'ap_travel','deaths','outside_deaths','unsafe_ends','kit_shortage','purchases']
function campaign(path, revision) {
  const saves = new Map()
  for (let i = 0; i < 4; i++) {
    const cwd = resolve(path).replace(/\.jsonl$/, '') + '_' + i
    const files = globSync('**/campaign.json', {cwd})
    assert.equal(files.length, 1)
    const raw = readFileSync(resolve(cwd, files[0]))
    saves.set(createHash('sha256').update(raw).digest('hex'), JSON.parse(raw))
  }
  return read(path).map(r => {
    const groups = Object.values(r.behaviour)
    assert.equal(sum(groups,'actor_steps'), 14400 * r.total * r.day)
    assert.equal(sum(groups,'opening_ap') + sum(groups,'earned_ap'), sum(groups,'spent_ap') + sum(groups,'unused_ap'))
    assert.equal(sum(groups,'xp'), r.xp_earned)
    if (r.day === 7) {
      const {actors, blocks} = saves.get(r.save_sha256)
      assert.equal(actors.length, r.total + 1)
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
    const exposure = {}
    for (const level of levels) for (const form of ['survivor','zombie']) {
      const key = level + '/' + form
      const cohort = Object.entries(r.behaviour).filter(([id]) => id.endsWith('/' + key)).map(([,g]) => g)
      if (cohort.length) exposure[key] = Object.fromEntries(measures.map(k => [k,sum(cohort,k)]))
    }
    const fields = ['mode','seed','map','policy','day','total','humans','human_losses','returns','injections',
      'constructors','running_constructors','equipped_constructors','training','survivors_inside',
      'human_xp','human_skills','walls','defence','barricades','accessible_safehouses','held_safehouses',
      'connected_refuges','vsb_entries','functional_hospitals','functional_labs','powered_resources',
      'ruins','classes','collapses','recoveries','actions','routes','rng','save_sha256','cooperation','events']
    return {stage:'B8',revision,...Object.fromEntries(fields.map(k => [k,r[k]])),exposure,
      giftsByLevel: r.by_level.map(g => g.give ?? 0)}
  })
}

const data = args.length ? [...campaign(args[0],'before'), ...campaign(args[1],'after')] : read(report('b8-balance-campaigns'))
const times = args.length ? args.slice(4,8).flatMap((p,i) => read(p).map(t => ({stage:'B8',revision:i<2?'before':'after',...t})))
  : read(report('b8-balance-performance'))
assert.equal(data.length,64)
assert.equal(times.length,4)
assert([...times, ...data].every(r => r.stage === 'B8'))
for (const mode of ['LEGACY','HYBRID']) for (const revision of ['before','after']) {
  const runs = data.filter(r => r.mode === mode && r.revision === revision)
  for (const seed of [4815,23]) {
    const run = runs.filter(r => r.seed === seed)
    assert.deepEqual(run.map(r => r.day), [0,1,2,3,4,5,6,7])
    for (const r of run) {
      const {inside, outside, gifts, care} = r.cooperation
      const humans = levels.map(level => r.exposure[level + '/survivor'] ?? {})
      assert.equal(r.policy,'REVISED')
      assert.equal(r.map,'malton')
      assert.equal(r.total,4000)
      assert.equal(r.humans,2000-r.human_losses+r.returns)
      assert.equal(sum(humans,'xp'), total(r.human_xp))
      assert.equal(sum(humans,'deaths'), r.human_losses)
      assert.equal(sum(humans,'outside_deaths'), outside.losses ?? 0)
      assert.equal(sum([inside,outside],'losses'), r.human_losses)
      for (const room of [inside,outside]) {
        assert.equal((room.alone ?? 0) + (room.shared ?? 0), room.losses ?? 0)
        assert.equal(levels.reduce((n,l) => n + (room['level_' + l] ?? 0),0),room.losses ?? 0)
      }
      assert.equal(total(gifts), total(r.giftsByLevel))
      assert((care.urgent ?? 0) <= (care.others ?? 0))
      const w = r.walls
      assert.equal((w.pipe_start ?? 0) + (w.builder_start ?? 0) - (w.lost ?? 0),total(r.barricades.slice(1)))
      assert(r.defence.sharing <= r.survivors_inside && r.held_safehouses <= r.accessible_safehouses)
      if (revision === 'before') {
        const ref = prior.find(p => p.mode === mode && p.seed === seed && p.day === r.day)
        for (const k of ['walls','rng','actions','save_sha256']) assert.deepEqual(r[k],ref[k])
      }
    }
    if (seed === 4815) {
      const t = times.find(t => t.revision === revision && t.simulation_mode === mode)
      assert(t.cpu_s > 0 && t.steps === 14400 && t.final.index_ok && t.policy === 'REVISED')
      for (const k of ['actions','routes','rng']) assert.equal(String(t[k]),String(run[1][k]))
    }
  }
  const week = runs.filter(r => r.day === 7)
  const rooms = week.map(r => r.cooperation)
  const walls = week.map(r => r.walls)
  console.log(mode, revision, {deaths:sum(week,'human_losses'), street:sum(rooms.map(c => c.outside),'losses'),
    gifts:rooms.reduce((n,c) => n + total(c.gifts),0), care:sum(rooms.map(c => c.care),'others'),
    builders:sum(week,'constructors'), held:sum(week,'held_safehouses'),
    starts:sum(walls,'pipe_start') + sum(walls,'builder_start'), lost:sum(walls,'lost')})
}
if (args.length) {
  write('campaigns',data)
  write('performance',times)
  write('trials',trials)
}
