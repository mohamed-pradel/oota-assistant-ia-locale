# Tests unitaires des fonctions SANS IA d'assistant.ps1 (16/11/2026) : style, calculs, outils, preuves de fin, modifications
# AVANT/APRÈS, aide après erreur, mémoire de conversation. Rien n'est lancé sur le PC en dehors du dossier de test.
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_tests_fonctions.json'
Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
$ancienDossier = Get-Location
. (Join-Path $projet 'assistant.ps1')
Set-Location $ancienDossier

Describe 'Style des réponses' {
    It 'Tutoyer : « Pouvez-vous » -> « Peux-tu »' { Tutoyer 'Pouvez-vous me dire ?' | Should BeExactly 'Peux-tu me dire ?' }
    It 'Tutoyer : « Vous avez raison » -> « Tu as raison »' { Tutoyer 'Vous avez raison.' | Should BeExactly 'Tu as raison.' }
    It 'Tutoyer : impératif « Placez-le » -> « Place-le »' { Tutoyer 'Placez-le au soleil.' | Should BeExactly 'Place-le au soleil.' }
    It 'Tutoyer : « vos fichiers » -> « tes fichiers »' { Tutoyer 'Regarde vos fichiers.' | Should BeExactly 'Regarde tes fichiers.' }
    It 'Tutoyer : un texte déjà tutoyé ne change pas' { Tutoyer 'Tu as 3 jeux, assez de place.' | Should BeExactly 'Tu as 3 jeux, assez de place.' }
    It 'Ajouter-Capitaine : « J''ai trouvé » -> « Mon capitaine, j''ai trouvé »' { Ajouter-Capitaine "J'ai trouvé 3 fichiers." | Should BeExactly "Mon capitaine, j'ai trouvé 3 fichiers." }
    It 'Ajouter-Capitaine : un nom propre garde sa majuscule' { Ajouter-Capitaine 'Python est installé.' | Should BeExactly 'Mon capitaine, Python est installé.' }
    It 'Ajouter-Capitaine : déjà là -> seulement la minuscule après la virgule' { Ajouter-Capitaine 'Mon capitaine, Voici la liste.' | Should BeExactly 'Mon capitaine, voici la liste.' }
    It 'Ajouter-Capitaine : une liste commence à la ligne' { Ajouter-Capitaine '- un' | Should BeExactly "Mon capitaine :`n- un" }
    It 'Dates-Lisibles : 2026-11-16 10:28 -> 16/11/2026 à 10 h 28' { Dates-Lisibles 'le 2026-11-16 10:28' | Should BeExactly 'le 16/11/2026 à 10 h 28' }
}

Describe 'Calculs faits par le PC (pas de tête)' {
    It '12 fois 12 = 144' { (Calculer 'combien font 12 fois 12').resultat | Should Be '144' }
    It '15 % de 200 = 30' { (Calculer 'calcule 15 % de 200').resultat | Should Be '30' }
    It 'racine carrée de 81 = 9' { (Calculer 'racine carrée de 81').resultat | Should Be '9' }
    It 'virgule française : 12,5 + 2 = 14,5' { (Calculer '12,5 + 2').resultat | Should Be '14,5' }
    It 'pas de calcul dans une phrase sans chiffres' { Calculer 'bonjour oOTA' | Should BeNullOrEmpty }
    It 'heure d''arrivée : 22 h + 3 h 30 = 1 h 30 le lendemain' {
        $r = Calculer-Heure "je pars à 22h, le vol dure 3h30, à quelle heure j'arrive ?"
        $r.resultat | Should Be '1 h 30'; $r.texte | Should Match 'lendemain'
    }
    It 'heure de départ : arriver à 9 h avec 45 min de trajet -> 8 h 15' { (Calculer-Heure "je dois arriver à 9h et le trajet dure 45 min, à quelle heure partir ?").resultat | Should Be '8 h 15' }
    It 'Estimer-Tokens : ~3 caractères par token' { Estimer-Tokens ('a' * 30) | Should Be 10 }
}

