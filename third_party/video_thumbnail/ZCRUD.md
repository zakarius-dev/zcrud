# Copie corrigée de `video_thumbnail`

- **Origine** : https://pub.dev/packages/video_thumbnail/versions/0.5.6
- **Version** : `0.5.6+zcrud.1`. Ce suffixe n'existe pas sur pub.dev ; les paquets
  qui l'exigent échouent donc à `pub get` chez un hôte sans override.
- **Licence** : `LICENSE`, inchangée.

## Pourquoi

Sans elle, la construction Android échoue sous Gradle 9 : `jcenter()` n'existe plus.

## Modifications

- `android/build.gradle` : `jcenter()` remplacé par `mavenCentral()`, `compileSdkVersion` porté de 33 à 36.
- Dossiers retirés : `example`, `test`, `android/gradle`. `pubspec.yaml` : version, `publish_to: none`, sans `dev_dependencies`.

Le premier commit de ce dossier porte le contenu d'origine :
`git log --reverse -- third_party/video_thumbnail` permet de comparer.

## Retrait

Une version publiée de `video_thumbnail` sans `jcenter()`, qui se construit sous Gradle 9.
Retirer alors le dossier, les bornes `+zcrud` et les overrides (racine, `example`,
`tool/compat_check`, `docs/private-git-consumption.md`).
