---
name: mesurer-fichiers
description: Répondre exactement aux questions chiffrées sur des fichiers et des dossiers (combien de fichiers .md ou de photos, le plus gros fichier, le plus récent, la taille d'un dossier), sans écrire soi-même la commande. À utiliser pour « combien de fichiers… dans… », « le plus gros fichier de mes téléchargements », « quelle est la taille du dossier… ».
---

# Mesurer des fichiers et des dossiers (lecture seule)

Le script calcule lui-même les chiffres : ne les calcule pas de tête et n'écris pas ta propre commande.

## Étapes

1. Choisis les paramètres :
   - `-Dossier` : un nom courant (Téléchargements, Images, Bureau, Documents, Vidéos, Musique, projet oOTA) ou le chemin complet.
   - `-Filtre` : `*.md`, `*.pdf`… ou une catégorie : `photos`, `videos`, `musiques`, `documents`, `tout`.
   - `-Operation` : `compter`, `plus-gros`, `plus-recent`, `plus-ancien`, `taille`, `lister`.
   - `-SousDossiers` : `non` si la question dit « directement dans », sinon `oui`.

2. Lance (exemple) :
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\mesurer-fichiers.ps1" -Dossier "Téléchargements" -Filtre tout -Operation plus-gros -SousDossiers non
   ```

3. Réponds en recopiant la ligne « RÉSULTAT : … » telle quelle (nom exact, nombre exact, taille exacte), et précise si les sous-dossiers sont comptés.

## Pièges
- « ÉCHEC : dossier introuvable » : donne le chemin complet, ou utilise la fiche `localiser` pour le trouver, puis relance.
- Pour la place libre sur un disque, ce n'est pas cet outil : oOTA la mesure directement.
