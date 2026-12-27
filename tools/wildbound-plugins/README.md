# Wildbound plugins

Roblox Studio plugins made for one game, Wildbound. They follow its production document. So far: **Map Doctor**, **Ground Painter**, **Model Intake**, **Zone Look Studio**, **World Data Editor**, **Set Dresser**, **Sound Desk**, **Creature Workshop**, **Content Editor**, **Decoration Designer**, **Cave Editor**, **Battle Stage Director**, **Release Check** and **Balance Lab**.

Install them all the same way: see Map Doctor below.

## Map Doctor

It looks over the land and lists what's wrong. It never changes anything in the place.

**Install**

1. In Studio, open a practice copy of the game: **File**, **Save to File As**, then open that file.
2. Open the **Plugins** tab, choose **Plugins Folder**, copy the fourteen `.rbxmx` files of this folder into it and restart Studio.
3. In the **Plugins** tab, under **Wildbound**, press the one you want.

**Use**

1. Choose **This view** (about 1,000 studs round the middle of your view), **This zone** or **The whole map**.
2. Press **Check**. You can cancel at any time.
3. Click a line to go there. A pink ball marks the spot.
4. If a line is how you want it, press **This is fine**. It stays hidden next time.

**What it looks for:** lost ground pictures, ground of one zone inside another, floating or buried things, spikes, pits, leaning rock, bad creature grounds, trees, bushes and posts you can't reach, bad battle spots, blocked or open caves, and travel posts that don't work.

**Good to know**

- Pits and "no way found to walk" are estimates: a step of 4 studs or less counts as walkable. Try the spot yourself before changing it.
- **This view** and **This zone** can't know what lies outside them, so they assume you can walk in from their edges. Only **The whole map** checks walking from the roads.
- Paths and floors of the town, the quarry and the outposts are never called out of place.
- 40 lines are shown of each kind. Check a smaller area to see the rest.
- It has been tested in a stand-in for Studio, with the game's own data, not in Studio itself. How long the whole map takes there is not known yet.

## Ground Painter

It paints and gently shapes the land with the game's own grounds. Every stroke is one undo step.

1. Choose a zone, or press **The zone I'm looking at**, then a ground. **Show town, paths and other zones** lists the rest.
2. Press **Paint** and drag over the land. Press **Put away** when you're done.
3. **Raise**, **Lower**, **Flatten** and **Smooth** shape the land and keep its ground.
4. To mend ground that lost its picture, look at it, press **Look for lost ground**, check the pink outlines, then press **Repair**.

**Good to know**

- **Rock where it's steep** puts the zone's cliff on slopes over 30 degrees and on the edge of a drop.
- Beside rock it keeps to one kind of grass, so grass just outside the brush can change too.
- The brush turns red on protected land and says why. You can switch on painting there, but never shaping. The switch goes off when you close the panel.
- Water, and land touching it, is never shaped.
- Painting over a path only gives a warning.
- Repair looks about 280 studs around the middle of your view, and only near the surface. It picks the ground most common around each spot.
- Tested in a stand-in for Studio, not in Studio itself.

## Model Intake

It tidies a model you brought in with Import 3D and puts it where the game looks for it.

1. Import the model with Roblox's own **Import 3D**. If its name matches one in the game, such as `town_bakery`, step 3 is done for you.
2. Open **Model Intake** and select the model.
3. Choose what it is, then its name.
4. Look at the pink arrow. It must point out of the model's front. If not, press **Turn the arrow a quarter**.
5. Read the lines about it, then press **Prepare**. That is one undo step.

**Good to know**

- **Stops it** lines must be fixed first. **Look at this** lines are only warnings.
- It copies settings such as collision and shadows from the finished models of the same kind.
- A model it replaces is kept in `ServerStorage.WildboundTools.Replaced`, with the date. Copies already standing in the world keep their old look.
- Only the colour picture is kept. Extra pictures for bumps or shine are left out.
- A creature is used by the game as soon as it is prepared. Its size isn't changed unless you ask.
- A field's soil height is a slider. Check it in Play with something planted.
- It has no place for pickaxes, axes, rare trees, wild bushes and tree saplings yet.
- Tested in a stand-in for Studio, not in Studio itself.

## Zone Look Studio

It shows each zone's own sky, light, fog and colours while you edit, and lets you tune them.

