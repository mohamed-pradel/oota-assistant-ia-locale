---
name: mise-en-veille
description: Désactiver ou réactiver la mise en veille du PC (pour qu'il travaille toute la nuit, ou pour revenir à la normale). À utiliser quand l'utilisateur dit « plus de veille », « ne se met plus en veille », « laisse le PC allumé », « remets la veille ».
---

# Mise en veille du PC

Ces commandes marchent SANS droits administrateur. N'invente aucune autre commande powercfg.

## Le plus simple : le script (fait le réglage ET le vérifie)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\.agents\skills\mise-en-veille\veille.ps1" desactiver
```
Autres actions : `reactiver`, `verifier`. Recopie la ligne « Avant -> Après » et « OK » ou « ÉCHEC ».
Les commandes ci-dessous font la même chose à la main.

## Désactiver la veille (sur secteur uniquement)
```powershell
powercfg /change standby-timeout-ac 0
powercfg /change hibernate-timeout-ac 0
```
`0` = jamais. Sur batterie, la veille reste active pour ne pas vider la batterie.
Si l'utilisateur veut aussi désactiver la veille sur batterie : `powercfg /change standby-timeout-dc 0`

## Réactiver la veille (valeurs d'origine de ce PC)
```powershell
powercfg /change standby-timeout-ac 15
powercfg /change hibernate-timeout-ac 180
```

## Vérifier
```powershell
powercfg /query SCHEME_CURRENT SUB_SLEEP STANDBYIDLE | Select-String 'Index actuel'
```
`courant alternatif : 0x00000000` = veille désactivée sur secteur.

## Montrer le résultat à l'utilisateur
Ouvre la page Paramètres > Alimentation pour qu'il voie « Jamais » :
```powershell
explorer.exe "ms-settings:powersleep"
```
Ne clique pas dans la fenêtre : la commande powercfg a déjà fait le réglage.

## Pièges
- `powercfg /hibernate off` demande les droits admin et SUPPRIME la veille prolongée : ne l'utilise pas.
- `powercfg -s`, `-w`, `-dutyloop` n'existent pas ou ne servent pas à ça.
- L'écran peut toujours s'éteindre : ça n'arrête pas le travail du PC.
