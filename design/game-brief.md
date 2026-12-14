# Scared to Death — game design brief

13 Dec 2026 · Jonny

## Overview

Scared to Death is a quirky, darkly comic scaring simulator. You play a contract poltergeist for Death Incorporated, sent into homes to frighten the occupants to death before sunrise.

**The player character (Jonny, 2026-12-14):** Mortimer, a 400-year-old ghost brought out of retirement and put back to work. He is jaded and quirky: he has seen every scare there is, grumbles about the paperwork, and does the job anyway. The tutorial lines are his voice, Death Inc.'s memos are addressed to him, a recall notice opens contract 1, and he makes wry asides during play (all his lines: data/mortimer.json).

Each round is one house, one night and one or more victims. You use the house itself, a growing set of supernatural abilities and each victim's personal fears to push their fear to the limit. Every victim and house brings its own complication: a deaf victim ignores sounds, a devout one calls a priest, a ghost hunter sets traps. When a victim dies of fright, the Grim Reaper arrives and sends them up to heaven or down a trapdoor to hell, and you move on to the next contract.

| Item | Detail |
|---|---|
| Genre | Single-player scaring simulator, light strategy and puzzle |
| View | 3D top-down with a freely rotating 360° camera, in the style of The Sims |
| Tone | Funny and quirky, cartoon horror, never gory: deaths are comedic |
| Player | A poltergeist, unseen by most victims; moves freely through the house |
| Session | One round = one night, about 10–15 real minutes |
| Platform | PC first (mouse and keyboard, controller support later) |
| Suggested engine | Three.js, web based, to prototype. Godot 4 with GDScript: free, text-based scene and resource files that Claude Code can read and edit directly. Unity with C# is the alternative. |

## Design pillars

1. **Every victim is a puzzle:** Learning who they are and what scares them is the core skill.
2. **The house is your toolbox:** Almost everything can be moved, switched, slammed or possessed.
3. **Risk versus reward:** Bigger scares earn more energy but raise suspicion and draw threats.
4. **Always funny:** Victim reactions, Death Inc. paperwork and the Reaper's judgement keep the tone light.

## Round flow

A round is one night in one house: the player haunts until every required victim has been scared to death and judged, or until a lose condition ends the night.

Any one of the four lose conditions ends the round immediately, wherever the player is in the loop.

## Camera and controls

The camera works like The Sims: an orbiting camera over a cutaway house, controlled independently of the poltergeist.

### Camera

- Orbit 360° around a focus point; pitch between about 30° and 80° from horizontal.
- Zoom from a whole-house view down to a single room.
- Pan with keys or edge-scroll; double-click a room or victim to focus on it.
- Walls facing the camera fade or cut away automatically so the inside is always visible. Floors can be switched (ground floor, upstairs, attic, basement).

### Poltergeist movement

- The poltergeist floats through walls and floors. Click to move, or WASD relative to the camera.
- Moving is free, but the poltergeist must be within range of an object to use it (range grows with energy tier).

### Default controls (PC)

| Action | Input |
|---|---|
| Move poltergeist | Left-click on floor, or WASD |
| Rotate camera | Hold right mouse button and drag, or Q / E |
| Zoom | Mouse wheel |
| Change floor | Page Up / Page Down |
| Select object or victim | Left-click |
| Open ability wheel | Hold Space, or right-click an object |
| Speed up time between scares | Tab (disabled during witching hour) |
| Pause | Esc |

**Information views:** A toggleable "spirit sight" overlay highlights interactable objects, each victim's fear level, and threats such as holy water or ghost traps.

## Fear and scare mechanics

A victim dies of fright when their Fear reaches 100. The skill is building fear steadily without pushing them to flee or calling for help too soon.

### Victim meters

| Meter | Range | What it does |
|---|---|---|
| Fear | 0–100 | Reaching 100 = scared to death. Decays slowly while nothing happens. |
| Flight | 0–100 | Reaching 100 = the victim flees the house (round lost). Rises when a scare is much bigger than the victim's current fear, so jumping straight to a huge scare is risky. |
| Suspicion | 0–100, per house | How convinced the household is that the house is haunted. Thresholds trigger calls to a priest or ghost hunter (see Threats). |

**Fear states:** Calm (0–19), Uneasy (20–39), Scared (40–59), Terrified (60–79), Petrified (80–99). Each state changes animations, voice lines and behaviour: an uneasy victim checks noises, a terrified one hides or runs between rooms, a petrified one freezes, which is the moment for the final scare.

**Scare types:** Sound, Sight, Touch, Temperature, Smell and Illusion. Each ability belongs to one or more types.

