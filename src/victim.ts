// A victim: their fear (game/fear.ts), their routine and paths (game/routine.ts), how they
// react to scares, and their placeholder body. Milestone 2 has one; the class allows more.

import * as THREE from 'three';
import { fearState, type ScareType } from './game/fear';
import { currentStep, type Door, type RoutineStep } from './game/routine';
import { Walker } from './walker';
import { personModel } from './models';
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

export interface VictimTuning { walk: number; run: number; investigate: number; fallAsleep: number; flightAfterBlocked: number }

export class Victim extends Walker {
  mode: Mode = 'routine';
  /** What the HUD says they are doing. */
  doing = '';
  private planned: RoutineStep | null = null;
  private wait = 0;
  private still = 0; // seconds at the routine spot, for falling asleep

  /** Set while the victim runs for the front door: 'door' on the way to it, 'out' once through. */
  private leg: 'door' | 'out' | null = null;

  constructor(readonly data: VictimData, house: HouseData, doors: Door[], private tun: () => VictimTuning,
    private doorLocked: () => boolean) {
    super(house, doors, data.start.room, data.start.spot, { shirt: data.shirtColor, hair: data.hairColor });
    const m = personModel(data.id);
    if (m) this.useModel(m);
  }

  get asleep(): boolean { return this.mind.asleep; }

  /** One step of behaviour at game hour `hour`. */
  update(dt: number, hour: number): void {
    if (this.mode === 'dead' || this.mode === 'gone') return;
    if (this.mode === 'escape') { this.runForTheDoor(dt); return; }
    if (this.mind.flight >= 100) { this.escape(); return; }
    const state = fearState(this.mind.fear);
    if (state === 'Petrified') { this.mode = 'frozen'; this.path = []; this.doing = 'Frozen with terror'; return; }
    if (this.mode === 'frozen') this.backToRoutine();

    const step = currentStep(this.data.routine, hour);
    if (this.mode === 'routine' && step !== this.planned) {
      this.planned = step;
      this.goTo(step.room, step.spot);
      this.doing = step.activity;
      this.mind.asleep = false;
      this.still = 0;
    }
    const arrived = this.move(dt);
    if (!arrived) return;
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
    const state = fearState(this.mind.fear);
    if (state === 'Dead') { this.die(); return; }
    if (state === 'Terrified') {
      const away = this.doors.find(d => d.a === this.room || d.b === this.room);
      const room = away ? (away.a === this.room ? away.b : away.a) : this.room;
      const r = this.house.floors[this.floorOf(room)].rooms.find(x => x.name === room)!.rect;
      this.mode = 'flee';
      this.goTo(room, [r[0] + r[2] / 2, r[1] + r[3] / 2]);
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

  private die(): void {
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
  }

  private move(dt: number): boolean {
    return this.walk(dt, this.mode === 'flee' || this.mode === 'escape' ? this.tun().run : this.tun().walk);
  }

  /** Places the body: standing, lying in bed asleep, or flat on the floor when dead. */
  draw(t: number): void {
    this.body.position.copy(this.pos);
    const lying = this.mind.asleep || this.mode === 'dead';
    this.body.rotation.x = lying ? -Math.PI / 2 : 0;
    this.body.rotation.z = 0;
    if (this.mind.asleep) this.body.position.y += 0.6;
    if (this.mode === 'dead') this.body.position.y += 0.2;
    if (this.mode === 'frozen') this.body.position.x += Math.sin(t * 60) * 0.015; // trembling
    if (this.mode === 'frozen' || this.mode === 'escape') this.panic(t);
  }
}
