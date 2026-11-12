---
name: telephone-sans-bouton
description: Allumer ou redémarrer un téléphone Android (Xiaomi / Redmi) dont le bouton marche est cassé, le sortir du mode Fastboot (le lapin), et trouver pourquoi il redémarre en boucle. À utiliser pour « mon téléphone ne s'allume plus », « il est bloqué sur le lapin », « il redémarre tout seul ».
---

# Téléphone sans bouton marche / bloqué sur le lapin / boucles

## Allumer (téléphone éteint ou sur le lapin)
1. Lance le script (il attend le téléphone 5 min et le démarre) :
   `powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\allumer-telephone.ps1"`
2. Dis à l'utilisateur : téléphone éteint → garder VOLUME BAS enfoncé et brancher le câble USB au PC → lâcher quand le lapin apparaît.
3. Le script envoie `fastboot reboot` tout seul. Il ne efface rien.

## Si le lapin est vu mais « sans pilote » (Android avec triangle jaune, code 28)
Le pilote Google est déjà dans `C:\Users\<utilisateur>\AppData\Local\Android\usb_driver\`. L'utilisateur doit le choisir à la main :
Gestionnaire de périphériques → Android → Mettre à jour le pilote → Parcourir → Choisir dans une liste → Afficher tous → Google, Inc. → Android Bootloader Interface → Oui.

## Si Windows ne voit rien du tout
Câble « charge seulement » ou faux contact : autre câble, autre port USB directement sur le PC.

## Trouver la cause des boucles (téléphone allumé, débogage USB autorisé)
```powershell
$a="$env:LOCALAPPDATA\Android\platform-tools\adb.exe"
& $a shell getprop sys.boot.reason
& $a shell "dumpsys battery | grep -E 'level|temperature'"
& $a shell "timeout 6 getevent -l | grep KEY_"
```
- `shutdown,thermal,battery` = arrêt pour SURCHAUFFE de la batterie. temperature 480 = 48,0 °C (trop : max ~43 °C). Batterie usée → à changer chez un réparateur.
- `KEY_POWER` qui s'affiche sans qu'on touche = bouton marche coincé → réparation (nappe power).
- Rien ne s'affiche = bouton pas coincé.

## Sans bouton, au quotidien
- Allumage programmé MIUI (une seule heure par jour) : `& $a shell am start -n com.miui.securitycenter/com.miui.powercenter.bootshutdown.PowerShutdownOnTime` ouvre l'écran ; l'utilisateur règle l'heure (laisser l'extinction programmée désactivée).
- Capteur d'empreinte au dos = allume l'écran ; « toucher deux fois pour réveiller ».

## Pièges
- La température de la batterie varie : 47-48 °C en charge + Google Photos, 37 °C au repos.
- Ne JAMAIS choisir « Wipe Data » dans le mode récupération : efface tout.
- `adb ... unauthorized` : l'utilisateur doit accepter « Autoriser le débogage USB » sur le téléphone.
- Ne jamais flasher ni déverrouiller le bootloader : ce n'est pas nécessaire pour démarrer.
