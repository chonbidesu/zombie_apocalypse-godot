// From godot/, pass campaign summaries in the order below to rebuild the
// archive. No arguments rechecks the published observations against B9.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { globSync, readFileSync, writeFileSync } from 'node:fs'
import { resolve } from 'node:path'

const openings = ['control','labs','cold','xp','skills']
const arms = [...openings,'escape','cover','repair']
const opening = arm => openings.includes(arm) ? arm : 'control'
const args = process.argv.slice(2)
assert([0,arms.length].includes(args.length))
const report = name => new URL('../reports/npc-behaviour-b9-' + name + '.jsonl',import.meta.url)
const read = file => readFileSync(file,'utf8').trim().split(/\r?\n/).map(JSON.parse)
const output = report('followup-campaigns')
const reference = read(report('campaigns')).filter(r => r.stage === 'B9' && r.map === 'random')
const total = obj => Object.values(obj).reduce((n,v) => n+v,0)
const sum = (groups,key) => groups.reduce((n,g) => n+(g[key]??0),0)
const columns = ['mode','seed','day','total','humans','zombies','dormant','downed','revivifying','seeking',
  'human_losses','returns','injections','human_skills','zombie_skills','constructors','technicians',
  'ruins','held_safehouses','functional_labs','actions','rng','save_sha256','study']

function reduce(file,index) {
  const rows = read(file)
  const arm = arms[index]
  const saves = new Set()
  for (let i=0; i<4; i++) {
    const cwd = resolve(file).replace(/\.jsonl$/,'') + '_' + i
    const files = globSync('**/campaign.json',{cwd})
    assert.equal(files.length,1)
    saves.add(createHash('sha256').update(readFileSync(resolve(cwd,files[0]))).digest('hex'))
  }
  return rows.map(r => {
    assert.equal(r.policy,'REVISED')
    assert.equal(r.map,'random')
    assert.equal(r.preset,'medium')
    assert.equal(r.study.arm,opening(arm))
    if (r.save_sha256) assert(saves.delete(r.save_sha256))
    const groups = Object.values(r.behaviour)
    assert.equal(sum(groups,'actor_steps'),14400*r.total*r.day)
    assert.equal(sum(groups,'opening_ap')+sum(groups,'earned_ap'),sum(groups,'spent_ap')+sum(groups,'unused_ap'))
    assert.equal(sum(groups,'xp'),r.xp_earned)
    const form = name => Object.entries(r.behaviour).filter(([k])=>k.endsWith('/'+name)).map(([,g])=>g)
    const humans = form('survivor')
    assert.equal(sum(humans,'xp'),total(r.human_xp))
    const h = r.undead.hunter
    const q = r.undead.seeker
    assert.equal(sum(form('seeker'),'attacks'),0)
    assert.equal((h.breach??0)+(q.breach??0),r.walls.lost??0)
    assert.equal((h.xp??0)+(q.xp??0)+total(r.human_xp),r.xp_earned)
    assert.equal(total(r.training.first_skills),r.cohort.buyers??0)
    const n = r.necrotech
    return {arm,...Object.fromEntries(columns.map(k => [k,r[k]])),
      xp:total(r.human_xp),ap:sum(humans,'spent_ap'),trained:total(r.training.first_skills),
      assistants:n.starters,qualified:n.qualified??0,stock:n.syringes??0,stocked:r.revival.ever_stocked??0,
      injectors:r.revival.injector??0,redied:r.revival.redied??0,covered:r.training.covered,
      rooms:r.training.shelters,earned100:r.cohort.earned100??0,carriers:r.standing_inventory.stocked??0,
      survivor_steps:sum(humans,'actor_steps'),hunter_steps:sum(form('zombie'),'actor_steps'),
      repairs:r.human_actions.repair??0,tools:r.equipped_constructors,kits:r.standing_inventory.first_aid_kit??0,
      waiting:r.revival.waiting??0,indoor:r.cooperation.inside.losses??0,alone:r.cooperation.inside.alone??0,
      walls:r.walls.builder_success??0,breaches:h.breach??0,attacks:(h.attack??0)+(h.bite??0),
      hunter_ap:h.ap??0,hunter_xp:h.xp??0,memories:r.skills.memories??0,ransack:r.skills.ransack??0}
  })
}

const data = args.length ? args.flatMap(reduce) : read(output)
assert.equal(data.length,244*arms.length)
for (const arm of arms) for (const mode of ['LEGACY','HYBRID']) for (const seed of [307,4815]) {
  const run = data.filter(r=>r.arm===arm && r.mode===mode && r.seed===seed)
  assert.deepEqual(run.map(r=>r.day),Array.from({length:61},(_,i)=>i))
  assert.equal(run[0].zombies,['cold','xp','skills'].includes(arm) ? 4 : 14)
  assert.equal(run[0].assistants,(seed===307 ? 9 : 13)+(arm==='labs'?11:0))
  assert.equal(run[0].rng,reference.find(t=>t.seed===seed && t.mode===mode && !t.day).rng)
  assert(run.at(-1).save_sha256)
  let eligible = 0
  for (const r of run) {
    assert.equal(r.total,180)
    assert.equal(r.total,r.humans+r.zombies+r.downed+r.dormant+r.revivifying)
    assert.equal(r.humans,90-r.human_losses+r.returns)
    assert.equal(r.study.arm,opening(arm))
    assert.equal(r.study.initial,run[0].zombies)
    if (!['xp','skills'].includes(arm)) assert.equal(r.study.eligible,90)
    if (arm==='skills') assert(r.study.eligible<=4+Math.floor(86*Math.min(1,r.trained/45)))
    if (['xp','skills'].includes(arm)) assert(r.study.eligible<=4+Math.floor(86*Math.min(1,r.xp/9000)))
    assert(r.study.eligible>=eligible && r.study.eligible<=90)
    eligible = r.study.eligible
    assert(r.dormant>=90-eligible)
    assert(total(r.study.fatal)<=r.human_losses)
    for (const [k,v] of Object.entries(r.study.fatal)) assert(v<=r.study.starts[k])
    if (arm==='control') {
      const ref = reference.find(t=>t.seed===seed && t.mode===mode && t.day===r.day)
      for (const k of ['humans','actions','rng','save_sha256','human_skills','human_losses','returns','ruins']) assert.equal(r[k],ref[k])
      assert.equal(r.hunter_steps,ref.exposure.zombie.actor_steps)
      assert.equal(r.survivor_steps,ref.exposure.survivor.actor_steps)
      assert.equal(r.xp,ref.exposure.survivor.xp)
    }
  }
  const r = run.at(-1)
  console.log(arm,mode,seed,r.humans,r.dormant,r.human_losses,r.returns,r.trained,r.study.fatal.contact??0)
}
if (args.length) writeFileSync(output,data.map(r=>JSON.stringify(r)).join('\n')+'\n')
