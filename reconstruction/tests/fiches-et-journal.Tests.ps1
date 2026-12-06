# Fiches de procédure (~\.agents\skills) et journal des échecs (amelioration\commun.ps1), SANS IA (16/11/2026).
# Les fiches sont HORS du dossier du projet : sans ce test, une fiche cassée (nom, script absent, faute de syntaxe) ne se voyait
# qu'au moment où Goose la suivait.
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$fiches = Join-Path $env:USERPROFILE '.agents\skills'

Describe 'Fiches de procédure : chacune est complète et ses scripts existent' {
    $liste = @(Get-ChildItem $fiches -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'SKILL.md') })
    It 'au moins 25 fiches' { $liste.Count | Should BeGreaterThan 24 }
    foreach ($f in $liste) {
        It "$($f.Name) : en-tête name = nom du dossier, description courte, chemins cités présents" {
            $t = [IO.File]::ReadAllText((Join-Path $f.FullName 'SKILL.md'), [Text.Encoding]::UTF8)
            $t | Should Match '(?s)^---\s*\r?\n.*?\r?\n---'
            ([regex]::Match($t, '(?m)^name:\s*(.+?)\s*$').Groups[1].Value) | Should Be $f.Name
            $desc = [regex]::Match($t, '(?m)^description:\s*(.+?)\s*$').Groups[1].Value
            $desc | Should Not BeNullOrEmpty
            $desc.Length | Should BeLessThan 260   # idée n°43 : descriptions courtes (lues par Goose à chaque demande)
            # chaque script cité par son chemin complet doit exister (sinon Goose suit une fiche qui mène nulle part)
            foreach ($m in [regex]::Matches($t, '(?i)[A-Z]:\\[^"\r\n<>|*?]+?\.(ps1|py|cmd)\b')) {
                if ($m.Value -match '<|\{|\.\.\.|(?i)\\chemin\\|exemple') { continue }   # chemins d'exemple (« C:\chemin\complet\script.ps1 »)
                $m.Value | Should Exist
            }
        }
        foreach ($s in Get-ChildItem $f.FullName -Filter '*.ps1' -File) {
            It "$($f.Name)\$($s.Name) : pas de faute de syntaxe" {
                $e = $null; [void][Management.Automation.Language.Parser]::ParseFile($s.FullName, [ref]$null, [ref]$e); @($e).Count | Should Be 0
            }
        }
    }
    It 'chaque fiche citée par outils.json existe' {
        $outils = ([IO.File]::ReadAllText((Join-Path $projet 'outils.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json).outils
        foreach ($o in $outils) { if ($o.fiche) { Join-Path $fiches "$($o.fiche)\SKILL.md" | Should Exist } }
    }
    It 'chaque fiche citée par le banc d''essai existe' {
        $b = [IO.File]::ReadAllText((Join-Path $projet 'amelioration\banc-essai.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json
        foreach ($t in @($b.aiguillage) + @($b.goose)) { if ($t.fiche -and $t.fiche -ne 'aucune') { Join-Path $fiches "$($t.fiche)\SKILL.md" | Should Exist } }
    }
}

Describe 'Journal des échecs : repérage des incidents dans une session de Goose (Get-Demandes)' {
    . (Join-Path $projet 'amelioration\commun.ps1')
    function E($genre, $outil = $null, $texte = '', $args_ = '', [switch]$Erreur, [switch]$Inexistant) {
        [pscustomobject]@{ genre = $genre; outil = $outil; args = $args_; texte = $texte; erreur = [bool]$Erreur; inexistant = [bool]$Inexistant }
    }
    It 'session sans problème -> aucun incident' {
        $d = @(Get-Demandes ([pscustomobject]@{ Evenements = @((E 'utilisateur' -texte 'combien de jeux ?'), (E 'appel' 'shell' -args_ 'x'), (E 'resultat' 'shell' '2'), (E 'assistant' -texte 'Tu as 2 jeux installés sur ton ordinateur.')) }))
        $d.Count | Should Be 1; @($d[0].incidents).Count | Should Be 0
    }
    It 'outil inexistant, boucle et pas de réponse finale sont repérés' {
        $ev = @((E 'utilisateur' -texte 'jeux ?'), (E 'appel' 'lister-jeux' -args_ 'a'), (E 'resultat' 'lister-jeux' "Tool 'x' is not available" -Inexistant)) + @(1..3 | ForEach-Object { E 'appel' 'shell' -args_ 'meme' })
        $types = @((Get-Demandes ([pscustomobject]@{ Evenements = $ev }))[0].incidents | ForEach-Object type)
        $types -contains 'outil inexistant' | Should Be $true
        $types -contains 'boucle (même appel x3)' | Should Be $true
        $types -contains 'pas de réponse finale' | Should Be $true
    }
    It 'refus « je ne peux pas » et mauvaise identité' {
        $types = @((Get-Demandes ([pscustomobject]@{ Evenements = @((E 'utilisateur' -texte 'qui es-tu ?'), (E 'assistant' -texte "Je suis Claude, je ne peux pas t'aider.")) }))[0].incidents | ForEach-Object type)
        $types -contains 'mauvaise identité' | Should Be $true; ($types -match 'refus').Count | Should BeGreaterThan 0
    }
    It 'l''utilisateur qui corrige est compté sur la demande d''AVANT' {
        $d = @(Get-Demandes ([pscustomobject]@{ Evenements = @((E 'utilisateur' -texte 'jeux ?'), (E 'assistant' -texte 'Tu as 40 jeux.'), (E 'utilisateur' -texte "c'est faux, j'en ai 2"), (E 'assistant' -texte 'Pardon.')) }))
        @($d[0].incidents | ForEach-Object type) -contains 'utilisateur mécontent' | Should Be $true
    }
    It 'réponse en anglais repérée, réponse en français non' {
        Test-PasFrancais 'You can find the file in your folder and the program is ready to use with this command and that option.' | Should Be $true
        Test-PasFrancais 'Le fichier est dans ton dossier et le programme est prêt pour une utilisation avec cette commande.' | Should Be $false
    }
}

Describe 'Outillage du projet : série de tests et copie reconstruction\ (revue du 20/11/2026)' {
    It 'chaque série de tests écrit ses résultats Pester dans un fichier à elle (deux sessions en même temps)' {
        $t = [IO.File]::ReadAllText((Join-Path $ici 'lancer-tests.ps1'), [Text.Encoding]::UTF8)
        $t | Should Match 'oota_pester_\$\(\$f\.BaseName\)_\$PID\.json'
        $t | Should Match 'Remove-Item \$res -ErrorAction SilentlyContinue\s*\r?\n\s*\$code ='
    }
    It 'la sauvegarde rafraîchit dans reconstruction\ l''installeur et tous les scripts des outils (pas seulement les .ps1)' {
        $t = [IO.File]::ReadAllText((Join-Path $projet 'amelioration\sauvegarde.ps1'), [Text.Encoding]::UTF8)
        foreach ($n in 'installer.ps1', 'Installer-oOTA.cmd', 'shell-utf8.cs', 'assistant.ps1') { $t | Should Match ([regex]::Escape("'$n'")) }
        $t | Should Match ([regex]::Escape("'modules\*'"))   # 28/11 (refonte) : assistant.ps1 charge modules\*.ps1, sans eux la copie ne démarre pas
        $ligne = ($t -split "`n" | Where-Object { $_ -match "outils\\\*'\) -File -Include" }) -join ''
        foreach ($ext in @(Get-ChildItem (Join-Path $projet 'outils') -File | ForEach-Object { $_.Extension.ToLower() } | Select-Object -Unique)) {
            $ligne | Should Match ([regex]::Escape("'*$ext'"))
        }
    }
}

Describe 'Fiches de Claude cachées à Goose (problème n°123, 20/11/2026)' {
    # Goose lit aussi ~\.claude\skills (fiches en anglais de Claude, ~2 000 tokens). oOTA le lance depuis C:\Users\<utilisateur> :
    # ce dossier devient alors celui « du projet », lu AVANT la config de Goose. Les écrans doivent donc aussi être dans ~\.goose\skills.
    It 'masquer-fiches-claude.ps1 écrit les écrans dans ~\.goose\skills ET dans la config de Goose, et retire ceux qui ne servent plus' {
        $bac = Join-Path $env:TEMP "oota_test_ecrans_$PID"; Remove-Item $bac -Recurse -Force -ErrorAction SilentlyContinue
        $profil = Join-Path $bac 'profil'; $appdata = Join-Path $bac 'appdata'
        foreach ($n in 'fiche-a', 'fiche-b') {
            New-Item -ItemType Directory -Force "$profil\.claude\skills\synced\xyz\$n" | Out-Null
            [IO.File]::WriteAllText("$profil\.claude\skills\synced\xyz\$n\SKILL.md", "---`nname: $n`ndescription: Use this skill whenever...`n---`ntexte`n")
        }
        New-Item -ItemType Directory -Force "$profil\.agents\skills\fiche-b" | Out-Null   # une fiche d'oOTA du même nom : jamais masquée
        [IO.File]::WriteAllText("$profil\.agents\skills\fiche-b\SKILL.md", "---`nname: fiche-b`ndescription: fiche d'oOTA`n---`n")
        $script = Join-Path $projet 'outils\masquer-fiches-claude.ps1'
        $lancer = { & powershell -NoProfile -ExecutionPolicy Bypass -Command "`$env:USERPROFILE='$profil'; `$env:APPDATA='$appdata'; & '$script'" | Out-Null }
        try {
            & $lancer
            foreach ($d in "$profil\.goose\skills", "$appdata\Block\goose\config\skills") {
                "$d\fiche-a\SKILL.md" | Should Exist
                [IO.File]::ReadAllText("$d\fiche-a\SKILL.md") | Should Match 'description: \(Claude seulement\)'
                "$d\fiche-b" | Should Not Exist
            }
            Remove-Item "$profil\.claude\skills\synced\xyz\fiche-a" -Recurse -Force
            & $lancer
            "$profil\.goose\skills\fiche-a" | Should Not Exist
            "$appdata\Block\goose\config\skills\fiche-a" | Should Not Exist
        } finally { Remove-Item $bac -Recurse -Force -ErrorAction SilentlyContinue }
    }
    It 'installer.ps1 déclare vraiment la liste des modèles fabriqués (27/11 : elle était collée dans un commentaire)' {
        $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $projet 'installer.ps1'), [ref]$null, [ref]$null)
        $aff = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and "$($n.Left)" -eq '$modelesFabriques' }, $true))
        $aff.Count | Should Be 1
        foreach ($m in 'qwen3.5:4b-32k', 'qwen3:8b-q3', 'qwen3.5-4b-libre-32k', 'qwen3-8b-libre') { "$($aff[0].Right)" | Should Match ([regex]::Escape("'$m'")) }
    }
    It 'le 8B par défaut : le 8B Heretic s''il est installé, sinon qwen3:8b-q3 (02/12)' {
        $t = [IO.File]::ReadAllText((Join-Path $projet 'assistant.ps1'), [Text.Encoding]::UTF8)
        $t | Should Match "elseif \(\`$libre8Installe\) \{ 'qwen3-8b-libre' \} else \{ 'qwen3:8b-q3' \}"
        $t | Should Match 'library\\qwen3-8b-libre\\latest'
    }
    It 'le modèle rapide par défaut : le 4B Heretic s''il est installé, sinon le 4B d''origine (jamais un modèle absent)' {
        $t = [IO.File]::ReadAllText((Join-Path $projet 'assistant.ps1'), [Text.Encoding]::UTF8)
        $t | Should Match "\{ 'qwen3\.5-4b-libre-32k' \} else \{ 'qwen3\.5:4b-32k' \}"
        $t | Should Match "manifests-v2\\ollama\.com"
    }
    It 'installer.ps1 lance le masquage (une installation neuve cache aussi les fiches de Claude)' {
        [IO.File]::ReadAllText((Join-Path $projet 'installer.ps1'), [Text.Encoding]::UTF8) | Should Match "outils\\masquer-fiches-claude\.ps1"
    }
    $goose = Join-Path $env:USERPROFILE '.local\bin\goose.exe'
    $aCacher = @(Get-ChildItem (Join-Path $env:USERPROFILE '.claude\skills') -Recurse -Filter SKILL.md -File -ErrorAction SilentlyContinue)
    It 'sur ce PC, Goose lancé depuis le dossier de l''utilisateur (comme oOTA) ne voit aucune fiche de Claude' -Skip:(-not (Test-Path $goose) -or -not $aCacher.Count) {
        $avant = Get-Location
        try {
            foreach ($depart in $env:USERPROFILE, $env:TEMP) {
                Set-Location $depart
                $liste = (& $goose skills list 2>&1 | Out-String)
                $vues = @($liste -split "`n" | Where-Object { $_ -match '\\\.claude\\skills\\' } | ForEach-Object { ($_ -split '\|')[0].Trim() })
                ("fiches de Claude vues par Goose depuis $depart : " + ($vues -join ', ')) | Should Be "fiches de Claude vues par Goose depuis $depart : "
                ($liste -match 'Claude seulement') | Should Be $true
            }
        } finally { Set-Location $avant }
    }
}

