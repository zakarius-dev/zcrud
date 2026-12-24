/// La virgule comme séparateur décimal, dans un champ qui lit un nombre.
library;

import 'package:flutter/services.dart' show TextInputFormatter;
import 'package:material_ui/material_ui.dart';

/// Formateurs à poser **en premier** sur un champ qui lit un nombre décimal : la
/// virgule tapée ou collée y devient le point que `num.tryParse` attend.
///
/// `12,5` devient `12.5`. Un texte qui porte déjà un point, ou plusieurs
/// virgules, n'est pas modifié.
///
/// La liste est vide dans les langues où la virgule groupe les milliers : en
/// anglais, `1,234` vaut mille deux cent trente-quatre.
///
/// ```dart
/// TextField(
///   inputFormatters: <TextInputFormatter>[
///     ...zDecimalCommaFormatters(context),
///     FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]')),
///   ],
/// )
/// ```
List<TextInputFormatter> zDecimalCommaFormatters(BuildContext context) {
  final MaterialLocalizations? textes =
      Localizations.of<MaterialLocalizations>(context, MaterialLocalizations);
  final bool virguleDesMilliers =
      textes?.formatDecimal(1000).contains(',') ?? false;
  return <TextInputFormatter>[if (!virguleDesMilliers) _virguleEnPoint];
}

final TextInputFormatter _virguleEnPoint =
    TextInputFormatter.withFunction((avant, apres) {
  final String texte = apres.text;
  final int virgule = texte.indexOf(',');
  if (virgule < 0 ||
      virgule != texte.lastIndexOf(',') ||
      texte.contains('.')) {
    return apres;
  }
  // Un caractère pour un autre : le curseur et la composition restent valides.
  return apres.copyWith(text: texte.replaceRange(virgule, virgule + 1, '.'));
});