### Scare value

```
fear gain = base × type modifier × fear match × freshness × combo × state modifier
```

- **Type modifier:** 0 if the victim is immune (deaf to Sound, blind to Sight), otherwise from their profile (for example 0.5 for a sceptic).
- **Fear match:** ×2 if the scare hits one of the victim's phobias (spiders, dolls, clowns, the dark).
- **Freshness:** Each repeat of the same scare on the same victim within a night halves its value, so players must vary their approach.
- **Combo:** Different scare types chained within 10 seconds add ×0.25 each, up to ×2.
- **State modifier:** Victims who are alone, in the dark or just woken take ×1.5.

**Flight check:** If a scare's fear gain is more than 30 points above what the victim's current state can handle, Flight rises by the excess. Flight decays over time and drops if the victim is comforted by another occupant.

**Victim AI:** Victims follow a nightly routine (dinner, TV, bath, bed). Scares interrupt the routine with reactions: investigate, call out, turn on lights, gather with others, hide, phone for help, or run for the door.

## Energy and the night clock

Energy is the poltergeist's only resource: scaring earns it, abilities spend it, and the hour of the night changes how fast it comes in.

### Energy rules

- Energy gained per scare = fear gain × the current hour's multiplier.
- Total energy earned in the night (not current energy) sets the power tier, which unlocks stronger abilities. Spending energy never lowers your tier.
- Current energy is spent to use abilities. Each round starts with 20 energy and tier 1.
- A small passive trickle (1 energy every 10 seconds) prevents players getting stuck with nothing to do.

### The night clock

Each round runs from 9:00 pm to 6:00 am in game time. By default one game hour lasts 80 real seconds, so a full night is 12 real minutes (tunable per level). At 6:00 am the sun rises and the round is lost.

| Game time | Period | Energy multiplier |
|---|---|---|
| 9:00 pm – midnight | Evening | ×1 |
| Midnight – 3:00 am | Dead of night | ×1.5 |
| 3:00 am – 4:00 am | Witching hour | ×2 |
| 4:00 am – 5:00 am | Small hours | ×1.5 |
| 5:00 am – 6:00 am | Approaching dawn | ×0.5 |

**Witching hour:** The HUD, lighting and music change when it begins: candles flicker, the clock chimes and the house takes on a colour shift. Ability costs drop by 25% during this hour, and time can't be sped up. It's the natural moment for the final scare, but waiting for it risks victims calming down or calling for help.

**Victim sleep:** Victims go to bed at times set by their routines. Sleeping victims take no fear from Sight, but waking them with a scare gives the ×1.5 "just woken" bonus.

## Abilities

Abilities unlock in five power tiers by total energy earned in the night, from small nudges up to a full haunted house. All values are starting points for balancing.

| Tier | Unlocks at (total energy earned) | Theme |
|---|---|---|
| 1. Flicker | 0 | Small, deniable disturbances |
| 2. Rattle | 100 | Clear signs that something is wrong |
| 3. Poltergeist | 250 | Objects move on their own |
| 4. Manifestation | 500 | The ghost shows itself |
| 5. Haunted house | 900 | The whole house turns on its occupants |

| Ability | Tier | Scare type | Cost | Base fear | Suspicion | Effect |
|---|---|---|---|---|---|---|
| Flicker lights | 1 | Sight | 5 | 4 | +2 | Lights in one room flicker for 3 seconds |
| Knock | 1 | Sound | 5 | 4 | +2 | Three knocks on a wall or door |
| Cold spot | 1 | Temperature | 8 | 5 | +1 | A chill in one spot; victims shiver and breath fogs |
| Nudge | 1 | Sight | 6 | 5 | +3 | Telekinesis: slide or tip over a small object |
| Whisper | 2 | Sound | 12 | 8 | +4 | A faint voice says the victim's name |
| Slam | 2 | Sound, Sight | 15 | 10 | +6 | Slam a door, cupboard or window |
| Appliance possession | 2 | Sound, Sight | 15 | 10 | +5 | TV, radio, blender or toys switch on by themselves |
| Foul smell | 2 | Smell | 10 | 7 | +3 | A rotting smell fills a room |
| Throw | 3 | Sight, Touch | 25 | 15 | +8 | Hurl a small object across the room |
| Levitate furniture | 3 | Sight | 30 | 18 | +10 | Lift a chair, table or bed into the air |
| Writing on the wall | 3 | Sight | 25 | 16 | +8 | A message appears on a mirror or wall |
| Phantom touch | 3 | Touch | 20 | 14 | +6 | A cold hand on the shoulder or a tug on the bedsheets |
| Apparition | 4 | Sight | 45 | 25 | +15 | The poltergeist briefly appears in full view |
| Phobia illusion | 4 | Illusion | 50 | 22 (×2 fear match) | +12 | Conjure the victim's phobia: spiders, clowns, dolls |
| Possess object | 4 | Sight, Sound | 40 | 20 | +12 | Control an object for 15 seconds: a rocking chair, a doll that walks |
| Haunted house | 5 | All | 100 | 40 | +30 | Every room activates at once for 10 seconds: lights, doors, furniture, screams |
| Nightmare | 5 | Illusion | 80 | 35 | +20 | Trap a sleeping victim in a nightmare; they wake Petrified |

