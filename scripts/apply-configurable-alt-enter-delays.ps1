$ErrorActionPreference = "Stop"
$launcher = "source/Sk1net Moza Launcher/Sk1netOverlayLauncher/LauncherForm.cs"
$config = "source/Sk1net Moza Launcher Config/Sk1netOverlayLauncherConfig/ConfigForm.cs"
if (!(Test-Path $launcher) -or !(Test-Path $config)) { throw "Sources Launcher/configurateur introuvables." }

# Launcher : seuil de maintien configurable
$s = Get-Content -LiteralPath $launcher -Raw
$s = [regex]::Replace($s, '(?m)^\s*private const int OverlayHotkeyHoldMilliseconds = 1000;\s*\r?\n', '')
$hold = '(DateTime.UtcNow - keyboardHotkeyPressedAt).TotalMilliseconds >= 1000.0'
if (!$s.Contains($hold)) { throw "Seuil de maintien ALT+ENTER introuvable." }
$s = $s.Replace($hold, '(DateTime.UtcNow - keyboardHotkeyPressedAt).TotalMilliseconds >= GetOverlayHotkeyHoldMilliseconds()')
$closePattern = 'Thread\.Sleep\(1000\);(\s*SendAltEnterAfterOverlayClose\(\);)'
if ([regex]::Matches($s, $closePattern).Count -lt 1) { throw "Délai après fermeture introuvable." }
# Le délai se trouve juste après l'attente de fin du processus overlay.
$s = [regex]::Replace($s, $closePattern, 'Thread.Sleep(GetOverlayCloseDelayMilliseconds());$1', 1)
$helper = @'
	private static int GetOverlayHotkeyHoldMilliseconds()
	{
		return ReadOverlayDelaySetting("OverlayHotkeyHoldMilliseconds", 1000);
	}

	private static int GetOverlayCloseDelayMilliseconds()
	{
		return ReadOverlayDelaySetting("OverlayCloseDelayMilliseconds", 1000);
	}

	private static int ReadOverlayDelaySetting(string valueName, int defaultValue)
	{
		try
		{
			using RegistryKey registryKey = Registry.CurrentUser.OpenSubKey("Software\\Sk1netOverlayLauncher", writable: false);
			int value = Convert.ToInt32(registryKey?.GetValue(valueName, defaultValue) ?? defaultValue);
			return Math.Max(100, Math.Min(2000, value));
		}
		catch
		{
			return defaultValue;
		}
	}

'@
$anchor = '	private static void SendAltEnterAfterOverlayClose()'
if (!$s.Contains($anchor)) { throw "Point d'insertion des méthodes de délai introuvable." }
$s = $s.Replace($anchor, $helper + $anchor)
Set-Content -LiteralPath $launcher -Value $s -NoNewline -Encoding UTF8

