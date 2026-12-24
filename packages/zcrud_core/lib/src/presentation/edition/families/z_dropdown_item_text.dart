/// Couleur d'une option de menu déroulant, commune à `select` et `relation`.
library;

import 'package:material_ui/material_ui.dart';

import '../../theme/z_foreground_override.dart';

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
  final Color? color = Theme.of(context).textTheme.titleMedium?.color;
  if (!readOnly || color == null) return child;
  return ZForegroundOverride(color: color, child: child);
}
