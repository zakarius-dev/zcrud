/// Écrire dans un formulaire depuis `dispose` ou `build`, sans casser l'arbre.
library;

import 'package:flutter/scheduler.dart' show SchedulerPhase;
import 'package:flutter/widgets.dart';

/// Exécute [action] **tout de suite**, sauf pendant qu'une trame se construit ou
/// que l'application se monte (`runApp`) : elle s'exécute alors juste après la
/// trame.
///
/// À employer dès qu'un champ écrit dans un `ZFormController`, ou lui signale
/// une saisie en attente, depuis `State.dispose`, `State.didUpdateWidget` ou un
/// `build`. À ces instants, prévenir un widget resté à l'écran (la garde de
/// fermeture, une bannière « non enregistré ») lèverait `setState() or
/// markNeedsBuild() called when widget tree was locked`.
///
/// ```dart
/// @override
/// void dispose() {
///   final String texte = _controleur.text; // capturé AVANT de libérer
///   zRunOutsideBuild(() => ecrire(texte));
///   _controleur.dispose();
///   super.dispose();
/// }
/// ```
///
/// Garanties : les actions différées pendant une même trame s'exécutent dans
/// l'ordre des appels (un champ avant le formulaire qui le contient, puisque
/// Flutter libère les enfants d'abord) ; écrire dans un `ZFormController`
/// détruit entre-temps est sans effet.
void zRunOutsideBuild(VoidCallback action) {
  final WidgetsBinding binding = WidgetsBinding.instance;
  // Le premier montage a lieu hors trame : `rootElement` n'est posé qu'ensuite.
  if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks ||
      binding.rootElement == null) {
    binding.addPostFrameCallback((_) => action());
    return;
  }
  action();
}
