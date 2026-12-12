// PROTOTYPE - NOT FOR PRODUCTION
// Question: Do four materials that each break and flow by their own rules make you want to keep wrecking?
// Date: 2026-12-12
// Every tuning value lives here, each with value, min, max and step. The game reads them live
// through tune.<name> (index.html, sim.js); the tweak panel, an add-on, writes them back here.
// Sources for the physical defaults are noted per line (see brief.md for the research links).
window.CONFIG = {
  seed: 1, // every gameplay random call reads rng(), seeded from this (or ?seed= in the address)
  volume: { value: 0.5, min: 0, max: 1, step: 0.05 },

  // ---- World ------------------------------------------------------------------------------
  gravity: { value: 9.81, min: 1, max: 20, step: 0.1 },          // m/s^2
  maxStepsPerFrame: { value: 3, min: 1, max: 6, step: 1 },        // physics steps per drawn frame before time is dropped

  // ---- Player -----------------------------------------------------------------------------
  walkSpeed: { value: 5, min: 1, max: 12, step: 0.5 },            // m/s
  sprintSpeed: { value: 9, min: 2, max: 20, step: 0.5 },          // m/s with Shift
  jumpSpeed: { value: 5.2, min: 1, max: 12, step: 0.1 },          // m/s
  eyeHeight: { value: 1.65, min: 1, max: 2.5, step: 0.05 },       // m
  lookSpeed: { value: 0.0022, min: 0.0005, max: 0.01, step: 0.0001 }, // rad per mouse pixel
  keyLookSpeed: { value: 1.8, min: 0.5, max: 5, step: 0.1 },      // rad/s for arrow-key look
  touchLookSpeed: { value: 0.006, min: 0.001, max: 0.02, step: 0.0005 }, // rad per logical pixel dragged
  stickRadius: { value: 70, min: 30, max: 140, step: 5 },          // logical pixels from the stick's centre to its rim
  reach: { value: 4.5, min: 2, max: 10, step: 0.5 },              // m, hammer reach

  // ---- Dirt: granular heightfield + particles (angle of repose; Sand-racer uses 34/31 deg) ---
  reposeDry: { value: 34, min: 20, max: 60, step: 1 },            // deg, static angle: dry dirt starts to slide above this
  reposeDryDyn: { value: 31, min: 15, max: 55, step: 1 },         // deg, dynamic angle: a slide settles at this
  reposeWet: { value: 46, min: 20, max: 75, step: 1 },            // deg, wet dirt holds steeper (capillary cohesion)
  reposeWetDyn: { value: 42, min: 15, max: 70, step: 1 },         // deg
  slumpRate: { value: 0.35, min: 0.05, max: 1, step: 0.05 },      // share of the excess moved per step (avalanche speed)
  dryRate: { value: 0.02, min: 0, max: 0.5, step: 0.005 },        // wetness lost per second
  dirtFriction: { value: 0.75, min: 0, max: 1, step: 0.05 },      // particle ground friction (0 slides, 1 sticks)
  dirtStatic: { value: 0.55, min: 0, max: 1.5, step: 0.05 },      // particle-particle static friction coefficient
  dirtDepositSpeed: { value: 0.45, min: 0.05, max: 2, step: 0.05 },// m/s, a dirt particle slower than this settles into the ground
  dirtDepositSteps: { value: 12, min: 1, max: 120, step: 1 },     // steps it must stay slow
  craterEjectFrac: { value: 0.22, min: 0, max: 1, step: 0.02 },   // share of a crater's dirt thrown as particles (rest makes the rim)
  craterMaxParticles: { value: 260, min: 0, max: 1500, step: 10 },

  // ---- Water: Position Based Fluids (Macklin & Muller 2013) --------------------------------
  pbfIterations: { value: 3, min: 1, max: 8, step: 1 },           // density solver iterations per step (paper: 3-4)
  pbfRelax: { value: 0.08, min: 0.001, max: 1, step: 0.005 },     // constraint softness (epsilon), share of the rest gradient
  xsph: { value: 0.06, min: 0, max: 0.5, step: 0.01 },            // XSPH viscosity
  waterGroundFriction: { value: 0.04, min: 0, max: 1, step: 0.01 },
  maxParticles: { value: 6500, min: 500, max: 12000, step: 100 },
  pourRate: { value: 3, min: 1, max: 12, step: 1 },               // particles per step while pouring
  pourSpeed: { value: 5, min: 0, max: 15, step: 0.5 },            // m/s
  erosionRate: { value: 0.0006, min: 0, max: 0.01, step: 0.0001 },// m of dirt a fast particle lifts per step
  erosionSpeed: { value: 1.6, min: 0.2, max: 6, step: 0.1 },      // m/s before water starts to carry dirt
  sedimentMax: { value: 0.004, min: 0, max: 0.05, step: 0.001 },  // m^3 of dirt one particle can carry
  buoyCount: { value: 8, min: 2, max: 30, step: 1 },              // water neighbours that mean a voxel is fully under water
  waterDrag: { value: 2.2, min: 0, max: 20, step: 0.1 },          // 1/s velocity damping under water
  coupling: { value: 0.04, min: 0, max: 1, step: 0.01 },          // how hard water pushes bodies

  // ---- Materials (densities in kg/m^3) ------------------------------------------------------
  rockDensity: { value: 2600, min: 500, max: 5000, step: 50 },    // granite ~2650
  woodDensity: { value: 560, min: 200, max: 1200, step: 10 },     // pine ~500-600: floats
  leafDensity: { value: 120, min: 20, max: 1000, step: 10 },
  ironDensity: { value: 7800, min: 1000, max: 12000, step: 100 },
  // Energy (J) one voxel (25 cm cube) needs: to be crushed to dust, and to break a bond
  rockCrushE: { value: 9000, min: 500, max: 50000, step: 100 },
  rockBondE: { value: 1200, min: 50, max: 10000, step: 10 },
  rockChunkVox: { value: 14, min: 2, max: 60, step: 1 },           // voxels per Voronoi chunk (rock breaks chunky)
  woodCrushE: { value: 2200, min: 200, max: 20000, step: 100 },
  woodCrossE: { value: 170, min: 10, max: 5000, step: 10 },       // across the grain: splits easily
  woodAlongE: { value: 1700, min: 50, max: 20000, step: 50 },     // along the grain: fibres are strong
  grainStretch: { value: 2.2, min: 1, max: 5, step: 0.1 },        // cracks run this much further along the grain
  splinterCut: { value: 0.09, min: 0, max: 1, step: 0.02 },       // chance a split fibre also snaps (splinter length)
  leafCrushE: { value: 60, min: 1, max: 2000, step: 5 },
  leafBondE: { value: 25, min: 1, max: 2000, step: 5 },
  // Support: how much support a voxel loses per step away from the ground (Valheim / 7 Days style)
  lossUpRock: { value: 0.004, min: 0, max: 0.5, step: 0.001 },
  lossSideRock: { value: 0.19, min: 0.01, max: 1, step: 0.01 },   // stone spans ~1.3 m unsupported
  lossDownRock: { value: 0.45, min: 0.01, max: 1, step: 0.01 },   // stone is weak hanging (tension)
  lossUpWood: { value: 0.008, min: 0, max: 0.5, step: 0.001 },
  lossSideWood: { value: 0.075, min: 0.01, max: 1, step: 0.005 }, // timber spans ~3.3 m
  lossDownWood: { value: 0.06, min: 0.01, max: 1, step: 0.01 },
  lossLeaf: { value: 0.12, min: 0.01, max: 1, step: 0.01 },
  looseMax: { value: 60, min: 0, max: 400, step: 5 },              // voxels: a piece this small cut free by a hit is rubble, even resting on the ground
  toppleMargin: { value: 0.5, min: 0, max: 2, step: 0.05 },       // in voxels: how far the centre of mass may sit outside its footing

  // ---- Rigid bodies (voxel clusters as sphere sets, GPU Gems 3 ch. 29 style) ----------------
  sphereRadius: { value: 0.13, min: 0.08, max: 0.2, step: 0.005 },// m, collision sphere per 25 cm voxel
  solverIterations: { value: 5, min: 1, max: 16, step: 1 },
  restitution: { value: 0.12, min: 0, max: 1, step: 0.02 },
  friction: { value: 0.6, min: 0, max: 1.5, step: 0.05 },
  baumgarte: { value: 0.25, min: 0, max: 1, step: 0.05 },
  posCorrect: { value: 0.45, min: 0, max: 1, step: 0.05 },        // share of an overlap removed per step (split impulse)
  maxBias: { value: 2.5, min: 0.1, max: 10, step: 0.1 },          // m/s cap on penetration push-out
  linDamp: { value: 0.02, min: 0, max: 1, step: 0.01 },           // 1/s
  angDamp: { value: 0.6, min: 0, max: 5, step: 0.05 },            // 1/s
  sleepSpeed: { value: 0.14, min: 0.01, max: 1, step: 0.01 },     // m/s
  sleepSteps: { value: 40, min: 5, max: 300, step: 5 },
  wakeSpeed: { value: 0.6, min: 0.05, max: 5, step: 0.05 },
  impactMinSpeed: { value: 6.5, min: 1, max: 20, step: 0.5 },     // m/s before a landing damages anything
  impactMinE: { value: 1500, min: 0, max: 50000, step: 100 },     // J below which a landing breaks nothing
  rollDamp: { value: 6, min: 0, max: 30, step: 0.5 },             // 1/s spin lost while touching something (rolling resistance)
  impactFrac: { value: 0.35, min: 0, max: 2, step: 0.05 },        // share of landing energy that breaks things
  maxBodies: { value: 520, min: 50, max: 2000, step: 10 },

  // ---- Tools ------------------------------------------------------------------------------
  hammerEnergy: { value: 2400, min: 100, max: 20000, step: 100 }, // J per swing (a sledgehammer swing is ~1-3 kJ)
  hammerRate: { value: 0.32, min: 0.1, max: 2, step: 0.02 },      // s between swings
  cannonSpeed: { value: 38, min: 5, max: 120, step: 1 },          // m/s
  cannonRadius: { value: 0.17, min: 0.05, max: 0.5, step: 0.01 }, // m (iron: ~160 kg)
  cannonRate: { value: 0.7, min: 0.1, max: 5, step: 0.05 },       // s between shots
  ballImpactFrac: { value: 0.55, min: 0, max: 1, step: 0.05 },    // share of the ball's energy spent per hit
  ballSlowdown: { value: 0.62, min: 0, max: 1, step: 0.02 },      // speed kept after punching through
  bombEnergy: { value: 260000, min: 5000, max: 2000000, step: 5000 }, // J
  bombFuse: { value: 2.2, min: 0.2, max: 8, step: 0.1 },          // s
  bombThrow: { value: 13, min: 2, max: 40, step: 0.5 },           // m/s
  bombRate: { value: 0.6, min: 0.1, max: 5, step: 0.05 },
  blastCoupling: { value: 1.2, min: 0.1, max: 5, step: 0.1 },     // share of blast energy a voxel face takes (1/d^2 spread)
  blastRadius: { value: 4.5, min: 1, max: 15, step: 0.25 },       // m, the shove reaches this far
  blastKick: { value: 16, min: 0, max: 60, step: 1 },             // m/s given to a light piece at the centre
  blastParticleKick: { value: 13, min: 0, max: 50, step: 1 },     // m/s given to water and dirt at the centre
  craterRadius: { value: 2.0, min: 0.3, max: 6, step: 0.1 },      // m
  craterDepth: { value: 1.15, min: 0.1, max: 4, step: 0.05 },     // m
  spawnRate: { value: 0.45, min: 0.1, max: 3, step: 0.05 },       // s between rock or wood drops
  logLength: { value: 14, min: 4, max: 24, step: 1 },             // voxels (25 cm each)
  boulderSize: { value: 5, min: 2, max: 9, step: 1 },             // voxels across

  // ---- Look -------------------------------------------------------------------------------
  chipLife: { value: 40, min: 2, max: 200, step: 1 },             // s debris chips stay
  maxChips: { value: 1600, min: 100, max: 5000, step: 50 },
  dustLife: { value: 1.6, min: 0.2, max: 6, step: 0.1 },          // s
  shake: { value: 0.35, min: 0, max: 2, step: 0.05 },             // camera shake per explosion
};
