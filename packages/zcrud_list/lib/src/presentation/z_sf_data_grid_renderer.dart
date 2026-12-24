/// Backend `SfDataGrid` du port [ZListRenderer] — **SEULE arête Syncfusion** du
/// graphe zcrud (invariant AD-8).
///
/// `zcrud_core` n'expose que l'abstraction `ZListRenderer` + les modèles
/// neutres Material-free ; le rendu concret Syncfusion vit **exclusivement**
/// ici, dans `zcrud_list`. Un consommateur qui n'importe pas `zcrud_list`
/// (ex. `zcrud_markdown` seul) ne tire donc AUCUNE dépendance Syncfusion.
///
/// **Consomme les colonnes dérivées** du cœur : une `GridColumn` par
/// `ZListColumn` du `ZListRenderRequest`, en-tête résolu au rendu
/// (`label(context, col.header)`), largeur `col.width` (si non nulle),
/// cellule via le **format neutre partagé**
/// `col.formatRow(row.cells[col.name], row.cells)`.
///
/// **Texte d'une cellule** : c'est celui de `ZListColumn.formatRow`, le même
/// que celui des exports. Une colonne qui ne déclare ni format monétaire
/// (`ZColumnOverride.currency`) ni format « avec la ligne »
/// (`ZColumnOverride.formatWithRow`) est peinte par son format ordinaire
/// (`ZListColumn.format`) ; une colonne qui en déclare un est peinte selon
/// lui. Ce texte est aussi la valeur de la cellule Syncfusion : le tri local,
/// les largeurs et hauteurs ajustées au contenu et la copie de cellule
/// portent tous sur ce qui est affiché. Il est calculé **quand la requête
/// change** : un format qui lit un état extérieur à la ligne (une devise
/// choisie à l'écran, par exemple) garde son ancien texte tant que l'appelant
/// ne transmet pas une requête différente — portez cet état dans les cellules
/// de la ligne.
///
/// **Rappels de l'appelant qui lèvent** : une exception de `formatWithRow`, de
/// `cellStyleBuilder`, de `cellColorBuilder`, de `ZListInteraction.actionsFor`
/// ou de `ZListInteraction.tintFor` sur une ligne ne fait tomber ni la grille ni
/// les autres lignes. La cellule prend son format simple ou son style par
/// défaut, la ligne n'a aucune action ou aucune teinte, et l'erreur est
/// signalée par `FlutterError.reportError` — une fois par rappel (et par
/// colonne) pour un même jeu de données.
///
/// **Persistance de scroll et de sélection** : le renderer délègue à un
/// `StatefulWidget` (`_ZSfDataGrid`) qui **mémoïse** la `DataGridSource`
/// (construite une fois, **mise à jour en place** via `didUpdateWidget` —
/// plus jamais recréée par `build`) et détient un `DataGridController`
/// **persistant**. La sélection Syncfusion est liée **bidirectionnellement**
/// à `ZListInteraction` (init/sync depuis `selectedIds`, remontée via
/// `onSelectionChanged`) et keyée par l'`id` STABLE de `ZListRow`. Résultat :
/// scroll & sélection **persistants** au rebuild/scroll/pagination. Une
/// **demande nouvelle** — clé `ZListInteraction.queryKey` différente, ou tri
/// reçu différent — ramène à la première page et en haut du défilement
/// vertical ; une mutation, un rafraîchissement ou une page suivante ne
/// déplacent rien, et le défilement horizontal est toujours conservé. Les
/// actions de ligne **déjà résolues** (`interaction.actionsFor`) sont rendues
/// dans une colonne dédiée (le renderer ne voit ni `T` ni `ZAcl`).
///
/// **Réglages optionnels** :
/// - [ZSfDataGridRenderer.onLoadMore] : auto-`loadMore` au scroll (infinite
///   scrolling natif Syncfusion, `SfDataGrid.loadMoreViewBuilder` — déclenché
///   quand le scroll vertical atteint la fin). `null` (défaut) ⇒ AUCUN
///   `loadMoreViewBuilder` posé.
///   Le câblage à `ZListController.loadMore()` (chemin `backendCursor`) est
///   **hôte** : ce package ne connaît pas le contrôleur (`DynamicList` ne le
///   porte pas non plus jusqu'au renderer).
/// - [ZSfDataGridRenderer.headerRowHeight]
///   / [ZSfDataGridRenderer.withOrderNumber] / [ZSfDataGridRenderer.orderColumnHeader]
///   / [ZSfDataGridRenderer.cellColorBuilder] : réglages Syncfusion, exposés
///   comme paramètres nommés **optionnels** (défauts : 48 dp, pas de colonne
///   d'ordre, pas de couleur de cellule).
/// - [ZSfDataGridRenderer.rowsPerPage] : **pager numéroté** (`SfDataPager`).
///   `null` (défaut) ⇒ AUCUN pager. La virtualisation est conservée dans les
///   deux cas.
/// - [ZSfDataGridRenderer.copyCellOnLongPress] : long-press d'une cellule ⇒
///   copie de la valeur **FORMATÉE** (le texte peint, `col.formatRow(...)`,
///   jamais la valeur brute) + toast. `false` (défaut) ⇒ aucun
///   `onCellLongPress` posé.
/// - [ZSfDataGridRenderer.swipeToRevealActions] : swipe start→end d'une ligne
///   ⇒ révèle les **actions de ligne DÉJÀ résolues** (`interaction.actionsFor`,
///   ACL appliquée en amont — aucun second canal d'actions). `false` (défaut)
///   ⇒ `allowSwiping: false`, aucun builder de swipe posé.
///
/// **Colonne de numéro d'ordre** : déclarée par `ZListRenderRequest.ordinal`
/// (donc par le schéma, via `ZColumnPolicy`), ou par le raccourci
/// [ZSfDataGridRenderer.withOrderNumber]. Elle numérote ce qui est **affiché**
/// — tri et page appliqués — et non l'ordre d'origine des lignes : le numéro
/// n'est PAS rangé dans la `DataGridRow`, il est calculé au moment de peindre
/// depuis la position de la ligne dans la séquence rendue, avec l'unique règle
/// de numérotation du cœur (`ZListOrdinal.textAt`).
///
/// **Tri d'en-tête délégué** : quand l'interaction porte un rappel de demande
/// (`ZListInteraction.onSortChanged`), un geste sur l'en-tête d'une colonne
/// triable (`ZListColumn.sortable`) remonte la liste complète des clés
/// demandées (`ZListColumn.sortKey`), et l'en-tête indique le tri reçu
/// (`ZListInteraction.sorts`) — sens, et rang à partir de deux clés. La grille
/// n'ordonne jamais les lignes : elle les peint dans l'ordre de la requête, et
/// son indicateur ne change que lorsque l'appelant lui transmet le nouvel
/// état. La demande part du tri reçu :
/// - un premier geste demande l'ordre croissant, un deuxième le décroissant, un
///   troisième retire la clé ; inverser le sens ne change pas le rang ;
/// - sur mobile chaque geste s'ajoute aux clés demandées ; sur bureau **et sur
///   le web**, il remplace les clés affichées, et Ctrl (Cmd sur macOS) en
///   ajoute une ;
/// - une clé de `sorts` qui ne désigne aucune colonne affichée n'est pas
///   indiquée, et reste à son rang dans toute demande ;
/// - des colonnes de même `sortKey` partagent leur clé : elles sont indiquées
///   ensemble, au même rang, et chacune la commande.
///
/// L'en-tête triable est un bouton : il s'atteint aussi au clavier (Tab), où
/// Entrée et Espace valent un clic. Une colonne non triable que l'appelant trie
/// montre et annonce son sens, sans offrir le geste. Sans rappel, aucun en-tête
/// n'est actionnable. Monter une grille déjà triée ne prend pas le focus.
///
/// **Teinte de ligne** : `ZListInteraction.tintFor` colore le fond de la ligne
/// (couleur de ligne native : une couleur de cellule la recouvre, la couleur
/// de sélection la remplace) et son libellé est annoncé sur la première cellule
/// à l'écran, quel que soit le défilement horizontal. Une teinte qui change
/// sans que les données changent est repeinte.
///
/// **Colonne d'actions de ligne** : toujours la **dernière** colonne. Sa
/// largeur est **dérivée** des actions affichées — le plus grand nombre
/// d'actions d'une ligne rendue × 48 dp (la cible tactile d'un bouton), plus
/// 16 dp de marge — et non mesurée sur un texte. Elle est **figée en fin de
/// grille** (à droite en lecture gauche-à-droite, à gauche en lecture
/// droite-à-gauche) tant qu'elle n'occupe pas plus de la moitié de la largeur
/// disponible : les actions restent à l'écran quand les données défilent
/// horizontalement. Elle n'est jamais triable. Réglages :
/// [ZSfDataGridRenderer.freezeActionsColumn] (figeage) et
/// [ZSfDataGridRenderer.columnSizing] (largeur).
///
/// Quand l'interaction fournit un **déclencheur**
/// (`ZListInteraction.actionsTrigger`), une ligne montre ce seul déclencheur
/// au lieu de ses boutons si les actions sont repliées
/// (`ZListInteraction.actionsCollapsed`), ou si ses boutons ne tiennent pas
/// dans la largeur réelle de sa cellule ; des boutons qui demanderaient plus de
/// la moitié de la largeur disponible sont repliés d'office, et la colonne
/// prend alors la largeur du déclencheur (48 dp, plus 16 dp de marge). Une
/// action inerte annonce son motif (`ZResolvedRowAction.disabledReasonKey`).
/// Seule la présentation affichée répond, au toucher comme au clavier.
///
/// Le **glissement** ([ZSfDataGridRenderer.swipeToRevealActions]) ne suit pas
/// ce repli : il révèle toujours les boutons de la ligne, même quand la colonne
/// montre le déclencheur.
///
/// **Largeur de colonnes responsive** : tant que
/// [ZSfDataGridRenderer.columnWidthMode] est `null` (défaut), le mode est
/// **dérivé** de (plateforme × nombre de colonnes visibles) par
/// [ZSfDataGridRenderer.responsiveColumnWidthMode] ; une valeur explicite
/// remplace la dérivation.
///
/// **Types neutres** : les fonctions de l'appelant —
/// [ZSfDataGridRenderer.cellColorBuilder],
/// [ZSfDataGridRenderer.cellStyleBuilder] — reçoivent des
/// [ZListRow]/[ZListColumn] de `zcrud_core`, jamais des types Syncfusion.
///
/// **Aucune clé/licence Syncfusion committée** : l'enregistrement de licence
/// (`SyncfusionLicense.registerLicense`) est une **config plateforme de l'app**
/// hôte, jamais du package.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show ValueListenable, kIsWeb, listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_ui_kit/zcrud_ui_kit.dart';

import 'z_sf_grid_customization.dart';

/// Hauteur de ligne minimale (cible tactile ≥ 48 dp — AD-13).
const double _kMinRowHeight = 48;

/// Hauteur de la barre du pager numéroté (cible tactile ≥ 48 dp — AD-13).
const double _kPagerHeight = 60;

/// Largeur réservée par action révélée au swipe (cible tactile ≥ 48 dp, AD-13).
const double _kSwipeActionWidth = 56;

/// Marge de fin ajoutée à l'offset de swipe dérivé.
const double _kSwipeOffsetPadding = 12;

/// Offset de swipe **par défaut de Syncfusion**, reposé tel quel quand le
/// swipe est désactivé (valeur alors inerte : aucun swipe n'est possible).
const double _kSyncfusionDefaultSwipeMaxOffset = 200;

/// Clé l10n **par défaut** du message de confirmation de copie. Elle n'est
/// PAS enregistrée dans `zcrud_core` (ce package n'y écrit rien) : sans
/// surcharge de l'hôte, `label()` retombe sur la clé générique `'copy'`
/// (déjà traduite dans `zcrud_core`) — jamais sur un texte codé en dur ici.
const String _kCopiedMessageKey = 'list.valueCopied';

/// Clé l10n de **repli** du message de copie (générique, déjà présente dans
/// `zcrud_core` : `'copy' → « Copier » / « Copy »`).
const String _kCopyFallbackKey = 'copy';

/// Nom réservé de la colonne d'actions, emprunté au cœur
/// (`ZListActionsColumn.columnName`) : c'est sous ce nom qu'un hôte la règle
/// dans `columnSizing`. Jamais un `field.name` réel.
const String _kActionsColumnName = ZListActionsColumn.columnName;

/// Emprise d'UNE action dans la colonne d'actions : le côté de la cible
/// tactile de son bouton (48 dp — AD-13). Le bouton et la largeur dérivée de
/// la colonne lisent la MÊME constante : la colonne ne peut pas être
/// dimensionnée pour une autre taille de bouton que celle qui est peinte.
const double _kRowActionExtent = 48;

/// Marge ajoutée à la largeur dérivée de la colonne d'actions, au-delà de
/// l'emprise de ses boutons.
///
/// Elle n'est pas répartie par un `Padding` : les boutons restent alignés en
/// FIN de cellule, la marge est la réserve laissée côté début, contre la
/// frontière du volet figé. Elle absorbe aussi le filet de bordure extérieure
/// que Syncfusion retranche de la DERNIÈRE colonne (1 dp par défaut, mesuré :
/// une colonne de 160 dp offre 159 dp à sa cellule) — sans réserve, « n × 48 »
/// déborderait d'exactement ce filet.
const double _kActionsColumnMargin = 16;

/// Largeur de la colonne d'actions quand ses actions sont présentées par le
/// seul déclencheur (`ZListInteraction.actionsTrigger`) : un déclencheur de
/// 48 dp, plus la même marge que les boutons.
const double _kCollapsedActionsWidth = _kRowActionExtent + _kActionsColumnMargin;

/// Part maximale de la largeur disponible qu'une colonne d'actions FIGÉE peut
/// occuper. Au-delà, elle défile avec les données : un volet figé plus large
/// ne laisserait presque rien aux colonnes de données sur un écran étroit.
const double _kFrozenActionsMaxViewportShare = 0.5;

/// Nom **réservé** de la colonne de numéro d'ordre, emprunté au cœur pour que
/// tout consommateur (export compris) reconnaisse la colonne technique sans la
/// confondre avec un champ du schéma. Jamais un `field.name` réel.
const String _kOrderColumnName = ZListOrdinal.columnName;

/// Backend concret rendant un [ZListRenderRequest] neutre en `SfDataGrid`.
///
/// `const`-constructible : injectable tel quel via
/// `ZcrudScope(listRenderer: const ZSfDataGridRenderer(), child: ...)`.
///
/// Tous les paramètres sont **optionnels**. Omis, ils laissent à la grille
/// les valeurs par défaut de Syncfusion, sauf ce que décrivent
/// [columnWidthMode] (mode de largeur des colonnes, dérivé), [columnSizing]
/// (largeur de la colonne d'actions, dérivée de ses actions) et
/// [freezeActionsColumn] (colonne d'actions figée en fin de grille).
class ZSfDataGridRenderer implements ZListRenderer {
  /// Construit le renderer (sans état ; immuable).
  const ZSfDataGridRenderer({
    this.onLoadMore,
    this.headerRowHeight = _kMinRowHeight,
    this.columnWidthMode,
    this.withOrderNumber = false,
    this.orderColumnHeader = '#',
    this.cellColorBuilder,
    this.rowsPerPage,
    this.copyCellOnLongPress = false,
    this.copiedMessageKey = _kCopiedMessageKey,
    this.swipeToRevealActions = false,
    this.swipeMaxOffset,
    this.stackedHeaders = const <List<ZSfStackedHeader>>[],
    this.columnSizing = const <String, ZSfColumnSizing>{},
    this.allowColumnResizing = false,
    this.adaptiveRowHeight = false,
    this.maxRowHeight,
    this.cellStyleBuilder,
    this.freezeActionsColumn = true,
  });

