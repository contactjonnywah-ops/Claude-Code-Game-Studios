// PROTOTYPE - NOT FOR PRODUCTION
// Question: Does going from mining by hand to a small line of machines that repairs the pod feel satisfying?
// Date: 2026-12-12
// Every tuning value lives here, each with value, min, max and step. The game reads them live
// through tune.<name> (index.html); the tweak panel, an add-on, writes them back here.
window.CONFIG = {
  seed: 1, // every gameplay random call reads rng(), seeded from this (or ?seed= in the address)
  volume: { value: 0.5, min: 0, max: 1, step: 0.05 },

  // ---- Player ----
  moveSpeed: { value: 4.5, min: 2, max: 9, step: 0.1 },        // tiles per second
  reach: { value: 2.6, min: 1.2, max: 5, step: 0.1 },          // tiles: how far a hand can mine or use
  carryCap: { value: 60, min: 10, max: 200, step: 5 },          // most of one kind the player can carry
  handMineTime: { value: 0.8, min: 0.2, max: 3, step: 0.05 },   // seconds per item mined by hand
  cutterMineMult: { value: 0.5, min: 0.2, max: 1, step: 0.05 }, // mining time multiplier with the power cutter

  // ---- Machines ----
  drillTime: { value: 2.2, min: 0.5, max: 8, step: 0.1 },       // seconds per item a drill mines
  smeltTime: { value: 2.6, min: 0.5, max: 8, step: 0.1 },       // seconds per plate or glass
  smelterInputCap: { value: 8, min: 1, max: 30, step: 1 },      // items a smelter holds waiting
  smelterOutputCap: { value: 6, min: 1, max: 30, step: 1 },     // finished items before it shows "blocked"
  beltSpeed: { value: 1.6, min: 0.4, max: 5, step: 0.1 },       // tiles per second
  beltSpacing: { value: 0.34, min: 0.2, max: 1, step: 0.02 },   // tile lengths between items on a belt
  scrapPerWreck: { value: 6, min: 1, max: 20, step: 1 },        // scrap in each piece of wreckage

  // ---- Costs (what each building or tool takes from what you carry) ----
  drillScrap: { value: 4, min: 0, max: 20, step: 1 },
  drillOre: { value: 4, min: 0, max: 20, step: 1 },
  smelterOre: { value: 8, min: 0, max: 30, step: 1 },
  smelterScrap: { value: 4, min: 0, max: 20, step: 1 },
  beltOre: { value: 1, min: 0, max: 5, step: 1 },               // per belt tile
  lampPlate: { value: 4, min: 0, max: 20, step: 1 },
  lampGlass: { value: 2, min: 0, max: 20, step: 1 },
  cutterPlate: { value: 5, min: 0, max: 30, step: 1 },
  linerPlate: { value: 4, min: 0, max: 30, step: 1 },
  linerGlass: { value: 4, min: 0, max: 30, step: 1 },

  // ---- The goal: the pod's three systems ----
  hullPlates: { value: 20, min: 1, max: 100, step: 1 },
  scrubberGlass: { value: 10, min: 1, max: 100, step: 1 },
  heaterPlates: { value: 10, min: 0, max: 100, step: 1 },
  heaterGlass: { value: 5, min: 0, max: 100, step: 1 },

  // ---- Needs ----
  warmthDrain: { value: 0.5, min: 0.05, max: 5, step: 0.05 },   // warmth per second away from heat, by day
  warmthRegen: { value: 14, min: 1, max: 50, step: 1 },         // warmth per second inside a heat ring
  nightColdMult: { value: 3, min: 1, max: 8, step: 0.1 },       // how much faster warmth falls at night
  nightRamp: { value: 0.5, min: 0, max: 3, step: 0.1 },         // each night after the first is this much colder
  linerWarmthMult: { value: 0.6, min: 0.1, max: 1, step: 0.05 },// warmth drain with the thermal liner
  airDrain: { value: 0.22, min: 0.02, max: 3, step: 0.02 },     // air per second away from the pod, until the scrubber works
  airRefill: { value: 18, min: 1, max: 60, step: 1 },           // air per second beside the pod
  podAirRadius: { value: 3.2, min: 1.5, max: 8, step: 0.1 },    // tiles from the pod's centre
  ventRadius: { value: 2.6, min: 1, max: 6, step: 0.1 },        // tiles: the thermal vent's heat ring
  lampRadius: { value: 3.4, min: 1, max: 8, step: 0.1 },        // tiles: a heat lamp's ring
  podHeatRadius: { value: 6.5, min: 2, max: 12, step: 0.1 },    // tiles: the repaired heater's ring
  blackoutTime: { value: 3, min: 1, max: 8, step: 0.5 },        // seconds of black before waking at the pod
  wakeWarmth: { value: 60, min: 10, max: 100, step: 5 },        // warmth on waking

  // ---- Day and night ----
  dayLength: { value: 600, min: 60, max: 1800, step: 10 },      // seconds from dawn to dusk (dusk at minute 10)
  duskLength: { value: 30, min: 5, max: 120, step: 5 },
  nightLength: { value: 180, min: 30, max: 600, step: 10 },     // Normal difficulty
  dawnLength: { value: 20, min: 5, max: 120, step: 5 },

  // ---- Difficulty: 0 Easy, 1 Normal, 2 Hard ----
  difficulty: { value: 1, min: 0, max: 2, step: 1 },
  easyDrainMult: { value: 0.6, min: 0.1, max: 1, step: 0.05 },  // drain rates on Easy
  hardDrainMult: { value: 1.6, min: 1, max: 4, step: 0.05 },    // drain rates on Hard
  easyNightMult: { value: 0.67, min: 0.2, max: 1, step: 0.05 }, // night length on Easy
  hardNightMult: { value: 1.33, min: 1, max: 3, step: 0.05 },   // night length on Hard

  // ---- Camera ----
  camAngle: { value: 55, min: 30, max: 85, step: 1 },           // degrees above the ground
  camDist: { value: 16, min: 8, max: 30, step: 0.5 },           // tiles from the player
  camMin: { value: 9, min: 5, max: 20, step: 0.5 },
  camMax: { value: 26, min: 12, max: 40, step: 0.5 },
};
