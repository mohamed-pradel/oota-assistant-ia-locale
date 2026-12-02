---
name: fermer-programme
description: Fermer un programme ouvert (Firefox, Chrome, Word, Steam, VLC…) par son nom, même mal écrit, puis vérifier qu'il est fermé ; ou voir les programmes ouverts (« ferme X », « quitte X », « quels programmes sont ouverts »).
---

# Fermer un programme : utilise la boîte à outils

Script : `C:\Users\<utilisateur>\.agents\skills\fermer-programme\fermer.ps1`
Il retrouve le programme par son NOM, refuse les programmes vitaux, ferme comme la croix, puis vérifie. N'écris pas `Stop-Process -Id <numéro>` toi-même : un numéro peut être celui d'un autre programme.

## Étape 1 — Voir ce qui est ouvert (si le nom n'est pas clair)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\.agents\skills\fermer-programme\fermer.ps1" liste
```

## Étape 2 — Fermer
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\.agents\skills\fermer-programme\fermer.ps1" fermer firefox
```
Le nom peut être mal écrit (« ferfox ») ou général (« navigateur », « word », « bloc-notes »).
Pour une page ouverte dans le navigateur (« ferme le tableau de bord »), donne le nom de la PAGE, pas celui du navigateur : l'outil ferme alors seulement cet onglet, et les autres onglets de l'utilisateur restent ouverts. Pas : `fermer firefox` pour fermer une page. Mais : `fermer "tableau de bord"`.

## Lire le résultat
- `FERMÉ : …, vérifié` (ou `FERMÉ : l'onglet … seulement`, ou `FERMÉ : la fenêtre …`) : dis-le à l'utilisateur.
  Les applis du Microsoft Store (Calculatrice, Paramètres, Photos…) partagent un même processus hôte : l'outil ferme seulement leur fenêtre, pour ne pas fermer les autres. Pas : `Stop-Process -Name ApplicationFrameHost`. Mais : `fermer calculatrice`.
- `À PRÉCISER : … correspond à N programmes` : rien n'est fermé ; demande lequel, puis relance avec son nom.
- `PAS FERMÉ : … attend peut-être une réponse` : le programme demande sans doute « Enregistrer ? ». Dis-le. Ferme de force seulement si l'utilisateur le demande, car le travail non enregistré sera perdu :
  `... fermer.ps1 fermer firefox -Forcer`
- `REFUS` : programme vital de Windows ou d'oOTA, on ne le ferme pas.
- `RIEN À FERMER` : ce programme n'est pas ouvert ; propose `liste`.

## Pièges
- Pour essayer sans rien fermer : ajoute `-Simuler`.
- Éteindre le PC, couper le son, arrêter un service Windows : ce n'est pas cet outil.
