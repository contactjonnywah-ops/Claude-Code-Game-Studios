// A victim: their fear (game/fear.ts), their routine and paths (game/routine.ts), how they
// react to scares, and their placeholder body. Milestone 2 has one; the class allows more.

import * as THREE from 'three';
import { fearState, type ScareType } from './game/fear';
import { currentStep, type Door, type RoutineStep } from './game/routine';
import { Walker } from './walker';
import { personModel } from './models';
import models from '../data/models.json';
import { flightsOf, onStairs } from './game/stairs';
import { activityRule, facingToward, nearest, seatSpot, standSpots, closestPoint, type ActivityRule, type Furn } from './game/seat';
import { roomAt, type HouseData } from './world';
import behaviours from '../data/behaviours.json';
import { expand, mindset, pickScript, seeded, type BehaviourData, type Mindset, type Situation, type Step } from './game/behaviour';

const BEH = behaviours as unknown as BehaviourData;
/** A script step as played: calls and picks already expanded. */
type Play = Exclude<Step, { call: string } | { pick: string[] }>;

/** A victim file from data/victims/. */
export interface VictimData {
  id: string; name: string; age: number; bio: string; resolve: number;
  /** What the HUD calls them, when it isn't the first word of their name ("Madame Edna Crump" is Edna). */
  first?: string;
  type_modifiers: Partial<Record<ScareType, number>>;
  shirtColor: string; hairColor: string;
  start: { room: string; spot: number[] };
  routine: RoutineStep[];
  phobias: string[]; traits: string[];
  clues?: (import('./world').FurnitureData & { floor: number })[];
}

/**
 * What the victim is doing: following the routine, acting out a behaviour script
 * (data/behaviours.json: checking a noise, running off, cowering...), frozen, fleeing the house,
 * gone, or dead.
 */
export type Mode = 'routine' | 'act' | 'frozen' | 'escape' | 'gone' | 'dead';

export interface VictimTuning { walk: number; run: number; fallAsleep: number; flightAfterBlocked: number; avoidRoom: number }

export class Victim extends Walker {
  mode: Mode = 'routine';
  /** The room that terrified them: they won't go back in for a while (seconds left). */
  private avoid: { room: string; left: number } | null = null;
  /** While keeping out of a room: seconds until they pace somewhere else (playtest: they used to stand frozen). */
  private fret = 0;
  /** The behaviour script being played: its steps, the one playing, and what it was about. */
  private act: { name: string; steps: Play[]; i: number; started: boolean; left: number; pace: 'walk' | 'run' | 'creep';
    at: { x: number; z: number; floor: number }; room: string; said: string;
    /** Where the current walk is going, fixed when it starts so a fall on the way doesn't change it. */
    goal?: { i: number; room: string; spot: [number, number] } } | null = null;
  /** Seconds settled since the last chance of an idle script. */
  private idleFor = 0;
  /** The house's Suspicion (main.ts keeps it current): high, it makes a calm victim suspicious. */
  houseSuspicion = 0;
  /** Random numbers for choosing scripts: seeded, so a night plays the same way twice. */
  rand: () => number;
  /** What the HUD says they are doing. */
  doing = '';
  private planned: RoutineStep | null = null;
  private still = 0; // seconds at the routine spot, for falling asleep

  /** Set while the victim runs for the front door: 'door' on the way to it, 'out' once through. */
  private leg: 'door' | 'out' | null = null;

  /** How they settle at the routine spot: the activity's rule, the seat taken, the way they face. */
  private settle: { rule?: ActivityRule; seat?: { kind: string; facing: number; lying: boolean; on: Furn }; face?: number; done: boolean } = { done: false };

