# Paper Crane: everything that changed

Compared with `prototypes/atmosphere-demo-2026-12-28`, which is untouched. The file in brackets is where it lives.

## Paper Crane, chapter 1, one night

- **All of chapter 1 is at night.** Mist, wind, snow and rain still come and go. Fights get a little more light, two fires burn in the yard where Raizo waits, and crickets take the place of the birds (`demo.js`, `looks.js`, `score.js`).
- **No more "Part two" cards in the middle of the walk.** One card opens the chapter; the menu lists places by name (`cinema.js`).

## Paper Crane, chapter 1, third piece

- **A second valley** over the pass, as large as the first. Only one is loaded at a time, so a frame costs about what it did before (`journey.js`, `valley2.js`, `demo.js`).
- **Woods and long grass** in both valleys, and mountains on the horizon (`demo.js`, `build.mjs`).
- **Two villages** with houses, wells, boats and lanterns, and things to look at (`village.js`, `valley2.js`). People without swords: Ume and her granddaughter, the boy, the steward.
- **The noble house**: wall, gate, yard and hall. Sneak in, then fight twenty-two men.
- **A fight nobody wins.** What Raizo says at the end depends on how long the farmer stood. Then the house burns, he crawls, and somebody drags him out.
- **The camp** is smaller now (14 men), and the Raizo who can be beaten is on the main menu.
- **Fixed:** the riders at the river no longer attack the moment the part starts again.

## Paper Crane, chapter 1, second piece

- **A crane opens into a sheet of music**: koto notes in kanji numbers, the words in kanji, and the line in English below (`sheet.js`). The first one lies in the yard, and he cannot leave without it. The brush font is Yuji Syuku, open licence in `bake/hand-LICENSE.txt`.
- **The cranes are spread over the whole game.** Three of them are in chapter 1.
- **Sneaking** (Sneak button, C, or press the left stick). The first two ronin do not expect him. Strike from behind starts one of three executions (`sneak.js`). Whoever is noticed has to fight.
- **The house** is built anew: rooms, hearth, thatch, tools, laundry, well, vegetable bed, hen house, and its east half burnt down (`house.js`).
- **Night** from the farm to the river, then dawn. Fires light a small warm ring, the ground and the grass stay dark, and fights and kills get more light than the rest of the night (`looks.js`, `demo.js`, `build.mjs`).
- **The skewed view is gone.** Every body part took the height of the ground under itself, so on a slope a figure was pulled out of shape. Now he stands straight and only his feet follow the ground (`actors.js`). The camera was not the cause. Test part `upright`.

## Paper Crane, chapter 1, first piece

- **Paper cranes** in place of the ribbons. Each gives a line of Kana's song; near one, its first note is heard (`cranes.js`).
- **Kana** is the daughter's name now, and Raizo takes her because he heard her sing (`raid.js`).
- **He carries his drum** on his back, and the sword is the only weapon in the journey. The others are still in Practice fight, The hundred and Six duels.
- **His son's kite** is stuck in the persimmon tree at the farm.

## Killing

- **The last man dies in two colours.** When a fight ends the picture cuts to black shapes on blood red for as long as time stands still, on one drum (`demo.js`, `cinema.js`).
- **The last thing he sees.** Now and then a kill is seen through the dying man's eyes. If his head goes, the picture goes with it (`eyes.js`).
- **Kick.** Block, then Strike: he flies, into a fire, the river, a wall, other men or over a cliff (`boot.js`).
- **Blade into the ground.** Strike again while he is down (`boot.js`).
- **Blade lock.** Cut into the guard of a duelist and the blades can lock, once each. Strike on the drum: whoever loses is open (`raizo.js`).
- **One breath.** With the ring full, Heavy goes through every man near you, one after another; they fall when the sword clicks home (`breath.js`).
- **Wrath.** Five kills without a scratch: seven seconds in black, white and red in which every cut kills (`war.js`).
- **From above.** Strike while falling or gliding: he comes down on the man below (`war.js`).
- **A dead man's sword.** Heavy next to a fallen sword, spear or sickle kicks it up and throws it. The camera rides behind it (`throw.js`).
- **From below and from behind.** Hanging under a cliff edge, Strike pulls the man above over it. Whoever has his back turned can be taken with one cut, if you walk (`cliff.js`).
- **Over the edge.** Bodies fall off cliffs, tumble down the slope and lie at the bottom (`cliff.js`, `edge.js`).
- **Burning men** run with the fire and light the place around them (`edge.js`).
- **The wounded** who lose an arm or a leg drag themselves away and leave a trail (`crawl.js`).
- **Stake fences break** when a man goes through them (`stakes.js`).
- **Blood stays on him.** The more he kills, the redder he gets; rain washes it off slowly, the river at once (`crawl.js`).

## New enemies

- **Archers.** Their arrows can be blocked, and sent back with good timing (`bow.js`).
- **Shield men.** Arrows and cuts stop at the shield; kick it open (`shield.js`).
- **Horsemen** charge with a spear. Cut them out of the saddle (`riders.js`).
- **The sickle and chain.** It can take your sword; then you pull him in, or he pulls you (`chain.js`).
- **Named men** with a title card of their own: Kenzo, Saru, Goro, Tetsu, and in Six duels The Heron, Jubei and Old Kurata (`cinema.js`).
- **The last man may run.** Let him, or cut him down (`nerve.js`).
- **Everybody in a group has his job.** The shield man stands in front of the archer and steps aside only while he draws; he also covers a friend who has been thrown down. Archers keep further off, get behind the shield and hold their shot while a friend is in the way. In a group of three or more one man goes round to your back, calls and cuts: look at him in time and he loses heart. Not in the story way. Still never two cuts at once (`roles.js`).
- Every man finds his way round fences and rocks.

