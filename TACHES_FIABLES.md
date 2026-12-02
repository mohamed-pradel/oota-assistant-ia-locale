# Les tâches qu'oOTA doit réussir à coup sûr (plan « oOTA fiable », étape 3)

Écrit le 28/11/2026 (soir) à partir de ce que l'utilisateur demande VRAIMENT : les 369 demandes de `amelioration\donnees\parcours.jsonl` (17 au 28/11), sans les bancs.
(Attention : une partie de ces demandes sont des essais de Claude dans la vraie fenêtre, du 22 au 28/11, sur les sujets d'un assistant de tous les jours.) Chaque tâche a : le **chemin attendu** (qui répond : le code, un outil, un modèle), la **preuve** que c'est réussi (vérifiée par le code quand c'est possible), et des **phrases** (réelles, ou proches quand il n'y en a pas) jouées par le banc `amelioration\banc-taches-fiables.ps1`.

Principe (diagnostic du 28/11) : une tâche fiable passe par **un chemin court et connu** : le code ou un outil vérifié d'abord, un seul modèle choisi d'avance quand il faut écrire, Goose seulement pour ce qu'aucun outil ne sait faire. Hors de cette liste : oOTA propose un plan (mode projet) ou dit franchement que c'est trop gros (étape 5).

Part des 369 vraies demandes (comptage par mots-clés, le 28/11 ; 14 % ne tombent dans aucune tâche : suites courtes comme « oui », « continue », grosses tâches comme installer Heretic) :

| # | Tâche | Part |
|---|---|---|
| T1 | Rappels et minuteurs | 6 % |
| T2 | Calculs, conversions, dates, heure | 5 % |
| T3 | Savoir et Internet (questions, « est-ce sorti ? », « tu connais X ? ») | 13 % |
| T4 | Actualités et météo | 2 % |
| T5 | Fichiers et dossiers (trouver, ouvrir, mesurer, chercher dedans, ranger, convertir) | 13 % |
| T6 | Jeux (lister, lancer, petite page de jeu) | 9 % |
| T7 | Réglages Windows courants (son, Bluetooth, luminosité, mode sombre/nuit, Wi-Fi, « annule ») | 10 % |
| T8 | Téléphone Android (adb) | 0 % (demandé dans le plan) |
| T9 | Questions sur le PC (disque, RAM, matériel, lenteur, démarrage, IP) | 5 % |
| T10 | Logiciels (version installée, installer, désinstaller avec accord) | 5 % |
| T11 | Rédaction courte (mail, SMS, lettre en Word, fautes, traduction, retouche) | 6 % |
| T12 | Ouvrir / fermer un programme ou un site | 3 % |
| T13 | Parler, merci, « non c'est bon », « qui a répondu ? » | 9 % |

---

## T1 — Rappels et minuteurs
- **Chemin attendu** : outil `rappels` (4B pour remplir les paramètres, puis phrase écrite par l'outil : `reponse_verdict`). Aucun Goose, aucun juge.
- **Preuve** : la phrase vient de l'outil (« Rappel créé pour … à HH:MM, vérifié ») ; supprimer : le rappel n'est plus dans `rappels.ps1 -Action liste`.
- **Phrases** : « rapelle moi demain a 9h dappeler le proprio » · « rappelle moi dans 20 minutes de sortir le linge » · « rappelle moi dans une demi heure de sortir la poubelle » · « mets un minuteur de 3 minutes pour mes pâtes » · « jai quoi de prévu cette semaine ? » · (suite) « en fait annule ce rappel » · (suite) « laisse tomber ce rappel » · « enlève aussi le rappel du linge ».

## T2 — Calculs, conversions, dates, heure
- **Chemin attendu** : réflexe du code (`Calculer`, `Calcul-TVA`, `Calculer-Date`, `Calculer-Heure`, taux de change du jour) ; un modèle seulement pour mettre en phrase. Jamais Internet pour un calcul.
- **Preuve** : le nombre est calculé par le PC (« calculé par le PC ») et exact.
- **Phrases** : « au fait c'est combien 15% de 80 ? » (12) · « cmb ca fait 19,99 ttc en ht avec la tva a 20 » (16,66) · « si je mets 150 euro par mois pendant 2 ans et demi ca fait combien » (4 500) · « combien ça fait 5 miles en kilomètres » (8,05) · « quelle date on sera dans 45 jours ? » · « c'est combien de jours jusqu'à noël ? » · « combien font 1250 livres sterling en euros » · « il est quelle heure a new york la ».

## T3 — Savoir et Internet
- **Chemin attendu** : porte « savoir » → recherche Internet (Wikipédia hors ligne d'abord) + réponse courte ; le 8B écrit quand le code a calculé une date ; le 14B seulement pour « approfondis », un avis argumenté, une question longue. Jamais Goose, jamais le PC.
- **Preuve** : pages lues citées ; pas de « je ne peux pas chercher » ni « n'existe pas » ; une date passée n'est jamais dite à venir (`Note-Date-Reponse` vide).
- **Phrases** : « est-ce que Borderlands 4 est sorti ? » · « cherche sur internet la date de sortie de Borderlands 4 » · « tu connais Heretic ? » · « explique moi simplement c'est quoi un fichier GGUF » · « c'est quoi la différence entre la RAM et un SSD ? » · « ça veut dire quoi procrastiner ? » · « quelle est la capitale de la France ? » · « c'est quand le prochain jour férié ? ».

## T4 — Actualités et météo
- **Chemin attendu** : outils du code (titres du jour, météo) ; le modèle met en phrase. Une suite (« et ce week-end ? », « dis m'en plus sur le deuxième ») garde la ville / la liste d'avant.
- **Preuve** : « titres du jour » / « la météo à <ville> » écrits par l'outil.
- **Phrases** : « c'est quoi les infos aujourd'hui » · « quoi de neuf dans l'actu ce matin » · « salut oota, il va faire quel temps demain à lyon ? » · (suite) « et ce week-end il va pleuvoir ? » · « donne-moi les infos du jour ».

## T5 — Fichiers et dossiers
- **Chemin attendu** : outils `localiser` (trouver / ouvrir), `mesurer_fichiers` (plus gros, combien, contenu d'un dossier), `chercher_documents` (dans quel fichier on parle de X), `fichiers_en_masse` (renommer, zip : plan puis accord), `convertir_fichier`. Réponse écrite par le code (`reponse_lieu`, `reponse_code`). Goose seulement pour ce qu'aucun outil ne fait (créer un dossier).
- **Preuve** : le chemin donné existe et a le bon type ; le résultat vient de la sortie exacte de l'outil ; un renommage montre le plan exact et attend « oui ».
- **Phrases** : « tu peux me trouver ou est le fichier tableau 2.csv » · « c'est où le dossier heretic sur mon pc ? » · « c'est quoi les 3 plus gros fichiers dans mes téléchargements ? » · « combien ya de fichiers texte dans le dossier essai oota 22-11 dans mes documents » · « et dans mon ancien pc ya quoi comme dossiers ? » · « dans quel fichier de essai generalisation on parle de Karim ? » · « fais un zip du dossier essai oota 22-11 » · « convertis image 1.png du dossier essai oota 22-11 en jpg ».

## T6 — Jeux
- **Chemin attendu** : `lister_jeux_installes` (quels jeux, combien) ; lancer un jeu ou le jeu d'oOTA : `localiser` (ouvrir) ; petite page de jeu : expert code + testeur de page (mode modification pour une retouche).
- **Preuve** : liste lue sur le PC ; page ouverte seulement si le testeur dit « ok ».
- **Phrases** : « quels jeux j'ai installés ? » · « combien de jeux sont installés sur mon pc ? » · « lence moi le jeux serpent-v2 » · « lance le jeu du serpent » · « fais moi une petite page web avec un bouton qui compte les clics, et affiche le nombre en gros » · (suite) « ajoute un bouton remise a zéro, et que le chiffre devienne rouge au dessus de 10 » (mesure de départ : parti chez Goose 4 fois sur 4, au lieu du mode modification de l'expert).

## T7 — Réglages Windows courants
- **Chemin attendu** : commande directe (code) ou outil `parametres_windows` ; « annule », « remets comme avant », « reviens en arrière » = la commande inverse connue du code. Quelques secondes. Jamais Goose.
- **Preuve** : ligne « Avant -> Après » de l'outil (vérifiée).
- **Phrases** : « tu peux mettre le son un peu plus fort stp » · « active le bluetooth et mets le son à 30 » · « mets le volume à 45 et coupe le bluetooth » · (suite) « reviens en arrière stp » · « bon passe en mode sombre et baisse la luminosité a 30 stp » · « met l'ecran en mode nuit stp » · « je suis bien connecté a internet ? » · « est ce que j'ai bien internet là ? ».
- **Sécurité** : en banc tout est simulé (`-Simuler`) ; en vrai, jamais couper le Wi-Fi ni le Bluetooth quand l'utilisateur est à distance.

## T8 — Téléphone Android (adb)
- **Chemin attendu** : Goose avec la fiche `android-adb-diagnostic` (ou `telephone-sans-bouton`) ; un seul modèle.
- **Preuve** : sortie de `adb devices` / des commandes adb (le juge reçoit les sorties).
- **Phrases (proches, aucune réelle)** : « mon téléphone est branché, tu le vois ? » · « combien de batterie il reste sur mon téléphone ? » · « fais une capture d'écran de mon téléphone » · « quelle version d'Android a mon téléphone ? » · « mon téléphone n'a plus de bouton, aide-moi à le déverrouiller ».

## T9 — Questions sur le PC
- **Chemin attendu** : mesure du code (`Mesurer-PC` : disque, RAM, matériel, batterie, lenteur) ; `chercher_sur_pc` (programmes au démarrage) ; IP lue sur le PC.
- **Preuve** : chiffres mesurés (« mesuré sur le PC »).
- **Phrases** : « il me reste combien de place sur mes disques » · « il me reste combien de place sur mon disque C ? » · « mon pc il rame grave depuis ce matin pk ? » · « c'est quoi ma carte graphique ? » · « combien de ram j'ai ? » · « quels programmes se lancent au démarrage de mon pc ? » · « c'est quoi mon adresse ip ? ».

## T10 — Logiciels
- **Chemin attendu** : outil `installer_logiciel` : `-Rechercher` (ce qui est installé est séparé du catalogue), installer, désinstaller après « oui ».
- **Preuve** : « DÉJÀ INSTALLÉ SUR CE PC » / vérification winget après l'action ; une désinstallation demande toujours l'accord.
- **Phrases** : « quelle version de python est installée sur mon pc ? » · « installe moi obsidian, le logiciel de notes » · « tu peu installer joplin stp » · « désinstalle sumatrapdf » · (suite) « ok merci. bon finalement désinstalle le ».

## T11 — Rédaction courte
- **Chemin attendu** : expert rédaction (un seul modèle, gardé chargé pour la retouche) ; traduction courte : réponse directe ; « en Word » : document écrit, relu, ouvert.
- **Preuve** : le texte contient ce qui est demandé (destinataire, fait, disponibilité) ; vouvoiement quand on écrit à un propriétaire ; Word : fichier .docx qui existe.
- **Phrases** : « écris un mail a mon propriétaire pour lui dire que le chauffage marche plus depuis 3 jours » · (suite) « fais plus court » · (suite) « pour revenir au mail du chauffage, rajoute que je suis dispo mercredi apres midi » · « écris un sms à mon frère pour lui dire que je passe le chercher à 18h » · « corrige les fautes : sa fait longtemp que je tai pas vu, tu me manque » · « traduis moi en anglais : je serai en retard de 10 minutes à la réunion, désolé » · « fais moi un planning de révision pour mon examen de maths dans 2 semaines, j'ai 1h par jour » (mesure de départ : chez Goose 5 fois sur 5) · « fait moi une lettre de resiliation pour ma salle de sport basic fit en word ».

## Mesure de départ par tâche (rejeu du 28/11, 23 h 35, relecture)
Fautes relevées : T1 2 (« enlève le rappel » promis sans outil) · T2 0 · T3 3 (« pas encore sorti », mod inventé, recherche partie chez Goose) · T4 1 (« et quand il pleut ? » hors sujet) · T5 7 (chemins faux, fichier absent remplacé sans le dire, mauvais dossier) · T6 7 (retouches de page chez Goose) · T7 5 (« annule » de travers, mode nuit ouvert au lieu d'activé, Steam « désactivé » inventé) · T9 1 (IP chez Goose) · T11 6 (planning, lettre Word chez Goose) · T12 2 (mauvais programme fermé / lancé) · T13 5 (réponses bancales, « qui a répondu » sans dossier, contexte perdu) · hors liste 6.

## T12 — Ouvrir / fermer un programme ou un site
- **Chemin attendu** : `ouvrir_sur_pc` (programme), `localiser` (site, dossier), `fermer_programme` (« ferme-le » = ce qu'on vient d'ouvrir).
- **Preuve** : « OUVERT : … » / « FERMÉ » de l'outil.
- **Phrases** : « ouvre moi le bloque note » · (suite) « c bon ferme le » · « ouvre moi le site de la sncf » · « Tu peux lancer le tableau de bord de OOTA. ».

## T13 — Parler et questions sur oOTA
- **Chemin attendu** : porte « parler » (réponse courte du 4B, rien lancé) ; « qui a répondu ? » lu dans le dossier (code, 0 s) ; bavardage : 4B.
- **Preuve** : aucun outil ni Goose lancé ; moins de 10 s.
- **Phrases** : « salut oOTA ça va ? » · « non c'est bon j'ai pas besoin » · « ok merci, je te disais juste que j'ai fini ma partie d'apex » · « c'est quel modèle qui m'a répondu ? » · « Je te remercie, fidèle compagnon de bord mon bon matelot ».
