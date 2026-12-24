// Formats de cellule par défaut de la voie liste (cadrage des correctifs du
// socle, 2026-12-22, correctif n° 2, volet B).
//
// Ce que ces gardes mesurent :
//   (B1) un VRAI booléen s'affiche avec les libellés `yes` / `no` (décision du
//        propriétaire : comportement par défaut de la voie tableau) ; une
//        chaîne déjà projetée (`'Oui'`, `'true'`) reste intacte — aucun double
//        formatage ; le libellé déclaré sur le champ (`ZBooleanConfig`) prime ;
//        sans arbre ni libellé, le texte reste `true` / `false` ;
//   (B2) une colonne `number` / `integer` / `float` passe par le port de
//        nombres capturé ; port absent, abstenu ou qui lève ⇒ valeur brute ;
//   (B3) le montant d'une colonne monétaire passe par le même port, arrondi
//        à `decimalDigits` ; sans port, texte d'avant à l'octet ;
//   (capture) `zListFormatOf` renseigne RÉELLEMENT ces seams sous
//        `ZcrudScope` et sous un delegate `fr` (sujet MONTÉ) ;
//   (égalité) les nouveaux seams participent à l'égalité des colonnes.
//
// Aucun test n'importe `zcrud_intl` : un faux port marqueur suffit, et le
// cœur ne doit rien savoir d'`intl` (AD-1).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

/// Port de nombres MARQUEUR : rend `N<valeur|locale>`, reconnaissable entre
/// tous, sans aucune règle de locale.
class _MarkerNumberFormatter extends ZNumberDisplayFormatter {
  const _MarkerNumberFormatter();

  @override
  String? format(num value, {String? localeTag}) => 'N<$value|$localeTag>';
}

/// Port qui s'abstient toujours (canal « je ne sais pas rendre »).
class _AbstainingNumberFormatter extends ZNumberDisplayFormatter {
  const _AbstainingNumberFormatter();

  @override
  String? format(num value, {String? localeTag}) => null;
}

/// Port qui lève (hors contrat) : le socle doit replier sans propager.
class _ThrowingNumberFormatter extends ZNumberDisplayFormatter {
  const _ThrowingNumberFormatter();

  @override
  String? format(num value, {String? localeTag}) =>
      throw StateError('port en panne');
}

/// Port MOINS PRÉCIS que la déclaration : trois décimales au plus, virgule,
/// milliers groupés par une espace, zéros de fin tus.
class _ThreeDecimalsFormatter extends ZNumberDisplayFormatter {
  const _ThreeDecimalsFormatter();

  @override
  String? format(num value, {String? localeTag}) {
    final parts = value.toStringAsFixed(3).split('.');
    final grouped = parts[0].replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+$)'),
      (match) => '${match[1]} ',
    );
    final fraction = parts[1].replaceFirst(RegExp(r'0+$'), '');
    return fraction.isEmpty ? grouped : '$grouped,$fraction';
  }
}

/// Le même port, qui sait rendre une précision IMPOSÉE.
class _FixedFormatter extends _ThreeDecimalsFormatter
    implements ZFixedNumberDisplayFormatter {
  const _FixedFormatter({this.answer = _fixed});

  final String? Function(num value, int digits) answer;

  static String? _fixed(num value, int digits) =>
      'F<${value.toStringAsFixed(digits)}>';

  @override
  String? formatFixed(
    num value, {
    required int fractionDigits,
    String? localeTag,
  }) =>
      answer(value, fractionDigits);
}

/// Port qui ABRÈGE : la partie entière n'y est pas lisible en entier.
class _CompactFormatter extends ZNumberDisplayFormatter {
  const _CompactFormatter();

  @override
  String? format(num value, {String? localeTag}) =>
      '${(value / 1e6).toStringAsFixed(1)} M';
}

const _fields = <ZFieldSpec>[
  ZFieldSpec(name: 'actif', type: EditionFieldType.boolean),
  ZFieldSpec(
    name: 'statut',
    type: EditionFieldType.boolean,
    config: ZBooleanConfig(trueLabel: 'Ouvert', falseLabel: 'Fermé'),
  ),
  ZFieldSpec(name: 'montant', type: EditionFieldType.number),
  ZFieldSpec(name: 'quantite', type: EditionFieldType.integer),
  ZFieldSpec(name: 'taux', type: EditionFieldType.float),
  ZFieldSpec(name: 'code', type: EditionFieldType.text),
];

