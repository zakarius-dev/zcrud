# Copie corrigée de `reorderable_grid_view`

- **Origine** : https://pub.dev/packages/reorderable_grid_view/versions/2.2.8
- **Version** : `2.2.8+zcrud.1`. Ce suffixe n'existe pas sur pub.dev ; les paquets
  qui l'exigent échouent donc à `pub get` chez un hôte sans override.
- **Licence** : `LICENSE`, inchangée.

## Pourquoi

Sans elle, l'aperçu d'un élément glissé n'offre que l'ancien `Material` : l'encre et les composants de `material_ui` lèvent.

## Modifications

- Imports `package:flutter/material.dart` remplacés par `package:material_ui/material_ui.dart` et `package:flutter/cupertino.dart` par `package:cupertino_ui/cupertino_ui.dart`.
- Dossiers retirés : `backup`, `doc`, `example`, `test`. `pubspec.yaml` : version, `publish_to: none`, sans `dev_dependencies`.

Le premier commit de ce dossier porte le contenu d'origine :
`git log --reverse -- third_party/reorderable_grid_view` permet de comparer.

## Retrait

Une version publiée de `reorderable_grid_view` qui importe `material_ui`.
Retirer alors le dossier, les bornes `+zcrud` et les overrides (racine, `example`,
`tool/compat_check`, `docs/private-git-consumption.md`).
