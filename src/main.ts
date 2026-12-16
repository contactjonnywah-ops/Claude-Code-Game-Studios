// Milestones 1–3: the house, a Sims-style orbit camera with wall cutaway, a poltergeist that
// floats through walls, one victim to scare to death, energy and power tiers 1–3, and the night
// clock from 9 pm to daybreak. The maths is in game/; what the checks drive is in hook.ts.
// Tuning: data/config.json; house: data/house.json; scares: data/abilities.json; the night and
// energy: data/night.json; the victim: data/victims/.

import * as THREE from 'three';
import config from '../data/config.json';
import abilitiesData from '../data/abilities.json';
import defaultHouse from '../data/house.json';
import traitsData from '../data/traits.json';
import { applyScare, decayFear, fearState, resolveScare, type Ability, type FearTuning, type Trait } from './game/fear';
import { formatTime, type Door } from './game/routine';
import { flightsOf, onStairs, stairFloor, stairHeight } from './game/stairs';
import nightData from '../data/night.json';
import { capFright, cappedTier, endHour, forbidden, isTarget, roomMult, type Twist } from './game/twists';
import { costAt, earnFromScare, isDaybreak, isWitching, newEnergy, periodAt, rangeFor, spend, tierFor, trickle, type Night } from './game/energy';
import { Effects, loadVfx } from './effects';
import { GhostFx } from './ghostfx';
import threatsData from '../data/threats.json';
import sfxData from '../data/sfx.json';
import ambienceData from '../data/ambience.json';
import { callsFor, exorcism, mash, within, type ThreatRules } from './game/threats';
import { Hunter, Priest, type Visitor } from './threats';
import scoringData from '../data/scoring.json';
import { scoreRound, verdict, type Score } from './game/score';
import { addNight, readRecord, type Achievement, type EmployeeRecord } from './game/record';
import achievementsData from '../data/achievements.json';
import { DeathScene, etherealise } from './deathscene';
import upgradesData from '../data/upgrades.json';
import { buy, effectsOf, newWallet, priceOf, type Upgrades, type Wallet } from './game/upgrades';
import settingsData from '../data/settings.json';
import { nextContract, readSettings, starTotal, unlocked, type Quality, type Settings, type Stars } from './game/progress';
import {
  STEP, approach, cameraOffset, cameraRelative, clamp, crossesWall, limitOrbit, stepToward, wallFaces,
  type Orbit, type Vec2,
} from './game/rules';
import { audioContext, clock, goTo, install, manual, params, seedFrom } from './hook';
import { Wipe, type WipeTuning } from './wipe';
import { creativity, judgeDeath, nerveOf, pickSentence, springOutcome, type Creativity, type CreativityRules, type HazardDef, type Nerve, type NerveCuts, type Sentence, type Verdict } from './game/hazards';
import { animate as animateHazard, buildHazards, updateHazards, type HazardProp } from './hazards';
import hazardsData from '../data/hazards.json';
import transitionsData from '../data/transitions.json';
import { Victim, type VictimData } from './victim';
import { Pet, type PetData } from './pet';
import { Sound, type BedDef } from './audio';
import { ghostModel, loadModels, personModel, reaperModel, treeProps } from './models';
import { Physics, type Prop } from './physics';
import { Pathfinder } from './navigation';
import tutorialData from '../data/tutorial.json';
import mortimerData from '../data/mortimer.json';
import { Quips, type MortimerData } from './game/quips';
import { asideKeyOf, reviewerOf, epilogueKey, letterKey, memoKey, openingKey, reaperKey, replyKey, reviewKey, spokenOf, type VoiceSource } from './game/voice';
import reviewsData from '../data/reviews.json';
const reviews = reviewsData as unknown as Record<'hr' | 'prudence', Record<string, string>>;
import letterVoice from '../assets/audio/hr-recall-letter.mp3?url';
import { loadable } from './game/inline';
import { seeded } from './game/behaviour';
import { Tutorial, type TutorialData } from './game/tutorial';
import { afterNight, endlessNight, newRun, type EndlessRun, type EndlessTuning } from './game/endless';
import endlessData from '../data/endless.json';
import { Telekinesis, chooseLift, flickVelocity, menaceFear, type LiftRule, type DragSample } from './telekinesis';
import { addObject, buildGarden, buildHouse, loadTextures, roomAt, type HouseData, type Interactable } from './world';

const v = <K extends keyof typeof config>(k: K): number => (config[k] as { value: number }).value;
// The contract: ?contract=<file name in data/contracts/>, the first by default. It names the house
// (data/houses/, data/house.json by default), the household and how many must die.
interface Contract {
  id: string; number: number; title: string; basePay: number; stars: number[]; next: string | null;
  victim?: string; victims?: string[]; needed?: number; house?: string; brief?: string;
  /** First-night guidance (data/tutorial.json) on this contract. */
  tutorial?: boolean;
  /** Mortimer's first line on this contract (playtest: every contract opened on the same one). */
  opening?: string;
  /** Act two's client requirement (src/game/twists.ts). */
  twist?: Twist;
  /** A letter (data/mortimer.json letters) read before the first try of this contract. */
  letter?: string;
  /** The campaign act, for the map's headings (1 when missing). */
  act?: number;
  /** Threats on their way regardless of Suspicion: game hour each arrives (21 = at the start). */
  arrive?: { priest?: number; hunter?: number };
  /** Shown on the results memo once this contract is done (the end of an act). */
  epilogue?: string;
  /** Endless mode: the night of the run, and how much tougher its victims are. */
  night?: number; resolveMult?: number;
}
const contracts = Object.values(import.meta.glob<Contract>('../data/contracts/*.json', { eager: true, import: 'default' })).sort((a, b) => a.number - b.number);
/** Saved progress and settings: the browser's storage, or memory where a sandboxed page has none. */
const store: Pick<Storage, 'getItem' | 'setItem' | 'removeItem'> = (() => {
  try { localStorage.getItem('scared-to-death.probe'); return localStorage; } catch {
    const m = new Map<string, string>();
    return { getItem: (k: string) => m.get(k) ?? null, setItem: (k: string, v: string) => void m.set(k, String(v)), removeItem: (k: string) => void m.delete(k) };
  }
})();
const readJson = (key: string): unknown => { try { return JSON.parse(store.getItem(key) ?? 'null'); } catch { return null; } };
// Endless mode (?endless=<night>): a campaign house and household, scaled up (src/game/endless.ts).
const ENDLESS = 'scared-to-death.endless';
const endlessN = Math.max(0, Math.floor(Number(params.get('endless')) || 0));
let run: EndlessRun | null = null;
if (endlessN) {
  // The run travels in the address (run=<seed>.<score>) as well as storage, so it survives a page with no storage.
  const old = readJson(ENDLESS) as EndlessRun | null, [rs, sc] = (params.get('run') ?? '').split('.').map(Number);
  if (params.get('run') === 'new' || !old && !rs) run = newRun(seedFrom(Math.floor(Math.random() * 2 ** 31)), old);
  else if (rs) run = { ...newRun(rs, old), score: sc || 0 };
  else run = { ...old!, over: false };
  run = { ...run, night: endlessN };
  store.setItem(ENDLESS, JSON.stringify(run));
}
const contract: Contract = run ? endlessNight(contracts, run.night, run.seed, endlessData as EndlessTuning) : contracts.find(c => c.id === params.get('contract')) ?? contracts[0];
/** Who signs tonight's performance review (and voices its note). */
const reviewer = reviewerOf(contract.act, !!run);
const houseFiles = import.meta.glob<typeof defaultHouse>('../data/houses/*.json', { eager: true, import: 'default' });
const house = (contract.house ? houseFiles[`../data/houses/${contract.house}.json`] : undefined) ?? defaultHouse;
const limits = { pitchMin: v('cameraPitchMin'), pitchMax: v('cameraPitchMax'), distMin: v('cameraDistMin'), distMax: v('cameraDistMax') };

// ---- House bounds, from the rooms of every floor (a tower can stand beside a low wing) ---
const rects = house.floors.flatMap(f => f.rooms.map(r => r.rect));
const bounds = {
  x0: Math.min(...rects.map(r => r[0])), z0: Math.min(...rects.map(r => r[1])),
  x1: Math.max(...rects.map(r => r[0] + r[2])), z1: Math.max(...rects.map(r => r[1] + r[3])),
};
const centre: Vec2 = { x: (bounds.x0 + bounds.x1) / 2, z: (bounds.z0 + bounds.z1) / 2 };
const floorY = (f: number): number => f * house.floorHeight;
/** The house's flights of stairs (none in a bungalow, one per storey in a tower). */
const flights = flightsOf(house.stairs);
type AbilityDef = Ability & {
  tier: number; text?: string;
  /** What it works on: a room, an object, a victim, the house; lift (telekinesis) or held (throw what telekinesis holds). */
  target: 'room' | 'object' | 'victim' | 'house' | 'lift' | 'held' | 'hazard';
  /** Only in the Final Destination prototype (priming hazards). */
  fd?: boolean;
  /** Telekinesis: what it can pick up (src/telekinesis.ts chooseLift). */
  lift?: LiftRule;
  /** Possess object: works on any object that affords one of these abilities. */
  via?: string[];
  /** Phobia illusion: conjures a phobia the player has found, drawn as looks[phobia]. */
  conjures?: 'known_phobia'; looks?: Record<string, string>;
};
const abilities = abilitiesData as AbilityDef[];
const night = nightData as Night;
// The household: ?victim=<file name in data/victims/> swaps in a single victim.
type HouseholdData = VictimData & { karma: number; reaperLine?: string; pet?: PetData; scream?: 'low' | 'high' };
const victimFiles = import.meta.glob<HouseholdData>('../data/victims/*.json', { eager: true, import: 'default' });
const householdData = (params.get('victim') ? [params.get('victim')!] : contract.victims ?? [contract.victim!])
  .map(id => victimFiles[`../data/victims/${id}.json`]).filter(Boolean)
  .map(d => contract.resolveMult ? { ...d, resolve: d.resolve * contract.resolveMult } : d);
const twist = contract.twist;
/** How many of the household must be scared to death (the contract says; all the targets by default). */
const targetCount = householdData.filter(d => isTarget(twist, d.id)).length;
const needed = Math.min(contract.needed ?? targetCount, targetCount);
type TraitDef = Trait & { callsHunter?: boolean; senseRange?: number; barkEvery?: number; barkSuspicion?: number; barkFear?: number; seeEvery?: number; seeSuspicion?: number };
const traitDefs = traitsData as unknown as Record<string, TraitDef>;
const fearTuning = (): FearTuning => ({
  comboWindow: v('comboWindow'), comboStep: v('comboStep'), comboMax: v('comboMax'),
  stateBonus: v('stateBonus'), decayPerSecond: v('fearDecayPerSecond'), decayDelay: v('fearDecayDelay'),
  fearMatch: v('fearMatch'), flightMargin: v('flightMargin'), flightScale: v('flightScale'), flightDecayPerSecond: v('flightDecayPerSecond'),
  settle: v('scareSettleSeconds'), rushDamp: v('rushDamp'), rushFlight: v('rushFlight'), timingBonus: v('timingBonus'),
  quietBoost: v('flightQuietBoost'), quietRamp: v('flightQuietRamp'),
});

// ---- Settings and campaign progress, kept between visits -------------------------------------
const SETTINGS = 'scared-to-death.settings', STARS = 'scared-to-death.stars';
let settings: Settings = readSettings(settingsData.defaults as Settings, readJson(SETTINGS));
const saveSettings = (): void => store.setItem(SETTINGS, JSON.stringify(settings));
const qualityOf = (q: Quality): { pixelRatio: number; shadows: boolean } => settingsData.quality[q];
/** How loud a recorded voice plays: master x voice level, silent when muted. */
const voiceVolume = (): number => store.getItem(MUTE) === '1' ? 0 : settings.volume * settings.voice;
/** Subtitle and aside text scale (settings.json subtitleSizes). */
const textScale = (): number => settingsData.subtitleSizes[settings.subtitleSize] ?? 1;
const stars = (): Stars => (readJson(STARS) ?? {}) as Stars;

// ---- Soul credits and upgrades, kept between contracts --------------------------------------
const shop = upgradesData as Upgrades;
const WALLET = 'scared-to-death.wallet';
/** Mortimer's employee record: lifetime stats and achievements (src/game/record.ts). */
const RECORD = 'scared-to-death.record';
const achievements = achievementsData.list as Achievement[];
let record: EmployeeRecord = readRecord(readJson(RECORD));
/** Achievements earned on tonight's night, shown on its memo. */
let nightEarned: Achievement[] = [];
let nightLogged = false;
/** Adds the finished night to the record (once) and notes any achievements it earned. */
function logNight(won: boolean): void {
  if (nightLogged) return;
  nightLogged = true;
  const dead = household.filter(o => o.v.mode === 'dead');
  const heaven = dead.filter(o => verdict(scoringData, o.data.karma) === 'heaven').length;
  const r = addNight(record, {
    contractId: run ? `endless-${contract.night}` : contract.id, won, why: won ? '' : state.lostWhy, endless: !!run,
    souls: dead.length, heaven, hell: dead.length - heaven,
    scares: Object.values(state.uses).reduce((n, k) => n + k, 0), powers: state.stats.abilities.length,
    phobiaHits: state.stats.phobiaHits, combos: state.stats.combos, stars: won ? state.score?.stars ?? 0 : 0,
    suspicion: state.suspicion, finishHour: won ? state.stats.finishHour : 0, credits: won ? state.score?.total ?? 0 : 0,
    runNights: run ? (won ? run.night - 1 : 0) : 0,
  }, achievements);
  record = r.record;
  nightEarned = r.earned;
  store.setItem(RECORD, JSON.stringify(record));
  if (nightEarned.length) note(`🏆 ${nightEarned.map(a => a.name).join(', ')}`);
}
function loadWallet(): Wallet {
  try { const w = JSON.parse(store.getItem(WALLET) ?? 'null') as Wallet | null; if (w) return w; } catch { /* fresh wallet */ }
  return newWallet(Number(store.getItem('scared-to-death.credits') ?? 0)); // credits banked before the shop existed
}
let wallet = loadWallet();
const saveWallet = (): void => store.setItem(WALLET, JSON.stringify(wallet));
const perks = effectsOf(shop, wallet);

// The poltergeist starts in the middle of the house, unless someone starts the night in that
// room: then in the nearest room on the ground floor with nobody in it (a dog would bark at once).
const spawn = ((): Vec2 => {
  const taken = new Set(householdData.map(d => d.start.room));
  if (!taken.has(roomAt(house.floors[0].rooms, centre.x, centre.z)?.name ?? '')) return { ...centre };
  const mid = ([x, z, w, d]: number[]): Vec2 => ({ x: x + w / 2, z: z + d / 2 });
  const free = house.floors[0].rooms.filter(r => !taken.has(r.name)).map(r => mid(r.rect))
    .sort((a, b) => Math.hypot(a.x - centre.x, a.z - centre.z) - Math.hypot(b.x - centre.x, b.z - centre.z));
  return free[0] ?? { ...centre };
})();

// ---- State --------------------------------------------------------------------------------
const state = {
  floor: 0,
  ghost: spawn,
  target: null as Vec2 | null, // a clicked point the ghost floats to
  orbit: limitOrbit({ focus: { ...centre }, yaw: v('cameraYawStart'), pitch: v('cameraPitchStart'), dist: v('cameraDistStart') }, limits) as Orbit,
  fadedWalls: 0,
  /** Seconds since 9:00 pm. */
  t: 0,
  /** When each ability can be used again (state.t). */
  ready: {} as Record<string, number>,
  energy: { ...newEnergy(night), current: night.energyStart + perks.energyBonus },
  tier: 1,
  witching: false,
  won: false,
  lost: false,
  lostWhy: '' as '' | 'daybreak' | 'deadline' | 'spared' | 'fled' | 'exorcised' | 'trapped' | 'recalled',
  /** Rushed scares in a row (playtest: spamming dragged on to sunrise with no word why). */
  rushedRun: 0,
  /** Whether each of the last few scares was rushed (spam recall). */
  recent: [] as boolean[],
  /** When any victim was last scared (spam is judged house-wide). */
  lastAnyScare: -Infinity,
  /** Spirit traps failed and survived tonight (threats.json hunter.escapesAllowed). */
  trapFails: 0,
  /** When Mortimer last pointed at the clues (config clueHintSeconds apart). */
  clueHintAt: -Infinity,
  /** Tonight's uses of each ability (a twist may limit them). */
  uses: {} as Record<string, number>,
  /** Set pieces (object ids) already played tonight: each works once a night. */
  setpieces: [] as string[],
  /** How sure the household is that the house is haunted, 0–100. */
  suspicion: 0,
  /** The priest's rite, 0–100: full is exorcism. */
  exorcism: 0,
  /** A devout victim praying cuts fright gains until then. */
  prayingUntil: -1,
  /** The spirit trap's escape mini-game, while caught. */
  capture: null as null | { presses: number; elapsed: number },
  /** For the score: what landed on the victim tonight. */
  stats: { abilities: [] as string[], combos: 0, phobiaHits: 0, finalFright: 0, finishHour: 0 },
  score: null as Score | null,
  /** What the player has found out about the victim: 'phobia:dolls', 'trait:deaf'. */
  known: [] as string[],
  doorLockedUntil: -1,
  /** Field notes for the case file: what clues and reactions told you. */
  notes: [] as string[],
};
const hour = (): number => Math.min(night.end, night.start + state.t / v('hourSeconds'));
const over = (): boolean => state.won || state.lost;

// ---- Screen ---------------------------------------------------------------------------------
const canvas = document.querySelector<HTMLCanvasElement>('#game')!;
const renderer = new THREE.WebGLRenderer({ canvas, antialias: true });
/** Touch device (or ?touch=1 to try the touch controls with a mouse). */
const coarse = matchMedia('(pointer: coarse)').matches || params.get('touch') === '1';
let touch = settings.touch === 'on' || (settings.touch === 'auto' && coarse);
// Resolution: capped by the device, then lowered or raised while playing to hold the frame rate.
let maxRatio = Math.min(devicePixelRatio || 1, touch ? v('maxPixelRatioTouch') : v('maxPixelRatio'), qualityOf(settings.quality).pixelRatio);
let pixelRatio = maxRatio;
renderer.setPixelRatio(pixelRatio);
// If the phone's graphics chip drops the game's drawing (memory, a driver reset), the canvas goes
// blank white. Ask for it back instead of giving up, and say what is happening meanwhile.
let glLost = 0;
const glNote = document.createElement('div');
glNote.style.cssText = 'position:fixed;inset:0;display:none;align-items:center;justify-content:center;background:#1b2236;color:#f3ead2;font:16px sans-serif;text-align:center;z-index:50;padding:20px';
glNote.innerHTML = '<div>The spirits are restoring the picture…<br><br><button style="font:15px sans-serif;padding:8px 16px">Reload</button></div>';
glNote.querySelector('button')!.onclick = () => location.reload();
document.body.append(glNote);
canvas.addEventListener('webglcontextlost', e => { e.preventDefault(); glLost++; glNote.style.display = 'flex'; });
canvas.addEventListener('webglcontextrestored', () => { glNote.style.display = 'none'; });
const view = new THREE.Scene();
view.background = new THREE.Color('#1b2236');
view.fog = new THREE.Fog('#1b2236', 40, 90);
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.shadowMap.enabled = qualityOf(settings.quality).shadows;
renderer.shadowMap.type = THREE.PCFShadowMap;
const camera = new THREE.PerspectiveCamera(45, 1, 0.1, 500);
const sky = new THREE.HemisphereLight('#b8c4ff', '#3a3040', 1.1);
view.add(sky);
const moon = new THREE.DirectionalLight('#c8d4ff', 1.4);
moon.position.set(-10, 22, 14);
moon.target.position.set(6, 0, 5);
moon.castShadow = true;
moon.shadow.mapSize.setScalar(touch ? 1024 : 2048);
Object.assign(moon.shadow.camera, { left: -16, right: 16, top: 16, bottom: -16, near: 1, far: 70 });
moon.shadow.bias = -0.0005;
view.add(moon, moon.target);

