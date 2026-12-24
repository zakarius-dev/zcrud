/// Pont d'**interaction** neutre entre `DynamicList` et un `ZListRenderer`
/// (AD-8).
///
/// Porte la **sélection** (mode + `id` sélectionnés + callback de
/// changement), le **résolveur d'actions par ligne** (`actionsFor`) — déjà
/// filtrées/résolues par l'ACL dans `DynamicList` (le renderer ne voit ni `T` ni
/// `ZAcl`) — et leur **déclencheur** replié, le **tri demandé** et son rappel,
/// la **teinte** de chaque ligne, et l'**identité de la demande** à laquelle
/// les lignes répondent. Passé en **paramètre nommé optionnel** de
/// `ZListRenderer.build`.
///
/// **Pourquoi SÉPARÉ de `ZListRenderRequest`** : ce dernier a une **égalité de
/// valeur profonde** exploitée par les tests et la mémoïsation ; y
/// injecter des **callbacks** (`onSelectionChanged`, `actionsFor`,
/// `onSortChanged`, `tintFor`…) la casserait (les fonctions ne sont pas
/// comparables). Ce pont vit donc à côté, hors du value object — additif et
/// **rétro-compatible** (un renderer qui ne le lit pas ignore simplement le
/// paramètre, et un renderer qui ignore un membre ajouté garde son
/// comportement).
///
/// **Neutre** : imports limités à `package:flutter/widgets.dart` (`Widget`,
/// `BuildContext`, `@immutable`) + types `zcrud_core`. AUCUN
/// `package:syncfusion`, AUCUN gestionnaire d'état.
library;

import 'package:flutter/widgets.dart';

import '../../domain/data/z_data_request.dart';
import 'z_list_render_request.dart';
import 'z_list_selection.dart';
import 'z_row_action.dart';
import 'z_row_tint.dart';

/// Construit le **déclencheur unique** qui présente les actions d'une ligne à
/// la place de leurs boutons — typiquement un bouton « plus d'actions » qui
/// ouvre un menu.
///
/// [actions] sont les actions **résolues de cette ligne-là** (le résultat de
/// `ZListInteraction.actionsFor` pour elle, dans le même ordre, actions
/// inertes comprises) ; la liste n'est jamais vide. Le widget rendu est
/// complet : il porte sa propre cible tactile d'au moins 48 dp, son nom
/// accessible et son geste. Le renderer l'héberge tel quel dans la cellule
/// d'actions de la ligne, sans l'envelopper ni de geste ni de sémantique.
typedef ZRowActionsTriggerBuilder = Widget Function(
  BuildContext context,
  List<ZResolvedRowAction> actions,
);

/// Bundle d'interaction **neutre** consommé par un `ZListRenderer`.
///
/// - [mode] : mode de sélection (`none`/`single`/`multiple`) → pilote le
///   `selectionMode` du backend ;
/// - [selectedIds] : instantané des `id` sélectionnés (le renderer initialise sa
///   sélection interne dessus, à chaque rebuild) ;
/// - [onSelectionChanged] : remontée de la sélection utilisateur (le backend
///   appelle avec le nouvel ensemble d'`id`) ; `null` si sélection désactivée ;
/// - [actionsFor] : résout les actions **déjà filtrées/liées** d'une ligne
///   (`ZResolvedRowAction`, sans `T`) ; `null` si aucune action ;
/// - [actionsTrigger] / [actionsCollapsed] : présentation repliée des actions
///   d'une ligne, en un déclencheur unique ;
/// - [sorts] / [onSortChanged] : tri demandé, affiché par le renderer, et
///   remontée d'une nouvelle demande ;
/// - [tintFor] : teinte de chaque ligne ;
/// - [queryKey] : identité de la demande à laquelle les lignes répondent.
///
/// Tous les membres ont un défaut **neutre** : une interaction qui ne les
/// renseigne pas décrit exactement le rendu qu'on aurait sans eux.
///
/// **Aucune égalité de valeur** : le bundle porte des fonctions, comparées par
/// identité (sémantique par défaut de Dart). Un appelant le reconstruit à
/// chaque rendu ; un renderer qui met ses lignes en cache ne peut donc pas se
/// fier à l'identité d'une fonction pour savoir si son résultat a changé (voir
/// [tintFor]).
@immutable
class ZListInteraction {
  /// Construit le pont d'interaction neutre.
  const ZListInteraction({
    this.mode = ZListSelectionMode.none,
    this.selectedIds = const <String>{},
    this.onSelectionChanged,
    this.actionsFor,
    this.actionsTrigger,
    this.actionsCollapsed = false,
    this.sorts = const <ZSort>[],
    this.onSortChanged,
    this.tintFor,
    this.queryKey,
  });

