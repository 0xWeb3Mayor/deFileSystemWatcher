# Setup-Watcher.ps1
# Run ONCE to register Watch-Downloads.ps1 as a Task Scheduler logon task.
# After running, the watcher starts automatically at every Windows logon.

$ScriptPath = "C:\Users\hp\Downloads\Watch-Downloads.ps1"
$TaskName   = "WatchDownloads-VideoOrganiser"
$UserName   = $env:USERNAME

if (-not (Test-Path $ScriptPath)) {
    Write-Error "Watch-Downloads.ps1 not found at: $ScriptPath"
    exit 1
}

$existingTask = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
if ($existingTask) {
    Write-Host "Removing existing task: $TaskName"
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
}

$psArgs  = "-NonInteractive -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$ScriptPath`""
$action  = New-ScheduledTaskAction -Execute "powershell.exe" -Argument $psArgs
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $UserName

$settings = New-ScheduledTaskSettingsSet `
    -ExecutionTimeLimit (New-TimeSpan -Hours 0) `
    -RestartCount 3 `
    -RestartInterval (New-TimeSpan -Minutes 1) `
    -MultipleInstances IgnoreNew `
    -StartWhenAvailable

$principal = New-ScheduledTaskPrincipal `
    -UserId $UserName `
    -LogonType Interactive `
    -RunLevel Limited

Register-ScheduledTask `
    -TaskName   $TaskName `
    -Action     $action `
    -Trigger    $trigger `
    -Settings   $settings `
    -Principal  $principal `
    -Description "Auto-organises .mkv/.mp4 files in Downloads into Anime/TV Series/Movies/Other folders." `
    -Force | Out-Null

Write-Host ""
Write-Host "Task registered: $TaskName"
Write-Host "It starts automatically at every logon."
Write-Host ""
Write-Host "Starting it now (no reboot needed)..."
Start-ScheduledTask -TaskName $TaskName
Start-Sleep -Seconds 2
$state = (Get-ScheduledTask -TaskName $TaskName).State
Write-Host "Task state: $state"
Write-Host ""
Write-Host "View live log:"
Write-Host "  Get-Content 'C:\Users\hp\Downloads\Logs\watcher.log' -Wait -Tail 20"
