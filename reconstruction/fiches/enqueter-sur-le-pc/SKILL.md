---
name: enqueter-sur-le-pc
description: Enquêter sur le PC pour trouver une info sur l'utilisateur ou sur son ordinateur (son nom, prénom, adresse mail, comptes, matériel, RAM, processeur, Windows, réseau, IP, logiciels). À utiliser dès que la réponse se trouve dans l'ordinateur et pas dans tes connaissances.
---

# Enquêter sur le PC (comme un détective)

Règle d'or : ne réponds JAMAIS de mémoire. Va chercher, recoupe plusieurs sources, puis réponds en citant tes sources.

## Étapes

1. Choisis le sujet qui correspond à la question :
   - identite : nom, prénom, nom de famille, adresse mail, compte Microsoft, comptes Chrome
   - materiel : modèle du PC, RAM, processeur, carte graphique, disques, batterie
   - systeme : version de Windows, date d'installation, langue, fuseau
   - reseau : adresse IP, Wi-Fi, IP publique
   - logiciels : programmes installés et leurs versions

2. Lance le script d'enquête (une seule commande, tape-la telle quelle) :
   powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\.agents\skills\enqueter-sur-le-pc\enquete.ps1" -Sujet identite

3. Lis TOUTES les lignes « source : valeur ». Recoupe :
   - une valeur qui revient dans 2 sources ou plus = sûre ;
   - une valeur trouvée une seule fois = probable, dis-le.
   - Exemple identite : « Nom complet du compte Windows : Dupont Jean » + « Compte Microsoft : jean.dupont@… » → les deux disent la même chose → sûr. Sous Windows, le nom complet est souvent écrit « Nom Prénom » : l'adresse mail ou un profil Chrome t'aide à savoir lequel est le prénom.

4. Si le script ne suffit pas, cherche ailleurs, toi-même, sans demander :
   - fichiers : Get-ChildItem C:\Users\<utilisateur> -Recurse -File -Filter "*mot*" -ErrorAction SilentlyContinue | Select-Object -First 30 FullName
   - texte dans les documents : outil chercher_documents
   - matériel, logiciels, dossiers, démarrage : la carte du PC (fiche connaitre-ma-machine), source de plus pour recouper :
     powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\trouver-sur-pc.ps1" -Quoi "carte graphique"
   - registre : Get-ItemProperty "HKCU:\Software\..."

5. Réponds en 3 parties courtes :
   - la réponse (ex. « Tu t'appelles Jean, nom de famille Dupont ») ;
   - les sources (« compte Windows, compte Microsoft, profil Chrome ») ;
   - la confiance (sûr / probable / pas trouvé).

## Pièges
- L'outil shell est déjà PowerShell : n'écris pas powershell -Command "..." (les $ cassent). powershell -File pour un .ps1, c'est bon.
- Un document trouvé (carte d'identité, billet d'avion) peut appartenir à un membre de la famille. Ne t'en sers que si le nom correspond au compte Windows ou au compte Microsoft.
- Plusieurs profils Chrome = plusieurs personnes possibles : le profil « Default » et le compte Microsoft comptent plus.
- N'écris jamais « trouvé » sans avoir lu la sortie d'une commande.

## Vérifier
La réponse cite au moins 2 sources lues dans la sortie du script ou d'une commande.