  /// Mode de sélection demandé par l'hôte.
  final ZListSelectionMode mode;

  /// Instantané des `id` sélectionnés (source de vérité = `DynamicList`).
  final Set<String> selectedIds;

  /// Remontée de la sélection utilisateur (nouvel ensemble d'`id`), ou `null`.
  final void Function(Set<String> selectedIds)? onSelectionChanged;

  /// Résolveur d'actions **résolues** (neutres) par ligne, ou `null`.
  final List<ZResolvedRowAction> Function(ZListRow row)? actionsFor;

  /// Construit le déclencheur unique qui présente les actions d'une ligne à la
  /// place de leurs boutons (voir [ZRowActionsTriggerBuilder]), ou `null`
  /// (défaut).
  ///
  /// Contrat du renderer, pour chaque ligne dont [actionsFor] rend au moins une
  /// action :
  ///
  /// - [actionsCollapsed] vrai : la cellule d'actions affiche le widget rendu
  ///   par ce constructeur pour les actions de la ligne, et aucun bouton ;
  /// - [actionsCollapsed] faux (défaut) : la cellule affiche les boutons tant
  ///   qu'ils tiennent dans sa largeur réelle, et ce déclencheur sinon — une
  ///   cellule d'actions ne déborde jamais quand un déclencheur est fourni.
  ///
  /// Une ligne **sans** action n'affiche ni bouton ni déclencheur : le
  /// constructeur n'est pas appelé pour elle.
  ///
  /// `null` : le renderer ne dispose d'aucun déclencheur et présente les
  /// actions en boutons, comme il le fait sans ce membre. Ignoré quand
  /// [actionsFor] est `null`.
  final ZRowActionsTriggerBuilder? actionsTrigger;

  /// Présente les actions de **chaque** ligne par le seul déclencheur
  /// [actionsTrigger], quelle que soit la place disponible (défaut `false`).
  ///
  /// Sans effet quand [actionsTrigger] ou [actionsFor] est `null` : les
  /// actions ne sont jamais retirées faute de déclencheur, elles restent en
  /// boutons.
  final bool actionsCollapsed;

  /// Tri **demandé** actuellement appliqué au listing, à refléter dans les
  /// en-têtes (défaut : aucun).
  ///
  /// Chaque [ZSort] désigne la colonne dont `ZListColumn.sortKey` vaut
  /// `ZSort.field` ; l'ordre de la liste est la priorité des clés (la première
  /// ordonne, les suivantes départagent). Le renderer affiche, pour chaque
  /// colonne désignée, le sens et — à partir de deux clés — le rang. Une clé
  /// qui ne désigne aucune colonne affichée n'est pas indiquée.
  ///
  /// C'est le tri **demandé** (par l'usager, ou par l'hôte pour lui), pas
  /// l'ordre par défaut de la source : une liste vide signifie « aucune
  /// demande », et aucun indicateur n'est affiché — même si les lignes
  /// suivent un ordre par défaut.
  ///
  /// Les lignes de `ZListRenderRequest.rows` arrivent **déjà ordonnées** par
  /// l'appelant : ce membre décrit l'ordre, il ne le produit pas.
  ///
  /// Lu **uniquement** quand [onSortChanged] est fourni ; sans rappel, le
  /// renderer l'ignore.
  final List<ZSort> sorts;

