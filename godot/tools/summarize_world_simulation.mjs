// Validate the paired Stage 10 matrix and regenerate its checkpoint appendix.
// Run with Node from any directory. Source JSONL remains the evidence of record.
import assert from 'node:assert/strict'
import { readFileSync, writeFileSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { join } from 'node:path'

const url = file => new URL('../reports/world-simulation-' + file, import.meta.url)
const read = file => readFileSync(url(file + '.jsonl'), 'utf8').trim().split(/\r?\n/).map(line => JSON.parse(line))
// Optional path to the campaign runner's combined output. Inspect its sibling
// private saves offline, retaining only aggregate diagnostics in the report.
function inspect(batch) {
  const rows = readFileSync(batch, 'utf8').trim().split(/\r?\n/).map(line => JSON.parse(line))
  const byHash = new Map(rows.filter(r => r.save_sha256).map(r => [r.save_sha256, r]))
  assert.equal(byHash.size, 16)
  for (let i = 0; i < byHash.size; i++) {
    const dir = batch.replace(/\.jsonl$/, '_' + i)
    const bytes = readFileSync(join(dir, 'Malton Reborn', 'campaign.json'))
    const r = byHash.get(createHash('sha256').update(bytes).digest('hex'))
    assert(r && !r.medical && r.save_bytes === bytes.length)
    const city = JSON.parse(bytes)
    const standing = city.actors.slice(1).filter(a => !a.down)
    const humans = standing.filter(a => a.human)
    const seekers = standing.filter(a => !a.human && a.wants_revive)
    const staff = humans.filter(a => a.human_skills.includes('lab_experience'))
    const has = kind => a => a.inventory.some(item => item.kind === kind)
    const atMarker = a => city.blocks[a.x + city.width * a.y].revive_point
    assert.equal(humans.length, r.humans)
    assert.equal(seekers.length, r.seeking)
    assert.equal(staff.length, r.technicians)
    r.medical = {
      markers: city.blocks.filter(b => b.revive_point).length,
      seekers_on_marker_blocks: seekers.filter(atMarker).length,
      humans_with_syringe: humans.filter(has('syringe')).length,
      technicians_with_syringe: staff.filter(has('syringe')).length,
      technicians_with_extractor: staff.filter(has('dna_extractor')).length,
      technicians_knowing_marker: staff.filter(a => a.npc_known_markers?.length).length,
      technicians_with_local_seeker: staff.filter(a => seekers.some(z =>
        z.x === a.x && z.y === a.y && z.inside === a.inside)).length
    }
  }
  return rows
}

const daily = process.argv[2] ? inspect(process.argv[2]) : read('stage-10-campaigns')
const perf = read('stage-10')
const repeats = read('stage-10-repeats')
const baseline = read('baseline')
const previous = read('stage-9')
const sum = values => values.reduce((a, b) => a + b, 0)
const modes = ['LEGACY', 'HYBRID']
const checkpoints = []
const ends = []

function one(rows, fields) {
  const matches = rows.filter(r => Object.entries(fields).every(([k, v]) => r[k] === v))
  assert.equal(matches.length, 1, JSON.stringify(fields))
  return matches[0]
}

function same(a, b, keys) {
  for (const k of keys) assert.deepEqual(a[k], b[k], [a.seed, a.mode, a.day, k].join(' '))
}

const work = ['actions', 'rng', 'planner_calls', 'routes']
assert.equal(perf.length, 12)
assert.equal(repeats.length, 4)
for (const simulation_mode of modes) {
  for (const mode of ['sleep', 'play']) {
    const key = { simulation_mode, mode, seed: 4815 }
    const ui = one(perf, { ...key, rendered: true })
    const headless = one(perf, { ...key, rendered: false })
    for (const run of [ui, one(repeats, { ...key, rendered: true })]) {
      same(run, headless, [...work, 'initial', 'final', 'steps', 'ap_grants', 'player_end_ap', 'save_sha256'])
      assert(run.frames > 0 && run.p50_us <= run.p95_us && run.p95_us <= run.p99_us && run.p99_us <= run.worst_us)
    }
    if (mode === 'sleep') {
      assert.equal(ui.player_end_ap, 50)
      assert(ui.save_sha256)
    }
  }
}
for (const row of perf) {
  assert(row.initial.index_ok && row.final.index_ok && row.npcs === 4000 && row.final.npcs === 4000)
  const { mode, seed, npcs, rendered } = row
  if (row.simulation_mode === 'LEGACY') {
    same(row, one(baseline, { mode, seed, npcs, rendered }), work)
  } else if (mode !== 'play') {
    assert(row.save_sha256 && previous.some(r => r.save_sha256 === row.save_sha256))
  }
}

const configurations = [
  ['malton', '4000', [4815, 23], 7, 2000, 2000],
  ['random', 'easy', [307, 4815], 60, 43, 54],
  ['random', 'medium', [307, 4815], 60, 90, 90],
  ['random', 'hard', [307, 4815], 60, 32, 144]
]
let rows = 0
for (const [map, preset, seeds, days, h, z] of configurations) {
  for (const seed of seeds) {
    for (const mode of modes) {
      const key = { mode, seed, map, preset }
      let last
      for (let day = 0; day <= days; day++) {
        const r = one(daily, { ...key, day })
        rows++
        assert.equal(r.total, h + z)
        assert.equal(r.humans + r.zombies + r.downed + r.dormant + r.revivifying, r.total)
        assert.equal(r.humans, h - r.human_losses + r.returns)
        assert.equal(r.humans, r.survivors_inside + r.survivors_outside)
        assert.equal(r.zombies, r.zombies_inside + r.zombies_outside)
        assert(r.seeking <= r.zombies && r.returns <= r.injections && r.recoveries <= r.collapses)
        assert.equal(sum(Object.values(r.skills)), r.human_skills + r.zombie_skills)
        assert.equal(sum(r.barricades), r.buildings)
        assert.equal(sum(Object.values(r.classes)), map === 'malton' ? 100 : 6)
        assert(r.powered_resources <= r.functional_resources && r.functional_resources <= r.resources + r.labs)
        if (last) {
          for (const k of ['crossings', 'collapses', 'recoveries', 'deaths', 'human_losses', 'injections',
            'actions', 'xp_earned', 'human_skills', 'zombie_skills', 'planner_calls', 'routes']) assert(r[k] >= last[k], k)
        } else if (mode === 'HYBRID') {
          same(r, one(daily, { ...key, mode: 'LEGACY', day }), ['rng', 'humans', 'zombies', 'dormant',
            'barricades', 'buildings', 'functional_resources', 'classes'])
        }
        if (day === 1 && map === 'malton') {
          const b = one(perf, { simulation_mode: mode, seed, mode: 'day' })
          same(r, b, work)
          same(r, b.final, ['humans', 'zombies', 'dormant', 'revivifying', 'seeking', 'deaths'])
          assert.equal(r.downed, b.final.down_undead)
          assert.equal(r.buildings - r.barricades[0], b.final.barricaded)
        }
        if ([1, 7, 30, 60].includes(day)) checkpoints.push(r)
        last = r
      }
      assert(last.save_bytes > 0 && last.load_us > 0 && last.save_sha256.length === 64)
      assert(last.medical.seekers_on_marker_blocks <= last.seeking)
      assert.equal(last.medical.technicians_with_syringe > 0, last.revival_capacity > 0)
      ends.push(last)
    }
  }
}
assert.equal(rows, daily.length)
console.log('Validated', rows, 'observations across', ends.length, 'campaigns and', perf.length + repeats.length, 'benchmark cases')

const out = ['# Stage 10 campaign checkpoints', '',
  '[Comparison and definitions](../docs/world-simulation-comparison.md) · [Daily data](world-simulation-stage-10-campaigns.jsonl)', '',
  '4000 denotes Original Malton. Other rows use 30×20 generated maps. Counts exclude the player except for deaths and injections. The first day starts at 08:00. Each row describes the city at 08:00 after the indicated number of days.', '']
function table(title, note, headers, data, values) {
  out.push('## ' + title, '', note, '')
  const cols = ['Preset', 'Seed', 'Mode', 'Day', ...headers]
  const line = cells => '| ' + cells.join(' | ') + ' |'
  out.push(line(cols), line(cols.map((_, i) => i === 0 || i === 2 ? '---' : '---:')))
  for (const r of data) out.push(line([r.preset, r.seed, r.mode, r.day, ...values(r)]))
  out.push('')
}

table('Population and progression',
  'H and Z are standing. Seeking overlaps Z. Down excludes dormant and revivifying bodies. Deaths, human NPC losses, injections, NPC returns to standing, earned XP and new human and zombie skills are cumulative.',
  ['NPCs', 'H', 'Z', 'Seeking', 'Dormant', 'Down', 'Reviving', 'Deaths', 'H lost', 'Injected', 'Returned', 'XP', 'Skills H/Z'],
  checkpoints, r => [r.total, r.humans, r.zombies, r.seeking, r.dormant, r.downed, r.revivifying, r.deaths,
    r.human_losses, r.injections, r.returns, r.xp_earned, r.human_skills + '/' + r.zombie_skills])

table('Buildings and control',
  'Barricade counts run from level 0 to 7. Services show functional sites over all resource and lab blocks. Power counts the powered subset. Colours run green, yellow, orange, red, grey. Losses and recoveries count transitions sampled daily since opening.',
  ['Barricades 0–7', 'Held', 'Services', 'Power', 'Ruins', 'Ruined %', 'G/Y/O/R/Grey', 'Losses', 'Recoveries'],
  checkpoints, r => [r.barricades.join('/'), r.held_safehouses, r.functional_resources + '/' + (r.resources + r.labs),
    r.powered_resources, r.ruins + '/' + r.buildings, r.ruin_pct.toFixed(1),
    ['GREEN', 'YELLOW', 'ORANGE', 'RED', 'GREY'].map(c => r.classes[c] ?? 0).join('/'), r.collapses, r.recoveries])

table('Activity and final saves',
  'Cumulative counts. Crossings count walks across boundaries. Horde and dispersal entries include event changes. Scattered counts event closures. LEGACY has no group event records. End-of-run reload and Godot static memory are diagnostics under concurrent load.',
  ['Actions', 'Planner', 'Routes', 'Crossings', 'Hordes', 'Dispersals', 'Scattered', 'Save bytes', 'Load ms', 'Static MiB'],
  ends, r => [r.actions, r.planner_calls, r.routes, r.crossings,
    ...(r.mode === 'LEGACY' ? ['—', '—', '—'] :
      [r.events.roaming_horde ?? 0, r.events.horde_dispersal ?? 0, r.finished.scattered ?? 0]),
    r.save_bytes, (r.load_us / 1000).toFixed(1), (r.static_bytes / 1048576).toFixed(1)])
table('Medical service at the final checkpoint',
  'Staff are standing NPCs with Lab Experience. A marker block includes both compartments. Local contact requires the same compartment. Knowledge, equipment and contact are separate counts and do not imply an eligible injection.',
  ['Seeking', 'Marker blocks', 'Seeking on markers', 'Humans carrying syringe', 'Staff', 'With syringe', 'With extractor', 'Know marker', 'With local seeker'],
  ends, r => [r.seeking, r.medical.markers, r.medical.seekers_on_marker_blocks, r.medical.humans_with_syringe,
    r.technicians, r.medical.technicians_with_syringe, r.medical.technicians_with_extractor,
    r.medical.technicians_knowing_marker, r.medical.technicians_with_local_seeker])

if (process.argv[2]) {
  writeFileSync(url('stage-10-campaigns.jsonl'), daily.map(r => JSON.stringify(r)).join('\n') + '\n')
}
writeFileSync(url('stage-10-checkpoints.md'), out.join('\n'))
