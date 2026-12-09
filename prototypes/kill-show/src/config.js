/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
const T = THREE;
{ const U = window.AI_UI || {}, st = document.documentElement.style; // AI-drawn UI art (assets/ui.js)
  if (U.hud) st.setProperty('--hud-img', `url(${U.hud})`); if (U.title) st.setProperty('--title-img', `url(${U.title})`);  }
const RM = matchMedia('(prefers-reduced-motion: reduce)').matches; // disables screen shake

// ---------- tuning (data-driven) ----------
const CFG = {
  vo: { killChance: 0.35, lowHp: 30, bigHit: 18, bigGap: 15, sponsor: [120, 240], gibWindow: 1.5, gibGroup: 3, gibGap: 8, callChance: 0.12, callGap: 9, reverb: 0.32 }, // announcer: gib-group trigger, random callouts, reverb wet level
  crowd: { base: 0.12, max: 0.6, decay: 0.12 }, // crowd bed: idle level, peak level, fall per second
  bonus: { after: [3, 6], time: 20, every: 0.3, life: 6, value: { cash: 100, bag: 250, gold: 500, gem: 1000 }, weight: { cash: 5, bag: 3, gold: 2, gem: 0.6 } }, // bonus cash-grab rounds after these sets
  // aggression loop: kills buy health back; a long combo sends you into FRENZY; a badly hurt enemy staggers and can be finished with a glory kill
  aggro: { heal: { body: 4, head: 8, boom: 10, burn: 6, zap: 6, ash: 6 }, frenzyAt: 5, frenzyDmg: 1.35, frenzySpeed: 1.18,
    staggerAt: 0.18, staggerChance: 0.4, staggerT: 2.6, gloryRange: 3.2, gloryHeal: 25, gloryAmmo: 1, slow: 0.25, slowMs: 380 },
  spectacle: { throwEvery: 11, flight: 1.1, giftAt: 60, bottleAt: 40, bottles: 3, bottleR: 1.4, bottleDmg: 9, champScale: 1.9, champHp: 25, champHit: 4, champBoom: 45, champGoreAt: 0.2, twistChance: 0.5, suddenT: 25, suddenKill: 1.5, suddenExtra: 6 }, // crowd throws, champions, mid-set twists
  vote: { rise: 1.6, stagger: 0.55, hold: 1.4, lowGrav: 7, popK: 0.6 }, // audience vote: bar rise seconds, stagger between polls, hold on the result; low gravity; exploding-enemy blast size
  move: { slideSpeed: 14, slideTime: 0.7, slideCd: 0.9, slideEye: 0.75, slideDrop: 0, slideFlat: 0, dashSpeed: 24, dashTime: 0.16, dashCd: 1.1, dashIframes: 0.28, comboSpeed: 0.025, padsPerSet: 4, padPush: 7, legsH: 0.5, legsSink: 0.12, gunDip: 0.6, legsFrom: 1.05, legsFull: 1.35 }, // dash, combo speed bonus per step, jump pads; the legs you see looking down: height as a share of the view, and how much of them sinks below the HUD; how far the gun drops (share of screen height) when you look down; the pitch (radians below level) where the legs start to show and where they are fully in view
  juice: { markMs: 110, killMarkMs: 260, stopKill: 22, killCamMs: 1100, stopHead: 70, stopGib: 70, stopMulti: 90, droneDist: 7, droneOrbit: 0.25, droneRange: 22, droneFov: 0.42 }, // hit marker flash ms on a hit / a kill; hit-stop ms (any kill, head, gib, multi), kill-cam, camera drone (fov: half-angle, radians)
  audience: { start: 67, kill: 3, head: 3, gib: 4, glory: 10, samePenalty: 0.4, decay: 1.2, camp: 2.5, roam: 0.8, miss: 1.5, engageT: 2.5, minAcc: 0.3, accN: 12, low: 25, high: 75, hotMul: 1.5 }, // the audience meter, 0-100: drain per s when not in the fight (+ standing still, + running without shooting, + poor aim); you count as in the fight for engageT s after a hit while your hit rate over the last accN shots is at least minAcc
  light: { spots: 4, spot: 4, spotRange: 16, muzzle: 4.5, muzzleT: 0.06, kill: 3.5, gib: 7, killT: 0.35, ambient: 0.45, hemi: 0.35, room: 2.0, roomTint: 0.38, fogNear: 30, fogFar: 150, exposure: 1.25 }, // fill light, set light strength and how much of the set colour it carries, fog range, tone-map exposure
  theme: { wall: 0.3, floor: 0.22 }, // how strongly each set's colour tints its walls and floor
  vm: { miniR: 16, miniH: 46 }, // viewmodel: half-width and height (px) of the minigun barrel cluster that shows the spin
  shock: { cycle: 3.6, warn: 1, live: 2, share: 0.45, dmg: 9 }, // Live Wire floor: s per cycle, warning flash, live time; share of tiles picked each cycle; damage per 0.2 s
  deaths: { seq: { die: 0.09, zap: 0.1, ash: 0.12, gib: 0.16 }, swell: 0.18, gibRange: 3, frames: [0.14, 0.34, 0.56], fall: 0.95, crawlFall: 0.45, corpse: 12, sink: 1.2, zapShake: 0.9, zapHold: 0.45, ashChar: 0.9, ashCrumble: 0.7 }, // seconds: electrocution convulse / charred pause, burn-to-charcoal / crumble
  power: { dropMin: 6, dropRand: 12 }, // power-gun drop: seconds into the first wave
  spawnSafe: { dist: 10, behind: 0.64 }, // no hatch within dist m, or inside the ~100° cone behind you (cos of half-angle)
  nails: { maxStuck: 160, pinRange: 9, pinSpeed: 32 }, // pinRange: how far a nailed limb can be carried to a wall; pinSpeed m/s // nails left stuck in the set before the oldest disappear
  boss: { spot: 6, backup: 3, rageSpeed: 1.4, slamRange: 7, slamWindup: 0.8, slamEvery: 4, slamRadius: 6, slamDmg: 22, sprayEvery: 3.5, sprayN: 12 }, // boss phases at 66% / 33% health
  pickTone: { f1: 196, d1: 0.05, f2: 294, gap: 0.06, d2: 0.13 }, // pickup "d-doop": Hz and seconds
  tvVoice: { low: 450, high: 3200, honk: 1700, drive: 2.2 }, // announcer filter: band edges (Hz), mid boost (Hz), clipping
  anim: { climb: 5, stride: 0.7, cadence: 2.2, lift: 0.08, bob: 0.02, sway: 0.015, lean: 0.05, armSwing: 0.35, atkFrame: 0.07, runSpeed: 3.9, painDur: 0.22, idleFps: 7 }, // atkFrame: s per drawn attack frame; enemy walk: shortest step (m), most steps per second, knee lift, body rise, roll, forward lean, arm swing
  input: { deadzone: 0.15, padLook: 2.6, touchLook: 0.005 }, // stick dead zone, stick turn speed (rad/s), touch drag (rad/px)
  musicVol: 0.45, // music level relative to the master volume
  vox: 0.075, room: 44, gap: 120, wallH: 6, ceilH: 14, doorW: 6, grid: 3,
  style: { // style rank: kills earn style for how they were made; style drains over time and when you are hit; the rank multiplies score and audience gain
    at: [0, 40, 100, 180, 280, 400, 550], mul: [1, 1.1, 1.25, 1.5, 2, 2.5, 3], kill: 12, decay: 6, decayPerRank: 2.5, hurt: 3, repeat: 0.5, memory: 8, // rank thresholds, multipliers, base per kill, drain per s (+ per rank), loss per hp of damage, repeat falloff over the last memory tags
    tag: { air: 30, slide: 25, dash: 18, long: 15, close: 10, head: 15, gib: 12, glory: 35, burn: 8, swap: 10 }, airH: 0.4, dashWin: 0.6, longR: 22, closeR: 2.5,
    name: { air: 'AIR KILL', slide: 'SLIDE KILL', dash: 'DASH KILL', long: 'LONG SHOT', close: 'POINT BLANK', head: 'HEADSHOT', gib: 'GIBBED', glory: 'GLORY', burn: 'TORCHED', swap: 'GUN SWAP' } },
  bloom: { on: true, threshold: 0.68, strength: 0.9, radius: 1.6, passes: 2 }, // glow on bright things: brightness where it starts, how strong, blur spread (quarter-res texels) and passes
  fx: { tracers: false, arcW: 0.035, tracerT: 0.09, tracerW: 0.05, holes: 300, holeSize: 0.16, aberPx: 5, lowHp: 0.3 }, // tracer life (s) and width (m); bullet holes kept and their size (m); set intro sweep (s, 0 = off); colour split on big hits (px); low-health pulse below this share of health
  dress: { standDepth: 4, standRise: 7.5, crowdTile: 14, crowdShade: 0.8, trussY: 10.5, bob: 0.06, jump: 0.35, sway: 0.12, chunk: 2.4, wave: 0.9, waveSpeed: 2.6, waveGap: 8, stains: 7, shadow: 1.3, feedW: 192, feedH: 108, jumboW: 4.2, jumboY: 8.6, confetti: 360, pyroT: 1.2, barL: 4.5, barH: 1.5, barAt: [0.62, 0.5, 0.4, 0.72, 0.3], barT: 0.9, haze: 12, hazeA: 0.022 }, // audience stands above the walls (m back, m up, m per crowd-art repeat, brightness), truss height; the crowd: idle bob, hype jump and sway (m), width of each knot of people that moves together (m), Mexican wave height (m), speed (rad/s) and min gap (s); old stains per set; blob shadow size per enemy scale (m); jumbotron feed resolution, screen width (m) and height it hangs at; confetti pieces per drop; pyro jet seconds; moving barriers: length, height (m), where they sit (fraction of the open floor), rise time (s); haze clouds per set and their opacity
  player: { jump: 7.5, airControl: 0.35, landHard: 9, poundMinH: 0.6, poundSpeed: 24, poundR: 4, poundPush: 12, poundStun: 0.6, poundDmg: 8, step: 0.55, speed: 9.5, accel: 70, hp: 100, radius: 0.4, eye: 1.6 },
  weapons: [
    { name: 'RIPPER', melee: true, rate: 0.06, range: 2.4, pellets: 1, spread: 0.04, radius: 0.16, force: 4, ammo: 0, shake: 0.05, kick: 0.01, sfx: 'saw' }, // Rampage only
    { name: 'PISTOL', dmg: 14, rate: 0.2, pellets: 1, spread: 0.012, radius: 0.15, force: 8, ammo: Infinity, shake: 0.05, kick: 0.07, sfx: 'pistol', alt: { kind: 'burst', n: 3, gap: 0.07, cost: 1, cd: 0.55 } },
    { name: 'BOOMSTICK', dmg: 5, rate: 0.8, pellets: 11, spread: 0.085, radius: 0.1, force: 14, ammo: 0, give: 16, shake: 0.22, kick: 0.2, sfx: 'shotgun', pick: 'shells', pickN: 8, alt: { kind: 'double', cost: 2, cd: 1.3 } },
    { name: 'MOLOTOV', throw: true, rate: 0.9, speed: 15, fireR: 2.6, fireT: 5, ammo: 0, give: 4, shake: 0.04, kick: 0.12, sfx: 'whoosh', pick: 'molotovs', pickN: 2 },
    { name: 'NAILER', dmg: 6, nail: true, rate: 0.075, speed: 75, spread: 0.018, radius: 0.1, force: 5, ammo: 0, give: 80, shake: 0.02, kick: 0.03, sfx: 'nail', pick: 'nails', pickN: 40, alt: { kind: 'scatter', n: 14, spread: 0.11, cost: 12, cd: 0.7 } }, // nails fly as fast projectiles and stay stuck where they land
    { name: 'MEAT ROCKET', rate: 0.85, rocket: true, speed: 32, radius: 2.4, ammo: 0, give: 5, shake: 0.18, kick: 0.15, sfx: 'rocket', pick: 'rockets', pickN: 3, alt: { kind: 'cluster', n: 5, split: 0.3, k: 0.6, cost: 2, cd: 1.4 } },
    // power guns: dropped once a set from set 2; ammo comes only from the pickup, and the gun is gone when it runs dry
    { name: 'SHREDDER', dmg: 4, power: 'mini', rate: 0.04, pellets: 1, spread: 0.045, radius: 0.11, force: 6, ammo: 0, give: 320, shake: 0.04, kick: 0.03, sfx: 'mini', color: 0xffd040, alt: { kind: 'buck', auto: true, pellets: 8, spread: 0.07, dmg: 5, cost: 6, cd: 0.22 } },
    { name: 'TESLA CANNON', power: 'tesla', beam: true, rate: 0.07, ammo: 0, give: 110, range: 16, targets: 4, chain: 7, dps: 0.9, stun: 0.35, shake: 0.02, kick: 0.01, sfx: 'tesla', color: 0x40c0ff, alt: { kind: 'surge', r: 10, dmg: 0.6, stun: 1.2, cost: 35, cd: 2 } }, // targets: enemies one burst arcs through; chain: max jump between them (m); dps: share of health per second each arc deals; stun: s an arcing enemy is frozen
    { name: 'SCRAP TORCH', power: 'flame', beam: true, rate: 0.05, ammo: 0, give: 170, range: 8, shake: 0.01, kick: 0.005, sfx: 'flamer', color: 0xff7020, alt: { kind: 'napalm', size: 1.8, speed: 14, fireR: 4.5, fireT: 8, cost: 25, cd: 1.2 } },
    { name: 'MICROWAVE', power: 'micro', beam: true, rate: 0.06, ammo: 0, give: 140, range: 11, cone: 0.86, dps: 0.45, combust: 0.8, shake: 0.01, kick: 0, sfx: 'micro', color: 0xb0ff40, alt: { kind: 'selfdestruct', r: 9, dmg: 3, delay: 2.2, beeps: [0, 0.7, 1.25, 1.6, 1.85, 2.0, 2.1], cost: 1, cd: 1 } }, // dps: share of an enemy's health cooked away per second in the beam; it combusts once combust of its health is gone
    { name: 'EXPLODING CHICKEN', power: 'chick', throw: true, rate: 0.9, speed: 13, blast: 1.25, ammo: 0, give: 5, shake: 0.04, kick: 0, sfx: 'cluck', color: 0xfff0c0, alt: { kind: 'flock', n: 5, spreadYaw: 1.8, up: 6, cost: 3, cd: 1.5 } }, // blast: explosion size vs a rocket's
  ],
  dome: { lift: 0, over: 1.5, h: 10, ribs: 12, ribR: 0.35, rings: [0.35, 0.68], tint: 0x8a8890, lit: 0x18161c, lamp: 0.55, red: 0.3, blink: 1.6 }, // the domed roof over each set: rises from the top of the stands (lift m), reaches over m past them, h m high; girder ribs and rings (rings at fractions of the rise); lamps where they cross (size m, share that blink red, s per blink)
  models: { selfLit: 0x3a3a3a, stageD: 12.8, stageH: 0.3, trussK: 2.8, jumboScreen: [0, -0.3, 1.32, 0.92, 0.8] }, // 3D set pieces: emissive self-light; stage diameter/height m; truss model-to-metre scale; jumbotron screen centre x,y, w,h and face z in model units
  traps: { saw: { speed: 1.6, r: 1.3, dmg: 18 }, flame: { cycle: 3, warn: 0.5, fire: 1.2, r: 1.6, dmg: 10 }, crusher: { cycle: 3.4, pad: 0.35, dmg: 80 }, sweeper: { spin: 1.1, cd: 0.5, dmg: 28, push: 2.5 } }, // set hazards: saw lane speed, hit radius m, damage per 0.25 s; flame vent cycle/warning/fire s, reach m, damage per 0.2 s; press s per slam, crush zone overhang m, damage; sweeper rad/s, hit cooldown s, damage, knockback m
  press: { post: 0.45, beam: 0.5, above: 1.6, rod: 0.28, sleeve: 1.2 }, // the crusher frame: corner post and beam thickness m, frame height above the raised head, piston rod radius, cylinder sleeve length
  trapdoor: { size: 2.2, chance: 0.4, open: 2.4, max: 4, spots: [[0.42, 0.62], [-0.42, -0.62], [-0.62, 0.42], [0.62, -0.42], [0.25, -0.75], [-0.25, 0.75], [0.75, 0.25], [-0.75, -0.25]] }, // floor trapdoors: m square; share of spawns that rise through one; s it stays open; per set; spots as fractions of the inner half-size
  wheel: { size: 5.5, drop: 14, reach: 3.5, paint: ['speed', 'health', 'health', 'pistol', 'fast', 'low', 'swarm', 'nohealth', 'nohealth', 'chicken', 'damage', 'prizes'], descend: 4.6, bulbZ: 0.02, bulbSize: 0.07, confettiPop: 90, spin: [9, 14], friction: 0.9, // the Wheel of Fate: size m, drop height, E reach m; paint: the model's painted segments, clockwise from the pointer; spin rad/s; friction; s it stays after
    health: 50, healthCap: 1.5, fastK: 2, swarmDelay: 3, swarm: 8, lowHp: 25, chickenSize: 1.3, chickenHp: 0.6, chickenSpeed: 1.25, chickenBlast: 0.5, cashN: 3, cashLife: 9, confetti: 60, prizeDrop: 0.4,
    prizes: [{ id: 'health', name: 'Bonus Health', good: true }, { id: 'speed', name: 'Double Speed', good: true }, { id: 'damage', name: 'Double Damage', good: true }, { id: 'pistol', name: 'Pistol Only' },
      { id: 'nohealth', name: 'No Health Drops' }, { id: 'fast', name: 'Fast Enemies' }, { id: 'swarm', name: 'Enemy Swarm' }, { id: 'chicken', name: 'Chicken Round!', good: true }, { id: 'low', name: 'Low Health' }, { id: 'prizes', name: 'Prize Explosion!', good: true }] },
  // alt: right click / left trigger. cost: ammo per use (a self-destruct takes it all); cd: s before either fire again
  enemy: {
    grunt:  { scale: 1.1, speed: [3.4, 4.6], melee: 10, hp: 40, score: 100 },
    gunner: { scale: 1.05, fireFrame: 4, speed: [2.4, 3.2], melee: 8, hp: 36, holdArms: true, fire: 2.1, burst: 3, burstGap: 0.1, spread: 0.035, shotSpeed: 30, shotDmg: 5, score: 150 },
    crawler: { scale: 1.35, speed: [3.3, 3.9], melee: 6, hp: 12, reach: 1.2, strafe: 1.2, score: 80, cadence: 3.6 }, // cadence: steps/s, scuttles faster than walkers
    bloater: { scale: 2.4, speed: [1.6, 2], melee: 15, hp: 90, score: 250 }, // a lumbering hulk, half again the grunts' size
    bomber: { scale: 1.05, speed: [6.4, 7.4], melee: 0, hp: 14, score: 140, bomb: { r: 2.2, fuse: 0.45, blast: 1.3 } }, // suicide bomber: sprints in, lights its fuse within r m and blows (blast vs a rocket's); shot first, it blows where it falls
    riot:   { scale: 1.08, speed: [2.4, 2.8], melee: 14, hp: 40, shield: 40, turn: 1.4, holdArms: true, score: 300 }, // shield: hits it takes
    boss:   { scale: 2.6, speed: [2.6, 2.6], melee: 30, hp: 380, fire: 1.4, shotSpeed: 16, shotDmg: 15, score: 5000 },
  },
  // Death rule: an enemy dies when weighted voxel damage reaches its hp, or it loses 65% of its torso (the skeleton shows first) or 40% of its head,
  // or its head or both legs come off. Weights = damage per voxel destroyed in that part.
  // dmg on a weapon: it is small arms - each hit paints a bullet wound and does dmg x dmgWeight[part] hp, with no voxels torn out
  // (the boomstick only inside deaths.gibRange; explosions and the ripper always carve)
  headshot: { spray: 14, mist: 0.9, flinch: 0.35, push: 2 }, // small-arms headshots: blood spray drops, mist size, flinch s, knockback
  dmgWeight: { head: 3, torso: 1.5, arm: 0.5, leg: 0.7 }, lethal: { torso: 0.65, head: 0.4 },
  limbBreak: 0.5, spawnGap: 0.9, aliveCap: 5, burst: { n: 3, gap: 0.35, lull: 3.5, lullDrop: 0.06, lullMin: 0.5, warn: 1.1, hold: 1.0, twoSidesFrom: 3 }, meleeWindup: 0.35, lunge: { range: 2.4, boost: 1.6 }, // aliveCap: + half the set number; burst: spawns come n at a time, gap s apart, then a lull (shorter by lullDrop per set cleared, down to lullMin of it); warn: s of siren and lit hatches before a wave; hold: s a new enemy waits at its hatch; a wave comes from 1 side, 2 from set twoSidesFrom+1; windup: s before a melee hit lands
   comboWindow: 2.5,
  // prizes drop on every 5-kill spree and on 3+ kills inside multiWindow seconds
  acid: { radius: 3, damage: 30, enemyDmg: 25 },
  prizes: { time: 12, life: 15, spreeEvery: 5, multiWindow: 1 },
  drops: { chance: 0.18, health: 25, weapon: 0.04 }, // weapon: chance a kill drops a gun you do not have yet
  rampage: { time: 10, speed: 1.35 }, // Rampage power-up: chainsaw, invulnerable, faster, double damage
  zoneGuns: [2, 4, 3, 5], // guns hidden in sets 2, 3, 4, 5 of each run (weapon indices); later sets get a random one
  kick: { r: 0.85, minSpeed: 1.2, carry: 0.6, add: 1.5, up: 8, headScale: 1.5, bounce: 0.45, stream: 0.3, bounceMin: 1.2, friction: 7, trail: 2.2, trailGap: 0.25, cd: 0.35 }, // severed heads on the floor: kick reach (m), slowest walk that kicks, share of your speed passed on + extra (m/s), lift, rolling friction, blood-trail seconds and spacing (m), cooldown
  fuel: { n: 7, speed: 16, lift: 3, spread: 0.05, grav: 15, drag: 1.2, life: 0.7, s0: 0.04, s1: 1.2, glow: 0.8, splash: 3 }, // flamethrower stream: blobs per shot, launch speed (m/s), upward kick, aim jitter, gravity, air drag, seconds alive, start/end size (m), brightness, floor fires per landing blob
  fire: { playerDps: 22, afterburn: 2.5, burnKill: 2.2 }, // burnKill: seconds alight before an enemy dies
};
// ---------- player options (saved in this browser) ----------
const DIFF = { easy: { dmg: 0.5, count: 0.7, speed: 0.7 }, normal: { dmg: 1, count: 1, speed: 1 }, hard: { dmg: 1.5, count: 1.3, speed: 1.3 }, nightmare: { dmg: 2, count: 1.6, speed: 1.6 } };
const GORE_K = { off: 0, low: 0.35, normal: 1, extreme: 2 }, GORE = () => Math.min(1, GORE_K[OPT.gore]);
const PIXEL = { chunky: 1 / 3, medium: 1 / 2, sharp: 1 };
const OPT = { difficulty: 'normal', volume: 70, musicVol: 100, sfxVol: 100, voiceVol: 100, fov: 75, sens: 100, gore: 'normal', pixel: 'chunky', shake: true, crt: false, godMode: false, infAmmo: false, allGuns: false };
try { const o = JSON.parse(localStorage.getItem('killshow-options') || '{}'); for (const k in OPT) if (k in o && typeof o[k] === typeof OPT[k]) OPT[k] = o[k]; } catch (e) {}
if (!DIFF[OPT.difficulty]) OPT.difficulty = 'normal'; if (!(OPT.gore in GORE_K)) OPT.gore = 'normal'; if (!PIXEL[OPT.pixel]) OPT.pixel = 'chunky';
const VOX = CFG.vox, HALF = CFG.room / 2;
