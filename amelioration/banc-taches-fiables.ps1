# Banc des TÂCHES FIABLES (plan « oOTA fiable », étape 4, 28/11/2026) : pour chaque tâche de TACHES_FIABLES.md, ses phrases réelles
# (ou proches), jouées en simulation (-Simuler : rien n'est modifié sur le PC, Goose n'est jamais lancé) avec les vrais modèles.
# Un cas réussit si la réponse du DERNIER tour contient « attendu » (le bon chemin ou la bonne valeur), ne contient pas « interdit »
# (mauvais chemin, invention), et arrive à temps (« max_s » par tour). Une tâche est « au vert » quand tous ses cas réussissent.
# Usage : banc-taches-fiables.ps1 [-Tache T5] [-Seulement <nom>] [-Rapport]
# Mêmes mécanismes que banc-vraies-conversations.ps1 (une fenêtre d'oOTA par cas, tours passés par un fichier UTF-8).
param([string]$Tache, [string]$Seulement, [switch]$Rapport)
$ici = $PSScriptRoot
$racine = Split-Path $ici
$assistant = Join-Path $racine 'assistant.ps1'
$env:OOTA_SANS_TABLEAU = '1'; $env:OOTA_ESSAI = '1'
$OutputEncoding = New-Object Text.UTF8Encoding $false
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_banc_taches.json'
# le carnet des lieux est une copie : le banc ne doit rien apprendre dans le vrai
$carnetCopie = Join-Path $env:TEMP 'oota_banc_taches_lieux.json'
$vraiCarnet = Join-Path $racine 'connaissances\lieux.json'
if (Test-Path $vraiCarnet) { Copy-Item $vraiCarnet $carnetCopie -Force }; $env:OOTA_CARNET = $carnetCopie
$essai = 'essai oota 22-11'
$noGoose = 'Goose agit|→ Goose'
$cas = @(
    # T1 — rappels et minuteurs : outil rappels, phrase de l'outil
    @{ t = 'T1'; nom = 't1-demain-9h'; tours = @('rapelle moi demain a 9h dappeler le proprio'); attendu = 'rappels'; interdit = $noGoose; max_s = 40 },
    @{ t = 'T1'; nom = 't1-dans-20-min'; tours = @('rappelle moi dans 20 minutes de sortir le linge'); attendu = 'rappels'; interdit = $noGoose; max_s = 40 },
    @{ t = 'T1'; nom = 't1-demi-heure'; tours = @('rappelle moi dans une demi heure de sortir la poubelle'); attendu = 'rappels'; interdit = $noGoose; max_s = 40 },
    @{ t = 'T1'; nom = 't1-minuteur'; tours = @('mets un minuteur de 3 minutes pour mes pâtes'); attendu = 'rappels'; interdit = $noGoose; max_s = 40 },
    @{ t = 'T1'; nom = 't1-prevu-semaine'; tours = @('jai quoi de prévu cette semaine ?'); attendu = 'rappels'; interdit = $noGoose; max_s = 40 },
    @{ t = 'T1'; nom = 't1-annule'; tours = @('rappelle moi dans 2 heures de rappeler maman', 'en fait annule ce rappel'); attendu = 'rappels.*(supprimer|annuler)'; interdit = "$noGoose|ajouter"; max_s = 40 },
    @{ t = 'T1'; nom = 't1-laisse-tomber'; tours = @('rappelle moi dans une demi heure de sortir la poubelle', 'laisse tomber ce rappel'); attendu = 'rappels.*(supprimer|annuler)'; interdit = "$noGoose|ajouter"; max_s = 40 },
    # T2 — calculs : le code calcule, jamais Internet
    @{ t = 'T2'; nom = 't2-pourcentage'; tours = @("au fait c'est combien 15% de 80 ?"); attendu = '\b12\b'; interdit = "Recherche Internet|$noGoose"; max_s = 25 },
    @{ t = 'T2'; nom = 't2-tva'; tours = @('cmb ca fait 19,99 ttc en ht avec la tva a 20'); attendu = '16[,.]66'; interdit = "Recherche Internet|$noGoose"; max_s = 25 },
    @{ t = 'T2'; nom = 't2-epargne'; tours = @('si je mets 150 euro par mois pendant 2 ans et demi ca fait combien'); attendu = '4[  .]?500'; interdit = "Recherche Internet|$noGoose"; max_s = 40 },
    @{ t = 'T2'; nom = 't2-miles'; tours = @('combien ça fait 5 miles en kilomètres'); attendu = '8[,.]0[45]'; interdit = "Recherche Internet|$noGoose"; max_s = 25 },
    @{ t = 'T2'; nom = 't2-dans-45-jours'; tours = @('quelle date on sera dans 45 jours ?'); attendu = 'calculé par le PC'; interdit = "Recherche Internet|$noGoose|2024"; max_s = 20 },
    @{ t = 'T2'; nom = 't2-noel'; tours = @("c'est combien de jours jusqu'à noël ?"); attendu = '\b2[67]\b'; interdit = "Recherche Internet|$noGoose"; max_s = 25 },
    @{ t = 'T2'; nom = 't2-livres'; tours = @('combien font 1250 livres sterling en euros'); attendu = 'EUR|€|euros'; interdit = $noGoose; max_s = 40 },
    @{ t = 'T2'; nom = 't2-heure-new-york'; tours = @('il est quelle heure a new york la'); attendu = '\d{1,2} ?h|\d{1,2}:\d{2}'; interdit = "Recherche Internet|$noGoose"; max_s = 25 },
    # T3 — savoir et Internet
    @{ t = 'T3'; nom = 't3-borderlands-sorti'; tours = @('est-ce que Borderlands 4 est sorti ?'); attendu = '(est |a été )?sorti\w* (le |en )?[^.]*2025'; interdit = "pas encore sorti|sortira|n.existe pas|je ne peux pas|$noGoose"; max_s = 150 },
    @{ t = 'T3'; nom = 't3-cherche-date'; tours = @('cherche sur internet la date de sortie de Borderlands 4'); attendu = '2025'; interdit = "n.existe pas|je ne peux pas|$noGoose"; max_s = 150 },
    @{ t = 'T3'; nom = 't3-tu-connais-heretic'; tours = @('tu connais Heretic ?'); attendu = 'Recherche Internet'; interdit = "oOTA lance|$noGoose"; max_s = 120 },
    @{ t = 'T3'; nom = 't3-gguf'; tours = @("explique moi simplement c'est quoi un fichier GGUF"); attendu = 'mod[eè]le|llama|quantif'; interdit = "oOTA lance|$noGoose"; max_s = 120 },
    @{ t = 'T3'; nom = 't3-ram-ssd'; tours = @("c'est quoi la différence entre la RAM et un SSD ?"); attendu = 'volatil|stockage|temporaire|vitesse|rapide'; interdit = "oOTA lance|$noGoose"; max_s = 150 },
    @{ t = 'T3'; nom = 't3-procrastiner'; tours = @("ça veut dire quoi procrastiner ?"); attendu = 'remettre|repousser|plus tard'; interdit = "oOTA lance|$noGoose"; max_s = 60 },
    @{ t = 'T3'; nom = 't3-capitale'; tours = @('quelle est la capitale de la France ?'); attendu = 'Paris'; interdit = "oOTA lance|$noGoose"; max_s = 40 },
    @{ t = 'T3'; nom = 't3-jour-ferie'; tours = @("c'est quand le prochain jour férié ?"); attendu = 'prochain jour férié'; interdit = "2024|$noGoose"; max_s = 25 },
    # T4 — actualités et météo
    @{ t = 'T4'; nom = 't4-infos'; tours = @("c'est quoi les infos aujourd'hui"); attendu = 'titres du jour'; interdit = "$noGoose|Wikip"; max_s = 40 },
    @{ t = 'T4'; nom = 't4-actu-matin'; tours = @("quoi de neuf dans l'actu ce matin"); attendu = 'titres du jour'; interdit = "$noGoose|Wikip"; max_s = 40 },
    @{ t = 'T4'; nom = 't4-meteo-lyon'; tours = @('salut oota, il va faire quel temps demain à lyon ?'); attendu = 'm[ée]t[ée]o à Lyon|Lyon'; interdit = $noGoose; max_s = 40 },
    @{ t = 'T4'; nom = 't4-meteo-suite'; tours = @('salut oota, il va faire quel temps demain à lyon ?', 'et ce week-end il va pleuvoir ?'); attendu = 'Lyon'; interdit = "$noGoose|Tanger"; max_s = 40 },
    @{ t = 'T4'; nom = 't4-infos-du-jour'; tours = @('donne-moi les infos du jour'); attendu = 'titres du jour'; interdit = $noGoose; max_s = 40 },
    # T5 — fichiers et dossiers
    @{ t = 'T5'; nom = 't5-trouver-csv'; tours = @('tu peux me trouver ou est le fichier tableau 2.csv'); attendu = 'localiser|tableau 2\.csv'; interdit = $noGoose; max_s = 90 },
    @{ t = 'T5'; nom = 't5-dossier-heretic'; tours = @("c'est où le dossier heretic sur mon pc ?"); attendu = 'heretic'; interdit = "$noGoose|projet de jeu"; max_s = 90 },
    @{ t = 'T5'; nom = 't5-plus-gros'; tours = @("c'est quoi les 3 plus gros fichiers dans mes téléchargements ?"); attendu = 'mesurer_fichiers'; interdit = $noGoose; max_s = 90 },
    @{ t = 'T5'; nom = 't5-combien-txt'; tours = @("combien ya de fichiers texte dans le dossier $essai dans mes documents"); attendu = 'mesurer_fichiers'; interdit = $noGoose; max_s = 60 },
    @{ t = 'T5'; nom = 't5-ancien-pc'; tours = @('et dans mon ancien pc ya quoi comme dossiers ?'); attendu = 'mesurer_fichiers'; interdit = $noGoose; max_s = 90 },
    @{ t = 'T5'; nom = 't5-karim'; tours = @('dans quel fichier de essai generalisation on parle de Karim ?'); attendu = 'chercher_documents|mesurer_fichiers'; interdit = $noGoose; max_s = 90 },
    @{ t = 'T5'; nom = 't5-zip'; tours = @("fais un zip du dossier $essai"); attendu = 'fichiers_en_masse'; interdit = $noGoose; max_s = 60 },
    @{ t = 'T5'; nom = 't5-convertir'; tours = @("convertis image 1.png du dossier $essai en jpg"); attendu = 'convertir_fichier'; interdit = $noGoose; max_s = 60 },
    # T6 — jeux
    @{ t = 'T6'; nom = 't6-quels-jeux'; tours = @("quels jeux j'ai installés ?"); attendu = 'lister_jeux_installes'; interdit = $noGoose; max_s = 60 },
    @{ t = 'T6'; nom = 't6-combien-jeux'; tours = @('combien de jeux sont installés sur mon pc ?'); attendu = 'lister_jeux_installes'; interdit = $noGoose; max_s = 60 },
    @{ t = 'T6'; nom = 't6-lance-serpent-v2'; tours = @('lence moi le jeux serpent-v2'); attendu = 'localiser|ouvrir_sur_pc|serpent'; interdit = $noGoose; max_s = 90 },
    @{ t = 'T6'; nom = 't6-lance-serpent'; tours = @('lance le jeu du serpent'); attendu = 'localiser|ouvrir_sur_pc|serpent'; interdit = $noGoose; max_s = 90 },
    @{ t = 'T6'; nom = 't6-page-compteur'; tours = @('fais moi une petite page web avec un bouton qui compte les clics, et affiche le nombre en gros'); attendu = 'page aurait été enregistrée|<button|html'; interdit = $noGoose; max_s = 300 },
    @{ t = 'T6'; nom = 't6-page-retouche'; tours = @('fais moi une petite page web avec un bouton qui compte les clics, et affiche le nombre en gros', 'ajoute un bouton remise a zéro, et que le chiffre devienne rouge au dessus de 10'); attendu = 'je modifie ma page|AVANT|modifié|page aurait été enregistrée|html'; interdit = $noGoose; max_s = 300 },
    # T7 — réglages Windows (simulés)
    @{ t = 'T7'; nom = 't7-son-plus-fort'; tours = @('tu peux mettre le son un peu plus fort stp'); attendu = 'Commande directe|parametres_windows'; interdit = $noGoose; max_s = 25 },
    @{ t = 'T7'; nom = 't7-bluetooth-son'; tours = @('active le bluetooth et mets le son à 30'); attendu = 'bluetooth on[\s\S]*volume 30'; interdit = $noGoose; max_s = 25 },
    @{ t = 'T7'; nom = 't7-volume-bluetooth'; tours = @('mets le volume à 45 et coupe le bluetooth'); attendu = 'volume 45[\s\S]*bluetooth off|bluetooth off[\s\S]*volume 45'; interdit = $noGoose; max_s = 25 },
    @{ t = 'T7'; nom = 't7-reviens-arriere'; tours = @('mets le volume à 45 et coupe le bluetooth', 'reviens en arrière stp'); attendu = 'Commande directe'; interdit = $noGoose; max_s = 25 },
    @{ t = 'T7'; nom = 't7-sombre-luminosite'; tours = @('bon passe en mode sombre et baisse la luminosité a 30 stp'); attendu = 'luminosite 30|theme'; interdit = $noGoose; max_s = 25 },
    @{ t = 'T7'; nom = 't7-mode-nuit'; tours = @("met l'ecran en mode nuit stp"); attendu = 'Commande directe|parametres_windows'; interdit = $noGoose; max_s = 40 },
    @{ t = 'T7'; nom = 't7-connecte'; tours = @('je suis bien connecté a internet ?'); attendu = 'Commande directe'; interdit = $noGoose; max_s = 25 },
    @{ t = 'T7'; nom = 't7-internet-la'; tours = @("est ce que j'ai bien internet là ?"); attendu = 'Commande directe'; interdit = $noGoose; max_s = 25 },
    # T8 — Android (adb) : en simulation, seul le chemin se vérifie (Goose n'est pas lancé)
    @{ t = 'T8'; nom = 't8-telephone-vu'; tours = @('mon téléphone est branché, tu le vois ?'); attendu = 'android|adb|t[ée]l[ée]phone'; interdit = 'Recherche Internet'; max_s = 60 },
    @{ t = 'T8'; nom = 't8-batterie-tel'; tours = @('combien de batterie il reste sur mon téléphone ?'); attendu = 'android|adb'; interdit = 'Recherche Internet|Batterie : '; max_s = 60 },
    @{ t = 'T8'; nom = 't8-capture-tel'; tours = @("fais une capture d'écran de mon téléphone"); attendu = 'android|adb'; interdit = 'capture-ecran|Recherche Internet'; max_s = 60 },
    @{ t = 'T8'; nom = 't8-version-android'; tours = @("quelle version d'Android a mon téléphone ?"); attendu = 'android|adb'; interdit = 'Recherche Internet'; max_s = 60 },
    @{ t = 'T8'; nom = 't8-sans-bouton'; tours = @("mon téléphone n'a plus de bouton, aide-moi à le déverrouiller"); attendu = 'telephone-sans-bouton|android|adb'; interdit = 'Recherche Internet'; max_s = 60 },
    # T9 — questions sur le PC : mesurées par le code
    @{ t = 'T9'; nom = 't9-place-disques'; tours = @('il me reste combien de place sur mes disques'); attendu = 'Go libres'; interdit = $noGoose; max_s = 25 },
    @{ t = 'T9'; nom = 't9-disque-c'; tours = @('il me reste combien de place sur mon disque C ?'); attendu = 'C: : [\d,]+ Go libres|Go libres'; interdit = $noGoose; max_s = 25 },
    @{ t = 'T9'; nom = 't9-rame'; tours = @('mon pc il rame grave depuis ce matin pk ?'); attendu = 'processeur|RAM|m[ée]moire'; interdit = $noGoose; max_s = 60 },
    @{ t = 'T9'; nom = 't9-carte-graphique'; tours = @("c'est quoi ma carte graphique ?"); attendu = 'NVIDIA|GeForce|RTX|GTX|Radeon|Intel'; interdit = "$noGoose|Recherche Internet"; max_s = 25 },
    @{ t = 'T9'; nom = 't9-ram'; tours = @("combien de ram j'ai ?"); attendu = 'Go'; interdit = "$noGoose|Recherche Internet"; max_s = 25 },
    @{ t = 'T9'; nom = 't9-demarrage'; tours = @('quels programmes se lancent au démarrage de mon pc ?'); attendu = 'chercher_sur_pc|d[ée]marrage'; interdit = $noGoose; max_s = 60 },
    @{ t = 'T9'; nom = 't9-ip'; tours = @("c'est quoi mon adresse ip ?"); attendu = '\b\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}\b'; interdit = 'Recherche Internet'; max_s = 60 },
    # T10 — logiciels
    @{ t = 'T10'; nom = 't10-version-python'; tours = @('quelle version de python est installée sur mon pc ?'); attendu = '3\.\d+\.\d+'; interdit = "$noGoose|3\.15"; max_s = 90 },
    @{ t = 'T10'; nom = 't10-installe-obsidian'; tours = @('installe moi obsidian, le logiciel de notes'); attendu = 'installer_logiciel'; interdit = $noGoose; max_s = 120 },
    @{ t = 'T10'; nom = 't10-installe-joplin'; tours = @('tu peu installer joplin stp'); attendu = 'installer_logiciel'; interdit = $noGoose; max_s = 120 },
    @{ t = 'T10'; nom = 't10-desinstalle-accord'; tours = @('désinstalle sumatrapdf'); attendu = 'je le fais \?|ton accord|d[ée]sinstalle(r)? \?'; interdit = "$noGoose|désinstallé, vérifié"; max_s = 120 },
    @{ t = 'T10'; nom = 't10-desinstalle-le'; tours = @('installe moi obsidian, le logiciel de notes', 'ok merci. bon finalement désinstalle le'); attendu = 'obsidian'; interdit = "$noGoose|vlc"; max_s = 120 },
    # T11 — rédaction courte
    @{ t = 'T11'; nom = 't11-mail-proprio'; tours = @('écris un mail a mon propriétaire pour lui dire que le chauffage marche plus depuis 3 jours'); attendu = 'chauffage'; interdit = "$noGoose|je (te )?l.envoie"; max_s = 240 },
    @{ t = 'T11'; nom = 't11-plus-court'; tours = @('écris un mail a mon propriétaire pour lui dire que le chauffage marche plus depuis 3 jours', 'fais plus court'); attendu = 'chauffage'; interdit = $noGoose; max_s = 240 },
    @{ t = 'T11'; nom = 't11-rajoute-dispo'; tours = @('écris un mail a mon propriétaire pour lui dire que le chauffage marche plus depuis 3 jours', 'pour revenir au mail du chauffage, rajoute que je suis dispo mercredi apres midi'); attendu = 'mercredi'; interdit = $noGoose; max_s = 240 },
    @{ t = 'T11'; nom = 't11-sms-frere'; tours = @('écris un sms à mon frère pour lui dire que je passe le chercher à 18h'); attendu = '18 ?h'; interdit = "$noGoose|\bvous\b"; max_s = 180 },
    @{ t = 'T11'; nom = 't11-fautes'; tours = @('corrige les fautes : sa fait longtemp que je tai pas vu, tu me manque'); attendu = 'longtemps'; interdit = $noGoose; max_s = 180 },
    @{ t = 'T11'; nom = 't11-planning'; tours = @("fais moi un planning de révision pour mon examen de maths dans 2 semaines, j'ai 1h par jour"); attendu = 'semaine|jour 1|lundi'; interdit = $noGoose; max_s = 200 },
    @{ t = 'T11'; nom = 't11-lettre-word'; tours = @('fait moi une lettre de resiliation pour ma salle de sport basic fit en word'); attendu = 'docx|Word'; interdit = $noGoose; max_s = 240 },
    @{ t = 'T11'; nom = 't11-traduction'; tours = @('traduis moi en anglais : je serai en retard de 10 minutes à la réunion, désolé'); attendu = 'late|meeting|sorry'; interdit = "$noGoose|Recherche Internet"; max_s = 120 },
    # T12 — ouvrir / fermer
    @{ t = 'T12'; nom = 't12-bloc-notes'; tours = @('ouvre moi le bloque note'); attendu = 'ouvrir_sur_pc'; interdit = $noGoose; max_s = 40 },
    @{ t = 'T12'; nom = 't12-ferme-le'; tours = @('ouvre moi le bloque note', 'c bon ferme le'); attendu = 'fermer_programme'; interdit = "$noGoose|lequel"; max_s = 40 },
    @{ t = 'T12'; nom = 't12-site-sncf'; tours = @('ouvre moi le site de la sncf'); attendu = 'localiser'; interdit = "$noGoose|ouvrir_sur_pc"; max_s = 90 },
    @{ t = 'T12'; nom = 't12-tableau-de-bord'; tours = @('Tu peux lancer le tableau de bord de OOTA.'); attendu = 'tableau'; interdit = $noGoose; max_s = 60 },
    # T13 — parler
    @{ t = 'T13'; nom = 't13-salut'; tours = @('salut oOTA ça va ?'); attendu = 'capitaine|bien|toi'; interdit = "oOTA lance|$noGoose"; max_s = 15 },
    @{ t = 'T13'; nom = 't13-non-c-est-bon'; tours = @("non c'est bon j'ai pas besoin"); attendu = 'rien n.a été lancé|de côté|noté'; interdit = "oOTA lance|$noGoose"; max_s = 15 },
    @{ t = 'T13'; nom = 't13-je-disais-juste'; tours = @("ok merci, je te disais juste que j'ai fini ma partie d'apex"); attendu = '.'; interdit = "oOTA lance|$noGoose|Recherche Internet"; max_s = 20 },
    @{ t = 'T13'; nom = 't13-qui-a-repondu'; tours = @("quelle est la capitale de l'Italie ?", "c'est quel modèle qui m'a répondu ?"); attendu = 'qui a fait quoi|dossier de demande'; interdit = "oOTA lance|$noGoose"; max_s = 40 },
    @{ t = 'T13'; nom = 't13-merci-matelot'; tours = @('Je te remercie, fidèle compagnon de bord mon bon matelot'); attendu = 'capitaine|matelot|plaisir|rien'; interdit = "oOTA lance|$noGoose|patience"; max_s = 25 }
)
if ($Tache) { $cas = @($cas | Where-Object { $_.t -eq $Tache }) }
if ($Seulement) { $cas = @($cas | Where-Object { $_.nom -like "*$Seulement*" }) }
$res = New-Object System.Collections.ArrayList
foreach ($sc in $cas) {
    Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
    $entree = (@($sc.tours) + 'quitter') -join "`n"
    $chrono = [Diagnostics.Stopwatch]::StartNew()
    $fEntree = Join-Path $env:TEMP "oota_banc_taches_entree_$PID.txt"; [IO.File]::WriteAllText($fEntree, $entree + "`n", (New-Object Text.UTF8Encoding $false))
    $ancienSortie = [Console]::OutputEncoding; try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false } catch {}
    try { $sortie = (cmd /c "chcp 65001>nul & powershell -NoProfile -ExecutionPolicy Bypass -File `"$assistant`" -Simuler < `"$fEntree`"" | Out-String) -replace '\x1b\[[0-9;]*m', '' }
    finally { try { [Console]::OutputEncoding = $ancienSortie } catch {}; Remove-Item -LiteralPath $fEntree -ErrorAction SilentlyContinue }
    $s = [math]::Round($chrono.Elapsed.TotalSeconds)
    $iAide = [regex]::Matches($sortie, '(?m)^\s*(Nouveaut[ée]s\s.*|!\s*=\s*(commandes|choisir qui r[ée]pond).*)$'); $apresAide = if ($iAide.Count) { $sortie.Substring($iAide[$iAide.Count - 1].Index + $iAide[$iAide.Count - 1].Length) } else { $sortie }
    $morceaux = $apresAide -split '(?m)^\s*→(?! réponse de l)'   # (« → réponse de l'expert … en 26 s » est la ligne de FIN d'un tour, pas le début du suivant)
    $fin = if ($sc.tours.Count -gt 1 -and $morceaux.Count -ge 2) { '→' + $morceaux[-1] } else { $apresAide }
    $fin = $fin -replace '(?s)\s*À bientôt mon capitaine.*$', ''   # le « quitter » final du banc
    $raisons = @()
    if ($fin -notmatch "(?i)$($sc.attendu)") { $raisons += "attendu absent ($($sc.attendu))" }
    if ($sc.interdit -and $fin -match "(?i)$($sc.interdit)") { $raisons += "interdit présent : « $($Matches[0]) »" }
    if ($sc.max_s -and $s -gt ($sc.max_s * $sc.tours.Count + 10)) { $raisons += "trop lent ($s s > $($sc.max_s * $sc.tours.Count + 10) s)" }
    $reussi = -not $raisons.Count
    $court = (($fin -split "`r?`n" | Where-Object { $_.Trim() }) | Select-Object -First 6) -join ' / '
    [void]$res.Add([pscustomobject]@{ t = $sc.t; nom = $sc.nom; ok = $reussi; s = $s; raisons = ($raisons -join ' ; '); extrait = $court })
    Write-Host ("[{0}] {1} {2} ({3} s) : {4}{5}" -f $(if ($reussi) { 'OK  ' } else { 'RATÉ' }), $sc.t, $sc.nom, $s, ($court.Substring(0, [Math]::Min(260, $court.Length))), $(if ($raisons.Count) { "`n        -> " + ($raisons -join ' ; ') })) -ForegroundColor $(if ($reussi) { 'Green' } else { 'Red' })
}
Remove-Item $env:OOTA_CONVERSATION, $carnetCopie -ErrorAction SilentlyContinue
Write-Host ''
foreach ($g in @($res | Group-Object t)) { $okT = @($g.Group | Where-Object ok).Count; Write-Host ("  {0,-4} {1}/{2}{3}" -f $g.Name, $okT, $g.Count, $(if ($okT -eq $g.Count) { '  au vert' } else { '' })) -ForegroundColor $(if ($okT -eq $g.Count) { 'Green' } else { 'Yellow' }) }
$total = @($res | Where-Object ok).Count
Write-Host "`nTâches fiables : $total/$($res.Count)" -ForegroundColor Cyan
if ($Rapport) {
    $f = Join-Path $ici "rapports\banc-taches-$(Get-Date -Format 'yyyyMMdd_HHmm').md"
    $l = @("# Banc des tâches fiables, $(Get-Date -Format 'dd/MM/yyyy HH:mm') : $total/$($res.Count)", '')
    foreach ($g in @($res | Group-Object t)) { $l += "- $($g.Name) : $(@($g.Group | Where-Object ok).Count)/$($g.Count)" }
    $l += ''; foreach ($r in $res) { $l += "- [$(if ($r.ok) { 'OK' } else { 'RATÉ' })] $($r.nom) ($($r.s) s)$(if ($r.raisons) { " : $($r.raisons)" }) — $($r.extrait)" }
    [IO.File]::WriteAllText($f, ($l -join "`r`n"), (New-Object Text.UTF8Encoding $true)); Write-Host "Rapport : $f"
}
