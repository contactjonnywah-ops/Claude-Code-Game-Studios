# Game Brief: Brood (working title)

## In your words

After setup: build it in three.js, as 3D with a top-down camera (2026-12-12).

<!-- Source: the concept doc "Brood — game concept (working title)", 2026-12-12, https://claude.ai/artifact/ARPw3ENm5r1YQ3keP6DpCE. Copied in full; the core-loop diagram is an embedded drawing in the doc and is not reproduced here. -->

### Pitch

**Hook:** Stranded alone on an alien world, you build a home from the wreckage and raise a workforce of creatures you designed yourself.

Brood is a top-down 2D survival-building game. You crash-land on an uncharted planet, gather and mine to survive, and grow an escape pod into a sprawling, self-sufficient colony. Along the way you collect alien microbes and ancient relics, splice their traits into embryos, and raise the creatures that hatch. They become your workforce: optional, but they make the work faster, reach new places and make the colony feel alive.

| Item | Detail |
| --- | --- |
| Genre | Survival-building with automation and creature raising |
| Tone | Relaxed, clever, lightly funny; science fiction, no fantasy |
| Platforms | PC first, mobile second |
| Team | Solo developer |
| Inspirations | Satisfactory (building, production), Minecraft (gathering, open play), Age of Empires (outposts, a growing workforce) |

**USP:** Survival-building games are common. Few give you a workforce you designed, incubated, named and raised yourself. Every creature is one of a kind, and the bond with each one is the emotional core that sets Brood apart.

### Core loop

The player explores to gather, builds to grow the colony, and the bigger colony opens new places to explore.

*(Diagram in the doc: core loop · building loop plus optional creature loop.)*

Samples and relics found while exploring feed the optional creature loop; the creatures it produces make building faster and push the colony further.

### Building and expansion

Building is the backbone of progression: every milestone can be reached by the player alone, with tools and machines.

**Tech tiers**

| Tier | Focus | Example builds |
| --- | --- | --- |
| 1. Crash site | Stay alive | Repaired pod, oxygen scrubber, water condenser, hand tools |
| 2. Shelter | Self-sufficiency | Habitat modules, greenhouse, generator, basic smelter |
| 3. Workshop | Early automation | Drills, conveyors, storage, refinery, first gene lab |
| 4. Colony | Scale and reach | Outposts, power grid, vehicles or rail, incubator wing |
| 5. Haven | A true home | Sealed biodome, advanced labs, relic archive, creature sanctuary |

**Biomes:** Each biome gates new resources and needs new tech to survive in. Example set: crash plains, fungal lowlands, crystal caves, thermal vents, toxic marsh, ancient ruins.

**Expansion:** Remote resources need outposts and supply routes. The colony grows outward across the map, so progress is visible at a glance.

**Habitability:** A simple habitability meter (air, water, warmth, food) rises as you build. Higher levels unlock comfort features and larger creatures.

### Creatures

Creatures make progress faster, reach places the player can't, and make the colony feel alive, but the game can be finished without them.

**Gene splicing**

- Microbe samples and relics each hold traits, such as heat-resistant, eats iron, bioluminescent, strong back or fast.
- At the gene lab, the player combines up to three traits into an embryo recipe.
- Traits interact: some combine into bonuses, and some cause harmless, funny side effects, like a digger that is afraid of the dark. Discovering combinations is the puzzle.
- A creature catalogue records every recipe found, giving collectors a long-term goal.

**Lifecycle**

1. **Design:** Choose traits and a body plan.
2. **Incubate:** Temperature, nutrients and attention during incubation shift stats and looks, so no two hatchlings are identical.
3. **Hatch and name:** Each creature gets a name, an appearance and one personality quirk, such as lazy, curious, greedy or brave.
4. **Raise:** Young creatures follow the player and learn jobs by watching them work.
5. **Work:** Adults take roles in the colony.
6. **Retire:** Older creatures become mentors that speed up training for newborns, or live in the sanctuary.

**Roles**

