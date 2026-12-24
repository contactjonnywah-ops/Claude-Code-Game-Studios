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
```

Effects are built around `HumanoidRootPart` height, 3 studs above the ground. They play on the client. To show one to everybody, send its name and position through a RemoteEvent and call `FX.play` on each client.

## Check on your first import

The preview is close to Roblox but not identical. These points could not be confirmed outside Studio:

- **Beam and trail textures:** if they look sideways, tick **Turn strips 90°** in Export, then upload the Bolt, Energy and Streak textures again.
- **Sparks:** if they point across their direction of travel, set the layer's Rotation to 90.
- **Cylinder emitters** (Ground Slam dust, Domain Burst edge): particles should move outward from the centre.

- **Distant sounds:** walk away from a looping effect. It should get quieter and duller, and be silent near the layer's **Silent at** distance.
- **Upload limits:** Roblox caps free audio uploads per month, so upload the first take of each sound before the extras.

## Change the code

`index.html` holds a copy of `FXPlayer.luau`. After editing the Luau file, paste it into the `<script id="luau">` block. `node test.mjs` fails if the two differ, and also checks the presets, export, sounds and file handling (it needs Playwright).
