---
name: taux-de-change
description: Convertir une somme ou donner un taux de change (« 100 dollars en euros », « le cours de l'euro », « ça fait combien en livres ») : cours officiel du jour de la Banque centrale européenne, avec sa date.
---

# Taux de change : le cours officiel, jamais de tête

Un taux appris par cœur est souvent vieux (le 21/11, « 1 € = 1,60 $ », le record de 2008, a été donné pour actuel). Le script lit le cours publié par la Banque centrale européenne, avec sa date.

## Étape 1 — Lire le cours
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\taux-de-change.ps1" -De EUR -Vers USD -Montant 441
```
Codes : EUR, USD, GBP, CHF, JPY, CAD, CNY… Sans somme, enlève `-Montant`. Un nombre à virgule s'écrit avec un point (`-Montant 12.5`).

## Étape 2 — Répondre
Recopie les deux lignes telles quelles : `TAUX : 1 EUR = 1,0990 USD (… cours du 20/11/2026)` et `CONVERSION : 441,00 EUR = 484,66 USD`.
- « ça fait combien en dollars ? » après un calcul : la somme est le résultat de ta réponse d'avant (le nombre après « = »), pas le nombre de départ.
- Si on doute du chiffre, relance le script et redonne la date du cours ; ne change pas le chiffre pour faire plaisir.
- `ÉCHEC` : dis-le (pas d'Internet, ou monnaie non publiée par la BCE).