1. Press **Start the preview** and fly round. The light follows the zone you're in, as in the game.
2. Pick a zone to stay in its light. **Swap with** jumps between two zones from the same view.
3. Move the hour, or press **Dawn**, **Day**, **Dusk** or **Night**.
4. Under **Tune**, move the sliders. Click a colour to change it. **Showing** switches between your version and the saved one.
5. Press **Save**, then **Copy summary for Claude**, and paste that into the main Claude chat. Otherwise the next push from there overwrites it.
6. Press **Put everything back** before you save or publish the place.

**Good to know**

- Studio doesn't tell plugins when it saves. If you save with a preview on, the plugin offers to put the light back the next time you open the place.
- Tune a zone by day first, then check dawn, dusk and night. What those three do is the same for every zone.
- Skies are pictures and can't be tuned here.
- The preview leaves out lines of wind, lanterns lighting up at night, and the light in caves.
- Tested against the game's own sky script in a stand-in for Studio, not in Studio itself.

## World Data Editor

It shows the places the game reads from its data, and lets you drag them: creature grounds, trees to chop, berry bushes, zone signs, travel posts, bridges and battle spots.

1. Choose what to show, and a zone. The places appear as rings, lines and arrows in the view.
2. Click one, or press **Next** to fly to each in turn.
3. Drag it over the land. When you let go, the panel says whether it is a good place.
4. Press **Save it here** or **Put it back**. Only one place changes at a time.
5. When you're done, press **Copy summary for Claude** and paste that into the main Claude chat. Otherwise the next push from there overwrites it.

**Good to know**

- It won't save a place that is in the water, off the land or outside its zone. Steep slopes, places it can't find a way to walk to, and places close to something else are only warnings.
- Signs, travel posts and bridges take their models and unseen helper parts along. The panel says how many it found. If it finds none, only the data changes.
- To undo a move, use **Take the last save back**, not Ctrl+Z. Ctrl+Z may put the model back and leave the data, or the other way round. Battle spots are the exception: they are only parts, so Ctrl+Z is fine.
- **Take the last save back** remembers one save, until you close Studio.
- Ground 1 should be the nearest to town and the last one, the alpha's, the farthest. **Swap it with another** changes the order.
- Every zone has 18 grounds, and that can't be changed here. Adding or taking out a tree or bush asks first, because every zone is meant to have the same number.
- A bridge keeps its length. Drag it by its middle and turn it. Its ends go to the land's height.
- An outpost and its paths don't move with their travel post.
- Trees and bushes themselves only appear when the game runs.
- Tested on the game's own data in a stand-in for Studio, with made-up flat land, not in Studio itself.

## Set Dresser

It places and scatters the game's own props and trees, so they sit on the land and stay out of the way.

**Place one**

1. Press **Place one**, choose a group, then a picture.
2. Move the mouse over the land. The box is blue for a good spot, yellow for "look at this" and red for "not allowed". The arrow is the prop's front.
3. Set the turn, size and lean, then click.

**Scatter**

1. Press **Scatter** and choose one or more pictures.
2. Set the brush, spacing, sizes, steepest slope and how much it groups, then drag over the land. You see outlines only.
3. Press **Place** to make them, or **Forget these**. All of them are one undo step.

**Tidy what is selected**

- **Settle on the ground** lowers or lifts props that float or are buried.
- **Slide to flatter ground** looks up to 24 studs round each one.
- **Swap for** changes them for the picture you chose. More than 20 at a time asks first.

**Good to know**

- It never places on a road, on creature grounds, or close to travel posts, signs, bridges, battle spots, cave mouths, trees to chop or berry bushes.
- Some zones use the same ground for paths and for ordinary land. There it only gives a warning.
- Props go in the zone's folder in `Workspace.Wilds`, or in `Buildings` in the town or an outpost.
- Travel posts, zone signs, portals and lanterns placed here are only the look. They don't work.
- It leaves alone whatever has an unseen working part, and what the town and outposts were built with.
- At most 400 props go in one scatter.
- The line at the top counts the triangles in view. Above 1.1 million the game may run slowly on a PC. Phones haven't been measured.
- It has no grass, flowers or bushes: World Studio plants those.
- Tested in a stand-in for Studio with made-up land and models, not in Studio itself.

## Sound Desk

It plays every sound in the game, and lets you try others and choose.

**Listen**

