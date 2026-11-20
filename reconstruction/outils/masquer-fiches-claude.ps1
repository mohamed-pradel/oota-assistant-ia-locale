# Masque, pour Goose SEULEMENT, les fiches (skills) de Claude rangées dans C:\Users\<utilisateur>\.claude\skills.
# 15/11/2026 : Goose 1.58 lit aussi ce dossier (aucun réglage pour l'en empêcher, vu dans son code : crates/goose/src/skills/mod.rs).
# Résultat : ~9 800 caractères (~2 800 tokens) de fiches en anglais dans CHAQUE demande, et le 4B qui appelait « google-workspace »
# comme un outil (banc du 15/11, test météo). Goose garde la PREMIÈRE fiche d'un nom donné : une fiche « écran » du même nom,
# toute courte, lue avant celle de Claude, prend sa place.
# 20/11/2026 (problème n°123) : Goose lit d'abord les fiches « du dossier où il démarre » (<dossier>\.goose\skills, puis
# <dossier>\.claude\skills…), ensuite son dossier de config (%APPDATA%\Block\goose\config\skills). oOTA le lance depuis
# C:\Users\<utilisateur> : ~\.claude\skills y devient une fiche « du dossier » et passait AVANT les écrans de la config. Les écrans sont
# donc écrits aux deux endroits : ~\.goose\skills (Goose lancé depuis le dossier de l'utilisateur) et la config (lancé ailleurs).
# Les fiches de Claude ne sont pas modifiées. Sans risque à relancer (crée les écrans manquants, retire ceux qui ne servent plus).
$claude = Join-Path $env:USERPROFILE '.claude\skills'
$dossiersEcrans = @((Join-Path $env:USERPROFILE '.goose\skills'), (Join-Path $env:APPDATA 'Block\goose\config\skills'))
$oota = Join-Path $env:USERPROFILE '.agents\skills'
$noms = @()
if (Test-Path $claude) {
    foreach ($f in Get-ChildItem $claude -Recurse -Filter SKILL.md -File -ErrorAction SilentlyContinue) {
        $tete = (Get-Content $f.FullName -TotalCount 15 -Encoding UTF8) -join "`n"
        if ($tete -match '(?m)^name:\s*"?([A-Za-z0-9_.:-]+)"?\s*$') { $noms += $Matches[1] }
    }
}
$noms = @($noms | Select-Object -Unique | Where-Object { -not (Test-Path (Join-Path $oota "$_\SKILL.md")) })   # jamais masquer une fiche d'oOTA
$crees = 0; $retires = 0
foreach ($ecrans in $dossiersEcrans) {
    if ($noms.Count) { New-Item -ItemType Directory -Force $ecrans | Out-Null }
    foreach ($n in $noms) {
        $d = Join-Path $ecrans $n
        $fichier = Join-Path $d 'SKILL.md'
        $texte = "---`nname: $n`ndescription: (Claude seulement)`nmetadata:`n  ecran-oota: oui`n---`nCette fiche sert à Claude, pas à toi. Ne la suis pas : utilise tes fiches en français et tes outils.`n"
        if (-not (Test-Path $fichier) -or [IO.File]::ReadAllText($fichier) -ne $texte) {
            New-Item -ItemType Directory -Force $d | Out-Null
            [IO.File]::WriteAllText($fichier, $texte, (New-Object Text.UTF8Encoding $false)); $crees++
        }
    }
    # Écrans devenus inutiles (fiche de Claude disparue) : on retire seulement ceux que ce script a faits
    foreach ($d in Get-ChildItem $ecrans -Directory -ErrorAction SilentlyContinue) {
        $f = Join-Path $d.FullName 'SKILL.md'
        if ((Test-Path $f) -and ([IO.File]::ReadAllText($f) -match 'ecran-oota: oui') -and $noms -notcontains $d.Name) { Remove-Item $d.FullName -Recurse -Force -Confirm:$false; $retires++ }
    }
}
Write-Output "Fiches de Claude masquées pour Goose : $($noms.Count) ($crees écrite(s), $retires retirée(s)). Dossiers : $($dossiersEcrans -join ' ; ')"
