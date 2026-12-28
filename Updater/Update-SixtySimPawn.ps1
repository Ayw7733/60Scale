<#
.SYNOPSIS
  Downloads SixtySim's stat weights (every build, fight and faction) into ..\Data.lua.

.DESCRIPTION
  Source: https://sixtysim.com/data/sims/stat-weights.json (SixtySim's public data file,
  "free to use with credit").

  This only downloads. Nothing changes in Pawn until you press "Add New Pawn Scales" in the
  add-on's window (/ssscale) after a /reload. WoW reads add-on files only at login or /reload.

  Easiest way to run it: double-click Update.cmd next to this script.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$inv = [Globalization.CultureInfo]::InvariantCulture

$addonDir = Split-Path -Parent $PSScriptRoot
$dataFile = Join-Path $addonDir 'Data.lua'
$logFile  = Join-Path $PSScriptRoot 'update.log'
$url      = 'https://sixtysim.com/data/sims/stat-weights.json'

function Write-Log([string]$msg) {
	$line = '{0}  {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg
	Write-Host $line
	Add-Content -Path $logFile -Value $line -Encoding UTF8
	$all = @(Get-Content $logFile)
	if ($all.Count -gt 500) { $all | Select-Object -Last 300 | Set-Content $logFile -Encoding UTF8 }
}

function LuaStr($s) {
	if ($null -eq $s) { return 'nil' }
	'"' + ([string]$s -replace '\\', '\\' -replace '"', '\"' -replace "`r", '' -replace "`n", '\n') + '"'
}
# PowerShell 7 writes tiny negatives as -0 and Windows PowerShell as 0; use 0 so a rerun shows no false change.
function Num($d) { ([double]$d).ToString('0.####', $inv) -replace '^-0$', '0' }

# SixtySim's gear page for a build lists, per slot, the enchant its sims use. A page holds a few
# gear sets (fights and weapon choices): keep every different enchant per slot, in page order.
$gearCache = @{}
function Get-Enchants([string]$statsUrl) {
	if (-not $statsUrl -or $statsUrl -notmatch '/stats/') { return $null }
	$gearUrl = $statsUrl -replace '/stats/', '/gear/'
	if ($gearCache.ContainsKey($gearUrl)) { return $gearCache[$gearUrl] }
	$slots = [ordered]@{}
	try {
		$resp = Invoke-WebRequest -Uri $gearUrl -UseBasicParsing -TimeoutSec 60 -Headers @{ 'User-Agent' = 'SixtySimPawn-updater/2.1' }
		$html = [Text.Encoding]::UTF8.GetString($resp.RawContentStream.ToArray())
		foreach ($blk in ($html -split '<div class="gd-gear-main">' | Select-Object -Skip 1)) {
			$main = ($blk -split '<div class="gd-gear-logs">')[0]
			$slot = [Net.WebUtility]::HtmlDecode([regex]::Match($main, '<span class="ds-item-slot">([^<]+)</span>').Groups[1].Value).Trim()
			$ench = [Net.WebUtility]::HtmlDecode([regex]::Match($main, '<span class="ds-item-enchant">([^<]+)</span>').Groups[1].Value).Trim()
			if (-not $slot) { continue }
			if (-not $slots.Contains($slot)) { $slots[$slot] = New-Object System.Collections.Generic.List[string] }
			if ($ench -and -not $slots[$slot].Contains($ench)) { $slots[$slot].Add($ench) }
		}
	} catch {
		Write-Log "  no enchants for $gearUrl ($($_.Exception.Message))"
		$slots = $null
	}
	$gearCache[$gearUrl] = $slots
	Start-Sleep -Milliseconds 300
	return $slots
}

