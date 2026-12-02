---
name: ecrire-document
description: Écrire un vrai document Word (.docx) ou PDF (lettre, CV, mail, compte rendu, rapport, liste) et l'ouvrir ; aussi « mets ce texte dans un Word / un PDF ». Marche sans Word ni rien à installer.
---

# Écrire un document Word ou PDF : utilise la boîte à outils

Script : `C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\ecrire-document.ps1`
Il fabrique le .docx sans Word et le PDF avec Edge (présent sur tout Windows), puis relit le fichier avant de dire « FAIT ». N'écris pas ton propre code Word ou PDF : Word n'est pas toujours installé, et un document que personne n'a relu peut être vide.

## Étape 1 — Écrire le texte dans un fichier
Mets le texte complet dans un fichier `.md` (UTF-8), dans `$env:TEMP`. Mise en forme comprise : `# Titre`, `## Sous-titre`, `- élément` (puces), `**gras**`. Une ligne = un paragraphe. Le fichier doit être lu avec `Get-Content -Raw -Encoding UTF8`.
```powershell
Set-Content -Path "$env:TEMP\texte.md" -Value $texte -Encoding UTF8
```

## Étape 2 — Fabriquer le document
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\ecrire-document.ps1" -Fichier "$env:TEMP\texte.md" -Format docx -Titre "Lettre de motivation"
```
PDF : `-Format pdf`. Le fichier va dans `Bureau oOTA` sur le Bureau (autre dossier : `-Dossier "C:\…"`), et il s'ouvre tout seul.

## Lire le résultat
- `FAIT : document Word créé et vérifié : C:\…\Lettre de motivation - 2026-11-21 09h30.docx (12 paragraphes, 3 Ko).` : recopie ce chemin tel quel, c'est la preuve.
- `ÉCHEC : …` : dis ce qui manque (texte vide, Edge introuvable pour le PDF : le .docx marche quand même).
- Pas : « j'ai créé ta lettre ». Mais : « c'est fait : Lettre de motivation - 2026-11-21 09h30.docx, dans Bureau oOTA, ouverte ».