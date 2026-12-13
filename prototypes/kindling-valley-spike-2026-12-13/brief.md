# Game Brief: Kindling Valley

## In your words
Now with these physics locked in, I want you to write a game brief for a cosy survival game

1. Setting: I like it. Make the world random seed generated with constants such as the local town being near your base.
2. Threat: The elements are the threat.
3. A bad night: I like it.
4. Physics: Wood chopping for crafting, cultivating etc. Rock mining for crafting, digging etc. Water and dirt for elements.
5. Building: Snap-placement build system with ghost preview.
6. View: First person.
7. Look: I like it.
8. Goal: Survive, grow crops to survive and sell in the local town. Mine for precious minerals to sell in the local town.
9. Slice or test: A quick test of the starting point.

Added: Add an extra system - creature breeding. You can collect samples of creatures, examine the DNA and create your own unique creatures which can help you in various ways.

After play: Gathering pieces should be automatic when you walk over collectable materials when chopping, digging or mining. Chopping, digging and mining should continue working when left mouse button or the screen is held down. The tools clip through the pile of dirt in a strange way. All dirt should be digable. The terrain plain remains as a static mesh until it is hit with the shovel tool, then the radius that is contacted with the shovel becomes movable dirt until it is dumped elsewhere.

After play: When dirt is scooped, it should be held rigid on the shovel until it is dropped or tossed elsewhere. Currently, the dirt you dig is immediately placed back in its original spot. Also, when trees are chopped down, the branches are very rigid and the fallen tree is light enough to be pushed around easily. The fallen tree should have weight and cannot be pushed around. The branches should also react to the ground be bending naturally

After play: The tree isn't cutting when it's on the ground

After play: When chopping fallen trees, the player is only collecting small pieces of wood. This leaves small logs on the ground. The player should be able to collect small logs and branches too. When hitting the stone with the pickaxe, after a number of swings, the entire stone explodes. Mining rock should be gradual and not chaotic like this. Make the chunk sizes larger and the impact zone larger. Also stop the rock from exploding.

After play: Digging soil is not enjoyable because of having to place the dirt somewhere. It's a lot of back and forth. I should be able to dig without having to do this all of the time. Give the player a container in the UI that shows how much dirt they are carrying. When you dig, the container will fill. You can empty the container at desired locations.

Also open the map. Don't confine me to a fenced area. I want to to mine into a cliff face, chop trees in a forest and dig dirt near a river.

**Pitch:** You wake on an empty plot in a valley made fresh from a seed, with an axe, a pick and a town down the path, and live off the land with real wood, rock, water and dirt: fell trees, break stone, dig channels and raise a snug cabin against rain and cold, grow crops and mine bright ore to sell in town, and breed creatures of your own from the valley's wildlife to help you.

**Genre:** cosy survival-crafting, first person, with creature breeding *(inferred (strong))*

**Controls:** WASD walk, mouse look, click to swing the held tool and hold to keep swinging, 1-4 tools, B build, wheel turns a ghost piece, walk over loose wood and stone to pick it up, hold Q to pour the soil sack where you look, E picks up your pack and feeds the fire; on touch the left stick walks, a drag looks, a tap swings and a held finger keeps swinging, and the Pour button pours the sack

**Question:** Does the starting point feel good: waking on your plot, felling a tree, cutting logs and snapping up a wall and a hearth before the first rain comes in?

**Hooks:** Every material is the clean room's real physics: wood splits along its grain where your axe bites, rock cracks where your pick lands, dirt digs and pours, and rain is real water that pools, runs into your trenches and through the gaps in a badly built roof. Creatures you design from the valley's own DNA work that physics for you.

**Intent:** soft or no failure *(you said: you wake at your bed and go back for what you dropped)*

## Look and references
- Look: soft, warm low-poly: golden dusk, mossy greens, honey split wood, grey-blue stone, lantern and hearth light as the warm accent against a blue-grey storm, a painterly gradient sky. Signature detail: when the rain comes the light cools and the hearth glows orange through the cabin's gaps while rain beads on the ground. Every figure drawn, no emoji, no plain circles.
- References: Valheim (weather you feel, a fire that matters) *(guessed)*; Stardew Valley (the town down the path, selling what you grew) *(guessed)*; Spore (creatures you design and own) *(guessed)*; the Physics Clean Room (`prototypes/physics-clean-room/`): fracture, chop, PBF water, granular dirt, the pipe rig and first person, as built.
- View: 3D · Camera: first person, the held tool in view, eye height 1.65 m.

## First minute
You wake beside a bedroll on a flat plot at dawn: the town's chimneys down a path, a stream, a stand of trees and a rock outcrop. A small cold-and-dry meter by the crosshair dips as the wind picks up; clouds roll in on the horizon. You walk to a tree and chop: chips fly, the notch deepens, the trunk creaks and falls; you cut it into logs. B shows a ghost log wall over the plot, green where it fits with its cost in logs; it snaps into place. You chip stones off the outcrop with the pick and snap a hearth. The first drops fall as the fire catches, and the meter warms while the rain runs off the wall.

