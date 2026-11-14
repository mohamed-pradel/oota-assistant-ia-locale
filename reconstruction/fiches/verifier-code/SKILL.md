---
name: verifier-code
description: Vérifier qu'un script ou un fichier de code (.ps1, .py, .js, .json, .html) n'a pas d'erreur de syntaxe, sans l'exécuter. À utiliser pour « vérifie mon script », « mon code a une erreur ? », « ce fichier json est valide ? », et après avoir écrit ou modifié un script, avant de dire qu'il est prêt.
---

# Vérifier un fichier de code (sans l'exécuter)

L'outil lit le fichier et cherche les erreurs de syntaxe. Il ne lance jamais le programme : c'est sans risque.

## Étapes

1. Trouver le chemin complet du fichier. Si tu ne l'as pas, utilise la fiche `localiser`.

2. Vérifier (remplace le chemin) :
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\verifier-code.ps1" -Fichier "C:\chemin\complet\script.ps1"
   ```

3. Lire le résultat :
   - « VALIDE » : pas d'erreur de syntaxe. Dis-le, et précise que le programme n'a pas été lancé.
   - « SYNTAXE INCORRECTE » : recopie les lignes indiquées (numéro + message). Si on t'a demandé de corriger : relis ces lignes avec `Get-Content`, corrige-les, puis relance l'étape 2.
   - « ÉCHEC » : la vérification n'a pas pu se faire (fichier introuvable, type non pris en charge). Dis pourquoi.

## Pièges
- « VALIDE » ne prouve pas que le programme fait ce qu'il faut : seulement qu'il n'a pas de faute d'écriture.
- Types pris en charge : .ps1, .psm1, .py, .js, .mjs, .cjs, .json, .html, .htm. Pour un autre type, dis-le.
- Beaucoup d'erreurs avec `\"` dans un .ps1 : barres obliques laissées par PowerShell ; réécris le fichier avec l'outil write ou un here-string @' … '@.
