---
name: sauvegarder-oota-github
description: Envoyer le projet oOTA sur GitHub (dépôt privé oota-assistant-ia-locale) en copie ANONYMISÉE avec le script publier-github.ps1. À utiliser quand on demande de sauvegarder, publier, pousser ou mettre oOTA sur GitHub.
---

# Sauvegarder oOTA sur GitHub

Le dossier `Assistant oOTA` n'est PAS un dépôt git. Le script fabrique une copie anonymisée
(sans prénom, nom, chemins personnels, modèle du PC) dans `%LOCALAPPDATA%\oOTA\depot-github`, vérifie, puis l'envoie.
ATTENTION : les dépôts `oOTA` et `oOTA-v2` sont des sites web, PAS l'assistant. Ne jamais y pousser.

## Étapes

1. Lancer le script avec un message court (sans \") :
   `& "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\publier-github.ps1" -Message 'Mise à jour : <ce qui a changé>'`
2. Lire la fin du texte affiché :
   - « Envoyé sur GitHub. » → réussi.
   - « Rien de nouveau à envoyer. » → rien n'avait changé, c'est normal.
   - « ARRÊT : il reste des informations personnelles » → rien n'est envoyé. Recopie la liste à l'utilisateur et arrête-toi.

## Pour proposer les changements dans une PR (au lieu de les mettre directement sur main)
1. `& "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\publier-github.ps1" -Branche 'nom-court' -Message 'Ce qui change'`
2. Aller dans la copie : `Set-Location "$env:LOCALAPPDATA\oOTA\depot-github"`
3. Créer la PR : `gh pr create --base main --head nom-court --title 'Titre' --body 'Description'`
4. Donner le lien affiché à l'utilisateur. Ne fusionne JAMAIS la PR toi-même.

## Pour seulement préparer et vérifier la copie, sans l'envoyer
`& "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\publier-github.ps1" -SansEnvoi`

## Pièges
- Ne fais JAMAIS `git init` ni `git push` dans le dossier `Assistant oOTA` : seul le script envoie, sinon les infos personnelles partent sur GitHub.
- Ne modifie pas la liste de remplacements ni la vérification du script pour « faire passer » un envoi.
- `git push` écrit en rouge même quand tout va bien : fie-toi à « Envoyé sur GitHub. ».
- N'ajoute jamais de mot de passe ou de clé dans un fichier du projet.
- Si l'ARRÊT cite un fichier que TU as écrit : reformule ce fichier (ex. un nom de fichier qui contient le prénom). Ne touche au script qu'avec l'accord de l'utilisateur.
