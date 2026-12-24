/// Confirmation d'**abandon** d'un formulaire non enregistré.
///
/// Fermer un formulaire modifié sans confirmation perd des données.
/// [ZDiscardGuard] est une enveloppe **de type `PopScope`** (primitive Flutter
/// native — AUCUNE dépendance au routing de l'app, invariant AD-13) : tant
/// qu'il y a quelque chose à perdre (`controller.hasUnsavedChanges` : une valeur
/// modifiée, ou une saisie affichée et pas encore écrite), le pop est intercepté
/// et délégué à un **seam** app `onConfirmDiscard` (dialogue fourni par l'app).
///
/// - Rien à perdre ⇒ `canPop = true` ⇒ pop immédiat, seam **jamais** appelé.
/// - Sinon ⇒ `canPop = false` ⇒ `onPopInvoked` appelle le seam ; `true` ⇒ pop
///   effectif (`Navigator.pop`), `false` ⇒ pas de pop : le formulaire et tout ce
///   qui y est affiché restent en place.
/// - Seam absent ⇒ pop autorisé (on ne peut pas demander confirmation).
///
/// N'observe QUE ce canal dédié (invariant AD-2) : une frappe ne le reconstruit
/// pas (le booléen ne notifie que lorsqu'il bascule).
library;

import 'package:flutter/widgets.dart';

import '../z_form_controller.dart';

/// Seam de confirmation d'abandon : retourne `true` pour autoriser le pop.
/// Fourni par l'app (dialogue). `null` ⇒ pas de confirmation (pop autorisé).
typedef ZConfirmDiscard = Future<bool> Function();

/// Enveloppe `PopScope`-like conditionnant la fermeture d'un formulaire non
/// enregistré.
class ZDiscardGuard extends StatelessWidget {
  /// Construit le garde autour de [child], lisant [controller] et déléguant la
  /// confirmation à [onConfirmDiscard] (seam app).
  const ZDiscardGuard({
    required this.controller,
    required this.child,
    this.onConfirmDiscard,
    super.key,
  });

  /// Contrôleur du formulaire protégé (`controller.hasUnsavedChanges`).
  final ZFormController controller;

  /// Seam de confirmation (dialogue app). `null` ⇒ pop autorisé sans question.
  final ZConfirmDiscard? onConfirmDiscard;

  /// Sous-arbre protégé (le formulaire).
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // N'écoute QUE le canal dédié (invariant AD-2) : rebuild seulement au flip.
    return ValueListenableBuilder<bool>(
      valueListenable: controller.hasUnsavedChanges,
      builder: (context, unsaved, _) {
        return PopScope<Object?>(
          canPop: !unsaved,
          onPopInvokedWithResult: (didPop, result) async {
            if (didPop) return; // pop déjà autorisé (rien à perdre).
            final navigator = Navigator.of(context);
            final confirmed = await _confirm();
            if (confirmed && navigator.mounted) {
              navigator.pop(result);
            }
          },
          child: child,
        );
      },
    );
  }

  Future<bool> _confirm() async {
    final seam = onConfirmDiscard;
    if (seam == null) return true; // pas de confirmation possible ⇒ autorise.
    return seam();
  }
}
