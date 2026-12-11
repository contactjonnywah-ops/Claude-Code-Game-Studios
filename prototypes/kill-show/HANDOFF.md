<!-- PROTOTYPE - NOT FOR PRODUCTION -->
# KILL SHOW LIVE — handoff for the next session

Read this first. It replaces the chat history of the session that built the current state.

## Where things are
- Game: `prototypes/kill-show/` (Three.js r158 UMD, plain scripts, no build). Entry `index.html`.
- Branch: `claude/cool-cray-jli4g0`.
- Playable artifact (owned by the original account): https://claude.ai/artifact/SnqVBanc96RrFGGtxgEjb1. Another account cannot edit it unless it is shared with edit access; otherwise publish a new artifact from `index.html` with `root` = `prototypes/kill-show`.
- Design record: `design/game-brief.md` (copied as `brief.md`).

## How the code is laid out
- Script order is the `SRC` list in `index.html` (`"wonder", "stream", "entrance", "brutal", "props", ...`). Every script shares one global scope: a `const` or `function` name reused in two files breaks the game (this has happened: `dropGun`, `_e`, `hazeTex`, `_cv`).
- Assets are `window.*` data URIs in `assets/*.js`, loaded by the `F` list in `index.html` as `[src, KB, hash]`. After changing anything in `assets/`, run `node tools/stamp-assets.cjs`.
- All tuning lives in `src/config.js` (`CFG`). Systems added recently: `force` (per-weapon shot force), `brutal` (gashes, limp, disarm, stagger, crawl, dodge/charge/grab), `bleeder` (arterial jets), `props` (shootable props, lighting rigs), `entrance` (opening lift), `clips` (Mixamo clips), `drs` (dynamic resolution), `rim`, `stream` (set streaming and batching).
- 3D enemies: `src/foes.js` (rig, poses, hit reactions, ragdoll, spurts), `src/brutal.js`, clips via `clipPose`. Rigged models live in `assets/chars.js`.
- The convict comes from the user's Mixamo GLB via `python3 -I tools/rig-convict-mixamo.py <glb>` (needs `pip install DracoPy`). It folds the 52 Mixamo bones onto the game's 17 and exports the clips. Re-running it rewrites the `convict` entry.
- The models rest in a T-pose: any code-set arm pose must lower the arm first (`armDown`, see `brutalPose`'s `arm()` helper).

## Hard-won rules
- Never put a `//` comment mid-line: it silently deletes the rest of the line. Use `/* */`. Scan with:
  `grep -nP "//(?![^'\"\`]*['\"\`]).*?(;\s*(const|let|for|if|return)\s|\}\s*(if|else|for)\b|;\s*[A-Za-z_][\w.\[\]']*\s*[\(=+-])" src/*.js | grep -vP "^\S+:\d+:\s*//"`
- Objects that move after load must not be batched or streamed: give the top-level object `frustumCulled = false` (stream.js skips those), or call `propRelease(obj)` before changing a batched piece.
- Headless (swiftshader) game time runs about 6x slower than real time: in Playwright tests wait on `gt`, not on wall-clock timeouts. A `setInterval` in the page can miss short game states; poll with `page.evaluate` instead.
- Smoke check: `node check.cjs` from `prototypes/kill-show` (must print `errors []`). Disable the opening lift in tests with `CFG.entrance.on = false` before `G.go()`.

## How the user likes to work
- Very short replies; one word if possible.
- Commit and push only when they say so ("commit and push"). Commit bodies use `Story: kill-show prototype (design/game-brief.md)`.
- Every commit and push also updates this note (Latest changes, Open threads) in the same push.

## Latest changes
- Fight behaviours tested headless on one grunt (odds forced up): dodge sidesteps only while aimed at; grab holds, slows and hurts, and a hit makes him let go; the charge started fine but its 1.1 s ran out before it reached you, so it almost never landed. `brutal.chargeT` is now 2.6 s: from 14 m the shoulder hit lands (1.3x melee, knockback).
- Crawl (`brutalPose` in `src/brutal.js`): an army crawl. Arms alternate reach, plant and pull; the opposite knee pushes; forward speed comes only on a pull (`e.spdK`). Going down takes `brutal.crawlFall` seconds: knees buckle, the body tips forward (root pitch in `src/update.js`), and the pose blends from the clip by slerp. The clip keeps playing until the blend is done (`crawling` in `foePose`).

## Open threads
- Barrels: break logic exists in `src/props.js` but no current set places a barrel, so it is untested.
- Not yet tested in play: stump caps, the dangling-rig chain fix. Dodge/charge/grab are tested headless but not at normal odds or by feel; the grab hold pose was not checked on screen; a grabbing grunt has only been released by a hit fed straight into `brutalHit`, not a real shot.
- Idea list offered but not built: crowd throws, kill-with-the-set (knock enemies into props), persistent wall damage, director-triggered hazards.
- Other enemies (butcher, gunner, bloater, bomber) still use code-made motion; Mixamo versions would let them use clips like the convict.
