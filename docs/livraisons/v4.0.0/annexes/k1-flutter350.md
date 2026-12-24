# K1 — passage à Flutter 3.50 (2026-12-24)

Worktree `/home/zakarius/DEV/zcrud-worktrees/flutter350`, branche `lot/flutter-350`, Flutter 3.50.4 / Dart 3.14.4. Aucun commit. Journaux : `logs/` de ce dossier.

## 1. À lire d'abord

1. **zcrud est vert sous 3.50 sans aucun changement**, puis vert de nouveau après les montées. Aucun code Dart de production ni de test modifié, aucune attente de test changée.
2. **Aucun des quatre hôtes ne pourra construire son APK sous 3.50 en l'état.** Leurs AGP, Gradle et Kotlin sont sous les seuils d'ERREUR du SDK (§ 6). Le Flutter global étant déjà en 3.50.4, c'est immédiat.
3. `package:flutter/material.dart` est officiellement déprécié : 989 constats `info` à l'analyse. Ils ne font pas échouer `melos run analyze`, mais ils noient les autres.

## 2. Sous 3.50, avant toute montée

| Contrôle | Résultat |
|---|---|
| `melos run generate` | RC=0, aucun `.g.dart` modifié |
| `melos run analyze` | RC=0 ; 0 erreur, 0 avertissement, 1227 infos |
| 43 suites (`packages/*`, `example`, `reserved_keys_gate`) | RC=0, 15856 tests verts |
| `zcrud_generator`, `dart test`, analyzer 13.3 | 214 verts |
| `zcrud_generator`, `flutter test` | 139 verts, **75 rouges** |

## 3. Montées

| Dépendance | Avant | Après | Où | Pour un hôte |
|---|---|---|---|---|
| analyzer | 13.3.0 | 14.8.0 | racine `^14.8.0` | rien : dépendance de script |
| build | 4.0.11 | 5.0.0 | résolu ; fourchette du générateur inchangée | rien |
| source_gen | 4.2.4 | 4.3.1 | idem | rien |
| build_runner | 2.16.1 | 2.17.2 | `^2.17.2`, 6 paquets | rien : développement |
| build_test | 3.5.20 | 3.5.24 | `^3.5.24` | rien |
| test | 1.32.0 (contrainte `^1.31.1`) | 1.32.0 | `^1.32.0`, 8 paquets | rien |

`latlong2` (0.10.1) et `flutter_map` (8.4.0) étaient déjà à leur dernière version.

**La fourchette du générateur reste `analyzer >=13.3.0 <15.0.0`, `build >=4.0.11 <6.0.0`, `source_gen ^4.2.4`.** Le workspace en résout le haut. Relever le bas n'apporterait rien et fermerait la porte à `reflectable_builder` : sa dernière version, 1.2.3, exige analyzer `^13` et build `^4`. DLCFTI utilise `reflectable` ; `reflectable_builder` n'est pas dans son verrou actuel, mais il lui faudrait pour régénérer ce code. Les deux bouts sont éprouvés aujourd'hui sous Dart 3.14.

### Ce qui reste bloqué

| Bloqué | Dernière | Par qui (journal `logs/essai-*.log`) | Levée |
|---|---|---|---|
| test 1.33 et plus | 1.34.0 | `flutter_test` 3.50 épingle `test_api` 0.7.14 | un prochain Flutter |
| geolocator 14.2 | 14.2.0 | `file_picker` 10 retient `win32` 5 | retirer `html_editor_enhanced`. Notre `^14.0.2` laisse déjà un hôte sans ces paquets prendre 14.2 |
| file_picker 11 | 11.0.3 | `html_editor_enhanced` 2.7.1 (`^10.2.0`) | idem |
| file_picker 13 | 13.6.3 | le même, ET `super_drag_and_drop` 0.9.1 | les deux |
| super_drag_and_drop 0.10 | 0.10.0-dev.2 | préversion seulement (août 2026). Elle résout seule, mais ne débloque rien seule, et son code natif échappe à nos suites | version stable, ou avec le retrait de l'éditeur |
| html 0.15.8 | 0.15.8 | `flutter_html` 3.0.0, ne compile plus avec 0.15.7 (constat D1, non rejoué) | remplacer `flutter_html` |
| Syncfusion 36, pinput 7 | 36.1.30, 7.0.0 | passés à `material_ui` | migration Material, § 7 |

Flutter 3.50 ne débloque donc que la chaîne de génération. **Preuve au solveur** : `html_editor_enhanced` retiré et `super_drag_and_drop` 0.10.0-dev.2 mis, file_picker 13.6.3, geolocator 14.2.0 et win32 6.4.0 résolvent tous.

## 4. Planchers

