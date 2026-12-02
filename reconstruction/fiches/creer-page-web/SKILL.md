---
name: creer-page-web
description: Créer ou réparer une page web ou un petit jeu HTML (serpent, quiz…), le tester puis l'ouvrir.
---

# Créer une page web ou un jeu HTML

Une page = UN seul fichier .html (CSS et JavaScript dedans), avec le nom et dans le dossier que l'utilisateur donne ; s'il n'en donne pas, sur le Bureau (c'est là qu'il cherche ses pages).
Pas : il demande « chrono.html dans Documents\essais-oota », tu écris `Desktop\chronomètre.html`. Mais : tu écris `C:\Users\<utilisateur>\Documents\essais-oota\chrono.html`.

## Étapes

0. MODIFIER un jeu qui existe déjà (« augmente la vitesse du serpent », « ajoute un score »…) : NE réécris PAS un nouveau jeu.
   - Liste les pages : `Get-ChildItem C:\Users\<utilisateur>\Desktop -Filter *.htm* | Select-Object Name, CreationTime, LastWriteTime`
   - Choisis LE fichier dont parle l'utilisateur, car il peut y avoir plusieurs versions du même jeu :
     1. le nom ou le mot qu'il donne (« v2 », « version 3 », une date) doit être dans le nom du fichier ;
     2. sinon, le fichier de la liste « Fichiers que tu as créés pendant CETTE tâche » ;
     3. sinon, le plus récent de tes fichiers (nom avec « oota »).
     Pas : il dit « le serpent v2 », tu ouvres `Jeu du serpent (oOTA).html`. Mais : tu prends le fichier dont le nom contient `v2`.
   - Lis-le en entier : `Get-Content -Raw -Encoding UTF8 "<chemin>"`
   - Garde TOUT le code et change SEULEMENT les lignes nécessaires (ex. vitesse = le nombre de millisecondes de la minuterie).
   - Enregistre-le SOUS LE MÊME NOM (pas de nouveau fichier), puis fais les étapes 2 et 3.

1. Écris le fichier avec l'outil d'écriture de fichier (text_editor / write), chemin complet (le dossier demandé, sinon le Bureau) :
   `C:\Users\<utilisateur>\Desktop\<nom>.html`
   Si tu n'as que le shell, utilise un here-string. Le `'@` de fin doit être SEUL au début de la ligne :
   ```
   @'
   <!DOCTYPE html>
   ...
   '@ | Set-Content -Encoding UTF8 "C:\Users\<utilisateur>\Desktop\<nom>.html"
   ```

2. Teste la page (faux navigateur, sans risque) :
   ```
   node "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\equipe\tester_web.js" "C:\Users\<utilisateur>\Desktop\<nom>.html"
   ```
   - `"statut":"ok"` → passe à l'étape 3.
   - `"statut":"echec"` → lis le `resume`, corrige le fichier, reteste. 3 essais maximum.
   - Reteste après CHAQUE modification, sur le MÊME fichier : un test fait avant ta dernière modification, ou sur un autre fichier, ne prouve rien pour cette page (oOTA le vérifie et te renvoie au travail).

3. Ouvre la page : `Invoke-Item "C:\Users\<utilisateur>\Desktop\<nom>.html"`. Une page sur le Bureau s'ouvre directement : pas de serveur (un serveur web partagerait tout le Bureau sur le réseau).
   - Si ta correction a cassé ce qui marchait, oOTA a copié les pages avant ton travail : `Get-ChildItem "$env:LOCALAPPDATA\oOTA\copies-pages" | Sort-Object Name | Select-Object -Last 3` ; reprends la copie et refais seulement ta modification.

4. Compte rendu : le chemin du fichier, les touches pour jouer, et le statut du DERNIER test de CE fichier (copie-le, ne le résume pas).

## Pièges

- JAMAIS `\"` dans une commande PowerShell : la barre oblique reste dans le fichier et la page ne marche plus.
- Ne dis pas « le fichier est créé et ouvert » sans avoir fait les étapes 2 et 3.
- Jeu : rien ne doit bouger ni se terminer avant que le joueur appuie sur une flèche.
- Le test clique sur les boutons (« Commencer »), fait tourner le jeu et appuie sur les flèches. Il signale : touches inversées, partie finie toute seule, jeu qui ne bouge plus, cases mal rangées, erreurs. S'il dit « echec », lis TOUT le message : il dit quoi corriger. Le test joue vraiment la partie : un « echec » est un défaut de ta page, jamais une erreur du test. Pas : « le bug des vies vient du système de test, le jeu est prêt ». Mais : tu trouves la ligne qui remet les vies à 5 et tu la corriges.
- Le test ne voit pas tout : avant de dire « c'est fini », relis toi-même ton code en jouant une partie dans ta tête, tour par tour.

