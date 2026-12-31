// Pass the two campaign output prefixes (skills then control). Read daily
// logs from their case directories. Without arguments recheck the CSVs.
import assert from 'node:assert/strict'
import {createHash} from 'node:crypto'
import {globSync, readFileSync, writeFileSync} from 'node:fs'
import {resolve} from 'node:path'

const seeds = [307,4815,23,911]
const files = process.argv.slice(2)
// --balance [label,requestedDays,fullReleaseXP,campaign.jsonl ...]
// A negative requestedDays retains only that many days of an interrupted
// tuning screen. Never attribute a terminal save to a partial observation.
// Use e.g. 935/935/935/-250 when only the last seed was manually stopped.
// Keep the pre-follow-up archive and its special day-935 checks separate.
const balance = files[0] === '--balance'
if (balance) files.shift()
const trials = balance ? files.map(x=>x.split(',')) : []
const arms = balance ? trials.map(t=>t[0]) : ['skills','control']
// Common observation window. Terminal saves are one day later.
const days = 934
const horizon = 847
const bands = ['GREEN','YELLOW','ORANGE','RED','GREY']
const districts = ['01-01','02-01','03-01','01-02','02-02','03-02'].map(id=>'district_'+id)
const prefix = balance ? 'npc-behaviour-b9-balance' : 'npc-behaviour-b9-strategic'
const daily = new URL('../reports/'+prefix+'.csv',import.meta.url)
const purchases = new URL('../reports/'+prefix+'-skills.csv',import.meta.url)
const summary = new URL('../reports/'+prefix+'-summary.csv',import.meta.url)
const outcomes = []
const sum = obj => Object.values(obj).reduce((a,b)=>a+b,0)
const rows = [], changes = []
const opportunities = ['survivor/attack','survivor/barricade','survivor/search','survivor/repair',
  'survivor/revive','survivor/reload','zombie/attack','zombie/bite','zombie/break']
if (!balance) assert([0,2].includes(files.length))