await Promise.all([loadModels(), loadTextures(), loadVfx()]); // Meshy models (data/models.json), before anything that uses them
const levels = buildHouse(view, house as HouseData);
// Room lamps (phone pass 2026-12-15): the house's own lamps are never drawn. A fixed pool of lights
// copies the lamps nearest the view on the floor in view, each frame. The number of lights never
// changes, so changing floor never recompiles every shader (a long freeze on a phone), and a phone
// lights fewer rooms at once (config lampPool / lampPoolTouch).
for (const lvl of levels) for (const lamp of lvl.lamps.values()) lamp.visible = false;
const lampPool = Array.from({ length: Math.max(1, Math.min(Math.max(...levels.map(l => l.lamps.size)), touch ? v('lampPoolTouch') : v('lampPool'))) }, () => {
  const l = new THREE.PointLight((house as HouseData).lampColor, 0, 0, 2);
  view.add(l);
  return l;
});
const lampAt = new THREE.Vector3();
/** Points the pool's lights at the lamps nearest the camera's focus on the floor in view. */
function poolLamps(): void {
  const f = state.orbit.focus, near = [...levels[state.floor].lamps.values()]
    .map(l => ({ l, d: Math.hypot(l.position.x - f.x, l.position.z - f.z) })).sort((a, b) => a.d - b.d);
  lampPool.forEach((p, i) => {
    const src = near[i]?.l;
    // Lamps near him shiver and dim as he passes (a cold draught, not a new light).
    const near2 = src ? Math.hypot(src.position.x - state.ghost.x, src.position.z - state.ghost.z) : Infinity;
    const shiver = near2 < v('lampShiverRange') ? 1 - (1 - near2 / v('lampShiverRange')) * (0.35 + 0.25 * Math.sin(t * 23 + i)) : 1;
    p.intensity = src ? src.intensity * shiver : 0;
    if (src) { p.position.copy(src.getWorldPosition(lampAt)); p.color.copy(src.color); p.distance = src.distance; p.decay = src.decay; }
  });
}
/** The house's set pieces (its one big scare each, Set piece power). */
const pieces = levels.flatMap(l => l.objects).filter(o => o.setpiece);
const lampBase = (house as HouseData).lampIntensity;
// Clues: a floating question mark over each one; drifting through it reads the clue as a subtitle
// (Jonny 2026-12-15, replacing the F inspect key). Voice lines go in assets/audio/clues/, named
// <victim id>-<what it reveals>.mp3 (phobia:dolls -> gerald_finch-phobia-dolls.mp3); a clue with
// no recording shows its subtitle for a time set by its length.
interface ClueMark { o: Interactable; voice: string; sprite: THREE.Sprite; lift: number }
const clueMarks: ClueMark[] = [];
const clueVoices = import.meta.glob<string>('../assets/audio/clues/*.mp3', { eager: true, query: '?url', import: 'default' });
let clueMat: THREE.SpriteMaterial | undefined;
/** A question-mark sprite on a floor (one shared material: it is never added or freed during play). */
function clueSprite(level: { group: THREE.Group }): THREE.Sprite {
  if (!clueMat) {
    const c = document.createElement('canvas'); c.width = c.height = 64;
    const g = c.getContext('2d')!;
    g.fillStyle = 'rgba(255,210,122,0.95)'; g.beginPath(); g.arc(32, 32, 28, 0, Math.PI * 2); g.fill();
    g.lineWidth = 4; g.strokeStyle = '#3a2a10'; g.stroke();
    g.fillStyle = '#3a2a10'; g.font = 'bold 44px Georgia, serif'; g.textAlign = 'center'; g.textBaseline = 'middle'; g.fillText('?', 32, 35);
    clueMat = new THREE.SpriteMaterial({ map: new THREE.CanvasTexture(c), depthTest: false, transparent: true });
  }
  const s = new THREE.Sprite(clueMat);
  s.scale.setScalar(touch ? 0.8 : 0.6);
  s.renderOrder = 5;
  level.group.add(s);
  return s;
}
/** One member of the household: their walker, file, traits, head label and pet. */
interface Occupant { v: Victim; data: HouseholdData; traits: TraitDef[]; first: string; label: HTMLDivElement; pet?: Pet; fledNoted?: boolean; seenAt: number; scaredAt?: number; wary?: Set<string>; misses?: number }
const household: Occupant[] = householdData.map(data => {
  for (const c of data.clues ?? []) {
    const o = addObject(levels[c.floor], house as HouseData, c.floor, c);
    if (o?.clue) clueMarks.push({ o, voice: `${data.id}-${o.clue.reveals.replace(':', '-')}`, sprite: clueSprite(levels[c.floor]), lift: 0 });
  }
  const vic = new Victim(data, house as HouseData, house.doors as Door[], () => ({
    walk: v('victimSpeed'), run: v('victimRunSpeed'), fallAsleep: v('fallAsleepSeconds'), flightAfterBlocked: v('flightAfterBlocked'), avoidRoom: v('avoidRoomSeconds'),
  }), () => state.t < state.doorLockedUntil);
  view.add(vic.body);
  const pet = data.pet ? new Pet(data.pet, vic.pos.clone().add(new THREE.Vector3(0.6, 0, 0.4))) : undefined;
  if (pet) view.add(pet.body);
  const label = panel('transform:translate(-50%,-100%);text-align:center;font-size:12px;white-space:nowrap');
  return { v: vic, data, traits: data.traits.map(id => traitDefs[id]).filter(t => t && !t.later), first: data.first ?? data.name.split(' ')[0], label, pet, seenAt: 0 };
});
// The occupant in focus: the case file, the death scene and messages about "the victim" use them.
let victim: Victim, victimData: HouseholdData, victimTraits: TraitDef[], first: string, focusIx = 0;
function setFocus(o: Occupant): void { focusIx = household.indexOf(o); victim = o.v; victimData = o.data; victimTraits = o.traits; first = o.first; }
setFocus(household[0]);
const isAlive = (w: Victim): boolean => w.mode !== 'dead' && w.mode !== 'gone';
const deadCount = (): number => household.filter(o => o.v.mode === 'dead' && isTarget(twist, o.data.id)).length;
const effects = new Effects(view, () => state.t);
const threats = threatsData as ThreatRules & typeof threatsData;
const visitorSpeed = (): number => threats.visitorSpeed;
const priest = new Priest(threats.priest, house as HouseData, house.doors as Door[], visitorSpeed, () => threats.priest);
const hunter = new Hunter(threats.hunter, house as HouseData, house.doors as Door[], visitorSpeed, () => threats.hunter);
const visitors: Visitor[] = [priest, hunter];
// Physics: the house is solid, loose things tumble, runners shove and trip (data/physics.json).
const physics = new Physics(house as HouseData, levels);
const tk = new Telekinesis(view, physics);
/** Where the mouse is over the canvas (screen px), for aiming a throw; null on touch or before it moves. */
let mouseAt: { x: number; y: number } | null = null;
// Walking paths around walls, the stairwell and solid furniture where it stands now.
const nav = new Pathfinder(house as HouseData, physics.d.nav, y => physics.solidBoxes(y));
for (const o of household) {
  o.v.physics = physics; o.v.nav = nav;
  // Nobody starts the night standing inside the furniture their routine spot is on.
  const at = nav.stopFor(o.v.floor, { x: o.v.pos.x, z: o.v.pos.z });
  o.v.pos.x = at.x; o.v.pos.z = at.z;
  physics.addPerson(o.v);
}
for (const v of visitors) v.nav = nav;
/** First-night guidance, on a tutorial contract until skipped (Settings brings it back). */
// ---- Final Destination prototype (doc "Scared to Death: Final Destination redesign") ----------
// The contract names exactly how the victim must die; Mortimer primes hazards and frightens the
// victim into them. Fright becomes a nerve state and never kills on its own. On for contracts
// with sentences in data/hazards.json, when Settings asks for it or with ?fd=1.
const FD = hazardsData as unknown as { nerve: NerveCuts; fearCap: number; primeCost: number; primeReach: number; flinchSeconds: number; deathDelay: number; residue: { prime: number; scare: number }; creativity: CreativityRules & { creditsPerPoint: number; herdSeconds: number }; houses: Record<string, HazardDef[]>; sentences: Record<string, Sentence[]> };
const fdSentences = FD.sentences[contract.id] ?? [];
const fdMode = !run && fdSentences.length > 0 && !!FD.houses[contract.house ?? 'house'] && (params.get('fd') === '1' || (settings.finalDestination && params.get('fd') !== '0'));
const sentence: Sentence | null = fdMode ? pickSentence(fdSentences, Math.random(), params.get('sentence')) : null;
const hazardProps: HazardProp[] = fdMode ? buildHazards(FD.houses[contract.house ?? 'house'], levels, touch) : [];
/** How tonight's death went against the sentence, and by which hazard. */
let fdResult: { hazard: string; verdict: Verdict; hour: number; flair: Creativity } | null = null;
/** Game time the death scene starts, after the body has landed. */
let fdDeathAt = 0, fdBriefed = false;
/** Spectral residue left per room (priming, scares): the priest and hunter will follow it (next step). */
const residue: Record<string, number> = {};
if (!fdMode) { const i = abilities.findIndex(a => a.fd); if (i >= 0) abilities.splice(i, 1); }
const nerve = (o: Occupant): Nerve => nerveOf(o.v.mind.fear, FD.nerve);
const NERVE_NAME: Record<Nerve, string> = { calm: 'Calm', jumpy: 'Jumpy', rattled: 'Rattled', panicking: 'Panicking' };
let tutorial: Tutorial | null = !fdMode && contract.tutorial && (params.get('tutorial') === '1' || (!manual && settings.tutorial)) ? new Tutorial(tutorialData as TutorialData) : null;
const tutor = (flag: string): void => tutorial?.happen(flag, state.t);
/** Mortimer, the player's ghost: his asides, seeded so a night plays the same way twice. */
const mort = new Quips(mortimerData as MortimerData, seeded(v('seed') * 7919 + [...contract.id].reduce((h, c) => (h * 31 + c.charCodeAt(0)) % 100003, 0)));
const quip = (event: string, name = first): void => { mort.happen(event, state.t, name); };
/** Who has already crossed into the Flight danger zone (Mortimer warns once each time). */
const bolting = new Set<Occupant>();
/** HR reading the recall notice aloud (Jonny's ElevenLabs recording), over the intro. */
const letter = new Audio(loadable(letterVoice));
letter.preload = 'auto';
// ---- Voice: recorded lines (Jonny's ElevenLabs takes) in assets/audio/voice/, named by src/game/voice.ts.
// One voice at a time; a missing recording is skipped, so text alone still works.
const voiceFiles = import.meta.glob<string>('../assets/audio/voice/**/*.mp3', { eager: true, query: '?url', import: 'default' });
const voiceUrl = (key: string): string | undefined => voiceFiles[`../assets/audio/voice/${key}.mp3`];
let voiceNow: HTMLAudioElement | null = null, voiceQueue: string[] = [];
const voiceBusy = (): boolean => !!voiceNow && !voiceNow.paused && !voiceNow.ended;
/** Plays recordings (urls) one after another, stopping whatever is playing. Returns the first, or null. */
function speakUrls(urls: string[]): HTMLAudioElement | null {
  voiceNow?.pause();
  voiceQueue = urls.slice();
  return speakNext();
}
function speakNext(): HTMLAudioElement | null {
  const url = voiceQueue.shift();
  if (!url) { voiceNow = null; return null; }
  const a = new Audio(loadable(url));
  a.volume = voiceVolume();
  a.addEventListener('ended', () => { if (voiceNow === a) speakNext(); });
  voiceNow = a;
  void a.play().catch(() => undefined);
  return a;
}
/** Speaks the recorded lines among these keys, in order; null if none is recorded. */
const speak = (keys: string[]): HTMLAudioElement | null => speakUrls(keys.map(voiceUrl).filter((u): u is string => !!u));
/** Lines voiced so far (by key), for tests: the game asks for a key whether or not it is recorded. */
const voiceAsked: string[] = [];
const ask = (keys: string[]): HTMLAudioElement | null => { voiceAsked.push(...keys); return speak(keys); };
const md = mortimerData as MortimerData & VoiceSource;
/** The aside whose recording is playing (subtitles off hides it while it speaks). */
let asideVoiced: object | null = null;
let asideSeen: object | null = null, actLetterRead = false, memoSpoken = false;
/** A new aside: play its recording (if one is not already speaking), keep it up while it plays. */
function voiceAside(): void {
  const line = mort.line;
  if (!line || line === asideSeen) return;
  asideSeen = line;
  const key = line.event === 'opening' ? openingKey(contract.id) : asideKeyOf(md, line.event, line.raw);
  if (!key || (voiceBusy() && line.event !== 'opening')) { if (key) voiceAsked.push(key); return; }
  const a = ask([key]);
  if (!a) return;
  asideVoiced = line;
  if (line.raw.includes('{name}')) line.text = spokenOf(md, line.raw); // the words in the recording
  a.addEventListener('loadedmetadata', () => { if (isFinite(a.duration)) line.until = Math.max(line.until, state.t + a.duration + 0.4); });
}
/** Starts the reading if it isn't playing (browsers allow sound only after a tap or key). */
function readLetter(): void {
  if (scene === 'intro' && contract.letter && !actLetterRead) { actLetterRead = true; ask([letterKey(contract.letter), replyKey(contract.letter)]); return; }
  if (scene !== 'intro' || contract.letter || !letter.paused || letter.ended) return;
  letter.volume = voiceVolume();
  letter.play().catch(() => { /* blocked until the player taps */ });
}
/** Stops the reading (leaving the intro). */
function endLetter(): void { letter.pause(); if (voiceQueue.length || voiceBusy()) { voiceQueue = []; voiceNow?.pause(); } }
// After HR's recall notice, Mortimer's reply.
letter.addEventListener('ended', () => { if (scene === 'intro') ask([replyKey('intro')]); });
/** His note on the results memo or performance review, picked once. */
let memoNote: string | null = null;
/** How far the ghost has drifted (tutorial: has the player tried moving yet?). */
let drifted = 0, driftFrom = { x: 0, z: 0 };
effects.loose = o => physics.loose(o);
/** One physics step: people's capsules follow them, then trips knock runners flat. */
function physicsStep(dt: number): void {
  for (const o of household) physics.movePerson(o.v, o.v.pos, dt, o.v.running && !o.v.limp && isAlive(o.v));
  for (const trip of physics.step(dt)) {
    const who = trip.who as Victim;
    who.stagger(trip.kind, trip.dir, trip.strength, trip.momentum);
    if (trip.kind === 'hit' && trip.momentum) struck(who, trip.momentum);
  }
}
// A ghost-hunting victim has the hunter in the house from the start.
if (householdData.some(d => d.traits.some(id => traitDefs[id]?.callsHunter))) hunter.call(0);
// A contract can send them anyway (the finale: Eternal Holdings' surveyor and the house blessing).
if (contract.arrive?.hunter !== undefined) hunter.call(Math.max(0, (contract.arrive.hunter - night.start) * v('hourSeconds')));
if (contract.arrive?.priest !== undefined) priest.call(Math.max(0, (contract.arrive.priest - night.start) * v('hourSeconds')));
view.add(priest.body, hunter.body);
const ghostAt = (): { x: number; z: number; floor: number } => ({ ...state.ghost, floor: state.floor });
const posOf = (w: { pos: THREE.Vector3; floor: number }): { x: number; z: number; floor: number } => ({ x: w.pos.x, z: w.pos.z, floor: w.floor });
view.userData.camera = camera; // for words that face the camera
buildGarden(view, house as HouseData, treeProps.bareTrees.includes(contract.house ?? ''));

const outfit = shop.outfits.find(o => o.id === wallet.wearing) ?? shop.outfits[0];
// The poltergeist: a classic sheet ghost, a lathed dome with a wavy hem, hollow eyes and an "oo" mouth.
const ghost = new THREE.Group();
const sheetGeo = new THREE.LatheGeometry(Array.from({ length: 14 }, (_, i) => {
  const k = i / 13; // 0 = crown, 1 = hem
  return new THREE.Vector2(k < 0.45 ? Math.sin((k / 0.45) * Math.PI / 2) * 0.38 : 0.38 + (k - 0.45) * 0.22, 0.6 - k * 1.15);
}), 28);
const hem = sheetGeo.attributes.position;
for (let i = 0; i < hem.count; i++) if (hem.getY(i) < -0.45) hem.setY(i, hem.getY(i) + Math.sin(Math.atan2(hem.getZ(i), hem.getX(i)) * 7) * 0.07);
sheetGeo.computeVertexNormals();
const sheet = new THREE.Mesh(sheetGeo, new THREE.MeshStandardMaterial({ color: outfit.color, emissive: outfit.glow, emissiveIntensity: 0.55, transparent: true, opacity: 0.88, side: THREE.DoubleSide, roughness: 0.6 }));
sheet.castShadow = true;
const hollow = new THREE.MeshBasicMaterial({ color: '#0a0a14' });
for (const x of [-0.12, 0.12]) { const e = new THREE.Mesh(new THREE.SphereGeometry(0.065, 10, 8), hollow); e.position.set(x, 0.38, 0.32); e.scale.z = 0.4; ghost.add(e); }
const mouth = new THREE.Mesh(new THREE.TorusGeometry(0.05, 0.02, 6, 12), hollow);
mouth.position.set(0, 0.2, 0.36);
ghost.add(sheet, mouth);
ghost.add(new THREE.PointLight(outfit.glow, 2, 4, 2)); // the ghost's own eerie glow
// The Meshy poltergeist replaces the sheet where there is one; the outfit tints its glow.
const ghostRig = ghostModel(), ghostMesh = ghostRig?.root;
/** Mortimer's animation (src/anims.ts GHOST_CLIPS): the clip playing, and when he last used a power. */
let ghostClip = '', ghostForced = '';
/** His one-off expressions (Boo, Phase, Yawn, Flinch, Shrug, Chuffed): which, and when it started; and the next one waiting. */
let act = { name: '', at: -Infinity, played: -Infinity }, actNext: { name: string; at: number } | null = null, ghostBusyAt = 0;
/** Plays one of his expressions now, or after `delay` seconds (a Chuffed waits for the Boo to land). */
function ghostAct(name: string, delay = 0): void {
  if (delay > 0) { actNext = { name, at: t + delay }; return; }
  act = { name, at: t, played: act.played };
  ghostBusyAt = t;
}
/** Picks his clip for the moment and eases into it. */
function animateGhost(dt: number, speed: number): void {
  if (!ghostRig) return;
  if (actNext && t >= actNext.at) { ghostAct(actNext.name); actNext = null; }
  if (speed > 0.05) ghostBusyAt = t;
  // Left alone too long (not moving, no powers), he stretches and yawns.
  if (scene === 'play' && t - ghostBusyAt > v('ghostBoredSeconds')) ghostAct('Yawn');
  const one = ghostRig.actions.get(act.name), acting = !!one && t - act.at < one.getClip().duration;
  const want = ghostForced || (scene === 'trap' ? 'Struggle' : scene === 'death' || scene === 'results' ? 'Gloat'
    : acting ? act.name : speed > v('ghostDriftSpeed') ? 'Drift' : 'Float');
  if (want !== ghostClip || (acting && want === act.name && act.played !== act.at)) {
    if (acting && want === act.name) act.played = act.at;
    const next = ghostRig.actions.get(want)!, prev = ghostRig.actions.get(ghostClip);
    next.reset().setEffectiveWeight(1).play();
    if (prev && prev !== next) prev.crossFadeTo(next, acting ? 0.12 : 0.35, false);
    ghostClip = want;
  }
  ghostRig.mixer.update(dt);
}
/** Where Mortimer was last frame, the way he is heading, and the way he faces now (easing round to it). */
let ghostWas = { x: NaN, z: NaN }, ghostHeading = NaN, ghostFacing = NaN, ghostDrawnAt = 0;
if (ghostMesh) {
  for (const c of ghost.children) if (!(c as THREE.Light).isLight) c.visible = false;
  ghostMesh.position.y = -0.55;
  ghostMesh.traverse(o => { const m = (o as THREE.Mesh).material as THREE.MeshStandardMaterial | undefined; if (m?.emissive) { m.emissive.set(outfit.glow); m.emissiveIntensity = 0.18; m.transparent = true; m.opacity = 0.92; } });
  ghost.add(ghostMesh);
}
view.add(ghost);
/** His trail of wisps and the frost under him (src/ghostfx.ts). */
const ghostFx = new GhostFx(view, (c, sz) => effects.glow(c, sz), outfit.glow, { trailEvery: v('trailEvery'), trailLife: v('trailLife'), trailSize: v('trailSize'), frostSize: v('frostSize'), frostOpacity: v('frostOpacity') });
const marker = new THREE.Mesh(new THREE.RingGeometry(0.25, 0.35, 24), new THREE.MeshBasicMaterial({ color: '#6fa8ff' }));
marker.rotation.x = -Math.PI / 2;
marker.visible = false;
view.add(marker);

// Small screens: the top bar wraps, the ability bar scrolls, the help line shrinks.
const css = document.createElement('style');
css.textContent = `
  body { -webkit-user-select:none; user-select:none; -webkit-touch-callout:none; touch-action:none; }
  #abilities { touch-action:pan-x; }
  #abilities > div { pointer-events:auto; cursor:pointer; flex:none; }
  #touchpad button { width:52px; height:52px; border-radius:50%; border:0; background:rgba(20,18,30,0.75); color:#eee; font:bold 20px sans-serif; pointer-events:auto; touch-action:none; }
  #touchpad button:active, #touchpad button.on { background:rgba(111,168,255,0.7); }
  @media (max-height: 500px) {
    #touchpad { flex-direction:row !important; flex-wrap:wrap; width:100px; justify-content:flex-end; bottom:calc(80px + env(safe-area-inset-bottom)) !important; }
    #touchpad button { width:44px; height:44px; font-size:17px; }
  }
  @media (max-width: 820px), (max-height: 500px) {
    #topbar { height:auto !important; flex-wrap:wrap; gap:3px 10px !important; padding:4px 8px !important; font-size:11px !important; }
    #topbar .meter { width:44px !important; }
    #abilities { left:0 !important; right:0; transform:none !important; width:auto !important; max-width:none !important; flex-wrap:nowrap !important; justify-content:flex-start !important; overflow-x:auto; padding:0 8px; scrollbar-width:none; }
    #abilities > div { flex:none; min-width:46px !important; font-size:11px !important; }
    #help { font-size:11px !important; }
  }
  @media (max-width: 520px) {
    .stamp { position:static !important; display:block; width:max-content; margin:2px 0 12px auto; font-size:16px !important; border-width:3px !important; }
  }`;
document.head.appendChild(css);
// Screen transitions: ink covers the screen before a contract or menu loads and draws back after.
// Off under ?manual=1 (tests step the game and screenshot it) unless ?wipe=1.
const wipe = new Wipe(document.body, transitionsData as WipeTuning, !manual || params.get('wipe') === '1');
let leaving = false;
/** Loads another contract or menu once the ink has covered the screen. */
function leave(query: string): void {
  if (leaving) return;
  leaving = true;
  void wipe.cover().then(() => goTo(query));
}
const hud = document.createElement('div');
hud.id = 'help';
hud.style.cssText = 'position:fixed;left:calc(12px + env(safe-area-inset-left));top:50px;color:#eee;font:12px sans-serif;opacity:.85;pointer-events:none;line-height:1.5;text-shadow:0 1px 2px #000';
document.body.appendChild(hud);
function panel(css: string): HTMLDivElement {
  const d = document.createElement('div');
  d.style.cssText = `position:fixed;color:#eee;font:14px sans-serif;pointer-events:none;text-shadow:0 1px 2px #000;${css}`;
  document.body.appendChild(d);
  return d;
}
const top = panel('left:0;right:0;top:0;height:42px;display:flex;align-items:center;gap:16px;padding:0 calc(14px + env(safe-area-inset-right)) 0 calc(14px + env(safe-area-inset-left));font-size:13px;overflow:hidden;background:rgba(14,12,22,0.85);pointer-events:auto;white-space:nowrap');
top.id = 'topbar';
const memo = panel('inset:0;display:none;align-items:safe center;justify-content:center;background:rgba(0,0,0,0.5);pointer-events:auto;overflow-y:auto;padding:12px 0;box-sizing:border-box;z-index:5');
const menu = panel('inset:0;display:none;align-items:safe center;justify-content:safe center;background:radial-gradient(ellipse at center, rgba(10,8,20,0.35), rgba(6,4,14,0.85));pointer-events:auto;z-index:10;text-shadow:none;overflow:auto');
menu.id = 'menu';
memo.addEventListener('click', e => {
  const goTo = (e.target as HTMLElement).closest('[data-go]')?.getAttribute('data-go');
  if (goTo === 'next' && contract.next) go(contract.next);
  if (goTo === 'replay') go(contract.id);
  if (goTo === 'newrun') go('endless-new');
  if (goTo === 'shop' || goTo === 'back') { shopOpen = !shopOpen; }
  if (goTo === 'map') bankRun();
  if (goTo === 'map') toMenu('map');
  if (goTo === 'intro') { scene = 'play'; endLetter(); }
  if (goTo === 'listen') readLetter();
  const id = (e.target as HTMLElement).closest('[data-buy]:not([disabled])')?.getAttribute('data-buy');
  if (id) shopBuy(id);
});
const caseFile = panel('inset:0;display:none;align-items:center;justify-content:center;background:rgba(0,0,0,0.5);pointer-events:auto;text-shadow:none');
top.addEventListener('click', e => { if ((e.target as HTMLElement).closest('#file-btn')) toggleFile(); });
caseFile.addEventListener('click', e => {
  const who = (e.target as HTMLElement).closest('[data-who]')?.getAttribute('data-who');
  if (who !== null && who !== undefined) { setFocus(household[Number(who)]); return; }
  if (e.target === caseFile || (e.target as HTMLElement).closest('#file-close')) toggleFile();
});
function toggleFile(): void { scene = scene === 'file' ? 'play' : scene === 'play' ? 'file' : scene; if (scene === 'file') tutor('file'); }
const meter = (v: number, colour: string, w = 90): string =>
  `<span class="meter" style="display:inline-block;width:${w}px;height:8px;background:#333;border-radius:4px;overflow:hidden;vertical-align:middle"><span style="display:block;height:100%;width:${Math.min(100, v)}%;background:${colour}"></span></span>`;
const bar = panel('left:50%;bottom:calc(14px + env(safe-area-inset-bottom));transform:translateX(-50%);display:flex;flex-wrap:wrap;justify-content:center;gap:5px;width:max-content;max-width:96vw');
bar.id = 'abilities';
// Tap or click an ability to use it, just like its key.
bar.addEventListener('click', e => { const k = (e.target as HTMLElement).closest('[data-key]')?.getAttribute('data-key'); if (k) hit.add(k); });
const toast = panel('left:50%;bottom:calc(92px + env(safe-area-inset-bottom));transform:translateX(-50%);max-width:min(560px, 90vw);text-align:center;font-size:16px;background:rgba(20,18,30,0.8);padding:6px 14px;border-radius:6px');
// First-night guidance: one step at a time, under the top bar (tests turn it on with ?tutorial=1).
const tutorBox = panel('left:50%;transform:translateX(-50%);width:min(620px, 92vw);box-sizing:border-box;font-size:15px;line-height:1.4;background:rgba(32,26,52,0.92);border:1px solid #8fb8ff;padding:8px 12px;border-radius:8px;display:flex;gap:10px;align-items:center;pointer-events:auto');
tutorBox.id = 'tutorial';
tutorBox.addEventListener('click', e => { if ((e.target as HTMLElement).closest('[data-tut="skip"]')) { tutorial = null; settings = { ...settings, tutorial: false }; saveSettings(); } });
// Mortimer's asides (data/mortimer.json), bottom left above the powers.
const mortBox = panel('left:calc(12px + env(safe-area-inset-left));max-width:min(360px, 44vw);font:italic 15px Georgia,serif;line-height:1.35;background:rgba(18,30,40,0.88);border-left:3px solid #9fe0ff;padding:7px 12px;border-radius:6px;display:none');
mortBox.id = 'mortimer';
const banner = panel('inset:0;display:flex;align-items:center;justify-content:center;flex-direction:column;font-size:34px;text-align:center');
const shown = new Map<HTMLElement, string>();
function say(el: HTMLElement, html: string): void { if (shown.get(el) !== html) { el.innerHTML = html; shown.set(el, html); } }
let toastUntil = 0;
function note(text: string): void { say(toast, text); toastUntil = state.t + 2.5; }
const fearColour = (f: number): string => `hsl(${120 - f * 1.2},70%,50%)`;

function fit(): void {
  renderer.setSize(innerWidth, innerHeight);
  camera.aspect = innerWidth / innerHeight;
  // Portrait phone: widen the view so the house still fits across the screen.
  camera.fov = camera.aspect < 1 ? 45 * v('portraitFovScale') : 45;
  camera.updateProjectionMatrix();
  draw();
}

// ---- Input ---------------------------------------------------------------------------------
const down = new Set<string>(), hit = new Set<string>();
const pressed = (code: string): boolean => hit.has(code);
addEventListener('keydown', e => {
  if (!e.repeat) { down.add(e.code); hit.add(e.code); }
  if (e.code.startsWith('Arrow') || e.code.startsWith('Page') || e.code === 'Tab' || e.code === 'Space') e.preventDefault();
});
addEventListener('keyup', e => down.delete(e.code));
addEventListener('blur', () => down.clear());

