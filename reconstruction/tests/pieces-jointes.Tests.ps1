# Tests : donner un fichier à oOTA dans la conversation (modules\pieces-jointes.ps1) et « tu sais faire ça ? » (modules\capacites.ps1,
# capacites.json). 02/12/2026, demande de utilisateur, après sa conversation : « comment je peux te donner un pdf ? » -> « je ne trouve
# pas ce document » (15 s). Les essais physiques (glisser, Alt+V, !fichier) sont dans le journal du projet.
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_tests_joints.json'
$ancienDossier = Get-Location
. (Join-Path $projet 'assistant.ps1')
Set-Location $ancienDossier

Describe 'Pièce jointe : un fichier déposé dans la conversation' {
    BeforeEach { $script:fichierJoint = $null; $script:jointDepuis = $null; $script:jointMenu = $false }
    It 'le chemin d''un fichier qui existe est reconnu (entre guillemets, avec des espaces, entre « »), pas un chemin inventé' {
        $f = Join-Path $TestDrive 'mon dossier\facture plombier.pdf'; New-Item -ItemType Directory -Force (Split-Path $f) | Out-Null; Set-Content $f 'x'
        @(Fichiers-Deposes "`"$f`"") | Should Be $f
        @(Fichiers-Deposes "résume $f stp") | Should Be $f
        @(Fichiers-Deposes "que dit le document « $f » : c'est quand ?") | Should Be $f
        @(Fichiers-Deposes 'résume C:\nexistepas\zz.pdf').Count | Should Be 0
        Reste-Sans-Fichiers "`"$f`"" @($f) | Should Be ''
        Reste-Sans-Fichiers "voilà $f" @($f) | Should Be ''
        Reste-Sans-Fichiers "résume $f" @($f) | Should Be 'résume'
    }
    It 'un fichier donné seul : « reçu » avec son nom, son type, sa taille, et ce que je peux en faire (selon le genre)' {
        $pdf = Join-Path $TestDrive 'contrat.pdf'; Set-Content $pdf ('x' * 3000)
        $img = Join-Path $TestDrive 'capture.png'; Set-Content $img 'x'
        $zip = Join-Path $TestDrive 'photos.zip'; Set-Content $zip 'x'
        $t = Texte-Joint $pdf
        $t | Should Match 'reçu « contrat\.pdf » \(PDF, 3 Ko\)'
        $t | Should Match '1\. le résumer'
        $t | Should Match '4\. corriger ses fautes'
        Texte-Joint $img | Should Match '1\. lire le texte écrit dessus'
        Texte-Joint $zip | Should Match 'je peux l.ouvrir, le déplacer'
    }
    It 'Traiter-Demande : le dépôt seul répond « reçu » et retient le fichier ; une question juste après porte sur lui' {
        $pdf = Join-Path $TestDrive 'avis impot.pdf'; Set-Content $pdf 'x'
        Mock Afficher-Texte { }
        Traiter-Demande "`"$pdf`"" 6>$null
        $script:fichierJoint | Should Be $pdf
        [string]$historique[$historique.Count - 1].content | Should Match 'reçu « avis impot\.pdf »'
        $script:jointMenu | Should Be $true
        Mock Traiter-Demande -ParameterFilter { $q -like 'résume le document*' } { $script:demandeVue = $q }
        $script:demandeVue = ''
        $c = Demande-Pour-Choix '1' $pdf
        $c | Should Be "résume le document « $pdf »"
        Demande-Pour-Choix '2' $pdf | Should Be "extrais le texte du scan « $pdf »"
        Demande-Pour-Choix '4' $pdf | Should Be "!fautes-du-fichier « $pdf »"
        Demande-Pour-Choix '9' $pdf | Should Be $null
        Demande-Pour-Choix 'bonjour' $pdf | Should Be $null
        $img = Join-Path $TestDrive 'scan.png'; Set-Content $img 'x'
        Demande-Pour-Choix '3' $img | Should Be "!fautes-du-fichier « $img »"
    }
    It 'parler du fichier (« dedans », « le pdf », « résume-le ») est reconnu ; une autre demande non' {
        'qu''est-ce qu''il y a dedans ?' -match $reParleDuJoint | Should Be $true
        'résume-le stp' -match $reParleDuJoint | Should Be $true
        'c''est quoi la date dans le pdf ?' -match $reParleDuJoint | Should Be $true
        'quelle heure est-il ?' -match $reParleDuJoint | Should Be $false
    }
    It 'le fichier joint expire après 30 min ; un fichier effacé n''est plus joint' {
        $f = Join-Path $TestDrive 'a.txt'; Set-Content $f 'x'
        Joindre $f; Joint-Actif | Should Be $true
        $script:jointDepuis = (Get-Date).AddMinutes(-31); Joint-Actif | Should Be $false
        Joindre $f; Remove-Item $f; Joint-Actif | Should Be $false
    }
}

Describe 'Capacités : « tu sais faire ça ? » -> oui ou non, d''après capacites.json' {
    It 'une question de capacité est reconnue ; une demande polie ou une question d''information non' {
        Est-Question-Savoir-Faire 'tu sais lire les pdf ?' | Should Be $true
        Est-Question-Savoir-Faire 'est-ce que tu es capable de traduire en arabe ?' | Should Be $true
        Est-Question-Savoir-Faire 'c''est possible de te donner une image ?' | Should Be $true
        Est-Question-Savoir-Faire 'comment je peux te donner un pdf' | Should Be $true
        Est-Question-Savoir-Faire 'tu sais quelle heure il est ?' | Should Be $false
        Est-Question-Savoir-Faire 'tu sais où est mon dossier factures ?' | Should Be $false
        Est-Question-Savoir-Faire 'tu peux ouvrir le bloc-notes ?' | Should Be $false
    }
    It 'oui avec un exemple, non avec la raison et ce que je peux faire à la place ; le plus précis l''emporte' {
        Repondre-Capacite 'tu sais lire les pdf ?' | Should Match '^oui, je sais lire et résumer un document'
        Repondre-Capacite 'tu sais lire le texte d''une photo ?' | Should Match '^oui, je sais lire le texte d''une image'
        $r = Repondre-Capacite 'tu sais envoyer un mail à ma sœur ?'
        $r | Should Match '^non, je ne sais pas envoyer moi-même un mail'
        $r | Should Match 'je l.écris pour toi'
        Repondre-Capacite 'tu sais dessiner un logo ?' | Should Match '^non'
        Repondre-Capacite 'tu sais changer la luminosité ?' | Should Match '^oui, je sais changer les réglages de Windows'
        Repondre-Capacite 'tu sais piloter un drone ?' | Should Match 'je ne suis pas sûre'
    }
    It '« comment je peux te donner un pdf ? » : les façons de le faire (et plus une recherche de document)' {
        $r = Repondre-Capacite 'on m''a dit que tu avais un système qui peut lire les pdf mais comment je peux te donner un pdf'
        $r | Should Match 'glisse-le'
        $r | Should Match '!fichier'
        $r | Should Match 'Alt\+V'
    }
    It '« tu sais faire ça ? » : « ça » = ce dont on vient de parler' {
        $historique.Clear()
        [void]$historique.Add(@{ role = 'user'; content = 'il faudrait traduire ce message en espagnol' })
        [void]$historique.Add(@{ role = 'assistant'; content = 'D''accord.' })
        Repondre-Capacite 'tu sais faire ça ?' | Should Match '^oui, je sais traduire'
        $historique.Clear()
    }
    It '« qu''est-ce que tu sais faire ? » et !capacites : toute la liste, par groupes, avec ce que je ne sais pas faire' {
        Est-Question-Liste-Capacites 'qu''est-ce que tu sais faire ?' | Should Be $true
        Est-Question-Liste-Capacites '!capacites' | Should Be $true
        Est-Question-Liste-Capacites 'tu sais faire quoi' | Should Be $true
        $t = Texte-Capacites
        $t | Should Match '\*\*Documents et images\*\*'
        $t | Should Match '\*\*Ce que je ne sais pas faire\*\*'
    }
    It 'chaque capacité du catalogue est complète, et ses motifs se lisent' {
        foreach ($c in (Lire-Capacites)) {
            $c.id | Should Not BeNullOrEmpty; $c.quoi | Should Not BeNullOrEmpty; @($c.mots).Count | Should BeGreaterThan 0
            if ($c.oui) { $c.exemple | Should Not BeNullOrEmpty } else { $c.raison | Should Not BeNullOrEmpty; $c.alternative | Should Not BeNullOrEmpty }
            foreach ($m in @($c.mots)) { { [regex]::new([string]$m) } | Should Not Throw }
        }
    }
}

Describe 'Conversation de utilisateur du 02/12 : « tout va bien » est un bavardage (réponse rapide)' {
    It 'tout va bien, je vais bien, très bien merci' {
        Est-Bavardage 'tout va bien' | Should Be $true
        Est-Bavardage 'je vais bien' | Should Be $true
        Est-Bavardage 'très bien merci' | Should Be $true
    }
}
