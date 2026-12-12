<!-- PROTOTYPE - NOT FOR PRODUCTION -->
# KILL SHOW LIVE: source map

`index.html` holds only the page (HTML, CSS, HUD elements) and the loader. The loader loads `assets/*.js`, then runs
the files below **in this order**. They are plain scripts sharing one global scope, so a file may only use, at load
time, names defined in files above it. Calls inside functions can reach any file.

| # | File | Owns | Key names |
|---|---|---|---|
| 1 | `config.js` | **every tuning number**, difficulty, saved options | `CFG`, `DIFF`, `OPT` |
| 1b | `models.js` | set-piece 3D models from assets/models.js: `model(key)` builds and shares one, `placeModel` fits one to a box | `model`, `placeModel` |
| 2 | `scene.js` | renderer, camera, studio walls, signs, TV screens, enemy hatches and their warning lamps, builds the 9 sets from `assets/levels.js` (a saved editor draft wins; `?set=NAME` starts on that set) and the run path | `LAYOUTS`, `plat`, `stairs`, `addWall`, `RUN`, `roomAt`, `floorAt` |
| 3 | `gore.js` | particle pools (gibs, blood, flames), floor splats and pools, flying meat | `emit`, `splat`, `blood`, `sparks`, `flingMeat` |
| 4 | `enemy-art.js` | enemy drawings, AI art slicing, voxel templates, per-part sprites, poses, wounds | `ART`, `enemyArt`, `template`, `spriteParts`, `attachSprite`, `ownSprite`, `wound`, `setFrame` |
| 5 | `enemies.js` | spawning, limb loss, kills and death types (fall, gib, zap, burn, ash), damage | `spawnEnemy`, `detach`, `killEnemy`, `updateDying`, `damageBody` |
| 6 | `combat.js` | aggression loop (health drain, frenzy, stagger, glory kills), boss fight, gunner tracers, combo meter, hit-direction glow, firing (hitscan, nails, rockets), power guns, explosions, pickups and gun drops | `updateBoss`, `fire`, `hitscan`, `fireBeam`, `explode`, `dropGun`, `zoneGuns` |
| 7 | `sets.js` | riot shields, bloater acid, wave mix, hazards (saw, flame, press, sweeper, Live Wire), rooms, doors, waves (each from 1–2 walls, siren-warned, spawned in bursts with lulls; `CFG.burst`) | `WAVE_MIX`, `HAZ`, `startRoom`, `startWave`, `openNext` |
| 7b | `dressing.js` | set dressing: the studio audience in stands above every wall (bobbing, jumping with the crowd noise), lighting trusses and the ON AIR sign under the high ceiling, painted floors (logo ring, lane and track lines, Colosseum sand, old stains), blob shadows, the jumbotron with the drone's live feed, confetti and pyro jets, moving barriers (reshuffled each wave), haze | `stands`, `updateDressing`, `renderFeeds`, `confettiBurst`, `pyro`, `barriersShuffle`; tuning in `CFG.dress` |
| 7c | `fx.js` | tracers, bullet holes, per-type enemy glows, the set intro sweep, screen effects (colour split on big hits, low-health pulse, TV scanlines) | `tracer`, `bulletHole`, `addGlow`, `introStart`, `aberrate`; tuning in `CFG.fx` |
| 7d | `firevol.js` | volumetric fire, ported from the Blender Fire shader: a ray-marched box (molotov pools, burning bodies, the flamethrower jet), drawn at reduced resolution | `fireVol`, `fireVolEnd`, `FV`, `bodyFire`, `jetMake`, `jetOn`, `jetStep`, `JET` |
| 7e | `arcflux.js` | lightning bolts ported from ARCFLUX Lite (Godot, MIT): branched midpoint-displaced ribbons with core, halo, leader, restrikes and end flares; used by every tesla arc | `afBolt`, `afUpdate`, `AF` |
| 8 | `viewmodel.js` | first-person gun art and animation (recoil, smoke, microwave turn), molotov fire | `VMCFG`, `drawAnimatedGun`, `vmFired`, `updateFires` |
| 9 | `update.js` | player damage and movement, enemy AI and animation, enemy projectiles | `hurt`, `updatePlayer`, `updateEnemies`, `updateProjectiles` |
| 10 | `show.js` | HUD text, pop-ups, high scores, game over, prizes and power-ups, Rampage, kill callouts, announcer lines, set tally, bonus round | `pop`, `announce`, `endGame`, `PRIZES`, `claimPrize`, `onKill`, `LINES`, `VO_KEY`, `say`, `startBonus` |
| 10b | `juice.js` | dash, jump pads, combo speed, hit-stop, kill-cam, audience meter, camera drone, style rank | `tryDash`, `jumpPads`, `hitStop`, `killCam`, `audience`, `audienceVerdict`, `drone`, `styleKill`, `RANKS` |
| 10b2 | `body.js` | the player's visible legs (looking down, walk cycle) and the slide | `trySlide`, `updateSlide`, `drawLegs`, `eyeHeight` |
| 10c | `vote.js` | audience vote between sets (arena, enemies, trap, bonus feature), route re-planning, trap swapping, bonus features (exploding, gore, low gravity, blackout) | `startVote`, `applyVote`, `swapHazard`, `MOD`, `modStart`, `updateMods` |
| 10d | `spectacle.js` | crowd throws (gifts, bottles), champion mini-bosses, mid-set twists (sudden death) | `crowdTurn`, `spawnChampion`, `planTwist`, `startTwist` |
| 10e | `wheel.js` | the Wheel of Fate: drops onto the stage after a vote; E spins it for a one-set modifier (`WHEEL`) | `spawnWheel`, `tryWheel`, `updateWheel`, `wheelEnd` |
| 11 | `audio.js` | music, sample playback, crowd bed, audio init (announcer TV filter + reverb), synth fallbacks, sound volumes | `setMusic`, `play`, `updateCrowd`, `initAudio`, `SYN`, `SFX_GAIN`, `LOOPED` |
| 12 | `input.js` | keyboard, mouse, gamepad, touch, title / pause / options menus | `pollInput`, `go`, `showTitle`, `showOptions` |
| 12b | `post.js` | bloom: copies the finished frame, blurs what is over the threshold and adds it back over the screen | `renderFrame`; tuning in `CFG.bloom` |
| 13 | `main.js` | the frame loop, enemy-art warm-up, self-test | `frame`, `selfTest` |

