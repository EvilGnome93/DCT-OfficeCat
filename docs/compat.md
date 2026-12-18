# Compatibility with other mods

Tested on 18.12.2026 with Area Extension 0.7.3, The Office 0.2.1 and DCT_SecondFloor, all bought on the test save.

**Decided (EvilGnome93):** our mods support The Office 0.2.1 only. Its 0.2.4 adds a second floor of its own that does not fit with Second Floor, so 0.2.4 is not supported.

## Office Cat

| Check | Result |
|---|---|
| Derp shows up and walks around | Works |
| Petting and purr | Works |
| Area Extension yard door | Derp walks up to it (the navmesh goes there) but the door does not open for him. He napped in front of it. |
| The Office room, west yard, Area Extension office | At first Derp never left the main hall: he wandered at most 7 m and appeared near racks. The walking map does reach The Office room and everything west of the hall (only the east yard is off it). **Fixed** in `body.lua`: 30% of his walks are a stroll to a random place up to 40 m away (same floor, complete route only); a long walk is finished before the next. Checked: he visits all these areas without walking through walls. |
| Calling with Ctrl+F10 downstairs | Works: he walks over to you |
| Second floor (stairs) | Second Floor adds no navmesh upstairs, so there is no way up. Called with Ctrl+F10 from upstairs, Derp walked in one diagonal line up through the floor (the "no way, go straight" fallback). **Fixed** in `body.lua`: going straight only on the same floor (within 1 m height), for calling and for hunting. Checked: called from upstairs, he stays put ("sees no way to you" in the log). |
| Spawning near a rack upstairs | Derp appeared upstairs: no navmesh there, so the old code fell back to the spot in front of the rack. Up there he can only go in straight lines (through machines, over the hole of the 75% floor) and never gets down. **Decided (EvilGnome93):** for now he only appears where the navmesh is, so racks upstairs are safe. Fixed in `body.lua` (`place_near`). |
| Up and down the stairs | **Decided (EvilGnome93):** Derp gets his own way upstairs. `upstairs.lua` reads the stairs from `DCTMods/DCT_SecondFloor.floor.txt` (Second Floor's numbers: floor 4.25 m up, stairs 3.85 m long), checks with a trace that the floor is really there, and measures the hall's build area in 25 cm cells with traces from above (`floorgrid.lua`, tested in `tests.lua`): floor at 4.25 m counts, machines, rails and the stair hole don't. The full floor is 21,000 traces (0.7 s), spread over about 18 s at 60 traces per 50 ms, again every minute. `nav.lua` joins the game's walking map to the foot of the stairs, a climb along the middle of the treads and the upstairs map. The first try was too early (Second Floor builds its floor about 20 s after loading): it now tries again every 10 s until the floor is there. Checked: called from upstairs, Derp walks to the stairs and climbs them. |

Ctrl+F10 called Derp to you (host only). Added as a test key, kept for everyone (EvilGnome93, 18.12.2026). Now Ctrl+F5, see below.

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
| Second floor | Wall shelves can not be placed on walls upstairs. Cause: the game hangs wall shelves at fixed heights above the ground floor (`DCTCableSettings.WallShelfHeights`, 94/204 cm); upstairs the preview is under the floor. Moving the build grid, the wall boxes or the hall floor box did not help. **Fix written for Second Floor** (`wallheights.lua`, local branch `wall-items-upstairs` in a clone of TheBeepBoop/DCT-Second-Floor): while the player holds a wall shelf, sign or poster upstairs, the heights are raised by 4.25 m. Raising them always sent cables up through the ceiling (cables count from their own floor), so only while holding one. Checked: shelves, signs and posters place upstairs, cables follow shelves upstairs. Wall Shelf Fix now also works upstairs (own commit). |

## Poster

| Check | Result |
|---|---|
| Hall walls with Area Extension | Posters (new and old) were invisible. Found by switching mods off: Area Extension's `hole` (the hall rebuilt from blocks). Poster drew its paper 0.6 cm from the board's anchor, which lies 1.2 cm behind the wall's collision face: the paper sat at y 1500.6 / x 1000.6, inside Area Extension's blocks (face at y 1500 / x 1000, plus up to 0.8 cm of light strips). The game's own wall sign sticks out to y 1494, so it stayed visible. **Fixed** in `display.lua`: `WALL_GAP` 2.5 cm (paper 1.3 cm in front of the collision face). Checked: all posters visible with Area Extension, look is fine. |
| The Office room, Area Extension office | Was refused ("It hangs on a wall – aim at one"): the game only hangs wall signs on walls in the active hall's list of wall boxes (`DCTLocation.Walls`, BoxComponents), and the mods build their walls from blocks. Area Extension and The Office also shrink the hall's own east, west and south wall boxes to 1 cm. **Fixed** in `walls.lua`: solid, thin (≤ 30 cm), long (≥ 1 m), high (≥ 2 m) blocks standing on the floor get a box of their own on that list, 1.5 cm thicker on both faces (in the same place as the block the game hit one or the other by chance). The Poster also skips the game's build area check (`Placement.bIgnoreZones`, like Area Extension does for its office furniture); a veto takes its place: inside the hall's build grid, or on one of these walls. Checked: The Office back and side walls, Area Extension office east and west walls, the hall's east wall, the outside of Area Extension's office. |
| Area Extension office, north and south walls | Window walls (glass from 1 to 2.4 m): no poster. Correct. |
| The Office front wall, from inside the office | "Space is blocked". Nothing is in the way, physically or in the build records. Most likely the game's build grid: the cells under the hall's south wall (y -1930..-1900) stay taken, and a poster there reaches 1.2 cm into the row -1950..-1925. The game's own wall shelves can't go there either, so not ours. Could be fixed by The Office (front wall on the 25 cm grid). Accepted. |
| Outside the datacenter | Not possible. Fine for EvilGnome93. |
| Second floor | Nothing could be placed on walls upstairs: the wall sign hangs at its `MountHeight` (110 cm) above the ground floor. Fixed by the same Second Floor change (it raises the sign's `MountHeight` too). Checked: posters place upstairs. |

Note: a bridge script that listed all parts of the new poster (K2_GetComponentsByClass with SceneComponent) most likely crashed the game (access violation, 18.12.2026 11:58). Don't scan the poster's parts like that again.

## Key clash

Second Floor binds Ctrl+F10 to a debug log mark (when its DebugLog setting is on, the default), so calling Derp also wrote such a mark and showed its message. Ctrl+F6 to F9 are the ModKit's, F12 is Steam's screenshot. Ctrl+F11 is the fullscreen toggle in windowed mode. **Decided (EvilGnome93):** Derp's call key is Ctrl+F5.
