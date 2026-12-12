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

---

**Pitch:** Stranded alone on an alien world, you build a home from the wreckage and raise a workforce of creatures you designed yourself.

**Genre:** Survival-building with automation and creature raising

**Controls:** WASD or controller to move on PC, tap-to-move on mobile; point-and-click to build and assign jobs.

**Question:** Does placing and connecting machines feel satisfying? (Build order step 1.)

**Hooks:** A workforce of one-of-a-kind creatures you spliced, incubated, named and raised yourself.

**Intent:** soft or no failure *(you said: no permanent death, no combat at launch, relaxed tone)* · payoff builds *(you said: the colony starts grey and gains colour as it grows)*

## Look and references
- Look: low-poly 3D seen from an angled top-down camera, built in three.js; soft, saturated alien palette; the colony starts drab and grey and gains colour as it grows; modular creatures whose traits show as visible parts.
- References: Satisfactory (building, production), Minecraft (gathering, open play), Age of Empires (outposts, a growing workforce).
- View: 3D · Camera: angled top-down, following the player.

## First minute
The pod has crashed on the crash plains. The player walks out, picks up wreckage and mines a rock by hand, crafts a hand tool, then places the first machine and runs one conveyor into it; the first time a resource rides the belt into the machine and comes out refined is the payoff. *(guessed)*

## Challenge
Environmental hazards only: storms, cold nights and toxic zones press on the habitability meter (air, water, warmth, food). A failure costs time and resources, never a creature. *(inferred (strong))* When the first hazard arrives is not yet set. *(guessed)*

## Core loop
- Explore to gather raw materials, microbe samples and relics.
- Build to grow the colony and raise habitability.
- A bigger colony opens new biomes to explore.
- Optional: splice samples into embryos, raise creatures, and put them to work to build faster and reach further.

## Goal & fail state
- A session feels complete when the colony is visibly better than when it started.
- The long goal is to grow the escape pod through five tech tiers into Haven, a self-sufficient home. No permanent death; hurt or tired creatures return home to recover. *(How the player fails, if at all, is open: see the combat question.)*

## Features
- [ ] Move, gather and mine by hand
- [ ] Craft and place machines
- [ ] Conveyors connecting machines
- [ ] Habitability meter (air, water, warmth, food)
- [ ] Gene lab: combine up to three traits into an embryo
- [ ] Incubate, hatch and name a creature
- [ ] A creature that learns and works one job (digger)

## Your systems
- building and tech tiers · in the slice
- conveyors and automation · in the slice
- gathering and mining · in the slice
- habitability meter · thin stand-in *(guessed)*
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
- Combat (launch)
- Multiplayer: co-op is a post-launch stretch goal
- Mobile interface until the core loop is proven on PC
- More than 3 biomes, ~20 traits and 6 roles at launch

## Build order
1. Prototype the building loop: moving, gathering, crafting, one machine and one conveyor in one grey-box biome. Goal: placing and connecting machines feels satisfying.
2. Prototype the creature loop: one gene lab, five traits, incubation, hatching, one job (digger). Goal: hatching a creature and watching it work makes you smile.
3. Vertical slice: one fully arted biome, tiers 1–3, about 10 traits, 3 roles, one relic trail.
4. Content pass: three biomes, tiers 1–5, about 20 traits, 6 roles, relic story, sanctuary.
5. Polish and early access on PC.
6. Mobile port and updates.

---
**Kill condition:** If placing and connecting machines isn't satisfying in the grey-box prototype, or hatching a creature and watching it work doesn't make you smile. *(inferred (strong))*

**Who it's for / what they feel:** Players who like relaxed building and automation, and want a colony that feels alive. *(guessed)*

**Games you love / don't:** Love Satisfactory (building, production), Minecraft (gathering, open play), Age of Empires (outposts, a growing workforce).
