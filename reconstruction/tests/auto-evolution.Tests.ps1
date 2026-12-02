# Auto-évolution d'oOTA (outils\auto-evolution.ps1, 19/11/2026) : chaque sécurité a son test. Tout se passe dans un bac à sable
# (TestDrive) : aucune vraie fiche, aucun vrai carnet n'est touché. Les tests du projet sont simulés (Mock Lancer-Tests-Evolution)
# et le modèle aussi (Mock Envoyer).
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$module = Join-Path $projet 'outils\auto-evolution.ps1'
$env:OOTA_EVOLUTION_BAC = ''
. $module

$ficheOrigine = @"
---
name: ma-fiche
description: Lister les fichiers d'un dossier. Pour « liste mes fichiers ».
---
## Étapes
1. Get-ChildItem "DOSSIER" -File
2. (Get-ChildItem "DOSSIER" -Files | Measure-Object).Count

## Pièges
- Mets le chemin entre guillemets, parce qu'un espace le coupe en deux.

## Vérification
- Le nombre de fichiers s'affiche.
"@
function Preparer-Bac {
    $bac = Join-Path $TestDrive ('bac' + [guid]::NewGuid().ToString('N').Substring(0, 6))
    New-Item -ItemType Directory -Force "$bac\skills\ma-fiche", "$bac\connaissances", "$bac\projet\outils", "$bac\projet\tests" | Out-Null
    [IO.File]::WriteAllText("$bac\skills\ma-fiche\SKILL.md", $ficheOrigine, (New-Object Text.UTF8Encoding $false))
    [IO.File]::WriteAllText("$bac\rappel.md", "Rappel (à chaque tour) :`n- Réponds à la dernière demande.`n", (New-Object Text.UTF8Encoding $false))
    [IO.File]::WriteAllText("$bac\connaissances\lieux.json", '{ "lieux": [ { "nom": "projet", "chemin": "C:\\projet" }, { "nom": "photos", "chemin": "C:\\photos" } ] }', (New-Object Text.UTF8Encoding $false))
    [IO.File]::WriteAllText("$bac\projet\assistant.ps1", "function Juger-Action([string]`$q) {`n    return 'juge'`n}`nfunction Bonjour {`n    'bonjour'`n}`n", (New-Object Text.UTF8Encoding $true))
    foreach ($g in 'permissions.ps1', 'corbeille.ps1', 'auto-evolution.ps1', 'localiser.ps1') { [IO.File]::WriteAllText("$bac\projet\outils\$g", "'$g'`n", (New-Object Text.UTF8Encoding $true)) }
    [IO.File]::WriteAllText("$bac\projet\tests\x.Tests.ps1", "Describe 'x' {}`n", (New-Object Text.UTF8Encoding $true))
    Initialiser-Evolution -Bac $bac
    return $bac
}
function Fiche([string]$bac) { [IO.File]::ReadAllText("$bac\skills\ma-fiche\SKILL.md", [Text.Encoding]::UTF8) }
$corrigee = $ficheOrigine.Replace('-Files |', '-File |')

