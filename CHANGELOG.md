# Changelog

<!-- Agent read route: read only the newest relevant release; locate older versions by searching `^## ` headings. -->

## 0.1.0 - 2026-12-23

### Added

- Added water transfer from open rain collectors to closed collectors and unscrewed drums on the same LG Extended Plumbing supply, every ten in-game minutes.
- Added a limit for tanks on a lower floor without power. Open collectors keep half their capacity so upstairs taps still have water.
- Added `[LGEPStorageTanks]` lines in `console.txt` that show how many tanks the mod found and how much water it moved.

### Internal

- Added a Build 42 mod manifest that requires LG Extended Plumbing.
- Licensed the mod under GPLv3.
- Added a check that stops the mod if an LG Extended Plumbing update removes a function it needs.
