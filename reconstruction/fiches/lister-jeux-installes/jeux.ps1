# Liste les jeux installés : Steam (toutes les bibliothèques), Epic Games, Xbox / Microsoft Store
$jeux = @()
$steam = (Get-ItemProperty HKCU:\Software\Valve\Steam -ErrorAction SilentlyContinue).SteamPath
if ($steam) {
    $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
    $libs = @($steam)
    if (Test-Path $vdf) {
        $libs += Select-String -Path $vdf -Pattern '"path"' | ForEach-Object { ($_.Line -split '"')[3] -replace '\\\\', '\' }
    }
    foreach ($l in ($libs | Sort-Object -Unique)) {
        Get-ChildItem (Join-Path $l 'steamapps\appmanifest_*.acf') -ErrorAction SilentlyContinue | ForEach-Object {
            $n = ((Select-String -Path $_.FullName -Pattern '"name"').Line -split '"')[3]
            if ($n -and $n -notmatch 'Redistributable') { $jeux += [pscustomobject]@{ Plateforme = 'Steam'; Jeu = $n } }
        }
    }
}
Get-ChildItem 'C:\ProgramData\Epic\EpicGamesLauncher\Data\Manifests\*.item' -ErrorAction SilentlyContinue | ForEach-Object {
    $j = Get-Content $_.FullName -Raw | ConvertFrom-Json
    $jeux += [pscustomobject]@{ Plateforme = 'Epic Games'; Jeu = $j.DisplayName }
}
Get-AppxPackage | Where-Object { $_.InstallLocation -and (Test-Path (Join-Path $_.InstallLocation 'MicrosoftGame.config')) } | ForEach-Object {
    $jeux += [pscustomobject]@{ Plateforme = 'Xbox'; Jeu = $_.Name }
}
$jeux = $jeux | Sort-Object Plateforme, Jeu -Unique
$jeux | Format-Table -AutoSize | Out-String
"Total : $($jeux.Count) jeu(x)"
