# Pont vers l'ancien Material

Pour une application passée à `material_ui` qui emploie encore des paquets dessinés avec
`package:flutter/material.dart`.

## Pourquoi

Sous le nouveau `MaterialApp`, un widget de l'ancien Material ne trouve plus rien au-dessus de
lui. Selon le widget :

| Ce qu'il cherche | Sans pont |
|---|---|
| un `Material` (`TextField`, `InkWell`, `ListTile`, `Switch`…) | il lève « No Material widget found » |
| les textes de Material (`TextField`, `AppBar`, dialogues, menus…) | il lève « No MaterialLocalizations found » |
| le thème | il prend le thème clair par défaut de Flutter, même en mode sombre |

L'analyse et la compilation ne montrent rien : l'erreur arrive à l'affichage.

## Pose

1. Copiez `pont_ancien_material.dart` et `theme_ancien.dart` dans votre application.
   `flutter_localizations` reste une dépendance.
2. Posez le pont **une fois**, à la racine :

```dart
MaterialApp(
  // …
  builder: (context, child) => PontAncienMaterial(child: child!),
)
```

Si vous avez déjà un `builder`, mettez le pont autour de ce qu'il rend. Dialogues, feuilles et
pages en profitent : ils sont tous dessous.

Dans vos tests, le même `builder` est à poser sur le `MaterialApp` d'essai de chaque écran qui
monte un tel paquet.

## Limites

- **Un thème local** posé par un écran (`Theme(data: …)`) n'est pas vu : le pont lit le thème à
  la racine. S'il habille un paquet resté sur l'ancien Material, gardez-le sur l'ancien
  Material : son fichier importe `package:flutter/material.dart`.
- **L'onde de toucher** des anciens `InkWell` se peint sous la page : elle ne se voit pas. Un
  second pont autour du widget la rend.
- Les anciens `ScaffoldMessenger.of(context)` et `Scaffold.of(context)` lèvent toujours.
- `ThemeExtension` : une extension de votre thème n'est pas lue par l'ancien Material.

`material_ui` fournit `MaterialUiCompatibilityBridge`, sans fichier à copier. Il transmet les
couleurs, la typographie et les textes, mais pas les thèmes de composants (champs, boutons…),
ni le `Material` : un champ de saisie ancien posé directement dans une page lève encore.

Retirez le pont quand plus aucun de vos paquets n'importe `package:flutter/material.dart`.
