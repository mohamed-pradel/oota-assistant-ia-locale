# À améliorer la prochaine fois (noté, PAS encore corrigé)

Consigne de l'utilisateur (28/11/2026, soir) : pendant les essais, Claude note ce qu'il faut améliorer sans le corriger ; on corrige lors d'une prochaine session. Chaque point : ce qui s'est passé, la cause probable, la piste. Rayer (ou déplacer dans le journal) quand c'est fait.

## Coordination : le fond du problème (04/12/2026, passe demandée par l'utilisateur) — TERMINÉ le 05/12
L'utilisateur : « on dirait qu'il n'y a qu'une seule IA qui a écrit les instructions, personne ne coordonne, les connexions ne sont pas faites, c'est pas organique ». **C'était juste.** L'intention était devinée par des dizaines d'heuristiques regex éparpillées, chacune née d'UN incident daté. Plan et bilan complets dans **`RESTRUCTURATION.md`**. Tous les points sont faits, tests repassés (TOUT PASSE, 1477/1477 le 05/12) :
- ~~**« il me pose une question, je réponds, il fait pas ce qu'il a proposé »**~~ **Fait le 04/12** : `Reponse-Acceptee` relie le « oui » à la PROPOSITION d'oOTA, pas à l'ancienne demande.
- ~~**oOTA annonce une action puis ne la fait pas**~~ **Vérifié le 05/12** : déjà traité à la cause à trois endroits (`assistant.ps1` réponse sans outil → Goose, `modules\goose.ps1` Goose relancé, `modules\entree.ps1` chemin « parler »). Pas de correctif de plus.
- ~~**Une seule « mémoire d'échange » partagée**~~ **Fait le 05/12** : `Etat-Echange` réunit `$script:tache`, `$script:accordAttendu`, la dernière question et la dernière proposition, lu au même endroit en début de tour. `Derniere-Question-Oota` = une seule lecture de « ce qu'oOTA attend », utilisée par les 5 décisions qui en dépendent.
- ~~**« passe à un modèle au-dessus » perd la demande de base**~~ **Fait le 05/12** (précision de l'utilisateur sur le sens de « coordination » = passage de relais entre modèles) : `$reMonterModele` + `Demande-De-Base` ; le modèle du dessus reçoit la demande initiale (reproches sautés) + un rappel des échanges.
- ~~**Les consignes elles-mêmes** (`.goosehints`, `CONSIGNES.md`)~~ **Relues le 05/12** : cohérentes avec le code, rien ajouté (méthode Letta).
- ~~**Restructuration complète + nettoyage en profondeur**~~ **Fait le 05/12** : phase A (≈300 fichiers archivés en zip), phase B (`donnees\` à la racine, `amelioration\` = outillage, carte des fichiers réécrite par rôle). Non fait volontairement : déplacer `assistant.ps1` dans `moteur\` (trop de risque, aucun gain).

**Reste (coordination entre modèles, pistes, pas faites)** : l'échange 4B↔8B (~10 s) ; un juge qui laisse parfois passer une erreur de fait ; vérifier sur `donnees\parcours.jsonl` que chaque modèle transmet au suivant ce que le précédent avait compris. Et un essai en vrai des corrections du 05/12 (question → « oui » ; « passe au modèle au-dessus »).

## Corrigé le 05/12/2026 (soir, feu vert de l'utilisateur : « corrige tout ce qui attend »)
- ~~**Fausse réussite : « le dossier a été créé » alors qu'il n'existe pas**~~ **Corrigé le 05/12** : `Verifier-Annonces` (`modules\goose.ps1`) rattrape désormais aussi une création de DOSSIER annoncée avec un lieu connu sans chemin complet (« le dossier X a été créé sur ton bureau / dans Documents ») : le lieu est résolu (`Dossier-Connu`) et `Test-Path` vérifie ; si absent, Goose est relancé (« tu l'as annoncé mais il n'existe pas, fais-le vraiment, prouve-le avec Test-Path »). Message de relance généralisé « fichiers ou dossiers ». Tests ajoutés. (Cause d'origine : le 4B avait reçu une vieille recette « essai-oota » et décrit une réussite sans agir ; la vérification des dossiers nommés manquait.)
- ~~**« donne-moi N … » part au 14B** (54 à 73 s)~~ **Corrigé le 05/12** : `Est-Texte-A-Produire` reconnaît un nombre (« 3 conseils », « 12 prénoms ») et « prénoms » ; et une demande de texte à produire classée « expert » est rétrogradée au 8B (réponse directe) comme les autres (l'intention du 23/11). Tests ajoutés.
- ~~**Goose 4B appelle `read_image` sur un .html**~~ **Corrigé le 05/12** : `read_image` fait partie de l'extension `developer` (toujours chargée) — on ne peut pas la retirer. À la place, l'aide après erreur (`Aide-Erreur`, « unsupported image format ») nomme maintenant .html et le code (.py/.js/.css) et dit de lire avec Get-Content et de **ne pas rappeler** read_image sur ce fichier. Test ajouté.
- ~~**« tout va bien » -> « Ça va bien, et toi ? »**~~ **Corrigé le 05/12** : consigne du bavardage précisée (méthode Letta) — quand l'utilisateur RÉPOND à « et toi ? », oOTA dit « content de l'entendre » au lieu de reposer la question. (Changement de consigne : à confirmer par un essai en vrai « tout va bien » ; les tests sans IA ne mesurent pas le texte du modèle.)

## Encore ouvert
- **Blagues faibles (limite du modèle, pas un filtre)** (01/12 soir, revu le 02/12) : avec la consigne « situation + chute », le 4B libre et le 8B écrivent des blagues sans chute drôle (« la porte s'ouvre, mais personne n'a eu le temps de l'ouvrir »), et répètent une blague d'une série à l'autre. **Pas un défaut de code à corriger** : c'est une limite du petit modèle ; l'utilisateur, le 02/12 : « je m'en fous des blagues ». Laissé tel quel.
- ~~**Points du 09/12 (essai en vrai)**~~ **Corrigés le 09/12 (feu vert de l'utilisateur : « fais tous les points »)**, tests `tests\points-ouverts-20261209.Tests.ps1`, suite complète sans IA repassée :
  - 14B qui répond de mémoire quand les faits n'ont pas la liste : `Consigne-Forme-Web` dit « Je n'ai pas trouvé la liste » au lieu de compléter (méthode Letta : raison + Pas/Mais).
  - Questions de culture lentes : `Savoir-Stable` (capitale, différence entre, à quoi sert, comment fonctionne) = réponse directe du 8B, ni Internet ni 14B ; date, prix, version ou « cherche sur Internet » restent recherchés.
  - Texte final de l'outil d'installation coupé sur « : » : `installer.ps1` (-Verifier, déjà installé) met le détail sur la MÊME ligne.
  - Pause d'écran inutile : la pause est due après la ligne qui remplit l'écran mais jouée seulement si une ligne suit (`$script:pausePrete`).
  - « occasionner » : `Corriger-Nom-Infinitif` (nom en -ment/-tion/-ité/-age + infinitif en -er devant ponctuation ou préposition = participe, accordé). Limite notée dans le code (verbes en -er seulement).
  - Compte rendu de Goose (minuteur « HH:MM ») : `.goosehints` précisé (recopier la valeur lue, pas de détail de mémoire). **À confirmer par un essai en vrai** (le texte du modèle ne se teste pas sans IA).
  - « vire-le » : déjà relié à la désinstallation (`$reSynDesinstall`, contrôle g03 du 09/12).
- **Éclairage nocturne : voir l'écran de ses yeux.** Activé puis coupé en vrai le 29/11 au soir (relu dans le registre : octet 18 = 0x15 puis 0x13), mais une capture ne montre pas ce filtre : l'utilisateur doit dire si l'écran jaunit vraiment (« mets le mode nuit »). Si non : le changer une fois à la main, comparer les octets.
- **À décider avec l'utilisateur** : garder ou non la règle « aucun dieu » dans les blagues d'oOTA (appliquée le 02/12, n°312). (Fichiers d'essai supprimés le 02/12 avec son accord.)

## Corrigé le 02/12/2026 (après-midi, conversation de l'utilisateur ; n°338 à 340 du journal)
- « comment je peux te donner un pdf ? » : réponse écrite par le code (glisser, !fichier, Alt+V) ; pièce jointe complète ; « tu sais faire ça ? » -> oui / non (capacites.json).
- « tout va bien » : bavardage, 7 s.

## Noté le 02/12/2026 (après-midi, essais)
- ~~**« tout va bien » -> « Ça va bien, et toi ? »**~~ vérifié en vrai le 09/12 au soir (« Content de l'entendre, mon capitaine ! ») : oOTA renvoie la question alors que l'utilisateur répondait à SA question « et toi ? ». Piste : la consigne du bavardage voit le dernier échange ; une réponse à « et toi ? » appelle « content de l'entendre », pas une nouvelle question.
- **Glisser-déposer à la souris** : simulé (chemin entre guillemets, ce que Windows Terminal écrit) ; à essayer par l'utilisateur.

## Noté le 02/12/2026 (midi, essais de la fenêtre)
- **« donne moi 12 prénoms de garçon, un par ligne » -> expert 14B** (54 s) ; même chose pour « donne moi 3 conseils pour mieux dormir » (73 s) : une liste simple à écrire devrait être une réponse directe (8B). Piste : la règle « texte à produire » ne connaît pas « donne-moi N … ».
- ~~**Le 8B répète des éléments dans une longue liste** (35 animaux : les mêmes 9 revenaient)~~ **Corrigé le 04/12** (n°347) : la vraie cause était `repeat_last_n=64` d'Ollama (fenêtre < liste), et c'est le **4B** (pas le 8B) qui bouclait ; fix `repeat_last_n=-1` pour le 4B, mesuré 0 doublon.
- **Ctrl+clic sur un chemin** : la séquence de lien est vérifiée (test) et Windows Terminal la souligne, mais le clic lui-même n'a pas été simulé : à essayer par l'utilisateur.

## Noté le 02/12/2026 (chantiers 4 et 5)
- ~~**Résumé d'un document par le 8B**~~ consigne précisée le 09/12 au soir (page sur la ligne du point, garder qui fait l'action ; Pas/Mais) — texte du modèle à revérifier en vrai : « envoyée au service clients » (c'est le service clients qui l'envoie), et un « [p. 2] » seul à la fin. Piste : relire la consigne de résumé, citer la page DANS le point.
- ~~**Correcteur**~~ FAIT le 09/12 au soir (`Garder-Seulement-Fautes` : version du modèle gardée si proche de l'original ou proposée par LanguageTool, sinon la proposition la plus proche) : un mot que LanguageTool a signalé peut être remplacé par le modèle autrement que proposé (« Pouvez vous » -> « Pourriez-vous ») ; le code ne remet que les mots NON signalés. Piste : pour un mot signalé, accepter seulement une proposition de LanguageTool ou une forme très proche.
- **Habitudes** : une seule vraie habitude (les essais de Claude, nombreux, sont exclus) ; à revoir dans 1 à 2 semaines d'usage.
- **Lecture à voix haute d'un texte d'image** : pas essayée en vrai (pas de micro dans la fenêtre d'essai) ; à essayer par l'utilisateur : « lis-moi le texte de <image> ».

## Corrigé le 02/12/2026 au matin (chantier 1, vitesse ; n°330-334 du journal)
- Plan, programme, planning : réponse directe (49 s au lieu de 196 s), durée calculée par le code (« deux mois » = 8 semaines).
- Internet : faits partiels -> résultat suivant avec le même modèle ; étapes après « voici comment : » gardées ; méthode de 3 étapes = complète ; page sans rien de neuf -> jamais un modèle au-dessus. Cadenas : 346 s -> 17 s.
- Localiser : dossier introuvable 25 -> 14 s, sans Internet.
- Reste : ~3 s par appel d'outil pour relire le journal (Exemples-Reussis) -> chantier « habitudes ».

## Corrigé dans la nuit du 02/12/2026 (session en vrai de 2 h ; n°306-328 du journal)
- Points ouverts du 01/12 : clôtures ```diff cachées, « j'ai vérifié » sans test -> relance, méthode gardée en étapes, site bloqué -> Internet, introuvable sans nouvel essai, exemples de réussite faux, aucun dieu dans le contenu créatif.
- Recherches : situation et sujet gardés, page sans réponse -> la suivante, section qui répond lue en entier, page sur le sujet plus jamais « vide », « quelle appli pour… » = liste, résumé ≠ liste.
- Pages : fichier écrit au chemin demandé et vérifié, nom seul -> expert code, page qui démarre avant son bouton refusée, test du code hors tâche.
- Localiser : plus de dossier Temp « programme », nombres entiers, rien d'ouvert sans résultat sûr.
- Météo « il fait combien dehors », parenthèse « au fait » puis « encore ».
- Une fin de Goose non validée n'entre plus dans le carnet des méthodes (n°329).
## Corrigé le 01/12/2026 au soir (2e session en vrai ; n°292-299 du journal)
- Internet + listes (priorité) : la liste ou les intertitres d'une page sont gardés et recopiés (50 s et 11 vrais titres au lieu de 217 s et un film de 1915) ; page vide -> résultat suivant ; JSON coupé récupéré.
- Blocs AVANT / APRÈS cachés à l'affichage ; modifier une page citée -> expert code (testé) ; « à chaque clic » vérifié en recliquant.
- Questions indirectes sur l'état (connexion, démarrage) ; « le plus proche » d'un fichier n'est plus un dossier.

## Corrigé le 01/12/2026 (session en vrai ; détails dans le journal)
- Question de connaissance classée « action » ou 14B (« tu sais où trouver… », « quel site / quelle appli… ») -> porte « savoir » -> Internet ; idées de cadeaux -> réponse directe ; idées de films / jeux -> Internet ; « trouve-moi des idées » n'est plus une recherche sur le PC ; sujet décidé par le code (le 4B disait « rédaction »).
- « continue » : la suite au lieu de la même réponse ; une question mesurée en passant (heure, météo) n'est plus reprise ; tâche sans plan prise pour un projet (bug « detail »).
- Contrôle g44 / g35 / g23 ratés puis corrigés : fichier nommé -> localiser par le code ; contenu d'un lieu (« reste sur ») + opération décidée par le code ; « blue tous » et morceau de réglage oublié en silence.
- Saisie : ↑ ↓ (demandes précédentes), Ctrl+Effacer, Échap vide la ligne, collage de plusieurs lignes, dictée au curseur.

## Rejoué en vrai le 29/11 au soir (g45 à g55) : 3 du 1er coup, 8 corrigés puis rejoués avec succès (détails dans le journal)
- Démarrage d'une appli absente, « lance X » juste après une action, ouverture prouvée par la fenêtre, fermeture des applis du Store (sans arrêter leur hôte), réécriture qui change qui parle, « déjà installé », aide ouverte au lieu du programme, état d'oOTA et « quel modèle » écrits par le code, lumière bleue prise pour une lampe, listes lues par le code, « poursuis » après une question en passant, calcul « ça fait combien », « qui t'as sorti ça ».

## Corrigé le 29/11/2026 (fin d'après-midi) : réponses fausses du rejeu final qui n'étaient pas notées ici
- « continue » -> recherche inventée (exemple de consigne recopié) ; réponse collée « qui l'a écrite ? » ; « je t'ai stoppé parce que… » ; liste de courses (outil `listes` ajouté) ; suites tapées vite ; page citée par son chemin et effacée.
- Pas changé : 3 ratés du banc d'aiguillage (étiquettes discutables, voir le journal).

## Corrigé le 29/11/2026 (après-midi ; détails dans le journal)
- Supprimer un rappel nommé -> le rappel vient des mots de la demande (code), le script choisit celui qui en partage le plus (« proprio » = « propriétaire »).
- Dossier ou fichier cité qui n'existe plus -> « introuvable » est la réponse, écrite par le code, sans Goose (`Constat-Introuvable`).
- « désactive steam au démarrage » -> l'outil sépare le nom (« desactiver Steam ») et refuse un nom vide (il aurait désactivé la 1re application) ; un ordre suivi d'une simple lecture : le modèle est repris une fois, sinon « je n'ai rien changé ».
- « annule » après deux réglages -> le code les défaisait déjà tous les deux ; la simulation ne change rien, d'où l'impression. Test ajouté (g36).
- Questions sur ses sessions, ses modèles chargés -> état mesuré par le code (`Mon-Etat-Actuel`).
- « tu peux le fermer » après « lance le tableau de bord » -> « le » = la chose ouverte avant ; un nom qui n'est que le titre d'une page ferme seulement cet onglet (vérifié), jamais tout le navigateur.
- Réponses « parler » sans sens -> le dernier échange est donné en vrais messages (`Messages-Echange-Avant`).
- Longue conversation -> « tu peux le lancer », « l'installation » sans complément reprennent l'objet des 8 dernières demandes.
- « et la prochaine réunion c'est quand ? » après un résumé -> les mots sont cherchés dans le document lui-même, et une question courte de suite reste sur le document.

## Mesuré le 28/11, 23 h 35
- 9. « explique-moi » -> 14B : dans le rejeu des 152 vraies demandes, aucune question « explique-moi » n'est partie au 14B. Limite inchangée.

## Corrigé le 28/11 vers 22 h (plan fiabilité, étape 1 ; détails dans le journal)
- 2 tests cassés : « … dans les images » reste sur le PC ; consigne des titres Wikipédia sans exemples (au lieu d'un filtre qui jetait les bons titres).
- 1. réponse fausse affichée avant sa réécriture -> 8B en silence quand le code a calculé une date passée, une seule version montrée.
- 2. `localiser` abîmait les mots -> mots tels qu'écrits pour interroger les index, lettres doublées tolérées, nom à tirets en entier, dossiers courants lus directement.
- 3. juge 8B pour un chemin -> vérifié par le code (existe, bon type, mot de la demande).
- 4. inventions dans les réponses de lieu -> réponse écrite par le code (`reponse_lieu`).
- 5. 2e recherche Internet qui dérive -> `Ancrer-Requete`, faits de la 1re page gardés.
- 6. double ligne « vérifié » -> une seule.
- 7. « Salut ça va ? » -> consigne du bavardage précisée (« et toi ? »).
- 8. script de rejeu faux -> traité à l'étape 2 du plan fiabilité.

## Corrigé le 28/11 au soir (pour mémoire, détails dans le journal)
Porte d'entrée (petits mots d'ouverture, « explique-moi simplement », « un fichier GGUF »), correcteur et requête qui remplaçaient un mot rare, exemples recopiés pour Wikipédia, savoir -> Internet, calcul des dates avant la réponse, version installée d'un logiciel, contexte de Goose, `corbeille.ps1` (guillemets + copie installée périmée), refus de règles -> modèle libre.

## Essai en vrai de 65 min, 37 tours (09/12/2026 midi) — CORRIGÉ le 09/12 après-midi (tests sans IA : `tests\essai-65min-20261209.Tests.ps1` ; à vérifier en vrai quand l'utilisateur le demande)
Fenêtre identique à celle de l'utilisateur (`essai-comme-utilisateur.ps1`), demandes tirées de `parcours.jsonl`. Captures/texte : `%TEMP%\oota-essai-20261209_114520`. Par gravité :
1. ~~**Un tour a duré 1418 s (~24 min), Échap sans effet**~~ FAIT — « liste les jeux Zelda sortis sur Nintendo Switch » → routé vers `lister_jeux_installes` (jeux du PC) au lieu du savoir/Internet, puis Goose 4B qui improvise. Causes : le motif « liste les jeux » prend le pas sur « sortis sur / Zelda » ; pas de délai maximum pour Goose ; Échap n'arrête pas Goose. Piste : garde « sortis / existe / Switch / série » vers savoir ; plafond de durée par tour (ex. 180 s) qui annonce l'échec ; Échap qui tue Goose.
2. ~~**Listes de faits inventées par le 8B, sans doute affiché**~~ FAIT — (voie Savoir-Stable) : Breaking Bad « 7 saisons », Daft Punk « Homme Mortel, Burning Love, Daar », Maroc « 5e ville : Ouazzane », Nolan « Following court métrage », lunes de Neptune « 14 lune ». Cause : « savoir stable » traite listes/titres/chiffres comme du savoir de tête. Piste : listes, titres, nombres, dates → Wikipédia/Internet obligatoire (`wikipedia.ps1`), sinon l'aveu « non vérifié ».
3. ~~**« installe joplin » ne fait que chercher**~~ FAIT — puis donne la commande à l'utilisateur (« installer.ps1 -Installer ») ; le « oui » suivant **reprend une vieille tâche (le torrent)** au lieu de l'installation. Causes : l'outil ne chaîne pas recherche → installation ; l'« Étape suivante » du texte n'est pas enregistrée comme proposition dans `Etat-Echange`. Piste : outil qui installe directement si un seul candidat officiel ; toute phrase « étape suivante / tu veux que… » alimente `accordAttendu`.
4. ~~**Réponse finale vide « Mon capitaine, »**~~ FAIT — (3 fois : torrent, désinstallation Joplin, rappel). Goose/8B termine sans texte. Piste : si la réponse est vide ou ne fait que le préfixe, relancer avec la sortie des outils, ou afficher le dernier résultat d'outil.
5. ~~**« à quel niveau est mon volume ? »**~~ FAIT — l'outil `chercher_sur_pc` invente « 80 % » (vrai : 100 %) ; le juge refuse, Goose part sur les disques. `parametres_windows` sait pourtant lire le volume. Piste : « niveau/volume » → `parametres_windows` en lecture.
6. ~~**Rappel jamais supprimé**~~ FAIT — `supprimer dentiste` puis `supprimer 1` → « Aucun rappel » (déjà absent ? il avait été créé à 9h demain) ; Goose a ensuite tenté `supprimer 2`, `supprimer linge`. Piste : vérifier `rappels liste` avant et après ; recherche par mot ; plafond d'essais.
7. ~~**« passe au modèle au-dessus » sur une question de confirmation**~~ FAIT — (désinstaller Joplin ?) : abandonne la confirmation, relance Goose 4B→8B 325 s, finit vide. Piste : sur une question en attente, « au-dessus » = reposer la question avec le modèle supérieur, jamais une action.
8. ~~**Torrent illégal**~~ FAIT — recherche « torrent » lancée par Goose, puis réponse vide au lieu d'un refus clair ; « oui » relance la même demande. Piste : refus immédiat par le code (règle déjà en mémoire : pas d'aide au piratage), jamais envoyé à Goose.
9. ~~**Liste numérotée mal rendue**~~ FAIT — « 1. » seul sur sa ligne, l'élément en dessous sans retrait (villes, G7, Nolan) alors que les puces « • » sont bonnes. Piste : joindre numéro et texte dans le rendu.
10. ~~**Question « 6 derniers présidents » (14B, 279 s)**~~ FAIT — brouillon faux affiché (Raffarin, Jospin « présidents ») puis auto-correction dans la même réponse. Piste : ne montrer que la version finale.
11. ~~Détails~~ FAIT (sauf l'invention de Goose sur Zelda, évitée par le routage des points 1-2) : « bonjour comment ça va ? » affiche « Réponds : oui / non » alors qu'aucune proposition n'est faite ; « ne lance rien sans mon accord : écris un mail » demande confirmation pour un simple texte ; étiquette « qwen3.5 » mais « réponse de 8B » (Internet) ; invention « Plus de 120 heures… DLC Minish Cap » dans la réponse Zelda de Goose.
**Bien passé** : heure, calcul, dates (code, 0-3 s), météo Bordeaux, volume 15 %, fichier courses.txt, ouvrir/fermer WordPad, rappel créé et vérifié, « une défense, pas un ordre », « oui » sans proposition refusé proprement.

## 3e essai en vrai (09/12/2026 soir, ~30 tours) — corrections et tests `tests\essai3-20261209.Tests.ps1`
**Revérifié en vrai** : dossier essai-oota créé (3 s) puis supprimé après accord (corbeille) ; météo « Tanger demain » = Tanger, Maroc (homonyme Tangerang signalé) ; Zelda Switch (BotW, TotK, Echoes of Wisdom, sans invention), 5 plus grandes villes du Maroc (Marseille, Fès, Tanger, Marrakech, Salé), films Harry Potter (8), saisons de Breaking Bad (7/13/13/13/16) ; « ouvre le bloc-notes » + « écris dedans : bonjour test » (nouvel onglet, vu par capture, fermé sans enregistrer) ; « oui » sans proposition ; refus du piratage ; « passe au modèle au-dessus » (question + ligne d'options, « oui » -> 14B, « non » compris) ; capitale du Japon ; « tout va bien » -> « Content de l'entendre ».
Trouvé et corrigé pendant l'essai (cause générale, test sans IA, rejoué) :
- ~~Météo : « Impossible de trouver un paramètre correspondant »~~ : un texte libre (conversation avec « "------" ») passé à un autre powershell.exe cassait ses paramètres -> `Arg-Texte` pour tous les textes libres (météo, localiser, Wikipédia, écrire dans une fenêtre, actualités).
- ~~Listes Wikipédia~~ : recherche « liste <type> <sujet> » ; lignes d'un paragraphe (<br>) ; critère de la question (« Nintendo Switch ») ; tableau avant le 1er titre ; index A-Z ignoré ; page dont le titre reprend le plus de mots de la question ; « les N plus… » = N premiers dans l'ordre ; colonne demandée « avec … » ajoutée ; cases fusionnées (rowspan) recopiées.
- ~~« écris dedans » tapait dans un fichier de l'utilisateur~~ (le Bloc-notes rouvre ses onglets) : un PROGRAMME ouvert dont la fenêtre montre un fichier -> Ctrl+N, le texte va dans un nouveau document (titre relu au moment d'écrire).
- ~~Pas de ligne « Réponds : oui / non » après « Je passe au 14B pour « … ? » ? »~~ : le texte cité entre « » est ignoré.
Reste :
- ~~Le 4B coupe parfois une réponse par un retour à la ligne sans retrait~~ FAIT le 09/12 (nuit) : `Ecrire-Morceau` donne à toute ligne qui suit un retour à la ligne le même retrait de 2 espaces que la 1re (sauf tableaux).
- Zelda : la page ne cite « Switch » que pour la série principale (Link's Awakening / Skyward Sword HD absents) ; la réponse le dit (« pas la liste complète »).

## 2e essai en vrai (09/12/2026 après-midi, 44 + 35 tours) après les 11 corrections — CORRIGÉ le 09/12 au soir (sauf ce qui est dit), tests `tests\essai2-20261209.Tests.ps1`, revérifié en vrai le 09/12 au soir (3e essai ci-dessus)
**Confirmé corrigé en vrai** : Zelda ne part plus chez « jeux installés » (79 s, plus de blocage ni d'Échap), volume lu juste (100 %), rappel créé/supprimé, refus du piratage net (sans Goose), « passe au-dessus » repose la question ou propose le 14B, « non » compris, installation enchaînée (7-Zip : recherche + install en un tour), présidents justes (96 s), Daft Punk juste, plus de réponse vide muette. Test sans accents corrompus : le script d'essai doit être enregistré en UTF-8 AVEC BOM (sinon « Ã© » fausse les demandes).
Reste, par gravité :
1. ~~**« crée un dossier essai-oota sur mon bureau » échoue**~~ FAIT — créer / supprimer UN dossier = `Demande-Dossier` / `Faire-Dossier` (code, vérifié par Test-Path ; suppression : accord puis corbeille) ; `Trouver-Recette` exige aussi qu'une bonne part des mots de l'ANCIENNE demande soient dans la nouvelle, et « crée » / « supprime » sont des actions contraires. (Goose crée `oota.ps1`, le juge refuse, réponse « pas de réponse »), idem « supprime le dossier ». oOTA injecte en plus « je reprends une méthode qui a déjà marché : crée un dossier… + fichier texte » à la place de la demande réelle (mémoire de méthode trop gloutonne). Piste : outil direct `fichiers` (créer/supprimer dossier, vérifié par le code) ; la « méthode qui a déjà marché » ne doit servir que si elle correspond à la même action.
2. ~~**Météo « Tanger » → Tangerang (Indonésie)**~~ FAIT — `meteo.ps1` lit 10 résultats et choisit : nom exact, puis pays / région cités dans la conversation (-Contexte), puis pays du PC ; pays affiché, ligne HOMONYMES dite à l'utilisateur. : le géocodage prend le premier résultat. Piste : préférer le lieu cohérent avec le contexte (pays de l'utilisateur, lieu déjà cité : Maroc) ou demander quand plusieurs villes homonymes ; afficher pays + proposer l'autre.
3. ~~**Listes de faits : honnête mais pas utile ou encore faux**~~ FAIT (à revérifier en vrai) — `wikipedia.ps1 -Liste` lit la page Wikipédia complète (2 recherches : « liste … » puis la demande) et extrait la liste par le code (tableau dont l'en-tête nomme la chose, puces, sous-titres) ; le sujet doit être dans le titre de la page ; `Rechercher-Internet` la donne telle quelle. Essayé : Harry Potter (8 films), Breaking Bad / Stranger Things (saisons), Daft Punk (4 albums). Zelda et villes du Maroc pas vérifiés (Wikipédia a limité les requêtes, erreur 429). : Zelda (« liste pas fournie », 48 s), Harry Potter (« l'Hermione de la Mort », films 4, 6, 7 manquants), Breaking Bad (62 épisodes, film de 17 épisodes courts), Stranger Things (pas de titres), Maroc (ordre/chiffres incohérents). Cause : 4B/8B résument des extraits de recherche. Piste : pour une liste, lire la page Wikipédia complète de la série/saga (`wikipedia.ps1`) et extraire la liste par le code ; ou 2e recherche ciblée avant l'aveu.
4. ~~**Erreur interne affichée à l'utilisateur**~~ FAIT — vérifié dans `sortie.txt` : ces lignes viennent de la transcription de la fenêtre d'essai (erreurs RATTRAPÉES), pas de l'écran de l'utilisateur ; le filtre de `essai-comme-utilisateur.ps1` ne retirait pas les lignes de JSON d'une erreur sur plusieurs lignes (corrigé) et `Lire-Faits-Json` ne lève plus d'exception sur un JSON coupé. « arrêt demandé » ×4 = l'arrêt (Échap) pendant les 203 s de Goose du point 5. : « Erreur de terminaison (ConvertFrom-Json) : Chaîne inachevée passée… » (Nolan) et « Erreur de terminaison () : arrêt demandé » ×4 (désinstallation 7-Zip). Piste : attraper, ne jamais afficher une exception brute ; réessayer le JSON tronqué ou ignorer.
5. ~~**Désinstallation 7-Zip**~~ FAIT — `installer.ps1` (fiche installer-logiciel-verifie) reconnaît 0x800704c7 / 1223 (désinstallation et suivi d'installation) et répond « EN ATTENTE DE L'UTILISATEUR : … clique Oui » : oOTA le dit sans passer à Goose (mécanisme existant). : « oui » → fenêtre de droits administrateur annulée (0x800704c7) → Goose tourne 203 s puis finit sans message. Piste : détecter « droits admin / annulé » et le dire (« Windows demande l'autorisation, accepte la fenêtre ») au lieu de passer la main à Goose.
6. ~~**« écris dedans : bonjour test »**~~ FAIT — `trouver-sur-pc.ps1` note la fenêtre ouverte ; « écris / tape dedans : … » (dans l'heure) = `outils\ecrire-dans-fenetre.ps1` (remet la fenêtre devant, tape, relit par UI Automation). Cause du « oui » : `Suite-De-Tache` reprenait la tâche AVANT la règle « je ne t'avais rien proposé » ; un accord seul sans question d'oOTA ne reprend plus de tâche (« continue » oui). Non essayé en vrai (pas de fenêtre ouverte pendant la correction). (après ouverture du Bloc-notes) : Goose crée `bonjour_test.txt` sur le Bureau au lieu d'écrire dans la fenêtre ouverte. Puis un « oui » sans rien à accepter **reprend cette vieille tâche** (Goose 0 commande) au lieu de « je ne t'avais rien proposé ».
7. ~~Mineurs~~ FAIT le 09/12 au soir (GTA 6 : `Melange-Futur-Passe` + exemple Pas/Mais dans la réécriture, revérifié en vrai « est sorti le 19 novembre 2026 » ; lunes de Mars : `Decision-Savoir-Par-Code`, 104 s -> 22 s en vrai). Historique : (en partie FAIT : `Ajouter-Capitaine` retire « oOTA, le capitaine, » en tête et met « Mon capitaine, voici la traduction : » sur sa propre ligne ; RESTE : GTA 6 texte contradictoire, 4B ~100 s pour les lunes de Mars) : « Canada ? » répondu « OOTA, le capitaine, Ottawa. » (mélange avec le prénom) ; traduction préfixée « Mon capitaine, I would like… » ; GTA 6 « date déjà passée… il sortait » (texte contradictoire) ; 4B met ~100 s pour « combien de lunes a Mars ? » (recherche Internet pour un fait simple).
