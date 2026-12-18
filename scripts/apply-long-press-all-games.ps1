$ErrorActionPreference = "Stop"

$file = "source/Sk1net Moza Launcher/Sk1netOverlayLauncher/LauncherForm.cs"
if (-not (Test-Path -LiteralPath $file)) {
    throw "LauncherForm.cs introuvable."
}

$source = Get-Content -LiteralPath $file -Raw
$methodStart = $source.IndexOf("private void CheckHotkeyLongPress()", [StringComparison]::Ordinal)
if ($methodStart -lt 0) {
    throw "Methode CheckHotkeyLongPress introuvable : aucune modification effectuee."
}
$methodEnd = $source.IndexOf("private bool IsIRacingForeground()", $methodStart, [StringComparison]::Ordinal)
if ($methodEnd -lt 0) {
    throw "Fin de la methode de maintien introuvable."
}

$method = $source.Substring($methodStart, $methodEnd - $methodStart)
$updated = [regex]::Replace($method, '\s*&&\s*IsIRacingForeground\(\)', '', 1)
if ($updated -eq $method) {
    throw "Le filtre iRacing n'a pas ete trouve dans la condition de maintien."
}
$source = $source.Substring(0, $methodStart) + $updated + $source.Substring($methodEnd)
Set-Content -LiteralPath $file -Value $source -NoNewline -Encoding UTF8
Write-Host "Maintien long active dans tous les jeux : le filtre iRacing a ete retire."
