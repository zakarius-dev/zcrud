/// Étapes de travail d'un tour : ce que la génération a fait, fait, ou va
/// faire, dans une forme qu'une liste peut rendre.
///
/// Un flux annonce son avancement par des avis (`ZChatStatusNotice`) : une
/// phase courte et une précision. [zChatProjectWorkSteps] en tire une liste
/// d'étapes à état — faite, en cours, à venir — sans rien localiser ni rien
/// filtrer de son propre chef : c'est l'hôte qui sait ce qu'une phase veut
/// dire pour son utilisateur.
library;

import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';

/// État d'une étape de travail.
enum ZChatWorkStepState {
  /// L'étape est terminée.
  done,

  /// L'étape est en cours : c'est la dernière annoncée d'un tour en vol.
  active,

  /// L'étape est annoncée par l'hôte et n'a pas encore commencé.
  pending,
}

/// Une étape de travail d'un tour.
class ZChatWorkStep {
  /// Construit une étape.
  const ZChatWorkStep({
    required this.label,
    this.state = ZChatWorkStepState.pending,
    this.phase = '',
  });

  /// Libellé de l'étape, tel qu'il sera rendu. Déjà localisé par l'hôte quand
  /// il vient de sa correspondance ; sinon le texte de l'avis.
  final String label;

  /// État de l'étape.
  final ZChatWorkStepState state;

  /// Phase de l'avis dont l'étape provient, ou `''`. Sert à reconnaître une
  /// étape annoncée quand le flux l'atteint : deux étapes de même phase n'en
  /// font qu'une.
  final String phase;

  /// Copie de l'étape dans un autre état.
  ZChatWorkStep withState(ZChatWorkStepState state) =>
      ZChatWorkStep(label: label, state: state, phase: phase);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ZChatWorkStep &&
          label == other.label &&
          state == other.state &&
          phase == other.phase;

  @override
  int get hashCode => Object.hash(label, state, phase);

  @override
  String toString() => 'ZChatWorkStep($label, ${state.name})';
}

/// Donne le libellé d'un avis, ou `null` pour le texte de l'avis lui-même
/// (sa précision, sinon sa phase). Rendre `''` **écarte** l'avis : c'est la
/// place d'un filtre sur les valeurs internes d'un serveur.
typedef ZChatWorkStepLabel = String? Function(ZChatStatusNotice notice);

/// Projette les avis d'un tour en étapes de travail.
///
/// - Les avis vides sont ignorés, de même que ceux que [labelOf] écarte.
/// - Deux avis **consécutifs** de même phase ne font qu'une étape, qui garde
///   le libellé du plus récent : un serveur qui répète « lecture » à chaque
///   document ne produit pas dix lignes.
/// - Tant que le tour est en vol ([settled] à `false`), la dernière étape est
///   [ZChatWorkStepState.active] et les précédentes
///   [ZChatWorkStepState.done]. Une fois le tour réglé, toutes sont faites.
/// - Les étapes [announced] — celles que l'hôte sait devoir venir — suivent,
///   en [ZChatWorkStepState.pending], tant que le flux ne les a pas atteintes.
///   Une étape annoncée est reconnue par sa `phase` : quand un avis de cette
///   phase arrive, l'étape annoncée cède la place à l'étape réelle.
/// - Une fois le tour réglé, une étape annoncée que le flux n'a jamais
///   atteinte **disparaît** : rien n'atteste qu'elle a eu lieu. Passer
///   [completeAnnounced] à `true` pour la marquer faite quand l'hôte sait
///   qu'elle l'est (une vérification faite côté serveur sans avis dédié).
///
/// La fonction est pure : mêmes entrées, même liste.
List<ZChatWorkStep> zChatProjectWorkSteps(
  List<ZChatStatusNotice> notices, {
  required bool settled,
  ZChatWorkStepLabel? labelOf,
  List<ZChatWorkStep> announced = const <ZChatWorkStep>[],
  bool completeAnnounced = false,
}) {
  final List<ZChatWorkStep> steps = <ZChatWorkStep>[];
  for (final ZChatStatusNotice notice in notices) {
    if (notice.isEmpty) continue;
    final String label =
        labelOf?.call(notice) ??
        (notice.detail.isNotEmpty ? notice.detail : notice.phase);
    if (label.isEmpty) continue;
    final ZChatWorkStep step = ZChatWorkStep(
      label: label,
      state: ZChatWorkStepState.done,
      phase: notice.phase,
    );
    // Fusion des phases consécutives. Sans phase, deux avis ne sont la même
    // étape que s'ils disent la même chose.
    if (steps.isNotEmpty) {
      final ZChatWorkStep last = steps.last;
      final bool same = notice.phase.isNotEmpty
          ? last.phase == notice.phase
          : last.phase.isEmpty && last.label == label;
      if (same) {
        steps[steps.length - 1] = step;
        continue;
      }
    }
    steps.add(step);
  }
  if (!settled && steps.isNotEmpty) {
    steps[steps.length - 1] = steps.last.withState(ZChatWorkStepState.active);
  }
  final Set<String> reached = <String>{
    for (final ZChatWorkStep s in steps)
      if (s.phase.isNotEmpty) s.phase,
  };
  final Set<String> labels = <String>{
    for (final ZChatWorkStep s in steps) s.label,
  };
  for (final ZChatWorkStep step in announced) {
    final bool seen = step.phase.isNotEmpty
        ? reached.contains(step.phase)
        : labels.contains(step.label);
    if (seen) continue;
    if (!settled) {
      steps.add(step.withState(ZChatWorkStepState.pending));
    } else if (completeAnnounced) {
      steps.add(step.withState(ZChatWorkStepState.done));
    }
  }
  return List<ZChatWorkStep>.unmodifiable(steps);
}
