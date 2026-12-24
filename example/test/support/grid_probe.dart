import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Textes peints qui commencent par [prefix], **de haut en bas de l'écran** :
/// l'ordre que l'usager voit, et non celui d'une source de données.
List<String> paintedTopDown(WidgetTester tester, String prefix) {
  final found = <(double, String)>[
    for (final element in find.textContaining(prefix).evaluate())
      if (element.widget case Text(:final String data)
          when data.startsWith(prefix))
        ((element.renderObject! as RenderBox).localToGlobal(Offset.zero).dy, data),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return <String>[for (final (_, text) in found) text];
}

/// L'élément de [candidates] situé sur la même ligne d'écran que le texte
/// [rowText] ; échoue s'il n'y en a pas exactement un.
Finder onRowOf(WidgetTester tester, String rowText, Finder candidates) {
  final row = tester.getRect(find.text(rowText));
  final matches = candidates.evaluate().where((element) {
    final box = element.renderObject! as RenderBox;
    final center = box.localToGlobal(box.size.center(Offset.zero));
    return (center.dy - row.center.dy).abs() < 24;
  }).toSet();
  expect(matches, hasLength(1), reason: 'un seul $candidates pour « $rowText »');
  return find.byElementPredicate(matches.contains);
}

/// Couleur **réellement peinte** à droite du texte [text] : le fond de la
/// ligne, et non une propriété de widget.
Future<Color> paintedBeside(WidgetTester tester, String text) async {
  final rect = tester.getRect(find.text(text));
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find
        .ancestor(of: find.text(text), matching: find.byType(RepaintBoundary))
        .last,
  );
  final local =
      boundary.globalToLocal(Offset(rect.right + 6, rect.center.dy));
  final color = await tester.runAsync(() async {
    final image = await boundary.toImage();
    try {
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      final at = (local.dy.floor() * image.width + local.dx.floor()) * 4;
      return Color.fromARGB(
        data!.getUint8(at + 3),
        data.getUint8(at),
        data.getUint8(at + 1),
        data.getUint8(at + 2),
      );
    } finally {
      image.dispose();
    }
  });
  return color!;
}