## Challenge
Rain and cold arrive at about 4-6 minutes. Standing in the rain or at night drains warmth; running empty knocks you out and you wake at your bed with your pack dropped where you fell. Later: colder nights, longer storms, water flooding ground with no channel dug, frost killing unsheltered crops.

## Core loop
- Chop, mine and dig your plot: logs, stone and ore come off as real pieces.
- Craft and snap-build: shelter, a hearth, beds for crops, channels to water them.
- Grow crops and find precious ore; carry them to town to sell for seeds, tools and food.
- Sample the valley's creatures, examine their DNA and breed your own to dig, haul, water or keep you warm.
- Weather the elements each night; wake at your bed if they beat you.
- *Skeleton:* weather -> warmth -> shelter and hearth -> crops -> town sales -> better tools -> deeper mining -> creature samples -> bred helpers.

## Goal & fail state
- Survive the seasons by growing crops and mining minerals to sell in town. In the quick test: a wall and a lit hearth up before the first rain.
- Fail: cold and wet knock you out; you wake at your bed, your pack where you fell *(soft)*.

## Features
- [ ] A seeded valley: the plot, the town close by, a stream, trees and an outcrop always there, their layout from the seed
- [ ] First person with axe and pick, keyboard, mouse and touch (carried over)
- [ ] Felling and cutting logs, and mining stone, on the clean room's fracture
- [ ] Snap build with ghost preview and cost: log wall, floor, roof, stone hearth
- [ ] A warmth meter, and rain as real water at the first dusk
- [ ] Bedroll respawn with the pack dropped where you fell
- [ ] Crops and the town shop (thin stand-in)
- [x] Loose wood and stone picked up as you walk over it; the axe, pick and spade keep swinging while held
- [x] The whole plot is soil 0.5 m deep: turf that stays put until the spade bites it, then loose dirt you can move and dump anywhere
- [x] ~~A spadeful rides on the blade until the next swing throws it~~ replaced: the spade digs into a soil sack (0.3 m^3, about 25 spadefuls) shown in the pack panel; hold Q (or Pour) to pour it out where you look
- [x] A felled tree is green wood (850 kg/m^3) you cannot shove; its branches hang on sprung joints that bend against the ground and snap past a limit
- [x] The axe cuts across a fallen log or branch whatever its tilt, and its edge still bites when the crosshair slips into a cut
- [x] A log is picked up with the branches still hung on it, as one bundle, when the bundle is light enough to carry
- [x] The pick mines the outcrop steadily: each swing takes a rough lump about 0.44 m across that drops off in a few big chunks; the boulder stays in the ground and never bursts
- [x] An open 96 m map with no fence, only an invisible edge: a forest of about 24 trees, a rock cliff on the map's edge you mine into a block at a time, and a river with a carved bed and wet banks to dig by

## Your systems
- seed-generated world, town near your base · in the slice
- the elements as the threat · in the slice
- drop what you carry, wake at your bed · in the slice
- wood chopping for crafting · in the slice
- rock mining for crafting and digging · in the slice
- water and dirt as the elements · thin stand-in
- snap-placement build with ghost preview · in the slice
- growing crops to survive and sell · later
- selling in the local town · later
- mining precious minerals to sell · later
- creature breeding: collect samples, examine the DNA, create your own creatures that help you · later *(guessed)*

## Keep
-

## Avoid
- Hostile creatures and fighting (the elements are the threat)
- Losing the run (you said: wake at your bed)

## Out of scope
- growing crops: add it as a feature
- the town shop: add it as a feature
- precious minerals: add it as a feature
- creature breeding (samples, DNA, your own helper creatures): add it as a feature (creatures that roam on their own are untested; the AI will try them after play)
- tool tiers that open new regions: grow it
- bosses whose rewards open a new frontier: add it as a feature
- machines that take over the chores: add it as a feature
- an inventory that is a grid puzzle: change it after play
- surviving together with friends: needs a server, not built yet

## Build order
1. Quick test of the starting point: a seeded valley with the plot, the town in view, trees and an outcrop; fell, cut, mine, snap a wall and a hearth; the first rain at dusk with the warmth meter. Win: the hearth lit before the rain. Lose: knocked out by the cold.
2. Crops in dug, watered beds.
3. Town selling.
4. Deeper mining for precious ore.
5. Creature breeding: sample, examine the DNA, breed a helper.
6. Seasons.

---
**Kill condition:** if felling and snap-building with real physics feel slower than they are fun after two tuning rounds.

**Who it's for / what they feel:** cosy survival players who want a snug home earned from real materials, and companions they made, safe and warm while the storm runs off the roof *(guessed)*.

**Games you love / don't:** *(guessed: none named)* Valheim (weather and fire), Stardew Valley (the town and the harvest), Spore (creatures you design).
