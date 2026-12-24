# Configuration du projet (build-epic) : zcrud

Seul fichier propre au projet. L'orchestrateur et tous les sous-agents le lisent.
Les chemins sont relatifs à la racine du dépôt.

## Personnes et langue

- **Product owner :** l'utilisateur de la session (c'est à lui que l'orchestrateur pose les questions, toujours via `AskUserQuestion`).
- **Langue** des échanges, des notes et des commits : français.

## Arbre de tickets (BMAD 7)

- **Chantier :** `zcrud` (initiative `_bmad-output/initiative-zcrud/`) ; argument `/build-epic zcrud <N>`. Chaque prompt de sous-agent commence par `CHANTIER : zcrud`.
- **Lecture et statuts** par `uv run --no-cache _bmad/method/scripts/tickets.py --project-root . <status|find|mark|next> …` : `status initiative-zcrud` (épopées et stories), `find initiative-zcrud N.M` (texte d'une story : `description`, `verify`, `story_file`, `plan`), `mark initiative-zcrud N.M <statut>` (seule écriture d'un statut de story). La commande peut afficher une ligne `uv` avant le JSON. Le texte des stories fait foi ; on n'édite jamais un `tickets.toml`, une enveloppe ou une story.
- **Épopée** : `initiative-zcrud/tickets/epic-<slug>/epic-<slug>.md` (son `status:` se pose à la main : `in-progress`, `done`) ; contraintes communes dans l'enveloppe `initiative-zcrud/initiative-zcrud.md`.
- **Architecture :** `initiative-zcrud/architecture-zcrud-2026-07-09/architecture-zcrud-2026-07-09.md` (AD-1 à AD-16) et les architectures de chantier voisines (`architecture-zcrud-*`), sections utiles seulement. **Règles du dépôt :** `CLAUDE.md`.
- **Artefacts d'epic :** note de cadrage `build-epic-<N>/build-epic-<N>.md` et journal `build-epic-<N>/revue.md` dans le dossier de l'épopée ; registre `initiative-zcrud/arrets-humains.md` ; reports `initiative-zcrud/deferred-work.md` (ajout seul).

## Périmètre

Toutes les stories de l'épopée dont le `state` n'est ni `done` ni `dropped`, dans l'ordre de `tickets.py status`, en respectant le graphe de dépendances (`after`). `build-epic` couvre le **code** des paquets (`packages/*`), des outils (`tool/*`, `scripts/*`) et de l'exemple.

**Juste taille :**
- **Épopée multi-stories de l'arbre de tickets** : `build-epic` complet.
- **CR d'application hôte** : son propre flux (`CLAUDE.md`, « Traitement d'un CR »), jamais `build-epic`.
- **Lot autonome court hors arbre de tickets** (1 à 3 commits, sans dépendance à une épopée : petit outil, correctif isolé, gate) : mode léger. Ni note de cadrage ni `tickets.toml` ; implémenter, puis passer le garde-fou qui compte : un **relecteur neuf sur le diff complet avec preuves par mutation** (`references/prompt-relecteur.md` ; `bmad-code-review` si le lot remplit un déclencheur de la revue renforcée), et la vérification rapide complète à RC=0 avant de committer.

## Vérification

Toujours **réellement exécutée**, RC=0 exigé. `flutter test` se lance **depuis le dossier du paquet** (`cd packages/<pkg> && flutter test --no-pub …`), jamais depuis la racine : des gardes lisent des sources par chemin relatif. `melos run test` se fige : ne pas l'utiliser.

Les suites Flutter d'un même répertoire de travail se lancent **l'une après l'autre** : `.dart_tool/package_config` est partagé par le workspace, et deux runs simultanés produisent des échecs de chargement qui n'appartiennent à personne. Seuls `dart run melos run analyze` et les tests d'un paquet peuvent tourner en même temps.