  /// Dérive le mode de largeur de colonnes **PUREMENT** (aucun
  /// `BuildContext`), selon la règle suivante :
  ///
  /// | Cible | Règle |
  /// |---|---|
  /// | Web / desktop | `visibleColumnCount > 3` ⇒ `auto`, sinon `fill` |
  /// | Mobile | `visibleColumnCount > 1` ⇒ `auto`, sinon `fill` |
  ///
  /// Intuition : `fill` répartit la largeur disponible (beau tant que les
  /// colonnes sont peu nombreuses) ; au-delà du seuil, `fill` écrase les
  /// contenus — `auto` dimensionne alors chaque colonne sur son contenu et
  /// laisse le défilement horizontal faire le reste. Le seuil est plus bas
  /// sur mobile (largeur physique moindre).
  ///
  /// [visibleColumnCount] compte les colonnes de **données** (les colonnes
  /// techniques `#`/actions ne comptent pas).
  static ColumnWidthMode responsiveColumnWidthMode({
    required int visibleColumnCount,
    required TargetPlatform platform,
    bool isWeb = false,
  }) {
    final isWebOrDesktop = isWeb ||
        platform == TargetPlatform.linux ||
        platform == TargetPlatform.macOS ||
        platform == TargetPlatform.windows;
    final threshold = isWebOrDesktop ? 3 : 1;
    return visibleColumnCount > threshold
        ? ColumnWidthMode.auto
        : ColumnWidthMode.fill;
  }

  /// Auto-`loadMore` au scroll. `null` (défaut) : AUCUN `loadMoreViewBuilder`
  /// n'est posé sur le `SfDataGrid`.
  ///
  /// Non-`null` : Syncfusion déclenche ce callback quand le scroll vertical
  /// atteint la fin de la grille (infinite scrolling natif, pas de bouton) ; un
  /// indicateur de progression est affiché pendant l'attente. L'hôte le câble
  /// typiquement sur `ZListController.loadMore()`, **seulement** quand
  /// `controller.mode == ZListPaginationMode.backendCursor` (le contrôleur
  /// lui-même est un no-op sûr si aucune page suivante n'existe).
  final Future<void> Function()? onLoadMore;

  /// Hauteur de la ligne d'en-tête. Défaut [_kMinRowHeight] (48 dp, invariant
  /// AD-13).
  ///
  /// Quand le tri d'en-tête est offert (`ZListInteraction.onSortChanged`),
  /// l'en-tête est une cible tactile : une valeur inférieure à 48 dp est
  /// relevée à 48 dp. Sans tri offert, l'en-tête n'est pas actionnable et la
  /// valeur est appliquée telle quelle — l'appelant peut y descendre sous
  /// 48 dp sous sa propre responsabilité.
  final double headerRowHeight;

  /// Mode de répartition des largeurs de colonnes, ou `null` (défaut) pour
  /// le laisser **dériver** de (plateforme × nombre de colonnes visibles) par
  /// [responsiveColumnWidthMode] : `fill` tant que les colonnes sont peu
  /// nombreuses (au plus 3 sur le web et le bureau, 1 sur mobile), `auto`
  /// au-delà. Pour répartir la largeur disponible en toute circonstance, passer
  /// `ColumnWidthMode.fill`.
  final ColumnWidthMode? columnWidthMode;

  /// Ajoute une colonne de numéro d'ordre (`#`) en tête de grille, **quand la
  /// requête n'en déclare pas** (`ZListRenderRequest.ordinal`). Défaut
  /// `false` : aucune colonne ajoutée, comportement inchangé.
  ///
  /// C'est le **raccourci** de la déclaration portée par le schéma :
  /// `ZColumnPolicy(ordinal: ZListOrdinal(enabled: true))`. Les deux chemins
  /// produisent la même colonne et la même numérotation ; la déclaration de la
  /// requête **prime** quand elle est active, parce qu'elle porte aussi
  /// l'en-tête, la largeur et le décalage de page. Ce raccourci reste utile à
  /// l'hôte qui construit sa requête sans politique de colonnes.
  ///
  /// Dans les deux cas, le numéro décrit la **position à l'écran** : la
  /// première ligne affichée porte `1`, la deuxième `2` — un tri renumérote
  /// donc la colonne au lieu de promener d'anciens numéros.
  final bool withOrderNumber;

  /// En-tête de la colonne de numéro d'ordre quand [withOrderNumber] est le
  /// chemin retenu (cf. ci-dessus). Défaut `'#'` (symbole ordinal universel,
  /// non dépendant de la langue). Personnalisable par l'hôte (sa propre l10n)
  /// sans toucher `zcrud_core`. Sans effet quand la requête déclare son
  /// ordinal : c'est alors `ZListOrdinal.header` qui fait foi.
  final String orderColumnHeader;

  /// Couleur de fond par cellule, résolue depuis les types **neutres** déjà
  /// publics de `zcrud_core` ([ZListRow] complet de la ligne + [ZListColumn]
  /// courante), SANS exposer de type Syncfusion à l'appelant ni ajouter de
  /// champ à `ZListColumn`/`ZListRow` (`zcrud_core` intact). Défaut `null` :
  /// aucune coloration, comportement inchangé.
  ///
  /// Une exception levée ici ne fait tomber que sa cellule, rendue sans
  /// couleur : elle est signalée par `FlutterError.reportError`, une fois par
  /// colonne pour un même jeu de données.
  final Color? Function(ZListRow row, ZListColumn column)? cellColorBuilder;

  /// Nombre de lignes par page du **pager numéroté** (`SfDataPager`), ou
  /// `null` (défaut) pour n'en poser AUCUN.
  ///
  /// Non-`null` (et > 0) : la grille ne rend plus que la **tranche** de la
  /// page courante et une barre de pagination numérotée est ajoutée sous la
  /// grille (`Column` → `Expanded(SfDataGrid)` + pager). La virtualisation
  /// Syncfusion est **conservée** (la grille reste une liste virtualisée de
  /// la tranche ; aucun `children: [...]` de lignes n'est construit).
  ///
  /// Ce pager pagine **côté client** l'instantané `request.rows` déjà en
  /// mémoire : il est **orthogonal** à [onLoadMore] (pagination backend par
  /// curseur). Les deux peuvent coexister, mais un hôte qui pagine côté
  /// backend n'a normalement pas besoin de celui-ci.
  ///
  /// La page courante survit aux mutations ; une demande nouvelle
  /// (`ZListInteraction.queryKey` ou tri reçu différents) ramène à la première.
  final int? rowsPerPage;

  /// Long-press d'une cellule ⇒ copie de sa valeur **FORMATÉE** dans le
  /// presse-papiers + toast de confirmation. Défaut `false` : AUCUN
  /// `onCellLongPress` n'est posé sur le `SfDataGrid`.
  ///
  /// La valeur copiée est **toujours** le texte exact affiché à l'écran —
  /// `col.formatRow(row.cells[col.name], row.cells)`, format monétaire et
  /// format « avec la ligne » compris — jamais la valeur brute : un `select`
  /// part au presse-papiers sous son libellé, pas sous sa clé technique. Les
  /// colonnes techniques (`#`, actions) et les lignes d'en-tête (empilées comprises) ne copient rien.
  /// Ne lève jamais (invariant AD-10) : un échec du presse-papiers est absorbé
  /// sans toast.
  ///
  /// La cellule copiée est celle **affichée** sous le doigt : un tri local,
  /// des [stackedHeaders] ou une page autre que la première ([rowsPerPage])
  /// ne décalent jamais la copie vers une autre ligne.
  final bool copyCellOnLongPress;

  /// Clé l10n du message de confirmation de copie. Défaut
  /// `'list.valueCopied'`, **non enregistrée** dans `zcrud_core` : sans
  /// surcharge de l'hôte (`ZcrudScope.labels`), le toast affiche le libellé
  /// de la clé générique `'copy'` (« Copier »/« Copy »), déjà traduite dans
  /// le cœur. Aucun texte codé en dur, aucune clé ajoutée au cœur.
  final String copiedMessageKey;

  /// Swipe start→end d'une ligne ⇒ révèle ses actions **déjà résolues**
  /// (`interaction.actionsFor`, filtrées/liées par l'ACL en amont). Défaut
  /// `false` : `allowSwiping: false`, aucun builder de swipe posé.
  ///
  /// N'ouvre **aucun second canal d'actions** : ce sont exactement les
  /// `ZResolvedRowAction` de la colonne d'actions (mêmes libellés, même
  /// `enabled` ACL, mêmes callbacks). Sans `actionsFor`, le swipe reste
  /// désactivé même à `true` (rien à révéler).
  ///
  /// Le glissement révèle les **boutons** de la ligne, y compris quand la
  /// colonne d'actions les replie en un déclencheur
  /// (`ZListInteraction.actionsTrigger`, `actionsCollapsed`).
  final bool swipeToRevealActions;

  /// Offset maximal de swipe (px logiques), ou `null` (défaut) pour le
  /// **dériver** du nombre maximal d'actions d'une ligne
  /// (`n × 56 + 12`, cible tactile de 48 dp comprise — AD-13). Sans effet si
  /// [swipeToRevealActions] est `false`.
  ///
  /// L'offset dérivé suit le nombre d'actions, pas la largeur de l'écran : sept
  /// actions demandent 404 dp. Sur un téléphone, le borner ici ou s'en tenir au
  /// déclencheur de la colonne d'actions, que le glissement n'affiche pas.
  final double? swipeMaxOffset;

  /// **En-têtes multi-lignes** : lignes d'en-tête EMPILÉES au-dessus de la
  /// ligne d'en-tête normale, de haut en bas (chaque élément = une ligne,
  /// composée de groupes [ZSfStackedHeader] couvrant chacun plusieurs
  /// colonnes). Défaut : liste vide ⇒ `stackedHeaderRows` vide, en-tête
  /// simple, rendu strictement inchangé.
  ///
  /// Les libellés sont des **clés l10n** résolues au rendu et le fond dérive
  /// du `ColorScheme` du thème (FR-26 : aucun hex ici).
  final List<List<ZSfStackedHeader>> stackedHeaders;

  /// **Dimensionnement par colonne**, indexé par `ZListColumn.name`
  /// (largeur fixe, min/max, mode de largeur spécifique, marge d'auto-fit —
  /// cf. [ZSfColumnSizing]). Défaut : map vide ⇒ chaque `GridColumn` garde
  /// exactement ses valeurs d'origine (largeur dérivée du schéma, défauts
  /// Syncfusion pour le reste).
  ///
  /// Priorité de largeur : [ZSfColumnSizing.width] > `ZListColumn.width`
  /// (dérivée du type de champ) > mode de largeur (colonne, puis grille).
  ///
  /// **Colonne d'actions de ligne** : elle se règle ici aussi, sous son nom
  /// réservé `'__zActions'` (jamais un nom de champ). Sans entrée pour ce
  /// nom, sa largeur est **dérivée** des actions affichées : le plus grand
  /// nombre d'actions d'une ligne rendue × 48 dp, plus 16 dp de marge — avec
  /// un pager, elle suit la page courante. Une entrée **prime** sur cette
  /// dérivation :
  /// - [ZSfColumnSizing.width] impose la largeur telle quelle ; trop étroite
  ///   pour les boutons de la ligne la plus fournie, la cellule déborde — sauf
  ///   si l'interaction fournit un déclencheur (`actionsTrigger`), que la
  ///   cellule montre alors à la place de ses boutons ;
  /// - [ZSfColumnSizing.minimumWidth] et [ZSfColumnSizing.maximumWidth]
  ///   bornent la largeur dérivée ;
  /// - [ZSfColumnSizing.widthMode] seul, sans largeur, écarte la dérivation :
  ///   la colonne suit ce mode, et n'est alors pas figée (cf.
  ///   [freezeActionsColumn]).
  ///
  /// Une action **sans icône** se rend par un bouton texte, dont la largeur
  /// dépend du libellé : tant qu'une ligne rendue en porte une, la largeur
  /// n'est pas dérivée et la colonne prend celle que lui donne le mode de
  /// largeur de la grille. Déclarer ici une largeur pour `'__zActions'` reste
  /// le moyen de la fixer.
  final Map<String, ZSfColumnSizing> columnSizing;

  /// Autorise le **redimensionnement de colonne par l'utilisateur** (glisser
  /// la bordure d'en-tête). Défaut `false` (rendu inchangé).
  ///
  /// Les largeurs redimensionnées sont **conservées** dans un
  /// `ValueNotifier` local au widget de grille : elles survivent aux rebuilds
  /// SANS `setState` à l'échelle de la liste (AD-2) — seule la sous-arborescence
  /// de la grille est reconstruite, la `DataGridSource` mémoïsée et le
  /// `DataGridController` (donc scroll et sélection) sont préservés.
  final bool allowColumnResizing;

  /// **Hauteur de ligne adaptative au contenu** : chaque ligne prend la
  /// hauteur INTRINSÈQUE de sa donnée (texte long rendu sur plusieurs
  /// lignes), plancher [_kMinRowHeight] (48 dp, AD-13), plafond
  /// [maxRowHeight] s'il est fourni. Défaut `false` : hauteur fixe de 48 dp
  /// et cellules tronquées à l'ellipse — rendu strictement inchangé.
  ///
  /// À `true`, les cellules de données **passent à la ligne** (`softWrap`,
  /// plus d'ellipse) et s'alignent en haut : sans cela la hauteur
  /// intrinsèque resterait celle d'une ligne unique et le réglage serait
  /// inerte.
  final bool adaptiveRowHeight;

  /// Plafond de hauteur de ligne quand [adaptiveRowHeight] est actif, ou
  /// `null` (défaut) pour ne pas plafonner. Sans effet sinon.
  final double? maxRowHeight;

  /// **Style CONDITIONNEL par cellule** : résolu à chaque rendu de ligne
  /// depuis les types **neutres** déjà publics de `zcrud_core` ([ZListRow]
  /// complet + [ZListColumn] courante), et renvoyant un [ZSfCellStyle] (fond,
  /// style de texte, alignement, marge, `maxLines`) ou `null` pour laisser la
  /// cellule au rendu par défaut. Défaut `null` : aucun style conditionnel,
  /// rendu strictement inchangé.
  ///
  /// Il généralise [cellColorBuilder] : si les DEUX sont fournis, le fond de [cellStyleBuilder] est
  /// **prioritaire**, et il retombe sur celui de [cellColorBuilder] quand il
  /// ne déclare pas de fond.
  ///
  /// Aucun type Syncfusion n'est exposé à l'appelant et AUCUN champ n'est
  /// ajouté à `zcrud_core`.
  ///
  /// Une exception levée ici ne fait tomber que sa cellule, rendue comme sans
  /// style conditionnel : elle est signalée par `FlutterError.reportError`, une
  /// fois par colonne pour un même jeu de données.
  final ZSfCellStyle? Function(ZListRow row, ZListColumn column)?
      cellStyleBuilder;