ZListColumn _col(String name, {ZListFormat formatting = const ZListFormat()}) =>
    deriveColumns(_fields, formatting: formatting)
        .firstWhere((c) => c.name == name);

/// Monte un `DynamicList` (variante `builder`) et rend chaque cellule par les
/// colonnes que le widget a RÉELLEMENT dérivées, avec les seams qu'il a
/// capturés. [locale] est posée localement avec le delegate du socle.
Future<Map<String, String>> _mountedCells(
  WidgetTester tester,
  Map<String, Object?> values, {
  Locale? locale,
  ZcrudLabels? labels,
  ZNumberDisplayFormatter? numberFormatter,
  void Function(ZListFormat formatting)? onFormatting,
}) async {
  final out = <String, String>{};
  Widget list = DynamicList(
    fields: _fields,
    state: ZListReady(<ZListRow>[
      ZListRow(id: 'r1', cells: <String, Object?>{...values}),
    ]),
    layout: ZListBuilderLayout(
      itemBuilder: (context, row, columns) {
        for (final c in columns) {
          out[c.name] = c.formatRow(row.cells[c.name], row.cells);
        }
        onFormatting?.call(columns.first.formatting);
        return const SizedBox.shrink();
      },
    ),
  );
  if (locale != null) {
    list = Localizations(
      locale: locale,
      delegates: const <LocalizationsDelegate<Object>>[
        DefaultWidgetsLocalizations.delegate,
        DefaultMaterialLocalizations.delegate,
        ZcrudLocalizationsDelegate(),
      ],
      child: list,
    );
  }
  if (labels != null || numberFormatter != null) {
    list = ZcrudScope(
      labels: labels,
      numberDisplayFormatter: numberFormatter,
      child: list,
    );
  }
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: list)));
  await tester.pumpAndSettle();
  return out;
}

