// AC9/AC10/AC11/AC12 — Gates d'isolation (AD-1/AD-12/AD-13), rejoués comme
// tests. Étendus E11b-2 (AI-E10-2 : garde grep cwd-robuste + strip-comment,
// denylist complète, couverture des nouveaux fichiers `z_currency_*`/`z_state_*`/
// `z_subdivision_*`/`z_money*`/`z_option_picker_*`) :
//   - `zcrud_core/pubspec.yaml` ne tire AUCUNE lib intl/téléphone/devise ;
//   - la lib téléphone n'est déclarée qu'au `pubspec.yaml` de `zcrud_intl` et
//     reste CONFINÉE à `z_phone_codec.dart` ;
//   - AUCUNE nouvelle lib intl/devise lourde ajoutée (`intl`/`money2`/
//     `currency_picker`…) ;
//   - le barrel n'exporte AUCUN symbole de lib tierce (voie confinée) ;
//   - aucun secret/clé/endpoint/`badCertificateCallback` dans `lib/` ;
//   - aucun inset/alignement/couleur non directionnel ou codé en dur (AD-13),
//     comparé sur du source **dé-commenté** (strip-comment : un motif en
//     commentaire ne déclenche PAS de faux positif).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/z_sources.dart' show stripComments;

const _intlLibs = <String>[
  'phone_numbers_parser',
  'libphonenumber_plugin',
  'dlibphonenumber',
  'intl_phone_field',
  'intl_phone_number_input',
  'country_picker',
  'country_code_picker',
];

/// Libs lourdes intl/devise/formatage à NE PAS ajouter (E11b-2, AD-1/AD-12) :
/// devise/états sont servis par des assets JSON bundlés, pas par une dép runtime.
const _bannedHeavyLibs = <String>[
  // ⚠️ CR-DODLP-GAP3BIS : `intl` reste interdit à `zcrud_core` (AD-1) et aux
  // fichiers domaine pur-Dart, mais il est désormais AUTORISÉ comme dépendance
  // déclarée de `zcrud_intl` — cf. `_bannedHeavyLibsInIntl` et la justification
  // qui l'accompagne.
  'intl',
  'money2',
  'currency_picker',
  'currency_text_input_formatter',
  'flutter_money_formatter',
  'world_countries',
];

/// Libs lourdes interdites **au pubspec de `zcrud_intl`** (CR-DODLP-GAP3BIS).
///
/// = [_bannedHeavyLibs] MOINS `intl`. La liste d'origine bannissait `intl` au
/// titre de la devise et des subdivisions (E11b-2) : ces catalogues-là sont
/// servis par des **assets JSON bundlés**, et cette règle est INCHANGÉE.
///
/// `intl` entre ici pour un besoin que ces assets ne couvrent pas : le
/// FORMATAGE localisé des dates et des nombres (ports `ZDateDisplayFormatter`
/// et `ZNumberDisplayFormatter` de `zcrud_core`). Noms de mois/jours,
/// groupement des milliers et séparateur décimal sont des **données de locale
/// CLDR** ; les écrire dans le paquet violerait FR-26. Trois garde-fous
/// compensent l'ouverture :
///  1. `zcrud_core` reste interdit d'`intl` — assertion ci-dessous inchangée,
///     elle porte toujours [_bannedHeavyLibs] au complet ;
///  2. `intl` est CONFINÉ aux deux formateurs, `z_intl_date_formatter.dart` et
///     `z_intl_number_formatter.dart` (garde G17 dans
///     `z_intl_date_formatter_test.dart`, patron `phone_numbers_parser`) ;
///  3. le barrel principal n'expose toujours AUCUN symbole `intl` — assertion
///     ci-dessous inchangée. Le formateur de dates est servi par un point
///     d'entrée séparé (`lib/date_formatter.dart`) ; celui des nombres est
///     exporté par le barrel, sans aucun type `intl` dans sa signature.
const _bannedHeavyLibsInIntl = <String>[
  'money2',
  'currency_picker',
  'currency_text_input_formatter',
  'flutter_money_formatter',
  'world_countries',
];

/// DP-8 (gap B10) : libs réseau/géocodage à NE PAS ajouter — le seam
/// [ZPlaceSearchProvider] est **vide de tout réseau** (l'implémentation vit hors
/// package, AD-12 : ZÉRO clé/endpoint/réseau dans `zcrud_intl`).
const _bannedNetworkLibs = <String>[
  'http',
  'dio',
  'google_maps_webservice',
  'flutter_google_places',
  'google_places_flutter',
  'google_maps_flutter',
  'geocoding',
];