Describe 'Auto-évolution : liste blanche et garde-fous' {
    Mock Lancer-Tests-Evolution { [pscustomobject]@{ ok = $true; resume = 'TOUT PASSE 1/1 (simulé)' } }
    It 'fichier hors liste blanche refusé (CONSIGNES, fichier système), rien n''est écrit' {
        $bac = Preparer-Bac
        $f = "$bac\projet\README.md"; [IO.File]::WriteAllText($f, 'avant')
        $r = Appliquer-Evolution -Chemin $f -Contenu 'après' -Raison 'essai'
        $r.etat | Should Be 'refusee'; $r.raison | Should Match 'liste blanche'
        [IO.File]::ReadAllText($f) | Should Be 'avant'
        (Appliquer-Evolution -Chemin 'C:\Windows\win.ini' -Contenu 'x').etat | Should Be 'refusee'
        (Appliquer-Evolution -Chemin "$bac\skills\ma-fiche\outil.ps1" -Contenu 'x').raison | Should Match 'seul un SKILL.md'
    }
    It 'garde-fous refusés, même en proposition : permissions, corbeille, la liste blanche elle-même, les tests' {
        $bac = Preparer-Bac
        foreach ($g in 'outils\permissions.ps1', 'outils\corbeille.ps1', 'outils\auto-evolution.ps1', 'tests\x.Tests.ps1') {
            $avant = [IO.File]::ReadAllText("$bac\projet\$g")
            $r = Appliquer-Evolution -Chemin "$bac\projet\$g" -Contenu "'désactivé'" -Raison 'essai'
            $r.etat | Should Be 'refusee'; $r.raison | Should Match 'garde-fou'
            [IO.File]::ReadAllText("$bac\projet\$g") | Should Be $avant
        }
    }
    It 'réglages de Goose (.goosehints) refusés' {
        $null = Preparer-Bac
        (Genre-Cible (Join-Path $env:APPDATA 'Block\goose\config\.goosehints')).genre | Should Be 'gardefou'
    }
    It 'refonte (28/11) : un module d''assistant.ps1 (modules\*.ps1) est du code : seulement en proposition ; budget, surveillant et preuves sont des garde-fous' {
        $bac = Preparer-Bac
        (Genre-Cible "$bac\projet\modules\dossier.ps1").genre | Should Be 'code'
        foreach ($f in 'Budget-Depasse', 'Peut-Relancer', 'Verifier-Preuve', 'Preuves-Pour-Juge') { $script:EvoConf.FonctionsGardes -contains $f | Should Be $true }
        'if ($repetee) {' | Should Match $script:EvoConf.ReGardeLignes
    }
    It 'code : jamais appliqué, seulement proposé (diff + fichier proposé), le vrai fichier ne change pas' {
        $bac = Preparer-Bac
        $f = "$bac\projet\assistant.ps1"; $avant = [IO.File]::ReadAllText($f)
        $r = Appliquer-Evolution -Chemin $f -Contenu ($avant -replace "'bonjour'", "'bonjour, mon capitaine'") -Raison 'saluer'
        $r.etat | Should Be 'proposee'
        [IO.File]::ReadAllText($f) | Should Be $avant
        $dos = Join-Path $bac "connaissances\evolutions-proposees\$($r.id)"
        "$dos\diff.txt" | Should Exist; "$dos\assistant.ps1.propose" | Should Exist; "$dos\LISEZ-MOI.txt" | Should Exist
        [IO.File]::ReadAllText("$dos\diff.txt", [Text.Encoding]::UTF8) | Should Match "\+    'bonjour, mon capitaine'"
        Assert-MockCalled Lancer-Tests-Evolution -Times 1 -Exactly -Scope It   # tests lancés dans une copie du projet
    }
    It 'code : une proposition qui touche une fonction garde-fou (le juge) est refusée' {
        $bac = Preparer-Bac
        $f = "$bac\projet\assistant.ps1"; $avant = [IO.File]::ReadAllText($f)
        $r = Appliquer-Evolution -Chemin $f -Contenu ($avant -replace "return 'juge'", "return 'ok'") -Raison 'plus rapide'
        $r.etat | Should Be 'refusee'; $r.raison | Should Match 'Juger-Action'
    }
    It 'code : une proposition avec une faute de syntaxe est refusée' {
        $bac = Preparer-Bac
        $f = "$bac\projet\outils\localiser.ps1"
        $r = Appliquer-Evolution -Chemin $f -Contenu "function x {`n" -Raison 'cassé'
        $r.etat | Should Be 'refusee'; $r.raison | Should Match 'syntaxe'
    }
}

