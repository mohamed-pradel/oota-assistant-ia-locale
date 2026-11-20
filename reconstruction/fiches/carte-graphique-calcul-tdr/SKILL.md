---
name: carte-graphique-calcul-tdr
description: Réparer un calcul sur la carte graphique NVIDIA (entraînement d'IA, CUDA, rendu) qui meurt sans message ou fait clignoter l'écran, à cause du délai TDR de Windows (journal Windows nvlddmkm 153).
---

# Calcul sur la carte graphique coupé par Windows (TDR)

Windows réinitialise le pilote si une opération de la carte dure plus de 2 s (réglage TDR par défaut).
Le programme qui calculait meurt alors sans écrire d'erreur.

## 1. Vérifier que c'est bien le TDR
```powershell
Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='nvlddmkm'} -MaxEvents 5 | Select-Object TimeCreated,Id
```
Une ligne avec Id 153 à l'heure où le programme s'est arrêté = c'est le TDR.

## 2. Voir le réglage actuel
```powershell
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' | Select-Object TdrDelay,TdrDdiDelay
```
Vide = 2 s (défaut).

## 3. Passer le délai à 60 s (fenêtre administrateur : l'utilisateur clique « Oui »)
```powershell
Start-Process powershell.exe -Verb RunAs -Wait -ArgumentList '-NoProfile -Command Set-ItemProperty -Path HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers -Name TdrDelay -Value 60 -Type DWord; Set-ItemProperty -Path HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers -Name TdrDdiDelay -Value 60 -Type DWord'
```

## 4. Redémarrer le PC
Le réglage ne compte qu'après un redémarrage. Demander à l'utilisateur quand redémarrer : ne jamais redémarrer sans son accord.

## Vérifier
Après le redémarrage, relancer le calcul. Refaire l'étape 1 : aucune nouvelle ligne 153 pendant le calcul.

## Pièges
- Le réglage se lit tout de suite dans le registre, mais il n'est appliqué qu'après le redémarrage.
- Un long calcul doit sauvegarder souvent et savoir reprendre : un plantage ne doit pas tout faire perdre (exemple : `amelioration\seance-surveillee.ps1` relance l'entraînement d'oOTA après un plantage).
