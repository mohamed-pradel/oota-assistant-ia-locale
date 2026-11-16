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
