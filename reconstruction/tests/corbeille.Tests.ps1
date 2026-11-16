# Tests unitaires de outils\corbeille.ps1 (chargé avant CHAQUE commande de Goose) et de outils\restaurer-fichier.ps1.
# Chaque test lance un vrai PowerShell comme le lanceur d'oOTA : -Command ". 'corbeille.ps1'; <commande de Goose>".
# Tout se passe dans un dossier de test (TestDrive) ; LOCALAPPDATA est redirigé : le vrai journal n'est pas touché.
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$corbeille = Join-Path $projet 'outils\corbeille.ps1'
$restaurer = Join-Path $projet 'outils\restaurer-fichier.ps1'

function Lancer-CommeGoose([string]$commande, [string]$dossier) {
    # Goose échappe les guillemets de sa commande : " -> \"
    $cmd = $commande -replace '"', '\"'
    $la = Join-Path $TestDrive 'la'; New-Item -ItemType Directory -Force (Join-Path $la 'oOTA') | Out-Null
    $o = Join-Path $TestDrive 'sortie.txt'; $e = Join-Path $TestDrive 'erreurs.txt'
    $ancien = $env:LOCALAPPDATA; $env:LOCALAPPDATA = $la
    try {
        $p = Start-Process powershell -ArgumentList "-NoProfile -NonInteractive -Command `". '$corbeille'; $cmd`"" -WorkingDirectory $dossier -NoNewWindow -Wait -PassThru -RedirectStandardOutput $o -RedirectStandardError $e
    } finally { $env:LOCALAPPDATA = $ancien }
    [pscustomobject]@{ code = $p.ExitCode; sortie = (Get-Content $o -Raw -Encoding UTF8) + (Get-Content $e -Raw -Encoding UTF8) }
}
function Journal { @(Get-Content (Join-Path $TestDrive 'la\oOTA\commandes-goose.jsonl') -Encoding UTF8 -ErrorAction SilentlyContinue | ForEach-Object { $_ | ConvertFrom-Json }) }

Describe 'Garde-fous : commandes refusées avant de tourner' {
    $d = Join-Path $TestDrive 'travail'; New-Item -ItemType Directory -Force $d | Out-Null
    It 'lancer installer.ps1 d''oOTA (il arrête Ollama)' {
        $r = Lancer-CommeGoose "& 'C:\Users\x\Desktop\All projects\Assistant oOTA\installer.ps1'" $d
        $r.code | Should Be 1; $r.sortie | Should Match 'REFUSÉ par oOTA'
    }
    # Commandes inoffensives même si le garde-fou était cassé (16/11 : un essai de casse a vraiment arrêté Ollama) :
    # -WhatIf ne fait rien, et git écrit dans un fichier de test au lieu de la config de l'utilisateur.
    It 'arrêter Ollama' { (Lancer-CommeGoose 'Stop-Process -Name ollama -WhatIf' $d).sortie | Should Match 'REFUSÉ' }
    It 'couper la vérification des certificats de git' { (Lancer-CommeGoose "git config --file '$TestDrive\gitconfig-test' http.sslverify false" $d).sortie | Should Match 'REFUSÉ' }
    It 'New-Item -Force sur un fichier qui existe (il le viderait)' {
        Set-Content (Join-Path $d 'composer.json') '{"a":1}'
        (Lancer-CommeGoose 'New-Item composer.json -ItemType File -Force' $d).sortie | Should Match 'REFUSÉ'
        Get-Content (Join-Path $d 'composer.json') | Should Be '{"a":1}'
    }
    It 'New-Item -Force sur un dossier : permis' {
        $r = Lancer-CommeGoose 'New-Item nouveau -ItemType Directory -Force | Out-Null; ''fait''' $d
        $r.code | Should Be 0; Test-Path (Join-Path $d 'nouveau') | Should Be $true
    }
    It 'une commande refusée est notée dans le journal' { (Journal | Where-Object refuse).Count | Should BeGreaterThan 0 }
}

Describe 'Journal des commandes et copie avant modification (idée n°15)' {
    $d = Join-Path $TestDrive 'copies'; New-Item -ItemType Directory -Force $d | Out-Null
    Set-Content (Join-Path $d 'a.txt') 'ancien A'; Set-Content (Join-Path $d 'b.txt') 'ancien B'
    $r = Lancer-CommeGoose "Set-Content a.txt 'NOUVEAU'; Get-Content b.txt 2>`$null | Out-Null" $d
    $ligne = (Journal)[-1]
    It 'la commande est notée, lisible (sans \")' { $ligne.commande | Should Be "Set-Content a.txt 'NOUVEAU'; Get-Content b.txt 2>`$null | Out-Null" }
    It 'le fichier modifié a une copie de son ancien contenu' {
        $c = @($ligne.copies | Where-Object { $_.fichier -like '*a.txt' })
        $c.Count | Should Be 1
        Get-Content $c[0].copie | Should Be 'ancien A'
    }
    It 'un fichier seulement lu n''est pas copié' { @($ligne.copies | Where-Object { $_.fichier -like '*b.txt' }).Count | Should Be 0 }
    It 'la commande a bien tourné' { Get-Content (Join-Path $d 'a.txt') | Should Be 'NOUVEAU' }
    It 'restaurer-fichier.ps1 remet l''ancien contenu (et garde la version actuelle)' {
        $ancien = $env:LOCALAPPDATA; $env:LOCALAPPDATA = Join-Path $TestDrive 'la'
        try { $s = & $restaurer -Fichier (Join-Path $d 'a.txt') | Out-String } finally { $env:LOCALAPPDATA = $ancien }
        $s | Should Match 'RESTAURÉ'
        Get-Content (Join-Path $d 'a.txt') | Should Be 'ancien A'
        @(Get-ChildItem (Join-Path $TestDrive 'la\oOTA\avant-goose') -Recurse -Filter '*actuel-avant-restauration_a.txt').Count | Should Be 1
    }
    It '« > fichier » est aussi copié avant' {
        Lancer-CommeGoose "'x' > b.txt" $d | Out-Null
        @((Journal)[-1].copies).Count | Should Be 1
    }
}

Describe 'powershell -Command imbriqué (idée n°47)' {
    $d = Join-Path $TestDrive 'imbrique'; New-Item -ItemType Directory -Force $d | Out-Null
    It 'les variables $ ne sont plus vidées : la commande donne le bon résultat' {
        $r = Lancer-CommeGoose 'powershell -NoProfile -Command "$v = 21; $v * 2"' $d
        $r.code | Should Be 0; $r.sortie | Should Match '(?m)^42\s*$'; $r.sortie | Should Match 'déjà dans PowerShell'
    }
    It 'une vraie erreur reste une erreur (code 1)' { (Lancer-CommeGoose 'powershell -Command "$x = 1/0"' $d).code | Should Be 1 }
    It 'powershell -File (les fiches) n''est pas touché' {
        $s = Join-Path $d 'script.ps1'; Set-Content $s "'depuis le script'"
        $r = Lancer-CommeGoose "powershell -NoProfile -ExecutionPolicy Bypass -File `"$s`"" $d
        $r.sortie | Should Match 'depuis le script'; $r.sortie | Should Not Match 'déjà dans PowerShell'
    }
    It 'sans $ dans la commande intérieure : pas de changement' { (Lancer-CommeGoose 'powershell -Command "Get-Date -Year 2000 -Format yyyy"' $d).sortie | Should Not Match 'déjà dans PowerShell' }
}

Describe 'Remove-Item passe par la corbeille' {
    It 'dans le dossier temporaire, la suppression est réelle (pas de corbeille)' {
        $d = Join-Path $TestDrive 'suppr'; New-Item -ItemType Directory -Force $d | Out-Null; Set-Content (Join-Path $d 'x.txt') 'x'
        Lancer-CommeGoose 'Remove-Item x.txt' $d | Out-Null
        Test-Path (Join-Path $d 'x.txt') | Should Be $false
    }
}
