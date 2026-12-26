/// Aperçu masqué : un contenu montré pour sa forme, jamais pour être lu.
library;

import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';

/// Intensité de flou de référence de [ZChatObscuredPreview], en pixels
/// logiques.
const double kZChatObscuredPreviewSigma = 6;

/// Rend [child] **flouté et inerte** : on en devine la forme, on ne peut ni
/// le lire, ni le sélectionner, ni l'activer (toucher, souris ou clavier), et
/// un lecteur d'écran ne l'énonce pas.
///
/// C'est un gabarit — la silhouette d'une réponse que l'utilisateur n'a pas
/// encore — et non une façon de cacher une vraie réponse : ce qui est passé
/// en [child] reste présent dans l'arbre. N'y placer que du contenu de
/// remplissage.
///
/// [semanticLabel], déjà localisé par l'hôte, remplace le contenu pour un
/// lecteur d'écran (« Réponse disponible avec l'offre Pro ») ; `null`, le
/// widget est muet.
class ZChatObscuredPreview extends StatelessWidget {
  /// Construit l'aperçu masqué.
  const ZChatObscuredPreview({
    required this.child,
    this.sigma = kZChatObscuredPreviewSigma,
    this.semanticLabel,
    super.key,
  }) : assert(sigma > 0);

  /// Le contenu de remplissage à flouter.
  final Widget child;

  /// Intensité du flou. Plus elle est grande, moins la forme se devine.
  final double sigma;

  /// Ce qu'un lecteur d'écran énonce à la place du contenu. `null` : rien.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final Widget obscured = ExcludeSemantics(
      child: ExcludeFocus(
        child: IgnorePointer(
          child: SelectionContainer.disabled(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: child,
            ),
          ),
        ),
      ),
    );
    final String? label = semanticLabel;
    if (label == null) return obscured;
    return Semantics(container: true, label: label, child: obscured);
  }
}
