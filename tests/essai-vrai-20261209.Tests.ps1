# Essai en vrai du 09/12/2026 : choix clair (oui / non / autre), accord préalable, « passe au-dessus ». Sans IA.
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_tests_essai_vrai.json'
Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
$ancienDossier = Get-Location
. (Join-Path $projet 'assistant.ps1')
Set-Location $ancienDossier

Describe 'Essai en vrai 09/12 : le choix oui / non / autre est clair et fonctionne' {
    It 'Ligne-Options : une proposition oui/non reçoit la ligne d''options, une question ouverte ou une réponse non' {
        Ligne-Options 'Je vais désinstaller Joplin. Je le désinstalle ?' | Should Match 'oui / non / ou dis-moi autre chose'
        Ligne-Options 'Voici la liste. Tu veux que je cherche aussi les prix ?' | Should Match 'oui / non'
        Ligne-Options 'Quel dossier veux-tu ?' | Should Be ''
        Ligne-Options 'Comment tu veux l''appeler ?' | Should Be ''
        Ligne-Options 'Voilà, c''est fait.' | Should Be ''
    }
    It 'oui lance la proposition, non l''annule, autre chose est une nouvelle demande (3 sortes de propositions)' {
        $hAvant = @($historique); $historique.Clear()
        try {
            foreach ($prop in @('Je désinstalle Joplin ?', 'Je te rédige un mail de relance ?', 'Je cherche le prix sur Internet ?')) {
                $historique.Clear()
                [void]$historique.Add(@{ role = 'user'; content = 'fais quelque chose' }); [void]$historique.Add(@{ role = 'assistant'; content = "Mon capitaine, $prop"; source = 'pc' })
                (Reponse-Acceptee 'oui') | Should Match 'fais exactement ce que tu avais proposé'
                (Reponse-Acceptee 'vas-y') | Should Not BeNullOrEmpty
                Reponse-Acceptee 'ok annule' | Should Be $null
                Reponse-Acceptee 'attends' | Should Be $null
                Reponse-Refusee 'non' | Should Match 'je n.y touche pas|Dis-moi si tu as besoin'
                Reponse-Refusee 'laisse tomber' | Should Not BeNullOrEmpty
                Reponse-Refusee 'ok annule' | Should Not BeNullOrEmpty
                Reponse-Refusee 'quelle heure est-il ?' | Should BeNullOrEmpty    # autre chose : ni refus...
                Reponse-Acceptee 'quelle heure est-il ?' | Should BeNullOrEmpty   # ...ni accord : nouvelle demande
            }
            # l'action est lue après « : » ; avec un pronom sans objet (« je le désinstalle »), « oui » reprend la demande d'avant
            $historique.Clear()
            [void]$historique.Add(@{ role = 'user'; content = 'désinstalle joplin' }); [void]$historique.Add(@{ role = 'assistant'; content = 'Ça ne se défait pas facilement : je le désinstalle ?'; source = 'pc' })
            (Reponse-Acceptee 'oui') | Should Match '^désinstalle joplin'
        } finally { $historique.Clear(); foreach ($m in $hAvant) { [void]$historique.Add($m) } }
    }
}

