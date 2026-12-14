# Act two contracts: twists and balance (2026-12-14)

Act two ("Under New Management") adds contracts 8 to 12. Death Inc. is bought by Eternal Holdings, and every contract now
carries a **client requirement** (`twist` in `data/contracts/*.json`, rules in `src/game/twists.ts`). The act opens on
the acquisition letter (`data/mortimer.json` `letters.act2`) and ends on Prudence Vale's epilogue: the auditor booked
her own death and becomes Mortimer's line manager.

| # | Contract | House | Twist (`twist` keys) |
|---|---|---|---|
| 8 | Just the Husband | house | `spare: [wendy_oddie]`: killing Wendy fails; she may flee |
| 9 | Budget Cuts | cottage | `maxTier: 3` against a sceptic (converts at tier 3) |
| 10 | Quiet Hours | manor | `bannedTypes: [sound]` |
| 11 | An Unfortunate Accident | house | `deathRoom: Kitchen` (held at 99 elsewhere), `roomBonus: 2` |
| 12 | The Audit | manor | `maxUses: 2` per ability |

Also supported, unused so far: `deadline` (hour the night ends), `banned` (ability ids).

## Sim results (tools/balance/sim.cjs, patient 13 s / spammy 4 s)

| Contract | Patient | Spammy |
|---|---|---|
| 08 | won 209 s, or lost: killed Wendy (careless aim) | won 261 s, Wendy fled |
| 09 | won 508 s | won 505 s |
| 10 | won 378 s | lost at dawn |
| 11 | won 196 s (builds to 70, finishes in the kitchen) | won 185 s |
| 12 | won 587 s | lost at dawn |

Tuning: Nigel resolve 1.5, Barry 0.9 (awake until 1:30 so the sceptic can be converted), Philippa 1.7, Terry 1.3 with
three kitchen visits, Prudence 1.5. The sim targets only non-spared victims and, with a death room, saves scares for it
once fright reaches 70. Run it with `CHROME=/opt/pw-browsers/chromium` when the pinned Playwright has no browser.

# Act three: Performance Improvement Plan (2026-12-14)

Prudence Vale, now dead and Mortimer's line manager, puts him on a PIP: five contracts that mix requirements. The
finale is at his old manor; the victim is his descendant, who joins Death Inc. as his trainee (epilogue). New traits in
data/traits.json, data only: `stubborn` (flightMult 0.4, fearMult 0.9), `anosmic` (smell 0), `chilly` (temperature 0,
unused after tuning).

| # | Contract | House | Twist | Patient | Spammy |
|---|---|---|---|---|---|
| 13 | Two for One | house | both by 4 am (`deadline: 28`) | won 560 s | won 273 s |
| 14 | The Night Shift | cottage | `bannedTypes: [sight]`, never sleeps | won 534 s | won 485 s |
| 15 | The Lodger | house | spare the landlord + death only in the Spare bedroom (x1.5) | won 404 s | won 357 s |
| 16 | The Smart Home | manor | no sound + each power 4 times | won 703 s | lost at dawn |
| 17 | The Exit Interview | manor | Library only (x2), by 4 am, tier 4 at most | won 430 s | lost at deadline |

Tuning: Maureen resolve 0.85 (stubborn), Zane 1.2 (stubborn, awake till 3:30: asleep victims ignore silent scares),
Rupert 1.9 (in the library 22:45 to 2:00).

# A house per contract (2026-12-14)

Jonny: "Every contract should have a new house fitted to the victim." Contracts 1, 4 and 5 keep the hand-made houses
already built for Gerald, Agnes and Kayden; the other 14 get their own from tools/houses/plans.py (build with
`python3 tools/houses/build.py`, which also rewrites the victims' routine spots, clue positions and each contract's
`house`). Patient sim after the move: every contract won except 07 (lost at dawn, as before). Retuned: Doris resolve
0.85 to 1.19 (her bungalow is small: won in 144 s, now 339 s; spam loses), Rupert 1.9 to 1.8 (417 s).

## Houses v2: every home a different size and shape (2026-12-14)

