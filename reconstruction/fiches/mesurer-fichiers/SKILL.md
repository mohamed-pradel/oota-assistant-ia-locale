---
name: mesurer-fichiers
description: "Questions sur les fichiers d'un dossier : combien, le plus gros, le plus récent, taille, quels sous-dossiers, quel fichier contient un mot (« combien de photos dans… », « dans quel fichier on parle de X ? »)."
---

# Mesurer des fichiers et des dossiers (lecture seule)

Le script calcule lui-même les chiffres : ne les calcule pas de tête et n'écris pas ta propre commande.

## Étapes

1. Choisis les paramètres :
   - `-Dossier` : un nom courant (Téléchargements, Images, Bureau, Documents, Vidéos, Musique, projet oOTA), `ordinateur` pour tout le PC, ou le chemin complet.
     Une question sur tout le PC (« sur mon ordinateur ») = UN appel avec `-Dossier ordinateur`, pas un appel par dossier : le script parcourt lui-même tous les disques (`plus-gros` ou `taille`).
   - `-Filtre` : `*.md`, `*.pdf`… ou une catégorie : `photos`, `videos`, `musiques`, `documents`, `tout`.
   - `-Operation` : `compter`, `plus-gros`, `plus-recent`, `plus-ancien`, `taille`, `lister` (les fichiers), `dossiers` (les sous-dossiers : « quels dossiers », « qu'est-ce qu'il y a dans »), `contient` (les fichiers qui contiennent un mot : « dans quel fichier on parle de X »).
   - `-Texte` : seulement avec `contient` : le mot cherché, recopié de la demande. Le script lit lui-même les fichiers (textes, .csv, pages, Word) et cherche aussi dans les sous-dossiers.
     Un lieu en mots simples (« mon ancien PC ») se met tel quel dans `-Dossier` : le script le retrouve lui-même.
   - `-SousDossiers` : `non` si la question dit « directement dans », sinon `oui`.

2. Lance (exemple) :
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\mesurer-fichiers.ps1" -Dossier "Téléchargements" -Filtre tout -Operation plus-gros -SousDossiers non
   ```

3. Réponds en recopiant la ligne « RÉSULTAT : … » telle quelle (nom exact, nombre exact, taille exacte), et précise si les sous-dossiers sont comptés.

## Pièges
- « ÉCHEC : dossier introuvable » : donne le chemin complet, ou utilise la fiche `localiser` pour le trouver, puis relance.
- Pour la place libre sur un disque, ce n'est pas cet outil : oOTA la mesure directement.
