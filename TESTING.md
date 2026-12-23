# LG Extended Plumbing - Storage Tanks Testing

Updated through: 0.1.0 on 2026-12-23

## Agent read route

List scenarios with `rg "^## " TESTING.md`. Pick them from [Test tiers](#test-tiers), then read only those and the prerequisites.

## Test prerequisites

- Project Zomboid Build 42 with LG Extended Plumbing (LGEP) and this mod enabled. 0.1.0 was written against game 42.23.0 and LGEP 3.3.1.
- A copy of a save in `%USERPROFILE%\Zomboid\Saves`. Never test on the original.
- LGEP's **Containers the supply fills** set to `WaterDispenser`.
- The copy in `%USERPROFILE%\Zomboid\mods\LGEPStorageTanks` matches `Contents\mods\LGEPStorageTanks`. Restart the game after copying.
- Results are in `%USERPROFILE%\Zomboid\console.txt`. Search for `[LGEPStorageTanks]`.

There are no automated tests. Every scenario is a manual check in game.

## Test tiers

| Tier | When | Runs |
| --- | --- | --- |
| Quick | Every code change | Same-floor transfer, plus the scenarios for the changed area |
| Full | A game or LGEP update, a release | Every scenario |

| Area in `StorageTanks.lua` | Covering scenarios |
| --- | --- |
| `isTank` | Same-floor transfer, Skipped containers |
| `supplyFor`, `belongsElsewhere` | Same-floor transfer, Separate supplies |
| `fillTank` | Same-floor transfer, Height and power |
| `fillTanks`, `EveryTenMinutes` handler | Same-floor transfer, Lifecycle |

## Same-floor transfer test

- Preconditions: one open collector holding water and one closed collector with room, both on the same roof and plumbed into the same house, with a plumbed sink on the floor below. No rain.
- Actions: note both amounts and what the sink reads. Wait ten in-game minutes, then check again. Drain the open collector and use the sink.
- Expected: the log reports `running:` with one tank, then `moved`. The tank gains what the collector lost. The sink's total doesn't change, and it still works once the open collector is empty.
- Status: Pending

## Height and power test

- Preconditions: a full open collector and a tank with room for all of its water, on different floors of one house.
- Actions: run each row below for at least two passes.
- Status: Pending

| Tank | Power | Expected |
| --- | --- | --- |
| Lower floor | None | The collector stops at half its capacity |
| Lower floor | At the tank | The collector empties |
| Higher floor | None | Nothing moves |
| Higher floor | At the collector | The collector empties |

## Skipped containers test

- Preconditions: a working same-floor setup.
- Actions: add each of these in turn: a sealed drum, an unplumbed closed collector, a closed collector holding another liquid, an open collector marked as reserve.
- Expected: none of the first three gains water, and the reserve collector loses none.
- Status: Pending

## Separate supplies test

- Preconditions: a house with a plumbed open collector, and a plumbed tank that isn't part of that house or its pipes.
- Actions: wait at least two passes.
- Expected: the house collector loses nothing to that tank.
- Status: Pending

## Lifecycle test

- Actions: save and reload after a transfer. Then disable the mod on the copy and load it again.
- Expected: water levels match after each load, and the log has no errors from this mod. With the mod off, the tanks keep their water and stay plumbed in.
- Status: Pending

## Not covered

- Multiplayer.
- A base with hundreds of plumbed collectors. Each tank checks every known collector on each pass, and nobody has measured the cost.

## Result recording

Add new results here, newest first, with this format:

~~~md
### YYYY-MM-DD - [Test name]

- Version/environment:
- Configuration differences:
- Actions:
- Expected:
- Observed:
- Evidence:
- Status: Passed | Failed | Blocked | Pending | Partially passed
- Follow-up:
~~~

No in-game results yet. `StorageTanks.lua` compiled with the game's own Lua compiler on 2026-12-23, which shows only that the syntax is valid.
