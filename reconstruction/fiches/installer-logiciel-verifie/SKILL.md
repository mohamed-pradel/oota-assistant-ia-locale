---
name: installer-logiciel-verifie
description: Installer, mettre à jour ou désinstaller un logiciel Windows depuis la source officielle (« installe … », « désinstalle … »).
---

# Installer un logiciel : utilise le script

Script : `C:\Users\<utilisateur>\.agents\skills\installer-logiciel-verifie\installer.ps1`
Lance TOUJOURS la commande complète en une seule fois (les variables ne sont pas gardées d'une commande à l'autre).

## Étape 1 — Trouver l'identifiant officiel
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\.agents\skills\installer-logiciel-verifie\installer.ps1" -Rechercher "nom du logiciel"
```
Choisis la ligne de l'éditeur officiel (ex. : PowerToys → `Microsoft.PowerToys`, VLC → `VideoLAN.VLC`, Discord → `Discord.Discord`).
Sans nom précis, décris l'usage en 2 à 4 mots (ex. `-Rechercher "lecteur vidéo"`, `"retoucher des photos"`) : le catalogue winget propose alors des logiciels qui conviennent, avec leur identifiant.

## Étape 2 — Vérifier s'il est déjà installé
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\.agents\skills\installer-logiciel-verifie\installer.ps1" -Verifier "Id"
```
S'il est installé, dis-le à l'utilisateur (et la version) au lieu de réinstaller.
`-Verifier` accepte aussi un nom (« VLC ») : il cherche alors par nom. Une question sans nom (« c'est installé ? », « les deux sont installés ? ») parle des logiciels de la demande d'avant ; les noms de cette fiche ne sont que des exemples. Pour « est-ce que X est installé ? », n'utilise JAMAIS `-Etat` (qui sert seulement à suivre une installation lancée).

## Étape 3 — Lancer l'installation (en arrière-plan, pas de délai dépassé)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\.agents\skills\installer-logiciel-verifie\installer.ps1" -Installer "Id" -NoProfile
```

## Étape 4 — Suivre jusqu'à la fin
```powershell
Start-Sleep 30; powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\.agents\skills\installer-logiciel-verifie\installer.ps1" -Etat
```
Répète cette commande tant que la réponse est « EN COURS ». Stop quand c'est « TERMINÉ ».

## Étape 5 — Compte rendu
Refais l'étape 2 pour confirmer, puis dis : nom, version installée, source (winget = officielle et vérifiée).

## Pièges
- Ne télécharge PAS le fichier toi-même avec curl ou Invoke-WebRequest : un gros fichier dépasse le délai de 120 s.
- « TERMINÉ AVEC ERREUR » : recopie l'erreur. Si elle parle d'administrateur, dis à l'utilisateur de relancer avec le raccourci « Lancer Goose (administrateur) ».
- Une fenêtre Windows peut demander « Autoriser cette application ? » : dis à l'utilisateur de cliquer Oui. `EN ATTENTE DE L'UTILISATEUR` = cette fenêtre a été refusée ou fermée : rien n'est fait, recopie le message à l'utilisateur et arrête-toi (aucune autre commande n'y peut rien).
- Désinstaller : d'abord `-Rechercher` pour l'identifiant exact, puis demande « je le désinstalle ? » et attends le oui (un logiciel enlevé ne revient pas avec ses réglages). Ensuite `installer.ps1 -Desinstaller "Id"` : `OK : … désinstallé, vérifié` est la preuve ; `ÉCHEC : … toujours installé` = ferme le programme ou il faut les droits administrateur ; `PAS INSTALLÉ` = rien à désinstaller (dis-le, ne cherche pas ailleurs). Le nom seul (« Joplin ») est accepté : l'outil retrouve l'identifiant. `DÉJÀ INSTALLÉ` après `-Installer` = rien à faire, c'est une réussite.