1. Choose a group, such as Farming.
2. Press **Play**. It uses the game's speed and loudness for that sound. Sounds with several versions also have **Play any**, which picks one at random as the game does.
3. **Loudness here** is only for listening. It doesn't change the game.

**Try another**

1. Press **Try another** and paste an asset id or a Creator Store link. You can also add a sound from Studio's Toolbox, select it in the Explorer and press **Take the selected sound**.
2. Play the present one and the new one, then press **Use the new one**.
3. Press **Copy summary for Claude** and paste it into your main Claude chat. **Put the old one back** undoes the last change.

**Good to know**

- **Dr. Fenwick** lists all the tutorial lines with their words, ready for recordings.
- **Check that every sound loads** names the ones that don't. A sound's owner may not allow it in your game.
- It never uploads anything. You upload your own recordings on Roblox, then paste their ids.
- It can't add or remove versions, or change how loud a sound is in the game.
- The tutorial's chime, blip and fanfare aren't listed, because they are empty on purpose.
- In the game most sounds also fade with distance. Here you hear them close up.
- Tested in a stand-in for Studio, which makes no sound. Whether you hear them in real Studio is the first thing to check.

## Creature Workshop

It shows the creatures side by side, moving and attacking, and lets you shape their attacks. They stand in front of your camera while you look at them. They are never part of your place and are never saved with it.

**Line-up**

- Choose any creatures. They stand at true size, with a person 5.2 studs tall for scale.
- Play **Stand**, **Walk**, **Run**, **Attack**, **Cast** or **Hurt** at any speed. Drag **Time** to stop at one moment.
- See the normal, shiny and albino colours, and which creatures have no picture for them.
- Choose just one creature to change its size.

**Attacks**

1. Choose a creature. Its own attack is chosen for you.
2. Press **Drawn back** or **The blow**: the two poses an attack is made of.
3. Click a joint (the small crosses), then drag one of its three rings, or use the sliders.
4. Press **Play it** to see it move.
5. Save it. An attack can belong to several creatures, and the button names them all. **Save as its own attack** changes only this creature.
6. Press **Copy summary for Claude** and paste it into your main Claude chat.

**Cross-breeds**

Choose two parents to see a child between them, bred by the game's own rules. Next to it are its parts on the shared skeleton. Only parts that are separate models with bones can hang there. The others are listed by name.

**Good to know**

- Creatures made of simple shapes can't move yet, here or in the game.
- Size changes only how big a creature looks, not its strength.
- In a battle the attacker also runs in and hops back. That part isn't shown here.
- **Take the last save back** undoes the last save only.
- Tested in a stand-in for Studio with the game's own movement code and made-up models. Whether the real models bend while editing can only be seen in Studio itself.

## Content Editor

It finds every item in the game, shows what earns what, and changes prices, times, amounts, texts and drop chances without touching code.

**Find**

- Type a name, an id or a kind, such as `iron`, `seed` or `potion`. Click an item to see its picture, where it comes from and what it's used for.
- Click a line, such as **Made at the Forge**, to see its numbers. Type over one to change it. Nothing is in the game until you save.
- In a list of ingredients you can change the amounts or the things: `Iron Ore 4, Hardwood Log 2`.
- **Copy this one and change it** adds a new item. A crop brings its seed along. A potion brings its recipe, text and battle entry.
- **Sell it in a shop** adds it to a shop's list.

**Economy**

Coins a minute for each crop, what each recipe adds, what shops ask compared with the price it sells back for, and what everything sells for. Click a line to open the item. Changes that aren't saved yet are counted in.

**Changes**

1. Look at the list of changes, old and new. Below it are the prices that move because of them, such as every ingot when an ore changes.
2. Put right what is under **Must be put right first**. You can't save before that.
3. Press **Save**. All the changes go in, or none.
4. Press **Copy summary for Claude** and paste it into your main Claude chat.

**Good to know**

- It never suggests a price. It shows numbers and you decide.
- Prices of crafted things are worked out by the game from their ingredients, so they can't be typed.
- Ids never change. A new item's id is made from its name.
- A copy does what the original does. A copied elixir has the same effect until the code gives it one of its own.
- A new item has no picture until one is added to `Data/ItemIcons`. The game shows its name instead.
- Placeable things, battle berries, saplings and logs can't be copied here, because they need more than data.
- It doesn't delete anything, or add new drops and finds.
- **Take the last save back** undoes the last save only.
- Your game's own tests haven't been run on a changed file. Your main Claude chat does that.