- **Paquets livrés : `sdk: ^3.13.0` gardé**, et aucun plancher Flutter 3.50. Aucune dépendance de production n'exige Dart 3.14 (analyzer 14.8 demande `^3.13.0`, le plus haut du lot) et aucun code n'en utilise.
- **Racine du workspace : `sdk: ^3.14.0`, `flutter: ">=3.50.0"`.** Développer zcrud exige désormais 3.50, à cause de `test ^1.32.0`. Aucun hôte ne consomme la racine.
- **Formatage** : `dart format` rend la même liste de fichiers en langage 3.13 et 3.14. À savoir : 1898 fichiers sur 2498 ne sont pas au format de l'outil, avant comme après. Rien n'a été reformaté.

## 5. Générateur et boucle de vérification

3.50 ne répare pas `flutter test` sur `zcrud_generator` (75 rouges). `dart test` passe, en 9 min environ. Changement proposé pour `CLAUDE.md` et `.claude/skills/build-epic/projet.md`, hors de mes chemins :

```bash
cd packages; for p in */; do p=${p%/}; [ -d "$p/test" ] || continue
  if [ "$p" = zcrud_generator ]; then (cd "$p" && dart test 2>&1 | tail -1)   # après `melos run generate`
  else (cd "$p" && flutter test --no-pub -r compact 2>&1 | tail -1); fi; done
```

et remplacer « rouge attendu » par « 214 verts attendus sous `dart test` ». `dart test` appelle pub.dev : il lui faut le réseau.

## 6. Ce que 3.50 impose aux hôtes

