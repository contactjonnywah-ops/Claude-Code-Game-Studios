# Game Brief: Rubble Yard

## In your words
I want you to create a 3D physics sandbox.  Research realistic video game physics. The physics engines must contain liquid, dirt, rock, wood, and realistic destruction.

1-6. "you pick, go with the usual for all"

After play: "Create an artifact for this sandbox with mobile controls"

**Pitch:** A small sunny yard with a log cabin, a stone tower, a dirt hill and a pond. Wreck it with a hammer, cannon and bombs, and watch splinters fly, stone crumble, dirt slump and water pour into the holes.

**Genre:** physics sandbox (wrecker)

**Controls:** WASD and mouse to move and look, left click to use the tool, 1-7 to switch tools, Z to undo, R to reset the yard *(guessed)*. On a phone: a move stick under the left thumb (push to the rim to run), drag on the right to look, a Use button (hold to repeat), Jump, tap a tool on the bar, and Undo, Reset, Sound and Pause buttons along the top

**Question:** Do four materials that each break and flow by their own rules make you want to keep wrecking? *(inferred (strong))*

**Hooks:** Every material has real rules. Water is a particle fluid (Position Based Fluids). Dirt piles slump once their slopes pass the angle of repose (about 34 degrees). Rock breaks into chunky pieces. Wood splits along the grain into long splinters. Anything left unsupported falls.

**Intent:** no goal to reach *(provisional)*

## Look and references
- Look: chunky voxel blocks under warm late-morning light with soft shadows. Colours follow the materials: honey-brown wood with visible grain stripes, grey-blue granite, dark umber dirt, clear teal water with a pale foam edge, green grass, a pale sky. The signature detail is dust puffs and splinters on every break, with debris left lying around. Everything is drawn, with no emoji and no plain circles. *(provisional)*
- References: Teardown (voxel clusters that break into rigid bodies), NVIDIA FleX (unified particle fluid). *(inferred (strong))*
- View: 3D · Camera: first person *(provisional)*

## First minute
You start at the edge of the yard with the hammer. A try-list in the corner suggests "Smash the cabin wall." Splinters fly. Switch to the cannon and fire at the tower. Stones break off, and the top falls once its support is gone. Throw a bomb at the dirt hill: a crater opens and the sides slump into a slope. Blast the pond's bank, and water floods into the crater.

## Challenge
There's nothing to lose. The pull comes from the try-list (8 items) and the chain reactions: knock the tower into the cabin, or drain the pond into a dug trench. *(provisional)*

## Core loop
- Pick a tool and hit a material
- It breaks or flows by its own rules, and the debris stays
- Combine materials (water plus a dirt dam, the tower plus the cabin) and tick an item off the try-list
- Reset (R) and try a wilder idea

## Goal & fail state
- No fail state. A session feels complete when the try-list is done or the yard is rubble. *(provisional)*

## Features
- [x] Particle water using Position Based Fluids (density constraints, viscosity, pooling and flowing)
- [x] Dirt particles with friction and an angle of repose (slumping, piling, cratering)
- [x] Rock voxel structures that break into chunky rigid fragments
- [x] Wood voxel structures that split along the grain into splinters
- [x] A support check: pieces cut off from the ground fall as rigid bodies
- [x] Tools: hammer, cannon, bomb, and spawners for water, dirt, rock and wood
- [x] Try-list, undo and reset
- [x] Touch controls for phones and tablets

## Keep
-

## Avoid
- A world that's just for show, where materials differ only in look

## Out of scope
- Saving creations: change it after play
- Wires, switches and logic: add it as a feature

## Build order
1. The whole yard as a slice: all four materials, the tools, the try-list and reset

---
**Kill condition:** if breaking things reads as boxes swapping places rather than physical, after two tuning rounds *(guessed)*

**Who it's for / what they feel:** anyone who likes knocking things over and watching what happens *(guessed)*
