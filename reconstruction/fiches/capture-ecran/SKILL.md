---
name: capture-ecran
description: Prendre une capture d'écran (« fais une capture d'écran », « screenshot ») : tous les écrans, après 3 s, enregistrée dans Images\Captures oOTA, relue puis ouverte.
---

# Capture d'écran : l'outil d'oOTA

Pas besoin de PowerToys ni d'une commande écrite à la main : le script prend l'image, l'enregistre et la relit pour prouver qu'elle n'est pas vide.

## Étape 1 — Prendre la capture
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\capture-ecran.ps1" -Ouvrir
```
Le délai de 3 s laisse le temps d'afficher la fenêtre voulue (`-Delai 5` pour plus). Autre dossier : `-Dossier "C:\…"`.

## Étape 2 — Répondre
- `FAIT : capture enregistrée et vérifiée : <chemin> (1920 x 1080, 245 Ko)` : recopie le chemin et la taille.
- `ÉCHEC` : recopie la raison.
- « où sont mes captures ? » : le dossier est `Images\Captures oOTA` ; ce n'est pas une nouvelle capture.
- Pas : « c'est fait » sans chemin. Mais : « c'est fait : Images\Captures oOTA\capture 2026-11-21 10h05m12s.png (1920 x 1080) ».
