# K3 — sonde du nouveau Material (2026-12-24, 08:46 → 09:42)

**Verdict : A. Migrer zcrud maintenant, en version majeure, en forkant les sept paquets tiers en retard plutôt qu'en s'appuyant sur un pont.** Le pont reste utile chez les hôtes, pour leurs propres paquets en retard.

Banc : `/home/zakarius/DEV/zcrud-worktrees/flutter350`, laissé migré, forks branchés. Aucun commit. Témoin d'avant : `banc-avant/`. Tous les chemins sans racine sont sous ce dossier.

## 1. Paquets tiers de notre graphe

Relevé de pub.dev (`tiers.py`, `tiers.txt` : zcrud et les quatre hôtes).

| Paquet | Dernière | `material_ui` ? | Perd sans pont | Fork par `dart fix` |
|---|---|---|---|---|
| flutter_quill | 11.6.0 | non ; PR #2800 ouverte le 23/12, non fusionnée | thème, localisations : dialogues et menu de sélection lèvent | 94 correctifs, 0 erreur, + 1 import de langue à la main |
| flutter_colorpicker | 1.1.0 (2024) | non | thème, `Material` | 5, 0 erreur |
| awesome_select (notre fork) | 6.1.0 | non | thème ; ouverture lève | 12 + 3 `export` à la main |
| intl_phone_number_input | 0.7.6 | non (#496, #500) | lève dès l'affichage ; `InputDecoration` incompatible à la compilation | 6, 0 erreur |
| get | 4.7.3 | migré dans `master` (5.0 rc), non publié | `GetMaterialApp` refuse le nouveau `ThemeData` | 26, 0 erreur |
| reorderable_grid_view | 2.2.8 | non (préversion non plus) | l'aperçu de glissement n'offre que l'ancien `Material` | 9, 0 erreur |
| flutter_math_fork | 0.7.4 | non | thème | 23, 0 erreur |
| flutter_map | 8.4.0 | non (#2258) | attribution seule ; 0 pixel d'écart sur nos écrans | inutile |
| graphite, confetti, dotted_border, form_builder_validators, google_maps_flutter, super_drag_and_drop | — | non | aucun `Theme.of`, `InkWell` ni dialogue dans leur code (comptage par motif) | inutile |
| Syncfusion 36.1.30, pinput 7, printing 6, flutter_riverpod 3.5, image_cropper | — | **oui** | — | — |

## 2. Le pont

Sonde : 16 scènes (markdown, html, select, géo, téléphone, champ natif ; barre, menus, dialogues, sélection) × clair/sombre × gauche-droite/droite-gauche, en français, avec un thème chargé (décoration, boutons, sélection, dialogue, `ZcrudTheme`). 64 images comparées pixel à pixel à l'état d'avant.

| Montage | Images identiques | Images qui lèvent |
|---|---|---|
| migré, aucun pont | 12 | 36 |
| `MaterialUiCompatibilityBridge` (officiel) à la racine | 6 | 8 (téléphone) |
| notre pont complet, à la racine | 56 | 0 |
| notre pont, seulement autour des champs | 28 | 32 (dialogues sans localisations) |
| autour des champs + anciens délégués à la racine | 48 | 0 |
| **forks, aucun pont** | **36** | **0** |

- Sans pont, l'icône de barre Quill en sombre tombe à un contraste de **1,04** (3,03 avant).
- Avec les forks, les 28 images différentes sont des dialogues. L'écart est le **voile** : `material_ui` passe de 54 % à 32 % d'opacité (≤ 0,003 % des pixels non expliqués). `dialogTheme.barrierColor` devrait rendre l'ancien voile : non essayé.

**Pont complet** (`pont/gen.py`, 43 thèmes de composants produits champ par champ, dans les deux sens). Au banc : `packages/zcrud_core/lib/src/presentation/theme/z_pont_material.dart` et `z_theme_{ancien,nouveau}.dart`.

- **Transmet** : couleurs, typographie, luminosité, thèmes de composants, curseur et sélection, localisations (arabe vérifié), direction forcée (le pont officiel la perd).
- **`ThemeExtension`** : une classe peut étendre la nouvelle et implémenter l'ancienne. Appliqué à `ZcrudTheme` (3 lignes) : lu des deux côtés, 0 pixel d'écart chez un hôte ancien. Une extension non doublée est perdue.
- **Perd** : formes personnalisées de `Slider`, `InputBorder` et `splashFactory` maison ; `Scaffold` et `ScaffoldMessenger` anciens (absents) ; **l'encre des `InkWell`** si le pont n'est qu'à la racine (0 pixel changé contre 16 000 ; rétablie par un pont local).
- **Coût** : 92 µs par conversion (JIT), 0 reconstruction à l'ouverture du clavier. Web : +5,5 % compressé sans forks (2 464 907 → 2 599 943 octets), +0,7 % avec forks (2 481 505).

## 3. Migration à blanc

1. `dart fix` : 1027 correctifs, 1022 fichiers, 2 min 40. Syncfusion 36.1.30 et pinput 7 résolvent.
2. Analyse : **22 erreurs** : 17 dans `example` (`GlobalMaterialLocalizations` ambigu), 4 dans `zcrud_get`, 1 dans `zcrud_intl`. Après forks et retouches : **0 erreur, 0 avertissement** sur `packages example tool scripts`.
3. Suites (`zcrud_generator` exclu) :

| Passe | Verts | Rouges |
|---|---|---|
| sans pont ni fork | 15 619 | 316, dont 26 de mes propres sondes |
| **avec forks** | **15 754** | **55** |

Les 55 (`rouges-forks2.txt`) :

| Cause | Nombre | À faire |
|---|---|---|
| arbres figés | 38 | regeler. Écart mesuré sur une page simple : 8 nœuds, `_FadeForwardsSnapshot` et `SnapshotWidget` × 4 ; les 38 n'ont pas été comparés un à un |
| gardes de dépendances et d'imports | 14 | autoriser `material_ui`, interdire l'ancien |
| `example`, surface de test de 3600×22500 px | 2 | l'instantané de transition ne tient pas ; réduire la surface |
| tripwire `z_edition_discard_drag_test` | 1 | la feuille respecte désormais `PopScope` : **retirer notre compensation** après examen |

`zcrud_list` (205) et `zcrud_get` sont entièrement verts. Les gardes de `zcrud_chat` et `zcrud_session` interdisent déjà les deux Material au banc ; elles restent vertes. `example` se construit en web ; graphe acyclique.

## 4. Chez les hôtes

**Hôte resté sur l'ancien `MaterialApp`** : sans rien faire, nos champs natifs lèvent. Avec `ZPontNouveauMaterial` au `builder`, le rendu est bon, mais nos `ScaffoldMessenger.showSnackBar` **lèvent** sous un ancien `Scaffold` et l'encre disparaît. Dépannage seulement : un hôte non migré reste sur zcrud 3.x.

**Hôte migré** : `dart fix`, délégués de `material_ui`, forks en `dependency_overrides`, extensions, puis pont à la racine pour ses paquets restants. Erreurs d'analyse **neuves** sur des copies (supprimées depuis), zcrud laissé à la version de l'hôte :

| Hôte | Racine | Neuves | Où |
|---|---|---|---|
| lex_douane | `MaterialApp.router`, go_router 18 | 5 sites | délégués d'un test, `intl_phone_field`, `flutter_markdown`, un `ChipThemeData` ; n'a pas GetX |
| dodlp-otr | `GetMaterialApp.router` | 10 | 5 `TextTheme` (google_fonts 7), délégués, un `FloatingActionButtonLocation` |
| dlcfti-otr | `GetMaterialApp` | 11 | dont 4 dues à flutter_form_builder 9 → 11 |
| iffd | `GetMaterialApp.router`, `IFFDTokens` en extension | non mesuré | 112 paquets absents du cache |

- **GetX** : fork de 4.7.3, ou `MaterialApp` neuf avec `navigatorKey: Get.key` et `GetObserver()` : `Get.to`, `Get.dialog` et `Get.snackbar` y marchent (test).
- **Sans version `material_ui`**, à couvrir par le pont : firebase_ui_* (dodlp, dlcfti), flutter_html et html_editor_enhanced (dodlp, iffd, dlcfti), table_calendar (préversion 4.0), toastification, country_picker, color_picker_field, drag_and_drop_lists… Liste par hôte : `python3 hotes.py`.
- **Ont une version migrée** : auto_route 11.2, flutter_form_builder 11, flutter_slidable 5, google_fonts 9, cached_network_image 4, flex_color_picker 4, chewie 1.18.

## 5. Effort, risques, attente

**Reste pour zcrud** : publier 7 forks ; regeler 38 arbres, adapter 14 gardes, 3 cas à la main ; décider du voile ; retirer le pont local de `ZPdfPreview` ; dartdoc, recette de consommation, handoff, majeure. Aucun obstacle technique restant. Cette sonde a pris moins d'une heure.

**Risques** : entretien des forks (les abandonner dès que l'amont publie) ; `dependency_overrides` obligatoires chez les hôtes ; Flutter ≥ 3.47 exigé ; tous les écrans d'un hôte basculent ensemble. **Réversible** : la 3.x reste consommable, et le retour est un remplacement d'imports.

**Attendre coûte** : Syncfusion bloqué en 35.1.43, pinput en 6 ; les hôtes qui migrent perdent `ZcrudTheme` et l'encre de nos champs ; lex a déjà huit paquets passés au nouveau Material sous une racine ancienne. Aucune date de retrait officielle ; K1 en déduisait novembre 2027 au plus tôt.

## 6. Non établi

- Aucun rendu sur appareil ni build Android ou iOS ; polices de test, plateforme Android simulée.
- `GetMaterialApp.router` avec le fork : compile chez dodlp, jamais exécuté. Aucun hôte lancé, aucun hôte compilé avec le zcrud migré.
- iffd.
- Droite-à-gauche par direction forcée ; localisations arabes vérifiées à part. Défaut antérieur : `Localizations.override` rend l'éditeur gauche-droite sous une direction forcée.
- `melos run verify` (interdit) et `zcrud_generator` non rejoués.
- La PR #2800 n'a pas été exécutée (code d'un tiers).

**Défaut voisin, antérieur** : les dialogues Quill (lien, couleur, recherche) lèvent si l'hôte n'ajoute pas `FlutterQuillLocalizations.delegate` à son application.

## 7. État laissé

Banc : 1029 fichiers suivis modifiés, 3 fichiers neufs dans `zcrud_core`, chemins **absolus** vers `forks/` dans `pubspec.yaml` et `example/pubspec.yaml` (à remplacer par des dépendances git). `grep -rn MUTATION-R3 packages` : 0. Sondes rejouables : `sonde/*.sh`, `suites.sh`. À jeter quand vous voudrez : `banc-avant/`.
