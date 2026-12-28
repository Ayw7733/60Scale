<#
.SYNOPSIS
  Runs Update-SixtySimPawn.ps1 twice a week, Tuesday and Friday (Windows Task Scheduler), so new SixtySim numbers,
  including Blizzard's class tuning that SixtySim has simmed, are always downloaded.

  Run it once: right-click > Run with PowerShell, or double-click Install-AutoUpdate.cmd.
  To stop: Install-AutoUpdate.ps1 -Remove
  The task runs as you, without admin rights, and only downloads. Nothing changes in Pawn until
  you press "Add New Pawn Scales" in game; the add-on tells you at login when new data is waiting.
#>
param([switch]$Remove, [string]$At = '09:00')

$old = '60 Scale daily SixtySim update'
Unregister-ScheduledTask -TaskName $old -Confirm:$false -ErrorAction SilentlyContinue
$name = '60 Scale SixtySim update (Tue, Fri)'
if ($Remove) {
	Unregister-ScheduledTask -TaskName $name -Confirm:$false -ErrorAction SilentlyContinue
	Write-Host "Removed the task '$name'."
	exit 0
}

$script = Join-Path $PSScriptRoot 'Update-SixtySimPawn.ps1'
$action = New-ScheduledTaskAction -Execute 'powershell.exe' `
	-Argument "-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$script`""
$trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Tuesday, Friday -At $At
# StartWhenAvailable: if the PC was off at that time, run as soon as it is on.
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
	-RunOnlyIfNetworkAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 15)
Register-ScheduledTask -TaskName $name -Action $action -Trigger $trigger -Settings $settings `
	-Description 'Downloads the newest SixtySim stat weights for the 60 Scale WoW add-on.' -Force | Out-Null
Write-Host "Done. '$name' will run every Tuesday and Friday at $At (or at the next start-up if the PC was off)."
