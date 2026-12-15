// Body animations written in code for the Mixamo-style rigs that Meshy exports, for the moments
// Meshy's own clips don't cover: idling, sitting, eating, sleeping, busy hands, praying, and the
// scared reactions. Sims-like: big, readable, a little comic.
//
// A pose turns bones by degrees in the character's own frame (facing +Z, up +Y, its left +X),
// each bone relative to its parent, starting from the rig's bind A-pose. Signs, for reference:
//   Spine/Neck/Head  x+ leans or nods forward, y+ turns to its left, z+ tilts to its right
//   LeftArm  z- lowers, z+ raises; RightArm the other way; x- swings either arm forward
//   ForeArm x+ bends the elbow (forward when the arm hangs); its z then turns it like any bone
//   UpLeg  x- lifts the thigh forward; Leg x+ bends the knee
// `hips` moves the hips in metres (x left, y up, z forward).

import * as THREE from 'three';

type V3 = [number, number, number];
/** Bone name (without the mixamorig prefix) to degrees, plus an optional hips offset. */
export type Pose = Record<string, V3>;
type Key = [time: number, pose: Pose];

const RAD = Math.PI / 180;

/** Arms hanging by the sides: every standing pose starts from this. */
const REST: Pose = { LeftArm: [0, 0, -24], RightArm: [0, 0, 24], LeftForeArm: [8, 0, 0], RightForeArm: [8, 0, 0] };
const stand = (p: Pose = {}): Pose => ({ ...REST, ...p });

/** Seated on a chair or sofa: thighs level, knees bent, hips dropped to seat height. */
const SEAT: Pose = {
  hips: [0, -0.5, -0.05],
  LeftUpLeg: [-88, 0, 4], RightUpLeg: [-88, 0, -4], LeftLeg: [88, 0, 0], RightLeg: [88, 0, 0],
  LeftArm: [-30, 0, -22], RightArm: [-30, 0, 22], LeftForeArm: [45, 0, 0], RightForeArm: [45, 0, 0],
  Spine: [-6, 0, 0],
};
const sit = (p: Pose = {}): Pose => ({ ...SEAT, ...p });

/** Lying on the back, head toward -Z, hips at mattress height. */
const LIE: Pose = {
  hips: [0, -0.42, 0], Hips: [-90, 0, 0],
  LeftArm: [0, 0, -30], RightArm: [0, 0, 30], LeftUpLeg: [0, 0, 3], RightUpLeg: [0, 0, -3],
};
const lie = (p: Pose = {}): Pose => ({ ...LIE, ...p });

/** Hands on hips. */
const hipsHands: Pose = { LeftArm: [15, 0, 5], RightArm: [15, 0, -5], LeftForeArm: [100, -80, 0], RightForeArm: [100, 80, 0] };