## Decoration Designer

It turns something you built from parts, or a model, into a decoration players can craft and place.

1. Press **Make a pad**. It appears in front of you, with squares of 4 studs and a pink arrow at its front.
2. Build on it:
   - Add a block, ball or cylinder and change it with Studio's own tools.
   - Or select parts you built elsewhere, or a model from Import 3D, and press **Copy what I selected onto the pad**.
   - Or start from a copy of a decoration the game has.
3. Give it a name, its materials (`Softwood Log 4, Stone 2`) and the seconds it takes. Choose a set, or none.
4. Press **Check it**. The game's own code builds it, and you see it from four sides. The plugin compares every part with yours.
5. Press **Save**. This writes `Data/Buildings`, and puts a model in `GameAssets.Buildings`.
6. Press **Copy summary for Claude** and paste it into your main Claude chat. It holds the item, recipe and set lines for `Data/Crafting`. Players can't craft the decoration before those are in.

**Good to know**

- The pad and what's on it are real things in your world. **Put the pad away for later** keeps them in `ServerStorage.WildboundTools.Decorations`. Do that before you publish.
- The game's simple shapes are only blocks, balls and cylinders. Wedges and joined parts are refused. For those, use a model.
- About 25 shapes is the most for one decoration. More only gets a warning.
- A light always looks like the game's other lamps.
- A new piece of a set is researched after the set's last piece. Without a set it needs no research.
- A model's preview shows it as it stands on the pad. The game builds it when you save, and the save is taken back if that's different.
- It has no picture until one is added to `Data/ItemIcons`.
- Decorations never give a bonus. There's nowhere to type one.
- **Take it out of the game again** undoes the last save, until you close Studio.

## Cave Editor

It places the rocks players mine in the five caves, and checks that each can be reached on foot. It never changes the cave itself.

1. Choose a cave. The plugin walks through it from the mouth, the way a player can. Then every rock gets a dot: yellow, orange or red for floors 1, 2 and 3, pink for a hidden find. You see the dots through the rock around them.
2. Press **Floor 1**, **Floor 2**, **Floor 3** or **Hidden finds** to go to the next rock there, seen from where a player would stand.
3. Pick a tool:
   - **Add**: point at a floor, a wall or a ceiling. The rock shows under the mouse, and the panel says if it's good there. Click to add it.
   - **Move**: click a rock, then click where it goes.
4. Select a rock to change its floor, make it a hidden find, add more like it, turn it or take it out. Studio's own Move, Rotate and Undo work too, and the checks follow.

**Look at these** lists every rock that can't be reached, floats, is sunk too deep, stands in another one, or gives what another floor gives. Click one to go there.

Below that is what each floor gives: how many rocks, which kinds the game usually puts there, and what mining them all once brings in, in things and in coins.

**Good to know**

- **Players see them** shows real rocks, picked by the game's own code. In the game each spot gets another kind now and then, so you choose places and not kinds.
- The dots and the rocks shown aren't part of your place and are never saved. The `RockSpot` parts are.
- "Reached" means: there is a place to stand within 10 studs that a player can walk or jump to from the mouth, and no ground in between. The game allows 12.
- The walk goes round scenery, but not round other rocks. Don't fill a narrow tunnel with them.
- If you change a cave's scenery, choose the cave again to walk through it anew.

## Battle Stage Director

It shows a battle spot the way a battle there looks, without starting a fight, and checks it.

1. Choose a **battle spot**. The view jumps to the battle camera, with creatures and players standing where the game puts them. The boxes show where the menu, the health list and the turn order sit.
2. Set the **line-up**: 1 to 5 creatures a side, small, wolf-sized, huge or mixed, with an alpha if you like, and 1 to 4 players watching.
3. Set the **screen**: computer, tablet or phone. Dark bars show what falls outside it.
4. Read **Look at this**. It says if the ground is uneven or wet, if something is in the way or hides a creature, if a creature is off the screen or behind a panel, and if the spot is close to something it shouldn't be.
5. **Drag it over the land**, or turn it with **Left** and **Right**. Everyone comes along. Each move is one Undo step. **From above** is easier for dragging.
6. **Check every spot** does the same checks for all ten.
7. **Put away** gives your own view back.