**Android : échec de construction** sous AGP 9.1.1, Gradle 9.3.1 ou Kotlin 2.4.10 (`DependencyVersionChecker` du SDK, et [guide officiel](https://docs.flutter.dev/release/breaking-changes/android-build-tool-minimum-versions)). Cibles conseillées : 9.3.1 / 9.5.0 / 2.4.20, Java 17.

| Hôte | AGP | Gradle | Kotlin | Autre |
|---|---|---|---|---|
| dodlp-otr | 8.11.1 | 8.14 | 2.2.20 | |
| iffd | 8.9.1 et 8.6.1 (deux `settings.gradle`) | 8.11.1 | 2.2.0 et 2.0.0 | |
| lex_douane | 8.11.1 | 8.14 | 2.2.20 | CI épinglée en 3.47.6 |
| dlcfti-otr | 7.1.2 | 7.4 | 1.8.21 | ancien `classpath`, `compileSdk 34`, `minSdk 23` : minSdk 24 exigé |

Lecture des fichiers seulement, aucun build tenté. Le passage à AGP 9 touche aussi les greffons natifs de chaque hôte : non évalué.

**Autres ruptures de 3.50, cherchées chez nous, sans occurrence** (`grep` dans `packages`, `example`, `tool`) : `ignoringSemantics`, `computeDryBaseline`, `getParagraphStyle`, `describeEnum`, `viewport-fit`, `dart:mirrors`, `Isolate.runSync`, césure `u00AD`. À chercher chez les hôtes.

- **`WidgetSpan` en droite à gauche** : l'ordre visuel suit désormais Unicode ([guide](https://docs.flutter.dev/release/breaking-changes/widgetspan-rtl-bidi-order)). Cinq fichiers de nos `lib` en posent (étiquette de champ, sélection, blocs de chat, LaTeX, tableaux) ; nos tests restent verts, aucun rendu réel en arabe n'a été regardé.
- **Dart 3.14** : pas de changement de langage. En **Dart 3.15**, une directive d'import n'acceptera plus qu'un seul `show` ou `hide` : à garder en tête.
- **zcrud lui-même n'impose pas 3.50** : un hôte resté en 3.47 peut toujours consommer les paquets, par contrainte. Non rejoué sous 3.47.

## 7. Préparer le nouveau Material

### Ce que dit Flutter

- **Déprécié** : `library material` porte `@Deprecated('Use package:material_ui/material_ui.dart instead…')` (`/home/zakarius/flutter/packages/flutter/lib/material.dart`). Les délégués Material et Cupertino de `flutter_localizations` aussi.
- **Calendrier** : gel le 7 avril 2026 ([annonce du gel](https://flutter.dev/blog/flutters-material-and-cupertino-code-freeze)), `material_ui` 1.0 en août, avec 3.47, dépréciation en 3.50, stable depuis le 9 novembre ([guide de migration](https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui)). **Aucune date de retrait n'est publiée**, seulement « une date future » ([annonce](https://flutter.dev/blog/decoupling-material-cupertino)).
- **Délai probable** : la politique générale accorde un an ou quatre versions stables, le plus long des deux ([politique](https://flutter.dev/blog/deprecation-lifetime-in-flutter)). Cela mène à **novembre 2027 au plus tôt**. C'est ma déduction, pas une annonce visant Material.
- **Outil** : `dart fix --apply --code=migrate_design_widgets`. Il change les imports ; les conflits avec `flutter_localizations` restent à la main.
- **Auteurs de paquets** : Flutter demande une **version majeure**.

### Deux `Theme` dans la même application

| Sens | Ce qui se passe |
|---|---|
| Hôte ancien, paquet migré | **aucun pont**. Thème clair par défaut sans erreur, localisations absentes, `Material` et `Scaffold` introuvables |
| Hôte migré, paquet ancien (zcrud aujourd'hui) | `MaterialUiCompatibilityBridge` transmet le thème, partiellement |

Le pont (`material_ui` 1.14.0, `lib/src/migration_utility.dart`) ne transmet que `platform`, `visualDensity`, `colorScheme`, `textTheme` et les localisations. Conséquences lues dans le code, non éprouvées à l'exécution :
- **`ZcrudTheme` posé en `ThemeExtension` est perdu**, sans erreur : repli sur `ZcrudTheme.fallback`. Le passer par `ZcrudScope.theme` fonctionne.
- Les thèmes de composants (`CardThemeData`, `InputDecorationTheme`…) sont perdus.
- Nos `InkWell`, `ListTile`, `TextField` posés sous un `Scaffold` migré échouent (« No Material widget found »), sauf `Material` ancien ajouté autour.

**Un hôte ne doit donc pas migrer avant zcrud, ni zcrud avant ses hôtes.** Il faut une majeure de zcrud et une bascule de chaque hôte au même moment.

### Inventaire chez nous

| | `packages/*/lib` | `packages/*/test` | `example` |
|---|---|---|---|
| Fichiers important Material | **210** sur 1025, 23 paquets | **731** sur 1385, 28 paquets | 48 |
| dont important aussi Cupertino | 0 | 4 | 0 |
| `Theme.of(` | 338 | 117 | 24 |
| `MaterialLocalizations.of(` | 16 | 2 | 0 |
| `Scaffold.of` / `ScaffoldMessenger.of` | 10 | 0 | 9 |
| Fichiers important `flutter_localizations` | 0 | 0 | 7 |

- Les plus touchés en `lib` : zcrud_study 55, zcrud_core 45, zcrud_chat_material 16, zcrud_session 15, zcrud_ui_kit 12.
- **`dart fix` à blanc** (`logs/fix-dryrun-material.log`) propose 945 corrections dans 941 fichiers, plus 29 `pubspec.yaml`. L'essentiel est donc mécanique ; le code résultant n'a été ni compilé ni testé.
- **À la main** : la contrainte dans les pubspecs, `ZcrudTheme` (seule `ThemeExtension`), et les gardes de pureté de zcrud_core, zcrud_chat, zcrud_session et zcrud_themes, qui citent `package:flutter/material.dart` en texte. Sans ajout de `material_ui`, **celles qui l'interdisent resteraient vertes sans plus rien interdire**.
- **Types Material dans nos signatures** (estimation par motif) : `ColorScheme` 17, `InputDecoration` 8, `ThemeData` 7, `TabController` 6, `TextTheme` 4, `FloatingActionButtonLocation` 3, `ButtonStyle` 2, `TimeOfDay` 1. C'est ce qui rend la rupture visible à la compilation chez l'hôte.

### Paquets tiers du graphe résolu

- **Déjà passés, et dans notre graphe** : flutter_riverpod 3.5.0, printing 6.0.0, image_cropper (interface et web).
- **Passés dans leur dernière version, retenus chez nous** : Syncfusion core, datagrid et chat 36, pinput 7, flex_color_picker 4, flex_seed_scheme 5.
- **Pas passés, avec du rendu** : flutter_quill 11.6 (62 fichiers), awesome_select (notre fork, 14), flutter_html, html_editor_enhanced, flutter_math_fork, flutter_map, intl_phone_number_input, get, reorderable_grid_view, graphite, form_builder_validators, flutter_colorpicker, dotted_border, confetti, numberpicker, google_maps_flutter.
- Au total, 46 paquets tiers importent encore l'ancien Material ou Cupertino ; beaucoup n'y prennent qu'un type.

**Le verrou est flutter_quill** : une fois zcrud migré, l'éditeur Markdown demandera le pont et un `Material` ancien autour de lui, ou un fork. À sonder en premier, avec awesome_select, que nous maîtrisons.

**Recommandation** : ne rien migrer dans ce lot. Ouvrir un chantier dédié, commençant par une sonde sur une copie : `dart fix`, `ZcrudTheme`, puis `zcrud_markdown` sous un hôte migré. Il débloquera Syncfusion 36 et pinput 7.

**Décision ouverte** : les 989 infos. Je n'ai pas neutralisé `deprecated_member_use`, qui signale aussi 87 autres usages dépréciés, dont `hasFlag` 33, `containsSemantics` 19 et `pipelineOwner` 12.

## 8. Vérification réelle après montées

| Contrôle | Résultat |
|---|---|
| `melos run generate` | RC=0, **aucun `.g.dart` modifié** par analyzer 14, build 5 et source_gen 4.3 |
| `melos run analyze` | RC=0, constats identiques à la ligne près à ceux d'avant les montées |
| 43 suites, `flutter test --no-pub -j 6` depuis chaque dossier | RC=0, **15856 tests verts** |
| `zcrud_generator`, `dart test`, analyzer 14.8 | RC=0, **214 verts** (645 s) |
| `gate_compat_resolution`, `graph_proof`, `gate_melos_divergence` | RC=0 ; acyclique, CORE OUT=0 |
| `gate_reserved_keys`, `gate_codegen`, `gate_codegen_distribution`, `gate_analyze_coverage`, `gate_reflectable`, `gate_consumption_recipe`, `verify_serialization` | RC=0 |
| `flutter build web` de `example` | RC=0 (compilé, pas ouvert) |

example 148 · zcrud_annotations 12 · zcrud_chat 1251 · zcrud_chat_firestore 20 · zcrud_chat_kernel 729 · zcrud_chat_markdown 67 · zcrud_chat_material 113 · zcrud_chat_study 101 · zcrud_chat_syncfusion 71 · zcrud_core 2960 · zcrud_dnd 33 · zcrud_document 335 · zcrud_exam 79 · zcrud_export 51 · zcrud_export_pdf 98 · zcrud_export_ui 34 · zcrud_field_extras 26 · zcrud_firestore 866 · zcrud_flashcard 685 · zcrud_geo 370 · zcrud_geo_location 22 · zcrud_get 154 · zcrud_html 25 · zcrud_intl 312 · zcrud_list 205 · zcrud_markdown 704 · zcrud_media 33 · zcrud_menu 80 · zcrud_mindmap 235 · zcrud_navigation 197 · zcrud_note 197 · zcrud_provider 10 · zcrud_reorder 34 · zcrud_responsive 128 · zcrud_riverpod 28 · zcrud_screen 477 · zcrud_select 184 · zcrud_session 841 · zcrud_study 2435 · zcrud_study_kernel 698 · zcrud_themes 138 · zcrud_ui_kit 422 · reserved_keys_gate 248

Rendu et géométrie : aucune attente de test modifiée. Le bas de la fenêtre du générateur ne se résout plus dans ce workspace (`build_runner` 2.17 exige analyzer 14.3) : le rejouer demandera une copie avec les anciennes contraintes de développement.

## 9. Non fait

- Aucun build Android ni iOS, aucun appareil, aucune capture d'écran.
- Aucun essai des hôtes sous 3.50 (résolution, analyse ou tests).
- `melos run verify` non joué (interdit par les règles communes) ; portes jouées une à une, § 8. `gate:secrets` et `gate:web` non jouées.
- `example`, `tool/*` déclarent encore `sdk: ^3.12.2` et parfois `flutter: ">=3.24.0"` : sans effet, leurs dépendances exigent plus. Non modifié.
- `--delete-conflicting-outputs` est toujours passé par le script `generate` ; `build_runner` l'ignore avec un avertissement.
- `pubspec.lock` et `example/pubspec.lock` avaient déjà bougé avant mon passage : à ne pas committer.

## 10. Fichiers modifiés

- `pubspec.yaml` racine ; `pubspec.yaml` de zcrud_annotations, zcrud_chat_kernel, zcrud_core, zcrud_document, zcrud_exam, zcrud_flashcard, zcrud_generator, zcrud_note, zcrud_study_kernel.
- `tool/compat_check/pubspec.yaml` (commentaire) et `README.md` (le tableau citait encore analyzer 8 et build 3).
- Aucun test ajouté, donc aucune mutation.

```
 M packages/zcrud_annotations/pubspec.yaml
 M packages/zcrud_chat_kernel/pubspec.yaml
 M packages/zcrud_core/pubspec.yaml
 M packages/zcrud_document/pubspec.yaml
 M packages/zcrud_exam/pubspec.yaml
 M packages/zcrud_flashcard/pubspec.yaml
 M packages/zcrud_generator/pubspec.yaml
 M packages/zcrud_note/pubspec.yaml
 M packages/zcrud_study_kernel/pubspec.yaml
 M pubspec.lock
 M pubspec.yaml
 M tool/compat_check/README.md
 M tool/compat_check/pubspec.yaml
?? example/pubspec.lock
```
