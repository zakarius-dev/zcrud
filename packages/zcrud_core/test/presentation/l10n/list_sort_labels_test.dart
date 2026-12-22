// Les quatre libellés du tri d'en-tête existent en anglais ET en français,
// sont localisés (pas la clé brute, pas le même texte dans les deux langues),
// et restent distincts entre eux — un lecteur d'écran doit pouvoir dire
// « croissant » et « décroissant » sans ambiguïté.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';

const _keys = <String>[
  'list.sort.none',
  'list.sort.ascending',
  'list.sort.descending',
  'list.sort.hint',
];

Future<ZcrudLocalizations> _load(String languageCode) =>
    const ZcrudLocalizationsDelegate().load(Locale(languageCode));

void main() {
  for (final languageCode in <String>['en', 'fr']) {
    test('[$languageCode] les quatre clés de tri sont livrées et résolues',
        () async {
      final l10n = await _load(languageCode);
      for (final key in _keys) {
        final text = l10n.maybeResolve(key);
        expect(text, isNotNull, reason: '[$languageCode] $key absente');
        expect(text, isNotEmpty, reason: '[$languageCode] $key vide');
        expect(text, isNot(key), reason: '[$languageCode] $key non traduite');
      }
      final texts = <String>{for (final key in _keys) l10n.resolve(key)};
      expect(texts, hasLength(_keys.length),
          reason: '[$languageCode] deux états de tri annoncés à l\'identique');
    });
  }

  test('les libellés français ne sont pas les libellés anglais', () async {
    final en = await _load('en');
    final fr = await _load('fr');
    for (final key in _keys) {
      expect(fr.resolve(key), isNot(en.resolve(key)),
          reason: '$key : le français retomberait sur l\'anglais');
    }
  });
}