/** The clips by name: keyframes and whether they loop. Times in seconds. */
export const CLIPS: Record<string, { keys: Key[]; loop: boolean }> = {
  Idle: { loop: true, keys: [
    [0, stand({ Spine1: [0, 0, 0], Hips: [0, 0, 2], hips: [0.02, 0, 0] })],
    [1, stand({ Spine1: [3, 0, 0], Hips: [0, 0, 1], Head: [0, 20, 0], hips: [0.01, 0, 0] })],
    [2, stand({ Spine1: [0, 0, 0], Hips: [0, 0, -2], Head: [0, -15, 0], hips: [-0.02, 0, 0] })],
    [2.6, stand({ Hips: [0, 0, -2], Head: [10, -5, 8], hips: [-0.02, 0, 0],
      RightArm: [-40, 0, -70], RightForeArm: [140, 0, 0] })],
    [3.2, stand({ Hips: [0, 0, -2], Head: [12, -5, 10], hips: [-0.02, 0, 0],
      RightArm: [-40, 0, -72], RightForeArm: [135, 0, 0] })],
    [4, stand({ Spine1: [0, 0, 0], Hips: [0, 0, 2], hips: [0.02, 0, 0] })],
  ] },
  // The Grim Reaper (his rig binds in a T-pose, so his arms come down further than REST): one arm
  // hangs, the other holds his paperwork up to read, then he looks up at the soul.
  Reap: { loop: true, keys: [
    [0, { LeftArm: [0, 0, -68], RightArm: [-40, 0, 52], RightForeArm: [75, 0, 0], Head: [22, 0, 0], Spine1: [4, 0, 0] }],
    [2, { LeftArm: [0, 0, -66], RightArm: [-42, 0, 52], RightForeArm: [78, 0, 0], Head: [26, 8, 0], Spine1: [5, 0, 0] }],
    [3, { LeftArm: [0, 0, -68], RightArm: [-38, 0, 54], RightForeArm: [72, 0, 0], Head: [-4, 0, 0], Spine1: [2, 0, 0] }],
    [4, { LeftArm: [0, 0, -68], RightArm: [-40, 0, 52], RightForeArm: [75, 0, 0], Head: [22, 0, 0], Spine1: [4, 0, 0] }],
  ] },
  SitIdle: { loop: true, keys: [
    [0, sit()],
    [1.5, sit({ Spine1: [3, 0, 0], Head: [4, 12, 0] })],
    [2.5, sit({ Spine1: [0, 0, 0], Head: [8, 0, 0], Neck: [6, 0, 0] })],
    [4, sit()],
  ] },
  SitEat: { loop: true, keys: [
    [0, sit({ Spine: [8, 0, 0], RightArm: [-40, 0, 20], RightForeArm: [60, 0, 0] })],
    [0.6, sit({ Spine: [12, 0, 0], Head: [10, 0, 0], RightArm: [-55, 0, 25], RightForeArm: [125, 0, 0] })],
    [1.2, sit({ Spine: [6, 0, 0], Head: [-6, 0, 0], RightArm: [-40, 0, 20], RightForeArm: [60, 0, 0] })],
    [1.6, sit({ Spine: [6, 0, 0], Head: [-10, 0, 6], RightArm: [-40, 0, 20], RightForeArm: [60, 0, 0] })],
    [2, sit({ Spine: [6, 0, 0], Head: [-6, 0, -6], RightArm: [-40, 0, 20], RightForeArm: [60, 0, 0] })],
    [3, sit({ Spine: [8, 0, 0], RightArm: [-40, 0, 20], RightForeArm: [60, 0, 0] })],
  ] },
  /** Hands busy in front: crafting, gaming, writing, knitting. */
  SitBusy: { loop: true, keys: [
    [0, sit({ Spine: [14, 0, 0], Head: [18, 0, 0], LeftForeArm: [75, 0, 0], RightForeArm: [75, 0, 0] })],
    [0.5, sit({ Spine: [14, 0, 0], Head: [18, 4, 0], LeftForeArm: [82, 0, 0], RightForeArm: [70, 0, 0] })],
    [1, sit({ Spine: [14, 0, 0], Head: [18, 0, 0], LeftForeArm: [72, 0, 0], RightForeArm: [80, 0, 0] })],
    [1.5, sit({ Spine: [14, 0, 0], Head: [18, -4, 0], LeftForeArm: [78, 0, 0], RightForeArm: [72, 0, 0] })],
    [2, sit({ Spine: [14, 0, 0], Head: [18, 0, 0], LeftForeArm: [75, 0, 0], RightForeArm: [75, 0, 0] })],
  ] },
  /** Standing at a counter or sink, hands working. */
  Busy: { loop: true, keys: [
    [0, stand({ Spine: [12, 0, 0], Head: [15, 0, 0], LeftArm: [-35, 0, -18], RightArm: [-35, 0, 18], LeftForeArm: [70, 0, 0], RightForeArm: [70, 0, 0] })],
    [0.4, stand({ Spine: [12, 0, 0], Head: [15, 5, 0], LeftArm: [-40, 0, -18], RightArm: [-30, 0, 18], LeftForeArm: [70, 0, 0], RightForeArm: [80, 0, 0] })],
    [0.8, stand({ Spine: [12, 0, 0], Head: [15, 0, 0], LeftArm: [-30, 0, -18], RightArm: [-40, 0, 18], LeftForeArm: [80, 0, 0], RightForeArm: [70, 0, 0] })],
    [1.2, stand({ Spine: [12, 0, 0], Head: [15, 0, 0], LeftArm: [-35, 0, -18], RightArm: [-35, 0, 18], LeftForeArm: [70, 0, 0], RightForeArm: [70, 0, 0] })],
  ] },
  /** Head bowed, hands together. */
  Pray: { loop: true, keys: [
    [0, stand({ Head: [25, 0, 0], Neck: [8, 0, 0], LeftArm: [-20, -22, -20], RightArm: [-20, 22, 20], LeftForeArm: [85, 0, -10], RightForeArm: [85, 0, 10] })],
    [2, stand({ Head: [30, 0, 0], Neck: [10, 0, 0], Spine1: [3, 0, 0], LeftArm: [-22, -22, -20], RightArm: [-22, 22, 20], LeftForeArm: [85, 0, -10], RightForeArm: [85, 0, 10] })],
    [4, stand({ Head: [25, 0, 0], Neck: [8, 0, 0], LeftArm: [-20, -22, -20], RightArm: [-20, 22, 20], LeftForeArm: [85, 0, -10], RightForeArm: [85, 0, 10] })],
  ] },
  Sleep: { loop: true, keys: [
    [0, lie({ Spine1: [0, 0, 0] })],
    [1.5, lie({ Spine1: [-3, 0, 0] })],
    [2.2, lie({ Spine1: [-3, 0, 0], Head: [0, 15, 0], LeftUpLeg: [-12, 0, 3], LeftLeg: [20, 0, 0] })],
    [3, lie({ Spine1: [0, 0, 0], Head: [0, 15, 0], LeftUpLeg: [-12, 0, 3], LeftLeg: [20, 0, 0] })],
    [4, lie({ Spine1: [0, 0, 0] })],
  ] },
  /** Reading propped up in bed. */
  BedRead: { loop: true, keys: [
    [0, lie({ Hips: [-90, 0, 0], Spine: [40, 0, 0], Spine1: [20, 0, 0], Head: [10, 0, 0], LeftArm: [-55, 0, -15], RightArm: [-55, 0, 15], LeftForeArm: [90, 0, 0], RightForeArm: [90, 0, 0] })],
    [2, lie({ Hips: [-90, 0, 0], Spine: [40, 0, 0], Spine1: [22, 0, 0], Head: [14, 6, 0], LeftArm: [-55, 0, -15], RightArm: [-55, 0, 15], LeftForeArm: [90, 0, 0], RightForeArm: [90, 0, 0] })],
    [4, lie({ Hips: [-90, 0, 0], Spine: [40, 0, 0], Spine1: [20, 0, 0], Head: [10, 0, 0], LeftArm: [-55, 0, -15], RightArm: [-55, 0, 15], LeftForeArm: [90, 0, 0], RightForeArm: [90, 0, 0] })],
  ] },
  /** A jump in fright: hands fly up, knees bend, a stumble back. */
  Startled: { loop: false, keys: [
    [0, stand()],
    [0.12, stand({ hips: [0, 0.08, 0], Spine: [-12, 0, 0], Head: [-15, 0, 0],
      LeftArm: [-20, 0, 60], RightArm: [-20, 0, -60], LeftForeArm: [110, 0, 0], RightForeArm: [110, 0, 0] })],
    [0.45, stand({ hips: [0, -0.1, -0.12], Spine: [-8, 0, 0], Spine1: [10, 0, 0], Head: [8, 0, 0],
      LeftUpLeg: [-25, 0, 6], RightUpLeg: [-10, 0, -6], LeftLeg: [35, 0, 0], RightLeg: [20, 0, 0],
      LeftArm: [-60, 0, 10], RightArm: [-60, 0, -10], LeftForeArm: [120, 0, 0], RightForeArm: [120, 0, 0] })],
    [1.2, stand({ hips: [0, -0.06, -0.15], Spine1: [8, 0, 0], Head: [5, 10, 0],
      LeftUpLeg: [-15, 0, 4], LeftLeg: [20, 0, 0], RightUpLeg: [-5, 0, -4], RightLeg: [10, 0, 0],
      RightArm: [-55, 0, 0], RightForeArm: [125, 0, 0] })],
    [1.8, stand()],
  ] },
  /** Hunched and uneasy, wringing hands, glancing over the shoulders. */
  Nervous: { loop: true, keys: [
    [0, stand({ Spine1: [10, 0, 0], Neck: [6, 0, 0], LeftArm: [-35, 0, -15], RightArm: [-35, 0, 15], LeftForeArm: [95, 0, 0], RightForeArm: [95, 0, 0], LeftShoulder: [0, 0, 8], RightShoulder: [0, 0, -8] })],
    [0.7, stand({ Spine1: [10, 0, 0], Neck: [6, 0, 0], Head: [0, 55, 0], Spine2: [0, 15, 0], LeftArm: [-35, 0, -15], RightArm: [-35, 0, 15], LeftForeArm: [100, 0, 0], RightForeArm: [90, 0, 0], LeftShoulder: [0, 0, 8], RightShoulder: [0, 0, -8] })],
    [1.4, stand({ Spine1: [10, 0, 0], Neck: [6, 0, 0], Head: [0, 50, 0], Spine2: [0, 15, 0], LeftArm: [-35, 0, -15], RightArm: [-35, 0, 15], LeftForeArm: [90, 0, 0], RightForeArm: [100, 0, 0], LeftShoulder: [0, 0, 8], RightShoulder: [0, 0, -8] })],
    [2.1, stand({ Spine1: [10, 0, 0], Neck: [6, 0, 0], Head: [0, -55, 0], Spine2: [0, -15, 0], LeftArm: [-35, 0, -15], RightArm: [-35, 0, 15], LeftForeArm: [100, 0, 0], RightForeArm: [90, 0, 0], LeftShoulder: [0, 0, 8], RightShoulder: [0, 0, -8] })],
    [2.8, stand({ Spine1: [10, 0, 0], Neck: [6, 0, 0], Head: [0, -50, 0], Spine2: [0, -15, 0], LeftArm: [-35, 0, -15], RightArm: [-35, 0, 15], LeftForeArm: [90, 0, 0], RightForeArm: [100, 0, 0], LeftShoulder: [0, 0, 8], RightShoulder: [0, 0, -8] })],
    [3.5, stand({ Spine1: [10, 0, 0], Neck: [6, 0, 0], LeftArm: [-35, 0, -15], RightArm: [-35, 0, 15], LeftForeArm: [95, 0, 0], RightForeArm: [95, 0, 0], LeftShoulder: [0, 0, 8], RightShoulder: [0, 0, -8] })],
  ] },
  /** Crouched low, arms over the head, trembling, one peek out. */
  Cower: { loop: true, keys: [
    [0, cower(0)], [0.1, cower(3)], [0.2, cower(0)], [0.3, cower(3)], [0.4, cower(0)], [0.5, cower(3)], [0.6, cower(0)],
    [1.1, cower(0, true)], [1.5, cower(0, true)], [1.9, cower(0)],
    [2.0, cower(3)], [2.1, cower(0)], [2.2, cower(3)], [2.3, cower(0)], [2.4, cower(3)], [2.5, cower(0)],
  ] },
  /** Hands on hips, a slow suspicious look round, then a shrug. */
  Suspicious: { loop: false, keys: [
    [0, stand()],
    [0.4, stand({ Spine: [10, 0, 0], Neck: [10, 0, 0], ...hipsHands })],
    [1.4, stand({ Spine: [10, 30, 0], Neck: [10, 0, 0], Head: [0, 30, 0], ...hipsHands })],
    [2.6, stand({ Spine: [10, -30, 0], Neck: [10, 0, 0], Head: [0, -30, 0], ...hipsHands })],
    [3.1, stand({ Spine: [0, 0, 0], ...hipsHands })],
    [3.4, stand({ LeftShoulder: [0, 0, 20], RightShoulder: [0, 0, -20], Head: [0, 0, 10], LeftArm: [-20, 0, -5], RightArm: [-20, 0, 5], LeftForeArm: [60, 0, -40], RightForeArm: [60, 0, 40] })],
    [3.8, stand({ LeftShoulder: [0, 0, 20], RightShoulder: [0, 0, -20], Head: [0, 0, -6], LeftArm: [-20, 0, -5], RightArm: [-20, 0, 5], LeftForeArm: [60, 0, -40], RightForeArm: [60, 0, 40] })],
    [4.4, stand()],
  ] },
  /** Off balance: arms thrown out and circling, knees soft. The active ragdoll's target pose. */
  Windmill: { loop: true, keys: [
    [0, windmill(0)], [0.15, windmill(1)], [0.3, windmill(2)], [0.45, windmill(3)], [0.6, windmill(0)],
  ] },
  /** Going down: arms reach forward to break the fall, head up. The active ragdoll's target when it loses balance. */
  Brace: { loop: true, keys: [
    [0, { Head: [-25, 0, 0], Neck: [-10, 0, 0], LeftArm: [-75, 0, -5], RightArm: [-75, 0, 5], LeftForeArm: [20, 0, 0], RightForeArm: [20, 0, 0],
      LeftUpLeg: [-20, 0, 4], RightUpLeg: [-5, 0, -4], LeftLeg: [30, 0, 0], RightLeg: [15, 0, 0] }],
    [1, { Head: [-25, 0, 0], Neck: [-10, 0, 0], LeftArm: [-75, 0, -5], RightArm: [-75, 0, 5], LeftForeArm: [20, 0, 0], RightForeArm: [20, 0, 0],
      LeftUpLeg: [-20, 0, 4], RightUpLeg: [-5, 0, -4], LeftLeg: [30, 0, 0], RightLeg: [15, 0, 0] }],
  ] },
  /** Arms flailing over the head: laid over the run clip's legs. */
  Flail: { loop: true, keys: [
    [0, flail(0)], [0.25, flail(1)], [0.5, flail(0)],
  ] },
};

