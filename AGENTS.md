# AGENTS.md

Consignes pour Codex et les agents qui travaillent dans ce dépôt.

## Projet et langue

**zcrud** est un monorepo Flutter/Melos de packages CRUD réutilisables. Un même schéma de champs (`ZFieldSpec`) alimente les formulaires (`DynamicEdition`) et les listes (`DynamicList`). Le projet comprend également Markdown riche, flashcards/SRS, mindmaps et champs spécialisés.

Objectif produit prioritaire : éliminer le rafraîchissement global du formulaire à chaque frappe ; les rebuilds doivent être réactifs et granulaires.

- Communiquer et documenter en français.
- Préserver les changements non liés déjà présents dans l’arbre de travail.
- Ne jamais pousser, créer une PR, ni effectuer une opération destructive sans demande explicite.
- Commits et PR : aucune ligne d’attribution à un outil d’IA (ni `Co-Authored-By`, ni `Claude-Session`, ni mention de Claude, d’Anthropic ou de Codex) ; le travail appartient au product owner.

## Architecture non négociable

Architecture hexagonale : `domain` / `data` / `presentation`, avec une dépendance acyclique.

Socle historique ci-dessous ; le dépôt compte davantage de paquets (`ls packages/`).
```text
zcrud_core         domaine, édition, ports, ZFieldSpec, l10n, ZcrudScope
zcrud_annotations  annotations du générateur
zcrud_generator    build_runner : sérialisation, specs et registre
zcrud_markdown     Quill, ZCodec et embeds
zcrud_list         liste Syncfusion via ZListRenderer
zcrud_mindmap      mindmaps
zcrud_flashcard    flashcards et SRS
zcrud_firestore    adaptateurs Firestore/Hive
zcrud_geo          géographie
zcrud_intl         téléphone, pays et devise
zcrud_export       PDF/Excel
zcrud_riverpod     binding Riverpod optionnel
zcrud_get          binding GetX/get_it optionnel
zcrud_provider     binding provider optionnel
```

- `zcrud_core` ne dépend d’aucun autre package zcrud, ni de Firebase, Syncfusion, Quill, Maps ou d’un gestionnaire d’état.
- Tout satellite peut dépendre de `zcrud_core`, jamais l’inverse.
- L’API publique d’un package est son barrel `lib/<package>.dart`; l’implémentation est sous `lib/src/{domain,data,presentation}`.
- Source de vérité détaillée : `_bmad-output/initiative-zcrud/architecture-zcrud-2026-07-09/architecture-zcrud-2026-07-09.md` (AD-1 à AD-16).

## Invariants de code essentiels

### Réactivité et Flutter

- Le cœur utilise uniquement Flutter : `ZFormController` est un `ChangeNotifier`/`Listenable` avec une `ValueListenable` par champ.
- Un widget de champ n’écoute que sa propre tranche avec `ValueListenableBuilder` ou `ListenableBuilder`.
- Ne jamais utiliser Riverpod, GetX ou provider dans `zcrud_core`; les intégrations vivent exclusivement dans leurs packages de binding.
- Ne jamais faire de `setState` à l’échelle d’un formulaire, recréer un `TextEditingController` au rebuild, construire les champs dans une closure de `build()`, ni réinjecter une valeur qui détruit sélection/focus.
- Utiliser un controller stable, `ValueKey(field.name)`, des validateurs mémoïsés, `AutovalidateMode.onUserInteraction` par champ et une place stable pour les champs conditionnels.
- Pour l’accessibilité : `Semantics` explicites, cibles d’au moins 48 dp et variantes directionnelles RTL (`EdgeInsetsDirectional`, `AlignmentDirectional`, `PositionedDirectional`, `TextAlign.start/end`).

### Modèles, sérialisation et données

