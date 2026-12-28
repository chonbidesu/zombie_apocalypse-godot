// Verify passive replays against the original Stage 10 city, including the
// save bytes. Publish only the new counters and selected checkpoints.
import assert from 'node:assert/strict'
import { readFileSync, writeFileSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { join } from 'node:path'

const report = name => new URL('../reports/world-simulation-' + name + '.jsonl', import.meta.url)
const read = path => readFileSync(path, 'utf8').trim().split(/\r?\n/).map(line => JSON.parse(line))
const key = r => [r.map, r.preset, r.seed, r.mode, r.day].join('/')
const original = read(report('stage-10-campaigns')).filter(r => r.map === 'malton' || r.preset === 'medium')
const reference = new Map(original.map(r => [key(r), r]))
const [malton, random, trials] = process.argv.slice(2)
assert(malton && random && trials, 'Expected two campaign batch paths and the opportunity log')
const snapshots = new Map()
const variable = ['advance_us', 'static_bytes', 'load_us', 'medical']

for (const path of [malton, random]) {
  const rows = read(path)
  const saves = new Map(rows.filter(r => r.save_sha256).map(r => [r.save_sha256, r]))
  assert.equal(saves.size, 4)
  for (let i = 0; i < saves.size; i++) {
    const dir = path.replace(/\.jsonl$/, '_' + i)
    const data = readFileSync(join(dir, 'Malton Reborn', 'campaign.json'))
    const r = saves.get(createHash('sha256').update(data).digest('hex'))
    assert(r && !r.staff && r.save_bytes === data.length)
    const city = JSON.parse(data)
    const humans = city.actors.slice(1).filter(a => a.human && !a.down)
    const staff = humans.filter(a => a.human_skills.includes('lab_experience'))
    const labs = city.blocks.filter(b => b.type === 'necrotech_lab')
    const near = (a, b) => Math.max(Math.abs(a.x - b.x), Math.abs(a.y - b.y)) <= 1
    assert.equal(staff.length, r.technicians)
    if (r.map === 'malton') {
      // These conditions allow the report to distinguish deaths before and
      // after Lab Experience from missed purchases by living assistants.
      assert.equal(r.injections, 0)
      const trained = city.actors.slice(1).filter(a => a.human_skills.includes('lab_experience'))
      assert.equal(trained.length, r.skills.lab_experience)
      assert(trained.every(a => a.job === 'NecroTech Lab Assistant'))
    }
    r.staff = {
      // Match the 75 XP threshold in this opening. Only Malton had no
      // revivals, so only there can we infer human earnings from unspent XP.
      untrained_assistants_at_75: humans.filter(a => a.job === 'NecroTech Lab Assistant' &&
        a.xp >= 75 && !a.human_skills.includes('lab_experience')).length,
      with_lab_in_radius_one: staff.filter(a => labs.some(b => near(a, b))).length,
      with_clinic_memory: staff.filter(a => a.npc_known_clinics?.length).length,
      with_extractor: staff.filter(a => a.inventory.some(item => item.kind === 'dna_extractor')).length,
      builders_by_job: {}
    }
    for (const a of humans.filter(a => a.human_skills.includes('construction'))) {
      const counts = r.staff.builders_by_job
      counts[a.job] = (counts[a.job] ?? 0) + 1
    }
  }
  for (const r of rows) {
    const id = key(r)
    const base = reference.get(id)
    assert(base && !snapshots.has(id), id)
    for (const [field, value] of Object.entries(base)) {
      if (!variable.includes(field)) assert.deepEqual(r[field], value, id + '/' + field)
    }
    for (const [command, n] of Object.entries(r.human_actions))
      assert.equal(r.by_level.reduce((s, l) => s + (l[command] ?? 0), 0), n, id + '/' + command)
    assert.equal(r.by_level.reduce((s, l) => s + (l.xp ?? 0), 0),
      Object.values(r.human_xp).reduce((s, n) => s + n, 0), id)
    const w = r.walls
    assert.equal((w.pipe_start ?? 0) + (w.builder_start ?? 0) - (w.lost ?? 0),
      r.barricades.slice(1).reduce((s, n) => s + n, 0), id)
    const { mode, map, preset, seed, day, save_sha256, human_actions, human_xp, by_level,
      walls, cohort, medicine, standing_inventory, staff } = r
    snapshots.set(id, { mode, map, preset, seed, day, save_sha256, human_actions, human_xp, by_level,
      walls, cohort, medicine, standing_inventory, staff })
  }
}
assert.equal(snapshots.size, reference.size)
const selected = original.filter(r => r.day <= 7 || [30, 60].includes(r.day)).map(r => snapshots.get(key(r)))
const log = readFileSync(trials, 'utf8')
assert.doesNotMatch(log, /SCRIPT ERROR|^ERROR:/m)
const probes = log.split(/\r?\n/).filter(line => line.startsWith('{')).map(line => JSON.parse(line))
const cases = Object.groupBy(probes, r => r.case)
assert.equal(Object.keys(cases).length, 14)
for (const rows of Object.values(cases)) {
  assert.deepEqual(new Set(rows.map(r => r.seed)), new Set([23, 307, 4815]))
}
const pairs = Object.groupBy(probes, r => r.case + '/' + r.seed)
for (const group of Object.values(pairs)) {
  const { LEGACY, ACTIVE, ...others } = Object.fromEntries(group.map(({schedule, ...r}) => [schedule, r]))
  assert.equal(group.length, 5)
  assert(LEGACY && ACTIVE && others.NEIGHBOURHOOD && others.STRATEGIC && others.STRATEGIC_60)
  assert.deepEqual(LEGACY, ACTIVE)
  for (const r of group) {
    if (r.case === 'funded') assert.equal(r.purchases, 2)
    if (r.case === 'pipe') assert.equal(r.strength, 1)
    if (r.case === 'patient' || r.case === 'adjacent_patient') {
      assert.equal(r.commands.extract, 1)
      assert.equal(r.commands.revive, 1)
      assert.equal(r.injections, 1)
    }
  }
}
for (const [file, rows] of [['survivors', selected], ['opportunities', probes]]) {
  writeFileSync(report('stage-10-' + file), rows.map(r => JSON.stringify(r)).join('\n') + '\n')
}
console.log('Verified', snapshots.size, 'checkpoints, 8 final saves and', probes.length, 'opportunity trials')