function cower(shake: number, peek = false): Pose {
  return {
    hips: [0, -0.5, -0.1], Spine: [35, 0, shake], Spine1: [20, 0, 0], Neck: [15, 0, 0], Head: peek ? [-25, 20, 0] : [20, 0, 0],
    LeftUpLeg: [-110, 0, 12], RightUpLeg: [-110, 0, -12], LeftLeg: [135, 0, 0], RightLeg: [135, 0, 0],
    LeftArm: peek ? [-60, 0, 30] : [-30, 0, 70], RightArm: peek ? [-60, 0, -30] : [-30, 0, -70],
    LeftForeArm: [130, 0, 0], RightForeArm: [130, 0, 0],
  };
}

function windmill(i: number): Pose {
  const a = (i * Math.PI) / 2, up = Math.sin(a) * 25, fwd = Math.cos(a) * 25;
  return {
    Spine: [8, 0, 0], Head: [-8, 0, 0], hips: [0, -0.05, 0],
    LeftUpLeg: [-18, 0, 6], RightUpLeg: [-18, 0, -6], LeftLeg: [25, 0, 0], RightLeg: [25, 0, 0],
    LeftArm: [-fwd, 0, 70 + up], RightArm: [fwd, 0, -70 - up], LeftForeArm: [25, 0, 0], RightForeArm: [25, 0, 0],
  };
}

