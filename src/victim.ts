// A victim: their fear (game/fear.ts), their routine and paths (game/routine.ts), how they
// react to scares, and their placeholder body. Milestone 2 has one; the class allows more.

import * as THREE from 'three';
import { fearState, type ScareType } from './game/fear';
import { currentStep, type Door, type RoutineStep } from './game/routine';
import { Walker } from './walker';
import { personModel } from './models';
import models from '../data/models.json';
import { stairProgress } from './game/stairs';
import { activityRule, facingToward, nearest, seatSpot, type ActivityRule, type Furn } from './game/seat';
import type { HouseData } from './world';

/** A victim file from data/victims/. */
export interface VictimData {
  id: string; name: string; age: number; bio: string; resolve: number;
  type_modifiers: Partial<Record<ScareType, number>>;
  shirtColor: string; hairColor: string;
  start: { room: string; spot: number[] };
  routine: RoutineStep[];
  phobias: string[]; traits: string[];
  clues?: (import('./world').FurnitureData & { floor: number })[];
}

/** What the victim is doing: following the routine, checking a noise, running off, frozen, or dead. */
export type Mode = 'routine' | 'investigate' | 'flee' | 'frozen' | 'escape' | 'gone' | 'dead';

export interface VictimTuning { walk: number; run: number; investigate: number; fallAsleep: number; flightAfterBlocked: number; avoidRoom: number }

export class Victim extends Walker {
  mode: Mode = 'routine';
  /** Where they were running to when Terrified, so a stumble on the way doesn't end the flight. */
  private fledTo: { room: string; spot: [number, number] } | null = null;
  /** The room that terrified them: they won't go back in for a while (seconds left). */
  private avoid: { room: string; left: number } | null = null;
  /** Where they were heading when knocked off balance, to carry on afterwards. */
  private wasHeading: typeof this.path = [];
  /** What the HUD says they are doing. */
  doing = '';
  private planned: RoutineStep | null = null;
  private wait = 0;
  private still = 0; // seconds at the routine spot, for falling asleep

  /** Set while the victim runs for the front door: 'door' on the way to it, 'out' once through. */
  private leg: 'door' | 'out' | null = null;

  /** How they settle at the routine spot: the activity's rule, the seat taken, the way they face. */
  private settle: { rule?: ActivityRule; seat?: { kind: string; facing: number; lying: boolean }; face?: number; done: boolean } = { done: false };

  constructor(readonly data: VictimData, house: HouseData, doors: Door[], private tun: () => VictimTuning,
    private doorLocked: () => boolean) {
    super(house, doors, data.start.room, data.start.spot, { shirt: data.shirtColor, hair: data.hairColor });
    const m = personModel(data.id);
    if (m) this.useModel(m);
  }

  get asleep(): boolean { return this.mind.asleep; }

  /** One step of behaviour at game hour `hour`. */
  update(dt: number, hour: number): void {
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

    const step = currentStep(this.data.routine, hour);
    if (this.mode === 'routine' && this.avoid && step.room === this.avoid.room) {
      // Still too shaken to go back in there: they keep their distance, jumpy.
      if (this.planned) { this.planned = null; this.path = []; this.settle = { done: true }; }
      this.doing = `Won't go back in the ${this.avoid.room}`;
      this.move(dt);
      return;
    }
    if (this.mode === 'routine' && step !== this.planned) {
      this.planned = step;
      this.goTo(step.room, step.spot);
      this.doing = step.activity;
      this.mind.asleep = false;
      this.still = 0;
      this.settle = { done: false };
    }
    const arrived = this.move(dt);
    if (!arrived) return;
    if (this.mode === 'routine' && !this.settle.done && this.settleIn()) return;
    if (this.mode === 'investigate' || this.mode === 'flee') {
      this.wait -= dt;
      if (this.wait <= 0) this.backToRoutine();
    } else if (this.planned?.activity === 'Asleep' && !this.mind.asleep) {
      this.still += dt;
      if (this.still >= this.tun().fallAsleep) this.mind.asleep = true;
    }
  }

