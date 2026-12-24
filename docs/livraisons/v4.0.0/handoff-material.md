# Passage au nouveau Material : ce que chaque hôte doit faire

Note de travail. Le guide qui fait foi est `docs/handoff-v4.0.0.md`.

Matière du handoff de la v4.0.0, à compléter par l'orchestrateur. Étiquette `v4.0.0`
supposée dans les blocs.

## En une phrase

zcrud se dessine désormais avec `package:material_ui`. Une application qui prend cette
version bascule **tous** ses écrans d'un coup ; sinon elle reste en 3.x.

## Tout hôte

1. Flutter ≥ 3.47 et Dart ≥ 3.13 (vérifié sous Flutter 3.50.4).
2. `material_ui: ^1.14.0` en dépendance, et `cupertino_ui: ^1.1.8` si l'application l'emploie.
3. `dart fix --apply --code=migrate_design_widgets`, puis relire le diff des `pubspec.yaml` :
   l'outil y ajoute des dépendances `any` étrangères à la migration (constaté ici sur
   trois paquets) et place les lignes au mauvais endroit.
   **N'enchaînez pas `--code=directives_ordering` sans relire** : l'outil a perdu ou
   déplacé des commentaires dans 10 de nos fichiers.
4. Délégués : `...GlobalMaterialLocalizations.delegates` de `material_ui` remplace les trois
   délégués de `flutter_localizations`. Garder les deux imports donne un nom ambigu.
5. Le bloc d'overrides ci-dessous, **limité à ce que votre graphe atteint**.
6. Syncfusion 36 et pinput 7 si vous les déclarez.

```yaml
dependency_overrides:
  awesome_select:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/awesome_select }
  flutter_colorpicker:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/flutter_colorpicker }
  flutter_math_fork:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/flutter_math_fork }
  flutter_quill:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/flutter_quill }
  get:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/get }
  intl_phone_number_input:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/intl_phone_number_input }
  irondash_engine_context:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/irondash_engine_context }
  reorderable_grid_view:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/reorderable_grid_view }
  super_native_extensions:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/super_native_extensions }
  video_thumbnail:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/video_thumbnail }
```

Un oubli échoue à `pub get`, avec le nom du paquet manquant. Ce bloc s'ajoute à celui des
paquets `zcrud_*`, à la même étiquette.

## `file_picker` 13 et `device_info_plus` 13 : un seul geste

Concerne tout hôte qui emploie `zcrud_media` (il exige `file_picker ^13.6.3`) ou
`syncfusion_flutter_pdfviewer` 36 (il exige `device_info_plus ^13.1.0`, donc `win32` 6, que
`file_picker` 8 à 11 refuse).

1. Retirez d'abord les paquets qui retiennent `file_picker` en 10 jusque dans leur dernière
   version : `html_editor_enhanced` 2.7.1 et `form_builder_file_picker` 5.1.0. Forcer la 13
   par un override fait passer `pub get`, mais ils ne compilent plus. Pour l'éditeur HTML,
   `zcrud_html` (`registerZHtmlFields`) fournit un champ natif, sans WebView.
2. Dans le même commit, écrivez `file_picker: ^13.6.3` partout où il est déclaré
   (`dependencies` **et** `dependency_overrides`), et supprimez les overrides
   `device_info_plus` et `win32`.

Résolutions jouées sur des `pubspec.yaml` jetables portant `zcrud_media` et `zcrud_dnd` :

| Essai | `pub get` | Compilation de `zcrud_media` |
|---|---|---|
| override `file_picker` 10 ou 8 gardé | réussit | **échoue** (jouée avec la 10) |
| override `device_info_plus` retiré, `file_picker` 10 ou 8 gardé, pdfviewer 36 | échoue | — |
| `file_picker` 13, override `device_info_plus` 11 gardé | échoue | — |
| les deux montés : 13.6.3 et 13.3.0, `win32` 6.4.0 | réussit | réussit |

Un `pub get` vert ne prouve donc rien tant qu'un override retient `file_picker`.

