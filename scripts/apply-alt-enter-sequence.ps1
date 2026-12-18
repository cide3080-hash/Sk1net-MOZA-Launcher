$ErrorActionPreference = "Stop"
$file = "source/Sk1net Moza Launcher/Sk1netOverlayLauncher/LauncherForm.cs"
if (-not (Test-Path -LiteralPath $file)) { throw "LauncherForm.cs introuvable : $file" }
$source = Get-Content -LiteralPath $file -Raw
if ($source.Contains("RunFullscreenExitSequenceThenOpenOverlay")) {
    Write-Host "La séquence ALT+ENTER est déjà présente."
    exit 0
}
if (-not $source.Contains("using System.Threading;")) { throw "L'import System.Threading est absent." }

$tab = [string][char]9
$source = [regex]::Replace($source, '(?m)^(\s*private int configuredActionSequence;\s*)$', ('$1' + [Environment]::NewLine + $tab + 'private int keyboardHotkeySequenceRunning;'), 1)
if (-not $source.Contains("keyboardHotkeySequenceRunning")) { throw "Impossible d'ajouter le verrou anti-répétition." }

$oldHandler = @'
		if (m.Msg == 786 && m.WParam.ToInt32() == 20737)
		{
			OpenOverlay();
			return;
		}
'@
$newHandler = @'
		if (m.Msg == 786 && m.WParam.ToInt32() == 20737)
		{
			RunFullscreenExitSequenceThenOpenOverlay();
			return;
		}
'@
if (-not $source.Contains($oldHandler)) { throw "Le gestionnaire WM_HOTKEY attendu est introuvable." }
$source = $source.Replace($oldHandler, $newHandler)

$anchor = @'
	[DllImport("user32.dll", SetLastError = true)]
	private static extern bool UnregisterHotKey(IntPtr hWnd, int id);

'@
$addition = @'
	[DllImport("user32.dll", SetLastError = true)]
	private static extern bool UnregisterHotKey(IntPtr hWnd, int id);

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
if (-not $source.Contains($anchor)) { throw "Le point d'insertion des déclarations clavier est introuvable." }
$source = $source.Replace($anchor, $addition)
Set-Content -LiteralPath $file -Value $source -NoNewline -Encoding UTF8
Write-Host "Séquence ALT gauche + ENTER intégrée."
