# Paper Crane

PROTOTYPE - NOT FOR PRODUCTION

A copy of `prototypes/atmosphere-demo-2026-12-28`, taken further with a free hand. What is new: `CHANGELOG.md`. Below is the
description of the demo it started from; everything in it still holds, except that the camp is now a battle of thirty, the
journey is chapter 1 of Paper Crane: two villages, a noble house and a fight that cannot be won.

**Question:** do the world, water, effects and post-processing tools work together as one picture, outside Roblox?

**Status:** built and checked in headless Chromium; waiting for the person's verdict.

**Findings:** the code of all four runs on one page once light is kept linear until the last step, and camera, sun, weather and ground are shared. Open: how it runs and sounds on a real phone.

**The journey** (Begin): Isaku, a farmer, follows the ronin who burnt his farm, killed his wife and son and took his
daughter Kana. Two valleys with a pass between them and 28 parts, listed in `design/act-one-map.png`.
Five kinds of men: swordsmen, a duelist who only answers, an ambush, a hammer that cannot be blocked, a spear that keeps
him off; then their leader Raizo. Hidden Jizo each give one more life. Progress is kept in the browser at every part.
The test player, who knows the way, needs about 21 minutes. 30 to 40 for a person is an estimate, nobody has timed it.

**Practice fight** is the sword fight alone: three men, each on his own spot so that every fight is one on one, then their Captain, then more men. Open `index.html` in a browser; it is one file and needs no network.

| Part | Comes from |
|---|---|
| Land, cliffs, trees, grass, shadows | `tools/roblox-world-studio` |
| River, pool, waterfall, sea, sky, clouds, rain, lightning, rainbow | `tools/roblox-water-studio` |
| Hit effects, strikes, lightning on the ground, thunder | `tools/roblox-fx-studio` |
| Bloom, sun rays, colour looks, grain, vignette, hit flashes | `tools/roblox-postfx-studio` |
| The fight | `prototypes/grey-room-spike-2026-12-28`, running live on the ground of the valley (`play.js`) |
| Look editor | the settings, film looks and presets of `tools/roblox-postfx-studio`, panel in `looks.js` |
| The journey: story, scenes, kinds of men, climbing, gliding, bridges, houses, props | made here (`journey.js`); climbing and gliding on the grey room's code |
| How men die, and the blade that stays in the wound | made here (`dying.js`), on the same ragdoll |
| How everybody strikes | made here (`strikes.js`): one table a cut. Look: `evidence/cuts-*.jpg` |
| Who strikes when, and what they shout | made here (`pack.js`): one man at a time, a breath between them (`breath`), the longest-waiting first |
| The beat | made here (`beat.js`): every blow at the hero lands on a beat of what is heard (`aim`), strings (`KOTO`) or drums (`TAIKO`) announce it, the gold ring closes on the beat (`meet`). `heat` rises with cuts in time and kills, falls by more than half with a cut taken; `score.js` adds `fight`, then `blaze` or `fury`. Without music `drums.js` keeps the beat. One note for each cut, block and dodge, a trill for a kill, a climb to the beat of the film cut for a great kill (`note`, `crescendo`); `VOICES` says which instrument, by song and weapon |
| Leaves, petals and dust | made here (`leaves.js` draws, `kick.js` decides when): only out of tufts that `World.sown` finds planted there; dust where the warhammer meets the ground. Look: `evidence/plume-hammer.jpg`, `evidence/leaves-sword.jpg` |
| The spearman | made here (`spear.js`): his point is his guard, he gives ground, stabs in and out, sweeps, charges, and shoves with the shaft when you are inside it; at the bridge above the falls and at the camp. Test part `spear`. Look: `evidence/spearman.jpg` |
| Cranes, her song, his drum, the kite's tree | made here (`cranes.js`): three cranes in chapter 1, each gives one line of the song (`SONG`) and opens as a sheet (`sheet.js`, font `bake/hand.woff2`: Yuji Syuku, SIL OFL 1.1), the first note is heard when one is near. Test part `cranes`. Look: `evidence/crane.jpg`, `evidence/landscape-farm.jpg` |
| The first village, people, things to find | `village.js`. Test parts `road`, `story`. Look: `evidence/village-one.jpg` |
| The second valley, the lord's house, the lost fight | `valley2.js`, land data in `demo.js` (`LANDS9`), its water in `bake/water2.gz` (`node bake.mjs water2` after changing its ground). Test parts `wood`, `house`, `chapter`, `story`, `light`. Look: `evidence/second-valley.jpg` |
| Sneaking, the executions, the farmhouse | made here (`sneak.js`, `house.js`). Test parts `sneak`, `upright`. Look: `evidence/night-sneak.jpg`, `evidence/night-farm.jpg`, `evidence/sheet.jpg` |
| Stand-off | made here (`standoff.js`): three strokes on the drum in silence, the cut is the fourth. Test part `standoff`. Look: `evidence/landscape-standoff.jpg` |
| Step and roll | made here (`dodge.js`): light push a step, full push a roll, past whoever is in the way; on keys a second tap or a sprint rolls. Test part `dodge`. Look: `evidence/landscape-battou-roll.jpg` |
| Glory kills undisturbed | made here (`pack.js`, `giveWay`): cuts on their way are broken off, all step back, for .9 s after it too. Test part `truce` |
| Skip, trying again, the sea's horizon | `passOver` in `journey.js`, `swept` in `play.js`, `openSea` in `build.mjs`. Test parts `kept`, `retry` |
| Full screen, sideways | `page.html`: asked for at the first tap; where refused, an upright phone gets the page turned by CSS. Test part `wide` (`CASE=0` to `4` runs one size) |
| Finishers that use the place | made here (`edge.js`): over a rail or a river bank into the water, or against a tree, the cart, a stake fence or the standing stone, within 2.6 m behind him; never the Captain. Test part `edge`. Look: `evidence/kill-surroundings.jpg` |
| The warhammer | made here (`crush.js`): folded, skull gone, face first, thrown up, or two blows with the second on the climax. Look: `evidence/kill-hammer.jpg` |
| Everything over the picture | made here (`ink.js`: brush, seal, icons, torn paper; `hud.js`: life, rings, buttons; `page.html`: title, pause). Look: `evidence/ui.jpg` |
| Great kills | made here (`glory.js`): `SHOT` holds the camera places, `PLANS` what follows what, `HOLD` how long time almost stops. Look: `evidence/kill-*.jpg` |
| How everybody stands, walks, runs, jumps and climbs | made here (`gait.js`): steps from speed, so a planted foot stays where it is. Look: `evidence/moves-*.jpg` |
| Sword sounds | real recordings, sources and licences in `SOUNDS.md`; cut by `sounds.py`, played by `sound.js` |
| Figures | `sculpt.mjs` shapes Isaku, the ronin and Raizo by formula, one skin each over 18 bones (20,000 to 30,000 triangles near, 4,600 to 7,000 far); `body.js` poses them from the fight's own points, `figures.js` draws cloth, hair, armour and blood. Faces stay in shadow. Look: `evidence/figures.jpg` |
| Music and ambience | tunes written in `music.py` for recorded koto, shakuhachi and taiko, places from field recordings; `score.js` follows the story, the fights, the weather and where he stands |
| Blood on the ground, the grass and the rocks | made here: one map of the valley floor that all of them look up (`stain.js`) |