  /**
   * Changes how they settle. Leaving a seat (a scare, the next routine step), they stand up beside
   * it rather than inside it: the first free stand spot (seat.ts standSpots), else where they are.
   */
  private static readonly GLIDE = 0.4;
  /** Getting up out of a seat: how far the body still lags behind pos, easing to nothing. */
  private glide: { dx: number; dz: number; left: number; of: number } | null = null;
  private resettle(next: Victim['settle']): void {
    const seat = this.settle.seat;
    this.settle = next;
    if (!seat || next.seat || this.limp) return;
    // Only if they are on it (not on their way to it): inside, or touching, its footprint.
    const [cx, cz] = closestPoint(seat.on, this.pos.x, this.pos.z);
    if (Math.hypot(cx - this.pos.x, cz - this.pos.z) > 0.1) return;
    const room = (this.physics?.d.person_radius ?? 0.22) + 0.08;
    for (const [x, z] of standSpots(seat.on, room)) {
      if (this.nav && !this.nav.free(this.floor, { x, z })) continue;
      if (this.physics?.blocked(x, z, this.pos.y)) continue;
      // They are there now (paths start from it), but the body glides across rather than jumping.
      this.glide = { dx: this.pos.x - x, dz: this.pos.z - z, left: Victim.GLIDE, of: Victim.GLIDE };
      this.pos.x = x; this.pos.z = z;
      return;
    }
  }

  constructor(readonly data: VictimData, house: HouseData, doors: Door[], private tun: () => VictimTuning,
    private doorLocked: () => boolean) {
    super(house, doors, data.start.room, data.start.spot, { shirt: data.shirtColor, hair: data.hairColor });
    const m = personModel(data.id);
    if (m) this.useModel(m);
    this.rand = seeded([...data.id].reduce((h, c) => (h * 31 + c.charCodeAt(0)) >>> 0, 7));
  }

  /** How they see things now: normal, worried, terrified or suspicious (src/game/behaviour.ts). */
  get outlook(): Mindset {
    return mindset(BEH, this.mind.fear, { sceptic: this.data.traits.includes('sceptic') && !this.mind.convinced, suspicion: this.houseSuspicion });
  }

  /** The behaviour script playing, if any (for checks and the HUD). */
  get script(): string | null { return this.act?.name ?? null; }

  get asleep(): boolean { return this.mind.asleep; }

  /** One step of behaviour at game hour `hour`. */
  update(dt: number, hour: number): void {
    if (this.glide && (this.glide.left -= dt) <= 0) this.glide = null;
    if (this.avoid && (this.avoid.left -= dt) <= 0) this.avoid = null;
    if (this.ragdoll) {
      // Fighting for balance, or lying where they fell; alive, they get up once still.
      const r = this.ragdollStep(dt);
      if (this.mode !== 'dead' && r === 'down') this.pickUp();
      if (this.mode !== 'dead' && r === 'recovered') this.keptFeet();
      return;
    }
    if (this.mode === 'dead') { this.hold(dt); return; }
    if (this.mode === 'gone') return;
    if (this.mode === 'escape') { this.runForTheDoor(dt); return; }
    if (this.mind.flight >= 100) { this.escape(); return; }
    const state = fearState(this.mind.fear);
    if (state === 'Petrified') { this.mode = 'frozen'; this.path = []; this.doing = 'Frozen with terror'; this.hold(dt); return; }
    if (this.mode === 'frozen') this.backToRoutine();
    if (this.mode === 'act') { this.playScript(dt); return; }

    const step = currentStep(this.data.routine, hour);
    if (this.mode === 'routine' && this.avoid && step.room === this.avoid.room) {
      // Still too shaken to go back in there: they keep their distance, jumpy.
      if (this.planned) { this.planned = null; this.path = []; this.resettle({ done: true }); }
      this.doing = `Won't go back in the ${this.avoid.room}`;
      // Jumpy, not frozen: a few steps one way, a pause, a few steps another, out of that room.
      if (this.move(dt) && (this.fret -= dt) <= 0) {
        this.fret = 1.5 + this.rand() * 2.5;
        this.pace();
      }
      return;
    }
    if (this.mode === 'routine' && step !== this.planned) {
      this.planned = step;
      this.goTo(step.room, step.spot);
      this.doing = step.activity;
      this.mind.asleep = false;
      this.still = 0;
      this.resettle({ done: false });
    }
    const arrived = this.move(dt);
    if (!arrived) return;
    if (this.mode === 'routine' && !this.settle.done && this.settleIn()) return;
    if (this.planned?.activity === 'Asleep') {
      if (!this.mind.asleep && (this.still += dt) >= this.tun().fallAsleep) this.mind.asleep = true;
    } else if ((this.idleFor += dt) >= BEH.idle_every) {
      // Now and then a quiet moment: a fidget, a snack, a nervous glance, by their mood.
      this.idleFor = 0;
      if (this.rand() < BEH.idle_chance) this.play('idle');
    }
  }

