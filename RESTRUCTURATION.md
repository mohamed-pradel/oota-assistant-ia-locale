# Restructuration du projet oOTA — plan fondé sur les faits (04/12/2026)

Demandé par l'utilisateur : « restructuration complète, nettoyage en profondeur de ce qui n'est plus utile,
un projet compréhensible qui se base sur des résultats concrets, pas de la théorie. »

Ce plan ne devine rien : chaque classement ci-dessous a été **vérifié** (ce que le code charge, qui lit
quoi, tailles mesurées le 04/12/2026).

## 1. Ce que le projet EST vraiment (mesuré)

**Code vivant** (chargé à chaque démarrage — à ne jamais déplacer sans corriger les chemins) :
- `assistant.ps1` (8 149 lignes) — le moteur.
- `modules\` (12 fichiers, tous chargés par `. (Join-Path …)`) : affichage, dossier, projet, juge,
  surveillant, entree, goose, aiguillage, habitudes, capacites, pieces-jointes, correcteur.
- `outils\` (58), `equipe\`, `voix\`, `image\` — appelés en direct.

**Données vivantes** (écrites/lues en marche) :
- `connaissances\` (67 Mo) : caches réels. `index_disque.txt` (29,6 Mo) est **lu par `outils\localiser.ps1`**.
- `donnees\parcours.jsonl` + `oota-reponses.jsonl` : les deux journaux écrits par oOTA en marche (déplacés de `amelioration\donnees\` le 05/12).
- `amelioration\connaissances.py` : recherche de connaissances, appelée par `assistant.ps1` (ligne ~5648).

**Outillage de développement** (ne tourne PAS dans oOTA ; sert à mesurer/tester) :
- `amelioration\` : bancs, mesures, `marquer-essais.ps1`, `journal-echecs.ps1`… (mélangé avec les données vivantes — c'est un problème).
- `tests\`.

**Historique / sauvegarde** (jamais relu par le code — vérifié) :
- `sauvegardes\` (524 fichiers), `reconstruction\` (copie du projet, 219 fichiers), les instantanés `.avant-*`.

## 2. Pourquoi ça paraît incohérent (les deux vraies causes)

1. **Le code** : l'intention de l'utilisateur est devinée par des dizaines d'heuristiques regex éparpillées,
   chacune née d'un incident daté ; aucun objet central « ce qu'oOTA attend / vient de proposer ». → chantier coordination.
2. **Les fichiers** : la zone de travail est ensevelie sous l'accumulation (865 + 524 + instantanés), donc on
   ne VOIT plus ce qu'est le projet. Le dossier `amelioration\` mélange trois choses très différentes
   (données vivantes, outillage de dev, historique).

## 3. Nettoyage (phase A — sûr et réversible)

- [x] `carnet-commandes.py` (0 octet) supprimé.
- [x] 5 `.pyc` + `__pycache__` supprimés (régénérés par Python).
- [x] 6 instantanés `.avant-*` (9,6 Mo) → `sauvegardes\instantanes-amelioration-20261204.zip`, copies retirées.
- [x] 05/12 : `amelioration\rapports` 323 -> 39 fichiers (284 rapports de novembre non cités -> `sauvegardes\rapports-novembre-20261205.zip`) ;
      25 données que plus rien ne lit (vieux bancs, exemples de la séance d'entraînement retirée) -> `sauvegardes\donnees-mortes-amelioration-20261205.zip` ;
      5 mesures ponctuelles (idées déjà tranchées) + 3 plans terminés et leurs lanceurs -> `sauvegardes\chantiers-termines-20261205\`.

## 4. Structure cible (phase B — claire, un dossier = un rôle)

Racine : seulement les points d'entrée + les docs utiles (README, LISEZ-MOI, CONSIGNES, JOURNAL).
- `moteur\` : `assistant.ps1` + `modules\` (le code vivant).
- `outils\`, `equipe\`, `voix\`, `image\` : inchangés (vivants).
- `connaissances\` : caches et savoirs (vivants).
- `donnees\` : les `.jsonl` de marche (aujourd'hui cachés dans `amelioration\donnees`).
- `dev\` : bancs, mesures, `tests\` (tout l'outillage, séparé du vivant).
- `archive\` : `sauvegardes\` + instantanés + docs historiques (REFONTE_AIGUILLAGE, PLAN_FIABILITE…).
- `reconstruction\` : conservé, marqué « régénéré, ne pas éditer à la main ».

⚠️ **Déplacer un dossier chargé par le code = casser oOTA** tant que tous les chemins (`. (Join-Path …)`,
les `Join-Path $dossier 'amelioration\…'`) ne sont pas corrigés ET revérifiés. Donc phase B se fait **avec les
tests actifs** : chaque déplacement suivi de `tests\lancer-tests.ps1` (« TOUT PASSE ») avant de garder.

### Fait le 05/12 (tests actifs)
- [x] `donnees\` à la racine = ce qu'oOTA écrit en marche (parcours, réponses) ; `amelioration\` = outillage seulement. 11 chemins corrigés, test « Rangement » ajouté.
- [x] Racine allégée (plans finis archivés), carte des fichiers du journal réécrite par rôle.
- Non fait, volontairement : déplacer `assistant.ps1` + `modules\` dans `moteur\`. Raccourcis, installeur, mise à jour GitHub, tests et
  config Goose pointent sur `assistant.ps1` à la racine : beaucoup de risque pour aucun gain mesurable. Idem renommer `sauvegardes\`.

## 5. Chantier coordination (phase C — après la structure)

1. **oOTA annonce une action puis ne la fait pas** (« je désactive », « c'est enregistré »). Aujourd'hui traité
   défensivement (`modules\entree.ps1` réécrit la fausse promesse en « c'est noté ») mais l'action n'est pas FAITE.
2. **Une seule mémoire d'échange** : réunir `$script:tache`, `$script:accordAttendu`, la dernière proposition et
   la dernière question en UN état lu au même endroit en début de tour (le vrai remède à l'incohérence).
3. **Relire les consignes** (`.goosehints`, `CONSIGNES.md`) pour la cohérence de ton, méthode Letta.

Déjà fait (04/12) : un « oui » exécute la PROPOSITION d'oOTA, pas la demande d'avant (`Reponse-Acceptee`).
Fait (05/12) : point 1 vérifié, déjà traité à la cause à trois endroits (pas de correctif de plus). Point 2, première moitié :
`Question-Finale` + `Derniere-Question-Oota` = une seule lecture de « ce qu'oOTA vient de demander / proposer », utilisée par les
5 décisions qui en dépendent (test « 05/12 (coordination) »).
Fait (05/12, après-midi) : point 2 terminé. `Etat-Echange` = UN état lu en début de tour : dernière question / proposition,
accord attendu (marque du tour OU texte écrit par le code, qui survit à un redémarrage), tâche active, « la question parle de la
tâche ». `Suite-De-Tache` le lit au lieu de relire la question avec sa propre expression (`'\?\s*$'` ratait « … ? 😊 » : un « oui »
à une blague relançait la vieille tâche), et un « oui » à une proposition d'oOTA PENDANT une tâche continue la tâche AVEC cette
proposition (avant : un « oui » nu que Goose devait deviner). Test « 05/12 (coordination, suite) ».
Point 3 fait : `.goosehints` et `rappel.md` relus, cohérents entre eux et avec le code (agir seul, preuve avant « fait »,
dernière demande) ; rien ajouté, le « oui à ta proposition » est déjà dit explicitement par le code dans le message
(méthode Letta : pas de règle en double). Relecture des renvois après le rangement : un fichier de clés de banc archivé
à tort, remis (test ajouté).

**Phase C terminée.** Seul reste : un essai en vrai (question d'oOTA → « oui ») quand l'utilisateur n'utilise pas oOTA.

## 7. Coordination entre modèles (demande de l'utilisateur, 05/12 après-midi)

L'utilisateur a précisé ce qu'il entend par « coordination » : le passage de relais quand on monte à un modèle plus gros. « Des fois ça passe pas directement à un modèle au-dessus » et, quand ça monte, « il a oublié la question de base » ; « faut bien expliquer ma demande initiale et qu'il relise un peu la discussion ».
- Fait : `$reMonterModele` + `Demande-De-Base` + reprise dans `Aiguiller` (voir journal, 05/12 après-midi 2). Une demande d'escalade en langage normal est reconnue ; le modèle du dessus reçoit la demande de base (reproches/relances sautés) + un rappel des 6 derniers échanges ; `!chef` pour une action, `!expert` pour une question.
- Déjà en place avant : escalade automatique 4B→8B→14B (juge, Internet, relance Goose) ; la relance Goose reçoit déjà « ce qui a été essayé » (`Deja-Essaye`) et le fil (`Contexte-Goose`).
- Pistes restantes :
  - ~~vérifier que chaque modèle transmet au suivant ce que le précédent avait compris~~ **Fait le 05/12 (piste c)** : les passages de relais journalisent maintenant CE QUE le modèle du dessus reçoit (champ `transmis`, tronqué 500 car.) — dans `Relancer-Goose` (relance Goose) et dans la montée manuelle « passe au-dessus » (étape `escalade`). La transmission de la demande de base est donc vérifiable dans `donnees\parcours.jsonl`.
  - **Pas faites, et non recommandées après mesure** (05/12) : l'échange 4B↔8B (~10 s) **ajoute** de la latence, à rebours du besoin de vitesse ; « un juge qui rate un fait » est une limite du modèle (vérifier un fait demande des connaissances/Internet), risqué à forcer.
- **Mesure vitesse (05/12, 5 776 demandes)** : 1,46 appel modèle/demande ; 82 % des demandes n'utilisent qu'un modèle. Le temps = génération (~11 s, incompressible) + chargement 4B↔8B (inévitable à 6 Go de VRAM). Pas de « gros appel gaspillé » à couper : le code est déjà optimisé (même `num_ctx` partout, 8B en Q3, keep_alive). Vrai levier = matériel.

## 6. Ordre et garde-fou

A (nettoyage sûr) → B (structure, tests actifs) → C (coordination, tests actifs, un correctif = un test).
Les phases B et C modifient l'assistant que l'utilisateur utilise en vrai : elles ne seront livrées qu'avec les tests
repassés (« TOUT PASSE »). Les tests sont en pause sur demande de l'utilisateur ; reprise quand il le dit.
