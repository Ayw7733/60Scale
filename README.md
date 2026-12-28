# 60 Scale

A WoW Forever add-on that puts [SixtySim](https://sixtysim.com) stat weights into [Pawn](https://www.curseforge.com/wow/addons/pawn), only when you choose to. It also has a stat visualizer and a character gearing analyzer.

> **Alpha.** It works, but expect rough edges. Please report problems on the [issues page](../../issues).

Not affiliated with SixtySim or Pawn. Stat weights: SixtySim (sixtysim.com), used with credit.

![Character Gearing Analyzer](screenshots/1-gearing-analyzer.png)

## What it does

- **Scale Updater:** adds SixtySim's Pawn scales for every class and spec (49 builds). It only adds and updates its own scales; your Pawn scales are never changed. One click shows only your class's new scales in tooltips, and one click restores everything.
- **Stat Visualizer:** shows each scale with one base stat = 1 and every other stat weighted against it.
- **Character Gearing Analyzer:** reads your talents (including feral bear vs cat), then lists your gear issues and enchant issues as numbered cards, with SixtySim's best-in-slot enchants and your hit against the boss cap (melee 8%, spell 16%).
- **Minimap button:** left-click opens the window, right-click opens Pawn, drag to move.

## Screenshots

**Character Gearing Analyzer:** gear and enchant issues for your build, with SixtySim's best enchants.
![Gearing analyzer](screenshots/1-gearing-analyzer.png)

**Show my stats:** your stats and your hit against the boss cap.
![Gearing analyzer with stats](screenshots/2-gearing-analyzer-stats.png)

**Pawn tooltips:** see how much each item upgrades every SixtySim build.
![Pawn upgrade tooltip with SixtySim scales](screenshots/7-pawn-upgrade-tooltip.png)

**Pawn:** every SixtySim scale, added to Pawn.
![SixtySim scales in Pawn](screenshots/6-pawn-scales.png)

**Stat Visualizer:** pick a base stat = 1 and see every other stat against it.
![Stat visualizer](screenshots/3-stat-visualizer.png)

**Scale Updater:** add, filter or restore Pawn scales in one click.
![Scale updater](screenshots/4-scale-updater.png)

**Minimap button**
![Minimap button](screenshots/5-minimap-button.png)

## Install

1. Install [Pawn](https://www.curseforge.com/wow/addons/pawn).
2. Put the `60Scale` folder in `World of Warcraft\_forever_\Interface\AddOns\`.
3. Restart the game, then type `/ssscale`.

## Getting new numbers from SixtySim

New numbers, including Blizzard's class changes once SixtySim has simmed them, are published here and on CurseForge every Tuesday and Friday, so the CurseForge app keeps you current. To download them yourself instead, double-click `Updater\Install-AutoUpdate.cmd` once (Windows) and it runs on the same days. Or by hand:

1. Double-click `Updater\Update.cmd` (Windows).
2. In game: `/reload`, then `/ssscale` > Scale Updater > **Add New Pawn Scales**.

## Slash commands

| Command | What it does |
|---|---|
| `/ssscale` or `/60scale` | open or close the window |
| `/ssscale update` / `scales` / `char` | open on that tab |
| `/ssscale add` | Add New Pawn Scales |
| `/ssscale only` | Use only New Scales in Tooltip |
| `/ssscale restore` | Restore Original |
| `/ssscale show` / `hide` | show or hide your class's new scales in tooltips |
| `/ssscale status` | what is downloaded and what is in Pawn |
| `/ssscale minimap` | hide or show the minimap button |

## License

MIT, see [LICENSE](LICENSE). The stat weights and enchant lists in `Data.lua` come from SixtySim.