# Game Brief: Physics Clean Room

## In your words
This is not what I envisioned. I want a clean room to test and refine these physics. No gimmicks and no theme.

Also - I want to test a destruction physics idea: A solid object remains solid until it is hit with force. Depending on the level of force, the point of impact creates new vertexes which have gravity and act accordingly with the force. This should avoid the blocky look of voxels.

1-8. "you pick, go with the usual for all"

After play: "Create an artifact for this sandbox with mobile controls"

After play: "Break physics look good.  Dirt physics next.  The dirt must move and react like real dirt. Moving, digging, pouring, and stacking.

It may be possible to use particles for the dirt in movement then drawing 1:1 replica rigid body dirt when it is static. It must look seamless and gradual."

After play: "Sticking with the dirt physics. When an object lands and rests in the dirt, the displaced dirt currently rises under the object. Displaced dirt should not move the object.

Also, the grains of dirt are much too big. Break the invidual large grains into much smaller grains. This will also mitigate the obvious vanishing of the grains. Think of a smart system they will give the effect of dirt grains without impacting performance - perhaps volumetric particles."

After play: "Still on dirt.

When dirt is dropped onto an object, it is currently building around it and won't cover it. The dirt should be able to envelop an object if it lands onto of it.

The edges of the dirt are reading as noise. Smooth this out. (However it looks like convincing sand)

Settled dirt had a tendency to cause sharp peaks. Ensure they dirt has a sharpness limit.

When dirt lands and rests, there is an obvious stage when the mound grows. The growth should be seamless as the particles rest."

After play: "Chopping wood that has dirt ontop of it causes the wood to bounce around violently. I believe this is because the wood could be sensing the weight of the dirt and reacting to it. We need to stop the wood from acting wildly around the dirt. If anything, the dirt should dampen the wood's movement"

After play: "The dirt allows small objects to sink. The dirt should be able to support objects, just like dirt in real life. More dirt = higher weight support. Only the top layer of dirt should be displaced a little bit.

Object weight + velocity = dirt displacement amount"

After play: "After dirt rests, it seems to push up from underneath. This could be causing undesired effects with objects ontop of the dirt. Dirt should not rise from underneath - it should rise from the surface"

After play: "There is a delay between dirt specks falling, landing and forming on the ground. It gives a strange effect of dirt magically rising from the ground. There should be no delay between dirt specks hitting the ground and forming.

Also, check the surface clipping issues that are happening when dirt partially covers objects."

After play: "Breaking objects ontop of dirt throttles the lag. To stop this, the dirt should not fully inherit the force caused by striking objects on the dirt. Only the very top layer of dirt should inherit some force, for effect."

After play: "Breaking rocks on dirt with the launcher still lags, but only when the blocks are shattered into many pieces. This might just be a hardware limitation."

After play: "Let's move to the water. It's currently a blue ball pit. The water needs to look and act like an actual liquid - not a viscous slime or particles."

After play: "Water physics is looking  good but there are some points to fix: Water renders and moves around in discs. It also has a high tension rate and can form shape when displaced. The emitter should be a variable stream. Once the stream hits a surface, the water renders on the surface."

After play: "Make water stay as a sheet on the plank too. Also, wood dropped into water reacts violently. It should settle on the surface like real wood would. Also, when dropping water onto wood, the wood begins to levitate."

After play: "When water is settling on a surface, it bubbles and bounces wildly like a viscous liquid"

After play: "Next, I want to test the water physics and how it flows within containers. Build a hopper connected to pipes with a stop valve, then the pipe separates into three different outlets - spray, line, and circle."

After play: "After the valve is closed, water still emits from the nezels."

After play: "Make a tree that I can chop down.

Also, the chopping mechanic should understand the orientation of the chop. Horizontal chopping should fracture the wood horizontally. Vertical chopping should fracture the wood vertically etc... the length and widge of the fracture should be dictated by the length and width of the tool."

After play: "Make a first person view with a the axe"

After play: "Add touch controls to walk in first person"

From the pivot note (Rubble Yard): keep its material physics, water as a particle fluid (Position Based Fluids), dirt that slumps past its angle of repose, rock and wood that break differently, support and toppling, with every physics value tunable in config.js.

**Pitch:** A plain grey test room where smooth solid rock and wood shapes stay whole until a hit is hard enough, then crack at the point of impact into pieces that fall and fly with the force, beside water and dirt, with every number on screen and every value tunable.

**Genre:** physics sandbox (test room)