let dragging = false, dragFrom = { x: 0, y: 0 };
canvas.addEventListener('contextmenu', e => e.preventDefault());
// Touch: tap moves the ghost, one finger drags to rotate, two fingers pinch to zoom and drag to pan.
const fingers = new Map<number, { x: number; y: number }>();
let tapFrom: { x: number; y: number } | null = null, pinch = { d: 0, x: 0, y: 0 };
const twoFingers = (): { d: number; x: number; y: number } => {
  const [a, b] = [...fingers.values()];
  return { d: Math.hypot(a.x - b.x, a.y - b.y), x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 };
};
canvas.addEventListener('pointerdown', e => {
  if (e.pointerType === 'touch') {
    try { canvas.setPointerCapture(e.pointerId); } catch { /* synthetic pointer */ }
    fingers.set(e.pointerId, { x: e.clientX, y: e.clientY });
    if (scene === 'trap') hit.add('Space'); // mash: every tap counts
    if (aiming && fingers.size === 1 && scene === 'play') { aimFinger = e.pointerId; aimScreen = { x: e.clientX, y: e.clientY }; tapFrom = null; return; }
    if (fingers.size === 1 && scene === 'play') {
      const p = pickProp(e.clientX, e.clientY);
      if (p && grab(p, e.pointerId, e.clientX, e.clientY)) { tapFrom = null; return; }
    }
    if (fingers.size === 1) tapFrom = { x: e.clientX, y: e.clientY };
    else { tapFrom = null; if (fingers.size === 2) pinch = twoFingers(); }
    return;
  }
  if (e.button === 2) { dragging = true; dragFrom = { x: e.clientX, y: e.clientY }; canvas.setPointerCapture(e.pointerId); }
  if (e.button === 0 && scene === 'play' && aiming) { aimScreen = { x: e.clientX, y: e.clientY }; throwAimed(); return; }
  if (e.button === 0 && scene === 'play') {
    const p = pickProp(e.clientX, e.clientY);
    if (p && grab(p, e.pointerId, e.clientX, e.clientY)) { try { canvas.setPointerCapture(e.pointerId); } catch { /* synthetic pointer */ } return; }
    clickFloor(e.clientX, e.clientY);
  }
});
canvas.addEventListener('pointermove', e => {
  if (e.pointerType === 'mouse') mouseAt = { x: e.clientX, y: e.clientY };
  if (aiming && aimFinger === e.pointerId) { aimScreen = { x: e.clientX, y: e.clientY }; fingers.set(e.pointerId, aimScreen); return; }
  if (drag && drag.id === e.pointerId) { dragToScreen(e.clientX, e.clientY); if (e.pointerType === 'touch') fingers.set(e.pointerId, { x: e.clientX, y: e.clientY }); return; }
  if (e.pointerType === 'touch') {
    const was = fingers.get(e.pointerId);
    if (!was) return;
    const now = { x: e.clientX, y: e.clientY };
    fingers.set(e.pointerId, now);
    if (fingers.size === 1) {
      if (tapFrom && Math.hypot(now.x - tapFrom.x, now.y - tapFrom.y) < v('tapSlopPixels')) return;
      tapFrom = null;
      const k = v('cameraDragDegPerPixel');
      rotate(-(now.x - was.x) * k, (now.y - was.y) * k);
    } else if (fingers.size === 2) {
      const p = twoFingers();
      if (pinch.d > 0) state.orbit = limitOrbit({ ...state.orbit, dist: state.orbit.dist * (pinch.d / Math.max(p.d, 1)) }, limits);
      const k = state.orbit.dist * v('touchPanPerPixel');
      const pan = cameraRelative((p.y - pinch.y) * k, -(p.x - pinch.x) * k, state.orbit.yaw);
      state.orbit = { ...state.orbit, focus: clampToHouse({ x: state.orbit.focus.x + pan.x, z: state.orbit.focus.z + pan.z }) };
      pinch = p;
    }
    return;
  }
  if (!dragging) return;
  const k = v('cameraDragDegPerPixel');
  rotate(-(e.clientX - dragFrom.x) * k, (e.clientY - dragFrom.y) * k);
  dragFrom = { x: e.clientX, y: e.clientY };
});
const lift = (e: PointerEvent): void => {
  if (drag && drag.id === e.pointerId) { release(); fingers.delete(e.pointerId); tapFrom = null; return; }
  if (aiming && aimFinger === e.pointerId) { aimScreen = { x: e.clientX, y: e.clientY }; fingers.delete(e.pointerId); throwAimed(); return; }
  if (e.pointerType === 'touch') {
    if (fingers.delete(e.pointerId) && tapFrom && fingers.size === 0 && scene === 'play') clickFloor(e.clientX, e.clientY);
    if (fingers.size === 2) pinch = twoFingers();
    tapFrom = null;
    return;
  }
  if (e.button === 2) dragging = false;
};
canvas.addEventListener('pointerup', lift);
canvas.addEventListener('pointercancel', e => { if (drag?.id === e.pointerId) drag = null; if (aimFinger === e.pointerId) { aimFinger = -1; aimScreen = null; } fingers.delete(e.pointerId); tapFrom = null; dragging = false; });
canvas.addEventListener('wheel', e => {
  e.preventDefault();
  const f = v('cameraZoomFactor');
  state.orbit = limitOrbit({ ...state.orbit, dist: state.orbit.dist * (e.deltaY > 0 ? f : 1 / f) }, limits);
}, { passive: false });

// On-screen buttons for touch: floor up and down, hold to speed up time, pause.
const pad = panel('right:calc(10px + env(safe-area-inset-right));bottom:calc(96px + env(safe-area-inset-bottom));display:flex;flex-direction:column;gap:8px');
pad.id = 'touchpad';
pad.innerHTML = [['BracketRight', '▲', 'Floor up'], ['BracketLeft', '▼', 'Floor down'], ['Tab', '⏩', 'Hold to speed up time'], ['Escape', '⏸', 'Pause']]
  .map(([code, icon, name]) => `<button data-code="${code}" aria-label="${name}" title="${name}">${icon}</button>`).join('');
pad.addEventListener('pointerdown', e => {
  const b = (e.target as HTMLElement).closest('button'), code = b?.getAttribute('data-code');
  if (!b || !code) return;
  e.preventDefault();
  try { b.setPointerCapture(e.pointerId); } catch { /* synthetic pointer */ }
  hit.add(code); down.add(code); b.classList.add('on');
});
for (const end of ['pointerup', 'pointercancel'] as const) pad.addEventListener(end, e => {
  const b = (e.target as HTMLElement).closest('button'), code = b?.getAttribute('data-code');
  if (b && code) { down.delete(code); b.classList.remove('on'); }
});

function rotate(dyaw: number, dpitch: number): void {
  state.orbit = limitOrbit({ ...state.orbit, yaw: state.orbit.yaw + dyaw, pitch: state.orbit.pitch + dpitch }, limits);
}

const ray = new THREE.Raycaster();
/** Left-click: the ghost floats to the clicked point on the viewed floor. */
function clickFloor(cx: number, cy: number): void {
  ray.setFromCamera(new THREE.Vector2((cx / innerWidth) * 2 - 1, -(cy / innerHeight) * 2 + 1), camera);
  const p = ray.ray.intersectPlane(new THREE.Plane(new THREE.Vector3(0, 1, 0), -floorY(state.floor)), new THREE.Vector3());
  if (p) state.target = clampToHouse({ x: p.x, z: p.z });
}

/**
 * Where a throw goes: the floor under the mouse, or with no mouse the poltergeist's spot; snapped
 * onto anyone close to it (telekinesis.assist m round the mouse, or anyone in range without one).
 */
function aimTarget(): { at: THREE.Vector3; snapped: boolean } {
  const y = floorY(state.floor), tkd = physics.d.telekinesis;
  let base: THREE.Vector3 | null = null;
  const pointer = aimScreen ?? (!coarse ? mouseAt : null);
  if (pointer) {
    ray.setFromCamera(new THREE.Vector2((pointer.x / innerWidth) * 2 - 1, -(pointer.y / innerHeight) * 2 + 1), camera);
    base = ray.ray.intersectPlane(new THREE.Plane(new THREE.Vector3(0, 1, 0), -y), new THREE.Vector3());
  }
  const ref = base ?? new THREE.Vector3(state.ghost.x, y, state.ghost.z), reach = base ? tkd.assist : range();
  const near = household.filter(o => isAlive(o.v) && o.v.floor === state.floor && Math.hypot(o.v.pos.x - ref.x, o.v.pos.z - ref.z) <= reach)
    .sort((p, q) => Math.hypot(p.v.pos.x - ref.x, p.v.pos.z - ref.z) - Math.hypot(q.v.pos.x - ref.x, q.v.pos.z - ref.z))[0];
  if (near) return { at: new THREE.Vector3(near.v.pos.x, y + tkd.chest, near.v.pos.z), snapped: true };
  return { at: ref.setY(y), snapped: false };
}

// ---- Telekinesis by hand -------------------------------------------------------------------------
// Jonny (2026-12-15): telekinesis from the first night, and the player should torment the victim
// actively, not press a button and watch. Press on a small thing to grab it, drag it about (into
// their face, round their head), let go with a flick to fling it (physics.json telekinesis).
/** A drag in progress: the pointer holding it, where it has been (for the flick), the offset from the pointer's floor point to the object, and how far the pointer has moved on screen. */
let drag: { id: number; samples: DragSample[]; offset: THREE.Vector3 | null; from: { x: number; y: number }; moved: number } | null = null;
/**
 * Telekinesis selected (its key or button): the next press on a small thing grabs it. Jonny
 * (2026-12-15): grabbing must wait for the power to be chosen, so a tap to move never grabs.
 */
let armed = false;
/**
 * Throw selected while something is held: a guide line runs from it to the pointer (mouse, or the
 * finger dragged across the screen), anywhere in the house; a click, or lifting the finger, throws
 * it there (Jonny 2026-12-15: aim anywhere, not just at the victim). aimScreen: the finger's spot.
 */
let aiming = false, aimScreen: { x: number; y: number } | null = null, aimFinger = -1;
/** A prop picked by hand for the next lift (useAbility's lift takes it instead of the nearest). */
let liftChoice: Prop | null = null;
const nowSeconds = (): number => performance.now() / 1000;
/** The telekinesis powers usable now, lightest first. */
const liftPowers = (): AbilityDef[] => abilities.filter(a => a.target === 'lift' && !overTier(a)).sort((a, b) => a.lift!.max_mass - b.lift!.max_mass);
/** How far from the poltergeist a dragged thing can go. */
const dragReach = (): number => range() + physics.d.telekinesis.reach;

/**
 * The held thing, or with telekinesis selected a loose prop, under screen point (cx, cy) within
 * reach; null if none.
 */
function pickProp(cx: number, cy: number): Prop | null {
  const powers = liftPowers(), y = floorY(state.floor);
  const max = armed && powers.length ? Math.max(...powers.map(a => a.lift!.max_mass)) : -1;
  const found = [...tk.props, ...(max >= 0 ? physics.liftable(state.ghost.x, state.ghost.z, y, range(), 0, max) : [])];
  let best: Prop | null = null, bestD = physics.d.telekinesis.pick_pixels;
  for (const p of found) {
    const at = new THREE.Vector3(p.body.position.x, p.body.position.y, p.body.position.z).project(camera);
    if (at.z > 1) continue;
    const d = Math.hypot((at.x + 1) / 2 * innerWidth - cx, (1 - at.y) / 2 * innerHeight - cy);
    if (d < bestD) { best = p; bestD = d; }
  }
  return best;
}

/** Selects or unselects Throw: the guide line follows the pointer until a click or lifted finger throws. */
function aimThrow(a: AbilityDef): void {
  if (!tk.holding) { useAbility(a); return; } // says to lift something first
  aiming = !aiming;
  aimScreen = null; aimFinger = -1;
  if (aiming) note(coarse ? 'Drag your finger to aim the guide line, lift it to throw' : 'Aim the guide line with the mouse, click to throw');
}

/** Throws what is held along the guide line, at the pointer. */
function throwAimed(): void {
  const r = useAbility(abilities.find(a => a.target === 'held')!);
  if (r === 'blessed') ghostAct('Flinch');
  else if (['no-energy', 'cooldown', 'no-target', 'locked', 'banned'].includes(r)) ghostAct('Shrug');
  aiming = false; aimScreen = null; aimFinger = -1;
}

/** Selects or unselects telekinesis (its key or button): the next press on a small thing grabs it. */
function arm(a: AbilityDef): void {
  if (overTier(a)) { useAbility(a); return; } // says why not
  armed = !armed;
  if (armed) note(`${a.name}: ${coarse ? 'press on' : 'click on'} something small to grab it, drag it about, flick to fling`);
}

/** Grabs p (lifting it first if it is not held yet); true if it is now being dragged by pointer id. */
function grab(p: Prop, id: number, sx = 0, sy = 0): boolean {
  if (scene !== 'play' || over()) return false;
  if (!tk.has(p)) {
    const power = liftPowers().find(a => p.body.mass <= a.lift!.max_mass);
    if (!power) return false;
    liftChoice = p;
    const r = useAbility(power);
    liftChoice = null;
    if (!tk.has(p)) return false;
    void r;
  }
  armed = false;
  drag = { id, samples: [], offset: null, from: { x: sx, y: sy }, moved: 0 };
  tk.keep(state.t + physics.d.telekinesis.hold);
  return true;
}

/** Drags what is held towards world point `to` (on its floor), within reach of the poltergeist and the house. */
function dragTo(to: THREE.Vector3, t = nowSeconds()): void {
  if (!drag || !tk.holding) return;
  // Hold it by the point pressed: no jump to the pointer when the drag starts.
  if (drag.offset) to = to.clone().add(drag.offset);
  const reach = dragReach(), dx = to.x - state.ghost.x, dz = to.z - state.ghost.z, d = Math.hypot(dx, dz);
  const k = d > reach ? reach / d : 1;
  const p = clampToHouse({ x: state.ghost.x + dx * k, z: state.ghost.z + dz * k });
  const first = tk.props[0].grip!;
  tk.steer(new THREE.Vector3(p.x, first.y, p.z));
  tk.keep(state.t + physics.d.telekinesis.hold);
  drag.samples = [...drag.samples, { t, x: p.x, y: first.y, z: p.z }].slice(-24);
}

/** Drags to the floor point under screen point (cx, cy). */
function dragToScreen(cx: number, cy: number): void {
  if (!drag || !tk.holding) return;
  ray.setFromCamera(new THREE.Vector2((cx / innerWidth) * 2 - 1, -(cy / innerHeight) * 2 + 1), camera);
  const plane = new THREE.Plane(new THREE.Vector3(0, 1, 0), -(tk.props[0].grip?.y ?? floorY(state.floor)));
  const p = ray.ray.intersectPlane(plane, new THREE.Vector3());
  if (!p) return;
  if (!drag.offset) { const g = tk.props[0].grip!; drag.offset = new THREE.Vector3(g.x - p.x, 0, g.z - p.z); }
  drag.moved = Math.max(drag.moved, Math.hypot(cx - drag.from.x, cy - drag.from.y));
  dragTo(p);
}

/** Lets go of a drag: a quick flick flings it, a gentle release leaves it floating there. */
function release(t = nowSeconds()): string {
  if (!drag) return 'none';
  const tkd = physics.d.telekinesis;
  const vel = flickVelocity(drag.samples, t, tkd.flick_window, tkd.flick_mult, tkd.flick_max);
  // A tap, or a press that hardly moved, never throws (a real pointer must travel flick_pixels).
  const still = drag.id >= 0 && drag.moved < tkd.flick_pixels;
  drag = null;
  if (!tk.holding || still || vel.length() < tkd.flick_min) return 'floating';
  const flung = tk.fling(vel.setY(vel.y + 1.2));
  state.uses.throw = (state.uses.throw ?? 0) + 1;
  if (!state.stats.abilities.includes('throw')) state.stats.abilities.push('throw');
  ghostAct('Boo');
  sound?.scare('throw');
  note(`${flung.length > 1 ? 'They fly' : `The ${flung[0].piece.furn.kind.replace('_', ' ')} flies`}!`);
  return 'flung';
}

/** When each person was last swatted and menaced, so one swoop counts once. */
const swatAt = new Map<Occupant, number>(), menaceAt = new Map<Occupant, number>();
/**
 * Each frame: held things swung into someone hit them, and anything held or flung swooping past
 * someone's head frightens them (physics.json telekinesis swat and menace).
 */
function tormentStep(): void {
  const tkd = physics.d.telekinesis, h = physics.d.stagger.hit, rule = tkd.menace;
  const held = tk.props, moving = [...held, ...physics.airborne().filter(p => !held.includes(p))];
  if (!moving.length) return;
  for (const o of household) {
    if (!isAlive(o.v) || o.v.mind.asleep || o.v.limp) continue;
    const fy = floorY(o.v.floor), head = new THREE.Vector3(o.v.pos.x, fy + 1.5, o.v.pos.z);
    for (const p of moving) {
      const b = p.body, at = new THREE.Vector3(b.position.x, b.position.y, b.position.z);
      if (at.y < fy - 0.2 || at.y > fy + house.floorHeight) continue;
      const vel = new THREE.Vector3(b.velocity.x, b.velocity.y, b.velocity.z), speed = vel.length();
      const flat = Math.hypot(at.x - o.v.pos.x, at.z - o.v.pos.z), kind = p.piece.furn.kind.replace('_', ' ');
      if (held.includes(p) && speed >= tkd.swat_speed && flat <= physics.d.person_radius + p.half + 0.1
        && at.y <= fy + 2 && state.t - (swatAt.get(o) ?? -99) >= tkd.swat_every) {
        swatAt.set(o, state.t);
        const momentum = b.mass * speed;
        o.v.stagger('hit', vel.clone().setY(0).normalize(), Math.max(h.min_strength, Math.min(1, h.strength - momentum * h.per_momentum)), momentum);
        struck(o.v, momentum);
        sound?.scare('nudge');
        note(`Bonk! ${o.first} gets the ${kind}.`);
        continue;
      }
      const fear = menaceFear(at.distanceTo(head), speed, rule);
      if (fear <= 0 || state.t - (menaceAt.get(o) ?? -99) < rule.every) continue;
      menaceAt.set(o, state.t);
      const base = abilities.find(a => a.target === 'lift')!;
      const swoop: AbilityDef = { ...base, id: 'menace', name: 'Swoop', types: ['sight'], baseFear: fear, suspicion: rule.suspicion };
      if (scareOne(o, swoop, `menace:${p.piece.furn.kind}`, p.piece.obj?.phobia, at, 0, true) === 'scared') note(`The ${kind} swoops at ${o.first}!`);
    }
  }
}

function clampToHouse(p: Vec2): Vec2 {
  return { x: clamp(p.x, bounds.x0, bounds.x1), z: clamp(p.z, bounds.z0, bounds.z1) };
}

// ---- Scares -----------------------------------------------------------------------------------
const ghostRoom = (): string | undefined => roomAt(house.floors[state.floor].rooms, state.ghost.x, state.ghost.z)?.name;
const dist = (x: number, z: number): number => Math.hypot(x - state.ghost.x, z - state.ghost.z);
const range = (): number => rangeFor(night, state.tier) + perks.rangeBonus;
/** Energy cost now: the witching-hour cut, then the Thrifty upgrade. */
/** Above the night's tier, unless bought outright in the shop (Nightmare, Haunted house). */
const overTier = (a: AbilityDef): boolean => a.tier > state.tier && !perks.unlocked.includes(a.id);
const costOf = (a: AbilityDef): number => Math.max(1, Math.round(costAt(night, a.cost, hour()) * perks.costMult));
const keyLabel = (code: string): string => code.replace('Digit', '').replace('Key', '').replace('Minus', '-').replace('Equal', '=');

/** Final Destination: rigs the nearest hazard (unseen by the household), for energy and some residue. */
function primeHazard(a: AbilityDef, cost: number): string {
  const p = hazardProps.filter(h => !h.primed && !h.spent && h.def.floor === state.floor && dist(h.def.at[0], h.def.at[1]) <= FD.primeReach)
    .sort((x, y) => dist(x.def.at[0], x.def.at[1]) - dist(y.def.at[0], y.def.at[1]))[0];
  if (!p) { note('Nothing to rig here. Drift close to a ⚙ mark.'); return 'no-target'; }
  const seen = household.find(o => isAlive(o.v) && !o.v.mind.asleep && o.v.floor === p.def.floor && o.v.room === p.def.room);
  if (seen) { note(`Not while ${seen.first} is watching. Rig it while the room is empty.`); return 'no-target'; }
  spend(state.energy, cost);
  state.ready[a.id] = state.t + a.cooldown;
  p.primed = true;
  animateHazard(p, 'prime');
  residue[p.def.room] = (residue[p.def.room] ?? 0) + FD.residue.prime;
  ghostAct('Chuffed');
  sound?.scare('knock');
  note(`${p.def.prime}. Primed: it springs on anyone careless enough.`);
  return 'primed';
}

/**
 * Final Destination: a primed hazard springs on whoever walks into it (walk) or is frightened
 * beside it (flinch). Careful people put it right, the nearly careless have a near miss and grow
 * wary, the careless die by it, and the death is judged against the sentence.
 */
function hazardStep(): void {
  for (const p of hazardProps) {
    if (!p.primed || p.spent) continue;
    for (const o of household) {
      if (!isAlive(o.v) || o.v.floor !== p.def.floor || o.v.mind.asleep) continue;
      if (Math.hypot(o.v.pos.x - p.def.at[0], o.v.pos.z - p.def.at[1]) > p.def.radius) continue;
      if (p.def.kind === 'walk' ? !o.v.walking : state.t - (o.scaredAt ?? -99) > FD.flinchSeconds) continue;
      o.wary ??= new Set();
      const out = springOutcome(p.def, nerve(o), o.wary.has(p.def.id));
      animateHazard(p, out);
      p.primed = false;
      if (out !== 'noticed' && p.def.look === 'toaster') {
        // The frayed cord arcs: an electric ring at the toaster, bigger when it gets them.
        const y = p.def.floor * house.floorHeight + 1.1;
        effects.flipbook('zap', new THREE.Vector3(p.def.at[0], y, p.def.at[1]), out === 'hit' ? 2.2 : 1.3, 0.7, { additive: true, color: '#cfefff' });
      }
      if (out === 'noticed') {
        note(`${o.first} notices the ${p.def.name.toLowerCase()} and puts it right. Too calm to be careless.`);
      } else if (out === 'near-miss') {
        o.wary.add(p.def.id);
        o.misses = (o.misses ?? 0) + 1;
        o.v.shaken(p.def.room);
        o.v.mind.fear = Math.min(FD.fearCap, o.v.mind.fear + 12);
        note(`Near miss! ${o.first} ${p.def.miss.replace(/[.!]$/, "")}. Now wary of it.`);
        toastUntil = state.t + 4;
        sound?.gasp();
        quip('flight_high', o.first);
      } else {
        p.spent = true;
        accident(o, p);
      }
      break;
    }
  }
}

/** A hazard got them: the body falls, and the death goes on the paperwork. */
function accident(o: Occupant, p: HazardProp): void {
  o.v.accident(p.def.death, new THREE.Vector3(p.def.push[0] * 3, 2, p.def.push[1] * 3));
  sound?.scream(0.1, o.data.age > 60 ? 0.8 : 1.1, screamOf(o.data));
  sound?.sample(`hazard/${p.def.id}`);
  if (!isTarget(twist, o.data.id)) { setFocus(o); state.lost = true; state.lostWhy = 'spared'; return; }
  const verdict = judgeDeath(sentence!, p.def.id, hour());
  const flair = creativity({
    hazard: p.def, nearMisses: o.misses ?? 0, request: verdict,
    herded: p.def.kind === 'walk' && state.t - (o.scaredAt ?? -99) <= FD.creativity.herdSeconds,
    otherRigged: hazardProps.filter(h => h !== p && (h.primed || h.spent)).length,
  }, FD.creativity);
  fdResult = { hazard: p.def.id, verdict, hour: hour(), flair };
  note(`${p.def.death}! Creativity ${flair.total}${verdict === 'exact' ? ', and just as the file requested' : ''}.`);
  toastUntil = state.t + 5;
  if (deadCount() >= needed) {
    setFocus(o);
    state.won = true;
    state.stats.finishHour = hour();
    fdDeathAt = state.t + FD.deathDelay;
  }
}

