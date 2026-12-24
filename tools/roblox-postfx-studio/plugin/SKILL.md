---
name: roblox-postfx
description: Style a Roblox place with post-processing (bloom, HDR, LUTs, cel shading, outlines, screen effects) through the PostFX Studio plugin. Use when the user wants to change how their Roblox game looks and Roblox Studio is connected over MCP.
---

# Roblox PostFX Studio

Needs the Roblox Studio MCP server and the PostFX Studio plugin, with the place open in Edit mode.

1. Run `return require(game.ServerStorage.PostFXStudio).help()` with `execute_luau`, data model `Edit`. It lists every command, setting and range. If no answer comes back, use `print(...)` in place of `return`. If the module is missing, ask the user to install the plugin and reopen the place.
2. `FX.status()`, then `FX.lutTest()` and a screenshot: one time per Studio, to learn whether LUTs are drawn and which way up. Follow the answer's `next`, then `FX.lutTest(false)`.
3. Pick the nearest `FX.look(name)` and take a screenshot.
4. Change a few settings per step with `FX.set({...}, "why")`, and take a screenshot after each. Light first (time of day, exposure, bloom, air), then colour, then lens. Judge the screenshot, not the numbers.
5. Check a bright spot, a dark spot and a character close up. Use `FX.compare(true)` for the original, and `FX.compare(false)` after.
6. For moments such as Hit: `FX.show("Hit")`, screenshot, `FX.show()`.
7. Playtest once, look for errors from `PostFX` in the output, and stop the playtest.

Tell the user what changed and how to undo it (Undo in the PostFX Studio panel). Do not edit the generated `PostFX` script in ReplicatedStorage: the next command rewrites its settings.
For a colour style that no built-in LUT gives, write one with `FX.film(function(r, g, b) ... end)`.
