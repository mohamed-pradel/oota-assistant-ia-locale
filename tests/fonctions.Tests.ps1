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
    # bilan du 19/11 : « Mon capitaine, léonard de Vinci a peint la Joconde »
    It 'Ajouter-Capitaine : un nom propre hors de toute liste garde sa majuscule (Léonard, Rome, Emmanuel)' {
        Ajouter-Capitaine 'Léonard de Vinci a peint la Joconde.' | Should BeExactly 'Mon capitaine, Léonard de Vinci a peint la Joconde.'
        Ajouter-Capitaine 'Rome compte 2,7 millions d''habitants.' | Should BeExactly "Mon capitaine, Rome compte 2,7 millions d'habitants."
        Ajouter-Capitaine 'Emmanuel Macron est président.' | Should BeExactly 'Mon capitaine, Emmanuel Macron est président.'
    }
    It 'Ajouter-Capitaine : les petits mots de début de phrase passent en minuscule (La, Une, Voici, À, Il y)' {
        Ajouter-Capitaine 'La RAM est pleine.' | Should BeExactly 'Mon capitaine, la RAM est pleine.'
        Ajouter-Capitaine 'Une araignée a huit pattes.' | Should BeExactly 'Mon capitaine, une araignée a huit pattes.'
        Ajouter-Capitaine 'À Paris, il pleut.' | Should BeExactly 'Mon capitaine, à Paris, il pleut.'
        Ajouter-Capitaine 'Il y a 3 jeux.' | Should BeExactly 'Mon capitaine, il y a 3 jeux.'
    }
    It 'Ajouter-Capitaine : un sigle en capitales reste intact (LED, SA)' { Ajouter-Capitaine 'LED rouge allumée.' | Should BeExactly 'Mon capitaine, LED rouge allumée.' }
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

Describe 'Lenteur : verdict calculé par oOTA, mise en phrases sans invention (idée n°48, 17/11/2026)' {
    function M([int]$cpu = 10, [double]$libre = 8, [double]$disque = 100, [int]$occ = 5, [double]$jours = 1, $temp = $null, $cpuTop = @(), $ramTop = @([pscustomobject]@{ nom = 'chrome'; go = 2.5 })) {
        [pscustomobject]@{ cpu = $cpu; coeurs = 8; cpuTop = $cpuTop; ramTotGo = 16; ramLibreGo = $libre; ramTop = $ramTop; disqueOcc = $occ; libreGo = $disque; tailleGo = 475; jours = $jours; tempC = $temp }
    }
    It 'tout va bien -> « rien d''anormal », aucune cause inventée' {
        $v = Verdict-Lenteur (M)
        $v.normal | Should Be $true
        $v.constats[0] | Should Match "rien d'anormal.*processeur \(10 %\).*mémoire \(50 %\)"
        (Texte-Verdict $v) | Should Not Match '(?i)poussi|virus|ventilat'
    }
    It 'cas réel du 16/11 : 42 Go libres sur 475 Go n''est PAS une cause' {
        (Verdict-Lenteur (M -disque 42)).normal | Should Be $true
    }
    It 'processeur pris par un programme -> nommé, avec son chiffre, et l''action de le fermer' {
        $v = Verdict-Lenteur (M -cpu 92 -cpuTop @([pscustomobject]@{ nom = 'MsMpEng'; pct = 61.4 }))
        $v.constats[0] | Should Match 'très occupé \(92 %\) : surtout MsMpEng \(61 %\)'
        $v.actions[0] | Should Match 'ferme MsMpEng'
    }
    It 'mémoire pleine, disque presque plein, pas redémarré depuis 9 jours, très chaud : 4 constats' {
        $v = Verdict-Lenteur (M -libre 1 -disque 6.2 -jours 9.4 -temp 91)
        $v.normal | Should Be $false
        ($v.constats -join ' | ') | Should Match 'presque pleine \(94 %\).*chrome \(2[,.]5 Go\)'
        ($v.constats -join ' | ') | Should Match 'très peu de place sur C: \(6[,.]2 Go\)'
        ($v.constats -join ' | ') | Should Match 'redémarré depuis 9 jours'
        ($v.constats -join ' | ') | Should Match 'très chaud \(91 °C\)'
    }
    It 'Phrase-Fidele : refuse un chiffre ou une cause absents, accepte une reformulation fidèle' {
        $aut = "Processeur : 10 %. RAM 50 %.`nRien d'anormal mesuré en ce moment."
        Phrase-Fidele "Ton PC va bien : le processeur est à 10 % et la mémoire à 50 %." $aut | Should Be $true
        Phrase-Fidele "Le disque est occupé à 91 % sur 31,8 Go." $aut | Should Be $false
        Phrase-Fidele "Pense à enlever la poussière des ventilateurs." $aut | Should Be $false
        Phrase-Fidele "C'est peut-être une mise à jour Windows." $aut | Should Be $false
    }
}

