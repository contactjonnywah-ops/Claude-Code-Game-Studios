<!-- PROTOTYPE - NOT FOR PRODUCTION -->
# Pivot note: Rubble Yard → physics clean room

The person, after the first build: "This is not what I envisioned. I want a clean room to test and
refine these physics. No gimmicks and no theme."

And: "I want to test a destruction physics idea: A solid object remains solid until it is hit
with force. Depending on the level of force, the point of impact creates new vertexes which have
gravity and act accordingly with the force. This should avoid the blocky look of voxels."

## Keep
- The material physics themselves: water as a particle fluid (Position Based Fluids), dirt that
  slumps past its angle of repose, rock and wood that break differently, support and toppling.
- Every physics value tunable in config.js.

## Change
- No theme: no yard, cabin, tower, pond, trees, fence, sky dressing or story.
- No gimmicks: no try-list, toasts or goals. A neutral test room (plain floor and walls, a grid
  for scale) where the person places objects and applies force to study how they behave.
- Destruction: drop voxels. Objects are smooth solid meshes that stay whole until hit. The impact's
  force decides how much breaks: new vertices are made at the point of impact, and the pieces they
  form get gravity and move with the force. No blocky look.
