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

foreach ($usingName in @("System.Diagnostics", "System.IO")) {
    if (-not $source.Contains("using $usingName;")) {
        $source = "using $usingName;" + [Environment]::NewLine + $source
    }
}

$startMarker = "private void OpenOverlay()"
$endMarker = "private string LoadMozaOverlayAppPath()"
$start = $source.IndexOf($startMarker, [StringComparison]::Ordinal)
$end = $source.IndexOf($endMarker, $start, [StringComparison]::Ordinal)
if ($start -lt 0 -or $end -lt 0) {
    throw "Impossible de localiser les methodes OpenOverlay et LoadMozaOverlayAppPath."
}

$replacement = @'
private bool overlayCloseMonitorActive;

private void OpenOverlay()
{
    string text = LoadMozaOverlayAppPath();
    if (string.IsNullOrWhiteSpace(text) || !File.Exists(text))
    {
        MessageBox.Show("Selectionne un fichier EXE dans Moza Overlay App dans le configurateur.", "Moza Overlay App non configure", MessageBoxButtons.OK, MessageBoxIcon.Exclamation);
        return;
    }
    if (!IsOverlayProcessRunningForClose(text))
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
    System.Threading.Thread thread = new System.Threading.Thread((System.Threading.ThreadStart)delegate
    {
        try
        {
            bool overlayWasFound = false;
            for (int i = 0; i < 300; i++)
            {
                if (IsOverlayProcessRunningForClose(executablePath))
                {
                    overlayWasFound = true;
                    break;
                }
                System.Threading.Thread.Sleep(100);
            }
            if (!overlayWasFound)
            {
                return;
            }
            while (IsOverlayProcessRunningForClose(executablePath))
            {
                System.Threading.Thread.Sleep(200);
            }
            System.Threading.Thread.Sleep(1000);
            SendAltEnterAfterOverlayClose();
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

private bool IsOverlayProcessRunningForClose(string executablePath)
{
    Process[] processes = Process.GetProcessesByName(Path.GetFileNameWithoutExtension(executablePath));
    try
    {
        foreach (Process process in processes)
        {
            try
            {
                string runningPath = process.MainModule.FileName;
                if (!string.IsNullOrEmpty(runningPath) && string.Equals(Path.GetFullPath(runningPath), Path.GetFullPath(executablePath), StringComparison.OrdinalIgnoreCase))
                {
                    return true;
                }
            }
            catch
            {
            }
        }
    }
    finally
    {
        foreach (Process process in processes)
        {
            process.Dispose();
        }
    }
    return false;
}

private static void SendAltEnterAfterOverlayClose()
{
    keybd_event(0xA4, 0, 0, UIntPtr.Zero);
    System.Threading.Thread.Sleep(50);
    keybd_event(0x0D, 0, 0, UIntPtr.Zero);
    System.Threading.Thread.Sleep(100);
    keybd_event(0x0D, 0, 2, UIntPtr.Zero);
    System.Threading.Thread.Sleep(50);
    keybd_event(0xA4, 0, 2, UIntPtr.Zero);
}

'@

if (-not $source.Contains("keybd_event(")) {
    $pinvoke = '[System.Runtime.InteropServices.DllImport("user32.dll", SetLastError = true)]' + [Environment]::NewLine + 'private static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);' + [Environment]::NewLine + [Environment]::NewLine
    $classMarker = "internal sealed class LauncherForm : Form"
    $classIndex = $source.IndexOf($classMarker, [StringComparison]::Ordinal)
    if ($classIndex -lt 0) { throw "Declaration de LauncherForm introuvable." }
    $braceIndex = $source.IndexOf("{", $classIndex, [StringComparison]::Ordinal)
    $source = $source.Insert($braceIndex + 1, [Environment]::NewLine + $pinvoke)
}
$start = $source.IndexOf($startMarker, [StringComparison]::Ordinal)
$end = $source.IndexOf($endMarker, $start, [StringComparison]::Ordinal)
if ($start -lt 0 -or $end -lt 0) { throw "Impossible de recalculer la zone OpenOverlay apres preparation." }
$source = $source.Substring(0, $start) + $replacement + $source.Substring($end)
Set-Content -LiteralPath $file -Value $source -NoNewline -Encoding UTF8
Write-Host "ALT gauche + ENTER sera envoye une seconde apres la fermeture de l'overlay."
