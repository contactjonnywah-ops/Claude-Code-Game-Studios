// PROTOTYPE - NOT FOR PRODUCTION
// Question: Does scooping very tiny voxels with a first-person shovel feel good, and run smoothly, in the browser?
// Date: 2026-12-06
window.CONFIG = {
  seed: 1,
  shovel_radius: { value: 5, min: 2, max: 10, step: 1 },        // voxels; scoop sphere
  shovel_capacity: { value: 500, min: 50, max: 3000, step: 50 }, // voxels per load
  reach: { value: 3, min: 1, max: 6, step: 0.25 },              // metres
  pour_rate: { value: 60, min: 5, max: 400, step: 5 },           // voxels dropped per step
  mud_spread: { value: 2, min: 1, max: 4, step: 1 },             // cells sideways a mud voxel slides (flatter piles)
  dirt_spread: { value: 1, min: 1, max: 3, step: 1 },            // same for loose dirt and clay
  settle_budget: { value: 6000, min: 500, max: 40000, step: 500 },// granular voxel updates per step
  remesh_per_frame: { value: 12, min: 1, max: 64, step: 1 },     // chunk rebuilds per frame
  move_speed: { value: 3.2, min: 1, max: 8, step: 0.1 },         // m/s
  jump_speed: { value: 4.2, min: 1, max: 8, step: 0.1 },         // m/s
  gravity: { value: 14, min: 4, max: 30, step: 0.5 },            // m/s^2
  step_up: { value: 0.35, min: 0, max: 0.8, step: 0.05 },        // metres the player walks up without jumping
  mouse_sens: { value: 0.0022, min: 0.0005, max: 0.006, step: 0.0001 },
  volume: { value: 0.5, min: 0, max: 1, step: 0.05 },
};
