# DCT-OfficeCat: an office cat for DataCenter Tycoon

A cat has moved into your datacenter. His name is Derp. He is cute. He is also a menace.

<img src="images/derp.png" height="260" alt="Derp, an orange striped cat, sitting on the datacenter floor">
<img src="images/derp-sleeping.png" height="260" alt="Derp asleep on his side, legs stretched out">

Every now and then a cat wanders in, walks up to one of your racks and steps on the power button. You switch the rack on again in its menu. Or you can try to keep the cat happy: walk up to it and pet it, and it will leave your racks alone for a while... until it gets bored again.

> Tested in co-op. Please report problems in
> [Issues](https://github.com/EvilGnome93/DCT-OfficeCat/issues).

## What it does

* The cat shows up on its own at random times
* While it is restless, it walks to a random running rack and switches it off
* Pet the cat (interact key) to calm it down for a while. It purrs
* Press **Ctrl+F5** to call Derp: he comes over to you (works for the host)
* On-screen messages when the cat strikes or gets petted
* A panel at the bottom right lists the racks the cat switched off, until they are all on again. It hides while a menu is open
* DataAI comments on it too (subtitle only, her voice is recorded)
* Works in co-op: the host runs the cat, everyone sees the same cat, and anyone can pet it. Every player needs the mod
* Settings for how often it shows up, how often it makes mischief, how long petting helps, whether it makes mischief at all, and an on/off switch

<img src="images/panel.png" width="400" alt="The panel at the bottom right: Switched off by Derp, Rack 03, Switch it on in the rack's menu.">

The cat walks, sneaks up on its prey, sits down when it has nothing to do and naps on its side. Its shape is made in Blender; `tools/from_blend.py` turns the Blender file into `cat_model.lua`. How it moves is worked out in code (`pose.lua`).

## Requirements

* DataCenter Tycoon (Steam, Windows)
* [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) 4.0.0
* [DCT ModKit](https://github.com/MajinBarx/DCTModKit) 0.8.4 or newer
* **Co-op: every player needs this mod**, in the same version

## Installing

The easy way: install **Office Cat** with the [ModRack Launcher](https://github.com/ModworksDCT/DCT-Launcher) (before: DCT Launcher).
It also installs UE4SS and the DCT ModKit, and keeps the mod up to date.

By hand: download `OfficeCat-v<version>.zip` from [Releases](https://github.com/EvilGnome93/DCT-OfficeCat/releases) and unpack it
so you get `DataCenter Tycoon\DCTMods\OfficeCat\mod.json`. Start the game and load a save.

Back up your saves first, as with any mod: `%LOCALAPPDATA%\AITycoon\Saved\SaveGames`.

## Settings

In the mod's settings in the game, or in `config.json`. Ctrl+F7 in the game reads the file again. In co-op the host's
settings count.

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

## Good to know

* Messages are in English and Dutch. Other game languages get English.
* Derp is not saved. After loading a save he is gone, and he comes back on his own. Racks he switched off stay off until
  you switch them on.
* DataAI's comment is a subtitle only: her voice is recorded, so she can't say new lines.

## Other mods

Tested with [Area Extension](https://github.com/ModworksDCT/DCT-AreaExtension) 0.7.3,
[The Office](https://github.com/p0st21/DCT-TheOffice) 0.2.1 and [Second Floor](https://github.com/TheBeepBoop/DCT-Second-Floor) 1.2.0.
The Office is supported in version 0.2.1 only. Version 0.2.4 brings a second floor of its own, which does not go
together with Second Floor, so it is not supported.

- Derp walks where the game's staff can walk: now and then he strolls into The Office's room, Area Extension's west
  yard and its office. The east yard is not on the walking map, so he doesn't go there.
- Second Floor: Derp takes the stairs. The game has no walking map upstairs, so he measures the upper floor himself
  (some seconds after loading, and again every minute as machines come and go). He comes up when you call him,
  strolls upstairs now and then and visits the racks there too.

Planned: Derp in Area Extension's east yard.

## Problems?

The game's log: `DataCenter Tycoon\AITycoon\Binaries\Win64\ue4ss\UE4SS.log`, lines with `[OfficeCat]`.

## Removing

Delete the `OfficeCat` folder. The mod puts nothing in your save. Switch on any racks Derp switched off.

## Credits

Made by EvilGnome93 for the Casual Chaos Collective.
Purr: the first second of "Surprised cat purring" by freesound_community on [Pixabay](https://pixabay.com/sound-effects/search/purring/) (Pixabay Content License).
Thanks to [shinobiofgloom/datacenter-tycoon-mods](https://github.com/shinobiofgloom/datacenter-tycoon-mods) for showing how DCT mods are put together.

## License

All rights reserved, see [LICENSE](LICENSE). You're free to play with this mod and show it in videos and streams. Want to
use its code, models or pictures, or upload it somewhere else? Just ask me first.
The purr sound (`sounds/purr.m4a`) falls under the Pixabay Content License.
Versions up to and including 1.1.1 were released under the MIT License and stay under it.

This mod uses the DCT ModKit API; it changes no game files.
