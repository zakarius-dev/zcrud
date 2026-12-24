/// L'aller-retour entre le HTML persisté et le contenu édité ne perd rien.
@TestOn('vm')
library;

import 'dart:convert';

import 'package:flutter_quill/flutter_quill.dart' show Document;
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_html/src/data/z_html_document.dart';
import 'package:zcrud_html/src/data/z_html_dom.dart';
import 'package:zcrud_html/src/data/z_html_signature.dart';

import 'support/z_html_corpus.dart';

List<String> _signature(String html) => zHtmlSignature(zParseHtml(html));

const String _mark = '\u2042';

/// Fait passer [ops] par un vrai document de l'éditeur.
ZHtmlOps _throughEditor(ZHtmlOps ops) => <Map<String, dynamic>>[
      for (final Object? op in jsonDecode(jsonEncode(
        Document.fromDelta(Delta.fromJson(ops)).toDelta().toJson(),
      )) as List<Object?>)
        op! as Map<String, dynamic>,
    ];

/// Touche chaque ligne non vide, ce qui interdit de la réémettre à l'identique.
ZHtmlOps _touchEveryLine(ZHtmlOps ops) {
  final ZHtmlOps out = <Map<String, dynamic>>[];
  bool empty = true;
  for (final Map<String, dynamic> op in ops) {
    final Object? insert = op['insert'];
    if (insert is! String) {
      out.add(op);
      empty = false;
      continue;
    }
    final Object? attributes = op['attributes'];
    void add(String text) => out.add(<String, dynamic>{
          'insert': text,
          'attributes': ?attributes,
        });
    for (final RegExpMatch m in RegExp(r'\n|[^\n]+').allMatches(insert)) {
      if (m.group(0) != '\n') {
        empty = false;
      } else if (empty) {
        // Reste vide.
      } else {
        empty = true;
        out.add(<String, dynamic>{'insert': _mark});
      }
      add(m.group(0)!);
    }
  }
  return out;
}

void main() {
  group('corpus', () {
    kZHtmlCorpus.forEach((String name, String html) {
      test('$name : ouvert puis enregistré sans modification', () {
        final ZHtmlDocument document = ZHtmlDocument.parse(html);
        expect(document.write(_throughEditor(document.ops)), html);
      });

      test('$name : une ligne ajoutée ne change rien au reste', () {
        final ZHtmlDocument document = ZHtmlDocument.parse(html);
        final String written = document.write(<Map<String, dynamic>>[
          ..._throughEditor(document.ops),
          <String, dynamic>{'insert': 'AJOUT\n'},
        ]);
        expect(written, endsWith('<p>AJOUT</p>'));
        final String rest =
            written.substring(0, written.length - '<p>AJOUT</p>'.length);
        if (name == 'document complet' || name == 'cellule orpheline') {
          expect(rest, html);
        } else {
          expect(_signature(rest), _signature(html));
        }
      });

      test('$name : toutes les lignes réécrites, contenu intact', () {
        final ZHtmlDocument document = ZHtmlDocument.parse(html);
        final String written =
            document.write(_touchEveryLine(_throughEditor(document.ops)));
        expect(written, contains(_mark));
        final String cleaned =
            written.replaceAll('<p>$_mark</p>', '').replaceAll(_mark, '');
        if (name == 'document complet' || name == 'cellule orpheline') {
          expect(cleaned, html);
        } else {
          expect(_signature(cleaned), _signature(html));
        }
      });
    });
  });

  group('ce qui reste modifiable', () {
    List<String> fragments(String html) => <String>[
          for (final Map<String, dynamic> op in ZHtmlDocument.parse(html).ops)
            if (op['insert'] case final Map<String, dynamic> data)
              if (ZHtmlFragment.tryParse(data[kZHtmlFragmentKey])
                  case final ZHtmlFragment f when f.block)
                f.html,
        ];

    test('seuls ces contenus deviennent des blocs conservés', () {
      // Tout conserver en bloc ne perdrait rien non plus, mais ne serait plus
      // un éditeur.
      expect(
        <String>{
          for (final MapEntry<String, String> e in kZHtmlCorpus.entries)
            if (fragments(e.value).isNotEmpty) e.key,
        },
        <String>{
          'liste riche',
          'pre coloré',
          'filet',
          'tableau summernote',
          'tableau fusionné',
          'figure',
          'détails et définitions',
          'relatif dans absolu',
          'document complet',
          'cellule orpheline',
        },
      );
    });

    test('un bloc non présentable ne fige pas ses voisins', () {
      const String inner = '<p><span style="font-size: 18px"><span '
          'style="font-size: 1.2em">x</span></span></p>';
      expect(fragments('<div class="page"><p>a</p>$inner<p>b</p></div>'),
          <String>[inner]);
    });
  });

  test('une ligne neuve entre deux lignes d’un conteneur y entre', () {
    final ZHtmlDocument document =
        ZHtmlDocument.parse('<div class="page"><p>un</p><p>deux</p></div>');
    expect(
      document.write(<Map<String, dynamic>>[
        ...document.ops.take(2),
        <String, dynamic>{'insert': 'neuve\n'},
        ...document.ops.skip(2),
      ]),
      '<div class="page"><p>un</p><p>neuve</p><p>deux</p></div>',
    );
  });
}
