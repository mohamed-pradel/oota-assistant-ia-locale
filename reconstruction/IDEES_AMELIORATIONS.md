# Idées d'amélioration d'oOTA

Liste issue de la recherche sur Internet du 11/11/2026 (projets d'assistants locaux, GitHub, forums).
On en réalise une par jour, dans l'ordre choisi par l'utilisateur.
Quand l'utilisateur dit « NOTE » : Claude relit cette liste et propose la prochaine idée qui n'est pas encore faite.

Légende : [ ] à faire · [x] fait (avec la date) · [~] en partie fait

## A. Fiabilité du petit modèle (4B)
- [x] 1. Réécrire `outils.json` pour le 4B : verbe d'action en tête, « quand NE PAS utiliser », exemple de format, listes fermées (enum) partout. — fait le 11/11/2026
- [~] 2. N'envoyer que 2 ou 3 outils par demande, selon le type trouvé par l'aiguilleur. (Aujourd'hui, Lancer-Outil n'envoie déjà qu'UN outil, celui de la fiche ; reste à le faire pour Goose et ses extensions.)
- [x] 3. Vérifier les arguments des appels d'outil et réessayer une fois ; si l'appel revient comme du texte, le récupérer dans ce texte. — fait le 11/11/2026 (Lancer-Outil seulement, pas Goose)
- [x] 4. Détecteur de boucle : même outil + mêmes arguments 3 fois de suite → arrêt et réponse avec ce qu'on a. — fait le 11/11/2026 (Lancer-Outil seulement, pas Goose)
- [ ] 5. Limiter la longueur (num_predict) et baisser la température pour l'aiguilleur et les réponses en format imposé.
- [ ] 6. Essayer le mode « chef / exécutant » de Goose : un 14B prépare le plan, le 4B exécute (à tester, le 14B est lent).

## B. Mémoire
- [ ] 7. Trier avant d'enregistrer un souvenir : ajouter / mettre à jour / supprimer / ne rien faire.
- [ ] 8. Dater chaque souvenir, faire remonter ceux qui servent souvent, effacer les vieux inutiles ; limiter le nombre d'appels à la mémoire.
- [ ] 9. Recherche dans `equipe.db` par mots exacts (FTS5) ET par sens.

## C. Recherche dans les documents (`connaissances.py`)
- [ ] 10. Mélanger recherche par mots-clés et par sens (≈ 30 % / 70 %), morceaux de 400 à 600 tokens qui se chevauchent un peu.
- [ ] 11. Second tri des meilleurs résultats (un petit modèle les remet dans l'ordre).
- [ ] 12. Toujours citer la source (fichier + passage) dans la réponse.

## D. Sécurité
- [x] 13. Garde-fou hors du modèle : les commandes destructrices (suppression de dossiers entiers, formatage, registre, extinction…) demandent l'accord, même en mode automatique. — fait le 11/11/2026 (dans le lanceur shell-utf8.cs, fenêtre Oui/Non, journal garde-fou.log)
- [ ] 14. Contenu des pages web = données, jamais des ordres (protection contre les pages piégées).
- [ ] 15. Liste des commandes lancées par Goose + sauvegarde automatique avant une action qui touche des fichiers.

## E. Amélioration continue
- [ ] 16. Chaque échec du journal devient tout seul un test du banc ; un changement de fiche / `.goosehints` n'est gardé que si le banc reste au vert.
- [ ] 17. Enregistrer tout le parcours de chaque demande (outil, réglages, résultat), pas seulement la réponse finale.
- [ ] 18. Préférer les vérifications automatiques au juge IA quand c'est possible.

## F. Vitesse
- [ ] 19. Même taille de contexte (num_ctx) pour chaque modèle, pour éviter les rechargements.
- [ ] 20. Décharger le 14B à la fin d'une mission (`ollama stop`) pour libérer la carte graphique.
- [ ] 21. À creuser : accélération par « brouillon » (un petit modèle propose, le gros vérifie) via llama.cpp.

## G. Nouvelles fonctions
- [ ] 22. Voix hors ligne : mot de réveil « oOTA », transcription (whisper), réponse lue à voix haute (Piper, voix française).
- [ ] 23. Piloter oOTA depuis le téléphone avec Telegram.
- [ ] 24. Rappels et tâches régulières (les tâches planifiées Windows sont à créer par l'utilisateur).
- [ ] 25. Interface plus complète : Open WebUI, ou améliorer `equipe\interface.py`.

## H. Projets à regarder pour s'inspirer
Open WebUI, AnythingLLM, LibreChat, Jan · Deyana, Lore, ZYRON, Ackem, isair/jarvis · Mem0, Letta (mémoire).

## Historique
- 11/11/2026 : liste créée ; idée 1 réalisée (voir JOURNAL_DU_PROJET.md).
- 11/11/2026 (soir) : idées 3, 4 et 13 réalisées.
