# zcrud_list

Ce paquet **n'est pas « l'écran de liste »** : il est le **backend de rendu
Syncfusion** du port `ZListRenderer` — la seule arête Syncfusion du graphe,
invariant [AD-8](../../docs/site/concepts/invariants.md#ad-8). Pour un écran
CRUD complet et assemblé (liste + création + édition + corbeille), voir
[`zcrud_screen`](../zcrud_screen/README.md) ; `zcrud_list` est ce que l'on
**injecte** derrière lui pour que ses tableaux soient rendus par
`SfDataGrid`.

## Aperçu {#apercu}

`DynamicList` (déclaré dans `zcrud_core`) ne connaît que l'abstraction
`ZListRenderer` et des modèles neutres, sans dépendance Flutter tierce. Ce
paquet fournit le rendu concret `ZSfDataGridRenderer`, adossé à Syncfusion
`SfDataGrid` : c'est la **seule** arête Syncfusion du graphe zcrud pour la
liste. Un consommateur qui n'importe pas `zcrud_list` (par exemple
`zcrud_markdown` seul) ne tire donc aucune dépendance Syncfusion.

Le paquet dépend de `zcrud_core` (modèles neutres, port, localisation) et de
`zcrud_ui_kit` (toaster injecté servant le retour visuel de la copie de
cellule) ; ces deux arêtes laissent le graphe acyclique et `zcrud_core` sans
dépendance sortante.

Le renderer mémoïse sa `DataGridSource` et son `DataGridController` : ni le
scroll ni la sélection ne sont perdus au rebuild, au scroll ou au changement
de page — la source est mise à jour **en place**, jamais reconstruite par
`build`.

