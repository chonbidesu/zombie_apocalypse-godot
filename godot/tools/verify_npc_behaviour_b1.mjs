// Validate the archived B1 replays against the B0 controls. Optional inputs
// are the new campaign batch and the two complete opportunity logs.
import assert from 'node:assert/strict'
import { readFileSync, writeFileSync } from 'node:fs'
import { createHash } from 'node:crypto'

const report = name => new URL('../reports/npc-behaviour-' + name + '.jsonl', import.meta.url)
const read = path => {
  const text = readFileSync(path, 'utf8')
  assert.doesNotMatch(text, /^ERROR:|SCRIPT ERROR/m)
  return text.split(/\r?\n/).filter(l => l.startsWith('{')).map(JSON.parse)
}
const publish = (name, rows) => writeFileSync(report('b1-' + name), rows.map(r => JSON.stringify(r)).join('\n') + '\n')
const [batch, original, revised, b0Batch] = process.argv.slice(2)
assert([2, 5, 6].includes(process.argv.length))
const controls = read(report('b0-opportunities'))
if (original) assert.deepEqual(read(original), controls)
const trials = read(revised ?? report('b1-opportunities'))
assert.equal(trials.length, 210)
for (const [i, row] of trials.entries()) {
  const key = r => [r.seed, r.schedule, r.case]
  assert.equal(row.policy, 'REVISED')
  assert.deepEqual(key(row), key(controls[i]))
  if (row.schedule === 'ACTIVE') assert.deepEqual({ ...row, schedule: 'LEGACY' }, trials[i - 1])
  if (row.case.startsWith('live_')) {
    assert(!row.commands.attack)
    if (row.commands.extract) assert(row.first_min.enter > row.first_min.extract)
  }
  if (row.case.endsWith('patient')) assert.equal(row.injections, controls[i].injections)
}

const reference = read(report('b0-campaigns')).filter(r => r.map === 'malton')
const rows = read(batch ?? report('b1-campaigns'))
const match = (a, b) => a.mode === b.mode && a.seed === b.seed && a.day === b.day
const sum = (groups, field) => groups.reduce((n, [, g]) => n + (g[field] ?? 0), 0)
function measures(row) {
  const groups = Object.entries(row.behaviour)
  const survivors = groups.filter(([k]) => k.endsWith('/survivor'))
  const staff = survivors.filter(([k]) => k.startsWith('NecroTech Lab Assistant/'))
  const dna = sum(staff, 'xp_extract')
  assert.equal(dna % 4, 0)
  assert.equal(sum(groups, 'actors'), 4000)
  assert.equal(sum(groups, 'opening_ap') + sum(groups, 'earned_ap'), sum(groups, 'unused_ap') + sum(groups, 'spent_ap'))
  assert.equal(sum(survivors, 'actors'), row.humans)
  assert.equal(sum(groups, 'xp'), row.xp_earned)
  return {
    mode: row.mode, seed: row.seed, policy: row.policy, humans: row.humans,
    staff: sum(staff, 'actors'), retained: sum(staff, 'retained_dna_extractor'),
    dropped: sum(staff, 'dropped_dna_extractor'), outsideDeaths: sum(staff, 'outside_deaths'),
    extracts: dna / 4, dna, days: sum(staff, 'actor_steps') / 14400,
    trained: sum(staff, 'technicians'), humanXP: sum(survivors, 'xp'), injections: row.injections
  }
}
assert.equal(rows.length, batch ? 32 : 12)
for (const row of rows) {
  assert.equal(row.policy, 'REVISED')
  const m = measures(row)
  assert(m.retained >= m.staff)
  if (batch) {
    assert.equal(m.staff, row.standing_inventory.assistants)
    assert.equal(m.extracts, row.human_actions.extract ?? 0)
    assert.equal(m.dna, row.human_xp.extract ?? 0)
  }
}
const checkpoints = reference.map(base => {
  const paired = rows.filter(r => match(r, base))
  assert.equal(paired.length, 1)
  const row = paired[0]
  if (base.day === 0) {
    for (const field of Object.keys(base)) if (field !== 'policy') assert.deepEqual(row[field], base[field], field)
  }
  if (base.day === 7) assert.match(row.save_sha256, /^[a-f0-9]{64}$/)
  return Object.fromEntries(Object.keys(base).map(k => [k, row[k]]))
})
console.table([...reference, ...checkpoints].filter(r => r.day === 7).map(measures))

// Count carriers individually. A spare can mask a missing tool in a stock total.
function census(path, expected) {
  const result = []
  for (let i = 0; result.length < 4 && i < 8; i++) {
    const dir = path.replace(/\.jsonl$/, '_' + i)
    const last = read(dir + '/daily.jsonl').at(-1)
    if (last.map !== 'malton') continue
    const file = readFileSync(dir + '/Malton Reborn/campaign.json')
    const hash = createHash('sha256').update(file).digest('hex')
    assert.equal(hash, expected.find(r => match(r, last)).save_sha256)
    const staff = JSON.parse(file).actors.filter(a => a.id && a.job === 'NecroTech Lab Assistant')
    const held = a => a.inventory.some(item => item.kind === 'dna_extractor')
    const standing = staff.filter(a => a.human && !a.down)
    result.push({ mode:last.mode, seed:last.seed, policy:last.policy, save_sha256:hash,
      starters:staff.length, carriers:staff.filter(held).length, standing:standing.length,
      standing_carriers:standing.filter(held).length })
  }
  return result
}
if (batch) {
  const baseline = b0Batch ? census(b0Batch, reference) : read(report('b1-carriers')).filter(r => r.policy === 'ORIGINAL')
  const carriers = census(batch, checkpoints)
  for (const row of carriers) assert.equal(row.carriers, row.starters)
  publish('carriers', [...baseline, ...carriers])
  publish('opportunities', trials)
  publish('campaigns', checkpoints)
} else {
  const carriers = read(report('b1-carriers'))
  assert.equal(carriers.length, 8)
  for (const row of [...checkpoints, ...reference].filter(r => r.day === 7)) {
    const censusRow = carriers.find(c => c.save_sha256 === row.save_sha256)
    assert.equal(censusRow.standing, measures(row).staff)
    if (row.policy === 'REVISED') {
      assert.equal(censusRow.standing, censusRow.standing_carriers)
      assert.equal(censusRow.starters, censusRow.carriers)
    }
  }
  const perf = read(report('b1-performance'))
  assert.equal(perf.length, 8)
  for (const base of read(report('b0-performance'))) {
    const row = perf.find(r => r.seed === base.seed && r.simulation_mode === base.simulation_mode && r.policy === base.policy)
    assert.deepEqual(row.initial, base.initial)
    if (row.policy === 'ORIGINAL') assert.equal(row.save_sha256, base.save_sha256)
    else {
      const day = checkpoints.find(r => r.day === 1 && r.seed === row.seed && r.mode === row.simulation_mode)
      assert.equal(row.actions, day.actions)
      assert.equal(row.rng, day.rng)
    }
  }
}
