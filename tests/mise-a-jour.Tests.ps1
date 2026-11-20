# Tests de la mise à jour d'oOTA depuis GitHub (20/11/2026) : SANS IA et SANS Internet.
#   - les phrases « mets-toi à jour » (fautes comprises) sont reconnues par le code, pas les mises à jour d'autres logiciels ;
#   - outils\mettre-a-jour.ps1 : refus sur le PC de développement et sous Goose, comparaison des tests avant / après, copie.
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_tests_maj.json'
Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
$ancienDossier = Get-Location
. (Join-Path $projet 'assistant.ps1')
Set-Location $ancienDossier
$outilMaj = Join-Path $projet 'outils\mettre-a-jour.ps1'
. $outilMaj   # OOTA_CHARGER_FONCTIONS = 1 : seulement les fonctions

Describe 'Phrases de mise à jour reconnues par le code' {
    foreach ($q in 'mets-toi à jour', 'met toi a joure', 'Mets toi à jour stp', 'oota mets-toi à jour', 'tu peux te mettre à jour ?',
                   'peux-tu te mettre à jour depuis github', 'il faut que tu te mettes à jour', 'mets oOTA à jour', 'mets à jour oota',
                   'fais ta mise à jour', 'installe ta dernière version', 'cherche tes mises à jour', 'télécharge les mises à jour d''oOTA',
                   'mise à jour d''oota', '!maj', '!mise-a-jour', 'update-toi', 'mettre toi a jour', 'remets-toi à jour') {
        It "« $q » -> installer" { Est-Demande-MiseAJour $q | Should Be 'installer' }
    }
    foreach ($q in 'es-tu à jour ?', 'tu es à jour ?', 'as-tu une nouvelle mise à jour ?', 'y a-t-il une mise à jour d''oota ?', 'oota est-elle à jour ?', '!maj ?') {
        It "« $q » -> verifier seulement" { Est-Demande-MiseAJour $q | Should Be 'verifier' }
    }
    foreach ($q in 'mets à jour VLC', 'mets à jour Windows', 'fais les mises à jour de Windows', 'cherche les mises à jour', 'mets à jour mon tableau Excel',
                   'mets-toi à jour sur l''actualité du foot et dis-moi le score', 'comment mettre à jour mes pilotes ?', 'installe la dernière version de Python',
                   'est-ce que Chrome est à jour ?', 'mets à jour le fichier notes.txt') {
        It "« $q » -> pas pour oOTA" { Est-Demande-MiseAJour $q | Should Be '' }
    }
    It 'en simulation, rien n''est lancé mais la demande est prise' {
        $Simuler = $true
        Commande-MiseAJour 'mets-toi à jour' | Should Be $true
        Commande-MiseAJour 'quelle heure est-il ?' | Should Be $false
    }
}

