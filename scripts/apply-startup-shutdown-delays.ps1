$ErrorActionPreference = "Stop"
$root = $env:GITHUB_WORKSPACE
$launcherRoot = Join-Path $root "source/Sk1net Moza Launcher"
$configRoot = Join-Path $root "source/Sk1net Moza Launcher Config"
$launcherForm = Join-Path $launcherRoot "Sk1netOverlayLauncher/LauncherForm.cs"
$configForm = Join-Path $configRoot "Sk1netOverlayLauncherConfig/ConfigForm.cs"
if (!(Test-Path $launcherForm)) { throw "LauncherForm.cs introuvable." }
if (!(Test-Path $configForm)) { throw "ConfigForm.cs introuvable." }

$s = Get-Content -LiteralPath $launcherForm -Raw
if (!$s.Contains("configuredActionSequence")) {
  $field = ([char]9) + "private bool vJoyWasPressed;"
  if (!$s.Contains($field)) { throw "Point d'insertion configuredActionSequence introuvable." }
  $s = $s.Replace($field, $field + [Environment]::NewLine + [Environment]::NewLine + ([char]9) + "private int configuredActionSequence;")
}
$signature = "private void RunConfiguredActions(string valueName)"
$start = $s.IndexOf($signature)
if ($start -lt 0) { throw "Méthode RunConfiguredActions introuvable." }
$open = $s.IndexOf("{", $start)
if ($open -lt 0) { throw "Début de RunConfiguredActions introuvable." }
$depth = 0
$end = -1
for ($i = $open; $i -lt $s.Length; $i++) {
  if ($s[$i] -eq '{') { $depth++ }
  elseif ($s[$i] -eq '}') {
    $depth--
    if ($depth -eq 0) { $end = $i + 1; break }
  }
}
if ($end -lt 0) { throw "Fin de RunConfiguredActions introuvable." }

$newMethod = @'
	private void RunConfiguredActions(string valueName)
	{
		try
		{
			string[] paths;
			string[] delays;
			string delaysName = valueName == "StartupActions" ? "StartupActionDelays" : "ShutdownActionDelays";
			using (RegistryKey key = Registry.CurrentUser.OpenSubKey("Software\\Sk1netOverlayLauncher", false))
			{
				if (key == null || !(key.GetValue(valueName, new string[0], RegistryValueOptions.DoNotExpandEnvironmentNames) is string[] configuredPaths)) return;
				paths = (string[])configuredPaths.Clone();
				delays = key.GetValue(delaysName, new string[0], RegistryValueOptions.DoNotExpandEnvironmentNames) as string[] ?? new string[0];
				delays = (string[])delays.Clone();
			}
			int sequence = Interlocked.Increment(ref configuredActionSequence);
			ThreadPool.QueueUserWorkItem(delegate
			{
				for (int i = 0; i < paths.Length; i++)
				{
					if (sequence != Interlocked.CompareExchange(ref configuredActionSequence, 0, 0)) return;
					string path = paths[i];
					if (string.IsNullOrWhiteSpace(path) || !File.Exists(path)) continue;
					double delaySeconds = 0.0;
					if (i < delays.Length) double.TryParse(delays[i], System.Globalization.NumberStyles.Number, System.Globalization.CultureInfo.InvariantCulture, out delaySeconds);
					if (delaySeconds > 0.0)
					{
						int delayMs = (int)Math.Max(0.0, Math.Min(600.0, delaySeconds) * 1000.0);
						int waited = 0;
						while (waited < delayMs && sequence == Interlocked.CompareExchange(ref configuredActionSequence, 0, 0))
						{
							int slice = Math.Min(100, delayMs - waited);
							Thread.Sleep(slice);
							waited += slice;
						}
						if (sequence != Interlocked.CompareExchange(ref configuredActionSequence, 0, 0)) return;
					}
					try
					{
						ProcessStartInfo info = new ProcessStartInfo();
						info.WorkingDirectory = Path.GetDirectoryName(path);
						if (string.Equals(Path.GetExtension(path), ".ps1", StringComparison.OrdinalIgnoreCase))
						{
							info.FileName = "powershell.exe";
							info.Arguments = "-NoProfile -ExecutionPolicy Bypass -File \"" + path + "\"";
							info.UseShellExecute = false;
						}
						else
						{
							info.FileName = path;
							info.UseShellExecute = true;
						}
						Process.Start(info);
					}
					catch { }
				}
			});
		}
		catch { }
	}
'@
$s = $s.Substring(0, $start) + $newMethod + $s.Substring($end)
Set-Content -LiteralPath $launcherForm -Value $s -NoNewline -Encoding UTF8

Push-Location $configRoot
try {
  & git apply --reject --verbose (Join-Path $root "patches/configurator-delays-order.patch")
  $mainPatchExit = $LASTEXITCODE
  Write-Host "Configurateur: code retour patch principal = $mainPatchExit"
  & git apply --reject --verbose (Join-Path $root "patches/configurator-final-hunks.patch")
  $finalPatchExit = $LASTEXITCODE
  Write-Host "Configurateur: code retour patch complémentaire = $finalPatchExit"
} finally { Pop-Location }

$launcher = Get-Content -LiteralPath $launcherForm -Raw
$config = Get-Content -LiteralPath $configForm -Raw
Write-Host "CONFIGURATOR REGISTRY LINES:"
Select-String -LiteralPath $configForm -Pattern 'StartupActions|ShutdownActions|registryKey.SetValue' | ForEach-Object { Write-Host $_.Line }
$global:LASTEXITCODE = 0
if (!$launcher.Contains("StartupActionDelays") -or !$launcher.Contains("configuredActionSequence")) {
  throw "La logique des délais individuels n'a pas été intégrée au Launcher."
}
if (!$config.Contains("StartupActionDelays") -or !$config.Contains("shutdownDelayNumeric") -or !$config.Contains("MoveSelected")) {
  throw "Les réglages des délais et de l'ordre ne sont pas présents dans le configurateur."
}
Write-Host "Délais individuels et ordre des applications restaurés."
$global:LASTEXITCODE = 0
