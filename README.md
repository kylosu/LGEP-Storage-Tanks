# LG Extended Plumbing - Storage Tanks

Open rain collectors top up the closed collectors and unscrewed drums on the same house supply, and those keep feeding your taps. This is an add-on for [LG Extended Plumbing](https://steamcommunity.com/sharedfiles/filedetails/?id=3779561845) on Project Zomboid Build 42.

## Local installation

1. Use Project Zomboid Build 42.20.0 or later in the Build 42 series.
2. Install [LG Extended Plumbing](https://steamcommunity.com/sharedfiles/filedetails/?id=3779561845).
3. Copy the [LGEPStorageTanks](Contents/mods/LGEPStorageTanks) folder into `%USERPROFILE%\Zomboid\mods\`. Keep the `42` folder inside it.
4. Enable **LG Extended Plumbing** and **LG Extended Plumbing - Storage Tanks** for your save.

## Setting up a tank

1. In the Extended Plumbing sandbox settings, check that **Containers the supply fills** doesn't list your closed collectors or drums. The default is `WaterDispenser`. LG Extended Plumbing doesn't count listed containers as part of the supply, so this add-on skips them.
2. If you plumbed a container in while it was on that list, disconnect it before you change the setting.
3. With a pipe wrench, right-click each open collector and each tank and choose **Plumb into house supply**.

A tank is any plumbed water container that catches no rain and accepts water. Closed round rain collectors count. So do unscrewed drums from [Useful Barrels](https://steamcommunity.com/sharedfiles/filedetails/?id=3436537035), but sealed ones don't.

## How water moves

Every ten in-game minutes, open collectors pour into the tanks that share their supply. Collectors marked as reserve keep their water, and other liquids stay where they are.

| Tank position | What the open collector gives |
| --- | --- |
| Same floor | All of its water |
| Lower floor, with power at the tank | All of its water |
| Lower floor, without power | Only what it holds above half its capacity |
| Higher floor | All of its water, if the collector has power |

A tank without power feeds only the taps on floors below it. Rain can taint a clean tank. Plumbed taps clean the water, but drinking straight from the tank doesn't.

## Log messages

The mod writes to `%USERPROFILE%\Zomboid\console.txt` with the tag `[LGEPStorageTanks]`. It logs how many tanks it can use, and again whenever that number changes. The first line after loading often says 0, because the containers around you haven't loaded yet. If the mod stops because of an error, the log says why.

## Credits

LittleGroove created LG Extended Plumbing.

## License

Released under the **GNU General Public License v3.0**. See [`LICENSE`](LICENSE) for the complete terms.

Commercial use is allowed. Distributed modified versions must remain under GPLv3 and make corresponding source available as required by the license.

## Links

Support me on Ko-fi.

[![Support me on Ko-fi](https://img.shields.io/badge/Support_me_on_Ko--fi-72a4f2?style=for-the-badge&logo=kofi&logoColor=white)](https://ko-fi.com/I7L525WMJ6)
[![GitHub Repository](https://img.shields.io/badge/GitHub-Repository-181717?style=for-the-badge&logo=github&logoColor=white)](https://github.com/kylosu/LGEP-Storage-Tanks)
