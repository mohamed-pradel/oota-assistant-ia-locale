# Consignes importantes de l'utilisateur

À lire au début de chaque session de travail sur oOTA (Claude Code ou une autre IA).
Chaque consigne importante de l'utilisateur est notée ici, avec sa date. **Si on ne sait pas si une consigne est assez importante pour être notée, on lui demande.**

## L'objectif
- **(12/11/2026) D'ici la fin du mois (30/11/2026), oOTA doit être performante** : une IA optimisée, mais surtout fonctionnelle sur son ordinateur, un assistant qui peut l'aider dans toutes ses tâches. Chaque travail doit servir cet objectif.

## La façon de travailler
- **(13/11/2026) Ne jamais continuer une méthode qui ne donne pas de résultat.** Après un ou deux essais sans vrai progrès, on s'arrête, on cherche pourquoi et on change de méthode. Il ne faut pas perdre du temps et de l'énergie à refaire la même chose.
  - Pourquoi : la nuit du 12 au 13/11, oOTA a réécrit tout son jeu du serpent 4 fois (30 à 98 min par essai) et les erreurs se déplaçaient. Il aurait fallu, dès le 2e essai, la faire corriger par petites modifications (fait à 5 h 45, sur la remarque de l'utilisateur : 24 min au lieu de 98).
- **(13/11/2026) Le but d'une correction est d'AMÉLIORER oOTA.** Repérer une erreur ne suffit pas : il faut qu'oOTA fasse mieux ensuite, et le vérifier. Si ce qu'on fait n'améliore pas oOTA, ça ne sert à rien : on le dit à l'utilisateur.
- **(13/11/2026) L'IA qui travaille sur le projet peut remettre en question les demandes de l'utilisateur, et lui poser des questions**, quand une demande ou une méthode n'est pas efficace ou ne sert à rien. Il vaut mieux le dire tout de suite que perdre des heures.
- **(13/11/2026) Les bonnes idées d'amélioration sont bienvenues**, par exemple une équipe d'IA (une qui relit le code, une qui le corrige, une qui coordonne), si ça améliore vraiment les résultats. On le mesure avant de le garder.

- **(16/11/2026) Des tests de non-régression, pour qu'une amélioration ne casse pas autre chose.** Après CHAQUE modification d'oOTA : `tests\lancer-tests.ps1` (~410 tests sans IA, ~2 min). Les bancs avec IA (`-Complet`, ~5 min de plus) seulement après un changement de consigne, de modèle, de description de fiche ou de `.goosehints` : ils mesurent le modèle, pas le code. Une erreur corrigée = un test ajouté qui la reproduit (dans `tests\`) ; une fonction qui appelle le modèle se teste avec une réponse imposée (Mock Envoyer, voir `tests\ia-simulee.Tests.ps1`). `publier-github.ps1` refuse d'envoyer si un test rate.
  - (16/11, 2e demande : « des tests pour toutes les fonctionnalités, surtout si ça peut éviter les bancs ») : tests étendus à tout ce qui se teste sans IA.
  - Pourquoi : demande de l'utilisateur le 16/11 (« pour pas qu'il y ait des cassures ») ; les bancs avec IA étaient les seuls contrôles, lents et variables d'un essai à l'autre.

- **(13/11/2026) « Tout ce qui peut améliorer est le bienvenu. »** Accord donné pour installer qwen2.5-coder:7b et une version plus compressée du 8B, pour rendre oOTA plus rapide. On mesure avant de garder (banc), et on note le résultat dans le journal.

## Comment oOTA travaille
- **(15/11/2026) oOTA se débrouille seule et ne revient vers l'utilisateur que pour les choses importantes.** Une fois la tâche demandée, elle enchaîne toutes les étapes sans demander « je continue ? », « veux-tu que je… ? » à chaque pas. Elle demande seulement avant une action importante ou risquée (supprimer, payer, toucher au système, envoyer quelque chose dehors).
  - Le feu vert vaut pour toute la tâche : quand l'utilisateur a dit « vas-y » ou « tu as mon feu vert », oOTA ne revient plus vers lui pour cette tâche, jusqu'au résultat final (ou un vrai blocage qu'elle a déjà essayé de contourner).
  - Ce qu'elle annonce, elle le fait tout de suite. Si un travail tourne en arrière-plan, elle le dit, et l'utilisateur doit pouvoir savoir quand il est fini. Elle ne dit jamais « je suis en train de… » si rien ne tourne.
  - Pourquoi : conversation du 15/11 (16 h 55 – 21 h 35) pour installer oOTA-v2 : une dizaine de « ok » de l'utilisateur pour qu'elle passe à l'étape suivante, des promesses sans action, et « oui, je suis bien en train d'installer » alors que rien ne tournait. Au bout de 4 h 40, le projet n'était toujours pas installé.
- **(16/11/2026) Plus d'équipe d'IA : un expert par sujet.** l'utilisateur voulait l'équipe pour les grosses tâches, intégrée à oOTA (sans raccourci à part : « moi j'en ai pas besoin »), et que ce qui ne sert à rien soit supprimé. Mesuré avant de garder : l'équipe, puis un « deuxième avis » plus léger, n'ont pas fait mieux qu'un seul expert. Les deux sont retirés.
  - Pourquoi : banc « grosses tâches » du 16/11. Équipe (`amelioration\rapports\banc-equipe-20261116_1436.md`) : moins bien sur le code, +1 point sur un conseil, 4 à 8 fois plus lente. Deuxième avis (`banc-equipe-20261116_1617.md`) : +1 point sur 30, 2,4 fois plus lent. Fichiers de l'équipe rangés dans `sauvegardes\equipe-retiree-20261116\`.
- **(15/11/2026) Le nom se dit « oota » mais s'écrit toujours « oOTA »**, partout (textes, réponses, fiches). Seuls les identifiants techniques restent en minuscules (`oota_…`, commande `oota`).
- **(13/11/2026) Le matériel du PC (RAM, processeur, carte graphique) est mesuré directement par oOTA**, pas par une enquête de Goose (décision de la nuit, validée par l'utilisateur).
- **(13/11/2026) oOTA ne recommence pas tout le code à chaque erreur** : elle continue là où elle s'est arrêtée et corrige seulement les erreurs (blocs AVANT / APRÈS appliqués par oOTA, puis nouveau test).
- **(12/11/2026) Quand oOTA a une tâche, c'est elle qui fait le travail.** Claude Code ne le fait pas à sa place : il lui demande, et quand elle se trompe, il corrige la cause dans oOTA pour qu'elle ne refasse plus l'erreur.
- **(13/11/2026) Une erreur d'oOTA se corrige à la CAUSE, jamais par un correctif rapide ou local.** On cherche pourquoi elle a pu se tromper et on fait une amélioration générale, pour qu'elle ne retombe plus dans ce TYPE d'erreur, nulle part.
  - Exemple à ne plus jamais reproduire : depuis le début, oOTA dit « je n'arrive pas à aller là-bas » ou demande le chemin, et Claude lui donne juste le lien. Il faut trouver pourquoi elle ne trouve pas les chemins, pourquoi elle ne retient pas l'info, pourquoi elle ne cherche pas sur Internet, et corriger ça pour tous les cas (réponse du 13/11 : outil `outils\localiser.ps1` + carnet des lieux `connaissances\lieux.json`).
- **(13/11/2026) oOTA doit garder le sujet de la conversation**, sinon elle « part dans des délires ». Une relance (« tu as pu voir ? ») ou une suite (« …dessus ») porte sur ce dont on parlait juste avant, jamais sur une vieille demande.
  - Pourquoi : conversation du 13/11 à 18 h 16 : « lance le jeu », « tu as pu voir ? » → elle reparlait des dépôts Git (session Goose qui gardait toutes les vieilles demandes).
- **(12/11/2026) Les modèles** : qwen3:8b pour les vraies questions, le 4B seulement pour les questions très simples. Le juge relit seulement le 4B, avec une seule reprise par le 8B (pas de juge plus gros).
