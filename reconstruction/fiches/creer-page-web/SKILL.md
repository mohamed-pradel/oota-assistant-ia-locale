---
name: creer-page-web
description: Créer ou réparer une page web ou un petit jeu qui s'ouvre dans le navigateur (jeu du serpent, quiz, calculatrice…). Écrire le fichier sans casser les guillemets, le tester automatiquement, puis l'ouvrir. À utiliser dès que l'utilisateur demande un jeu ou une page HTML.
---

# Créer une page web ou un jeu HTML

Une page = UN seul fichier .html (CSS et JavaScript dedans), sur le Bureau.

## Étapes

1. Écris le fichier avec l'outil d'écriture de fichier (text_editor / write), chemin complet :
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

3. Ouvre la page : `Invoke-Item "C:\Users\<utilisateur>\Desktop\<nom>.html"`

4. Compte rendu : le chemin du fichier, les touches pour jouer, le résultat du test.

## Pièges

- JAMAIS `\"` dans une commande PowerShell : la barre oblique reste dans le fichier et la page ne marche plus.
- Ne dis pas « le fichier est créé et ouvert » sans avoir fait les étapes 2 et 3.
- Jeu : rien ne doit bouger ni se terminer avant que le joueur appuie sur une flèche.
- Le test clique sur les boutons (« Commencer »), fait tourner le jeu et appuie sur les flèches. Il signale : touches inversées, partie finie toute seule, jeu qui ne bouge plus, cases mal rangées, erreurs. S'il dit « echec », lis TOUT le message : il dit quoi corriger.
- Le test ne voit pas tout : avant de dire « c'est fini », relis toi-même ton code en jouant une partie dans ta tête, tour par tour.

## Leçons apprises (erreurs déjà faites, à ne pas refaire)
- Une condition qui interdit le demi-tour doit laisser passer les virages. Vérifie-la avec un exemple : « je vais vers le haut, j'appuie sur droite : est-ce que ça tourne ? »
- Quand rien ne doit bouger au départ, le PREMIER tour de la boucle ne doit rien faire (ni bouger, ni tester les collisions).
- Des cases `<div>` créées en boucle ne se rangent pas toutes seules en grille : il faut le dire dans le CSS.
- Ce qui a été dessiné au tour d'avant reste affiché si on ne l'efface pas.
