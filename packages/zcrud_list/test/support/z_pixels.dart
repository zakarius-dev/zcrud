import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Couleur **réellement peinte** à droite du texte [text], dans la même ligne :
/// le fond de la ligne, et non une propriété de widget.
///
/// Le banc doit poser un [RepaintBoundary] à la racine du contenu (celui de
/// `MaterialApp` convient).
Future<Color> paintedBeside(WidgetTester tester, String text) async {
  final rect = tester.getRect(find.text(text));
  final point = Offset(rect.right + 6, rect.center.dy);
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find
        .ancestor(of: find.text(text), matching: find.byType(RepaintBoundary))
        .last,
  );
  final local = boundary.globalToLocal(point);
  final color = await tester.runAsync(() async {
    final image = await boundary.toImage();
    try {
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      final offset =
          (local.dy.floor() * image.width + local.dx.floor()) * 4;
      return Color.fromARGB(
        data!.getUint8(offset + 3),
        data.getUint8(offset),
        data.getUint8(offset + 1),
        data.getUint8(offset + 2),
      );
    } finally {
      image.dispose();
    }
  });
  return color!;
}
