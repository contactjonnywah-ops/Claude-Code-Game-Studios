# Roblox FX Studio

Design VFX and SFX in the browser, then drop them into Roblox Studio. Open `index.html` in Chrome or Edge (other browsers are untested). There is nothing to install.

## Make an effect

1. Pick a preset on the left, or choose **New effect**.
2. Click a layer in the timeline to edit it on the right. Names such as `SpreadAngle` and `LightEmission` match Roblox properties.
3. Drag clips to change timing. Drag the ruler to scrub.
4. Use the **Textures** and **Sounds** tabs to change or generate assets.
5. Watch the budget box in the preview. Its limits are rules of thumb, so check on a real phone too.

Controls: Space plays or pauses, Ctrl+Z undoes, Delete removes the layer. In a curve, double-click adds a key. Work autosaves in the browser; **Save project** makes a file you can keep.

## Styles

Choose a style under **Restyle this effect** and press **Make copy**. It copies the effect with repainted textures, new colours and matching blending; the original stays as it was.

| Style | Look |
|---|---|
| Painterly | Visible brush strokes, muted colour |
| Storybook cel | Flat, bold shapes, in the spirit of The Wind Waker |
| Sky ruins | Teal light and ochre glow, in the spirit of Breath of the Wild |
| Crystal summon | Glittering ice blue and violet, in the spirit of Final Fantasy |
| Ink wash | Dry black brushwork with vermilion, in the spirit of Okami |
| Retro pixel | Chunky 32-pixel sprites, in the spirit of 16-bit RPGs |
| Dark fantasy | Ash, embers and grit, in the spirit of Dark Souls |
| Comic pop | Halftone dots and print colours |

Everything is generated from scratch. Nothing is taken from those games, so avoid adding their names, logos or symbols to a published experience.

To repaint a single texture, change **Finish** in the Textures tab. Each styled texture is a separate upload, so settle on one or two styles per game. Use **Daylight** in the preview to check dark effects such as Ink wash.

## 3D meshes

A **3D mesh** layer puts a real shape in the effect: slash crescents, rings, domes, funnels, pillars, spirals, rocks and ice spikes. The effects in the **3D** group use them.

- **Textured glow** wraps one of your textures around the shape. **Solid material** uses a Roblox material and needs no texture.
- **Scale** and **Height** curves grow it, **Turn** spins it, and **Speed**, **Gravity** and **Tumble** throw it.
- **Copies** places several around a circle: rubble, spikes, debris.

The shapes are imported once per game, not once per effect. See step 5 below.

## Simulated smoke and fire

The Sim textures come from a 3D fluid simulation, saved as a 64-frame flipbook. Four are built in: fireball, smoke puff, looping flame and ground dust.

To make your own, open **Textures**, pick a Sim texture, change Seed, Smoke density or Turbulence, and press **Draft** or **High**. It runs in the background and is kept in this browser. **White, tint with Color** lets you make blue or green fire.

One fills a whole 1024 px sheet, so use it for the few big shapes in an effect and ordinary particles for the rest.

## Combat feel

- **Hit-stop** layer: holds the effect for a few hundredths of a second just after contact. Try 0.05 s for light hits and 0.15 s for finishers. Raise **Speed while held** for slow motion instead of a freeze.
- **Screen** layer: besides shake and FOV it can kick the camera up or sideways, roll it and push in.
- **Combos** tab: chains a swing and a hit effect per step. Press **F** or tap **Attack** to feel the timing. **Next press from** is the recovery, **Stays open** is how long the player has to continue, and **Early press kept** remembers a press that came slightly too soon.

Keep hit-stop in the hit effect, not the swing, so a miss never freezes. The **Combat** group has three swings and three hits to start from.

## Sounds

The **Sounds** tab has 45 sounds in seven groups. Click one to hear it. All are generated at 48 kHz in stereo.

- **Shape** changes the whole sound: Size makes it bigger and deeper, Punch sharpens the hit, Bass and Treble set the balance.
- **Layers** are the parts it is built from, up to 12. Tick **Hear only this** to work on one. Sources include struck materials (metal, glass, ice, wood, stone, drum, bell), debris, FM, noise and wide unison waves.
- **Takes** are natural variations of one sound. The player never repeats the last one, so repeated hits do not sound like a machine gun. Each take is a separate upload and the extra ones are optional.
- **Seamless loop** makes a sound that repeats without a click.
- **Make sound effect** creates an effect with only that sound, for footsteps, coins or menus. Interface sounds are set to 2D: `FX.play("UI Click")`.

Loudness is mastered per sound (big hits loud, loops and menus quiet), so start with layer volumes near 1.

In Roblox, the player also varies pitch and level slightly, dulls distant sounds, limits how many play at once, and runs everything through one compressor so stacked effects do not distort.

## Get it into Roblox

