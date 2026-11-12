---
name: chercher-documents
description: Retrouver une information ou un document de l'utilisateur par le sens OU par un mot exact (numéro de facture, code, nom) dans les txt, md, csv, docx, pdf du Bureau, de Documents et de Téléchargements, sans connaître le nom du fichier. À utiliser pour « retrouve le document qui parle de… », « où j'ai noté… », « la facture n° … ».
---

# Chercher dans les documents de l'utilisateur

## Étape 1 — Chercher
Appelle l'outil `chercher_documents` avec quelques mots-clés, par exemple : requete = "contrat assurance voiture".
Garde tels quels les numéros, codes et noms (ex. requete = "facture FA010238") : la recherche les trouve mot pour mot.
Si l'outil n'existe pas, lance cette commande avec l'outil shell :
```powershell
python -I "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\amelioration\connaissances.py" chercher "contrat assurance voiture"
```
Résultat (environ 10 s) : jusqu'à 5 lignes `[n] chemin du fichier (pertinence 0.xx)` + un extrait. Le n°1 est le meilleur : les résultats sont déjà triés par une IA.

## Étape 2 — Vérifier
- `[mots exacts trouvés]` au début de l'extrait = le passage contient les mots de la question : très bon signe.
- Le chiffre « pertinence » ne suffit PAS (un hors-sujet peut avoir 0.65). Lis l'extrait : parle-t-il vraiment du sujet ?
- Si aucun extrait ne parle du sujet : reformule une fois avec d'autres mots (synonymes), sinon dis que tu n'as rien trouvé.
- Pour lire le fichier trouvé : `Get-Content -Raw "<chemin>"` (txt, md, csv). Pour un .pdf ou un .docx, l'extrait suffit souvent.

## Étape 3 — Répondre
Donne le chemin complet du fichier et résume ce qu'il contient sur le sujet demandé.

## Pièges
- Un fichier ajouté aujourd'hui n'est trouvé qu'après la mise à jour de l'index (chaque soir, ou maintenant) :
```powershell
python -I "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\amelioration\connaissances.py" index
```
- « Erreur … Ollama est-il lancé ? » : lance Ollama puis réessaie.
- Les fichiers de notes avec des identifiants (login, mot de passe) ne sont PAS dans l'index, exprès. Ne les cherche pas autrement.
- Pour chercher un fichier par son NOM, n'utilise pas cet outil : utilise Get-ChildItem -Filter "*mot*".
