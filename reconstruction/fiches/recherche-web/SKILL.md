---
name: recherche-web
description: Chercher sur Internet et lire une page web, pour une info récente ou en ligne.
---

# Recherche sur Internet

Méthode 1 (préférée) : appelle l'outil `recherche_internet` (requete), puis `lire_page_web` (url). Ils viennent de l'extension « internet » (`mcp-web.ps1`, déclarée dans config.yaml de Goose).
Méthode 2 (si ces outils n'existent pas) : le script ci-dessous avec l'outil shell.
Ne dis jamais « je n'ai pas accès à Internet ».

Script : `C:\Users\<utilisateur>\.agents\skills\recherche-web\recherche.ps1`

## Étape 1 — Chercher
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\.agents\skills\recherche-web\recherche.ps1" -Requete "ta recherche ici" -Max 5
```
Résultat : 5 lignes [numéro] titre, puis le lien et un résumé.

## Étape 2 — Lire la page la plus pertinente
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\.agents\skills\recherche-web\recherche.ps1" -Url "https://lien-choisi" -Taille 8000
```

Pour une question qui attend une liste (idées, « les meilleurs », top 10), ajoute `-Titres` : la fin de la page donne ses intertitres, souvent les éléments de la liste.
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\.agents\skills\recherche-web\recherche.ps1" -Url "https://lien-choisi" -Taille 8000 -Titres
```

## Étape 3 — Répondre
- Réponds avec les informations trouvées, en citant le ou les liens utilisés.
- Si les résumés de l'étape 1 suffisent, ne lis pas la page.
- Lis au maximum 3 pages par question.

## Pièges
- Requête COURTE : 2 à 5 mots, garde les numéros (« Pirates des Caraïbes 4 actrice »), pas la phrase entière.
- Si DuckDuckGo bloque, le script donne tout seul des résultats de Wikipédia (ligne « résultats de Wikipédia ») : utilise-les.
- « Aucun résultat » : reformule avec moins de mots ; si rien n'est trouvé, dis-le, n'invente pas.
- Mets toujours la recherche entre guillemets.
- Page de connexion ou CAPTCHA : donne le lien à l'utilisateur et arrête-toi.
- Page vide ou presque (site fait en JavaScript, « vérification de sécurité ») : lis le résultat suivant de l'étape 1.
- Pour une liste, recopie les noms tels qu'ils sont écrits dans la page, parce qu'un résumé perd les titres.