void main() {
  group('B1 — booléens', () {
    test('un VRAI bool prend les libellés capturés', () {
      const fmt = ZListFormat(trueLabel: 'Oui', falseLabel: 'Non');
      final col = _col('actif', formatting: fmt);
      expect(col.format(true), 'Oui');
      expect(col.format(false), 'Non');
    });

    test('une CHAÎNE déjà projetée reste intacte (aucun double formatage)', () {
      const fmt = ZListFormat(trueLabel: 'Oui', falseLabel: 'Non');
      final col = _col('actif', formatting: fmt);
      expect(col.format('Oui'), 'Oui');
      // La chaîne `'true'` n'est PAS un booléen : elle n'est pas traduite.
      expect(col.format('true'), 'true');
      expect(col.format('Actif'), 'Actif');
    });

    test('le libellé déclaré sur le champ (ZBooleanConfig) prime', () {
      const fmt = ZListFormat(trueLabel: 'Oui', falseLabel: 'Non');
      final col = _col('statut', formatting: fmt);
      expect(col.format(true), 'Ouvert');
      expect(col.format(false), 'Fermé');
    });

    test('sans arbre ni libellé : `true` / `false`, comme avant', () {
      expect(_col('actif').format(true), 'true');
      expect(_col('actif').format(false), 'false');
      // Un libellé VIDE est un libellé absent.
      const empty = ZListFormat(trueLabel: '', falseLabel: '');
      expect(_col('actif', formatting: empty).format(true), 'true');
    });

    testWidgets('monté sous un delegate `fr` : « Oui » / « Non »',
        (tester) async {
      final yes = await _mountedCells(
        tester,
        {'actif': true},
        locale: const Locale('fr'),
      );
      expect(yes['actif'], 'Oui');
      final no = await _mountedCells(
        tester,
        {'actif': false},
        locale: const Locale('fr'),
      );
      expect(no['actif'], 'Non');
    });

    testWidgets('monté sous un delegate `en` : « Yes » / « No »',
        (tester) async {
      final yes = await _mountedCells(
        tester,
        {'actif': true, 'code': 'Oui'},
        locale: const Locale('en'),
      );
      expect(yes['actif'], 'Yes');
      expect(yes['code'], 'Oui', reason: 'colonne texte : chaîne intacte');
      final no = await _mountedCells(
        tester,
        {'actif': false},
        locale: const Locale('en'),
      );
      expect(no['actif'], 'No');
    });

    testWidgets('l\'hôte remplace les libellés par `ZcrudScope.labels`',
        (tester) async {
      final cells = await _mountedCells(
        tester,
        {'actif': true},
        locale: const Locale('fr'),
        labels: ZcrudLabels(const <String, String>{'yes': 'Vrai'}),
      );
      expect(cells['actif'], 'Vrai');
    });
  });

  group('B2 — nombres par le port', () {
    const marker = ZListFormat(
      numberFormatter: _MarkerNumberFormatter(),
      localeTag: 'fr-FR',
    );

    test('number / integer / float passent par le port capturé', () {
      expect(
        _col('montant', formatting: marker).format(1500000.0),
        'N<1500000.0|fr-FR>',
      );
      expect(_col('quantite', formatting: marker).format(7), 'N<7|fr-FR>');
      expect(_col('taux', formatting: marker).format(0.5), 'N<0.5|fr-FR>');
      // Une chaîne numérique est confiée au port comme un nombre (règle
      // commune `zNumberDisplayTextOf`).
      expect(
        _col('montant', formatting: marker).format('1500'),
        'N<1500|fr-FR>',
      );
    });

    test('une colonne NON numérique ne passe pas par le port', () {
      expect(_col('code', formatting: marker).format(1500), '1500');
      expect(
        _col('actif', formatting: marker).format(true),
        'true',
        reason: 'aucun libellé capturé ici',
      );
    });

    test('port absent, abstenu ou qui lève ⇒ valeur brute', () {
      expect(_col('montant').format(1500000.0), '1500000.0');
      const abstaining =
          ZListFormat(numberFormatter: _AbstainingNumberFormatter());
      expect(
        _col('montant', formatting: abstaining).format(1500000.0),
        '1500000.0',
      );
      const throwing = ZListFormat(numberFormatter: _ThrowingNumberFormatter());
      expect(
        _col('montant', formatting: throwing).format(1500000.0),
        '1500000.0',
      );
    });
  });

  group('B3 — montant monétaire par le même port', () {
    const eur = ZCurrencyFormat(codeField: 'devise', fallbackCode: 'XOF');
    const twoDigits = ZCurrencyFormat(fallbackCode: 'XOF', decimalDigits: 2);

    test('textFor : port ⇒ montant mis en forme + devise de la LIGNE', () {
      expect(
        eur.textFor(
          1500000,
          const <String, Object?>{'devise': 'EUR'},
          numberFormatter: const _MarkerNumberFormatter(),
          localeTag: 'fr',
        ),
        'N<1500000|fr> EUR',
      );
    });

    test('textFor : sans port, texte d\'avant à l\'octet', () {
      expect(eur.textFor(1500, const <String, Object?>{'devise': 'EUR'}),
          '1500 EUR');
      expect(twoDigits.textFor(1500.5, const <String, Object?>{}),
          '1500.50 XOF');
    });

    test('textFor : decimalDigits arrondit AVANT le port', () {
      expect(
        twoDigits.textFor(
          1500.456,
          const <String, Object?>{},
          numberFormatter: const _MarkerNumberFormatter(),
        ),
        'N<1500.46|null> XOF',
      );
    });

    test(
        'textFor : port abstenu ⇒ montant arrondi d\'avant, zéros de fin '
        'compris', () {
      expect(
        twoDigits.textFor(
          1500.5,
          const <String, Object?>{},
          numberFormatter: const _AbstainingNumberFormatter(),
        ),
        '1500.50 XOF',
      );
    });

    group('décimales déclarées au-delà de la précision du port', () {
      const fourDigits = ZCurrencyFormat(fallbackCode: 'XOF', decimalDigits: 4);
      String text(num value, ZNumberDisplayFormatter port) => fourDigits
          .textFor(value, const <String, Object?>{}, numberFormatter: port);

      test('port quelconque : ce qu\'il sait montrer lui reste confié', () {
        const port = _ThreeDecimalsFormatter();
        expect(text(1234.5, port), '1 234,5 XOF');
        expect(text(1500000, port), '1 500 000 XOF');
        expect(text(0.125, port), '0,125 XOF');
        expect(text(-1234.5, port), '-1 234,5 XOF');
      });

      test('port quelconque : une décimale qu\'il perdrait fait rendre le '
          'montant arrondi, brut', () {
        const port = _ThreeDecimalsFormatter();
        expect(text(1234.56789, port), '1234.5679 XOF');
        expect(text(0.0004, port), '0.0004 XOF');
        expect(text(-1.2346, port), '-1.2346 XOF');
      });

      test('port capable de précision : il reçoit le nombre de décimales', () {
        expect(text(1234.56789, const _FixedFormatter()), 'F<1234.5679> XOF');
        expect(text(1500, const _FixedFormatter()), 'F<1500.0000> XOF',
            reason: 'zéros de fin compris');
      });

      test('port capable qui s\'abstient ou lève : règle commune', () {
        expect(text(1234.5, _FixedFormatter(answer: (_, _) => null)),
            '1 234,5 XOF');
        expect(
          text(1234.56789,
              _FixedFormatter(answer: (_, _) => throw StateError('panne'))),
          '1234.5679 XOF',
        );
      });

      test('port qui abrège : son choix est gardé', () {
        expect(text(1500000.25, const _CompactFormatter()), '1.5 M XOF');
      });
    });

    test('formatRow : la colonne monétaire lit le port de ses seams', () {
      final col = deriveColumns(
        _fields,
        policy: const ZColumnPolicy(
          overrides: <String, ZColumnOverride>{
            'montant': ZColumnOverride(currency: eur),
          },
        ),
        formatting: const ZListFormat(
          numberFormatter: _MarkerNumberFormatter(),
          localeTag: 'fr-FR',
        ),
      ).firstWhere((c) => c.name == 'montant');
      expect(
        col.formatRow(1500000, const <String, Object?>{'devise': 'EUR'}),
        'N<1500000|fr-FR> EUR',
      );
    });
  });

  group('capture — zListFormatOf renseigne réellement les seams', () {
    testWidgets(
        'sous ZcrudScope(numberDisplayFormatter:) et delegate `fr`, la '
        'cellule numérique est mise en forme et le booléen localisé',
        (tester) async {
      ZListFormat? seen;
      final cells = await _mountedCells(
        tester,
        {'montant': 1500000, 'actif': true},
        locale: const Locale('fr', 'FR'),
        numberFormatter: const _MarkerNumberFormatter(),
        onFormatting: (f) => seen = f,
      );
      expect(cells['montant'], 'N<1500000|fr-FR>');
      expect(cells['actif'], 'Oui');
      expect(seen, isNotNull);
      expect(seen!.numberFormatter, isA<_MarkerNumberFormatter>());
      expect(seen!.trueLabel, 'Oui');
      expect(seen!.falseLabel, 'Non');
    });

    testWidgets('sans port injecté : nombre brut sous un arbre',
        (tester) async {
      final cells = await _mountedCells(
        tester,
        {'montant': 1500000.0},
        locale: const Locale('fr'),
      );
      expect(cells['montant'], '1500000.0');
    });
  });

  group('égalité — les nouveaux seams distinguent les colonnes', () {
    test('port de nombres différent ⇒ colonnes inégales', () {
      expect(
        deriveColumns(_fields),
        isNot(equals(deriveColumns(
          _fields,
          formatting:
              const ZListFormat(numberFormatter: _MarkerNumberFormatter()),
        ))),
      );
    });

    test('libellés de booléen différents ⇒ colonnes inégales', () {
      expect(
        deriveColumns(
          _fields,
          formatting: const ZListFormat(trueLabel: 'Oui', falseLabel: 'Non'),
        ),
        isNot(equals(deriveColumns(
          _fields,
          formatting: const ZListFormat(trueLabel: 'Yes', falseLabel: 'Non'),
        ))),
      );
      expect(
        const ZListFormat(falseLabel: 'Non'),
        isNot(equals(const ZListFormat(falseLabel: 'No'))),
      );
    });

    test('libellés de booléen du CHAMP différents ⇒ colonnes inégales', () {
      List<ZListColumn> columns(String trueLabel) => deriveColumns(
            <ZFieldSpec>[
              ZFieldSpec(
                name: 'statut',
                type: EditionFieldType.boolean,
                config: ZBooleanConfig(trueLabel: trueLabel),
              ),
            ],
            formatting: const ZListFormat(trueLabel: 'Oui', falseLabel: 'Non'),
          );
      expect(columns('Ouvert'), isNot(equals(columns('Clos'))));
      expect(columns('Ouvert'), equals(columns('Ouvert')));
      // Le libellé non déclaré reste celui de la liste.
      expect(columns('Ouvert').single.format(false), 'Non');
    });

    test('seams identiques ⇒ colonnes égales (aucun rebuild parasite)', () {
      const f = ZListFormat(
        numberFormatter: _MarkerNumberFormatter(),
        trueLabel: 'Oui',
        falseLabel: 'Non',
      );
      expect(
        deriveColumns(_fields, formatting: f),
        equals(deriveColumns(_fields, formatting: f)),
      );
      expect(f.hashCode, const ZListFormat(
        numberFormatter: _MarkerNumberFormatter(),
        trueLabel: 'Oui',
        falseLabel: 'Non',
      ).hashCode);
    });
  });
}