Jonny: "Every house is the same size. This breeds repetition." Each contract's home now fits its
victim (tools/houses/plans.py): an L-shaped bungalow (Doris), a wide detached house with a garage
(Hargreaves), a three-floor terrace six metres wide (students), a lighthouse with a four-storey
tower (Crumps), a semi with a conservatory (Oddies), a two-up two-down (Barry), a U-shaped country
hall round a courtyard (Philippa), a rambling bungalow round a huge kitchen (Terry), a penthouse
(Prudence), a house with a candle-workshop wing (Pickerings), a narrowboat on the canal (Maureen),
a three-floor townhouse with the box room in the attic (Simon), a smart home with a mezzanine
(Zane) and Castle Mortimer with a gatehouse, chapel, great hall and tower bedroom (Rupert).

Engine: any number of floors and flights (stairs.ts flightsOf/onStairs), floors that cover only part
of the house (the ghost moves to the nearest room on [ / ]), ground types, front door on any side,
kits that face any wall (look.back). The ghost starts away from the victims' starting room.

Sim (patient 13 s / spammy 4 s), after the move: every new-house contract won with patient play
except 07 (lost at dawn with one of two dead, as before). Doris's resolve 1.19 -> 1.05 (won 274 s;
spam loses). Spam still wins contracts 8-11, 13-15 and 17: a pass on that is a possible follow-up.
The sim now floats the ghost beside a victim inside the same room and hides from the priest on any
floor plan.

## Anti-spam pass (2026-12-14, Jonny's pick)

Before: spamming (a scare every 4 s when affordable) won 8 of the 14 new-house contracts, because a
rushed scare still landed half its fright and the Flight it added was based on that damped fright.

- `rushDamp` 0.5 -> 1: a rushed scare lands gap / settle of its fright, so rushing never earns more
  fright per second than waiting (and costs more energy).
- Rush Flight now uses the scare's undamped fright (src/game/fear.ts `raw`), and `rushFlight` 3 -> 4:
  crowding scares makes victims run.
- A dog's bark no longer resets the victim's settle timer (it made every scare near Biscuit "rushed").
- Kayden (contract 5) resolve 0.9 -> 0.7: patient play could not kill him before he slept.

Sim after (patient 13 s / spammy 4 s): patient wins every contract except 07 (exorcised at 688 s with
one of two dead). Spam loses every contract except 15 (won at 561 s, against 326 s patient; the sim
waits for the box room there, so it is not pure spam). Spam usually loses by Flight: 24-31 s on
contracts 1 and 2.

## Set pieces (2026-12-14, Jonny's pick)

Every house has one big scare, the Set piece power (H, tier 2, 30 energy, base fright 22), which
works on that house's piece once a night: the organ, the washing machine, Mo's speaker, the great
lamp, the conservatory plants, the boiler (spiders), the grandfather clock (silent, for Quiet
Hours), the hob, the printer, the candles, the bilge (water), the telly, the smart screens, the suit
of armour, and for the hand-made houses the wind-up doll, the backwards Songs of Praise and the
livestream. The piece's own scare types count (a twist that bans them bans it: a unit test checks
no contract bans its own). Anyone on that floor within `setpieceReach` (7 m) feels it, which makes
it dangerous near a spared victim. Big gains over a calm victim's floor add Flight, so it lands best
on someone already frightened. Pieces are `setpiece` options in tools/houses/plans.py (SP helper).

Nigel's resolve 1.5 -> 1.3: contract 8 was a knife-edge the sim lost to collateral scares on Wendy.
Sim after: patient wins all but 07; spam loses all but 15.

## Lighthouse fix (2026-12-14, Jonny's pick)

Contract 07 was the one patient play lost: Edna's sightings filled Suspicion, the priest came at
midnight, and Bernard slept in the tower from 23:00 where deaf-and-asleep left little that landed.
Medium seeEvery 8 -> 10 and seeSuspicion 2 -> 1; Edna resolve 1.0 -> 0.8, Bernard 1.1 -> 0.9;
Bernard keeps watch in the watch room 23:15-00:45 before bed. Sim: patient wins at 300 s, spam
flees at 334 s. Every contract is now won by patient play and lost by spam except 15 (spam wins
slowly there).
