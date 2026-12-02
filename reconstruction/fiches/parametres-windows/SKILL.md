---
name: parametres-windows
description: "Changer un réglage Windows : luminosité, volume, Bluetooth, Wi-Fi, point d'accès mobile (partage de connexion pour un téléphone), thème, mode nuit (éclairage nocturne), souris, notifications, appli au démarrage… (« active / désactive / règle … »)."
---

# Paramètres Windows : utilise la boîte à outils

Script : `C:\Users\<utilisateur>\.agents\skills\parametres-windows\parametres.ps1`
Il fait le réglage, le VÉRIFIE et affiche « Avant -> Après ». N'écris pas tes propres commandes.

## Étape 1 — Lancer l'action
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\.agents\skills\parametres-windows\parametres.ps1" <action> <valeur>
```

## Actions (exemples)
| Demande | action valeur |
|---|---|
| luminosité à 40 | `luminosite 40` |
| monte / baisse le son | `volume +10` / `volume -10` / `volume 50` / `muet on` |
| mode sombre / clair | `theme sombre` / `theme clair` |
| Bluetooth on/off | `bluetooth on` / `bluetooth off` |
| couper / rétablir la connexion (« désactive la connexion », « réactive le Wi-Fi ») | `wifi-deconnecter` / `wifi-connecter` (sans nom : le dernier réseau coupé) |
| se connecter à un Wi-Fi précis | `wifi-connecter "D8C6"` (un bout du nom suffit ; `wifi-reseaux` liste les réseaux enregistrés) |
| éteindre la carte Wi-Fi, mode avion | `wifi off` / `mode-avion on` |
| point d'accès mobile / partage de connexion (un téléphone se connecte au PC) | `point-acces on` / `point-acces off` / `point-acces etat` : donne le nom du réseau et le mot de passe à dire à l'utilisateur |
| écran éteint après 5 min | `ecran-extinction 5` (ajoute `batterie` pour sur batterie) |
| plus de veille | `veille 0` |
| mode performances | `mode-alimentation liste` puis `mode-alimentation performances` |
| fond d'écran | `fond-ecran "C:\Users\<utilisateur>\Pictures\image.jpg"` |
| barre des tâches à gauche | `barre-alignement gauche` |
| cacher la recherche / widgets | `barre-recherche masquer` / `widgets off` |
| vitesse de la souris | `souris-vitesse 15` (1 à 20) |
| notifications off | `notifications off` |
| afficher extensions / fichiers cachés | `extensions on` / `fichiers-caches on` |
| appli au démarrage | `demarrage liste` puis `demarrage "desactiver Steam"` (le nom vu dans la liste ; pour un ordre, la liste seule ne change rien) |
| mode nuit, éclairage nocturne, lumière bleue | `eclairage-nocturne on` / `eclairage-nocturne off` (pas `theme`, qui est le mode sombre) |
| fuseau horaire | `fuseau liste Paris` puis `fuseau "Romance Standard Time"` |
| localisation / webcam / micro | `localisation off` / `webcam off` / `micro on` |
| mode jeu | `mode-jeu on` |
| tout le reste (résolution, son par défaut, Windows Update…) | `ouvrir "windows update"` |
| voir tous les réglages | `etat` |
| liste complète des actions | `liste` |

## Étape 2 — Répondre
Recopie la ligne « Avant -> Après » à l'utilisateur.
- `OK : réglage modifié et vérifié.` = réussi.
- `ÉCHEC : ...` = explique la raison. Si c'est « nécessite admin » ou si l'action n'existe pas : lance `ouvrir "<nom du réglage>"` et dis à l'utilisateur où cliquer.
- `À FAIRE PAR L'UTILISATEUR` (après `ouvrir`) = ce réglage se clique dans la page ouverte : dis-le franchement. Pas : écrire une clé de registre devinée puis « c'est activé ». Mais : « la page est ouverte, clique sur Activer ».

## Pièges
- N'invente pas d'action : lance `liste` si tu as un doute.
- « Carte Wi-Fi allumée » n'est pas « connecté » : `wifi etat` dit les deux. Pour rétablir Internet, c'est `wifi-connecter`, qui marche sans droits administrateur (`Set-NetAdapter` / `Enable-NetAdapter`, eux, sont refusés). Pas : « le Wi-Fi est actif, il attend un mot de passe ». Mais : `wifi-connecter`, puis recopier sa ligne « OK » ou « ÉCHEC ».
- `point-acces on` coupe le Wi-Fi du PC quelques secondes pendant que la carte bascule : lance-le seulement si l'utilisateur l'a demandé, et préviens-le.
- Mets les noms et chemins avec espaces entre guillemets.
- Après `icones-bureau`, lance `redemarrer-explorateur` pour voir le changement.
