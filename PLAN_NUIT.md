# Plan de la nuit du 11 au 12/11/2026 — améliorer oOTA, ses agents et Goose

Écrit par Claude Code le 11/11/2026 à 22 h 45, à la demande de l'utilisateur, qui dort pendant ce travail.
La session de nuit ne connaît pas la conversation de la soirée : TOUT ce qu'il faut savoir est ici, dans
`JOURNAL_DU_PROJET.md` (sections 7 et 9, problèmes 1 à 45) et dans `IDEES_AMELIORATIONS.md`.

## Règles absolues (l'utilisateur n'est pas là pour valider)

1. **Rien qui modifie le PC** : pas d'installation, de désinstallation, de suppression, de réglage Windows, de
   modification du registre, de service, de pilote ni de tâche planifiée. Seulement de la LECTURE du PC.
2. **Pas de test Goose réel.** Les bancs passent toujours par `assistant.ps1 -Simuler` (depuis le 11/11 à 22 h,
   `Lancer-Goose` ne lance jamais Goose avec `-Simuler`). La fenêtre Oui/Non du lanceur UTF-8 ne doit jamais s'ouvrir.
3. **Avant chaque changement** : copie `.bak` du fichier. **Après chaque changement** :
   `amelioration\banc-essai.ps1 -Aiguillage -Outils`. Si un score baisse, remets le `.bak` et note l'échec.
4. **Ne touche pas** à ce que l'utilisateur a refusé ou décidé : `oota_identite.md` (fiche d'identité), le prénom dans
   l'identité, le surnom « mon capitaine », l'équipe allégée, la suppression de phi4 ou llama2, Git.
5. **Une autre session Claude peut travailler en même temps** : `ListAgents`, puis préviens-la avec `SendMessage`
   avant de modifier `assistant.ps1`, `banc-essai.json` ou `outils.json`, et relis le fichier juste avant de l'éditer.
6. **Ollama est partagé** : pas deux gros tests en même temps. Les modèles 14B prennent 3 à 5 min par réponse.
7. Ne mets jamais de mot de passe, de clé, ni d'adresse mail dans une fiche ou dans un rapport.
8. Respecte `CLAUDE.md` (fiches Goose en français pour un petit modèle, index `.goosehints`, journal, reconstruction).
9. Dans le doute : n'agis pas, écris la question dans le rapport.

## Tâches, dans l'ordre

### A. oOTA découvre la machine (demande de l'utilisateur : « connaître mon ordinateur sur le bout des doigts »)
But : oOTA et Goose savent ce qu'il y a sur le PC et comment ouvrir ou régler n'importe quoi, sans deviner.
1. Script **en lecture seule** `Assistant oOTA\outils\carte-machine.ps1` (UTF-8 avec BOM) qui écrit
   `Assistant oOTA\connaissances\carte_machine.md` et `carte_machine.json` :
   - matériel (modèle, processeur, RAM, carte graphique, disques, écran, batterie), Windows (version, build, langue) ;
   - **programmes installés** : nom, version, éditeur, dossier, et **comment les lancer** (exécutable ou AppID) ;
   - **tous les raccourcis** : menu Démarrer (utilisateur + tous les utilisateurs), Bureau, barre des tâches épinglée,
     avec leur cible ;
   - applications du Microsoft Store (`Get-StartApps` : nom + AppID, lancement `shell:AppsFolder\<AppID>`) ;
   - **pages de Paramètres** `ms-settings:` (liste connue, regroupée par thème) et panneaux `control.exe` / `.msc` / `.cpl` ;
   - dossiers importants (Bureau, Documents, Téléchargements, OneDrive…, avec leur taille), lecteurs ;
   - programmes au démarrage, imprimantes, périphériques, réseau (sans mot de passe Wi-Fi) ;
   - navigateurs et applications par défaut (`.pdf`, `.mp4`, `http`…).
   Aucun contenu de fichier personnel, aucun mot de passe, aucun historique de navigation.
2. Fiches Goose (format de `CLAUDE.md`, moins de ~1000 tokens, ajoutées à l'index `.goosehints`) :
   - `connaitre-ma-machine` : lire `carte_machine.md` avant de répondre sur le PC ; régénérer la carte si elle a plus de 7 jours ;
   - `ouvrir-programme-ou-parametre` : trouver dans la carte le programme, le raccourci ou la page `ms-settings:`
     et l'ouvrir (`Start-Process`). Ouvrir n'est pas modifier : pas besoin de demander.
3. oOTA : le type `mesure` / l'enquête peuvent citer la carte. Ajoute un outil sûr `ouvrir` dans `outils.json`
   SEULEMENT si les bancs restent au maximum. Ajoute des cas au banc (en simulation).
4. Teste avec `assistant.ps1 -Question "…" -Simuler` : « ouvre la calculatrice », « ouvre les paramètres Bluetooth »,
   « quels logiciels j'ai pour retoucher des photos ? », « quelle est ma carte graphique ? ». Ne lance pas réellement
   les ouvertures pendant les tests, sauf la calculatrice, que tu refermes ensuite.

### B. Vérifier les réflexes ajoutés le 11/11 (problème 41)
1. Expert code : `assistant.ps1 -Question "Écris une fonction Python qui vérifie un numéro de carte bancaire (Luhn), avec des tests."`.
   Vérifie que phi4 écrit des `assert`, que `equipe\tester_code.py` les lance et que la correction automatique marche.
2. Juge : un jeu de ~50 questions (culture, définitions, calculs déguisés, questions sur l'utilisateur, hors sujet)
   avec des réponses justes et fausses → mesure les faux refus et les erreurs non vues. Ajuste la consigne si besoin.

### C. Les échecs passés
1. Relis `amelioration\donnees\oota-reponses.jsonl` (types `juge-refus`, `juge-verif`, `simple-vers-goose`, réponses
   longues ou étranges) et `journal-echecs.ps1` s'il existe. Corrige ce qui est sûr, note le reste.

### D. `IDEES_AMELIORATIONS.md`
Avance seulement sur les idées sans risque. Coche ce qui est fait.

## Fin de chaque tâche
- Entrée datée dans `JOURNAL_DU_PROJET.md` (section 7, sous `<!-- NOUVELLES ENTRÉES CI-DESSOUS -->`, en suivant la section 9), copie `reconstruction\` (`amelioration\sauvegarde.ps1`).
- Coche la tâche dans ce fichier.

## Le matin (ou quand tout est fini)
Écris `Assistant oOTA\RAPPORT_NUIT.md`, en français simple : ce qui a été fait, les scores des bancs avant et après,
ce qui a échoué et a été annulé, et **la liste des décisions qui attendent l'utilisateur** (à cocher). Puis arrête la boucle.

## Avancement
- [x] A. Carte de la machine + fiches (23 h 05 : carte-machine.ps1, trouver-sur-pc.ps1, 2 fiches, 2 outils ; banc 76/76 et 23/23)
- [x] B. Vérification des réflexes du 11/11 (code : correction avec détection du code identique + escalade ; juge 46/51 → 51/51, sans rechargement)
- [x] C. Échecs passés (journal des échecs nettoyé des simulations, refus du juge comptés, règle « pas de commandes Linux »)
- [x] D. Idées sans risque (5, 14, 19 faites ; 18 et 20 en partie)
- [x] Rapport du matin (RAPPORT_NUIT.md, 23 h 50)
