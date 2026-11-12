---
name: chercher-documents
description: Retrouver une information ou un document de l'utilisateur par le sens (txt, md, csv, docx, pdf du Bureau, de Documents et de Téléchargements), sans connaître le nom du fichier. À utiliser pour « retrouve le document qui parle de… », « où j'ai noté… ».
---

# Chercher dans les documents de l'utilisateur

## Étape 1 — Chercher
Appelle l'outil `chercher_documents` avec quelques mots-clés, par exemple : requete = "contrat assurance voiture".
Si l'outil n'existe pas, lance cette commande avec l'outil shell :
```powershell
python -I "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\amelioration\connaissances.py" chercher "contrat assurance voiture"
```
Résultat : jusqu'à 5 lignes `[n] chemin du fichier (pertinence 0.xx)` + un extrait.

## Étape 2 — Vérifier
- Pertinence au-dessus de 0.60 : bon résultat. En dessous de 0.50 : probablement hors sujet, reformule avec d'autres mots (synonymes).
- Pour lire le fichier trouvé : `Get-Content -Raw "<chemin>"` (txt, md, csv). Pour un .pdf ou un .docx, l'extrait suffit souvent.

## Étape 3 — Répondre
Donne le chemin complet du fichier et résume ce qu'il contient sur le sujet demandé.

## Pièges
- Un fichier ajouté aujourd'hui n'est trouvé qu'après la mise à jour de l'index (chaque soir, ou maintenant) :
```powershell
python -I "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\amelioration\connaissances.py" index
```
- « Erreur … Ollama est-il lancé ? » : lance Ollama puis réessaie.
- Pour chercher un fichier par son NOM, n'utilise pas cet outil : utilise Get-ChildItem -Filter "*mot*".
