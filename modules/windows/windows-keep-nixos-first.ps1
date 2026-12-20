# Run once in Windows, in PowerShell as Administrator.
#
# Creates a scheduled task that runs at every Windows start (as SYSTEM) and puts the
# "CachyOS EAC" firmware entry (NixOS) back first in the boot order, in case Windows moved
# "Windows Boot Manager" to the front. Changes nothing else.
#
# Undo:  Unregister-ScheduledTask -TaskName 'Keep NixOS first in boot order' -Confirm:$false

$fix = @'
$blocks = (bcdedit /enum firmware | Out-String) -split '\r?\n\s*\r?\n'
$entry  = $blocks | Where-Object { $_ -match 'CachyOS EAC' } | Select-Object -First 1
if ($entry -match '\{[0-9a-fA-F-]{36}\}') {
    bcdedit /set '{fwbootmgr}' displayorder $Matches[0] /addfirst | Out-Null
}
'@
$encoded   = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($fix))
$action    = New-ScheduledTaskAction -Execute 'powershell.exe' `
               -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -EncodedCommand $encoded"
$trigger   = New-ScheduledTaskTrigger -AtStartup
$principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
Register-ScheduledTask -TaskName 'Keep NixOS first in boot order' -Action $action `
    -Trigger $trigger -Principal $principal -Force | Out-Null

# Run it once now and show the result: "CachyOS EAC" should be listed first.
Start-ScheduledTask -TaskName 'Keep NixOS first in boot order'
Start-Sleep -Seconds 3
bcdedit /enum firmware
