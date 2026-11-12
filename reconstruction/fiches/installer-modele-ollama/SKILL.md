---
name: installer-modele-ollama
description: Télécharger un ou plusieurs modèles d'IA dans Ollama, un par un, en vérifiant d'abord que le nom existe et qu'il reste assez de place sur le disque, puis tester le modèle (vitesse, carte graphique). À utiliser quand l'utilisateur demande d'installer, d'ajouter ou de télécharger un modèle (ex. « installe qwen3:14b »).
---

# Installer un modèle Ollama

Script : `C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\equipe\installer_modeles.ps1`
Un modèle de 8 Go prend environ 1 heure (≈ 2,6 Mo/s). Une commande Goose est coupée après 120 s : le téléchargement doit tourner dans SA PROPRE FENÊTRE.

## Étape 1 — Lancer le téléchargement (une seule commande)
Remplace NOM par le modèle exact, par exemple qwen3:14b :
```powershell
Start-Process powershell -ArgumentList '-NoExit','-NoProfile','-ExecutionPolicy','Bypass','-File','"C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\equipe\installer_modeles.ps1"','-Modeles','NOM'
```
Le script vérifie lui-même : le nom sur la bibliothèque Ollama, l'espace disque (taille + 10 Go de marge), et garde le PC éveillé.

## Étape 2 — Répondre à l'utilisateur
« Le téléchargement est lancé dans une nouvelle fenêtre (environ 1 h pour 8 Go). Ne lance pas d'autre IA pendant ce temps. »

## Étape 3 — Vérifier (plus tard, quand l'utilisateur le demande)
```powershell
Get-Content "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\equipe\journaux\installation_modeles.log" -Tail 5
```
« OK installé » = réussi. « INTROUVABLE » = mauvais nom. « ESPACE INSUFFISANT » = pas assez de place.

## Étape 4 — Tester le modèle (environ 1 min)
```powershell
python -I "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\equipe\oota_equipe.py" --tester-modele NOM
```
La ligne affichée donne la vitesse (tokens/s) et le placement (% GPU / % CPU).

## Pièges
- Ne supprime JAMAIS un modèle sans demande claire de l'utilisateur.
- Un modèle installé peut quand même refuser de se charger (« llama-server process has terminated: exit status 0xc0000409 »). Vérifie d'abord que la variable LLAMA_ATTN_ROT_DISABLE vaut 1 (c'est elle qui a réparé phi4:14b) :
  `[Environment]::GetEnvironmentVariable('LLAMA_ATTN_ROT_DISABLE','User')`
  Si elle est vide, dis à l'utilisateur de demander à Claude Code de la remettre. Sinon, dis-le à l'utilisateur, n'invente pas de solution.
- Un seul téléchargement à la fois.
