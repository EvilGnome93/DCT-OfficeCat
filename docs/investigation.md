# Office Cat: investigation (step 1)

Date: 17 December 2026. Game: Unreal Engine 5.8, executable of 15 December 2026. Installed DCT ModKit: **0.8.4**.

The first part was written without running code in the game. The checks in the running game came after it, see "Test results in the game". Sources of the first part:

* the names in the game's executable
* the ModKit 0.8.4 source
* `DCTMods/_dump` (settings dump of 13 December)
* earlier in-game dumps from PosterMod, CeilingShelf and WallShelfFix
* the mods in shinobiofgloom/datacenter-tycoon-mods (commit b2b1954)

Labels used below:

* **Confirmed**: seen in an in-game dump, in the settings dump or in working mod code.
* **Likely**: follows from names in the executable or from how Unreal works. Not seen working.
* **Open**: needs a check in the running game.

## Summary

| Question | Answer |
|----------|--------|
| How do outages work? | A rack has a `NetworkState` (Ok, Outage, Booting). Players fix an outage at the panel on the back of the rack. Tested: the game can be made to start a real one on a chosen rack. Switching a rack off is also possible. |
| How do we find machines? | `DCT.find_all("DCTServerRack")`, then filter on power and status. |
| Is there a navmesh? | Yes, the ModKit already works with it. Tested: it reaches the front and back of every rack. |
| Can we hook into interact? | Yes. Tested: the game's own prompt "Pet the cat" and petting with E work for the host. Petting by co-op guests is open. |

## 1. Outages

### The rack network outage

This is the best match for the cat: it takes one rack offline, does no permanent damage and has its own repair.

* Class: `/Script/AITycoon.DCTServerRack` (parent `Actor`). **Confirmed**
* `NetworkState`, enum `EDCTRackNetwork`: 0 Ok, 1 Outage, 2 Booting. SlaDiagnose reads it as a number with these meanings. **Confirmed**
* `OnRep_NetworkState`, `GetNetworkState` and `HasNetworkOutage` exist in the executable. The `OnRep_` function means the state is sent to co-op guests. **Likely**
* `Runtime.Status`, enum `EDCTRackStatus`, as used by GlasfaserSchrank: 0 Off, 1 MissingParts, 2 PsuOverloaded, 3 NoPower, 4 Running, 5 Throttled, 6 NoNetwork, 7 NetworkOutage. **Confirmed**

The repair, from the game's own text: open the panel on the back, switch all four ports off, press reset while the running light is on the green LED. The rack then boots again (`RackBootSeconds` = 6). Bots can also fix it.

The game already has a similar event. When a player trips over messy cables, it shows "{player} tripped over the cable mess and kicked {rack}'s network cable loose" (`TripChance` and `bTripKicksNetwork` in the cable settings). So the game can start an outage on one chosen rack, but the function that does it was not found among the callable names.

### Settings that matter (`DCTBreakdownSettings`)

| Setting | Value | Meaning for the cat |
|---------|-------|---------------------|
| `bRackOutages` | true | Rack outages are on |
| `RackMeanMinutesBetweenOutages` | 36 | The game's own average pace |
| `MinSecondsBetweenRackOutages` | 120 | Shortest gap between the game's own outages |
| `RackGraceSeconds` | 240 | Grace period for racks |
| `MaxOpenIncidents` / `MaxOpenIncidentsCap` | 5 / 8 | The cat should stay under this too |

### Ways to start an outage

**A. Set the state directly.** On the host, set `rack.NetworkState` to Outage and call `OnRep_NetworkState` so the host's own visuals update.

* Good: simple, immediate, and we choose the rack.
* Risk: the game tracks incidents in `DCTInfrastructureComponent`. It may not notice a state set from outside. Then the alarm, the HUD entry, the repair panel or the bots could be missing.

**B. Let the game do it.** For a moment, make the chosen rack very likely to fail and all others impossible, with `OutageFactor` and the pace settings above. Put everything back afterwards.

* Good: the game starts a real outage with everything that belongs to it.
* Risk: not immediate, and it touches game settings. They must be restored even when something fails. GlasfaserSchrank tried high factors on storage arrays and got no outage in 60 seconds, because those have no network panel.

**Result:** tested, use B. See "Test results in the game".

### Not recommended for phase 1