À reprendre dans votre code, de la 8, 9 ou 10 vers la 13 :

| Avant | Après |
|---|---|
| `FilePicker.platform.pickFiles(...)` | `FilePicker.pickFiles(...)` pour plusieurs fichiers, `FilePicker.pickFile(...)` pour un seul |
| `FilePickerResult?` et `.files`, `null` si l'on annule | `List<PlatformFile>`, vide si l'on annule ; `PlatformFile?` avec `pickFile` |
| `allowMultiple`, `withData`, `withReadStream`, `lockParentWindow` | supprimés |
| `file.bytes`, `file.size` | `await file.readAsBytes()`, `file.lengthSync()` ou `await file.length()` (`int?`) |
| `file.path` | `null` hors fichier local (web, contenu Android) ; `file.uri` est toujours là |
| `saveFile()` rend `String?` | rend `Uri?` ; `fileName` et `bytes` sont obligatoires |
| `FileType.image` ouvre les documents | ouvre la galerie ; `allowedExtensions` y est ignoré sur Android |

iOS 14 au minimum.

## Hôte passif : ce qui change à l'écran

- **Voile derrière dialogues et feuilles** : 54 % → 32 % (défaut de `material_ui`, gardé).
- **Feuille d'édition gardée** : si vous fournissez une confirmation d'abandon
  (`onConfirmDiscard`), glisser la feuille pose maintenant la question. Avant, le geste
  était coupé. Sans confirmation, il reste coupé. Touchés : `presentFormEdition` et
  `presentEdition(chrome:)` en mode feuille. Les feuilles de `ZCrudScreen` n'ont pas de garde
  d'abandon : inchangées. Avec `ZGetFormPresenter`, rien ne change.
- **Toute feuille de `material_ui` consulte `PopScope` au glissement**, les vôtres comme
  celles de `ZCrudScreen`. Avant, glisser fermait une feuille même sous `canPop: false`.
  Désormais elle revient en place et `onPopInvokedWithResult` reçoit `didPop: false`. Piège :
  une feuille à `canPop: false` dont le glissement était la seule sortie ne se ferme plus.
- **Indicateur d'onglets** : au moins 24 dp de large sous un `TabBar` primaire sans indicateur
  déclaré. Visible sous un libellé très court. Un indicateur à vous rend l'ancienne largeur.
- **Écran pliant** : une feuille ne retranche plus la marge de sécurité de l'autre moitié.
- **Dialogues Quill** (lien, couleur, recherche) : ils ne lèvent plus si
  `FlutterQuillLocalizations.delegate` manque.

## Hôte ayant contourné : ce qu'il faut RETIRER

| Contournement | Pourquoi | Vu chez |
|---|---|---|
| `dependency_overrides: device_info_plus`, **en montant `file_picker` dans le même geste** (section ci-dessus) | notre copie de `super_native_extensions` accepte la 13. Un override plus bas retient `win32` 5, que `file_picker` 13 refuse. Chez iffd, qui n'a pas `zcrud_dnd`, c'est `syncfusion_flutter_pdfviewer` 36 qui exige la 13 | dodlp-otr (`^11.2.0`), dlcfti-otr (`^9.0.2`), iffd (`^12.4.0`) |
| `awesome_select` en dépendance ou override git (amont ou `zakarius-dev`) | deux sources pour un même paquet : il faut l'override `third_party/awesome_select` | dodlp-otr, dlcfti-otr, iffd |
| `FlutterQuillLocalizations.delegate` posé pour éviter l'exception | devenu facultatif ; le garder est sans effet nuisible | dodlp-otr, iffd |
| `Theme`/`Directionality` ou pont local autour d'un champ Quill, téléphone ou `ZPdfPreview` | les copies lisent le même thème que l'application | à vérifier par chaque hôte |
| `barrierColor` à 32 % ou voile rétabli à 54 % | décision : on garde 32 % | à vérifier par chaque hôte |
| Présentateur maison qui coupe `enableDrag` sur une feuille `material_ui` | le glissement passe par `maybePop`, donc par `PopScope`. Annoncez-le par `ZGuardedSheetDrag` | à vérifier par chaque hôte |