Describe 'outils\mettre-a-jour.ps1 : fonctions' {
    It 'titre d''une fusion de PR = la ligne du vrai titre' { Titre-Changement "Merge pull request #7 from x/y`n`nNouvelle voix hors ligne" | Should Be 'Nouvelle voix hors ligne' }
    It 'titre d''un changement simple = sa 1re ligne' { Titre-Changement "Tests ajoutés`n`ndétails" | Should Be 'Tests ajoutés' }
    It 'lit les tests ratés dans la sortie de lancer-tests.ps1' {
        $s = "  outils.Tests 10/11`n      RATÉ : outils > lit le JSON : faux`n  test_python 5/5`nÉCHEC : 15/16 en 30 s"
        @(Tests-Rates $s) | Should Be @('outils > lit le JSON : faux')
    }
    It 'un test qui ratait déjà avant ne bloque pas la mise à jour' { @(Casse-Nouvelle @('a', 'b') @('a', 'b', 'c')).Count | Should Be 0 }
    It 'un test qui passait avant et rate après = la mise à jour casse' { @(Casse-Nouvelle @('a', 'z') @('a')) | Should Be @('z') }
    It 'Executer : une ligne sur la sortie d''erreur (ollama pull, pip) n''est pas une erreur, même en mode Stop (20/11)' {
        $s = Join-Path $env:TEMP "oota_maj_stderr_$PID.ps1"
        Set-Content $s "[Console]::Error.WriteLine('progression 50 %'); Write-Output 'fini'; exit 0" -Encoding UTF8
        $ErrorActionPreference = 'Stop'
        $r = Executer $s
        $r.code | Should Be 0
        $r.sortie | Should Match 'fini'
        Remove-Item $s
    }
    It 'Executer rend le code de sortie d''un échec' {
        $s = Join-Path $env:TEMP "oota_maj_echec_$PID.ps1"; Set-Content $s 'exit 7' -Encoding UTF8
        (Executer $s).code | Should Be 7
        Remove-Item $s
    }
    It 'Commande-MiseAJour ne s''arrête pas sur la sortie d''erreur de l''outil (mode Continue dans la fonction)' {
        $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $projet 'assistant.ps1'), [ref]$null, [ref]$null)
        $f = $ast.Find({ $args[0] -is [Management.Automation.Language.FunctionDefinitionAst] -and $args[0].Name -eq 'Commande-MiseAJour' }, $true)
        $f.Body.Extent.Text | Should Match "ErrorActionPreference = 'Continue'"
    }
    It 'Copier-Arbre copie les sous-dossiers et rend les chemins relatifs' {
        $de = Join-Path $env:TEMP "oota_maj_de_$PID"; $vers = Join-Path $env:TEMP "oota_maj_vers_$PID"
        New-Item -ItemType Directory -Force "$de\a\b" | Out-Null; Set-Content "$de\a\b\f.txt" 'x'; Set-Content "$de\g.txt" 'y'
        $l = Copier-Arbre $de $vers
        @($l | Sort-Object) | Should Be @('a\b\f.txt', 'g.txt')
        Get-Content "$vers\a\b\f.txt" | Should Be 'x'
        Remove-Item $de, $vers -Recurse -Force
    }
}

Describe 'outils\mettre-a-jour.ps1 : refus' {
    It 'refuse sur le PC de développement (publier-github.ps1 présent) sans rien changer' {
        $p = Join-Path $env:TEMP "oota_maj_dev_$PID"; New-Item -ItemType Directory -Force $p | Out-Null; Set-Content "$p\publier-github.ps1" '#'
        $env:OOTA_CHARGER_FONCTIONS = $null
        $s = & powershell -NoProfile -ExecutionPolicy Bypass -File $outilMaj -Action Installer -Projet $p | Out-String
        $code = $LASTEXITCODE; $env:OOTA_CHARGER_FONCTIONS = '1'
        $code | Should Be 2
        $s | Should Match 'REFUSÉ'
        @(Get-ChildItem $p).Count | Should Be 1
        Remove-Item $p -Recurse -Force
    }
    It 'refuse sous Goose (installer.ps1 peut relancer Ollama)' {
        $p = Join-Path $env:TEMP "oota_maj_goose_$PID"; New-Item -ItemType Directory -Force $p | Out-Null
        $env:OOTA_CHARGER_FONCTIONS = $null; $env:OOTA_DANS_GOOSE = '1'
        $s = & powershell -NoProfile -ExecutionPolicy Bypass -File $outilMaj -Action Installer -Projet $p | Out-String
        $code = $LASTEXITCODE; $env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_DANS_GOOSE = $null
        $code | Should Be 2
        $s | Should Match 'Goose'
        Remove-Item $p -Recurse -Force
    }
    It 'l''installeur à télécharger est un .cmd en CRLF, sans BOM, dont la partie PowerShell est lisible' {
        $o = [IO.File]::ReadAllBytes((Join-Path $projet 'Installer-oOTA.cmd'))
        ($o[0] -eq 0xEF) | Should Be $false
        $t = [Text.Encoding]::UTF8.GetString($o)
        $t | Should Match "@echo off`r`n"
        $e = $null; [void][Management.Automation.Language.Parser]::ParseInput($t.Substring($t.IndexOf('##DEBUT-POWERSHELL')), [ref]$null, [ref]$e)
        @($e).Count | Should Be 0
    }
}