  /** A few nervous steps: about the room they are in, or out of it if it is the one they avoid. */
  private pace(): void {
    const rooms = this.house.floors[this.floor]?.rooms ?? [];
    let room = this.room;
    if (room === this.avoid?.room) {
      const door = this.doors.find(d => (d.a === room || d.b === room) && (d.a === room ? d.b : d.a) !== this.avoid?.room);
      if (door) room = door.a === room ? door.b : door.a;
    }
    const r = rooms.find(x => x.name === room)?.rect;
    if (!r) return;
    const m = 0.5, from = room === this.room ? this.pos : { x: r[0] + r[2] / 2, z: r[1] + r[3] / 2 };
    const ang = this.rand() * Math.PI * 2, d = 0.8 + this.rand() * 1.2;
    let x = Math.min(r[0] + r[2] - m, Math.max(r[0] + m, from.x + Math.cos(ang) * d));
    let z = Math.min(r[1] + r[3] - m, Math.max(r[1] + m, from.z + Math.sin(ang) * d));
    if (this.physics) ({ x, z } = this.physics.clear(x, z, this.pos.y, this.physics.d.pose_room));
    this.goTo(room, [x, z]);
  }

  /**
   * Reacts to a scare they noticed at `at` with a behaviour script for their mindset
   * (data/behaviours.json): the calm go to look, the worried creep or back off, the terrified run
   * to another room and hide, the suspicious hunt for the prankster. Petrified freeze (update).
   */
  react(at: { x: number; z: number }): void {
    if (this.mode === 'dead' || this.mode === 'gone' || this.mode === 'escape') return;
    this.mind.asleep = false;
    this.still = 0;
    this.idleFor = 0;
    this.resettle({ done: false });
    const state = fearState(this.mind.fear);
    if (state === 'Dead') { this.die(); return; }
    this.reactWith('Startled');
    if (state === 'Petrified') return;
    this.play('scare', { x: at.x, z: at.z, floor: this.floor });
  }

  /** Starts a script for their mindset and the situation; false when none fits. */
  play(on: Situation, at?: { x: number; z: number; floor: number }): boolean {
    const name = pickScript(BEH, this.outlook, on, this.rand());
    if (!name) return false;
    this.act = { name, steps: expand(BEH, name, this.rand), i: 0, started: false, left: 0, pace: 'walk',
      at: at ?? { x: this.pos.x, z: this.pos.z, floor: this.floor }, room: this.room, said: this.doing };
    this.mode = 'act';
    this.path = [];
    this.resettle({ done: false });
    return true;
  }

  /** Plays the script on: instant steps at once, then a timed pose or a walk until it is done. */
  private playScript(dt: number): void {
    const a = this.act;
    if (!a) { this.backToRoutine(); return; }
    while (a.i < a.steps.length) {
      const s = a.steps[a.i];
      if (!a.started) { a.started = true; this.beginStep(s, a); }
      if ('clip' in s || 'wait' in s) {
        this.move(dt);
        if ((a.left -= dt) > 0) return;
      } else if ('go' in s) {
        if (!this.move(dt)) return;
      }
      a.i++;
      a.started = false;
    }
    this.act = null;
    this.backToRoutine();
  }

