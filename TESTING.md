# LG Extended Plumbing - Storage Tanks Testing

Updated through: 0.1.0 on 2026-12-27

## Agent read route

List scenarios with `rg "^## " TESTING.md`. Pick them from [Test tiers](#test-tiers), then read only those and the prerequisites.

## Test prerequisites

- Project Zomboid Build 42 with LG Extended Plumbing (LGEP) and this mod enabled. 0.1.0 was written against game 42.23.0 and LGEP 3.3.1.
- A copy of a save in `%USERPROFILE%\Zomboid\Saves`. Never test on the original.
- LGEP's **Containers the supply fills** set to `WaterDispenser`.
- The copy in `%USERPROFILE%\Zomboid\mods\LGEPStorageTanks` matches `Contents\mods\LGEPStorageTanks`. Restart the game after copying.
- Results are in `%USERPROFILE%\Zomboid\console.txt`. Search for `[LGEPStorageTanks]`.

`DevTests/` runs most scenarios with Zomboid Dev Tests, in a throwaway world that leaves saves alone. Close the game first.

```powershell
python E:/Coding/Templates/tools/zomboid-dev-tests/pztest.py --config DevTests/devtests.json run tanks
```

```powershell
python E:/Coding/Templates/tools/zomboid-dev-tests/pztest.py --config DevTests/devtests.json run drums --set drums
```

`drums` needs Useful Barrels. `page-shots` captures the Workshop picture. The lifecycle scenario is a manual check in game.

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
- Automated: `tanks.same-floor-and-sink`, `tanks.full-and-several`
- Status: Passed on 2026-12-27

## Height and power test

- Preconditions: a full open collector and a tank with room for all of its water, on different floors of one house.
- Actions: run each row below for at least two passes.
- Automated: `tanks.lower-floor-no-power`, `tanks.lower-floor-power`, `tanks.higher-floor-no-power`, `tanks.higher-floor-power`
- Status: Passed on 2026-12-27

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
- Automated: `tanks.skipped-containers`, `tanks.listed-as-filled`, `drums.sealed-and-unscrewed`
- Status: Passed on 2026-12-27

## Separate supplies test

- Preconditions: a house with a plumbed open collector, and a plumbed tank that isn't part of that house or its pipes.
- Actions: wait at least two passes.
- Expected: the house collector loses nothing to that tank.
- Automated: `tanks.separate-supplies`, with a tank in the next house and one in the yard
- Status: Passed on 2026-12-27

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

### 2026-12-27 - Release scenarios

- Version/environment: 0.1.0 before the poster and the `running:` log fix below, game 42.23.0, LGEP 3.3.1, Zomboid Dev Tests with only the required mods. Useful Barrels 5.0.3 for `drums`.
- Actions: ran `tanks` and `drums`.
- Expected: every case passes, with no errors naming the mod.
- Observed: all nine `tanks` cases and the `drums` case passed. Water lost and gained matched in every transfer. The sink read 250 L before and after the move, and using 5 L took it from the closed tank.
- Evidence: runs `20261227-113456-tanks-s1` and `20261227-113633-drums-s1`.
- Status: Passed
- Follow-up: the lifecycle scenario is still pending. The first pass runs before nearby containers load, so the first `running:` line can say 0 tanks. The mod now logs again when the count changes, and the final build still needs a rerun.

### 2026-12-23 - Same-floor transfer

- Version/environment: 0.1.0, single-player, about 236 other mods, in the player's own save rather than a copy.
- Configuration differences: the saved sandbox file still listed closed collectors and unscrewed drums under **Containers the supply fills**. The file dates from before this session loaded, so the setting in use wasn't confirmed.
- Actions: normal play with open collectors and at least one tank plumbed in.
- Expected: `running:`, then `moved` lines, with no `stopped` line.
- Observed: 13 collectors known and 0 tanks on the first pass. After that, 35 passes moved 571.4 L in total, 10.9 to 21.7 L each. 33 passes counted one tank and 2 counted two. The player reported that it works.
- Evidence: `console.txt`. There was no `stopped` line, so the water lost and gained matched within 0.05 L on every transfer, and the log has no errors from this mod or LGEP.
- Status: Partially passed
- Follow-up: confirm which floors the containers are on, what the sink reads before and after, and that the sink works once the open collector is empty. Find out why the second tank was counted in only 2 passes.

`StorageTanks.lua` compiled with the game's own Lua compiler on 2026-12-23, which shows only that the syntax is valid.