**The camera (shared by every spot)** has the camera's place, aim and lens. Moving a slider only shows the change. **Save this camera** asks again first, because it changes every battle in the game. It can be taken back.

**Good to know**

- The creatures, people and boxes aren't part of your place and are never saved.
- The game puts the camera at a height above the marker, not above the ground. If a marker floats or is sunk, press **Put it on the ground**.
- Real battles have the creatures players own, so sizes differ. Check with **Huge** too.
- The panels' sizes are copied from the game's battle screen. If that screen is redesigned, this plugin needs an update.

## Release Check

One page that says what still blocks publishing. It never changes anything in the place.

**Use:** press **Check**. The list has four parts:

- **Fix before publishing**: saves or the market still using `PLAYTEST_` names, pass ids used twice, gem packs written wrongly, script changes your main Claude account doesn't have yet, the test attributes `Hour`, `ShowName` and `Island` on Workspace, leftovers such as `BuildTest`, lighting or streaming set differently, and pictures or sounds that don't load.
- **Worth a look**: passes and gem packs without an id, items without a picture, loose things in Workspace, and previews that won't be in the published game. Press **This is fine** on what you want to leave.
- **Couldn't be checked**: what Roblox doesn't let a plugin read, and what took too long to load.
- **Fine**: everything that is right.

Each line says what to do, and **Show** selects the thing in Studio. It also counts the objects in the place and says how that changed since your last check.

**Good to know**

- Check the size of the place file yourself: a plugin can't see it.
- It doesn't ask Roblox whether a pass or gem pack exists, or what it costs. It only sees that an id is filled in.
- It has been tested in a stand-in for Studio, with the game's own data, not in Studio itself.

## Balance Lab

It plays your game thousands of times by its own rules and shows the numbers. It never changes anything, and it doesn't say what to do about them.

**Use:** choose a page, set what's on it, and press the button.

- **Creatures**: every kind fights the others at one level, 1 on 1, 3 on 3 (two waiting) or 5 on 5. You see how often each wins, what makes it different, which ones it loses to, and how the rarities compare.
- **Farming**: a week with each crop, for someone who plays a few hours a day and looks in now and then. You see the coins a day, what the Shipping Bin doesn't buy, and how long the best crop takes to pay for each land deed.
- **Time**: how long every pickaxe, axe and creature level takes, how often a team of five beats each guardian and alpha, and what the arena pays an hour. This page can take a minute or two.

**After you change a price or a creature**, run the same page with the same settings. Every number that moved says what it was before. The luck is the same each time, so whatever moved comes from your change.

**Good to know**

- **Played sensibly** means: heal who is badly hurt, otherwise the move that does most now. The game's computer picks its moves by chance. A good player does better than this.
- The creatures have average or ordinary genes and no gear, and the player has no skills. Gear matters a lot against guardians and alphas, so read those numbers as the hardest case. Farming leaves out fertiliser and crossbreeding.
- The times lean on three guesses you can set: seconds a move takes, seconds between fights, and seconds between rocks or trees. Walking to a mine isn't counted.
- It reads the scripts as they are saved in the place. Rocks are counted from the `RockSpot` parts of your caves.
- It doesn't play expeditions, jobs, breeding, or the player market.
- It has been tested in a stand-in for Studio, with the game's own rules and data, not in Studio itself.

## For whoever changes this

- `src/Core` is the shared code. `build.mjs` puts a copy in each plugin: `Place`, `Data`, `Source`, `ChangeLog`, `Slots`, `Protect`, `Ground`, `Meshes` (how big a model is, and setting it up like the finished ones), `Names` (ids), `Record` (one undo step), `Land` (a survey of the surface), `Zones` (which ground belongs where), `Literal` (changes, adds or removes one value in a data file's text), `BattleSpot` (is there room for a battle) and `Ui`. World Studio's build uses some of them too, and Ground Painter uses World Studio's `Generator` for shaping. Battle Stage Director uses Creature Workshop's `Creatures`, and Release Check uses Sound Desk's `Sounds`.
- What is only true of Wildbound is in `Place`, `Data`, `Slots`, `Protect` and `Zones`. A version for other games would replace those.
- Run `node build.mjs` after a change, then `node test.mjs` (needs `npm install --no-save luau-web`). Set `KIT` to the plugin kit's `reference/src` to check against the game's real data.
- The game's own code and data are not in this folder, on purpose.