/** Uses an ability where the poltergeist is; returns what happened, for the HUD and the checks. */
function useAbility(a: AbilityDef): string {
  if (over()) return 'over';
  const no = forbidden(twist, a, state.uses);
  if (no) { note(no === 'used' ? `${a.name}: used ${twist!.maxUses} times already. ${twist!.label ?? ''}` : `${a.name} is not allowed tonight. ${twist!.rule ?? ''}`); return 'banned'; }
  if (overTier(a)) { note(`${a.name} unlocks at tier ${a.tier}, or buy it outright in the upgrades shop`); return 'locked'; }
  if ((state.ready[a.id] ?? 0) > state.t) { note(`${a.name} is recharging`); return 'cooldown'; }
  const cost = costOf(a);
  if (state.energy.current < cost) { note(`${a.name} needs ${cost} energy`); return 'no-energy'; }
  if (priest.blessed.includes(ghostRoom() ?? '')) { note('This room is blessed. Your powers fail here.'); return 'blessed'; }
  if (a.target === 'hazard') return primeHazard(a, cost);
  const y = floorY(state.floor);
  let room = ghostRoom(), at = new THREE.Vector3(state.ghost.x, y, state.ghost.z), key: string, phobia: string | undefined;
  if (a.target === 'object') {
    const objs = levels[state.floor].objects
      .filter(o => (o.affords.includes(a.id) || !!a.via?.some(id => o.affords.includes(id))) && !o.busy && dist(o.group.position.x, o.group.position.z) <= range())
      // Objects in the poltergeist's own room first, then the nearest.
      .sort((p, q) => (p.room === ghostRoom() ? 0 : 1e3) + dist(p.group.position.x, p.group.position.z) - (q.room === ghostRoom() ? 0 : 1e3) - dist(q.group.position.x, q.group.position.z));
    if (!objs.length) { note(`Nothing for ${a.name} within ${range()} m`); return 'no-target'; }
    const o = objs[0];
    room = o.room; at = o.group.position.clone(); key = `${a.id}:${o.id}`; phobia = o.phobia;
    if (priest.blessed.includes(o.room)) { note(`The ${o.room.toLowerCase()} is blessed. Your powers fail there.`); return 'blessed'; }
    if (o.setpiece) {
      // The set piece: once a night, with its own scare types (which a twist can ban).
      const sp = o.setpiece;
      if (state.setpieces.includes(o.id)) { note(`${sp.name} has had its moment tonight`); return 'no-target'; }
      a = { ...a, name: sp.name, types: sp.types as AbilityDef['types'] };
      if (forbidden(twist, a, state.uses)) { note(`${sp.name} is not allowed tonight. ${twist?.rule ?? ''}`); return 'banned'; }
      state.setpieces.push(o.id);
      phobia = sp.phobia ?? phobia;
      note(`${sp.name}: ${sp.text}!`);
    }
    objectEffect(a, o);
    if (o.kind === 'trap') { removeTrap(); hunter.breakTrap(state.t); note(`The spirit trap sparks and dies. ${threats.hunter.name.split(' ')[0]} is rattled.`); }
    if (o.kind === 'door' && a.id === 'slam') { state.doorLockedUntil = state.t + v('doorLockSeconds'); note(`The front door slams and locks for ${v('doorLockSeconds')} seconds`); }
  } else if (a.target === 'victim') {
    const near = household.filter(o => isAlive(o.v) && o.v.floor === state.floor && dist(o.v.pos.x, o.v.pos.z) <= range())
      .sort((p, q) => dist(p.v.pos.x, p.v.pos.z) - dist(q.v.pos.x, q.v.pos.z))[0];
    if (!near) { note(`${household.length > 1 ? 'Someone' : first} must be within ${range()} m`); return 'no-target'; }
    setFocus(near);
    if (a.sleepersOnly && !victim.mind.asleep) { note(`${a.name} only works while ${first} is asleep`); return 'awake'; }
    room = victim.room; at = victim.pos.clone(); key = a.id;
    if (a.conjures) {
      // [GUESS] the illusion is a phobia you have found; with none found it is just a vague shape.
      phobia = victimData.phobias.find(p => state.known.includes(`phobia:${p}`));
      if (!phobia) note(`You don't know what ${first} fears yet. A vague shape will have to do.`);
      effects.swarm(a.looks?.[phobia ?? 'unknown'] ?? '👁️', at.clone().setY(y), a.duration);
    } else if (a.sleepersOnly) effects.words('💭', at.clone().setY(y + 1.2), '#d9a6ff', a.duration, { rise: 0.8, size: 1.4 });
    else if (a.id === 'whisper') effects.words(`${first}…`, at.clone().setY(y + 1.9), '#dfe8ff', a.duration, { rise: 0.6, size: 1.2 });
    else effects.ripple(at, '#9fd0ff', a.duration, 1);
  } else if (a.target === 'lift') {
    // Telekinesis: lift the nearest thing it can carry (Powerful: a big one, or a handful of small).
    const rule = a.lift!, found = physics.liftable(state.ghost.x, state.ghost.z, y, range(), rule.min_mass, rule.max_mass);
    // Picked by hand: that one first (and, for a cluster, its neighbours).
    if (liftChoice) found.sort((p, q) => (p === liftChoice ? -1 : 0) - (q === liftChoice ? -1 : 0));
    const props = chooseLift(found, rule, physics.d.solid_mass);
    if (!props.length) { note(`Nothing ${rule.max_mass < physics.d.solid_mass ? 'small enough ' : ''}to lift within ${range()} m`); return 'no-target'; }
    const g = props[0].piece.group;
    room = roomAt(house.floors[props[0].piece.floor].rooms, g.position.x, g.position.z)?.name ?? room;
    if (room && priest.blessed.includes(room)) { note(`The ${room.toLowerCase()} is blessed. Your powers fail there.`); return 'blessed'; }
    at = g.position.clone(); key = `${a.id}:${props.map(p => p.piece.furn.kind).join('+')}`; phobia = props.map(p => p.piece.obj?.phobia).find(Boolean);
    tk.lift(props, floorY(props[0].piece.floor), state.t + a.duration);
    note(`${props.length > 1 ? `${props.length} things float` : `The ${props[0].piece.furn.kind.replace('_', ' ')} floats`} up in a ghostly bubble. ${coarse ? 'Drag it about and flick to fling, or tap Throw and aim' : `Drag it with the mouse and flick to fling, or ${keyLabel(abilities.find(b => b.target === 'held')?.key ?? '')}: aim a throw`}`);
  } else if (a.target === 'held') {
    if (!tk.holding) { note(`Lift something with ${abilities.find(b => b.target === 'lift')?.name ?? 'telekinesis'} first`); return 'nothing-held'; }
    const aim = aimTarget();
    room = roomAt(house.floors[state.floor].rooms, aim.at.x, aim.at.z)?.name ?? room;
    if (!room) { note('Aim inside the house'); return 'no-target'; }
    const props = tk.props;
    at = aim.at.clone().setY(y); key = `${a.id}:${props.map(p => p.piece.furn.kind).join('+')}`; phobia = props.map(p => p.piece.obj?.phobia).find(Boolean);
    tk.throwAt(aim.at.clone().setY(aim.snapped ? aim.at.y - props[0].half : y));
  } else if (a.target === 'house') {
    // Every room at once: the whole household feels it wherever they are.
    room = victim.room; at = new THREE.Vector3(state.ghost.x, y, state.ghost.z); key = a.id;
    houseEffect(a);
  } else {
    if (!room) { note('Float into a room first'); return 'no-target'; }
    key = `${a.id}:${room}`;
    roomEffect(a, room, at);
  }
  spend(state.energy, cost);
  state.uses[a.id] = (state.uses[a.id] ?? 0) + 1;
  state.ready[a.id] = state.t + a.cooldown;
  ghostAct('Boo'); // Mortimer throws out his arms
  sound?.scare(a.id);
  // The ghost hunter's EMF meter picks up any ability used near him.
  // He takes graceSeconds to unpack his gear before the meter listens (second playtest: the finale's
  // hunter trapped new players within half a minute).
  if (hunter.mode === 'working' && state.t - hunter.arriveAt >= (threats.hunter.graceSeconds ?? 0) && within(posOf(hunter), ghostAt(), threats.hunter.emfRange)) {
    hunter.detect(ghostAt());
    note('An EMF meter screeches nearby!');
  }
  // Priests and hunters in the room get a fright too.
  const here = (w: { room: string; floor: number }): boolean => w.room === room && w.floor === state.floor;
  const company = visitors.filter(vis => vis.mode === 'working' && here(vis));
  for (const vis of company) scareVisitor(vis, a, key, phobia, at);
  // [GUESS] a victim notices a scare only in the same room as its effect.
  // A set piece is loud and big: anyone on its floor within setpieceReach metres notices it too.
  const reach = (w: Victim): boolean => a.id === 'setpiece' && w.floor === state.floor && Math.hypot(w.pos.x - at.x, w.pos.z - at.z) <= v('setpieceReach');
  const targets = a.target === 'victim' ? [household[focusIx]] : household.filter(o => isAlive(o.v) && (a.target === 'house' || here(o.v) || reach(o.v)));
  if (!targets.length) {
    if (company.length) { raiseSuspicion(a.suspicion); return 'visitor'; }
    note('Nobody noticed'); return 'unseen';
  }
  // Telekinesis is hands-on torment (Jonny 2026-12-15): lifting and throwing never count as rushed
  // scares, so a flurry of throws doesn't get Mortimer recalled. Repeats still go stale.
  const handsOn = a.target === 'lift' || a.target === 'held';
  const results = targets.map(o => scareOne(o, a, key, phobia, at, company.length, handsOn));
  return results.find(r => r === 'scared') ?? results[0];
}

/** Lands a scare on one member of the household; returns what happened. */
/**
 * Something thrown struck a victim: a touch scare as big as the blow (physics.json stagger.hit
 * fear_per_momentum, fear_min to fear_max), on top of the stagger. Repeat hits go stale like any scare.
 */
function struck(who: Victim, momentum: number): void {
  const o = household.find(q => q.v === who);
  if (!o || !isAlive(o.v)) return;
  const h = physics.d.stagger.hit, base = abilities.find(b => b.target === 'held')!;
  const hit: AbilityDef = { ...base, id: 'hit', name: 'Hit', types: ['touch'], suspicion: 0, baseFear: clamp(momentum * h.fear_per_momentum, h.fear_min, h.fear_max) };
  scareOne(o, hit, 'hit', undefined, o.v.pos.clone(), 0, true); // part of the throw: no pacing of its own
}

function scareOne(o: Occupant, a: AbilityDef, key: string, phobia: string | undefined, at: THREE.Vector3, company: number, chained = false): string {
  const victim = o.v, victimData = o.data, victimTraits = o.traits, first = o.first;
  // Company comforts: alone means no visitor and nobody else from the household in the room.
  const others = household.filter(q => q !== o && isAlive(q.v) && q.v.room === victim.room && q.v.floor === victim.floor).length;
  const r = resolveScare(victim.mind, a, key, state.t, {
    resolve: victimData.resolve, typeModifiers: victimData.type_modifiers, alone: company === 0 && others === 0, dark: false,
    phobias: victimData.phobias, traits: victimTraits, phobia, chained,
  }, fearTuning());
  if (state.t < state.prayingUntil) { r.gain *= threats.devoutPrayMult; r.flight *= threats.devoutPrayMult; }
  r.gain *= roomMult(twist, victim.room);
  // Watching reactions is how the player learns who they are dealing with.
  const immune = victimData.traits.find(id => a.types.every(ty => traitDefs[id]?.typeModifiers?.[ty] === 0));
  if (r.slept) {
    if (victimData.traits.includes('heavy_sleeper') && !(a.types as string[]).includes('sight')) reveal('trait:heavy_sleeper', `${first} snores straight through it. A heavy sleeper!`);
    else note(`${first} is asleep and didn't see it`);
    return 'asleep';
  }
  if (r.typeMod === 0) {
    if (immune) reveal(`trait:${immune}`, `${first} didn't react at all. ${traitDefs[immune].name}?`);
    else note(`${first} didn't notice`);
    return 'immune';
  }
  const stateBefore = fearState(victim.mind.fear);
  applyScare(victim.mind, a, key, state.t, r);
  if (fdMode) {
    // Fright never kills on its own here: it rattles them into the hazards.
    victim.mind.fear = Math.min(FD.fearCap, victim.mind.fear);
    o.scaredAt = state.t;
    residue[victim.room] = (residue[victim.room] ?? 0) + FD.residue.scare;
  }
  const held = capFright(twist, victim.mind.fear, victim.room);
  if (held < victim.mind.fear) { victim.mind.fear = held; note(`${first} is at breaking point, but not here: ${twist!.rule ?? ''}`); }
  victim.react(at);
  const nowState = fearState(victim.mind.fear);
  if (nowState !== stateBefore && nowState === 'Petrified') quip('petrified', first);
  const stings = ambienceData.stings as Record<string, number[]>;
  if (nowState !== stateBefore && stings[nowState]) sound?.sting(stings[nowState]);
  if (nowState !== stateBefore && (nowState === 'Terrified' || nowState === 'Petrified' || nowState === 'Dead')) sound?.scream(0.15, victimData.age > 60 ? 0.8 : 1.1, screamOf(victimData));
  else sound?.gasp();
  raiseSuspicion(a.suspicion);
  const got = earnFromScare(night, state.energy, r.gain, hour());
  // [GUESS] a devout victim prays each time their fright reaches a new state, from Scared up.
  if (victimData.traits.includes('devout') && fearState(victim.mind.fear) !== stateBefore && victim.mind.fear >= 40 && victim.mind.fear < 100) {
    state.prayingUntil = state.t + threats.devoutPraySeconds;
    reveal('trait:devout', `${first} clutches a cross and prays. Devout!`);
    note(`${first} prays: fright gains halved for ${threats.devoutPraySeconds} seconds`);
  }
  if (r.matched) reveal(`phobia:${r.matched}`, `${first} shrieks! Phobia found: ${nice(r.matched)}`);
  if (!chained) {
    // The night's first scare is always "well timed": waiting only counts from the second.
    if (r.timing > 1 && tutorial?.flags.has('scare')) tutor('timed');
    // Spam is judged house-wide: hopping between victims every few seconds is still spamming.
    const hasty = r.rush > 0.3 || state.t - state.lastAnyScare < v('scareSettleSeconds') * 0.7;
    state.lastAnyScare = state.t;
    state.rushedRun = hasty ? state.rushedRun + 1 : 0;
    // Recall on spamRecallAt hasty scares out of the last spamWindow (a calm one now and then doesn't reset it).
    state.recent = [...state.recent, hasty].slice(-v('spamWindow'));
    if (state.recent.filter(Boolean).length >= v('spamRecallAt')) { state.lost = true; state.lostWhy = 'recalled'; }
    else if (state.rushedRun === v('spamWarnAt')) { quip('spam', o.first); note(`Too soon, again and again. Let the fright settle (${v('scareSettleSeconds')} s) or Management will recall you.`); toastUntil = state.t + 5; }
    if (r.matched) quip('phobia', o.first);
    else if (r.rush > 0.3) quip('rushed', o.first);
    else if (r.freshness < 1) {
      // Fright stalling on repeats: if a phobia is still unknown, point at the clues (second playtest).
      const unknown = o.data.phobias.some(p => !state.known.includes(`phobia:${p}`));
      if (unknown && state.t - state.clueHintAt > v('clueHintSeconds')) {
        state.clueHintAt = state.t;
        quip('clue_hint', o.first);
        note(`${o.first} is getting used to you. What are they afraid of? Look round for clues: drift over the floating question marks.`);
        toastUntil = state.t + 6;
      } else quip('stale', o.first);
    }
    else if (r.timing > 1 && state.stats.abilities.length) quip('timed', o.first);
    tutor('scare');
    if (r.rush > 0.05) tutor('rushed');
    if (r.freshness < 1) tutor('stale');
    if (r.matched) tutor('phobia');
    if (r.flight > 0) tutor('flight');
    if (new Set([...state.stats.abilities, a.id]).size >= 2) tutor('varied');
  }
  if (r.flight > 0 && victimData.traits.includes('scaredy_cat')) reveal('trait:scaredy_cat', `${first} is halfway to the door already. A scaredy-cat!`);
  if (victimData.traits.includes('sceptic') && !victim.mind.convinced) reveal('trait:sceptic', `${first} shrugs: "Old pipes." A sceptic.`);
  const bits = [r.timing > 1 && `well timed ×${r.timing}`, r.rush > 0.05 && `too soon! −${Math.round(fearTuning().rushDamp * r.rush * 100)}%`, r.matched && 'phobia ×2', r.freshness < 1 && `stale: ${first}'s used to that, try another`, r.combo > 1 && `combo ×${r.combo}`, r.woke && 'woken!', r.flight > 0 && `+${r.flight.toFixed(0)} Flight!`].filter(Boolean).join(', ');
  if (!r.matched || state.known.includes(`phobia:${r.matched}`)) note(`+${r.gain.toFixed(1)} fright, +${got.toFixed(0)} energy${bits ? ` (${bits})` : ''}`);
  if (!state.stats.abilities.includes(a.id)) state.stats.abilities.push(a.id);
  if (r.combo > 1) state.stats.combos++;
  if (r.matched) { state.stats.phobiaHits++; ghostAct('Chuffed', 0.9); }
  if (fearState(victim.mind.fear) === 'Dead') {
    if (!isTarget(twist, victimData.id)) { setFocus(o); state.lost = true; state.lostWhy = 'spared'; }
    else if (deadCount() >= needed) {
      setFocus(o);
      state.won = true;
      state.stats.finalFright = r.gain;
      state.stats.finishHour = hour();
      startDeathScene();
    } else { note(`${first} was scared to death! ${needed - deadCount()} more to go.`); quip('dead', first); }
  }
  return 'scared';
}

// ---- Death, judgement and the results ------------------------------------------------------------
let deathScene: DeathScene | null = null;
/** Where the Reaper appears: beside the body, on clear floor (not inside the dining table). */
function reaperSpot(): THREE.Vector3 {
  const p = victim.pos, f = victim.floor;
  for (let i = 0; i < 8; i++) {
    const a = 0.2 + (i * Math.PI) / 4, x = p.x + Math.cos(a) * 1.3, z = p.z + Math.sin(a) * 1.3;
    if (nav.free(f, { x, z })) return new THREE.Vector3(x, p.y, z);
  }
  return p.clone().add(new THREE.Vector3(1.3, 0, 0.3));
}
/** Copies of every soul and the Reaper, shown only while shaders compile at load (warmDeath). */
const deathWarm = new THREE.Group();
/**
 * Builds the death scene's pieces once at load, far out of sight: each household member's soul
 * (etherealised) and the Reaper, so renderer.compile builds their shaders and their textures go
 * up to the GPU now, not all at once when someone dies.
 */
function warmDeath(): void {
  for (const d of householdData) {
    const pm = personModel(d.id);
    if (pm) { etherealise(pm.root); deathWarm.add(pm.root); }
  }
  const rr = reaperModel();
  if (rr) deathWarm.add(rr.root);
  const sheetsUp = Effects.warmSheets(deathWarm);
  deathWarm.position.set(0, -60, 0);
  view.add(deathWarm);
  for (const t of sheetsUp) renderer.initTexture(t);
  deathWarm.traverse(o => {
    for (const m of ([] as THREE.Material[]).concat((o as THREE.Mesh).material ?? [])) {
      for (const v of Object.values(m)) if ((v as THREE.Texture)?.isTexture) renderer.initTexture(v as THREE.Texture);
    }
  });
}
function startDeathScene(): void {
  const v = verdict(scoringData, victimData.karma);
  // Their soul is them, made ethereal: a fresh copy of their model standing idle, or of the
  // code-drawn body when they have no model yet.
  const pm = personModel(victimData.id);
  let form: THREE.Object3D | null = null;
  if (pm) { pm.actions.get('Idle')?.play(); form = pm.root; }
  else { form = victim.body.clone(true); form.position.set(0, 0, 0); form.rotation.set(0, 0, 0); }
  deathScene = new DeathScene(view, victim.pos.clone(), v, victimData.reaperLine ?? 'Next!',
    which => (which === 'heaven' ? harp() : trombone()), form, victim.body.rotation.y, pm?.mixer ?? null, reaperSpot(), reaperModel());
  deathScene.watcher = camera;
  deathScene.onArrive = () => { sound?.sample('death/poof'); };
  const reaperFor = victimData.id;
  deathScene.onLine = () => {
    const a = ask([reaperKey(reaperFor)]), scene = deathScene;
    if (!a || !scene) return false;
    // The verdict waits for the recording: its length once known, or at once if it cannot play.
    a.addEventListener('loadedmetadata', () => scene.speaking(isFinite(a.duration) ? a.duration : 0), { once: true });
    a.addEventListener('error', () => scene.speaking(0), { once: true });
    if (a.readyState >= 1) scene.speaking(isFinite(a.duration) ? a.duration : 0);
    return true;
  };
  // Frame the scene: the camera turns to the body.
  state.floor = victim.floor;
  state.orbit = limitOrbit({ ...state.orbit, focus: { x: victim.pos.x, z: victim.pos.z }, dist: 9, pitch: 35 }, limits);
  scene = 'death';
}
function finishContract(): void {
  state.score = scoreRound(scoringData, { ...state.stats, abilities: state.stats.abilities.length, nightEnd: endHour(twist, night.end), suspicion: state.suspicion }, contract.basePay, contract.stars);
  if (fdResult) {
    // Any prop death wins; creativity pays (scaled like the other bonuses) and sets the stars.
    const k = scoringData.bonusBase ? contract.basePay / scoringData.bonusBase : 1;
    const points = Math.round(k * fdResult.flair.total * FD.creativity.creditsPerPoint);
    state.score = { ...state.score, creativity: points, total: state.score.total + points, stars: fdResult.flair.stars };
  }
  // Soul credits keep between contracts (upgrades to spend them on come later).
  wallet = { ...wallet, credits: wallet.credits + state.score.total };
  saveWallet();
  if (run) { endRunNight(true, state.score.total); logNight(true); scene = 'results'; return; }
  const best = JSON.parse(store.getItem('scared-to-death.stars') ?? '{}') as Record<string, number>;
  best[contract.id] = Math.max(best[contract.id] ?? 0, state.score.stars);
  store.setItem(STARS, JSON.stringify(best));
  logNight(true);
  scene = 'results';
}
/** Plays a contract by id; endless-<n> is night n of the run (endless-new starts a fresh run). */
const go = (id: string): void => {
  if (id === 'endless-new') leave('endless=1&run=new');
  else if (id.startsWith('endless-')) leave(`endless=${id.slice(8)}${run ? `&run=${run.seed}.${run.score}` : ''}`);
  else leave(`contract=${id}`);
};
/** Endless mode: bank a won night, or end the run on a loss (once). */
let runSettled = false;
function endRunNight(won: boolean, earned: number): void {
  if (!run || runSettled) return;
  runSettled = true;
  run = afterNight(run, won, earned);
  store.setItem(ENDLESS, JSON.stringify(run));
}
/** Endless mode: stop the run where it stands, keeping its score if it is the best. */
function bankRun(): void {
  if (!run || run.over) return;
  run = { ...run, over: true, best: Math.max(run.best, run.score), bestNights: Math.max(run.bestNights, run.night - 1) };
  store.setItem(ENDLESS, JSON.stringify(run));
}
const endlessOpen = (): boolean => settings.unlockAll || (stars()[contracts[contracts.length - 1].id] ?? 0) > 0;
const toMenu = (which: 'title' | 'map'): void => leave(`menu=${which}`);