/// DP-8 : fichiers domaine **pur-Dart** (codec + seam) — aucune lib lourde,
/// aucun Flutter (AD-14).
/// DP-20 : `z_national_phone_validator.dart` rejoint la denylist — validateur
/// national **pur-Dart** (AD-14), aucun Flutter/`phone_numbers_parser` (AC8).
const _pureDartDomainFiles = <String>[
  'z_address_codec.dart',
  'z_place_search_provider.dart',
  'z_national_phone_validator.dart',
];

/// Lecture **cwd-robuste** : le gate doit passer que `flutter test` soit lancé à
/// la racine du workspace OU dans le dossier du package.
String _read(String path) {
  final candidates = <String>[path, '../../$path', _underPackage(path)];
  for (final c in candidates) {
    final f = File(c);
    if (f.existsSync()) return f.readAsStringSync();
  }
  fail('Fichier introuvable pour le gate : $path');
}

/// Traduit un chemin repo-relatif en chemin package-relatif (cwd = package).
String _underPackage(String repoPath) {
  const prefix = 'packages/zcrud_intl/';
  return repoPath.startsWith(prefix) ? repoPath.substring(prefix.length) : repoPath;
}

Directory _libDir() => Directory('packages/zcrud_intl/lib').existsSync()
    ? Directory('packages/zcrud_intl/lib')
    : Directory('lib');

/// Supprime les commentaires Dart (`// …` et `/* … */`) pour que les gardes de
/// motifs ne matchent PAS un exemple cité en commentaire (AI-E10-2).
///
/// 🔴 P0D2 : déléguée à `support/z_sources.dart` — l'ancienne implémentation
/// locale (regex bloc appliquée AVANT le retrait des `//`, sans égard aux
/// littéraux de chaîne) était piégée par un dartdoc citant littéralement
/// `packages/*/lib` : le `/*` accidentel avalait tout le code jusqu'au
/// prochain `*/` du fichier, rendant la garde silencieusement vacuelle.
String _stripComments(String src) => stripComments(src);

Iterable<File> _dartFiles() =>
    _libDir().listSync(recursive: true).whereType<File>().where(
          (e) => e.path.endsWith('.dart'),
        );

