# Plan « oOTA fiable » (lancé le 28/11/2026 au soir)

Fil conducteur de la session de travail. Toute session Claude Code qui travaille dessus :
1. lit ce fichier en entier, puis `CONSIGNES.md`, `A_AMELIORER.md` et `REFONTE_AIGUILLAGE.md` (ce qui a déjà été fait) ;
2. reprend à la **première étape non cochée** de la section 4 ;
3. coche l'étape et écrit une ligne dans le carnet de bord (section 6) dès qu'elle est finie, pour qu'une session coupée puisse reprendre.

Feu vert de l'utilisateur pour tout ce plan : agir sans redemander, en français. Pas de nouvelle carte graphique (6 Go) : tout doit marcher avec les modèles actuels.

## 1. Pourquoi
Diagnostic du 28/11 : oOTA mélange trop d'IA par demande (erreurs qui s'additionnent), les petits modèles inventent quand ils ne savent pas, et oOTA vise « tout faire » au lieu de bien faire une liste de tâches. La refonte de l'aiguillage (A à J) a supprimé les boucles ; la justesse n'a pas bougé (banc des vraies conversations : 52/56 avant et après). Ce plan vise la JUSTESSE.

## 2. Règles pendant tout le travail
- `CLAUDE.md` (dossier parent et oOTA) s'applique : corriger la cause, pas le symptôme ; ne jamais souffler la solution à oOTA.
- Après chaque étape : `tests\lancer-tests.ps1` doit afficher « TOUT PASSE » ; une erreur corrigée = un test ajouté.
- Après chaque étape : entrée datée dans `JOURNAL_DU_PROJET.md` (section 9 du journal), copie `reconstruction\` rafraîchie.
- Scripts .ps1 en UTF-8 **avec BOM**.
- **Sécurité (l'utilisateur n'est pas chez lui, il suit à distance)** : ne JAMAIS couper le Wi-Fi, le réseau, le Bluetooth, ni éteindre / redémarrer / mettre en veille le PC. Essais en vrai seulement avec des actions réversibles (dossier d'essai sur le Bureau effacé après, rappels supprimés après) ; sinon `-Simuler`.
- Si l'utilisateur écrit « je joue » : plus aucun test qui charge les modèles (`-Complet`, bancs, essais en vrai) jusqu'à ce qu'il dise qu'il a fini.
- Si une méthode ne donne pas de vrai progrès après un ou deux essais : l'arrêter, le noter, passer à autre chose.
- Les défauts trouvés EN PASSANT, hors de l'étape en cours, vont dans `A_AMELIORER.md` (ne pas s'éparpiller).

## 3. Le plan (dans l'ordre)
**Étape 1 — Repartir d'une base saine.** Corriger les 2 tests cassés en tête de `A_AMELIORER.md`, puis ses 9 points (un par un, chacun testé). TOUT PASSE à la fin.
**Étape 2 — Réparer le rejeu des vraies demandes.** `amelioration\rejouer-vraies-demandes.ps1` jouait 75 demandes en 76 s (une phrase ferme oOTA ou le tuyau casse). Le réparer, puis faire la MESURE DE DÉPART : rejouer les 152 vraies demandes (23 au 27/11), en simulation, avec les vrais modèles ; noter les chiffres (durée, juste / faux à la relecture, chemin pris). C'est la référence pour la suite.
**Étape 3 — La liste des tâches fiables.** Écrire `TACHES_FIABLES.md` : les tâches qu'oOTA doit réussir à coup sûr, tirées de ce que l'utilisateur demande VRAIMENT (parcours.jsonl) : rappels, recherche Internet / savoir, fichiers et dossiers (trouver, ouvrir, ranger), jeux, réglages Windows courants (volume, luminosité…), Android (adb), questions sur le PC (disque, matériel), logiciels (version installée, installer), rédaction courte. Pour chacune : le chemin attendu (outil ou modèle), la preuve que c'est réussi, et 5 à 10 phrases réelles ou proches pour le banc.
**Étape 4 — Un banc par tâche fiable, jusqu'au vert.** Un banc (simulation + vrais modèles) avec ces phrases ; corriger à la cause jusqu'à ce que chaque tâche passe. Ajouter les phrases à `controle-generalisation.json` pour vérifier que ça généralise.
**Étape 5 — Hors de la liste : honnête.** Une demande longue ou hors liste : oOTA propose un plan (mode projet) ou dit franchement que c'est trop gros pour elle, au lieu de tourner. Vérifier que le budget s'applique et que le bilan est clair.
**Étape 6 — Un seul modèle par demande.** Le code choisit tout de suite le modèle selon la tâche (4B, 8B ou 14B) et ce modèle fait tout ; plus de chaîne « 4B puis 8B puis juge » quand ce n'est pas nécessaire. Le juge seulement quand le code ne peut pas vérifier lui-même. Mesurer : nombre d'IA par demande, durée, justesse.
**Étape 7 — Mesure finale.** Rejouer les 152 vraies demandes (étape 2) + tous les bancs ; comparer avec la mesure de départ ; bilan chiffré dans le journal et ici. Préparer pour l'utilisateur ce qu'il doit essayer à son retour (point 4 : son vrai usage pendant quelques jours, puis « mesure depuis la refonte »).

## 4. État d'avancement
- [x] 1 — Base saine (A_AMELIORER.md traité, TOUT PASSE)
- [x] 2 — Rejeu réparé + mesure de départ
- [x] 3 — TACHES_FIABLES.md écrit
- [x] 4 — Un banc par tâche fiable, tout au vert
- [x] 5 — Hors liste : plan ou refus honnête
- [x] 6 — Un seul modèle par demande
- [x] 7 — Mesure finale et bilan

## 4 bis. Pour l'utilisateur, à son retour (préparé le 29/11 pendant la mesure finale)
1. **Utilise oOTA normalement quelques jours**, avec ton raccourci habituel, sans rien changer à ta façon de parler. Ce qui a changé et vaut la peine d'être essayé :
   - les tâches de `TACHES_FIABLES.md` (rappels, calculs, « est-ce que X est sorti ? », fichiers, jeux, réglages, téléphone, questions sur le PC, logiciels, petits textes, ouvrir / fermer, parler) : chacune passe maintenant par un chemin court et vérifié ;
   - retoucher une page ou un code juste après l'avoir demandé (« ajoute un bouton… ») : c'est l'expert qui modifie, plus Goose ;
   - « fais-moi un planning / un menu », « une lettre en Word » : texte écrit directement (et document Word ou PDF fait par oOTA) ;
   - une demande démesurée (« un jeu comme GTA ») : oOTA dit franchement que c'est trop gros et propose une version réduite ;
   - « tu l'as pas rallumé ? » sans rien avant : elle demande de quoi tu parles au lieu de deviner.
2. **Puis demande à Claude Code : « mesure depuis la refonte »**. Ce qu'il fera :
   - `amelioration\rejouer-vraies-demandes.ps1 -Depuis 2026-11-29 -Jusqu <le jour d'après>` (tes nouvelles vraies demandes, rejouées en simulation), relecture juste / faux, puis `-Comparer amelioration\rapports\rejeu-20261128_2335.json,<le nouveau .json>` ;
   - les durées réelles de tes demandes (Goose compris) dans `amelioration\donnees\parcours.jsonl` ;
   - chaque nouvelle erreur : corrigée à la cause, ajoutée à `TACHES_FIABLES.md` et au banc `amelioration\banc-taches-fiables.ps1`.
