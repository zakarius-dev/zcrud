# Passage au nouveau Material : ce que chaque hôte doit faire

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

## Hôte passif : ce qui change à l'écran

- **Voile derrière dialogues et feuilles** : 54 % → 32 % (défaut de `material_ui`, gardé).
- **Feuille d'édition gardée** : si vous fournissez une confirmation d'abandon
  (`onConfirmDiscard`), glisser la feuille pose maintenant la question. Avant, le geste
  était coupé. Sans confirmation, il reste coupé. Touchés : `presentFormEdition` et
  `presentEdition(chrome:)` en mode feuille. Les feuilles de `ZCrudScreen` n'ont pas de garde
  d'abandon : inchangées. Avec `ZGetFormPresenter`, rien ne change.
- **Écran pliant** : une feuille ne retranche plus la marge de sécurité de l'autre moitié.
- **Dialogues Quill** (lien, couleur, recherche) : ils ne lèvent plus si
  `FlutterQuillLocalizations.delegate` manque.

## Hôte ayant contourné : ce qu'il faut RETIRER

| Contournement | Pourquoi | Vu chez |
|---|---|---|
| `dependency_overrides: device_info_plus` | notre copie de `super_native_extensions` accepte la 13. Un override plus bas retient `win32` 5 et entre en conflit avec `file_picker` 13 | dodlp-otr (`^11.2.0`), dlcfti-otr (`^9.0.2`), iffd (`^12.4.0`) |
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

zcrud ne fournit **aucun pont**. `material_ui` en propose un
(`MaterialUiCompatibilityBridge`), qui perd les thèmes de composants et les extensions. Un
pont complet existe hors du dépôt (`_orch/k3-material/pont/`) : demandez-le s'il vous manque.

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
  exécuté.
- **dlcfti-otr** — `get`, `intl_phone_number_input`, `video_thumbnail`, `flutter_math_fork` et
  `awesome_select` directs. Syncfusion 34 → 36, pinput 3 → 7. 11 erreurs, dont 4 dues à
  flutter_form_builder 9 → 11.
- **iffd** — `get`, `flutter_quill`, `flutter_colorpicker`, `reorderable_grid_view`,
  `flutter_math_fork` et `awesome_select` directs. **Point dur** : `flutter_quill_extensions`,
  déclaré, est resté sur l'ancien Material et n'est pas copié ici. Non mesuré.

## Android

`zcrud_dnd` et `zcrud_media` se construisent sous Gradle 9. Vérifié sur une application
d'essai (14 paquets zcrud, APK `arm64` debug et release, Gradle 9.3.1, AGP 9.1.1, Kotlin 2.4.20,
JDK 21), jamais lancée sur un appareil. iOS, macOS et Windows : non construits.
