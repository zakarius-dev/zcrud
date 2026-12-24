# Copie corrigée de `intl_phone_number_input`

- **Origine** : https://pub.dev/packages/intl_phone_number_input/versions/0.7.6
- **Version** : `0.7.6+zcrud.1`. Ce suffixe n'existe pas sur pub.dev ; les paquets
  qui l'exigent échouent donc à `pub get` chez un hôte sans override.
- **Licence** : `LICENSE`, inchangée.

## Pourquoi

Sans elle, le champ téléphone lève dès l'affichage et son `InputDecoration` ne compile pas avec le nôtre.

## Modifications

- Imports `package:flutter/material.dart` remplacés par `package:material_ui/material_ui.dart`.
- Dossiers retirés : `example`, `test`. `pubspec.yaml` : version, `publish_to: none`, sans `dev_dependencies`.

Le premier commit de ce dossier porte le contenu d'origine :
`git log --reverse -- third_party/intl_phone_number_input` permet de comparer.

## Retrait

Une version publiée de `intl_phone_number_input` qui importe `material_ui`. Suivi : tickets amont 496 et 500.
Retirer alors le dossier, les bornes `+zcrud` et les overrides (racine, `example`,
`tool/compat_check`, `docs/private-git-consumption.md`).