void main() {
  group('AC11 — isolation : zcrud_core ne tire AUCUNE lib intl/téléphone/devise',
      () {
    test('pubspec de zcrud_core sans dépendance intl/téléphone', () {
      final core = _read('packages/zcrud_core/pubspec.yaml');
      for (final lib in <String>[..._intlLibs, ..._bannedHeavyLibs]) {
        expect(core.contains('$lib:'), isFalse,
            reason: 'zcrud_core ne doit PAS dépendre de $lib (AD-1)');
      }
    });

    test('la lib téléphone est déclarée dans le pubspec de zcrud_intl', () {
      final intl = _read('packages/zcrud_intl/pubspec.yaml');
      expect(intl.contains('phone_numbers_parser:'), isTrue);
    });

    // CR-DODLP-PHONE-NATIF (2026-08-10) : le paquet de RENDU est absorbé par
    // `zcrud_intl` (comme `flutter_quill` par `zcrud_markdown`). Il doit être
    // déclaré ICI — et le rester interdit à `zcrud_core` (assertion ci-dessus,
    // inchangée : `intl_phone_number_input` est dans `_intlLibs`).
    test('le paquet de RENDU téléphone est déclaré au pubspec de zcrud_intl',
        () {
      final intl = _read('packages/zcrud_intl/pubspec.yaml');
      expect(
        RegExp(r'^\s+intl_phone_number_input:', multiLine: true).hasMatch(intl),
        isTrue,
        reason: 'le rendu natif doit être fourni par zcrud_intl, pas réimporté '
            'par chaque app hôte (AD-1/AD-7)',
      );
    });

    test('AUCUNE nouvelle lib intl/devise lourde ajoutée à zcrud_intl (E11b-2)',
        () {
      final intl = _read('packages/zcrud_intl/pubspec.yaml');
      for (final lib in _bannedHeavyLibsInIntl) {
        expect(RegExp('^\\s+$lib:', multiLine: true).hasMatch(intl), isFalse,
            reason: 'zcrud_intl ne doit PAS ajouter $lib (assets JSON bundlés — '
                'AD-1/AD-12)');
      }
    });

    test('les assets intl ne sont déclarés qu\'au pubspec de zcrud_intl', () {
      final intl = _read('packages/zcrud_intl/pubspec.yaml');
      expect(intl.contains('assets/countries.json'), isTrue);
      expect(intl.contains('assets/currencies.json'), isTrue);
      expect(intl.contains('assets/subdivisions.json'), isTrue);
      final core = _read('packages/zcrud_core/pubspec.yaml');
      expect(core.contains('countries.json'), isFalse);
      expect(core.contains('currencies.json'), isFalse);
      expect(core.contains('subdivisions.json'), isFalse);
    });
  });

  group('AC11 — signature : barrel principal sans symbole de lib tierce', () {
    test('lib/zcrud_intl.dart n\'exporte/n\'importe aucune lib intl/devise', () {
      final barrel = _read('packages/zcrud_intl/lib/zcrud_intl.dart');
      final directives = barrel
          .split('\n')
          .where((l) {
            final t = l.trimLeft();
            return t.startsWith('export ') || t.startsWith('import ');
          })
          .join('\n');
      for (final lib in <String>[..._intlLibs, ..._bannedHeavyLibs]) {
        expect(directives.contains('package:$lib'), isFalse,
            reason: 'le barrel ne doit pas exposer $lib (AD-1)');
      }
      // Le pont confiné + le picker inline interne ne sont PAS exportés.
      expect(directives.contains('z_phone_codec'), isFalse);
      expect(directives.contains('z_country_picker_field'), isFalse);
      expect(directives.contains('z_option_picker_field'), isFalse);
    });

    test('un seul fichier importe phone_numbers_parser (confinement AD-1)', () {
      final importers = <String>[];
      for (final e in _dartFiles()) {
        final src = _stripComments(e.readAsStringSync());
        if (RegExp(r'''import\s+['"]package:phone_numbers_parser''')
            .hasMatch(src)) {
          importers.add(e.path);
        }
      }
      expect(importers, hasLength(1),
          reason: 'phone_numbers_parser doit être confiné à z_phone_codec.dart '
              '(trouvé: $importers)');
      expect(importers.single.endsWith('z_phone_codec.dart'), isTrue);
    });

    // CR-DODLP-PHONE-NATIF : garde SYMÉTRIQUE de la précédente pour le paquet
    // de rendu. Elle mord dans les DEUX sens : elle rougit si un second fichier
    // importe le paquet (fuite) ET si le pont cesse de l'importer (le rendu ne
    // viendrait plus du paquet). Elle couvre aussi les imports d'implémentation
    // (`package:intl_phone_number_input/src/…`).
    test('un seul fichier importe intl_phone_number_input (confinement AD-1)',
        () {
      final importers = <String>[];
      for (final e in _dartFiles()) {
        final src = _stripComments(e.readAsStringSync());
        if (RegExp(r'''import\s+['"]package:intl_phone_number_input''')
            .hasMatch(src)) {
          importers.add(e.path);
        }
      }
      expect(importers, hasLength(1),
          reason: 'intl_phone_number_input doit être confiné à '
              'z_intl_phone_input_bridge.dart (trouvé: $importers)');
      expect(importers.single.endsWith('z_intl_phone_input_bridge.dart'), isTrue);
    });

    // Le pont n'est PAS exporté, et AUCUN type du paquet n'apparaît dans une
    // signature publique — la preuve est faite sur le SOURCE dé-commenté de tout
    // `lib/` hors du pont : les noms de types du paquet n'y figurent nulle part.
    test('aucun type du paquet de rendu hors du pont (valeur/API neutres)', () {
      const leakingTypes = <String>[
        'InternationalPhoneNumberInput',
        'SelectorConfig',
        'PhoneInputSelectorType',
      ];
      for (final e in _dartFiles()) {
        if (e.path.endsWith('z_intl_phone_input_bridge.dart')) continue;
        final src = _stripComments(e.readAsStringSync());
        for (final t in leakingTypes) {
          expect(src.contains(t), isFalse,
              reason: 'type du paquet de rendu ($t) fuit hors du pont dans '
                  '${e.path} (AD-1)');
        }
      }
      final barrel = _read('packages/zcrud_intl/lib/zcrud_intl.dart');
      expect(barrel.contains('z_intl_phone_input_bridge'), isFalse,
          reason: 'le pont ne doit JAMAIS être exporté par le barrel (AD-1)');
    });
  });

  group('AC12 — secrets : aucune clé/endpoint/badCertificate dans lib/', () {
    test('aucun secret ni badCertificateCallback', () {
      final googleKey = RegExp('AIza' r'[0-9A-Za-z_\-]{35}');
      final badCert = RegExp(r'badCertificateCallback\s*(=>|=)');
      final httpUrl = RegExp(r'https?://[a-zA-Z0-9.\-]+');
      for (final e in _dartFiles()) {
        final src = _stripComments(e.readAsStringSync());
        expect(googleKey.hasMatch(src), isFalse,
            reason: 'clé Google en dur interdite dans ${e.path}');
        expect(badCert.hasMatch(src), isFalse,
            reason: 'badCertificateCallback interdit dans ${e.path}');
        expect(httpUrl.hasMatch(src), isFalse,
            reason: 'endpoint réseau en dur interdit (hors-ligne) dans '
                '${e.path}');
      }
    });
  });

  group('DP-8 — seam recherche géo : ZÉRO clé/endpoint/réseau (AD-12)', () {
    test('pubspec de zcrud_intl ne déclare AUCUNE lib réseau/géocodage', () {
      final intl = _read('packages/zcrud_intl/pubspec.yaml');
      for (final lib in _bannedNetworkLibs) {
        expect(RegExp('^\\s+$lib:', multiLine: true).hasMatch(intl), isFalse,
            reason: 'zcrud_intl ne doit PAS ajouter $lib (le seam est vide de '
                'tout réseau — AD-12)');
      }
    });

    test('aucun fichier lib/ n\'importe une lib réseau/géocodage', () {
      for (final e in _dartFiles()) {
        final src = _stripComments(e.readAsStringSync());
        for (final lib in _bannedNetworkLibs) {
          expect(src.contains('package:$lib/'), isFalse,
              reason: 'import réseau interdit ($lib) dans ${e.path} — le seam '
                  'DP-8 reste agnostique (AD-12)');
        }
      }
    });

    test('le barrel n\'expose AUCUNE lib réseau/géocodage', () {
      final barrel = _read('packages/zcrud_intl/lib/zcrud_intl.dart');
      for (final lib in _bannedNetworkLibs) {
        expect(barrel.contains('package:$lib'), isFalse,
            reason: 'le barrel ne doit pas exposer $lib (AD-1/AD-12)');
      }
    });

    test('codec + seam sont pur-Dart (aucun Flutter, AD-14)', () {
      for (final name in _pureDartDomainFiles) {
        final matches =
            _dartFiles().where((e) => e.path.endsWith(name)).toList();
        expect(matches, hasLength(1),
            reason: 'fichier domaine DP-8 manquant : $name');
        final src = _stripComments(matches.single.readAsStringSync());
        expect(src.contains('package:flutter/'), isFalse,
            reason: '$name (couche domaine) ne doit importer AUCUN Flutter '
                '(AD-14)');
        for (final lib in <String>[..._bannedNetworkLibs, ..._bannedHeavyLibs]) {
          expect(src.contains('package:$lib/'), isFalse,
              reason: '$name ne doit importer aucune lib lourde ($lib)');
        }
      }
    });
  });

  group('AD-13 — audit statique RTL/couleur (strip-comment, cwd-robuste)', () {
    test('lib/ sans motif non directionnel ni couleur codée en dur', () {
      final banned = <RegExp>[
        RegExp(r'EdgeInsets\.only\([^)]*\b(left|right)\s*:'),
        RegExp(r'Alignment\.center(Left|Right)\b'),
        RegExp(r'TextAlign\.(left|right)\b'),
        RegExp(r'Positioned\([^)]*\b(left|right)\s*:'),
        RegExp(r'\bColors\.'),
        RegExp(r'Color\(0x'),
      ];
      for (final e in _dartFiles()) {
        // strip-comment (AI-E10-2) : un motif cité en commentaire ne compte pas.
        final src = _stripComments(e.readAsStringSync());
        for (final re in banned) {
          expect(re.hasMatch(src), isFalse,
              reason: 'motif interdit (AD-13) dans ${e.path} : ${re.pattern}');
        }
      }
    });

    test('lib/ n\'importe aucun gestionnaire d\'état (AD-2/AD-15)', () {
      final managers = <String>[
        'package:flutter_riverpod',
        'package:riverpod',
        'package:get/',
        'package:provider/',
      ];
      for (final e in _dartFiles()) {
        final src = _stripComments(e.readAsStringSync());
        for (final m in managers) {
          expect(src.contains(m), isFalse,
              reason: 'gestionnaire d\'état interdit dans ${e.path} : $m');
        }
      }
    });
  });
}
