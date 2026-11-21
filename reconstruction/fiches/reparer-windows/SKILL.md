---
name: reparer-windows
description: Réparer Windows : diagnostic d'abord (services arrêtés, réseau, erreurs graves), puis réparation après l'accord : réseau, relancer un service, fichiers système (sfc + DISM). « Répare Windows », « internet ne marche plus ».
---

# Réparer Windows : utilise la boîte à outils

Script : `C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\reparer-windows.ps1`
On répare ce qu'on a mesuré, pas ce qu'on devine : le diagnostic d'abord, puis la réparation qu'il propose. Les réparations demandent l'accord et la permission administrateur (une fenêtre s'ouvre, l'utilisateur clique sur « Oui »).

## Étape 1 — Diagnostic (rien ne change, ~10 s)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\reparer-windows.ps1" diagnostic
```
Recopie la partie « Ce que je propose » et demande laquelle faire.

## Étape 2 — La réparation choisie (après le oui)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\reparer-windows.ps1" reparer-reseau
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\reparer-windows.ps1" relancer-service Spooler
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\reparer-windows.ps1" reparer-systeme
```
`reparer-systeme` dure 10 à 40 minutes : préviens l'utilisateur, le PC reste utilisable.

## Lire le résultat
- `FAIT : …` vient après une nouvelle mesure (Internet répond, le service tourne, sfc ne voit plus rien) : recopie-le.
- `RIEN À RÉPARER` : dis-le simplement et demande ce qui ne marche pas précisément.
- Pas : « j'ai réparé ton PC ». Mais : « c'est fait : le service d'impression tourne de nouveau (vérifié) ».

Couper ou rallumer le Wi-Fi : fiche parametres-windows. Lenteur : mesure de lenteur. Santé du disque : fiche sante-disque.