- Le codegen `@ZcrudModel` / `@ZcrudField` produit `toMap`, `fromMap`, `copyWith`, `ZFieldSpec[]` et l’enregistrement au registre. Le modèle est la source de vérité.
- `reflectable` est interdit dans le moteur (seul `ReflectableCodec` DODLP est une exception). Ne pas imposer `freezed`.
- Persistance : clés snake_case, valeurs d’enum camelCase, `@JsonKey(unknownEnumValue:)` pour tout enum public.
- Toute désérialisation est défensive : donnée manquante ou corrompue ne doit jamais invalider le parent. Évolution additive seulement.
- L’extensibilité est additive : `ZExtension?` versionnée, `extra: Map<String,dynamic>`, et `ZTypeRegistry`/`ZSourceRegistry`; ne pas recourir à l’héritage sérialisé, `sealed` inter-package ou aux generics pour sérialiser.
- Les repositories retournent `Either<ZFailure, T>` (`Unit` pour void); les flux restent des `Stream<List<T>>` nus.
- Aucun type Firebase/Hive ne fuit dans le domaine. Utiliser les ports neutres (`ZRepository`, `ZLocalStore`, `ZRemoteStore`, `ZAcl`, `DataRequest`).
- Offline-first : local source de vérité, merge LWW sur `updatedAt`, soft-delete via `ZSyncMeta`, et voie SRS unique `reviewCard() → ZSrsScheduler.apply`.

### UI, dépendances et conventions

- Rich text : Delta interne Quill et `ZCodec` sélectionné par l’application; controller isolé.
- Liste : `SfDataGrid` est l’implémentation par défaut dans `zcrud_list`, derrière l’abstraction `ZListRenderer` du core.
- Préfixer les types publics par `Z`; fichiers Dart en snake_case; identifiants en `String` opaque; dates ISO-8601.
- Préférer `const` pour les widgets immuables et `ListView.builder` aux listes de `children` matérialisées.
- Aucune couleur ou style codé en dur dans les packages : injecter thème via `ZcrudScope`/`ThemeExtension`, avec repli `Theme.of(context)`.
- Aucun secret, clé Maps, endpoint privé ou `badCertificateCallback => true` dans les packages.

## Code généré et vérifications

Les fichiers générés sous `packages/*/lib/` sont suivis par Git : les consommateurs utilisent les packages comme dépendances Git et ne régénèrent pas nécessairement le code.

Après toute modification d’annotation, de modèle ou de générateur, exécuter puis inclure les fichiers générés concernés :

```bash
dart run melos run generate
dart run melos run analyze
cd packages/<pkg> && flutter test --no-pub   # package par package : `melos run test` se fige
```

`flutter test` se lance depuis le dossier du package, jamais depuis la racine (des gardes lisent des sources par chemin relatif). La vérification verte avant une story terminée est : codegen OK, analyse RC=0, tests RC=0. Une modification de documentation seule requiert au minimum `git diff --check`; toute autre modification localisée requiert les contrôles ciblés du package concerné. Indiquer explicitement les contrôles non rejoués. Une story ne peut toutefois être terminée sans les trois gates complètes.

Ne jamais modifier un `*.g.dart` manuellement. Les `*.g.dart` / `*.freezed.dart` sous `packages/*/lib/` doivent être committés lorsqu’ils sont régénérés; ne pas inclure les lockfiles (racine, `example/`, `tool/compat_check/`).

## Workflow BMAD

BMAD 7 utilise les skills de `.agents/skills/` et la configuration `_bmad/config.toml`. L’initiative active est `initiative-zcrud`. Les fichiers `tickets/tickets.toml` définissent les entrées et leurs dépendances. Le statut de chaque story appartient à son plan `story-<slug>-plan.md` dans le dossier de tickets de son épopée. Le sprint v6 archivé reste en lecture seule. Consulter le tableau avec `uv run _bmad/method/scripts/tickets.py --project-root "$PWD" status _bmad-output/initiative-zcrud`. Utiliser les skills `bmad-*` disponibles dans l’environnement Codex et lire leur `SKILL.md` avant de les appliquer.

### Continuation autonome

Lorsqu’un agent BMAD propose explicitement la prochaine étape du cycle (par exemple architecture, création de story, implémentation, revue ou rétrospective), il consigne dans son résumé l’étape, son périmètre, ses prérequis et les preuves déjà vérifiées. Après une minute sans réponse, il poursuit automatiquement sans redemander confirmation si la session peut rester active et attendre. Sinon, il reprend cette étape au prochain tour utilisateur, sans redemander l’autorisation déjà donnée.

