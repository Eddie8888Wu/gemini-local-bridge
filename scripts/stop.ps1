# Gemini LocalBridge - stop the background service (keeps autostart installed;
# it will come back next login. Use autostart.ps1 uninstall to remove both).
param([switch]$Quiet)

$ErrorActionPreference = "SilentlyContinue"
$TaskName = "GeminiLocalBridge"
$stopped = $false

try {
  Stop-ScheduledTask -TaskName $TaskName -ErrorAction Stop
  $stopped = $true
} catch { }

# The scheduled task launches node via a hidden wrapper; stopping the task
# does not always kill the child node process, so also stop the listener
# on port 28790 if it is our run-all.mjs.
try {
  $conns = Get-NetTCPConnection -LocalPort 28790 -State Listen -ErrorAction Stop
  foreach ($conn in $conns) {
    $proc = Get-CimInstance Win32_Process -Filter "ProcessId = $($conn.OwningProcess)"
    if ($proc -and $proc.CommandLine -match "run-all\.mjs") {
      Stop-Process -Id $conn.OwningProcess -Force
      $stopped = $true
    }
  }
} catch { }

if (-not $Quiet) {
  if ($stopped) {
    Write-Host "[OK] Service stopped (autostart kept; it will start again next login)."
  } else {
    Write-Host "[Info] Autostart service was not running. If you started it manually in a terminal, press Ctrl+C there."
  }
  Write-Host "Start again: powershell -ExecutionPolicy Bypass -File scripts\autostart.ps1 install"
}
