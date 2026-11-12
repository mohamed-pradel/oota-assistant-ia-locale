---
name: conseil-ia
description: Faire répondre plusieurs IA locales ensemble (Qwen + Gemma qui débattent, puis un juge fusionne). À utiliser pour une question difficile, un avis, une explication importante, ou quand l'utilisateur demande "le conseil" / "plusieurs agents".
---

# Conseil d'IA (plusieurs agents)

Script : `C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\conseil.ps1`
Durée : 1 à 3 minutes. Préviens l'utilisateur que ça prend un peu de temps.

## Étape 1 — Lancer le conseil
Question simple ou de connaissance :
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\conseil.ps1" -Question "la question ici"
```
Question qui demande une info récente (actualité, prix, versions) : ajoute `-Web`.
Question très difficile : ajoute `-Expert` (juge qwen3:8b, plus lent).

## Étape 2 — Répondre
Le texte entre « RÉPONSE DU CONSEIL » et la ligne de « ===== » est la réponse finale : transmets-la à l'utilisateur telle quelle, sans la raccourcir.
Le détail du débat est dans le fichier indiqué après « détail du débat ».

## Pièges
- N'utilise pas le conseil pour exécuter des actions sur le PC (fichiers, commandes) : il sert seulement à réfléchir et répondre.
- Mets la question entre guillemets ; remplace les guillemets internes par des apostrophes.