## Leçons apprises (erreurs déjà faites, à ne pas refaire)
- Une condition qui interdit le demi-tour doit laisser passer les virages. Vérifie-la avec un exemple : « je vais vers le haut, j'appuie sur droite : est-ce que ça tourne ? »
- Quand rien ne doit bouger au départ, le PREMIER tour de la boucle ne doit rien faire (ni bouger, ni tester les collisions).
- Des cases `<div>` créées en boucle ne se rangent pas toutes seules en grille : il faut le dire dans le CSS.
- Ce qui a été dessiné au tour d'avant reste affiché si on ne l'efface pas.
- Si la partie se termine toute seule après quelques tours : rejoue-la dans ta tête SANS toucher au clavier. Où est la tête au tour 1, 2, 3… ? Si elle bouge, ton jeu n'attend pas le joueur. Relancer la même idée avec d'autres mots ne corrige rien : change la logique.
- Un jeu doit avoir une vitesse humaine : demande-toi « combien de cases par seconde ? ». Une boucle relancée à chaque image d'écran tourne environ 60 fois par seconde.
- Ce qui démarre le jeu (clic, bouton) ne doit pas lancer une 2e boucle si le jeu tourne déjà. Et la page doit dire au joueur comment commencer.
- Collision avec soi-même : la tête ne doit pas être comparée à elle-même, sinon c'est perdu au 1er tour.
- Les murs du jeu = les bords de ce qu'on voit. Vérifie avec les nombres (taille du dessin ÷ taille d'une case = nombre de cases).
- Quand on te signale une erreur, corrige-la : ne la transforme pas en « fonction » du jeu.
- Pour corriger 1 ou 2 erreurs, garde ta page et change SEULEMENT les lignes fautives. Tout réécrire fait revenir les anciennes erreurs.
- Seules les FLÈCHES démarrent et dirigent le jeu. Une autre touche (Maj, Espace…) ne doit rien lancer, sauf si c'est la pause. Tant que la direction vaut 0,0, le serpent ne bouge pas et rien ne peut le tuer. Cette attente se met dans la boucle du jeu, jamais dans l'écouteur des touches : c'est la flèche qui donne la 1re direction. Pas : `if (direction === null) return;` dans keydown (aucune flèche ne marche plus). Mais : keydown change la direction, et la boucle ne bouge pas tant qu'elle est vide. Et la boucle redessine tout à chaque tour (effacer, puis dessiner), sinon rien ne change à l'écran.
- `addEventListener` se met UNE seule fois, au chargement. Jamais dans la fonction qui lance ou relance la partie : sinon chaque touche ajoute des écouteurs et le jeu se bloque.
- Chaque fonction appelée doit être écrite dans la page. Et ce qui lance la boucle du jeu (setInterval) doit vraiment être appelé quand le joueur appuie sur une flèche.
- Avec des vies : chaque mort enlève une vie ET remet le serpent au centre, direction 0,0. « Game Over » seulement à 0 vie ; alors tout repart à zéro (score, vies). La pause ne relance rien si la partie n'a pas commencé. Ne rappelle jamais initGame() (qui remet les vies à 5) après une mort.
- S'inspirer d'autres jeux, c'est reprendre leurs bonnes idées (vies, pause, meilleur score, niveaux…) : liste-les d'abord, puis dis lesquelles tu as reprises.
