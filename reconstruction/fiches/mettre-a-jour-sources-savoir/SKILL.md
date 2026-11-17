---
name: mettre-a-jour-sources-savoir
description: « mets à jour le carnet », « Wikipédia hors ligne ne marche pas », « reprends le téléchargement de Wikipédia » : vérifier ou reconstruire le carnet de commandes, le catalogue winget et Wikipédia hors ligne.
---

# Sources de savoir d'oOTA : vérifier, reconstruire

Dossier du projet : `$p = "$env:USERPROFILE\Desktop\All projects\Assistant oOTA"` (à remettre dans chaque commande).

## Vérifier (à faire d'abord)
1. Sources du carnet présentes (4 fichiers attendus : adb, aide-powershell, depannage, parametres) :
   `Get-ChildItem "$env:USERPROFILE\Desktop\All projects\Assistant oOTA\connaissances\carnet-sources" -Filter *.json | Where-Object Name -notmatch '-sens' | Select-Object Name`
2. Le carnet répond :
   `& "$env:USERPROFILE\Desktop\All projects\Assistant oOTA\outils\carnet-commandes.ps1" -Quoi "ouvrir les réglages bluetooth"` -> doit citer `ms-settings:bluetooth`.
3. Wikipédia hors ligne répond :
   `& "$env:USERPROFILE\Desktop\All projects\Assistant oOTA\outils\wikipedia.ps1" -Quoi "Marie Curie"` -> doit commencer par `## Marie Curie`.

## Reconstruire
4. Sources du carnet (Internet + Ollama allumé, ~5 min) :
   `python -I "$env:USERPROFILE\Desktop\All projects\Assistant oOTA\outils\sources-carnet.py" --tout`
5. Catalogue winget (~4 min) :
   `python -I "$env:USERPROFILE\Desktop\All projects\Assistant oOTA\outils\catalogue-winget.py" --construire`
6. Mesurer le carnet après : `python -I "$env:USERPROFILE\Desktop\All projects\Assistant oOTA\outils\carnet-commandes.py" --banc --tout` (dernière ligne « mixte », comparer avec le journal du projet).

7b. Liste des villes pour le tri des photos (lieu d'après le GPS), si `connaissances\villes.json` manque :
   `curl.exe -L -o "$env:TEMP\geo\cities15000.zip" --create-dirs https://download.geonames.org/export/dump/cities15000.zip`
   `curl.exe -L -o "$env:TEMP\geo\countryInfo.txt" https://download.geonames.org/export/dump/countryInfo.txt`
   `Expand-Archive "$env:TEMP\geo\cities15000.zip" "$env:TEMP\geo" -Force`
   `python -E -P "$env:USERPROFILE\Desktop\All projects\Assistant oOTA\outils\ranger-photos.py" --construire-villes "$env:TEMP\geo"`

## Wikipédia hors ligne
7. Reprendre ou lancer le téléchargement (5,3 Go, reprend là où il s'est arrêté) :
   `curl.exe -L -C - --retry 20 -o "$env:LOCALAPPDATA\oOTA\wikipedia\wikipedia_fr_all_mini_2026-11.zim" "https://download.kiwix.org/zim/wikipedia/wikipedia_fr_all_mini_2026-11.zim"`
8. « libzim manque » : `python -m pip install libzim`.

## Pièges
- `wikipedia.py` se lance avec `python -E -P`, pas `-I` : libzim est dans le dossier Python de l'utilisateur.
- Pendant le téléchargement, le fichier .zim est incomplet : l'outil répond « pas installé ». C'est normal.
- Ollama éteint : le carnet marche quand même (mots-clés seuls), en moins bien.
