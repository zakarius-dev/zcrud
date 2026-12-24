/// Rendu `ZHtmlView` DÉFENSIF (AD-10) : HTML valide /
/// vide / corrompu / non-`String` ⇒ AUCUN `throw`, rendu présent ; et grep
/// négatif d'un type tiers dans le barrel public.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_html/zcrud_html.dart';

import 'support/z_sources.dart' show stripComments;

Widget _host(Widget child) => MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

void main() {
  group('🎯 AC5 — rendu HTML défensif (AD-10, jamais de throw)', () {
    testWidgets('HTML valide ⇒ rendu présent, aucun throw', (tester) async {
      await tester.pumpWidget(
        _host(const ZHtmlView(html: '<p>Bonjour <b>monde</b></p>', label: 'x')),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(ZHtmlView), findsOneWidget);
    });

    testWidgets('HTML vide ⇒ rendu présent, aucun throw', (tester) async {
      await tester.pumpWidget(_host(const ZHtmlView(html: '')));
      expect(tester.takeException(), isNull);
      expect(find.byType(ZHtmlView), findsOneWidget);
    });

    testWidgets('HTML `null` ⇒ rendu vide, aucun throw', (tester) async {
      await tester.pumpWidget(_host(const ZHtmlView(html: null)));
      expect(tester.takeException(), isNull);
      expect(find.byType(ZHtmlView), findsOneWidget);
    });

    testWidgets('HTML corrompu (balises non fermées / exotiques) ⇒ pas de throw',
        (tester) async {
      await tester.pumpWidget(
        _host(const ZHtmlView(
          html: '<div><span>oops <b>gras <img src="x" '
              '<<<&nbsp;&<script>alert(1)</script>',
        )),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(ZHtmlView), findsOneWidget);
    });
  });

  group('contenu rendu', () {
    testWidgets('un tableau se rend en grille, fusions comprises',
        (tester) async {
      await tester.pumpWidget(_host(const ZHtmlView(
        html: '<table><tr><th>A</th><th>B</th></tr><tr><td>1</td><td>2</td>'
            '</tr></table><table><tr><td colspan="2">Titre</td></tr><tr>'
            '<td rowspan="2">a</td><td>b</td></tr><tr><td>c</td></tr></table>',
      )));
      expect(find.byType(Table), findsOneWidget);
      Offset at(String text) =>
          tester.getTopLeft(find.text(text, findRichText: true));
      expect(at('1').dy, at('2').dy);
      expect(at('2').dx, greaterThan(at('1').dx));
      // La cellule sous une fusion reste dans sa colonne.
      expect(at('c').dx, at('b').dx);
      expect(at('c').dy, greaterThan(at('b').dy));
      expect(tester.takeException(), isNull);
    });

    testWidgets('gras, couleur, taille et alignement', (tester) async {
      await tester.pumpWidget(_host(const ZHtmlView(
        html: '<p style="text-align:center">a<b style="color:#112233;'
            'font-size:30px">b</b></p>',
      )));
      final RichText rich = tester.widget<RichText>(find.byType(RichText));
      expect(rich.textAlign, TextAlign.center);
      TextStyle? found;
      rich.text.visitChildren((InlineSpan span) {
        if (span is TextSpan && span.text == 'b') found = span.style;
        return true;
      });
      expect(found?.fontWeight, FontWeight.bold);
      expect(found?.color, const Color(0xFF112233));
      expect(found?.fontSize, 30);
    });

    testWidgets('scripts et styles ne sont ni exécutés ni affichés',
        (tester) async {
      await tester.pumpWidget(_host(const ZHtmlView(
        html: '<p onclick="x()">vu</p><script>alerte()</script>'
            '<style>p{color:red}</style><!-- note -->'
            '<iframe src="https://example.com"></iframe>',
      )));
      expect(find.text('vu', findRichText: true), findsOneWidget);
      expect(find.textContaining('alerte', findRichText: true), findsNothing);
      expect(find.textContaining('color', findRichText: true), findsNothing);
      expect(find.textContaining('note', findRichText: true), findsNothing);
      expect(find.textContaining('Embedded content'), findsOneWidget);
    });

    testWidgets('une imbrication extrême se rend en texte', (tester) async {
      await tester.pumpWidget(_host(ZHtmlView(
        html: '${'<blockquote>' * 200}fond${'</blockquote>' * 200}',
      )));
      expect(tester.takeException(), isNull);
      expect(find.text('fond', findRichText: true), findsOneWidget);
      // Aucun des 200 blocs imbriqués n'est construit.
      // Compte seul : l'arbre fautif serait trop profond pour être décrit.
      final int built = find
          .descendant(
              of: find.byType(ZHtmlView), matching: find.byType(Container))
          .evaluate()
          .length;
      expect(built, 0);
    });

    testWidgets('se pose dans un dialogue à largeur intrinsèque',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: AlertDialog(
          content: ZHtmlView(
              html: '<p>a</p><table><tr><td>x</td></tr></table><ul><li>b</li>'
                  '</ul>'),
        ),
      ));
      expect(tester.takeException(), isNull);
    });
  });

  group('🎯 AD-40 — aucun type tiers dans le barrel public', () {
    test('🔴 grep NÉGATIF : le barrel n\'importe/ré-exporte aucun type tiers',
        () {
      final File barrel = File('lib/zcrud_html.dart').existsSync()
          ? File('lib/zcrud_html.dart')
          : File('packages/zcrud_html/lib/zcrud_html.dart');
      expect(barrel.existsSync(), isTrue, reason: 'barrel introuvable');
      // P0D2 : source dé-commentée — sans ce retrait, une prose dartdoc citant
      // littéralement l'import interdit pour EXPLIQUER le confinement (le
      // motif n'est pas ancré en tête de ligne) faisait rougir la garde.
      final String src = stripComments(barrel.readAsStringSync());
      // On grep les DIRECTIVES `import`/`export 'package:<tiers>'` (pas les
      // mentions de prose en doc-commentaire) : c'est la fuite de TYPE réelle.
      final RegExp thirdPartyDirective = RegExp(
        r'''(import|export)\s+['"]package:(flutter_quill|html|url_launcher)/''',
      );
      expect(thirdPartyDirective.hasMatch(src), isFalse,
          reason: '🔴 le barrel ne doit ni importer ni ré-exporter un paquet '
              'tiers confiné (flutter_quill, html, url_launcher)');
      // Contrôle positif : le barrel expose bien l'API neutre attendue.
      expect(src.contains('registerZHtmlFields'), isTrue);
      expect(src.contains('ZHtmlView'), isTrue);
    });
  });
}