**Utilisez ce paquet** pour rendre les tableaux de `DynamicList` (ou de
`zcrud_screen` en layout tableau) avec la grille Syncfusion.
**N'utilisez pas ce paquet** si votre application n'a pas besoin de liste
tabulaire (évitez la dépendance Syncfusion), si vous cherchez l'écran CRUD
assemblé (c'est `zcrud_screen`), ou si vous fournissez votre propre
implémentation de `ZListRenderer`.

## Installation {#installation}

Ce paquet est distribué en dépendance git privée depuis le monorepo zcrud —
voir [Consommation privée des packages zcrud](../../docs/private-git-consumption.md)
pour l'épinglage par tag et la déclaration `dependency_overrides` requise par
les arêtes inter-`zcrud_*`.

## Démarrage rapide {#demarrage-rapide}

```dart
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_list/zcrud_list.dart';

// Branche le renderer Syncfusion derrière le port neutre ZListRenderer.
const ZListRenderer renderer = ZSfDataGridRenderer();
```

Tous les réglages ci-dessous sont **des paramètres nommés optionnels** du même
constructeur `const` : omis, ils rendent exactement la grille par défaut.

```dart
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_list/zcrud_list.dart';

const ZListRenderer richRenderer = ZSfDataGridRenderer(
  rowsPerPage: 25, // pager numéroté sous la grille
  copyCellOnLongPress: true, // long-press = copie de la valeur affichée
  swipeToRevealActions: true, // swipe = actions de ligne déjà résolues
  allowColumnResizing: true, // l'utilisateur ajuste les largeurs
  adaptiveRowHeight: true, // les lignes grandissent avec leur contenu
  maxRowHeight: 160,
);
```

## Concepts clés {#concepts-cles}

- **Backend de rendu, pas écran** — ce paquet ne porte ni barre d'application,
  ni recherche, ni navigation vers l'édition : il transforme un
  `ZListRenderRequest` neutre en widget de grille. L'écran est
  [`zcrud_screen`](../zcrud_screen/README.md), la liste déclarative est
  `DynamicList` dans `zcrud_core`.
- **Parité écran/fichier** — chaque cellule est rendue avec le même
  formateur pur que l'export (`col.formatRow(row.cells[col.name], row.cells)`),
  format monétaire et format composé compris : une seule source de vérité de
  mise en forme. C'est aussi ce texte formaté — jamais la valeur brute — qui
  part au presse-papiers lors d'une copie.
- **Sélection bidirectionnelle keyée par `id`** — la sélection Syncfusion est
  synchronisée depuis `ZListInteraction.selectedIds` et remontée via
  `onSelectionChanged`, toujours par l'identifiant stable de la ligne, jamais
  par sa position affichée.
- **Réglages additifs** — chaque paramètre est facultatif, et son défaut laisse
  à la grille son rendu ordinaire. Les comportements qui, eux, s'appliquent
  **sans rien demander** sont listés au complet dans
  [Cas limites et invariants](#cas-limites).

### Largeur de colonnes responsive {#largeur-responsive}

`columnWidthMode` est **nullable**. Laissé à `null` (défaut), le mode est
**dérivé** de la plateforme et du nombre de colonnes de données :

| Cible | Règle |
|---|---|
| Web et bureau | plus de 3 colonnes : `auto` ; sinon `fill` |
| Mobile | plus de 1 colonne : `auto` ; sinon `fill` |

Intuition : `fill` répartit la largeur disponible (agréable tant que les
colonnes sont peu nombreuses) ; au-delà du seuil il écrase les contenus, et
`auto` dimensionne alors chaque colonne sur son contenu en laissant le
défilement horizontal faire le reste.

Une valeur explicite **écrase** la dérivation. Pour figer la répartition en
`fill` quel que soit le nombre de colonnes :

```dart
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_list/zcrud_list.dart';

const ZListRenderer filled = ZSfDataGridRenderer(
  columnWidthMode: ColumnWidthMode.fill,
);
```

`ColumnWidthMode` est **ré-exporté par le barrel** du paquet : figer la
largeur — ou régler `ZSfColumnSizing.widthMode` — ne demande donc **aucune
dépendance Syncfusion** dans votre application. C'est le seul type Syncfusion
ré-exporté, parce que c'est le seul qui apparaisse dans la signature publique
du renderer ; les types de rendu (`SfDataGrid`, `GridColumn`, `DataGridRow`…)
restent internes au paquet.

La règle est aussi exposée comme fonction **pure** —
`ZSfDataGridRenderer.responsiveColumnWidthMode(visibleColumnCount:,
platform:, isWeb:)` — pour la rejouer ou la tester sans monter de widget.

### Pagination : deux mécanismes orthogonaux {#pagination}

- `onLoadMore` (`null` par défaut) branche le défilement infini natif de
  Syncfusion : le callback est déclenché quand le scroll vertical atteint la
  fin, un indicateur accessible s'affiche pendant l'attente. C'est le chemin
  d'une pagination **backend par curseur** ; l'hôte le câble typiquement sur
  `ZListController.loadMore()`.
- `rowsPerPage` (`null` par défaut) ajoute un **pager numéroté** sous la
  grille et ne rend que la tranche de la page courante. Il pagine **côté
  client** l'instantané déjà en mémoire. La virtualisation Syncfusion est
  conservée.

La page courante et le défilement survivent à une mutation, à un
rafraîchissement et à une page suivante. Une **demande nouvelle** — recherche,
filtre, tri — ramène à la première page et en haut du défilement vertical, sans
toucher au défilement horizontal. La grille la reconnaît à la clé que porte
l'interaction, `ZListInteraction.queryKey` (`DynamicList.queryKey` ; `zcrud_screen`
la fournit pour vous), ou à un tri reçu différent. Sans clé, une recherche ou un
filtre ne la déplacent pas : passez `ZListController.displayedRequest`.

Les deux peuvent coexister, mais un hôte qui pagine côté backend n'a
normalement pas besoin du pager numéroté.

### En-têtes empilés et dimensionnement par colonne {#entetes-colonnes}

`stackedHeaders` (liste de lignes, de haut en bas ; vide par défaut) ajoute
des lignes d'en-tête au-dessus de l'en-tête normal, chaque groupe couvrant
plusieurs colonnes désignées par leur `name`. Les libellés sont des **clés
l10n** résolues au rendu, jamais du texte codé en dur.

`columnSizing` (map vide par défaut) applique un dimensionnement **par
colonne** : largeur fixe, minimum, maximum, mode de largeur spécifique, marge
d'auto-ajustement. Chaque champ est indépendant : une entrée partielle laisse
les autres réglages à leur valeur d'origine.

```dart
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_list/zcrud_list.dart';

const ZListRenderer grouped = ZSfDataGridRenderer(
  stackedHeaders: <List<ZSfStackedHeader>>[
    <ZSfStackedHeader>[
      ZSfStackedHeader(
        labelKey: 'invoice.amounts',
        columnNames: <String>['unitPrice', 'total'],
      ),
    ],
  ],
  columnSizing: <String, ZSfColumnSizing>{
    'label': ZSfColumnSizing(minimumWidth: 180),
    'total': ZSfColumnSizing(width: 120),
  },
);
```

### Style conditionnel de cellule {#style-cellule}

`cellStyleBuilder` (`null` par défaut) résout, pour chaque couple ligne ×
colonne, un `ZSfCellStyle` optionnel : fond, style de texte, alignement,
marge, alignement du texte, nombre maximal de lignes. Tous les champs sont
nullables — un style partiel ne touche que ce qu'il déclare, et rendre `null`
laisse la cellule au rendu par défaut. L'appelant dérive ses couleurs de son
thème ; ce paquet n'en code aucune.

```dart
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_list/zcrud_list.dart';

ZListRenderer emphasized(ColorScheme scheme) => ZSfDataGridRenderer(
      cellStyleBuilder: (ZListRow row, ZListColumn column) {
        if (column.name != 'total') return null;
        return ZSfCellStyle(
          textStyle: const TextStyle(fontWeight: FontWeight.bold),
          backgroundColor: scheme.errorContainer,
          textAlign: TextAlign.end,
        );
      },
    );
```

`cellColorBuilder` reste disponible et rétro-compatible : si les deux sont
fournis, le fond de `cellStyleBuilder` est prioritaire et retombe sur celui de
`cellColorBuilder` quand il n'en déclare pas. Une exception de l'un ou de l'autre
ne fait tomber que sa cellule.

### Tri d'en-tête délégué {#tri-entete}

La grille ne trie jamais elle-même : elle **indique** le tri qu'on lui donne et
**remonte** le geste de l'usager. Le tri d'en-tête est offert dès que
l'interaction porte un rappel de demande, `ZListInteraction.onSortChanged`
(`DynamicList` le transmet ; `zcrud_screen` le câble pour vous) :

```dart
renderer.build(
  context,
  request, // lignes DÉJÀ ordonnées selon `sorts`
  interaction: ZListInteraction(
    sorts: requestedSorts, // tri demandé, indiqué dans les en-têtes
    onSortChanged: (sorts) => setState(() => requestedSorts = sorts),
  ),
);
```

- Un clic sur l'en-tête d'une colonne triable remonte la liste **complète** des
  clés demandées (`ZSort`, dans l'ordre de priorité), chacune portant la
  `ZListColumn.sortKey` de sa colonne — son `sortField` quand la colonne
  affiche un libellé et qu'une autre cellule porte la valeur à ordonner.
- La demande part du tri **reçu** : premier clic croissant, deuxième
  décroissant, troisième retrait de la clé (liste vide si c'était la seule :
  l'appelant rend alors son ordre par défaut). Inverser le sens d'une clé ne
  change pas son rang. Les rangs s'affichent dès deux clés.
- Sur mobile, chaque clic **ajoute** une clé. Sur bureau **et sur le web**, un
  clic **remplace** les clés affichées ; Ctrl (Cmd sur macOS) en ajoute une.
  Sur le web d'un téléphone, sans clavier, le tri à plusieurs clés n'est donc
  pas accessible.
- Une clé de `sorts` qui ne désigne aucune colonne affichée n'est pas indiquée,
  et reste à son rang dans toute demande : l'usager ne la voit pas, son geste ne
  porte pas sur elle. Pour qu'il puisse la retirer, affichez sa colonne ou
  retirez-la vous-même dans `onSortChanged`.
- Des colonnes de même `sortKey` (une date et son heure, par exemple) partagent
  leur clé : elles s'allument ensemble, au même rang, et chacune la commande.
- `sorts` décrit le tri **demandé**, pas l'ordre par défaut du listing : une
  liste qui s'ouvre sur son ordre par défaut ne montre **aucune flèche**, même
  si cet ordre est celui d'une colonne affichée.
- L'ordre peint est **toujours** celui de `request.rows`, et l'indicateur
  celui de `sorts` : un appelant qui ignore la demande laisse la grille
  inchangée. Un nouveau tri reçu ramène en haut, et à la première page s'il y a
  un pager.
- Une colonne `ZListColumn.sortable == false` (une valeur liste, par défaut),
  la colonne de numéro d'ordre et la colonne d'actions n'offrent jamais le
  geste. Si l'appelant trie une colonne non triable, elle montre sa flèche et
  annonce son sens.
- L'en-tête triable s'annonce comme un bouton d'en-tête, avec son état de tri
  en valeur (`list.sort.none`, `list.sort.ascending`, `list.sort.descending`)
  et l'indice `list.sort.hint`. Sa hauteur est portée à 48 dp au moins.
- Il s'atteint au clavier : Tab passe par les en-têtes et les actions de ligne
  avant la grille elle-même ; Entrée et Espace valent un clic, et un contour de
  la couleur primaire du thème montre le focus.
- Une grille qui se monte avec un tri demandé ne prend pas le focus : un champ
  de recherche au-dessus d'elle le garde pendant que la liste se recharge.

Sans rappel, aucun en-tête n'est actionnable et `sorts` est ignoré : la grille
garde son comportement propre (un tri local posé par programme sur la source
reste possible).

### Colonne d'actions et déclencheur {#colonne-actions}

Les actions de ligne (`ZListInteraction.actionsFor`) occupent la **dernière**
colonne, réglable sous le nom réservé `ZListActionsColumn.columnName`. Sa
largeur est dérivée des actions affichées (48 dp par bouton, plus 16 dp) et
elle est figée en fin de grille tant qu'elle tient dans la moitié de la
largeur disponible (`freezeActionsColumn`).

Une largeur déclarée dans `columnSizing` pour cette colonne **prime** sur la
dérivation, et fausse le figeage si elle est trop grande : une largeur fixe
posée autrefois pour que les boutons soient visibles (340 dp, par exemple) est
à **retirer**.

Quand l'interaction fournit un **déclencheur** (`actionsTrigger`, un bouton
« plus d'actions » qui ouvre un menu, par exemple) :

- `actionsCollapsed: true` : chaque ligne qui a des actions montre ce seul
  déclencheur, qui reçoit les actions de **sa** ligne ; la colonne prend
  64 dp ;
- sinon, des boutons qui demanderaient plus de la moitié de la largeur
  disponible sont repliés en déclencheur, et chaque cellule montre ses
  boutons tant qu'ils tiennent dans sa largeur réelle, le déclencheur dès
  qu'ils n'y tiennent plus (largeur imposée, redimensionnement, actions
  sans icône) : une cellule d'actions ne déborde jamais.

Seule la présentation affichée répond, au toucher comme au clavier. Le
**glissement** (`swipeToRevealActions`) ne suit pas ce repli : il révèle
toujours les boutons de la ligne, sur 56 dp chacun — sept actions demandent
404 dp, plus qu'un téléphone. Bornez-le par `swipeMaxOffset`, ou laissez-le
désactivé quand les actions sont repliées.

Les actions de toutes les lignes sont résolues une fois par jeu de données,
pour dimensionner la colonne — et pas du tout quand elles sont repliées (hors
glissement à offset dérivé, qui a besoin de leur nombre). Une
simple reconstruction (une case cochée) ne relit que les lignes à l'écran ; des
droits qui changent redimensionnent la colonne à l'image suivante.

Sans déclencheur, les actions restent des boutons. Une action
inerte annonce son motif (`ZResolvedRowAction.disabledReasonKey`) aux lecteurs
d'écran.

### Teinte de ligne {#teinte}

`ZListInteraction.tintFor` rend la `ZRowTint` de chaque ligne. Sa couleur est
la couleur de **ligne** native de la grille : une couleur de cellule déclarée
la recouvre, et la couleur de sélection la remplace sur une ligne
sélectionnée. Son `semanticLabel` est annoncé sur la première cellule **à
l'écran**, quel que soit le défilement horizontal. La teinte suit l'état de
l'application même quand les données ne changent pas : `tintFor` est relue pour
les lignes à l'écran à chaque reconstruction de la grille.

## API principale {#api-principale}

| Type | Rôle |
|---|---|
| `ZSfDataGridRenderer` | Implémentation concrète de `ZListRenderer`, injectable via `ZcrudScope.listRenderer`. |
| `ZSfCellStyle` | Style conditionnel d'une cellule (fond, texte, alignement, marge, `maxLines`). |
| `ZSfStackedHeader` | Groupe d'en-tête empilé : une clé l10n couvrant plusieurs colonnes. |
| `ZSfColumnSizing` | Dimensionnement d'une colonne (largeur, min, max, mode, marge d'auto-ajustement). |

Paramètres de `ZSfDataGridRenderer`, avec leur défaut :

| Paramètre | Défaut | Effet |
|---|---|---|
| `onLoadMore` | `null` (opt-in) | Défilement infini natif : aucun builder posé au défaut. |
| `headerRowHeight` | `48` | Hauteur de la ligne d'en-tête ; au moins 48 quand le tri d'en-tête est offert. |
| `columnWidthMode` | `null` (dérivé) | Mode de largeur ; `null` déclenche la dérivation responsive. |
| `withOrderNumber` | `false` (opt-in) | Raccourci de la colonne de numéro d'ordre, quand la requête n'en déclare pas (cf. ci-dessous). |
| `orderColumnHeader` | `'#'` | En-tête de la colonne de numéro d'ordre, pour ce raccourci. |
| `cellColorBuilder` | `null` (opt-in) | Couleur de fond par cellule, sur les types neutres. |
| `rowsPerPage` | `null` (opt-in) | Pager numéroté côté client ; aucun pager au défaut. |
| `copyCellOnLongPress` | `false` (opt-in) | Long-press d'une cellule : copie de la valeur formatée + toast. |
| `copiedMessageKey` | `'list.valueCopied'` | Clé l10n du message de copie ; repli sur la clé générique `copy`. |
| `swipeToRevealActions` | `false` (opt-in) | Swipe début→fin révélant les actions de ligne déjà résolues. |
| `swipeMaxOffset` | `null` (dérivé) | Offset maximal de swipe ; dérivé du nombre d'actions sinon. |
| `stackedHeaders` | `[]` (opt-in) | Lignes d'en-tête empilées, de haut en bas. |
| `columnSizing` | `{}` (opt-in) | Dimensionnement par nom de colonne. |
| `allowColumnResizing` | `false` (opt-in) | Redimensionnement des colonnes par l'utilisateur, largeurs persistées. |
| `adaptiveRowHeight` | `false` (opt-in) | Hauteur de ligne suivant le contenu, passage à la ligne des cellules. |
| `maxRowHeight` | `null` (opt-in) | Plafond de hauteur quand la hauteur adaptative est active. |
| `cellStyleBuilder` | `null` (opt-in) | Style conditionnel complet par cellule. |
| `freezeActionsColumn` | `true` | Fige la colonne d'actions en fin de grille, dans la limite de la moitié de la largeur disponible. |

### La colonne de numéro d'ordre suit l'écran {#colonne-ordre}

Le numéro d'ordre décrit une **position à l'écran**, pas une propriété de la
donnée : la première ligne affichée porte `1`, la deuxième `2`. Trier la grille
**renumérote** donc la colonne au lieu de promener les anciens numéros avec
leurs lignes.

Elle se déclare avec le reste du schéma, ce qui la rend disponible partout où la
requête voyage :

```dart
final request = ZListRenderRequest.fromSchema(
  fields,
  rows,
  policy: const ZColumnPolicy(
    ordinal: ZListOrdinal(enabled: true, header: 'N°', width: 64),
  ),
);
```

`withOrderNumber: true` reste le raccourci équivalent pour l'hôte qui construit
sa requête sans politique de colonnes ; la déclaration de la requête l'emporte
dès qu'elle est active, car elle porte aussi l'en-tête, la largeur et le
décalage de page.

**Avec un pager** (`rowsPerPage`), chaque page est numérotée à partir de `1` :
c'est le sens du décalage par défaut (`ZListOrdinal.pageOffset` à `0`), qui
numérote la page rendue. Pour une numérotation **continue** — la deuxième page
d'un pager de 20 lignes commençant à `21` — déclarez :

```dart
const ZListOrdinal(enabled: true, continuousAcrossPages: true);
```

C'est le rendu qui transmet alors la page qu'il peint à la règle du cœur. Le
détour par `pageOffset` ne pouvait pas y suffire : l'index de page du pager est
**privé au rendu**, l'hôte n'apprenait jamais qu'il avait changé. `pageOffset`
reste la voie de l'hôte qui découpe **lui-même** ses pages (pagination
applicative ou backend) : il connaît alors son index et déclare
`pageOffset: pageIndex * pageSize`. Les deux se composent.

## Cas limites et invariants {#cas-limites}

- **Ce qui s'applique sans être demandé** :
  - la largeur des colonnes suit leur nombre — `columnWidthMode` : `fill` en
    deçà du seuil, `auto` au-delà (échappatoire :
    `columnWidthMode: ColumnWidthMode.fill`) ;
  - la largeur de la colonne d'actions est **dérivée** de ses actions
    (échappatoire : une largeur dans `columnSizing`) ;
  - la colonne d'actions est **figée** en fin de grille (échappatoire :
    `freezeActionsColumn: false`) ;
  - une cellule est peinte, triée localement et copiée selon
    `ZListColumn.formatRow` : un format monétaire ou « avec la ligne » déjà
    déclaré sur une colonne s'affiche ;
  - Tab passe par les actions de ligne avant la grille.

  Le tri d'en-tête, le déclencheur et la teinte ne s'allument que si
  l'interaction les porte — ce que [`zcrud_screen`](../zcrud_screen/README.md)
  fait pour vous.
