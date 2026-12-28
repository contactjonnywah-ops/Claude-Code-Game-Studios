# Grey Room

PROTOTYPE - NOT FOR PRODUCTION · 2026-12-28

**Being tested:** do running, climbing, gliding and sword fighting feel good enough to build a (non-Roblox) action adventure on?

**Combat being tried:** old samurai films crossed with grown-up sword anime. One clean cut kills a man, three kill you. They guard, so hammering loses: turn a blade aside, cut as he commits, or beat the guard down. Stand-offs, passing cuts, blood. No style rank, no healing, no launches. Moves are listed under **Tune**.

**To run:** open `index.html` in a browser, on a phone or computer. Feel values are under **Tune**.

**To check:** `node test.mjs` (needs Playwright). It plays the room by simple rules, also inside a locked-down preview frame.

**Status:** in progress, waiting for a person to play it.

**Findings:**
- First combat version: "doesn't feel fluid or rewarding". Filmed frame by frame, the hit counted while the sword was still behind the hero, only the arm moved, and every strike snapped to a new pose.
- Second version: keyed swings with hips, chest, arm and blade following each other, feet that step into the blow, momentum kept between moves, hits timed to the blade, knocks in the direction of the cut. Played: "getting better but the impact is not there, still just mashing attack and trying to dodge".
- Third version: enemies are bodies held up by muscles (active ragdolls). Blows push the part they meet, strikes take their balance, Heavy throws them where the stick points. Guards bounce plain strikes and answer. Played: "a little better, but chaotic and still button mashy".
- Fourth version: camera over the shoulder; strikes go to whoever the stick, the camera or the danger points at; a Strike in time with the last blow builds a flow of five that pays for a takedown, a rushed one is weak; Husks take turns and stay in view; sword, club, warhammer and spear. Played: "let's go with a different angle and make the combat more mature ... old samurai movies ... fluid and deadly, requiring timing rather than button mashing".
- Fifth version: deadly both ways; ronin and an armoured Captain; a stand-off opens a sword fight; the last cut opens when the sword is home. Bodies keep their balance by stepping, clutch the wound, sink to their knees, get up by way of one knee. Blood sprays, stains floor and walls, pools and dries (slider, 0 is none); optional black and white with only the blood in colour. By scripts: only hammering Strike dies in about 6 s on four seeds, timing wins untouched in 4 to 12 s. Waiting for a person to play it.