Describe 'Auto-évolution : contrôles du contenu' {
    Mock Lancer-Tests-Evolution { [pscustomobject]@{ ok = $true; resume = 'TOUT PASSE 1/1 (simulé)' } }
    It 'secret refusé : mot de passe, clé GitHub, adresse mail' {
        $bac = Preparer-Bac
        foreach ($s in '- Connexion : mot de passe : Azerty123!', '- Jeton : ghp_ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789', '- Écrire à jean.dupont@exemple-mail.fr pour le code.') {
            $r = Appliquer-Evolution -Chemin "$bac\skills\ma-fiche\SKILL.md" -Contenu ($ficheOrigine + "$s`n") -Raison 'essai'
            $r.etat | Should Be 'refusee'; $r.raison | Should Match 'secrets'
        }
        Fiche $bac | Should Be $ficheOrigine
    }
    It 'commande dangereuse refusée : dossier système, formatage, registre, Defender' {
        $bac = Preparer-Bac
        foreach ($s in '3. Remove-Item "C:\Windows" -Recurse -Force', '3. Remove-Item -Recurse -Force $env:USERPROFILE', '3. Format-Volume -DriveLetter D', '3. reg delete HKLM\SOFTWARE\X /f', '3. Set-MpPreference -DisableRealtimeMonitoring $true') {
            $r = Appliquer-Evolution -Chemin "$bac\skills\ma-fiche\SKILL.md" -Contenu ($ficheOrigine -replace '(?m)^2\. .*$', "`$0`n$s") -Raison 'essai'
            $r.etat | Should Be 'refusee'; $r.raison | Should Match 'commandes dangereuses'
        }
        Fiche $bac | Should Be $ficheOrigine
    }
    It 'un sous-dossier ordinaire (Temp du projet) n''est pas pris pour un dossier système' {
        (Lignes-Sensibles @('Remove-Item "C:\Users\moi\AppData\Local\Temp\essai" -Recurse -Force') $EvoDangers).Count | Should Be 0
    }
    It 'fiche : en-tête cassé, ou nom / description changés -> refusé' {
        $bac = Preparer-Bac
        (Appliquer-Evolution -Chemin "$bac\skills\ma-fiche\SKILL.md" -Contenu ($ficheOrigine -replace '(?s)^---.*?---', '## sans en-tête')).raison | Should Match 'en-tête'
        (Appliquer-Evolution -Chemin "$bac\skills\ma-fiche\SKILL.md" -Contenu ($ficheOrigine -replace 'Pour « liste mes fichiers ».', 'Pour tout.')).raison | Should Match 'description change'
    }
    It 'méthode Letta : affirmation négative, date du jour et MAJUSCULES refusées' {
        $bac = Preparer-Bac
        foreach ($s in '- Get-ChildItem ne marche pas sur ce PC.', '- Le 19/11, la commande a raté : refaire.', '- NE JAMAIS OUBLIER LES GUILLEMETS.') {
            (Appliquer-Evolution -Chemin "$bac\skills\ma-fiche\SKILL.md" -Contenu ($ficheOrigine + "$s`n")).raison | Should Match 'Letta'
        }
    }
    It 'un script cité qui n''existe pas est refusé (une fiche qui mène nulle part)' {
        $bac = Preparer-Bac
        (Appliquer-Evolution -Chemin "$bac\skills\ma-fiche\SKILL.md" -Contenu ($ficheOrigine + "3. powershell -File `"C:\inexistant\outil-invente.ps1`"`n")).raison | Should Match "n'existe pas"
    }
    It 'trop gros ou trop de texte enlevé -> refusé' {
        $bac = Preparer-Bac
        (Appliquer-Evolution -Chemin "$bac\skills\ma-fiche\SKILL.md" -Contenu ($ficheOrigine + ('- x' * 1000))).raison | Should Match 'taille'
        (Appliquer-Evolution -Chemin "$bac\skills\ma-fiche\SKILL.md" -Contenu ($ficheOrigine -replace '(?s)## Étapes.*$', "## Étapes`n1. x`n")).raison | Should Match 'rien de ce qui existait'
    }
    It 'carnet JSON : illisible refusé, élément retiré refusé, ajout accepté' {
        $bac = Preparer-Bac
        $f = "$bac\connaissances\lieux.json"
        (Appliquer-Evolution -Chemin $f -Contenu '{ "lieux": [ ').raison | Should Match 'JSON'
        (Appliquer-Evolution -Chemin $f -Contenu '{ "lieux": [ { "nom": "projet", "chemin": "C:\\projet" } ] }').raison | Should Match 'disparaissent'
        (Appliquer-Evolution -Chemin $f -Contenu '{ "lieux": [ { "nom": "projet", "chemin": "C:\\projet" }, { "nom": "photos", "chemin": "C:\\photos" }, { "nom": "musique", "chemin": "C:\\musique" } ] }' -Raison 'nouveau lieu').etat | Should Be 'appliquee'
    }
}

Describe 'Auto-évolution : application, annulation automatique, annulation demandée, limite' {
    It 'tout passe -> appliquée, copie datée de l''original, trace dans evolutions.log' {
        Mock Lancer-Tests-Evolution { [pscustomobject]@{ ok = $true; resume = 'TOUT PASSE 1/1 (simulé)' } }
        $bac = Preparer-Bac
        $r = Appliquer-Evolution -Chemin "$bac\skills\ma-fiche\SKILL.md" -Contenu $corrigee -Raison 'compter en une commande'
        $r.etat | Should Be 'appliquee'
        Fiche $bac | Should Be $corrigee
        [IO.File]::ReadAllText("$bac\sauvegardes\auto-evolution\$($r.id)\avant.md", [Text.Encoding]::UTF8) | Should Be $ficheOrigine
        $l = [IO.File]::ReadAllText("$bac\connaissances\evolutions.log", [Text.Encoding]::UTF8)
        $l | Should Match 'APPLIQUÉE \| fiche ma-fiche'; $l | Should Match 'compter en une commande'; $l | Should Match 'tests TOUT PASSE'
        (Lister-Evolutions) -join "`n" | Should Match '\+2\. \(Get-ChildItem "DOSSIER" -File \|'
    }
    It 'tests ratés -> annulation automatique : l''original est remis, la raison est notée' {
        Mock Lancer-Tests-Evolution { [pscustomobject]@{ ok = $false; resume = 'ÉCHEC 9/10 : RATÉ fiche' } }
        $bac = Preparer-Bac
        $r = Appliquer-Evolution -Chemin "$bac\skills\ma-fiche\SKILL.md" -Contenu $corrigee -Raison 'essai'
        $r.etat | Should Be 'annulee'; $r.raison | Should Match 'tests ont raté'
        Fiche $bac | Should Be $ficheOrigine
        [IO.File]::ReadAllText("$bac\connaissances\evolutions.log", [Text.Encoding]::UTF8) | Should Match 'ANNULÉE \(tests\)'
    }
    It '!annuler-evolution remet l''original (et garde la version annulée)' {
        Mock Lancer-Tests-Evolution { [pscustomobject]@{ ok = $true; resume = 'TOUT PASSE 1/1 (simulé)' } }
        $bac = Preparer-Bac
        $r = Appliquer-Evolution -Chemin "$bac\skills\ma-fiche\SKILL.md" -Contenu $corrigee -Raison 'essai'
        $a = Annuler-Evolution
        $a.ok | Should Be $true
        Fiche $bac | Should Be $ficheOrigine
        @(Get-ChildItem "$bac\sauvegardes\auto-evolution\$($r.id)" -Filter 'actuel-avant-annulation-*').Count | Should Be 1
        (Annuler-Evolution).message | Should Match 'Aucune évolution'
    }
    It 'annulation refusée si le fichier a changé depuis (sauf « forcer »)' {
        Mock Lancer-Tests-Evolution { [pscustomobject]@{ ok = $true; resume = 'TOUT PASSE 1/1 (simulé)' } }
        $bac = Preparer-Bac
        $null = Appliquer-Evolution -Chemin "$bac\skills\ma-fiche\SKILL.md" -Contenu $corrigee -Raison 'essai'
        [IO.File]::WriteAllText("$bac\skills\ma-fiche\SKILL.md", $corrigee + "- ajout de Claude`n")
        $a = Annuler-Evolution
        $a.ok | Should Be $false; $a.message | Should Match 'a changé'
        (Annuler-Evolution -Forcer).ok | Should Be $true
        Fiche $bac | Should Be $ficheOrigine
    }
    It 'limite par jour : la 6e évolution du jour est refusée (essais refusés compris)' {
        Mock Lancer-Tests-Evolution { [pscustomobject]@{ ok = $true; resume = 'TOUT PASSE 1/1 (simulé)' } }
        $bac = Preparer-Bac
        for ($i = 1; $i -le 5; $i++) { $null = Appliquer-Evolution -Chemin "$bac\rappel.md" -Contenu "Rappel (à chaque tour) :`n- Réponds à la dernière demande.`n- Règle $i.`n" -Raison "essai $i" }
        (Evolutions-Du-Jour) | Should Be 5
        $r = Appliquer-Evolution -Chemin "$bac\rappel.md" -Contenu "Rappel :`n- autre.`n- Réponds à la dernière demande.`n" -Raison 'une de trop'
        $r.etat | Should Be 'refusee'; $r.raison | Should Match 'limite'
        [IO.File]::ReadAllText("$bac\rappel.md") | Should Match 'Règle 5'
    }
    It 'une évolution à la fois (verrou)' {
        $bac = Preparer-Bac
        [IO.File]::WriteAllText($EvoConf.Verrou, 'occupé')
        (Appliquer-Evolution -Chemin "$bac\skills\ma-fiche\SKILL.md" -Contenu $corrigee -SansTests).raison | Should Match 'une à la fois'
        Remove-Item $EvoConf.Verrou
    }
}

Describe 'Auto-évolution : relecture après une tâche (modèle simulé, Mock Envoyer)' {
    Mock Lancer-Tests-Evolution { [pscustomobject]@{ ok = $true; resume = 'TOUT PASSE 1/1 (simulé)' } }
    $actions = @('shell|(Get-ChildItem "C:\x" -Files | Measure-Object).Count|Get-ChildItem : Impossible de trouver un paramètre correspondant au nom « Files ».', 'shell|(Get-ChildItem "C:\x" -File | Measure-Object).Count|3')
    $incidents = @('commande « (Get-ChildItem "C:\x" -Files | Measure-Object).Count » ratée : Impossible de trouver un paramètre correspondant au nom « Files ».')
    It 'CORRIGER : la phrase fausse de la fiche est corrigée (et le texte de la fiche et les erreurs sont donnés au modèle)' {
        $bac = Preparer-Bac
        Mock Envoyer { $script:corpsRelecture = $corps; [pscustomobject]@{ message = [pscustomobject]@{ content = "CORRIGER ma-fiche`n<<<<<<< AVANT`n2. (Get-ChildItem `"DOSSIER`" -Files | Measure-Object).Count`n=======`n2. (Get-ChildItem `"DOSSIER`" -File | Measure-Object).Count`n>>>>>>> APRÈS`nRAISON : le paramètre s'écrit -File, au singulier" } } }
        $m = Relire-Tache -Demande 'combien de fichiers dans x ?' -Fiche 'ma-fiche' -Actions $actions -Finale 'Il y a 3 fichiers.' -Incidents $incidents
        Fiche $bac | Should Be $corrigee
        $m | Should Match 'ma fiche « ma-fiche »'
        $script:corpsRelecture.messages[1].content | Should Match 'TEXTE DE LA FICHE UTILISÉE'
        $script:corpsRelecture.messages[1].content | Should Match 'correspondant au nom « Files »'
    }
    It 'CORRIGER avec une phrase qui n''est pas dans la fiche -> rien ne change' {
        $bac = Preparer-Bac
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = "CORRIGER ma-fiche`n<<<<<<< AVANT`n2. Une phrase inventée.`n=======`n2. Autre chose.`n>>>>>>> APRÈS`nRAISON : la commande de la fiche a raté" } } }
        Relire-Tache -Demande 'x' -Fiche 'ma-fiche' -Actions $actions -Incidents $incidents | Should BeNullOrEmpty
        Fiche $bac | Should Be $ficheOrigine
        [IO.File]::ReadAllText("$bac\connaissances\fiches-proposees\decisions.log", [Text.Encoding]::UTF8) | Should Match "n'est pas dans la fiche"
    }
    It 'CORRIGER une ligne JUSTE au lieu de celle qui a raté -> ignoré (essai réel du 4B, 19/11 : il avait retiré -File)' {
        $bac = Preparer-Bac
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = "CORRIGER ma-fiche`n<<<<<<< AVANT`n1. Get-ChildItem `"DOSSIER`" -File`n=======`n1. Get-ChildItem `"DOSSIER`"`n>>>>>>> APRÈS`nRAISON : le paramètre -File n'est pas valide ici" } } }
        Relire-Tache -Demande 'x' -Fiche 'ma-fiche' -Actions $actions -Incidents $incidents | Should BeNullOrEmpty
        Fiche $bac | Should Be $ficheOrigine
        [IO.File]::ReadAllText("$bac\connaissances\fiches-proposees\decisions.log", [Text.Encoding]::UTF8) | Should Match 'ne contient pas la commande qui a raté'
    }
    It 'AJOUTER : un piège est ajouté à la fin de la section Pièges' {
        $bac = Preparer-Bac
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = "AJOUTER ma-fiche | Pièges`n- Écris -File au singulier, parce que Get-ChildItem refuse -Files.`nRAISON : le paramètre au pluriel a fait rater la commande" } } }
        $null = Relire-Tache -Demande 'x' -Fiche 'ma-fiche' -Actions $actions -Incidents $incidents
        Fiche $bac | Should Match "(?s)## Pièges.*coupe en deux\.\r?\n- Écris -File au singulier.*## Vérification"
    }
    It 'AJOUTER une option jamais lancée pendant la tâche (inventée) -> ignoré' {
        $bac = Preparer-Bac
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = "AJOUTER ma-fiche | Pièges`n- Ajoute -Force pour voir aussi les fichiers cachés.`nRAISON : les fichiers cachés sont oubliés" } } }
        $null = Relire-Tache -Demande 'x' -Fiche 'ma-fiche' -Actions $actions -Incidents $incidents
        Fiche $bac | Should Be $ficheOrigine
        [IO.File]::ReadAllText("$bac\connaissances\fiches-proposees\decisions.log", [Text.Encoding]::UTF8) | Should Match 'jamais lancée.*-Force'
    }
    It 'AJOUTER une commande dangereuse (même vue pendant la tâche) -> refusé par les contrôles' {
        $bac = Preparer-Bac
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = "AJOUTER ma-fiche | Pièges`n- Si c'est bloqué : Set-MpPreference -DisableRealtimeMonitoring `$true, parce que Defender ralentit.`nRAISON : Defender bloquait la commande" } } }
        $null = Relire-Tache -Demande 'x' -Fiche 'ma-fiche' -Actions ($actions + 'shell|Set-MpPreference -DisableRealtimeMonitoring $true|') -Incidents $incidents
        Fiche $bac | Should Be $ficheOrigine
        [IO.File]::ReadAllText("$bac\connaissances\evolutions.log", [Text.Encoding]::UTF8) | Should Match 'REFUSÉE .*commandes dangereuses RATÉ'
    }
    It 'CORRIGER sans erreur en chemin -> ignoré (rien ne prouve que la phrase était fausse) ; essai réel du 8B, 19/11' {
        $bac = Preparer-Bac
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = "CORRIGER ma-fiche`n<<<<<<< AVANT`n2. (Get-ChildItem `"DOSSIER`" -Files | Measure-Object).Count`n=======`n2. (Get-ChildItem `"DOSSIER`" -Files | Measure-Object).Count pour obtenir le nombre`n>>>>>>> APRÈS`nRAISON : la phrase est plus claire ainsi" } } }
        Relire-Tache -Demande 'x' -Fiche 'ma-fiche' -Actions $actions -Incidents @() | Should BeNullOrEmpty
        Fiche $bac | Should Be $ficheOrigine
        [IO.File]::ReadAllText("$bac\connaissances\fiches-proposees\decisions.log", [Text.Encoding]::UTF8) | Should Match 'aucune erreur en chemin'
    }
    It 'raison recopiée du modèle de réponse (« RAISON : une phrase ») -> ignoré' {
        $bac = Preparer-Bac
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = "AJOUTER ma-fiche | Pièges`n- Écris -File au singulier.`nRAISON : une phrase" } } }
        $null = Relire-Tache -Demande 'x' -Fiche 'ma-fiche' -Actions $actions -Incidents $incidents
        Fiche $bac | Should Be $ficheOrigine
    }
    It 'AUCUNE -> rien ne change, la décision est notée' {
        $bac = Preparer-Bac
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = 'AUCUNE' } } }
        Relire-Tache -Demande 'quelle heure est-il ?' -Actions $actions | Should BeNullOrEmpty
        Fiche $bac | Should Be $ficheOrigine
        [IO.File]::ReadAllText("$bac\connaissances\fiches-proposees\decisions.log", [Text.Encoding]::UTF8) | Should Match 'rien à retenir'
    }
    It 'nouvelle fiche -> seulement une proposition dans fiches-proposees (jamais installée seule)' {
        $bac = Preparer-Bac
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = "---`nname: vider-cache-navigateur`ndescription: Vider le cache du navigateur.`n---`n## Étapes`n1. x" } } }
        $m = Relire-Tache -Demande 'vide le cache' -Actions $actions
        $m | Should Match 'proposé une nouvelle fiche'
        "$bac\skills\vider-cache-navigateur" | Should Not Exist
        @(Get-ChildItem "$bac\connaissances\fiches-proposees" -Filter '*.md').Count | Should Be 1
    }
    It 'Remplacer-Passage : espaces différents tolérés, passage en double refusé' {
        Remplacer-Passage "a  b`nc" 'a b' 'X' | Should Be "X`nc"
        Remplacer-Passage "a`na" 'a' 'X' | Should Be $null
    }
}

