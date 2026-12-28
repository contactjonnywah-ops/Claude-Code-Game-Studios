# Grey Room

PROTOTYPE - NOT FOR PRODUCTION · 2026-12-28

**Being tested:** do running, climbing, gliding and sword fighting feel good enough to build a (non-Roblox) action adventure on?

**Combat being tried:** old samurai films crossed with grown-up sword anime. A clean cut kills, three cuts kill you. Clean means struck in rhythm, after turning a blade aside, or as he commits; any other cut only wounds, so hammering loses. A ring closes on the man in front of you: press as it meets. Four men stand alone, each with his own way of fighting, and three stand together. Stand-offs, passing cuts, blood. No style rank, no healing, no launches. Moves are listed under **Tune**.

**To run:** open `index.html` in a browser, on a phone or computer. Feel values are under **Tune**.

**To check:** `node test.mjs` (needs Playwright). It plays the room by simple rules, also inside a locked-down preview frame.

**Status:** in progress, waiting for a person to play it.

**Findings:**
- First combat version: "doesn't feel fluid or rewarding". Filmed frame by frame, the hit counted while the sword was still behind the hero, only the arm moved, and every strike snapped to a new pose.
- Second version: keyed swings with hips, chest, arm and blade following each other, feet that step into the blow, momentum kept between moves, hits timed to the blade, knocks in the direction of the cut. Played: "getting better but the impact is not there, still just mashing attack and trying to dodge".
- Third version: enemies are bodies held up by muscles (active ragdolls). Blows push the part they meet, strikes take their balance, Heavy throws them where the stick points. Guards bounce plain strikes and answer. Played: "a little better, but chaotic and still button mashy".
- Fourth version: camera over the shoulder; strikes go to whoever the stick, the camera or the danger points at; a Strike in time with the last blow builds a flow of five that pays for a takedown, a rushed one is weak; Husks take turns and stay in view; sword, club, warhammer and spear. Played: "let's go with a different angle and make the combat more mature ... old samurai movies ... fluid and deadly, requiring timing rather than button mashing".
- Fifth version: deadly both ways; ronin and an armoured Captain; a stand-off opens a sword fight; the last cut opens when the sword is home. Bodies keep their balance by stepping, clutch the wound, sink to their knees, get up by way of one knee. Blood sprays, stains floor and walls, pools and dries (slider, 0 is none); optional black and white with only the blood in colour. By scripts: only hammering Strike dies in about 6 s on four seeds, timing wins untouched in 4 to 12 s. Played: "getting better but it feels like the enemies block far too much"; timing should be more refined and rewarding, sprays more exaggerated, strikes should be felt.
- Sixth version: men spread over five posts, only one post wakes at a time; they guard about 3 times in 10 instead of 8.5, never twice in a row. The second cut has a window of .17 s, shown by a ring that closes gold; in it the cut kills, breaks a guard, slows time and rings. Two presses within .22 s count as hammering. Blood under pressure is drawn as strands that pulse and fall as rain. The blade slows in the body, cloth and armour fly, the camera is shoved along the cut, sounds of cloth, flesh and bone. By scripts: hammering dies in 5 to 6 s on four seeds, timing beats the three in 4 to 11 s and the Captain in 14 to 18 s. Played: "the blood sprays out like ribbons, it should be more like an eruption of spray", with two film stills.
- Seventh version: the ribbons are gone. About 12,000 droplets and haze per man, flown in the shader: a wide burst of .6 s, then beats that die down. Cheaper per frame than the ribbons. Played: "there's a strange pause after killing an enemy and the blood spray"; keep eruptions for well-timed kills; a timing system that rewards and challenges; dismemberment, decapitation, visible slices.
- Eighth version: the wound opens the moment he is cut, and time slows only once the blood is in the air (only One breath still waits for the sword to go home). One closing ring for all timing: gold for your own next cut (clean ±.12 s, perfect ±.055 s, the perfect band narrowing to ±.031 s as the flow fills), white or red for his blade (Block forgives, Strike in the last .13 s cuts him first). Perfect kills take off a head, arm or leg and erupt; other kills shed about a twentieth of that. Cuts leave open wounds where the blade went. Waiting for a person to play it.