**Range:** Abilities work within 4 m of the poltergeist at tier 1, rising by 2 m per tier.

**Cooldowns:** Each ability has a short cooldown (3–30 seconds, longer for bigger abilities) so players mix abilities rather than spamming the cheapest.

## Victims

Every victim is built from a data profile, so new victims can be added without new code: a base personality, phobias, and one or more traits that change the rules.

### Profile fields

- **Name, age, bio:** A short, funny Death Inc. case file shown before the round.
- **Resolve:** How hard they are to scare (fear gain multiplier, 0.5–1.5).
- **Phobias:** One to three fears that give the ×2 fear match.
- **Immunities and sensitivities:** Per scare type multipliers (for example Sound 0 for a deaf victim).
- **Traits:** Rule changers (table below).
- **Routine:** A schedule of activities and rooms for the night.
- **Karma:** A hidden score from their bio and behaviour that the Reaper uses for judgement.

Phobias and traits start hidden. The player discovers them by reading the case file, inspecting the house (a clown poster, a Bible on the nightstand, ghost-hunting gear in the garage) and watching reactions. Discovered information is added to the victim's card.

### Traits

| Trait | Effect | How to counter it |
|---|---|---|
| Deaf | Sound scares do nothing | Use Sight, Touch, Temperature and Smell |
| Blind | Sight scares do nothing; other senses ×1.25 | Sound and Touch |
| Devout | Calls a priest when Suspicion reaches 40; prays to cut fear gain by half for 20 seconds | Scare them before Suspicion builds, or keep scares subtle until the end |
| Ghost hunter | Brings EMF meters, cameras and a spirit trap; hunts the poltergeist | Avoid detected zones, use decoys, break their equipment |
| Sceptic | Fear gain ×0.5 until they witness a tier 3+ ability, then ×1.5 | Hold back, then land one undeniable scare |
| Scaredy-cat | Fear gain ×1.5 but Flight rises twice as fast | Build fear slowly |
| Heavy sleeper | Hard to wake; Touch needed to wake them | Phantom touch or Nightmare |
| Headphones | Ignores Sound while gaming or listening to music | Cut the power or possess their device |
| Has pets | The cat or dog senses the poltergeist and barks or growls, raising Suspicion; a frightened cat or dog makes its owner more afraid | Avoid the pet, or use it as an alarm that frightens the owner |
| Night-light | Won't stay in dark rooms; the dark bonus doesn't apply | Break bulbs or cut the power |
| Medium | Can see the poltergeist; sometimes tries to talk instead of panic | Win them over with illusions, or ignore them and target others |

**Multiple victims:** Some contracts have a household. Occupants comfort each other (reducing Flight), share Suspicion and may only need some of them scared to death (shown in the contract).

## Threats and lose conditions

The round is lost the moment any one of four things happens: the poltergeist is exorcised, the poltergeist is trapped, a required victim flees, or the sun rises.

### 1. Exorcised by a priest

- Triggered when a devout victim's Suspicion threshold is reached, or any household's Suspicion hits 80.
- The priest arrives after a phone call and a travel delay (about 1 game hour), then blesses rooms one at a time.
- A blessed room is sealed: the poltergeist can't enter or use abilities in it.
- The priest then performs the rite in the room where the poltergeist is. An Exorcism bar fills while the poltergeist stays within range. If it fills, the round is lost.
- Counters: keep moving, scare the priest (priests have high Resolve but can flee), knock the holy water out of their hands, or finish the contract before they arrive.

### 2. Caught by a ghost hunter

- Ghost hunter victims, or hunters called when Suspicion hits 60, carry an EMF meter, night-vision cameras and a spirit trap.
- EMF meters and cameras reveal the poltergeist's position when it uses abilities nearby.
- The hunter sets the spirit trap in a room. If the poltergeist is inside the trap's radius when it activates, a capture mini-game starts: escape by mashing a key within 3 seconds. Failing loses the round.
- Counters: possess and break equipment, lure the hunter away with decoy scares, or scare the hunter, who is overconfident and takes extra fear when their gear fails.

