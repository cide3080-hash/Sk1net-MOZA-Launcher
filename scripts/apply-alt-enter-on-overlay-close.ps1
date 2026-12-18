$ErrorActionPreference = "Stop"

$file = "source/Sk1net Moza Launcher/Sk1netOverlayLauncher/LauncherForm.cs"
if (-not (Test-Path -LiteralPath $file)) {
    throw "LauncherForm.cs introuvable dans l'archive source."
}

$source = Get-Content -LiteralPath $file -Raw
if ($source.Contains("StartOverlayCloseMonitor")) {
    Write-Host "La surveillance de fermeture est deja presente."
    exit 0
}

$fieldMarker = "private long overlayOpenAt;"
if (-not $source.Contains($fieldMarker)) {
    throw "Le champ overlayOpenAt est introuvable : la source ne correspond pas a la version de reference."
}
$newline = [Environment]::NewLine
$source = $source.Replace($fieldMarker, $fieldMarker + $newline + $newline + "    private volatile bool overlayCloseMonitorActive;")

$startMarker = "private void OpenOverlay()"
$endMarker = "private string LoadMozaOverlayAppPath()"
$start = $source.IndexOf($startMarker, [StringComparison]::Ordinal)
$end = $source.IndexOf($endMarker, $start, [StringComparison]::Ordinal)
if ($start -lt 0 -or $end -lt 0) {
    throw "Impossible de localiser la methode OpenOverlay ou LoadMozaOverlayAppPath."
}

$replacement = @'
private void OpenOverlay()
{
    string text = LoadMozaOverlayAppPath();
    if (string.IsNullOrWhiteSpace(text) || !File.Exists(text))
    {
        MessageBox.Show("Selectionne un fichier EXE dans Moza Overlay App dans le configurateur.", "Moza Overlay App non configure", MessageBoxButtons.OK, MessageBoxIcon.Exclamation);
        return;
    }
    if (!FindExecutableRunning(text))
    {
        try
        {
            Process.Start(new ProcessStartInfo
            {
                FileName = text,
                WorkingDirectory = Path.GetDirectoryName(text),
                UseShellExecute = true
            });
        }
        catch (Exception ex)
        {
            MessageBox.Show(ex.Message, "Impossible d'ouvrir Moza Overlay App", MessageBoxButtons.OK, MessageBoxIcon.Hand);
            return;
        }
    }
    StartOverlayCloseMonitor(text);
}

private void StartOverlayCloseMonitor(string executablePath)
{
    if (overlayCloseMonitorActive)
    {
        return;
    }
    overlayCloseMonitorActive = true;
    Thread thread = new Thread((ThreadStart)delegate
    {
        try
        {
            bool overlayWasFound = false;
            for (int i = 0; i < 300; i++)
            {
                if (FindExecutableRunning(executablePath))
                {
                    overlayWasFound = true;
                    break;
                }
                Thread.Sleep(100);
            }
            if (!overlayWasFound)
            {
                return;
            }
            while (FindExecutableRunning(executablePath))
            {
                Thread.Sleep(200);
            }
            Thread.Sleep(1000);
            SendAltEnter();
        }
        finally
        {
            overlayCloseMonitorActive = false;
        }
    });
    thread.IsBackground = true;
    thread.Name = "MOZA Overlay close monitor";
    thread.Start();
}

'@

$source = $source.Substring(0, $start) + $replacement + $source.Substring($end)
Set-Content -LiteralPath $file -Value $source -NoNewline -Encoding UTF8
Write-Host "ALT gauche + ENTER sera envoye une seconde apres la fermeture de l'overlay."
