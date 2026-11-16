---
name: sante-disque
description: "Santé du disque ou du SSD : risque de panne, erreurs, température, usure, avec verdict (« mon SSD est en bonne santé ? »)."
---

# Santé du disque

Le script mesure et calcule le VERDICT lui-même. Recopie ses lignes, n'invente aucun chiffre.

## Étapes

1. Mesure simple (sans droits administrateur, 2 s) :
   powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\sante-disque.ps1"

2. Si la demande parle de température, d'usure ou de durée de vie : mesure complète. Windows ouvre une fenêtre de permission, l'utilisateur clique sur « Oui » (90 s au plus) :
   powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\sante-disque.ps1" -Complet

3. Réponds avec la ligne « VERDICT : … », puis les chiffres lus (état Windows, place libre, erreurs, température, usure).

## Pièges
- Sans -Complet, la température et l'usure ne sont pas mesurées : dis « pas mesuré », jamais « normale » ou « probablement bonne ».
- « PAS MESURÉ : pas de réponse à la fenêtre de permission » = l'utilisateur n'a pas cliqué sur Oui : dis-le, ne devine pas.
- Les messages « cache d'écriture activé / désactivé » du journal Windows sont normaux : le script les ignore déjà.
- Moins de 10 % de place libre ralentit un SSD : le script le signale en « À SURVEILLER ».

## Vérification
La réponse contient la ligne VERDICT recopiée de la sortie du script.
