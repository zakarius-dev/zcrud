/// Lecture d'un HTML persisté.
library;

import 'package:material_ui/material_ui.dart';

import 'z_html_content.dart';

/// Affiche du HTML en lecture, sans moteur web.
///
/// Rend les paragraphes, titres, listes, citations, tableaux, images (adresse
/// `http(s)` ou image intégrée), couleurs, tailles, polices et alignements. Un
/// contenu qui demanderait un moteur web (vidéo, `iframe`, SVG) est remplacé
/// par une mention ; les scripts et feuilles de style ne sont ni exécutés ni
/// affichés. Les liens sont présentés, sans être activables.
///
/// Une valeur `null` ou vide n'affiche rien ; un HTML malformé se rend au
/// mieux, jamais par une exception (invariant AD-10).
class ZHtmlView extends StatelessWidget {
  /// Construit le rendu de [html], annoncé sous [label].
  const ZHtmlView({
    required this.html,
    this.label,
    super.key,
  });

  /// HTML persisté à rendre.
  final String? html;

  /// Libellé annoncé par un lecteur d'écran.
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        label: label,
        child: ZHtmlContent(html: html ?? ''),
      );
}