1. Open **Export**, download the asset zip and unzip it.
2. In Studio, upload the PNGs and WAVs with Asset Manager's bulk import. Sounds must be allowed to play in your experience.
3. Paste each image and sound ID into the Export tab. You only need to do this again for assets you change.
4. Download `FXPlayer.rbxmx` and drag it into Studio, under `ReplicatedStorage`.
5. If an effect uses 3D meshes, also download `FXMeshes.glb`. In Studio choose **File > Import 3D**, import it, and drag the result into `FXPlayer`. Do this once; when you replace `FXPlayer` later, move the meshes into the new one.

```lua
-- LocalScript
local FX = require(game.ReplicatedStorage:WaitForChild("FXPlayer"))
FX.preload()
FX.play("Heavy Impact", CFrame.new(0, 5, 0))

local aura = FX.play("Aura Charge", character.HumanoidRootPart)
aura:stop()

FX.quality = 0.5          -- fewer particles on phones
FX.reduceFlashes = true   -- no flashes, shake or FOV punch
FX.volume = 0.8           -- loudness of all effect sounds
FX.maxSounds = 24         -- most sounds heard at once
FX.meshTurn = 0           -- try 180 if 3D slashes face backwards
```

A combo, in a LocalScript. The player keeps the timing; you supply the input, animation and hit detection:

```lua
local combo = FX.combo("Three Hit Combo")
local root = character.HumanoidRootPart

combo.onStep = function(index, step)
	swingTracks[index]:Play()            -- your animations
	task.wait(step.at)                   -- moment of contact
	local victim = findVictim(root)      -- your hit detection
	if victim then
		combo:hit(victim.HumanoidRootPart, { character, victim })
	end
end

-- on every attack press
combo:attack(root)
-- when stunned or dead
combo:reset()
```

`FX.play` takes the same list of characters as a third argument. Hit-stop freezes their animations, not their movement. Damage and hit checks still belong on the server.

Effects are built around `HumanoidRootPart` height, 3 studs above the ground. They play on the client. To show one to everybody, send its name and position through a RemoteEvent and call `FX.play` on each client.

## Studio plugin

`plugin/FXStudio.rbxmx` is a Roblox Studio plugin with every preset built in. It plays effects in your own scene and adds them to your game.

1. In Studio, open the **Plugins** tab and choose **Plugins Folder**.
2. Copy `FXStudio.rbxmx` into that folder, then restart Studio.
3. Click **FX Studio** in the **Plugins** tab.

- **Play:** click an effect. It plays where the camera is looking, or on the character or part you have selected.
- **Asset IDs:** particles use a stand-in picture until you upload the PNG files from the browser app and paste their IDs. The plugin remembers them, and also picks up IDs from an exported `FXPlayer` already in `ReplicatedStorage`.
- **Add to game:** puts the effect in `ReplicatedStorage.FXPlayer`, creating it if needed. Studio may ask you to allow the plugin to insert scripts. Undo removes it.
- **3D shapes:** import `FXMeshes.glb` once. The plugin finds it and moves it into `FXPlayer` when you add an effect that needs it.
- **Your own effects:** put an exported `FXPlayer` in `ReplicatedStorage` and they appear under **In your game**.
- **Sound:** Studio does not play sounds in Edit mode. Press Play, then use the plugin window there.

Changing layers, timing and combos still happens in the browser app.

## Check on your first import

The preview is close to Roblox but not identical. These points could not be confirmed outside Studio:

- **Beam and trail textures:** if they look sideways, tick **Turn strips 90°** in Export, then upload the Bolt, Energy and Streak textures again.
- **Sparks:** if they point across their direction of travel, set the layer's Rotation to 90.
- **Cylinder emitters** (Ground Slam dust, Domain Burst edge): particles should move outward from the centre.
- **3D mesh direction:** play Crescent Wave. The blade should fly away from the front of the character. If not, set `FX.meshTurn` to 180.
- **3D mesh textures:** the streaks should wrap around the shape. If the texture is flat on one side instead, Studio is not using the shape's texture coordinates. Use Solid material for that layer.
- **3D mesh size:** Crescent Wave's blade should be about as wide as in the preview.
- **Hit-stop:** play Finishing Blow with a character in the list. Its sparks and animation should freeze for a moment, then carry on.
- **Distant sounds:** walk away from a looping effect. It should get quieter and duller, and be silent near the layer's **Silent at** distance.
- **Upload limits:** Roblox caps free audio uploads per month, so upload the first take of each sound before the extras.

## Change the code

`index.html` holds a copy of `FXPlayer.luau`. After editing the Luau file, paste it into the `<script id="luau">` block. Then run `node plugin/build.mjs` to rebuild the plugin. `node test.mjs` fails if any copy is out of date, and also checks the presets, export, sounds and file handling (it needs Playwright).
