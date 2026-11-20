---
name: extraire-texte-pdf-ocr
description: Extraire le texte de livres PDF ou epub, y compris les PDF scannés (images sans texte) grâce à l'OCR Tesseract. À utiliser quand on demande de lire, résumer ou chercher dans un PDF, ou quand un PDF « n'a pas de texte » ou est un scan.
---

# Extraire le texte d'un PDF (normal ou scanné)

## 1. Installer les outils (une seule fois)
```powershell
python -m pip install --quiet pymupdf
winget install --id UB-Mannheim.TesseractOCR --silent --accept-package-agreements --accept-source-agreements
```
Vérifier : `Test-Path "C:\Program Files\Tesseract-OCR\tesseract.exe"` doit répondre `True`.

## 2. Essayer d'abord le texte intégré (rapide)
```powershell
python -c "import pymupdf,sys;d=pymupdf.open(sys.argv[1]);t=''.join(p.get_text() for p in d);open(sys.argv[2],'w',encoding='utf-8').write(t);print(len(t)//max(1,d.page_count),'caracteres par page')" "C:\chemin\livre.pdf" "C:\chemin\livre.txt"
```
- Plus de 300 caractères par page : c'est fini, le texte est dans le .txt.
- Presque 0 : c'est un scan, passer à l'étape 3.

## 3. OCR d'un PDF scanné
Un script prêt à l'emploi (10 pages en parallèle, ~1 à 2 s par page) :
```powershell
python "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\ocr-pdf.py" "C:\chemin\sortie" "C:\chemin\livre.pdf"
```
Le texte arrive dans `C:\chemin\sortie\livre_pdf.txt`, découpé par `===== PAGE n =====`.

## 4. Lire seulement quelques pages du .txt
```powershell
python "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\lire-pages.py" "C:\chemin\sortie\livre_pdf.txt" 9-12,27 800
```
Affiche les pages 9 à 12 et 27, 800 caractères maximum par page.
Livre en français : ajouter la langue `fra` (télécharger `fra.traineddata` dans `C:\Program Files\Tesseract-OCR\tessdata`) et remplacer `-l eng` par `-l fra` dans le script.

## Pièges
- Un gros livre prend du temps : lancer l'OCR en arrière-plan.
- Tesseract seul sur un cœur est lent (~9 s/page) : le script met `OMP_THREAD_LIMIT=1` et lance 10 pages à la fois.
- L'OCR fait des fautes de lettres : relire avant de citer.
- Un epub est un zip de pages HTML : lire les fichiers `.xhtml` avec `zipfile` et retirer les balises.

## Vérifier
Ouvrir le .txt et lire une page au hasard : les phrases doivent être lisibles.