Generators, cooling and other devices (`DCTUtilityActor`) have a `Condition` (Ok, Warning, Broken, Starting). Breaking one can take down many racks at once, needs spare parts, and the condition is stored in the save (`DeviceCondition`). That goes against "annoying only". Cable damage fits the later "chewed cables" idea.

## 2. Finding machines

```lua
for _, rack in ipairs(DCT.find_all("DCTServerRack")) do
  -- rack.bPoweredOn, rack.Runtime.Status, rack.NetworkState, rack.RackName
end
```

A rack is a valid target when:

* `DCT.valid(rack)` is true
* `bPoweredOn` is true and `Runtime.Status` is 4 (Running) or 5 (Throttled)
* `NetworkState` is 0 (Ok)
* it is not a storage array: those have `OutageFactor` 0 and no network panel (measured by the author of GlasfaserSchrank)

`DCTServerRack` also includes racks from other mods, such as the GlasfaserSchrank cabinet. The `OutageFactor` filter should skip those. `OutageFactor` is a property of the rack itself.

For the message, use the name the player sees: `RackName` / `GetRackName`, or a custom name if one is set (**open** which one wins).

## 3. Navmesh

* The level has a `NavMeshBoundsVolume` and a `NavigationSystemV1`. The ModKit's `DCT.staff_area` stretches that volume so staff can walk in new areas. **Confirmed** in code.
* Employees (`DCTEmployee`) walk on it. Placed objects can block it: splitters have a `NavModifierComponent`. **Confirmed**
* `FindPathToLocationSynchronously`, `K2_GetRandomReachablePointInRadius` and `K2_ProjectPointToNavigation` are in the executable. **Likely** callable from Lua.

**Recommendation:** the host asks for a path with `FindPathToLocationSynchronously` and moves the cat along its points. This needs no AI controller and no character class, so it works with the placeholder and later with the real model. If there is no path, use a straight line across the floor as a fallback.

## 4. Interact system

The game uses its own plugin, `/Script/InteractionSystem`:

* `InteractionComponent` on the player (`DCTCharacter`). It finds what the player looks at with a trace on channel 16, has `GetFocusedActor`, and sends `Server_Interact(TargetActor)` or `Server_BeginHold(TargetActor)` to the host. **Confirmed**
* `InteractableComponent` can be put on an actor. It has `InteractionOptions` (`ActionText`, `ObjectName`, instant or hold, `HoldDuration`, `Cooldown`, `MaxDistanceOverride`), `SetPromptTexts` and `SetInteractionEnabled`. **Confirmed** that it exists.

**Can we hook into it? Yes.** GlasfaserSchrank already hooks `/Script/InteractionSystem.InteractionComponent:Server_Interact` and reads the target.

**Recommendation:** put an `InteractableComponent` on the cat with the text "Pet the cat", and hook the interaction on the host. If the target is the cat, the cat is petted. The player then sees the game's normal prompt and outline. Tested, see "Test results in the game" for the function to hook.

Fallback: our own check with `DCT.aim` and a key, with `DCT.game_uses_e` to stay out of the way when E is in use. The game does not let players interact while holding something (`bNoInteractionWhileHolding` is true), so the cat should follow that.

## Co-op

* `DCT.shape` and `DCT.toast` only work on the PC that calls them. A cat made with `DCT.shape` on every PC would be a different object on each one. A guest could not send it to the host with `Server_Interact`.
* **Recommendation:** the host spawns one cat actor with replication and replicated movement switched on. Guests then see the same cat, and their interaction names the same actor. **Open**, needs a test with two players.
* Guests probably need the mod too, for the prompt, the messages and later the cat model.
* `DCT.has_authority()` also answers true when the world is not known yet, for example while a guest is joining. Check the game state as well before running cat logic.
* Messages to guests need a plan. Option: each guest's mod watches the replicated cat and rack state and shows its own toast.

## Other points

* The game can stop the company's time (Agent Ops, "Stop time"). The game's breakdowns then stand still, so the cat should too.
* Calling a method on an empty object reference can crash the game, and `pcall` does not catch it (ModKit source). Always check `DCT.valid` first.
* The mod requires ModKit 0.8.4, the newest version. `CLAUDE.md` and `README.md` are updated.

## Checks needed in the game

Use a copy of a save, because check 1 changes the game.

