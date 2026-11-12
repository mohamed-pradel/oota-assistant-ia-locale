---
name: connaitre-ma-machine
description: Connaître le PC de l'utilisateur sans deviner (matériel, Windows, logiciels installés, logiciels par catégorie, raccourcis, dossiers et leur taille, lecteurs, démarrage, imprimantes, réseau, applications par défaut). À utiliser pour « quels logiciels j'ai pour… », « est-ce que j'ai un logiciel de… », « quelle est ma carte graphique », « qu'est-ce qui se lance au démarrage », « quel programme ouvre les PDF ».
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
   - LECTEUR, DOSSIER (avec la taille), DÉMARRAGE, IMPRIMANTE, PÉRIPHÉRIQUE, RÉSEAU, NAVIGATEUR, PAR DÉFAUT

4. Réponds court : la réponse, puis « (d'après la carte du PC du JJ/MM) ». Pour une liste de logiciels, donne les noms de la ligne CATÉGORIE et propose de les ouvrir (fiche ouvrir-programme-ou-parametre).

5. Si la carte semble fausse ou incomplète, régénère-la (25 s, lecture seule), puis cherche à nouveau :
   powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\carte-machine.ps1"

## Pièges
- La catégorie est devinée d'après le nom : si un logiciel est mal rangé, dis-le simplement.
- « composants système (pas à lancer) » = bibliothèques (Visual C++…) : ne les cite pas comme logiciels utiles.
- Pour un chiffre qui change tout le temps (place libre maintenant, batterie maintenant, RAM utilisée), la carte est une photo d'un moment : mesure plutôt (fiche diagnostic-lenteur-pc ou enqueter-sur-le-pc).
- La carte ne contient aucun mot de passe : n'en cherche pas.

## Vérifier
La réponse cite au moins une ligne réellement lue dans la sortie du script ou de Select-String.
