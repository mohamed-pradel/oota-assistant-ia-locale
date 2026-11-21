---
name: resumer-document
description: Lire et résumer un document du PC (PDF, Word .docx, texte, page HTML) avec les pages citées ; « résume ce PDF », « de quoi parle ce document », « que dit le contrat ».
---

# Résumer un document : lis le vrai texte d'abord

Script : `C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\lire-document.py`
Il sort le texte du fichier avec des repères `[page N]` pour un PDF. Un résumé fait sans avoir lu le fichier est inventé : lis toujours d'abord.

## Étape 1 — Trouver le fichier
Chemin donné : prends-le. Seulement un nom : cherche-le (fiche localiser) dans le Bureau, Documents, Téléchargements. Rien trouvé : demande le nom exact ou le chemin, ne devine pas.

## Étape 2 — Lire
```powershell
python -E -P "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\lire-document.py" "C:\chemin\du\document.pdf"
```
- `DOCUMENT : contrat.pdf (12 pages, 3 400 mots)` puis le texte : c'est bon.
- `PDF SCANNÉ` : ce sont des images, il faut d'abord la reconnaissance de texte (`outils\ocr-pdf.py`).
- `[… COUPÉ …]` : seul le début est lu ; dis-le.
- Un vieux `.doc` : demande de l'enregistrer en `.docx` dans Word.

## Étape 3 — Résumer
Une phrase sur le sujet, puis 4 à 8 points, chacun avec sa page `[p. 3]`. Seulement ce qui est écrit. Termine par la source (le nom du fichier).
Pas : « ce contrat prévoit sans doute une résiliation sous 30 jours ». Mais : « résiliation : préavis de 2 mois [p. 4] ».