// Un tableau exporté en PDF ne doit jamais échouer à cause d'un CARACTÈRE.
//
// Défaut tenu à distance : la police standard LÈVE sur un caractère
// qu'elle ne porte pas. Le séparateur de milliers du français est U+202F : dès
// qu'un nombre groupé atteignait une cellule, l'export entier d'une liste
// échouait, sans fichier.
//
// Les gardes relisent le texte réellement écrit dans le document (extraction),
// pas la seule absence d'exception.
@TestOn('vm')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_export_pdf/zcrud_export_pdf.dart';

import 'support/pdf_flashcard_support.dart';

/// « 1 500 000 » tel que le français le groupe : espaces fines insécables.
const String _grouped = '1\u202F500\u202F000';

/// Caractères absents de la police standard, sans équivalent.
const String _arabic = 'م';
const String _emoji = '🚚';

/// Polices système : absentes de certains postes, d'où le `skip`.
const String _dejaVuPath = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf';

Uint8List? _read(String path) {
  final file = File(path);
  return file.existsSync() ? file.readAsBytesSync() : null;
}

/// Texte du document, blancs insécables ramenés à une espace et suites de
/// blancs réduites (l'extraction ne restitue pas l'espacement à l'identique).
String _textOf(Uint8List bytes) =>
    extractPdfText(bytes).replaceAll(RegExp(r'[\s\u00A0]+'), ' ');

/// Construit le document en ASSERTANT qu'aucun caractère ne le fait échouer.
Uint8List _build(ZExportTable table, {ZPdfExportOptions? options}) {
  var bytes = Uint8List(0);
  expect(
    () => bytes = buildPdfBytes(table, options: options),
    returnsNormally,
    reason: 'un caractère absent de la police ne fait jamais échouer l\'export',
  );
  return bytes;
}

void _expectPdf(Uint8List bytes) {
  expect(bytes, isNotEmpty);
  expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
}

void main() {
  group('police standard : aucun caractère ne fait échouer le tableau', () {
    test('un nombre groupé à la française est exporté, lisible', () {
      final bytes = _build(
        const ZExportTable(
          headers: <String>['Montant'],
          rows: <List<String>>[
            <String>[_grouped],
          ],
        ),
      );
      _expectPdf(bytes);
      expect(_textOf(bytes), contains('1 500 000'));
      expect(_textOf(bytes), isNot(contains('?')),
          reason: 'le blanc fin a un équivalent : il ne devient pas « ? »');
    });

    test('un caractère hors police devient « ? », le reste de la cellule et '
        'des lignes est intact', () {
      final bytes = _build(
        const ZExportTable(
          headers: <String>['Nom', 'Montant'],
          rows: <List<String>>[
            <String>['Camion $_emoji $_arabic', _grouped],
            <String>['Élodie', '12,50'],
          ],
        ),
      );
      _expectPdf(bytes);
      final text = _textOf(bytes);
      expect(text, contains('Camion ? ?'));
      expect(text, contains('1 500 000'));
      expect(text, contains('Élodie'));
      expect(text, contains('12,50'));
    });

    // Le moteur accepte de MESURER ces caractères avec une police standard,
    // puis les efface du document sans rien signaler : « 12 € » s'imprimait
    // « 12 ».
    test('la typographie courante et l\'euro ne sont pas effacés', () {
      final bytes = _build(
        const ZExportTable(
          headers: <String>['Libellé'],
          rows: <List<String>>[
            <String>['12 €'],
            <String>['l’œuvre'],
            <String>['A – B…'],
          ],
        ),
      );
      final text = _textOf(bytes);
      expect(text, contains('12 EUR'));
      expect(text, contains("l'oeuvre"));
      expect(text, contains('A - B...'));
    });

    test('en-têtes de colonnes, titre, lignes organisationnelles et '
        'sous-titre suivent la même règle', () {
      const table = ZExportTable(
        headers: <String>['Total $_grouped$_arabic'],
        rows: <List<String>>[
          <String>['x'],
        ],
      );
      final plain = _build(
        table,
        options: const ZPdfExportOptions(title: 'Titre $_grouped$_arabic'),
      );
      _expectPdf(plain);
      expect(_textOf(plain), contains('Titre 1 500 000?'));
      expect(_textOf(plain), contains('Total 1 500 000?'));

      final rich = _build(
        table,
        options: const ZPdfExportOptions(
          title: 'Titre $_grouped$_arabic',
          header: ZPdfHeaderSpec(
            organizationLines: <String>['Agence $_arabic', 'Lot $_grouped'],
            subtitle: 'Sous $_grouped$_arabic',
          ),
        ),
      );
      _expectPdf(rich);
      final text = _textOf(rich);
      expect(text, contains('Agence ?'));
      expect(text, contains('Lot 1 500 000'));
      expect(text, contains('Titre 1 500 000?'));
      expect(text, contains('Sous 1 500 000?'));
    });

    test('par le port de liste : l\'exporteur rend un document', () async {
      final result = await const ZPdfListExporter().exportSafely(
        ZListRenderRequest(
          columns: <ZListColumn>[
            ZListColumn(
              name: 'montant',
              header: 'Montant',
              type: EditionFieldType.number,
              order: 0,
              format: (_) => _grouped,
            ),
          ],
          rows: const <ZListRow>[
            ZListRow(id: '1', cells: <String, Object?>{'montant': 1500000}),
          ],
        ),
      );
      expect(result.isRight(), isTrue, reason: '$result');
      _expectPdf(result.getOrElse(() => Uint8List(0)));
    });
  });

  group('police fournie (`fontBytes`)', () {
    final dejaVu = _read(_dejaVuPath);

    test('le tableau est dessiné avec elle : ce qu\'elle porte est conservé, '
        'ce qu\'elle ne porte pas devient « ? »', () {
      final bytes = _build(
        const ZExportTable(
          headers: <String>['Ωmega'],
          rows: <List<String>>[
            <String>['Дата $_grouped'],
            <String>['好'],
          ],
        ),
        options: ZPdfExportOptions(title: 'Σύνολο', fontBytes: dejaVu),
      );
      _expectPdf(bytes);
      final text = _textOf(bytes);
      expect(text, contains('Σύνολο'));
      expect(text, contains('Ωmega'));
      expect(text, contains('Дата'));
      expect(text, contains('?'));
      expect(text, isNot(contains('好')));
    }, skip: dejaVu == null ? 'police système absente' : false);

    test('des octets illisibles retombent sur la police standard', () {
      final bytes = _build(
        const ZExportTable(
          headers: <String>['Montant'],
          rows: <List<String>>[
            <String>['$_grouped $_arabic'],
          ],
        ),
        options: ZPdfExportOptions(
          fontBytes: Uint8List.fromList(<int>[1, 2, 3]),
        ),
      );
      _expectPdf(bytes);
      expect(_textOf(bytes), contains('1 500 000 ?'));
    });

    test('combler le titre ne perd ni la police ni le sens du document', () {
      final font = Uint8List.fromList(<int>[1, 2, 3]);
      final effective = ZPdfListExporter(
        options: ZPdfExportOptions(fontBytes: font, rightToLeft: true),
      ).effectiveOptions('Dossiers');
      expect(effective.title, 'Dossiers');
      expect(effective.fontBytes, same(font));
      expect(effective.rightToLeft, isTrue);
    });
  });
}
