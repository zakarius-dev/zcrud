# Copie corrigée de `get`

- **Origine** : https://pub.dev/packages/get/versions/4.7.3
- **Version** : `4.7.3+zcrud.1`. Ce suffixe n'existe pas sur pub.dev ; les paquets
  qui l'exigent échouent donc à `pub get` chez un hôte sans override.
- **Licence** : `LICENSE`, inchangée.

## Pourquoi

Sans elle, `GetMaterialApp` refuse le `ThemeData` de `material_ui`.

## Modifications

- Imports `package:flutter/material.dart` remplacés par `package:material_ui/material_ui.dart` et `package:flutter/cupertino.dart` par `package:cupertino_ui/cupertino_ui.dart`.
- Dossiers retirés : `documentation`, `example`, `example_nav2`, `test`. `pubspec.yaml` : version, `publish_to: none`, sans `dev_dependencies`.

Le premier commit de ce dossier porte le contenu d'origine :
`git log --reverse -- third_party/get` permet de comparer.

## Retrait

Une version publiée de `get` qui importe `material_ui`. La branche principale amont est migrée ; elle correspond à GetX 5 et à ses ruptures.
Retirer alors le dossier, les bornes `+zcrud` et les overrides (racine, `example`,
`tool/compat_check`, `docs/private-git-consumption.md`).