  /** Sets a step going: says the line, starts the clock, faces the way, or plans the walk. */
  private beginStep(s: Play, a: NonNullable<Victim['act']>): void {
    if ('say' in s) { this.doing = a.said = s.say; return; }
    if ('clip' in s) { a.left = s.seconds; this.path = []; return; }
    if ('wait' in s) { a.left = s.wait; this.path = []; return; }
    if ('calm' in s) { this.mind.fear = Math.max(0, this.mind.fear - s.calm); return; }
    if ('avoid' in s) { this.avoid = { room: a.room, left: this.tun().avoidRoom }; return; }
    if ('face' in s) {
      const turn = Math.atan2(a.at.x - this.pos.x, a.at.z - this.pos.z) + (s.face === 'away' ? Math.PI : 0);
      this.resettle({ done: true, face: turn });
      return;
    }
    a.pace = s.pace ?? 'walk';
    this.resettle({ done: false });
    this.path = [];
    if (a.goal?.i === a.i) { this.goTo(a.goal.room, a.goal.spot); return; } // back on their feet: same place
    const rooms = this.house.floors[this.floor]?.rooms ?? [];
    const aim = (room: string, x: number, z: number): void => { a.goal = { i: a.i, room, spot: [x, z] }; this.goTo(room, [x, z]); };
    if (s.go === 'scare') {
      if (a.at.floor === this.floor) this.walkTo(a.at.x, a.at.z);
      else this.goTo(a.room, [a.at.x, a.at.z]);
    } else if (s.go === 'away') {
      const door = this.doors.find(d => d.a === this.room || d.b === this.room);
      const room = door ? (door.a === this.room ? door.b : door.a) : this.room;
      const r = this.house.floors[this.floorOf(room)].rooms.find(x => x.name === room)!.rect;
      let x = r[0] + r[2] / 2, z = r[1] + r[3] / 2;
      if (this.physics) ({ x, z } = this.physics.clear(x, z, this.floorOf(room) * this.house.floorHeight, this.physics.d.pose_room)); // not into the coffee table
      aim(room, x, z);
    } else if (s.go === 'around') {
      const r = rooms.find(x => x.name === this.room)?.rect;
      if (!r) return;
      const ang = this.rand() * Math.PI * 2, d = 0.8 + this.rand() * 0.8, m = 0.4;
      let x = Math.min(r[0] + r[2] - m, Math.max(r[0] + m, this.pos.x + Math.cos(ang) * d));
      let z = Math.min(r[1] + r[3] - m, Math.max(r[1] + m, this.pos.z + Math.sin(ang) * d));
      if (this.physics) ({ x, z } = this.physics.clear(x, z, this.pos.y, this.physics.d.pose_room));
      aim(this.room, x, z);
    } else if (s.go === 'exit') {
      aim(this.house.exit.room, this.house.exit.door[0], this.house.exit.door[1]);
    } else {
      const kind = s.go.slice('furniture:'.length);
      const all = ((this.house.floors[this.floor]?.furniture ?? []) as Furn[])
        .map(f => this.physics ? this.physics.where(f) : f).filter((f): f is Furn => !!f && f.kind === kind);
      const f = nearest(all, [kind], this.pos.x, this.pos.z, Infinity);
      if (!f) return;
      // Beside it, on the side they come from.
      const [fx, fz, w, d] = f.at;
      const dir = new THREE.Vector3(this.pos.x - fx, 0, this.pos.z - fz);
      if (dir.lengthSq() < 1e-6) dir.set(1, 0, 0);
      dir.normalize().multiplyScalar(Math.max(w, d) / 2 + 0.35);
      let x = fx + dir.x, z = fz + dir.z;
      if (this.physics) ({ x, z } = this.physics.clear(x, z, this.pos.y, this.physics.d.pose_room));
      aim(roomAt(rooms, x, z)?.name ?? this.room, x, z);
    }
  }

  /** Flight hit 100: run for the front door. Slamming it shut in time keeps them in. */
  private escape(): void {
    this.mode = 'escape';
    this.mind.asleep = false;
    this.leg = 'door';
    this.goTo(this.house.exit.room, this.house.exit.door);
    this.doing = 'Running for the door!';
  }

  private runForTheDoor(dt: number): void {
    if (!this.move(dt)) return;
    if (this.leg === 'door') {
      if (this.doorLocked()) {
        this.mind.flight = this.tun().flightAfterBlocked;
        this.leg = null;
        this.backToRoutine();
        this.doing = "The door won't open!";
        return;
      }
      this.leg = 'out';
      const [x, z] = this.house.exit.outside;
      this.path = [{ x, z, floor: 0 }];
    } else {
      this.mode = 'gone';
      this.doing = 'Fled the house';
      this.body.visible = false;
    }
  }