1. Set `NetworkState` to Outage on one rack. Does the alarm show, does the HUD list it, does the repair panel work, do bots fix it, and is it clean after saving and loading?
2. If not: does way B start an outage on the chosen rack, and are all settings restored?
3. Where is `OutageFactor`, and which value do storage arrays have?
4. Can the navmesh give a path to the front and back of every rack, also in a full hall?
5. Does an `InteractableComponent` added from Lua show the prompt and reach `Server_Interact`?
6. With two players: does a guest see the cat move, and does petting by a guest reach the host?

Checks 1 to 5 can be done through the ModKit's MCP bridge (`DCTMods/mcp.txt` with the word `on`, then restart the game). While it is on, programs on this PC can run code in the game, so switch it off afterwards.

## Test results in the game (17 December 2026, TestCompany, single player)

These replace the open points above where they differ.

### Network outage

* **Way A (set `NetworkState` directly): not usable.** Alarm, HUD entry and panel work, but the rack can't be repaired: "Port 1 is on - the network runs". The repair job was never started (`Repair.State.Job` stayed 0).
* **Way B (let the game do it): starts a real outage.** It came within 0.3 seconds, on the chosen rack only, with repair job 5 (`RackNetwork`). Steps: set `OutageFactor` to 1000 on the chosen rack and 0 on all others, set `RackMeanMinutesBetweenOutages` to 0.01, `MinSecondsBetweenRackOutages` and `RackGraceSeconds` to 0, wait for `NetworkState` 1, put everything back. All values were restored. Repairing it by hand at the panel works (tested by Geoffrey).
* `OutageFactor` is a property of the rack itself (0.8 on a tier 3 rack).

### Switching a rack off

* `rack:SetPoweredOn(false)` on the host switches a rack off. Status becomes 0 (Off) and the rack stops running. No settings are changed.
* The game gives no alert or warning for it (confirmed by Geoffrey), because it counts as a choice of the player. The cat's own message must name the rack.
* Players switch it on again in the rack's menu.

### Navmesh

* `FindPathToLocationSynchronously` works from Lua and returns `PathPoints`.
* From a normal place on the floor, the paths to the front and back of all 4 racks were complete. An earlier test gave only partial paths, because it started from a bad spot (the mesh was at height 50 there instead of 10).
* The mesh lies 10 cm above the floor. Random places can also be on top of racks (height 210), so those have to be skipped.

### Petting

* An `InteractableComponent` added from Lua (`AddComponentByClass`, then `SetPromptTexts` and `SetInteractionEnabled`) shows the game's own prompt "Pet the cat" and the yellow outline.
* The mesh must block the interaction trace: `SetCollisionResponseToChannel(InteractionComponent.TraceChannel, 2)`. The channel is 16. A basic shape ignores it by default, and then there is no prompt.
* When the host presses E, `/Script/AITycoon.DCTCharacter:HandleInteractionCompleted(Target)` fires. `Server_Interact` did **not** fire for the host's own player.
* For guests, `Server_Interact` probably does arrive at the host through the network. Hook both and count one petting per second at most, so nothing counts double.

### DataAI (the assistant's voice)

* Her lines are in the table `/Game/DCT/Data/DT_DCT_DataAILines` (160 rows): text, a recorded sound per line, priority and cooldown. There is no text-to-speech, so a new sentence has no sound.
* `DCTProjectManagerComponent:MulticastSayLine(LineId)` lets her say a row.
* UE4SS can't add a row (`AddRow` fails: `ICppStructOps::Copy is unavailable`), but changing a row works. The mod borrows `Demo_End`, which the table marks as "Demo only". In the demo, the mod would replace that line.
* A spoken cat line needs our own recording. The game can open a .wav from disk with a `MediaPlayer` and a `MediaSoundComponent` on the player controller (it ran without errors; nobody confirmed hearing it).
* Decided on 17 December 2026: subtitle only. Free text-to-speech voices (Kokoro, with and without a robot effect) did not sound enough like DataAI.

### Still open

* Everything in co-op: whether guests see the cat, and whether their petting reaches the host

## Decisions (Geoffrey, 17 December 2026)

1. Phase 1 targets racks only, not generators or cooling.
2. Every player in co-op needs the mod.
3. The checks above may be done in the game, on the test save (TestCompany).
4. The mod requires ModKit 0.8.4.
5. Phase 1 only switches racks off. The network outage (way B) works and can be added later.
