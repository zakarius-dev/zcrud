import 'package:material_ui/material_ui.dart';

import 'zcrud_scope.dart';

/// Gabarit d'un indicateur de chargement.
enum ZLoadingIndicatorSize {
  /// Indicateur d'une page ou d'une section entière : il occupe seul la zone
  /// en attente et choisit sa propre taille.
  page,

  /// Indicateur logé dans un bouton ou une ligne : l'appelant lui impose une
  /// boîte carrée de 16 à 24 px, qu'il doit remplir sans la dépasser.
  inline,
}

/// Construit l'indicateur de chargement de l'application pour un gabarit donné.
///
/// Déclaré une fois par `ZcrudScope(loadingIndicatorBuilder: …)`, il remplace le
/// cercle Material partout où un widget zcrud signale une attente. Le widget
/// rendu est purement visuel : l'annonce aux lecteurs d'écran (« chargement »)
/// est portée par l'appelant et ne doit pas être répétée ici.
typedef ZLoadingIndicatorBuilder =
    Widget Function(BuildContext context, ZLoadingIndicatorSize size);

/// Indicateur de chargement indéterminé, remplaçable par l'application.
///
/// Rend l'indicateur déclaré par `ZcrudScope.loadingIndicatorBuilder` ; sans
/// scope, ou sans constructeur déclaré, rend un [CircularProgressIndicator].
///
/// ```dart
/// ZcrudScope(
///   loadingIndicatorBuilder: (context, size) => switch (size) {
///     ZLoadingIndicatorSize.page => const MyAnimatedLogo(),
///     ZLoadingIndicatorSize.inline => const MyAnimatedLogo.small(),
///   },
///   child: app,
/// )
/// ```
///
/// En gabarit [ZLoadingIndicatorSize.inline], posez-le dans une boîte de la
/// taille voulue : il n'impose aucune dimension par lui-même.
class ZLoadingIndicator extends StatelessWidget {
  /// Construit l'indicateur. [strokeWidth] ne règle que le cercle par défaut ;
  /// un indicateur d'application l'ignore.
  const ZLoadingIndicator({
    this.size = ZLoadingIndicatorSize.page,
    this.strokeWidth,
    super.key,
  });

  /// Gabarit transmis au constructeur de l'application.
  final ZLoadingIndicatorSize size;

  /// Épaisseur du trait du cercle par défaut (`null` ⇒ épaisseur Material).
  final double? strokeWidth;

  @override
  Widget build(BuildContext context) {
    final ZLoadingIndicatorBuilder? builder = ZcrudScope.maybeOf(
      context,
    )?.loadingIndicatorBuilder;
    if (builder != null) return builder(context, size);
    final double? stroke = strokeWidth;
    return stroke == null
        ? const CircularProgressIndicator()
        : CircularProgressIndicator(strokeWidth: stroke);
  }
}