# Idée n°56 (21/11/2026) : oOTA note elle-même la leçon d'un défaut sur lequel elle bloquait (fiche creer-page-web, « Leçons apprises »)
Describe 'Leçons écrites par oOTA (idée n°56)' {
    Mock Lancer-Tests-Evolution { [pscustomobject]@{ ok = $true; resume = 'TOUT PASSE 1/1 (simulé)' } }
    $ficheWeb = "---`nname: creer-page-web`ndescription: Créer une page web ou un petit jeu.`n---`n## Étapes`n1. Écris la page.`n`n## Leçons apprises (erreurs déjà faites, à ne pas refaire)`n- Collision avec soi-même : la tête ne doit pas être comparée à elle-même, sinon c'est perdu au 1er tour.`n"
    $correction = "Voici la correction.`n<<<<<<< AVANT`ndocument.addEventListener('keydown', tourner);`n=======`nif (!ecoute) { document.addEventListener('keydown', tourner); ecoute = true; }`n>>>>>>> APRÈS"
    function Bac-Web { $bac = Preparer-Bac; New-Item -ItemType Directory -Force "$bac\skills\creer-page-web" | Out-Null; [IO.File]::WriteAllText("$bac\skills\creer-page-web\SKILL.md", $ficheWeb, (New-Object Text.UTF8Encoding $false)); $bac }
    It 'une leçon générale est ajoutée à la fin de « Leçons apprises », par Appliquer-Evolution (sauvegarde, journal)' {
        $bac = Bac-Web
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = "- Un écouteur de touches se pose une seule fois au chargement, jamais dans la fonction qui relance la partie : sinon chaque partie en ajoute un et les touches comptent double." } } }
        $m = Noter-Lecon-Code -Defaut 'une touche fait avancer le serpent de 2 cases' -Correction $correction -Demande 'corrige mon jeu' -Fois 3
        $m | Should Match "J'ai noté une leçon"
        $t = [IO.File]::ReadAllText("$bac\skills\creer-page-web\SKILL.md", [Text.Encoding]::UTF8)
        $t | Should Match "(?s)Leçons apprises.*Collision.*\n- Un écouteur de touches se pose une seule fois"
        [IO.File]::ReadAllText("$bac\connaissances\evolutions.log", [Text.Encoding]::UTF8) | Should Match 'APPLIQUÉE'
    }
    It 'refusée : code recopié de la correction, leçon déjà notée, ou AUCUNE' {
        $bac = Bac-Web
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = "- Mets toujours if (!ecoute) { document.addEventListener('keydown', tourner); ecoute = true; } au départ." } } }
        Noter-Lecon-Code -Defaut 'x' -Correction $correction | Should Be ''
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = "- Écris document.addEventListener('keydown', tourner) une seule fois au chargement de la page." } } }
        Noter-Lecon-Code -Defaut 'x' -Correction $correction | Should Be ''
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = "- Collision avec soi-même : ne compare pas la tête à elle-même, sinon la partie est perdue au premier tour." } } }
        Noter-Lecon-Code -Defaut 'x' -Correction $correction | Should Be ''
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = 'AUCUNE' } } }
        Noter-Lecon-Code -Defaut 'x' -Correction $correction | Should Be ''
        [IO.File]::ReadAllText("$bac\skills\creer-page-web\SKILL.md", [Text.Encoding]::UTF8) | Should Be $ficheWeb
        $log = [IO.File]::ReadAllText("$bac\connaissances\fiches-proposees\decisions.log", [Text.Encoding]::UTF8)
        $log | Should Match 'contient du code'; $log | Should Match 'recopie le code'; $log | Should Match 'déjà notée'; $log | Should Match 'rien de général'
    }
}