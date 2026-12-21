# Gemini LocalBridge - one-click install (Windows).
# Does: Node check -> cloudflared.exe download -> safe-default setup ->
#       ask which directory to expose -> Tailscale hint -> next steps.
#
# Non-interactive (for agents / one-shot installs):
#   powershell -ExecutionPolicy Bypass -File scripts\install.ps1 -Yes
#   powershell -ExecutionPolicy Bypass -File scripts\install.ps1 -Yes -Dir C:\path\to\dir
# -Yes skips the directory question (creates + exposes
# %USERPROFILE%\localbridge-test unless -Dir is set or a root is already
# configured), installs autostart with the zero-config Cloudflare quick
# tunnel, waits for the service, and prints the link file path + steps.
param(
  [switch]$Yes,
  [string]$Dir = ""
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$HubDir = Join-Path $RepoRoot "hub"
$BinDir = Join-Path $RepoRoot "bin"
$ConfigPath = Join-Path $HubDir "config.json"
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

Write-Host "============================================================"
Write-Host " Gemini LocalBridge - one-click install"
Write-Host " Connect Gemini web to your local computer. Safe by default."
Write-Host "============================================================"

# ---------- 1. Node.js >= 20 ----------
$nodeCmd = Get-Command node -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $nodeCmd) {
  Write-Host ""
  Write-Host "[Missing Node.js] LocalBridge needs Node.js 20 or newer."
  Write-Host "  Install the LTS version from https://nodejs.org , then reopen PowerShell"
  Write-Host "  and run this script again."
  exit 1
}
$nodeVerStr = (& $nodeCmd.Source -v).Trim()
$nodeMajor = 0
if ($nodeVerStr -match '^v(\d+)') { $nodeMajor = [int]$Matches[1] }
if ($nodeMajor -lt 20) {
  Write-Host ""
  Write-Host "[Node.js too old] Current $nodeVerStr, need 20+. Upgrade the LTS version at https://nodejs.org and retry."
  exit 1
}
Write-Host "[OK] Node.js $nodeVerStr"

# ---------- 2. cloudflared.exe into repo bin\ ----------
$cfBin = Join-Path $BinDir "cloudflared.exe"
$cfReady = $false
if (Test-Path $cfBin) {
  try { & $cfBin --version | Out-Null; if ($LASTEXITCODE -eq 0) { $cfReady = $true } } catch { }
}
if ($cfReady) {
  Write-Host "[OK] cloudflared ready: $(& $cfBin --version | Select-Object -First 1)"
} elseif (Get-Command cloudflared -ErrorAction SilentlyContinue) {
  Write-Host "[OK] System cloudflared found: $(cloudflared --version | Select-Object -First 1)"
} else {
  New-Item -ItemType Directory -Force -Path $BinDir | Out-Null
  $arch = if ($env:PROCESSOR_ARCHITECTURE -eq "ARM64") { "arm64" } else { "amd64" }
  $cfUrl = "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-windows-$arch.exe"
  Write-Host "[Download] cloudflared ($arch) ..."
  try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $cfUrl -OutFile $cfBin -UseBasicParsing
    & $cfBin --version | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "cloudflared --version failed" }
    Write-Host "[OK] cloudflared installed to bin\: $(& $cfBin --version | Select-Object -First 1)"
  } catch {
    Write-Host "[Warning] cloudflared auto-download failed (network issue?). Local mode still works."
    Write-Host "          Manual install: https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/downloads/"
    Write-Host "          Or use Tailscale instead (see fixed-address note below)."
  }
}

# ---------- 3. Safe-default setup (deps + config) ----------
Write-Host ""
& (Join-Path $PSScriptRoot "setup.ps1")

