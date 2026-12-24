/// Ce qui était inerte à la lecture le reste après écriture.
///
/// `html` 0.15.6 réémet sans échappement le texte d'un `<style>` ou d'un
/// `<script>` placé dans un contenu étranger : le texte y redevient du
/// balisage. Une application peut être tenue à cette version ; le paquet ne
/// s'en remet donc jamais à elle pour écrire.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:html/dom.dart' as dom;
import 'package:zcrud_html/src/data/z_html_document.dart';
import 'package:zcrud_html/src/data/z_html_dom.dart';
import 'package:zcrud_html/src/presentation/z_html_session.dart';
import 'package:zcrud_html/src/presentation/z_html_surface.dart';

const List<String> _inert = <String>[
  '<svg><style>&lt;img src=x onerror=alert(1)&gt;</style></svg>',
  '<svg><script>&lt;/script&gt;&lt;img src=x onerror=alert(1)&gt;</script>'
      '</svg>',
  '<math><style>&lt;img src=x onerror=alert(1)&gt;</style></math>',
  '<p title="&lt;img src=x onerror=alert(1)&gt;">a</p>',
  '<p>&lt;img src=x onerror=alert(1)&gt;</p>',
];

int _images(Iterable<dom.Node> nodes) => nodes.fold(
      0,
      (int n, dom.Node node) =>
          n +
          (node is dom.Element && node.localName == 'img' ? 1 : 0) +
          _images(node.nodes),
    );

void main() {
  for (final String html in _inert) {
    test('inerte après modification : $html', () {
      expect(_images(zParseHtml(html)), 0, reason: 'inerte au départ');
      expect(_images(zParseHtml(zSerializeHtml(zParseHtml(html)))), 0);
      final ZHtmlDocument document = ZHtmlDocument.parse(html);
      final String written = document.write(<Map<String, dynamic>>[
        <String, dynamic>{'insert': 'x'},
        ...document.ops,
      ]);
      expect(_images(zParseHtml(written)), 0, reason: written);
      expect(RegExp('<img', caseSensitive: false).hasMatch(written), isFalse);
    });
  }

  test('un texte tapé n’est jamais du balisage', () {
    expect(
      ZHtmlDocument.parse('').write(<Map<String, dynamic>>[
        <String, dynamic>{'insert': '<img src=x onerror=alert(1)>\n'},
      ]),
      '<p>&lt;img src=x onerror=alert(1)&gt;</p>',
    );
  });

  test('le collage retire scripts, gestionnaires et adresses actives', () {
    final String clean = zCleanPastedHtml(
      '<meta charset="utf-8"><!--x--><p onclick="a()" class="c">t'
      '<a href=" JavaScript:a()">l</a><a href="https://e.org">m</a>'
      '<script>a()</script></p>',
    );
    expect(clean,
        '<p class="c">t<a>l</a><a href="https://e.org">m</a></p>');
  });

  test('seuls les schémas sûrs s’ouvrent', () {
    expect(zIsSafeLink(Uri.parse('https://e.org')), isTrue);
    expect(zIsSafeLink(Uri.parse('mailto:a@e.org')), isTrue);
    expect(zIsSafeLink(Uri.parse('javascript:alert(1)')), isFalse);
    expect(zIsSafeLink(Uri.parse('file:///etc/passwd')), isFalse);
    expect(zIsSafeLink(Uri.parse('intent://x')), isFalse);
  });

  test('aucune écriture par le sérialiseur de `html`', () {
    final RegExp unsafe = RegExp(r'\.(outerHtml|innerHtml)\b');
    final List<File> sources = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((File f) => f.path.endsWith('.dart'))
        .toList();
    expect(sources.length, greaterThan(5));
    for (final File f in sources) {
      expect(unsafe.hasMatch(f.readAsStringSync()), isFalse, reason: f.path);
    }
  });
}
