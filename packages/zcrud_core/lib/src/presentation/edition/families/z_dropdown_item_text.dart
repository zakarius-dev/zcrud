/// Couleur d'une option de menu déroulant, commune à `select` et `relation`.
library;

import 'package:material_ui/material_ui.dart';

/// Rend [child] avec la couleur du menu **actif** quand le champ est en lecture
/// seule ([readOnly]) ; le rend tel quel sinon.
///
/// Un menu désactivé grise la valeur qu'il affiche. En lecture seule, c'est
/// encore une valeur à lire.
Widget zDropdownItemText(
  BuildContext context, {
  required bool readOnly,
  required Widget child,
}) {
  if (!readOnly) return child;
  return DefaultTextStyle.merge(
    style: TextStyle(color: Theme.of(context).textTheme.titleMedium?.color),
    child: child,
  );
}