  /// Remontée d'une **demande** de tri, ou `null` (défaut).
  ///
  /// `null` : aucun tri n'est offert — aucun en-tête n'est actionnable pour
  /// trier, [sorts] est ignoré, et le renderer garde son comportement propre.
  ///
  /// Fourni, il fait du renderer un **afficheur** du tri :
  ///
  /// - un geste sur l'en-tête d'une colonne `ZListColumn.sortable` remonte la
  ///   liste **complète** des clés désormais demandées, dans l'ordre de
  ///   priorité, chacune portant le `ZListColumn.sortKey` de sa colonne. La
  ///   traduction du geste (ajouter une clé, inverser un sens, retirer une
  ///   clé) appartient au renderer ;
  /// - une liste vide signifie que l'usager retire toute demande : l'appelant
  ///   rend alors l'ordre par défaut du listing ;
  /// - le renderer **n'ordonne jamais** les lignes lui-même : il les peint dans
  ///   l'ordre reçu ;
  /// - il ne change pas son indicateur sur la foi du geste : il continue
  ///   d'afficher [sorts] jusqu'à ce que l'appelant lui transmette une
  ///   interaction portant le nouvel état. Un appelant qui ignore la demande
  ///   laisse donc l'indicateur inchangé ;
  /// - une colonne `ZListColumn.sortable == false`, et toute colonne technique
  ///   (numéro d'ordre, actions), n'est pas actionnable.
  ///
  /// L'appelant applique la demande (requête à la source, ordre en mémoire)
  /// puis reconstruit la liste avec ses lignes réordonnées et [sorts] à jour.
  final void Function(List<ZSort> sorts)? onSortChanged;

  /// Résout la **teinte** d'une ligne, ou `null` (défaut : aucune ligne
  /// teintée).
  ///
  /// La fonction rend la [ZRowTint] de [ZListRow] reçue, ou `null` pour une
  /// ligne non teintée — rendue alors strictement comme sans teinte. Le
  /// renderer peint `ZRowTint.color` en **fond de ligne** : une couleur de
  /// cellule déclarée la recouvre, et la couleur de sélection la remplace tant
  /// que la ligne est sélectionnée. Il annonce `ZRowTint.semanticLabel`
  /// (résolu par `label(context, …)`) sur la ligne teintée.
  ///
  /// Appelée pour chaque ligne peinte, à chaque construction de cette ligne :
  /// elle doit être bon marché et ne jamais lever.
  ///
  /// **Fraîcheur** : la teinte peut changer sans que les données changent
  /// (elle dépend d'un état de l'application). L'identité de la fonction
  /// n'apprend rien : elle change à chaque reconstruction de l'interaction, et
  /// une même fonction peut rendre une autre teinte. Une nouvelle interaction
  /// vaut donc demande de relecture : un renderer qui garde ses lignes
  /// construites les reconstruit alors, et rappelle la fonction pour celles
  /// qu'il peint.
  final ZRowTint? Function(ZListRow row)? tintFor;

  /// Identité de la **demande** (recherche, filtres, tri) à laquelle répondent
  /// les lignes reçues, ou `null` (défaut : non déclarée).
  ///
  /// Comparée par `==` à celle de l'interaction précédente. Quand deux clés non
  /// nulles diffèrent, les lignes répondent à une demande **nouvelle** : le
  /// renderer revient au début — première page s'il pagine, haut du défilement
  /// vertical —, sans toucher au défilement horizontal. Une clé égale signifie
  /// que la demande est la même : une mutation, un rafraîchissement ou une page
  /// suivante ne déplacent rien.
  ///
  /// La clé doit changer **avec les lignes**, pas avec la saisie : c'est ce que
  /// rend `ZListController.displayedRequest`. Sa valeur est opaque pour le
  /// renderer.
  ///
  /// `null` : le renderer ne sait pas reconnaître une demande nouvelle à ses
  /// lignes ; seul un changement de [sorts] le ramène au début.
  final Object? queryKey;
}