Describe 'Expert choisi selon le sujet' {
    It 'lettre de motivation -> rédaction' { Sujet-Expert 'rédige une lettre de motivation pour un poste de vendeur' | Should Be 'redaction' }
    It 'équation -> maths' { Sujet-Expert "résous l'équation 2x + 3 = 7" | Should Be 'maths' }
    It 'question générale -> explication' { Sujet-Expert 'explique la photosynthèse' | Should Be 'explication' }
    It 'page .html -> code' { Sujet-Expert 'renvoie la page complète index.html' | Should Be 'code' }
    It 'experts.json : chaque expert a un modèle' {
        $conf = [IO.File]::ReadAllText((Join-Path $projet 'experts.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json
        foreach ($e in $conf.experts.PSObject.Properties) { $e.Value.modele | Should Not BeNullOrEmpty }
    }
}

Describe 'Mémoire du modèle (Ajuster-Contexte)' {
    It 'une conversation courte passe telle quelle' {
        $m = @(@{ role = 'system'; content = 'sys' }, @{ role = 'user'; content = 'salut' })
        $r = Ajuster-Contexte $m 8192   # (renvoie la liste « emballée » : pas de @() autour)
        $r.Count | Should Be 2
    }
    It 'trop longue : les plus vieux échanges partent, le système et la dernière demande restent' {
        $m = @(@{ role = 'system'; content = 'sys' }) + @(1..20 | ForEach-Object { @{ role = 'user'; content = ('vieux ' * 400) } }) + @(@{ role = 'user'; content = 'DERNIERE' })
        $r = Ajuster-Contexte $m 4096 6>$null
        $r[0].content | Should Be 'sys'; $r[-1].content | Should Be 'DERNIERE'
        $r.Count | Should BeLessThan $m.Count
    }
    It 'l''historique d''origine n''est pas modifié' {
        $m = @(@{ role = 'user'; content = ('x' * 30000) })
        Ajuster-Contexte $m 4096 6>$null | Out-Null
        $m[0].content.Length | Should Be 30000
    }
}

Describe 'Appels d''outils écrits par le modèle' {
    $outil = [pscustomobject]@{ nom = 'mesurer'; requis = @('dossier')
        parametres = [pscustomobject]@{ dossier = [pscustomobject]@{}; operation = [pscustomobject]@{ enum = @('compter', 'plus-gros') } } }
    It 'Lire-Json-Souple : bloc ```json' { (Lire-Json-Souple "``````json`n{`"a`": 1}`n``````").a | Should Be 1 }
    It 'Lire-Json-Souple : guillemets simples et virgule en trop' { (Lire-Json-Souple "{'a': 'b',}").a | Should Be 'b' }
    It 'Lire-Json-Souple : clé sans guillemets' { (Lire-Json-Souple '{a: 1}').a | Should Be 1 }
    It 'Lire-Json-Souple : pas du JSON -> rien' { Lire-Json-Souple 'pas du json' | Should BeNullOrEmpty }
    It 'Valeur : objet, table ou rien' {
        Valeur ([pscustomobject]@{ x = 'o' }) 'x' | Should Be 'o'; Valeur @{ x = 't' } 'x' | Should Be 't'; Valeur $null 'x' | Should Be ''
    }
    It 'Verifier-Arguments : paramètre obligatoire manquant' { (Verifier-Arguments $outil '{"operation":"compter"}').erreur | Should Match 'dossier' }
    It 'Verifier-Arguments : valeur hors liste refusée' { (Verifier-Arguments $outil '{"dossier":"D","operation":"supprimer"}').erreur | Should Match "n'est pas une valeur permise" }
    It 'Verifier-Arguments : la casse est corrigée (PLUS-GROS -> plus-gros)' {
        $r = Verifier-Arguments $outil '{"dossier":"D","operation":"PLUS-GROS"}'
        $r.erreur | Should Be ''; $r.args['operation'] | Should BeExactly 'plus-gros'
    }
    It 'Verifier-Arguments : pas du JSON' { (Verifier-Arguments $outil 'n''importe quoi').erreur | Should Match 'illisibles' }
    It 'Appel-Dans-Texte : appel écrit dans le texte de la réponse' {
        (Appel-Dans-Texte $outil 'Je lance {"name":"mesurer","arguments":{"dossier":"Documents"}} maintenant').dossier | Should Be 'Documents'
    }
    It 'Appel-Dans-Texte : arguments donnés comme du texte JSON' { (Appel-Dans-Texte $outil '{"name":"mesurer","arguments":"{\"dossier\":\"D\"}"}').dossier | Should Be 'D' }
    It 'Appel-Dans-Texte : un autre outil est ignoré' { Appel-Dans-Texte $outil '{"name":"autre","arguments":{"dossier":"D"}}' | Should BeNullOrEmpty }
}

Describe 'outils.json : chaque outil est complet et ses scripts existent' {
    $outils = @(Lire-Outils)
    It 'au moins 12 outils' { $outils.Count | Should BeGreaterThan 11 }
    foreach ($o in $outils) {
        It "$($o.nom) : nom, commande, script présent" {
            $o.nom | Should Not BeNullOrEmpty
            @($o.commande).Count | Should BeGreaterThan 0
            foreach ($a in @($o.commande)) {
                $v = $a.Replace('{fiches}', $dossierFiches).Replace('{projet}', $dossier)
                if ($v -match '\.(ps1|py)$') { Test-Path -LiteralPath $v | Should Be $true }
            }
            foreach ($r in @($o.requis | Where-Object { $_ })) { $o.parametres.PSObject.Properties.Name -contains $r | Should Be $true }
        }
    }
}

Describe 'Executer-Outil' {
    It 'en simulation, un outil qui modifie le PC n''est PAS lancé' {
        $Simuler = $true
        $o = [pscustomobject]@{ nom = 'danger'; commande = @('cmd', '/c', 'echo', 'NE-DOIT-PAS-TOURNER'); modifie_pc = $true }
        $r = Executer-Outil $o @{} 6>$null
        $r.simule | Should Be $true; $r.sortie | Should Not Match 'NE-DOIT-PAS-TOURNER'
    }
    It 'un outil en lecture est lancé avec ses paramètres' {
        $Simuler = $true
        $o = [pscustomobject]@{ nom = 'echo'; commande = @('cmd', '/c', 'echo', 'valeur={texte}'); modifie_pc = $false }
        $r = Executer-Outil $o @{ texte = 'bonjour' } 6>$null
        $r.ok | Should Be $true; $r.sortie | Should Match 'valeur=bonjour'
    }
    It 'un code de sortie non nul = échec' {
        $o = [pscustomobject]@{ nom = 'rate'; commande = @('cmd', '/c', 'exit', '3'); modifie_pc = $false }
        (Executer-Outil $o @{} 6>$null).ok | Should Be $false
    }
    It 'une sortie qui commence par ÉCHEC = échec (outil PowerShell, comme les vrais)' {
        $s = Join-Path $TestDrive 'echec.ps1'; [IO.File]::WriteAllText($s, "'ÉCHEC : rien trouvé'", (New-Object Text.UTF8Encoding $true))
        $o = [pscustomobject]@{ nom = 'rate'; commande = @('powershell', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $s); modifie_pc = $false }
        (Executer-Outil $o @{} 6>$null).ok | Should Be $false
    }
}

Describe 'Preuves avant de dire « c''est fait »' {
    It 'chiffres sans aucune mesure -> suspects' { Chiffres-Sans-Preuve 'Il reste 42 Go, plein à 91 %.' @() | Should Be $true }
    It 'chiffres absents des sorties des commandes -> suspects' { Chiffres-Sans-Preuve 'Il reste 42 Go, plein à 91 %.' @('shell|Get-PSDrive C|Free : 12,3 Go') | Should Be $true }
    It 'chiffres retrouvés dans les sorties -> justes' { Chiffres-Sans-Preuve 'Il reste 42 Go, plein à 91 %.' @('shell|Get-PSDrive C|42 Go libres, 91 % plein') | Should Be $false }
    It 'pas de chiffres -> rien à vérifier' { Chiffres-Sans-Preuve 'Tout va bien.' @() | Should Be $false }
    It 'réussite annoncée sans commande' { Succes-Sans-Preuve '✅ Le site est prêt.' @() | Should Match 'aucune commande' }
    It 'réussite annoncée alors que la dernière commande a échoué' { Succes-Sans-Preuve '✅ Le site est prêt.' @('shell|php bin/console|[critical] error: could not find driver') | Should Match 'a échoué' }
    It 'page testée avec CODE HTTP : 200 -> prouvé' { Succes-Sans-Preuve '✅ Le site est prêt.' @('pc__tester_page|http://127.0.0.1:8000|CODE HTTP : 200') | Should Be '' }
    It 'un compte rendu qui parle d''erreur n''annonce pas de réussite' { Succes-Sans-Preuve 'Il reste une erreur.' @() | Should Be '' }
    It 'fichier annoncé « créé » mais absent' { Verifier-Annonces "J'ai créé C:\dossier-qui-n-existe-pas\x.txt" | Should Be 'C:\dossier-qui-n-existe-pas\x.txt' }
    It 'fichier annoncé « créé » et présent' { $f = Join-Path $TestDrive 'ok.txt'; Set-Content $f 'x'; @(Verifier-Annonces "J'ai créé $f").Count | Should Be 0 }
    It '« je n''ai pas pu créer » n''est pas une annonce' { @(Verifier-Annonces "Je n'ai pas pu créer C:\nope\x.txt").Count | Should Be 0 }
    It 'Raison-Non-Prouvee : pas de compte rendu' { $script:tache = @{ objectif = 'x' }; Raison-Non-Prouvee '' @() | Should Match 'pas de compte rendu' }
    It 'Raison-Non-Prouvee : un plan n''est pas une fin' { $script:tache = @{ objectif = 'x' }; Raison-Non-Prouvee 'Ensuite je vais lancer le serveur.' @('shell|a|b') | Should Match 'encore quelque chose' }
    It 'Raison-Non-Prouvee : « erreur » dans le compte rendu' { $script:tache = @{ objectif = 'range mes photos' }; Raison-Non-Prouvee '✅ fini, mais une erreur sur 2 photos.' @('shell|a|b') | Should Match 'problème' }
}

Describe 'Modifications de code par blocs AVANT / APRÈS' {
    $code = "ligne a`nligne b`nligne c"
    It 'un bloc trouvé une fois est appliqué' {
        $r = Appliquer-Modifs $code "<<<<<<< AVANT`nligne b`n=======`nligne B`n>>>>>>> APRÈS"
        $r.appliques | Should Be 1; $r.code | Should BeExactly "ligne a`nligne B`nligne c"
    }
    It 'un bloc introuvable est signalé, le code ne change pas' {
        $r = Appliquer-Modifs $code "<<<<<<< AVANT`nligne z`n=======`nligne Z`n>>>>>>> APRÈS"
        $r.appliques | Should Be 0; $r.rates.Count | Should Be 1; $r.code | Should BeExactly $code
    }
    It '16/11 : un changement de casse seulement (score -> Score) est appliqué pour de vrai' {
        $r = Appliquer-Modifs "let score = 0;" "<<<<<<< AVANT`nlet score = 0;`n=======`nlet Score = 0;`n>>>>>>> APRÈS"
        $r.appliques | Should Be 1; $r.code | Should BeExactly 'let Score = 0;'
    }
    It 'une modification déjà faite n''est pas un échec' { (Appliquer-Modifs "ligne a`nligne B" "<<<<<<< AVANT`nligne b`n=======`nligne B`n>>>>>>> APRÈS").appliques | Should Be 1 }
    It 'les espaces et guillemets différents ne bloquent pas' {
        $r = Appliquer-Modifs "var x = `"a`";`nvar y = 2;" "<<<<<<< AVANT`nvar x = 'a'`n=======`nvar x = 'b';`n>>>>>>> APRÈS"
        $r.appliques | Should Be 1; $r.code | Should Match "var x = 'b';"
    }
    It 'les fins de ligne Windows (CRLF) sont gardées' {
        (Appliquer-Modifs "a`r`nb`r`nc" "<<<<<<< AVANT`nb`n=======`nB`n>>>>>>> APRÈS").code | Should BeExactly "a`r`nB`r`nc"
    }
    It 'Lignes-Proches montre où ressemble le bloc raté' { Lignes-Proches "un`ndeux`ntrois`nquatre" "deux`ntroiz" | Should Match 'deux' }
}

Describe 'Aide après une erreur de commande (Aide-Erreur)' {
    It 'commande Linux -> équivalent PowerShell' { Aide-Erreur 'shell' 'ls -la' "ls : le terme 'ls' n'est pas reconnu" | Should Match 'Get-ChildItem' }
    It 'extension PHP manquante -> pc__php_extensions avec son nom' { Aide-Erreur 'shell' 'php bin/console' 'Please install the "intl" extension' | Should Match 'pc__php_extensions.*intl' }
    It 'erreur 500 -> pc__tester_page' { Aide-Erreur 'shell' 'Invoke-WebRequest http://x' '(500) Erreur interne du serveur' | Should Match 'pc__tester_page' }
    It '&& -> ;' { Aide-Erreur 'shell' 'a && b' "Le jeton « && » n'est pas un séparateur d'instruction valide" | Should Match 'PowerShell 5.1 ne connaît pas &&' }
    It 'accès refusé -> pas de droits administrateur' { Aide-Erreur 'shell' 'Set-Content C:\Windows\x' 'Accès refusé' | Should Match 'droits administrateur' }
    It 'chemin avec espace sans guillemets' { Aide-Erreur 'shell' 'Get-ChildItem C:\Program Files\PHP' "Impossible de trouver le chemin « C:\Program »" | Should Match 'guillemets' }
    It 'une fiche appelée comme un outil -> load_skill' { Aide-Erreur 'lister-jeux-installes' '' '' | Should Match 'load_skill' }
    It 'rien de connu -> pas d''aide' { Aide-Erreur 'shell' 'Get-Date' '16/11/2026' | Should Be '' }
}

Describe 'Questions sur la conversation' {
    It 'question de capacité' { Est-Question-Capacite "tu serais capable d'installer VLC ?" | Should Be $true }
    It 'un ordre n''est pas une question de capacité' { Est-Question-Capacite 'installe VLC' | Should Be $false }
    It '« tu as créé le fichier ? » parle de ce qu''oOTA a fait' { $historique = New-Object System.Collections.ArrayList; Parle-De-La-Conversation 'tu as créé le fichier ?' | Should Be $true }
}

Describe 'Mémoire de la conversation (fichier)' {
    It 'Sauver puis Charger : messages et tâche en cours retrouvés' {
        $fichierConversation = Join-Path $TestDrive 'conv.json'
        $historique = New-Object System.Collections.ArrayList
        [void]$historique.Add(@{ role = 'user'; content = 'installe le projet' }); [void]$historique.Add(@{ role = 'assistant'; content = 'MariaDB lancé.'; source = 'pc' })
        $script:tache = [ordered]@{ objectif = 'installe le projet'; maj = (Get-Date).ToString('o'); fini = $false }
        Sauver-Conversation
        $historique = New-Object System.Collections.ArrayList; $script:tache = $null
        Charger-Conversation 6>$null
        $historique.Count | Should Be 2
        $historique[1].source | Should Be 'pc'
        $script:tache.objectif | Should Be 'installe le projet'
    }
    It 'une conversation de plus de 24 h est oubliée' {
        $fichierConversation = Join-Path $TestDrive 'vieille.json'
        @{ date = (Get-Date).AddHours(-30).ToString('o'); messages = @(@{ role = 'user'; content = 'vieux' }) } | ConvertTo-Json | Set-Content $fichierConversation -Encoding UTF8
        $historique = New-Object System.Collections.ArrayList
        Charger-Conversation 6>$null
        $historique.Count | Should Be 0
    }
}