  /// **Fige la colonne d'actions de ligne en fin de grille** — à droite en
  /// lecture gauche-à-droite, à gauche en lecture droite-à-gauche — pour
  /// qu'elle reste à l'écran quand les colonnes de données défilent
  /// horizontalement. Défaut `true`.
  ///
  /// La colonne n'est figée que si elle tient dans la **moitié de la largeur
  /// disponible**. Au-delà — de nombreuses actions sur un téléphone, par
  /// exemple — elle défile avec les données, qui gardent ainsi leur place à
  /// l'écran. Elle n'est pas figée non plus quand :
  /// - la liste ne porte aucune action de ligne (`interaction.actionsFor`
  ///   absent), ou qu'aucune ligne rendue n'en a — sauf actions repliées
  ///   (`ZListInteraction.actionsCollapsed`) : la colonne, large d'un seul
  ///   déclencheur, est alors figée sans que les actions soient résolues ;
  /// - sa largeur n'est pas connue avant la mise en page : une action sans
  ///   icône sans largeur déclarée, ou un mode de largeur déclaré pour elle
  ///   dans [columnSizing] ;
  /// - la grille n'a aucune autre colonne, ou n'est pas bornée en largeur.
  ///
  /// La largeur comparée est celle que la colonne reçoit : redimensionnée
  /// par l'utilisateur, sinon déclarée dans [columnSizing], sinon dérivée des
  /// actions affichées. Avec un pager, la décision suit la page courante.
  ///
  /// `false` : la colonne n'est jamais figée ; elle défile avec les données.
  final bool freezeActionsColumn;

  @override
  Widget build(
    BuildContext context,
    ZListRenderRequest request, {
    ZListInteraction? interaction,
  }) {
    return _ZSfDataGrid(
      request: request,
      interaction: interaction,
      onLoadMore: onLoadMore,
      headerRowHeight: headerRowHeight,
      columnWidthMode: columnWidthMode,
      withOrderNumber: withOrderNumber,
      orderColumnHeader: orderColumnHeader,
      cellColorBuilder: cellColorBuilder,
      rowsPerPage: rowsPerPage,
      copyCellOnLongPress: copyCellOnLongPress,
      copiedMessageKey: copiedMessageKey,
      swipeToRevealActions: swipeToRevealActions,
      swipeMaxOffset: swipeMaxOffset,
      stackedHeaders: stackedHeaders,
      columnSizing: columnSizing,
      allowColumnResizing: allowColumnResizing,
      adaptiveRowHeight: adaptiveRowHeight,
      maxRowHeight: maxRowHeight,
      cellStyleBuilder: cellStyleBuilder,
      freezeActionsColumn: freezeActionsColumn,
    );
  }
}

/// Widget stateful portant la source **mémoïsée** + le `DataGridController`
/// **persistant**. C'est lui qui immunise scroll/sélection contre les
/// rebuilds.
class _ZSfDataGrid extends StatefulWidget {
  const _ZSfDataGrid({
    required this.request,
    this.interaction,
    this.onLoadMore,
    this.headerRowHeight = _kMinRowHeight,
    this.columnWidthMode,
    this.withOrderNumber = false,
    this.orderColumnHeader = '#',
    this.cellColorBuilder,
    this.rowsPerPage,
    this.copyCellOnLongPress = false,
    this.copiedMessageKey = _kCopiedMessageKey,
    this.swipeToRevealActions = false,
    this.swipeMaxOffset,
    this.stackedHeaders = const <List<ZSfStackedHeader>>[],
    this.columnSizing = const <String, ZSfColumnSizing>{},
    this.allowColumnResizing = false,
    this.adaptiveRowHeight = false,
    this.maxRowHeight,
    this.cellStyleBuilder,
    this.freezeActionsColumn = true,
  });

  final ZListRenderRequest request;
  final ZListInteraction? interaction;
  final Future<void> Function()? onLoadMore;
  final double headerRowHeight;
  final ColumnWidthMode? columnWidthMode;
  final bool withOrderNumber;
  final String orderColumnHeader;
  final Color? Function(ZListRow row, ZListColumn column)? cellColorBuilder;
  final int? rowsPerPage;
  final bool copyCellOnLongPress;
  final String copiedMessageKey;
  final bool swipeToRevealActions;
  final double? swipeMaxOffset;
  final List<List<ZSfStackedHeader>> stackedHeaders;
  final Map<String, ZSfColumnSizing> columnSizing;
  final bool allowColumnResizing;
  final bool adaptiveRowHeight;
  final double? maxRowHeight;
  final ZSfCellStyle? Function(ZListRow row, ZListColumn column)?
      cellStyleBuilder;
  final bool freezeActionsColumn;

  @override
  State<_ZSfDataGrid> createState() => _ZSfDataGridState();
}

class _ZSfDataGridState extends State<_ZSfDataGrid> {
  late _ZListDataGridSource _source;
  final DataGridController _controller = DataGridController();
  // Contrôleur du pager numéroté — créé UNE FOIS et conservé (jamais recréé
  // par `build`, comme `_controller`) pour que la page courante survive aux
  // rebuilds. Instancié même quand le pager n'est pas monté (objet inerte et
  // sans coût : aucune allocation Syncfusion lourde).
  final DataPagerController _pagerController = DataPagerController();
  // Largeurs redimensionnées par l'utilisateur, par `columnName`. Notifier
  // LOCAL (jamais un `setState` à l'échelle de la liste, AD-2) ; consommé par
  // un `ValueListenableBuilder` posé UNIQUEMENT quand le redimensionnement
  // est autorisé.
  final ValueNotifier<Map<String, double>> _resizedWidths =
      ValueNotifier<Map<String, double>>(const <String, double>{});
  bool _syncingSelection = false;

  // Rang de la première colonne À L'ÉCRAN : c'est sa cellule qui porte le
  // libellé d'une ligne teintée. Suit le défilement horizontal sans
  // reconstruire la grille.
  final ValueNotifier<int> _firstVisibleColumn = ValueNotifier<int>(0);
  double _horizontalOffset = 0;
  List<GridColumn> _laidOutColumns = const <GridColumn>[];

  bool get _hasActions => widget.interaction?.actionsFor != null;

  /// Tri d'en-tête **délégué** : offert ssi l'interaction porte un rappel de
  /// demande. La grille affiche alors le tri reçu et remonte les gestes ; elle
  /// n'ordonne jamais elle-même.
  bool get _delegatesSort => widget.interaction?.onSortChanged != null;

  /// Déclencheur unique des actions d'une ligne, ou `null` : sans actions, il
  /// n'a rien à présenter (contrat de `ZListInteraction.actionsTrigger`).
  ZRowActionsTriggerBuilder? get _actionsTrigger =>
      _hasActions ? widget.interaction?.actionsTrigger : null;

  /// Toutes les lignes présentent leurs actions par le seul déclencheur — sans
  /// déclencheur, jamais : les actions ne sont pas retirées faute de lui.
  bool get _actionsCollapsed =>
      _actionsTrigger != null &&
      (widget.interaction?.actionsCollapsed ?? false);

  /// Déclaration EFFECTIVE de la colonne de numéro d'ordre.
  ///
  /// La déclaration portée par la requête (donc par le schéma, via
  /// `ZColumnPolicy`) fait foi dès qu'elle est active : elle porte en-tête,
  /// largeur et décalage de page. À défaut, le raccourci historique
  /// `withOrderNumber` est traduit dans le MÊME vocabulaire — de sorte que la
  /// numérotation n'a jamais deux règles, quel que soit le chemin déclaratif
  /// emprunté.
  static ZListOrdinal _ordinalOf(_ZSfDataGrid widget) {
    final declared = widget.request.ordinal;
    if (declared.enabled) return declared;
    if (!widget.withOrderNumber) return const ZListOrdinal();
    return ZListOrdinal(enabled: true, header: widget.orderColumnHeader);
  }

  ZListOrdinal get _ordinal => _ordinalOf(widget);

  /// Pager monté ssi un [_ZSfDataGrid.rowsPerPage] strictement positif est
  /// fourni (défaut `null` ⇒ jamais).
  bool get _hasPager => (widget.rowsPerPage ?? 0) > 0;

  /// Swipe actif ssi demandé ET qu'il y a des actions à révéler (sans
  /// `actionsFor`, un swipe ne révélerait rien : autant le désactiver).
  bool get _swipeEnabled => widget.swipeToRevealActions && _hasActions;

  @override
  void initState() {
    super.initState();
    _source = _ZListDataGridSource(
      widget.request.columns,
      widget.request.rows,
      actionsFor: widget.interaction?.actionsFor,
      ordinal: _ordinal,
      cellColorBuilder: widget.cellColorBuilder,
      onLoadMore: widget.onLoadMore,
      rowsPerPage: widget.rowsPerPage,
      wrapCellText: widget.adaptiveRowHeight,
      cellStyleBuilder: widget.cellStyleBuilder,
      actionsTrigger: _actionsTrigger,
      actionsCollapsed: _actionsCollapsed,
      tintFor: widget.interaction?.tintFor,
      firstVisibleColumn: _firstVisibleColumn,
    );
    _source
      ..delegatesSort = _delegatesSort
      // Une page qui change remplace les lignes de la grille : la sélection
      // reçue se réapplique à celles qui viennent d'apparaître.
      ..onPageShown = _syncControllerFromInteraction;
    // Amorçage du miroir AVANT la première construction de la grille : un
    // listing qui se recharge démonte et remonte la grille, qui doit renaître
    // en indiquant le tri déjà demandé. Syncfusion réclame alors le focus ;
    // [_ZGridFocusFrame] l'en empêche.
    if (_delegatesSort) _mirrorRequestedSorts();
    _syncControllerFromInteraction();
  }

  @override
  void didUpdateWidget(_ZSfDataGrid old) {
    super.didUpdateWidget(old);
    final newActionsFor = widget.interaction?.actionsFor;
    final oldActionsFor = old.interaction?.actionsFor;
    // La PRÉSENCE d'actions (null ↔ non-null) modifie le nombre de cellules par
    // ligne (colonne d'actions) → reconstruction nécessaire.
    final actionsPresenceChanged =
        (newActionsFor != null) != (oldActionsFor != null);
    // La colonne d'ordre modifie elle aussi le nombre de cellules par ligne.
    final newOrdinal = _ordinal;
    final oldOrdinal = _ordinalOf(old);
    final orderNumberChanged = newOrdinal != oldOrdinal;

    // La taille de page change la TRANCHE visible : la source doit la
    // recalculer (mise à jour en place, jamais de recréation).
    if (widget.rowsPerPage != old.rowsPerPage) {
      _source.refreshRowsPerPage(widget.rowsPerPage);
    }
    // Le passage à la ligne des cellules suit la hauteur adaptative.
    if (widget.adaptiveRowHeight != old.adaptiveRowHeight) {
      _source.refreshWrapCellText(widget.adaptiveRowHeight);
    }

    if (widget.request != old.request ||
        actionsPresenceChanged ||
        orderNumberChanged) {
      // MISE À JOUR EN PLACE de la source mémoïsée (jamais recréée) quand les
      // DONNÉES (lignes/colonnes) — ou la présence d'actions/colonne d'ordre —
      // changent : reconstruit les `DataGridRow` puis notifie la grille.
      _source.update(
        widget.request.columns,
        widget.request.rows,
        newActionsFor,
        ordinal: newOrdinal,
      );
    } else if (!identical(newActionsFor, oldActionsFor)) {
      // Performance : SEULE la closure `actionsFor` a changé d'identité
      // (recréée à chaque `build` de `DynamicList._buildInteraction`, ex. à
      // chaque changement de sélection) alors que les DONNÉES sont inchangées.
      // On RAFRAÎCHIT uniquement la référence de résolution SANS effacer /
      // reconstruire les `DataGridRow` (l'actions-cell est résolue
      // paresseusement dans `buildRow`) : cocher une case ne reconstruit plus
      // toute la source de grille (mémoïsation préservée).
      _source.refreshActions(newActionsFor);
    }
    // `cellColorBuilder`/`onLoadMore` ne touchent ni le nombre ni l'identité des
    // `DataGridRow` : rafraîchi paresseusement, comme `actionsFor`.
    if (!identical(widget.cellColorBuilder, old.cellColorBuilder)) {
      _source.refreshCellColorBuilder(widget.cellColorBuilder);
    }
    if (!identical(widget.cellStyleBuilder, old.cellStyleBuilder)) {
      _source.refreshCellStyleBuilder(widget.cellStyleBuilder);
    }
    if (!identical(widget.onLoadMore, old.onLoadMore)) {
      _source.refreshOnLoadMore(widget.onLoadMore);
    }
    // Présentation des actions (boutons, déclencheur, repli) : les cellules
    // sont reconstruites seulement si elle change réellement.
    _source.refreshActionsPresentation(_actionsTrigger, _actionsCollapsed);
    // Teinte : la référence seule est rafraîchie. La reconstruction en cours
    // passe à la grille de nouvelles `GridColumn`, ce qui lui fait
    // reconstruire toutes ses lignes visibles : la teinte y est relue.
    _source.refreshTint(widget.interaction?.tintFor);
    _updateSortMirror();
    if (_answersNewRequest(old)) _returnToStart();
    // Re-synchronise la sélection Syncfusion depuis l'état neutre (source de
    // vérité = `ZListInteraction.selectedIds`, keyé par `id`).
    _syncControllerFromInteraction();
  }

  /// Suit le tri demandé reçu après une reconstruction.
  ///
  /// Hors délégation, rien n'est fait : Syncfusion vide lui-même ses colonnes
  /// triées quand le tri de la grille est retiré, et un tri local posé par
  /// programme reste possible.
  void _updateSortMirror() {
    _source.delegatesSort = _delegatesSort;
    if (!_delegatesSort) return;
    if (_mirrorRequestedSorts()) {
      // `sort()` est le seul signal qui fasse relire `sortedColumns` aux
      // en-têtes ; en délégation il ne réordonne rien (`performSorting`
      // neutre).
      unawaited(_source.sort());
    }
  }

  /// Les lignes reçues répondent-elles à une demande **nouvelle** ? La page et
  /// la hauteur de défilement d'une AUTRE séquence n'ont alors plus de sens.
  ///
  /// La clé de demande en décide ; le tri REÇU aussi — que la grille sache
  /// l'indiquer ou non —, seul signal d'un appelant qui ne déclare pas de clé.
  bool _answersNewRequest(_ZSfDataGrid old) {
    final before = old.interaction?.queryKey;
    final after = widget.interaction?.queryKey;
    if (before != null && after != null && before != after) return true;
    return _delegatesSort &&
        !listEquals<ZSort>(
          old.interaction?.sorts ?? const <ZSort>[],
          widget.interaction?.sorts ?? const <ZSort>[],
        );
  }

