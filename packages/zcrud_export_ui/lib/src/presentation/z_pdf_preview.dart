/// Widget de **prévisualisation** PDF. Arête `printing` **confinée** (avec
/// `z_pdf_share_service.dart`).
///
/// Prévisualise des bytes PDF déjà rendus (`ZFlashcardPdfTemplate`, PUR) et
/// offre les actions natives de `printing` (imprimer / partager / choisir
/// l'imprimante).
///
/// **API publique 100% `Uint8List`** : `ZPdfPreview` prend des `bytes` ; le
/// callback interne de `printing` reçoit un `PdfPageFormat` qui est **ABSORBÉ**
/// (ignoré — les bytes sont déjà mis en page). Aucun type `printing`/`pdf`
/// n'apparaît en signature publique ni au barrel. Gardé par un test de
/// confinement dédié.
///
/// **A11y (invariant AD-13)** : la surface porte un [Semantics] (« aperçu du
/// document PDF ») et délègue les actions à la barre de `PdfPreview` (cibles
/// natives). Aucun libellé ni couleur codé en dur au-delà du label a11y
/// (fourni via [semanticsLabel]).
///
/// **Thème** : la barre d'actions prend les couleurs du [Theme] de
/// l'application (`primaryColor`, `primaryIconTheme`) ; l'attente s'affiche avec
/// [ZLoadingIndicator], donc avec l'indicateur que l'application a déclaré.
library;

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:zcrud_core/zcrud_core.dart' show ZLoadingIndicator;

/// Prévisualise un PDF (bytes) avec les actions imprimer/partager de `printing`.
class ZPdfPreview extends StatelessWidget {
  /// Construit l'aperçu pour [bytes] (un document PDF déjà rendu).
  const ZPdfPreview({
    super.key,
    required this.bytes,
    this.semanticsLabel = 'Aperçu du document PDF',
    this.canPrint = true,
    this.canShare = true,
  });

  /// Les bytes du PDF à prévisualiser (déjà mis en page).
  final Uint8List bytes;

  /// Libellé a11y de la surface d'aperçu (injecté, jamais figé au fond du rendu).
  final String semanticsLabel;

  /// Autorise l'action « imprimer ».
  final bool canPrint;

  /// Autorise l'action « partager ».
  final bool canShare;

  @override
  Widget build(BuildContext context) {
    // `printing` 6 se dessine avec `package:material_ui`, un second Material dont
    // le `Theme` ignore celui de l'application : sans ces trois paramètres, la
    // barre et l'indicateur prennent son thème clair par défaut. On lui passe les
    // valeurs que `printing` 5 lisait lui-même dans le thème Flutter.
    final ThemeData theme = Theme.of(context);
    return Semantics(
      label: semanticsLabel,
      container: true,
      child: PdfPreview(
        // `PdfPageFormat` (paramètre) ABSORBÉ : les bytes sont déjà mis en page.
        build: (_) => bytes,
        canChangePageFormat: false,
        canChangeOrientation: false,
        allowPrinting: canPrint,
        allowSharing: canShare,
        loadingWidget: const Center(child: ZLoadingIndicator()),
        actionBarTheme: PdfActionBarTheme(
          backgroundColor: theme.primaryColor,
          iconColor: theme.primaryIconTheme.color,
        ),
      ),
    );
  }
}