Describe 'Essai en vrai 09/12 : « avant de chercher, demande-moi » = proposition, rien n''est lancé' {
    It 'reconnaît la demande d''accord préalable dite de plusieurs façons' {
        foreach ($d in @('avant de chercher quoi que ce soit, demande-moi si je veux que tu cherches sur internet le prix du Steam Deck OLED', 'cherche le prix du Steam Deck, mais attends mon accord', 'ne lance rien sans mon accord : nettoie mon dossier téléchargements', 'demande-moi d''abord, puis ouvre le bloc-notes')) {
            Demande-Accord-Avant $d | Should Match 'je ne lance rien avant ton accord'
        }
        Demande-Accord-Avant 'cherche le prix du Steam Deck' | Should BeNullOrEmpty
        Demande-Accord-Avant 'ouvre le bloc-notes' | Should BeNullOrEmpty
    }
    It 'oui lance la demande gardée (pas la dernière demande), non l''annule' {
        $hAvant = @($historique); $historique.Clear()
        try {
            $r = Demande-Accord-Avant 'avant de chercher, demande-moi si je veux que tu cherches le prix du Steam Deck OLED'
            $r | Should Match 'Steam Deck OLED'
            [void]$historique.Add(@{ role = 'user'; content = 'avant de chercher, demande-moi si je veux que tu cherches le prix du Steam Deck OLED' }); [void]$historique.Add(@{ role = 'assistant'; content = $r; source = 'code' })
            Ligne-Options $r | Should Match 'oui / non'
            Reponse-Refusee 'non merci, plus tard' | Should Match 'rien n.a été lancé'
            (Reponse-Acceptee 'oui') | Should Match '^cherches le prix du Steam Deck OLED'
            (Reponse-Acceptee 'oui') | Should Match 'sans redemander'
        } finally { $historique.Clear(); foreach ($m in $hAvant) { [void]$historique.Add($m) } }
    }
}
Describe 'Essai en vrai 09/12 : « au fait, quelle heure il est ? » est lu sur l''horloge, pas cherché sur Internet' {
    It 'un début de phrase de politesse ne fait pas rater le réflexe horloge' {
        foreach ($d in @('au fait, quelle heure il est ?', 'tiens, quelle heure il est', 'dis donc, on est quel jour', 'quelle heure est-il')) { $d | Should Match $reHorloge }
        'quelle heure à New York' | Should Match $reHorloge   # ce cas est pris AVANT par les fuseaux (le test du même nom plus haut)
    }
}
Describe 'Essai en vrai 09/12 : « passe au-dessus » monte, annonce, et dit quand il n''y a plus de dessus' {
    It 'la commande est reconnue dite de plusieurs façons' {
        foreach ($d in @('passe au modèle au-dessus', 'passe au-dessus', 'monte au-dessus', 'utilise un modèle plus puissant')) { $d | Should Match $reMonterModele }
        'ouvre le bloc-notes' | Should Not Match $reMonterModele
    }
    It 'piste libre : 4B libre -> 8B libre, et le 8B libre est le sommet (il reste sur lui)' {
        $a4 = 'qwen3.5-4b-libre-32k'
        if ($modele8b -match 'libre') {
            Modele-Au-Dessus $a4 | Should Be $modele8b
            Modele-Au-Dessus $modele8b | Should Be $modele8b
        }
    }
    It 'Etape-Parcours retient le dernier modèle qui a répondu (point de départ de la montée)' {
        $pAvant = $script:parcours; $dAvant = $script:dernierModele
        try {
            $script:parcours = @{ etapes = (New-Object System.Collections.ArrayList) }; $script:chronoParcours = [Diagnostics.Stopwatch]::StartNew()
            Etape-Parcours 'reponse' @{ modele = 'qwen3-8b-libre' }
            $script:dernierModele | Should Be 'qwen3-8b-libre'
        } finally { $script:parcours = $pAvant; $script:dernierModele = $dAvant }
    }
}
Describe 'Essai en vrai 09/12 : la demande de base ne garde pas les annexes de la montée précédente' {
    It 'un 2e « passe au-dessus » reprend la vraie question, pas la demande réécrite (qui ressemblait à une action)' {
        $hAvant = @($historique); $historique.Clear()
        try {
            [void]$historique.Add(@{ role = 'user'; content = "c'est quoi la capitale de l'Australie ? (L'utilisateur veut le modèle libre au-dessus parce que la réponse précédente n'allait pas : reprends sa demande en entier.)`n(Derniers échanges à relire — ce qui a déjà été répondu n'a pas convenu :`nUtilisateur : installe le pilote et corrige l'erreur)" })
            [void]$historique.Add(@{ role = 'assistant'; content = 'Canberra.' })
            [void]$historique.Add(@{ role = 'user'; content = 'passe au-dessus' })
            Demande-De-Base | Should Be "c'est quoi la capitale de l'Australie ?"
        } finally { $historique.Clear(); foreach ($m in $hAvant) { [void]$historique.Add($m) } }
    }
}
Describe 'Essai en vrai 09/12 : « oui » sans proposition ne lance rien' {
    It 'l''accord seul est reconnu, et sans question d''oOTA juste avant il n''y a rien à accepter' {
        foreach ($d in @('oui', 'ok', 'vas-y', 'd''accord !', 'ouais')) { $d | Should Match $reAccordSeul }
        'oui, et ouvre le bloc-notes' | Should Not Match $reAccordSeul
        $hAvant = @($historique); $historique.Clear()
        try {
            [void]$historique.Add(@{ role = 'user'; content = 'capitale de l''Australie ?' }); [void]$historique.Add(@{ role = 'assistant'; content = 'Canberra.' })
            Derniere-Question-Oota | Should Be $null
            Reponse-Acceptee 'oui' | Should Be $null
        } finally { $historique.Clear(); foreach ($m in $hAvant) { [void]$historique.Add($m) } }
    }
}
Describe 'Essai en vrai 09/12 : une défense (« il ne faut pas… », « ne coupe pas… ») est notée, pas exécutée ni expliquée' {
    It 'reconnaît les défenses dites de plusieurs façons' {
        foreach ($d in @('il ne faut pas fermer la fenêtre', 'ne coupe pas le wifi', 'surtout ne ferme pas oOTA', 'ne désinstalle rien', 'tu ne dois pas toucher à mes photos', 'il faut pas éteindre le pc', 'n''ouvre pas ce fichier')) {
            Consigne-Negative $d | Should Match 'je n.y touche pas'
        }
    }
    It 'ne prend pas pour une défense une question, une demande ou une formule de politesse' {
        foreach ($d in @('pourquoi il ne faut pas fermer la fenêtre ?', 'ne ferme pas word et ouvre excel', 'ne t''inquiète pas, ouvre le bloc-notes', 'n''oublie pas de me rappeler demain', 'n''hésite pas à me dire', 'ouvre le bloc-notes', 'ne coupe pas le wifi mais baisse le son')) {
            Consigne-Negative $d | Should BeNullOrEmpty
        }
    }
}
Describe 'Essai en vrai 09/12 : « tout va bien » ne reçoit pas de nouveau « et toi ? »' {
    It 'retire la question rendue quand l''utilisateur énonce comment il va, la garde quand il demande' {
        Sans-Question-Rendue 'tout va bien' 'Tout va bien, mon capitaine, et toi ?' | Should Be 'Tout va bien, mon capitaine. Content de l''entendre !'
        Sans-Question-Rendue 'ça roule de mon côté' 'Super, mon capitaine, et toi ?' | Should Match 'Content de l.entendre'
        Sans-Question-Rendue 'salut ça va ?' 'Ça va bien, mon capitaine, et toi ?' | Should Be 'Ça va bien, mon capitaine, et toi ?'
        Sans-Question-Rendue 'ça va et toi' 'Ça va, et toi ?' | Should Be 'Ça va, et toi ?'
        Sans-Question-Rendue 'tout va bien' 'Content de l''entendre !' | Should Be 'Content de l''entendre !'
    }
}
Describe 'Essai en vrai 09/12 : « il n''y a rien dans le texte » n''est pas un fait extrait' {
    It 'une phrase qui dit l''absence de faits compte comme aucun fait' {
        (Lire-Faits-Json '{"faits":"Les faits fournis ne contiennent pas d''informations spécifiques sur les six derniers présidents de la France.","complet":true,"requete":""}' $true $false).faits | Should Be ''
        (Lire-Faits-Json '{"faits":"Aucune information trouvée dans le texte.","complet":false,"requete":"présidents France"}' $true $false).faits | Should Be ''
        (Lire-Faits-Json '{"faits":"Emmanuel Macron (2017-), François Hollande (2012-2017), Nicolas Sarkozy (2007-2012), Jacques Chirac (1995-2007)","complet":true,"requete":""}' $true $false).faits | Should Match 'Macron'
        (Lire-Faits-Json '{"faits":"Homework (1997), Discovery (2001) ; la page ne contient aucune information sur Alive","complet":true,"requete":""}' $true $false).faits | Should Match 'Homework'
    }
}
Describe 'Essai en vrai 09/12 (contrôle de généralisation) : tâche de la veille, verbes d''action, météo, suite répétée' {
    It 'un « oui » après un travail sur le PC ne reprend pas une tâche vieille de plusieurs heures' {
        $hAvant = @($historique); $historique.Clear(); $tAvant = $script:tache; $aAvant = $script:accordAttendu
        try {
            $script:accordAttendu = $false
            $script:tache = [ordered]@{ objectif = 'tu peux faire l''étape 5'; fiche = 'aucune'; debut = (Get-Date).AddHours(-9).ToString('o'); maj = (Get-Date).AddHours(-9).ToString('o'); fini = $false; indexHisto = 0; derniere = '' }
            [void]$historique.Add(@{ role = 'user'; content = 'tu peux me mettre sumatra pdf sur le pc' }); [void]$historique.Add(@{ role = 'assistant'; content = 'Installation réussie de SumatraPDF.'; source = 'pc' })
            Suite-De-Tache 'oui' | Should Be $null
            $script:tache.maj = (Get-Date).ToString('o')   # tâche touchée à l'instant : « continue » la reprend toujours
            Suite-De-Tache 'continue' | Should Be 'continuer'
            Suite-De-Tache 'oui' | Should Be $null   # 09/12 (2e essai, point 6) : un « oui » seul répond à une question ; ici oOTA n'en a posé aucune
        } finally { $historique.Clear(); foreach ($m in $hAvant) { [void]$historique.Add($m) }; $script:tache = $tAvant; $script:accordAttendu = $aAvant }
    }
    It 'les verbes d''action courants sont connus de la porte d''entrée (le 4B ne tranche plus « parler »)' {
        foreach ($d in @('maintenant tu peux la quitter', 'bon finalement vire-le', 'stoppe le téléchargement', 'déconnecte le casque', 'éjecte la clé', 'dégage ce logiciel', 'termine le processus', 'démarre la calculette')) { $d | Should Match $reVerbeActionPorte }
        'on est mercredi' | Should Not Match $reVerbeActionPorte
    }
    It 'la météo ne prend pas un mot de météo pour une ville' {
        (Lire-Meteo 'sinon combien de degrés à Bordeaux demain ?').ville | Should Be 'bordeaux'
        (Lire-Meteo 'quelle température fait-il à Lyon').ville | Should Be 'lyon'
        (Lire-Meteo 'il va pleuvoir à Tanger ce week-end ?').ville | Should Be 'tanger'
    }
    It 'une suite qui répète la réponse d''avant est détectée' {
        $q = "donne-moi 3 idées de prénoms pour une fille (l'utilisateur insiste : « encore » = donne la SUITE de ta réponse d'avant. Ta réponse d'avant : « Mon capitaine, voici trois idées de prénoms pour une fille : Léa, Clara et Élise. »)"
        Repete-Reponse-D-Avant $q 'Mon capitaine, voici trois idées de prénoms pour une fille : Léa, Clara et Élise.' | Should Be $true
        Repete-Reponse-D-Avant $q 'Mon capitaine, en voici trois autres : Jade, Manon et Alice.' | Should Be $false
        Repete-Reponse-D-Avant 'bonjour' 'Léa, Clara et Élise.' | Should Be $false
    }
}
Describe 'Essai en vrai 09/12 (g27) : une durée écrite en lettres est calculée par le PC' {
    It '« dans trois semaines », « dans deux mois », « dans une semaine »' {
        $t = [datetime]'2026-12-09'
        (Calculer-Date 'on sera quel jour dans trois semaines ?' $t).texte | Should Match 'mercredi 30 décembre 2026'
        (Calculer-Date 'dans deux mois on sera quel jour' $t).texte | Should Match '9 février 2027'
        (Calculer-Date 'on est quel jour dans une semaine' $t).texte | Should Match '16 décembre 2026'
    }
}
Describe 'Essai en vrai 09/12 (g78) : une tâche vieille de plusieurs heures ne bloque pas « encore »' {
    It '« encore » reprend la dernière vraie demande, même avec une tâche de la veille encore « active »' {
        $hAvant = @($historique); $historique.Clear(); $tAvant = $script:tache
        try {
            $script:tache = [ordered]@{ objectif = 'tu peux faire l''étape 5'; fiche = 'aucune'; debut = (Get-Date).AddHours(-9).ToString('o'); maj = (Get-Date).AddHours(-9).ToString('o'); fini = $false; indexHisto = 0; derniere = '' }
            [void]$historique.Add(@{ role = 'user'; content = 'donne-moi 3 idées de prénoms pour une fille' }); [void]$historique.Add(@{ role = 'assistant'; content = 'Mon capitaine, voici trois idées : Léa, Clara et Élise.' })
            [void]$historique.Add(@{ role = 'user'; content = 'sinon combien de degrés à Bordeaux demain ?' }); [void]$historique.Add(@{ role = 'assistant'; content = 'Mon capitaine, demain à Bordeaux : 7 à 13 degrés.'; source = 'code' })
            Reprise-Sans-Tache 'encore' | Should Match 'prénoms pour une fille'
            $script:tache.maj = (Get-Date).ToString('o')   # tâche récente mais abandonnée (installation ratée) : « encore » ne la concerne pas
            Reprise-Sans-Tache 'encore' | Should Match 'prénoms pour une fille'
            Reprise-Sans-Tache 'continue' | Should BeNullOrEmpty   # « continue », lui, est réclamé par la tâche récente
        } finally { $historique.Clear(); foreach ($m in $hAvant) { [void]$historique.Add($m) }; $script:tache = $tAvant }
    }
}
Describe 'Essai en vrai 09/12 (g03) : « vire-le » après une installation est une désinstallation' {
    It 'virer / enlever / retirer un logiciel va vers l''outil d''installation, pas vers un fichier' {
        $hAvant = @($historique); $historique.Clear()
        try {
            [void]$historique.Add(@{ role = 'user'; content = 'tu peux me mettre sumatra pdf sur le pc' }); [void]$historique.Add(@{ role = 'assistant'; content = 'Mon capitaine, SumatraPDF est installé.'; source = 'pc' })
            foreach ($d in @('bon finalement vire sumatra pdf', 'bon finalement vire-le', 'enlève ce logiciel')) { (Trier-Rapide $d).fiche | Should Be 'installer-logiciel-verifie' }
            (Trier-Rapide 'retire le fichier notes.txt').fiche | Should Not Be 'installer-logiciel-verifie'
            # cas réel du rejeu : l'installation était déjà faite, la réponse ne contient pas « install »
            $historique.Clear()
            [void]$historique.Add(@{ role = 'user'; content = 'tu peux me mettre sumatra pdf sur le pc' }); [void]$historique.Add(@{ role = 'assistant'; content = 'Mon capitaine, rien à faire : SumatraPDF.SumatraPDF est déjà sur le PC (rien à faire) :'; source = 'pc' })
            (Trier-Rapide 'bon finalement vire-le').fiche | Should Be 'installer-logiciel-verifie'
            $historique.Clear()
            (Trier-Rapide 'vire sumatra pdf').fiche | Should Not Be 'installer-logiciel-verifie'   # sans installation avant et sans mot « logiciel » : on ne devine pas
        } finally { $historique.Clear(); foreach ($m in $hAvant) { [void]$historique.Add($m) } }
    }
}
Describe 'Essai en vrai 09/12 (g03) : « vire-le » sait de QUEL logiciel on parle (jamais celui de l''exemple de la fiche)' {
    It 'le pronom est remplacé par le logiciel cité juste avant, même après « mets-moi X sur le pc »' {
        $hAvant = @($historique); $historique.Clear()
        try {
            [void]$historique.Add(@{ role = 'user'; content = 'tu peux me mettre sumatra pdf sur le pc' }); [void]$historique.Add(@{ role = 'assistant'; content = 'Mon capitaine, rien à faire : déjà sur le PC.'; source = 'pc' })
            Objet-De-Demande 'tu peux me mettre sumatra pdf sur le pc' | Should Be 'sumatra pdf'
            Objet-De-Demande 'mets le son à 20' | Should BeNullOrEmpty
            Pronom-Remplace 'bon finalement vire-le' | Should Match '^vire sumatra pdf'
        } finally { $historique.Clear(); foreach ($m in $hAvant) { [void]$historique.Add($m) } }
    }
}