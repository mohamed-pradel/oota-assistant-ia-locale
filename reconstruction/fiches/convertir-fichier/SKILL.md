---
name: convertir-fichier
description: Convertir un fichier en un nouveau fichier (Word, texte ou image vers PDF ; image vers jpg/png/webp ou autre taille ; fusionner des PDF ; garder ou séparer des pages d'un PDF). L'original ne change jamais ; le résultat est rouvert et vérifié.
---

# Convertir un fichier : utilise la boîte à outils

Script : `C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\convertir-fichier.py`
Il crée un NOUVEAU fichier à côté de l'original (« nom (2).pdf » si le nom est pris) : rien n'est remplacé, donc pas besoin d'accord. Un nom simple (« CV », « facture.pdf ») est cherché sur le Bureau, dans Documents, Téléchargements et Images : ne demande pas le chemin.

## Commandes (une seule suffit)
```powershell
python -E -P "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\convertir-fichier.py" pdf "CV"
python -E -P "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\convertir-fichier.py" image "photo.png" jpg 800
python -E -P "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\convertir-fichier.py" fusionner "facture1.pdf;facture2.pdf"
python -E -P "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\convertir-fichier.py" decouper "rapport.pdf" 2-4
```
- Taille d'image : `800` (largeur), `50%`, ou `800x600`. Sans format, l'image garde le sien.
- `decouper` sans pages : un PDF par page, dans un nouveau dossier.

## Lire le résultat
- `FAIT : PDF créé et vérifié : <chemin> (3 pages, 56 Ko)` : recopie le chemin et les chiffres.
- `À PRÉCISER : plusieurs fichiers correspondent` : montre la liste et demande lequel.
- `ÉCHEC : …` : dis la raison telle quelle (ex. vieux .doc : l'ouvrir dans Word et l'enregistrer en .docx).
- Pas : « j'ai converti ton CV ». Mais : « c'est fait : CV.pdf créé et vérifié (2 pages), à côté de l'original ».

Pour mettre TA réponse dans un Word ou un PDF, c'est la fiche ecrire-document, pas celle-ci.