  /// Retour au début : première page, haut du défilement vertical. Le
  /// défilement horizontal n'est pas touché.
  ///
  /// La source montre sa première page dès cette construction ; le pager et le
  /// défilement suivent après elle, ni l'un ni l'autre ne se pilotant pendant
  /// un build.
  ///
  /// Le pager se pilote par l'index, jamais par `firstPage()` : appelée alors que le pager montre
  /// déjà sa première page, cette méthode laisse levé un drapeau GLOBAL de
  /// Syncfusion (`_suspendDataPagerUpdate`), qui fige ensuite tous les pagers
  /// de l'application. L'affectation, elle, est sans effet dans ce cas.
  void _returnToStart() {
    if (_hasPager) _source.showFirstPage();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_hasPager) _pagerController.selectedPageIndex = 0;
      unawaited(_controller.scrollToVerticalOffset(0));
    });
  }

  /// Aligne `DataGridSource.sortedColumns` — ce que Syncfusion indique dans
  /// les en-têtes — sur le tri demandé reçu (`ZListInteraction.sorts`).
  ///
  /// Chaque clé est indiquée sur TOUTES les colonnes affichées dont la
  /// `sortKey` vaut `ZSort.field`, avec un même rang ; une clé sans colonne
  /// n'est pas indiquée. Rend `true` si l'indication a changé.
  bool _mirrorRequestedSorts() {
    // Une entrée par clé d'abord, les colonnes suivantes d'une même clé
    // ensuite : la position d'une clé dans la liste est son rang, et
    // l'égalité de [_ZSortIndication] y ramène ses autres colonnes.
    final wanted = <_ZSortIndication>[];
    final others = <_ZSortIndication>[];
    final keys = <String>{};
    for (final sort in widget.interaction?.sorts ?? const <ZSort>[]) {
      if (!keys.add(sort.field)) continue;
      var first = true;
      for (final col in widget.request.columns) {
        if (col.sortKey != sort.field) continue;
        (first ? wanted : others).add(
          _ZSortIndication(
            name: col.name,
            sortKey: sort.field,
            sortDirection: sort.direction == ZSortDirection.desc
                ? DataGridSortDirection.descending
                : DataGridSortDirection.ascending,
          ),
        );
        first = false;
      }
    }
    wanted.addAll(others);
    final current = _source.sortedColumns;
    var same = current.length == wanted.length;
    for (var i = 0; same && i < wanted.length; i++) {
      same = current[i].name == wanted[i].name &&
          current[i].sortDirection == wanted[i].sortDirection;
    }
    if (same) return false;
    current
      ..clear()
      ..addAll(wanted);
    return true;
  }

  /// Rangs peints à partir de deux CLÉS indiquées : deux colonnes d'une même
  /// clé, seule demandée, n'ont pas de rang à montrer.
  bool get _showsSortNumbers {
    final indicated = _source.sortedColumns;
    return indicated.length < 2 || indicated.toSet().length > 1;
  }

  /// `SfDataGrid.onColumnSortChanging` (posé en délégation seulement).
  ///
  /// Syncfusion a reconnu un geste de tri et s'apprête à modifier
  /// `sortedColumns`. Il n'en est retenu que la colonne touchée : la demande se
  /// traduit depuis le tri REÇU ([_requestSort]). Rend toujours `false` —
  /// l'indication ne change que lorsque l'appelant transmet le nouvel état.
  bool _handleColumnSortChanging(
    SortColumnDetails? newSortedColumn,
    SortColumnDetails? oldSortedColumn,
  ) {
    // Au retrait d'une clé, seule l'ancienne entrée est fournie.
    final touched = (newSortedColumn ?? oldSortedColumn)?.name;
    for (final column in widget.request.columns) {
      if (column.name == touched) {
        _requestSort(column);
        break;
      }
    }
    return false;
  }

  /// Traduit un geste de tri sur l'en-tête de [column] — clic ou clavier — en
  /// demande, et la remonte.
  ///
  /// La demande se construit depuis le tri REÇU (`ZListInteraction.sorts`) et
  /// la `sortKey` de la colonne, jamais depuis l'indicateur de Syncfusion : lui
  /// ignore les clés sans colonne, et ne connaît que des colonnes là où deux
  /// d'entre elles peuvent partager une clé.
  ///
  /// La clé suit le cycle croissant, décroissant, retirée. Elle garde son rang
  /// quand son sens s'inverse. Les clés qui ne désignent aucune colonne
  /// affichée sont conservées à leur rang : l'usager ne les voit pas, son geste
  /// ne porte pas sur elles.
  void _requestSort(ZListColumn column) {
    final onSortChanged = widget.interaction?.onSortChanged;
    if (onSortChanged == null || !column.sortable) return;
    final key = column.sortKey;
    final received = widget.interaction?.sorts ?? const <ZSort>[];
    final rank = received.indexWhere((sort) => sort.field == key);
    final ZSort? next = rank < 0
        ? ZSort(key)
        : received[rank].direction == ZSortDirection.asc
            ? ZSort(key, ZSortDirection.desc)
            : null;
    final keepsOthers = _gestureAddsKeys;
    final displayed = <String>{
      for (final col in widget.request.columns) col.sortKey,
    };
    final requested = <ZSort>[
      for (var i = 0; i < received.length; i++)
        if (received[i].field == key) ...<ZSort>[
          if (i == rank && next != null) next,
        ] else if (keepsOthers || !displayed.contains(received[i].field))
          received[i],
      if (rank < 0 && next != null) next,
    ];
    onSortChanged(List<ZSort>.unmodifiable(requested));
  }

  /// Vrai si un geste de tri AJOUTE une clé aux autres ; faux s'il les
  /// remplace. Plateforme tactile : toujours. Bureau et web : seulement avec
  /// Ctrl (Cmd sur macOS) enfoncé — lu sur le clavier lui-même, l'état que
  /// tient Syncfusion n'étant à jour que si la grille a déjà le focus.
  bool get _gestureAddsKeys {
    final platform = Theme.of(context).platform;
    if (platform == TargetPlatform.macOS) {
      return HardwareKeyboard.instance.isMetaPressed;
    }
    final isDesktop = kIsWeb ||
        platform == TargetPlatform.windows ||
        platform == TargetPlatform.linux;
    return !isDesktop || HardwareKeyboard.instance.isControlPressed;
  }

  /// Clé l10n de l'état de tri de [column] dans le tri demandé REÇU, ou `null`
  /// si aucune clé ne la désigne.
  String? _requestedSortKeyOf(ZListColumn column) {
    for (final sort in widget.interaction?.sorts ?? const <ZSort>[]) {
      if (sort.field != column.sortKey) continue;
      return sort.direction == ZSortDirection.desc
          ? 'list.sort.descending'
          : 'list.sort.ascending';
    }
    return null;
  }

  /// Libellé d'en-tête d'une colonne de données.
  ///
  /// Hors délégation : le libellé seul, sans sémantique ajoutée. En
  /// délégation, l'en-tête est annoncé comme tel, avec l'état du tri qui le
  /// désigne ; s'il est triable, il s'annonce aussi comme un bouton et
  /// s'atteint au clavier. Le nœud n'est PAS un conteneur : il fusionne avec
  /// celui du geste de Syncfusion, qui porte l'action de tap.
  Widget _dataHeaderLabel(BuildContext context, ZListColumn col) {
    final Widget text = Container(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 12),
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        label(context, col.header),
        overflow: TextOverflow.ellipsis,
      ),
    );
    if (!_delegatesSort) return text;
    final stateKey = _requestedSortKeyOf(col);
    if (!col.sortable) {
      return Semantics(
        header: true,
        // Une colonne non triable peut être triée par l'appelant : la flèche
        // qu'elle montre alors s'annonce aussi.
        value: stateKey == null ? null : label(context, stateKey),
        child: text,
      );
    }
    return Semantics(
      header: true,
      button: true,
      value: label(context, stateKey ?? 'list.sort.none'),
      hint: label(context, 'list.sort.hint'),
      child: _ZSortHeaderFocus(
        onActivate: () => _requestSort(col),
        child: text,
      ),
    );
  }

  SelectionMode get _selectionMode {
    switch (widget.interaction?.mode ?? ZListSelectionMode.none) {
      case ZListSelectionMode.none:
        return SelectionMode.none;
      case ZListSelectionMode.single:
        return SelectionMode.single;
      case ZListSelectionMode.multiple:
        return SelectionMode.multiple;
    }
  }

  /// Aligne `controller.selectedRows` sur `interaction.selectedIds` (keyé par
  /// `id`). Marqué `_syncingSelection` pour ne pas re-remonter ce changement
  /// programmatique comme une sélection utilisateur.
  void _syncControllerFromInteraction() {
    final interaction = widget.interaction;
    if (interaction == null || interaction.mode == ZListSelectionMode.none) {
      return;
    }
    final wanted = interaction.selectedIds;
    final rows = <DataGridRow>[
      for (final entry in _source.indexedRows)
        if (wanted.contains(entry.value.id)) entry.key,
    ];
    _syncingSelection = true;
    _controller.selectedRows = rows;
    _syncingSelection = false;
  }

  /// Remonte la sélection utilisateur (mappée `DataGridRow → id` stable) vers
  /// l'état neutre via `interaction.onSelectionChanged`.
  void _handleSelectionChanged(
    List<DataGridRow> addedRows,
    List<DataGridRow> removedRows,
  ) {
    if (_syncingSelection) return;
    final onChanged = widget.interaction?.onSelectionChanged;
    if (onChanged == null) return;
    final ids = <String>{
      for (final row in _controller.selectedRows)
        if (_source.idOf(row) case final String id) id,
    };
    onChanged(ids);
  }

  @override
  void dispose() {
    _controller.dispose();
    _pagerController.dispose();
    _resizedWidths.dispose();
    _firstVisibleColumn.dispose();
    _source.release();
    super.dispose();
  }

  /// Mode de largeur EFFECTIF : la valeur explicite de l'hôte si elle existe,
  /// sinon la dérivation responsive (plateforme × colonnes de DONNÉES).
  ColumnWidthMode _resolveColumnWidthMode(BuildContext context) {
    final explicit = widget.columnWidthMode;
    if (explicit != null) return explicit;
    return ZSfDataGridRenderer.responsiveColumnWidthMode(
      visibleColumnCount: widget.request.columns.length,
      platform: Theme.of(context).platform,
      isWeb: kIsWeb,
    );
  }

  /// Offset de swipe EFFECTIF (cf. [_ZSfDataGrid.swipeMaxOffset]).
  double get _resolvedSwipeMaxOffset {
    final explicit = widget.swipeMaxOffset;
    if (explicit != null) return explicit;
    final count = _source.maxActionCount();
    if (count <= 0) return _kMinRowHeight;
    return count * _kSwipeActionWidth + _kSwipeOffsetPadding;
  }

  /// Long-press d'une cellule : copie la valeur **FORMATÉE** de la cellule
  /// réellement affichée sous le doigt (tri local, en-têtes empilés et page
  /// courante pris en compte).
  ///
  /// Un appui sur une ligne d'en-tête (empilée ou de colonnes), sur une
  /// colonne technique (`#`, actions) ou hors des lignes affichées ne copie
  /// rien : no-op silencieux (AD-10).
  void _handleCellLongPress(DataGridCellLongPressDetails details) {
    // Syncfusion numérote les lignes de la grille ENTIÈRE : lignes d'en-tête
    // empilées, ligne d'en-tête des colonnes, puis les données dans l'ordre
    // peint. Il convertit lui-même par `rowIndex - headerLineCount`
    // (`resolveToRecordIndex`, non exporté), avec `headerLineCount = 1 +
    // stackedHeaderRows.length + résumés du haut` ; cette grille ne pose
    // aucune ligne de résumé.
    final displayIndex = details.rowColumnIndex.rowIndex - _headerLineCount;
    if (displayIndex < 0) return;
    final text = _source.formattedCellAt(
      displayIndex,
      details.column.columnName,
    );
    if (text == null || text.isEmpty) return;
    unawaited(_copyToClipboard(context, text));
  }

  /// Nombre de lignes d'en-tête de la grille : la ligne des libellés de
  /// colonnes, plus une par ligne empilée — [_buildStackedHeaderRows] en pose
  /// exactement une par entrée de `widget.stackedHeaders`.
  int get _headerLineCount => 1 + widget.stackedHeaders.length;

  /// Copie [text] puis notifie via le **toaster injecté** de `zcrud_ui_kit`
  /// (`zToast` → `ZToasterScope`, repli `ScaffoldMessenger`). **Ne lève
  /// jamais** (AD-10) : un échec de la plateforme est absorbé, sans toast de
  /// succès mensonger.
  Future<void> _copyToClipboard(BuildContext context, String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } on Object {
      return;
    }
    if (!context.mounted) return;
    zToast(
      context,
      label(
        context,
        widget.copiedMessageKey,
        fallback: label(context, _kCopyFallbackKey),
      ),
      severity: ZToastSeverity.success,
    );
  }

  /// `SfDataGrid.onSwipeStart` : n'autorise que le sens **start→end**
  /// (parité legacy) — le sens inverse est refusé.
  bool _handleSwipeStart(DataGridSwipeStartDetails details) =>
      details.swipeDirection == DataGridRowSwipeDirection.startToEnd;

  /// `SfDataGrid.startSwipeActionsBuilder` : révèle les actions **déjà
  /// résolues** de la ligne (aucun second canal d'actions).
  Widget _buildSwipeActions(BuildContext context, DataGridRow row, int index) {
    final source = _source.sourceRowOf(row);
    final actions = source == null
        ? const <ZResolvedRowAction>[]
        : _source.resolveActions(source);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final action in actions) _ZSfRowActionButton(action: action),
        ],
      ),
    );
  }

  /// Applique le dimensionnement demandé pour [name] à une `GridColumn` —
  /// **champ par champ** : un réglage absent laisse la valeur d'origine
  /// ([fallbackWidth] pour la largeur, défaut Syncfusion pour le reste).
  GridColumn _sizedColumn({
    required String name,
    required Widget label,
    required double fallbackWidth,
    bool allowSorting = true,
  }) {
    final sizing = widget.columnSizing[name];
    // Largeur redimensionnée par l'utilisateur : prioritaire (c'est son geste
    // le plus récent), sinon la largeur déclarée, sinon la largeur dérivée.
    final resized = _resizedWidths.value[name];
    return GridColumn(
      columnName: name,
      label: label,
      allowSorting: allowSorting,
      width: resized ?? sizing?.width ?? fallbackWidth,
      minimumWidth: sizing?.minimumWidth ?? double.nan,
      maximumWidth: sizing?.maximumWidth ?? double.nan,
      columnWidthMode: sizing?.widthMode ?? ColumnWidthMode.none,
      autoFitPadding: sizing?.autoFitPadding == null
          ? const EdgeInsets.all(16)
          : EdgeInsets.all(sizing!.autoFitPadding!),
    );
  }

  /// Lignes d'en-tête EMPILÉES (multi-lignes), ou liste vide (défaut).
  /// Libellés = clés l10n résolues au rendu ; fond dérivé du `ColorScheme`
  /// (FR-26 : aucune couleur codée en dur).
  List<StackedHeaderRow> _buildStackedHeaderRows(BuildContext context) {
    if (widget.stackedHeaders.isEmpty) return const <StackedHeaderRow>[];
    final scheme = Theme.of(context).colorScheme;
    return <StackedHeaderRow>[
      for (final row in widget.stackedHeaders)
        StackedHeaderRow(
          cells: <StackedHeaderCell>[
            for (final group in row)
              StackedHeaderCell(
                columnNames: group.columnNames,
                child: Semantics(
                  header: true,
                  container: true,
                  child: Container(
                    alignment: AlignmentDirectional.center,
                    padding:
                        const EdgeInsetsDirectional.symmetric(horizontal: 12),
                    color: scheme.surfaceContainerHighest,
                    child: Text(
                      label(context, group.labelKey),
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
    ];
  }

  /// `SfDataGrid.onQueryRowHeight` (posé UNIQUEMENT si
  /// [_ZSfDataGrid.adaptiveRowHeight]) : hauteur INTRINSÈQUE du contenu,
  /// bornée par le plancher tactile 48 dp (AD-13) et le plafond optionnel.
  double _queryRowHeight(RowHeightDetails details) {
    final intrinsic = details.getIntrinsicRowHeight(details.rowIndex);
    final max = widget.maxRowHeight;
    if (intrinsic < _kMinRowHeight) return _kMinRowHeight;
    if (max != null && intrinsic > max) return max;
    return intrinsic;
  }

  /// Persiste la largeur redimensionnée par l'utilisateur SANS `setState` à
  /// l'échelle de la liste (AD-2) : la notification ne reconstruit que la
  /// sous-arborescence du `ValueListenableBuilder` posé autour de la grille
  /// (source mémoïsée et `DataGridController` préservés ⇒ scroll et sélection
  /// intacts).
  bool _handleColumnResizeUpdate(ColumnResizeUpdateDetails details) {
    _resizedWidths.value = <String, double>{
      ..._resizedWidths.value,
      details.column.columnName: details.width,
    };
    return true;
  }

  /// Trois dimensions dépendent des actions des lignes de la tranche visible :
  /// l'offset de swipe **dérivé**, la largeur **dérivée** de la colonne
  /// d'actions, et son figeage. Or cette tranche change avec la page, et des
  /// droits rafraîchis peuvent n'apparaître qu'à la peinture d'une ligne, sans
  /// que ce widget soit reconstruit. Le rafraîchissement n'est posé que si la
  /// CONFIGURATION peut faire suivre l'une de ces dimensions — jamais pour une
  /// liste sans action, ni quand l'appelant a tout imposé.
  bool get _followsVisibleSlice {
    if (!_hasActions) return false;
    return _derivesActionsWidth ||
        widget.freezeActionsColumn ||
        (_swipeEnabled && widget.swipeMaxOffset == null);
  }

  /// Vrai quand la largeur de la colonne d'actions se **dérive** des actions
  /// affichées : l'hôte n'a déclaré pour elle, dans `columnSizing`, ni largeur
  /// ni mode de largeur. Sa déclaration prime — une largeur s'applique telle
  /// quelle, un mode de largeur confie le dimensionnement à Syncfusion.
  bool get _derivesActionsWidth {
    if (!_hasActions) return false;
    final sizing = widget.columnSizing[_kActionsColumnName];
    return sizing?.width == null && sizing?.widthMode == null;
  }

  /// Largeur **dérivée** de la colonne d'actions — le plus grand nombre
  /// d'actions d'une ligne rendue × l'emprise d'un bouton, plus la marge,
  /// ou celle du seul déclencheur quand les actions sont repliées, le tout
  /// borné par le minimum et le maximum que l'hôte a pu déclarer —, ou
  /// `double.nan` quand elle ne se dérive pas.
  ///
  /// [availableWidth] est la largeur offerte à la grille : avec un
  /// déclencheur, des boutons qui demanderaient plus de la moitié de cette
  /// largeur sont repliés en déclencheur, et la colonne prend sa largeur.
  double _derivedActionsWidth({double availableWidth = double.infinity}) {
    if (!_derivesActionsWidth) return double.nan;
    final double width;
    if (_actionsCollapsed) {
      // Repli demandé : chaque cellule montre un déclencheur de 48 dp, quels
      // que soient le nombre et la nature des actions. Aucune n'est résolue
      // pour dimensionner la colonne.
      width = _kCollapsedActionsWidth;
    } else {
      final count = _source.maxActionCount();
      final iconOnly = _source.actionsAreIconOnly();
      final buttonsWidth = count * _kRowActionExtent + _kActionsColumnMargin;
      if (_actionsTrigger != null &&
          count > 0 &&
          iconOnly &&
          availableWidth.isFinite &&
          buttonsWidth > availableWidth * _kFrozenActionsMaxViewportShare) {
        // Repli d'office : même largeur que le repli demandé.
        width = _kCollapsedActionsWidth;
      } else if (!iconOnly) {
        // Une action SANS icône est un bouton texte : sa largeur est celle de
        // son libellé, pas 48 dp. La règle « n × 48 » la sous-dimensionnerait
        // et la cellule déborderait. Tant qu'une ligne rendue en porte une, on
        // ne dérive donc rien : la colonne garde le dimensionnement de
        // Syncfusion (avec un déclencheur, la cellule se replie d'elle-même si
        // ses boutons ne tiennent pas).
        return double.nan;
      } else {
        width = buttonsWidth;
      }
    }
    // Les bornes de l'hôte s'appliquent ICI, sans être laissées à Syncfusion :
    // il ne tient pas le minimum d'une colonne dont la largeur explicite lui
    // est inférieure (mesuré : largeur 112, minimum 340 ⇒ mise en page à 112).
    // Une largeur déjà bornée, elle, est reprise telle quelle.
    final sizing = widget.columnSizing[_kActionsColumnName];
    final min = sizing?.minimumWidth;
    final max = sizing?.maximumWidth;
    if (min != null && width < min) return min;
    if (max != null && width > max) return max;
    return width;
  }

  /// Vrai si le figeage d'une colonne d'actions large de [actionsWidth],
  /// demandé par la configuration, est **envisageable** au vu des lignes
  /// rendues : il reste alors à comparer cette largeur à celle offerte à la
  /// grille ([_fitsFrozenBudget]), que seule la mise en page connaît.
  bool _mayFreezeActionsColumn(
    double actionsWidth, {
    required int columnCount,
  }) {
    // Une grille réduite à sa colonne d'actions n'a rien à faire défiler
    // sous un volet figé.
    if (columnCount < 2) return false;
    // Largeur inconnue avant la mise en page (bouton texte, ou mode de
    // largeur confié à Syncfusion) : rien à comparer au budget.
    if (!actionsWidth.isFinite) return false;
    // Repli demandé : la colonne tient dans un déclencheur, ses actions ne
    // sont pas résolues pour en décider.
    if (_actionsCollapsed) return true;
    // Aucune ligne rendue ne porte d'action : il n'y a rien à garder à
    // l'écran, et un volet figé vide afficherait son séparateur pour rien.
    return _source.maxActionCount() > 0;
  }

  /// Vrai si une colonne d'actions large de [actionsWidth] tient dans le
  /// budget d'un volet figé, pour une grille large de [availableWidth].
  static bool _fitsFrozenBudget(double actionsWidth, double availableWidth) {
    // Largeur non bornée (grille posée dans un défilement horizontal, p. ex.)
    // : aucun viewport contre lequel figer. Syncfusion y substitue une largeur
    // minimale interne, que ce widget ne connaît pas.
    if (!availableWidth.isFinite) return false;
    return actionsWidth <= availableWidth * _kFrozenActionsMaxViewportShare;
  }

  @override
  Widget build(BuildContext context) {
    // Le redimensionnement interactif est le SEUL cas où la grille doit se
    // reconstruire sur un état local : on n'interpose le builder QUE là
    // (défaut ⇒ arbre de widgets strictement identique au rendu historique).
    if (!widget.allowColumnResizing) return _buildSliceAwareGrid(context);
    return ValueListenableBuilder<Map<String, double>>(
      valueListenable: _resizedWidths,
      builder: (context, _, _) => _buildSliceAwareGrid(context),
    );
  }

  /// Reconstruit la grille quand la TRANCHE visible change, et seulement si
  /// une dimension en dépend ([_followsVisibleSlice]) : ni une liste sans
  /// pager, ni une liste sans action n'ajoutent de builder — et ce rebuild
  /// reste confiné à la sous-arborescence de la grille (source mémoïsée et
  /// contrôleur préservés : scroll et sélection intacts, AD-2).
  Widget _buildSliceAwareGrid(BuildContext context) {
    if (!_followsVisibleSlice) return _buildGrid(context);
    return ValueListenableBuilder<int>(
      valueListenable: _source.visibleSliceRevision,
      builder: (context, _, _) => _buildGrid(context),
    );
  }

  /// Colonnes de la grille, la colonne d'actions dimensionnée pour une grille
  /// large de [availableWidth] (infinie quand elle n'est pas connue).
  List<GridColumn> _columnsFor(BuildContext context, double availableWidth) {
    final ordinal = _ordinal;
    return <GridColumn>[
      if (ordinal.enabled)
        _sizedColumn(
          name: _kOrderColumnName,
          // La colonne d'ordre n'est PAS triable : elle décrit la position à
          // l'écran, la trier n'aurait rien à réordonner.
          allowSorting: false,
          fallbackWidth: ordinal.width,
          label: Container(
            alignment: Alignment.center,
            child: Text(
              ordinal.header,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      for (final col in widget.request.columns)
        _sizedColumn(
          name: col.name,
          // Capacité déclarée par la colonne : une colonne non triable n'offre
          // jamais le geste, même quand la grille délègue le tri.
          allowSorting: col.sortable,
          fallbackWidth: col.width ?? double.nan,
          label: _dataHeaderLabel(context, col),
        ),
      if (_hasActions)
        _sizedColumn(
          name: _kActionsColumnName,
          // La colonne d'actions n'est PAS triable : elle ne porte aucune
          // donnée, un tri n'aurait rien à ordonner.
          allowSorting: false,
          // JAMAIS `double.nan` tant que la largeur se dérive : en largeur
          // automatique, Syncfusion mesure l'en-tête sur le NOM TECHNIQUE
          // de la colonne (`ColumnSizer.computeHeaderCellWidth` lit
          // `columnName`) — la colonne prendrait la largeur du mot
          // `__zActions`, sans rapport avec ses boutons.
          fallbackWidth: _derivedActionsWidth(availableWidth: availableWidth),
          label: const SizedBox.shrink(),
        ),
    ];
  }

  /// Suit le défilement HORIZONTAL de la grille : la première colonne à
  /// l'écran porte le libellé des lignes teintées.
  bool _handleScroll(ScrollUpdateNotification notification) {
    // Profondeur 1 : le défilement horizontal de la grille vit dans son
    // défilement vertical (profondeur 0) ; au-delà, c'est celui d'une cellule.
    if (notification.depth == 1 &&
        notification.metrics.axis == Axis.horizontal) {
      _horizontalOffset = notification.metrics.pixels;
      _updateFirstVisibleColumn();
    }
    return false;
  }

  void _updateFirstVisibleColumn() {
    var end = 0.0;
    var first = 0;
    for (var i = 0; i < _laidOutColumns.length; i++) {
      final width = _laidOutColumns[i].actualWidth;
      if (width.isNaN) return; // Pas encore mise en page.
      end += width;
      first = i;
      // Un filet d'un demi-pixel n'est pas une cellule à l'écran.
      if (end > _horizontalOffset + 0.5) break;
    }
    _firstVisibleColumn.value = first;
  }

  Widget _buildGrid(BuildContext context) {
    final Widget grid;
    if (_hasActions &&
        (widget.freezeActionsColumn || _actionsTrigger != null)) {
      // Deux décisions se prennent sur la largeur RÉELLEMENT offerte à la
      // grille, que seule la mise en page connaît : le figeage de la colonne
      // d'actions (budget du volet figé) et, avec un déclencheur, le repli
      // des boutons qui ne tiennent pas dans ce même budget. Le
      // `LayoutBuilder` n'est interposé que si la CONFIGURATION en demande
      // une : une liste sans action, sans figeage ni déclencheur, garde
      // l'arbre de widgets historique. Sa présence ne dépend JAMAIS des
      // données (page sans action, action sans icône, ACL rafraîchie) : un
      // parent qui changerait de type au gré des lignes remonterait
      // `SfDataGrid` et perdrait son état (défilement). `SfDataGrid` se
      // construit lui-même sous un `LayoutBuilder` : celui-ci n'ajoute aucune
      // contrainte.
      grid = LayoutBuilder(
        builder: (context, constraints) {
          final columns = _columnsFor(context, constraints.maxWidth);
          // Largeur que la colonne RECEVRA : celle que porte sa `GridColumn`
          // (redimensionnée, déclarée ou dérivée — l'arbitrage de
          // [_sizedColumn]), jamais un second calcul qui pourrait s'en
          // écarter.
          final actionsWidth = columns.last.width;
          return _buildSfDataGrid(
            context,
            columns,
            freezeActionsColumn: widget.freezeActionsColumn &&
                _mayFreezeActionsColumn(
                  actionsWidth,
                  columnCount: columns.length,
                ) &&
                _fitsFrozenBudget(actionsWidth, constraints.maxWidth),
          );
        },
      );
    } else {
      grid = _buildSfDataGrid(
        context,
        _columnsFor(context, double.infinity),
        freezeActionsColumn: false,
      );
    }

    // Défaut (`rowsPerPage == null`) : la grille est la RACINE — arbre de
    // widgets strictement identique au rendu historique (pas de `Column`
    // interposée, aucun pager).
    if (!_hasPager) return grid;

    return Column(
      children: <Widget>[
        // La grille garde tout l'espace restant ET sa virtualisation (elle ne
        // rend que la tranche de la page courante, ligne par ligne).
        Expanded(child: grid),
        SizedBox(
          height: _kPagerHeight,
          child: SfDataPager(
            delegate: _source,
            controller: _pagerController,
            pageCount: _source.pageCount.toDouble(),
            direction: Axis.horizontal,
          ),
        ),
      ],
    );
  }

  /// Le `SfDataGrid` lui-même, pour des [columns] déjà dimensionnées.
  ///
  /// [freezeActionsColumn] fige la DERNIÈRE colonne — la colonne d'actions —
  /// côté fin : `footerFrozenColumnsCount` désigne le bord droit en lecture
  /// gauche-à-droite et le bord gauche en lecture droite-à-gauche, sans rien
  /// avoir à inverser ici.
  Widget _buildSfDataGrid(
    BuildContext context,
    List<GridColumn> columns, {
    required bool freezeActionsColumn,
  }) {
    _laidOutColumns = columns;
    if (widget.interaction?.tintFor != null) {
      // Les largeurs effectives ne sont connues qu'après la mise en page.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _updateFirstVisibleColumn();
      });
    }
    return NotificationListener<ScrollUpdateNotification>(
      onNotification: _handleScroll,
      child: _ZGridFocusFrame(
        onMounted: () => _horizontalOffset = 0,
        child: _sfDataGrid(
          context,
          columns,
          freezeActionsColumn: freezeActionsColumn,
        ),
      ),
    );
  }

  SfDataGrid _sfDataGrid(
    BuildContext context,
    List<GridColumn> columns, {
    required bool freezeActionsColumn,
  }) {
    return SfDataGrid(
      source: _source,
      controller: _controller,
      columns: columns,
      footerFrozenColumnsCount: freezeActionsColumn ? 1 : 0,
      stackedHeaderRows: _buildStackedHeaderRows(context),
      rowHeight: _kMinRowHeight,
      // Un en-tête qui offre le tri est une cible tactile : plancher de 48 dp
      // (AD-13). Sans tri offert, la hauteur demandée est transmise telle
      // quelle.
      headerRowHeight: _delegatesSort && widget.headerRowHeight < _kMinRowHeight
          ? _kMinRowHeight
          : widget.headerRowHeight,
      columnWidthMode: _resolveColumnWidthMode(context),
      gridLinesVisibility: GridLinesVisibility.horizontal,
      headerGridLinesVisibility: GridLinesVisibility.horizontal,
      selectionMode: _selectionMode,
      navigationMode: GridNavigationMode.row,
      onSelectionChanged: _handleSelectionChanged,
      onCellLongPress: widget.copyCellOnLongPress ? _handleCellLongPress : null,
      allowSwiping: _swipeEnabled,
      swipeMaxOffset: _swipeEnabled
          ? _resolvedSwipeMaxOffset
          : _kSyncfusionDefaultSwipeMaxOffset,
      onSwipeStart: _swipeEnabled ? _handleSwipeStart : null,
      startSwipeActionsBuilder: _swipeEnabled ? _buildSwipeActions : null,
      allowColumnsResizing: widget.allowColumnResizing,
      onColumnResizeUpdate:
          widget.allowColumnResizing ? _handleColumnResizeUpdate : null,
      onQueryRowHeight: widget.adaptiveRowHeight ? _queryRowHeight : null,
      loadMoreViewBuilder:
          widget.onLoadMore == null ? null : _buildLoadMoreView,
      // Tri d'en-tête : posé en délégation SEULEMENT. La reconnaissance du
      // geste, l'indicateur et les rangs sont ceux de Syncfusion ; la
      // traduction du geste est la nôtre, et l'ordre des lignes reste celui de
      // la requête.
      allowSorting: _delegatesSort,
      allowMultiColumnSorting: _delegatesSort,
      allowTriStateSorting: _delegatesSort,
      showSortNumbers: _delegatesSort && _showsSortNumbers,
      onColumnSortChanging: _delegatesSort ? _handleColumnSortChanging : null,
    );
  }

  /// `SfDataGrid.loadMoreViewBuilder` : rendu quand le scroll vertical
  /// atteint la fin ET que [ZSfDataGridRenderer.onLoadMore] est fourni. Posé
  /// sur `SfDataGrid` QUE dans ce cas (`build`, ci-dessus) — un renderer par
  /// défaut (`onLoadMore == null`) ne voit jamais ce builder appelé.
  Widget? _buildLoadMoreView(BuildContext context, LoadMoreRows loadMoreRows) {
    return _ZAutoLoadMoreView(loadMoreRows: loadMoreRows);
  }
}

/// Vue "infinite scrolling" : déclenche IMMÉDIATEMENT [loadMoreRows] (pas de
/// bouton — auto-`loadMore` dès que le scroll vertical atteint la fin de
/// l'extent, seuil natif Syncfusion) et affiche un indicateur de progression
/// accessible pendant l'attente ; se réduit à une hauteur nulle une fois la
/// page intégrée. Réutilise la clé l10n `list.loading` déjà enregistrée dans
/// `zcrud_core` (AUCUNE nouvelle clé, ce package n'écrit pas dans
/// `zcrud_core`).
class _ZAutoLoadMoreView extends StatefulWidget {
  const _ZAutoLoadMoreView({required this.loadMoreRows});

  final LoadMoreRows loadMoreRows;

  @override
  State<_ZAutoLoadMoreView> createState() => _ZAutoLoadMoreViewState();
}

class _ZAutoLoadMoreViewState extends State<_ZAutoLoadMoreView> {
  // Capturé UNE FOIS à la création de l'état : Syncfusion recrée ce widget à
  // chaque déclenchement de fin de scroll (`_isLoadMoreViewLoaded` remis à
  // `false` par la source amont), jamais pendant l'attente d'un même appel.
  late final Future<void> _future = widget.loadMoreRows();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Semantics(
            liveRegion: true,
            container: true,
            label: label(context, 'list.loading'),
            child: const SizedBox(
              height: _kMinRowHeight,
              width: double.infinity,
              child: Center(child: ZLoadingIndicator()),
            ),
          );
        }
        return const SizedBox.shrink();
      },
    );
  }
}

/// Source de données `SfDataGrid` **mémoïsée** mappant chaque [ZListRow] vers
/// une `DataGridRow` de cellules texte via le **format neutre partagé**
/// `col.formatRow(row.cells[col.name], row.cells)`. Une cellule d'actions
/// (widgets déjà résolus) est ajoutée si [_actionsFor] est fourni. Mise à jour
/// **en place** via [update] (jamais recréée par `build`).
class _ZListDataGridSource extends DataGridSource {
  _ZListDataGridSource(
    List<ZListColumn> columns,
    List<ZListRow> rows, {
    List<ZResolvedRowAction> Function(ZListRow row)? actionsFor,
    ZListOrdinal ordinal = const ZListOrdinal(),
    Color? Function(ZListRow row, ZListColumn column)? cellColorBuilder,
    Future<void> Function()? onLoadMore,
    int? rowsPerPage,
    bool wrapCellText = false,
    ZSfCellStyle? Function(ZListRow row, ZListColumn column)? cellStyleBuilder,
    ZRowActionsTriggerBuilder? actionsTrigger,
    bool actionsCollapsed = false,
    ZRowTint? Function(ZListRow row)? tintFor,
    required this._firstVisibleColumn,
  }) {
    _actionsTrigger = actionsTrigger;
    _actionsCollapsed = actionsCollapsed;
    _tintFor = tintFor;
    _cellColorBuilder = cellColorBuilder;
    _cellStyleBuilder = cellStyleBuilder;
    _onLoadMore = onLoadMore;
    _rowsPerPage = rowsPerPage;
    _wrapCellText = wrapCellText;
    update(columns, rows, actionsFor, ordinal: ordinal);
  }

  List<ZListColumn> _columns = const <ZListColumn>[];
  List<ZResolvedRowAction> Function(ZListRow row)? _actionsFor;
  ZListOrdinal _ordinal = const ZListOrdinal();
  Color? Function(ZListRow row, ZListColumn column)? _cellColorBuilder;
  ZSfCellStyle? Function(ZListRow row, ZListColumn column)? _cellStyleBuilder;
  Future<void> Function()? _onLoadMore;
  int? _rowsPerPage;
  bool _wrapCellText = false;
  int _pageIndex = 0;
  _ZActionsProfile? _actionsProfileCache;
  bool _profileRefreshScheduled = false;
  bool _released = false;
  ZRowActionsTriggerBuilder? _actionsTrigger;
  bool _actionsCollapsed = false;
  ZRowTint? Function(ZListRow row)? _tintFor;
  // Rang de la première colonne à l'écran (tenu par l'état de la grille).
  final ValueListenable<int> _firstVisibleColumn;
  // Défaillances de l'hôte déjà signalées pour les données courantes.
  final Set<(String, String?)> _reported = <(String, String?)>{};

  /// Appelé après chaque changement de page, une fois la nouvelle tranche
  /// transmise à la grille.
  VoidCallback? onPageShown;

  /// Tri **délégué** : la grille indique le tri demandé mais n'ordonne jamais
  /// les lignes — [performSorting] les laisse dans l'ordre de la requête.
  /// Faux (défaut) : le tri local de Syncfusion, posé par programme, reste
  /// disponible.
  bool delegatesSort = false;

  /// Révision de la **tranche visible** : incrémentée à chaque recalcul
  /// (changement de page, de taille de page, ou mise à jour des données), et
  /// quand la peinture d'une ligne dément les dimensions dérivées de ses
  /// actions.
  ///
  /// Elle permet aux dimensions dérivées du contenu réellement rendu de rester
  /// justes après une navigation de page — le pager ne rafraîchit que la
  /// grille, pas le widget qui porte ces dimensions.
  final ValueNotifier<int> visibleSliceRevision = ValueNotifier<int>(0);

  final List<DataGridRow> _dataRows = <DataGridRow>[];
  // Tranche VISIBLE (= [_dataRows] entier quand aucune pagination n'est
  // active : le défaut ne dévie donc jamais du rendu historique).
  List<DataGridRow> _visibleRows = const <DataGridRow>[];
  // Association DataGridRow → ZListRow (identité) pour retrouver l'`id` stable et
  // l'entité d'origine sans encoder l'`id` dans une cellule visible.
  final Map<DataGridRow, ZListRow> _rowByData = <DataGridRow, ZListRow>{};

  bool get _hasActions => _actionsFor != null;

  @override
  List<DataGridRow> get rows => _visibleRows;

  /// Paires (DataGridRow, ZListRow) **de la tranche visible**, dans l'ordre,
  /// pour la synchronisation de sélection keyée par `id`. Sans pagination, la
  /// tranche est la totalité des lignes (comportement inchangé) ; avec
  /// pagination, on ne resélectionne jamais une ligne absente de la grille.
  Iterable<MapEntry<DataGridRow, ZListRow>> get indexedRows sync* {
    for (final data in _visibleRows) {
      final source = _rowByData[data];
      if (source != null) yield MapEntry(data, source);
    }
  }

  /// Retrouve l'`id` stable d'une [row] Syncfusion (ou `null` si inconnue).
  String? idOf(DataGridRow row) => _rowByData[row]?.id;

  /// Retrouve la [ZListRow] NEUTRE d'origine d'une [row] Syncfusion.
  ZListRow? sourceRowOf(DataGridRow row) => _rowByData[row];

  /// Nombre de pages du pager (≥ 1 : `SfDataPager` asserte `pageCount > 0`).
  int get pageCount {
    final perPage = _rowsPerPage;
    if (perPage == null || perPage <= 0) return 1;
    if (_dataRows.isEmpty) return 1;
    return (_dataRows.length / perPage).ceil();
  }

  /// Exécute un rappel de l'hôte sans laisser sa défaillance atteindre la
  /// grille (AD-10) : l'erreur est signalée par [FlutterError.reportError] et
  /// [fallback] prend la place du résultat.
  ///
  /// Un même rappel n'est signalé qu'une fois par jeu de données (et par
  /// [column]) : une fonction qui lève sur chaque ligne d'une longue liste ne
  /// noie pas le journal à chaque construction.
  T _guarded<T>(
    String callback,
    ZListRow row,
    T Function() body,
    T Function() fallback, {
    String? column,
  }) {
    try {
      return body();
    } catch (error, stack) {
      if (_reported.add((callback, column))) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'zcrud_list',
            context: ErrorDescription(
              'while resolving $callback for row "${row.id}"'
              '${column == null ? '' : ' (column "$column")'}',
            ),
          ),
        );
      }
      return fallback();
    }
  }

  /// Actions résolues de [row] ; aucune si le résolveur est absent ou lève.
  List<ZResolvedRowAction> resolveActions(ZListRow row) {
    final resolve = _actionsFor;
    if (resolve == null) return const <ZResolvedRowAction>[];
    return _guarded(
      'actionsFor',
      row,
      () => resolve(row),
      () => const <ZResolvedRowAction>[],
    );
  }

  /// Teinte résolue de [row] ; aucune si le résolveur est absent ou lève.
  ZRowTint? _resolveTint(ZListRow row) {
    final resolve = _tintFor;
    if (resolve == null) return null;
    return _guarded('tintFor', row, () => resolve(row), () => null);
  }

  /// Résultat d'un rappel de cellule de l'hôte ; `null` — le rendu par défaut —
  /// s'il est absent ou lève.
  R? _resolveCell<R extends Object>(
    String callback,
    R? Function(ZListRow row, ZListColumn column)? resolve,
    ZListRow row,
    ZListColumn col,
  ) {
    if (resolve == null) return null;
    return _guarded(
      callback,
      row,
      () => resolve(row, col),
      () => null,
      column: col.name,
    );
  }

  /// Texte d'une cellule de données : `formatRow`, sinon — s'il lève — le
  /// format simple de la valeur, sinon rien.
  String _formattedText(ZListColumn col, ZListRow row) {
    final value = row.cells[col.name];
    return _guarded(
      'formatRow',
      row,
      () => col.formatRow(value, row.cells),
      () => _guarded(
        'format',
        row,
        () => col.format(value),
        () => '',
        column: col.name,
      ),
      column: col.name,
    );
  }

  /// Nombre MAXIMAL d'actions résolues sur une ligne de la tranche visible.
  /// Sert à dimensionner l'offset de swipe et la colonne d'actions. Renvoie
  /// `0` sans `actionsFor`.
  int maxActionCount() => _actionsProfile().maxCount;

  /// Vrai si TOUTES les actions résolues de la tranche visible portent une
  /// icône — donc se rendent par un bouton carré d'emprise connue. Une seule
  /// action sans icône (bouton texte, large comme son libellé) rend `false`.
  /// Vrai aussi quand aucune ligne ne porte d'action. Lu dans la même passe
  /// que [maxActionCount].
  bool actionsAreIconOnly() => _actionsProfile().iconOnly;

  /// Profil des actions de la tranche visible, **mémoïsé**.
  ///
  /// Le relevé résout les actions de chaque ligne : il n'est fait qu'une fois
  /// par jeu de lignes, jamais parce que la fonction de résolution a changé
  /// d'identité — elle en change à chaque reconstruction de l'hôte, une case
  /// cochée comprise. Un changement de droits se découvre à la peinture : les
  /// lignes à l'écran sont reconstruites avec la grille, et chacune confronte
  /// ses actions au relevé ([_verifyProfileOf]).
  _ZActionsProfile _actionsProfile() {
    final cached = _actionsProfileCache;
    if (cached != null) return cached;
    final shapes = <DataGridRow, int>{};
    for (final data in _visibleRows) {
      final source = _rowByData[data];
      if (source == null) continue;
      shapes[data] = _ZActionsProfile.shapeOf(resolveActions(source));
    }
    return _actionsProfileCache = _ZActionsProfile(shapes);
  }

  /// Confronte les [actions] d'une ligne en cours de peinture au profil qui a
  /// dimensionné la grille. Rend `false` en cas d'écart, après avoir programmé
  /// un nouveau relevé et une reconstruction pour l'image suivante.
  bool _verifyProfileOf(DataGridRow row, List<ZResolvedRowAction> actions) {
    final profile = _actionsProfileCache;
    if (profile == null) return true;
    final shape = profile.shapes[row];
    if (shape == null || shape == _ZActionsProfile.shapeOf(actions)) {
      return true;
    }
    if (!_profileRefreshScheduled) {
      _profileRefreshScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _profileRefreshScheduled = false;
        if (_released) return;
        _actionsProfileCache = null;
        visibleSliceRevision.value++;
      });
    }
    return false;
  }

  /// Libère ce que la source possède ; elle ne doit plus servir ensuite.
  void release() {
    _released = true;
    onPageShown = null;
    visibleSliceRevision.dispose();
  }

  /// Valeur **FORMATÉE** — le texte exact peint à l'écran, celui de
  /// `col.formatRow(row.cells[col.name], row.cells)` — de la cellule
  /// ([displayIndex], [columnName]), ou `null` si l'index est hors des lignes
  /// affichées ou si la colonne est **technique** (numéro d'ordre / actions :
  /// rien à copier).
  ///
  /// [displayIndex] est la position **0-based à l'écran** dans la page
  /// courante, tri appliqué : la ligne est lue dans la séquence peinte
  /// ([_displayedRows]), jamais dans l'ordre d'origine de la source.
  ///
  /// ⚠️ **Jamais la valeur brute** : `row.cells[name]` est opaque (une clé
  /// technique de `select`, un `DateTime`, un `bool`…). Copier le brut
  /// mettrait au presse-papiers autre chose que ce que l'utilisateur voit.
  String? formattedCellAt(int displayIndex, String columnName) {
    // Séquence PEINTE (`effectiveRows`, que Syncfusion réordonne en place au
    // tri) et non `_visibleRows`, qui reste dans l'ordre d'origine : après un
    // tri, l'index reçu de la grille désignerait sinon une autre ligne.
    final displayed = _displayedRows;
    if (displayIndex < 0 || displayIndex >= displayed.length) {
      return null;
    }
    final data = displayed[displayIndex];
    if (_rowByData[data] == null) return null;
    for (final col in _columns) {
      // Relit la valeur de la cellule PEINTE (calculée une seule fois dans
      // [update]) au lieu de reformater : la copie ne peut pas diverger de
      // l'écran, quel que soit le format déclaré sur la colonne.
      if (col.name == columnName) return _cellString(data, col.name);
    }
    return null;
  }

  /// Recalcule la tranche visible depuis [_rowsPerPage] / [_pageIndex]
  /// (clampés). Sans pagination : la tranche EST [_dataRows].
  ///
  /// Publie ensuite la nouvelle [visibleSliceRevision] : changer de page
  /// remplace le CONTENU rendu sans reconstruire le widget parent
  /// (`notifyDataSourceListeners` ne s'adresse qu'à la grille), or les
  /// dimensions dérivées de ce contenu — l'offset de swipe — doivent suivre.
  void _recomputeVisibleRows() {
    _assignVisibleRows();
    visibleSliceRevision.value++;
  }

  void _assignVisibleRows() {
    _actionsProfileCache = null;
    final perPage = _rowsPerPage;
    if (perPage == null || perPage <= 0) {
      _pageIndex = 0;
      _visibleRows = _dataRows;
      return;
    }
    final pages = pageCount;
    if (_pageIndex >= pages) _pageIndex = pages - 1;
    if (_pageIndex < 0) _pageIndex = 0;
    final start = _pageIndex * perPage;
    if (start >= _dataRows.length) {
      _visibleRows = const <DataGridRow>[];
      return;
    }
    final end = (start + perPage).clamp(0, _dataRows.length);
    _visibleRows = _dataRows.sublist(start, end);
  }

  /// Hook `DataPagerDelegate` : navigation vers [newPageIndex] (0-based).
  /// Recalcule la tranche et notifie la grille. **Ne lève jamais** (AD-10) :
  /// un index hors bornes est clampé par [_recomputeVisibleRows].
  @override
  Future<bool> handlePageChange(int oldPageIndex, int newPageIndex) async {
    _pageIndex = newPageIndex;
    _recomputeVisibleRows();
    // `notifyDataSourceListeners` (et NON `notifyListeners`) : c'est le hook
    // documenté par Syncfusion pour une **collection de lignes remplacée**
    // par la pagination — `notifyListeners` seul laisse la grille afficher
    // la page précédente (mesuré).
    notifyDataSourceListeners();
    onPageShown?.call();
    return true;
  }

  /// Montre la première page sans attendre le pager. Ne prévient que la GRILLE :
  /// avertir aussi le pager lui ferait redemander la page qu'il croit courante.
  void showFirstPage() {
    if (_pageIndex == 0) return;
    _pageIndex = 0;
    _recomputeVisibleRows();
    notifyDataSourceListeners();
  }

  /// Bascule le **passage à la ligne** des cellules de données (hauteur
  /// adaptative). Les cellules étant construites paresseusement par
  /// [buildRow], une simple notification suffit (aucune reconstruction des
  /// `DataGridRow`, identités préservées).
  void refreshWrapCellText(bool wrapCellText) {
    _wrapCellText = wrapCellText;
    notifyListeners();
  }

  /// Change la taille de page (mise à jour EN PLACE, source jamais recréée) et
  /// revient à la première page (la page courante n'a plus de sens à un autre
  /// découpage).
  void refreshRowsPerPage(int? rowsPerPage) {
    _rowsPerPage = rowsPerPage;
    _pageIndex = 0;
    _recomputeVisibleRows();
    notifyListeners();
  }

  /// **Met à jour en place** la source (jamais recréée) : reconstruit les
  /// `DataGridRow` puis notifie la grille. Préserve l'instance.
  ///
  /// [withOrderNumber] `null` conserve la valeur courante (appel interne depuis
  /// le constructeur) ; non-`null` la remplace (colonne d'ordre).
  void update(
    List<ZListColumn> columns,
    List<ZListRow> rows,
    List<ZResolvedRowAction> Function(ZListRow row)? actionsFor, {
    ZListOrdinal? ordinal,
  }) {
    _columns = columns;
    _actionsFor = actionsFor;
    if (ordinal != null) _ordinal = ordinal;
    _dataRows.clear();
    _rowByData.clear();
    _reported.clear();
    _displayIndexByRow = <DataGridRow, int>{};
    for (final row in rows) {
      final data = DataGridRow(
        cells: <DataGridCell>[
          if (_ordinal.enabled)
            // Cellule TECHNIQUE, volontairement VIDE : le numéro d'ordre
            // n'est pas une donnée de la ligne. Le ranger ici le figerait à
            // l'ordre de construction, et un tri le ferait voyager avec sa
            // ligne. Il est calculé au moment de peindre, depuis la position
            // d'affichage (cf. [buildRow]).
            const DataGridCell<String>(
              columnName: _kOrderColumnName,
              value: '',
            ),
          for (final col in columns)
            DataGridCell<String>(
              columnName: col.name,
              // UNIQUE site de calcul du texte d'une cellule de données. Il
              // passe par `formatRow` (et non `format`) : seul il honore le
              // format monétaire et le format « avec la ligne », comme le font
              // les exports. Sans aucun des deux, `formatRow` rend exactement
              // `format`. Cette valeur est relue telle quelle par la peinture
              // (`_dataCell`), par la copie (`formattedCellAt`) et par
              // Syncfusion lui-même (tri local, largeur et hauteur ajustées
              // au contenu) : tous voient donc le même texte.
              value: _formattedText(col, row),
            ),
          if (_hasActions)
            const DataGridCell<String>(
              columnName: _kActionsColumnName,
              value: '',
            ),
        ],
      );
      _dataRows.add(data);
      _rowByData[data] = row;
    }
    _recomputeVisibleRows();
    notifyListeners();
  }

  /// Performance : met à jour SEULEMENT la closure de résolution d'actions,
  /// SANS reconstruire les `DataGridRow` ni notifier la grille. L'actions-cell
  /// est résolue paresseusement dans [buildRow] via [_actionsFor] : rafraîchir
  /// la référence suffit à ce que le prochain rendu naturel de ligne utilise la
  /// closure courante (contexte/ACL frais), sans effacer/reconstruire la source
  /// (préserve l'identité des lignes → aucun rebuild lourd sur un simple
  /// changement de sélection). PRÉCONDITION : la PRÉSENCE d'actions est
  /// inchangée (null ↔ non-null gérée par [update], car elle modifie le nombre
  /// de cellules par ligne).
  void refreshActions(
    List<ZResolvedRowAction> Function(ZListRow row)? actionsFor,
  ) {
    _actionsFor = actionsFor;
    // Le nombre d'actions par ligne PEUT avoir changé (ACL rafraîchie) : le
    // relevé qui dimensionne la colonne n'est pas refait ici pour autant, les
    // lignes repeintes le démentiront s'il est périmé ([_verifyProfileOf]).
  }

  /// Rafraîchit SEULEMENT la référence du résolveur de couleur de cellule
  /// (même discipline que [refreshActions]) : la couleur est résolue
  /// paresseusement dans [buildRow], aucune reconstruction requise (elle
  /// n'affecte ni le nombre ni l'identité des `DataGridRow`).
  void refreshCellColorBuilder(
    Color? Function(ZListRow row, ZListColumn column)? cellColorBuilder,
  ) {
    _cellColorBuilder = cellColorBuilder;
  }

  /// Rafraîchit SEULEMENT la référence du résolveur de STYLE conditionnel
  /// (même discipline que [refreshCellColorBuilder] : le style est résolu
  /// paresseusement dans [buildRow]).
  void refreshCellStyleBuilder(
    ZSfCellStyle? Function(ZListRow row, ZListColumn column)? cellStyleBuilder,
  ) {
    _cellStyleBuilder = cellStyleBuilder;
  }

  /// Rafraîchit SEULEMENT la référence du callback `loadMore` : appelé
  /// paresseusement par [handleLoadMoreRows], aucune reconstruction requise.
  void refreshOnLoadMore(Future<void> Function()? onLoadMore) {
    _onLoadMore = onLoadMore;
  }

  /// Override du hook Syncfusion invoqué par `LoadMoreRows` (le callback passé
  /// à `loadMoreViewBuilder`) : délègue à [_onLoadMore] s'il est fourni ; no-op
  /// sinon (défaut `DataGridSource.handleLoadMoreRows`, invariant AD-10 — hôte
  /// passif strictement immobile).
  @override
  Future<void> handleLoadMoreRows() async {
    await _onLoadMore?.call();
  }

  /// En délégation, les lignes restent dans l'ordre reçu : le tri appartient
  /// à l'appelant, qui renvoie ses lignes déjà ordonnées. Ailleurs, le tri
  /// local de Syncfusion est inchangé.
  @override
  Future<void> performSorting(List<DataGridRow> rows) async {
    if (delegatesSort) return;
    await super.performSorting(rows);
  }

  /// Met à jour la présentation des actions — déclencheur fourni, repli de
  /// toutes les lignes. Les cellules ne sont reconstruites que si cette
  /// présentation change réellement : la fonction du déclencheur change
  /// d'identité à chaque reconstruction de l'interaction sans que rien ne
  /// change à l'écran (elle est relue paresseusement par [buildRow]).
  void refreshActionsPresentation(
    ZRowActionsTriggerBuilder? actionsTrigger,
    bool actionsCollapsed,
  ) {
    final changed = (actionsTrigger != null) != (_actionsTrigger != null) ||
        actionsCollapsed != _actionsCollapsed;
    _actionsTrigger = actionsTrigger;
    _actionsCollapsed = actionsCollapsed;
    if (changed) notifyListeners();
  }

  /// Rafraîchit SEULEMENT la référence du résolveur de teinte (même
  /// discipline que [refreshCellColorBuilder]) : la teinte est relue par
  /// [buildRow], que toute reconstruction de la grille rappelle pour chaque
  /// ligne visible.
  void refreshTint(ZRowTint? Function(ZListRow row)? tintFor) {
    _tintFor = tintFor;
  }

  /// Séquence **réellement peinte**, dans l'ordre de l'écran.
  ///
  /// `DataGridSource.effectiveRows` est la collection que Syncfusion indexe
  /// pour peindre : c'est elle qu'il réordonne (en place) quand un tri est
  /// appliqué. La collection [rows] que cette source expose, elle, reste dans
  /// l'ordre d'origine (à la tranche de page près) — s'y fier ferait afficher
  /// des numéros mélangés dès le premier tri. Repli sur la tranche visible
  /// tant que la grille n'a pas encore pris connaissance de la source.
  List<DataGridRow> get _displayedRows =>
      effectiveRows.isEmpty ? _visibleRows : effectiveRows;

  // Position d'affichage mémoïsée par ligne. Un tri réordonne la collection
  // SANS prévenir la source : la validité de l'entrée est donc revérifiée à
  // chaque lecture (comparaison d'identité en O(1)), et la table entière n'est
  // reconstruite que lorsque l'ordre a effectivement bougé.
  Map<DataGridRow, int> _displayIndexByRow = <DataGridRow, int>{};

  /// Position **0-based à l'écran** de [row] (tri et page appliqués), ou `null`
  /// si la ligne n'est pas peinte.
  int? _displayPositionOf(DataGridRow row) {
    final displayed = _displayedRows;
    final cached = _displayIndexByRow[row];
    if (cached != null &&
        cached < displayed.length &&
        identical(displayed[cached], row)) {
      return cached;
    }
    _displayIndexByRow = <DataGridRow, int>{
      for (var i = 0; i < displayed.length; i++) displayed[i]: i,
    };
    return _displayIndexByRow[row];
  }

  /// Numéro d'ordre de [row] : la **règle du cœur** appliquée à la position
  /// d'affichage (`ZListOrdinal.textAt`), jamais une numérotation refaite ici.
  ///
  /// La page courante est **transmise** au cœur (`pageIndex`/`pageSize`), qui
  /// seul décide s'il l'utilise (`ZListOrdinal.continuousAcrossPages`). C'est
  /// ce que le pager interne rendait auparavant inatteignable : l'index de page
  /// vit ici, en privé, et l'hôte n'avait aucun moyen de le connaître pour
  /// déclarer lui-même un décalage. Sans pager (`_rowsPerPage == null`), la
  /// taille de page transmise est `0` — le décalage est nul quelle que soit la
  /// déclaration.
  String _ordinalTextOf(DataGridRow row) {
    final position = _displayPositionOf(row);
    if (position == null) return '';
    return _ordinal.textAt(
      position,
      pageIndex: _pageIndex,
      pageSize: _rowsPerPage ?? 0,
    );
  }

  @override
  DataGridRowAdapter buildRow(DataGridRow row) {
    final source = _rowByData[row];
    final tint = source == null ? null : _resolveTint(source);
    final cells = <Widget>[
      if (_ordinal.enabled)
        Container(
          alignment: Alignment.center,
          child: Text(_ordinalTextOf(row)),
        ),
      for (final col in _columns) _dataCell(row, source, col),
      if (_hasActions) _actionsCell(row),
    ];
    final tintLabel = tint?.semanticLabel;
    if (tintLabel != null) {
      // La grille n'a pas de nœud sémantique « ligne » : le libellé qui double
      // la couleur est porté par la première cellule À L'ÉCRAN de la ligne, la
      // première lue en la parcourant — les colonnes défilées ne sont ni
      // construites ni annoncées.
      for (var i = 0; i < cells.length; i++) {
        cells[i] = _ZTintLabelCell(
          columnIndex: i,
          firstVisibleColumn: _firstVisibleColumn,
          labelKey: tintLabel,
          child: cells[i],
        );
      }
    }
    // Teinte en couleur de LIGNE native : une couleur de cellule déclarée la
    // recouvre, et la couleur de sélection la remplace sur une ligne
    // sélectionnée. Sans teinte, `color: null` est le défaut de Syncfusion.
    return DataGridRowAdapter(color: tint?.color, cells: cells);
  }

  /// Cellule de DONNÉES : texte formaté + style **conditionnel** éventuel.
  ///
  /// Priorité, champ par champ : [_cellStyleBuilder] > [_cellColorBuilder]
  /// (fond uniquement, rétro-compat) > rendu par défaut. Un style `null` (ou
  /// un champ non déclaré) laisse EXACTEMENT le rendu historique.
  Widget _dataCell(DataGridRow row, ZListRow? source, ZListColumn col) {
    final style = source == null
        ? null
        : _resolveCell('cellStyleBuilder', _cellStyleBuilder, source, col);
    final legacyColor = source == null
        ? null
        : _resolveCell('cellColorBuilder', _cellColorBuilder, source, col);
    final defaultPadding = _wrapCellText
        ? const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 8)
        : const EdgeInsetsDirectional.symmetric(horizontal: 12);
    final text = Text(
      _cellString(row, col.name),
      // Défaut : une seule ligne tronquée à l'ellipse (rendu historique).
      // Hauteur adaptative : le texte PASSE À LA LIGNE — sans quoi la hauteur
      // intrinsèque resterait celle d'une ligne.
      overflow: _wrapCellText ? TextOverflow.clip : TextOverflow.ellipsis,
      softWrap: _wrapCellText,
      textAlign: style?.textAlign ?? TextAlign.start,
      maxLines: style?.maxLines,
    );
    return Container(
      padding: style?.padding ?? defaultPadding,
      // Hauteur adaptative : le texte part du HAUT de la cellule (sinon une
      // ligne haute centrerait un paragraphe multi-lignes).
      alignment: style?.alignment ??
          (_wrapCellText
              ? AlignmentDirectional.topStart
              : AlignmentDirectional.centerStart),
      color: style?.backgroundColor ?? legacyColor,
      // `merge` (et non `style:` sur le Text) : un style partiel de
      // l'appelant (ex. `fontWeight` seul) CONSERVE la police et la couleur
      // héritées du thème (FR-26).
      child: style?.textStyle == null
          ? text
          : DefaultTextStyle.merge(style: style!.textStyle, child: text),
    );
  }

  /// Cellule d'actions d'une ligne.
  ///
  /// Sans déclencheur : les boutons, alignés en fin de cellule. Avec un
  /// déclencheur : lui seul quand les actions sont repliées, sinon les boutons
  /// tant qu'ils tiennent dans la largeur RÉELLE de la cellule et le
  /// déclencheur dès qu'ils n'y tiennent plus (colonne trop étroite, largeur
  /// imposée, redimensionnement). Une ligne sans action n'affiche rien, et le
  /// déclencheur n'est pas appelé pour elle.
  Widget _actionsCell(DataGridRow row) {
    final source = _rowByData[row];
    final actions = source == null
        ? const <ZResolvedRowAction>[]
        : resolveActions(source);
    final fitsProfile = _verifyProfileOf(row, actions);
    final trigger = _actionsTrigger;
    if (trigger == null || actions.isEmpty) {
      final Widget buttons = Row(
        mainAxisSize: fitsProfile ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          for (final action in actions) _ZSfRowActionButton(action: action),
        ],
      );
      if (fitsProfile) return buttons;
      // La colonne a été dimensionnée pour d'autres droits que ceux de cette
      // ligne ; elle le sera pour eux à l'image suivante. D'ici là, des
      // boutons en trop sont rognés au lieu de déborder.
      return ClipRect(
        child: OverflowBox(
          alignment: AlignmentDirectional.centerEnd,
          minWidth: 0,
          maxWidth: double.infinity,
          child: buttons,
        ),
      );
    }
    // Hébergé tel quel : le déclencheur porte sa cible, son nom et son geste.
    final Widget triggerWidget = Builder(
      builder: (context) => trigger(context, actions),
    );
    if (_actionsCollapsed) {
      return Align(
        alignment: AlignmentDirectional.centerEnd,
        child: triggerWidget,
      );
    }
    return _ZActionsFitOrTrigger(
      buttons: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final action in actions) _ZSfRowActionButton(action: action),
        ],
      ),
      trigger: triggerWidget,
    );
  }

  String _cellString(DataGridRow row, String columnName) {
    for (final cell in row.getCells()) {
      if (cell.columnName == columnName) return cell.value?.toString() ?? '';
    }
    return '';
  }
}

