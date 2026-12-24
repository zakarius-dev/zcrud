# Rapport K4 — file_picker 13, geolocator 14.2

## git status --short
```
 M packages/zcrud_dnd/README.md
 M packages/zcrud_geo_location/pubspec.yaml
 M packages/zcrud_media/{README.md,pubspec.yaml}
 M packages/zcrud_media/lib/src/data/z_media_plugin_seams.dart
 M packages/zcrud_media/test/z_plugin_file_pick_seam_test.dart
 M pubspec.yaml
 M pubspec.lock            (non committé d'habitude)
?? example/pubspec.lock    (déjà non suivi au départ)
```

## À décider en premier : Android
Flutter 3.50 refuse Gradle < 9.3.1 et AGP < 9.1.1 (`DependencyVersionChecker.kt:90,99`). Or, sous Gradle 9 :
- `super_native_extensions` 0.9.1 et `irondash_engine_context` 0.5.5 appellent `project.exec` (`cargokit/gradle/plugin.gradle:60,65`), retiré. Mesuré : échec de `cargokitCargoBuildIrondash_engine_context_nativeDebug`. **zcrud_dnd ne se construit pas sur Android.**
- `video_thumbnail` 0.5.6 (dernière version) appelle `jcenter()` (`android/build.gradle:7,18`), retiré. **zcrud_media ne se construit pas non plus sur Android**, avec ou sans zcrud_dnd.
Les deux versions étaient déjà là avant le lot. La bêta 0.10 n'a plus ce script (hook Rust), mais demande rustup : non construite ici.

## 1. zcrud_dnd
Code, tests, pubspec identiques à HEAD (`super_drag_and_drop ^0.9.1`) : aucune capacité perdue, aucune rupture.
`desktop_drop` écarté : 0.9.2 exige `cross_file ^0.4`, incompatible avec `file_picker` (11 et 13) et `image_picker` ; 0.8.4 se résout mais n'a ni texte, ni HTML, ni URL, ni iOS, ni type pendant le survol.
Override `device_info_plus: ^13.3.0` posé à la racine. README : override à poser chez l'hôte, planchers de construction, limite Gradle 9.
Sûreté : getter `deviceInfo` identique entre 11.5.0 et 13.3.0 (diff vide), `AndroidDeviceInfo.version.sdkInt` présent. Précision : `deviceInfo` est lu sur TOUTES les plateformes, pas seulement Android, au départ d'un glissement par appui long ; zcrud_dnd (réception seule) ne le déclenche pas.
**Écart** : override NON posé dans `example/pubspec.yaml`. L'exemple n'emploie pas zcrud_dnd et résout déjà `win32` 6.4.0 ; l'override y ajouterait un greffon inutilisé.
**Preuve côté hôte** (application jetable, dnd + media + geo) : sans override la résolution échoue, avec elle passe ; `flutter build web` OK, ce qui compile `long_press_handler.dart` contre 13.3.0.

## 2. zcrud_media
`FilePicker.pickFile` / `pickFiles` selon `multiple`. Signatures publiques inchangées.
Web réparé : `AppFile.localPath` = adresse `blob:` (le port documente « Chemin/URI local »), `sizeBytes` = `lengthSync()`, sans lecture. `data:`, `content:`, `ph:` restent ignorés.
Limites :
- `file_picker_web` précharge par défaut les fichiers ≤ 2 Go pendant la sélection (`withData = true`). L'éviter demande `FilePickerWebOptions(withData: false)`, donc une dépendance `file_picker_web` et une entrée dans la liste fermée de `z_media_confinement_test.dart`. Non fait : je n'ai pas élargi la garde sans accord. Documenté au README.
- Une adresse `blob:` ne survit pas à la page. Un hôte qui lit `localPath` par `dart:io` ou le persiste doit en tenir compte.
- Pas d'essai avec un vrai sélecteur dans un navigateur : comportement prouvé sur greffon simulé et par lecture de `WebPlatformFile`.

### Mutations (z_media_plugin_seams.dart, sha256 d20863e1… avant et après, 0 résidu)
| Site muté | Rouge |
|---|---|
| `_readableLocation` → `file.path` | blob : attendu `[AppFile w.pdf]`, obtenu `[]` |
| `_readableLocation` → `?? file.uri.toString()` | attendu `['ok.txt']`, obtenu `['d.txt','p.heic','ok.txt']` |
| `lengthSync()` → `await length()` | attendu 0 lecture ; 4 tests rouges |
| `if (multiple)` → `if (!multiple)` | attendu `['a.pdf','b.pdf']`, obtenu `['a.pdf']` |
| `[?file]` → `const []` | attendu `[AppFile a.pdf]`, obtenu `[]` |
Le test existant a été réécrit pour l'API 13 (types supprimés) ; ses assertions sont conservées.

## 3. zcrud_geo_location
`geolocator ^14.2.0`, commentaire de borne à jour, aucun code touché.

## 4. Graphe
`win32` 6.4.0 seul, `win32_registry` 3.0.3, `file_picker` 13.6.3, `geolocator` 14.2.0, `device_info_plus` 13.3.0. `super_drag_and_drop` et `super_native_extensions` 0.9.1 RESTENT, par la voie retenue.

Retards et cause :
- montables par nous : `syncfusion_*` 35→36, `pinput` 6→7 (contraintes zcrud) ; `html` 0.15.8, `code_assets`, `objective_c`, `built_collection` (simple `pub upgrade`)
- SDK Flutter : `test`, `test_api`, `test_core`, `material_color_utilities`
- `cross_file` 0.4 : `file_picker`, `image_picker`, `file_selector` ; `bidi` : `pdf` ; `qr` : `barcode`
- `dbus`, `gsettings` : `geolocator_linux` ; `equatable` : `intl_phone_number_input`
- `flutter_keyboard_visibility_*` : `flutter_keyboard_visibility_temp_fork`

## Vérification
| Cible | Résultat |
|---|---|
| zcrud_dnd | analyze RC 0, 33 tests |
| zcrud_media | analyze RC 0 (5 infos), 40 tests |
| zcrud_geo_location | analyze RC 0, 22 tests |
| zcrud_core | 2960 tests |
| example | 0 erreur ni avertissement, 148 tests, build web RC 0 |
| `dart analyze packages` | 0 erreur ni avertissement hors `zcrud_generator/test`, puis « No issues » après génération |
| gates de `verify` | tous RC 0, lancés un par un (`melos run verify` non lancé, interdit) |
`gate_codegen` était rouge au premier passage : `.g.dart` de test de `zcrud_generator` absents du worktree (gitignorés). Générés, RC 0.
Android : échec décrit plus haut ; avant lui, `device_info_plus` 13, `geolocator_android`, `android_file_picker` et le Java de `super_native_extensions` ont compilé. Essai fait avec Gradle 9.3.1, AGP 9.1.0 et le contrôle de versions de Flutter désactivé, sur l'hôte jetable seulement.

## Non fait
- Linux : bibliothèques GTK 3 absentes. iOS, macOS, Windows : non essayés.
- Suites des autres paquets non rejouées.
- `docs/` hors périmètre : la recette de consommation et la fiche du site de zcrud_dnd doivent citer l'override et la limite Gradle 9.
- CHANGELOG et versions : non touchés.
