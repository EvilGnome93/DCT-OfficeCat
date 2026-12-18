# Office Cat (DataCenter Tycoon mod)

A cat has moved into your datacenter. His name is Derp. He is cute. He is also a menace.

Every now and then a cat wanders in, walks up to one of your racks and steps on the power button. You switch the rack on again in its menu. Or you can try to keep the cat happy: walk up to it and pet it, and it will leave your racks alone for a while... until it gets bored again.

> Status: **phase 1, in testing**. Co-op is not tested yet. Back up your saves before trying the mod.

## Features (phase 1)

* The cat shows up on its own at random times
* While it is restless, it walks to a random running rack and switches it off
* Pet the cat (interact key) to calm it down for a while. It purrs
* On-screen messages when the cat strikes or gets petted
* A panel at the bottom right lists the racks the cat switched off, until they are all on again. It hides while a menu is open
* DataAI comments on it too (subtitle only, her voice is recorded)
* Built for co-op, but not tested yet: the host runs the cat, everyone should see the same cat, and anyone should be able to pet it. Every player needs the mod
* Settings for how often it shows up, how often it makes mischief, how long petting helps, whether it makes mischief at all, and an on/off switch

The cat walks, sneaks up on its prey, sits down when it has nothing to do and takes naps. Its shape is made by `tools/make_cat.js` (`node tools/make_cat.js` writes `cat_model.lua`). A rigged and animated model can still replace it in phase 2.

## Roadmap

| Phase | What |
|-------|------|
| 1 | Cat logic with a simple cat: visits, switching racks off, petting, co-op sync, settings |
| 2 | Real cat model with walk, sit and sleep animations (cooked .pak) |
| 3 | Food and water bowls, maybe a cat bed, to keep the cat happy longer |
| later | More mischief as an option: network outages, chewed cables that need replacing |

## Requirements

* DataCenter Tycoon
* [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) 4.0.0
* DCT ModKit 0.8.4

## Install

Not released yet. To try it, put this folder at `DataCenter Tycoon/DCTMods/OfficeCat` and restart the game.

## Settings

In `config.json`. Ctrl+F7 in the game reads the file again. In co-op the host's settings count.

| Setting | Default | What it does |
|---------|---------|--------------|
| `enabled` | true | Turns the cat on or off |
| `misbehave` | true | Off: Derp only visits, walks around and naps. He never switches anything off |
| `language` | auto | `auto` (like the game), `en` or `nl` |
| `spawn_minutes` | 5 | While there is no cat, it may show up every time this many minutes have passed |
| `spawn_chance` | 40 | Chance in percent that it does |
| `visit_minutes` | 20 | How long it stays. 0: it does not leave |
| `mischief_minutes` | 6 | Average time between switching racks off |
| `pet_minutes` | 10 | How long the cat stays calm after petting |
| `max_per_hour` | 6 | Most racks it switches off in an hour |

## Credits

Made by EvilGnome93 for the Casual Chaos Collective.
Purr: the first second of "Surprised cat purring" by freesound_community on [Pixabay](https://pixabay.com/sound-effects/search/purring/) (Pixabay Content License).
Thanks to [shinobiofgloom/datacenter-tycoon-mods](https://github.com/shinobiofgloom/datacenter-tycoon-mods) for showing how DCT mods are put together.
