$ErrorActionPreference = "Stop"
$root = $env:GITHUB_WORKSPACE
$launcherRoot = Join-Path $root "source/Sk1net Moza Launcher"
$configRoot = Join-Path $root "source/Sk1net Moza Launcher Config"
$launcherForm = Join-Path $launcherRoot "Sk1netOverlayLauncher/LauncherForm.cs"
$configForm = Join-Path $configRoot "Sk1netOverlayLauncherConfig/ConfigForm.cs"
if (!(Test-Path $launcherForm)) { throw "LauncherForm.cs introuvable." }
if (!(Test-Path $configForm)) { throw "ConfigForm.cs introuvable." }

Push-Location $launcherRoot
try {
  git apply --verbose (Join-Path $root "patches/launcher-delays-main.patch")
} finally { Pop-Location }

Push-Location $configRoot
try {
  git apply --verbose (Join-Path $root "patches/configurator-delays-order.patch")
  git apply --verbose (Join-Path $root "patches/configurator-final-hunks.patch")
} finally { Pop-Location }

$launcher = Get-Content -LiteralPath $launcherForm -Raw
$config = Get-Content -LiteralPath $configForm -Raw
if (!$launcher.Contains("StartupActionDelays") -or !$launcher.Contains("configuredActionSequence")) {
  throw "La logique des délais individuels n'a pas été intégrée au Launcher."
}
if (!$config.Contains("StartupActionDelays") -or !$config.Contains("shutdownDelayNumeric") -or !$config.Contains("MoveSelected")) {
  throw "Les réglages des délais et de l'ordre ne sont pas présents dans le configurateur."
}
if (!$launcher.Contains("OverlayHotkeyHoldMilliseconds") -or !$launcher.Contains("SendAltEnterAfterOverlayClose")) {
  throw "La logique ALT+ENTER a été perdue."
}
Write-Host "Délais individuels et ordre des applications restaurés."
Write-Host "ALT+ENTER conservé."
