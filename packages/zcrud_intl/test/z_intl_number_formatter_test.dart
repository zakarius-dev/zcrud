// Gardes de `ZIntlNumberDisplayFormatter`, implémentation `intl` du port
// `ZNumberDisplayFormatter` de `zcrud_core`.
//
// Les séparateurs de groupe se vérifient par CLASSE (`\s`, un blanc), jamais par
// point de code : `intl` a déjà remplacé U+00A0 par U+202F dans les données
// `fr`, et le referait sans prévenir. Le signe moins, de même : `-` ou U+2212
// selon la locale.
//
// Mesures sur `intl` 0.20.3 qui fondent les cas limites ci-dessous :
// `-0.0` et `-0.0001` sortent « -0 » ; `NaN` sort « NaN » et l'infini « ∞ » ;
// un flottant ≥ 2⁶³ sort PLAFONNÉ (`1e19` → `9,223,372,036,854,775,807`) ;
// `'zz'` et `''` lèvent `ArgumentError`.
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show Intl;
import 'package:zcrud_core/domain.dart'
    show zFixedNumberDisplayTextOf, zNumberDisplayTextOf;
import 'package:zcrud_core/zcrud_core.dart' show ZCurrencyFormat;
import 'package:zcrud_intl/src/presentation/z_intl_number_formatter.dart'
    show
        zDebugIntlNumberFormatterCreations,
        zDebugResetIntlNumberFormatterCache;
import 'package:zcrud_intl/zcrud_intl.dart';

const _formatter = ZIntlNumberDisplayFormatter();

String? _fr(num value) => _formatter.format(value, localeTag: 'fr');
String? _en(num value) => _formatter.format(value, localeTag: 'en');

/// [text] avec un blanc ordinaire pour séparateur, quel que soit celui des
/// données de locale.
String _plain(String text) => text.replaceAll(RegExp(r'\s'), ' ');

