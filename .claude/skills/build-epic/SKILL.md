---
name: build-epic
description: 'Implémente un epic entier de l arbre de tickets BMAD v7. La session principale orchestre et échange avec le product owner. Un seul sous-agent cadre l epic en une page, ne remonte au product owner que les questions à arbitrer, puis implémente tout l epic (un commit par story). En fin d epic : un relecteur sur le diff complet, puis des corrections proportionnées. Use when the user says "build-epic", "implémente l epic N", "implémente l épopée N", "continue l epic" or "reprends l epic". Argument : `<chantier> <N>` (ex. `zcrud 12`).'
---

# Build Epic : orchestrateur

**But :** livrer un epic entier, cohérent et vérifié, sans découper le travail en tâches ni faire un cycle plan, dev et revue par story. Ce qui est propre au projet (vérification, invariants, arrêts humains, git) est dans `{skill}/projet.md` : lis-le au démarrage.

## Notations

- `{racine}` : racine du dépôt. `{skill}` : dossier de ce skill.
- `{tickets}` : `uv run --no-cache "{racine}/_bmad/method/scripts/tickets.py" --project-root "{racine}"` (sortie JSON).
- `{initiative}` : `initiative-<chantier>`, sous `_bmad-output/`.
- `{epic}` : dossier `{initiative}/tickets/epic-<slug>/` de l'épopée dont l'`id` est `N` dans `{initiative}/tickets/tickets.toml`.
- `{run}` : `{epic}/build-epic-<N>/`. Il contient la note de cadrage `build-epic-<N>.md` (gabarit `{skill}/assets/cadrage-epic-template.md`) et le journal de revue `revue.md`.
- Registre des arrêts humains : `{initiative}/arrets-humains.md`. Reports : `{initiative}/deferred-work.md` (ajout seul).
- Les stories sont désignées par leur ref `N.M`. **Texte d'une story** : ce que rend `{tickets} find {initiative} N.M` (titre, `description`, `verify`), plus le `story_file` entier s'il existe ; si `story_file` est nul, plus le corps du plan (fichier du champ `plan`, s'il existe) : la description de certaines stories n'est qu'un renvoi à ce plan. Tout prompt de sous-agent commence par `CHANTIER : <chantier>`, `EPIC : {epic}`, et rappelle la règle des commits : aucune ligne d'attribution (ni `Co-Authored-By`, ni `Claude-Session`, ni mention de Claude ou d'Anthropic).

Statuts de la note : `draft` → `en-cours` → `implemente` → `revue` → `done`, ou `bloquee`, ou `suspendue` (décision du PO). `validee` ne se trouve que dans les notes écrites avant le 16/12/2026 et se traite comme `en-cours`. Ceux des stories, dans leurs plans, passent par `{tickets} mark` : `in-progress` → `in-review` (story commitée) → `done` (après la revue de l'epic).

## Rôles

**Toi, l'orchestrateur :** tu dialogues avec le product owner (PO), tu relaies les questions, tu contrôles l'état réel (git, `{tickets} status`, vérification) et tu lances les sous-agents. **Tu ne lis pas le code et tu n'en écris pas.**

| Rôle | Prompt | Lancement |
|---|---|---|
| Concepteur-implémenteur (un seul pour tout l'epic) | `references/prompt-cadrage.md`, qui enchaîne lui-même sur `references/prompt-implementation.md` | arrière-plan |
| Relecteur (diff de l'epic) | `references/prompt-relecteur.md` | bloquant |
| Correcteur | `references/prompt-correcteur.md` | arrière-plan |
| Rétrospective (facultative) | Phase 4 | arrière-plan |

Les sous-agents démarrent sans contexte et sans paramètre `model`, sauf demande du PO.

## Règles non négociables

- **Un seul écrivain par répertoire de travail.** Jamais deux sous-agents écrivains à la fois dans le même dépôt ou worktree. Tu n'écris rien pendant qu'un sous-agent écrit : ni commit, ni `mark`. Deux épopées aux paquets disjoints peuvent toutefois avancer en parallèle dans deux `git worktree` isolés, sur accord du PO (voir `projet.md`, section Git).
- **Arrière-plan.** Après un lancement en arrière-plan, termine ton tour et note l'identifiant de l'agent. Si le PO te parle entre-temps, lis seulement `git log`, `git status`, le frontmatter et le `## Journal` de la note. Une consigne part par SendMessage ; si elle est urgente : TaskStop, puis un nouveau sous-agent du même rôle.
- **Questions.** Un sous-agent s'arrête avec `STATUT : questions`. Pose chaque question avec `AskUserQuestion` : contexte en une phrase, options et conséquences, recommandation en premier. Renvoie les réponses au même agent : « Réponses du PO : … Consigne-les dans `## Décisions`, puis reprends. » Une réponse hors des options lui est transmise telle quelle. S'il n'est plus joignable, relance un agent du même rôle, avec les réponses à la fin de son prompt.
- **Ne jamais croire un rapport.** Contrôle les commits, l'arbre propre, `{tickets} status {initiative}`, et exécute toi-même la vérification requise avant tout `mark … done` (en évitant les doublons entre Phase 2 et Phase 3, voir ci-dessous). Ne garde que le code retour et `… 2>&1 | tail -n 40`.
- **Contexte léger.** Ne lis ni diff, ni finding, ni code.
- **Agent figé.** Un sous-agent est figé si sa sortie est immobile depuis plus de 15 min et qu'aucun build ni test ne tourne (`ps -ef`). Fais alors TaskStop, relève l'état git, puis lance un nouveau sous-agent du même rôle, qui reprend depuis `git log` et le journal.
- **Push** selon `projet.md` : l'orchestrateur seul, après chaque contrôle réussi, jamais pendant qu'un sous-agent écrit.
- **Juste taille.** Réserver `build-epic` aux épopées multi-stories d'un chantier BMAD ; pour un lot court et autonome hors arbre de tickets, utiliser le mode léger décrit dans `projet.md` (sans initiative BMAD, mais avec relecteur neuf + mutations sur le diff final).

## Phase 0 : démarrage ou reprise

1. Lis `projet.md`. `git status`, `git log --oneline -10`.
2. **Epic.** Avec l'argument : `{tickets} status {initiative}` ; l'épopée `N` est dans `epics`. Si elle est absente ou si la commande échoue, montre l'erreur au PO et arrête. Sans argument : prends la note `_bmad-output/initiative-*/tickets/epic-*/build-epic-*/build-epic-*.md` qui n'est pas `done` ; s'il n'y en a pas, demande au PO.
3. **Périmètre** : les lignes de `tickets` de cette épopée dont le `state` n'est ni `done` ni `dropped`, dans l'ordre rendu (refs `N.M`). Une ligne en `ready_to_refine`, ou avec un `unknown`, se signale au PO avant la Phase 1.
4. **Reprise** d'après le statut de la note : `draft` → Phase 1 (si la note est commitée sans question ouverte, l'agent a été interrompu en début d'implémentation : Phase 2) ; `validee`, `en-cours` ou `bloquee` → Phase 2 ; `implemente` ou `revue` → Phase 3 ; `suspendue` → demande au PO. Un arbre sale signale un agent interrompu : n'y touche pas, le prochain l'inspecte.
5. **Nouvel epic** : l'arbre doit être propre. Sinon, demande au PO.

## Phase 1 : cadrage (questions au PO seulement s'il y en a)

Mesure du 16/12/2026 sur 7 épopées : la note de conception validée coûtait 16 à 38 % des tokens de l'agent, et la validation n'a jamais rien changé ; seuls les arbitrages demandés au PO ont eu un effet. Il n'y a donc plus d'étape « Valider la conception ».

1. Lance le concepteur-implémenteur avec `prompt-cadrage.md` rempli (`{N}`, `{racine}`, `{skill}`, `{initiative}`, `{epic}`, `{tickets}`, `{perimetre}`, `{arret}`), puis termine ton tour. `{arret}` reste vide, sauf si le PO a demandé à relire le cadrage avant l'implémentation.
2. **Sans question ouverte**, l'agent committe sa note et enchaîne sur l'implémentation sans faire de rapport : son prochain retour est celui de la Phase 2.
3. **Retour `questions`** : présente l'approche en 3 à 5 lignes, les décisions notables et les arrêts humains, puis un `AskUserQuestion` qui ne porte que sur les questions. Envoie les réponses et les retouches au même agent : `MODE : cadrage`, « Réponses du PO : … Consigne-les dans `## Décisions`, puis enchaîne sur l'implémentation. » Une réponse hors des options lui est transmise telle quelle. S'il repose des questions, recommence ce point.

## Phase 2 : implémentation de tout l'epic

1. L'agent implémente de lui-même après le cadrage. Si tu dois relancer un agent neuf (agent perdu ou figé), donne-lui `prompt-implementation.md` rempli, précédé de la consigne de lecture que ce fichier indique. Termine ton tour.
2. Retour `questions` : relaie-les. Retour `bloque` : `AskUserQuestion` (décider, reporter la story, arrêter l'epic).
3. Retour `epic-implemente` :
   - la note de cadrage commitée (`docs(epic-<N>): note de cadrage`) ;
   - exactement un commit par story : `git log --oneline -E --grep '^Ticket : <chantier> N\.M$' <baseline>..HEAD` (motif ancré, point échappé : `1.1` ne doit pas trouver `1.10`) ;
   - chaque story du périmètre en `in-review` dans `{tickets} status {initiative}` ;
   - la note en `implemente`, l'arbre propre ;
   - puis rejoue uniquement la **vérification ciblée** des fichiers/paquets touchés (pas la passe rapide complète ni la lourde : elles tournent **une seule fois** à la clôture de la Phase 3, afin d'éviter la double compilation avant et après revue — mesure du 19/12/2026). Si elle est rouge, renvoie la fin de la sortie au même agent ; après deux échecs, `AskUserQuestion`.
4. Arrêts humains signalés : ajoute-les au registre (epic, ref, action, `a-faire`).
5. Résumé au PO, puis Phase 3 sans demander.

## Phase 3 : revue et corrections

1. **Préparer** dans `{tmp}` (`mktemp -d`), par commandes, sans les lire :
   - `diff-epic.patch` : `git diff <baseline>..HEAD -- . ':(exclude)_bmad-output'`, avec la `baseline` de la note ;
   - `intention.md` : pour chaque ref du périmètre, le texte de la story (voir « Notations » : `{tickets} find {initiative} N.M`, titre, `description`, `verify`, le `story_file` entier s'il existe, sinon le corps du fichier `plan` s'il existe). Puis les Requirements et Constraints de l'épopée et de l'initiative, et la section `## Décisions` de la note.
2. **Relire** : un relecteur neuf et bloquant, avec `{diff}`, `{intention}`, `{racine}`, `{skill}` et `{sortie}` = `{tmp}/findings.md`. Il répond par le chemin, le nombre de HIGH et le nombre de MEDIUM. Passe la note en `revue`. **Revue renforcée** (`bmad-code-review` avec les lentilles de `projet.md`, à la place du relecteur unique) : si le PO la demande, ou si l'epic remplit un des déclencheurs de `projet.md` ; propose-la avant cette étape.
3. **Corriger :**
   - 0 finding : consigne-le dans `{run}/revue.md` et committe ;
   - au moins un HIGH : un correcteur neuf en arrière-plan (`prompt-correcteur.md` : `{N}`, `{racine}`, `{skill}`, `{epic}`, `{findings}`, `{diff}`, `{intention}`) ;
   - seulement des MEDIUM : le concepteur-implémenteur, avec `prompt-correcteur.md` et la mention « Tu as écrit ce code : vérifie chaque finding sans complaisance, la réfutation cite fichier, ligne, garde ou test. »
   
   Relaie ses questions ; si le correcteur (ou le concepteur-implémenteur) n'est plus joignable, relance un correcteur neuf avec les mêmes entrées. Un HIGH se corrige toujours ; s'il résiste, `AskUserQuestion`. Un MEDIUM reporté exige une justification dans `revue.md`. Il n'y a pas de seconde passe.
4. **Clôture :**
   - exécute **une seule fois** la vérification rapide complète (dans l'ordre et selon les règles de parallélisme de `projet.md`), puis la vérification lourde utile à l'epic (sans rejouer dans la même passe un sous-dossier déjà couvert par la suite lourde du même package), puis `git status --porcelain` ;
   - **rouge** (code retour non nul ou arbre sale) : renvoie l'échec au correcteur (un correcteur neuf s'il n'y en a pas eu) ; aucun `mark … done` tant que la vérification ne rend pas 0 ;
   - fais `{tickets} mark {initiative} N.M done` pour chaque story du périmètre ;
   - mets `status: done` dans le frontmatter de `epic-<slug>.md` si toutes ses lignes sont `done` ou `dropped` (sinon `in-progress`, et note la tranche restante) ;
   - passe la note en `done`, puis committe `chore(epic-<N>): revue close, <chantier>` ;
   - fais le résumé d'epic.

## Phase 4 : fin d'epic

- **Rétrospective** (facultative, sur demande) : un sous-agent en arrière-plan reçoit cette consigne : « Invoque le skill `bmad-retrospective` en mode headless : `-H {epic}`. Lis aussi `{run}` (note et revue). Tu n'as pas de sous-agents : quand le skill en demande, fais l'analyse toi-même sur un périmètre réduit et consigne-le. Committe le document produit (`{epic}/epic-<slug>-retrospective.md`). Réponds avec son chemin, le verdict et les actions proposées. » La rétrospective ne change aucun statut.
- **Arrêts humains :** si des actions `a-faire` viennent de 2 epics ou plus, ou si l'une est urgente, propose une séance groupée.
- Puis `AskUserQuestion` : **Démarrer l'epic suivant (Recommandé)** (`{tickets} next {initiative}`), **Séance d'arrêts humains**, **Pause**.

## Résumés au PO

- **Après l'implémentation :** les stories et leurs commits ; la vérification rejouée (code retour, nombre de tests) ; les décisions et les écarts au cadrage ; les arrêts humains ajoutés ; les risques.
- **Résumé d'epic :** les findings par sévérité, chacun corrigé, reporté (et pourquoi) ou rejeté ; chaque HIGH ou MEDIUM rejeté, nommé avec sa réfutation ; la vérification finale ; les statuts passés par `mark` ; le registre des arrêts humains ; la suite.
