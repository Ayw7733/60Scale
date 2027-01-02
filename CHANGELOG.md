# Changelog

## 1.0.3.1-alpha (2027-01-01)

- Hit and crit gear now scores correctly as soon as you press Add New Pawn Scales. Until the next /reload or login, casters and healers got 0 for it, and paladins and Enhancement shamans could get it counted twice.
- Every damage and threat scale now has a real hit weight: what 1% hit is worth while you are below the cap, measured with SixtySim's simulator. Fire, Frost and Beast Mastery had none, and many others were close to 0 because SixtySim's gear is already capped. Once the Gearing Analyzer says your hit is capped, ignore extra hit on items.

## 1.0.3-alpha (2027-01-01)

- Gearing Analyzer: two-handed weapons with no enchant are now flagged for builds where SixtySim lists only plain weapon enchants.
- Gearing Analyzer: a one-handed weapon with no enchant is now flagged even when SixtySim lists only two-hander enchants.
- Gearing Analyzer: no more false "0% hit" card when the game hides your hit number.
- Update job: if an upload to CurseForge fails, the next run tries again.

## 1.0.2-alpha (2026-12-28)

- Gearing Analyzer: hovering your own gear shows one tooltip, without the "Equipped" copy of the same item next to it.
- New SixtySim numbers now ship to CurseForge automatically, checked every Tuesday and Friday.

## 1.0.1-alpha (2026-12-28)

- Gearing Analyzer: "Replace these first" now lists only pieces much weaker than the rest of your gear (below 60% of your median Pawn score), so it no longer tells you to swap gear that is fine.
- Gearing Analyzer: "On new gear, look for" ranks stats by value per point of item budget. Healers now see Healing power first instead of Mana per 5.
- New Updater\Install-AutoUpdate.cmd: downloads new SixtySim numbers every Tuesday and Friday.
## 1.0.0-alpha (2026-12-27)

First public alpha.

- SixtySim stat weights for every class and spec, added to Pawn only when you choose.
- Scale Updater: Add New Pawn Scales, Use only New Scales in Tooltip, Restore Original, Open Pawn.
- Stat Visualizer with a base stat = 1.
- Character Gearing Analyzer: talent detection (bear vs cat), gear and enchant issue cards, SixtySim best-in-slot enchants, hit caps (melee 8%, spell 16%).
- Classic and Modern styles.
- Minimap button.
- Windows updater that downloads new numbers from SixtySim.