/** A Death Inc. memo: the results of a contract, or a performance review after a loss. */
function memoHtml(): string {
  const paper = (body: string): string => `<div style="position:relative;width:540px;max-width:92vw;background:#f3ead2;color:#2e2410;font:15px 'Courier New',monospace;padding:30px 36px 24px;box-shadow:0 18px 50px rgba(0,0,0,.6);text-shadow:none">
    <div style="font-size:12px;letter-spacing:2px;opacity:.7">DEATH INCORPORATED · INTERNAL MEMO</div><div style="font-size:12px;opacity:.7;margin-top:2px">To: Mortimer, Contract Poltergeist (reinstated)</div>${body}</div>`;
  if (scene === 'intro') {
    const md = mortimerData as MortimerData, m = (contract.letter && md.letters?.[contract.letter]) || md.intro, br = (s: string): string => s.replaceAll('\n', '<br>');
    return paper(`<div style="margin:14px 0;white-space:normal;line-height:1.45">${br(m.letter.split('\n\n').slice(1).join('\n\n'))}</div>
      <div style="margin:16px 0 18px;padding:10px 14px;background:rgba(80,120,160,.12);border-left:3px solid #4a7aa0;font:italic 17px Georgia,serif;color:#1e3a52">${br(m.reply)}<div style="text-align:right;font-size:14px;margin-top:4px">— Mortimer</div></div>
      <div style="display:flex;gap:10px;flex-wrap:wrap"><button data-go="intro" style="font:bold 14px sans-serif;padding:8px 14px;background:#2e2410;color:#f3ead2;border:0;border-radius:4px;cursor:pointer">To work (Enter)</button>
      ${contract.letter ? '' : '<button data-go="listen" style="font:bold 14px sans-serif;padding:8px 14px;background:#d9bd7e;border:0;border-radius:4px;cursor:pointer">🔊 Hear it from HR</button>'}</div>`);
  }
  const outcome = scene === 'results' ? 'won' : state.lostWhy;
  const mm = (mortimerData as MortimerData).memo;
  if (!memoNote && mm[outcome]) memoNote = mort.pick(`memo:${outcome}`, mm[outcome]);
  if (!memoSpoken && (scene === 'results' || scene === 'review')) {
    // The reviewer's note (a loss) or the act's epilogue (a win), then Mortimer's scrawl.
    memoSpoken = true;
    ask([
      ...(scene === 'review' && reviews[reviewer][state.lostWhy] ? [reviewKey(reviewer, state.lostWhy)] : []),
      ...(scene === 'results' && contract.epilogue ? [epilogueKey(contract.id)] : []),
      ...(memoNote && mm[outcome] ? [memoKey(outcome, mm[outcome].indexOf(memoNote))] : []),
    ]);
  }
  const scrawl = (memoNote ? `<div style="margin:12px 0 4px;font:italic 16px Georgia,serif;color:#1e3a52;transform:rotate(-1deg)">"${memoNote}"<span style="font-size:13px"> — M.</span></div>` : '')
    + (nightEarned.length ? `<div style="margin:10px 0 4px;padding:6px 10px;border:2px solid #b8860b;border-radius:4px;background:#fbf3d9"><div style="font-size:11px;letter-spacing:1px;opacity:.65">🏆 ACHIEVEMENT${nightEarned.length > 1 ? 'S' : ''}</div>${nightEarned.length === 1 ? `<div style="margin:3px 0">${nightEarned[0].emoji} <b>${nightEarned[0].name}</b> <span style="opacity:.75">${nightEarned[0].text}</span></div>` : `<div style="margin:3px 0;line-height:1.5">${nightEarned.map(a => `${a.emoji}&nbsp;<b>${a.name}</b>`).join(' · ')}</div>`}<div style="font-size:11px;opacity:.6">See them in your employee record.</div></div>` : '');
  if (scene === 'results' && state.score) {
    const s = state.score, v = deathScene?.verdict ?? 'heaven';
    const row = (k: string, n: number): string => `<div style="display:flex;justify-content:space-between;margin:3px 0"><span>${k}</span><b>${n}</b></div>`;
    if (shopOpen) return paper(shopHtml());
    if (run) return paper(`<div style="font:bold 24px Georgia,serif;margin:8px 0 2px">Night ${contract.night} survived</div>
      <div style="font-style:italic;margin-bottom:12px">${contract.title.replace(/^Night \d+: /, '')}: ${household.filter(o => o.v.mode === 'dead').map(o => o.data.name).join(' and ')}, scared to death by ${formatTime(state.stats.finishHour)}.<br>Judgement: <b>${v === 'heaven' ? 'Upstairs ☁️' : 'Downstairs 🔥'}</b></div>
      ${row('Base pay', s.base)}${row('Style', s.style)}${row('Speed bonus', s.speed)}${row('Subtlety bonus', s.subtlety)}
      <hr style="border:0;border-top:1px dashed #8a7240">${row('Earned tonight', s.total)}${row(`Run score (${contract.night} night${contract.night === 1 ? '' : 's'})`, run.score)}
      <div style="opacity:.7;margin-top:6px">Best run: ${Math.max(run.best, run.score)}. Next night the clients are tougher${(contract.night ?? 0) + 1 >= endlessData.hunterFrom ? ' and the ghost hunter is booked' : ''}.</div>${scrawl}
      <div style="margin-top:16px;display:flex;gap:10px"><button data-go="next" style="font:bold 14px sans-serif;padding:8px 14px;background:#2e2410;color:#f3ead2;border:0;border-radius:4px;cursor:pointer">Next night (Enter)</button>
      <button data-go="map" style="font:bold 14px sans-serif;padding:8px 14px;background:#d9bd7e;border:0;border-radius:4px;cursor:pointer">Bank and stop</button>
      <button data-go="shop" style="font:bold 14px sans-serif;padding:8px 14px;background:#7a1f1f;color:#f3ead2;border:0;border-radius:4px;cursor:pointer">Upgrades (U)</button></div>`);
    return paper(`<div style="font:bold 24px Georgia,serif;margin:8px 0 2px">Contract ${contract.number} complete</div>
      <div style="font-style:italic;margin-bottom:12px">${contract.title}: ${household.filter(o => o.v.mode === 'dead').map(o => o.data.name).join(' and ')}, ${fdResult ? `${hazardProps.find(h => h.def.id === fdResult!.hazard)?.def.death.toLowerCase() ?? 'dead'}, at ${formatTime(fdResult.hour)}` : `scared to death by ${formatTime(state.stats.finishHour)}`}.<br>Judgement: <b>${v === 'heaven' ? 'Upstairs ☁️' : 'Downstairs 🔥'}</b>${fdResult ? `<br>Requested: <i>${sentence!.text}</i> ${fdResult.verdict === 'exact' ? '<b>Granted ✔</b>' : fdResult.verdict === 'late' ? '<b>Granted, late</b>' : '(improvised instead)'}<div style="margin:8px 0 0;padding:6px 10px;border:1px dashed #6b3fa0;font-style:normal"><div style="font-size:11px;letter-spacing:1px;opacity:.65">⚙ CREATIVITY ${fdResult.flair.total}</div>${fdResult.flair.parts.map(p => `<div style="display:flex;justify-content:space-between"><span>${p.label}</span><span>+${p.points}</span></div>`).join('')}</div>` : ''}</div>${contract.epilogue ? `<div style="margin:0 0 12px;padding:8px 12px;border:1px dashed #8a7240;line-height:1.45">${contract.epilogue.replaceAll('\n', '<br>')}</div>` : ''}
      ${row('Base pay', s.base)}${row(`Style (${state.stats.abilities.length} abilities, ${state.stats.combos} combos, ${state.stats.phobiaHits} phobia hits)`, s.style)}
      ${row('Speed bonus', s.speed)}${row(`Subtlety bonus (Suspicion ${Math.floor(state.suspicion)})`, s.subtlety)}${s.creativity ? row(`Creativity (${fdResult?.flair.total ?? 0} points)`, s.creativity) : ''}
      <hr style="border:0;border-top:1px dashed #8a7240">${row('Soul credits earned', s.total)}
      <div style="font-size:30px;color:#b8860b;margin:8px 0">${'★'.repeat(s.stars)}${'☆'.repeat(3 - s.stars)}</div>
      <div style="opacity:.7">Soul credits banked: ${wallet.credits}.</div>${scrawl}
      <div style="margin-top:16px;display:flex;gap:10px">${contract.next ? '<button data-go="next" style="font:bold 14px sans-serif;padding:8px 14px;background:#2e2410;color:#f3ead2;border:0;border-radius:4px;cursor:pointer">Next contract (Enter)</button>' : '<span style="opacity:.7">That\'s every contract so far.</span>'}
      <button data-go="map" style="font:bold 14px sans-serif;padding:8px 14px;background:#d9bd7e;border:0;border-radius:4px;cursor:pointer">Campaign map</button>
      <button data-go="replay" style="font:bold 14px sans-serif;padding:8px 14px;background:#d9bd7e;border:0;border-radius:4px;cursor:pointer">Replay (R)</button>
      <button data-go="shop" style="font:bold 14px sans-serif;padding:8px 14px;background:#7a1f1f;color:#f3ead2;border:0;border-radius:4px;cursor:pointer">Upgrades (U)</button></div>`);
  }
  const R = reviews[reviewer];
  const notes: Record<string, [string, string]> = {
    daybreak: ['Missed deadline: sunrise', R.daybreak],
    deadline: [`Missed the client's deadline: ${formatTime(endHour(twist, night.end))}`, R.deadline],
    spared: [`Scared the wrong person to death: ${victimData.name}`, R.spared],
    fled: [`Client left the premises: ${victimData.name}`, R.fled],
    exorcised: [`Exorcised by ${threats.priest.name}`, R.exorcised],
    trapped: [`Captured by ${threats.hunter.name}`, R.trapped],
    recalled: ['Recalled for reckless haunting', R.recalled],
  };
  const [why, quip] = notes[state.lostWhy] ?? ['', ''];
  const signature = reviewer === 'hr' ? 'Human Resources (Deceased)' : `Prudence Vale, Head of Continuous Improvement${(contract.act ?? 1) >= 3 || run ? ' (Deceased)' : ''}`;
  if (shopOpen) return paper(shopHtml());
  if (run) return paper(`<div style="font:bold 24px Georgia,serif;margin:8px 0 2px">Endless shift over</div>
    <div style="margin:10px 0"><span style="opacity:.7">Fell on:</span> ${contract.title}</div>
    <div style="margin:10px 0"><span style="opacity:.7">What went wrong:</span> <b>${why}</b></div>
    ${quip ? `<div style="margin:14px 0;font-style:italic">"${quip}"<br>— ${signature}</div>` : ''}
    <div style="margin:10px 0;font-size:18px">Nights survived: <b>${run.night - 1}</b> · Run score: <b>${run.score}</b></div>
    <div style="margin:4px 0 10px">${run.score > 0 && run.score >= run.best ? '<b style="color:#a01818">New best!</b> ' : ''}Best run: ${run.best} (${run.bestNights} night${run.bestNights === 1 ? '' : 's'})</div>${scrawl}<div style="height:12px"></div>
    <div class="stamp" style="position:absolute;right:28px;top:60px;border:4px solid #a01818;color:#a01818;font:bold 22px sans-serif;padding:2px 10px;transform:rotate(10deg);opacity:.8">CLOCKED OFF</div>
    <div style="display:flex;gap:10px"><button data-go="newrun" style="font:bold 14px sans-serif;padding:8px 14px;background:#2e2410;color:#f3ead2;border:0;border-radius:4px;cursor:pointer">New run (Enter)</button>
    <button data-go="map" style="font:bold 14px sans-serif;padding:8px 14px;background:#d9bd7e;border:0;border-radius:4px;cursor:pointer">Campaign map</button>
    <button data-go="shop" style="font:bold 14px sans-serif;padding:8px 14px;background:#7a1f1f;color:#f3ead2;border:0;border-radius:4px;cursor:pointer">Upgrades (U)</button></div>`);
  return paper(`<div style="font:bold 24px Georgia,serif;margin:8px 0 2px">Performance review</div>
    <div style="margin:10px 0"><span style="opacity:.7">Contract:</span> ${contract.number}, ${contract.title}</div>
    <div style="margin:10px 0"><span style="opacity:.7">What went wrong:</span> <b>${why}</b></div>
    <div style="margin:14px 0;font-style:italic">"${quip}"<br>— ${signature}</div>${scrawl}
    <div class="stamp" style="position:absolute;right:28px;top:60px;border:4px solid #a01818;color:#a01818;font:bold 22px sans-serif;padding:2px 10px;transform:rotate(10deg);opacity:.8">FAILED</div>
    <div style="display:flex;gap:10px"><button data-go="replay" style="font:bold 14px sans-serif;padding:8px 14px;background:#2e2410;color:#f3ead2;border:0;border-radius:4px;cursor:pointer">Retry contract (Enter)</button>
    <button data-go="shop" style="font:bold 14px sans-serif;padding:8px 14px;background:#7a1f1f;color:#f3ead2;border:0;border-radius:4px;cursor:pointer">Upgrades (U)</button></div>`);
}

// ---- Front end: title screen, campaign map, settings and the pause menu (Milestone 8) ----------
let settingsBack: 'title' | 'pause' = 'title', confirmReset = false, menuShown = '';
const btn = (act: string, label: string, primary = false, extra = ''): string =>
  `<button data-act="${act}" ${extra} style="font:bold 16px sans-serif;padding:11px 22px;min-width:220px;margin:5px 0;background:${primary ? '#c9a04a' : 'rgba(243,234,210,0.12)'};color:${primary ? '#2a1d08' : '#f3ead2'};border:1px solid rgba(243,234,210,0.35);border-radius:6px;cursor:pointer">${label}</button>`;
const card = (body: string, w = 460, panelled = true): string => `<div style="width:${w}px;max-width:94vw;box-sizing:border-box;color:#f3ead2;font:15px sans-serif;text-align:center;padding:22px;${panelled ? 'background:rgba(12,10,22,0.78);border-radius:14px;box-shadow:0 20px 60px rgba(0,0,0,.5)' : ''}">${body}</div>`;
const bestRun = (): number => (readJson(ENDLESS) as EndlessRun | null)?.best ?? 0;
/** The Endless haunting button: open once act three's last contract is done (or in playtest mode). */
const endlessHtml = (): string => endlessOpen() ? btn('endless', 'Endless haunting') : btn('endless-locked', '🔒 Endless haunting (finish act three)', false, 'disabled');
function menuHtml(): string {
  const st = stars(), list = contracts;
  if (scene === 'title') {
    const next = nextContract(list, st), tot = starTotal(list, st);
    return card(`<div style="font:italic 15px Georgia,serif;letter-spacing:3px;opacity:.75">DEATH INCORPORATED PRESENTS</div>
      <div style="font:bold 64px Georgia,serif;line-height:1;margin:10px 0 4px;color:#e8f4ff;text-shadow:0 0 24px #6fa8ff">Scared to Death</div>
      <div style="font:italic 16px Georgia,serif;opacity:.8;margin-bottom:26px">You are Mortimer: four hundred years dead, retired, and back on the clock.<br>Your job: frighten the living, to death.</div>
      <div style="display:flex;flex-direction:column;align-items:center">
      ${btn('continue', tot.got ? `Continue: Contract ${next.number}` : 'Start the first contract', true)}
      ${btn('map', 'Campaign map')}${endlessHtml()}${btn('record', 'Employee record')}${btn('settings', 'Settings')}</div>
      <div style="margin-top:22px;font-size:13px;opacity:.7">★ ${tot.got} / ${tot.of} · ✦ ${wallet.credits} soul credits${bestRun() ? ` · Endless best ${bestRun()}` : ''}</div>`, 520, false);
  }
  if (scene === 'map') {
    const acts = [...new Set(list.map(c => c.act ?? 1))].sort();
    const actNames: Record<number, string> = { 1: 'Act One: Back from Retirement', 2: 'Act Two: Under New Management', 3: 'Act Three: Performance Improvement Plan' };
    const cardsOf = (act: number): string => [...list].filter(c => (c.act ?? 1) === act).sort((a, b) => a.number - b.number).map(c => {
      const open = settings.unlockAll || unlocked(list, st, c.id), got = st[c.id] ?? 0;
      return `<div ${open ? `data-act="play" data-id="${c.id}"` : ''} style="width:190px;min-height:104px;padding:10px 12px;box-sizing:border-box;text-align:left;background:${open ? '#e3c98f' : '#6b5a3a'};color:#2e2410;border-radius:3px 10px 10px 10px;cursor:${open ? 'pointer' : 'default'};opacity:${open ? 1 : 0.55};box-shadow:0 8px 20px rgba(0,0,0,.45);font:13px 'Courier New',monospace">
        <div style="font-weight:bold;opacity:.7">CONTRACT ${String(c.number).padStart(2, '0')}</div>
        <div style="font:bold 17px Georgia,serif;margin:6px 0">${c.title}</div>
        <div style="font-size:20px;color:#8a5a00">${open ? '★'.repeat(got) + '☆'.repeat(3 - got) : '🔒'}</div>
        <div style="font-size:11px;opacity:.75">${open ? (got ? `Best: ${got} star${got > 1 ? 's' : ''}` : 'Not yet completed') : 'Finish the one before'}</div></div>`;
    }).join('');
    const sections = acts.map(act => `<div style="font:bold 20px Georgia,serif;margin:4px 0 8px;text-align:left;opacity:.9">${actNames[act] ?? `Act ${act}`}</div>
      <div style="display:flex;flex-wrap:wrap;gap:12px;justify-content:center;margin-bottom:12px">${cardsOf(act)}</div>`).join('');
    return card(`<div style="font:bold 34px Georgia,serif;margin-bottom:6px">Campaign</div>
      <div style="opacity:.75;margin-bottom:10px">${settings.unlockAll ? 'Playtest mode: every contract is open (Settings).' : 'Pick a contract. Finish one to open the next.'}</div>
      <div style="max-height:calc(100vh - 190px);overflow-y:auto">${sections}
      <div style="font:bold 20px Georgia,serif;margin:4px 0 8px;text-align:left;opacity:.9">After hours</div>
      <div style="margin-bottom:12px">${endlessHtml()}<div style="font-size:12px;opacity:.7">A random house every night, each harder than the last. One loss ends the run.${bestRun() ? ` Best run: ${bestRun()}.` : ''}</div></div></div>${btn('back', 'Back (Esc)')}`, 860);
  }
  if (scene === 'record') {
    const r = record, got = new Set(r.earned);
    const stat = (k: string, n: number | string): string => `<div style="display:flex;justify-content:space-between;margin:3px 0"><span style="opacity:.75">${k}</span><b>${n}</b></div>`;
    const why: Record<string, string> = { daybreak: 'Sunrise', deadline: 'Missed deadlines', spared: 'Wrong person', fled: 'Clients fled', exorcised: 'Exorcisms', trapped: 'Jarred', recalled: 'Recalls' };
    const losses = Object.entries(r.lossesBy).map(([k, n]) => `${why[k] ?? k} ${n}`).join(' · ');
    const badges = achievements.map(a => `<div title="${a.text}" style="display:flex;gap:10px;align-items:flex-start;text-align:left;padding:7px 9px;border-radius:6px;background:${got.has(a.id) ? 'rgba(201,160,74,0.22)' : 'rgba(243,234,210,0.06)'};opacity:${got.has(a.id) ? 1 : 0.55}">
      <div style="font-size:22px;filter:${got.has(a.id) ? 'none' : 'grayscale(1)'}">${got.has(a.id) ? a.emoji : '🔒'}</div><div><div style="font-weight:bold">${a.name}</div><div style="font-size:12px;opacity:.8">${a.text}</div></div></div>`).join('');
    return card(`<div style="font:bold 30px Georgia,serif">Employee record</div>
      <div style="font:italic 14px Georgia,serif;opacity:.75;margin-bottom:10px">Mortimer, Contract Poltergeist (reinstated). Employed since 1625.</div>
      <div style="max-height:calc(100vh - 170px);overflow-y:auto;padding-right:4px">
      <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(190px,1fr));gap:2px 24px;text-align:left;margin-bottom:12px">
      ${stat('Nights worked', r.nights)}${stat('Contracts won', r.wins)}${stat('Souls collected', r.souls)}${stat('Sent up / down', `${r.heaven} ☁️ / ${r.hell} 🔥`)}
      ${stat('Scares', r.scares)}${stat('Phobia hits', r.phobiaHits)}${stat('Combos', r.combos)}${stat('Soul credits earned', r.credits)}
      ${stat('Nights failed', r.losses)}${stat('Longest endless run', `${r.bestRun} night${r.bestRun === 1 ? '' : 's'}`)}</div>
      ${losses ? `<div style="font-size:12px;opacity:.7;text-align:left;margin-bottom:10px">Failures: ${losses}</div>` : ''}
      <div style="font:bold 18px Georgia,serif;text-align:left;margin:6px 0">Achievements ${got.size} / ${achievements.length}</div>
      <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:8px">${badges}</div></div>
      ${btn('back', 'Back (Esc)')}`, 760);
  }
  if (scene === 'settings') {
    const row = (label: string, input: string): string => `<label style="display:flex;justify-content:space-between;align-items:center;gap:14px;margin:12px 0;text-align:left"><span>${label}</span>${input}</label>`;
    const slider = (key: 'volume' | 'voice' | 'effects' | 'ambience'): string => `<input data-set="${key}" type="range" min="0" max="1" step="0.05" value="${settings[key]}" style="width:180px">`;
    const sel = (key: string, opts: [string, string][], cur: string): string => `<select data-set="${key}" style="font:14px sans-serif;padding:5px">${opts.map(([v, l]) => `<option value="${v}" ${v === cur ? 'selected' : ''}>${l}</option>`).join('')}</select>`;
    return card(`<div style="font:bold 34px Georgia,serif;margin-bottom:10px">Settings</div>
      ${row('Volume', slider('volume'))}
      ${row('Voices', slider('voice'))}
      ${row('Sound effects', slider('effects'))}
      ${row('Ambience', slider('ambience'))}
      ${row('Night-time ambience', `<input data-set="ambient" type="checkbox" ${settings.ambient ? 'checked' : ''}>`)}
      ${row('Subtitles for recorded lines', `<input data-set="subtitles" type="checkbox" ${settings.subtitles ? 'checked' : ''}>`)}
      ${row('Subtitle size', sel('subtitleSize', [['small', 'Small'], ['medium', 'Medium'], ['large', 'Large']], settings.subtitleSize))}
      ${row('Graphics quality', sel('quality', [['low', 'Low (no shadows)'], ['medium', 'Medium'], ['high', 'High']], settings.quality))}
      ${row('Touch controls', sel('touch', [['auto', 'Automatic'], ['on', 'Always on'], ['off', 'Off']], settings.touch))}
      ${row('Show control hints', `<input data-set="help" type="checkbox" ${settings.help ? 'checked' : ''}>`)}
      ${row('First-night tutorial', `<input data-set="tutorial" type="checkbox" ${settings.tutorial ? 'checked' : ''}>`)}
      ${row('Playtest: open every contract', `<input data-set="unlockAll" type="checkbox" ${settings.unlockAll ? 'checked' : ''}>`)}
      ${row('Prototype: Final Destination rules (contract 1)', `<input data-set="finalDestination" type="checkbox" ${settings.finalDestination ? 'checked' : ''}>`)}
      <div style="text-align:left;font-size:12px;opacity:.7;margin:14px 0;line-height:1.6">Keys: WASD or click to move · Q/E or right-drag to turn · wheel to zoom · arrows to pan · [ ] floors · 1–0, -, =, Z X V B N powers · drift over a ? to read a clue · C case file · Tab fast-forward · M mute · Esc pause</div>
      <div style="display:flex;flex-direction:column;align-items:center">${btn('back', 'Back (Esc)', true)}
      ${btn('reset', confirmReset ? 'Really wipe all progress? Click again' : 'Reset campaign progress', false, confirmReset ? 'data-armed="1"' : '')}</div>`);
  }
  // Pause.
  return card(`<div style="font:bold 40px Georgia,serif;margin-bottom:4px">Paused</div>
    <div style="opacity:.75;margin-bottom:18px">${run ? `Endless ${contract.title} · run score ${run.score}` : `Contract ${contract.number}: ${contract.title}`}</div>
    <div style="display:flex;flex-direction:column;align-items:center">${btn('resume', 'Resume (Esc)', true)}${btn('restart', 'Restart contract')}${btn('settings', 'Settings')}${btn('quit', 'Quit to campaign map')}</div>`);
}
const inMenu = (): boolean => scene === 'title' || scene === 'map' || scene === 'settings' || scene === 'record' || scene === 'pause';
/** Applies a setting the moment it changes, and saves it. */
function applySettings(): void {
  saveSettings();
  sound?.setVolume(settings.volume);
  sound?.setLevels(settings.effects, settings.ambience, settingsData.duck);
  for (const a of [voiceNow, letter]) if (a) a.volume = voiceVolume();
  sound?.setAmbient(settings.ambient, state.witching);
  const q = qualityOf(settings.quality);
  maxRatio = Math.min(devicePixelRatio || 1, touch ? v('maxPixelRatioTouch') : v('maxPixelRatio'), q.pixelRatio);
  pixelRatio = Math.min(pixelRatio, maxRatio);
  renderer.setPixelRatio(pixelRatio);
  if (renderer.shadowMap.enabled !== q.shadows) {
    renderer.shadowMap.enabled = q.shadows;
    view.traverse(o => { const m = (o as THREE.Mesh).material; if (m) for (const x of [m].flat()) x.needsUpdate = true; });
  }
  touch = settings.touch === 'on' || (settings.touch === 'auto' && coarse);
  hud.style.display = settings.help ? '' : 'none';
  fit();
}
menu.addEventListener('click', e => {
  const el = (e.target as HTMLElement).closest('[data-act]');
  const act = el?.getAttribute('data-act');
  if (!act) return;
  if (act === 'continue') go(nextContract(contracts, stars()).id);
  else if (act === 'play') go(el!.getAttribute('data-id')!);
  else if (act === 'endless' && endlessOpen()) go('endless-new');
  else if (act === 'map') scene = 'map';
  else if (act === 'record') scene = 'record';
  else if (act === 'settings') { settingsBack = scene === 'pause' ? 'pause' : 'title'; scene = 'settings'; }
  else if (act === 'back') scene = scene === 'settings' ? settingsBack : 'title';
  else if (act === 'resume') scene = 'play';
  else if (act === 'restart') go(contract.id);
  else if (act === 'quit') { bankRun(); toMenu('map'); }
  else if (act === 'reset') {
    if (el!.getAttribute('data-armed')) { store.removeItem(STARS); store.removeItem(WALLET); wallet = newWallet(); confirmReset = false; note('Campaign progress wiped.'); }
    else confirmReset = true;
  }
  menuShown = '';
});
menu.addEventListener('input', e => {
  const el = e.target as HTMLInputElement, key = el.getAttribute('data-set') as keyof Settings | null;
  if (!key) return;
  settings = { ...settings, [key]: el.type === 'checkbox' ? el.checked : el.type === 'range' ? Number(el.value) : el.value } as Settings;
  applySettings();
});
/** Redraws the menu only when the screen changes, so a dragged slider isn't rebuilt under the pointer. */
function drawMenu(): void {
  menu.style.display = inMenu() ? 'flex' : 'none';
  const key = `${scene}:${confirmReset}:${wallet.credits}`;
  if (inMenu() && key !== menuShown) { menu.innerHTML = menuHtml(); menuShown = key; }
  const hide = scene === 'title' || scene === 'map' || scene === 'record' || (scene === 'settings' && settingsBack === 'title');
  for (const el of [top, bar, hud]) el.style.visibility = hide ? 'hidden' : '';
}

