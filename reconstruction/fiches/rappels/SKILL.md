---
name: rappels
description: Rappel à une heure donnée (« rappelle-moi de… demain à 9h », « dans 20 minutes ») ou tâche régulière (« tous les matins à 8h, dis-moi la météo ») ; voir ou supprimer les rappels.
---

# Rappels et tâches régulières

Le script crée une tâche planifiée Windows : le rappel s'affiche même si oOTA est fermée, et sonne au rallumage si le PC était éteint. Il comprend lui-même l'expression de temps : recopie-la telle quelle, ne calcule pas la date.

## 1. Créer un rappel
```powershell
& "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\rappels.ps1" ajouter "appeler le garage" "demain à 9h"
```
- 1er texte : ce dont il faut se souvenir, sans l'heure.
- 2e texte : quand. Exemples compris : `dans 20 minutes`, `à 18h30`, `demain matin`, `lundi à 14h`, `le 25/11 à 10h`, `tous les jours à 8h`, `chaque lundi et jeudi à 9h`, `en semaine à 7h`, `toutes les 2 heures`.

## 2. Créer une tâche régulière (oOTA répond à une demande)
Ajoute `demande` à la fin ; le 1er texte est la question à poser à oOTA :
```powershell
& "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\rappels.ps1" ajouter "quel temps fait-il à Lyon aujourd'hui ?" "tous les jours à 8h" demande
```

## 3. Voir ou supprimer
```powershell
& "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\rappels.ps1" liste
& "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\rappels.ps1" supprimer 2
```
Sans numéro : `supprimer dernier` (« annule ce rappel » juste après l'avoir créé) ou `supprimer linge` (les mots du rappel). `À PRÉCISER` = plusieurs rappels correspondent : demande lequel.

## Vérifier
La réponse « C'est noté (vérifié dans le Planificateur de tâches) : [n] … — le JJ/MM/AAAA à HH h MM » est la preuve. Recopie la date qu'elle donne.

## Pièges
- « je ne comprends pas … » : redemande l'heure à l'utilisateur avec un des exemples ci-dessus ; n'invente pas d'heure.
- Pas plus souvent que toutes les 5 minutes.
- Pas besoin des droits administrateur.