- **Ciblée** (après chaque story, en fin d'implémentation et après les corrections du correcteur, sur ce qui est touché) :
  - `dart run melos run generate` si une annotation `@ZcrudModel` / `@JsonSerializable` ou le générateur a changé ;
  - `dart analyze` dans chaque paquet touché ;
  - `flutter test --no-pub <fichiers ou dossiers de test touchés>` dans chaque paquet touché.
- **Rapide complète** (**une seule fois**, par l'orchestrateur à la clôture de la revue, jamais avant et après revue) :
  - `dart run melos run analyze` (dépôt entier : une régression inter-paquets ne se voit pas paquet par paquet) ;
  - `flutter test --no-pub` complet de chaque paquet touché, et de chaque paquet qui en dépend directement (inutile si la vérification lourde ci-dessous suit dans la même passe : elle les couvre) ;
  - `dart run melos run verify` (gates : codegen et distribution du code généré, secrets, `reflectable`, clés réservées, recette de consommation, déterminisme web, rétro-compatibilité de sérialisation).
- **Lourde** (une seule fois, à la clôture de la revue) : la suite de **tous** les paquets, des gardes inter-paquets vivant ailleurs que le code qu'elles surveillent. Avant, vérifier `/tmp` (`df -h /tmp` ; nettoyer les `flutter_tools.*` de plus d'une heure s'il est plein). Boucle :
  `cd packages; for p in */; do p=${p%/}; [ -d "$p/test" ] || continue; if [ "$p" = zcrud_generator ]; then (cd "$p" && dart test 2>&1 | tail -1); else (cd "$p" && flutter test --no-pub -r compact 2>&1 | tail -1); fi; done`
  `zcrud_generator` se vérifie par `dart test`, après `melos run generate` et avec le réseau (une dizaine de minutes, tout vert) ; sous `flutter test` il rougit pour une raison d'environnement (`Isolate.packageConfig`). Une suite qui passe de secondes à plusieurs minutes est un défaut même verte.
- **Arbre propre :** `git status --porcelain` vide, hors les `pubspec.lock` (racine, `example/`, `tool/compat_check/`) qui ne se committent pas.

## Revue renforcée

À proposer au PO avant la revue, à la place du relecteur unique, si l'epic : touche l'API publique ou le moteur d'édition de `zcrud_core` ; touche la (dé)sérialisation, la persistance ou le générateur ; touche trois paquets ou plus ; ou ajoute des gardes inter-paquets. Elle passe par `bmad-code-review` avec les lentilles utiles : conformité AD, tests porteurs (R3), a11y et RTL, l10n et thème, SM-1 et performance, isolation des dépendances, robustesse (AD-10), lecture adversariale, réalité du code (toute absence prouvée par un grep négatif).

## Invariants du produit

Le relecteur traite comme HIGH tout affaiblissement de l'un d'eux.

- **Dépendances (AD-1)** : `zcrud_core` ne dépend d'aucun autre paquet zcrud, ni de Firebase, Syncfusion, Quill, Maps ou d'un gestionnaire d'état ; un satellite dépend de `zcrud_core`, jamais l'inverse.
- **Réactivité (AD-2, SM-1)** : un champ n'écoute que sa tranche ; aucun `setState` à l'échelle du formulaire, aucun controller recréé au rebuild, aucune réinjection de valeur qui détruit sélection ou focus.
- **Sérialisation (AD-3, AD-10)** : désérialisation défensive (un champ absent ou corrompu n'invalide jamais le parent), évolution additive seulement, enums en camelCase avec `unknownEnumValue`, aucun `reflectable` dans le moteur.
- **Extensibilité (AD-19.1)** : tout type à `extra` concret filtre ses clés réservées par `zSanitizeExtra` / `zNormalizeExtra` avec un `_reservedKeys` qui consomme `ZSyncMeta.reservedKeys`.
- **Données (AD-5, AD-11)** : contrats repository en `Either<ZFailure, T>` ; aucun type Firestore ou Hive dans le domaine.
- **Interface (AD-13, FR-26)** : variantes directionnelles uniquement, `Semantics` explicites et cibles d'au moins 48 dp ; aucun libellé ni couleur codés en dur (hors fichiers de référence audités) ; `ListView.builder`.
- **Distribution** : les `*.g.dart` de `packages/*/lib/` sont régénérés et committés, jamais édités à la main ; aucun secret dans un paquet.
- **API publique** : un symbole exporté ne disparaît ni ne change de contrat sans que ses usages dans les autres paquets et ses gardes jumelles (`grep -rn "<Type>" packages/*/test`) suivent.
- **Dartdoc** : les `///` décrivent l'API pour le consommateur ; ni numéro de CR, ni historique, ni récit de traitement (ceux-ci vont en `//`, tests, CHANGELOG, handoff).
- **Preuve** : un test ajouté doit pouvoir rougir (discipline R3 : mutation du site de production, restauration par copie, `git diff` vide et grep du marqueur à 0) ; un test ne se modifie jamais pour passer. Une garde de source qui lit le disque porte `@TestOn('vm')`.

## Arrêts humains

Ce qui exige une action humaine : bump de version, tag, release ou handoff vers les applications hôtes ; publication du site ; secret ou clé à révoquer ou fournir ; compte externe ; décision marquée [ASSUMPTION]. Ils sont **groupés** : une séance tous les **2 à 3 epics** (ou plus tôt sur demande).

## Git

- Branche : la branche courante de la session.
- **Commits :** un par story (code, tests, code généré, note, plan), plus les commits de note, de corrections et de clôture décrits dans le skill. Ne jamais inclure les `pubspec.lock` ni les fichiers d'environnement.
- **Push :** aucun push sans consigne explicite du product owner ; les sous-agents ne poussent **jamais**. Aucune pull request sans consigne.
- **Un seul écrivain par répertoire de travail** (`.dart_tool/package_config` est partagé : deux écrivains s'y cassent mutuellement leurs tests). Par défaut, tout se fait dans le dépôt principal.
- **Parallélisme entre deux épopées :** sur accord du PO uniquement, quand elles touchent des **paquets disjoints** et qu'aucune des deux n'écrit dans `zcrud_core`. Chacune s'exécute dans son propre `git worktree`, sur sa propre branche, **hors du dépôt** (`../zcrud-worktrees/<slug>` : un worktree placé sous la racine serait parcouru par `gate:secrets` et `gate:analyze-coverage`). Un worktree neuf demande `flutter pub get` avant toute vérification. Avant la fusion sur la branche principale, rejouer une **vérification croisée** : la rapide complète, puis la lourde, sur l'arbre fusionné.
- Messages de commit : aucune ligne d'attribution à un outil d'IA (ni `Co-Authored-By`, ni `Claude-Session`, ni mention de Claude ou d'Anthropic). L'orchestrateur le rappelle dans chaque prompt de sous-agent.
