$ErrorActionPreference = "Stop"
$file = "source/Sk1net Moza Launcher/Sk1netOverlayLauncher/LauncherForm.cs"
$source = Get-Content -LiteralPath $file -Raw
$nl = [string][char]10
$crlf = [string][char]13 + [string][char]10
$source = $source.Replace($crlf, $nl)

function Replace-Once([string]$old, [string]$new, [string]$label) {
    $old = $old.Replace($script:crlf, $script:nl)
    $new = $new.Replace($script:crlf, $script:nl)
    if (-not $script:source.Contains($old)) { throw "Patch point introuvable: $label" }
    $script:source = $script:source.Replace($old, $new)
}

Replace-Once ("private const int OverlayHotkeyId = 20737;" + $nl) @"
private const int OverlayHotkeyId = 20737;

	private const int LongPressThresholdMs = 900;

	private const int OverlayOpenDelayMs = 350;

	private const byte KEYEVENTF_KEYUP = 2;
"@ "hotkey constants"

Replace-Once ("private bool vJoyWasPressed;" + $nl) @"
private bool vJoyWasPressed;

	private System.Windows.Forms.Timer hotkeyPressTimer;

	private Stopwatch hotkeyPressStopwatch;

	private uint configuredHotkeyKey;

	private bool hotkeyPressPending;

	private bool longPressTriggered;

	private bool overlayOpenPending;

	private long overlayOpenAt;
"@ "hotkey fields"

Replace-Once ("		vJoyTimer.Start();" + $nl + "	}") @"
		vJoyTimer.Start();
		hotkeyPressStopwatch = new Stopwatch();
		hotkeyPressTimer = new System.Windows.Forms.Timer();
		hotkeyPressTimer.Interval = 20;
		hotkeyPressTimer.Tick += (object sender, EventArgs e) => CheckHotkeyLongPress();
	}"@ "timer initialization"

$oldWnd = "		if (m.Msg == 786 && m.WParam.ToInt32() == 20737)" + $nl + "		{" + $nl + "			OpenOverlay();" + $nl + "			return;" + $nl + "		}"
$newWnd = @"
		if (m.Msg == 786 && m.WParam.ToInt32() == OverlayHotkeyId)
		{
			BeginHotkeyPress();
			return;
		}
"@
Replace-Once $oldWnd $newWnd "WM_HOTKEY handler"

$oldDll = '	[DllImport("user32.dll", SetLastError = true)]' + $nl + '	private static extern bool RegisterHotKey'
$newDll = @'
	[DllImport("user32.dll")]
	private static extern short GetAsyncKeyState(int vKey);

	[DllImport("user32.dll", SetLastError = true)]
	private static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);

	[DllImport("user32.dll")]
	private static extern IntPtr GetForegroundWindow();

	[DllImport("user32.dll", SetLastError = true)]
	private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint processId);

	[DllImport("user32.dll", SetLastError = true)]
	private static extern bool RegisterHotKey
'@
Replace-Once $oldDll $newDll "Win32 declarations"

$oldRegister = @'
				uint vk = Convert.ToUInt32(registryKey.GetValue("OverlayHotkeyKey", 119));
				uint num = Convert.ToUInt32(registryKey.GetValue("OverlayHotkeyModifiers", 0));
				RegisterHotKey(Handle, 20737, num | 0x4000, vk);
'@
$newRegister = @'
				uint vk = Convert.ToUInt32(registryKey.GetValue("OverlayHotkeyKey", 119));
				uint num = Convert.ToUInt32(registryKey.GetValue("OverlayHotkeyModifiers", 0));
				configuredHotkeyKey = vk;
				RegisterHotKey(Handle, OverlayHotkeyId, num | 0x4000, vk);
'@
Replace-Once $oldRegister $newRegister "configured hotkey registration"

$helpers = @'

	private void BeginHotkeyPress()
	{
		if (hotkeyPressTimer == null || configuredHotkeyKey == 0)
		{
			OpenOverlay();
			return;
		}
		hotkeyPressPending = true;
		longPressTriggered = false;
		overlayOpenPending = false;
		hotkeyPressStopwatch.Restart();
		hotkeyPressTimer.Start();
	}

	private void CheckHotkeyLongPress()
	{
		bool keyDown = (GetAsyncKeyState((int)configuredHotkeyKey) & 0x8000) != 0;
		if (hotkeyPressPending && !longPressTriggered && keyDown && hotkeyPressStopwatch.ElapsedMilliseconds >= LongPressThresholdMs)
		{
			if (IsIRacingForeground())
			{
				SendAltEnter();
				longPressTriggered = true;
				overlayOpenPending = true;
				overlayOpenAt = hotkeyPressStopwatch.ElapsedMilliseconds + OverlayOpenDelayMs;
			}
		}
		if (hotkeyPressPending && !keyDown)
		{
			hotkeyPressPending = false;
			if (!longPressTriggered)
			{
				hotkeyPressTimer.Stop();
				hotkeyPressStopwatch.Stop();
				OpenOverlay();
				return;
			}
		}
		if (overlayOpenPending && hotkeyPressStopwatch.ElapsedMilliseconds >= overlayOpenAt)
		{
			overlayOpenPending = false;
			hotkeyPressTimer.Stop();
			hotkeyPressStopwatch.Stop();
			OpenOverlay();
		}
		if (!hotkeyPressPending && !overlayOpenPending)
		{
			hotkeyPressTimer.Stop();
			hotkeyPressStopwatch.Stop();
		}
	}

	private bool IsIRacingForeground()
	{
		try
		{
			uint processId;
			IntPtr foreground = GetForegroundWindow();
			if (foreground == IntPtr.Zero) return false;
			GetWindowThreadProcessId(foreground, out processId);
			using (Process process = Process.GetProcessById((int)processId))
			{
				string name = process.ProcessName;
				return string.Equals(name, "iRacingSim64DX11", StringComparison.OrdinalIgnoreCase)
					|| string.Equals(name, "iRacingSim64", StringComparison.OrdinalIgnoreCase);
			}
		}
		catch { return false; }
	}

	private static void SendAltEnter()
	{
		const byte VK_MENU = 0x12;
		const byte VK_RETURN = 0x0D;
		keybd_event(VK_MENU, 0, 0, UIntPtr.Zero);
		keybd_event(VK_RETURN, 0, 0, UIntPtr.Zero);
		keybd_event(VK_RETURN, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
		keybd_event(VK_MENU, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
	}
'@
Replace-Once ($nl + "	private bool IsOverlayButtonEnabled()") ($helpers + $nl + "	private bool IsOverlayButtonEnabled()") "long press helper methods"

$oldDispose = "			vJoyTimer.Dispose();" + $nl + "			vJoyTimer = null;" + $nl + "		}"
$newDispose = @"
			vJoyTimer.Dispose();
			vJoyTimer = null;
		}
		if (hotkeyPressTimer != null)
		{
			hotkeyPressTimer.Stop();
			hotkeyPressTimer.Dispose();
			hotkeyPressTimer = null;
		}
"@
Replace-Once $oldDispose $newDispose "timer cleanup"

Set-Content -LiteralPath $file -Value $source -NoNewline -Encoding UTF8
Write-Host "Alt+Enter long-press patch applied."
