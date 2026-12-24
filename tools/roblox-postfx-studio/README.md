# Roblox PostFX Studio

Open `index.html` in a browser. Pick a look, change it, then download a file for Roblox.

- **Looks**: 13 starting points, from anime and cel comic to noir.
- **Light**: exposure, tone curve, eye adaptation, bloom, sun rays, time of day and air.
- **Colour**: 13 film LUTs or your own (`.cube` or a strip picture), balance, curve and split toning.
- **Cel**: colour bands with a shade colour, and outlines.
- **Lens**: blur, depth of field, vignette, film bars, grain, scan lines, comic dots, paper.
- **Moments**: short effects a game script sets off, such as Hit or Underwater.

Views: Meadow, Shrine, Cave, or a screenshot of your own game. **Compare** shows the Roblox default beside your look.

## Into Roblox

1. Export tab, **Download for Roblox (.rbxmx)**.
2. In Studio, right-click ReplicatedStorage, **Insert from File**.
3. Press Play. The script changes Lighting on each player's device only while the game runs.

From a LocalScript: `game.ReplicatedStorage.PostFX.Play:Fire("Hit")`. A second number sets how many seconds it holds; `0` ends it.
Give objects the tag `Outline` to outline them. The nearest 60 are drawn.

Attributes on the script: `UseLut` (off: the older colour sliders), `LutId` (your uploaded LUT picture), `FlipLut` (if colours look scrambled).

## Let Claude do it: the Studio plugin

`plugin/PostFXStudio.rbxmx` gives Claude commands inside Roblox Studio. Claude applies looks, takes screenshots and adjusts. A panel shows you each change, with Undo, Show original and Remove.

1. In Studio, Plugins tab, **Plugins Folder**. Put `PostFXStudio.rbxmx` there and restart Studio.
2. Turn on Studio's MCP server: Assistant, Settings, MCP Servers. Connect Claude Code or Claude Desktop there.
3. Open your place, click **PostFX Studio** in the Plugins tab, copy the message for Claude and add the look you want.

`plugin/SKILL.md` is an optional Claude skill, so that you do not have to paste the message.

- Looks show in Edit mode and run in the game: the plugin puts the `PostFX` script in ReplicatedStorage.
- Lighting settings of the look are saved with the place. **Remove** puts your own back.
- Claude can also write its own LUT as a formula, and open or save projects of the browser app.
- After changing `index.html` or a Luau file: `cd plugin && node build.mjs && node test.mjs`.

## How it works, and limits

- Roblox has no custom screen shaders. All colour work, cel bands included, is baked into one 1024 x 32 LUT for `ColorCorrectionEffect.ColorLutContent`. The preview draws through the same LUT.
- That property is new. Where it is missing, the script falls back to the closest brightness, contrast, saturation and tint. **Without LUT** previews that.
- A published game may need "Allow Mesh / Image APIs" switched on for the script to make its own pictures. Otherwise upload the LUT picture and set `LutId`.
- Bands follow screen brightness, not the light on each object: Roblox does not offer that.
- Roblox's exact bloom, tone curve and air are not public, so those are close, not identical.
- Not yet run inside Roblox Studio. The script and the plugin have been run in real Luau against a stand-in for Roblox.

Tests: `node test.mjs`
