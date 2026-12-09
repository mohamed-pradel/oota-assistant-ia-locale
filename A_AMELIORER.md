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
- **Compte rendu de Goose inexact** (02/12 nuit) : minuteur « affiche HH:MM » (c'est MM:SS) -> **reste ouvert**, c'est le compte rendu de Goose (consigne de rapport), pas le testeur. Le 2e volet (après la fin, « Démarrer » ne remet pas 5 min, le testeur ne rejouait pas un minuteur) est **corrigé le 04/12** : `equipe\tester_web.js` reclique « Démarrer » après la fin d'un compte à rebours (page à bouton, sans clavier, affichage MM:SS).
- **Extraction Internet : le 4B échoue souvent au 1er essai** (01/12 soir) : **mesuré le 09/12 en vrai sur 10 questions de liste** : 1 seule montée de modèle sur 10 (villes du Maroc) ; 4 questions sont passées par l'extraction (faits) : 3 réussies, 1 « Les faits fournis ne contiennent pas d'informations » prise pour un fait (présidents de la France, 191 s) -> corrigé le 09/12 (`$reFaitVide`, la page suivante est lue, puis le modèle monte). Les 6 autres sont parties sans faits (réponse directe, 20 à 160 s). Reste : sur les présidents, le 14B répond avec sa mémoire (liste fausse, sans Macron) alors que les faits ne contiennent pas la liste -> la réponse devrait dire « je n'ai pas trouvé la liste » (piste : consigne de la réponse finale, méthode Letta).
- **Noté le 09/12 (essai en vrai, pas corrigé)** : correction de fautes longue : « dérangement occasionner » laissé tel quel (ni LanguageTool ni le 4B ne le voient, et le texte finit sans point) ; une réponse de plus de 12 lignes s'arrête à l'écran (« Entrée : la suite ») même quand il ne reste que 2 lignes (`Doit-Faire-Pause` dans `modules\affichage.ps1`) ; « c'est quoi la capitale de l'Australie ? » passe par Internet (40 s) et « c'est quoi la différence SSD / disque dur ? » par le 14B (145 s) pour des faits que le 8B connaît ; « bon finalement vire-le » (après l'installation d'un logiciel) part chez Goose avec la fiche « desactiver-programme-demarrage » (il désinstalle bien, mais 51 s, « non vérifié ») au lieu de l'outil `installer_logiciel -Desinstaller` (3 à 20 s, vérifié) : « vire / enlève / dégage + le logiciel » n'est pas relié à la désinstallation ; le texte final de l'outil d'installation se coupe parfois sur « : ».
- **Éclairage nocturne : voir l'écran de ses yeux.** Activé puis coupé en vrai le 29/11 au soir (relu dans le registre : octet 18 = 0x15 puis 0x13), mais une capture ne montre pas ce filtre : l'utilisateur doit dire si l'écran jaunit vraiment (« mets le mode nuit »). Si non : le changer une fois à la main, comparer les octets.
- **À décider avec l'utilisateur** : garder ou non la règle « aucun dieu » dans les blagues d'oOTA (appliquée le 02/12, n°312). (Fichiers d'essai supprimés le 02/12 avec son accord.)

## Corrigé le 02/12/2026 (après-midi, conversation de l'utilisateur ; n°338 à 340 du journal)
- « comment je peux te donner un pdf ? » : réponse écrite par le code (glisser, !fichier, Alt+V) ; pièce jointe complète ; « tu sais faire ça ? » -> oui / non (capacites.json).
- « tout va bien » : bavardage, 7 s.

## Noté le 02/12/2026 (après-midi, essais)
- **« tout va bien » -> « Ça va bien, et toi ? »** : oOTA renvoie la question alors que l'utilisateur répondait à SA question « et toi ? ». Piste : la consigne du bavardage voit le dernier échange ; une réponse à « et toi ? » appelle « content de l'entendre », pas une nouvelle question.
- **Glisser-déposer à la souris** : simulé (chemin entre guillemets, ce que Windows Terminal écrit) ; à essayer par l'utilisateur.

## Noté le 02/12/2026 (midi, essais de la fenêtre)
- **« donne moi 12 prénoms de garçon, un par ligne » -> expert 14B** (54 s) ; même chose pour « donne moi 3 conseils pour mieux dormir » (73 s) : une liste simple à écrire devrait être une réponse directe (8B). Piste : la règle « texte à produire » ne connaît pas « donne-moi N … ».
- ~~**Le 8B répète des éléments dans une longue liste** (35 animaux : les mêmes 9 revenaient)~~ **Corrigé le 04/12** (n°347) : la vraie cause était `repeat_last_n=64` d'Ollama (fenêtre < liste), et c'est le **4B** (pas le 8B) qui bouclait ; fix `repeat_last_n=-1` pour le 4B, mesuré 0 doublon.
- **Ctrl+clic sur un chemin** : la séquence de lien est vérifiée (test) et Windows Terminal la souligne, mais le clic lui-même n'a pas été simulé : à essayer par l'utilisateur.

## Noté le 02/12/2026 (chantiers 4 et 5)
- **Résumé d'un document par le 8B** : « envoyée au service clients » (c'est le service clients qui l'envoie), et un « [p. 2] » seul à la fin. Piste : relire la consigne de résumé, citer la page DANS le point.
- **Correcteur** : un mot que LanguageTool a signalé peut être remplacé par le modèle autrement que proposé (« Pouvez vous » -> « Pourriez-vous ») ; le code ne remet que les mots NON signalés. Piste : pour un mot signalé, accepter seulement une proposition de LanguageTool ou une forme très proche.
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
