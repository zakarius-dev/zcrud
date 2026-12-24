# Copie corrigée de `irondash_engine_context`

- **Origine** : https://pub.dev/packages/irondash_engine_context/versions/0.5.5
- **Version** : `0.5.5+zcrud.1`. Ce suffixe n'existe pas sur pub.dev ; les paquets
  qui l'exigent échouent donc à `pub get` chez un hôte sans override.
- **Licence** : `LICENSE`, inchangée.

## Pourquoi

Sans elle, la construction Android échoue sous Gradle 9 : `Project.exec` n'existe plus. Tirée par `super_native_extensions`.

## Modifications

- `android/build.gradle` : `compileSdkVersion` porté de 31 à 36.
- `cargokit/gradle/plugin.gradle` : `project.exec` remplacé par `ExecOperations` injecté.
- `android/rust/` est inchangé, à l'octet : son empreinte désigne les binaires précompilés de l'amont.
- Dossiers retirés : `test`, `cargokit/docs`, `cargokit/build_tool/test`. `pubspec.yaml` : version, `publish_to: none`, sans `dev_dependencies`.

Le premier commit de ce dossier porte le contenu d'origine :
`git log --reverse -- third_party/irondash_engine_context` permet de comparer.

## Retrait

Une version stable publiée d'`irondash_engine_context` qui se construit sous Gradle 9.
Retirer alors le dossier, les bornes `+zcrud` et les overrides (racine, `example`,
`tool/compat_check`, `docs/private-git-consumption.md`).
