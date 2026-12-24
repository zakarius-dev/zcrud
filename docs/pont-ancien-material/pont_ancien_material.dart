// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart' as ancien;
import 'package:flutter_localizations/flutter_localizations.dart' as ancien_l10n;
import 'package:material_ui/material_ui.dart';

import 'theme_ancien.dart';

/// Donne aux paquets restés sur `package:flutter/material.dart` ce qu'ils
/// cherchent au-dessus d'eux : le thème de l'application, les textes de
/// Material dans sa langue, et un `Material`.
///
/// À poser une fois, dans le `builder` de `MaterialApp`.
class PontAncienMaterial extends StatelessWidget {
  const PontAncienMaterial({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => ancien.Theme(
    data: ancienTheme(Theme.of(context)),
    child: Localizations.override(
      context: context,
      delegates: const <LocalizationsDelegate<dynamic>>[
        ancien_l10n.GlobalMaterialLocalizations.delegate,
        ancien_l10n.GlobalCupertinoLocalizations.delegate,
      ],
      // `Localizations` pose la direction de la langue : on garde celle de
      // l'application, qui peut être forcée.
      child: Directionality(
        textDirection: Directionality.of(context),
        child: ancien.Material(
          type: ancien.MaterialType.transparency,
          child: child,
        ),
      ),
    ),
  );
}
