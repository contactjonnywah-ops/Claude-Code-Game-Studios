<!-- PROTOTYPE - NOT FOR PRODUCTION -->
# KILL SHOW LIVE — handoff for the next session

Read this first. It replaces the chat history of the session that built the current state.

## Where things are
- Game: `prototypes/kill-show/` (Three.js r158 UMD, plain scripts, no build). Entry `index.html`.
- Branch: `claude/cool-cray-jli4g0`.
- Playable artifact (owned by the original account): https://claude.ai/artifact/SnqVBanc96RrFGGtxgEjb1. Another account cannot edit it unless it is shared with edit access; otherwise publish a new artifact from `index.html` with `root` = `prototypes/kill-show`.
- Design record: `design/game-brief.md` (copied as `brief.md`).

## How the code is laid out
- Script order is the `SRC` list in `index.html` (`"wonder", "stream", "entrance", "brutal", "props", ...`). Every script shares one global scope: a `const` or `function` name reused in two files breaks the game (this has happened: `dropGun`, `_e`, `hazeTex`, `_cv`).
- Assets are `window.*` data URIs in `assets/*.js`, loaded by the `F` list in `index.html` as `[src, KB, hash]`. After changing anything in `assets/`, run `node tools/stamp-assets.cjs`.
- All tuning lives in `src/config.js` (`CFG`). Systems added recently: `force` (per-weapon shot force), `brutal` (gashes, limp, disarm, stagger, crawl, dodge/charge/grab), `bleeder` (arterial jets), `props` (shootable props, lighting rigs), `entrance` (opening lift), `clips` (Mixamo clips), `drs` (dynamic resolution), `rim`, `stream` (set streaming and batching).
- 3D enemies: `src/foes.js` (rig, poses, hit reactions, ragdoll, spurts), `src/brutal.js`, clips via `clipPose`. Rigged models live in `assets/chars.js`.
- The convict comes from the user's Mixamo GLB via `python3 -I tools/rig-convict-mixamo.py <glb>` (needs `pip install DracoPy`). It folds the 52 Mixamo bones onto the game's 17 and exports the clips. Re-running it rewrites the `convict` entry.
- The models rest in a T-pose: any code-set arm pose must lower the arm first (`armDown`, see `brutalPose`'s `arm()` helper).

## Hard-won rules
- Never put a `//` comment mid-line: it silently deletes the rest of the line. Use `/* */`. Scan with:
  `grep -nP "//(?![^'\"\`]*['\"\`]).*?(;\s*(const|let|for|if|return)\s|\}\s*(if|else|for)\b|;\s*[A-Za-z_][\w.\[\]']*\s*[\(=+-])" src/*.js | grep -vP "^\S+:\d+:\s*//"`
- Objects that move after load must not be batched or streamed: give the top-level object `frustumCulled = false` (stream.js skips those), or call `propRelease(obj)` before changing a batched piece.
- Headless (swiftshader) game time runs about 6x slower than real time, and `setTimeout` can fire tens of seconds late (a barrel's blast is one): in Playwright tests wait on `gt`, not on wall-clock timeouts. A `setInterval` in the page can miss short game states; poll with `page.evaluate` instead. Calling `G.setWeapon` right before every `G.fire` in a test loop lands no hits: set the weapon once.
- `_e` is a game global: a test's `window._e` is shadowed by it. Use another name.
- A free camera can view anything headless: `renderer.render(scene, cam)` then `renderer.domElement.toDataURL()` in the same `page.evaluate`.
- Smoke check: `node check.cjs` from `prototypes/kill-show` (must print `errors []`). Disable the opening lift in tests with `CFG.entrance.on = false` before `G.go()`.

## How the user likes to work
- Very short replies; one word if possible.
- Commit and push only when they say so ("commit and push"). Commit bodies use `Story: kill-show prototype (design/game-brief.md)`.
- Every commit and push also updates this note (Latest changes, Open threads) in the same push.

## Latest changes
- Phone HUD: on touch screens the vote-rule badge (`#modtag`) sits small under ratings/set, clear of the pause button; it used to cover the wallet, health/ammo and ratings. Checked in Pixel 5 portrait and landscape screenshots.
- Heat haze: the final composite (`compMat` in post.js) wobbles the image above fire, using the fire buffer `rtF` as a mask. Strength `firevol.haze`; on for phones too.
- Cash glints: `cashGlint` in show.js pops a star sprite on prize and bonus cash (`bonus.glintEvery`, `glintSize`).
- Hot barrels: Shredder and Tesla build heat per shot (`VMCFG.heat`, `VM.heat`) and cool at `fx.heatCool`. The barrel glows orange (`source-atop` on the gun canvas) and smoke curls off it after you stop.
- Visual pass:
  - Floor blood soaks in and dries (`updateSoak` in gore.js, `CFG.bleed.soak*`/`dry*`).
  - Thicker grey rocket trails using `smokeTex` (`CFG.fx.trail*`, none within `trailFrom` m of the camera; `fxSprite` takes an optional texture).
  - Tesla: zapped model enemies flicker blue (`fx.zapGlow`); arcs striking the floor scorch it (`fx.zapScorch`).
  - Ground shadows for gib pieces, severed parts and cash (`dress.gibShadow`, `cashShadow`; shadow cap 260).
  - Gib pieces smear blood as they land and slide (`deaths.gibSmear`).
  - Arena haze: the fog colour is lifted by `vol.haze`, fog starts at `vol.hazeNear`, shafts are stronger.
  - Damage: a red arc round the crosshair points at the attacker (`hitArc`, `.harc`, `fx.hitArcT`); the edge bars now only warn of waves. Low health is dark edges with a heartbeat thump.
- Gib build-up capped (`CFG.gibCap`): past it the oldest gib pieces and corpses sink early (24 kills: 82 live pieces before, 28 on phone settings now).
- Molotov/napalm fire stretches along the throw, creeps forward as it spreads, and throws a smaller splash ahead (`firevol.splash*`).
- Blood jets on a blown-up enemy move onto the nearest flying piece instead of hanging where he stood.
- Grabs: only a crawling convict grabs (`brutalTryGrab` needs `e.crawl`); standing convicts just punch. The standing grab pose was removed; a crawler holds you in its crawl pose. Still slows (`brutal.grabSlow`) and hurts.
- Molotov, napalm and jet pools spread from a small splash to full size over `firevol.spreadT` (0.9 s, ease-out); fire, scorch and damage radius grow together. A jet pool replaced at the cap now burns down over ~1 s (`f.out`) instead of vanishing.
- Flamethrower floor pools keep landing during long fire: at the cap (`firevol.jetPools`, `jetPoolsLow` = 2 on phones) the oldest jet pool goes out at once and the new one lands. Before, new landings were dropped once the cap was full.
- Tesla lightning (`src/arcflux.js`, tuning `CFG.arcflux`): ARCFLUX Lite v1.0.7 (Godot addon, MIT, gennai) ported to Three.js. Branched midpoint-displaced bolts drawn as camera-facing ribbons (white core, blue halo, crackle), a leader that grows from the source, restrikes, afterglow, end flares and a blue `FXK.flash` on full bolts. `arc(a, b, short)` in combat.js now calls `afBolt`; the tesla beam passes `short` (thinner, calmer, no restrikes, fades fast because it strikes every 0.07 s). The old tube arcs are gone. A test that calls `fireBeam` directly must set `_s`/`_v2` first (camera position and direction), like `fire()` does.
- Fire rework: flamethrower jet lands as burning floor pools (`jetPool` in viewmodel.js, `firevol.jetPool*`). Set flame vents, decor fires and dressing pyros are volumetric (`fireVol`). Bake-Off ovens blast a jet shaped as a fireball (`firevol.oven`); the Big Chopper's flamethrower is a fat plume (`firevol.boss`, `bossJetW`) and his wall of fire is one long fire box (`bossWallW/H`). `fireVol` takes a depth; jets take a shape (`jetMake(w, l, {rad, burst, k, b})`). The pistol's star flash is off.
- Effects now use the user's FX kit (`vendor/three-fx.js` = three r160 + fxkit-three, built with esbuild; `FXK` in `src/post.js`, tuning `CFG.fxkit`): explosions, wall impacts, flesh hits (`hitBlood`), player and foe muzzle flashes (no sparks on the player's). `FXK.render` replaces `renderer.render`. The set-change `renderer.compile` skips `FXK.root` (kit volumes have no geometry; that was the end-of-round "morphAttributes" crash).
- Volumetric fire (`src/firevol.js`, tuning `CFG.firevol`), ported from the user's Fire_Shader.blend: ray-marched boxes on their own layer, drawn at half screen resolution (a third on phones) with interleaved-gradient jitter and a soft 4-tap upscale (`fireFrame` in `src/post.js`). Used for molotov pools (`molFire`), burning and ash-dying bodies (`bodyFire`) and the flamethrower jet (`jetFire`/`jetUpdate`: a thin dense stream that bursts into a billowing mass, falls under gravity, flies off on release; it replaced the FUEL blobs and `CFG.fuel`). The old FLAMES sprites are gone from those uses.
- Minigun firing frames: the painted flash's white rim is recoloured to an orange glow at load (`warmFlash`). The old hand-drawn star flash no longer draws on weapons with painted firing frames.
- Wheel of Fate has collision.
- Shader warm-up (`shaderWarm` in `src/main.js`): the first spawn, first severed limb and first kill compiled 6 shaders mid-fight (the gib hitch). On the title screen a tiny speck holds one of each model enemy plus the wound, stump, spurt, meat and smoke materials for a few frames; a headless check shows zero new programs through spawn, shot, wound, limb, gib, kill and explosion. `BRUTAL_TEX.meat` is now made up front. A new material added to enemies or gore must be added there too.
- Fallen jumbotron wreck now has collision: a box collider is pushed onto `walls` when it settles (blocks player and enemies), and the wreck clone left behind in the old set puts its hidden body box in `wallMeshes` (stops shots). Tested: a player dropped in the wreck's middle is pushed out to its edge.
- Kicked heads (`neckAt` / `neckBurst` in `src/update.js`, tuning `kick.drop`, `kick.burst`): small dark drops spray from the neck end when kicked and when the head hits the ground; the in-flight trickle also comes from the neck.
- Blood (`blood()` in `src/gore.js`) is now dark red, smaller drops in a short tight spray along the hit. Body shots spray only `hitSpray` (0.35) of the time; kills, headshots and explosions always do. Stump drips use the same colour.
- Torso wound decal (`brutalTex('gash')`): its ribs ran past the wound as white bars (looked like a white box on enemies); now clipped inside the wound, thinner and bone-coloured.
- Entrance lift: pale mist rises round you in the shaft and smoke pours out of the opening and pools on the stage (`entrance.mist`, `entrance.smoke`, `entrance.mistCol`). `fogPuff(x, y, z, rx, rz, yaw, vy, col)` in `src/wheel.js` is now general (wheel intro and entrance share it and its 90-puff cap).
- Spawn hitch: a model's mocap clips are decoded once per model (`R.clipsC`), not on every spawn.
- Artifact (private, for testing): https://claude.ai/artifact/Vw6DDbKHDhZzDixNrRTWfE now also carries editor.html, src/editor.js and assets/modeldims.js. Republish changed files with publish_files (patch). In the artifact the editor's Export/Save downloads are blocked by the viewer.
- Wheel of Fate intro (`spawnWheel` / `updateWheel` in `src/wheel.js`): no longer floats down through the rafters. A stage lift: two hinged doors (the trapdoor look, bigger, turned with the wheel) drop open into the floor over `wheel.open` s, then the wheel rises on a lift plate (smoothstep over `wheel.descend` = 9 s) that ends flush with the floor. Grey stage smoke (`smokeTex`, `FOG`, `fogPuff`/`updateFog`, tuning `wheel.fog`) rolls out of the pit and pools low across the stage. While it rises the three spotlights strobe (`wheel.strobe`) and sweep the stage (`wheel.sweep` m), closing onto the wheel as it arrives. If an `AI_SFX.wheel_rise` clip is added it plays as the doors open and the rise is stretched to end with it.
- Jumbotron destruction (end of `src/props.js`, `JUMBO`): pistol and other bullets smash its screens one by one (`hp.screen`, cracked-glass `jumboSmashMat`). Any explosion within reach (`jumbo.reach`) snaps the cable: it is thrown away from the blast, tips, crashes (crushes enemies under it: bosses/champions take half health; hurts the player), rolls onto its top and stops. It always ends `jumbo.clearR` (7.5 m) from the set centre, clamped inside the walls, so it never lands where the Wheel of Fate rises. A hidden body box (`HIDDEN` material, in `PROP_HITS`) stops rockets; bullets on it only spark. The next set gets a whole hanging jumbotron (`jumboHang`); the fallen one stays behind as a cable-less wreck clone.
- Wreckage builds up per set (`propWreck`, `wreckW`, `wreckDim`, `wreckSmoke`, `lampDrip`): broken speakers, lamps, crates, barrels and screens dim that set's lights, add smoke, and leave broken lamps dripping sparks. Only the set you stand in is affected; the next set starts clean.
- Crowd camera flashes on headshots, explosions and glory kills (`crowdFlash` in `src/dressing.js`, tuning `dress.flash*`).
- Test artifact published (private): https://claude.ai/artifact/Vw6DDbKHDhZzDixNrRTWfE (the working copy at the time, with a claude:search meta added to its index.html).
- Stump caps (`brutalStump` + `stumpFit` in `src/brutal.js`): were a small flat disc at the joint pivot, hidden inside the sleeve/trousers and leaving a see-through hole at the neck. Now a short closed meat plug: sized once per model and limb from the limb's own mesh where it starts (median edge, not the widest point), axis down the limb toward its next bone (the head: away from the neck), outer face flush with the cut, meat-and-bone texture on it, placed in the rest pose and carried onto the parent bone. Checked on the convict (arm, leg, head) with free-camera renders; looking straight down the collar a small gap still shows. Other rigged models untested.
- Barrels tested headless (three added to STUDIO A through an editor draft in localStorage `killshow-level-<name>`): a shot barrel explodes, sets off one 2 m away, leaves one 6 m away, kills a grunt beside it, and its collider and standing surface go. Fixed: barrels and crates were always built from y 0, so on a raised stage (STUDIO A's is 1.1 m) they were buried. They now start at `floorIn()` (stage, stage steps, platforms); `plat()` takes an optional base `y0`; the barrel blast and crate debris start at the piece's real height.
- Fight behaviours tested headless on one grunt (odds forced up): dodge sidesteps only while aimed at; grab holds, slows and hurts, and a hit makes him let go; the charge started fine but its 1.1 s ran out before it reached you, so it almost never landed. `brutal.chargeT` is now 2.6 s: from 14 m the shoulder hit lands (1.3x melee, knockback).
- Crawl (`brutalPose` in `src/brutal.js`): an army crawl. Arms alternate reach, plant and pull; the opposite knee pushes; forward speed comes only on a pull (`e.spdK`). Going down takes `brutal.crawlFall` seconds: knees buckle, the body tips forward (root pitch in `src/update.js`), and the pose blends from the clip by slerp. The clip keeps playing until the blend is done (`crawling` in `foePose`).

## Open threads
- Heat haze only judged in stills; tesla barrel glow not seen. Other touch-HUD pieces (bonus HUD, boss bar) not rechecked for overlap.
- Visual pass unchecked on a phone: haze strength (`vol.haze`), frame cost of soak, trails and shadows. Tesla glow and floor scorch not seen on screen. The splash ahead can land on a raised stage edge.
- Blood jets riding gib pieces cover model enemies only; sprite enemies untested.
- Fire and tesla bolts: performance on a real phone untested. If fire drops frames, lower `firevol.lowRes` / `lowSteps`. The reworked oven, Chopper plume and wall were only seen side-on in a test grid, not in the real Bake-Off or Chopper fight; vents not seen in game. An oven jet may freeze mid-blast if the player leaves the set. Tesla: the first link near the gun is still bright and wide; zap-death and shock alt-fire bolts not seen in a fight.
- GLSL inside firevol.js is in a JS string: a `//` comment mid-line kills the rest of that line (it broke the shader twice).
- Gib lag: the first-gib shader hitch is fixed (warm-up). Not yet addressed if the lag builds up over a fight: each gib leaves ~8 extra meshes per enemy. Ask the user how it feels now.
- User reports no weapon sounds in the artifact: in the viewer AudioContext runs, all 55 SFX decode and play('pistol') works; cause unknown. Ask whether music/announcer play and which browser.
- The user's Suno song for the Wheel of Fate rise (https://suno.com/s/eEnwZ6gi907yN2x9, first 7-10 s only) is not in yet: suno.com is blocked by the session network. Once the MP3 is on the branch, trim it and add it as `AI_SFX.wheel_rise` (assets/wheelaudio.js). `play()` varies pitch ±6%, so the rise may end up to ~0.5 s off the clip's end.
- Dropped lighting rigs don't count toward the wreck level. The fallen wreck was not seen on screen (the test camera pointed up); the hatch intro was checked only on STUDIO A's raised stage.
- Clone gotcha: `Object3D.clone()` deep-copies `userData` through JSON, so a mesh whose `userData.prop` points back at it throws. `jumboHang` strips those before cloning.
- No shipped set places a barrel yet: add some in the editor to use them. A barrel on a platform or ramp (not the stage) is untested.
- Not yet tested in play: the dangling-rig chain fix. Stump caps are tested only on the convict, by calling `detach()` directly (not the real damage path). Dodge/charge/grab are tested headless but not at normal odds or by feel; the crawler ankle grab has not been seen in a test.
- Idea list offered but not built: crowd throws, kill-with-the-set (knock enemies into props), persistent wall damage, director-triggered hazards.
- Other enemies (butcher, gunner, bloater, bomber) still use code-made motion; Mixamo versions would let them use clips like the convict.
