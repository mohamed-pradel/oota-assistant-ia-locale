---
name: imprimante
description: Imprimante : voir les imprimantes et la file d'attente, imprimer un fichier (PDF, Word, texte, image) sans fenêtre, débloquer une impression coincée. « Mon imprimante ne marche pas », « imprime facture.pdf », « l'impression est bloquée ».
---

# Imprimante : utilise la boîte à outils

Script : `C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\imprimante.ps1` (arguments `nom=valeur`).

## Voir l'état (toujours d'abord si « ça n'imprime pas »)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\imprimante.ps1" etat
```
Il dit quelle imprimante est par défaut, si elle est vraie ou virtuelle (« Microsoft Print to PDF » ne sort pas de papier), son état (hors ligne, plus de papier…) et les documents en attente.

## Imprimer
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\imprimante.ps1" imprimer "fichier=facture.pdf" copies=2
```
Un nom simple est cherché sur le Bureau, dans Documents, Téléchargements et Images. `imprimante=pdf` enregistre un PDF dans Documents.

## Débloquer (après l'accord : les documents en attente sont supprimés)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\imprimante.ps1" debloquer
```
Si des documents résistent, il relance le service d'impression : Windows demande la permission administrateur.

## Lire le résultat
- `ENVOYÉ : 3 page(s) … vues dans la file d'attente` : c'est parti ; ne dis pas « c'est imprimé » (le papier, seul l'utilisateur le voit).
- `ENVOYÉ À VÉRIFIER` : demande-lui si la feuille est sortie.
- `AUCUNE vraie imprimante` : explique comment en ajouter une (le chemin est dans le résultat).
- Pas : « ton document est imprimé ». Mais : « je l'ai envoyé à l'imprimante HP (3 pages) ; dis-moi si rien ne sort ».
