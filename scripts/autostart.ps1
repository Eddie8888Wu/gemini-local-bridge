# Gemini LocalBridge - start on login (Windows Task Scheduler).
# Usage:
#   powershell -ExecutionPolicy Bypass -File scripts\autostart.ps1 install [-Quick|-Tailscale|-Named|-Ngrok|-Local]
#   powershell -ExecutionPolicy Bypass -File scripts\autostart.ps1 uninstall
#   powershell -ExecutionPolicy Bypass -File scripts\autostart.ps1 status
# Default tunnel: zero-config Cloudflare quick tunnel (--quick).
# Fixed address is an explicit opt-in: install -Tailscale.
param(
  [ValidateSet("install", "uninstall", "status")]
  [string]$Action = "status",
  [switch]$Quick,
  [switch]$Tailscale,
  [switch]$Named,
  [switch]$Ngrok,
  [switch]$Local
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$HubDir = Join-Path $RepoRoot "hub"
$LogDir = Join-Path $HubDir "logs"
$TaskName = "GeminiLocalBridge"

$Mode = "--quick"
if ($Tailscale) { $Mode = "--tailscale" }
elseif ($Named) { $Mode = "--named" }
elseif ($Ngrok) { $Mode = "--ngrok" }
elseif ($Local) { $Mode = "--local" }
elseif ($Quick) { $Mode = "--quick" }

function Get-NodePath {
  $cmd = Get-Command node -ErrorAction SilentlyContinue | Select-Object -First 1
  if (-not $cmd) { return $null }
  return $cmd.Source
}

function Test-ServiceRunning {
  try {
    $conn = Get-NetTCPConnection -LocalPort 28790 -State Listen -ErrorAction Stop |
      Select-Object -First 1
    return [bool]$conn
  } catch {
    return $false
  }
}

function Install-Autostart {
  $nodePath = Get-NodePath
  if (-not $nodePath) {
    Write-Host "[ERROR] Node.js not found. Install Node.js 20+ from https://nodejs.org first."
    exit 1
  }
  New-Item -ItemType Directory -Force -Path $LogDir | Out-Null

  # Hidden launcher: cmd wrapper (logs) + vbs (no console window flash).
  $cmdFile = Join-Path $HubDir "start-localbridge.cmd"
  $vbsFile = Join-Path $HubDir "start-localbridge.vbs"
  $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
  $cmdLines = @(
    "@echo off",
    "chcp 65001 >nul",
    "set `"PATH=$RepoRoot\bin;%PATH%`"",
    "cd /d `"$RepoRoot`"",
    "`"$nodePath`" `"$HubDir\run-all.mjs`" $Mode >> `"$LogDir\autostart.out.log`" 2>> `"$LogDir\autostart.err.log`""
  )
  [System.IO.File]::WriteAllText($cmdFile, (($cmdLines -join "`r`n") + "`r`n"), $utf8NoBom)
  $vbsLines = @(
    "Set sh = CreateObject(`"WScript.Shell`")",
    "sh.CurrentDirectory = `"$RepoRoot`"",
    "sh.Run `"`"`"$cmdFile`"`"`", 0, False"
  )
  [System.IO.File]::WriteAllText($vbsFile, (($vbsLines -join "`r`n") + "`r`n"), [System.Text.Encoding]::Unicode)

  $taskUser = if ($env:USERDOMAIN) { "$env:USERDOMAIN\$env:USERNAME" } else { $env:USERNAME }
  $action = New-ScheduledTaskAction -Execute "wscript.exe" -Argument "`"$vbsFile`"" -WorkingDirectory $RepoRoot
  $trigger = New-ScheduledTaskTrigger -AtLogOn -User $taskUser
  $principal = New-ScheduledTaskPrincipal -UserId $taskUser -LogonType Interactive -RunLevel Limited
  $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
    -ExecutionTimeLimit (New-TimeSpan -Days 0) -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)
  Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger `
    -Principal $principal -Settings $settings -Force | Out-Null

  # (Re)start now so the user does not have to log out/in to test.
  try { Stop-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue } catch { }
  Start-Sleep -Seconds 1
  Start-ScheduledTask -TaskName $TaskName

  Write-Host "[OK] Autostart installed (tunnel mode $Mode)."
  Write-Host "     Service runs in the background at every login; just open Gemini."
  Write-Host "     Logs: $LogDir\autostart.out.log"
  Write-Host "     Link address file (generated seconds after start): $HubDir\current-public-url.txt"
  Write-Host "     Stop: powershell -ExecutionPolicy Bypass -File scripts\stop.ps1"
  Write-Host "     Uninstall autostart: powershell -ExecutionPolicy Bypass -File scripts\autostart.ps1 uninstall"
}

function Uninstall-Autostart {
  try { Stop-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue } catch { }
  try { Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue } catch { }
  & (Join-Path $PSScriptRoot "stop.ps1") -Quiet
  Write-Host "[OK] Autostart uninstalled, service stopped."
}

function Show-Status {
  $task = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
  if ($task) {
    Write-Host "Autostart: installed (Task Scheduler '$TaskName', state: $($task.State))"
  } else {
    Write-Host "Autostart: not installed (powershell -ExecutionPolicy Bypass -File scripts\autostart.ps1 install)"
  }
  if (Test-ServiceRunning) {
    Write-Host "Service: running (port 28790 listening)"
  } else {
    Write-Host "Service: not running"
  }
  $urlFile = Join-Path $HubDir "current-public-url.txt"
  if (Test-Path $urlFile) {
    Write-Host "Link address file: $urlFile (contains a secret - do not screenshot/share)"
  }
  Write-Host "Admin console: http://127.0.0.1:28791"
}

switch ($Action) {
  "install"   { Install-Autostart }
  "uninstall" { Uninstall-Autostart }
  "status"    { Show-Status }
}
