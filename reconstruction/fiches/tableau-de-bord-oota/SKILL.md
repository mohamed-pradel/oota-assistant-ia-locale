---
name: tableau-de-bord-oota
description: Ouvrir le tableau de bord d'oOTA (fenêtre avec graphiques — fenêtres oOTA ouvertes, Goose, modèles chargés, RAM, cœurs du processeur, carte graphique, place sur le disque). À utiliser quand l'utilisateur demande ce qu'oOTA consomme, combien de sessions tournent, ou d'ouvrir le tableau de bord.
---

# Ouvrir le tableau de bord d'oOTA

Il s'ouvre déjà tout seul quand on lance oOTA en conversation. Pour le rouvrir :

1. Lance cette commande (une seule ligne) :
   ```
   Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','"C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\tableau-de-bord\serveur.ps1"','-Ouvrir'
   ```
2. Vérifie qu'il répond :
   ```
   Invoke-RestMethod http://localhost:8766/ping
   ```
   Une réponse `silence` = il tourne.
3. Pour donner les chiffres sans fenêtre :
   ```
   $e = Invoke-RestMethod http://localhost:8766/etat; $e.actuel.point
   ```
   `ramOota` et `ramPC` sont en octets (÷ 1073741824 = Go). `cpuOota` et `cpuPC` sont en cœurs (sur 12).

4. Pour TOUT ARRÊTER (Goose, fenêtres oOTA, scripts, modèles chargés), seulement si l'utilisateur le demande :
   ```
   Invoke-RestMethod 'http://localhost:8766/arreter' -Method Post -Headers @{ 'X-oOTA' = 'tout-arreter' }
   ```
   Pour voir ce qui serait arrêté SANS rien arrêter : même commande avec `'http://localhost:8766/arreter?essai=1'`.
   Attention : cela ferme aussi ta propre fenêtre oOTA.

## Pièges
- Le tableau de bord ne modifie rien : il lit seulement.
- Il s'arrête tout seul 60 s après la fermeture de sa fenêtre. C'est normal.
- Raccourci sur le Bureau : « Tableau de bord oOTA ».
- Pour qu'il ne s'ouvre plus au démarrage d'oOTA : variable d'environnement `OOTA_SANS_TABLEAU=1`.
