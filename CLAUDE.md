# Projet oOTA

- Avant de travailler sur ce projet, lis `CONSIGNES.md` (à la racine) et respecte-le.
- Après chaque modification : `tests\lancer-tests.ps1` (~2 min, sans IA) doit afficher « TOUT PASSE » avant de dire que c'est fait (`-Complet` seulement si une consigne, un modèle, une description de fiche ou `.goosehints` a changé). Une erreur corrigée = un test ajouté dans `tests\` ; pour une fonction qui appelle le modèle, réponse imposée avec `Mock Envoyer`.
- Quand l'utilisateur donne une consigne importante, ajoute-la dans `CONSIGNES.md` (datée, avec la raison). Si tu n'es pas sûr qu'elle soit importante, demande-lui s'il faut la noter.
- Pour modifier les consignes d'oOTA (`.goosehints`, `rappel.md`, fiches) : suivre la méthode Letta notée dans `SAVOIR_OPEN_SOURCE.md` (section 5) : préciser le principe existant au lieu d'ajouter une règle, donner la raison, pas de MAJUSCULES, un exemple « Pas : … Mais : … » si l'erreur revient, l'histoire va dans le journal.
- Avant de réinventer une solution, regarder `SAVOIR_OPEN_SOURCE.md` : ce que d'autres projets d'IA locale font déjà.
- Si une méthode ne donne pas de vrai progrès après un ou deux essais, arrête-la, dis-le à l'utilisateur et propose autre chose.
- oOTA propose elle-même des fiches après ses tâches réussies (`connaissances\fiches-proposees\`, journal `decisions.log`). Au début d'une session de travail, s'il y en a : vérifie chaque commande en vrai, installe la fiche (ou l'ajout) dans `.agents\skills` en la réécrivant à la méthode Letta, puis déplace la proposition dans `fiches-proposees\traitees\`. Une proposition fausse ou inutile va aussi dans `traitees\`, avec une ligne qui dit pourquoi.