function flail(f: number): Pose {
  const s = f ? 1 : -1;
  return {
    Head: [-20, 0, 0], Spine2: [-10, 0, 0],
    LeftArm: [0, 20 * s, 125 + 15 * s], RightArm: [0, 20 * s, -125 + 15 * s],
    LeftForeArm: [30 + 20 * s, 0, 0], RightForeArm: [30 - 20 * s, 0, 0],
  };
}

/** The bones a flail moves: the run clip keeps the rest. */
export const UPPER = ['Spine2', 'Neck', 'Head', 'LeftShoulder', 'LeftArm', 'LeftForeArm', 'LeftHand', 'RightShoulder', 'RightArm', 'RightForeArm', 'RightHand'];

// ---- Mortimer: the poltergeist's own clips (data/models.json ghost.bones names his bones) ----
// A little man in a suit under a sheet that hangs behind like a cape. His bind pose holds the
// arms up and out (about 30 degrees above level), so in his frame:
//   LeftArm  z- lowers (about -80 hangs it), y- swings it forward, y+ back; RightArm mirrored
//   ForeArm  x+ bends the elbow forward;  UpLeg x- lifts the thigh forward, x+ trails it back;
//   Leg x+ bends the knee;  Spine/Head x+ lean or nod forward, y+ turn to his left.
const GHOST_REST: Pose = {
  LeftArm: [0, 0, -78], RightArm: [0, 0, 78], LeftForeArm: [25, 0, 0], RightForeArm: [25, 0, 0],
  LeftUpLeg: [-8, 0, 2], RightUpLeg: [-8, 0, -2], LeftLeg: [22, 0, 0], RightLeg: [22, 0, 0], LeftFoot: [-15, 0, 0], RightFoot: [-15, 0, 0],
};
const g = (p: Pose = {}): Pose => ({ ...GHOST_REST, ...p });
/** Dangling legs, kicking a little: a and b are how far each thigh swings back (degrees). */
const legs = (a: number, b: number, knee = 22): Pose => ({ LeftUpLeg: [a, 0, 2], LeftLeg: [knee + Math.max(0, -a) * 0.6, 0, 0], RightUpLeg: [b, 0, -2], RightLeg: [knee + Math.max(0, -b) * 0.6, 0, 0] });
const curl = (k: number): Pose => Object.fromEntries(['A', 'B', 'C'].flatMap(f => ['Left', 'Right'].flatMap(side => [[`${side}Finger${f}1`, [k, 0, 0]], [`${side}Finger${f}2`, [k * 1.2, 0, 0]]]))) as Pose;