/// Relevé des actions d'une tranche de lignes : de quoi dimensionner la
/// colonne d'actions et le glissement.
class _ZActionsProfile {
  _ZActionsProfile(this.shapes)
      : maxCount = shapes.values.fold(0, (max, s) => math.max(max, s.abs())),
        iconOnly = shapes.values.every((shape) => shape >= 0);

  /// Forme des actions de chaque ligne (cf. [shapeOf]).
  final Map<DataGridRow, int> shapes;

  /// Plus grand nombre d'actions d'une ligne.
  final int maxCount;

  /// Toutes les actions portent une icône.
  final bool iconOnly;

  /// Ce que la largeur d'une ligne retient de ses [actions] : leur nombre,
  /// rendu négatif si l'une n'a pas d'icône.
  static int shapeOf(List<ZResolvedRowAction> actions) =>
      actions.any((action) => action.icon == null)
          ? -actions.length
          : actions.length;
}

/// Indication de tri d'une colonne, égale à celle de toute colonne de même
/// clé : Syncfusion affiche pour rang la position de la première entrée ÉGALE
/// à la sienne, donc le même pour toutes les colonnes d'une clé.
@immutable
class _ZSortIndication extends SortColumnDetails {
  const _ZSortIndication({
    required super.name,
    required super.sortDirection,
    required this.sortKey,
  });

