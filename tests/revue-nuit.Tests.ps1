# Défauts trouvés à la revue de la nuit du 08/12/2026 : un test par défaut. Sans IA.
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
. (Join-Path $projet 'assistant.ps1')

Describe 'Garde-fous de Goose (revue du 08/12/2026)' {
    function Lancer-Garde([string]$commande, [string]$demande = 'range un peu') {
        $la = Join-Path $TestDrive 'la'; New-Item -ItemType Directory -Force (Join-Path $la 'oOTA') | Out-Null
        $o = Join-Path $TestDrive 'o.txt'; $e = Join-Path $TestDrive 'e.txt'
        $anciens = $env:LOCALAPPDATA, $env:OOTA_DEMANDE, $env:OOTA_DEBUT_TACHE, $env:OOTA_PERMISSION_TEST
        $env:LOCALAPPDATA = $la; $env:OOTA_DEMANDE = $demande; $env:OOTA_DEBUT_TACHE = (Get-Date).AddMinutes(1).ToString('o'); $env:OOTA_PERMISSION_TEST = 'non'
        try { Start-Process powershell -ArgumentList "-NoProfile -NonInteractive -Command `". '$projet\outils\corbeille.ps1'; $($commande -replace '"', '\"')`"" -WorkingDirectory $TestDrive -NoNewWindow -Wait -RedirectStandardOutput $o -RedirectStandardError $e }
        finally { $env:LOCALAPPDATA, $env:OOTA_DEMANDE, $env:OOTA_DEBUT_TACHE, $env:OOTA_PERMISSION_TEST = $anciens }
        (Get-Content $o -Raw -Encoding UTF8) + (Get-Content $e -Raw -Encoding UTF8)
    }
    It 'powershell -Command imbriqué : la suppression passe encore par la permission' {
        $f = Join-Path $TestDrive 'vieux.txt'; Set-Content $f 'x'
        Lancer-Garde "powershell -Command `"`$d='$f'; Remove-Item `$d`"" | Should Match 'REFUSÉ'
        Test-Path $f | Should Be $true
    }
    It '[IO.File]::Delete et cmd /d /c del demandent la permission' {
        $f = Join-Path $TestDrive 'garde.txt'; Set-Content $f 'x'
        Lancer-Garde "[IO.File]::Delete('$f')" | Should Match 'REFUSÉ'
        Lancer-Garde "cmd /d /c del `"$f`"" | Should Match 'REFUSÉ'
        Test-Path $f | Should Be $true
    }
    It 'lancer_en_fond refuse une commande, du code en ligne et un enchaînement' {
        $outil = Join-Path $projet 'outils\lancer-en-fond.ps1'
        (& powershell -NoProfile -ExecutionPolicy Bypass -File $outil -Programme cmd -Arguments '/c rd /s /q x') -join ' ' | Should Match 'REFUS'
        (& powershell -NoProfile -ExecutionPolicy Bypass -File $outil -Programme python -Arguments '-c print(1)') -join ' ' | Should Match 'REFUS'
        (& powershell -NoProfile -ExecutionPolicy Bypass -File $outil -Programme ping -Arguments 'x & del y') -join ' ' | Should Match 'REFUS'
    }
    It 'les apostrophes typographiques des arguments d''outil restent du texte' {
        $v = "x$([char]0x2019); Write-Output INJECTE; $([char]0x2019)"
        $r = Invoke-Expression "'$([Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($v))'"
        $r | Should Be $v
        Get-Content (Join-Path $projet 'outils\mcp-pc.ps1') -Raw | Should Match 'EscapeSingleQuotedStringContent'
    }
}

Describe 'Modules (revue du 08/12/2026)' {
    It 'un long texte sans « : » n''est pas tronqué par le correcteur' {
        Est-Correction-Fautes ('corrige les fautes ' + ('nous avons bien recu votre colis hier soir ' * 5)) | Should Be $false
    }
    It 'un seul mot après « : » est corrigé, pas le presse-papiers' {
        $t = Texte-A-Corriger 'corrige : bonjours'
        $t.texte | Should Be 'bonjours'
        $t.source | Should Be 'demande'
    }
    It 'deux chemins déposés sans guillemets donnent deux fichiers' {
        $a = Join-Path $TestDrive 'a.txt'; $b = Join-Path $TestDrive 'b.txt'; Set-Content $a 1; Set-Content $b 2
        @(Fichiers-Deposes "$a $b").Count | Should Be 2
    }
}

Describe 'Outils (revue du 08/12/2026)' {
    $quand = { param($q) (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $projet 'outils\rappels.ps1') -Action analyser -Quand $q -Maintenant '2026-12-08T08:00:00') -join "`n" }
    It '« le 15 à 10h » vise le 15, « le 1er mars » le 1er mars, « dans 2 jours à 18h » 18 h' {
        & $quand 'le 15 à 10h' | Should Match '2026-12-15|15/12/2026'
        & $quand 'le 1er mars à 9h' | Should Match '2027-03-01|01/03/2027'
        & $quand 'dans 2 jours à 18h' | Should Match '10/12/2026 à 18'
    }
    It '« tous les 2 jours » n''est pas pris pour « tous les jours »' {
        & $quand 'tous les 2 jours à 9h' | Should Not Match '"repetition"\s*:\s*"jour"'
    }
    It 'deux documents de même titre : le premier n''est pas écrasé' {
        $src = Join-Path $TestDrive 't.txt'; $d = Join-Path $TestDrive 'docs'; Set-Content $src 'Bonjour' -Encoding UTF8
        1..2 | ForEach-Object { & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $projet 'outils\ecrire-document.ps1') -Fichier $src -Titre Essai -Dossier $d -Format docx -SansOuvrir | Out-Null }   # sans -SansOuvrir, Invoke-Item ouvrait Word sur le .docx : fichier verrouillé, nettoyage du TestDrive en échec
        @(Get-ChildItem $d -Filter *.docx).Count | Should Be 2
    }
}

Describe 'Un refus n''est pas un ordre (revue du 08/12/2026)' {
    It 'négation ou panne décrite : aucune commande directe' {
        foreach ($p in 'ne coupe pas le wifi', 'le wifi se coupe tout le temps', 'mon son coupe tout seul', 'surtout ne désactive pas le bluetooth', 'ne mets pas le mode sombre', 'ne baisse pas la luminosité') {
            "$p : $((Commande-Directe $p).outil)" | Should Be "$p : "
        }
        Commande-Directe 'coupe le wifi' | Should Not BeNullOrEmpty
    }
    It 'dire de ne pas fermer ne ferme pas oOTA' {
        foreach ($p in 'il ne faut surtout pas fermer la fenêtre', 'je ne veux pas quitter la conversation', 'comment fermer la session sur linux') { Est-Au-Revoir $p | Should Be $false }
        Est-Au-Revoir 'ferme la session' | Should Be $true
        Est-Au-Revoir "c'est pas grave, au revoir" | Should Be $true
    }
    It '« ok annule » ne vaut pas accord' {
        Mock Derniere-Question-Oota { [pscustomobject]@{ texte = 'Je désinstalle VLC ?'; source = 'pc' } }
        foreach ($p in 'ok annule', 'ok attends', 'ok laisse tomber', 'ok stop') { Reponse-Acceptee $p | Should BeNullOrEmpty }
    }
}