let shopOpen = false;
/** The Death Inc. requisitions catalogue: upgrades and outfits for soul credits. */
function shopHtml(): string {
  const btn = (id: string, label: string, ok: boolean): string =>
    `<button data-buy="${id}" ${ok ? '' : 'disabled'} style="font:bold 13px sans-serif;padding:5px 10px;min-width:92px;background:${ok ? '#2e2410' : '#b9a57a'};color:#f3ead2;border:0;border-radius:4px;cursor:${ok ? 'pointer' : 'default'}">${label}</button>`;
  const line = (name: string, text: string, b: string): string =>
    `<div style="display:flex;justify-content:space-between;align-items:center;gap:10px;margin:7px 0"><div><b>${name}</b><div style="font-size:12px;opacity:.75">${text}</div></div>${b}</div>`;
  const ups = shop.upgrades.map(u => {
    const lvl = wallet.levels[u.id] ?? 0, price = priceOf(u, wallet);
    return line(`${u.name} ${'●'.repeat(lvl)}${'○'.repeat(u.prices.length - lvl)}`, u.text, price === null ? btn(u.id, 'Maxed', false) : btn(u.id, `${price} ✦`, price <= wallet.credits));
  }).join('');
  const fits = shop.outfits.map(o => line(`<span style="color:${o.glow}">●</span> ${o.name}`, wallet.wearing === o.id ? 'Wearing' : wallet.outfits.includes(o.id) ? 'Owned' : 'Outfit',
    wallet.wearing === o.id ? btn(o.id, 'Worn', false) : wallet.outfits.includes(o.id) ? btn(o.id, 'Wear', true) : btn(o.id, `${o.price} ✦`, o.price <= wallet.credits))).join('');
  return `<div style="font:bold 24px Georgia,serif;margin:8px 0 2px">Requisitions</div>
    <div style="margin-bottom:8px">Soul credits: <b>${wallet.credits} ✦</b> <span style="font-size:12px;opacity:.7">(upgrades apply from your next night)</span></div>
    ${ups}<hr style="border:0;border-top:1px dashed #8a7240">${fits}
    <button data-go="back" style="margin-top:12px;font:bold 14px sans-serif;padding:8px 14px;background:#d9bd7e;border:0;border-radius:4px;cursor:pointer">Back (U)</button>`;
}
/** Buys an upgrade or outfit, or puts on one already owned. */
function shopBuy(id: string): void {
  if (wallet.outfits.includes(id)) wallet = { ...wallet, wearing: id };
  else wallet = buy(shop, wallet, id) ?? wallet;
  saveWallet();
  shown.delete(memo);
}

/** A priest or hunter in the room takes the scare too; at Fright 100 they flee the house. */
function scareVisitor(vis: Visitor, a: AbilityDef, key: string, phobia: string | undefined, at: THREE.Vector3): void {
  const gearFail = vis === hunter && hunter.gearFailed(state.t) ? threats.hunter.gearFailMult : 1;
  const r = resolveScare(vis.mind, a, key, state.t, { resolve: vis.data.resolve / gearFail, typeModifiers: {}, alone: false, dark: false, phobia }, fearTuning());
  applyScare(vis.mind, a, key, state.t, r);
  earnFromScare(night, state.energy, r.gain, hour());
  if (vis.mind.fear >= 100 && vis.mode === 'working') {
    vis.flee();
    note(`${vis.data.name} runs screaming into the night!`);
  }
  void at;
}

/** Suspicion rises with every scare someone notices; thresholds bring the priest and the hunter. */
function raiseSuspicion(n: number): void {
  const before = state.suspicion;
  state.suspicion = Math.min(100, before + n);
  const callers = household.filter(o => isAlive(o.v));
  if (!callers.length) return; // nobody left to pick up the phone
  const devout = callers.find(o => o.data.traits.includes('devout'));
  const first = (devout ?? callers[0]).first;
  for (const who of callsFor(threats, before, state.suspicion, !!devout)) {
    const vis = who === 'priest' ? priest : hunter;
    if (vis.mode !== 'away' || vis.arriveAt !== Infinity) continue;
    vis.call(state.t + threats.travelHours * v('hourSeconds'));
    note(`${first} phones ${vis.data.name}. ${who === 'priest' ? 'A priest' : 'A ghost hunter'} is on the way, about an hour out.`);
  }
}

// ---- The spirit trap ----------------------------------------------------------------------------
let trapObj: Interactable | null = null;
const trapRing = new THREE.MeshBasicMaterial({ color: '#59d0ff', transparent: true, opacity: 0.35, side: THREE.DoubleSide, depthWrite: false });
const trapBeam = new THREE.MeshBasicMaterial({ color: '#59d0ff', transparent: true, opacity: 0.12, side: THREE.DoubleSide, depthWrite: false, blending: THREE.AdditiveBlending });
function placeTrap(t: { x: number; z: number; floor: number }): void {
  const g = new THREE.Group();
  const box = new THREE.Mesh(new THREE.BoxGeometry(0.5, 0.25, 0.4), new THREE.MeshStandardMaterial({ color: '#30343a', metalness: 0.6, roughness: 0.4 }));
  box.position.y = 0.125;
  const ring = new THREE.Mesh(new THREE.RingGeometry(threats.hunter.trapRadius - 0.08, threats.hunter.trapRadius, 40), trapRing);
  ring.rotation.x = -Math.PI / 2; ring.position.y = 0.03;
  // A pale column of light over the trap, so it can be seen from across the house.
  const beam = new THREE.Mesh(new THREE.CylinderGeometry(threats.hunter.trapRadius, threats.hunter.trapRadius, 2.2, 32, 1, true), trapBeam);
  beam.position.y = 1.1;
  g.add(box, ring, beam);
  g.position.set(t.x, floorY(t.floor), t.z);
  levels[t.floor].group.add(g);
  const room = roomAt(house.floors[t.floor].rooms, t.x, t.z)?.name ?? '';
  trapObj = { group: g, floor: t.floor, room, tipped: false, id: `trap:${state.t}`, kind: 'trap', affords: ['nudge', 'throw', 'appliance', 'slam'], busy: false };
  levels[t.floor].objects.push(trapObj);
}
function removeTrap(): void {
  if (!trapObj) return;
  const lvl = levels[trapObj.floor];
  lvl.group.remove(trapObj.group);
  lvl.objects.splice(lvl.objects.indexOf(trapObj), 1);
  trapObj = null;
}

// ---- Blessed rooms glow gold ------------------------------------------------------------------------
const blessedGlow = new Map<string, THREE.Mesh>();
function showBlessed(): void {
  for (const room of priest.blessed) {
    if (blessedGlow.has(room)) continue;
    const f = house.floors.findIndex(fl => fl.rooms.some(r => r.name === room));
    const [x, z, w, d] = house.floors[f].rooms.find(r => r.name === room)!.rect;
    const m = new THREE.Mesh(new THREE.PlaneGeometry(w, d), new THREE.MeshBasicMaterial({ color: '#ffcf40', transparent: true, opacity: 0.38, depthWrite: false }));
    m.rotation.x = -Math.PI / 2;
    m.position.set(x + w / 2, floorY(f) + 0.02, z + d / 2);
    levels[f].group.add(m);
    blessedGlow.set(room, m);
  }
}

/** The victim's case file, Death Inc. style: what the contract says and what you have found out. */
function caseFileHtml(status: string): string {
  const m = victim.mind, f = m.fear;
  const row = (k: string, v: string): string => `<div style="margin:5px 0"><span style="display:inline-block;width:110px;opacity:.7">${k}</span>${v}</div>`;
  const known = (what: string, label: string): string => state.known.includes(what) ? `<b>${label}</b>` : '<span style="opacity:.5">??? (unknown)</span>';
  const notes = state.notes.map(n => `<li style="margin:4px 0">${n}</li>`).join('') || '<li style="opacity:.6">Nothing yet. Inspect the house (F) and watch how they react.</li>';
  return `<div style="position:relative;width:560px;max-width:92vw;background:#e3c98f;color:#2e2410;font:15px 'Courier New',monospace;padding:34px 36px 28px;border-radius:3px 10px 10px 10px;box-shadow:0 18px 50px rgba(0,0,0,.6)">
    ${household.length > 1
    ? household.map((o, i) => `<div data-who="${i}" style="position:absolute;top:-26px;left:${i * 118}px;width:112px;height:28px;background:${i === focusIx ? '#e3c98f' : '#b89a5e'};border-radius:8px 8px 0 0;padding:6px 10px;box-sizing:border-box;font-weight:bold;font-size:13px;cursor:pointer;white-space:nowrap;overflow:hidden">${o.v.mode === 'dead' ? '✝ ' : o.v.mode === 'gone' ? '🚪 ' : ''}${o.first}</div>`).join('')
    : `<div style="position:absolute;top:-26px;left:0;width:190px;height:28px;background:#e3c98f;border-radius:8px 8px 0 0;padding:6px 14px;font-weight:bold;font-size:13px">CASE FILE No. ${String(contract.number).padStart(4, '0')}</div>`}
    <div id="file-close" style="position:absolute;top:10px;right:14px;cursor:pointer;font:bold 18px sans-serif">✕</div>
    <div style="display:flex;gap:18px;align-items:flex-start">
      <div style="width:96px;height:118px;background:#cdb47a;border:3px solid #fff8e8;box-shadow:0 2px 6px rgba(0,0,0,.3);display:flex;align-items:center;justify-content:center;font:bold 34px Georgia,serif;color:#7a6234;transform:rotate(-3deg)">${victimData.name.split(' ').map(w => w[0]).join('')}</div>
      <div style="flex:1">
        <div style="font-size:12px;letter-spacing:2px;opacity:.7">DEATH INCORPORATED · FRIGHT DIVISION</div>
        <div style="font:bold 24px Georgia,serif;margin:4px 0">${victimData.name}, ${victimData.age}</div>
        <div style="font-style:italic">${victimData.bio}</div>
      </div>
    </div>
    <hr style="border:0;border-top:1px dashed #8a7240;margin:16px 0">
    ${fdMode ? row('Requested', `<b>${sentence!.text}</b><br><span style="font-size:13px;opacity:.8">Any accident with a prop will do; the more creative, the better it pays (the request, near misses first, herding, more traps laid). Rig hazards (${keyLabel(abilities.find(b => b.target === 'hazard')?.key ?? '')}) where nobody can see, then frighten ${first} into them. The calm have near misses; the frightened don't.</span>`)
      + row('Hazards', hazardProps.map(h => `${h.def.name}, ${h.def.room.toLowerCase()}${h.spent ? ' (sprung)' : h.primed ? ' <b>(rigged)</b>' : ''}<span style="opacity:.7"> · needs ${first} ${h.def.needs}</span>`).join('<br>')) : ''}
    ${fdMode ? '' : row('Contract', `${household.length > 1 ? `Scare ${needed === 1 && twist?.spare ? household.filter(o => isTarget(twist, o.data.id)).map(o => o.first).join(', ') : `${needed} of ${household.length}`}` : 'Scare'} to death before ${formatTime(endHour(twist, night.end))}`)}${twist?.label ? row('Client', `<b>${twist.label}.</b>${twist.rule ? ` ${twist.rule}` : ''}`) : ''}${pieces.length ? row('Set piece', pieces.map(o => `${o.setpiece!.name}, ${o.room.toLowerCase()}${state.setpieces.includes(o.id) ? ' (used tonight)' : ` (${keyLabel(abilities.find(b => b.id === 'setpiece')?.key ?? '')}, once a night)`}`).join('; ')) : ''}${contract.brief ? row('Notes', contract.brief) : ''}
    ${household.length > 1 && !isTarget(twist, victimData.id) ? row('Status', '<b style="color:#a01818">NOT TO BE HARMED</b>') : ''}
    ${row('Phobias', victimData.phobias.map(p => known(`phobia:${p}`, nice(p))).join(', ') || 'none')}
    ${row('Traits', victimData.traits.map(id => known(`trait:${id}`, traitDefs[id]?.name ?? id) + (state.known.includes(`trait:${id}`) && traitDefs[id]?.counter ? ` <span style="opacity:.7">(${traitDefs[id].counter})</span>` : '')).join('<br><span style="display:inline-block;width:110px"></span>') || 'none')}
    ${row('Now', status)}
    ${row(fdMode ? 'Nerve' : 'Fright', `${meter(f, fearColour(f), 160)} ${Math.floor(f)} · ${fdMode ? NERVE_NAME[nerveOf(f, FD.nerve)] : fearState(f)}`)}
    ${row('Flight', `${meter(m.flight, '#ff7a5a', 160)} ${Math.floor(m.flight)}`)}
    <div style="margin-top:12px;opacity:.7">Field notes</div><ul style="margin:4px 0 0 18px;padding:0">${notes}</ul>
    ${state.won ? '<div style="position:absolute;right:30px;bottom:30px;border:4px solid #a01818;color:#a01818;font:bold 26px sans-serif;padding:4px 12px;transform:rotate(-12deg);opacity:.85">DECEASED</div>' : ''}
    <div style="margin-top:16px;font-size:12px;opacity:.6">Game paused. Press C or Esc to close.</div>
  </div>`;
}

const alive = (): boolean => isAlive(victim);
const nice = (id: string): string => id.replace('the_', 'the ').replace('_', ' ');
/** Adds a discovery to the case file, once, and says it. */
function reveal(what: string, text: string): void {
  if (!state.known.includes(what)) { state.known.push(what); state.notes.push(text); note(text); }
}
/** The unread clue nearest the ghost on this floor, within reach (cluePickup m), if any. */
function clueUnder(reach = v('cluePickup')): ClueMark | undefined {
  return clueMarks
    .filter(m => m.o.floor === state.floor && !state.known.includes(m.o.clue!.reveals) && dist(m.o.group.position.x, m.o.group.position.z) <= reach)
    .sort((p, q) => dist(p.o.group.position.x, p.o.group.position.z) - dist(q.o.group.position.x, q.o.group.position.z))[0];
}
/** Reads a clue: into the case file, and shown (and voiced, when recorded) as a subtitle. */
function readClue(m: ClueMark): string {
  const { reveals, text } = m.o.clue!;
  state.known.push(reveals);
  state.notes.push(text);
  tutor('inspect');
  subtitle(text, m.voice);
  return reveals;
}
/** Each step: bob the question marks over their objects (they follow a nudged or thrown one), and read one the ghost drifts into. */
function updateClues(): void {
  for (const m of clueMarks) {
    // Drawn over walls so it is never lost behind furniture, so only on the floor in view.
    m.sprite.visible = m.o.floor === state.floor && !state.known.includes(m.o.clue!.reveals);
    if (!m.sprite.visible) continue;
    if (!m.lift) m.lift = new THREE.Box3().setFromObject(m.o.group).max.y - m.o.group.position.y + 0.35;
    const p = m.o.group.position;
    m.sprite.position.set(p.x, p.y + m.lift + Math.sin(state.t * 2.4 + p.x) * 0.07, p.z);
  }
  const m = clueUnder();
  if (m) readClue(m);
}
/** Tests: read the nearest unread clue within power range, as if the ghost drifted onto it. */
function inspect(): string {
  const m = clueUnder(range());
  return m ? readClue(m) : 'nothing';
}
// Subtitles: clue text at the bottom of the screen, with the voice line when there is one.
const subs = panel('left:50%;transform:translateX(-50%);width:max-content;max-width:min(760px, 92vw);box-sizing:border-box;text-align:center;font:19px/1.35 sans-serif;color:#fff;text-shadow:0 0 3px #000,0 1px 2px #000;background:rgba(0,0,0,0.6);padding:6px 16px;border-radius:6px;display:none');
subs.id = 'subtitle';
let subsUntil = 0, subsVoice: HTMLAudioElement | null = null;
function subtitle(text: string, voice?: string): void {
  say(subs, text);
  subsVoice = null;
  const url = voice && clueVoices[`../assets/audio/clues/${voice}.mp3`];
  if (voice) voiceAsked.push(`clues/${voice}`);
  const words = text.split(/\s+/).length;
  subsUntil = state.t + Math.max(v('subtitleMinSeconds'), words * v('subtitleSecondsPerWord'));
  if (url) {
    subsVoice = speakUrls([url]);
    if (!subsVoice) return;
    subsVoice.addEventListener('loadedmetadata', () => { if (subsVoice && isFinite(subsVoice.duration)) subsUntil = Math.max(subsUntil, state.t + subsVoice.duration + 0.5); });
  }
}

function objectEffect(a: AbilityDef, o: Interactable): void {
  if (a.id === 'nudge') { if (!physics.nudge(o, state.ghost)) effects.tip(o, a.duration); }
  else if (a.id === 'slam') effects.jolt(o, a.duration);
  else if (a.id === 'appliance') effects.possess(o, a.duration);
  else if (a.id === 'levitate') effects.lift(o, a.duration);
  else if (a.id === 'possess') effects.wander(o, a.duration);
  else if (a.id === 'setpiece' && o.setpiece) {
    const sp = o.setpiece, top = o.group.position.clone();
    effects[sp.look](o, a.duration);
    effects.words(sp.text, top.clone().setY(top.y + 2.2), '#ffd27a', a.duration, { rise: 0.6, size: Math.max(2.4, sp.text.length * 0.22) });
    if (sp.emoji) effects.swarm(sp.emoji, top, a.duration);
    const lamp = levels[o.floor].lamps.get(o.room);
    if (sp.flicker && lamp) effects.flicker(lamp, lampBase, a.duration);
    for (const id of sp.sounds ?? []) sound?.scare(id);
  }
  else if (a.id === 'throw') {
    // Across the room: mirror the object's spot through the room's centre.
    const [rx, rz, rw, rd] = house.floors[o.floor].rooms.find(r => r.name === o.room)!.rect;
    const cx = rx + rw / 2, cz = rz + rd / 2, p = o.group.position;
    const to = new THREE.Vector3(clamp(2 * cx - p.x, rx + 0.4, rx + rw - 0.4), floorY(o.floor), clamp(2 * cz - p.z, rz + 0.4, rz + rd - 0.4));
    if (!physics.throw(o, to)) effects.hurl(o, to, a.duration);
  }
}

/** Haunted house: every lamp flickers, every free object rattles, every room on this floor knocks. */
function houseEffect(a: AbilityDef): void {
  levels.forEach(lvl => lvl.lamps.forEach(lamp => effects.flicker(lamp, lampBase, a.duration)));
  levels.forEach(lvl => lvl.objects.filter(o => !o.busy && o.kind !== 'trap').forEach(o => effects.jolt(o, a.duration)));
  for (const r of house.floors[state.floor].rooms) {
    const [rx, rz, rw, rd] = r.rect;
    effects.ripple(new THREE.Vector3(rx + rw / 2, floorY(state.floor), rz + rd / 2), '#ff9a9a', a.duration, 3);
  }
  effects.words('AAAAH!', new THREE.Vector3(victim.pos.x, floorY(victim.floor) + 2.4, victim.pos.z), '#ff5050', 2.5, { rise: 0.8, size: 1.6 });
}

function roomEffect(a: AbilityDef, room: string, at: THREE.Vector3): void {
  if (a.id === 'flicker') effects.flicker(levels[state.floor].lamps.get(room)!, lampBase, a.duration);
  else if (a.id === 'knock') effects.ripple(at, '#cfe0ff', a.duration);
  else if (a.id === 'coldspot') effects.cloud(at, '#bfe6ff', a.duration);
  else if (a.id === 'apparition') effects.apparition(at, outfit.color, outfit.glow, a.duration);
  else if (a.id === 'smell') {
    const [rx, rz, rw, rd] = house.floors[state.floor].rooms.find(r => r.name === room)!.rect;
    effects.cloud(new THREE.Vector3(rx + rw / 2, at.y, rz + rd / 2), '#8fbf4a', a.duration);
  } else if (a.id === 'writing') {
    // On a standing wall within range, on the poltergeist's side, the one that best faces the
    // camera so the player can read it; in the air if there is none.
    const cam = { x: Math.sin(state.orbit.yaw * Math.PI / 180), z: Math.cos(state.orbit.yaw * Math.PI / 180) };
    let best: { score: number; x: number; z: number; yaw: number; nx: number; nz: number } | null = null;
    for (const w of levels[state.floor].walls) {
      if (w.mats[4].opacity < 0.99) continue;
      const [x1, z1, x2, z2] = w.wall, dx = x2 - x1, dz = z2 - z1;
      const k = clamp(((state.ghost.x - x1) * dx + (state.ghost.z - z1) * dz) / (dx * dx + dz * dz), 0.2, 0.8);
      const px = x1 + dx * k, pz = z1 + dz * k;
      const yaw = w.mesh.rotation.y, side = Math.sign((state.ghost.x - px) * Math.sin(yaw) + (state.ghost.z - pz) * Math.cos(yaw)) || 1;
      const nx = Math.sin(yaw) * side, nz = Math.cos(yaw) * side, facing = nx * cam.x + nz * cam.z;
      if (dist(px, pz) > range() || facing <= 0.2) continue;
      const score = facing - dist(px, pz) * 0.05;
      if (!best || score > best.score) best = { score, x: px, z: pz, yaw: yaw + (side < 0 ? Math.PI : 0), nx, nz };
    }
    const off = house.wallThickness / 2 + 0.02;
    if (best) effects.words(a.text ?? 'GET OUT', new THREE.Vector3(best.x + best.nx * off, at.y + 1.5, best.z + best.nz * off), '#e01818', a.duration, { yaw: best.yaw, size: 2 });
    else effects.words(a.text ?? 'GET OUT', at.clone().setY(at.y + 1.6), '#e01818', a.duration, { size: 2 });
  }
}

// ---- Witching hour: a colour shift and a chime -----------------------------------------------
let audio: AudioContext | null = null, sound: Sound | null = null;
const MUTE = 'scared-to-death.muted';
/** Browsers start audio on the first tap or key: from then on, the ambient drone plays. */
function wakeAudio(): void {
  audio ??= audioContext();
  void audio.resume();
  if (!sound) {
    sound = new Sound(audio, settings.volume); sound.setMuted(store.getItem(MUTE) === '1'); sound.setAmbient(settings.ambient, state.witching); sound.setLevels(settings.effects, settings.ambience, settingsData.duck);
    // This house's own night sounds (data/ambience.json): the sea at the lighthouse, traffic at the penthouse.
    const amb = ambienceData as unknown as { beds: Record<string, BedDef>; houses: Record<string, string> };
    sound.setBed(amb.beds[amb.houses[contract.house ?? 'house'] ?? amb.houses.default] ?? amb.beds[amb.houses.default]);
    // Recorded effects (data/sfx.json), decoded in the background.
    sound.loadSamples(Object.fromEntries(Object.entries(sfxFiles).map(([path, url]) => [path.replace(/^.*\/sfx\/|\.mp3$/g, ''), loadable(url)])), sfxData.gain);
  }
}
addEventListener('pointerdown', wakeAudio);
addEventListener('keydown', wakeAudio);
/** The recorded effects (CC0, Freesound), keyed by their path under assets/audio/sfx. */
const sfxFiles = import.meta.glob<string>('../assets/audio/sfx/**/*.mp3', { eager: true, query: '?url', import: 'default' });
/** Who screams in what register (victims' scream field; unset: by a hash of their id). */
const screamOf = (d: HouseholdData): 'low' | 'high' => d.scream ?? ([...d.id].reduce((h, c) => h + c.charCodeAt(0), 0) % 2 ? 'high' : 'low');
function chime(): void {
  if (!audio) return;
  [0, 0.9, 1.8].forEach(d => {
    const t0 = audio!.currentTime + d, o = audio!.createOscillator(), g = audio!.createGain();
    o.type = 'sine'; o.frequency.value = 196;
    g.gain.setValueAtTime(0.25, t0); g.gain.exponentialRampToValueAtTime(0.001, t0 + 1.6);
    o.connect(g).connect(sound?.out ?? audio!.destination); o.start(t0); o.stop(t0 + 1.6);
  });
}
function tune(notes: [number, number, OscillatorType][], gap: number, len: number): void {
  if (!audio) return;
  notes.forEach(([f, d, type], i) => {
    const t0 = audio!.currentTime + i * gap + d, o = audio!.createOscillator(), g = audio!.createGain();
    o.type = type; o.frequency.setValueAtTime(f, t0);
    if (type === 'sawtooth') o.frequency.exponentialRampToValueAtTime(f * 0.94, t0 + len);
    g.gain.setValueAtTime(0.18, t0); g.gain.exponentialRampToValueAtTime(0.001, t0 + len);
    o.connect(g).connect(sound?.out ?? audio!.destination); o.start(t0); o.stop(t0 + len);
  });
}
/** Heaven: a rising harp arpeggio. Hell: a sad trombone. */
const harp = (): void => { if (!sound?.sample('death/heaven')) heavenTune(); };
const trombone = (): void => { sound?.sample('death/hell'); hellTune(); };
const heavenTune = (): void => tune([523, 659, 784, 1047, 1319, 1568].map(f => [f, 0, 'triangle']), 0.12, 1.2);
const hellTune = (): void => tune([[294, 0, 'sawtooth'], [277, 0, 'sawtooth'], [262, 0, 'sawtooth'], [247, 0.15, 'sawtooth']], 0.45, 0.7);

function setWitching(on: boolean): void {
  state.witching = on;
  sky.color.set(on ? '#c49bff' : '#b8c4ff');
  sky.groundColor.set(on ? '#3a1a40' : '#3a3040');
  (view.background as THREE.Color).set(on ? '#2a1838' : '#1b2236');
  view.fog!.color.set(on ? '#2a1838' : '#1b2236');
  sound?.ambient(on);
  if (on) quip('witching');
  if (on) { chime(); note('The clock strikes three. The witching hour begins: abilities cost 25% less.'); }
}

// ---- Update ----------------------------------------------------------------------------------
const axis = (plus: string, minus: string): number => (down.has(plus) ? 1 : 0) - (down.has(minus) ? 1 : 0);

/** Where each walker last stepped, and how far they have gone since (footsteps). */
const strides = new Map<object, { x: number; z: number; floor: number; walked: number }>();
/** Footsteps for everyone moving on the ghost's floor, louder the closer they are. */
function footsteps(dt: number): void {
  if (!sound) return;
  const fs = ambienceData.footsteps;
  const walkers: { pos: THREE.Vector3; floor: number; on: boolean }[] = [
    ...household.filter(o => o.v.mode !== 'dead' && o.v.mode !== 'gone' && !o.v.limp).map(o => ({ pos: o.v.pos, floor: o.v.floor, on: true })),
    ...visitors.map(vis => ({ pos: vis.pos, floor: vis.floor, on: vis.present })),
  ];
  for (const w of walkers) {
    const last = strides.get(w.pos) ?? { x: w.pos.x, z: w.pos.z, floor: w.floor, walked: 0 };
    const d = last.floor === w.floor ? Math.hypot(w.pos.x - last.x, w.pos.z - last.z) : 0;
    const speed = d / Math.max(dt, 1e-3), running = speed > fs.runSpeed;
    last.walked += d; last.x = w.pos.x; last.z = w.pos.z; last.floor = w.floor;
    strides.set(w.pos, last);
    if (last.walked < (running ? fs.runStride : fs.walkStride)) continue;
    last.walked = 0;
    const far = Math.hypot(w.pos.x - state.ghost.x, w.pos.z - state.ghost.z);
    if (!w.on || w.floor !== state.floor || far > fs.range || d > 1) continue; // d > 1: a teleport, not a step
    const surface = roomAt(house.floors[w.floor].rooms, w.pos.x, w.pos.z)?.floor ?? 'wood';
    sound.step(surface, fs.vol * (1 - far / fs.range), running);
  }
}
function play(dt: number): void {
  sound?.tick(dt);
  footsteps(dt);
  if (pressed('Escape')) { scene = 'pause'; return; }
  if (pressed('KeyC')) { scene = 'file'; tutor('file'); return; }
  if (pressed('KeyM') && sound) { sound.setMuted(!sound.muted); store.setItem(MUTE, sound.muted ? '1' : '0'); if (voiceNow) voiceNow.volume = voiceVolume(); letter.volume = voiceVolume(); note(sound.muted ? 'Sound off (M)' : 'Sound on (M)'); }
  // Floors: the camera and the ghost change floor together. [GUESS] the brief does not say
  // whether changing floor moves the poltergeist or only the view. ] goes up, [ down (Jonny's
  // keyboard has no Page Up/Down); Page Up/Down still work.
  const up = pressed('BracketRight') || pressed('PageUp'), downKey = pressed('BracketLeft') || pressed('PageDown');
  const nf = clamp(state.floor + (up ? 1 : 0) - (downKey ? 1 : 0), 0, house.floors.length - 1);
  if (nf !== state.floor) {
    state.floor = nf; state.target = null;
    // A floor that covers only part of the house (a tower, a mezzanine): the poltergeist goes to
    // the middle of the nearest room on it (clear of the stairs), and the camera with him.
    if (!roomAt(house.floors[nf].rooms, state.ghost.x, state.ghost.z)) {
      const near = house.floors[nf].rooms.map(r => r.rect).map(([x, z, w, d]) => ({ x: x + w / 2, z: z + d / 2 }))
        .sort((a, b) => Math.hypot(a.x - state.ghost.x, a.z - state.ghost.z) - Math.hypot(b.x - state.ghost.x, b.z - state.ghost.z))[0];
      if (near) { state.ghost = near; state.orbit = { ...state.orbit, focus: { ...near } }; }
    }
  }

  rotate(axis('KeyQ', 'KeyE') * v('cameraRotateSpeed') * dt, 0);
  const pan = cameraRelative(axis('ArrowUp', 'ArrowDown'), axis('ArrowRight', 'ArrowLeft'), state.orbit.yaw);
  const ps = v('cameraPanSpeed') * dt;
  state.orbit = { ...state.orbit, focus: clampToHouse({ x: state.orbit.focus.x + pan.x * ps, z: state.orbit.focus.z + pan.z * ps }) };

  const move = cameraRelative(axis('KeyW', 'KeyS'), axis('KeyD', 'KeyA'), state.orbit.yaw);
  const gs = v('ghostSpeed') * dt;
  let next = state.ghost;
  if (move.x || move.z) {
    state.target = null;
    next = clampToHouse({ x: state.ghost.x + move.x * gs, z: state.ghost.z + move.z * gs });
  } else if (state.target) next = stepToward(state.ghost, state.target, gs);
  // Passing through a wall costs energy (Jonny, 2026-12-13); doorways are free. Without the
  // energy the wall stops the poltergeist.
  const into = roomAt(house.floors[state.floor].rooms, next.x, next.z)?.name;
  if (into && into !== ghostRoom() && priest.blessed.includes(into)) {
    next = state.ghost; state.target = null;
    if (state.t > toastUntil) { note(`The ${into.toLowerCase()} is blessed. You can't go in.`); ghostAct('Flinch'); }
  }
  const crossed = levels[state.floor].walls.filter(w => crossesWall(state.ghost, next, w.wall)), walls = crossed.length;
  if (walls && !spend(state.energy, walls * v('wallPassCost'))) {
    next = state.ghost; state.target = null;
    if (state.t > toastUntil) note(`Passing through a wall costs ${v('wallPassCost')} energy`);
  } else if (walls) {
    // Through the wall: it ripples with ectoplasm where he passes, and he squeezes through.
    for (const w of crossed) {
      const [x1, z1, x2, z2] = w.wall, dx = x2 - x1, dz = z2 - z1, len2 = dx * dx + dz * dz || 1;
      const k = clamp(((next.x - x1) * dx + (next.z - z1) * dz) / len2, 0, 1);
      effects.phase(new THREE.Vector3(x1 + dx * k, floorY(state.floor) + 1.0, z1 + dz * k), -Math.atan2(dz, dx), outfit.glow, w.mats);
    }
    ghostAct('Phase');
  }
  state.ghost = next;
  // The stairs are a slope: on them the ghost rises and sinks with the treads, and past halfway
  // it is on the floor above (seamless floors; [ and ] still jump).
  const st = onStairs(flights, next.x, next.z, state.floor);
  if (st) state.floor = stairFloor(st.k, st.flight);
  if (state.target && next.x === state.target.x && next.z === state.target.z) state.target = null;

  // Cutaway: walls on the viewed floor between the camera and its focus fade out.
  let faded = 0;
  levels.forEach((lvl, f) => lvl.walls.forEach(w => {
    const fade = f === state.floor && wallFaces(w.wall, state.orbit, v('wallFadeMargin'));
    if (fade) faded++;
    const o = approach(w.mats[4].opacity, fade ? v('wallFadedOpacity') : 1, v('wallFadeSpeed'), dt);
    for (const m of w.mats) { m.opacity = o; m.depthWrite = o > 0.99; }
    w.mesh.castShadow = o > 0.99; // a faded wall stops blocking the moonlight
  }));
  state.fadedWalls = faded;

  if (state.lost) { endRunNight(false, 0); logNight(false); scene = 'review'; return; }
  if (over()) {
    effects.update(); for (const o of household) o.v.update(dt, hour()); state.t += state.won ? dt : 0;
    if (fdDeathAt && state.t >= fdDeathAt) { fdDeathAt = 0; startDeathScene(); }
    return;
  }
  for (const a of abilities) if (pressed(a.key)) {
    // Telekinesis is picked first, then aimed by hand at the thing to grab.
    if (a.target === 'lift') { arm(a); continue; }
    if (a.target === 'held') { aimThrow(a); continue; }
    // His face when a power will not go: a flinch on holy ground, a shrug otherwise.
    const r = useAbility(a);
    if (r === 'blessed') ghostAct('Flinch');
    else if (['no-energy', 'cooldown', 'no-target', 'locked', 'banned', 'awake'].includes(r)) ghostAct('Shrug');
  }
  updateClues();
  if (fdMode) { hazardStep(); updateHazards(hazardProps, STEP, { x: state.ghost.x, z: state.ghost.z, floor: state.floor }, 4, state.t); }
  effects.update();
  if (drag && !tk.holding) drag = null; // the grip ran out or a blessing broke it
  if (aiming && !tk.holding) { aiming = false; aimScreen = null; aimFinger = -1; }
  // The guide line: with the mouse whenever something is held; on touch while aiming a throw.
  const aim = tk.holding && !drag && (!coarse || (aiming && aimScreen)) ? aimTarget() : null;
  tk.update(state.t, aim?.at ?? null, !!aim?.snapped);
  tormentStep();
  const before = hour();
  state.t += dt;
  const h = hour();
  for (const o of household) {
    o.v.houseSuspicion = state.suspicion;
    o.v.update(dt, h);
    decayFear(o.v.mind, state.t, dt, fearTuning());
    if (!isAlive(o.v)) continue;
    // Company: someone else from the household in the room talks them down (Flight falls faster).
    if (!o.v.mind.asleep && household.some(q => q !== o && isAlive(q.v) && !q.v.mind.asleep && q.v.room === o.v.room && q.v.floor === o.v.floor)) {
      o.v.mind.flight = Math.max(0, o.v.mind.flight - v('comfortFlightPerSecond') * dt);
    }
    householdSenses(o);
  }
  if (tutorial) {
    const g = household[focusIx].v, f = g.mind.fear;
    if (state.t > dt) drifted += Math.hypot(state.ghost.x - driftFrom.x, state.ghost.z - driftFrom.z);
    driftFrom = { ...state.ghost };
    if (drifted > 2) tutor('moved');
    if (g.floor === state.floor && dist(g.pos.x, g.pos.z) <= range()) tutor('near');
    if (f >= 40) tutor('scared');
    if (f >= 80) tutor('petrified');
  }
  trickle(night, state.energy, dt);
  const tier = cappedTier(twist, tierFor(night, state.energy.earned));
  if (tier > state.tier) { state.tier = tier; tutor(`tier${tier}`); quip('tier'); note(`Tier ${tier} unlocked: ${night.tiers[tier - 1].name}. Range ${range()} m.`); }
  if (isWitching(night, h) !== state.witching) setWitching(!state.witching);
  const ends = endHour(twist, night.end), warnAt = ends - (night.end - night.dawnWarning);
  if (before < warnAt && h >= warnAt) { note(ends < night.end ? `${formatTime(warnAt)}. The client's deadline is in an hour.` : '5:00 am. The sun rises in an hour.'); quip('dawn'); }
  if (state.t < 0.5 && !tutorial && !mort.line) { if (contract.opening) mort.say(contract.opening, state.t); else quip('start'); }
  if (fdMode && !fdBriefed) { fdBriefed = true; note(`Rig the ⚙ hazards (${keyLabel(abilities.find(b => b.target === 'hazard')?.key ?? '')}) unseen, then frighten ${first} into one. Any accident counts; creative ones pay more. Requested: ${sentence!.text}`); toastUntil = state.t + 12; }
  for (const o of household) {
    if (!isAlive(o.v)) continue;
    if (o.v.mind.flight >= 60 && !bolting.has(o)) { bolting.add(o); quip('flight_high', o.first); }
    else if (o.v.mind.flight < 40) bolting.delete(o);
  }
  // A long quiet spell: he grumbles (only once nothing has happened for a while).
  if (mort.quietFor(state.t) > 60 && household.every(o => state.t - o.v.mind.lastScareAt > 45)) quip('idle');
  for (const vis of visitors) decayFear(vis.mind, state.t, dt, fearTuning());
  const arriving = visitors.filter(vis => vis.mode === 'away' && state.t >= vis.arriveAt);
  priest.update(dt, state.t, () => priest.work(dt, ghostRoom()));
  hunter.update(dt, state.t, () => hunter.work(dt, state.t));
  physicsStep(dt);
  for (const vis of arriving) if (vis.present) {
    if (vis === hunter) { note(`${vis.data.name} has arrived. His EMF meter hears any power used within ${threats.hunter.emfRange} m of him, and he sets a spirit trap right there. Keep your distance.`); toastUntil = state.t + 7; }
    else note(`${vis.data.name} has arrived.`);
    quip(vis === priest ? 'priest' : 'hunter');
  }
  showBlessed();
  if (hunter.trap && !trapObj) placeTrap(hunter.trap);
  if (!hunter.trap && trapObj) removeTrap();
  trapRing.color.set(hunter.trap && state.t >= hunter.trap.armedAt ? '#ff5050' : '#59d0ff');
  trapBeam.color.copy(trapRing.color);
  trapBeam.opacity = 0.1 + 0.06 * Math.sin(state.t * 4);
  if (hunter.trap && state.t >= hunter.trap.armedAt && within(hunter.trap, ghostAt(), threats.hunter.trapRadius)) {
    state.capture = { presses: 0, elapsed: 0 };
    scene = 'trap';
  }
  state.exorcism = priest.mode === 'working' && priest.rite
    ? exorcism(threats, state.exorcism, within(posOf(priest), ghostAt(), threats.priest.riteRange), dt)
    : exorcism(threats, state.exorcism, false, dt);
  if (state.exorcism >= 100) { state.lost = true; state.lostWhy = 'exorcised'; }
  if (isDaybreak(night, h)) { state.lost = true; state.lostWhy = 'daybreak'; }
  else if (h >= ends) { state.lost = true; state.lostWhy = 'deadline'; }
  for (const o of household) if (o.v.mode === 'gone' && !o.fledNoted) {
    o.fledNoted = true;
    if (!isTarget(twist, o.data.id)) note(`${o.first} has left the house, safe and sound. The client approves.`);
    else if (household.filter(q => q.v.mode !== 'gone' && isTarget(twist, q.data.id)).length < needed) { setFocus(o); state.lost = true; state.lostWhy = 'fled'; }
    else note(`${o.first} fled the house! Never mind: ${needed - deadCount()} still to go.`);
  }
}