**Controls:** right-drag to orbit, middle-drag or WASD to move, wheel to zoom; left click uses the tool; 1-6 pick a tool; a strength slider for the strike and the launcher; the Dirt tool pours or digs (Pour and Dig in the panel), hold to keep pouring or digging; Space pause, period steps one frame, T slow motion, V the vertex and crack overlay, Z undo, R reset. On a phone: one finger orbits, two pinch and pan, tap uses the tool, buttons for the rest *(provisional)*

**Question:** Does breaking a smooth solid by cutting new vertices in at the point of impact, more and further with more force, look and behave like real fracture, without the blocky look of voxels?

**Hooks:** impact-centred fracture: the solid stays one mesh until the force passes its strength, then new vertices are cut in around the hit, small pieces near it and bigger ones further out, and only those pieces come loose, with gravity and the hit's momentum.

**Intent:** no goal to reach *(provisional)* · soft or no failure *(provisional)*

## Look and references
- Look: a clean lab: light-grey floor and walls, a fine metre grid on the floor with 1 m labels, even neutral light with soft shadows; materials in their real colours, smooth faceted surfaces (rock grey granite with rough fracture faces, wood honey-brown with grain lines that run through new cut faces, water clear blue, dirt umber); readouts in a small sans-serif panel. Signature detail: the fresh fracture faces are lighter and rougher than the outside, so each break shows where it was cut. Every figure drawn, no emoji, no plain circles. *(provisional)*
- References: Müller et al., Real Time Dynamic Fracture with Volumetric Approximate Convex Decompositions (SIGGRAPH 2013), for fracture patterns placed at the point of impact; NVIDIA Blast, for breaking only the part a hit reaches; Rubble Yard's water, dirt and support code *(inferred (strong))*
- View: 3D · Camera: free orbit and fly around the room *(provisional)*

## First minute
The room opens with a rock slab, a stone pillar, a wooden beam on two blocks, a pool of water in a low basin, a dirt pile, a pipe rig with its hopper full and its valve shut and a tree at the back, the strike tool ready and the panel empty. Clicking the slab at low strength does nothing but a readout: below the break threshold. Dragging the slider up and clicking again cracks it at the cursor: a cluster of small shards falls from the hit and two large halves tip apart, the panel showing energy, impulse and 14 pieces. V shows the new vertices and crack lines on the slab. Firing the launcher at the beam splits it along the grain, and the halves fall into the water.

## Challenge
No failure and no goals. What the person works against is the physics itself: finding the strength where each material first breaks, and how pieces, water and dirt behave after. Later: more shapes, more materials, saved setups.

## Core loop
- Place or pick a solid, set a strength, hit it
- Watch the break: where it cracked, how many pieces, how they fall; read the numbers
- Pause, step or slow it, show the vertices, tune a value in config
- Undo or reset and hit again

## Goal & fail state
- A session feels complete when a material breaks the way you expect at the force you expect. Nothing fails.

