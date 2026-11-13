# Plan : rendre oOTA débrouillarde (12/11/2026)

Demande de l'utilisateur : « on s'est éloigné de ce que je voulais : une IA débrouillarde qui va chercher l'information.
Pourquoi on n'utilise presque jamais les autres modèles ? »

## 1. Analyse : ce qui ne va pas

| # | Constat (mesuré) | Cause |
|---|---|---|
| A | Une vraie question part presque toujours en **réponse directe SANS aucun outil** (75 « simple » dans le journal, dont les 19 du 12/11). Le modèle ne peut ni chercher sur Internet, ni regarder le PC. Il invente (« je vois ton git ! 🚀 ») ou refuse (« je n'ai pas accès à GitHub »). | Par défaut, oOTA **répond de mémoire**. Elle ne va chercher QUE si une règle de mots-clés le prévoit (météo, prix, « mon PC »…) ou si le modèle écrit lui-même `[AGIR]`, ce que le petit modèle ne fait presque jamais. |
| B | 64 problèmes corrigés en 4 jours, presque tous par **une règle de mots-clés de plus**. `assistant.ps1` = 1 432 lignes, dont des dizaines d'expressions régulières. | On répare chaque phrase ratée au lieu de réparer la façon de décider. C'est fragile : une phrase écrite autrement passe à côté. |
| C | Les gros modèles (qwen3:14b, phi4, deepseek-r1, gemma4:12b, llama2:13b) répondent à **moins de 10 % des demandes** (expert : 32 fois, conseil et équipe : presque jamais). | 1) **Matériel** : la carte graphique a 6 Go, un modèle de 14B n'y tient pas → 3 à 4 mots/s, **2 à 5 min par réponse**. 2) Ils ne sont appelés que par des mots précis (« résous », « rédige »…) ou avec `!equipe`. 3) Aucun moyen simple de dire « donne-moi une réponse plus poussée ». |
| D | `llama2:13b` (2023, faible en français) ne sert qu'à la critique de l'équipe et prend 7,4 Go. | Choisi faute de Llama récent de cette taille. |
| E | 10 copies `.bak` d'`assistant.ps1` dans le dossier du projet. | Sauvegardes avant chaque changement, jamais rangées. |

## 2. Plan

**Étape 1 — oOTA va chercher avant de répondre (le cœur du problème)**
- Avant toute réponse directe à une vraie question, oOTA se demande : « me manque-t-il une info ? » (décision rapide du 4B, en JSON) :
  `aucun` (je sais) → réponse directe ; `internet` → recherche Internet puis réponse ; `pc` → Goose enquête sur le PC ; `action` → Goose agit.
  Dans le doute : elle cherche.
- Filet de sécurité : si la réponse finale dit « je n'ai pas accès », « je ne peux pas voir », « en tant qu'IA… », oOTA ne la donne pas : elle passe la main à Goose, qui a les outils (PC, Internet, gh…).

**Étape 2 — Utiliser les gros modèles quand ça vaut l'attente**
- Nouvelle commande **« approfondis »** (ou « développe », « plus de détails ») : la dernière question repart chez l'expert 14B du bon sujet, avec le temps d'attente annoncé.
- L'aiguilleur envoie à l'expert les questions « pourquoi / comment / explique » longues (au lieu de la réponse directe).

**Étape 3 — Ménage (avec l'accord de l'utilisateur)**
- Supprimer `llama2:13b` (7,4 Go) et le remplacer dans l'équipe par `gemma4:12b`.
- Ranger les `.bak` dans `sauvegardes\`.

**Étape 4 — Plus tard** : remplacer peu à peu les règles de mots-clés par la décision de l'étape 1, quand le banc d'essai montre qu'elle suffit.

## 3. Suivi
- [x] Étape 1 — fait le 12/11/2026 (21 h 35) : `Besoin-Info` + filet `$reBaisseLesBras`. Testé : président de la France, Coupe du monde 2026, âge de Penélope Cruz → Internet ; capitale du Japon, araignée, blague → réponse directe ; « tes photos de vacances », « mes projets » → outils / Goose. Le filet « je n'ai pas accès » n'a pas été déclenché pendant les tests.
- [~] Étape 2 — « approfondis » fait et testé (ciel bleu : qwen3:14b, 148 s, réponse bien meilleure) ; petite ligne grise qui le propose après un « pourquoi / comment / explique ». L'aiguilleur n'a PAS été changé (il aurait rendu les questions courantes 2 à 5 min plus lentes).
- [x] Étape 3 — fait le 12/11/2026 (21 h 50), avec l'accord de l'utilisateur : llama2:13b supprimé (critique = gemma4:12b, testé), 15 `.bak` rangés dans `sauvegardes\` (exclu de la publication GitHub).
- [x] Étape 4 — mesurée le 12/11/2026 (22 h 10) et **abandonnée** : avec toutes les règles de mots-clés coupées (`OOTA_SANS_MOTS_CLES=1`), le banc d'aiguillage tombe de **78/78 à 60/78** et chaque tri prend ~3,3 s au lieu de 0 s. Les règles font bien leur travail (heure, calcul, disque, batterie, RAM, lenteur, code, maths). Ce qui manquait, c'était d'aller chercher l'info quand aucune règle ne s'applique : c'est l'étape 1. On garde les règles ; l'interrupteur `OOTA_SANS_MOTS_CLES` reste pour refaire la mesure.