/** A pet that senses the ghost barks; a medium who sees it says so. Both raise Suspicion. */
function householdSenses(o: Occupant): void {
  const ghostNear = (p: { x: number; z: number }, floor: number, r: number): boolean => floor === state.floor && dist(p.x, p.z) <= r;
  if (o.pet) {
    const pt = traitDefs.has_pets;
    o.pet.follow(o.v.pos, STEP, v('petSpeed'));
    if (ghostNear(o.pet.pos, o.pet.floor, pt.senseRange!) && state.t >= o.pet.nextBark && !priest.blessed.includes(ghostRoom() ?? '')) {
      o.pet.nextBark = state.t + pt.barkEvery!;
      o.pet.bark();
      sound?.bark();
      effects.words('WOOF!', o.pet.pos.clone().setY(o.pet.pos.y + 1), '#ffd27a', 1.2, { rise: 0.5, size: 0.9 });
      const petRoom = roomAt(house.floors[o.pet.floor]?.rooms ?? [], o.pet.pos.x, o.pet.pos.z)?.name;
      for (const q of household) if (isAlive(q.v) && q.v.room === petRoom && q.v.floor === o.pet.floor) { q.v.mind.fear = Math.min(99, q.v.mind.fear + pt.barkFear!); }
      raiseSuspicion(pt.barkSuspicion!);
      if (!state.known.includes('trait:has_pets')) reveal('trait:has_pets', `${o.pet.data.name} growls at thin air. ${o.first}'s ${o.pet.data.kind} can sense you!`);
      else note(`${o.pet.data.name} barks at you! Suspicion +${pt.barkSuspicion}`);
    }
  }
  const medium = o.data.traits.includes('medium') ? traitDefs.medium : null;
  if (medium && !o.v.mind.asleep && o.v.room === ghostRoom() && o.v.floor === state.floor && state.t >= o.seenAt) {
    o.seenAt = state.t + medium.seeEvery!;
    raiseSuspicion(medium.seeSuspicion!);
    effects.words('👁️', o.v.pos.clone().setY(o.v.pos.y + 2.3), '#d9a6ff', 1.5, { rise: 0.3, size: 0.6 });
    if (!state.known.includes('trait:medium')) reveal('trait:medium', `${o.first} looks straight at you. "Hello, spirit." A medium!`);
    else note(`${o.first}: "I can see you, dear. Shall we talk?"`);
  }
}

// ---- Draw ------------------------------------------------------------------------------------
function drawVictimHud(): void {
  const m = victim.mind, f = m.fear, st = fearState(f);
  const status = m.asleep ? 'Asleep' : victim.doing;
  const h = hour(), pulse = h >= night.clockPulse && Math.sin(t * 8) > 0;
  const e = state.energy, next = state.tier < cappedTier(twist, night.tiers.length) ? night.tiers[state.tier] : undefined;
  const tierPct = next ? Math.min(100, (e.earned / next.at) * 100) : 100;
  say(top, `<span style="font-size:15px;color:${pulse ? '#ff5050' : state.witching ? '#d9a6ff' : '#eee'}"><b>${formatTime(h)}</b> · ${periodAt(night, h).name} <span style="opacity:.7">×${periodAt(night, h).energy}</span></span>
    <span>⚡ <b>${Math.floor(e.current)}</b> · Tier ${state.tier} ${night.tiers[state.tier - 1].name} ${meter(tierPct, '#8fb8ff', 60)}</span>
    ${household.length === 1
    ? fdMode ? `<span><b>${first}</b> &nbsp;<b style="color:${fearColour(f)}">${NERVE_NAME[nerveOf(f, FD.nerve)]}</b> ${meter(f, fearColour(f))} &nbsp;<span style="color:#d9b8ff">⚰️ Requested: ${sentence!.text}</span></span>`
    : `<span><b>${first}</b> &nbsp;Fright <b>${Math.floor(f)}</b> ${meter(f, fearColour(f))} &nbsp;Flight <b>${Math.floor(m.flight)}</b> ${meter(m.flight, '#ff7a5a')}${m.flight > 60 ? ' <span style="color:#ff7a5a">about to bolt!</span>' : ''}</span>`
    : `<span>${deadCount()}/${needed} ✝</span>${household.map(o => `<span><b>${o.first}</b>${isTarget(twist, o.data.id) ? '' : ' <span title="Not to be harmed">🛡</span>'} ${o.v.mode === 'dead' ? '✝' : o.v.mode === 'gone' ? 'fled' : `${meter(o.v.mind.fear, fearColour(o.v.mind.fear), 40)} ${meter(o.v.mind.flight, '#ff7a5a', 26)}`}</span>`).join('')}`}
    <span>Suspicion <b>${Math.floor(state.suspicion)}</b> ${meter(state.suspicion, '#c9a0ff', 60)}</span>
    ${visitors.filter(vis => vis.arriveAt !== Infinity && vis.mode !== 'gone').map(vis => `<span style="color:#ffd27a">${vis === priest ? '⛪' : '🔦'} ${vis.data.name.split(' ').pop()}: ${vis.mode === 'away' ? `arrives ${formatTime(night.start + vis.arriveAt / v('hourSeconds'))}` : vis === priest ? (priest.rite ? 'the rite!' : `blessed ${priest.blessed.length}`) : hunter.trap ? 'trap set' : 'hunting'}</span>`).join('')}
    ${twist?.label ? `<span style="color:#ffd27a" title="${twist.rule ?? ''}">📋 ${twist.label}</span>` : ''}
    ${state.exorcism > 0 ? `<span style="color:#ff9a9a">Exorcism ${meter(state.exorcism, '#ff4040', 70)}</span>` : ''}
    <span style="flex:1"></span>
    <button id="file-btn" style="font:bold 13px sans-serif;background:#d9bd7e;color:#3a2a10;border:0;border-radius:4px;padding:6px 12px;cursor:pointer">📁 File${touch ? '' : ' (C)'}</button>`);
  hud.style.top = `${top.offsetHeight + 8}px`;
  // Subtitles sit just above the powers; a message steps up above them while they show.
  const subOn = state.t < subsUntil && (scene === 'play' || scene === 'trap');
  if (state.t >= subsUntil && subsVoice) { subsVoice.pause(); subsVoice = null; }
  // A recording is speaking: the ambience dips under it; with subtitles off its words stay hidden.
  const speaking = voiceBusy() || (!letter.paused && !letter.ended);
  sound?.duck(speaking);
  const scale = textScale();
  subs.style.fontSize = `${Math.round(19 * scale)}px`;
  subs.style.display = subOn && (settings.subtitles || !subsVoice || subsVoice.paused) ? 'block' : 'none';
  subs.style.bottom = `calc(${bar.offsetHeight + 24}px + env(safe-area-inset-bottom))`;
  // A phone in portrait: subtitles (and Mortimer) keep clear of the touch buttons on the right.
  const padRight = touch && scene === 'play' && pad.offsetWidth && (innerWidth < 760 || subs.offsetWidth / 2 + pad.offsetWidth + 20 > innerWidth / 2) ? pad.offsetWidth + 20 : 0;
  subs.style.left = padRight ? 'calc(12px + env(safe-area-inset-left))' : '50%';
  subs.style.right = padRight ? `calc(${padRight}px + env(safe-area-inset-right))` : '';
  subs.style.transform = padRight ? 'none' : 'translateX(-50%)';
  subs.style.width = padRight ? 'auto' : 'max-content';
  voiceAside();
  const aside = scene === 'play' ? mort.now(state.t) : null;
  const asideHidden = !settings.subtitles && !!mort.line && mort.line === asideVoiced && voiceBusy();
  mortBox.style.fontSize = `${Math.round(15 * scale)}px`;
  mortBox.style.display = aside && !asideHidden ? 'block' : 'none';
  if (aside) {
    say(mortBox, `<span style="font:bold 12px sans-serif;font-style:normal;color:#9fe0ff;letter-spacing:1px">MORTIMER</span><br>${aside}`);
    // Bottom left above the powers; when a message is showing he steps up above it, so he never
    // covers the contract briefing (playtest 2026-12-15). Narrow screens: a full-width line.
    const narrow = innerWidth < 760, toastUp = (shown.get(toast) ? (toast.offsetHeight || 56) + 8 : 0) + (subOn ? (subs.offsetHeight || 60) + 8 : 0);
    mortBox.style.maxWidth = narrow ? 'none' : 'min(360px, 30vw)';
    mortBox.style.right = narrow ? `calc(${padRight || 12}px + env(safe-area-inset-right))` : '';
    mortBox.style.bottom = `calc(${bar.offsetHeight + 24 + Math.max(toastUp, narrow ? 46 : 0)}px + env(safe-area-inset-bottom))`;
  }
  const lesson = scene === 'play' && tutorial ? tutorial.text(state.t, touch) : null;
  tutorBox.style.display = lesson ? 'flex' : 'none';
  if (lesson && tutorial) {
    tutorBox.style.top = `${top.offsetHeight + 8}px`;
    const n = tutorial.data.steps.length, tipping = !!tutorial.tip && state.t < tutorial.tip.until;
    say(tutorBox, `<span style="flex:none;font-size:22px">${tipping ? '💡' : '👻'}</span><span style="flex:1"><b style="color:#8fb8ff">${tipping ? 'Tip' : `First night ${Math.min(tutorial.at + 1, n)}/${n}`}</b> · ${lesson}</span><button data-tut="skip" style="flex:none;font:12px sans-serif;background:#444;color:#eee;border:0;border-radius:4px;padding:4px 8px;cursor:pointer">Skip</button>`);
    // On a narrow screen the guidance takes the control hints' place; on a wide one they sit below it.
    if (innerWidth < 760) hud.style.display = 'none';
    else { hud.style.display = settings.help ? '' : 'none'; hud.style.top = `${top.offsetHeight + tutorBox.offsetHeight + 16}px`; }
  } else hud.style.display = settings.help ? '' : 'none';
  toast.style.bottom = `calc(${bar.offsetHeight + 24 + (subOn ? subs.offsetHeight + 8 : 0)}px + env(safe-area-inset-bottom))`;
  pad.style.display = touch && scene === 'play' ? 'flex' : 'none';
  caseFile.style.display = scene === 'file' ? 'flex' : 'none';
  if (scene === 'file') say(caseFile, caseFileHtml(status));
  say(bar, abilities.map(a => {
    // The set piece: named after this house's piece, and spent once every piece has played tonight.
    const spent = a.id === 'setpiece' && (!pieces.length || pieces.every(o => state.setpieces.includes(o.id)));
    if (a.id === 'setpiece' && pieces.length === 1) a = { ...a, name: pieces[0].setpiece!.name.replace(/^The (.)/, (_, c: string) => c.toUpperCase()) };
    const wait = Math.max(0, (state.ready[a.id] ?? 0) - state.t), no = spent ? 'used' : forbidden(twist, a, state.uses), locked = !!no || overTier(a);
    const cost = costOf(a), poor = cost > e.current, left = twist?.maxUses !== undefined ? twist.maxUses - (state.uses[a.id] ?? 0) : null;
    const on = (armed && a.target === 'lift') || (aiming && a.target === 'held');
    return `<div data-key="${a.key}" style="background:${on ? 'rgba(60,120,170,0.9);outline:2px solid #9ff0ff' : 'rgba(20,18,30,0.8)'};padding:4px 7px;border-radius:6px;font-size:12px;opacity:${locked ? 0.3 : wait || poor ? 0.55 : 1};text-align:center;min-width:52px${no === 'banned' ? ';text-decoration:line-through' : ''}">
      ${touch ? '' : `<b>${keyLabel(a.key)}</b> `}${a.name}<br><span style="opacity:.8">${no === 'banned' ? 'banned' : spent ? (pieces.length ? 'used tonight' : 'none here') : no === 'used' ? 'used up' : no === 'tier' ? 'over budget' : overTier(a) ? `tier ${a.tier}` : wait ? `${wait.toFixed(0)}s` : `${cost} ⚡${left !== null ? ` ·${left}` : ''}`}</span></div>`;
  }).join(''));
  for (const o of household) {
    const w = o.v, wm = w.mind, label = o.label;
    const head = w.body.position.clone().add(new THREE.Vector3(0, wm.asleep || w.mode === 'dead' ? 0.8 : 2, 0)).project(camera);
    const onScreen = w.body.visible && w.floor === state.floor && head.z < 1 && (scene === 'play' || scene === 'pause' || scene === 'trap');
    label.style.left = `${((head.x + 1) / 2) * innerWidth}px`;
    label.style.top = `${((1 - head.y) / 2) * innerHeight}px`;
    say(label, onScreen ? `${o.first}${wm.asleep ? ' 💤' : ''}<div style="font-size:11px;opacity:.85">${wm.asleep ? 'Asleep' : w.doing}</div><div style="width:60px;height:5px;background:#333;margin:2px auto 0"><div style="height:100%;width:${wm.fear}%;background:${fearColour(wm.fear)}"></div></div><div style="width:60px;height:3px;background:#333;margin:1px auto 0"><div style="height:100%;width:${wm.flight}%;background:#ff7a5a"></div></div>` : '');
  }
  if (state.t > toastUntil) say(toast, '');
  toast.style.display = shown.get(toast) && (scene === 'play' || scene === 'trap') ? 'block' : 'none';
  memo.style.display = scene === 'results' || scene === 'review' || scene === 'intro' ? 'flex' : 'none';
  if (memo.style.display === 'flex') say(memo, memoHtml());
  say(banner, scene === 'death' ? `<div style="font-size:26px;margin-top:-40vh"><b>${victimData.name} was scared to death!</b></div>`
    : scene === 'trap' && state.capture ? `<div style="color:#ff6a6a"><b>Caught in a spirit trap!</b></div><div style="font-size:22px;margin-top:8px">Mash SPACE to escape: ${state.capture.presses} / ${threats.hunter.mashNeeded} · ${Math.max(0, threats.hunter.mashSeconds - state.capture.elapsed).toFixed(1)} s</div>`
    : '');
}