  /**
   * Knocked off balance: tripped over something low, ran into something big, or hit by a thrown
   * object. They fight to keep their feet (data/physics.json stagger) and may go down.
   */
  stagger(kind: 'trip' | 'bump' | 'hit', dir: THREE.Vector3, strength?: number, momentum?: number): void {
    if (!this.physics || this.mode === 'dead' || this.mode === 'gone' || this.limp) return;
    if (this.mind.asleep && kind !== 'hit') return;
    // Seated, or a code-drawn body lightly knocked: shrug it off. Something thrown knocks anyone.
    if (kind === 'bump' && ((!this.model && strength === undefined) || (this.settle.seat && !this.walking))) return;
    const k = this.physics.d.stagger[kind];
    // A hit shoves harder the heavier and faster the thing was (stagger.hit push_ref).
    const push = kind === 'hit' && momentum ? k.push * Math.max(0.5, Math.min(2, momentum / this.physics.d.stagger.hit.push_ref)) : k.push;
    this.fall(dir.clone().setY(0).normalize().multiplyScalar(push).setY(k.lift), this.model ? strength ?? k.strength : 0, ('sweep' in k ? k.sweep : 0));
    this.doing = kind === 'trip' ? 'Tripped!' : kind === 'bump' ? 'Whoa!' : 'Ow!';
  }

  /** Ran into something low (the old name, kept for checks): a trip. */
  trip(dir: THREE.Vector3): void { this.stagger('trip', dir); }

  /** Back on their feet: someone running for the door carries on; anyone else gathers themselves. */
  private pickUp(): void {
    this.standUp();
    this.resettle({ done: false });
    if (this.mode === 'escape') { this.escape(); return; }
    if (this.carryOn()) return;
    this.backToRoutine();
    this.reactWith('Nervous');
    this.doing = 'Picking themselves up';
    this.play('recover');
  }

  /** Stayed upright after a stagger: on with what they were doing. */
  private keptFeet(): void {
    this.standUp();
    this.resettle({ done: false });
    if (this.mode === 'escape') { this.escape(); return; }
    if (this.carryOn()) return;
    this.backToRoutine();
    this.doing = 'Phew!';
    this.play('recover');
  }

  /** Back up mid-script (running away, checking a noise): they carry on with it rather than forget it. */
  private carryOn(): boolean {
    if (this.mode !== 'act' || !this.act) return false;
    this.act.started = false; // the step starts again from here: a walk is re-planned
    this.doing = this.act.said;
    return true;
  }

  /**
   * Killed by a hazard (Final Destination prototype): thrown along push (and down the stairs if
   * they are on them), then dead. Their hair stays its colour: it was the clock, not the fright.
   */
  accident(doing: string, push: THREE.Vector3 | null): void {
    if (this.mode === 'dead' || this.mode === 'gone') return;
    const s = onStairs(flightsOf(this.house.stairs), this.pos.x, this.pos.z, this.floor)?.flight;
    if (this.physics && s) {
      const down = new THREE.Vector3(s.from[0] - s.to[0], 0, s.from[1] - s.to[1]).normalize();
      this.fall(down.multiplyScalar(this.physics.d.ragdoll.stairs_push).setY(1.5));
    } else if (this.physics && push) this.fall(push);
    this.mode = 'dead';
    this.path = [];
    this.mind.asleep = false;
    this.doing = doing;
  }

  /** A near miss: they will not go back in there for a while. */
  shaken(room: string): void { this.avoid = { room, left: this.tun().avoidRoom }; }

  private die(): void {
    // Dead on the stairs: they tumble down them.
    const s = onStairs(flightsOf(this.house.stairs), this.pos.x, this.pos.z, this.floor)?.flight;
    if (this.physics && s) {
      const down = new THREE.Vector3(s.from[0] - s.to[0], 0, s.from[1] - s.to[1]).normalize();
      this.fall(down.multiplyScalar(this.physics.d.ragdoll.stairs_push));
    }
    this.mode = 'dead';
    this.path = [];
    this.mind.asleep = false;
    this.doing = 'Scared to death';
    this.hairMat.color.set('#f4f4f4'); // the brief's comic touch: hair turns white
    // A model has no separate hair: it drains to a ghostly pale instead.
    this.model?.root.traverse(o => { const mat = (o as THREE.Mesh).material as THREE.MeshStandardMaterial | undefined; if (mat?.color) { mat.color.set('#d8dde8'); } });
  }

  private backToRoutine(): void {
    this.mode = 'routine';
    this.act = null;
    this.idleFor = 0;
    this.planned = null;
    this.resettle({ done: false });
  }