- Cette règle vaut pour la planification (brief → PRD → architecture → epics → readiness) comme pour l’implémentation par `build-epic` (cadrage → implémentation → revue → clôture → epic suivant). Une question d’arbitrage remontée par le sous-agent attend toujours la réponse explicite du product owner.
- Elle ne confère pas d’autorisation supplémentaire : arrêter et demander une décision si l’étape exige un choix produit non résolu, une nouvelle autorité, une coordination externe, une action destructive ou une publication.
- Vérifier l’état réel sur disque avant toute reprise (diff Git, statut de la story et contrôles applicables); ne pas reprendre sur la seule foi d’un rapport antérieur.
- N’enchaîner que si l’artefact et la story satisfont la transition BMAD attendue; sinon signaler l’écart et le résoudre avant de poursuivre.

### Implémentation des épopées : `build-epic`

Les épopées s’implémentent **epic par epic** selon le skill projet `build-epic`, défini dans `.claude/skills/build-epic/` : lire `SKILL.md` et `projet.md` (vérifications, invariants, arrêts humains, git) avant d’en appliquer une phase. En résumé :

1. Un sous-agent cadre l’epic en une page ; il ne remonte au product owner que les questions à arbitrer et, sans question, enchaîne sur l’implémentation.
2. Le même sous-agent implémente tout l’epic, un commit par story.
3. Un relecteur neuf lit le diff complet face au texte des stories (HIGH et MEDIUM, gardes clés vérifiés par mutation) ; revue renforcée multi-lentilles sur les déclencheurs de `projet.md` ou sur demande.
4. Clôture : vérification rapide complète et lourde, une seule fois, puis stories à `done` par `tickets.py mark`.

- Le pilote orchestre, contrôle l’état réel (Git, `tickets.py status`, vérifications rejouées) et ne lit pas le code. Tout rapport d’agent est une piste, pas une preuve.
- Un seul sous-agent écrit à la fois par répertoire de travail. Deux épopées aux paquets disjoints peuvent avancer en parallèle, sur accord du product owner, chacune dans son `git worktree` hors du dépôt (`projet.md`, section Git).
- Pour un lot court hors arbre de tickets : mode léger de `projet.md` (relecteur neuf sur le diff complet, avec mutations).
- Statuts de story uniquement par `tickets.py mark` : `in-progress` → `in-review` (story commitée) → `done` (après la revue de l’epic). Aucun saut.
- Corriger les HIGH avant `done` ; corriger les MEDIUM par défaut ou les justifier dans `build-epic-<N>/revue.md`.
- Contrôler périodiquement tout agent attendu : après environ 15 minutes sans sortie ni build ou test en cours, considérer la tâche comme bloquée, vérifier l’état réel, puis relancer un agent du même rôle.
- Après chaque phase, fournir un résumé concis : stories et commits, vérifications réellement rejouées, findings et transitions de statut.

Artefacts principaux :

- PRD : `_bmad-output/initiative-zcrud/prd-zcrud-2026-07-09/prd-zcrud-2026-07-09.md`
- Architecture : `_bmad-output/initiative-zcrud/architecture-zcrud-2026-07-09/architecture-zcrud-2026-07-09.md`
- Initiative : `_bmad-output/initiative-zcrud/initiative-zcrud.md`
- Index des épopées : `_bmad-output/initiative-zcrud/tickets/tickets.toml`
- Plans et revues : `_bmad-output/initiative-zcrud/tickets/epic-*/tickets/` et `_bmad-output/initiative-zcrud/revues/`
- [Suivi à la v3.61.0](_bmad-output/initiative-zcrud/suivi-v3.61.0.md)

## Contrôle final avant livraison

Avant de livrer un changement : examiner le diff, vérifier que les invariants ci-dessus restent respectés et exécuter le gate requis : `git diff --check` pour la documentation seule, contrôles ciblés pour une modification localisée, et codegen + analyse + tests pour une story terminée. Préciser les commandes réellement exécutées et signaler tout contrôle non effectué. Ne pas attribuer une vérification à un agent sans l’avoir confirmée localement.