# 05/12/2026 (restructuration) : les deux journaux écrits par oOTA en marche vivent dans donnees\ à la racine,
# l'outillage de mesure dans amelioration\. Ce test empêche qu'un script vivant se remette à les chercher à l'ancien endroit
# (le dossier « amelioration » mélangeait données vivantes, outils et historique : on ne voyait plus ce qu'était le projet).
Describe 'Rangement : les journaux vivants d''oOTA sont dans donnees\' {
    It 'assistant.ps1 écrit parcours et réponses dans donnees\' {
        $t = [IO.File]::ReadAllText((Join-Path $projet 'assistant.ps1'), [Text.Encoding]::UTF8)
        $t | Should Match ([regex]::Escape("Join-Path `$dossier 'donnees\parcours.jsonl'"))
        $t | Should Match ([regex]::Escape("Join-Path `$dossier 'donnees\oota-reponses.jsonl'"))
    }
    It 'aucun script vivant ne cite l''ancien chemin amelioration\donnees\(parcours|oota-reponses)' {
        $scripts = @(Get-ChildItem $projet -Recurse -File -Include *.ps1, *.py | Where-Object { $_.FullName -notmatch '\\(sauvegardes|reconstruction|tests)\\' })
        $fautifs = @($scripts | Select-String -Pattern "amelioration\\+donnees\\+(parcours|oota-reponses)|\(ICI, 'donnees', 'parcours" | ForEach-Object { "$($_.Filename):$($_.LineNumber)" })
        ($fautifs -join ', ') | Should Be ''
    }
    # 05/12 : l'archivage des rapports de novembre avait emporté banc-specialistes-*-cles.json, que banc-juge-reponses.ps1 déduit
    # du nom du fichier « -aveugle » (jamais cité tel quel, donc vu comme « non cité »). Une notation à l'aveugle garde ses clés.
    It 'chaque rapport « -aveugle.json » gardé a son fichier de clés à côté' {
        $orphelins = @(Get-ChildItem (Join-Path $projet 'amelioration\rapports') -Filter '*-aveugle.json' | Where-Object { -not (Test-Path -LiteralPath ($_.FullName -replace '-aveugle\.json$', '-cles.json')) } | ForEach-Object Name)
        ($orphelins -join ', ') | Should Be ''
    }
}