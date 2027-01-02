# Where the sounds come from

The files here are cut from the web version's sound sheet; it does not use every recording below. Before the game is shown to others, those marked CC BY must be named in it: busiuq, whatsanickname4u, iainmccurdy, snotch, arundasstp. **The farm test does not name them yet.**


All of them are recordings under CC0 (free for any use, also in games that are sold, no credit needed), except the one marked CC BY 3.0: that one is also free to use and sell, but its maker must be named wherever the game is shown. The demo does so on its pause screen. Each licence was read on its page on 2026-12-28. `sounds.py` cuts and layers them into `bake/sounds.mp3`.

| Used for | Recording | By |
|---|---|---|
| Light swings | [swing the katana](https://freesound.org/people/busiuq/sounds/544508/), **CC BY 3.0, name the maker** | busiuq |
| Slash inside every cut and severed limb | [Samurai Slash2](https://freesound.org/people/nekoninja/sounds/512785/) | nekoninja |
| Heavy swings, dodges | [swoosh.wav](https://freesound.org/people/PorkMuncher/sounds/263595/) | PorkMuncher |
| Blade on blade: katana against sabre, Norse sword, spear, axe, mace | [Medieval sound effects - Weapon impacts](https://opengameart.org/content/medieval-sound-effects-weapon-impacts) | Ben Jaszczak and Brian Nelson, Still North Media |
| Katana drawn, sheathed and swung; sabre slides; dagger and axe swings; arrow passing | [Medieval sound effects - Weapon textures](https://opengameart.org/content/medieval-sound-effects-weapon-textures) | the same |
| Body of cuts, stabs and falls | [Impact](https://opengameart.org/content/impact) | qubodup |
| Wet part of cuts and stabs | [Squish sounds effects](https://opengameart.org/content/squish-sounds-effects) | EZduzziteh |
| Severed limbs, pulling a blade out | [8 wet squish, slurp impacts](https://opengameart.org/content/8-wet-squish-slurp-impacts) | Independent.nu |
| Blood spray, heavy landings | [40 CC0 water / splash / slime SFX](https://opengameart.org/content/40-cc0-water-splash-slime-sfx) | rubberduck |
| Steps, dodges, falls | [Fantozzi's footsteps](https://opengameart.org/content/fantozzis-footsteps-grasssand-stone) | Fantozzi |
| Leather grip, buckles | [Fantasy weapons and apparel SFX library](https://opengameart.org/content/fantasy-weapons-and-apparel-sfx-library) | Vehicle |
| Ronin and Raizo: attack shouts, breath, roars | [Male Grunt/Yelling sounds](https://opengameart.org/content/male-gruntyelling-sounds) (offered under CC0 and OGA-BY; CC0 taken) | megaboots |
| Ronin: wounds, last breath, fear | [Grunts of male death and pain](https://opengameart.org/content/grunts-male-death-and-pain) | Pompei2 |

## Music and ambience (`music.py`, played by `score.js`)

The tunes are written in `music.py`, note by note, in the *miyako-bushi* scale on G (the kite in *min'yo*). Each note is one recorded string, drum or breath, tuned to its place. Licences read on each page on 2026-12-28; those marked CC BY need their maker named wherever the game is shown.

| Used for | Recording | By | Licence |
|---|---|---|---|
| Shakuhachi: whole phrases of the player Todd Barton | [470651](https://freesound.org/s/470651/) | makenoisemusic | CC0 |
| Koto strings | [365242](https://freesound.org/s/365242/) | RutgerMuller | CC0 |
| Low strings (a kayageum, the koto's Korean relative) | [24551](https://freesound.org/s/24551/) | spt3125 | CC0 |
| Shamisen | [Suiko VS-1 Shamisen C5](https://freesound.org/s/729363/), its low pick from [shamisen](https://freesound.org/s/721267/) | brotherandroid, claywh | CC0 |
| Temple bell | [Bell at Daitokuji temple, Kyoto](https://freesound.org/s/131348/) | nahmandub | CC0 |
| Horagai, the war conch (warhammer) | [Snailhorn](https://freesound.org/s/64830/) | Ohrwurm | CC0 |
| Drum kit of the grooves: low, middle, small, shime, high | [taikoset1](https://freesound.org/s/127337/) | whatsanickname4u | **CC BY 3.0** |
| Great drum and sticks | [taiko1](https://freesound.org/s/95624/) | whatsanickname4u | **CC BY 3.0** |
| Falls | [165108](https://freesound.org/s/165108/), [274259](https://freesound.org/s/274259/) | LXX.70, kwahmah_02 | CC0 |
| River | [231536](https://freesound.org/s/231536/) | VKProduktion | CC0 |
| Wind | [156992](https://freesound.org/s/156992/) | chrscrwfrd18 | CC0 |
| Dry grass | [Wind and Insects (Crete)](https://freesound.org/s/744207/) | iainmccurdy | **CC BY 4.0** |
| Forest birds | [385280](https://freesound.org/s/385280/) | bajko | CC0 |
| Bush warbler | [09053104n](https://freesound.org/s/73387/) | snotch | **CC BY 4.0** |
| Crows | [Crows call from distant woods](https://freesound.org/s/403978/) | arundasstp | **CC BY 4.0** |
| Evening insects, Kashiwa | [365257](https://freesound.org/s/365257/) | RutgerMuller | CC0 |
| Rain | [656754](https://freesound.org/s/656754/) | tsunchoo | CC0 |
| Fire | [249418](https://freesound.org/s/249418/) | midimagician | CC0 |

Chords and lead tunes of both fights are in `tunes.json`; `music.py` plays them and the game looks its own notes up in the same file. The fights are drums and koto only: `stalk` and `raizo` are each a whole battle song from the first beat, `fight`, `blaze` and `fury` add more hands. A phone speaker plays next to nothing below 500 Hz, so drums get their own overtones added (`skin`) and are mixed by what is left there (`ear`). `koto`, `taiko`, `tom`, `shami`, `biwa`, `flute`, `kaya`, `bell`, `odaiko`, `horagai` and `conch` are single notes: the warnings, and what the hero plays with his weapon. The flute lines are one long note of Todd Barton's, tuned.

Cut from the site's 128 kbit/s previews. For a game that is sold, download the originals and run `music.py` again. Thunder is still made by calculation.

## The battle song and the cues (`design/audio/make_music.py`)

`battle`, `shamisen`, `taikobeat`, `bowed` and `breath` (.wav) are written for this version. Their makers are all in the table above; nobody new has to be named.

| File | What is in it |
|---|---|
| `battle` | Biwa: the low shamisen pick (claywh, CC0) on a kayageum string (spt3125, CC0), tuned. Tsuzumi: calculated, with a little of the small drum of taikoset1 (whatsanickname4u, **CC BY 3.0**) |
| `shamisen` | Suiko VS-1 Shamisen C5 (brotherandroid, CC0) |
| `taikobeat` | taikoset1 and taiko1 (whatsanickname4u, **CC BY 3.0**) |
| `bowed` | Calculated, no recording of a bowed string; one sweep of the same biwa under it |
| `breath` | Shakuhachi of Todd Barton (makenoisemusic, CC0), with calculated air |

## The title music

`title.mp3` was supplied by the game's maker on 2 January 2027. It was made with ElevenLabs (the tag in the file says so). Its licence depends on their ElevenLabs plan and **has not been checked**.
