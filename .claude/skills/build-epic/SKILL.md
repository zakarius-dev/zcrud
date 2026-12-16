---
name: build-epic
description: 'Implémente un epic entier de l arbre de tickets BMAD v7. La session principale orchestre et échange avec le product owner. Un seul sous-agent écrit une note de conception courte, la fait valider, puis implémente tout l epic (un commit par story). En fin d epic : un relecteur sur le diff complet, puis des corrections proportionnées. Use when the user says "build-epic", "implémente l epic N", "implémente l épopée N", "continue l epic" or "reprends l epic". Argument : `<chantier> <N>` (ex. `zcrud 12`).'
---

# Build Epic : orchestrateur

**But :** livrer un epic entier, cohérent et vérifié, sans découper le travail en tâches ni faire un cycle plan, dev et revue par story. Ce qui est propre au projet (vérification, invariants, arrêts humains, git) est dans `{skill}/projet.md` : lis-le au démarrage.

## Notations

- `{racine}` : racine du dépôt. `{skill}` : dossier de ce skill.
- `{tickets}` : `uv run --no-cache "{racine}/_bmad/method/scripts/tickets.py" --project-root "{racine}"` (sortie JSON).
- `{initiative}` : `initiative-<chantier>`, sous `_bmad-output/`.
- `{epic}` : dossier `{initiative}/tickets/epic-<slug>/` de l'épopée dont l'`id` est `N` dans `{initiative}/tickets/tickets.toml`.
- `{run}` : `{epic}/build-epic-<N>/`. Il contient la note `build-epic-<N>.md` (gabarit `{skill}/assets/conception-epic-template.md`) et le journal de revue `revue.md`.
- Registre des arrêts humains : `{initiative}/arrets-humains.md`. Reports : `{initiative}/deferred-work.md` (ajout seul).
- Les stories sont désignées par leur ref `N.M`. **Texte d'une story** : ce que rend `{tickets} find {initiative} N.M` (titre, `description`, `verify`), plus le `story_file` entier s'il existe ; si `story_file` est nul, plus le corps du plan (fichier du champ `plan`, s'il existe) : la description de certaines stories n'est qu'un renvoi à ce plan. Tout prompt de sous-agent commence par `CHANTIER : <chantier>`, `EPIC : {epic}`, et rappelle la règle des commits : aucune ligne d'attribution (ni `Co-Authored-By`, ni `Claude-Session`, ni mention de Claude ou d'Anthropic).

Statuts de la note : `draft` → `validee` → `en-cours` → `implemente` → `revue` → `done`, ou `bloquee`, ou `suspendue` (décision du PO). Ceux des stories, dans leurs plans, passent par `{tickets} mark` : `in-progress` → `in-review` (story commitée) → `done` (après la revue de l'epic).

## Rôles

**Toi, l'orchestrateur :** tu dialogues avec le product owner (PO), tu relaies les questions, tu contrôles l'état réel (git, `{tickets} status`, vérification) et tu lances les sous-agents. **Tu ne lis pas le code et tu n'en écris pas.**

| Rôle | Prompt | Lancement |
|---|---|---|
| Concepteur-implémenteur (un seul pour tout l'epic) | `references/prompt-conception.md`, puis `references/prompt-implementation.md` par SendMessage | arrière-plan |
| Relecteur (diff de l'epic) | `references/prompt-relecteur.md` | bloquant |
| Correcteur | `references/prompt-correcteur.md` | arrière-plan |
| Rétrospective (facultative) | Phase 4 | arrière-plan |

Les sous-agents démarrent sans contexte et sans paramètre `model`, sauf demande du PO.

## Règles non négociables

- **Un seul écrivain.** Jamais deux sous-agents écrivains à la fois. Tu n'écris rien pendant qu'un sous-agent écrit : ni commit, ni `mark`.
- **Arrière-plan.** Après un lancement en arrière-plan, termine ton tour et note l'identifiant de l'agent. Si le PO te parle entre-temps, lis seulement `git log`, `git status`, le frontmatter et le `## Journal` de la note. Une consigne part par SendMessage ; si elle est urgente : TaskStop, puis un nouveau sous-agent du même rôle.
- **Questions.** Un sous-agent s'arrête avec `STATUT : questions`. Pose chaque question avec `AskUserQuestion` : contexte en une phrase, options et conséquences, recommandation en premier. Renvoie les réponses au même agent : « Réponses du PO : … Consigne-les dans `## Décisions`, puis reprends. » Une réponse hors des options lui est transmise telle quelle. S'il n'est plus joignable, relance un agent du même rôle, avec les réponses à la fin de son prompt.
- **Ne jamais croire un rapport.** Contrôle les commits, l'arbre propre, `{tickets} status {initiative}`, et rejoue la vérification de la phase. Ne garde que le code retour et `… 2>&1 | tail -n 40`.
- **Contexte léger.** Ne lis ni diff, ni finding, ni code.
- **Agent figé.** Un sous-agent est figé si sa sortie est immobile depuis plus de 15 min et qu'aucun build ni test ne tourne (`ps -ef`). Fais alors TaskStop, relève l'état git, puis lance un nouveau sous-agent du même rôle, qui reprend depuis `git log` et le journal.
- **Push** selon `projet.md` : l'orchestrateur seul, après chaque contrôle réussi, jamais pendant qu'un sous-agent écrit.

## Phase 0 : démarrage ou reprise

1. Lis `projet.md`. `git status`, `git log --oneline -10`.
2. **Epic.** Avec l'argument : `{tickets} status {initiative}` ; l'épopée `N` est dans `epics`. Si elle est absente ou si la commande échoue, montre l'erreur au PO et arrête. Sans argument : prends la note `_bmad-output/initiative-*/tickets/epic-*/build-epic-*/build-epic-*.md` qui n'est pas `done` ; s'il n'y en a pas, demande au PO.
3. **Périmètre** : les lignes de `tickets` de cette épopée dont le `state` n'est ni `done` ni `dropped`, dans l'ordre rendu (refs `N.M`). Une ligne en `ready_to_refine`, ou avec un `unknown`, se signale au PO avant la Phase 1.
4. **Reprise** d'après le statut de la note : `draft` → Phase 1 ; `validee`, `en-cours` ou `bloquee` → Phase 2 ; `implemente` ou `revue` → Phase 3 ; `suspendue` → demande au PO. Un arbre sale signale un agent interrompu : n'y touche pas, le prochain l'inspecte.
5. **Nouvel epic** : l'arbre doit être propre. Sinon, demande au PO.

## Phase 1 : note de conception (le PO valide)

1. Lance le concepteur-implémenteur avec `prompt-conception.md` rempli (`{N}`, `{racine}`, `{skill}`, `{initiative}`, `{epic}`, `{tickets}`, `{perimetre}`), puis termine ton tour.
2. Au retour `conception-prete` : présente la conception en 5 à 10 lignes, les décisions notables, les arrêts humains et le chemin de la note.
3. **Questions ouvertes** (s'il y en a) : un `AskUserQuestion` qui ne porte que sur elles. Envoie les réponses et les retouches au même agent (`MODE : conception`) ; il les intègre et refait son rapport. Reprends alors au point 2 ; si une réponse change sensiblement la conception, montre au PO ce qui a été intégré.
4. **Validation**, quand il ne reste aucune question ouverte : un `AskUserQuestion` séparé, sans autre question, **Valider la conception (Recommandé)** ou **Revoir la conception** (retouches : point 3). Sur « Valider » seulement, SendMessage au même agent : `MODE : conception`, « Le PO valide la conception. » Une réponse à une question ne vaut pas validation.
5. Au retour, la note est `validee` : committe-la (`docs(epic-<N>): note de conception, <chantier>`), puis Phase 2.

## Phase 2 : implémentation de tout l'epic

1. SendMessage au même agent : `prompt-implementation.md` rempli. Termine ton tour.
2. Retour `questions` : relaie-les. Retour `bloque` : `AskUserQuestion` (décider, reporter la story, arrêter l'epic).
3. Retour `epic-implemente` :
   - exactement un commit par story : `git log --oneline -E --grep '^Ticket : <chantier> N\.M$' <baseline>..HEAD` (motif ancré, point échappé : `1.1` ne doit pas trouver `1.10`) ;
   - chaque story du périmètre en `in-review` dans `{tickets} status {initiative}` ;
   - la note en `implemente`, l'arbre propre ;
   - puis rejoue la **vérification rapide complète**. Si elle est rouge, renvoie la fin de la sortie au même agent ; après deux échecs, `AskUserQuestion`.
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
   - rejoue la vérification rapide complète, puis la vérification lourde utile à l'epic, puis `git status --porcelain` ;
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

- **Après l'implémentation :** les stories et leurs commits ; la vérification rejouée (code retour, nombre de tests) ; les décisions et les écarts à la conception ; les arrêts humains ajoutés ; les risques.
- **Résumé d'epic :** les findings par sévérité, chacun corrigé, reporté (et pourquoi) ou rejeté ; chaque HIGH ou MEDIUM rejeté, nommé avec sa réfutation ; la vérification finale ; les statuts passés par `mark` ; le registre des arrêts humains ; la suite.
