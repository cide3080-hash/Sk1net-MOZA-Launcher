# Remove the legacy automatic EXE launch/stop section from the configurator and launcher.
$ErrorActionPreference = 'Stop'
$config = 'source/Sk1net Moza Launcher Config/Sk1netOverlayLauncherConfig/ConfigForm.cs'
$launcher = 'source/Sk1net Moza Launcher/Sk1netOverlayLauncher/LauncherForm.cs'

$c = Get-Content -LiteralPath $config -Raw
$c = $c.Replace('ClientSize = new Size(900, 850);', 'ClientSize = new Size(900, 550);')
$c = $c.Replace('Controls.Add(value2);', '')
$c = $c.Replace('Controls.Add(executableList);', '')
$c = $c.Replace('Controls.Add(button3);', '')
$c = $c.Replace('Controls.Add(button4);', '')

$replacements = @{
    'Top = 416, Width = 860' = 'Top = 112, Width = 860'
    'Top = 445, Width = 420' = 'Top = 141, Width = 420'
    'Top = 594, Width = 100' = 'Top = 290, Width = 100'
    'Top = 645,' = 'Top = 341,'
    'Top = 674,' = 'Top = 370,'
    'Top = 704,' = 'Top = 400,'
    'Top = 701,' = 'Top = 397,'
    'Top = 474,' = 'Top = 397,'
    'Top = 742,' = 'Top = 438,'
    'Top = 739,' = 'Top = 435,'
    'Top = 775,' = 'Top = 471,'
    'Top = 815,' = 'Top = 511,'
}
foreach ($old in $replacements.Keys) { $c = $c.Replace($old, $replacements[$old]) }

$c = [regex]::Replace($c, '(?m)^\s*string\[\] array = registryKey\.GetValue\("ExecutablePaths".*?\r?\n\s*string\[\] array2 = registryKey\.GetValue\("HiddenExecutablePaths".*?\r?\n', '')
$c = [regex]::Replace($c, '(?s)\s*HashSet<string> hashSet = new HashSet<string>\(StringComparer\.OrdinalIgnoreCase\);.*?\s*LoadActionPaths\(registryKey, "StartupActions", startupActionsList\);', "`r`n`t`t`tLoadActionPaths(registryKey, ""StartupActions"", startupActionsList);")
$c = [regex]::Replace($c, '(?s)\s*List<string> list = new List<string>\(\);\s*List<string> list2 = new List<string>\(\);\s*foreach \(ListViewItem item in executableList\.Items\).*?\s*try\s*\{', "`r`n`t`ttry`r`n`t`t{")
$c = $c.Replace('registryKey.SetValue("ExecutablePaths", list.ToArray(), RegistryValueKind.MultiString);', 'registryKey.DeleteValue("ExecutablePaths", throwOnMissingValue: false);')
$c = $c.Replace('registryKey.SetValue("HiddenExecutablePaths", list2.ToArray(), RegistryValueKind.MultiString);', 'registryKey.DeleteValue("HiddenExecutablePaths", throwOnMissingValue: false);')
$c = $c.Replace('MessageBox.Show(list.Count + " EXE automatique(s), " + startupActionsList.Items.Count + " action(s) au demarrage et " + shutdownActionsList.Items.Count + " a l''extinction enregistres.", "Configuration enregistree", MessageBoxButtons.OK, MessageBoxIcon.Asterisk);', 'MessageBox.Show(startupActionsList.Items.Count + " action(s) au demarrage et " + shutdownActionsList.Items.Count + " a l''extinction enregistrees.", "Configuration enregistree", MessageBoxButtons.OK, MessageBoxIcon.Asterisk);')
Set-Content -LiteralPath $config -Value $c -NoNewline -Encoding UTF8

$l = Get-Content -LiteralPath $launcher -Raw
$l = [regex]::Replace($l, '(?m)^\s*StartConfiguredExecutables\(\);\s*\r?\n', '')
$l = [regex]::Replace($l, '(?m)^\s*StopConfiguredExecutablesGracefully\(\);\s*\r?\n', '')
Set-Content -LiteralPath $launcher -Value $l -NoNewline -Encoding UTF8

if ($l -match '(?m)^\s*(StartConfiguredExecutables|StopConfiguredExecutablesGracefully)\(\);') {
    throw 'Les appels de lancement/fermeture automatique des EXE sont encore présents.'
}
if ($c -match 'Controls\.Add\((value2|executableList|button3|button4)\);') {
    throw 'La rubrique EXE automatique est encore visible dans le configurateur.'
}
Write-Host 'Rubrique EXE automatique supprimée; démarrage/fermeture automatiques désactivés.'
