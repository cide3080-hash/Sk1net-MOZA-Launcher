$ErrorActionPreference = "Stop"
$file = "source/Sk1net Moza Launcher/Sk1netOverlayLauncher/LauncherForm.cs"
$source = Get-Content -LiteralPath $file -Raw

function Replace-One([string]$inputText, [string]$pattern, [string]$replacement, [string]$label = "replacement") {
    $count = [regex]::Matches($inputText, $pattern).Count
    if ($count -ne 1) { throw "Patch point '$label': attendu 1, trouve $count" }
    return [regex]::Replace($inputText, $pattern, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $replacement }, 1)
}

$source = Replace-One $source 'private const int OverlayHotkeyId = 20737;' @'
private const int OverlayHotkeyId = 20737;

	private const int LongPressThresholdMs = 900;

	private const int OverlayOpenDelayMs = 350;

	private const byte KEYEVENTF_KEYUP = 2;
'@

$source = Replace-One $source 'private bool vJoyWasPressed;' @'
private bool vJoyWasPressed;

	private System.Windows.Forms.Timer hotkeyPressTimer;

	private Stopwatch hotkeyPressStopwatch;

	private uint configuredHotkeyKey;

	private bool hotkeyPressPending;

	private bool longPressTriggered;

	private bool overlayOpenPending;

	private bool restoreFullscreenOnOverlayClose;

	private long overlayOpenAt;
'@

$source = Replace-One $source 'vJoyTimer\.Start\(\);\s*\r?\n\s*\}' @'
vJoyTimer.Start();
		hotkeyPressStopwatch = new Stopwatch();
		hotkeyPressTimer = new System.Windows.Forms.Timer();
		hotkeyPressTimer.Interval = 20;
		hotkeyPressTimer.Tick += (object sender, EventArgs e) => CheckHotkeyLongPress();
	}
'@

$source = Replace-One $source 'if \(m\.Msg == 786 && m\.WParam\.ToInt32\(\) == 20737\)\s*\{\s*OpenOverlay\(\);\s*return;\s*\}' @'
if (m.Msg == 786 && m.WParam.ToInt32() == OverlayHotkeyId)
		{
			BeginHotkeyPress();
			return;
		}
'@

$source = Replace-One $source '\[DllImport\("user32\.dll", SetLastError = true\)\]\s*private static extern bool RegisterHotKey' @'
[DllImport("user32.dll")]
	private static extern short GetAsyncKeyState(int vKey);

	[DllImport("user32.dll", SetLastError = true)]
	private static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);

	[DllImport("user32.dll")]
	private static extern IntPtr GetForegroundWindow();

		[DllImport("user32.dll", SetLastError = true)]
	private static extern bool RegisterHotKey
'@

$source = Replace-One $source 'uint vk = Convert\.ToUInt32\(registryKey\.GetValue\("OverlayHotkeyKey", 119\)\);\s*uint num = Convert\.ToUInt32\(registryKey\.GetValue\("OverlayHotkeyModifiers", 0\)\);\s*RegisterHotKey\(Handle, 20737, num \| 0x4000, vk\);' @'
uint vk = Convert.ToUInt32(registryKey.GetValue("OverlayHotkeyKey", 119));
				uint num = Convert.ToUInt32(registryKey.GetValue("OverlayHotkeyModifiers", 0));
				configuredHotkeyKey = vk;
				RegisterHotKey(Handle, OverlayHotkeyId, num | 0x4000, vk);
'@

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
				restoreFullscreenOnOverlayClose = true;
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
		const byte VK_LMENU = 0xA4;
		const byte VK_RETURN = 0x0D;
		keybd_event(VK_LMENU, 0, 0, UIntPtr.Zero);
		keybd_event(VK_RETURN, 0, 0, UIntPtr.Zero);
		keybd_event(VK_RETURN, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
		keybd_event(VK_LMENU, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
	}
'@

$source = Replace-One $source '\r?\n\s*private bool IsOverlayButtonEnabled\(\)' ($helpers + [string][char]10 + '    private bool IsOverlayButtonEnabled()') "long press methods"

$source = Replace-One $source 'vJoyTimer\.Dispose\(\);\s*vJoyTimer = null;\s*\}' @'
vJoyTimer.Dispose();
			vJoyTimer = null;
		}
		if (hotkeyPressTimer != null)
		{
			hotkeyPressTimer.Stop();
			hotkeyPressTimer.Dispose();
			hotkeyPressTimer = null;
		}
'@


# Track the overlay process launched by the long-press shortcut. Restore fullscreen
# only when that exact process exits; never attach to an already-running overlay.
$overlayMethod = @'
	private void OpenOverlay()
	{
		string text = LoadMozaOverlayAppPath();
		bool restoreAfterClose = restoreFullscreenOnOverlayClose;
		restoreFullscreenOnOverlayClose = false;
		if (string.IsNullOrWhiteSpace(text) || !File.Exists(text))
		{
			MessageBox.Show("Selectionne un fichier EXE dans Moza Overlay App dans le configurateur.", "Moza Overlay App non configure", MessageBoxButtons.OK, MessageBoxIcon.Exclamation);
		}
		else if (!FindExecutableRunning(text))
		{
			try
			{
				ProcessStartInfo processStartInfo = new ProcessStartInfo();
				processStartInfo.FileName = text;
				processStartInfo.WorkingDirectory = Path.GetDirectoryName(text);
				processStartInfo.UseShellExecute = true;
				if (restoreAfterClose)
				{
					string overlayProcessName = Path.GetFileNameWithoutExtension(text);
					System.Collections.Generic.HashSet<int> existingProcessIds = new System.Collections.Generic.HashSet<int>();
					foreach (Process existingProcess in Process.GetProcessesByName(overlayProcessName))
					{
						existingProcessIds.Add(existingProcess.Id);
						existingProcess.Dispose();
					}
					Process.Start(processStartInfo);
					System.Threading.Thread watcherThread = new System.Threading.Thread(() =>
					{
						Process overlayProcess = null;
						DateTime startDeadline = DateTime.Now.AddSeconds(15);
						while (overlayProcess == null && DateTime.Now < startDeadline)
						{
							foreach (Process candidate in Process.GetProcessesByName(overlayProcessName))
							{
								if (!existingProcessIds.Contains(candidate.Id))
								{
									overlayProcess = candidate;
									break;
								}
								candidate.Dispose();
							}
							if (overlayProcess == null) System.Threading.Thread.Sleep(100);
						}
						if (overlayProcess == null) return;
						try
						{
							while (!overlayProcess.HasExited) System.Threading.Thread.Sleep(100);
							System.Threading.Thread.Sleep(1000);
							SendAltEnter();
						}
						finally
						{
							overlayProcess.Dispose();
						}
					});
					watcherThread.IsBackground = true;
					watcherThread.Start();
				}
				else
				{
					Process.Start(processStartInfo);
				}
			}
			catch (Exception ex)
			{
				MessageBox.Show(ex.Message, "Impossible d'ouvrir Moza Overlay App", MessageBoxButtons.OK, MessageBoxIcon.Hand);
			}
		}
	}
'@

$source = Replace-One $source '(?s)	private void OpenOverlay\(\)\s*\{.*?\r?\n	\}\r?\n\r?\n	private string LoadMozaOverlayAppPath\(\)' ($overlayMethod + [Environment]::NewLine + [Environment]::NewLine + '	private string LoadMozaOverlayAppPath()') "overlay process close tracking"

Set-Content -LiteralPath $file -Value $source -NoNewline -Encoding UTF8
Write-Host "Alt+Enter long-press patch applied."
