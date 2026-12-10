---
name: rig-and-animate
description: "Rigs a static character mesh (a Meshy GLB or FBX) with a skeleton and skin weights, then animates it in code: walk, attacks, hurt, death and ragdoll. Use when a new character model arrives, or when one looks rigid or rough."
argument-hint: "[path to the model]"
user-invocable: true
allowed-tools: Read, Glob, Grep, Write, Edit, Bash
---

<!-- PROTOTYPE KNOWLEDGE: written from the KILL SHOW LIVE work (prototypes/kill-show), where it is used. -->

# Rig and animate a character

Reference implementations:

- **Rig tools:** `prototypes/kill-show/tools/rig-convict.py` (T-pose), `rig-chef.py` (posed), `rig-butcher.py` (with held props).
- **FBX reader:** `fbx-butcher.mjs`.
- **Runtime:** `prototypes/kill-show/src/foes.js` (`foeRig`, `foePose`, `throwPose`, `ragdoll`).

## 1. Read the model

- **Convert to arrays.** For an FBX, run three's FBXLoader in node (`fbx-butcher.mjs`). For a GLB, read the buffers directly (`glb2entry`).
- **Weld duplicate vertices.** Weld by position plus UV, and average the normals. An FBX also needs `v = 1 - v`.
- **Normalise.** Centre the model and scale it into a unit box (largest side 1).
- **Look before placing bones.** Render a textured front and side view with a 0.1-unit grid, and read the joints off them. Never guess joint positions. Check which way the model faces (+z here) and which side holds what.

## 2. Skeleton

- **Bones.** Use 17: hips, spine, chest, neck, head, and per side upper, fore, hand, thigh, shin and foot.
- **Name sides by the hidden hitbox.** `L` is the −x side, matching the game's hidden body parts (`armL`, `legL`). Then a lost hitbox limb maps to the right model limb.
- **Place joints where the joint is, not where the skin is.**
  - **Shoulder:** at the top of the arm where it meets the torso.
  - **Elbow, knee:** at the middle of the crease.
  - **Hip joint:** about a third of the way in from the outside of the thigh.
  - **Pelvis:** slightly below the belt.
- **Give end bones a tail** (head top, finger tips, toes) so their weights have a direction.

## 3. Skin weights

1. **Distance to bone segments.** Measure each vertex's distance to every bone *segment* (head to tail), not to points. Weight by `1 / (d + 0.012)^4`. Keep the 4 strongest and drop weights under 2%.
2. **Region gates.** Multiply distance by 5 for bones outside a vertex's region, so an arm never pulls the torso, a leg never pulls the other leg, and an apron stays on the hips. Define regions from the front view: arm (|x| past the shoulder), head, leg (below the hips).
3. **Smooth over the surface.** This is what stops joints hinging. Run 6–10 passes of `w = 0.5·w + 0.5·mean(neighbour w)` over the mesh's edges, then keep the top 4 again and renormalise. Joints then bend over a band of skin instead of one ring of vertices.
4. **Check the counts.** List the vertices each bone dominates. A bone with ~0 (a spine, a neck) is fine if its neighbours blend over it. A limb bone with 0 means its joint is in the wrong place.
5. **Cut held props out of the body.** Make each a rigid mesh parented to its hand bone at `-handRest`, so it can be thrown, dropped or swapped.
6. **Store limbs.** Store per-limb triangle lists (whose vertices lean on one limb chain), so a lost limb can fly off as its own mesh.

## 4. Axes on a T-posed arm (three.js, Euler XYZ: z applied first, then y, then x)

- **x:** turns the arm about its own length (a twist, no visible bend).
- **z:** raises or lowers it. On the +x arm, +z is up; on the −x arm it's the opposite (`sg` = ±1).
- **y:** swings it forward or back. On the +x arm, −y is forward.
- **Lowered arm (armDown):** x swings it forward or back, and the **elbow bends on y** (`-sg`), not on x.
- **Check with numbers.** Read bone world positions (`worldToLocal(getWorldPosition)`) for a pose before trusting a screenshot. Screenshots at game resolution hide small mistakes.