/** Mortimer's clips: Float (idle), Drift (moving), Boo (using a power), Struggle (in a trap), Gloat (a soul collected),
 *  and his expressions: Phase (through a wall), Yawn (bored), Flinch (holy ground), Shrug (a power fails), Chuffed (a phobia hit). */
export const GHOST_CLIPS: Record<string, { keys: Key[]; loop: boolean }> = {
  // Bored bobbing: weight shifts, a sigh, idly drumming fingers, legs swinging.
  Float: { loop: true, keys: [
    [0, g({ ...legs(-14, 4), Spine1: [2, 0, 3], Head: [6, 14, -5], LeftArm: [0, -8, -74], RightArm: [0, 8, 82] })],
    [0.8, g({ ...legs(-6, -6), ...curl(30), Spine1: [0, 0, 0], Head: [2, 0, 0], LeftForeArm: [40, 0, 0], RightForeArm: [18, 0, 0] })],
    [1.6, g({ ...legs(4, -14), Spine1: [-2, 0, -3], Head: [10, -14, 6], LeftArm: [0, 8, -82], RightArm: [0, -8, 74] })],
    [2.4, g({ ...legs(-6, -6), ...curl(10), Spine: [-5, 0, 0], Head: [-12, 0, 0], LeftForeArm: [18, 0, 0], RightForeArm: [40, 0, 0] })],
    [3.2, g({ ...legs(-14, 4), Spine1: [2, 0, 3], Head: [6, 14, -5], LeftArm: [0, -8, -74], RightArm: [0, 8, 82] })],
  ] },
  // Swooping: leaning into it, arms swept back, legs trailing like a superhero who can't be bothered.
  Drift: { loop: true, keys: [
    [0, g({ ...legs(32, 42, 30), Spine: [18, 0, 0], Head: [-16, 0, 0], LeftArm: [0, 50, -62], RightArm: [0, -50, 62], LeftForeArm: [10, 0, 0], RightForeArm: [10, 0, 0] })],
    [0.7, g({ ...legs(42, 32, 30), Spine: [20, 0, 0], Head: [-18, 0, 0], LeftArm: [0, 56, -58], RightArm: [0, -56, 58], LeftForeArm: [16, 0, 0], RightForeArm: [16, 0, 0] })],
    [1.4, g({ ...legs(32, 42, 30), Spine: [18, 0, 0], Head: [-16, 0, 0], LeftArm: [0, 50, -62], RightArm: [0, -50, 62], LeftForeArm: [10, 0, 0], RightForeArm: [10, 0, 0] })],
  ] },
  // The classic: rear back with claws up, then lunge at them, arms out.
  Boo: { loop: false, keys: [
    [0, g()],
    [0.25, g({ ...legs(10, 10), ...curl(55), Spine: [-14, 0, 0], Head: [-16, 0, 0], LeftArm: [0, -15, 45], RightArm: [0, 15, -45], LeftForeArm: [55, 0, 0], RightForeArm: [55, 0, 0] })],
    [0.45, g({ ...legs(28, 28), ...curl(-10), Spine: [24, 0, 0], Head: [16, 0, 0], LeftArm: [0, -70, -5], RightArm: [0, 70, 5], LeftForeArm: [5, 0, 0], RightForeArm: [5, 0, 0] })],
    [0.8, g({ ...legs(20, 20), ...curl(0), Spine: [20, 0, 0], Head: [12, 0, 0], LeftArm: [0, -66, -10], RightArm: [0, 66, 10], LeftForeArm: [10, 0, 0], RightForeArm: [10, 0, 0] })],
    [1.1, g()],
  ] },
  // Caught in a spirit trap: flailing, head shaking, legs kicking.
  Struggle: { loop: true, keys: [
    [0, g({ ...legs(-35, 25), ...curl(60), Spine1: [0, 0, 12], Head: [0, 30, 0], LeftArm: [0, -10, 55], RightArm: [0, 20, 40], LeftForeArm: [60, 0, 0], RightForeArm: [15, 0, 0] })],
    [0.25, g({ ...legs(25, -35), ...curl(10), Spine1: [0, 0, -12], Head: [0, -30, 0], LeftArm: [0, -20, -40], RightArm: [0, 10, -55], LeftForeArm: [15, 0, 0], RightForeArm: [60, 0, 0] })],
    [0.5, g({ ...legs(-35, 25), ...curl(60), Spine1: [0, 0, 12], Head: [0, 30, 0], LeftArm: [0, -10, 55], RightArm: [0, 20, 40], LeftForeArm: [60, 0, 0], RightForeArm: [15, 0, 0] })],
  ] },
  // Through a wall: arms tucked in, legs together, ducking, a squeeze and a shiver out the other side.
  Phase: { loop: false, keys: [
    [0, g()],
    [0.15, g({ ...legs(10, 10, 10), Spine: [14, 0, 0], Head: [22, 0, 0], LeftArm: [0, -40, -70], RightArm: [0, 40, 70], LeftForeArm: [120, 0, 0], RightForeArm: [120, 0, 0], ...curl(70) })],
    [0.4, g({ ...legs(14, 14, 6), Spine: [10, 0, 0], Head: [18, 0, 0], LeftArm: [0, -40, -72], RightArm: [0, 40, 72], LeftForeArm: [125, 0, 0], RightForeArm: [125, 0, 0], ...curl(70) })],
    [0.55, g({ Spine1: [0, 0, 8], Head: [0, 18, 0] })],
    [0.7, g({ Spine1: [0, 0, -8], Head: [0, -18, 0] })],
    [0.85, g()],
  ] },
  // Bored stiff: a long stretch and a yawn, then a slump.
  Yawn: { loop: false, keys: [
    [0, g()],
    [0.7, g({ ...legs(-4, -4, 14), Spine: [-14, 0, 0], Head: [-30, 0, 0], LeftArm: [0, -10, 70], RightArm: [0, 10, -70], LeftForeArm: [60, 0, 0], RightForeArm: [60, 0, 0], ...curl(50) })],
    [1.5, g({ ...legs(-4, -4, 14), Spine: [-16, 0, 0], Head: [-34, 0, 0], LeftArm: [0, -6, 74], RightArm: [0, 6, -74], LeftForeArm: [55, 0, 0], RightForeArm: [55, 0, 0], ...curl(55) })],
    [2.1, g({ ...legs(-16, -16, 34), Spine: [14, 0, 0], Head: [20, 0, 0], LeftArm: [0, 0, -88], RightArm: [0, 0, 88], LeftForeArm: [8, 0, 0], RightForeArm: [8, 0, 0] })],
    [2.7, g({ ...legs(-16, -16, 34), Spine: [12, 0, 0], Head: [18, 0, 0], LeftArm: [0, 0, -86], RightArm: [0, 0, 86], LeftForeArm: [10, 0, 0], RightForeArm: [10, 0, 0] })],
    [3.2, g()],
  ] },
  // Holy ground, a trap shut: recoil, arms up to shield his face.
  Flinch: { loop: false, keys: [
    [0, g()],
    [0.12, g({ ...legs(-30, -30, 50), Spine: [-20, 0, 0], Head: [-14, 25, 0], LeftArm: [0, -70, 25], RightArm: [0, 70, -25], LeftForeArm: [125, 0, 0], RightForeArm: [125, 0, 0], ...curl(60) })],
    [0.5, g({ ...legs(-24, -24, 44), Spine: [-14, 0, 0], Head: [-8, 20, 0], LeftArm: [0, -66, 18], RightArm: [0, 66, -18], LeftForeArm: [120, 0, 0], RightForeArm: [120, 0, 0], ...curl(50) })],
    [0.9, g()],
  ] },
  // A power that will not go (no energy, nothing in reach, recharging): palms up, head tilted. Typical.
  Shrug: { loop: false, keys: [
    [0, g()],
    [0.25, g({ Spine1: [0, 0, 4], Head: [0, 0, 16], LeftArm: [0, -20, -40], RightArm: [0, 20, 40], LeftForeArm: [80, 0, 0], RightForeArm: [80, 0, 0], LeftHand: [0, 0, 30], RightHand: [0, 0, -30], ...curl(-15) })],
    [0.7, g({ Spine1: [0, 0, 4], Head: [0, 0, 18], LeftArm: [0, -20, -38], RightArm: [0, 20, 38], LeftForeArm: [82, 0, 0], RightForeArm: [82, 0, 0], LeftHand: [0, 0, 30], RightHand: [0, 0, -30], ...curl(-15) })],
    [1.0, g()],
  ] },
  // A phobia hit: a smug little fist pump.
  Chuffed: { loop: false, keys: [
    [0, g()],
    [0.2, g({ ...legs(-12, 8), Spine1: [0, 0, -6], Head: [-8, 0, -10], RightArm: [0, 35, 62], RightForeArm: [125, 0, 0], ...curl(90) })],
    [0.4, g({ ...legs(6, -12), Spine1: [0, 0, -6], Head: [-6, 0, -10], RightArm: [0, 35, 78], RightForeArm: [95, 0, 0], ...curl(90) })],
    [0.6, g({ ...legs(-12, 8), Spine1: [0, 0, -6], Head: [-8, 0, -10], RightArm: [0, 35, 62], RightForeArm: [125, 0, 0], ...curl(90) })],
    [1.0, g()],
  ] },
  // A soul for the Reaper: head thrown back, clutching his belly, cackling.
  Gloat: { loop: true, keys: [
    [0, g({ ...legs(-20, -20, 40), ...curl(40), Spine: [-12, 0, 0], Head: [-24, 0, 0], LeftArm: [0, -45, -68], RightArm: [0, 45, 68], LeftForeArm: [85, 0, 0], RightForeArm: [85, 0, 0] })],
    [0.3, g({ ...legs(-10, -10, 30), ...curl(20), Spine: [6, 0, 0], Head: [-6, 0, 0], LeftArm: [0, -45, -64], RightArm: [0, 45, 64], LeftForeArm: [100, 0, 0], RightForeArm: [100, 0, 0] })],
    [0.6, g({ ...legs(-20, -20, 40), ...curl(40), Spine: [-12, 0, 0], Head: [-24, 0, 0], LeftArm: [0, -45, -68], RightArm: [0, 45, 68], LeftForeArm: [85, 0, 0], RightForeArm: [85, 0, 0] })],
  ] },
};

