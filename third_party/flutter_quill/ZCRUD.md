# Copie corrigée de `flutter_quill`

- **Origine** : https://pub.dev/packages/flutter_quill/versions/11.6.0
- **Version** : `11.6.0+zcrud.1`. Ce suffixe n'existe pas sur pub.dev ; les paquets
  qui l'exigent échouent donc à `pub get` chez un hôte sans override.
- **Licence** : `LICENSE`, inchangée.

## Pourquoi

Sans elle, le paquet lit le thème et les localisations de l'ancien Material, qu'une application passée à `material_ui` ne fournit plus.

## Modifications

- Imports `package:flutter/material.dart` remplacés par `package:material_ui/material_ui.dart` et `package:flutter/cupertino.dart` par `package:cupertino_ui/cupertino_ui.dart`.
- Les délégués de localisation de Material et Cupertino viennent des nouveaux paquets (`lib/src/l10n/generated/quill_localizations.dart`).
- `lib/src/l10n/extensions/localizations_ext.dart` : sans
  `FlutterQuillLocalizations.delegate` chez l'hôte, `context.loc` rend les
  traductions livrées (langue ambiante, sinon anglais) au lieu de lever. Les
  dialogues lien, couleur et recherche en dépendaient.
- `lib/src/editor/widgets/link.dart` : le dialogue de lien présente tout le
  texte du lien et n'en remplace que la partie retouchée. Il effaçait le texte
  mis en forme et les images liées.
- `lib/src/rules/insert.dart` : une adresse collée sur une sélection reste
  entière ; une espace ou une ponctuation tapée après un lien n'en change plus
  l'adresse.
- `flutter_colorpicker` est borné à notre copie.
- Dossiers retirés : `doc`, `example`, `scripts`, `test`, `flutter_quill_extensions`, `flutter_quill_test`, fichiers `.arb`. `pubspec.yaml` : version, `publish_to: none`, sans `generate` ni captures, sans `dev_dependencies`.

Le premier commit de ce dossier porte le contenu d'origine :
`git log --reverse -- third_party/flutter_quill` permet de comparer.

## Retrait

Une version publiée de `flutter_quill` qui importe `material_ui`. Suivi : https://github.com/singerdmx/flutter-quill/pull/2800
Retirer alors le dossier, les bornes `+zcrud` et les overrides (racine, `example`,
`tool/compat_check`, `docs/private-git-consumption.md`).
