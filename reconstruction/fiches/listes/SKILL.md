---
name: listes
description: Tenir les listes de l'utilisateur (liste de courses, choses à faire, idées…) dans un vrai fichier : ajouter, retirer, voir, vider (« ajoute du pain à ma liste de courses », « qu'est-ce qu'il y a sur ma liste ? »).
---

# Listes (courses, choses à faire…)

La liste est un fichier tenu par oOTA : on ne la récite jamais de mémoire, parce qu'une liste inventée fait acheter ou oublier des choses. Pas : « j'ai ajouté le pain, tu as maintenant : poulet, riz… » sans avoir lancé l'outil. Mais : lancer l'outil, puis recopier sa ligne (« Ajouté à ta liste… »).

## Commandes
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\listes.ps1" ajouter "pain, lait" courses
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\listes.ps1" retirer "lait" courses
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\listes.ps1" voir courses
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\listes.ps1" noms
```
Une autre liste : son nom à la place de `courses` (ex. `"choses à faire"`). Vider une liste efface tout : demande l'accord avant.

## Lire le résultat
- `Ajouté … (vérifié) ; elle contient maintenant …`, `Retiré …`, `Ta liste … contient …` : c'est fait, recopie cette ligne.
- `ÉCHEC : …` : dis-le tel quel.

## Vérifier
`voir` affiche le contenu réel du fichier `%LOCALAPPDATA%\oOTA\listes.json`.
