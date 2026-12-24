/// Export markdown : les adresses ne sont pas résolues, le LaTeX est optionnel.
@TestOn('vm')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_export_pdf/zcrud_export_pdf.dart';

import 'support/pdf_flashcard_support.dart';

/// « 1 500 000 » tel que le français le groupe : espaces fines insécables.
const String _grouped = '1\u202F500\u202F000';

/// Police système : absente de certains postes, d'où le `skip`.
final File _dejaVu = File('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');

/// Texte RELU dans le document, suites de blancs réduites.
Future<String> _textOf(
  String markdown, {
  String? title,
  ZPdfExportOptions? options,
  ZLatexRasterizer? latex,
}) async =>
    extractPdfText(
      await buildMarkdownPdfBytes(
        markdown,
        title: title,
        options: options,
        latex: latex,
      ),
    ).replaceAll(RegExp(r'[\s\u00A0]+'), ' ');

void main() {
  test('le module ne résout aucune adresse', () {
    final String src = File(
      'lib/src/data/z_markdown_pdf_exporter.dart',
    ).readAsStringSync();
    for (final String banned in <String>[
      'HttpClient',
      'NetworkImage',
      'dart:io',
      'package:http',
      'InternetAddress',
    ]) {
      expect(src.contains(banned), isFalse, reason: banned);
    }
  });

  test(
    'un lien est réduit à son libellé et latexEnabled ferme le rasteriseur',
    () async {
      final _Raster raster = _Raster();
      final bytes = await buildMarkdownPdfBytes(
        'voir [code](https://evil.example/a) et \$x^2\$',
        options: const ZPdfExportOptions(latexEnabled: false),
        latex: raster,
      );
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(raster.calls, isEmpty);
      expect(String.fromCharCodes(bytes).contains('evil.example'), isFalse);

      await buildMarkdownPdfBytes(
        r'formule $x^2$ fin',
        options: const ZPdfExportOptions(latexEnabled: true),
        latex: raster,
      );
      expect(raster.calls, <String>['x^2']);
    },
  );

  test(
    'titres, emphase et tableau produisent un pdf, police illisible aussi',
    () async {
      final Uint8List bytes = await buildMarkdownPdfBytes(
        '# Titre\n\n**gras**\n\n- puce\n\n| a | b |\n| --- | --- |\n| 1 | 2 |',
      );
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      final Uint8List rtl = await buildMarkdownPdfBytes(
        'bonjour',
        options: ZPdfExportOptions(
          fontBytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
          rightToLeft: true,
        ),
      );
      expect(String.fromCharCodes(rtl.take(5)), '%PDF-');
    },
  );

  test('le texte en emphase est imprimé, sans ses marques', () async {
    final text = await _textOf('avant **gras** puis *italique* après');
    expect(text, contains('avant gras puis italique après'));
  });

  // Avec une police standard, le moteur EFFACE sans rien signaler un caractère
  // au-delà du latin-1 (« 12 € » s'imprimait « 12 »), et lève sur d'autres.
  group('un caractère hors police n\'est jamais effacé', () {
    test('la typographie courante prend son équivalent', () async {
      final text = await _textOf('Solde : 12 €\n\nl’œuvre – suite…');
      expect(text, contains('Solde : 12 EUR'));
      expect(text, contains("l'oeuvre - suite..."));
      expect(text, isNot(contains('?')));
    });

    test('un nombre groupé à la française reste groupé', () async {
      final text = await _textOf('Total $_grouped F');
      expect(text, contains('Total 1 500 000 F'));
    });

    test('sans équivalent : « ? », et le reste de la ligne est intact',
        () async {
      final text = await _textOf('Camion 🚚 م fin');
      expect(text, contains('Camion ? ? fin'));
    });

    test('titre, titre markdown, puce, emphase, tableau et formule suivent la '
        'même règle', () async {
      final text = await _textOf(
        '# Bilan 3 €\n\n- puce 4 €\n\n**gras 5 €**\n\n'
        '| a | 6 € |\n\nformule \$7 €\$ fin',
        title: 'Document 2 €',
        options: const ZPdfExportOptions(latexEnabled: true),
        latex: _Raster(),
      );
      for (final expected in <String>[
        'Document 2 EUR',
        'Bilan 3 EUR',
        '· puce 4 EUR',
        'gras 5 EUR',
        'a 6 EUR',
        '7 EUR',
      ]) {
        expect(text, contains(expected));
      }
    });

    test('tabulation et fin de ligne Windows ne deviennent pas « ? »',
        () async {
      final text = await _textOf('un\tdeux\r\ntrois\r\n');
      expect(text, contains('un'));
      expect(text, contains('deux'));
      expect(text, contains('trois'));
      expect(text, isNot(contains('?')));
    });

    test('police fournie : ce qu\'elle porte est conservé, le reste devient '
        '« ? »', () async {
      final text = await _textOf(
        'Дата 12 € 好',
        options: ZPdfExportOptions(fontBytes: _dejaVu.readAsBytesSync()),
      );
      expect(text, contains('Дата 12 € ?'));
    }, skip: _dejaVu.existsSync() ? false : 'police système absente');
  });
}

class _Raster implements ZLatexRasterizer {
  final List<String> calls = <String>[];

  @override
  Future<Uint8List?> rasterize(String latex, {double? logicalWidth}) async {
    calls.add(latex);
    return null;
  }
}