let t = 0;
/** Height of the ghost's floor where it is: on the stairs, the tread under it. */
function ghostFloorY(): number {
  const st = onStairs(flights, state.ghost.x, state.ghost.z, state.floor);
  return st ? stairHeight(st.flight, st.k, house.floorHeight) : floorY(state.floor);
}
let camY = 0, lastDraw = 0, shadowFrame = 0;
/** The scene last drawn: a change to a memo, letter or menu screen wipes in (see sceneWipe). */
let drawnScene = '';
/** Screens that arrive with a wipe, and how: the full ink reveal, or a quick one between menus. */
function sceneWipe(from: string, to: string): void {
  const menuish = (x: string): boolean => x === 'title' || x === 'map' || x === 'settings' || x === 'record';
  if (!from) { wipe.reveal(); return; } // the page has just loaded: the ink draws back
  if (to === 'results' || to === 'review' || to === 'intro') wipe.reveal();
  else if (from === 'intro' && to === 'play') wipe.reveal();
  else if (menuish(to) && (menuish(from) || from === 'pause')) wipe.reveal(transitionsData.quick);
}
function draw(): void {
  if (scene !== drawnScene) { sceneWipe(drawnScene, scene); drawnScene = scene; }
  // The view glides up and down with the ghost instead of jumping a floor.
  const dt = Math.min(0.1, Math.max(0, t - lastDraw)); lastDraw = t;
  camY += (ghostFloorY() - camY) * Math.min(1, dt * v('cameraFloorGlide'));
  // Off the stairs ([ or ], or a jump) the view moves straight to the floor.
  if (!onStairs(flights, state.ghost.x, state.ghost.z, state.floor)) camY = ghostFloorY();
  const o = state.orbit, off = cameraOffset(o), y = camY;
  camera.position.set(o.focus.x + off.x, y + off.y, o.focus.z + off.z);
  camera.lookAt(o.focus.x, y, o.focus.z);
  levels.forEach((lvl, f) => {
    lvl.group.visible = f <= state.floor;
    // Furniture below the floor in view is under its floorboards: not drawn (fewer draw calls).
    for (const pc of lvl.pieces) pc.group.visible = f === state.floor;
  });
  poolLamps();
  ghost.position.set(state.ghost.x, ghostFloorY() + v('ghostHover') + Math.sin(t * 2) * 0.08, state.ghost.z);
  // Mortimer turns to face where he is drifting (Jonny, 2026-12-14), easing round, and sways a little.
  if (Number.isNaN(ghostFacing)) { ghostFacing = ghostHeading = state.orbit.yaw * Math.PI / 180; ghostWas = { ...state.ghost }; } // first look: towards the camera
  const mdx = state.ghost.x - ghostWas.x, mdz = state.ghost.z - ghostWas.z, moved = Math.hypot(mdx, mdz);
  if (moved > 1e-3 && moved < 1) ghostHeading = Math.atan2(mdx, mdz); // a jump (a teleport) keeps his heading
  ghostWas = { ...state.ghost };
  const turn = Math.atan2(Math.sin(ghostHeading - ghostFacing), Math.cos(ghostHeading - ghostFacing));
  ghostFacing += turn * Math.min(1, v('ghostTurnRate') * Math.max(0, t - ghostDrawnAt));
  ghostDrawnAt = t;
  ghost.rotation.y = ghostFacing + Math.sin(t * 1.3) * 0.12;
  const ghostSpeed = moved < 1 ? moved / Math.max(dt, 1e-3) : 0;
  animateGhost(dt, ghostSpeed);
  ghostFx.update(new THREE.Vector3(ghost.position.x, ghost.position.y - 0.25, ghost.position.z), ghostFloorY(), ghostSpeed, t, scene === 'play' || scene === 'pause' || scene === 'file' || scene === 'trap');
  sheet.rotation.z = Math.sin(t * 2.1) * 0.06;
  marker.visible = !!state.target;
  if (state.target) marker.position.set(state.target.x, floorY(state.floor) + 0.02, state.target.z);
  const floorName = house.floors[state.floor].name;
  say(hud, `<b>${floorName}</b><br>${touch ? 'Tap: move · Drag: rotate · Pinch: zoom · Two fingers: pan<br>Telekinesis, then press on a small thing: drag, flick to fling · ▲▼: floor · Tap a power to use it' : 'Click floor or WASD: move · 0 then click-drag a small thing: grab it, flick to fling · Right-drag or Q/E: rotate · Wheel: zoom<br>Arrows: pan · [ ]: floor down/up · drift over a ? to read a clue · C: case file · Tab: speed up time · M: sound · Esc: pause'}${state.t < state.doorLockedUntil ? '<br><span style="color:#ff7a5a">Front door locked</span>' : ''}`);
  for (const o of household) o.v.draw(t);
  if (!victim.limp) deathScene?.pose(victim.body);
  for (const vis of visitors) {
    vis.body.position.copy(vis.pos);
    vis.body.visible = vis.present && vis.floor <= state.floor;
  }
  for (const o of household) {
    o.v.body.visible = o.v.mode !== 'gone' && o.v.floor <= state.floor;
    if (o.pet) o.pet.body.visible = o.v.mode !== 'gone' && o.pet.floor <= state.floor;
  }
  drawVictimHud();
  drawMenu();
  if (!renderer.shadowMap.autoUpdate) renderer.shadowMap.needsUpdate = shadowFrame++ % 2 === 0;
  renderer.render(view, camera);
}

// ---- Loop: fixed step, frame time clamped ---------------------------------------------------
let scene: 'play' | 'pause' | 'file' | 'trap' | 'death' | 'results' | 'review' | 'title' | 'map' | 'settings' | 'record' | 'intro' = 'play';
function step(): void {
  // Tab speeds up time between scares, but not in the witching hour (brief).
  const runs = scene === 'play' && down.has('Tab') && !state.witching && !over() ? v('timeSpeedUp') : 1;
  if (scene === 'play') for (let i = 0; i < runs; i++) { play(STEP); t += STEP; if (i === 0) hit.clear(); }
  else if (scene === 'death' && deathScene) {
    deathScene.update(STEP);
    for (const o of household) { if (o.v.limp) o.v.update(STEP, hour()); else o.v.hold(STEP); } // the death clip or tumble plays on
    physicsStep(STEP);
    if (deathScene.done) finishContract();
  }
  else if (scene === 'results') {
    if (pressed('KeyU')) shopOpen = !shopOpen;
    if (pressed('Enter') && contract.next) go(contract.next);
    if (pressed('KeyR') && !run) go(contract.id);
  }
  else if (scene === 'title') { state.orbit = { ...state.orbit, yaw: state.orbit.yaw + 4 * STEP }; if (pressed('Enter')) go(nextContract(contracts, stars()).id); }
  else if (scene === 'map' || scene === 'settings' || scene === 'record') {
    if (settingsBack === 'title' || scene !== 'settings') state.orbit = { ...state.orbit, yaw: state.orbit.yaw + 4 * STEP };
    if (pressed('Escape')) { scene = scene === 'settings' ? settingsBack : 'title'; confirmReset = false; }
  }
  else if (scene === 'intro') { if (pressed('Enter') || pressed('Space')) { scene = 'play'; endLetter(); } }
  else if (scene === 'review') { if (pressed('KeyU')) shopOpen = !shopOpen; if (pressed('Enter') || pressed('KeyR')) go(run ? 'endless-new' : contract.id); }
  else if (scene === 'trap' && state.capture) {
    state.capture.elapsed += STEP;
    if (pressed('Space')) state.capture.presses++;
    const result = mash(threats, state.capture.presses, state.capture.elapsed);
    if (result === 'escaped') {
      quip('escaped_trap');
      // Burst out of the trap: it breaks, and the ghost is thrown clear of it.
      // (The trap can already be gone, if the hunter packed up while the ghost was in it.)
      const tr = hunter.trap ?? state.ghost, dx = state.ghost.x - tr.x, dz = state.ghost.z - tr.z, d = Math.hypot(dx, dz) || 1;
      state.ghost = clampToHouse({ x: tr.x + (dx / d) * (threats.hunter.trapRadius + 1), z: tr.z + (dz / d) * (threats.hunter.trapRadius + 1) });
      if (hunter.trap) hunter.breakTrap(state.t);
      removeTrap();
      state.capture = null; scene = 'play';
      note('You burst free and the trap shatters!');
    } else if (result === 'caught') {
      state.capture = null; scene = 'play';
      if (state.trapFails < (threats.hunter.escapesAllowed ?? 0)) {
        // A second chance (playtest): torn free at a price, half the energy; the trap stays set.
        state.trapFails++;
        state.energy.current = Math.floor(state.energy.current * (1 - (threats.hunter.failEnergy ?? 0.5)));
        const tr = hunter.trap ?? state.ghost, dx = state.ghost.x - tr.x, dz = state.ghost.z - tr.z, d = Math.hypot(dx, dz) || 1;
        state.ghost = clampToHouse({ x: tr.x + (dx / d) * (threats.hunter.trapRadius + 1), z: tr.z + (dz / d) * (threats.hunter.trapRadius + 1) });
        quip('trap_failed');
        note('Torn free, but the trap took half your energy. Get caught again and the night is over.');
        toastUntil = state.t + 5;
      } else { state.lost = true; state.lostWhy = 'trapped'; }
    }
  }
  else if (pressed('Escape') || (scene === 'file' && pressed('KeyC'))) scene = 'play';
  hit.clear();
}
const timer = new THREE.Timer();
timer.connect(document);
let last = clock.now(), acc = 0;
let slow = 0, fast = 0;
/** Dynamic resolution: drop the pixel ratio after a run of slow frames, raise it after fast ones. */
function tuneResolution(ms: number): void {
  slow = ms > v('dynamicResSlowMs') ? slow + 1 : 0;
  fast = ms < v('dynamicResFastMs') ? fast + 1 : 0;
  const next = slow > 90 ? Math.max(v('minPixelRatio'), pixelRatio - 0.25) : fast > 180 ? Math.min(maxRatio, pixelRatio + 0.25) : pixelRatio;
  if (next !== pixelRatio) { pixelRatio = next; renderer.setPixelRatio(pixelRatio); fit(); slow = fast = 0; }
}
function tick(): void {
  const before = last;
  last = clock.now();
  if (!manual && !navigator.webdriver) tuneResolution((last - before) * 1000);
  timer.update(last * 1000);
  acc += Math.min(timer.getDelta(), 0.25);
  while (acc >= STEP) { step(); acc -= STEP; }
  draw();
}
// A headless browser runs timers but few animation frames; tick from a timer when frames stall.
function fallback(): void { if (document.visibilityState === 'visible' && clock.now() - last > 0.1) tick(); }

/** For checks: teleport the ghost, set fear, use an ability by id. */
Object.assign(window, { debug: {
  ghost(x: number, z: number, floor = state.floor) { state.ghost = { x, z }; state.floor = floor; state.target = null; },
  fear(f: number, i = 0) { household[i].v.mind.fear = f; },
  /** Puts someone somewhere (tests): they carry on their routine from there. */
  victimTo(x: number, z: number, floor = 0, i = 0) { const w = household[i].v; w.pos.set(x, floorY(floor), z); w.body.position.copy(w.pos); w.room = roomAt(house.floors[floor].rooms, x, z)?.name ?? w.room; },
  /** As if they were scared just now: the next scare counts as rushed (pacing). */
  justScared(i = 0) { household[i].v.mind.lastScareAt = state.t; },
  use(id: string) { return useAbility(abilities.find(a => a.id === id)!); },
  victimAt(i = 0) { const w = household[i].v; return { x: w.pos.x, z: w.pos.z, floor: w.floor }; },
  flight(f: number, i?: number) { for (const o of i === undefined ? household : [household[i]]) o.v.mind.flight = f; },
  finishDeath() { while (scene === 'death') step(); },
  /** The death scene clock: where it is, when it ends, whether the Reaper has judged. */
  death() { return deathScene ? { time: deathScene.time, length: deathScene.length, judged: deathScene.judged } : null; },
  suspicion(n: number) { raiseSuspicion(n - state.suspicion); },
  /** Called visitors arrive now, the hunter with his gear already unpacked (no grace period). */
  arrive() { for (const vis of visitors) if (vis.arriveAt !== Infinity) vis.arriveAt = state.t - (vis === hunter ? threats.hunter.graceSeconds ?? 0 : 0); },
  bless(...rooms: string[]) { priest.blessed.push(...rooms); },
  inspect,
  clueMarks: () => clueMarks.map(m => ({ reveals: m.o.clue!.reveals, kind: m.o.kind, floor: m.o.floor, x: m.o.group.position.x, z: m.o.group.position.z, visible: m.sprite.visible, voice: m.voice })),
  wallet(credits: number) { wallet = { ...wallet, credits }; saveWallet(); },
  asleep(on: boolean, i = 0) { household[i].v.mind.asleep = on; },
  trip(i = 0, x = 0, z = 1, kind: 'trip' | 'bump' | 'hit' = 'trip') { household[i].v.stagger(kind, new THREE.Vector3(x, 0, z)); },
  object(id: string) { const o = levels.flatMap(l => l.objects).find(q => q.id === id || q.kind === id); return o && { id: o.id, x: o.group.position.x, y: o.group.position.y, z: o.group.position.z, tipped: o.tipped, up: new THREE.Vector3(0, 1, 0).applyQuaternion(o.group.quaternion).y }; },
  objects() { return levels.flatMap(l => l.objects).map(o => ({ id: o.id, kind: o.kind, affords: o.affords, x: o.group.position.x, z: o.group.position.z, floor: o.floor, loose: physics.loose(o) })); },
  /** Grabs by hand the liftable thing nearest (x, z) on the poltergeist's floor; true if dragging (tests). */
  grab(x: number, z: number) {
    const p = physics.liftable(x, z, floorY(state.floor), 1.5, 0, 1e9)[0] ?? tk.props[0];
    return p ? grab(p, -1) : false;
  },
  /** Selects Throw as its key would; then the guide line follows the pointer (tests). */
  aimThrow() { aimThrow(abilities.find(a => a.target === 'held')!); return aiming; },
  /** Whether telekinesis is selected, waiting for a press on something (tests). */
  armed() { return armed; },
  /** Selects telekinesis as its key would (tests). */
  arm() { arm(abilities.find(a => a.id === 'telekinesis')!); return armed;
  },
  /** Where floor point (x, z) on the poltergeist's floor shows on screen (px), for real pointer tests. */
  floorToScreen(x: number, z: number) {
    const at = new THREE.Vector3(x, floorY(state.floor), z).project(camera);
    return { x: (at.x + 1) / 2 * innerWidth, y: (1 - at.y) / 2 * innerHeight };
  },
  /** Where the liftable thing nearest (x, z) shows on screen (px), for real pointer tests. */
  screenOf(x: number, z: number) {
    const p = physics.liftable(x, z, floorY(state.floor), 1.5, 0, 1e9)[0] ?? tk.props[0];
    if (!p) return null;
    const at = new THREE.Vector3(p.body.position.x, p.body.position.y, p.body.position.z).project(camera);
    return { x: (at.x + 1) / 2 * innerWidth, y: (1 - at.y) / 2 * innerHeight };
  },
  /** Drags what is grabbed to (x, z) at time t (s, the flick clock); tests. */
  dragTo(x: number, z: number, t: number) { dragTo(new THREE.Vector3(x, 0, z), t); return tk.props.map(p => ({ x: p.grip?.x, z: p.grip?.z })); },
  /** Lets go of a drag at time t: 'flung', 'floating' or 'none' (tests). */
  release(t: number) { return release(t); },
  /** What telekinesis holds now (kinds), and where a throw would go. */
  held() { return { kinds: tk.props.map(p => p.piece.furn.kind), aim: tk.holding ? aimTarget() : null }; },
  energy(current: number, earned = state.energy.earned) { state.energy.current = current; state.energy.earned = earned; },
  time(h: number) { state.t = (h - night.start) * v('hourSeconds'); },
  /** Seconds into HR's reading of the recall notice, and whether it is playing. */
  letter() { return { at: letter.currentTime, playing: !letter.paused }; },
  /** Sounds played so far (footsteps by surface, background events, stings), and the bed's layer count. */
  sounds() { return sound ? { ...sound.played } : null; },
  /** How many recorded effects have been decoded (data/sfx.json). */
  samples() { return sound?.samplesReady ?? 0; },
  /** Screams n times in a register and returns the takes picked, in order (tests). */
  screams(n: number, voice: 'low' | 'high' = 'low') {
    if (!sound) return [];
    const picks: string[] = [];
    for (let i = 0; i < n; i++) {
      const before = { ...sound.played };
      sound.scream(0, 1, voice);
      picks.push(Object.keys(sound.played).find(k => k.startsWith('take:') && sound!.played[k] !== before[k]) ?? '');
    }
    return picks;
  },
  /** Final Destination prototype: the hazards, the sentence and how the death was judged. */
  hazards() { return hazardProps.map(h => ({ id: h.def.id, primed: h.primed, spent: h.spent, floor: h.def.floor, x: h.def.at[0], z: h.def.at[1], mark: h.mark.visible })); },
  fd() { return { on: fdMode, sentence: sentence?.id ?? null, result: fdResult, nerves: household.map(o => nerve(o)), residue: { ...residue } }; },
  /** The mixer: whether ambience is ducked under a voice, and the levels in use. */
  mix() { return { ducked: sound?.isDucked ?? false, voice: voiceVolume(), effects: settings.effects, ambience: settings.ambience, subtitles: settings.subtitles, size: settings.subtitleSize }; },
  /** GPU bookkeeping for soak tests: memory held, shader programs, lights lit, context losses, and anything at a NaN position. */
  /** Phone pass: what the last frame drew (draw calls, triangles) and what casts shadows. */
  /** Tests and previews: hold Mortimer in a clip ('' lets the game choose), turned to face the camera. */
  ghostClip(name = '') { ghostForced = name; ghostHeading = ghostFacing = state.orbit.yaw * Math.PI / 180; return ghostRig ? [...ghostRig.actions.keys()] : []; },
  ghostNow() { return ghostClip; },
  /** Voice keys the game has asked to play so far (recorded or not). */
  voices() { return voiceAsked.slice(); },
  renderInfo() {
    let casters = 0, meshes = 0;
    view.traverseVisible(o => { if ((o as THREE.Mesh).isMesh) { meshes++; if (o.castShadow) casters++; } });
    return { calls: renderer.info.render.calls, triangles: renderer.info.render.triangles, meshes, casters, shadows: renderer.shadowMap.enabled, ratio: renderer.getPixelRatio() };
  },
  gl() {
    let lights = 0; const nan: string[] = [];
    view.traverseVisible(o => {
      if ((o as THREE.Light).isLight) lights++;
      const p = o.getWorldPosition(new THREE.Vector3());
      if (!Number.isFinite(p.x + p.y + p.z) && nan.length < 5) nan.push(o.name || o.type);
    });
    return { ...renderer.info.memory, programs: renderer.info.programs?.length ?? 0, lights, lost: glLost, nan, camera: camera.position.toArray() };
  },
} });

const who = (o: Occupant): Record<string, unknown> => ({ name: o.data.name, script: o.v.script, outlook: o.v.outlook, flight: o.v.mind.flight, fear: o.v.mind.fear, state: fearState(o.v.mind.fear), mode: o.v.mode, limp: o.v.limp, fallen: o.v.fallen, balancing: o.v.balancing, ragdoll: o.v.ragdollInfo, clips: o.v.clips, y: o.v.pos.y, room: o.v.room, floor: o.v.floor, asleep: o.v.mind.asleep, doing: o.v.doing, pet: o.pet ? { x: o.pet.pos.x, z: o.pet.pos.z, floor: o.pet.floor } : null });
install({
  get scene() { return scene; },
  get state() { return { ...state, hour: hour(), priest: { mode: priest.mode, doing: priest.doing, blessed: priest.blessed, rite: priest.rite, fear: priest.mind.fear, ...posOf(priest) }, hunter: { mode: hunter.mode, doing: hunter.doing, trap: hunter.trap, ...posOf(hunter) }, victim: who(household[0]), victims: household.map(who), needed, dead: deadCount(), house: contract.house ?? 'house' }; },
  press(code) { hit.add(code); },
  hold(code, on) { if (on) down.add(code); else down.delete(code); },
  step(n = 1, redraw = true) { for (let i = 0; i < n; i++) step(); if (redraw) draw(); },
});

if (params.get('scene') === 'pause') scene = 'pause';
// The front end: a first visit (no contract named) opens on the title screen; ?menu=map opens the map.
const menuParam = params.get('menu');
if (menuParam === 'map' || menuParam === 'title' || menuParam === 'record') scene = menuParam;
else if (params.get('title') === '1' || (!manual && !params.has('contract') && !params.has('victim'))) scene = 'title';
if (!settings.help) hud.style.display = 'none';
// Contract 1 opens on Death Inc.'s recall notice to Mortimer: with the tutorial, and always until the
// contract has a star (skipping the tutorial must not lose the letter); tests ask with ?intro=1.
if (scene === 'play' && contract.tutorial && (params.get('intro') === '1' || (!manual && (settings.tutorial || !(stars()[contract.id] > 0))))) {
  scene = 'intro';
  // Read it at once where the browser allows, else on the first tap or key press.
  readLetter();
  for (const ev of ['pointerdown', 'keydown']) addEventListener(ev, () => readLetter(), { once: true });
} else if (scene === 'play' && contract.letter && (params.get('intro') === '1' || (!manual && !(stars()[contract.id] > 0)))) {
  scene = 'intro';
  readLetter();
  for (const ev of ['pointerdown', 'keydown']) addEventListener(ev, () => readLetter(), { once: true });
}
if (run && scene === 'play') { note(`Endless ${contract.title}. ${contract.brief ?? ''} Run score so far: ${run.score}.${contract.twist?.label ? ` ${contract.twist.label}.` : ''}`); toastUntil = 8; }
else if (contract.brief && scene === 'play') { note(`Contract ${contract.number}: ${contract.title}. ${contract.brief}`); toastUntil = 8; }
addEventListener('resize', fit); fit();
// Compile every floor's shaders now, behind the loading, not the first time a floor is shown.
for (const lvl of levels) lvl.group.visible = true;
// The death scene's soul, Reaper and their textures too: built mid-game, the moment someone died,
// they lost the GPU on Jonny's phone (2026-12-16, "The spirits are restoring the picture").
warmDeath();
renderer.compile(view, camera);
deathWarm.visible = false; // kept (not disposed) so the shaders and textures stay on the GPU
// Phones: small furniture and props cast no shadow (people still do), and the moonlight's shadow
// map is redrawn every other frame: fewer draw calls for the same look.
if (touch) {
  const box = new THREE.Sphere();
  for (const lvl of levels) lvl.group.traverse(o => {
    const m = o as THREE.Mesh;
    if (!m.isMesh || !m.castShadow) return;
    m.geometry.computeBoundingSphere();
    box.copy(m.geometry.boundingSphere!).applyMatrix4(m.matrixWorld);
    if (box.radius < v('shadowMinRadiusTouch')) m.castShadow = false;
  });
  renderer.shadowMap.autoUpdate = false;
}
// Settle everyone into what they are doing (sat at the table, say) before the night is shown,
// so nobody is seen stepping out of the furniture their routine spot is on.
for (let k = 0; k < 3 / STEP; k++) for (const o of household) o.v.update(STEP, hour());
if (!manual) { timer.update(clock.now() * 1000); renderer.setAnimationLoop(tick); setInterval(fallback, 50); }
