# Copie corrigée de `awesome_select`

- **Origine** : https://github.com/zakarius-dev/awesome_select, étiquette `v6.1.0`, issue de https://pub.dev/packages/awesome_select/versions/6.0.0
- **Version** : `6.1.0+zcrud.1`. Ce suffixe n'existe pas sur pub.dev ; les paquets
  qui l'exigent échouent donc à `pub get` chez un hôte sans override.
- **Licence** : `LICENSE`, inchangée.

## Pourquoi

La 6.0.0 de pub.dev est figée en Dart 2 et n'est plus entretenue. Notre 6.1.0 la rend compatible avec Dart 3 ; cette copie la remplace et passe à `material_ui`.

## Modifications

- Imports `package:flutter/material.dart` remplacés par `package:material_ui/material_ui.dart`, y compris trois `export`.
- Dossiers retirés : `example`. `pubspec.yaml` : version, `publish_to: none`, sans `dev_dependencies`.

Le premier commit de ce dossier porte le contenu d'origine :
`git log --reverse -- third_party/awesome_select` permet de comparer.

## Retrait

Remplacer le présentateur par nos propres composants, ou une reprise amont compatible Dart 3 et `material_ui`.
Retirer alors le dossier, les bornes `+zcrud` et les overrides (racine, `example`,
`tool/compat_check`, `docs/private-git-consumption.md`).
