$ErrorActionPreference = "Stop"
$launcher = "source/Sk1net Moza Launcher/Sk1netOverlayLauncher/LauncherForm.cs"
$config = "source/Sk1net Moza Launcher Config/Sk1netOverlayLauncherConfig/ConfigForm.cs"
if (!(Test-Path $launcher) -or !(Test-Path $config)) { throw "Sources Launcher/configurateur introuvables." }

# Launcher : seuil de maintien configurable
$s = Get-Content -LiteralPath $launcher -Raw
$constantPattern = '(?m)^\s*private const int OverlayHotkeyHoldMilliseconds\s*=\s*1000\s*;\s*\r?\n'
if (![regex]::IsMatch($s, $constantPattern)) { throw "Constante du maintien ALT+ENTER introuvable." }
$s = [regex]::Replace($s, $constantPattern, '	private static int OverlayHotkeyHoldMilliseconds => ReadOverlayDelaySetting("OverlayHotkeyHoldMilliseconds", 1000);' + [Environment]::NewLine, 1)

$closePattern = 'Thread\.Sleep\(1000\);\s*(?=SendAltEnterAfterOverlayClose\(\);)'
if (![regex]::IsMatch($s, $closePattern)) { throw "Délai après fermeture introuvable." }
$s = [regex]::Replace($s, $closePattern, 'Thread.Sleep(GetOverlayCloseDelayMilliseconds());' + [Environment]::NewLine + '					', 1)

$helper = @'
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
$value6Pattern = '(?s)Label\s+value6\s*=\s*new\s+Label\s*\{.*?\};'
if (![regex]::IsMatch($c, $value6Pattern)) { throw "Contrôle d'information value6 introuvable dans le configurateur." }
$value6Match = [regex]::Match($c, $value6Pattern)
if (!$value6Match.Success) { throw "Contrôle value6 introuvable." }
$c = $c.Substring(0, $value6Match.Index) + $newInfo + $c.Substring($value6Match.Index + $value6Match.Length)
$c = [regex]::Replace($c, 'ClientSize\s*=\s*new Size\(\d+,\s*\d+\);', 'ClientSize = new Size(900, 620);', 1)
$c = [regex]::Replace($c, 'MinimumSize\s*=\s*new Size\(\d+,\s*\d+\);', 'MinimumSize = new Size(920, 660);', 1)
$c = [regex]::Replace($c, '(?s)(Button\s+button10\s*=\s*new\s+Button\s*\{.*?Top\s*=\s*)\d+', '$1' + '575', 1)


$controlsAnchor = 'Controls\.Add\(value6\);'
if (![regex]::IsMatch($c, $controlsAnchor)) { throw "Point d'insertion des contrôles du configurateur introuvable." }
$controlsToAdd = 'Controls.Add(holdDelayLabel);' + [Environment]::NewLine +
'		Controls.Add(overlayHotkeyHoldNumeric);' + [Environment]::NewLine +
'		Controls.Add(closeDelayLabel);' + [Environment]::NewLine +
'		Controls.Add(overlayCloseDelayNumeric);' + [Environment]::NewLine +
'		'
$controlsMatch = [regex]::Match($c, $controlsAnchor)
if (!$controlsMatch.Success) { throw "Point d'insertion des contrôles introuvable." }
$c = $c.Substring(0, $controlsMatch.Index) + $controlsToAdd + $controlsMatch.Value + $c.Substring($controlsMatch.Index + $controlsMatch.Length)


$load = 'vJoyButtonNumeric\.Value = Math\.Max\(1, Math\.Min\(32, Convert\.ToInt32\(registryKey\.GetValue\("OverlayVJoyButton", 1\)\)\)\);'
if (![regex]::IsMatch($c, $load)) { throw "Lecture du réglage vJoy introuvable." }
$c = [regex]::Replace($c, $load, '$0' + [Environment]::NewLine + '				overlayHotkeyHoldNumeric.Value = Math.Max(100, Math.Min(2000, Convert.ToInt32(registryKey.GetValue("OverlayHotkeyHoldMilliseconds", 1000))));' + [Environment]::NewLine + '				overlayCloseDelayNumeric.Value = Math.Max(100, Math.Min(2000, Convert.ToInt32(registryKey.GetValue("OverlayCloseDelayMilliseconds", 1000))));', 1)

$save = 'registryKey\.SetValue\("OverlayVJoyButton", \(int\)vJoyButtonNumeric\.Value, RegistryValueKind\.DWord\);'
if (![regex]::IsMatch($c, $save)) { throw "Enregistrement du réglage vJoy introuvable." }
$c = [regex]::Replace($c, $save, '$0' + [Environment]::NewLine + '				registryKey.SetValue("OverlayHotkeyHoldMilliseconds", (int)overlayHotkeyHoldNumeric.Value, RegistryValueKind.DWord);' + [Environment]::NewLine + '				registryKey.SetValue("OverlayCloseDelayMilliseconds", (int)overlayCloseDelayNumeric.Value, RegistryValueKind.DWord);', 1)
Set-Content -LiteralPath $config -Value $c -NoNewline -Encoding UTF8
Write-Host "Délais ALT+ENTER configurables ajoutés (100 à 2000 ms, défaut 1000 ms)."
