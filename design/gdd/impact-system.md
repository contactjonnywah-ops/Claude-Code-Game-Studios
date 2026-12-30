# Impact System

Code: `src/impact/`. Data: `data/impact_materials.json`. Test bench and editor: `src/bench/`, `src/main.ts`.

## Overview

The game reports that two things have touched. The impact system looks up what each is made of and
produces the sound, the particles and the surface mark that fit. Any pair works without being
written by hand; a pair that matters can be tuned.

## Player Fantasy

Things feel like what they are made of. Steel rings and sparks, concrete thuds and crumbles, and a
harder blow is plainly a harder blow.

## Detailed Rules

1. A **material** says what a thing is made of: hardness, brittleness, sparks, sound, debris, mark.
2. An **object** is a material with a form: size, how freely it rings, heft, and its widest flat face.
   A sword and a hammer are both metal; the sword rings (`ring` 1) and the hammer does not (0.1).
3. Both objects sound at once, each in proportion to how freely it rings. What does not ring thumps.
4. The softer side cushions both: a rubber mallet makes even steel sound dull.
5. Each side sheds its own debris. The softer or more brittle side sheds most.
6. Sparks need a sparking material against something at least `spark_min_hardness` hard.
7. The side that wears more takes the mark; a tie marks `b`.
8. An **override** names two ids and replaces only the values it lists. Ids may be materials or
   objects; an override naming an object beats one naming its material.
9. A slide is reported every frame. It grinds, throws particles by the second and leaves a trail,
   and ends by itself `scrape_release_seconds` after the reports stop. Overrides do not apply to it.

## Formulas

`mix(a, b, t) = a + (b - a) * t`. `clamp` limits to 0..1. Keys in `code` are in the data file.

| Name | Formula | Range |
|---|---|---|
| Speed `v` | `hypot(normal speed, slide speed * graze_weight)` | m/s |
| Strength `s` | `clamp((v - min_speed) / (full_speed - min_speed)) ^ strength_curve` | 0..1 |
| Wear of `i` by `j` | `clamp(0.7 * brittleness_i + max(0, hardness_j - hardness_i + 0.15))` | 0..1 |
| Spark share | larger of `sparks_i * clamp((hardness_j - spark_min_hardness) / (0.9 - spark_min_hardness))` | 0..1 |
| Freedom `F_i` | `ring_i * ring_seconds_i / (ring_seconds_i + 0.3)` | 0..1 |
| Voice level `i` | `max(F) * F_i / (F_a + F_b)` | 0..1 |
| Thump level | `(1 - max(F)) * mix(0.4, 1, heaviest heft)` | 0..1 |
| Thump pitch | `mix(230, 92, heaviest heft)` | Hz |
| Voice pitch | `pitch * sqrt(0.3 / size)` | 30..8000 Hz |
| Voice ring time | `ring_seconds * ring * mix(0.3, 1, softer hardness)` | s, 0.02 or more |
| Voice brightness | `brightness * mix(0.35, 1, softer hardness) * mix(0.6, 1, s)` | 0..1 |
| Debris count | `debris_per_hit * amount * wear * s` (dust and sparks likewise) | particles |
| Mark | shown when `wear * s >= mark_threshold`; size `min(face, mark size * mix(0.45, 1, s))` | m |
| Scrape intensity | `clamp((slide - scrape_min_speed) / (scrape_full_speed - scrape_min_speed)) * pressure` | 0..1 |

**Example, hammer on concrete at 6 m/s.** `s = (5.7 / 9.7) ^ 0.8 = 0.65`. Concrete's wear is
`0.7 * 0.6 + (0.9 - 0.65 + 0.15) = 0.82`; the hammer's is 0.04. Chips: `26 * 0.8 * 0.82 * 0.65 = 11`.
Concrete (0.65) is below `spark_min_hardness` (0.7), so there are no sparks. Freedom is about 0.08 on
each side, so the thump, at 0.92, carries the sound.

## Edge Cases

| Case | What happens |
|---|---|
| Speed at or below `min_speed` | Nothing; `hit()` returns null |
| Speed above `full_speed` | Same as full strength |
| Normal points the wrong way | It is turned so that `a` moves into the surface |
| Point, normal or velocity is not finite, or the normal is zero | Ignored, with one console warning |
| An id the library does not have | Ignored, with one console warning per id |
| A bare material id, such as `'metal'` | Treated as a medium-sized object of that material |
| The same pair again within `repeat_seconds` | Ignored, unless over 1.5 times as strong |
| Too many particles | New ones past `max_particles` are not made |
| Too many marks or sounds | The oldest makes way |
| Too many scrapes | Those past `max_scrapes` are silent, but still throw particles |
| No sound yet, before the player's first click or key | Particles and marks still appear |
| A marked object is moved | Its marks move with it |
| A library file with mistakes | Refused, with every mistake and its place listed |

## Dependencies

- **three.js 0.186** draws the particles and marks. **Web Audio** plays the sound.
- **No physics engine.** The game reports contacts from whatever finds them:

```ts
const impacts = new ImpactSystem({ scene, library: parseLibrary(json), floorY: 0 });
sword.userData.impact = 'sword';                 // an id from the data file
impacts.attachAudio(context, context.destination); // after the player's first click or key
impacts.hit({ a: sword, b: anvil, point, normal, velocity });    // when a contact begins
impacts.scrape({ a: sword, b: anvil, point, normal, velocity }); // every frame it slides
impacts.update(dt, camera);                      // once a frame
```

`velocity` is `a`'s as seen from `b`, in metres a second; all of it is in world space. Put a soft
limiter (`softLimit` in `src/main.ts`) before the speakers. Do not use a `DynamicsCompressorNode`:
in Chrome it swallows the first hit.

## Tuning Knobs

`FIELDS` in `src/impact/library.ts` holds the safe range of every value, and the editor's sliders
read it. Those that change the most:

| Knob | Affects |
|---|---|
| `hardness`, `brittleness` | Who sheds debris, who is marked, how dull the hit is |
| `sound.ring_seconds`, object `ring` | Clang or thud |
| `sound.pitch`, `sound.brightness`, `sound.overtones` | The material's character; uneven overtones sound metallic |
| `sound.scatter` | Bits heard landing after the hit |
| `full_speed`, `strength_curve` | How hard a blow must be to feel hard |
| `sparks_per_hit`, `debris_per_hit`, `dust_per_hit` | How messy every hit is |
| `max_particles`, `max_marks`, `max_voices`, `max_scrapes` | The most a pile-up can cost |

## Acceptance Criteria

Each is checked by a test in `tests/`, unless noted.

- Sword on sword at 6 m/s rings for over 0.6 s, throws 3 to 20 sparks and nothing else, and scratches.
- Hammer on concrete at 6 m/s is over within 0.45 s with its energy centred below 300 Hz, throws chips
  and dust in the concrete's colour and no sparks, and dents the concrete.
- Every pair of objects in the library gives a finite result that does not clip and ends in silence.
- The first hit after sound starts is as loud as the next.
- A scrape stops by itself, and leaves a trail.
- Under continuous strikes, the particle, mark and sound caps hold.
- An edit changes the next hit, and survives saving and loading.
- **By ear, not tested:** each material is recognisable with eyes closed.