# Configurateur : contrôles
$c = Get-Content -LiteralPath $config -Raw
$decl = '	private readonly NumericUpDown vJoyButtonNumeric;'
if (!$c.Contains($decl)) { throw "Déclaration vJoy introuvable." }
$c = $c.Replace($decl, $decl + @'

	private readonly NumericUpDown overlayHotkeyHoldNumeric;

	private readonly NumericUpDown overlayCloseDelayNumeric;
'@)
$c = $c.Replace('ClientSize = new Size(900, 550);', 'ClientSize = new Size(900, 620);')
$c = $c.Replace('MinimumSize = new Size(920, 590);', 'MinimumSize = new Size(920, 660);')

$oldInfo = @'
		Label value6 = new Label
		{
			Text = "Le raccourci clavier fonctionne globalement. vJoy est lu via le joystick Windows (WinMM).",
			Left = 16,
			Top = 471,
			Width = 688,
			Height = 34,
			ForeColor = Color.DimGray
		};
'@
$newInfo = @'
		Label holdDelayLabel = new Label
		{
			Text = "Maintien du raccourci avant ouverture de l'overlay (100-2000 ms)",
			Left = 16,
			Top = 475,
			Width = 440,
			Height = 24
		};
		overlayHotkeyHoldNumeric = new NumericUpDown
		{
			Left = 465,
			Top = 472,
			Width = 100,
			Minimum = 100m,
			Maximum = 2000m,
			Increment = 50m,
			Value = 1000m
		};
		Label closeDelayLabel = new Label
		{
			Text = "Attente après fermeture avant ALT + ENTER (100-2000 ms)",
			Left = 16,
			Top = 507,
			Width = 440,
			Height = 24
		};
		overlayCloseDelayNumeric = new NumericUpDown
		{
			Left = 465,
			Top = 504,
			Width = 100,
			Minimum = 100m,
			Maximum = 2000m,
			Increment = 50m,
			Value = 1000m
		};
		Label value6 = new Label
		{
			Text = "Le raccourci clavier fonctionne globalement. vJoy est lu via le joystick Windows (WinMM).",
			Left = 16,
			Top = 540,
			Width = 688,
			Height = 28,
			ForeColor = Color.DimGray
		};
'@
if (!$c.Contains($oldInfo)) { throw "Zone d'information du configurateur introuvable." }
$c = $c.Replace($oldInfo, $newInfo)
$c = [regex]::Replace($c, '(?m)^\s*Top = 511,', '			Top = 575,')

$controlsPattern = '(?m)^(\s*)Controls\.Add\(vJoyButtonNumeric\);\r?\n\s*Controls\.Add\(value6\);'
if (![regex]::IsMatch($c, $controlsPattern)) { throw "Insertion des contrôles du configurateur impossible." }
$controlsReplacement = '$1Controls.Add(vJoyButtonNumeric);' + [Environment]::NewLine +
'$1Controls.Add(holdDelayLabel);' + [Environment]::NewLine +
'$1Controls.Add(overlayHotkeyHoldNumeric);' + [Environment]::NewLine +
'$1Controls.Add(closeDelayLabel);' + [Environment]::NewLine +
'$1Controls.Add(overlayCloseDelayNumeric);' + [Environment]::NewLine +
'$1Controls.Add(value6);'
$c = [regex]::Replace($c, $controlsPattern, $controlsReplacement)

$load = 'vJoyButtonNumeric\.Value = Math\.Max\(1, Math\.Min\(32, Convert\.ToInt32\(registryKey\.GetValue\("OverlayVJoyButton", 1\)\)\)\);'
if (![regex]::IsMatch($c, $load)) { throw "Lecture du réglage vJoy introuvable." }
$c = [regex]::Replace($c, $load, '$0' + [Environment]::NewLine + '				overlayHotkeyHoldNumeric.Value = Math.Max(100, Math.Min(2000, Convert.ToInt32(registryKey.GetValue("OverlayHotkeyHoldMilliseconds", 1000))));' + [Environment]::NewLine + '				overlayCloseDelayNumeric.Value = Math.Max(100, Math.Min(2000, Convert.ToInt32(registryKey.GetValue("OverlayCloseDelayMilliseconds", 1000))));', 1)

$save = 'registryKey\.SetValue\("OverlayVJoyButton", \(int\)vJoyButtonNumeric\.Value, RegistryValueKind\.DWord\);'
if (![regex]::IsMatch($c, $save)) { throw "Enregistrement du réglage vJoy introuvable." }
$c = [regex]::Replace($c, $save, '$0' + [Environment]::NewLine + '				registryKey.SetValue("OverlayHotkeyHoldMilliseconds", (int)overlayHotkeyHoldNumeric.Value, RegistryValueKind.DWord);' + [Environment]::NewLine + '				registryKey.SetValue("OverlayCloseDelayMilliseconds", (int)overlayCloseDelayNumeric.Value, RegistryValueKind.DWord);', 1)
Set-Content -LiteralPath $config -Value $c -NoNewline -Encoding UTF8
Write-Host "Délais ALT+ENTER configurables ajoutés (100 à 2000 ms, défaut 1000 ms)."
