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

$c = Replace-Exact $c '		ClientSize = new Size(900, 550);' '		ClientSize = new Size(900, 620);' 'taille fenêtre'
$c = Replace-Exact $c '		MinimumSize = new Size(920, 590);' '		MinimumSize = new Size(920, 660);' 'taille minimale'

$controls = @'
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
'@
$c = Replace-Exact $c '		Label value6 = new Label' ($controls + '		Label value6 = new Label') 'position des nouveaux réglages'

$c = Replace-Exact $c '		Controls.Add(value6);' '		Controls.Add(holdDelayLabel);
		Controls.Add(overlayHotkeyHoldNumeric);
		Controls.Add(closeDelayLabel);
		Controls.Add(overlayCloseDelayNumeric);
		Controls.Add(value6);' 'ajout des contrôles à la fenêtre'

$c = Replace-Exact $c '			Top = 511,' '			Top = 575,' 'position du bouton Enregistrer'
$c = Replace-Exact $c '			Top = 511,' '			Top = 575,' 'position du bouton Fermer'

$c = Replace-Exact $c '				vJoyButtonNumeric.Value = Math.Max(1, Math.Min(32, Convert.ToInt32(registryKey.GetValue("OverlayVJoyButton", 1))));' '				vJoyButtonNumeric.Value = Math.Max(1, Math.Min(32, Convert.ToInt32(registryKey.GetValue("OverlayVJoyButton", 1))));
				overlayHotkeyHoldNumeric.Value = Math.Max(100, Math.Min(2000, Convert.ToInt32(registryKey.GetValue("OverlayHotkeyHoldMilliseconds", 1000))));
				overlayCloseDelayNumeric.Value = Math.Max(100, Math.Min(2000, Convert.ToInt32(registryKey.GetValue("OverlayCloseDelayMilliseconds", 1000))));' 'chargement des délais'

$c = Replace-Exact $c '				registryKey.SetValue("OverlayVJoyButton", (int)vJoyButtonNumeric.Value, RegistryValueKind.DWord);' '				registryKey.SetValue("OverlayVJoyButton", (int)vJoyButtonNumeric.Value, RegistryValueKind.DWord);
				registryKey.SetValue("OverlayHotkeyHoldMilliseconds", (int)overlayHotkeyHoldNumeric.Value, RegistryValueKind.DWord);
				registryKey.SetValue("OverlayCloseDelayMilliseconds", (int)overlayCloseDelayNumeric.Value, RegistryValueKind.DWord);' 'enregistrement des délais'

Set-Content -LiteralPath $config -Value $c -NoNewline -Encoding UTF8
Write-Host "Délais ALT+ENTER configurables ajoutés (100 à 2000 ms, défaut 1000 ms)."
