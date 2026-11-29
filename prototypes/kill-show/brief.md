<!-- PROTOTYPE - NOT FOR PRODUCTION -->
# KILL SHOW LIVE — brief

An 18+ arena FPS set on a murderous TV game show. The arena is a 3x3 grid of studio sets. When you enter a set, its doors lock and waves of enemies spawn from every wall. Clear all 9 sets to win; the last set has a boss. Each enemy is built from about 350 voxels. Shots carve holes that show red meat inside, limbs and heads break off as bleeding chunks, and rockets blow everything into gibs. The game renders at low resolution with big pixels, in the style of Doom, Duke Nukem 3D and Blood.

**Play:** open `index.html` in a desktop browser. It runs offline from file://. Controls: WASD, mouse, click, 1–5 (chainsaw, SMG, shotgun, molotov, rocket launcher).
**Check:** `node check.cjs` (needs Playwright) runs the voxel-damage self-test and a scripted fight, and fails on any JS error.
**Tuning:** the `CFG` object at the top of the script in `index.html`. **Enemies:** grunt, gunner, crawler (packs, set 2+), bloater (acid burst on death, set 3+), riot (front shield, slow turn, set 4+), boss. **Hazards** (one per set, live only during its fight, hurt enemies too): Buzzsaw Alley, The Barbecue, The Press, The Sweeper, Live Wire. **Show:** 44 m sets with 16 enemy hatches; sprees and multi-kills drop prizes (health, ammo, double damage, rapid fire, shield, speed); a spoken announcer; a results card after each set. **Options** (title or pause screen): difficulty, volume, gore level, pixel size, screen shake — saved in the browser.