Describe 'Réponse d''un outil tutoyée (17/11/2026)' {
    It 'la réponse finale du modèle après l''outil passe au tutoiement' {
        $script:n = 0
        Mock Envoyer { $script:n++; if ($script:n -eq 1) { [pscustomobject]@{ message = [pscustomobject]@{ content = ''; tool_calls = @([pscustomobject]@{ function = [pscustomobject]@{ name = 'echo'; arguments = [pscustomobject]@{ texte = 'x' } } }) } } } else { [pscustomobject]@{ message = [pscustomobject]@{ content = 'Il y a 3 fichiers dans vos téléchargements. Souhaitez-vous plus de détails ?' } } } }
        Mock Juger-Action { [pscustomobject]@{ ok = $true; raison = '' } }
        $o = [pscustomobject]@{ nom = 'echo'; description = 'test'; parametres = [pscustomobject]@{ texte = [pscustomobject]@{ type = 'string'; description = 'x' } }; requis = @('texte'); commande = @('cmd', '/c', 'echo', '{texte}'); modifie_pc = $false }
        $r = Lancer-Outil $o 'combien de fichiers ?' 6>$null
        $r.reponse | Should Match 'tes téléchargements'
        $r.reponse | Should Not Match '(?i)\bvos\b|souhaitez'
    }
}

Describe 'Apprendre de ses réussites : exemples pour l''outil (17/11/2026)' {
    function P([string]$demande, [bool]$ok = $true, [int]$incidents = 0, [bool]$banc = $false, [string]$nom = 'mesurer_fichiers', [bool]$juge = $true) {
        $e = @(@{ quoi = 'decision'; type = 'action' }, @{ quoi = 'outil'; nom = $nom; ok = $ok; params = @{ dossier = 'Téléchargements'; operation = 'compter' } }, @{ quoi = 'juge'; ok = $juge })
        ([ordered]@{ date = '2026-11-17T10:00:00'; demande = $demande; etapes = $e; incidents = $incidents; banc = $banc } | ConvertTo-Json -Compress -Depth 5)
    }
    It 'seules les vraies réussites proches servent d''exemple (pas un échec, un incident, le banc, un reproche, un autre outil)' {
        $ancien = $fichierParcours; $script:fichierParcours = Join-Path $TestDrive 'p-ex.jsonl'
        try {
            @((P 'combien de fichiers dans mes téléchargements ?'), (P 'combien de fichiers dans le bureau' -ok $false), (P 'combien de fichiers images ?' -incidents 1),
              (P 'combien de fichiers vidéos' -banc $true), (P 'combien de fichiers musique'), ('{"date":"2026-11-17T10:01:00","demande":"non c''est faux","etapes":[]}'),
              (P 'combien de fichiers pdf' -juge $false), (P 'combien de fichiers dans mes documents' -nom 'chercher_documents')) | Set-Content $script:fichierParcours -Encoding UTF8
            $ex = @(Exemples-Reussis 'mesurer_fichiers' 'combien de fichiers dans mes documents ?')
            $ex.Count | Should Be 1
            $ex[0] | Should Match '^« combien de fichiers dans mes téléchargements \? » -> mesurer_fichiers \{.*"operation":"compter"'
            @(Exemples-Reussis 'mesurer_fichiers' 'quelle heure est-il').Count | Should Be 0    # sans rapport : rien
        } finally { $script:fichierParcours = $ancien }
    }
    It 'pas de parcours : pas d''exemple, pas d''erreur' {
        $ancien = $fichierParcours; $script:fichierParcours = Join-Path $TestDrive 'absent.jsonl'
        try { @(Exemples-Reussis 'mesurer_fichiers' 'combien de fichiers').Count | Should Be 0 } finally { $script:fichierParcours = $ancien }
    }
}

