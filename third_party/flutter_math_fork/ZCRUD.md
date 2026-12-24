# Copie corrigée de `flutter_math_fork`

- **Origine** : https://pub.dev/packages/flutter_math_fork/versions/0.7.4
- **Version** : `0.7.4+zcrud.1`. Ce suffixe n'existe pas sur pub.dev ; les paquets
  qui l'exigent échouent donc à `pub get` chez un hôte sans override.
- **Licence** : `LICENSE`, inchangée.

## Pourquoi

Sans elle, le paquet lit le thème et les localisations de l'ancien Material, qu'une application passée à `material_ui` ne fournit plus.

## Modifications

- Imports `package:flutter/material.dart` remplacés par `package:material_ui/material_ui.dart` et `package:flutter/cupertino.dart` par `package:cupertino_ui/cupertino_ui.dart`.
- Dossiers retirés : `doc`, `example`, `test`. `pubspec.yaml` : version, `publish_to: none`, sans `dev_dependencies`.

Le premier commit de ce dossier porte le contenu d'origine :
`git log --reverse -- third_party/flutter_math_fork` permet de comparer.

## Retrait

Une version publiée de `flutter_math_fork` qui importe `material_ui`.
Retirer alors le dossier, les bornes `+zcrud` et les overrides (racine, `example`,
`tool/compat_check`, `docs/private-git-consumption.md`).