  final String sortKey;

  @override
  bool operator ==(Object other) =>
      other is _ZSortIndication && other.sortKey == sortKey;

  @override
  int get hashCode => sortKey.hashCode;
}

/// En-tête triable **atteignable au clavier** : Entrée et Espace demandent le
/// tri, un contour de la couleur primaire du thème montre le focus.
///
/// N'ajoute ni geste ni rôle : le tap reste celui de Syncfusion, et la
/// sémantique de focus fusionne avec celle de l'en-tête.
class _ZSortHeaderFocus extends StatefulWidget {
  const _ZSortHeaderFocus({required this.onActivate, required this.child});

  final VoidCallback onActivate;
  final Widget child;

  @override
  State<_ZSortHeaderFocus> createState() => _ZSortHeaderFocusState();
}

class _ZSortHeaderFocusState extends State<_ZSortHeaderFocus> {
  bool _focused = false;

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    if (key != LogicalKeyboardKey.enter &&
        key != LogicalKeyboardKey.numpadEnter &&
        key != LogicalKeyboardKey.space) {
      return KeyEventResult.ignored;
    }
    // Une touche maintenue ne fait pas défiler les états de tri.
    if (event is KeyDownEvent) widget.onActivate();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      onKeyEvent: _handleKey,
      onFocusChange: (focused) => setState(() => _focused = focused),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: _focused
              ? Border.all(
                  color: Theme.of(context).colorScheme.primary,
                  width: 2,
                )
              : null,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Cadre de focus de la grille.
///
/// - **Au montage, la grille ne prend pas le focus.** Syncfusion le réclame
///   dès qu'il se construit avec un tri indiqué ; or une liste se remonte sans
///   geste de l'usager sur elle (une recherche qui recharge), et le champ en
///   cours de saisie le perdrait. Les descendants ne deviennent focalisables
///   qu'une fois la grille en place.
/// - **Tabulation** : les en-têtes et les gestes de ligne passent avant la
///   grille elle-même, qui retient ensuite Tab pour parcourir ses lignes.
class _ZGridFocusFrame extends StatefulWidget {
  const _ZGridFocusFrame({required this.onMounted, required this.child});