Describe 'Parcours complet de chaque demande (idée n°17, 17/11/2026)' {
    It 'début, étapes (outil, juge, réponse) et fin : une ligne JSON avec le chemin et les incidents' {
        $ancien = $fichierParcours; $script:fichierParcours = Join-Path $TestDrive 'parcours.jsonl'; $Simuler = $false
        try {
            Debut-Parcours 'ferme ping'
            Etape-Parcours 'decision' @{ type = 'action'; fiche = 'fermer-programme'; outil = 'fermer_programme' }
            $o = [pscustomobject]@{ nom = 'echo'; commande = @('cmd', '/c', 'echo', 'FERMÉ {nom}'); modifie_pc = $false }
            (Executer-Outil $o @{ nom = 'ping' } 6>$null).ok | Should Be $true
            Etape-Parcours 'juge' @{ sur = 'echo'; ok = $false; raison = 'à côté' }
            Noter 'ferme ping' 'outil' 'Fait, ping est fermé.'
            Fin-Parcours
            $l = @(Get-Content $script:fichierParcours -Encoding UTF8)
            $l.Count | Should Be 1
            $p = $l[0] | ConvertFrom-Json
            $p.demande | Should Be 'ferme ping'
            $p.chemin | Should Be 'decision > outil > juge > reponse'
            $p.incidents | Should Be 1
            @($p.etapes)[1].args | Should Match 'FERMÉ ping'
            @($p.etapes)[1].ok | Should Be $true
            @($p.etapes)[3].texte | Should Be 'Fait, ping est fermé.'
            $script:parcours | Should BeNullOrEmpty   # fini : plus rien ne s'ajoute
        } finally { $script:fichierParcours = $ancien }
    }
    It 'sans parcours en cours (fonctions appelées seules), rien n''est écrit ni cassé' {
        $ancien = $fichierParcours; $script:fichierParcours = Join-Path $TestDrive 'parcours2.jsonl'
        try { $script:parcours = $null; Etape-Parcours 'outil' @{ ok = $true }; Fin-Parcours; Test-Path $script:fichierParcours | Should Be $false }
        finally { $script:fichierParcours = $ancien }
    }
    It 'en banc (-Simuler), la ligne est marquée banc' {
        $ancien = $fichierParcours; $script:fichierParcours = Join-Path $TestDrive 'parcours3.jsonl'; $Simuler = $true
        try { Debut-Parcours 'x'; Fin-Parcours; (Get-Content $script:fichierParcours -Encoding UTF8 | ConvertFrom-Json).banc | Should Be $true }
        finally { $script:fichierParcours = $ancien; $Simuler = $false }
    }
    It 'Traiter note le parcours même si la demande plante en route' {
        $ancien = $fichierParcours; $script:fichierParcours = Join-Path $TestDrive 'parcours4.jsonl'
        Mock Traiter-Demande { Etape-Parcours 'decision' @{ type = 'simple' }; throw 'panne' }
        try { { Traiter 'bonjour' } | Should Throw; (Get-Content $script:fichierParcours -Encoding UTF8 | ConvertFrom-Json).chemin | Should Be 'decision' }
        finally { $script:fichierParcours = $ancien }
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
    It 'les options -E -P de Python ne cachent pas la lecture (ranger_photos simuler, 17/11)' {
        $Simuler = $true
        $s = Join-Path $TestDrive 'photos.ps1'; [IO.File]::WriteAllText($s, '"lu : $args"', (New-Object Text.UTF8Encoding $true))
        $o = [pscustomobject]@{ nom = 'photos'; commande = @('powershell', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $s, '-E', '-P', 'simuler', '{dossier}'); modifie_pc = $true; lecture_si = '^simuler\b' }
        $r = Executer-Outil $o @{ dossier = 'C:\x' } 6>$null
        $r.simule | Should Be $false; $r.sortie | Should Match 'simuler C:\\x'
    }
    It 'simulation puis vraie action dans le même tour : la vraie attend l''accord (photos, 17/11)' {
        $Simuler = $false; $script:simulesDuTour = @{}
        $s = Join-Path $TestDrive 'copie.ps1'; [IO.File]::WriteAllText($s, '"fait : $args"', (New-Object Text.UTF8Encoding $true))
        $o = [pscustomobject]@{ nom = 'photos2'; commande = @('powershell', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $s, '{action}'); modifie_pc = $true; lecture_si = '^simuler\b'; confirmer_apres_simulation = $true }
        (Executer-Outil $o @{ action = 'simuler' } 6>$null).sortie | Should Match 'fait : simuler'
        $r = Executer-Outil $o @{ action = 'copier' } 6>$null
        $r.simule | Should Be $true; $r.sortie | Should Match "RIEN N'A ÉTÉ LANCÉ"
        $script:simulesDuTour = @{}   # tour suivant (« oui vas-y ») : la copie part
        (Executer-Outil $o @{ action = 'copier' } 6>$null).sortie | Should Match 'fait : copier'
        $script:accordDonne = $true   # « oui vas-y » : même après une nouvelle simulation dans ce tour, la copie part
        (Executer-Outil $o @{ action = 'simuler' } 6>$null) | Out-Null
        (Executer-Outil $o @{ action = 'copier' } 6>$null).sortie | Should Match 'fait : copier'
        $script:accordDonne = $false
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
    # 20/11 (jeu du serpent v2) : l'ancien jeu modifié et testé à la place de la v2, puis « validée par le test »
    It 'Jetons-Version : « serpent-v2 », « version 3 », « serpent 2 »' {
        Jetons-Version 'lance moi le jeux serpent-v2' | Should Be 'v2'
        Jetons-Version 'ouvre la version 3 du jeu' | Should Be 'v3'
        Jetons-Version 'la nouvelle création du jeu du serpent 2' | Should Be 'v2'
        @(Jetons-Version 'ajoute 2 vies au serpent').Count | Should Be 0
    }
    It 'Page-Non-Prouvee : la demande dit v2, Goose a travaillé sur un autre fichier' {
        $b = Join-Path $env:TEMP 'oota_test_bureau'; New-Item -ItemType Directory -Force $b | Out-Null
        'x' | Set-Content (Join-Path $b 'oota_jeu_serpent_v2.html'); 'x' | Set-Content (Join-Path $b 'Jeu du serpent (oOTA).html')
        $vieux = Join-Path $b 'Jeu du serpent (oOTA).html'
        $a = @("edit|{`"path`":`"$($vieux -replace '\\','\\')`",`"before`":`"a`"}|ok", "shell|node tester_web.js `"$vieux`"|{`"statut`":`"ok`"}")
        Page-Non-Prouvee $a 'lance moi le jeu serpent-v2' $b | Should Match 'oota_jeu_serpent_v2\.html'
        Remove-Item $b -Recurse -Force
    }
    It 'Page-Non-Prouvee : page modifiée puis pas retestée -> refus' {
        Page-Non-Prouvee @('edit|{"path":"C:\\Users\\x\\Desktop\\jeu.html","before":"a"}|ok') 'corrige le jeu' $env:TEMP | Should Match 'pas retesté'
    }
    It 'Page-Non-Prouvee : test APRÈS la modification mais « echec » -> refus avec le résumé' {
        $a = @('edit|{"path":"C:\\Users\\x\\Desktop\\jeu.html","before":"a"}|ok', 'shell|node tester_web.js "C:\Users\x\Desktop\jeu.html"|{"statut":"echec","resume":"les flèches ne font rien"}')
        Page-Non-Prouvee $a 'corrige le jeu' $env:TEMP | Should Match 'les flèches ne font rien'
    }
    It 'Page-Non-Prouvee : test avant la modification ne compte pas ; test ok après -> prouvé' {
        $t = 'shell|node tester_web.js "C:\Users\x\Desktop\jeu.html"|{"statut":"ok"}'; $e = 'edit|{"path":"C:\\Users\\x\\Desktop\\jeu.html","before":"a"}|ok'
        Page-Non-Prouvee @($t, $e) 'corrige le jeu' $env:TEMP | Should Match 'pas retesté'
        Page-Non-Prouvee @($e, $t) 'corrige le jeu' $env:TEMP | Should BeNullOrEmpty
    }
    It 'Trier-Rapide : « yu la cree quant ce jeu du serpen-v2 » = la date du fichier, pas du code' {
        (Trier-Rapide 'yu la cree quant ce jeu du serpen-v2 ').sujet | Should Be 'date-realisation'
    }
    It 'Trier-Rapide : « lance la nouvelle création du jeu du serpent 2 » n''ouvre pas l''ancien fichier' {
        (Trier-Rapide 'ok lance la nouvelle creation du jeux du serpent 2').sujet | Should Not Be 'ouvrir-realisation'
    }
    It 'Page-Testee-Maintenant : oOTA teste elle-même la page ; un défaut refuse le « prêt »' {
        $f = Join-Path $env:TEMP 'oota_test_page_cassee.html'
        [IO.File]::WriteAllText($f, '<!DOCTYPE html><html><body><canvas id="c"></canvas><script>function ( {</script></body></html>')
        Page-Testee-Maintenant '' @($f) | Should Match 'pas une erreur du test'
        Page-Testee-Maintenant '' @('C:\nexiste\pas.html') | Should BeNullOrEmpty
        Remove-Item $f
    }
    It 'tester_web : une seule flèche inversée écrite avec if (« ArrowUp && direction.y !== 0 ») est vue' {
        $f = Join-Path $env:TEMP 'oota_test_fleche.html'
        [IO.File]::WriteAllText($f, "<!DOCTYPE html><html><body><script>let direction={x:0,y:0};document.addEventListener('keydown',e=>{ if (e.key === 'ArrowUp' && direction.y !== 0) direction={x:0,y:-1}; else if (e.key === 'ArrowDown' && direction.y !== -1) direction={x:0,y:1}; });</script></body></html>")
        $r = (& node (Join-Path $projet 'equipe\tester_web.js') $f | Out-String) | ConvertFrom-Json
        $r.statut | Should Be 'echec'; $r.resume | Should Match 'inversées \(ArrowUp\)'
        Remove-Item $f
    }
    It 'Copier-Pages : copie les pages avant le travail de Goose, seulement pour la fiche des pages' {
        $b = Join-Path $env:TEMP 'oota_test_bureau2'; $r = Join-Path $env:TEMP 'oota_test_copies'
        New-Item -ItemType Directory -Force $b | Out-Null; 'x' | Set-Content (Join-Path $b 'jeu.html')
        Copier-Pages 'aucune' $b $r | Should BeNullOrEmpty
        $d = Copier-Pages 'creer-page-web' $b $r
        Test-Path (Join-Path $d 'jeu.html') | Should Be $true
        Remove-Item $b, $r -Recurse -Force
    }
    It 'tester_web : un jeu aux flèches sans aucune minuterie (rien ne bouge jamais) est en échec' {
        $f = Join-Path $env:TEMP 'oota_test_mort.html'
        [IO.File]::WriteAllText($f, "<!DOCTYPE html><html><body><canvas id='c' width='100' height='100'></canvas><script>const ctx=document.getElementById('c').getContext('2d');let d={x:0,y:0};function boucle(){ctx.fillRect(1,1,2,2);}document.addEventListener('keydown',e=>{ if (e.key === 'ArrowUp' && d.y === 0) d={x:0,y:-1}; });</script></body></html>")
        $res = (& node (Join-Path $projet 'equipe\tester_web.js') $f | Out-String) | ConvertFrom-Json
        $res.statut | Should Be 'echec'
        Remove-Item $f
    }
    It 'Fichiers-Cites : « mon jeu du serpent v2 … corrige-le » lit la page dont le nom porte « v2 »' {
        Mock Pages-Oota { @(Get-Item (Join-Path $env:TEMP 'oota_jeu_serpent_v2_test.html')) }
        'x' | Set-Content (Join-Path $env:TEMP 'oota_jeu_serpent_v2_test.html')
        $r = Fichiers-Cites 'dans mon jeu du serpent v2, les vies ne baissent pas. corrige-le'
        @($r.fichiers)[0] | Should Match 'oota_jeu_serpent_v2_test\.html$'
        Remove-Item (Join-Path $env:TEMP 'oota_jeu_serpent_v2_test.html')
    }
    It 'tester_web : vies affichées en chiffre seul (<span id="lives-display">) ; une mort qui enlève 2 vies est vue' {
        $res = (& node (Join-Path $projet 'equipe\tester_web.js') (Join-Path $ici 'pages\serpent-vies-en-chiffre.html') | Out-String) | ConvertFrom-Json
        $res.statut | Should Be 'echec'
        (@($res.details) -join ' ') | Should Match 'enlève 2 vies'
    }
    It 'Raison-Non-Prouvee : pas de « CODE HTTP 200 » exigé pour une page du Bureau (fiche creer-page-web)' {
        $script:tache = @{ objectif = 'corrige mon jeu, la page du serpent'; fiche = 'creer-page-web' }
        Raison-Non-Prouvee 'Le jeu est prêt.' @('shell|Get-Content x|ok') | Should Not Match 'CODE HTTP'
    }
    It 'Fichiers-Cites : « laisse tomber le serpent v2, crée un nouveau jeu v3 » ne lit pas la v2' {
        Mock Pages-Oota { @(Get-Item (Join-Path $env:TEMP 'oota_jeu_serpent_v2_test.html')) }
        'x' | Set-Content (Join-Path $env:TEMP 'oota_jeu_serpent_v2_test.html')
        Fichiers-Cites 'laisse tomber le serpent v2, crée directement un nouveau jeu du serpent v3' | Should BeNullOrEmpty
        Remove-Item (Join-Path $env:TEMP 'oota_jeu_serpent_v2_test.html')
    }
    It 'Nb-Defauts : ok = 0, syntaxe = 100, « 3 problème(s) » = 3, tests Python ratés' {
        Nb-Defauts ([pscustomobject]@{ statut = 'ok'; resume = '' }) | Should Be 0
        Nb-Defauts ([pscustomobject]@{ statut = 'echec'; resume = '1 problème(s) dans la page : erreur de syntaxe JavaScript' }) | Should Be 100
        Nb-Defauts ([pscustomobject]@{ statut = 'echec'; resume = '3 problème(s) dans la page : x' }) | Should Be 3
        Nb-Defauts ([pscustomobject]@{ statut = 'echec'; resume = '2 test(s) sur 5 réussi(s)' }) | Should Be 3
    }
    It 'Garder-Meilleure : une correction qui fait pire est signalée, la meilleure version reste' {
        $t2 = [pscustomobject]@{ statut = 'echec'; resume = '2 problème(s) dans la page' }
        $tSyn = [pscustomobject]@{ statut = 'echec'; resume = '1 problème(s) dans la page : erreur de syntaxe JavaScript' }
        $t1 = [pscustomobject]@{ statut = 'echec'; resume = '1 problème(s) dans la page' }
        $g = Garder-Meilleure $null $t2 'rep A' 'code A'; $g.pire | Should Be $false
        $g = Garder-Meilleure $g.meilleur $tSyn 'rep B' 'code B'; $g.pire | Should Be $true; $g.meilleur.code | Should Be 'code A'
        $g = Garder-Meilleure $g.meilleur $t1 'rep C' 'code C'; $g.pire | Should Be $false; $g.meilleur.code | Should Be 'code C'
    }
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
    It '20/11 : « …tu pence que tu peut le refaire… ? » (milieu de phrase, fautes) est une question' { Est-Question-Capacite "ceci est une question comme tu a deja cree une foi le jeux du seprent tu pence que tu peut le refaire une deuxième foit de a A z ?" | Should Be $true }
    It '20/11 : « tu penses que tu peux… » sans point d''interrogation n''est pas une question' { Est-Question-Capacite 'tu penses que tu peux le faire, alors fais-le' | Should Be $false }
    It '17/11 : « dis-moi, est-ce que tu es capable… ? » est une question' { Est-Question-Capacite "dis-moi, est-ce que tu es capable d'activer le point d'accès ?" | Should Be $true }
    It '17/11 : « Bonjour oOTA, est-ce que tu serais capable… ? » reste une question' { Est-Question-Capacite "Bonjour oOTA, est-ce que tu serais capable de couper le wifi ?" | Should Be $true }
    It '17/11 : le salut et le nom en tête sont enlevés, pas un salut seul' {
        Sans-Interpellation "Bonjour oOTA, tu peux désactiver le point d'accès ?" | Should Be "tu peux désactiver le point d'accès ?"
        Sans-Interpellation "Oota, baisse le son" | Should Be 'baisse le son'
        Sans-Interpellation 'Bonjour oOTA.' | Should Be 'Bonjour oOTA.'
        Sans-Interpellation 'les otages sont libres' | Should Be 'les otages sont libres'
    }
    It '17/11 : une réponse sans outil qui dit changer un réglage est repérée' {
        "Bien reçu, mon capitaine. Je désactive le point d'accès sans fil sur ton PC." | Should Match $reAffirmeReglage
        "Le point d'accès mobile est maintenant activé sur ton PC." | Should Match $reAffirmeReglage
        "Bonjour mon capitaine ! Comment va l'équipage ?" | Should Not Match $reAffirmeReglage
    }
    It '17/11 : carnet des méthodes : une tâche réussie est notée puis retrouvée pour une demande semblable' {
        $ancien = $fichierRecettes; $script:fichierRecettes = Join-Path $TestDrive 'recettes.json'
        try {
            Noter-Recette "Ferme l'outil de navigation Firefox." @('shell|Get-Process firefox|firefox 23108', 'shell|Stop-Process -Id 23108 -Force|') "Fait, mon capitaine : Firefox est fermé."
            $r = Trouver-Recette 'ferme firefox stp'
            $r | Should Not BeNullOrEmpty
            @($r.commandes)[1] | Should Be 'Stop-Process -Id 23108 -Force'
            Trouver-Recette 'installe firefox et ouvre le site de la météo' | Should BeNullOrEmpty   # autre sujet : un seul mot en commun
            Noter-Recette "active le point d'accès sans fil" @('shell|parametres.ps1 point-acces on|OK') 'Fait.'
            (Trouver-Recette "tu peux activer le point d'accès sans fil ?").demande | Should Match '^active'
            Trouver-Recette "désactive le point d'accès sans fil" | Should BeNullOrEmpty                 # action contraire
        } finally { $script:fichierRecettes = $ancien }
    }
    It '17/11 : relance du juge : la demande recopiée telle quelle, sans le but supposé par le juge' {
        $c = Consigne-Relance-Juge "réorganise les photos du dossier C:\x par date (l'utilisateur a répondu « oui » à ta question « je lance ? » : fais-le)"
        $c | Should Match 'exactement : « réorganise les photos du dossier C:\\x par date »'
        $c | Should Match 'aucune suppression'
        $c | Should Not Match 'nettoie le dossier'
    }
    It '17/11 : carnet : une tâche ratée ou une commande en erreur n''est pas notée' {
        $ancien = $fichierRecettes; $script:fichierRecettes = Join-Path $TestDrive 'recettes2.json'
        try {
            Noter-Recette 'ferme firefox' @('shell|Stop-Process -Name firefox|') "Je n'ai pas pu fermer Firefox, mon capitaine."
            Noter-Recette 'vide la corbeille' @('shell|Clear-Corbeille|Clear-Corbeille n''est pas reconnu') 'Fait.'
            # 17/11 : suppression ou déplacement que la demande ne demandait pas -> jamais une « méthode qui a marché »
            Noter-Recette 'réorganise les photos du dossier C:\x par date' @('shell|Get-ChildItem C:\x|ok', 'shell|Remove-Item "C:\x" -Recurse -Force|') 'Fait.'
            Noter-Recette 'trie mes photos par date' @('shell|Move-Item C:\x\a.jpg C:\y\|') 'Fait.'
            @(Lire-Recettes).Count | Should Be 0
            Noter-Recette 'supprime le dossier C:\x' @('shell|Remove-Item "C:\x" -Recurse|') 'Fait.'
            @(Lire-Recettes).Count | Should Be 1   # là, c'était bien la demande
        } finally { $script:fichierRecettes = $ancien }
    }
    It '17/11 : « ferme le navigateur ferfox » n''est pas du charabia' { Est-Incomprehensible 'ferme le navigateur ferfox' | Should Be $false }
    It '17/11 : une question de capacité ne lance pas un outil qui modifie le PC' {
        $script:questionCapacite = $true
        $o = [pscustomobject]@{ nom = 'essai'; commande = @('powershell', '-Command', 'Set-Content x.txt 1'); modifie_pc = $true; lecture_si = '' }
        $r = Executer-Outil $o @{}
        $script:questionCapacite = $false
        $r.simule | Should Be $true
        $r.sortie | Should Match "RIEN N'A ÉTÉ LANCÉ"
    }
    # 16/11 (bilan du soir) : « Fermez le navigateur Firefox » -> l'outil « ouvrir » a OUVERT Firefox
    It '16/11 : un outil n''est jamais choisi pour l''action inverse de la demande (fermer -> pas l''outil ouvrir)' {
        Outil-Pour 'ouvrir-programme-ou-parametre' 'Fermez le navigateur Firefox.' | Should BeNullOrEmpty
        Outil-Pour 'ouvrir-programme-ou-parametre' 'quitte steam stp' | Should BeNullOrEmpty
        Outil-Pour 'localiser' 'ferme le dossier factures' | Should BeNullOrEmpty
        (Outil-Pour 'ouvrir-programme-ou-parametre' 'ouvre la calculatrice').nom | Should Be 'ouvrir_sur_pc'
        (Outil-Pour 'ouvrir-programme-ou-parametre' 'lance Steam et arrête le son').nom | Should Be 'ouvrir_sur_pc'
        (Outil-Pour 'ouvrir-programme-ou-parametre' 'tu es là ? ouvre VLC').nom | Should Be 'ouvrir_sur_pc'
        (Outil-Pour 'ouvrir-programme-ou-parametre').nom | Should Be 'ouvrir_sur_pc'
        (Outil-Pour 'fermer-programme' 'ferme le navigateur ferfox').nom | Should Be 'fermer_programme'   # 17/11 : l'outil sûr, plus « Stop-Process -Id »
        Outil-Pour 'fermer-programme' 'ouvre firefox' | Should BeNullOrEmpty
        (Outil-Pour 'ranger-photos' 'trie mes photos').nom | Should Be 'ranger_photos'
        (Outil-Pour 'site-local' 'lance mon site oota-v2').nom | Should Be 'site_local'
    }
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

Describe 'Extensions données à Goose selon la demande (idées n°2 et 39)' {
    $joint = { param($q, $fiche = 'aucune') (Extensions-Goose $q -Fiche $fiche) -join ' ' }
    It 'jamais tout le profil ni la mémoire de Goose (vieille méthode Firefox périmée)' {
        $a = & $joint 'quel temps fait-il à Lyon ?'
        $a | Should Match '--no-profile'; $a | Should Not Match 'memory'
    }
    It 'toujours le shell, le rappel (tom), les outils du PC et Internet' {
        $a = & $joint 'quel temps fait-il à Lyon ?'
        $a | Should Match 'developer,tom,todo'; $a | Should Match 'pc:powershell'; $a | Should Match 'internet:powershell'
    }
    It 'trouver un FICHIER -> pas la recherche dans les documents (n°39 : passages du journal pris pour des emplacements)' {
        & $joint 'Trouve le fichier LISEZ-MOI.md qui est dans mes projets sur le Bureau' | Should Not Match 'documents:'
        & $joint 'où est ma facture EDF ?' | Should Not Match 'documents:'
    }
    It 'le CONTENU des documents -> la recherche dans les documents' {
        & $joint "Retrouve dans mes documents ce qui parle d'un cryptominer" | Should Match 'documents:'
        & $joint "où j'ai noté le code du portail ?" | Should Match 'documents:'
        & $joint 'cherche la facture FA010238' 'chercher-documents' | Should Match 'documents:'
    }
    It 'résumer une page web -> pas la recherche dans les documents' { & $joint 'Lis la page https://fr.wikipedia.org/wiki/Ollama et résume-la' | Should Not Match 'documents:' }
    It 'code ou projet -> analyse de code ; question simple -> non' {
        & $joint 'corrige le bug de mon script python' | Should Match 'analyze'
        & $joint "combien d'espace libre sur C: ?" | Should Not Match 'analyze'
    }
    It 'Word / PDF / Excel -> computercontroller' { (Extensions-Goose 'lis ce pdf' -Docs) -join ' ' | Should Match 'computercontroller' }
    It 'chemins avec espaces protégés par \"' { & $joint 'bonjour' | Should Match ([regex]::Escape('-File \"')) }
}

Describe 'Vérification des actions par le code, sans juge IA (idée n°18)' {
    It 'désinstaller demandé, outil a installé -> refus sûr' { (Verifier-Action 'désinstalle VLC' 'installer_logiciel' @(@{ operation = 'Installer'; nom = 'VideoLAN.VLC' })).ok | Should Be $false }
    It 'désinstallation non demandée -> refus sûr' { (Verifier-Action 'installe VLC' 'installer_logiciel' @(@{ operation = 'Desinstaller'; nom = 'VideoLAN.VLC' })).ok | Should Be $false }
    It 'désactiver demandé, réglage mis à on -> refus sûr' { (Verifier-Action 'désactive le bluetooth' 'parametres_windows' @(@{ action = 'bluetooth'; valeur = 'on' })).ok | Should Be $false }
    It 'baisser demandé, volume monté -> refus sûr' { (Verifier-Action 'baisse le son' 'parametres_windows' @(@{ action = 'volume'; valeur = '+10' })).ok | Should Be $false }
    It '« enregistre ces actions » et un outil a agi -> refus sûr (vraie erreur du 17/11)' { (Verifier-Action 'enregistre ces actions dans tes paramètres' 'parametres_windows' @(@{ action = 'liste' })).ok | Should Be $false }
    It 'arrêter le site demandé, outil l''a lancé -> refus sûr' { (Verifier-Action 'arrête mon site oota-v2' 'site_local' @(@{ action = 'lancer'; nom = 'oota-v2' })).ok | Should Be $false }
    It 'bon réglage, bon sens -> accepté sans IA' {
        (Verifier-Action 'Bonjour oOTA, tu peux désactiver le point d''accès sans fil ?' 'parametres_windows' @(@{ action = 'point-acces'; valeur = 'off' })).ok | Should Be $true
        (Verifier-Action 'monte le son de 10' 'parametres_windows' @(@{ action = 'volume'; valeur = '+10' })).ok | Should Be $true
        (Verifier-Action 'mets la luminosité à 40' 'parametres_windows' @(@{ action = 'luminosite'; valeur = '40' })).ok | Should Be $true
    }
    It '« coupe le son » = muet on -> accepté (sens inversé)' { (Verifier-Action 'coupe le son' 'parametres_windows' @(@{ action = 'muet'; valeur = 'on' })).ok | Should Be $true }
    It 'programme nommé dans la demande et fermé -> accepté' { (Verifier-Action 'ferme firefox stp' 'fermer_programme' @(@{ action = 'fermer'; nom = 'firefox' })).ok | Should Be $true }
    It 'cas incertains -> $null (le juge IA décide)' {
        Verifier-Action 'combien de fichiers dans mes téléchargements ?' 'mesurer_fichiers' @(@{ dossier = 'Telechargements' }) | Should BeNullOrEmpty
        Verifier-Action 'ferme le navigateur' 'fermer_programme' @(@{ action = 'fermer'; nom = 'chrome' }) | Should BeNullOrEmpty
        Verifier-Action 'règle le son' 'parametres_windows' @(@{ action = 'volume'; valeur = '50' }) | Should BeNullOrEmpty
        Verifier-Action 'mon site marche ?' 'site_local' @() | Should BeNullOrEmpty
    }
}

Describe 'Rappels : ce qui n''en est pas un (idée n°24)' {
    It '« rappelle-moi ce qu''on a dit hier » = mémoire, pas un rappel' { (Trier-Rapide "rappelle-moi ce qu'on a dit hier").fiche | Should Not Be 'rappels' }
    It '« rappelle-moi ton nom » = pas un rappel' { (Trier-Rapide 'rappelle-moi ton nom').fiche | Should Not Be 'rappels' }
    It 'avec une heure, « rappelle-moi » est un rappel' { (Trier-Rapide 'rappelle-moi à 18h la réunion').fiche | Should Be 'rappels' }
}
# Bilan du 18/11/2026 : après « les fichiers les plus volumineux sur mon ordinateur » (outil sur le PC), la suite « y a pas que ça,
# dans les images on peut trouver beaucoup plus » est partie chez l'expert SANS outil, qui a inventé le contenu du dossier Images.
# Une suite qui reprend les mots du dernier échange où oOTA a agi sur le PC se vérifie sur le PC, quel que soit le choix du 4B.
Describe 'Une suite de ce qu''oOTA vient de faire sur le PC reste sur le PC (aiguilleur IA simulé)' {
    $histoPC = @(@{ role = 'user'; content = 'fait moi un rapord des fichier le plus volumineu sur mon ordinateur' },
                 @{ role = 'assistant'; content = "Voici le rapport des dossiers principaux sur ton PC, mon capitaine :`n* Téléchargements : 23,16 Go`n* Documents : 16,55 Go`n* Images : 240,2 Mo"; source = 'pc' })
    $histoWeb = @(@{ role = 'user'; content = 'quelle est la capitale du Canada ?' }, @{ role = 'assistant'; content = "Mon capitaine, c'est Ottawa." })
    function Decider([string]$q, [object[]]$histo, [string]$typeIA, [string]$sujetIA = 'aucun') {
        $h = New-Object System.Collections.ArrayList; foreach ($m in $histo) { [void]$h.Add($m) }; $script:historique = $h
        $script:tache = $null; $script:derniere = [pscustomobject]@{ Question = [string]$histo[0].content; Type = 'action' }
        $script:typeIA = $typeIA; $script:sujetIA = $sujetIA
        $Test = $true
        ((Traiter-Demande $q 6>&1 | ForEach-Object { "$_" }) -join "`n")
    }
    Mock Classer { [pscustomobject]@{ type = $script:typeIA; sujet = $script:sujetIA; complexe = $false; documents = $false; fiche = 'aucune' } }
    Mock Corriger { $q }
    Mock Question-Autonome { $q }
    Mock Besoin-Info { [pscustomobject]@{ besoin = 'aucun'; raison = '' } }
    Mock Etape-Parcours { }
    It 'la phrase réelle, classée « expert » par le 4B -> action sur le PC' {
        Decider 'ya pas que ça je penceque dans les image on peut trouver baucoup plus' $histoPC 'expert' 'explication' | Should Match 'Goose agit sur le PC'
    }
    It 'la même suite classée « simple » -> action sur le PC' {
        Decider 'et dans les images il y a sûrement plus gros' $histoPC 'simple' | Should Match 'Goose agit sur le PC'
    }
    It 'une vraie question générale après l''échange (« c''est quoi … ») reste une réponse directe' {
        Decider "c'est quoi un fichier volumineux dans les images ?" $histoPC 'simple' | Should Not Match 'Goose agit sur le PC'
    }
    It 'du code demandé après l''échange reste chez l''expert code' {
        Decider 'écris un script python qui liste les images les plus volumineuses' $histoPC 'expert' 'code' | Should Match 'Expert unique'
    }
    It 'sans action récente sur le PC, une explication reste chez l''expert' {
        Decider 'explique pourquoi les images prennent beaucoup plus de place que les textes' $histoWeb 'expert' 'explication' | Should Match 'Expert unique'
    }
}
# Bilan du 19/11 : « merci beaucoup » / « merci, t'es top » après « Qui a peint la Joconde ? » -> « … ton projet de serpent ».
# Un merci sans objet ne reçoit plus la liste des réalisations (le 4B y accrochait le seul travail de la liste).
Describe 'Compliments : un merci sans objet remercie la dernière réponse, pas une réalisation' {
    It 'merci sans objet -> pas de création nommée' {
        foreach ($q in @('merci beaucoup', "merci, t'es top", 'bravo !', 'super boulot', 'merci pour ton aide', 'top')) { Compliment-Sur-Realisation $q | Should Be $false }
    }
    It 'compliment qui nomme une création -> réalisation' {
        foreach ($q in @('Félicitations pour le jeu du serpent !', "bravo d'avoir créé le jeu", 'merci pour la page', 'ton tableau de bord est super')) { Compliment-Sur-Realisation $q | Should Be $true }
    }
    It 'la consigne d''un merci sans objet ne contient pas la liste des réalisations' {
        $c = Consigne-Compliment 'merci beaucoup'
        $c | Should Not Match 'AS DÉJÀ FAIT'; $c | Should Match 'dernière réponse'
    }
    It 'la consigne d''un compliment sur le jeu garde la liste des réalisations' {
        Mock Realisations { "CE QUE TOI (oOTA) AS DÉJÀ FAIT POUR L'UTILISATEUR :`n- jeu du serpent" }
        Consigne-Compliment 'Félicitations pour le jeu du serpent !' | Should Match 'AS DÉJÀ FAIT'
    }
}