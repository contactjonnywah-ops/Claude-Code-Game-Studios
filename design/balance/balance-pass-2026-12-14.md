# Balance pass, 14 December 2026

Jonny picked a balance pass across all seven contracts after pacing (rush and timing),
telekinesis and walking paths changed how hard scaring is. This note is the rationale for the
values changed; the numbers live in `data/`.

## Method

`tools/balance/sim.cjs` plays a contract in the built game. It is a simulated player that knows the
victims' phobias (as if found from clues), dodges the hunter's trap and the priest's rite, and
uses the strongest unlocked power that is fresh. It ran each contract twice: patient (a scare every
13 s, past `scareSettleSeconds`) and spammy (every 4 s).

Targets: a patient player wins every contract inside the 12-minute night (the brief's 10–15
minute session), contract 1 is not over in a minute, and spamming is slower or risks a flee.

## What the first run showed

- Contract 1 (Gerald) died in under a minute, even with patient play.
- Contracts 2, 4, 5 and 7 could not be won by patient play: current energy hovered near zero,
  because tier 1 scares on victims with resolve 1 or more cost about what they earn. Total earned
  rarely reached tier 3 (250) before dawn.

## Changes

| Value | Was | Now | Why |
|---|---|---|---|
| `night.json` tiers | 100 / 250 / 500 / 900 | 80 / 200 / 400 / 700 | Energy was the gate; stronger, fresher powers come sooner |
| `night.json` trickleEvery | 10 s | 6 s | Keeps a careful player able to act |
| `config.json` rushDamp | 0.4 | 0.5 | A rushed scare loses more fright |
| `config.json` rushFlight | 1.5 | 3 | Flight outpaces fright when scares crowd together (Jonny's rule) |
| Gerald resolve | 0.8 | 1.5 | Contract 1 lasted under a minute |
| Agnes resolve | 1.2 | 1.0 | Contract 4 was never won |
| Edna resolve | 1.3 | 1.0 | Contract 7 needs two deaths; she sat near zero fright |
| Medium fearMult | 0.6 | 0.8 | As above |

## After

| Contract | Patient (13 s) | Spammy (4 s) |
|---|---|---|
| 1 Nervous accountant | won, 3:29 | won, 2:49, Flight 68 |
| 2 Deaf organist | won, 5:13 | won, 8:57, Flight 43 |
| 3 Family with a dog | won, 8:41 | won, 3:17, Sandra's Flight 77 |
| 4 Devout grandmother | won, 3:42 | lost at dawn |
| 5 Ghost-hunting influencer | won, 6:44 | lost, he fled |
| 6 Student house | won, 9:20 | won, 4:25, Flight 100 on one |
| 7 Medium and husband | lost at dawn (Edna 52) | won, 9:41 |

Patient play wins six of seven; the simulated player scares one victim at a time, and contract 7
rewards switching between Edna and Bernard (each has their own pacing clock), which it does not do.
Spamming wins some households quickly but runs Flight close to 100, a real risk of a flee.
