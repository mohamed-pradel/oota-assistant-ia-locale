---
name: diagnostic-lenteur-pc
description: Trouver pourquoi le PC est lent, chauffe ou fait tourner fort son ventilateur, en MESURANT d'abord (processeur, programmes gourmands, RAM, disque, redémarrage), puis expliquer. À utiliser pour « mon PC rame », « mon ordi chauffe », « le ventilateur fait du bruit », « combien de place il me reste », « ma batterie ». Si l'utilisateur parle de virus, de piratage ou de programme suspect, prendre plutôt diagnostic-securite-windows.
---

# Diagnostic : PC lent, qui chauffe, ou bruyant

Règle d'or : on MESURE avant d'expliquer. Ne donne jamais de causes au hasard.

## Étapes

1. Programmes qui utilisent le plus le processeur (temps total) :
   Get-Process | Sort-Object CPU -Descending | Select-Object -First 8 ProcessName, CPU, @{n='RAM_Go';e={[math]::Round($_.WorkingSet64/1GB,1)}}

2. Charge du processeur en ce moment (en %) :
   (Get-CimInstance Win32_Processor | Measure-Object LoadPercentage -Average).Average

3. RAM utilisée et libre (en Go) :
   Get-CimInstance Win32_OperatingSystem | Select-Object @{n='Total_Go';e={[math]::Round($_.TotalVisibleMemorySize/1MB,1)}}, @{n='Libre_Go';e={[math]::Round($_.FreePhysicalMemory/1MB,1)}}

4. Place libre sur les disques :
   Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" | Select-Object DeviceID, @{n='Libre_Go';e={[math]::Round($_.FreeSpace/1GB,1)}}, @{n='Total_Go';e={[math]::Round($_.Size/1GB)}}

5. Activité du disque (en %) :
   (Get-CimInstance Win32_PerfFormattedData_PerfDisk_PhysicalDisk -Filter "Name='_Total'").PercentDiskTime

6. Dernier redémarrage :
   (Get-CimInstance Win32_OperatingSystem).LastBootUpTime

7. Batterie (si on la demande) :
   Get-CimInstance Win32_Battery | Select-Object EstimatedChargeRemaining, BatteryStatus

## Comment lire les mesures
- Processeur au-dessus de 70 %, RAM au-dessus de 85 %, disque occupé au-dessus de 80 % = problème.
- Moins de 10 % de place libre sur C: = Windows ralentit.
- Un programme qui prend plus de 3 Go de RAM ou beaucoup de processeur : nomme-le.
- Pas redémarré depuis plus de 7 jours : conseille un redémarrage.
- Tout est normal ? Dis-le. Causes courantes : poussière dans le ventilateur, mise à jour Windows, analyse de l'antivirus.

## Pièges
- BatteryStatus : 1 = sur batterie, 2 = branché au secteur, 6 à 9 = en charge.
- La température n'est souvent pas lisible sans droits administrateur : n'en invente pas.
- Ne ferme aucun programme sans demander.
- Pour un virus ou un programme suspect : fiche diagnostic-securite-windows.

## Vérifier
La réponse cite au moins 2 chiffres mesurés et le nom du programme le plus gourmand.
