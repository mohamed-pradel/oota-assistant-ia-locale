# Contribuer à oOTA

Merci de l'intérêt que vous portez à oOTA 🙏

**oOTA n'est pas parfaite, et c'est assumé.** C'est un projet personnel, construit petit à petit au fil de
vrais besoins. Il reste des bugs, des limites et des idées à creuser. **Toute amélioration est la bienvenue** :
une correction, une idée, un test, une faute d'orthographe corrigée, un bout de documentation — tout compte.
Pas besoin d'être expert : une *issue* bien décrite aide déjà énormément.

## Signaler un bug ou proposer une idée (le plus simple)

1. Allez dans l'onglet **« Issues »** du dépôt.
2. Cliquez sur **« New issue »**.
3. Décrivez :
   - ce que vous attendiez,
   - ce qui s'est passé à la place,
   - comment le reproduire (les étapes, la commande ou la demande tapée à oOTA),
   - votre version de Windows et, si possible, le message d'erreur exact.

Aucune contribution de code n'est nécessaire pour ouvrir une issue.

## Proposer une modification du code (pull request)

1. **Forkez** le dépôt (bouton « Fork » en haut à droite sur GitHub).
2. Créez une branche pour votre changement :
   ```
   git checkout -b ma-modification
   ```
3. Faites votre modification.
4. **Lancez les tests de non-régression** — ils doivent afficher « TOUT PASSE » :
   ```
   powershell -ExecutionPolicy Bypass -File tests\lancer-tests.ps1
   ```
   (environ 2 minutes, sans IA ; ils tournent avec un faux modèle, aucun téléchargement nécessaire.)
5. Faites un *commit* puis poussez votre branche sur votre fork.
6. Ouvrez une **pull request** vers ce dépôt. Elle sera **relue avant d'être intégrée** ; rien n'est fusionné
   automatiquement.

### Quelques règles simples

- **Une erreur corrigée = un test ajouté** dans `tests\`. Pour une fonction qui appelle le modèle, imposez la
  réponse avec `Mock Envoyer` (voir les tests existants comme exemples).
- **Aucune donnée personnelle** dans une contribution : pas de chemin de compte réel (`C:\Users\<votrenom>\…`),
  pas de nom, d'e-mail, de clé ou de mot de passe. Utilisez des chemins génériques.
- oOTA est en **français** : commentaires, messages et documentation en français de préférence.
- Préférez préciser une règle existante plutôt que d'en empiler une nouvelle, et expliquez *pourquoi* dans le
  message de commit ou la description de la PR.
- Un petit changement clair et testé passe plus vite qu'une grosse refonte difficile à relire.

## Installer oOTA pour développer

Voir [INSTALLATION.md](INSTALLATION.md). En résumé, il faut **Ollama** (pour les modèles) et **Goose**
(l'agent qui agit sur le PC) ; l'installateur s'occupe du reste.

## Licence

En contribuant, vous acceptez que votre contribution soit publiée sous la licence du projet,
**GNU GPL v3.0** (voir [LICENSE](LICENSE)). Concrètement : vos améliorations resteront libres, et tout le
monde pourra en profiter.
