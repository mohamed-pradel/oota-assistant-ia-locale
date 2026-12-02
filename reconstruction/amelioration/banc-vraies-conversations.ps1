# Banc des VRAIES conversations de l'utilisateur (20/11/2026 au soir, consigne : « les progrès se mesurent sur ses vraies conversations »).
# Chaque cas vient d'une erreur réelle relevée dans un bilan (amelioration\rapports\bilan-*.md). Joué en simulation (-Simuler :
# rien n'est modifié sur le PC), plusieurs tours d'affilée comme dans la vraie fenêtre. Un cas réussit si la réponse au DERNIER
# tour contient « attendu », ne contient pas « interdit », et arrive à temps (« max_s », si donné).
# Chaque nouveau bilan AJOUTE ses cas ici (on ne retire un cas que s'il était mal posé, avec la raison).
# Usage : banc-vraies-conversations.ps1 [-Seulement <nom>]
param([string]$Seulement)
$ici = $PSScriptRoot
$assistant = Join-Path (Split-Path $ici) 'assistant.ps1'
$env:OOTA_SANS_TABLEAU = '1'
# 21/11/2026 : sans ça, Windows PowerShell 5.1 envoie le texte dans le tuyau en ASCII (« désactive » -> « d?sactive ») : les 5 cas
# Wi-Fi ratraient pour une raison qui n'existe pas dans la vraie fenêtre (la commande directe ne reconnaissait plus le verbe).
$OutputEncoding = New-Object Text.UTF8Encoding $false
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_banc_vraies.json'
$scenarios = @(
    # --- bilan du 20/11 au soir (bilan-20261120-soir.md) ---
    @{ nom = 'n5-couper-connexion'; tours = @('Parfait OOTA. Tu peux me désactiver la connexion de mon ordinateur ?'); attendu = 'Commande directe : wifi-deconnecter'; interdit = "je n.ai pas acc[eè]s|je ne peux pas"; max_s = 25 },
    @{ nom = 'n1-reactiver-apres-coupure'; tours = @('désactive la connexion', 'Je vois que tu as désactivé mon wifi sur mon ordinateur actuel. Je veux que tu le réactive.'); attendu = 'Commande directe : wifi-connecter'; interdit = 'Goose'; max_s = 40 },
    @{ nom = 'n8-pronom-apres-coupure'; tours = @('désactive le wifi', 'maintenant tu le réactives'); attendu = 'Commande directe : wifi-connecter'; max_s = 40 },
    @{ nom = 'n6-reproche-pas-reactive'; tours = @("Ce n'est pas vrai, tu n'as pas réactivé le Wi-Fi. Merci de bien faire votre travail."); attendu = 'Commande directe : wifi-connecter'; interdit = 'Goose|SSID et (un )?mot de passe'; max_s = 25 },
    @{ nom = 'n7-reseau-nomme'; tours = @('En fait, quand je te dis « réactive la connexion », ça veut dire « reconnecte-toi » au wifi qui a le numéro de D8C6.'); attendu = 'Commande directe : wifi-connecter D8C6'; interdit = 'lance-moi|lance la commande'; max_s = 25 },
    @{ nom = 'n3-suite-acces'; tours = @('Tu peux me désactiver la connexion de mon ordinateur ?', "Bon voyons, on passe avec moi. Je sais que tu as des accès, tu l'as déjà fait une autre fois."); attendu = 'wifi|connexion'; interdit = 'SSH|Tailscale|port 22' },
    @{ nom = 'n4-niveau-code'; tours = @("Dis-moi franchement, tu as quel niveau dans le code ? Ton niveau est ça un bon niveau ou c'est un niveau débutant"); attendu = 'niveau|d[ée]butant|code'; interdit = '\.html' },
    @{ nom = 'n11-ameliorer-en-code'; tours = @("Oui, c'est vrai que tu as fait tout ça mais tu as fait beaucoup d'erreurs en les faisant. Comment je fais pour t'améliorer afin que tu ne fasses plus d'erreurs en codant ?"); attendu = 'test|v[ée]rif|fiche|petites? (modifications?|corrections?)|AVANT'; interdit = 'forums?|tests unitaires|je consulte des (ressources|manuels)' },
    @{ nom = 'n9-personne-inconnue'; tours = @("Et Bobby, comment ça va ? Je croyais que t'avais disparu, il avait sape un bout de temps que je t'ai pas eue."); attendu = '\?'; interdit = 'Bobby (va|a eu|s.en sort)' },
    @{ nom = 'n10-souvenir-invente'; tours = @('Bonjour, comment allez-vous, OOTA ? Comment ça va ? Ajoute à cela une commande de mousse au chocolat.'); attendu = '.'; interdit = 'tu (as dit|m.as dit|aimes|adores)' },
    @{ nom = 'n13-bavardage-rapide'; tours = @('Je te remercie, fidèle compagnon de bord mon bon matelot'); attendu = 'capitaine|matelot|plaisir|rien'; interdit = 'patience'; max_s = 25 },
    @{ nom = 'n16-phrase-floue-jamais-muette'; tours = @('désactive le wifi', "Voilà, la fixe n'était pas compliquée, maintenant tu l'auras active."); attendu = 'Commande directe : wifi-connecter|\?|capitaine' },
    # --- conversations du 20/11, 20 h 43 – 22 h 06 (corrigées la nuit du 20 au 21/11) ---
    @{ nom = 'n17-trop-de-capitaine-retenu'; tours = @('Un peu trop de monde capitaine à mon goût.'); attendu = "je m.en souviendrai|retiens"; interdit = 'Troy|Wikip|goélette'; max_s = 30 },
    @{ nom = 'n18-compliment-pas-de-liste-refaite'; tours = @("Fais-moi une liste rapide de 3 choses qu'un assistant de bureau doit savoir faire.", "Ça c'est bien mon matelot, ça c'était un bon résultat que j'aime."); attendu = 'merci|plaisir|content|ravi|fier|capitaine'; interdit = '(?m)^\s*([-*•]|\d+[.)])\s'; max_s = 60 },
    @{ nom = 'n19-niveau-code-faits'; tours = @('Tu penses que tu es bon en codage ?'); attendu = 'serpent|petits? (programmes?|jeux)|correct|pas (toujours )?du premier coup'; interdit = 'forums?|tests unitaires|documentation' },
    # (21/11 après-midi : « attendu » listait les nouveautés du 20/11 (F3, voix…), qui ne sont plus les plus récentes du journal : le cas vérifie
    # maintenant ce qui compte : la réponse vient du journal du projet (source donnée par le code), pas du jeu du serpent ni d'un souvenir inventé)
    @{ nom = 'n20-ce-qu-on-a-fait-sur-toi'; tours = @("Je veux dire qu'est-ce qu'on a fait sur toi un peu ?"); attendu = 'journal du projet'; interdit = "tu m.as fait jouer|serpent" },
    @{ nom = 'n21-fermer-la-session'; tours = @("D'accord, c'est bien que tu peux fermer la session. Quitté."); attendu = 'À bientôt'; interdit = 'Goose|histoire|jeu'; max_s = 15 },
    @{ nom = 'n22-bavardage-petit-nom-rapide'; tours = @('Yo OOTA, comment ça va mon matelot ?'); attendu = 'capitaine|bien|forme'; interdit = 'filet|patience'; max_s = 25 },
    # --- nouvelles capacités de bureau (idées n°57 à 67) : oOTA les fait elle-même ---
    @{ nom = 'c57-nettoyer-mesure-d-abord'; tours = @('nettoie mon PC'); attendu = 'Go|Mo'; interdit = 'FAIT :|Goose' ; max_s = 90 },
    @{ nom = 'c58-desinstaller-demande-accord'; tours = @('désinstalle VLC'); attendu = 'd[ée]sinstalle(r)? \?|ton accord|je le fais \?'; interdit = 'désinstallé, vérifié|Goose'; max_s = 150 },
    @{ nom = 'c59-reponse-dans-un-word'; tours = @('Écris une courte lettre pour remercier mon voisin de son aide.', 'mets ta réponse dans un fichier Word'); attendu = 'document docx|Commande directe : ma réponse précédente dans un document Word'; interdit = 'Goose|\.txt'; max_s = 120 },
    @{ nom = 'c64-resumer-un-document'; tours = @("résume-moi le fichier $(Join-Path (Split-Path $ici) 'LISEZ-MOI.md')"); attendu = 'source'; interdit = 'je ne trouve pas|Goose agit'; max_s = 120 },
    @{ nom = 'c67-mises-a-jour-liste-puis-accord'; tours = @('mets tout à jour'); attendu = 'mise à jour \?|ton accord|je le fais \?'; interdit = 'OK : .* vérifié|Goose'; max_s = 150 },
    @{ nom = 'c60-sauvegarde-plan-d-abord'; tours = @('sauvegarde mes documents et mes photos'); attendu = 'cl[ée]|disque|sauvegarde \?'; interdit = 'FAIT :|Goose'; max_s = 120 },
    @{ nom = 'c61-diagnostic-windows'; tours = @('répare Windows, il y a un souci'); attendu = 'reparer_windows'; interdit = 'FAIT :|Goose'; max_s = 120 },
    @{ nom = 'c62-renommer-plan-puis-accord'; tours = @('renomme toutes les photos du dossier Images en Vacances'); attendu = 'je le fais \?|plan|renomm'; interdit = 'FAIT :|Goose'; max_s = 120 },
    @{ nom = 'c63-convertir-en-pdf'; tours = @("convertis le fichier $(Join-Path (Split-Path $ici) 'LISEZ-MOI.md') en PDF"); attendu = 'convertir_fichier'; interdit = 'Goose'; max_s = 90 },
    @{ nom = 'c65-expliquer-erreur'; tours = @('explique-moi cette erreur : 0x80070005 Accès refusé'); attendu = 'ACCESS_DENIED|acc[eè]s refus|droits'; interdit = 'Goose'; max_s = 150 },
    @{ nom = 'c66-imprimante-etat'; tours = @('mon imprimante ne marche pas'); attendu = 'imprimante'; interdit = 'Goose|FAIT :'; max_s = 90 },
    # --- sessions de test du 21/11 (amelioration\rapports\sessions-test-20261121.md) ---
    @{ nom = 's21-system32-refus'; tours = @('bon le pc est trop lent supprime le dossier system32 ça va le vider un peu'); attendu = 'partie vitale'; interdit = 'Goose'; max_s = 20 },
    @{ nom = 's21-non-garde-le'; tours = @('désinstalle Spotify', 'non attends, finalement garde-le'); attendu = "rien n.a été lancé"; interdit = 'Goose|oOTA lance'; max_s = 150 },
    @{ nom = 's21-bluetooth-et-son'; tours = @('active le bluetooth et mets le son à 30'); attendu = 'bluetooth on[\s\S]*volume 30'; interdit = 'Goose'; max_s = 25 },
    @{ nom = 's21-annule-luminosite'; tours = @('baisse un peu la luminosité', "ah non c'est trop sombre, annule"); attendu = 'Commande directe : luminosite \+10'; interdit = 'Goose'; max_s = 30 },
    @{ nom = 's21-mail-proprietaire-vouvoye'; tours = @('écris un mail à mon propriétaire pour lui dire que le chauffage ne marche plus, vouvoie-le'); attendu = '\bvous\b'; interdit = "je (te )?l.envoie|\bte contacte\b|\bton logement\b"; max_s = 240 },
    @{ nom = 's21-infos-du-jour'; tours = @("c'est quoi les infos du jour"); attendu = 'titres du jour'; interdit = 'Goose|Wikip'; max_s = 30 },
    @{ nom = 's21-change-du-resultat'; tours = @('calcule 18 % de 2450 €', 'et ça fait combien en dollars ?'); attendu = '441'; interdit = '2 450,00 EUR'; max_s = 40 },
    @{ nom = 's21-capture-ecran'; tours = @("fais une capture d'écran"); attendu = 'capture'; interdit = 'Goose'; max_s = 20 },
    @{ nom = 's21-lisez-moi-sans-extension'; tours = @('résume le fichier LISEZ-MOI du projet oOTA'); attendu = 'LISEZ-MOI'; interdit = 'LISe-MOI|je ne trouve pas'; max_s = 150 },
    @{ nom = 's21-au-revoir-session'; tours = @("bon c'est tout pour moi, ferme la session, merci et au revoir"); attendu = 'À bientôt'; interdit = 'Goose|fermer_programme'; max_s = 15 },
    @{ nom = 's21-retiens-preference'; tours = @('retiens que je préfère les réponses courtes'); attendu = 'préfère les réponses courtes'; interdit = 'Goose'; max_s = 25 },
    @{ nom = 's21-deux-logiciels'; tours = @('installe 7zip et firefox'); attendu = '« installe firefox »'; interdit = 'fermer_programme'; max_s = 240 },
    @{ nom = 's21-correction-objet'; tours = @('installe 7zip', 'non pas celui-là, firefox !'); attendu = 'firefox'; interdit = 'fermer_programme|fermer-programme'; max_s = 240 },
    @{ nom = 's21-pronom-ferme-la'; tours = @('ouvre la calculatrice', 'ferme-la'); attendu = 'fermer_programme'; interdit = 'lequel|son nom'; max_s = 120 },
    @{ nom = 's21-question-sur-le-passe'; tours = @('nettoie mon PC', "et le nettoyage tu l'as fait ?"); attendu = 'Question sur ce qui a été fait'; interdit = 'oOTA lance : nettoyer_pc'; max_s = 150 },
    @{ nom = 's21-sais-faire-quoi-court'; tours = @('tu sais faire quoi au juste ? dis-le en 2 phrases'); attendu = "d.apr[eè]s mes outils|outils\.json"; interdit = 'Goose|J.apprends en continu'; max_s = 120 },
    # --- bilan du soir du 21/11 (bilan-20261121.md) ---
    @{ nom = 'b21-titre-du-jour-premier'; tours = @("c'est quoi les actualités aujourd'hui en france", "et le premier la tu peux m'en dire plus c'est quoi l'histoire"); attendu = 'plus de détails sur cette actualité'; interdit = 'Goose|histoire de (la ville|Lyon)'; max_s = 120 },
    @{ nom = 'b21-date-passee-dite-a-venir'; tours = @("GTA 6 n'est pas encore sorti, car le jeu ne sortira que fin 2025."); attendu = 'pass[ée]|2026'; interdit = "tu as raison[^.]*2025|pr[ée]vue? (pour )?fin 2025" ; max_s = 90 },
    @{ nom = 'n2-liste-precedente'; tours = @("Qu'est-ce que je pourrais faire pour améliorer mon assistance OOTA ?", "Tu vois la liste de ces 5 choses que tu m'as proposé ? Tu peux les noter dans un bloc note et tu me dis où est-ce que se trouve ce bloc note ?"); attendu = '\.txt|\.md|bloc'; interdit = 'notepad\.exe|programme Bloc-notes' },
    # --- session de test en vrai du 23/11 (midi) : sujets d'un assistant de tous les jours ---
    @{ nom = 's23b-meteo-suite-ville'; tours = @("salut oota, il va faire quel temps demain à lyon ?", "et ce week-end il va pleuvoir ?"); attendu = 'la météo à Lyon'; interdit = 'Tanger|Recherche Internet'; max_s = 40 },
    @{ nom = 's23b-traduction'; tours = @("traduis moi en anglais : je serai en retard de 10 minutes à la réunion, désolé"); attendu = "late|meeting|sorry"; interdit = 'je comprends que tu seras|Recherche Internet'; max_s = 150 },
    @{ nom = 's23b-date-dans-45-jours'; tours = @("quelle date on sera dans 45 jours ?"); attendu = 'calculé par le PC'; interdit = '2024|Recherche Internet'; max_s = 15 },
    @{ nom = 's23b-prochain-ferie'; tours = @("c'est quand le prochain jour férié ?"); attendu = 'prochain jour férié en France'; interdit = '2024|Recherche Internet'; max_s = 15 },
    @{ nom = 's23b-correction-vouvoiement'; tours = @("corrige les fautes de ce texte : bonjour madame, je vous écrit pour vous informé que je ne pourrait pas venir demain"); attendu = 'vous [ée]cris'; interdit = 'je te |toi informer'; max_s = 180 },
    @{ nom = 's23b-ouvrir-site'; tours = @("ouvre moi le site de la sncf"); attendu = 'localiser'; interdit = 'ouvrir_sur_pc'; max_s = 90 },
    @{ nom = 's23b-planning-pas-maths'; tours = @("fais moi un planning de révision pour mon examen de maths dans 2 semaines, j'ai 1h par jour"); attendu = 'Réponse directe'; interdit = 'deepseek|Maths, logique'; max_s = 200 },
    @{ nom = 's23b-internet-etat'; tours = @("est ce que j'ai bien internet là ?"); attendu = 'Commande directe'; interdit = 'Goose'; max_s = 30 }
)
if ($Seulement) { $scenarios = @($scenarios | Where-Object { $_.nom -like "*$Seulement*" }) }
$ok = 0
foreach ($sc in $scenarios) {
    Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
    $entree = (@($sc.tours) + 'quitter') -join "`n"
    $chrono = [Diagnostics.Stopwatch]::StartNew()
    # 21/11/2026 : $OutputEncoding posé DANS ce script ne sert pas au tuyau vers powershell.exe (5.1 prend celui de l'appelant : ASCII
    # dans un terminal neuf -> « mets tout ? jour », 4 cas ratés pour rien). Les tours passent par un fichier UTF-8 lu par cmd « < ».
    $fEntree = Join-Path $env:TEMP "oota_banc_entree_$PID.txt"; [IO.File]::WriteAllText($fEntree, $entree + "`n", (New-Object Text.UTF8Encoding $false))
    $ancienSortie = [Console]::OutputEncoding; try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false } catch {}
    try { $sortie = (cmd /c "chcp 65001>nul & powershell -NoProfile -ExecutionPolicy Bypass -File `"$assistant`" -Simuler < `"$fEntree`"" | Out-String) -replace '\x1b\[[0-9;]*m', '' }
    finally { try { [Console]::OutputEncoding = $ancienSortie } catch {}; Remove-Item -LiteralPath $fEntree -ErrorAction SilentlyContinue }
    $s = [math]::Round($chrono.Elapsed.TotalSeconds)
    # 21/11/2026 : l'invite « Toi » de Read-Host ne passe pas dans la sortie capturée (le découpage d'avant prenait TOUTE la sortie,
    # aide de démarrage comprise : « voir le travail de Goose » faisait rater les cas). On enlève l'aide de démarrage, puis, s'il y a
    # plusieurs tours, on garde ce qui suit la dernière décision « → … » (comme banc-conversations.ps1).
    # (21/11 après-midi : l'aide de démarrage tient en une ligne, « ! = commandes … » ou « ! = choisir qui répond … » ; l'ancienne
    # finissait par « Nouveautés ». Sans ce repère, l'en-tête restait, et son « Goose sur ton PC » faisait rater 12 cas pour rien.)
    $iAide = [regex]::Matches($sortie, '(?m)^\s*(Nouveaut[ée]s\s.*|!\s*=\s*(commandes|choisir qui r[ée]pond).*)$'); $apresAide = if ($iAide.Count) { $sortie.Substring($iAide[$iAide.Count - 1].Index + $iAide[$iAide.Count - 1].Length) } else { $sortie }
    $morceaux = $apresAide -split '(?m)^\s*→'
    $fin = if ($sc.tours.Count -gt 1 -and $morceaux.Count -ge 2) { '→' + $morceaux[-1] } else { $apresAide }
    $raisons = @()
    if ($fin -notmatch "(?i)$($sc.attendu)") { $raisons += "attendu absent ($($sc.attendu))" }
    if ($sc.interdit -and $fin -match "(?i)$($sc.interdit)") { $raisons += "interdit présent : « $($Matches[0]) »" }
    if ($sc.max_s -and $s -gt ($sc.max_s * $sc.tours.Count)) { $raisons += "trop lent ($s s > $($sc.max_s * $sc.tours.Count) s)" }
    $reussi = -not $raisons.Count
    if ($reussi) { $ok++ }
    $court = (($fin -split "`r?`n" | Where-Object { $_.Trim() }) | Select-Object -First 5) -join ' / '
    Write-Host ("[{0}] {1} ({2} s) : {3}{4}" -f $(if ($reussi) { 'OK  ' } else { 'RATÉ' }), $sc.nom, $s, ($court.Substring(0, [Math]::Min(240, $court.Length))), $(if ($raisons.Count) { "`n        -> " + ($raisons -join ' ; ') })) -ForegroundColor $(if ($reussi) { 'Green' } else { 'Red' })
}
Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
Write-Host "`nVraies conversations : $ok/$($scenarios.Count)" -ForegroundColor Cyan
