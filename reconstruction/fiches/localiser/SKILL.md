---
name: localiser
description: Trouver OÙ est quelque chose (dossier, fichier, projet, programme, site web, lien) et y aller. Cherche partout, tolère les fautes, et retient le résultat. À utiliser pour « où est… », « va dans… », « trouve mon dossier… », « le lien de… », et AVANT de dire « je ne trouve pas » ou de demander un chemin.
---

# Localiser quelque chose (et ne plus jamais demander le chemin)

RÈGLE : ne demande JAMAIS à l'utilisateur où se trouve une chose, ni son lien. Tu la cherches toi-même avec ce script.
Le script cherche dans : le carnet des lieux (ce que tu as déjà trouvé), l'index Windows, tout le disque (même C:\<ancien-PC>), la carte du PC, et Internet.

## Étapes

1. Cherche (mets 1 à 5 mots, même avec des fautes) :
   powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\localiser.ps1" -Quoi "jeux serpent programmation"

2. Lis la ligne « MEILLEUR RÉSULTAT : ». C'est le chemin (ou le lien) à utiliser. Regarde aussi « Autres possibilités ».

3. Pour l'OUVRIR (dossier, document ou site), ajoute -Action ouvrir :
   powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\localiser.ps1" -Quoi "site caf" -Action ouvrir

4. « RIEN TROUVÉ » : relance avec un AUTRE mot (synonyme, mot anglais, nom plus court, une partie du nom). Pour un site : ajoute le mot « site ».

5. L'utilisateur te donne lui-même un chemin ou un lien : retiens-le pour toujours :
   powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\localiser.ps1" -Retenir -Chemin "C:\<ancien-PC>" -Nom "ancien PC de <utilisateur>"

6. Voir tous les lieux connus :
   powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\localiser.ps1" -Liste

## Pièges
- La 1re recherche de la journée peut prendre ~1 min (index du disque refait). Ensuite : 5 à 30 s.
- Plusieurs résultats proches : prends celui dont le NOM ressemble le plus à la demande ; s'il y a un vrai doute, montre les 2 ou 3 chemins.
- Un résultat Internet n'est pas sur le PC : dis-le.
- À qui est la chose : chaque résultat dit « à l'utilisateur » ou « fait par oOTA ». L'utilisateur a ses propres versions (ancien PC) et oOTA les siennes (Bureau) : prends celle que la demande désigne, sinon tu ouvres le mauvais fichier. « Ton jeu », « le jeu que tu as fait » = fait par oOTA ; « mon jeu », « que j'ai fait moi-même » = à l'utilisateur. Garde ce mot dans -Quoi.
  Pas : « relance ton jeu du serpent » → ouvrir « jeux du serpent.html (à l'utilisateur) ».
  Mais : « relance ton jeu du serpent » → ouvrir la page « fait par oOTA ».

## Vérifier
Test-Path -LiteralPath "<chemin trouvé>" doit répondre True (pour un lien : il commence par https://).