# ---------- 4. Directory to expose ----------
function Set-ExposedDir([string]$Path) {
  $cfg = Get-Content $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
  $setProp = {
    param($obj, $name, $val)
    if ($obj.PSObject.Properties[$name]) { $obj.$name = $val }
    else { $obj | Add-Member -NotePropertyName $name -NotePropertyValue $val -Force }
  }
  & $setProp $cfg "allowedRoots" @($Path)
  & $setProp $cfg "defaultWorkspaceDir" $Path
  & $setProp $cfg "defaultCwd" $Path
  [System.IO.File]::WriteAllText($ConfigPath, ($cfg | ConvertTo-Json -Depth 10), $Utf8NoBom)
  Write-Host "[OK] Exposed directory: $Path (profile standard, tools core+git only)"
}

$configHasRoots = $false
try {
  $existing = Get-Content $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
  if ($existing.allowedRoots -and @($existing.allowedRoots).Count -gt 0) { $configHasRoots = $true }
} catch { }

if ($Yes) {
  if ($Dir) {
    if (Test-Path $Dir -PathType Container) {
      Set-ExposedDir (Resolve-Path $Dir).Path
    } else {
      Write-Host "[Warning] -Dir does not exist: $Dir - skipped exposing any directory."
    }
  } elseif ($configHasRoots) {
    Write-Host "[OK] Existing exposed-directory config kept (change it at http://127.0.0.1:28791)."
  } else {
    $sampleDir = Join-Path $env:USERPROFILE "localbridge-test"
    New-Item -ItemType Directory -Force -Path $sampleDir | Out-Null
    $hello = Join-Path $sampleDir "hello.txt"
    if (-not (Test-Path $hello)) {
      [System.IO.File]::WriteAllText($hello, "hello localbridge`n", $Utf8NoBom)
    }
    Set-ExposedDir $sampleDir
    Write-Host "     This is a sample directory so you can try immediately;"
    Write-Host "     add your real project directory later in the admin console."
  }
} else {
  Write-Host ""
  Write-Host "------------------------------------------------------------"
  Write-Host " Which directory should Gemini be able to read/write?"
  Write-Host " Start with a test folder; widen later in the admin console."
  Write-Host " Press Enter to expose nothing for now."
  Write-Host "------------------------------------------------------------"
  $exposeDir = Read-Host "Directory path"
  if ($exposeDir) { $exposeDir = $exposeDir.Trim().Trim('"') }
  if ($exposeDir) {
    if (Test-Path $exposeDir -PathType Container) {
      Set-ExposedDir (Resolve-Path $exposeDir).Path
    } else {
      Write-Host "[Warning] Directory does not exist: $exposeDir - skipped. Pick one later at http://127.0.0.1:28791"
    }
  } else {
    Write-Host "[OK] No directory exposed yet. Pick one later at http://127.0.0.1:28791"
  }
}

# ---------- 5. Tailscale fixed address (OPTIONAL upgrade) ----------
Write-Host ""
Write-Host "------------------------------------------------------------"
Write-Host " Fixed address (optional upgrade - works fine without it)"
Write-Host "------------------------------------------------------------"
$tsCmd = Get-Command tailscale -ErrorAction SilentlyContinue | Select-Object -First 1
$tsLoggedIn = $false
if ($tsCmd) {
  try { & $tsCmd.Source status | Out-Null; if ($LASTEXITCODE -eq 0) { $tsLoggedIn = $true } } catch { }
}
if ($tsLoggedIn) {
  Write-Host "[Optional] Tailscale is installed and logged in. The temporary tunnel"
  Write-Host "           already works; for a permanent address:"
  Write-Host "           1. Run: tailscale funnel 28790"
  Write-Host "              If Funnel is not enabled it prints a login.tailscale.com/f/funnel"
  Write-Host "              link - open it and click Enable (once only)."
  Write-Host "           2. Then: powershell -ExecutionPolicy Bypass -File scripts\autostart.ps1 install -Tailscale"
  Write-Host "           3. Re-link once in Gemini with the new address; it never changes again."
  Write-Host "           Skip this if you prefer; just re-link after restarts."
} else {
  Write-Host "Default is the Cloudflare temporary tunnel: no extra software, no signup,"
  Write-Host "works immediately. The address changes on every restart, so you re-link"
  Write-Host "once in Gemini after a restart."
  Write-Host "Later, if that annoys you, install Tailscale (free) for a fixed address:"
  Write-Host "https://tailscale.com/download - then run autostart.ps1 install -Tailscale."
}