**Tripwire conseillé** : un test qui glisse une feuille modifiée et attend la question. S'il
rougit, l'amont a régressé.

## `ThemeExtension`

`ZcrudTheme` étend la `ThemeExtension` de `material_ui` et elle seule. L'hériter aussi de
l'ancienne imposait d'importer l'ancien Material, déprécié, dans le code livré. Perdu : on ne
peut plus la poser dans un `ThemeData` de `package:flutter/material.dart`. Sans effet pour un
hôte migré, qui n'en a plus. Vos propres extensions passent par `dart fix`
(`lex_status_colors.dart`, `lex_brand_colors.dart`, `iffd_tokens.dart`).

## Vos paquets tiers restés sur l'ancien Material

Sans pont, beaucoup de ces widgets **lèvent à l'affichage** : page de connexion de
`firebase_ui_auth`, `autocomplete_textfield`, `expandable`, `table_calendar`. Un pont complet,
en deux fichiers à copier, est décrit dans `docs/pont-ancien-material/`. Le générateur de
thèmes et le pont inverse (application ancienne, widgets nouveaux) restent dans
`docs/livraisons/v4.0.0/pont-material/`.

`material_ui` propose le sien (`MaterialUiCompatibilityBridge`) : couleurs, typographie et
textes, mais ni thèmes de composants, ni `Material`.

## Par hôte

Déclarations relevées dans leurs `pubspec.yaml` le 2026-12-24. Les comptes d'erreurs viennent
de la sonde K3, faite sur des copies avec l'ancien zcrud : **aucun hôte n'a été compilé ni
lancé avec cette version**.

- **lex_douane** — a déjà `material_ui`. Déclare `flutter_math_fork` (application et `lex_ui`)
  et `flutter_quill` (dev, `lex_ui`) : overrides correspondants, dans le bloc **racine** du
  workspace. Syncfusion 35 → 36, pinput 6 → 7. `device_info_plus ^13.2.0` déjà bon.
  5 sites à reprendre.
- **dodlp-otr** — `get`, `flutter_quill`, `flutter_math_fork`, `intl_phone_number_input`,
  `video_thumbnail` et `super_clipboard` directs : ils passent tous aux copies. Syncfusion
  34 → 36, pinput 3 → 7. 10 erreurs à reprendre. `GetMaterialApp.router` compile, jamais
  exécuté. `file_picker` (`^10.3.3`, écrit deux fois) monte à 13 ; `html_editor_enhanced`,
  employé directement, est à retirer avant.
- **dlcfti-otr** — `get`, `intl_phone_number_input`, `video_thumbnail`, `flutter_math_fork` et
  `awesome_select` directs. Syncfusion 34 → 36, pinput 3 → 7. 11 erreurs, dont 4 dues à
  flutter_form_builder 9 → 11. `file_picker` (`^8.1.7`, écrit deux fois) monte à 13 ;
  `html_editor_enhanced`, employé directement, est à retirer avant.
- **iffd** — `get`, `flutter_quill`, `flutter_colorpicker`, `reorderable_grid_view`,
  `flutter_math_fork` et `awesome_select` directs. `file_picker` (`^10.3.8`) monte à 13.
  Dépendances à retirer : `flutter_quill_extensions`, dont le seul import est en commentaire
  (`quill_markdown_editor_wrapper.dart:8`), et `form_builder_file_picker`, jamais importé.
  **Point dur** : `html_editor_enhanced`, lui, sert encore (`html_editor_wrapper.dart`, monté
  par `rich_text_editor_screen.dart`) ; il faut le remplacer avant `file_picker` 13.

## Android

`zcrud_dnd` et `zcrud_media` se construisent sous Gradle 9. Vérifié sur une application
d'essai (14 paquets zcrud, APK `arm64` debug et release, Gradle 9.3.1, AGP 9.1.1, Kotlin 2.4.20,
JDK 21), jamais lancée sur un appareil. iOS, macOS et Windows : non construits.
