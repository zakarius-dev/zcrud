/// Saisie **affichée** par un champ, mais pas encore écrite dans sa tranche.
library;

import 'package:flutter/foundation.dart';

/// Saisie que l'utilisateur **voit** à l'écran, mais que le formulaire ne
/// contient pas encore : texte riche écrit seulement à la sortie du champ,
/// étiquette tapée et non validée, nombre illisible, coordonnée dont il manque
/// la moitié.
///
/// Un champ la **signale** par `ZFieldWidgetContext.setPendingInput`, ou par
/// `ZFormController.setPendingInput` s'il détient le contrôleur. Il la **retire**
/// en signalant `null`, dès que son affichage et sa tranche concordent. Tant
/// qu'elle est signalée :
///
/// - `ZFormController.hasUnsavedChanges` vaut `true` : une fermeture gardée
///   demande confirmation au lieu de perdre le texte ;
/// - `ZFormController.commitPendingInputs()` l'écrit par [commit], ce que fait
///   chaque voie d'enregistrement avant de lire les valeurs ;
/// - si elle ne peut pas être écrite ([ZPendingInput.invalid]), l'enregistrement
///   et « Suivant » sont refusés, et [error] s'affiche sous le champ ;
/// - `ZFormController.reset()` l'abandonne par [discard].
///
/// ```dart
/// // Dans un widget d'édition servi par le registre :
/// ctx.setPendingInput?.call(_complete
///     ? ZPendingInput(commit: _ecrire, discard: _relireLaValeur)
///     : ZPendingInput.invalid('Référence incomplète', discard: _relireLaValeur));
/// ```
///
/// Un champ qui écrit sa tranche à chaque frappe n'a rien à signaler.
@immutable
class ZPendingInput {
  /// Décrit une saisie que [commit] sait écrire.
  ///
  /// [error] ne sert qu'à un champ composé dont une **partie** ne peut pas être
  /// écrite : [commit] écrit le reste.
  const ZPendingInput({
    required VoidCallback this.commit,
    this.discard,
    this.error,
  });

  /// Décrit une saisie qui **ne peut pas** être écrite, et dit pourquoi :
  /// incomplète (une latitude sans sa longitude) ou illisible (« 1.2.3 » dans un
  /// champ de nombre).
  ///
  /// Elle retient l'enregistrement, « Suivant » et le repli de sa section jusqu'à
  /// ce que l'utilisateur la corrige ou l'efface. Elle disparaît avec son champ
  /// quand celui-ci quitte l'écran autrement : « Précédent », champ masqué.
  const ZPendingInput.invalid(String this.error, {this.discard}) : commit = null;

  /// Écrit la saisie dans la tranche, tout de suite. `null` pour une saisie
  /// [ZPendingInput.invalid].
  ///
  /// Écrire la tranche d'abord, retirer le signal ensuite : entre les deux, le
  /// formulaire ne paraît jamais enregistré.
  final VoidCallback? commit;

  /// Remet l'affichage sur la valeur écrite, sans rien écrire.
  ///
  /// Appelé par `ZFormController.reset()`, une fois les tranches restaurées, et
  /// quand le champ d'une saisie impossible à écrire se verrouille. À faire même
  /// si le champ a le focus : un texte gardé ne serait pas celui qui part. Relire
  /// la valeur par `ZFieldWidgetContext.liveValue` : le champ n'est pas encore
  /// reconstruit.
  final VoidCallback? discard;

  /// Message, **déjà traduit**, de ce qui ne peut pas être écrit ; `null` si
  /// tout peut l'être.
  ///
  /// `ZFieldWidget` l'affiche sous le champ dès que les erreurs sont révélées
  /// (enregistrement ou « Suivant » refusé) : le widget qui signale n'a pas à
  /// l'afficher lui-même.
  final String? error;
}
