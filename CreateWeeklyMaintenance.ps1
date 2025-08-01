<#
.SYNOPSIS
    Bootstrap weekly maintenance: disk cleanup, SFC, DISM, reboot.
.DESCRIPTION
    - Creates C:\Scripts\WeeklyMaintenance.ps1 with toggles.
    - Registers a Scheduled Task to run it every Sunday at 23:00 as SYSTEM.
    - Ensures each step completes before the next begins.
#>

#region === Configuration ===
$ScriptFolder      = 'C:\Scripts'
$MaintenanceScript = Join-Path $ScriptFolder 'WeeklyMaintenance.ps1'
$TaskName          = 'WeeklySystemMaintenance'
#endregion

# 1) Ensure folder
If (!(Test-Path $ScriptFolder)) {
    New-Item -Path $ScriptFolder -ItemType Directory -Force | Out-Null
}

# 2) Write the maintenance script
$MaintenanceContent = @'
<#
    Weekly Maintenance Script
    -- Set to $true / $false to enable / skip each step --
#>
$EnableDiskCleanup = $true
$EnableSFC         = $true
$EnableDISM        = $true
$EnableRestart     = $true
$RestartSec = "1800"

Write-Output "===== Weekly Maintenance Starting: $(Get-Date) ====="

if ($EnableDiskCleanup) {
    Write-Output "-> Disk Cleanup (sagerun:1)..."
    Start-Process -FilePath cleanmgr.exe -ArgumentList '/sagerun:1' -Wait
}

if ($EnableSFC) {
    Write-Output "-> System File Checker (sfc /scannow)..."
    Start-Process -FilePath sfc.exe -ArgumentList '/scannow' -Wait
}

if ($EnableDISM) {
    Write-Output "-> DISM RestoreHealth..."
    Start-Process -FilePath DISM.exe -ArgumentList '/Online','/Cleanup-Image','/RestoreHealth' -Wait
}

if ($EnableRestart) {
    Write-Output "-> Scheduling reboot in $RestartSec secs...
    Start-Process -FilePath shutdown.exe -ArgumentList '/r','/t','$RestartSec','/c',"Weekly maintenance
}

Write-Output "===== Maintenance Finished: $(Get-Date) ====="
'@

Set-Content -Path $MaintenanceScript -Value $MaintenanceContent -Force

# 3) Register / overwrite the Scheduled Task
$action    = New-ScheduledTaskAction   -Execute 'powershell.exe' `
                                      -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$MaintenanceScript`""
$trigger   = New-ScheduledTaskTrigger  -Weekly -DaysOfWeek Sunday -At 23:00
$principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -RunLevel Highest

If (Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue) {
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
}

Register-ScheduledTask -TaskName    $TaskName `
                      -Action      $action `
                      -Trigger     $trigger `
                      -Principal   $principal `
                      -Description 'Weekly disk cleanup, SFC, DISM then reboot' `
                      -Force

Write-Output "Scheduled Task '$TaskName' created: every Sunday at 11 PM as SYSTEM."
