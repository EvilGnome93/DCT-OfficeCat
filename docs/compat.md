# Compatibility with other mods

Tested on 18.12.2026 with Area Extension 0.7.3, The Office 0.2.1 and DCT_SecondFloor, all bought on the test save.

## Office Cat

| Check | Result |
|---|---|
| Derp shows up and walks around | Works |
| Petting and purr | Works |
| Area Extension yard door | Derp walks up to it (the navmesh goes there) but the door does not open for him. He napped in front of it. |
| The Office room | Not seen yet |
| Calling with Ctrl+F10 downstairs | Works: he walks over to you |
| Area Extension office | Not seen yet |
| Second floor (stairs) | Second Floor adds no navmesh upstairs, so there is no way up. Called with Ctrl+F10 from upstairs, Derp walked in one diagonal line up through the floor (the "no way, go straight" fallback). **Fixed** in `body.lua`: going straight only on the same floor (within 1 m height), for calling and for hunting. Checked: called from upstairs, he stays put ("sees no way to you" in the log). |
| Spawning near a rack upstairs | Derp appeared upstairs: no navmesh there, so the old code fell back to the spot in front of the rack. Up there he can only go in straight lines (through machines, over the hole of the 75% floor) and never gets down. **Decided (EvilGnome93):** for now he only appears where the navmesh is, so racks upstairs are safe. Fixed in `body.lua` (`place_near`), not tested in the game yet. Later: real stairs walking from Second Floor's stairs and floor shape. |

Ctrl+F10 calls Derp to you (host only). Added as a test key, kept for everyone (EvilGnome93, 18.12.2026).

## Ceiling Shelf

| Check | Result |
|---|---|
| Shelves under the second floor, seen from below | Look right: the rods end at the underside of the floor |
| Placing a shelf upstairs | Works, but the shelf lands about 4 m from where you look: the aim surface stood at 2.55 m above the ground floor, below the upstairs floor, so the game aimed at the hall ceiling. Our grid itself is at the right height. **Fixed** in `grid.lua`: the surface is 2.55 m above the floor the player stands on and moves along on the stairs. Checked: lands where you look, upstairs and downstairs. |
| The Office room | Could be placed. **Decided (EvilGnome93):** not in an office, like Area Extension. Fixed with `headroom.lua`: no ceiling shelf where the ceiling is lower than 3.5 m (looked up from 2.85 m; The Office ceiling 3.00 m, under the second floor 4.05 m). Uses `DCT.on_can_place` (ModKit 0.8.0). Checked: refused in The Office, still fine in the hall, under and on the second floor. |
| Area Extension yards (outside) | Can not be placed. Good: a ceiling shelf outside makes no sense |
| Area Extension office | Can not be placed. Fine (EvilGnome93): a ceiling shelf in an office is weird anyway. No fix needed |
| Same shelves, seen from upstairs | Was broken: the rods went through the second floor up to the hall ceiling. The shelves were built before the floor and rods only ever got longer. **Fixed** in `rods.lua`: rods also get shorter when something that is not a shelf is in the way. The look hits the floor (a `TargetPoint` actor of Second Floor); the hit actor is read through `OutHit.Component:Get():GetOwner()`, as `HitObjectHandle.Actor` is nil in UE4SS. Checked: all 48 rods end at 4.05 m, none show upstairs. |

## Wall Shelf Fix

| Check | Result |
|---|---|
| Cables along wall shelves through walls (Area Extension, The Office) | Works |
| Second floor | Wall shelves can not be placed on walls upstairs. Not our mod: the game or Second Floor. EvilGnome93 reports it to the Second Floor creator (TheBeepBoop). |

## Poster

| Check | Result |
|---|---|
| Hall walls with Area Extension | Posters (new and old) were invisible. Found by switching mods off: Area Extension's `hole` (the hall rebuilt from blocks). Poster drew its paper 0.6 cm from the board's anchor, which lies 1.2 cm behind the wall's collision face: the paper sat at y 1500.6 / x 1000.6, inside Area Extension's blocks (face at y 1500 / x 1000, plus up to 0.8 cm of light strips). The game's own wall sign sticks out to y 1494, so it stayed visible. **Fixed** in `display.lua`: `WALL_GAP` 2.5 cm (paper 1.3 cm in front of the collision face). Checked: all posters visible with Area Extension, look is fine. |
| The Office room, Area Extension office, yards | Refused with the game's own message "It hangs on a wall – aim at one": the game does not count walls built by mods as walls. Fine for EvilGnome93. Not ours: those mods would have to make their walls count. |
| Second floor | Nothing can be placed on walls upstairs (also not the game's own wall sign or wall shelves): Second Floor, still in beta. Not ours. |

Note: a bridge script that listed all parts of the new poster (K2_GetComponentsByClass with SceneComponent) most likely crashed the game (access violation, 18.12.2026 11:58). Don't scan the poster's parts like that again.