## 5. Locomotion (the walk)

Drive the phase by **ground covered** (`ph += distance · stride · π`), so feet don't slide at any speed. Scale every amplitude by `run` (speed / walking speed), so standing still blends into an idle.

- **Legs:** the thigh swings ±0.55 rad.
  - **Knee:** folds up to ~1 rad while its leg swings *forward* (cos > 0 for the left leg), and stays bent ~0.12 on contact.
  - **Foot:** counters the knee (toe up on the way in) and pushes off behind.
- **Pelvis:** yaws toward the leading leg (~0.16), rolls down over the swinging leg (~0.06), plus a waddle for heavy bodies. The body is lowest at contact and highest at passing.
- **Spine and chest:** turn *against* the pelvis (−0.2 and −0.1), and lean forward more with speed.
- **Head:** undoes most of the torso's turn and roll so the eyes stay level. Nod a little with each step.
- **Arms:** swing opposite the legs. The forearm **trails** the upper arm by about half a radian of phase (overlapping action), so the elbows flex more on the forward swing.
- **Idle:** breathing on the chest, a slow weight shift on the hips, small arm sway. A body should never be fully still.

## 6. Actions

Build each action as beats, eased with smoothstep and blended over the walk by a weight that rises and falls:

| Action | Wind-up / anticipation | Hit | Follow-through |
|---|---|---|---|
| Overhand throw | turn side-on, lean back, elbow up and out, forearm folded behind the head, other arm pointing at the target, weight on the back leg | hips, then shoulders, then arm uncoil; elbow snaps straight; release mid-whip | arm carries down across the body; step onto the front leg |
| Punch | elbow back, forearm folded up in front, punching shoulder turned away | arm straight out at shoulder height (z → 0, y → −sg·1.5), shoulder driving forward, front foot stepping | hold a beat, pull back |
| Overhead hack | blade raised high, torso wound back | chopped down and across | torso leans through |

- **Timing:** tie the beats to the game's attack timers (`windT`, `atkT`), so the hit frame lands when the damage does.
- **Hurt:** on a new hit, spine and head snap back, the body tilts to a random side and the arms fly out. It decays over ~0.3 s.
- **Death:** a Verlet ragdoll.
  - **Points:** one per bone head.
  - **Sticks:** one per bone, plus braces across the hips, torso and shoulders.
  - **Start:** the kill's shove, mostly on the upper body.
  - **Floor:** stops the points and drags them to a halt.
  - **Pose:** each bone turns to aim at its child's point.
  - **Burn or shock kills:** char the material first.

## 7. Two-handed weapons

Keep the gun its own model, turned into gun space (muzzle +z, top +y) with its `grip`, `foregrip` and `muzzle` points (`tools/rig-gunner-gun.py`).

- **Mounting:** mount it on the chest bone, so the torso aims it.
- **Hands:** each frame, two-bone IK bends each arm so the wrist lands on its grip, with the elbows out and down. Turn each hand along the gun.
- **Short arms:** if the arms cannot reach the foregrip square-on, blade the stance. Turn the upper body ~50° toward the gun hand, counter-turn the gun mount, and turn the head back to the target. Check the hand-to-grip gap in numbers (it should be under 1 cm).
- **Firing:** use a low ready while walking, raise to aim when firing, tilt the chest to the target's height, and kick the mount back on each shot. Fire projectiles from the muzzle point.
- **Death:** detach the gun into the world, let it fall, and lay it on its side.

## 7. Pitfalls met so far

- **Mid-line `//` comments.** A `//` note in the middle of a line silently removes the rest of the line: a crash, or a feature quietly switched off. Only use `/* */` mid-line. After editing, scan with a regex for `//` followed by `; const`, `} else`, `; return` and similar.
- **Pose stepping.** At 12 fps poses read as rigid. 20 fps keeps the retro feel without the jerk.
- **Character textures.** Crunched to 128 px they look rough; characters use 256 px (`CFG.retro.charTex`).
- **Asset list.** After changing `assets/models.js`, re-stamp the asset list (`node tools/stamp-assets.cjs`), or players keep a stale cached copy.