| Do | Touch | Keys and mouse |
|---|---|---|
| Move, look | left thumb, right thumb | W A S D, mouse |
| Strike, Heavy | Strike, Heavy | left button or J, F |
| Block, Dodge | Block, Dodge | right button or K, Shift |
| Jump, then Jump again in the air: the kite | Jump | Space |
| Climb: push against rock | left thumb | W |
| Weapon | small button | 1 2 3 4, once he owns them |
| Pause | Pause | Esc |

`build.mjs` cuts the working code out of the tools and joins it: one camera, one sun, one weather, one picture. The tools are not changed. If a tool changes so that a cut no longer fits, the build stops and names the line.

```
node build.mjs            writes index.html
node bake.mjs water       lets the river run until it rests (after a change to the land), then build again
node test.mjs             all checks; add roles, wide, dodge, truce, spear, edge, beat, notes, hammer, leaves, pace, lens, floor, pack, glory, around, road, cliff, camp, kept, score, fallen, sight, gait, hands, touch, dying, looks, parts, steel, win, mash or light to run one
python3 -I sounds.py DIR  cuts the sword sounds again from the unpacked downloads in DIR, then build again
node sculpt.mjs           shapes the figures again, then build
python3 -I music.py DIR   writes the tunes and places again from DIR/ID.mp3, then build again
```

`demo.js` holds the land, the weather, the looks and what happens at each blow. `app.js` holds the buttons.

Names, lines and the order of parts are at the top of `journey.js` and in its `WAY` list.

What the camera and the shadows cannot see is not drawn (`DEMO.sees` in `page.html`, water in squares, men in `play.js`). Plants near the eye are prepared ahead, nearest first (`prime` in `world.js`). At most 14 sword sounds play at once.

Limits: climbing and gliding only in the journey. He cannot swim: the river throws him back on the bank. Tree tops do not stop the kite. Blood shows on the 256 studs around the latest fight, so older stains go. Kana, his wife and his son are never shown. The sounds and the music were judged by measuring pitch, loudness and seams, not by ear. Music plays in the journey only; Pause has a switch for it. The page is 7.8 MB, three quarters of it sound. The camera can pass through trees in Look around. Speed on a real phone is not measured; a slow one steps down to fewer pixels and fewer, wider blades of grass, and comes back up (`STEPS` and `keepPace` in `app.js`; cuts and single slow pictures do not count).

## Looks: tuning and locking in

Open `index.html?looks`; in the fight, Pause, then Edit looks. Without `?looks` the button is hidden. There is one look each for exploring, combat and gory kills (perfect cuts,
men run through, the Captain). Changes show on a still kept from that moment, stay in the browser, and go out under
File as `storm-looks.json` or as text. To lock a file in, save it here as `looks.json` and run `node build.mjs`.
Built in now: hand-painted greens and sky while exploring, a faded wide-screen samurai film in combat, and black and
white with a blurred background on gory kills, where only blood keeps its colour (it marks itself in the picture, so red
leaves and cloth go grey). `null` for exploring or combat means that look follows the weather.
