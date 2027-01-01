# Living Bodies

A body with weight, muscles that let go and joints that stop where joints stop. Plain GDScript, no other dependencies.

```gdscript
var body := LivingBody.new(parts, before, tip, tune, ground, wall)

# alive: once a picture, the pose he should be in
body.follow(parts, tip, delta)
body.hit(where, push, 2.4)  # numbs him near `where`; he sways, steps, and holds the wound for 2.4 s
body.kneel = 1.0            # down on one knee; 0 brings him up
body.tick(delta)
body.calm()                 # nothing is left to see: the animation can have him back

# dead
body.die(brace)             # legs first, then the back; `brace`: he puts out a hand
body.tick(delta)            # until body.resting

body.parts                  # 18 transforms in the world, ready to draw
```

- `parts`: where the 18 parts of him are now, in the order of `LivingBody.Part`. Unturned, a part belongs to a man standing with his arms out who looks along +Z, his left hand at +X.
- `before`: the same a thirtieth of a second ago, so that he goes on with the speed he had. May be the same array.
- `tip`: the point of what he holds in his right hand.
- `ground(x, z)` gives the height there; `wall(x, z)` the metres to the nearest wall, below zero inside one.
- `heap`: `points` of bodies that already lie there. He comes to rest on top of them.

`WornHat` sits on a head until its brim is pushed by the ground, a wall or a body. A push onto the crown leaves it on.

A body costs about half a millisecond a picture on an i7-1185G7 while it moves, and nothing at rest. It does not push Godot's own physics bodies.

## A body that moves by itself

`LivingMover` walks, runs, jumps, sits, crawls, trips, catches himself, falls and gets up without any recording, and moves differently with each wound. `LivingRig` puts him into any humanoid skeleton. What he learned and how to use it: [REACTIONS.md](REACTIONS.md). Where he learned it: [training/README.md](training/README.md).
