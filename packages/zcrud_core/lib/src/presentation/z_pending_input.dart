/// Saisie **affichée** par un champ, mais pas encore écrite dans sa tranche.
library;

import 'package:flutter/foundation.dart';

/// Saisie que l'utilisateur **voit** à l'écran, mais que le formulaire ne
/// contient pas encore : texte riche écrit seulement à la sortie du champ,
/// coordonnée dont il manque la moitié, étiquette tapée et non validée.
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
/// - `ZFormController.reset()` l'abandonne par [discard].
///
/// ```dart
/// // Dans un widget d'édition servi par le registre :
/// ctx.setPendingInput?.call(ZPendingInput(
///   commit: () => ctx.onChanged(_valeurAffichee),
///   discard: _relireLaValeur,
/// ));
/// ```
///
/// Un champ qui écrit sa tranche à chaque frappe n'a rien à signaler.
@immutable
class ZPendingInput {
  /// Décrit une saisie affichée et pas encore écrite.
  const ZPendingInput({this.commit, this.discard});

  /// Écrit la saisie dans la tranche, tout de suite.
  ///
  /// `null` quand elle ne peut pas l'être : incomplète (une latitude sans sa
  /// longitude) ou invalide (« 1.2.3 » dans un champ de nombre). Elle reste
  /// alors en attente tant que l'utilisateur ne la termine pas, ne l'efface pas,
  /// et que son champ est à l'écran : elle part avec lui (étape suivante, champ
  /// masqué).
  ///
  /// Écrire la tranche d'abord, retirer le signal ensuite : entre les deux, le
  /// formulaire ne paraît jamais enregistré.
  final VoidCallback? commit;

  /// Remet l'affichage sur la valeur écrite, sans rien écrire.
  ///
  /// Appelé par `ZFormController.reset()`, une fois les tranches restaurées. Un
  /// champ qui a le focus garde son texte et se resynchronise quand il le perd.
  final VoidCallback? discard;
}
