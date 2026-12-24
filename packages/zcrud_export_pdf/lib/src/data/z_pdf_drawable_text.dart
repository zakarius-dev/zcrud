/// Mise en conformité d'un texte avec ce qu'une police PDF sait dessiner.
///
/// Partagé par les gabarits du paquet, jamais exporté par le barrel : la règle
/// de substitution est la même quel que soit le document produit.
library;

import 'package:syncfusion_flutter_pdf/pdf.dart';

/// Équivalents dessinables des caractères courants que le moteur ne sait pas
/// écrire avec une police standard.
const Map<int, String> _equivalents = <int, String>{
  // Blancs insécables fins : séparateur de milliers du français, espace de
  // chiffre.
  0x202F: '\u00A0',
  0x2007: '\u00A0',
  // Typographie courante.
  0x2018: "'",
  0x2019: "'",
  0x201C: '"',
  0x201D: '"',
  0x2013: '-',
  0x2014: '-',
  0x2212: '-',
  0x2026: '...',
  0x2022: '\u00B7',
  0x0152: 'OE',
  0x0153: 'oe',
  0x20AC: 'EUR',
};

/// Rend [text] dessinable par [font] quand c'est une police **standard** ;
/// avec toute autre police, le texte est rendu tel quel.
///
/// Une police standard n'écrit que le latin-1. Un caractère courant qui a un
/// équivalent dans ce jeu le prend (l'espace fine insécable devient une espace
/// insécable, l'apostrophe typographique une apostrophe droite, `€` le code
/// `EUR`) ; tout autre caractère absent devient `?` — une perte visible,
/// jamais un export perdu ni un caractère effacé en silence.
String zDrawableWithStandardFont(PdfFont font, String text) {
  if (font is! PdfStandardFont) return text;
  if (text.runes.every((rune) => _isWritten(font, rune))) return text;
  final sb = StringBuffer();
  for (final rune in text.runes) {
    if (_isWritten(font, rune)) {
      sb.writeCharCode(rune);
    } else {
      sb.write(_equivalents[rune] ?? '?');
    }
  }
  return sb.toString();
}

/// Vrai si le moteur ÉCRIT réellement [rune] avec la police standard [font].
///
/// `measureString` ne suffit pas à le dire : il lève sur un caractère hors
/// WinAnsi, mais accepte `€`, `’` ou `œ`, que `drawString` efface ensuite sans
/// rien signaler (sa conversion n'écrit que les points de code inférieurs à
/// 256, mesuré sur les octets du document). Les codes 0x80 à 0x9F y sont
/// traduits hors du latin-1 : ils ne sont pas écrits non plus.
bool _isWritten(PdfStandardFont font, int rune) {
  // ASCII imprimable : le cas de presque tous les caractères.
  if (rune >= 0x20 && rune < 0x7F) return true;
  if (rune > 0xFF || (rune >= 0x80 && rune < 0xA0)) return false;
  try {
    font.measureString(String.fromCharCode(rune));
    return true;
  } on Object {
    return false;
  }
}
