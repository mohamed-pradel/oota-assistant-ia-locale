---
name: connaitre-ma-machine
description: "Ce qu'il y a sur le PC : logiciels, programmes au démarrage, tâches planifiées, matériel, imprimantes, appli par défaut (« quels logiciels j'ai pour… »)."
---

# Connaître ma machine (la carte du PC)

Règle : ne réponds JAMAIS de mémoire sur le PC. Lis la carte, puis réponds en citant la ligne trouvée.

La carte : C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\connaissances\carte_machine.md
Elle est GROSSE (plus de 700 lignes) : ne la lis pas en entier, CHERCHE dedans.

## Étapes

1. Cherche avec le script (il ignore les accents, régénère la carte si elle a plus de 7 jours) :
   powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\trouver-sur-pc.ps1" -Quoi "retoucher des photos"
   Mets dans -Quoi les mots importants de la question (ex. "carte graphique", "montage vidéo", "pdf", "démarrage").

2. Si le script ne trouve pas, cherche un mot court dans la carte :
   Select-String -Path "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\connaissances\carte_machine.md" -Pattern "photo" -Encoding UTF8 | Select-Object -First 20 Line

3. Lis les lignes. Chaque ligne commence par son type :
   - CATÉGORIE … : tous les logiciels d'un domaine (retouche photo, vidéo, bureautique, jeux, développement…)
   - PROGRAMME / APPLI / RACCOURCI : un logiciel, avec « lancer : » la commande pour l'ouvrir
   - PC, PROCESSEUR, RAM, CARTE GRAPHIQUE, DISQUE, ÉCRAN, BATTERIE, WINDOWS : le matériel et le système
   - LECTEUR, DOSSIER (avec la taille), DÉMARRAGE, TÂCHE PLANIFIÉE (avec « de : » qui l'a créée), IMPRIMANTE, PÉRIPHÉRIQUE, RÉSEAU, NAVIGATEUR, PAR DÉFAUT

4. Réponds court : la réponse, puis « (d'après la carte du PC du JJ/MM) ». Pour une liste de logiciels, donne les noms de la ligne CATÉGORIE et propose de les ouvrir (fiche ouvrir-programme-ou-parametre).

5. Si la carte semble fausse ou incomplète, régénère-la (25 s, lecture seule), puis cherche à nouveau :
   powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\carte-machine.ps1"

## Pièges
- La catégorie est devinée d'après le nom : si un logiciel est mal rangé, dis-le simplement.
- « composants système (pas à lancer) » = bibliothèques (Visual C++…) : ne les cite pas comme logiciels utiles.
- Pour un chiffre qui change tout le temps (place libre maintenant, batterie maintenant, RAM utilisée), la carte est une photo d'un moment : mesure plutôt (fiche diagnostic-lenteur-pc ou enqueter-sur-le-pc).
- La carte ne contient aucun mot de passe : n'en cherche pas.
- Pas trouvé dans la carte ne veut pas dire absent du PC : la carte ne connaît pas les processus en cours, les services ni les fichiers. Dans ce cas, dis « pas dans la carte » et mesure avec une commande (Get-Process, Get-Service…).

## Vérifier
La réponse cite au moins une ligne réellement lue dans la sortie du script ou de Select-String.