| Role | Helps with |
| --- | --- |
| Digger | Mining ore and clearing rock |
| Hauler | Carrying goods between outposts |
| Tender | Farming and greenhouse care |
| Scout | Reaching hazardous areas and finding relics |
| Glowkeeper | Light and low-level power |
| Purifier | Cleaning toxic air or water to expand habitable land |

**Bonding:** Time spent together raises a bond level. Bonded creatures work better, join expeditions and form friendships with each other.

**No permanent death:** Hurt, tired or unhappy creatures return home to recover. Attachment never turns into loss, which keeps the tone relaxed.

### Exploration and relics

Exploring feeds both halves of the game: raw materials for building, and samples and relics for creatures.

- **Gathering:** Mine ore, harvest alien plants, collect water and ice, salvage wreckage.
- **Microbe samples:** Scraped from rocks, pools and plants. Each biome has its own trait pool.
- **Relics:** Rare finds in ruins and deep caves. Each unlocks new traits, a blueprint or a fragment of story.
- **Signal trails:** Faint relic signals act as treasure maps, leading to buried vaults behind small environmental puzzles such as rerouting water, powering a door or sending a creature through a narrow tunnel.

**Story through relics:** The relics hold the genetic records of an extinct civilisation that once engineered life on this planet. Piece by piece, the player learns what happened to them, and why the planet is so good at growing new life. The story stays optional and light, told through relic logs rather than cutscenes.

### Session design and replayability

Every session, short or long, should end with something visibly better than when it started.

| Session | Length | Typical goals |
| --- | --- | --- |
| Short | 5–15 min | One expedition, one splicing experiment, hatch an egg, fix one production line |
| Medium | 30–60 min | Build a new module, set up an outpost, raise a creature to adulthood |
| Long | 1–3 hours | Push into a new biome, follow a relic trail, redesign the colony |

**Short-session support:** The colony keeps running while the player is away, within limits, so there is always something to collect and someone to greet on return. Autosave at every meaningful action.

**Replayability:**

- A new generated planet on each playthrough, with different biome layouts, resource spots and native microbes, so the best creature recipes differ each time.
- Planet types with their own rules, such as a frozen world, a tidally locked world or a world with long nights.
- Seeded challenge planets that can be shared with friends.
- A creature catalogue and relic archive that carry across playthroughs, giving long-term collection goals.

### Art direction and solo scope

A tight top-down 2D style keeps Brood achievable for one person and readable on both a monitor and a phone.

- **Style:** Top-down pixel art or clean vector, with a soft, saturated alien palette. The colony starts drab and grey, and gains colour as it grows.
- **Modular creatures:** Build creatures from interchangeable parts (body, head, legs, tail, pattern, colour) so a small set of art produces thousands of combinations. Traits map to visible parts, so players can read a creature at a glance.
- **Tile-based world:** Biomes built from tile sets plus a few hand-placed landmarks per biome.
- **Controls:** Point-and-click building and job assignment work with mouse and touch. Movement uses WASD or a controller on PC and tap-to-move on mobile.
- **Engine:** Godot or Unity both suit 2D and export to PC and mobile.

**Scope rules**

- Launch with 3 biomes, about 20 traits and 6 roles; add more after launch.
- No combat at launch. Hazards come from the environment, such as storms, cold nights and toxic zones.
- Single-player only. Co-op is a post-launch stretch goal.
- Build PC first; adapt the interface for mobile once the core loop is proven.

### Solo build order

Prove the fun of each half before adding content: building first, then creatures, then the two together.

1. **Prototype the building loop:** Moving, gathering, crafting, placing one machine and one conveyor in a single grey-box biome. Goal: placing and connecting machines feels satisfying.
2. **Prototype the creature loop:** One gene lab, five traits, incubation, hatching, one job (digger). Goal: hatching a creature and watching it work makes you smile.
3. **Vertical slice:** One fully arted biome, tiers 1–3, about 10 traits, 3 roles, one relic trail. Use it for playtests, a trailer and a Steam page.
4. **Content pass:** Three biomes, tiers 1–5, about 20 traits, 6 roles, relic story, sanctuary.
5. **Polish and early access:** Balancing, onboarding, save system, accessibility options. Launch on PC in early access and grow the wishlist community.
6. **Mobile port and updates:** Touch interface, performance tuning, then new biomes, planet types and traits as updates.

