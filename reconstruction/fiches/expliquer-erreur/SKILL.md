---
name: expliquer-erreur
description: Expliquer un message d'erreur (texte collé, capture, ou écran) : texte lu, codes décodés par Windows, même erreur dans le journal, puis la réparation qu'oOTA peut faire. « Que veut dire l'erreur 0x80070005 ? »
---

# Expliquer un message d'erreur : utilise la boîte à outils

Script : `C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\expliquer-erreur.ps1` (lecture seule, ~2 s).
Un code d'erreur se lit, il ne se devine pas : Windows connaît le sens de ses propres codes (certutil), et la capture est lue par la reconnaissance de texte de Windows.

## Une commande, selon d'où vient le message
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\expliquer-erreur.ps1" -Texte "Erreur 0x80070005 : Accès refusé"
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\expliquer-erreur.ps1" -DerniereCapture
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\expliquer-erreur.ps1" -Ecran
```
`-Image <chemin>` pour une image précise.

## Expliquer à partir du résultat seulement
1. Ce que le message veut dire (ligne CODES : le nom Windows et sa phrase).
2. La cause la plus probable (ligne PISTES, et JOURNAL s'il a vu la même erreur).
3. Quoi faire. Une piste « je peux le faire, dis-moi « répare le réseau » » est une réparation qu'oOTA sait faire : propose-la avec ces mots.
- `Windows n'a pas de description pour ce code` : cherche le code exact sur Internet avant d'expliquer.
- Pas : « l'erreur 0x80070005 vient de ton antivirus » (inventé). Mais : « 0x80070005 = ERROR_ACCESS_DENIED, accès refusé : le programme n'a pas les droits ; relance-le en administrateur ».

Une erreur dans un script ou du code : c'est l'expert code.
