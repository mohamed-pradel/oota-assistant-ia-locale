# Améliorations du 09/12/2026 : un test par changement. Sans IA.
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
. (Join-Path $projet 'assistant.ps1')

Describe 'Améliorations du 09/12/2026' {
    function Avec-Appdata([scriptblock]$code) {
        $la = Join-Path $TestDrive ('la' + [guid]::NewGuid().ToString('N').Substring(0, 6)); New-Item -ItemType Directory -Force $la | Out-Null
        $ancien = $env:LOCALAPPDATA; $env:LOCALAPPDATA = $la
        try { & $code $la } finally { $env:LOCALAPPDATA = $ancien }
    }
    It 'Sans-Accents : mêmes résultats qu''avant (accents, cédille, minuscules, texte vide)' {
        Sans-Accents 'Éléphant À Çà ÿ œuf Noël' | Should Be 'elephant a ca y œuf noel'
        Sans-Accents '' | Should Be ''
        $ancien = { param($t) (($t.Normalize([Text.NormalizationForm]::FormD).ToCharArray() | Where-Object { [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne 'NonSpacingMark' }) -join '').ToLower() }
        foreach ($s in 'Crée un dossier « Été 2026 »', 'DÉSINSTALLE Firefox', 'ça marche très bien à Noël') { Sans-Accents $s | Should Be (& $ancien $s) }
    }
    It 'Noter-Panne écrit une ligne datée dans pannes.log' {
        Avec-Appdata { param($la)
            Noter-Panne 'Essai' "ligne 1`r`nligne 2"
            $c = Get-Content (Join-Path $la 'oOTA\pannes.log') -Raw -Encoding UTF8
            $c | Should Match '^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d Essai : ligne 1 ligne 2'
        }
    }
    It 'Noter-Panne garde son journal court' {
        Avec-Appdata { param($la)
            $f = Join-Path $la 'oOTA\pannes.log'; New-Item -ItemType Directory -Force (Split-Path $f) | Out-Null
            [IO.File]::WriteAllText($f, ((1..8000 | ForEach-Object { "ancienne ligne numéro $_ de remplissage pour grossir le fichier" }) -join "`r`n"))
            Noter-Panne 'Nouvelle' 'x'
            (Get-Item $f).Length | Should BeLessThan 100KB
            (Get-Content $f -Tail 1 -Encoding UTF8) | Should Match 'Nouvelle : x'
        }
    }
    It 'Ecrire-Fichier-Sur : crée, remplace, ne laisse aucun .tmp, respecte le BOM demandé' {
        $f = Join-Path $TestDrive 'etat.json'
        Ecrire-Fichier-Sur $f '{"a":1}' $false
        Ecrire-Fichier-Sur $f '{"a":2,"é":"x"}' $true
        [IO.File]::ReadAllBytes($f)[0..2] -join ',' | Should Be '239,187,191'
        [IO.File]::ReadAllText($f, [Text.Encoding]::UTF8) | Should Match '"a":2'
        @(Get-ChildItem $TestDrive -Filter 'etat.json*.tmp').Count | Should Be 0
    }
    It 'Ecrire-Fichier-Sur : échec (dossier absent) = erreur, ancien fichier intact' {
        $f = Join-Path $TestDrive 'garde.json'; [IO.File]::WriteAllText($f, 'ancien')
        { Ecrire-Fichier-Sur (Join-Path $TestDrive 'absent\x.json') 'nouveau' $false } | Should Throw
        [IO.File]::ReadAllText($f) | Should Be 'ancien'
    }
    It 'Sauver-Conversation : une écriture impossible laisse une trace dans pannes.log' {
        Avec-Appdata { param($la)
            $fichierConversation = Join-Path $TestDrive 'dossier-absent\conv.json'
            Sauver-Conversation
            (Get-Content (Join-Path $la 'oOTA\pannes.log') -Raw -Encoding UTF8) | Should Match 'Sauver-Conversation'
        }
    }
    It 'Noter-Recette : un recettes.json illisible n''est pas écrasé' {
        Avec-Appdata { param($la)
            $fichierRecettes = Join-Path $TestDrive 'recettes-cassees.json'; [IO.File]::WriteAllText($fichierRecettes, '[{"demande":"vieille", "mots":["vieille"], "commandes":["a"]')
            $avant = [IO.File]::ReadAllText($fichierRecettes)
            Noter-Recette 'ouvre la calculatrice' @('shell|calc.exe|ok') 'Voilà, la calculatrice est ouverte.'
            [IO.File]::ReadAllText($fichierRecettes) | Should Be $avant
            (Get-Content (Join-Path $la 'oOTA\pannes.log') -Raw -Encoding UTF8) | Should Match 'recettes.json illisible'
        }
    }
    It 'Noter-Recette : un fichier sain reçoit la nouvelle recette en gardant les anciennes' {
        $fichierRecettes = Join-Path $TestDrive 'recettes-saines.json'
        [IO.File]::WriteAllText($fichierRecettes, '[{"demande":"vieille","mots":["vieille"],"commandes":["a"],"date":"2026-01-01 00:00","fois":1}]')
        Noter-Recette 'ouvre la calculatrice' @('shell|calc.exe|ok') 'Voilà, la calculatrice est ouverte.'
        $r = [IO.File]::ReadAllText($fichierRecettes) | ConvertFrom-Json   # pas de @() : PS 5.1 emboîterait le tableau
        $r.Count | Should Be 2
        $r[0].demande | Should Be 'vieille'
        $r[1].commandes -contains 'calc.exe' | Should Be $true
    }
    It 'ecrire-document -SansOuvrir : le .docx n''est pas ouvert ni verrouillé' {
        $src = Join-Path $TestDrive 'u.txt'; Set-Content $src 'Bonjour' -Encoding UTF8
        $d = Join-Path $TestDrive 'docs2'
        & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $projet 'outils\ecrire-document.ps1') -Fichier $src -Titre Verrou -Dossier $d -Format docx -SansOuvrir | Out-Null
        $docx = Get-ChildItem $d -Filter *.docx | Select-Object -First 1
        $fs = [IO.File]::Open($docx.FullName, 'Open', 'ReadWrite', 'None'); $fs.Close()
        Get-Content (Join-Path $projet 'tests\revue-nuit.Tests.ps1') -Raw | Should Match 'docx -SansOuvrir'
    }
}