  /**
   * Reacts to a scare they noticed at `at`: Calm to Scared go to look, Terrified run to another
   * room, Petrified freeze (handled in update). [GUESS] the brief lists these reactions by state
   * but not their exact rules.
   */
  react(at: { x: number; z: number }): void {
    if (this.mode === 'dead' || this.mode === 'gone' || this.mode === 'escape') return;
    this.mind.asleep = false;
    this.still = 0;
    this.settle = { done: false };
    const state = fearState(this.mind.fear);
    if (state === 'Dead') { this.die(); return; }
    this.reactWith('Startled');
    if (state === 'Terrified') {
      const away = this.doors.find(d => d.a === this.room || d.b === this.room);
      const room = away ? (away.a === this.room ? away.b : away.a) : this.room;
      const r = this.house.floors[this.floorOf(room)].rooms.find(x => x.name === room)!.rect;
      this.mode = 'flee';
      this.avoid = { room: this.room, left: this.tun().avoidRoom };
      this.fledTo = { room, spot: [r[0] + r[2] / 2, r[1] + r[3] / 2] };
      this.goTo(room, this.fledTo.spot);
      this.wait = this.tun().investigate;
      this.doing = 'Running away!';
    } else if (state !== 'Petrified') {
      this.mode = 'investigate';
      this.path = [{ x: at.x, z: at.z, floor: this.floor }];
      this.wait = this.tun().investigate;
      this.doing = state === 'Calm' ? 'What was that?' : 'Checking the noise…';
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
  stagger(kind: 'trip' | 'bump' | 'hit', dir: THREE.Vector3, strength?: number): void {
    if (!this.physics || this.mode === 'dead' || this.mode === 'gone' || this.limp || this.mind.asleep) return;
    if (kind !== 'trip' && ((!this.model && strength === undefined) || (this.settle.seat && !this.walking))) return; // seated, or a code-drawn body lightly knocked: shrug it off
    const k = this.physics.d.stagger[kind];
    this.wasHeading = [...this.path];
    this.fall(dir.clone().setY(0).normalize().multiplyScalar(k.push).setY(k.lift), this.model ? strength ?? k.strength : 0, ('sweep' in k ? k.sweep : 0));
    this.doing = kind === 'trip' ? 'Tripped!' : kind === 'bump' ? 'Whoa!' : 'Ow!';
  }

  /** Ran into something low (the old name, kept for checks): a trip. */
  trip(dir: THREE.Vector3): void { this.stagger('trip', dir); }

  /** Back on their feet: someone running for the door carries on; anyone else gathers themselves. */
  private pickUp(): void {
    this.standUp();
    this.settle = { done: false };
    if (this.mode === 'escape') { this.escape(); return; }
    if (this.carryOn()) return;
    this.backToRoutine();
    this.reactWith('Nervous');
    this.doing = 'Picking themselves up';
  }

  /** Stayed upright after a stagger: on with what they were doing. */
  private keptFeet(): void {
    this.standUp();
    this.settle = { done: false };
    if (this.mode === 'escape') { this.escape(); return; }
    if (this.carryOn()) return;
    this.backToRoutine();
    this.doing = 'Phew!';
  }

  /** Back up mid-flight or mid-search: they carry on with it rather than forget it. */
  private carryOn(): boolean {
    if (this.mode === 'flee' && this.fledTo) {
      this.goTo(this.fledTo.room, this.fledTo.spot);
      this.wait = this.tun().investigate;
      this.doing = 'Running away!';
      return true;
    }
    if (this.mode === 'investigate') {
      this.path = this.wasHeading.slice(-1);
      this.wait = this.tun().investigate;
      return true;
    }
    return false;
  }

  private die(): void {
    // Dead on the stairs: they tumble down them.
    const s = this.house.stairs;
    if (this.physics && stairProgress(s, this.pos.x, this.pos.z) !== null) {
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
    this.planned = null;
    this.settle = { done: false };
  }

  /**
   * At the routine spot, finds what the activity needs: a seat or bed to walk onto (true while
   * still walking there) or something to face. Only a body with a model sits; the code-drawn
   * one keeps standing, as before.
   */
  private settleIn(): boolean {
    const rule = activityRule(models.activities as ActivityRule[], this.planned?.activity ?? '');
    this.settle = { rule, done: true };
    if (!rule || !this.model) return false;
    // Where things are now: a seat pushed aside is used where it stands, a toppled one not at all.
    const furniture = ((this.house.floors[this.floor]?.furniture ?? []) as Furn[])
      .map(f => this.physics ? this.physics.where(f) : f).filter((f): f is Furn => !!f);
    if (rule.seat) {
      const f = nearest(furniture, rule.seat, this.pos.x, this.pos.z, models.seat_reach);
      if (!f) return false;
      const lying = ['Sleep', 'BedRead'].includes(rule.clip);
      const spot = seatSpot(f, this.pos.x, this.pos.z, lying);
      this.settle.seat = { kind: f.kind, facing: spot.facing, lying };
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
    if (this.mode === 'investigate' || this.mode === 'flee') return state === 'Calm' ? 'Suspicious' : 'Nervous';
    if (this.mode === 'routine' && this.avoid && !this.planned) return 'Nervous'; // keeping away from that room
    const { rule, seat, done } = this.settle;
    if (this.mode === 'routine' && done && rule) {
      const clip = rule.seat && !seat ? rule.stand_in ?? 'Idle' : rule.clip;
      return scared && !seat ? 'Nervous' : clip;
    }
    return scared ? 'Nervous' : 'Idle';
  }

  /** Arms in the air when running off in a fright. */
  protected override flailing(): boolean { return this.mode === 'flee' || this.mode === 'escape'; }

  private move(dt: number): boolean {
    return this.walk(dt, this.mode === 'flee' || this.mode === 'escape' ? this.tun().run : this.tun().walk);
  }

  /** Places the body: standing, sitting or lying on a seat (a model), lying in bed asleep or flat on the floor when dead. */
  draw(t: number): void {
    this.body.position.copy(this.pos);
    if (this.limp && !this.model) { this.drawLimp(); return; }
    this.body.rotation.z = 0;
    if (this.model) {
      this.body.rotation.x = 0;
      const { seat, face, done } = this.settle;
      if (done && !this.walking && this.mode === 'routine') {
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
