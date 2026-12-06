<!-- PROTOTYPE - NOT FOR PRODUCTION
     Question: Does scooping very tiny voxels with a first-person shovel feel good, and run smoothly, in the browser?
     Date: 2026-12-06 -->
# Muck — tiny-voxel scooping spike

**Hypothesis:** First-person shovelling of 5 cm voxels (1,048,576 in a 6.4 × 3.2 × 6.4 m plot)
feels good and runs smoothly in a browser with three.js, chunked face-culled meshes and a
cellular settle for loose muck.

**Run:** double-click `index.html` (plays offline). Click to start; click to scoop, click again
to dump; WASD, mouse, Space; R resets; M mutes. Tuning values live in `config.js`.

**What's in it:** grass, topsoil, clay, and mud that flows; bedrock you can't dig. Dug mud
slumps into the hole, and dumped muck pours and piles at its angle of repose (mud spreads
flatter). Real-time stats show in the top left.

**Status:** in progress, waiting for the person to play it.

**Findings so far (headless software renderer):**
- About 44k faces for the whole plot; a full remesh at load takes about 0.8 s.
- A scoop takes under 1 ms; the settle step costs about 0.1 ms; remeshing touched chunks takes about 5 ms.
- 70–80 FPS even in software WebGL, so a real GPU should hold 60 easily.
- Feel is not judged yet: it needs a person playing it.