## New things in the world

- **Powder kegs** roll, burn, blow up, set each other off and leave the grass burning (`kegs.js`).
- **Horses without a rider** can be ridden: trample, cut to the side, leap off onto somebody (`saddle.js`).
- **Burning arrows** fall from the sky in the big battles (`volley.js`).
- **The storm takes a side.** In the camp and in The hundred lightning gathers on a man's raised blade and takes him and everybody next to him, in its own shot (`volley.js`).
- **Boulders** are rolled down the cliff at him (`tumble.js`).
- **The bridge** is blown up behind him (`bridge.js`).

## The story

- **The night raid** as a cold open: how the farm fell. No death of wife or son is shown (`raid.js`).
- **Chapter cards** with one brushed sign each (`cinema.js`).
- **The camp** is a battle against thirty men in waves (`war.js`).
- **Raizo in three parts:** the fight, the burning sword under a black sky, with fire that runs along the ground and burning grass around them, and a stand-off in front of burning grass, with one last cut on the lightning. In between, a blade lock on the drum (`raizo.js`).
- **His end:** they pass each other, silence, the click of the sword, then he falls.
- **A new last chapter:** the way up to the pass, and Kana (`hundred.js`).
- **A first kill on the road:** one of them stayed behind to drink, with his back to you (`journey.js`).
- **The stand-off** runs on the drum. Hold Strike and the music falls silent; three strokes, and the hero's cut is the fourth. Too early or too late and the fight goes on without it. The opponent's feint falls between the strokes (`standoff.js`). It is cut like a western, a picture to a stroke: the hand on the hilt, the hat, the hero from below, then both of them (`eyes.js`).
- **Over the field.** When the camp has fallen the camera rises over everybody who is lying there (`war.js`).
- **The hero's own death** is filmed too (`fall.js`).

## Ways to play

- **The hundred:** a hundred men, more at a time as it goes on, with your best kept (`hundred.js`).
- **Six duels:** the named men one by one, each on his own ground and under his own sky (the sea, the road, the cliff, the river, the camp fires, the ruins of the farm in the snow), against the clock (`hundred.js`).
- **Three ways:** story (6 lives), samurai (3), one cut (1).
- **Stills from your own film:** the last card shows pictures of your kills. Tap one to enlarge it (`stills.js`).

## Look and pages

- The title page is a live film shot in the rain.
- **One life left:** the colour drains, the edges close in, and he hears his heart (`fall.js`, `looks.js`).
- **Snow.** The last chapter, the last twenty of The hundred and the last duel happen in the first snow. It covers everything that looks up; only blood and the maples keep their red, and cuts throw up powder (`demo.js`, `build.mjs`, `leaves.js`).
- Night fights look like night. The leader's fight has cleaner camera angles.
- Water, falling rock and splash sounds come from the effects tool.
- **Menus.** Gone: looking around the empty valley, with its weather, look and tap buttons, and Edit looks (still there under `index.html?looks`). New: chapter select, Main menu and This part again on the pause page, the camera's speed, and the switch for flashes on the title too. The title has its own music when you come back to it (`app.js`, `page.html`).
- **All text rewritten** in plainer words: story, names, hints, menus and the moves list. Kenzo, Saru, Goro and Jubei now have the same line in Six duels as in the story.
- The game no longer explains that blows follow the music. The help and hints name only the white, red and gold rings.
- **Full screen** has its own button between loading and the menu, with a message where the app or browser refuses it. The tagline is gone from the menu; the warning about blood and lightning is on the full-screen page.
- **Sound balance.** Music, swords and blows, voices, and rain, wind and river each have a slider on the pause page, and a fight is heard while you set them. The drums and strings that warn of a blow never go silent (`app.js`, `score.js`, `sound.js`).
- **Skip.** Tapping or striking no longer skips a cutscene, a chapter card or a name. A Skip button stands top right where Pause is otherwise; Enter on keys, Start on a pad (`app.js`, `page.html`).
- **No comments on the fight.** The remarks in the middle of the screen are gone ("Close.", "Two at once.", "Wrath", "Once more.", floating words at a man, one-liners after a fight). What is left: what people say, what to do next, and warnings the player cannot see for himself.
- **Trying again is trying all of it.** After a death everybody in that part is alive again and nobody lies on the ground. The big camp fight begins again with all its men. Only Raizo keeps the stage he had reached (`play.js`, `journey.js`).
- Pause page: all new moves explained, and a switch that turns off lightning, the red frame and hard flashes.

## Repaired on the way

- After a death outside the camp the next men sometimes never came.
- A fight in the camp that drifted up the rocks could get stuck, with nobody able to reach anybody. Now they go back to the camp and the arrow shows the way.
- From the top of the cliff the picture looked skewed: the sea stopped at the edge of the map, and that edge ran across the view as a horizon that leaned. The sea now goes on to a level horizon (`build.mjs`). Very wide screens also get a longer lens, so the sides are less stretched.
- The stand-off button hint, an icon on the help page, the hero hanging in the air next to a rock, a second camera shot of an empty meadow after a far kill, One breath carrying him straight through the stones of a fire.

## Known limits

- Never played on a real phone, and nobody has listened to it. Time per picture was measured on a computer without a graphics chip.
- The difficulty was set with a test player that knows every signal. It dies 0 to 3 times between the tall grass and the bridge.
- At most three patches of grass burn at once, two men crawl at once, and 24 stills are kept.