/** The rig bone's name: GLTFLoader turns "mixamorig:Hips" into "mixamorigHips". */
export const boneKey = (name: string): string => name.replace(/^mixamorig:?/, '');

/**
 * Builds the named clips for a rig: each pose is turned into bone quaternions against the
 * rig's bind pose (src must be in its bind pose, untouched by any clip).
 */
export function buildClips(src: THREE.Object3D, names = Object.keys(CLIPS), table: Record<string, { keys: Key[]; loop: boolean }> = CLIPS): THREE.AnimationClip[] {
  src.updateMatrixWorld(true);
  const bones = new Map<string, THREE.Bone>();
  src.traverse(o => { if ((o as THREE.Bone).isBone) bones.set(boneKey(o.name), o as THREE.Bone); });
  const rootInv = src.getWorldQuaternion(new THREE.Quaternion()).invert();
  const rest = new Map<string, { local: THREE.Quaternion; world: THREE.Quaternion }>();
  for (const [k, b] of bones) rest.set(k, { local: b.quaternion.clone(), world: rootInv.clone().multiply(b.getWorldQuaternion(new THREE.Quaternion())) });
  // An elbow bends about the axis across its forearm, so a bend brings the hand forward.
  const elbows = new Map<string, THREE.Vector3>();
  for (const side of ['Left', 'Right']) {
    const fore = bones.get(`${side}ForeArm`), hand = bones.get(`${side}Hand`);
    if (!fore || !hand) continue;
    const toLocal = (b: THREE.Object3D) => b.getWorldPosition(new THREE.Vector3()).applyQuaternion(rootInv);
    const dir = toLocal(hand).sub(toLocal(fore)).normalize();
    elbows.set(`${side}ForeArm`, dir.cross(new THREE.Vector3(0, 0, 1)).normalize());
  }
  const hips = bones.get('Hips');
  const hipsParent = hips?.parent ? rootInv.clone().multiply(hips.parent.getWorldQuaternion(new THREE.Quaternion())).invert() : new THREE.Quaternion();
  const hipsScale = hips?.parent ? hips.parent.getWorldScale(new THREE.Vector3()).y / src.getWorldScale(new THREE.Vector3()).y : 1;

  return names.filter(n => table[n]).map(name => {
    const { keys } = table[name];
    const times = keys.map(k => k[0]);
    const used = new Set(keys.flatMap(([, p]) => Object.keys(p)).filter(k => k !== 'hips' && bones.has(k)));
    const tracks: THREE.KeyframeTrack[] = [];
    for (const k of used) {
      const r = rest.get(k)!, worldInv = r.world.clone().invert();
      const values = keys.flatMap(([, p]) => {
        const [x, y, z] = p[k] ?? [0, 0, 0];
        const elbow = elbows.get(k);
        const d = elbow
          ? new THREE.Quaternion().setFromEuler(new THREE.Euler(0, y * RAD, z * RAD, 'XYZ')).multiply(new THREE.Quaternion().setFromAxisAngle(elbow, x * RAD))
          : new THREE.Quaternion().setFromEuler(new THREE.Euler(x * RAD, y * RAD, z * RAD, 'XYZ'));
        // local' = local · (world⁻¹ · d · world): d turns the bone in the character's frame.
        return r.local.clone().multiply(worldInv.clone().multiply(d).multiply(r.world)).toArray();
      });
      tracks.push(new THREE.QuaternionKeyframeTrack(`${bones.get(k)!.name}.quaternion`, times, values));
    }
    if (hips && keys.some(([, p]) => p.hips)) {
      const values = keys.flatMap(([, p]) => {
        const o = new THREE.Vector3(...(p.hips ?? [0, 0, 0])).applyQuaternion(hipsParent).divideScalar(hipsScale);
        return hips.position.clone().add(o).toArray();
      });
      tracks.push(new THREE.VectorKeyframeTrack(`${hips.name}.position`, times, values));
    }
    return new THREE.AnimationClip(name, times[times.length - 1], tracks);
  });
}

/** The clip without the tracks of the given bones (a run whose arms a flail replaces). */
export function withoutBones(clip: THREE.AnimationClip, bones: string[]): THREE.AnimationClip {
  const drop = new Set(bones);
  const c = clip.clone();
  c.tracks = c.tracks.filter(t => !drop.has(boneKey(t.name.split('.')[0])));
  return c;
}

/** A clip whose hips stay over the spot: drops the sideways and forward drift, keeps the height. */
export function inPlace(clip: THREE.AnimationClip): THREE.AnimationClip {
  const c = clip.clone();
  for (const t of c.tracks) {
    if (!t.name.endsWith('.position') || boneKey(t.name.split('.')[0]) !== 'Hips') continue;
    const v = t.values, x0 = v[0], z0 = v[2];
    for (let i = 0; i < v.length; i += 3) { v[i] = x0; v[i + 2] = z0; }
  }
  return c;
}
