$ErrorActionPreference = "Stop"

$file = "source/Sk1net Moza Launcher/Sk1netOverlayLauncher/LauncherForm.cs"
if (-not (Test-Path -LiteralPath $file)) {
    throw "LauncherForm.cs introuvable."
}

$source = Get-Content -LiteralPath $file -Raw
$updated = [regex]::Replace($source, '\s*&&\s*IsIRacingForeground\(\)', '', 1)
if ($updated -eq $source) {
    throw "Le filtre iRacing n'a pas ete trouve dans la condition de maintien."
}
$source = $updated
Set-Content -LiteralPath $file -Value $source -NoNewline -Encoding UTF8
Write-Host "Maintien long active dans tous les jeux : le filtre iRacing a ete retire."
