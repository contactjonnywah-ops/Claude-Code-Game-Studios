// PROTOTYPE - NOT FOR PRODUCTION
// Question: Does the starting point feel good: waking on your plot, felling a tree, cutting logs and snapping up a wall and a hearth before the first rain comes in?
// Date: 2026-12-13
// Every tuning value lives here, each with value, min, max and step. The game reads them live
// through tune.<name> (index.html); the tweak panel, an add-on, writes them back here.
// The first part is the valley's own: the day, the weather, warmth, gathering and building. The
// physics below it are the Physics Clean Room's, carried over as they were locked in (only the sheet of
// water is coarser over the bigger ground, the piece limit is higher and trunks are slimmer).
window.CONFIG = {
  seed: 1, // every gameplay random call reads rng(), seeded from this (or ?seed= in the address)
  volume: { value: 0.5, min: 0, max: 1, step: 0.05 },

  // ---- The first day: dawn, clouds, the storm at dusk, the next dawn (seconds of play) ----------------
  wakeTime: { value: 2.5, min: 0, max: 8, step: 0.5 },                // s you take to get up from the bedroll
  cloudsIn: { value: 150, min: 10, max: 900, step: 10 },              // s: clouds start rolling in and the wind picks up
  rainStart: { value: 300, min: 30, max: 1200, step: 10 },            // s: the first drops (the brief: 4-6 minutes)
  rainRamp: { value: 40, min: 5, max: 200, step: 5 },                 // s from the first drops to the full storm
  stormLength: { value: 210, min: 30, max: 900, step: 10 },           // s of full storm through the night
  dawnTime: { value: 30, min: 5, max: 120, step: 5 },                 // s for the rain to clear and the sun to come back

  // ---- Warmth: the cold-and-dry meter by the crosshair (0 to 100) -----------------------------------
  warmthStart: { value: 100, min: 10, max: 100, step: 5 },
  warmthRegen: { value: 1.5, min: 0, max: 10, step: 0.1 },            // per s back in dry daylight
  coldNight: { value: 0.35, min: 0, max: 5, step: 0.05 },             // per s lost at the storm's full dark
  windChill: { value: 0.35, min: 0, max: 5, step: 0.05 },             // per s lost to the wind at its strongest, less behind walls
  rainChill: { value: 0.9, min: 0, max: 5, step: 0.05 },              // per s lost to the rain at its heaviest, out from under a roof
  wetChill: { value: 1, min: 0, max: 5, step: 0.05 },                 // being soaked through adds this much again of the cold
  wetGain: { value: 0.04, min: 0, max: 0.5, step: 0.005 },            // soaking per s in the full rain (1 is soaked through)
  wetDry: { value: 0.03, min: 0, max: 0.5, step: 0.005 },             // drying per s out of the rain, three times faster by the fire
  hearthHeat: { value: 4, min: 0, max: 20, step: 0.1 },               // per s gained beside a lit hearth
  hearthRange: { value: 3.5, min: 1, max: 8, step: 0.1 },             // m: its warmth fades to nothing at this distance
  hearthRainLoss: { value: 0.5, min: 0, max: 1, step: 0.05 },         // share of an unroofed fire's warmth the rain takes, and how much faster it burns
  wallShieldPer: { value: 0.34, min: 0, max: 1, step: 0.01 },         // share of the wind each wall within wallShieldRange keeps off
  wallShieldRange: { value: 3, min: 1, max: 6, step: 0.1 },           // m
  knockedTime: { value: 3, min: 0.5, max: 10, step: 0.5 },            // s the screen is dark when the cold knocks you out
  wakeWarmth: { value: 45, min: 10, max: 100, step: 5 },              // warmth you wake with at the bedroll

  // ---- Fire ----------------------------------------------------------------------------------------
  hearthFuelStart: { value: 120, min: 0, max: 600, step: 10 },        // s a new hearth burns on the log built into it
  logBurnTime: { value: 90, min: 10, max: 600, step: 5 },             // s one log fed in (E) adds

  // ---- Gathering and the pack ---------------------------------------------------------------------------
  gatherRange: { value: 2.6, min: 1, max: 6, step: 0.1 },             // m from you: E gathers every loose piece this close
  spadeLoad: { value: 0.012, min: 0.002, max: 0.05, step: 0.001 },    // m^3 a spadeful holds (about 18 kg of soil)
  dirtCarry: { value: 0.3, min: 0.02, max: 2, step: 0.01 },          // m^3 of soil your sack holds (25 spadefuls); the spade digs into it
  pourRate: { value: 0.08, min: 0.01, max: 0.5, step: 0.01 },         // m^3 a second the sack pours out while Q is held
  fpPushMax: { value: 25, min: 0, max: 200, step: 1 },                // kg: walking into a loose piece lighter than this nudges it; anything heavier stops you
  fpPushSpeed: { value: 0.08, min: 0, max: 1, step: 0.01 },           // m/s a step of walking into it gives the lightest piece
  branchStiffness: { value: 400, min: 0, max: 4000, step: 10 },       // 1/s^2: how hard a fallen tree's branch springs back to its shape (0: branches stay rigid)
  branchDamping: { value: 16, min: 0, max: 200, step: 1 },            // 1/s: how fast its bending settles
  branchBreakAngle: { value: 1.1, min: 0.2, max: 3, step: 0.05 },     // rad a branch bends before it snaps off
  autoGatherRadius: { value: 1.3, min: 0, max: 4, step: 0.1 },        // m round your feet: loose wood and stone this close is picked up as you walk (0: E only)
  holdDelay: { value: 0.25, min: 0.05, max: 1, step: 0.05 },          // s a finger rests on the screen before it counts as held (the tool keeps swinging)
  carryMax: { value: 70, min: 5, max: 400, step: 5 },                 // kg: a piece heavier than this has to be cut smaller first
  logMass: { value: 25, min: 5, max: 100, step: 1 },                  // kg of wood that makes one log in the pack
  stoneMass: { value: 12, min: 2, max: 60, step: 1 },                 // kg of rock that makes one stone
  flyTime: { value: 0.35, min: 0.05, max: 1.5, step: 0.05 },          // s a gathered piece takes to fly to you

  // ---- Building: snapped to a grid, a ghost shows the cost and whether it fits ---------------------------
  buildCell: { value: 2, min: 1, max: 4, step: 0.5 },                 // m: the grid floors and roofs fill and walls run along
  buildReach: { value: 6, min: 2, max: 12, step: 0.5 },               // m from you a piece can be placed
  wallHeight: { value: 2.2, min: 1.2, max: 3.5, step: 0.1 },          // m
  wallLogs: { value: 4, min: 0, max: 20, step: 1 },                   // logs a wall costs
  floorLogs: { value: 3, min: 0, max: 20, step: 1 },
  roofLogs: { value: 3, min: 0, max: 20, step: 1 },
  roofPitch: { value: 18, min: 0, max: 40, step: 1 },                 // deg: the roof's slope, so rain runs off it
  hearthStones: { value: 6, min: 0, max: 30, step: 1 },               // stones a hearth costs
  hearthLogs: { value: 1, min: 0, max: 10, step: 1 },                 // and logs, its first fire

  // ---- Tools -----------------------------------------------------------------------------------------
  pickEnergy: { value: 1200, min: 50, max: 20000, step: 50 },         // J in one swing of the pick, delivered where it lands
  pickRadius: { value: 0.22, min: 0.05, max: 0.6, step: 0.01 },       // m: the bite one swing of the pick takes out of stone
  pickChunks: { value: 3, min: 1, max: 16, step: 1 },                  // chunks one bite of the pick comes away in (about): fewer is bigger
  pickEject: { value: 0.01, min: 0, max: 0.3, step: 0.005 },           // share of the swing that throws the chunks (low: they drop where they broke)
  pickPush: { value: 0.02, min: 0, max: 0.3, step: 0.005 },            // share of the swing that knocks a loose stone along
  rockHoldMass: { value: 60, min: 5, max: 400, step: 5 },              // kg: a part of a boulder heavier than this stays in the ground, never comes loose
  chipMass: { value: 1.5, min: 0, max: 20, step: 0.1 },              // kg: the axe's aim passes through loose chips lighter than this
  toolReach: { value: 2.1, min: 0.8, max: 4, step: 0.05 },            // m from the eye the pick and spade reach (the axe: fpReach)

  // ---- The valley, made from the seed -------------------------------------------------------------------
  treeCount: { value: 7, min: 1, max: 14, step: 1 },                  // trees in the stand by your plot
  treeHeightMin: { value: 3.6, min: 1.5, max: 7.5, step: 0.1 },       // m
  treeHeightMax: { value: 5, min: 1.5, max: 7.5, step: 0.1 },
  treeRadiusMin: { value: 0.1, min: 0.05, max: 0.5, step: 0.01 },    // m at chest height
  treeRadiusMax: { value: 0.13, min: 0.05, max: 0.5, step: 0.01 },
  treeBranches: { value: 6, min: 0, max: 14, step: 1 },
  boulderCount: { value: 3, min: 1, max: 6, step: 1 },                // boulders in the outcrop
  boulderSize: { value: 0.75, min: 0.3, max: 1.6, step: 0.05 },       // m, half across the biggest
  mapHalf: { value: 48, min: 16, max: 64, step: 1 },                  // m from your plot to the map's edge, each way (read on load: the map is twice this across)
  forestCount: { value: 24, min: 0, max: 60, step: 1 },               // trees in the forest further out
  forestRadius: { value: 12, min: 4, max: 24, step: 1 },              // m across half the forest
  cliffLength: { value: 26, min: 6, max: 60, step: 1 },               // m of mineable cliff face along the map's edge
  cliffHeight: { value: 6, min: 2, max: 10, step: 0.5 },              // m the face stands over the ground
  riverDrop: { value: 0.18, min: 0, max: 0.6, step: 0.01 },           // m the river's surface lies under its banks
  riverWidth: { value: 2.4, min: 1, max: 5, step: 0.1 },              // m from the river's middle to where its bed meets the bank
  townDistance: { value: 78, min: 30, max: 120, step: 1 },            // m from your plot to the town's square (past the map's edge)
  soilHeight: { value: 0.9, min: 0.2, max: 2, step: 0.05 },           // m, the bank of soil by the plot, over the ground
  soilDepth: { value: 0.5, min: 0.1, max: 1.5, step: 0.05 },          // m of soil over the bedrock, the whole plot (read on reset)
  spadeLoosenRadius: { value: 0.3, min: 0.1, max: 1.5, step: 0.05 },  // m round where the spade bites: the turf there comes loose for good
  rainDrops: { value: 260, min: 0, max: 1500, step: 10 },             // drops a second over the ground near you at the full storm
  rainDropVolume: { value: 0.00012, min: 0.00001, max: 0.001, step: 0.00001 }, // m^3 of water one drop leaves on what it lands on
  rainRadius: { value: 9, min: 3, max: 16, step: 0.5 },               // m around you the rain lands as water (beyond, it is only drawn)
  rainStreaks: { value: 1400, min: 0, max: 5000, step: 100 },         // rain streaks drawn around you

  // ==== The Physics Clean Room's physics, carried over ====

  // ---- World -----------------------------------------------------------------------------
  gravity: { value: 9.81, min: 0, max: 30, step: 0.01 },              // m/s^2
  solverIterations: { value: 8, min: 1, max: 24, step: 1 },           // rigid-body solver iterations per step
  maxStepsPerFrame: { value: 2, min: 1, max: 8, step: 1 },            // a slow frame drops time past this
  settleDistance: { value: 0.01, min: 0, max: 0.1, step: 0.001 },   // m: a solid that stays this close to one spot for settleTime is damped (settleDamping) until it sleeps
  settleTime: { value: 1, min: 0.1, max: 10, step: 0.1 },            // s, see settleDistance
  settleDamping: { value: 6, min: 0, max: 50, step: 0.5 },          // 1/s, damping on a settled solid's motion and spin, lifted once it moves off

  // ---- Materials (densities are real ones; friction and bounce are game values) ------------
  rockDensity: { value: 2650, min: 500, max: 8000, step: 10 },        // kg/m^3, granite about 2650
  woodDensity: { value: 850, min: 200, max: 1200, step: 10 },         // kg/m^3: green wood, still full of sap (seasoned pine about 500-650)
  rockFriction: { value: 0.75, min: 0, max: 1.5, step: 0.05 },
  woodFriction: { value: 0.55, min: 0, max: 1.5, step: 0.05 },
  floorFriction: { value: 0.8, min: 0, max: 1.5, step: 0.05 },
  rockBounce: { value: 0.08, min: 0, max: 1, step: 0.01 },            // restitution
  woodBounce: { value: 0.15, min: 0, max: 1, step: 0.01 },

  // ---- Fracture -------------------------------------------------------------------------------
  // The energy a break uses makes new crack surface: radius R = sqrt(share * E / (pi * area * toughness)).
  // Toughness is the energy per square metre of crack (G_c). Real granite is about 50-100 J/m^2
  // for a clean crack; a solid hit spends far more on crushing, so these are effective values.
  rockToughness: { value: 2500, min: 50, max: 50000, step: 50 },     // J/m^2 of crack
  woodToughness: { value: 6000, min: 50, max: 80000, step: 50 },     // J/m^2 across the grain
  grainStretch: { value: 3.2, min: 1, max: 10, step: 0.1 },           // wood's cells are this much longer along the grain
  fractureShare: { value: 0.5, min: 0.05, max: 1, step: 0.05 },      // share of a hit's energy that makes cracks
  crackArea: { value: 3, min: 0.5, max: 10, step: 0.1 },              // crack area made per pi*R^2 (many crack faces)
  minRadius: { value: 0.07, min: 0.01, max: 0.5, step: 0.01 },        // m, smaller breaks do not happen: the solid holds
  maxRadius: { value: 1.6, min: 0.2, max: 5, step: 0.05 },            // m
  seedBase: { value: 5, min: 2, max: 30, step: 1 },                   // cells at the smallest break
  seedGrowth: { value: 1.6, min: 0, max: 10, step: 0.1 },             // more cells per minRadius of extra reach
  maxSeeds: { value: 36, min: 4, max: 80, step: 1 },
  seedFocus: { value: 1.7, min: 0.5, max: 4, step: 0.1 },             // higher packs cells tighter at the impact (finer shards there)
  seedInward: { value: 0.6, min: 0, max: 2, step: 0.05 },             // how far the pattern leans along the hit, into the solid
  crackReach: { value: 0.35, min: 0, max: 2, step: 0.05 },            // a crack may run past R: chance falls off over this many R
  minPieceVolume: { value: 0.00002, min: 0, max: 0.001, step: 0.00001 }, // m^3, smaller pieces turn to dust
  minBreakVolume: { value: 0.0004, min: 0, max: 0.01, step: 0.0001 }, // m^3, smaller pieces no longer break
  breakCooldown: { value: 0.12, min: 0, max: 1, step: 0.01 },         // s a body waits between breaks
  ejectShare: { value: 0.22, min: 0, max: 1, step: 0.01 },            // share of a hit's energy that throws the pieces
  pushShare: { value: 0.3, min: 0, max: 1, step: 0.01 },              // share that pushes what is left
  contactForceMin: { value: 4000, min: 100, max: 100000, step: 100 }, // N, contacts below this are not checked for breaks
  maxPieces: { value: 1400, min: 50, max: 3000, step: 10 },            // the room's limit; past it, breaks are refused

  // ---- Tools ----------------------------------------------------------------------------------

  // ---- Water: Position Based Fluids (Macklin and Muller 2013) ----------------------------------
  particleSpacing: { value: 0.14, min: 0.08, max: 0.3, step: 0.01 },  // m between particles at rest (read on reset)
  pbfIterations: { value: 3, min: 1, max: 8, step: 1 },               // density solver iterations per step (paper: 3-4)
  pbfRelax: { value: 0.08, min: 0.001, max: 1, step: 0.005 },         // constraint softness (epsilon), share of the rest gradient
  xsph: { value: 0.06, min: 0, max: 0.5, step: 0.01 },               // XSPH viscosity
  waterWallDensity: { value: 1.3, min: 0, max: 1.5, step: 0.05 },      // how much the floor and solids count as water to the water beside them (0: not at all, so it packs in against them)
  waterCohesion: { value: 2, min: 0, max: 30, step: 0.5 },          // m/s^2 a neighbour pulls with at most: water holds together in streams and puddles instead of scattering
  waterSplash: { value: 0.5, min: 0, max: 1, step: 0.05 },           // share of a ball's velocity the water it strikes takes with it
  waterStillSpeed: { value: 0.05, min: 0, max: 0.5, step: 0.01 },   // m/s, water slower than this is calm and settles (waterStillDamp)
  waterStillDamp: { value: 0.3, min: 0, max: 1, step: 0.05 },        // share of a calm particle's speed lost each step
  waterStillDepth: { value: 0.9, min: 0, max: 1.2, step: 0.05 },     // calm water settles only this full of neighbours (a share of water's density): inside the water, never at its edge, which runs on
  waterFilmCell: { value: 0.15, min: 0.05, max: 0.25, step: 0.01 },    // m, a cell of the sheet water spreads into on the ground (read on reset)
  waterFilmHold: { value: 0.004, min: 0, max: 0.02, step: 0.001 },   // m, the film water leaves where it has run: it spreads no thinner than this
  waterFilmDrag: { value: 1.5, min: 0, max: 20, step: 0.5 },             // per second, how fast the sheet's flow dies away on the ground
  waterFilmBed: { value: 0.005, min: 0, max: 0.1, step: 0.001 },      // m/s, how hard the ground holds back the sheet's flow: over its depth, so a thin sheet stops fast and a deep pool sloshes a while
  waterFilmRough: { value: 1, min: 0, max: 5, step: 0.05 },            // how hard the ground holds back fast flow in the sheet (turbulent friction, grows with speed): what stills a slosh
  waterFilmCarry: { value: 1, min: 0, max: 1, step: 0.05 },          // share of its motion water keeps as it joins the sheet
  waterFilmLedge: { value: 0.06, min: 0.02, max: 0.3, step: 0.01 },   // m, a drop the sheet pours over (as falling water) instead of flowing down
  waterFilmSpill: { value: 3, min: 0.5, max: 20, step: 0.5 },          // per second, share of what the sheet has at a ledge that pours over it
  waterFilmSpeed: { value: 0.8, min: 0, max: 3, step: 0.1 },          // m/s, water on bare ground slower than this joins the sheet
  waterFilmJoin: { value: 3, min: 0, max: 8, step: 0.1 },             // m/s, water landing in the sheet slower than this joins it
  waterFilmDry: { value: 0.0002, min: 0, max: 0.002, step: 0.0001 },  // m/s the sheet dries at
  waterSoak: { value: 0.002, min: 0, max: 0.02, step: 0.0005 },       // m/s the sheet soaks into dirt at
  waterFilmShade: { value: 0.15, min: 0.02, max: 0.5, step: 0.01 },   // how much water the sheet is drawn as holding, so a few millimetres still read as water
  waterFloorFriction: { value: 0.04, min: 0, max: 1, step: 0.01 },
  maxParticles: { value: 6000, min: 500, max: 15000, step: 100 },
  waterDrawSize: { value: 1.7, min: 0.8, max: 3, step: 0.05 },      // a particle's drawn radius, in particle radii: big enough that they join into one surface
  waterSmooth: { value: 90, min: 0, max: 200, step: 1 },              // px (at 720 high), the most the surface is smoothed (it is smoothed over a particle and a half): more, flatter and glassier near the eye
  waterEdgeDepth: { value: 4, min: 0.5, max: 10, step: 0.5 },        // particle spacings: water this far behind other water on screen is not smoothed into it
  waterRes: { value: 720, min: 240, max: 2160, step: 60 },            // px, the most the water's surface is drawn high before it is laid over the room (it costs per pixel)
  waterRefract: { value: 0.05, min: 0, max: 0.2, step: 0.005 },      // how far the water bends what is under it
  waterClarity: { value: 0.6, min: 0.2, max: 6, step: 0.1 },          // m, how deep the water can be before it takes its own colour
  waterFoam: { value: 0.6, min: 0, max: 2, step: 0.05 },              // white where water moves fast (spray and churn)
  waterFilm: { value: 1, min: 0.1, max: 1, step: 0.05 },            // how flat a particle lying on the floor with no water over it is drawn (1 round)
  waterFilmSize: { value: 1, min: 1, max: 3, step: 0.05 },         // how wide that film particle is drawn, so a thin layer on the floor joins into one sheet
  waterStretch: { value: 0.25, min: 0, max: 1, step: 0.01 },         // how far a fast particle is drawn out along its motion, per m/s over 1.5
  waterDropSize: { value: 0.6, min: 0.2, max: 1, step: 0.05 },        // a lone droplet's drawn size, a share of a particle's
  rigDropThick: { value: 14, min: 1, max: 30, step: 0.5 },            // a falling drop's water drawn this many times as thick (the roof's run-off)
  rigDropFoam: { value: 0.5, min: 0, max: 0.85, step: 0.05 },        // how white those drops are
  waterDensity: { value: 1000, min: 500, max: 2000, step: 10 },       // kg/m^3, for buoyancy
  waterDrag: { value: 5, min: 0, max: 20, step: 0.1 },              // 1/s velocity damping under water
  waterLevelSpeed: { value: 1.5, min: 0.2, max: 10, step: 0.1 },     // m/s, water moving faster than this (falling, splashing) holds nothing up
  coupling: { value: 0.05, min: 0, max: 1, step: 0.01 },              // how hard dirt grains push solids
  waterCoupling: { value: 0.005, min: 0, max: 1, step: 0.001 },      // how hard water particles push solids (buoyancy is apart from this)
  couplingMaxDv: { value: 0.12, min: 0.01, max: 5, step: 0.01 },    // m/s, the most particles can change a solid's speed in one step (and its spin, at its rim)

  // ---- Dirt: granular heightfield plus loose grains (angle of repose 34/31 deg dry) ----------
  dirtCell: { value: 0.2, min: 0.1, max: 0.5, step: 0.05 },           // m, heightfield cell (read on reset)
  reposeDry: { value: 34, min: 20, max: 60, step: 1 },                // deg, dry dirt starts to slide above this
  reposeDryDyn: { value: 31, min: 15, max: 55, step: 1 },             // deg, a slide settles at this
  reposeWet: { value: 46, min: 20, max: 75, step: 1 },                // deg, wet dirt holds steeper
  reposeWetDyn: { value: 42, min: 15, max: 70, step: 1 },
  slumpRate: { value: 0.35, min: 0.05, max: 1, step: 0.05 },          // share of the excess moved per step
  dryRate: { value: 0.02, min: 0, max: 0.5, step: 0.005 },            // wetness lost per second
  dirtFriction: { value: 0.75, min: 0, max: 1, step: 0.05 },          // grain on ground (0 slides, 1 sticks)
  dirtStatic: { value: 0.35, min: 0, max: 1.5, step: 0.05 },          // grain on grain static friction
  dirtDepositSpeed: { value: 0.45, min: 0.05, max: 2, step: 0.05 },   // m/s, a slower grain settles into the ground
  dirtDepositSteps: { value: 12, min: 1, max: 120, step: 1 },
  dirtSinkSteps: { value: 2, min: 1, max: 120, step: 1 },           // frames a grain at rest on the ground takes to sink into it
  dirtWakeSpeed: { value: 0.12, min: 0.01, max: 2, step: 0.01 },     // m/s, a grain at rest moves again when what holds it moves faster
  dirtSpillAngle: { value: 52, min: 35, max: 90, step: 1 },          // deg, ground steeper than this spills off as grains, not as a sheet
  dirtYieldSpeed: { value: 0.35, min: 0, max: 3, step: 0.05 },       // m/s, a slower solid rests on dirt; a faster one pushes it aside
  dirtBearing: { value: 30000, min: 1000, max: 200000, step: 1000 }, // Pa (J per m³), what it costs to push aside the top of the dirt: a solid pressing less than this rests on it
  dirtBearDepth: { value: 0.03, min: 0.005, max: 0.5, step: 0.005 }, // m, the dirt grows this much firmer again for each such depth below the dirt around the solid
  dirtSpraySpeed: { value: 2.2, min: 0.2, max: 20, step: 0.1 },      // m/s, faster than this the pushed dirt is thrown as grains
  dirtSprayDepth: { value: 0.02, min: 0, max: 0.5, step: 0.01 },    // m, only this top layer of the dirt a fast solid cuts is thrown as grains; the rest is pushed aside
  dirtSprayMax: { value: 6, min: 0, max: 400, step: 1 },            // most grains one solid throws from the dirt in a step (its impact crater included)
  dirtCoverGrains: { value: 1, min: 0, max: 20, step: 1 },          // grains that fly from each cell of dirt lying on a solid when it is knocked; the rest drops to the ground
  dirtSpillMax: { value: 4, min: 0, max: 200, step: 1 },          // most grains a too-steep dirt face spills in a step; past it the dirt slides down as ground
  dirtColliderTol: { value: 0.001, min: 0, max: 0.05, step: 0.001 },  // m, how far the dirt's height may move before the physics' ground follows; above 0 lets pieces lying on dirt sleep
  dirtPlowDrag: { value: 1.2, min: 0, max: 10, step: 0.1 },            // dirt's resistance: times the momentum the solid gives the dirt it moves
  dirtDigRadius: { value: 0.3, min: 0.1, max: 1, step: 0.05 },       // m, the spade's bowl (Dirt tool, Dig)
  dirtDigDepth: { value: 0.22, min: 0.02, max: 0.8, step: 0.01 },    // m, deepest point of one scoop
  dirtDigThrow: { value: 2.6, min: 0, max: 8, step: 0.1 },           // m/s, how hard the scoop is thrown
  dirtEdgeSharp: { value: 0.18, min: 0.02, max: 0.5, step: 0.01 },    // how soft the dirt's edge is drawn (0.5 a wide fade, small a crisp edge)
  dirtEdgeFade: { value: 0.03, min: 0.005, max: 0.3, step: 0.005 },  // m, dirt thinner than this fades into the floor
  dirtContactDamp: { value: 0.35, min: 0, max: 0.95, step: 0.05 },   // share of a grain's sideways speed lost each frame it touches ground or grains
  dirtImpactShare: { value: 0.05, min: 0, max: 1, step: 0.05 },     // share of a hit's energy a solid takes when it lands on dirt
  dirtDampAbove: { value: 1.2, min: 0, max: 10, step: 0.1 },         // m/s, a grain faster than this on contact is landing, and loses its splash
  dirtSinkGap: { value: 0.04, min: 0.02, max: 1, step: 0.01 },        // m, a grain at rest this close above the dirt sinks into it (a resting heap melts in as it lands)
  dirtPeakAngle: { value: 24, min: 5, max: 60, step: 1 },             // deg, a cell standing above its neighbours' mean by more than this slope over a cell is rounded off
  dirtBuryDamp: { value: 4, min: 0, max: 30, step: 0.5 },            // 1/s, how fast dirt takes the motion of a solid sunk in it (times how deep it sits)
  dirtGrainDrag: { value: 0.5, min: 0, max: 5, step: 0.05 },        // share of a touching dirt grain's mass a solid must carry along each step (loose dirt damps what moves in it)
  dirtShedGap: { value: 0.01, min: 0.001, max: 0.1, step: 0.001 },  // m, dirt standing more than this above the underside of a solid over it is pushed out beside it
  dirtUnderFace: { value: 0.1, min: 0, max: 0.9, step: 0.05 },      // a face whose normal points down by more than this is a solid's underside, which dirt holds up; a steeper face is a side, which dirt only presses against
  dirtBuriedGap: { value: 0.015, min: 0, max: 0.3, step: 0.005 },   // m, a solid under two dirt cells across with dirt this far above its underside is buried: the dirt it lies in is held down to it
  dirtHoldGap: { value: 0.15, min: 0, max: 0.5, step: 0.01 },       // m, a solid this close above the dirt holds its cells: no dirt goes under it
  dirtSpecks: { value: 32, min: 4, max: 64, step: 1 },               // tiny grains drawn for each simulated grain (read on reset; half on touch)
  dirtSpeckSize: { value: 0.012, min: 0.005, max: 0.06, step: 0.001 },// m, a tiny grain's radius
  dirtSpeckSpread: { value: 1.4, min: 0.5, max: 2, step: 0.05 },    // how far a grain's tiny grains spread, times its radius
  dirtStreak: { value: 0.12, min: 0, max: 1, step: 0.01 },           // tiny grains string out along the motion, per m/s
  dirtDensity: { value: 1600, min: 800, max: 2500, step: 10 },        // kg/m^3
  craterShare: { value: 0.5, min: 0, max: 1, step: 0.05 },           // share of a strike's dug dirt thrown as grains
  digToughness: { value: 20000, min: 1000, max: 1000000, step: 1000 },// J per m^3 of dirt a strike moves


  axeAngle: { value: 0, min: -90, max: 90, step: 5 },                 // deg: the blade's tilt, 0 across, 90 straight down (wheel or X)
  axeAutoTilt: { value: 1, min: 0, max: 1, step: 1 },                // 1: a log or branch that is down is always cut across its length, whatever the tilt; 0: the tilt is yours

  // ---- Axe: a blade that cuts a slot in the plane of its swing ----------------------------------
  axeEnergy: { value: 300, min: 10, max: 20000, step: 10 },           // J in one swing
  axeBladeLength: { value: 0.2, min: 0.02, max: 1, step: 0.01 },      // m: the cut is this long, along the edge
  axeBladeWidth: { value: 0.04, min: 0.005, max: 0.2, step: 0.005 },  // m: the slot it opens is this wide
  axeCutShare: { value: 0.5, min: 0.05, max: 1, step: 0.05 },         // share of the swing spent cutting
  axeAcrossGrain: { value: 2.5, min: 0.2, max: 20, step: 0.1 },       // times the toughness, cutting across wood's grain
  axeAlongGrain: { value: 0.12, min: 0.01, max: 5, step: 0.01 },      // times the toughness, splitting along it
  axeMaxDepth: { value: 1.2, min: 0.05, max: 4, step: 0.05 },         // m: no blow reaches further
  axeMinDepth: { value: 0.004, min: 0, max: 0.05, step: 0.001 },      // m: a shallower bite glances off
  axeChipSpeed: { value: 3, min: 0, max: 15, step: 0.5 },             // m/s the chips fly back out of the cut
  axeChipLength: { value: 0.08, min: 0.02, max: 0.5, step: 0.01 },    // m: the slot's wood comes out in chips this long

  // ---- Tree: a trunk on its roots, branches, leaves -----------------------------------------------
  treeLeafRadius: { value: 0.6, min: 0.2, max: 1.5, step: 0.05 },     // m: each leafy cluster
  leafDensity: { value: 25, min: 1, max: 200, step: 1 },              // kg/m^3 of a cluster: leaves, twigs and air
  woodBendStrength: { value: 6e6, min: 1e5, max: 1e8, step: 1e5 },    // Pa: what is left of a cut trunk breaks past this
  treeSway: { value: 0.12, min: 0, max: 1, step: 0.01 },              // m: lean and wind added to the lever on what is left

  // ---- First person: walk the room with the axe in hand ---------------------------------------
  fpEyeHeight: { value: 1.65, min: 0.5, max: 2.5, step: 0.05 },       // m above the ground you stand on
  fpRadius: { value: 0.28, min: 0.1, max: 0.6, step: 0.01 },          // m: how wide you are
  fpWalkSpeed: { value: 3.2, min: 0.5, max: 10, step: 0.1 },          // m/s
  fpRunSpeed: { value: 6, min: 1, max: 15, step: 0.1 },               // m/s holding Shift
  fpLookSpeed: { value: 0.0025, min: 0.0005, max: 0.01, step: 0.0001 }, // rad per pixel the mouse moves
  fpFov: { value: 70, min: 40, max: 100, step: 1 },                   // deg, top to bottom
  fpReach: { value: 1.9, min: 0.8, max: 4, step: 0.05 },              // m from the eye the axe can reach
  fpSwingTime: { value: 0.42, min: 0.15, max: 1.5, step: 0.01 },      // s for a whole swing, wind-up to back at rest
  fpStepHeight: { value: 0.3, min: 0, max: 0.8, step: 0.01 },         // m you step up onto without jumping
  fpStickRadius: { value: 85, min: 40, max: 200, step: 5 },           // px: how far the walk stick's knob travels (on a touch screen)
  fpStickRun: { value: 0.9, min: 0.5, max: 1, step: 0.05 },           // share of the stick's reach past which you run
};
