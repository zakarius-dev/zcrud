# Copie corrigée de `super_native_extensions`

- **Origine** : https://pub.dev/packages/super_native_extensions/versions/0.9.1
- **Version** : `0.9.1+zcrud.1`. Ce suffixe n'existe pas sur pub.dev ; les paquets
  qui l'exigent échouent donc à `pub get` chez un hôte sans override.
- **Licence** : `LICENSE`, inchangée.

## Pourquoi

Sans elle, la construction Android échoue sous Gradle 9 : `Project.exec` n'existe plus. Tirée par `super_drag_and_drop`.

## Modifications

- `android/build.gradle` : `compileSdkVersion` porté de 31 à 36.
- `cargokit/gradle/plugin.gradle` : `project.exec` remplacé par `ExecOperations` injecté.
- `lib/src/drag_interaction/shadow_image.dart` : import inutile de l'ancien
  Material retiré.
- `device_info_plus` accepté jusqu'à la version 13 (borne amont `<12.0.0`, qui retenait `win32` à la version 5) : seuls `DeviceInfoPlugin().deviceInfo` et `AndroidDeviceInfo.version.sdkInt` sont lus, inchangés.
- `irondash_engine_context` est borné à notre copie.
- `rust/` est inchangé, à l'octet : son empreinte désigne les binaires précompilés de l'amont. Ne rien y modifier, sinon chaque hôte devra compiler le code Rust.
- Dossiers retirés : `test`, `cargokit/docs`, `cargokit/build_tool/test`, `gradlew` et `android/gradle`. `pubspec.yaml` : version, `publish_to: none`, sans `dev_dependencies`.

Le premier commit de ce dossier porte le contenu d'origine :
`git log --reverse -- third_party/super_native_extensions` permet de comparer.

## Retrait

Une version stable publiée de `super_native_extensions` qui se construit sous Gradle 9 et accepte `device_info_plus` 13.
Retirer alors le dossier, les bornes `+zcrud` et les overrides (racine, `example`,
`tool/compat_check`, `docs/private-git-consumption.md`).