  /**
   * At the routine spot, finds what the activity needs: a seat or bed to walk onto (true while
   * still walking there) or something to face. Only a body with a model sits; the code-drawn
   * one keeps standing, as before.
   */
  private settleIn(): boolean {
    const rule = activityRule(models.activities as ActivityRule[], this.planned?.activity ?? '');
    this.resettle({ rule, done: true });
    if (!rule || !this.model) return false;
    // Where things are now: a seat pushed aside is used where it stands, a toppled one not at all.
    const furniture = ((this.house.floors[this.floor]?.furniture ?? []) as Furn[])
      .map(f => this.physics ? this.physics.where(f) : f).filter((f): f is Furn => !!f);
    if (rule.seat) {
      const f = nearest(furniture, rule.seat, this.pos.x, this.pos.z, models.seat_reach);
      if (!f) return false;
      const lying = ['Sleep', 'BedRead'].includes(rule.clip);
      const spot = seatSpot(f, this.pos.x, this.pos.z, lying);
      this.settle.seat = { kind: f.kind, facing: spot.facing, lying, on: f };
      this.path = [{ x: spot.x, z: spot.z, floor: this.floor }];
      return true;
    }
    const f = rule.face && nearest(furniture, rule.face, this.pos.x, this.pos.z, models.seat_reach);
    if (f) this.settle.face = facingToward(f, this.pos.x, this.pos.z);
    return false;
  }

  /** The clip for standing still, by what they are doing and how scared they are. */
  protected override pose(): string {
    const state = fearState(this.mind.fear);
    const scared = state !== 'Calm' && state !== 'Uneasy';
    if (this.mode === 'dead') return 'Death';
    if (this.mode === 'frozen') return 'Cower';
    if (this.mind.asleep) return 'Sleep';
    if (this.mode === 'act') {
      const s = this.act?.steps[this.act.i];
      if (s && 'clip' in s) return s.clip;
      return state === 'Calm' ? 'Suspicious' : 'Nervous';
    }
    if (this.mode === 'routine' && this.avoid && !this.planned) return 'Nervous'; // keeping away from that room
    const { rule, seat, done } = this.settle;
    if (this.mode === 'routine' && done && rule) {
      const clip = rule.seat && !seat ? rule.stand_in ?? 'Idle' : rule.clip;
      return scared && !seat ? 'Nervous' : clip;
    }
    return scared ? 'Nervous' : 'Idle';
  }

  /** Arms in the air when running off in a fright. */
  protected override flailing(): boolean { return this.mode === 'escape' || (this.mode === 'act' && this.act?.pace === 'run'); }

  private move(dt: number): boolean {
    const t = this.tun(), pace = this.mode === 'act' ? this.act?.pace : undefined;
    return this.walk(dt, this.mode === 'escape' || pace === 'run' ? t.run : pace === 'creep' ? t.walk * BEH.creep_pace : t.walk);
  }

  /** Places the body: standing, sitting or lying on a seat (a model), lying in bed asleep or flat on the floor when dead. */
  draw(t: number): void {
    this.body.position.copy(this.pos);
    if (this.glide) {
      const k = this.glide.left / this.glide.of, e = k * k * (3 - 2 * k); // smoothstep, 1 → 0
      this.body.position.x += this.glide.dx * e; this.body.position.z += this.glide.dz * e;
    }
    if (this.limp && !this.model) { this.drawLimp(); return; }
    this.body.rotation.z = 0;
    if (this.model) {
      this.body.rotation.x = 0;
      const { seat, face, done } = this.settle;
      if (done && !this.walking && (this.mode === 'routine' || this.mode === 'act')) {
        if (seat) {
          this.body.rotation.y = seat.facing;
          const seats = models.seats as Record<string, number>;
          this.body.position.y += (seats[seat.kind] ?? models.sit_height) - (seat.lying ? models.lie_height : models.sit_height);
        } else if (face !== undefined) this.body.rotation.y = face;
      }
      if (this.mode === 'frozen') this.body.position.x += Math.sin(t * 60) * 0.008; // trembling
      this.drawLimp();
      return;
    }
    const lying = this.mind.asleep || this.mode === 'dead';
    this.body.rotation.x = lying ? -Math.PI / 2 : 0;
    if (this.mind.asleep) this.body.position.y += 0.6;
    if (this.mode === 'dead') this.body.position.y += 0.2;
    if (this.mode === 'frozen') this.body.position.x += Math.sin(t * 60) * 0.015; // trembling
    if (this.mode === 'frozen' || this.mode === 'escape') this.panic(t);
  }
}