try {
	Write-Log "Downloading $url"
	$resp = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 60 -Headers @{ 'User-Agent' = 'SixtySimPawn-updater/2.1' }
	$json = [Text.Encoding]::UTF8.GetString($resp.RawContentStream.ToArray()) | ConvertFrom-Json
	$meta = $json.meta
	$rows = @($json.rows)
	if (-not $rows.Count) { throw 'The file has no rows; SixtySim may have changed its format.' }
	foreach ($col in 'build', 'build_name', 'class', 'fight', 'faction', 'stat', 'weight') {
		if (-not ($rows[0].PSObject.Properties.Name -contains $col)) { throw "Column '$col' is missing; SixtySim may have changed its format." }
	}

	# Builds in the file's order, each with its weights per fight and faction.
	$builds = [ordered]@{}
	$stats = [ordered]@{}
	$fights = [ordered]@{}
	foreach ($r in $rows) {
		if (-not $fights.Contains($r.fight)) { $fights[$r.fight] = $r.fight_label }
		if (-not $stats.Contains($r.stat)) { $stats[$r.stat] = @($r.stat_name, $r.per) }
		if (-not $builds.Contains($r.build)) {
			$builds[$r.build] = [pscustomobject]@{ r = $r; first = [ordered]@{}; w = [ordered]@{} }
		}
		$b = $builds[$r.build]
		if (-not $b.w.Contains($r.fight)) { $b.w[$r.fight] = [ordered]@{} }
		if (-not $b.w[$r.fight].Contains($r.faction)) { $b.w[$r.fight][$r.faction] = [pscustomobject]@{ race = $r.race; s = [ordered]@{} } }
		if ($null -ne $r.weight) { $b.w[$r.fight][$r.faction].s[$r.stat] = [double]$r.weight }
		if ($r.shown_first -and -not $b.first.Contains($r.fight)) { $b.first[$r.fight] = $r.faction }
	}

	$enchCount = 0
	Write-Log 'Reading the enchants of each build from its SixtySim gear page...'
	$sb = New-Object Text.StringBuilder
	function L([string]$s) { [void]$sb.AppendLine($s) }
	L '-- Written by Updater\Update-SixtySimPawn.ps1. Do not edit: the next download replaces it.'
	L "-- Stat weights: SixtySim (sixtysim.com), free to use with credit. Source: $url"
	L 'SixtySimPawn_Data = {'
	L "`tgenerated = $(LuaStr $meta.generated),"
	L "`tdownloaded_at = $(LuaStr (Get-Date -Format 'yyyy-MM-dd HH:mm')),"
	L "`tgame_build = $(LuaStr $meta.game_build),"
	L "`tengine_commit = $(LuaStr $meta.engine_commit),"
	L "`tgear_set = $(LuaStr $meta.gear_set),"
	L "`ttuning = $(LuaStr $meta.tuning),"
	L "`tfights = {"
	foreach ($f in $fights.GetEnumerator()) { L "`t`t{ id = $(LuaStr $f.Key), label = $(LuaStr $f.Value) }," }
	L "`t},"
	L "`tstats = {"
	foreach ($s in $stats.GetEnumerator()) { L "`t`t$($s.Key) = { $(LuaStr $s.Value[0]), $(LuaStr $s.Value[1]) }," }
	L "`t},"
	L "`tbuilds = {"
	foreach ($b in $builds.Values) {
		$r = $b.r
		L "`t`t{ key = $(LuaStr $r.build), name = $(LuaStr $r.build_name), class = $(LuaStr $r.class), ref = $(LuaStr $r.reference_stat), url = $(LuaStr $r.url),"
		$first = ($b.first.GetEnumerator() | ForEach-Object { "$($_.Key) = $(LuaStr $_.Value)" }) -join ', '
		L "`t`t`tfirst = { $first },"
		$ench = Get-Enchants $r.url
		if ($ench) {
			$parts = foreach ($e in $ench.GetEnumerator()) {
				if ($e.Value.Count) { "[$(LuaStr $e.Key)] = { " + (($e.Value | ForEach-Object { LuaStr $_ }) -join ', ') + ' }' }
			}
			if ($parts) { $enchCount++ }
			L "`t`t`tenchants = { $(@($parts) -join ', ') },"
		}
		L "`t`t`tw = {"
		foreach ($f in $b.w.GetEnumerator()) {
			$facs = foreach ($fa in $f.Value.GetEnumerator()) {
				$vals = ($fa.Value.s.GetEnumerator() | ForEach-Object { "$($_.Key) = $(Num $_.Value)" }) -join ', '
				"$($fa.Key) = { race = $(LuaStr $fa.Value.race), s = { $vals } }"
			}
			L "`t`t`t`t$($f.Key) = { $($facs -join ', ') },"
		}
		L "`t`t`t},"
		L "`t`t},"
	}
	L "`t},"
	L '}'

	$tmp = "$dataFile.tmp"
	[IO.File]::WriteAllText($tmp, $sb.ToString(), (New-Object Text.UTF8Encoding($false)))
	Move-Item -Path $tmp -Destination $dataFile -Force
	Write-Log "Enchants found for $enchCount of $($builds.Count) builds."
	Write-Log "Downloaded $($builds.Count) builds on $($fights.Count) fights (SixtySim data of $($meta.generated), game build $($meta.game_build))."
	Write-Log 'In game: /reload, then /ssscale > Add New Pawn Scales.'
	exit 0
}
catch {
	Write-Log "FAILED: $($_.Exception.Message). Data.lua was left as it was."
	exit 1
}
