# Office Cat (DataCenter Tycoon mod)

A cat has moved into your datacenter. It is cute. It is also a menace.

Every now and then a cat wanders in, walks up to one of your machines and knocks it offline. You fix it the usual way, just like any other outage. Or you can try to keep it happy: walk up to the cat and pet it, and it will leave your racks alone for a while... until it gets bored again.

> Status: **planning / phase 1**. Nothing playable yet.

## Features (phase 1)

* The cat shows up on its own at random times
* While it is restless, it picks a random powered machine and causes an outage, using the game's own outage system
* Pet the cat (interact key) to calm it down for a while
* On-screen messages when the cat strikes or gets petted
* Co-op ready: the host runs the cat, everyone sees the same cat and the same outages, and anyone can pet it
* Config file for spawn chance, mischief interval, pet cooldown and an on/off toggle

In phase 1 the cat is a placeholder shape. A real (free, rigged and animated) cat model comes in phase 2.

## Roadmap

| Phase | What |
|-------|------|
| 1 | Cat logic with a placeholder: spawning, outages, petting, co-op sync, config |
| 2 | Real cat model with walk, sit and sleep animations (cooked .pak) |
| 3 | Food and water bowls, maybe a cat bed, to keep the cat happy longer |
| later | Nastier mischief as an option (chewed cables that need replacing) |

## Requirements

* DataCenter Tycoon
* [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) 4.0.0
* DCT ModKit 0.5.4

## Install

Not released yet.

## Credits

Made by EvilGnome93 for the Casual Chaos Collective.
Thanks to [shinobiofgloom/datacenter-tycoon-mods](https://github.com/shinobiofgloom/datacenter-tycoon-mods) for showing how DCT mods are put together.
