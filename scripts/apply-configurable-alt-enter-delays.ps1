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

# Configurateur : contrôles (remplacements littéraux pour éviter toute expansion PowerShell)
$c = Get-Content -LiteralPath $config -Raw

function Replace-Exact([string]$text, [string]$old, [string]$new, [string]$description) {
	if (!$text.Contains($old)) { throw "Élément introuvable : $description" }
	return $text.Replace($old, $new)
}

$c = Replace-Exact $c '	private readonly NumericUpDown vJoyButtonNumeric;' '	private readonly NumericUpDown vJoyButtonNumeric;

	private readonly NumericUpDown overlayHotkeyHoldNumeric;

	private readonly NumericUpDown overlayCloseDelayNumeric;' 'déclarations des champs vJoy'

if ($c -match 'ClientSize = new Size\(\d+,\s*\d+\);') {
  $c = [regex]::Replace($c, 'ClientSize = new Size\(\d+,\s*\d+\);', 'ClientSize = new Size(900, 690);', 1)
} else { throw "Taille de fenêtre introuvable." }
if ($c -match 'MinimumSize = new Size\(\d+,\s*\d+\);') {
  $c = [regex]::Replace($c, 'MinimumSize = new Size\(\d+,\s*\d+\);', 'MinimumSize = new Size(920, 730);', 1)
} else { throw "Taille minimale introuvable." }

$controls = @'
		Label holdDelayLabel = new Label
		{
			Text = "Maintien du raccourci avant ouverture de l'overlay (100-2000 ms)",
			Left = 16,
			Top = 545,
			Width = 440,
			Height = 24
		};
		overlayHotkeyHoldNumeric = new NumericUpDown
		{
			Left = 465,
			Top = 542,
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
			Top = 577,
			Width = 440,
			Height = 24
		};
		overlayCloseDelayNumeric = new NumericUpDown
		{
			Left = 465,
			Top = 574,
			Width = 100,
			Minimum = 100m,
			Maximum = 2000m,
			Increment = 50m,
			Value = 1000m
		};
'@
$c = Replace-Exact $c '		Label value6 = new Label' ($controls + '		Label value6 = new Label') 'position des nouveaux réglages'

$c = Replace-Exact $c '		Controls.Add(value6);' '		Controls.Add(holdDelayLabel);
		Controls.Add(overlayHotkeyHoldNumeric);
		Controls.Add(closeDelayLabel);
		Controls.Add(overlayCloseDelayNumeric);
		Controls.Add(value6);' 'ajout des contrôles à la fenêtre'

$c = Replace-Exact $c '\t\t\tTop = 555,' '\t\t\tTop = 645,' 'position des boutons Enregistrer et Fermer'

$c = Replace-Exact $c '				vJoyButtonNumeric.Value = Math.Max(1, Math.Min(32, Convert.ToInt32(registryKey.GetValue("OverlayVJoyButton", 1))));' '				vJoyButtonNumeric.Value = Math.Max(1, Math.Min(32, Convert.ToInt32(registryKey.GetValue("OverlayVJoyButton", 1))));
				overlayHotkeyHoldNumeric.Value = Math.Max(100, Math.Min(2000, Convert.ToInt32(registryKey.GetValue("OverlayHotkeyHoldMilliseconds", 1000))));
				overlayCloseDelayNumeric.Value = Math.Max(100, Math.Min(2000, Convert.ToInt32(registryKey.GetValue("OverlayCloseDelayMilliseconds", 1000))));' 'chargement des délais'

$c = Replace-Exact $c '				registryKey.SetValue("OverlayVJoyButton", (int)vJoyButtonNumeric.Value, RegistryValueKind.DWord);' '				registryKey.SetValue("OverlayVJoyButton", (int)vJoyButtonNumeric.Value, RegistryValueKind.DWord);
				registryKey.SetValue("OverlayHotkeyHoldMilliseconds", (int)overlayHotkeyHoldNumeric.Value, RegistryValueKind.DWord);
				registryKey.SetValue("OverlayCloseDelayMilliseconds", (int)overlayCloseDelayNumeric.Value, RegistryValueKind.DWord);' 'enregistrement des délais'

Set-Content -LiteralPath $config -Value $c -NoNewline -Encoding UTF8
Write-Host "Délais ALT+ENTER configurables ajoutés (100 à 2000 ms, défaut 1000 ms)."
