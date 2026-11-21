---
name: actualites
description: Donner les actualités du jour (« les infos du jour », « les nouvelles d'aujourd'hui », « l'actu sur le foot ») : titres lus à l'instant dans les flux de franceinfo, Le Monde et 20 Minutes, avec leur heure.
---

# Actualités du jour : lis les flux, ne cherche pas de tête

Une recherche Internet ou ta mémoire ne datent rien : le 21/11, une page Wikipédia de 1998 a été donnée pour une nouvelle du jour. Le script lit les titres publiés par les rédactions, avec leur heure.

## Étape 1 — Lire les titres
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\actualites.ps1"
```
Sur un sujet (« l'actu du foot ») : ajoute `-Sujet "foot"`. Moins de titres : `-Max 5`.

## Étape 2 — Répondre
Recopie les titres avec leur source et leur heure (`[franceinfo, 07:17] …`). N'ajoute aucun fait qui n'est pas dans la sortie.
- `RIEN SUR CE SUJET` : dis-le, puis donne les grands titres qui suivent.
- `ÉCHEC` : pas d'Internet ou flux injoignable ; dis-le simplement.
- Pas : « Aujourd'hui, le président a annoncé… » (de mémoire). Mais : « [Le Monde, 05:30] Sixième samedi de manifestations… ».
