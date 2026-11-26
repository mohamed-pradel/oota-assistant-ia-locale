---
name: meteo
description: Donner la météo d'une ville (« quel temps demain à Lyon ? », « il va pleuvoir ce week-end ? », « je prends un parapluie ? ») : prévision lue à l'instant dans un service météo (Open-Meteo), jour par jour, jusqu'à 8 jours.
---

# Météo : lis la prévision, ne cherche pas sur des pages web

Une page web de météo cache souvent ses chiffres (le 23/11, 155 s de recherche pour rien, et la ville perdue à la question suivante). Le script lit un vrai service météo en 1 à 3 secondes.

## Étape 1 — Choisir la ville et le moment
- Ville : celle de la demande. Si la demande n'en a pas (« et ce week-end ? »), reprends la ville de la question météo d'avant.
- Moment (`-Quand`) : `aujourdhui`, `demain`, `apres-demain`, `weekend`, `semaine`, ou un jour (`samedi`).

## Étape 2 — Lancer
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\meteo.ps1" -Ville "Lyon" -Quand demain
```

## Étape 3 — Répondre
Recopie les lignes `JOUR : …` (ciel, températures, pluie et son risque, vent). Pour « il va pleuvoir ? », réponds d'abord oui ou non d'après la pluie et le risque.
- `ÉCHEC : je ne connais pas de ville…` : demande l'orthographe de la ville.
- `ÉCHEC : service météo injoignable` : pas d'Internet ; dis-le simplement.
- Pas : « Il fera beau » (de mémoire). Mais : « demain : pluie faible, 7 à 10 °C, risque 83 % ».