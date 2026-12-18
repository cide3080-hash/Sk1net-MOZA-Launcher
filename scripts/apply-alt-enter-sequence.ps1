$ErrorActionPreference = "Stop"
$file = "source/Sk1net Moza Launcher/Sk1netOverlayLauncher/LauncherForm.cs"
if (-not (Test-Path -LiteralPath $file)) { throw "LauncherForm.cs introuvable : $file" }
$source = Get-Content -LiteralPath $file -Raw
if ($source.Contains("RunFullscreenExitSequenceThenOpenOverlay")) {
    Write-Host "La séquence ALT+ENTER est déjà présente."
    exit 0
}

if (-not $source.Contains("using System.Threading;")) {
    $source = $source.Replace("using System.Windows.Forms;", "using System.Threading;" + [Environment]::NewLine + "using System.Windows.Forms;")
}

$tab = [string][char]9
$fieldPattern = '(?m)^(\s*private static readonly Guid GUID_DEVINTERFACE_HID)'
if ($source -notmatch 'keyboardHotkeySequenceRunning') {
    $source = [regex]::Replace($source, $fieldPattern, ($tab + 'private int keyboardHotkeySequenceRunning;' + [Environment]::NewLine + '$1'), 1)
}
if (-not $source.Contains("keyboardHotkeySequenceRunning")) { throw "Impossible d'ajouter le verrou anti-répétition." }

$handlerPattern = '(?s)(if\s*\(m\.Msg\s*==\s*786\s*&&\s*m\.WParam\.ToInt32\(\)\s*==\s*20737\)\s*\{\s*)OpenOverlay\(\);'
if ($source -notmatch $handlerPattern) { throw "Le gestionnaire WM_HOTKEY attendu est introuvable." }
$source = [regex]::Replace($source, $handlerPattern, '$1RunFullscreenExitSequenceThenOpenOverlay();', 1)

$methodPattern = '(?s)(private static extern bool UnregisterHotKey\(IntPtr hWnd, int id\);\s*)'
if ($source -notmatch $methodPattern) { throw "La déclaration UnregisterHotKey est introuvable." }
$method = @'

	private const byte VK_LMENU = 0xA4;
	private const byte VK_RETURN = 0x0D;
	private const uint KEYEVENTF_KEYUP = 0x0002;

	[DllImport("user32.dll", SetLastError = true)]
	private static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);

	private void RunFullscreenExitSequenceThenOpenOverlay()
	{
		if (Interlocked.Exchange(ref keyboardHotkeySequenceRunning, 1) != 0) { return; }
		ThreadPool.QueueUserWorkItem(delegate
		{
			bool altPressed = false;
			bool enterPressed = false;
			try
			{
				keybd_event(VK_LMENU, 0, 0, UIntPtr.Zero);
				altPressed = true;
				Thread.Sleep(50);
				keybd_event(VK_RETURN, 0, 0, UIntPtr.Zero);
				enterPressed = true;
				Thread.Sleep(500);
				keybd_event(VK_RETURN, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
				enterPressed = false;
				Thread.Sleep(50);
				keybd_event(VK_LMENU, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
				altPressed = false;
			}
			finally
			{
				if (enterPressed) { keybd_event(VK_RETURN, 0, KEYEVENTF_KEYUP, UIntPtr.Zero); }
				if (altPressed) { keybd_event(VK_LMENU, 0, KEYEVENTF_KEYUP, UIntPtr.Zero); }
				try
				{
					if (IsHandleCreated && !IsDisposed) { BeginInvoke((MethodInvoker)(() => OpenOverlay())); }
				}
				catch (InvalidOperationException) { }
				Interlocked.Exchange(ref keyboardHotkeySequenceRunning, 0);
			}
		});
	}
'@
$source = [regex]::Replace($source, $methodPattern, ('$1' + $method), 1)
Set-Content -LiteralPath $file -Value $source -NoNewline -Encoding UTF8
Write-Host "Séquence ALT gauche + ENTER intégrée."
