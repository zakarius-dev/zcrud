/// `ZRowTint` — la **teinte d'une ligne**, décidée sur l'entité typée.
///
/// Sur un tableau de dépouillement, la couleur d'une ligne **porte
/// l'information** : c'est elle qui permet de balayer cent lignes d'un coup
/// d'œil pour repérer les convocations relancées, les rapports non rendus, les
/// dossiers clos. Une teinte n'est donc pas une décoration — c'est une donnée
/// affichée, et elle se déclare comme telle.
///
/// **La décision se prend sur l'entité, jamais sur une cellule formatée.** Le
/// seam `ZCrudScreen.rowColor` (paquet `zcrud_screen`) reçoit l'objet métier
/// (`Convocation`, `Rapport`…) : un renommage de champ devient une **erreur de
/// compilation**, là où une décision prise sur `row.cells['statut']` se
/// contenterait de faire disparaître la couleur en silence.
///
/// **La couleur seule n'est pas une information accessible** (invariant
/// AD-13) : un usager daltonien, un écran en plein soleil ou un lecteur
/// d'écran ne la reçoivent pas. C'est pourquoi la teinte transporte, dans le
/// même objet, le **libellé** qui la double ([ZRowTint.semanticLabel]).
///
/// **Deux voies de rendu, un seul type.** Le type vit dans le cœur pour que la
/// teinte atteigne aussi un rendu tabulaire, qui ne connaît pas l'entité : elle
/// y voyage par `ZListInteraction.tintFor`, résolue ligne par ligne. Le paquet
/// `zcrud_screen` réexporte ce même type : un consommateur qui importe les deux
/// barrels voit une seule et même classe.
///
/// **Neutre** : imports limités à `package:flutter/widgets.dart` (`Color`,
/// `@immutable`). Aucune couleur n'est codée ici.
library;

import 'package:flutter/widgets.dart';

/// Teinte d'une ligne de liste, et le libellé qui la **double**.
///
/// ```dart
/// ZCrudScreen<Convocation>(
///   title: 'Convocations',
///   source: ZCrudSource.repository(repo),
///   registry: registry,
///   rowColor: (context, convocation) => switch (convocation.statut) {
///     Statut.relancee => ZRowTint(
///         Theme.of(context).colorScheme.errorContainer,
///         semanticLabel: 'convocation.relancee',
///       ),
///     Statut.repondue => ZRowTint(
///         Theme.of(context).colorScheme.secondaryContainer,
///         semanticLabel: 'convocation.repondue',
///       ),
///     _ => null, // aucune teinte : la ligne reste rendue telle quelle
///   },
/// )
/// ```
///
/// **Aucune couleur n'est codée dans zcrud** (invariant FR-26) : la teinte est
/// **entièrement** fournie par l'application, qui la dérive de son thème
/// (`Theme.of(context).colorScheme`, `ZcrudTheme`, `ThemeExtension`).
///
/// **Égalité de valeur** sur [color] et [semanticLabel] : deux teintes égales
/// décrivent le même rendu. Comparer deux teintes ne dispense pas de les
/// redemander : celle d'une ligne peut changer sans que ses données changent
/// (voir la fraîcheur décrite par `ZListInteraction.tintFor`).
@immutable
class ZRowTint {
  /// Déclare la teinte [color] d'une ligne, doublée par [semanticLabel].
  const ZRowTint(this.color, {this.semanticLabel});

  /// Couleur peinte en **fond** de la ligne.
  ///
  /// Dans une vue à tuiles, elle est posée **derrière** la tuile — celle du
  /// paquet comme celle de l'application (`ZCrudScreen.itemBuilder`), rendue
  /// par-dessus, inchangée. Dans un rendu tabulaire, elle est le fond de la
  /// ligne : une cellule qui déclare sa propre couleur la recouvre, et la
  /// couleur de sélection la remplace tant que la ligne est sélectionnée.
  ///
  /// Préférer un ton de **conteneur** du schéma de couleurs
  /// (`colorScheme.errorContainer`, `secondaryContainer`…) : le texte de la
  /// ligne garde alors son contraste, ce qu'une couleur vive ne garantit pas.
  final Color color;

  /// Le **doublage** de la couleur : ce que la teinte veut dire, en toutes
  /// lettres — clé l10n ou littéral (résolu via `label(context, …)`, repli sur
  /// le littéral).
  ///
  /// Renseigné, il est annoncé par les lecteurs d'écran sur la ligne teintée
  /// (`Semantics`), de sorte que l'information portée par la couleur reste
  /// accessible à qui ne la voit pas.
  ///
  /// 🔴 **Une information portée par la seule couleur est perdue** pour un
  /// usager daltonien, sur un écran en plein soleil, à l'impression et pour un
  /// lecteur d'écran. Renseigner ce libellé rend la teinte audible ; il reste à
  /// la rendre **visible** autrement, ce que seule la ligne elle-même peut
  /// faire — une icône, une pastille, un mot d'état dans la tuile
  /// (`ZCrudScreen.itemBuilder`) ou dans une colonne :
  ///
  /// ```dart
  /// itemBuilder: (context, convocation, columns) => ListTile(
  ///   // Le même état, dit trois fois : par la teinte, par l'icône, par le mot.
  ///   leading: Icon(convocation.statut.icone),
  ///   title: Text(convocation.objet),
  ///   subtitle: Text(convocation.statut.libelle),
  /// ),
  /// ```
  final String? semanticLabel;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ZRowTint &&
          runtimeType == other.runtimeType &&
          color == other.color &&
          semanticLabel == other.semanticLabel;

  @override
  int get hashCode => Object.hash(runtimeType, color, semanticLabel);

  @override
  String toString() =>
      'ZRowTint($color, semanticLabel: ${semanticLabel ?? '<aucun>'})';
}