## Features
- [x] Impact-centred fracture of smooth solid meshes: whole below a strength threshold; above it new vertices cut in around the hit, finer near the impact, wider with more force; only the cut region comes loose as rigid pieces with gravity and the hit's momentum
- [x] Rock and wood that break differently: rock in irregular chunks, wood splitting along its grain into long pieces
- [x] Water as a particle fluid and dirt that slumps past its angle of repose, both touching the solids and the pieces
- [x] Tools: strike at a set strength, launcher with set speed and mass, drop a shape from a height, place shapes, pour water and dirt
- [x] Measuring: last impact's energy, impulse and pieces made; pause, step one frame, slow motion; overlay of new vertices and crack lines
- [x] Every physics value tunable in config.js, with live sliders; undo and reset
- [x] Dirt that moves and reacts like real dirt: grains are particles while they move and settle seamlessly into the ground, or stay as the same grains at rest on solids and on each other; steep slopes spill as grains; solids push dirt aside and crater it; dig and pour with the Dirt tool
- [x] Displaced dirt never lifts a solid: dirt pushed aside, thrown or settling goes to the nearest cell no solid stands in
- [x] Fine dirt grains: each simulated grain is drawn as a cloud of tiny grains placed on the GPU, which string out as they move and go under the ground one by one
- [x] Dirt buries objects: dirt landing or slumping onto a solid that sits in the dirt lies on it (it rests on it without pushing it), and flies off as grains when the solid is knocked away
- [x] Dirt edges drawn as a clean, slightly crumbly line; settled dirt has no spikes or knife ridges (dirtPeakAngle); a landing heap melts into the mound as it rests
- [x] Dirt damps what moves in it: a solid sunk in dirt, or touching loose grains, loses speed to them (dirtBuryDamp, dirtGrainDrag); dirt never kicks a solid, and grains can change a solid's speed only a little each step (couplingMaxDv), so chopped wood under dirt stays in its crater
- [x] Dirt holds objects up: pushing dirt aside costs energy (dirtBearing), and dirt is firmer the deeper it lies below the dirt around the object (dirtBearDepth), so how far an object sinks comes from its weight and speed: a few centimetres for a dropped stone, more for a heavy block dropped from high; objects at rest never sink, small pieces included (dirtBuriedGap)
- [x] Dirt rises at its surface, never from underneath: a resting grain melts into the ground only where it lies on it (dirtSinkGap); dirt a solid tips or slides over is pushed out beside it (dirtShedGap); a column that only grazes a solid's steep side counts as beside it (dirtUnderFace); dirt held down beside a solid follows where it is, not where it is heading; so dirt poured around a solid never lifts or tips it
- [x] Dirt forms the moment a grain lands: a slow grain down on the dirt becomes ground at once and its specks melt in over two frames (dirtSinkSteps); grains on other grains or on a solid still hold still a while first, so none freezes mid-bounce; grains lying on a solid's top by its edge melt into the dirt on it instead of hovering
- [x] Dirt meets a partly covered solid cleanly: by a solid's wall the dirt is drawn level with the dirt around it, never sloping down into a trench or cutting through the solid's faces
- [x] A strike on or in dirt moves only its top layer: an object breaking in dirt throws only the top few centimetres as grains, a few a step (dirtSprayDepth, dirtSprayMax), and pushes the rest aside as ground; dirt lying on a struck solid throws a grain a cell and drops the rest (dirtCoverGrains); a too-steep face left by the break spills a few grains a step and slides the rest (dirtSpillMax); the ground redraws only where it changed, so breaking things in dirt keeps the frame rate
- [x] Pieces lying on dirt come to rest and sleep, so a shattered block costs little once it has settled: the ground is split into tiles and only a tile whose dirt moved more than dirtColliderTol is updated, in place, so a change in one place wakes nothing elsewhere; slowing a piece in dirt never wakes it; a piece that stays within settleDistance of one spot for settleTime is damped (settleDamping) until it sleeps, so one piece jittering in a heap cannot keep the heap awake; the dirt keeps a sleeping piece's marks instead of tracing it again each step
- [x] Water looks and acts like a liquid: it is drawn as one clear surface built from the particles on screen (depth smoothed into a surface, then refraction, colour that deepens with thickness, reflections, a sun glint and white foam where it moves fast; waterSmooth, waterRefract, waterClarity, waterFoam); it rubs the floor once a step instead of in every pass, so it runs freely instead of like slime; the floor and solids count toward its density, so it no longer squashes into the bottom; a little surface tension holds its edges together (waterCohesion) and still water settles (waterStillSpeed, waterStillDamp); a ball meets the water along its whole path in a step and throws it up (waterSplash). Without WebGL2 float targets it falls back to the old spheres
- [x] Water spread thin lies on surfaces as a sheet instead of particles (discs): water at rest one layer deep on the ground, on dirt or on the top of a solid standing on the ground joins a sheet of depth per cell (waterFilmCell) that runs downhill, spreads to a film (waterFilmHold), soaks into dirt and darkens it (waterSoak), dries (waterFilmDry), pours off a solid's edge as falling water (waterFilmLedge, waterFilmSpill) and rises as particles again where it gathers deep (waterFilmMax); the sheet is drawn into the same smoothed surface as the particles; calm water settles only inside the water, so its edges run on instead of holding a shape; the Water tool is a stream from a nozzle with a width and speed you set (waterStreamWidth, waterStreamSpeed, waterStreamHeight), that lands and spreads as a sheet
- [x] Wood floats and settles like wood: buoyancy is worked out at points spread through each piece, each lifted by the water it displaces and slowed by it (waterDrag), so a piece floats at its own depth, rights itself and stops bobbing and spinning; the water level a piece floats in is how much standing water the columns around it hold, leaving out the columns it covers, water lying on a solid and water moving faster than waterLevelSpeed, so water poured onto wood weighs on it instead of lifting it; water particles push solids much more gently than dirt does (waterCoupling); the sheet lies on any resting solid, a plank on blocks included, and a solid set down on a sheet squeezes it out
- [x] Settling water lies calm: water that comes to rest in a sheet stays in the sheet however deep it gathers (it no longer rises back as particles to fall in again), water under a pool's worth of water never joins a sheet beneath it, the sheet runs as fast as its depth lets it and the ground holds it back, a thin film hard and fast flow hardest (waterFilmBed, waterFilmRough, waterFilmDrag), so a pool spreads and goes still within a couple of seconds; a deep sheet steps in short substeps; wood floats on a sheet pool as on the basin
- [x] Pipe rig: a clear hopper on a steel frame (water particles held by its walls, no sheet inside it) drains from its floor into a pipe, through a stop valve with a hand wheel (O, or the panel's slider; it turns over rigValveTurn), to a header that splits three ways: a line jet, a spray head (a filled cone) and a ring nozzle (a hollow cone that lands as a circle). In the pipes the water is a flow model: head over the valve from the hopper's surface, valve and outlet losses (K v^2/2g, C_d A sqrt(2gh)), inertia (rigPipeLag), pipes that fill before they run and, once the valve is shut, hold their water (no air gets in behind it) so the outlets stop with the flow, drawn filling in the clear pipes. Out of the outlets the water leaves as drops that slow in the air, push what they hit and land as sheet (or as particles in deep water); every litre is counted. H fills the hopper from a feed pipe (stops itself at rigFeedStop), G looks at the rig; the panel reads hopper litres, head, flow, speed and each outlet's share
- [x] Tree and axe: a tree stands at the back of the room on its roots (a fixed wood solid, grain up: a flared, tapering trunk in stacked pieces, seven branches bonded to its sides in a spiral, each bending up in two pieces, and light leafy clusters at their tips that it rests on when it falls). The Axe (7) cuts a slot in the plane of its swing: drag across the wood the way you swing (across cuts flat, down cuts upright, a slant cuts slanted; a click uses the set angle, X turns it). The slot is as long as the blade (axeBladeLength) along its edge and as wide as the blade (axeBladeWidth), and as deep as the swing's energy reaches: depth = axeCutShare E / (toughness k L), k far higher across the grain (axeAcrossGrain) than along it (axeAlongGrain), so a flat chop bites 5 cm into a trunk and a downward one splits it along the grain. The slot's wood flies out as chips; the pieces around it stay bonded where they still touch. Cut across a rooted trunk, what is left must carry the weight above it: bending stress 6 M g lever / A^1.5 past woodBendStrength snaps it and the tree falls; whatever no longer touches the roots comes free. The ghost shows the slot before the swing; the panel reads depth, grain, chips, the section left holding and its stress
- [x] First person: C (or the First person button) puts you in the room as a capsule moved by Rapier's character controller (it slides along walls and the trunk, steps up low edges, stands on dirt and solids, and shoves loose pieces aside; leaves let you through). The mouse looks (pointer lock; Esc frees it, right-drag looks too), WASD walks (fpWalkSpeed), Shift runs (fpRunSpeed), fpEyeHeight and a wider view (fpFov). You hold the axe: a click swings it, wound up to the side and swept through the middle, with the blade tilted to the swing angle (the wheel or X turns it, 45 degrees a notch), so the plane it sweeps through is the plane it cuts; the cut lands mid-swing at the crosshair, only within fpReach (the crosshair turns red and the slot shows when wood is in reach). Other tools work at the crosshair. C again returns to the orbit view behind where you stood
- [x] Touch walking in first person: a walk stick in the lower left (a faint ring marked Walk). A thumb put down there sets the stick's centre; pushing away walks that way relative to the view, faster the further it goes (fpWalkSpeed at fpStickRun of the reach, fpStickRadius), and past fpStickRun it runs (fpRunSpeed, the ring turns blue). A second finger anywhere else looks while you walk; a tap swings the axe; the panel's Swing angle slider tilts the blade. On touch the held axe sits further in, clear of the wider panel

## Keep
- Break physics look good *(you said)* · pins: rockToughness 2500, woodToughness 6000, grainStretch 3.2, fractureShare 0.5, crackArea 3, seedFocus 1.7

## Avoid
- A theme: no yard, cabin, tower, pond, fence, sky dressing or story
- Gimmicks: no try-list, toasts, goals or scores
- The blocky look of voxels

## Out of scope
- Saving setups and loading them again: change it after play
- Wires, switches and logic: add it as a feature

## Build order
1. The fracture on one smooth rock slab in the grey room: strength slider, strike, the cut at the impact, pieces with gravity, the readout and the vertex overlay
2. Wood with grain, then the launcher and drop
3. Water and dirt from Rubble Yard, touching the solids and the pieces
4. Pause, step, slow motion, undo, reset, touch controls

---
**Kill condition:** if the pieces still look cut by a pattern rather than broken by the hit after two tuning rounds.

**Who it's for / what they feel:** a developer refining game physics; the feeling of a test bench where every break can be repeated and read.

**Games you love / don't:** don't love the first Rubble Yard build (themed, gimmicks, blocky voxels).