void main() {
  setUp(zDebugResetIntlNumberFormatterCache);

  group('groupement des milliers et séparateur décimal selon la locale', () {
    test('fr : groupes séparés par un blanc, virgule décimale', () {
      expect(_fr(1500000), matches(RegExp(r'^1\s500\s000$')));
      expect(_fr(1500000.5), matches(RegExp(r'^1\s500\s000,5$')));
    });

    test('en : groupes séparés par une virgule, point décimal', () {
      expect(_en(1500000), '1,500,000');
      expect(_en(1500000.5), '1,500,000.5');
    });

    test('une étiquette BCP-47 complète suit sa langue', () {
      expect(
        _formatter.format(1500000.5, localeTag: 'fr-FR'),
        _fr(1500000.5),
      );
      expect(_formatter.format(1500000.5, localeTag: 'en-US'), '1,500,000.5');
    });
  });

  group('négatifs et zéro', () {
    test('un négatif garde son signe, groupé comme le positif', () {
      expect(_fr(-1500000.5), matches(RegExp('^[-−]1\\s500\\s000,5\$')));
      expect(_en(-1500000.5), '-1,500,000.5');
      expect(_fr(-0.001), matches(RegExp('^[-−]0,001\$')));
    });

    test('zéro s\'affiche sans signe, y compris -0.0 et un négatif arrondi à '
        'zéro', () {
      expect(_fr(0), '0');
      expect(_fr(0.0), '0');
      expect(_fr(-0.0), '0');
      expect(_en(-0.0), '0');
      expect(_fr(-0.0001), '0');
    });
  });

  group('valeurs non finies ou hors de la portée exacte d\'intl', () {
    test('NaN et infinis : le formateur décline, le socle rend la valeur '
        'brute', () {
      for (final value in <double>[
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(_fr(value), isNull, reason: '$value');
        expect(
          zNumberDisplayTextOf(_formatter, value, localeTag: 'fr'),
          '$value',
        );
      }
    });

    test('un flottant ≥ 2⁶³ est décliné plutôt qu\'affiché faux ; juste '
        'en deçà, il est groupé', () {
      expect(_en(1e19), isNull);
      expect(_en(-1e21), isNull);
      expect(zNumberDisplayTextOf(_formatter, 1e21, localeTag: 'en'), '1e+21');
      expect(_en(9.2e18), '9,200,000,000,000,000,000');
    });
  });

  group('entrées nulles ou non numériques : repli du socle', () {
    test('null, texte libre, booléen : rendus bruts, jamais formatés', () {
      expect(zNumberDisplayTextOf(_formatter, null, localeTag: 'fr'), 'null');
      expect(zNumberDisplayTextOf(_formatter, 'abc', localeTag: 'fr'), 'abc');
      expect(zNumberDisplayTextOf(_formatter, '', localeTag: 'fr'), '');
      expect(zNumberDisplayTextOf(_formatter, true, localeTag: 'fr'), 'true');
    });

    test('une chaîne numérique est convertie par le socle puis groupée', () {
      expect(
        zNumberDisplayTextOf(_formatter, '1500000.5', localeTag: 'fr'),
        matches(RegExp(r'^1\s500\s000,5$')),
      );
    });
  });

  group('locale', () {
    test('étiquette inconnue d\'intl : décline, le socle rend la valeur '
        'brute', () {
      expect(_formatter.format(1500000, localeTag: 'zz'), isNull);
      expect(_formatter.format(1500000, localeTag: ''), isNull);
      expect(
        zNumberDisplayTextOf(_formatter, 1500000, localeTag: 'zz'),
        '1500000',
      );
    });

    test('sans étiquette : la locale courante d\'intl, relue à chaque appel',
        () {
      final previous = Intl.defaultLocale;
      addTearDown(() => Intl.defaultLocale = previous);
      Intl.defaultLocale = 'en_US';
      expect(_formatter.format(1500000.5), '1,500,000.5');
      Intl.defaultLocale = 'fr';
      expect(
        _formatter.format(1500000.5),
        matches(RegExp(r'^1\s500\s000,5$')),
      );
    });
  });

  group('précision', () {
    test('par défaut, celle de la locale : aucune décimale imposée, trois au '
        'plus', () {
      expect(_fr(12.0), '12');
      expect(_fr(0.30000000000000004), '0,3');
      expect(_fr(1.23456), '1,235');
    });

    test('maximumFractionDigits arrondit au nombre de décimales demandé', () {
      const oneDigit = ZIntlNumberDisplayFormatter(maximumFractionDigits: 1);
      expect(oneDigit.format(1.234, localeTag: 'fr'), '1,2');
      const none = ZIntlNumberDisplayFormatter(maximumFractionDigits: 0);
      expect(
        none.format(1500000.4, localeTag: 'fr'),
        matches(RegExp(r'^1\s500\s000$')),
      );
    });

    test('minimumFractionDigits complète par des zéros', () {
      const twoDigits = ZIntlNumberDisplayFormatter(
        minimumFractionDigits: 2,
        maximumFractionDigits: 2,
      );
      expect(
        twoDigits.format(1500000, localeTag: 'fr'),
        matches(RegExp(r'^1\s500\s000,00$')),
      );
      expect(twoDigits.format(1500000.5, localeTag: 'en'), '1,500,000.50');
    });

    // À partir de 19 décimales, `intl` affiche un AUTRE nombre (mesuré :
    // `1500000.5` → `1,500,001.42…`) : la précision est bornée à 15 dès la
    // construction. Les valeurs passent par des variables pour que l'appel
    // ne soit pas `const` — un appel `const` refuserait de compiler.
    test('une précision hors de 0..15, ou un minimum au-dessus du maximum, '
        'est refusée', () {
      var digits = 16;
      expect(() => ZIntlNumberDisplayFormatter(maximumFractionDigits: digits),
          throwsA(isA<AssertionError>()));
      expect(() => ZIntlNumberDisplayFormatter(minimumFractionDigits: digits),
          throwsA(isA<AssertionError>()));
      digits = -1;
      expect(() => ZIntlNumberDisplayFormatter(maximumFractionDigits: digits),
          throwsA(isA<AssertionError>()));
      expect(() => ZIntlNumberDisplayFormatter(minimumFractionDigits: digits),
          throwsA(isA<AssertionError>()));
      digits = 3;
      expect(
        () => ZIntlNumberDisplayFormatter(
          minimumFractionDigits: digits,
          maximumFractionDigits: digits - 1,
        ),
        throwsA(isA<AssertionError>()),
      );
      // Contre-témoin : les bornes elles-mêmes sont acceptées.
      digits = 15;
      expect(
        ZIntlNumberDisplayFormatter(
          minimumFractionDigits: digits,
          maximumFractionDigits: digits,
        ).format(1.5, localeTag: 'en'),
        '1.500000000000000',
      );
    });
  });

  // Sans la capacité de précision imposée, le port garde ses trois décimales :
  // le socle voit la perte et retombe sur le montant BRUT (`1234.5679`), exact
  // mais sans groupement ni séparateur de la locale.
  group('décimales déclarées', () {
    String fixed(
      num value,
      int digits, {
      String locale = 'fr',
      ZIntlNumberDisplayFormatter formatter = _formatter,
    }) =>
        _plain(zFixedNumberDisplayTextOf(
          formatter,
          value,
          fractionDigits: digits,
          localeTag: locale,
        ));

    test('quatre décimales : groupées et localisées, en fr et en en', () {
      expect(fixed(1234.56789, 4), '1 234,5679');
      expect(fixed(1234.56789, 4, locale: 'en'), '1,234.5679');
    });

    test('zéros de fin compris, y compris sur un entier', () {
      expect(fixed(1500.5, 2), '1 500,50');
      expect(fixed(1500000, 2, locale: 'en'), '1,500,000.00');
      expect(fixed(1234.5, 0, locale: 'en'), '1,235');
    });

    test('la déclaration l\'emporte sur la précision de l\'instance', () {
      const two = ZIntlNumberDisplayFormatter(
        minimumFractionDigits: 2,
        maximumFractionDigits: 2,
      );
      expect(fixed(1234.56789, 4, formatter: two), '1 234,5679');
      expect(fixed(1234.56789, 0, formatter: two), '1 235');
    });

    test('un négatif arrondi à zéro perd son signe', () {
      expect(fixed(-0.00001, 4), '0,0000');
      expect(fixed(-1234.56789, 4, locale: 'en'), '-1,234.5679');
    });

    test('décline ce qu\'il ne sait pas rendre exactement', () {
      String? of(num v, int d, [String l = 'fr']) =>
          _formatter.formatFixed(v, fractionDigits: d, localeTag: l);
      expect(of(1.5, 15), isNotNull);
      expect(of(1.5, 16), isNull);
      expect(of(1.5, -1), isNull);
      expect(of(double.nan, 2), isNull);
      expect(of(1e19, 2), isNull);
      expect(of(1.5, 2, 'zz'), isNull);
    });

    test('par une colonne de montants : `ZCurrencyFormat.decimalDigits`', () {
      const currency = ZCurrencyFormat(fallbackCode: 'XOF', decimalDigits: 4);
      String text(String locale) => _plain(currency.textFor(
            1234.56789,
            const <String, Object?>{},
            numberFormatter: _formatter,
            localeTag: locale,
          ));
      expect(text('fr'), '1 234,5679 XOF');
      expect(text('en'), '1,234.5679 XOF');
    });
  });

  group('mémoïsation', () {
    test('un format par (locale, précision) : deux appels de même locale ne '
        'construisent qu\'un format', () {
      expect(zDebugIntlNumberFormatterCreations, 0);
      _fr(1500000);
      _fr(42.5);
      expect(zDebugIntlNumberFormatterCreations, 1,
          reason: 'le second appel `fr` doit réutiliser le format mémoïsé');
      _en(1500000);
      expect(zDebugIntlNumberFormatterCreations, 2);
      _fr(7);
      expect(zDebugIntlNumberFormatterCreations, 2);
      // Une autre précision est un autre format…
      const ZIntlNumberDisplayFormatter(maximumFractionDigits: 1)
          .format(1.25, localeTag: 'fr');
      expect(zDebugIntlNumberFormatterCreations, 3);
      // … et une locale refusée n'est pas retentée à chaque cellule.
      _formatter.format(1, localeTag: 'zz');
      _formatter.format(2, localeTag: 'zz');
      expect(zDebugIntlNumberFormatterCreations, 4);
    });
  });

  group('égalité de valeur', () {
    // Instances non `const` : deux `const` identiques seraient la MÊME.
    ZIntlNumberDisplayFormatter of(int? minimum, int? maximum) =>
        ZIntlNumberDisplayFormatter(
          minimumFractionDigits: minimum,
          maximumFractionDigits: maximum,
        );

    test('même précision : égaux, même hashCode, sans être la même instance',
        () {
      expect(identical(of(2, 4), of(2, 4)), isFalse);
      expect(of(2, 4), of(2, 4));
      expect(of(2, 4).hashCode, of(2, 4).hashCode);
      expect(of(null, null), const ZIntlNumberDisplayFormatter());
    });

    test('une borne différente les distingue', () {
      expect(of(2, 4), isNot(of(1, 4)));
      expect(of(2, 4), isNot(of(2, 3)));
      expect(of(2, null), isNot(of(null, null)));
    });
  });
}
