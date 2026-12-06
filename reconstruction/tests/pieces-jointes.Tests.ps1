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
    It '03/12 (bilan) : « comment te donner un fichier » reconnu à son sens, quelle que soit la phrase ; une vraie demande non' {
        # les deux phrases de utilisateur du 02/12 (dictées), puis d'autres tournures de la même classe
        foreach ($p in @("d'accord faut que je te donne le fichier complet pour que ça fonction ou je te donne son emplacment c'est ça ? ",
                         "Affiché PDF, qu'est-ce que je fais exactement ? Je le dépose dans un fichier, je te le donne, commencez je fait  pour que tu puisses le lire.",
                         'comment je fais pour que tu lises mon pdf ?', 'je te mets le fichier où pour que tu puisses le voir ?',
                         "oOTA, je dois te l'envoyer comment, ma photo ?")) {
            Est-Question-Savoir-Faire $p | Should Be $true
            Repondre-Capacite $p | Should Match 'glisse-le'
        }
        foreach ($p in @('je te donne le fichier rapport.pdf, résume-le', 'envoie-moi le fichier', 'comment je fais pour ouvrir un pdf ?',
                         'tu peux me donner le fichier ?', 'comment convertir une image en pdf ?', 'je te passe le bonjour de Marc')) {
            Est-Question-Savoir-Faire $p | Should Be $false
        }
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

Describe 'Conversation de utilisateur du 03/12 au matin : des images données, « tu peux lire les PDF ? »' {
    # 8 h 34 : « je vais te donner un fichier tu peux le scanner "D:\…jpeg""D:\…jpeg"… », puis « sors-moi les informations de ces
    # images » -> « je ne peux pas voir les images », puis Goose (qui a coupé le Wi-Fi). Le geste (donner des images) porte le sens.
    $d = Join-Path $TestDrive 'pc'; New-Item -ItemType Directory -Force $d | Out-Null
    $a = Join-Path $d 'WhatsApp Image 2026-12-02 at 14.19.43 (2).jpeg'; $b = Join-Path $d 'WhatsApp Image 2026-12-02 at 14.19.43.jpeg'
    Set-Content $a 'x'; Set-Content $b 'x'
    It 'des images données par leur chemin, avec n''importe quels mots -> lire leur texte' {
        (Trier-Rapide "Je vais te donner un fichier que tu peux scanner : `"$a`", `"$b`"").sujet | Should Be 'texte-image'
        (Trier-Rapide "Ok, sort-moi les informations de ces images : « $a », « $b »").sujet | Should Be 'texte-image'
        (Trier-Rapide "regarde ces photos `"$a`"`"$b`"").sujet | Should Be 'texte-image'
    }
    It 'pas : envoyer, ouvrir, convertir une image donnée, ni une image qui n''existe pas' {
        (Trier-Rapide "envoie cette image `"$a`" à Paul").sujet | Should Not Be 'texte-image'
        (Trier-Rapide "convertis `"$a`" en png").sujet | Should Not Be 'texte-image'
        Est-Demande-Texte-Image 'regarde ces photos' 'regarde ces photos "C:\nexiste\pas.jpg"' | Should Be $false
        Est-Demande-Texte-Image 'explique pourquoi les images prennent plus de place que les textes' | Should Be $false
    }
    It 'plusieurs images : chacune est lue (y compris celles de la phrase d''origine), avec son nom' {
        Mock Lire-Texte-Image { param($chemin) "TEXTE LU : x (1 page)`nCONTENU-$(Split-Path $chemin -Leaf)" }
        $r = Repondre-Texte-Image "sors-moi les informations de ces images : « $a »`n(Message d'origine de utilisateur, avec ses fautes de frappe : « sort moi les information de c'est image `"$a`"`"$b`" »)"
        $r | Should Match 'tes 2 images'
        $r | Should Match ([regex]::Escape("CONTENU-$(Split-Path $a -Leaf)"))
        $r | Should Match ([regex]::Escape("CONTENU-$(Split-Path $b -Leaf)"))
    }
    It '« tu (ne) peux (pas) lire les PDF ? », « c''est juste une question » : ce que je sais faire, pas une demande' {
        foreach ($q in "mais tu ne peux pas lire les PDF ?", "C'est juste une question, est-ce que tu peux lire les PDF ?", "tu peux lire des images ?", "peux-tu traduire des documents word ?") {
            Est-Question-Savoir-Faire $q | Should Be $true
        }
        Repondre-Capacite "mais tu ne peux pas lire les PDF ?" | Should Match '^oui, je sais lire'
    }
    It 'reste une demande : un objet précis, un fichier nommé, un appel à l''aide, une question d''information' {
        foreach ($q in "tu peux ouvrir le bloc-notes ?", "tu peux lire rapport.pdf ?", "tu peux m'aider ?", "tu ne peux pas m'aider ?", "tu peux supprimer ce fichier ?", "juste une question, quelle heure il est ?", "tu peux résumer le dernier pdf ?") {
            Est-Question-Savoir-Faire $q | Should Be $false
        }
    }
    It 'une capacité rapportée par un tiers (« on m''a dit que… », « il paraît que… ») -> ce que je sais faire, pas un fichier à lire (12 h 07)' {
        foreach ($q in "on ma dit que pouvais lire les image et pdf c'est vrès ?", "on m'a dit que tu savais lire les images, c'est vrai ?", "parait que tu lis les pdf, c'est vrai ?", "il paraît que tu peux lire les pdf ?", "on dit que tu analyses les documents word, vrai ?", "tu es censée lire les pdf, non ?") {
            Est-Question-Savoir-Faire $q | Should Be $true
        }
        Repondre-Capacite "on ma dit que pouvais lire les image et pdf c'est vrès ?" | Should Match '^oui, je sais lire'
    }
    It 'pas une capacité rapportée : une consigne (« on m''a dit DE… »), un fichier nommé, une rumeur hors sujet' {
        foreach ($q in "on m'a dit de lire les mails", "on m'a dit de ranger les photos", "on m'a dit que tu pouvais lire rapport.pdf", "il paraît qu'il va pleuvoir demain ?", "on m'a dit que tu étais sympa", "lis les pdf du bureau") {
            Est-Question-Savoir-Faire $q | Should Be $false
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
