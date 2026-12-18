$ErrorActionPreference = "Stop"
$file = "source/Sk1net Moza Launcher/Sk1netOverlayLauncher/LauncherForm.cs"
if (-not (Test-Path -LiteralPath $file)) { throw "LauncherForm.cs introuvable." }
$source = Get-Content -LiteralPath $file -Raw
$lines = $source -split "\r?\n"
$matches = @()
for ($i = 0; $i -lt $lines.Length; $i++) {
    if ($lines[$i] -match "GetAsyncKeyState|ElapsedMilliseconds|LongPress|longPress|IsIRacingForeground|WM_HOTKEY") {
        $from = [Math]::Max(0, $i - 3)
        $to = [Math]::Min($lines.Length - 1, $i + 4)
        $matches += "---- lines $($from + 1)-$($to + 1) ----"
        for ($j = $from; $j -le $to; $j++) { $matches += "$($j + 1): $($lines[$j])" }
    }
}
Write-Host ($matches -join [Environment]::NewLine)
