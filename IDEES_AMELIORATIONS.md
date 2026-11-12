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
- [x] 5. Limiter la longueur (num_predict) et baisser la température pour l'aiguilleur et les réponses en format imposé. — vérifié la nuit du 11/11/2026 : déjà fait partout (température 0, num_predict 100 à 260) ; juge passé à 160 pour qu'il puisse refaire un calcul
- [x] 6. Essayer le mode « chef / exécutant » de Goose : un 14B prépare le plan, le 4B exécute (à tester, le 14B est lent). — fait le 12/11/2026 : Goose 1.58 n'a plus de mode lead/worker, donc c'est oOTA qui le fait (Plan-Chef : qwen3:14b, 1 à 2 min, puis déchargé) pour les tâches complexes sans fiche, ou avec !chef ; testé en vrai le 12/11 (Projet2027 / Projet2028 : réussi, 3 min environ)

## B. Mémoire
- [x] 7. Trier avant d'enregistrer un souvenir : ajouter / mettre à jour / supprimer / ne rien faire. — fait le 12/11/2026 (memoire.py : decider, trier_souvenir, trier_profil ; utilisé par !retiens, --souvenir et l'interface ; 11/12 + 1 mise à jour acceptable au test)
- [x] 8. Dater chaque souvenir, faire remonter ceux qui servent souvent, effacer les vieux inutiles ; limiter le nombre d'appels à la mémoire. — fait le 12/11/2026 (colonnes utilisations / derniere_utilisation, bonus jusqu'à +0,03, `--memoire nettoyer` LISTE les souvenirs inutilisés depuis 90 jours sans rien supprimer ; toujours 1 seul appel à la mémoire par mission)
- [x] 9. Recherche dans `equipe.db` par mots exacts (FTS5) ET par sens. — fait le 12/11/2026 (index FTS5 sans accents, « œ » compris ; 10/10 contre 6/10 avant)

## C. Recherche dans les documents (`connaissances.py`)
- [x] 10. Mélanger recherche par mots-clés et par sens (≈ 30 % / 70 %), morceaux de 400 à 600 tokens qui se chevauchent un peu. — fait le 12/11/2026 : BM25 sans accents + sens, réglé à 40 % / 60 % ; banc `banc-documents.py` (16 questions) top 5 11/16 → 15/16, top 1 10/16 → 12/16. Les morceaux de ~500 tokens ont été MESURÉS moins bons (14/16) : gardé ~250 tokens, coupés en fin de phrase. Dossiers `vendor` exclus de l'index.
- [x] 11. Second tri des meilleurs résultats (un petit modèle les remet dans l'ordre). — fait le 12/11/2026 : qwen3.5:4b lit les 15 meilleurs passages et donne les plus utiles dans l'ordre ; banc top 1 11/16 → 13/16, top 5 15/16 → 16/16, MRR 0,78 → 0,87 ; coût ~7 s par recherche. Au passage : fichiers de notes avec identifiants exclus de l'index.
- [ ] 12. Toujours citer la source (fichier + passage) dans la réponse.

## D. Sécurité
- [x] 13. Garde-fou hors du modèle : les commandes destructrices (suppression de dossiers entiers, formatage, registre, extinction…) demandent l'accord, même en mode automatique. — fait le 11/11/2026 (dans le lanceur shell-utf8.cs, fenêtre Oui/Non, journal garde-fou.log)
- [x] 14. Contenu des pages web = données, jamais des ordres (protection contre les pages piégées). — fait la nuit du 11/11/2026 (consignes de la recherche Internet, de la vérification du juge et .goosehints ; c'est une consigne, pas un filtre)
- [ ] 15. Liste des commandes lancées par Goose + sauvegarde automatique avant une action qui touche des fichiers.

## E. Amélioration continue
- [ ] 16. Chaque échec du journal devient tout seul un test du banc ; un changement de fiche / `.goosehints` n'est gardé que si le banc reste au vert.
- [ ] 17. Enregistrer tout le parcours de chaque demande (outil, réglages, résultat), pas seulement la réponse finale.
- [~] 18. Préférer les vérifications automatiques au juge IA quand c'est possible. — nuit du 11/11 : banc du juge (amelioration\juge-banc.ps1, 51 cas) ; le juge refait les calculs et vérifie les unités

## F. Vitesse
- [x] 19. Même taille de contexte (num_ctx) pour chaque modèle, pour éviter les rechargements. — fait la nuit du 11/11/2026 : le juge utilisait 8192 au lieu de 16384 → qwen3.5:4b rechargé 2 fois par question (≈ 4,5 s chaque fois, mesuré)
- [x] 20. Décharger le 14B à la fin d'une mission (`ollama stop`) pour libérer la carte graphique. — missions (decharger_tous) + après une réponse d'expert 14B (keep_alive 0, choix de l'utilisateur le 12/11/2026)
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
- Nuit du 11 au 12/11/2026 (PLAN_NUIT.md) : idées 5, 14 et 19 faites ; 18 et 20 en partie.
- 12/11/2026 (matin, à distance) : idée 20 terminée ; idées 6, 7, 8 et 9 faites.
- 12/11/2026 (soir) : idée 10 faite (recherche hybride dans les documents), puis idée 11 (second tri).