// All values here are integers, identifiers or controlled enumeration labels.
function write(file,data) {
  const keys = Object.keys(data[0])
  const lines = data.map(r=>keys.map(k=>{
    assert(r[k] !== undefined && !/[,"\r\n]/.test(r[k]))
    return r[k]
  }).join(','))
  writeFileSync(file,[keys.join(','),...lines,''].join('\n'))
}
function load(file) {
  const [header,...lines] = readFileSync(file,'utf8').trim().split(/\r?\n/)
  const keys = header.split(',')
  return lines.map(line=>{
    const cells = line.split(',')
    assert.equal(keys.length,cells.length)
    return Object.fromEntries(keys.map((k,i)=>[k,/^(arm$|skill$|save_sha256|rng$|district_)/.test(k) ? cells[i] : Number(cells[i])]))
  })
}

function collect(file,arm,limits=[days+1],xp=100) {
  const previous = new Map()
  assert(limits.length===1 || limits.length===seeds.length)
  for (let i=0;i<seeds.length;i++) {
    const limit = limits.length===1 ? limits[0] : limits[i]
    assert(Number.isInteger(limit) && limit!==0)
    const cwd = resolve(file).replace(/\.jsonl$/,'')+'_'+i
    if (balance && limit<0) {
      const lines = readFileSync(resolve(cwd,'daily.jsonl'),'utf8').trim().split(/\r?\n/)
      assert(lines.length > -limit)
      for (const line of lines.slice(0,1-limit)) {
        const r = JSON.parse(line)
        assert.equal(r.seed,seeds[i])
        assert.equal(r.study.release_xp,xp)
        collectDay(r,arm,previous,'',limit)
      }
      continue
    }
    const names = globSync('**/campaign.json',{cwd})
    assert.equal(names.length,1)
    const bytes = readFileSync(resolve(cwd,names[0]))
    const hash = createHash('sha256').update(bytes).digest('hex')
    const save = JSON.parse(bytes)
    assert.equal(Number(save.seed),seeds[i])
    assert.equal(save.actors.length,181)
    const entries = readFileSync(resolve(cwd,'daily.jsonl'),'utf8').trim().split(/\r?\n/)
    if (balance) {
      const last = JSON.parse(entries.at(-1))
      assert.equal(save.clock_step,4800+last.day*14400)
      assert.equal(last.save_sha256,hash)
      // Record age rather than inferring whether any particular actor
      // could make the repair (tools, light and Scout discounts vary).
      const oldRuins = save.blocks.filter(b=>b.ruin>=3 && save.minute-b.ruined_at>=50*1440).length
      // Post-run attribution only. Never feed another actor's inventory
      // or starting allegiance back into a targeting decision.
      const equipped = save.actors.filter(a=>a.id && a.original_human &&
        a.human_skills.includes('lab_experience') && a.inventory.some(t=>t.kind==='syringe'))
      for (const line of entries) {
        const r = JSON.parse(line)
        assert.equal(r.seed,seeds[i])
        assert.equal(r.study.release_xp??100,xp)
        if (r.day===last.day) {
          r.old_ruins=oldRuins
          r.live_stocked=equipped.filter(a=>a.human && !a.down).length
          r.lost_stocked=equipped.filter(a=>!a.human).length
        }
        collectDay(r,arm,previous,hash,limit)
      }
      continue
    }
    assert.equal(save.clock_step,4800+(days+1)*14400)
    assert(entries.length===days+1 || entries.length===days+2)
    if (entries.length===days+2) assert.equal(JSON.parse(entries.pop()).save_sha256,hash)
    for (const line of entries) collectDay(JSON.parse(line),arm,previous,hash)
  }
}

function collectDay(r,arm,previous,hash,limit) {
    assert.equal(r.study.arm,balance?'skills':arm)
    assert.equal(r.policy,'REVISED')
    assert.equal(r.mode,'HYBRID')
    assert.equal(r.map,'random')
    assert.equal(r.preset,'medium')
    assert.equal(r.planner_calls+r.player_deaths,0)
    assert.equal(r.strategic_sites,600)
    assert.equal(r.districts.length,6)
    assert.equal(r.total,180)
    assert.equal(r.humans,r.districts.reduce((n,v)=>n+v[2],0))
    assert.equal(r.zombies,r.districts.reduce((n,v)=>n+v[3]+v[4],0))
    assert.equal(r.ruins,r.districts.reduce((n,v)=>n+v[5],0))
    const before = previous.get(r.seed) ?? {}
    for (const [skill,n] of Object.entries(r.skills)) {
      const count = n-(before[skill]??0)
      if (count) changes.push({arm,seed:r.seed,day:r.day,skill,count})
    }
    previous.set(r.seed,r.skills)
    const hunter = r.undead.hunter, seeker = r.undead.seeker
    const human_xp = sum(r.human_xp)
    const zombie_xp = (hunter.xp??0)+(seeker.xp??0)
    assert.equal(human_xp+zombie_xp,r.xp_earned)
    assert.equal(sum(r.skills),r.human_skills+r.zombie_skills)
    assert.equal(sum(r.training.first_skills),r.cohort.buyers??0)
    const row = {arm,seed:r.seed,day:r.day,humans:r.humans,hunters:r.zombies-r.seeking,seekers:r.seeking,
      downed:r.downed,revivifying:r.revivifying,dormant:r.dormant,eligible:r.study.eligible,
      former_hunters:r.former_humans.hunting,former_seekers:r.former_humans.seeking,
      human_deaths:r.human_losses,injections:r.injections,returns:r.returns,repeat_deaths:r.revival.redied??0,
      human_xp,attack_xp:r.human_xp.attack??0,extract_xp:r.human_xp.extract??0,heal_xp:r.human_xp.heal??0,
      revive_xp:r.human_xp.revive??0,human_ap:r.human_ap,human_skills:r.human_skills,
      buyers:r.cohort.buyers??0,living_buyers:r.buyer_count,unspent:r.training.unspent,
      zombie_xp,zombie_skills:r.zombie_skills,hunter_ap:hunter.ap??0,hunter_xp:hunter.xp??0,
      hunter_attacks:(hunter.attack??0)+(hunter.bite??0),breaches:hunter.breach??0,
      human_attacks:r.human_actions.attack??0,heals:r.human_actions.heal??0,repairs:r.human_actions.repair??0,
      buildings:r.buildings,ruins:r.ruins,held:r.held_safehouses,builders:r.constructors,
      equipped:r.equipped_constructors,technicians:r.technicians,syringes:r.revival_capacity,
      kits:r.standing_inventory.first_aid_kit??0,labs:r.functional_labs,hospitals:r.functional_hospitals,
      crossings:r.crossings,collapses:r.collapses,recoveries:r.recoveries,assessments:r.assessments,
      hunter_moves:hunter.move??0,entries:hunter.enter??0,exits:hunter.leave??0,
      actions:r.actions,rng:r.rng,save_sha256_day935:r.day===days?hash:''}
    if (balance) {
      delete row.save_sha256_day935
      const lost = key=>(r.cooperation.inside[key]??0)+(r.cooperation.outside[key]??0)
      assert.equal(lost('losses'),r.human_losses)
      Object.assign(row,{...r.field,axes:r.axes,scanners:r.scanners,generalists:r.generalists,queued:r.queued,
        infected_at_death:lost('infected'),kit_at_death:lost('has_kit'),ap10_at_death:lost('ten_ap'),
        infection_deaths:r.field.infection_deaths??-1,critical:r.critical??-1,
        old_ruins:r.old_ruins??-1,offline_deaths:lost('offline'),street_deaths:r.cooperation.outside.losses??0,
        live_stocked:r.live_stocked??-1,lost_stocked:r.lost_stocked??-1,
        barricades:r.human_actions.barricade??0,searches:r.human_actions.search??0,gifts:r.human_actions.give??0,
        assisted:r.cooperation.care.others??0,urgent:r.cooperation.care.urgent??0,
        walk_ap:hunter.walk_ap??0,productive:hunter.productive_arrivals??0,stand_ap:hunter.stand_ap??0,
        ransacks:hunter.ransack??0,ruin_actions:hunter.ruin??0,advance_us:r.advance_us,
        release_xp:r.study.release_xp??100,limit,collapsed:Number(r.collapsed),stranded:r.stranded_days??-1,save_sha256:limit<0?'':r.save_sha256??''})
      for (const key of opportunities) {
        const counts = r.follow_up[key] ?? {}
        for (const metric of ['issued','prompt']) row[key.replace('/','_')+'_'+metric]=counts[metric]??0
      }
    }
    for (const [i,[name,band]] of r.districts.entries()) {
      assert.equal(districts[i],name.replace('District ','district_'))
      row[districts[i]]=band
    }
    for (const band of bands) assert.equal(districts.filter(k=>row[k]===band).length,r.classes[band]??0)
    rows.push(row)
}
if (balance && trials.length) {
  for (const [arm,limit,xp,file] of trials) collect(file,arm,limit.split('/').map(Number),+xp)
} else if (files.length) files.forEach((f,i)=>collect(f,arms[i]))
else {
  rows.push(...load(daily))
  changes.push(...load(purchases))
  if (balance) arms.push(...new Set(rows.map(x=>x.arm)))
}
if (!balance) assert.equal(rows.length,arms.length*seeds.length*(days+1))
else assert(arms.length && rows.every(r=>seeds.includes(r.seed)))
const opening = new Map()
if (balance) {
  const original = load(new URL('../reports/npc-behaviour-b9-strategic.csv',import.meta.url))
  for (const r of original) if (r.arm==='skills' && !r.day) opening.set(r.seed,r.rng)
}
for (const arm of arms) for (const seed of seeds) {
  const same = r=>r.arm===arm && r.seed===seed
  const run = rows.filter(same)
  const end = balance ? run.at(-1).day : days
  assert.equal(run.length,end+1)
  const bought = Array(end+1).fill(0)
  for (const r of changes.filter(same)) {
    assert(r.count>0 && r.day>0 && r.day<=end)
    bought[r.day]+=r.count
  }
  if (!opening.has(seed)) opening.set(seed,run[0].rng)
  assert.equal(opening.get(seed),run[0].rng)
  assert.equal(run[0].hunters,balance||arm==='skills'?4:14)
  let low = 0
  let stranded = 0
  for (const [i,r] of run.entries()) {
    assert.equal(i,r.day)
    assert.equal(r.humans+r.hunters+r.seekers+r.downed+r.revivifying+r.dormant,180)
    assert.equal(r.humans,90-r.human_deaths+r.returns)
    assert.equal(r.returns+r.revivifying,r.injections)
    assert.equal(r.former_hunters,0)
    assert(r.former_seekers<=r.seekers)
    assert.equal(r.human_skills+r.zombie_skills,bought[i]+(i?run[i-1].human_skills+run[i-1].zombie_skills:0))
    assert(r.living_buyers<=r.humans && r.buyers<=r.human_skills && r.buyers<=90)
    assert(r.dormant>=90-r.eligible)
    if (balance) {
      assert.equal(r.unarmed+r.wasted,0)
      assert(r.old_ruins<=r.ruins && r.critical<=r.humans)
      assert(r.urgent<=r.assisted && r.assisted<=r.heals)
      assert(r.live_stocked<=r.humans && r.lost_stocked<=90-r.humans)
      for (const key of opportunities) {
        const prefix = key.replace('/','_')
        assert(r[prefix+'_prompt']<=r[prefix+'_issued'])
      }
      assert(r.offline_deaths<=r.human_deaths && r.street_deaths<=r.human_deaths)
      assert(r.infection_deaths<=r.infected_at_death && r.infected_at_death<=r.human_deaths)
      assert(r.kills<=r.human_attacks && r.axe+r.gun<=r.human_attacks)
      assert(r.generalists<=r.humans && r.queued<=r.seekers)
      assert.equal(r.release_xp,run[0].release_xp)
      assert(r.eligible<=4+Math.floor(86*Math.min(1,r.human_xp/(90*r.release_xp),2*r.buyers/90)))
      low = r.humans<=9 && !r.revivifying && r.returns===run[i-1].returns ? low+1 : 0
      if (r.stranded>=0) {
        stranded = r.humans<=18 && !r.revivifying && r.returns===run[i-1].returns &&
          districts.every(k=>!['YELLOW','GREEN'].includes(r[k])) ? stranded+1 : 0
        assert.equal(stranded,r.stranded)
      }
      assert.equal(r.collapsed,Number(low>=3 || stranded>=7 || (!r.humans && !r.revivifying)))
      assert.equal(r.save_sha256.length,i===end && r.limit>0?64:0)
      assert.equal(i===end,Boolean(r.collapsed || i===Math.abs(r.limit)))
      assert.equal(r.assessments,i*72)
    } else if (arm==='skills') assert(r.eligible<=4+Math.floor(86*Math.min(1,r.human_xp/9000,r.buyers/45)))
    else assert.equal(r.eligible,90)
    if (i) {
      assert(r.dormant<=run[i-1].dormant)
      for (const k of ['eligible','human_deaths','returns','human_xp','zombie_xp','buyers','actions']) assert(r[k]>=run[i-1][k])
    }
    for (const k of districts) assert(bands.includes(r[k]))
    if (!balance) assert.equal(r.save_sha256_day935.length,i===days?64:0)
  }
  const r = run[balance ? end : Math.min(end,horizon)]
  const mixed = run.slice(1,r.day+1).filter(x=>{
    const b = districts.map(k=>x[k])
    return b.includes('GREEN') && b.some(v=>v==='ORANGE'||v==='YELLOW') && b.some(v=>v==='RED'||v==='GREY')
  })
  if (balance) {
    let orangeRecoveries = 0, greenReturns = 0, queueClears = 0
    for (let i=1;i<=end;i++) {
      const prev = run[i-1], current = run[i]
      if (prev.queued>0 && current.queued===0 && current.returns>prev.returns) queueClears++
      for (const k of districts) {
        if (prev[k]==='ORANGE' && ['YELLOW','GREEN'].includes(current[k])) orangeRecoveries++
        if (prev[k]!=='GREEN' && current[k]==='GREEN') greenReturns++
      }
    }
    outcomes.push({arm,seed,release_xp:r.release_xp,day:end,collapsed:r.collapsed,
      verified_save:Number(Boolean(r.save_sha256)),all_eligible:run.find(x=>x.eligible===90)?.day??-1,
      half:run.find(x=>x.humans<=45)?.day??-1,humans:r.humans,critical:r.critical,
      deaths:r.human_deaths,returns:r.returns,queued:r.queued,queue_clear_days:queueClears,
      xp:r.human_xp,skills:r.human_skills,buyers:r.buyers,kills:r.kills,
      peak_generalists:Math.max(...run.map(x=>x.generalists)),repairs:r.repairs,ruins:r.ruins,old_ruins:r.old_ruins,
      mixed:mixed.length,losses:r.collapses,recoveries:r.recoveries,orange_recoveries:orangeRecoveries,
      green_returns:greenReturns,hunter_ap:r.hunter_ap,hunter_xp:r.hunter_xp,stand_ap:r.stand_ap,
      moves:r.hunter_moves,productive:r.productive,attacks:r.hunter_attacks,breaches:r.breaches,
      ransacks:r.ransacks,ruin_actions:r.ruin_actions,advance_us:run.reduce((n,x)=>n+x.advance_us,0)})
  }
  console.log(arm,seed,{day:r.day,humans:r.humans,deaths:r.human_deaths,returns:r.returns,xp:r.human_xp,
    purchases:r.human_skills,trained:r.buyers,mixed:mixed.length,firstZero:run.find(x=>!x.humans)?.day})
}
if (files.length) {
  write(daily,rows)
  write(purchases,changes)
  if (balance) write(summary,outcomes)
} else if (balance) assert.deepEqual(load(summary),outcomes)