- **Un format qui dépend d'un état extérieur à la ligne** (devise ou unité
  choisie à l'écran) garde son ancien texte tant que la requête ne change pas :
  le texte des cellules est calculé à la réception de la requête. Portez cet
  état dans les cellules de la ligne.
- **Un rappel de l'appelant qui lève** sur une ligne (`formatWithRow`,
  `actionsFor`, `tintFor`) ne fait tomber ni la grille ni les autres lignes : la
  cellule prend son format simple, la ligne n'a aucune action ou aucune teinte,
  et l'erreur est signalée par `FlutterError.reportError`, une fois par rappel
  (et par colonne) pour un même jeu de données.
- `ColumnWidthMode` — le seul type Syncfusion présent dans la signature
  publique (`columnWidthMode`, `ZSfColumnSizing.widthMode`,
  `responsiveColumnWidthMode`) — est **ré-exporté par le barrel** : tout ce
  qui s'écrit sur le renderer s'écrit avec le seul import
  `package:zcrud_list/zcrud_list.dart`, sans déclarer de dépendance
  Syncfusion. Rien d'autre n'est ré-exporté : le paquet reste la seule arête
  Syncfusion du graphe
  ([AD-8](../../docs/site/concepts/invariants.md#ad-8)).
- L'offset de swipe **dérivé** suit la page courante quand un pager numéroté
  est monté : deux pages dont les lignes portent un nombre d'actions
  différent obtiennent chacune l'offset correspondant à ce qu'elles révèlent.
  Un `swipeMaxOffset` explicite reste, lui, appliqué tel quel.
- Cible tactile minimale de 48 dp sur les cellules, les boutons d'action et
  les actions révélées au swipe (invariant
  [AD-13](../../docs/site/concepts/invariants.md#ad-13)) ; la hauteur
  adaptative respecte ce plancher avant tout plafond.
- Le swipe **n'ouvre aucun second canal d'actions** : ce sont exactement les
  actions déjà résolues par l'ACL en amont, mêmes libellés, même état activé,
  mêmes callbacks. Sans résolveur d'actions, le swipe reste désactivé même
  demandé.
- La copie au long-press vise la cellule **affichée** sous le doigt : après un
  tri local, avec des en-têtes empilés ou sur une autre page que la première,
  c'est le texte de cette cellule qui part au presse-papiers, jamais celui
  d'une ligne de même rang dans l'ordre d'origine.
- La copie au long-press ne concerne ni les lignes d'en-tête (empilées
  comprises) ni les colonnes techniques (numéro d'ordre, actions) ; un échec
  du presse-papiers est absorbé sans toast de succès mensonger.
- Le message de copie utilise une clé qui n'est **pas** enregistrée dans
  `zcrud_core` : sans surcharge de libellés par l'hôte, le toast affiche le
  libellé générique « Copier ». Fournissez votre propre traduction pour un
  message dédié.
- Une exception de `cellColorBuilder` ou de `cellStyleBuilder` laisse sa cellule
  à son rendu par défaut, et part à `FlutterError.reportError` — une fois par
  colonne pour un même jeu de données.
- Le redimensionnement interactif persiste les largeurs sans reconstruire la
  liste : la source mémoïsée et le contrôleur sont préservés, donc le scroll
  et la sélection aussi.
- Une closure de résolution d'actions recréée à chaque `build` (par exemple à
  chaque changement de sélection) est rafraîchie sans reconstruire les lignes
  de la grille : cocher une case ne reconstruit jamais toute la source.
- Aucune clé ni licence Syncfusion n'est enregistrée par ce paquet :
  `SyncfusionLicense.registerLicense` reste une configuration de
  l'application hôte.

## Voir aussi {#voir-aussi}

- [zcrud_screen](../zcrud_screen/README.md) — l'écran CRUD assemblé, à ne pas
  confondre avec ce backend de rendu.
- [zcrud_export](../zcrud_export/README.md) — export tabulaire partageant le
  même formateur de colonne.
- [Fiche du paquet](../../docs/site/paquets/zcrud_list.md) — résumé côté site.
- [Invariants d'architecture](../../docs/site/concepts/invariants.md) —
  définitions canoniques AD-1 à AD-16.

## Licence {#licence}

MIT — voir la racine du dépôt.
