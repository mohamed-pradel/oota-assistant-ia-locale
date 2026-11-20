---
name: evolutions-d-oota
description: "Voir ou annuler ce qu'oOTA a changé en elle-même (fiches corrigées seule) : « qu'as-tu appris », « annule ta dernière évolution »."
---

# Ce qu'oOTA a changé en elle-même

oOTA corrige seule ses fiches après une tâche réussie. Chaque changement est sauvegardé, contrôlé, testé et noté.

## Étapes
1. Montrer les changements (les 10 derniers) :
   `powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\auto-evolution.ps1" -Action Lister`
2. Remettre la dernière évolution comme avant, si l'utilisateur le demande :
   `powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\auto-evolution.ps1" -Action Annuler`
3. Recopie le résultat à l'utilisateur, en français.

## Pièges
- Ne modifie pas une fiche à la main pour « évoluer » : passe par oOTA, parce qu'elle sauvegarde, teste et peut annuler.
- Si l'annulation répond « a changé depuis », ajoute `-Forcer` seulement si l'utilisateur le confirme : la version actuelle est gardée de côté.

## Vérification
La commande 1 affiche « Voici ce que j'ai changé en moi » ; la commande 2 affiche « Annulé : ».