  /// Appelé quand la grille se monte : son défilement repart de zéro.
  final VoidCallback onMounted;
  final Widget child;

  @override
  State<_ZGridFocusFrame> createState() => _ZGridFocusFrameState();
}

class _ZGridFocusFrameState extends State<_ZGridFocusFrame> {
  final FocusNode _node = FocusNode(
    debugLabel: 'ZGridFocusFrame',
    canRequestFocus: false,
    skipTraversal: true,
  );
  final FocusTraversalPolicy _policy = _ZContentFirstTraversalPolicy();
  bool _inPlace = false;

  @override
  void initState() {
    super.initState();
    widget.onMounted();
    _watchPlacement();
  }

  void _watchPlacement() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Grille pas encore mise en page (donc pas encore construite) : sa
      // demande de focus est encore à venir.
      if (_node.children.isEmpty) return _watchPlacement();
      setState(() => _inPlace = true);
    });
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      policy: _policy,
      child: Focus(
        focusNode: _node,
        canRequestFocus: false,
        skipTraversal: true,
        descendantsAreFocusable: _inPlace,
        includeSemantics: false,
        child: widget.child,
      ),
    );
  }
}

/// Ordre de lecture, où un nœud qui en CONTIENT d'autres passe après eux.
class _ZContentFirstTraversalPolicy extends ReadingOrderTraversalPolicy {
  @override
  Iterable<FocusNode> sortDescendants(
    Iterable<FocusNode> descendants,
    FocusNode currentNode,
  ) {
    final sorted = super.sortDescendants(descendants, currentNode).toList();
    final containers = <FocusNode>{
      for (final node in sorted) ...node.ancestors,
    };
    return <FocusNode>[
      ...sorted.where((node) => !containers.contains(node)),
      ...sorted.where(containers.contains),
    ];
  }
}