3. Si quelque chose te gêne (trop lent, une réponse franche « trop gros » à tort, une question de trop), dis-le simplement : c'est noté dans `A_AMELIORER.md` et traité à la session suivante.

## 5. Si la session se ferme
- Reprendre : PowerShell dans `C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA`, puis `.\lancer-fiabilite.ps1 -Reprendre` (ou `claude --resume` et choisir dans la liste).
- Repartir à neuf : `.\lancer-fiabilite.ps1` (une session neuve relit ce fichier et reprend à la première étape non cochée).
- Une étape coupée au milieu : lancer `tests\lancer-tests.ps1` ; si ça ne passe plus, reprendre l'étape.
- Retour en arrière complet : sauvegarde `sauvegardes\avant-fiabilite-2026-11-28\`.

## 6. Carnet de bord
- 28/11/2026 soir : plan écrit, sauvegarde faite, session lancée dans sa propre fenêtre.
- 28/11/2026, 22 h 20, étape 1 faite : les 2 tests cassés réparés à la cause (« dans les images » = PC ; consigne Wikipédia sans exemples), points 1 à 7 de `A_AMELIORER.md` corrigés et testés (8B silencieux quand une date est calculée, `localiser` cherche les mots tels qu'écrits + dossiers courants, lieu vérifié par le code, réponse de lieu écrite par le code, `Ancrer-Requete`, une seule ligne « vérifié », « et toi ? »). Points 8 et 9 = mesures, faits à l'étape 2. `lancer-tests.ps1` TOUT PASSE 1233/1233 ; `-Complet` 1341/1344 (seuls ratés : les 3 du banc d'aiguillage, les mêmes depuis le 27/11). Journal + `reconstruction\` à jour. Préparés pour la suite : `TACHES_FIABLES.md` (brouillon) et `amelioration\banc-taches-fiables.ps1`.
- 28/11/2026, 23 h 40, étape 2 faite. Rejeu réparé (une demande = un oOTA `-Question -Simuler`, fil gardé par fichier, carnet en copie, « ! » sautés). **MESURE DE DÉPART** (code figé de 22 h 20, rapport `amelioration\rapports\rejeu-20261128_2335.md` + `.json` avec les verdicts) sur les 152 vraies demandes du 23 au 27/11 (151 jouées, 1 sautée) :
  - durée (simulation, sans Goose) : 74,7 min au total, médiane 15,8 s, plus longue 269 s, 9 demandes > 2 min, 0 > 5 min (vrai usage d'alors : 316,6 min, médiane 42,5 s, 40 > 2 min, 11 > 5 min, Goose compris) ;
  - appels d'IA notés par demande : 1,71 en moyenne (vrai usage d'alors : 2,66) ;
  - **justesse à la relecture : 94 justes / 139 jugeables (68 %)**, 45 fausses, 12 non jugeables (parties chez Goose, pas lancé en simulation) ;
  - chemins : action 81, rédaction 13, simple 9, code 12, mesures du code 20, Internet 3, parler 3, autres 10 ;
  - point 9 de `A_AMELIORER.md` mesuré : aucune question « explique-moi » n'est partie au 14B (la seule réponse d'« explication » lente : une recette, 169 s). Les lenteurs sont ailleurs : rédaction 60-95 s, code 144-269 s, conseil 178 s.
  - Familles de fautes (pour l'étape 4) : suites de page / de code / lettre Word envoyées chez Goose (7) ; « planning » chez Goose (5) ; chemins de fichiers faux ou fichier absent remplacé sans le dire (6) ; réglages : « annule » de travers, mode nuit ouvert au lieu d'activé (l'outil ne sait pas l'activer), Steam « désactivé » inventé (5) ; contexte perdu ou demande remplacée par la précédente (6) ; rappels promis sans outil (2) ; inventions (Steam désactivé, sessions, mod, « pas encore sorti ») (4).
- 28/11/2026, 23 h 40, étape 3 faite : `TACHES_FIABLES.md` = 13 tâches (T1 rappels … T13 parler), parts comptées sur les 369 vraies demandes, pour chacune chemin attendu, preuve, 5 à 9 phrases, et fautes de la mesure de départ. Banc `amelioration\banc-taches-fiables.ps1` (~85 cas, simulation, vrais modèles).
- 29/11/2026, 3 h, étape 4 faite : banc des tâches fiables 75/84 au 1er passage -> **84/84, les 13 tâches au vert** (rapport `amelioration\rapports\banc-taches-*.md`), après 17 corrections à la cause (familles de la mesure de départ + ratés du banc ; détail dans le journal), chacune avec son test. Non-régression : banc des vraies conversations **54/56** (52/56 avant ; les 2 ratés restants ratent depuis le 27/11), `lancer-tests.ps1` TOUT PASSE 1255/1255. 7 reformulations ajoutées au contrôle de généralisation (g38-g44). Le banc passe `chcp 65001` (accents abîmés dans une console cachée).
- 29/11/2026, 3 h 30, étape 5 faite : (1) le chef du mode projet dit dans le même appel si c'est faisable ; sinon réponse franche + version réduite, rien lancé (`Repondre-Trop-Gros`) ; (2) essai en vrai : « crée moi un jeu comme GTA 6 avec un monde ouvert » n'allait PAS en mode projet mais à l'expert code (phi4, **667 s**, un petit Pygame présenté comme « mini GTA ») -> repéré par le code (`Est-Trop-Gros`) : réponse franche en **1 s** ; un petit site de photos reste fait par l'expert (196 s) ; (3) le budget ne valait que pour Goose : les corrections de l'expert s'arrêtent maintenant à 900 s (`OOTA_BUDGET_EXPERT_S`) avec la meilleure version et ce qui manque. Budget de Goose et bilan partiel : déjà testés (`ia-simulee`, surveillant). Tests ajoutés.
- 29/11/2026, 3 h 45, étape 6 faite : chaîne à 2 modèles la plus courante au départ = Besoin-Info (4B) puis réponse (8B) -> quand le 8B répond, il décide seul ([AGIR] pour le PC, `[CHERCHER: …]` pour Internet) et répond lui-même avec les résultats ; la rédaction ne reçoit plus de recherche Internet « d'avance » (« fais plus court » : 30 s et un 2e modèle en moins) ; le juge IA reste seulement pour les réponses du 4B et les actions que le code ne sait pas vérifier (étapes F de la refonte et 1 de ce plan : lieux vérifiés par le code). Mesure sur les dossiers des 2 bancs (162 demandes) : 2 modèles ou plus **11 %** (départ : 19 %), Besoin-Info appelé 2 fois, **1,25 appel d'IA par demande** (départ : 1,71). Restent à 2 modèles, par nécessité : tri 4B puis réponse 8B, recherche web qui monte du 4B au 8B, équipe de code (4B/14B/phi4). Comparaison sur les 152 vraies demandes : étape 7.
- 29/11/2026, 5 h 45, étape 7 faite, **plan terminé**. Rejeu final des 152 vraies demandes (`amelioration\rapports\rejeu-20261129_0428.md` / `.json`, même relecture) : **113 justes / 142 jugeables (80 %)** contre 94 / 139 (68 %) au départ ; fausses 45 -> 29 ; plus longue 269 s -> 180 s ; médiane 15,8 -> 16,8 s ; durée totale en simulation 74,7 -> 84,2 min (des demandes qui partaient chez Goose, gratuites en simulation mais de 1 à 5 min en vrai, sont maintenant faites par l'expert). Bancs : tâches fiables **84/84** ; vraies conversations **54/56** (52 avant) ; aiguillage **99/102** (3 ratés connus depuis le 27/11) ; `lancer-tests.ps1` TOUT PASSE **1259/1259**. Deux régressions vues à la relecture et corrigées (« vas-y » à une question d'accord après un redémarrage ; « j'ai ajouté à ta liste » inventé), ainsi qu'une erreur de la nuit (« monte le son »). Restes : `A_AMELIORER.md`. Pour l'utilisateur : section 4 bis.