### 3. Victims flee the house

- A victim whose Flight reaches 100 runs for the nearest exit. The player has a short window to stop them, such as slamming and locking the door or blocking it with furniture.
- If a victim the contract requires leaves the house, the round is lost.

### 4. Daybreak

- At 6:00 am the sun rises. The poltergeist is pulled back to Death Inc. and the contract fails.
- A warning plays at 5:00 am, and the HUD clock pulses red in the final 15 game minutes.

**After a loss:** A Death Inc. performance review screen shows what went wrong, with a funny note from management, then offers to retry the contract.

## Win and judgement

A contract is complete when every required victim is scared to death before 6:00 am.

### Death scene

1. The final scare pushes Fear to 100. Time slows, and the victim performs a comedic, non-gory death reaction, such as hair turning white, a cartoon leap, then collapsing.
2. Their ghost sits up out of the body, confused.
3. The Grim Reaper appears with a puff of smoke, checks a clipboard and judges them using their hidden Karma.
4. **Heaven:** A beam of light, harp music, and the ghost floats up through the ceiling. **Hell:** A trapdoor opens under them, with flames and a sad trombone, and they drop through.
5. The Reaper gives a short one-liner about the victim, then the game resumes if other victims remain.

**Karma:** Set by the victim's profile (case file deeds, such as "returns shopping trolleys" or "steals from the office fridge"). Optional twist: a few in-round actions can shift it, so a victim who blames their partner for the noises loses Karma.

### Scoring and rewards

- **Base pay:** Fixed per contract, in "soul credits".
- **Style bonus:** Points for variety, combos, phobia hits and the final scare's size.
- **Speed bonus:** Finishing earlier in the night pays more.
- **Subtlety bonus:** Finishing with low Suspicion pays more.
- **Star rating:** 1–3 stars per contract based on total score.
- Soul credits buy permanent upgrades between contracts: lower ability costs, longer range, new abilities and cosmetic ghost outfits.

## Houses and levels

Each contract pairs a house with a set of victims. Houses are built from reusable rooms and tagged interactable objects so new levels are mostly data.

**Interactable objects:** Each object declares which abilities can affect it and how, for example:

| Object | Abilities that work on it |
|---|---|
| Light switch, lamp | Flicker lights, possess |
| Door, window, cupboard | Knock, slam, lock |
| TV, radio, blender, toy | Appliance possession |
| Chair, table, bed | Nudge, levitate, possess (rocking chair) |
| Mirror, wall | Writing on the wall, apparition |
| Fuse box | Cut power to the whole house (tier 3) |
| Toys, portrait | Possess: eyes follow, toys walk and move |

**House features:** Hazards and opportunities such as a creaky staircase, a basement with no light, a fuse box, a phone line (cut it to stop calls for a priest), and an attic for hiding.

### Campaign outline (example)

| Contract | House | Victims | New idea introduced |
|---|---|---|---|
| 1 | Small flat | A nervous accountant | Basic scares, fear meter, night clock |
| 2 | Suburban bungalow | A deaf retiree | Immunities, finding clues |
| 3 | Family home | A couple with a dog | Multiple victims, comfort, the dog |
| 4 | Country cottage | A devout grandmother | Suspicion, the priest |
| 5 | Old manor | A ghost-hunting influencer | EMF, cameras, spirit trap |
| 6 | Student house | Four students, one sceptic | Households, sceptic trait |
| 7 | Lighthouse | A medium and her husband | Mixed traits, end of act one |

Later acts remix traits and houses, and introduce contracts with twists, such as "scare only the husband" or "no abilities above tier 3".

**Act two, "Under New Management" (built 2026-12-14):** Eternal Holdings buys Death Inc., and every contract carries a client requirement. Contracts 8 to 12: Just the Husband (spare the wife), Budget Cuts (tier 3 at most), Quiet Hours (no sound scares), An Unfortunate Accident (death only in the kitchen), The Audit (each power twice at most). The auditor, Prudence Vale, is the last victim: she booked it herself and becomes Mortimer's line manager. Details and balance: design/balance/acts-two-and-three-2026-12-14.md.