### Risks, competitors and open questions

The biggest risk is looking like another alien survival game, so every trailer and screenshot should lead with the creatures.

**Closest competitors**

| Game | Overlap | How Brood differs |
| --- | --- | --- |
| The Planet Crafter | Alien survival, terraforming, bacteria and a DNA machine | Its DNA Manipulator mainly makes engineered tree seeds ([guide](https://progameguides.com/?p=805030)); Brood's genetics create individual, named creatures |
| Satisfactory | Building and automation | 2D, smaller scale, living workers instead of only machines |
| Astroneer, Subnautica | Exploring and surviving on an alien world | Colony-building and creature raising are the focus |

**Risks**

- **Two systems, one developer:** Building and creatures could each become a full game. Keep both small at first and cut content before cutting polish.
- **Optional creatures get ignored:** If players can finish without creatures, some won't use them. Make the first hatch an early, guided moment and make creatures clearly faster.
- **Mobile performance:** Many creatures working at once can be heavy. Cap active creatures per area and simulate distant areas in a simpler way.

**Open questions**

- [ ] Final title: Brood is a working name.
- [ ] Is there any combat, or only environmental hazards?
- [ ] How much does the colony progress while the player is away?
- [ ] Pixel art or clean vector style?

### Answers for the first build (2026-12-12)

1. Danger: Cold until you find a heat source.
2. Stakes: You black out and wake up at the pod and go back for your stuff.
3. Feel: Gentle and slow at first. It gets with high progression.
4. Goal: Repair the crashed pod and life support systems.
5. How hard: Dusk should arrive on minute 10. The squeeze depends on game difficulty.
6. Slice or test: Slice

After play: I need mobile controls for testing
After play: The game world doesn't load

---

**Pitch:** Stranded alone on an alien world, you build a home from the wreckage and raise a workforce of creatures you designed yourself.

**Genre:** Survival-building with automation (this slice: survival-crafting + factory-automation; creatures later)

**Controls:** WASD to move · hold left-click on a rock or plant to mine it · Tab crafting · B build menu · click to place, R to rotate, drag to lay conveyor belts · right-click picks a building up for a full refund · scroll to zoom. *(inferred (strong))* On touch: drag at the lower left to move, hold Mine for the nearest rock in reach, Use, Build, Craft, Rotate and Pick up buttons, tap the ground to place, drag to lay belts, plus and minus to zoom.

**Question:** Does going from mining by hand to a small line of machines that repairs the pod feel satisfying?

**Hooks:** For this slice, hand work turning into machine work. Later, the creatures you design yourself.

**Intent:** soft or no failure *(you said: black out, wake at the pod)* · payoff builds *(you said: the colony gains colour as it grows)* · gentle at first, harder with progression *(you said)*

**Leads:** survival-crafting leads needs, the night and blackout; factory-automation leads machines, belts and the signs that show a jam.

## Look and references
- Mood: a quiet alien dawn on the crash plains; the site starts grey and cold, and each repaired system brings warmth and colour back. *(guessed)*
- Camera and scale: low-poly 3D under an angled top-down camera, about 55 degrees, following the player, scroll to zoom.
- Shapes: soft, rounded alien rocks and plants; the pod and the machines hard-edged and angular, so what you built stands out. *(guessed)*
- Palette: dusty violet-grey ground, rust-orange iron ore, teal crystal, amber glow for warmth and heat, blue frost for cold creeping in at the screen edges; cool shadows, warm lights. *(guessed)*
- Signature: a ring of amber light around every heat source that melts the frost inside it; at night it is the only safe-looking place. *(guessed)*
- References: Satisfactory (machines and belts), Valheim (low-poly meshes with soft volumetric light), Minecraft (gathering by hand).
- Every figure drawn as a model: no emoji, no plain circles.
- View: 3D · Camera: angled top-down, about 55 degrees, following the player.

## First minute
You wake beside the smoking pod on a cold violet plain; frost creeps in at the screen edges and the warmth bar is falling. A dim amber glow nearby is a thermal vent: standing in its ring refills warmth, so the first lesson is cold until you find a heat source. You mine rust ore from a rock, each hit chipping it and flinging ore to you, craft a drill and place it on the ore patch, and it keeps mining by itself. You lay a conveyor from the drill to a smelter, and the first ore rides the belt in and comes out a metal plate. *(guessed)*

## Challenge
Warmth falls away from heat, and air falls slowly until the air scrubber is repaired. Dusk arrives at minute 10 *(you said)*, and night drains warmth faster, so a fuelled heater or a vent must be close. How hard the squeeze is depends on the difficulty setting *(you said)*: Easy, Normal or Hard set the drain rates and the night length, Normal the default *(provisional)*. Out of warmth or air, you black out, drop what you carried where you fell, and wake at the pod; the dropped stack is marked to go back for *(you said)*.

## Core loop
- Mine ore and crystal by hand, then hand the mining over to drills.
- Carry or convey it to smelters: ore becomes plates, crystal becomes glass.
- Feed parts into the pod's systems; each repair gives back warmth, air or room, so the next trip out is longer and safer.
- Run out of warmth or air: black out, wake at the pod, go back for your things.

## Goal & fail state
- Win: repair the crashed pod and its life support *(you said)*: Hull 20 metal plates, Air scrubber 10 glass, Heater 10 plates and 5 glass *(guessed)*. All three repaired, the pod lights up and the slice ends.
- No game over: a blackout costs time and what you carried.

## Features
- [x] Move, and mine ore and crystal by hand with a felt, visible impact
- [x] Warmth and air shown near the player; the thermal vent and the heater are heat sources
- [x] A day and night cycle with dusk at minute 10, and a difficulty setting
- [x] Crafting tools and buildings, with greyed recipes showing what is missing
- [x] Drills, smelters and conveyor belts that snap to a grid, with a ghost that shows cost and in and out sides
- [x] Items visible on the belts, and a sign on a machine that is starved or blocked
- [x] Three pod systems to repair (hull, air scrubber, heater), each visibly improving the site
- [x] Blackout: drop your things, wake at the pod, find your stack again
- [x] Touch controls for testing on a phone or tablet

## Your systems
- building and tech tiers · in the slice
- conveyors and automation · in the slice
- gathering and mining · in the slice
- habitability meter · thin stand-in
- difficulty setting · in the slice
- touch controls · in the slice
- gene splicing · later
- incubation and hatching · later
- creature roles and jobs · later
- bonding · later
- outposts and expansion · later
- relics, signal trails and relic story · later
- generated planets · later
- offline progress · later

## Keep
-

## Avoid
- Combat at launch: hazards come from the environment instead.
- Permanent creature death.
- Fantasy: science fiction only.
- Cutscenes: story told through relic logs.

## Out of scope
- Creatures, the gene lab and splicing: add it as a feature (build order step 2)
- Power, fluids and a second network to feed: add it as a feature
- Research that unlocks machines, tiers 2 to 5: grow it
- Copying a built line as a blueprint: change it after play
- Weather that soaks, chills and spoils gear: add it as a feature
- Outposts, relics and generated planets: grow it
- Multiplayer: co-op is a post-launch stretch goal
- A finished mobile interface (text sizes, portrait layout, tap-to-move) until the core loop is proven on PC

## Build order
1. The slice: one small hand-made crash site with a vent, ore, crystal, the pod's three systems and the first night. Win by repairing the pod; out of warmth or air, you black out.
2. Prototype the creature loop: one gene lab, five traits, incubation, hatching, one job (digger).
3. Vertical slice: one fully arted biome, tiers 1–3, about 10 traits, 3 roles, one relic trail.
4. Content pass: three biomes, tiers 1–5, about 20 traits, 6 roles, relic story, sanctuary.
5. Polish and early access on PC.
6. Mobile port and updates.

---
**Kill condition:** If placing and connecting machines still isn't satisfying after two tuning rounds. *(inferred (strong))*

**Who it's for / what they feel:** Players who like relaxed building and automation, and want a colony that feels alive. *(guessed)*

**Games you love / don't:** Love Satisfactory (building, production), Minecraft (gathering, open play), Age of Empires (outposts, a growing workforce).