# ---------- 6. Autostart + next steps ----------
function Show-LinkSteps {
  Write-Host " Link it in Gemini web (paste once):"
  Write-Host "   Open gemini.google.com -> left sidebar More -> Customize"
  Write-Host "   -> top tab Connected apps -> top-right + Custom"
  Write-Host "   -> paste the full address -> Next -> check the box -> Link"
  Write-Host "   Full address is in this file: $HubDir\current-public-url.txt"
  Write-Host "   Notes: paste the WHOLE line (the /mcp address alone will not connect"
  Write-Host "   in legacy mode); the address contains a secret - treat it like a"
  Write-Host "   password, do not screenshot or share it."
}

if ($Yes) {
  Write-Host ""
  Write-Host "------------------------------------------------------------"
  Write-Host " Installing autostart and starting the service (temporary tunnel)..."
  Write-Host "------------------------------------------------------------"
  try {
    & (Join-Path $PSScriptRoot "autostart.ps1") install -Quick
    $urlFile = Join-Path $HubDir "current-public-url.txt"
    $waited = 0
    while ($waited -lt 60) {
      if ((Test-Path $urlFile) -and (Get-Item $urlFile).Length -gt 0) { break }
      Start-Sleep -Seconds 2
      $waited += 2
    }
    Write-Host ""
    Write-Host "============================================================"
    if ((Test-Path $urlFile) -and (Get-Item $urlFile).Length -gt 0) {
      Write-Host " Install complete. Service is running in the background (autostart on)."
      Write-Host " Link address file: $urlFile"
    } else {
      Write-Host " Install complete, autostart is on, but the link address is not"
      Write-Host " generated yet (tunnel may still be connecting)."
      Write-Host " Wait half a minute and check: $urlFile"
      Write-Host " Still nothing? Check the log: $HubDir\logs\autostart.err.log"
    }
    Write-Host "============================================================"
    Write-Host ""
    Show-LinkSteps
    Write-Host ""
    Write-Host " Verify: in Gemini, new chat, pick the Neon model, send:"
    Write-Host "   Use Gemini LocalBridge to read %USERPROFILE%\localbridge-test\hello.txt and tell me its contents"
    Write-Host " After that: just open Gemini after login and ask - no terminal needed."
    Write-Host " Admin console: http://127.0.0.1:28791 (directories, profile, rotate secret)"
    Write-Host "============================================================"
  } catch {
    Write-Host "[Warning] Autostart install failed ($($_.Exception.Message)). Start manually:"
    Write-Host "          cd `"$RepoRoot`"; node hub\run-all.mjs --quick --open-ui"
    Write-Host ""
    Show-LinkSteps
  }
} else {
  Write-Host ""
  Write-Host "============================================================"
  Write-Host " Install complete. Next three steps:"
  Write-Host "============================================================"
  Write-Host ""
  Write-Host " 1) Start the service (keep the terminal open), or install autostart"
  Write-Host "    in step 3 and skip this:"
  Write-Host "      cd `"$RepoRoot`""
  Write-Host "      node hub\run-all.mjs --quick --open-ui"
  Write-Host ""
  Write-Host " 2)"
  Show-LinkSteps
  Write-Host ""
  Write-Host " 3) Autostart (install once; after that just open Gemini after login):"
  Write-Host "      powershell -ExecutionPolicy Bypass -File scripts\autostart.ps1 install"
  Write-Host "      Status:    powershell -ExecutionPolicy Bypass -File scripts\autostart.ps1 status"
  Write-Host "      Uninstall: powershell -ExecutionPolicy Bypass -File scripts\autostart.ps1 uninstall"
  Write-Host ""
  Write-Host " Admin console: http://127.0.0.1:28791 (directories, profile, rotate secret)"
  Write-Host "============================================================"
}
