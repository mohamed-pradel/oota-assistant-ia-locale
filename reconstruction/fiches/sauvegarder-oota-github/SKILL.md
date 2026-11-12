---
name: sauvegarder-oota-github
description: Envoyer les dernières modifications du projet oOTA sur GitHub (dépôt privé oota-assistant-ia-locale). À utiliser quand on demande de sauvegarder, publier, pousser ou mettre oOTA sur GitHub.
---

# Sauvegarder oOTA sur GitHub

Dépôt PRIVÉ : https://github.com/<compte-github>/oota-assistant-ia-locale
Dossier local : `C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA`
ATTENTION : les dépôts `oOTA` et `oOTA-v2` sont des sites web, PAS l'assistant. Ne jamais y pousser.

## Étapes (une commande à la fois)

1. Rendre git utilisable dans cette fenêtre :
   `$env:Path += ";$env:LOCALAPPDATA\Programs\MinGit\cmd;$env:LOCALAPPDATA\Programs\GitHubCLI\bin"`
2. Aller dans le dossier :
   `Set-Location "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA"`
3. Voir ce qui a changé :
   `git status --short`
   Si rien ne s'affiche : rien à envoyer, dis-le et arrête.
4. Ajouter les changements :
   `git add -A`
5. Enregistrer avec un message court en français (sans \") :
   `git commit -m 'Mise à jour : <ce qui a changé>'`
6. Envoyer sur GitHub :
   `git push`

## Vérifier
`git status -sb` doit afficher `## main...origin/main` sans `[ahead`.

## Pièges
- `git push` affiche son texte en rouge (sortie d'erreur) même quand tout va bien : lis le texte, `main -> main` = réussi.
- Erreur « trust anchors » / certificat : `git config http.sslBackend schannel` puis refaire `git push`.
- Les données personnelles (mémoire, conversations, rapports, carte du PC, fichiers .bak) sont exclues par `.gitignore`. Ne modifie jamais `.gitignore` pour les ajouter.
- N'ajoute jamais de mot de passe ou de clé dans un fichier du dépôt.