**Act three, "Performance Improvement Plan" (built 2026-12-14):** Prudence, now Mortimer's dead line manager, puts him on a PIP of five contracts with mixed requirements: Two for One (both by 4 am), The Night Shift (nothing she can see), The Lodger (spare the landlord, only in the lodger's room), The Smart Home (silent, each power four times), The Exit Interview (Mortimer's descendant, in the library where Mortimer died, by 4 am, tier 4 at most). Mortimer passes; his retirement request is "filed", and his descendant becomes his trainee.

## Technical plan for Claude Code

Build in Three.js for web play. Keep all tuning numbers in data files, and grow the game milestone by milestone, with a playable build at the end of each one.

### Core systems

- **GameManager:** Round state (briefing, playing, death scene, won, lost), contract loading, scene changes.
- **NightClock:** Game time, hour multipliers, witching hour events, daybreak signal.
- **EnergySystem:** Current energy, total earned, power tier, cost reductions.
- **AbilitySystem:** Loads ability definitions, checks range, cost, cooldown and target validity, then applies effects.
- **ScareResolver:** Applies the fear formula, freshness, combos, Flight and Suspicion changes.
- **Victim:** Meters, profile, routine scheduler and a state machine for behaviour (routine, investigate, comfort, hide, call for help, flee, dead).
- **Threat NPCs:** Priest and ghost hunter controllers, blessed rooms, EMF detection, spirit trap.
- **Interactable:** A component on any object listing the abilities it accepts and the animations to play.
- **CameraRig:** Orbit, zoom, pan, floor switching and wall cutaway.
- **UI:** HUD (clock, energy, tier, victim cards), ability wheel, case files, results and judgement screens.

### Suggested project layout

```
scared-to-death/
  project.godot
  data/
    abilities.json
    traits.json
    victims/          one JSON file per victim
    contracts/        one JSON file per contract
  scenes/
    houses/           one scene per house
    actors/           poltergeist, victim, priest, ghost_hunter, reaper
    ui/
  scripts/
    core/             game_manager, night_clock, energy_system
    scares/           ability_system, scare_resolver, abilities/
    ai/               victim_brain, routine, priest, ghost_hunter
    world/            interactable, room, camera_rig
  tests/              unit tests for the fear formula, energy and clock
```

### Example victim file

```json
{
  "id": "doris_pemberton",
  "name": "Doris Pemberton",
  "age": 78,
  "bio": "Retired church organist. Has never missed a Sunday. Secretly cheats at bingo.",
  "resolve": 1.1,
  "phobias": ["dolls", "the_dark"],
  "type_modifiers": { "sound": 0.0 },
  "traits": ["deaf", "devout"],
  "karma": 4,
  "routine": [
    { "time": "21:00", "activity": "knit", "room": "living_room" },
    { "time": "22:30", "activity": "pray", "room": "bedroom" },
    { "time": "23:00", "activity": "sleep", "room": "bedroom" }
  ]
}
```

### Implementation notes

- Use navigation meshes for victim and NPC pathfinding.
- Drive victim behaviour with a state machine, using a simple priority score to pick the next reaction.
- Communicate between systems with signals (scare_landed, fear_changed, tier_unlocked, suspicion_threshold, victim_died, round_lost) to keep systems decoupled.
- Use placeholder capsules and boxes until milestone 5; art comes last.
- Write unit tests (for example with the GUT add-on) for the fear formula, energy tiers and night clock.

### Milestones

1. **Camera and house:** One grey-box house with cutaway walls, orbit camera and a moving poltergeist.
2. **One victim, three scares:** Fear meter, routine, flicker, knock and nudge, death when Fear reaches 100.
3. **Energy and clock:** Night clock, multipliers, witching hour, tiers 1–3, daybreak loss.
4. **Traits and Flight:** Profiles from JSON, phobias, immunities, Flight and fleeing.
5. **Threats:** Suspicion, priest and exorcism, ghost hunter and spirit trap.
6. **Judgement and flow:** Reaper scene, heaven or hell, scoring, results screen, next contract.
7. **Content and art:** First seven contracts, tiers 4–5, final art, audio and polish.

**How to brief Claude Code:** Share this document, ask it to scaffold the project layout and complete milestone 1 only, then playtest before moving on. Ask it to keep every number from the Abilities, Energy and Fear sections in the data files, not in code.

## Open questions

- [ ] Engine: Three.js (suggested) or Godot?
- [ ] Platforms: PC only, or console or mobile later?
- [ ] Should the player see exact meter numbers, or only fear states and reactions?
- [ ] Can in-round actions change a victim's Karma, or is judgement fixed by the case file?
- [ ] Are upgrades between contracts permanent, or is each contract self-contained?
- [ ] Art style: stylised cartoon (suggested, fits the tone) or something else?