/// Cellule d'une ligne teintée : annonce le libellé de la teinte quand sa
/// colonne est la première à l'écran.
class _ZTintLabelCell extends StatelessWidget {
  const _ZTintLabelCell({
    required this.columnIndex,
    required this.firstVisibleColumn,
    required this.labelKey,
    required this.child,
  });

  final int columnIndex;
  final ValueListenable<int> firstVisibleColumn;
  final String labelKey;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: firstVisibleColumn,
      builder: (context, first, child) {
        final carries = first == columnIndex;
        return Semantics(
          container: carries,
          label: carries ? label(context, labelKey) : null,
          child: child,
        );
      },
      child: child,
    );
  }
}

/// Bouton d'action accessible rendu dans la colonne d'actions de la grille.
class _ZSfRowActionButton extends StatelessWidget {
  const _ZSfRowActionButton({required this.action});

  final ZResolvedRowAction action;

  @override
  Widget build(BuildContext context) {
    final text = label(context, action.labelKey);
    final onPressed = action.enabled ? action.onInvoke : null;
    // Une action rendue mais inerte annonce POURQUOI elle l'est.
    final reasonKey = action.enabled ? null : action.disabledReasonKey;
    final Widget control = action.icon != null
        ? SizedBox(
            width: _kRowActionExtent,
            height: _kRowActionExtent,
            child: IconButton(
              icon: Icon(action.icon),
              tooltip: text,
              onPressed: onPressed,
            ),
          )
        : ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: _kRowActionExtent,
              minHeight: _kRowActionExtent,
            ),
            child: TextButton(
              onPressed: onPressed,
              child: Text(text, textAlign: TextAlign.center),
            ),
          );
    return Semantics(
      button: true,
      enabled: action.enabled,
      label: text,
      hint: reasonKey == null ? null : label(context, reasonKey),
      container: true,
      child: control,
    );
  }
}

/// Emplacements de [_ZActionsFitOrTrigger].
enum _ZActionsSlot { buttons, trigger }

/// Cellule d'actions **adaptative** : les boutons s'ils tiennent dans la
/// largeur réelle de la cellule, le déclencheur sinon.
///
/// La décision se prend à la mise en page, sur la largeur NATURELLE des
/// boutons (mesurée, boutons texte compris) comparée à celle de la cellule :
/// la cellule ne déborde donc jamais. Un seul des deux enfants est peint,
/// atteignable au toucher et au clavier, et exposé aux lecteurs d'écran ;
/// l'autre est posé mais inerte.
class _ZActionsFitOrTrigger extends StatefulWidget {
  const _ZActionsFitOrTrigger({required this.buttons, required this.trigger});

  final Widget buttons;
  final Widget trigger;

  @override
  State<_ZActionsFitOrTrigger> createState() => _ZActionsFitOrTriggerState();
}

class _ZActionsFitOrTriggerState extends State<_ZActionsFitOrTrigger> {
  // Enfant à l'écran, connu après la mise en page. Tant qu'il ne l'est pas
  // (`null`), aucun des deux n'est atteignable au clavier : un geste ne
  // s'active jamais sans être vu.
  final ValueNotifier<_ZActionsSlot?> _shown =
      ValueNotifier<_ZActionsSlot?>(null);
  _ZActionsSlot? _decided;

  void _handleDecided(_ZActionsSlot slot) {
    if (slot == _decided) return;
    _decided = slot;
    // Appelé pendant la mise en page : le focus suit juste après.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _shown.value = _decided;
    });
  }

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  Widget _focusableWhenShown(_ZActionsSlot slot, Widget child) =>
      ValueListenableBuilder<_ZActionsSlot?>(
        valueListenable: _shown,
        builder: (context, shown, child) =>
            ExcludeFocus(excluding: shown != slot, child: child!),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    return _ZActionsFitLayout(
      buttons: _focusableWhenShown(_ZActionsSlot.buttons, widget.buttons),
      trigger: _focusableWhenShown(_ZActionsSlot.trigger, widget.trigger),
      onDecided: _handleDecided,
    );
  }
}

/// Mise en page de [_ZActionsFitOrTrigger] : mesure, choisit, ne pose à
/// l'écran que l'enfant retenu et le fait savoir par [onDecided].
class _ZActionsFitLayout
    extends SlottedMultiChildRenderObjectWidget<_ZActionsSlot, RenderBox> {
  const _ZActionsFitLayout({
    required this.buttons,
    required this.trigger,
    required this.onDecided,
  });

  final Widget buttons;
  final Widget trigger;
  final ValueChanged<_ZActionsSlot> onDecided;

  @override
  Iterable<_ZActionsSlot> get slots => _ZActionsSlot.values;

  @override
  Widget? childForSlot(_ZActionsSlot slot) => switch (slot) {
        _ZActionsSlot.buttons => buttons,
        _ZActionsSlot.trigger => trigger,
      };

  @override
  SlottedRenderObjectElement<_ZActionsSlot, RenderBox> createElement() =>
      _ZActionsFitElement(this);

  @override
  _RenderZActionsFit createRenderObject(BuildContext context) =>
      _RenderZActionsFit(Directionality.of(context), onDecided);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderZActionsFit renderObject,
  ) {
    renderObject
      ..textDirection = Directionality.of(context)
      ..onDecided = onDecided;
  }
}

/// Élément de [_ZActionsFitLayout] : seul l'enfant retenu est « à
/// l'écran » pour les outils qui parcourent l'arbre affiché.
class _ZActionsFitElement
    extends SlottedRenderObjectElement<_ZActionsSlot, RenderBox> {
  _ZActionsFitElement(_ZActionsFitLayout super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    final shown = (renderObject as _RenderZActionsFit).shownSlot;
    visitChildren((child) {
      if (child.slot == shown) visitor(child);
    });
  }
}

class _RenderZActionsFit extends RenderBox
    with SlottedContainerRenderObjectMixin<_ZActionsSlot, RenderBox> {
  _RenderZActionsFit(this._textDirection, this.onDecided);

  /// Reçoit l'enfant retenu, à chaque mise en page.
  ValueChanged<_ZActionsSlot> onDecided;

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  /// Enfant retenu à la dernière mise en page.
  _ZActionsSlot shownSlot = _ZActionsSlot.buttons;

  RenderBox? get _shown => childForSlot(shownSlot);

  @override
  void performLayout() {
    final buttons = childForSlot(_ZActionsSlot.buttons)!;
    final trigger = childForSlot(_ZActionsSlot.trigger)!;
    // Largeur NATURELLE des boutons : posés sans borne horizontale, ils ne
    // débordent jamais ; c'est leur taille qui décide.
    buttons.layout(
      BoxConstraints(maxHeight: constraints.maxHeight),
      parentUsesSize: true,
    );
    trigger.layout(constraints.loosen(), parentUsesSize: true);
    shownSlot = buttons.size.width <= constraints.maxWidth
        ? _ZActionsSlot.buttons
        : _ZActionsSlot.trigger;
    onDecided(shownSlot);
    final shown = _shown!;
    size = _sizeFor(constraints, shown.size);
    // Aligné en FIN de cellule, centré verticalement — comme les boutons.
    final dx = _textDirection == TextDirection.rtl
        ? 0.0
        : size.width - shown.size.width;
    final dy = (size.height - shown.size.height) / 2;
    (shown.parentData! as BoxParentData).offset = Offset(dx, dy);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final shown = _shown;
    if (shown == null) return;
    context.paintChild(
      shown,
      offset + (shown.parentData! as BoxParentData).offset,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final shown = _shown;
    if (shown == null) return false;
    final childOffset = (shown.parentData! as BoxParentData).offset;
    return result.addWithPaintOffset(
      offset: childOffset,
      position: position,
      hitTest: (result, transformed) =>
          shown.hitTest(result, position: transformed),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final childOffset = (child.parentData! as BoxParentData).offset;
    transform.translateByDouble(childOffset.dx, childOffset.dy, 0, 1);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    final shown = _shown;
    if (shown != null) visitor(shown);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      childForSlot(_ZActionsSlot.trigger)?.getMinIntrinsicWidth(height) ?? 0;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      childForSlot(_ZActionsSlot.buttons)?.getMaxIntrinsicWidth(height) ?? 0;

  @override
  double computeMinIntrinsicHeight(double width) => math.max(
        childForSlot(_ZActionsSlot.buttons)?.getMinIntrinsicHeight(width) ?? 0,
        childForSlot(_ZActionsSlot.trigger)?.getMinIntrinsicHeight(width) ?? 0,
      );

  @override
  double computeMaxIntrinsicHeight(double width) => math.max(
        childForSlot(_ZActionsSlot.buttons)?.getMaxIntrinsicHeight(width) ?? 0,
        childForSlot(_ZActionsSlot.trigger)?.getMaxIntrinsicHeight(width) ?? 0,
      );

  /// La cellule entière quand elle est bornée, sinon l'enfant retenu.
  static Size _sizeFor(BoxConstraints constraints, Size shown) =>
      constraints.constrain(
        Size(
          constraints.hasBoundedWidth ? constraints.maxWidth : shown.width,
          constraints.hasBoundedHeight ? constraints.maxHeight : shown.height,
        ),
      );

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final buttons = childForSlot(_ZActionsSlot.buttons)!
        .getDryLayout(BoxConstraints(maxHeight: constraints.maxHeight));
    final shown = buttons.width <= constraints.maxWidth
        ? buttons
        : childForSlot(_ZActionsSlot.trigger)!
            .getDryLayout(constraints.loosen());
    return _sizeFor(constraints, shown);
  }
}
