---
name: equipe-ia
description: Lancer une mission de l'équipe d'IA d'oOTA (plusieurs gros modèles qui travaillent l'un après l'autre, se critiquent, puis une synthèse), ou consulter la mémoire commune de l'équipe. À utiliser quand l'utilisateur dit « l'équipe », « mission d'équipe », « !equipe », ou demande ce que l'équipe a retenu.
---

# Équipe d'IA d'oOTA

Dossier : `C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\equipe`
Une mission dure 10 à 40 minutes. Une commande Goose est coupée après 120 s : la mission doit donc tourner dans SA PROPRE FENÊTRE.
Depuis le 11/11/2026 : seuls les agents utiles travaillent (1 à 3), il n'y a plus d'agent Documents (le cerveau lit les documents), et le code Python est exécuté dans `equipe\bac_a_sable\` (30 s max) puis corrigé s'il échoue. Pour une simple question de code, l'utilisateur peut préférer un seul expert (`!expert` dans oOTA, 2 à 3 min).

## Lancer une mission
1. Lance-la dans une nouvelle fenêtre (une seule commande) :
```powershell
Start-Process powershell -ArgumentList '-NoExit','-NoProfile','-Command','python -I "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\equipe\oota_equipe.py" --mission "LA DEMANDE ICI" --depuis-goose'
```
2. Ne relance pas la commande et ne vérifie pas toutes les 30 s : pendant la mission, Ollama est occupé.
3. Réponds à l'utilisateur : « La mission est lancée dans une nouvelle fenêtre (5 à 20 min). Tu peux suivre l'avancement sur http://127.0.0.1:8765 (raccourci « Équipe IA »). »

## Consulter la mémoire (rapide)
```powershell
python -I "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\equipe\oota_equipe.py" --memoire chercher "le sujet"
```
Autres : `--memoire lister souvenirs` (ou `missions`, `decisions`, `projets`).
Retenir une information : `--souvenir "le texte"`.

## Pièges
- Remplace les guillemets internes de la demande par des apostrophes.
- Ne supprime jamais rien de la mémoire sans que l'utilisateur l'ait demandé clairement : `--memoire supprimer <table> <n°>`.
- N'enregistre jamais de mot de passe ou de clé (la mémoire les refuse).

## Vérifier
- Résultat de la dernière mission : dernier fichier de `equipe\missions_logs\`, section « Réponse finale ».