## Where to change things

| To change | Look in |
|---|---|
| speeds, health, damage, spawn rates, timers | `config.js` (`CFG`) |
| health drain, kill heals, frenzy, glory kills | `config.js` (`CFG.aggro`), `combat.js` (`updateAggro`, `tryGlory`) |
| an arena's layout | `assets/levels.js`, or the set editor (`editor.html` + `src/editor.js`, from the title screen: pieces, traps, props, hatches, set size/look/trap choice, new sets, reach and spawn-path overlays, a 3D preview); `inner` sizes its traps, `tex` picks its wall art. Check with `node tools/levels-check.cjs`, draw with `node tools/levels-map.cjs` (PNGs in `tools/maps/`) |
| which enemies appear in which set | `sets.js` (`WAVE_MIX`, `pickEnemy`) |
| a weapon's stats | `config.js` (`CFG.weapons`) |
| a weapon's on-screen animation | `viewmodel.js` (`VMCFG`, `drawAnimatedGun`) |
| what a weapon does when fired | `combat.js` (`fire`, `hitscan`, `fireBeam`) |
| enemy behaviour | `update.js` (`updateEnemies`) |
| how enemies die | `enemies.js` (`killEnemy`, `updateDying`) |
| announcer lines and when they play | `show.js` (`LINES`, `VO_KEY`, `onKill`) |
| a sound's volume | `audio.js` (`SFX_GAIN`) |
| HUD look | `index.html` (CSS) and `show.js` |
| art and audio themselves | `assets/*.js`; see `provenance.yaml` |

| Big Chopper (Bake-Off champion) | `src/chopper.js` (rig, arm IK onto the flamethrower, modes idle / fire / sweep / emerge / die), data `assets/chopper.js` from `tools/rig-chopper.py`; preview `tools/chopper.html`. His fight: `src/chopperfight.js` (emerge, attack cycle, damage hooks in combat.js, clear check in sets.js), tuning `CFG.chopper`; arena BIG CHOPPER'S COOKOFF in `assets/levels.js` (a test set: `?set=` only). |
