---
title: zcrud_chat_material
description: Habillage Material du chat zcrud — composer, feuille de réglages riche par défaut et feuille d'outils, satellite opt-in.
---

# zcrud_chat_material

## Rôle

`zcrud_chat_material` est le paquet **satellite** qui habille en Material
Design les surfaces chromatiquement nues de `zcrud_chat` : le composer
(bouton d'envoi animé, chips d'effort, badges, chips de pièces jointes), la
**feuille de réglages** et la **feuille d'outils**. Le composer et la feuille
de réglages sont ceux du socle, dont ce paquet remplit les créneaux ; la
feuille d'outils a sa propre mise en page. Toutes lisent les contrôleurs du
socle : un état n'existe jamais en double.

Ce Material est `package:material_ui`. L'application utilise donc le
`MaterialApp` de ce paquet ; sous un autre, ces widgets ne trouvent ni thème
ni localisations (voir
[Démarrage rapide](../demarrage-rapide.md#ajouter-la-dependance)).

## Quand l'utiliser

- Pour obtenir un composer de chat entièrement stylé Material sans écrire
  soi-même les rôles `ColorScheme`, les glyphes et les dimensions conformes
  à l'accessibilité.
- Pour une feuille de réglages **riche sans écrire un builder** — les neuf
  familles standard habillées d'office, chacune remplaçable une à une.
- Pour ne monter qu'une seule pièce (le bouton d'envoi, par exemple) sur un
  composer par ailleurs composé à la main.

## Quand ne pas l'utiliser

- Si votre application suit un autre design system (Cupertino, thème
  maison) : composez directement sur les créneaux nus de `zcrud_chat`.
- Pour du rendu Markdown/LaTeX ou une coquille Syncfusion : ce sont les
  rôles des satellites `zcrud_chat_markdown` et `zcrud_chat_syncfusion`.

## Brancher l'habillage {#branchement}

Sur un écran assemblé, remplacez les pièces une à une : le reste du câblage est
conservé.

```dart
ZChatConversationScreen(
  controller: conversation, // votre ZChatConversationController
  cursorColor: theme.colorScheme.primary,
  composerSlots: ZChatComposerSlots(send: zChatMaterialSendFab()),
  toolCatalog: catalogue, // votre ZChatToolCatalog
  presentTools: (context, feuille) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: feuille,
  ),
  toolsSheetBuilder: (context, reglages, outils) => ZChatMaterialToolsSheet(
    controller: outils!, // non nul : toolCatalog est déclaré
    onClose: () => Navigator.pop(context),
  ),
)
```

`toolsSheetBuilder` remplace **toute** la feuille du socle :

- `ZChatMaterialToolsSheet` ne montre que les outils, et
  `ZChatMaterialSettingsSheet` que les réglages. Pour offrir les deux,
  réunissez-les, par exemple en deux onglets.
- Les catalogues, les raisons et les gestes donnés à l'écran (`corpusCatalog`,
  `presetCatalog`, `capabilityCatalog`, `toolReasonOf`, `onToolCommand`) ne
  servent qu'à la feuille du socle. Donnez-les aussi à la vôtre.

Pour le composer Material complet, rendez un `ZChatMaterialComposer` depuis
`composerBuilder`, ou montez-le dans votre propre écran. Vous reprenez alors le
câblage à votre charge : ouverture des outils (`onOpenTools`), choix du modèle
ou du routeur. Entrée y suit la convention par défaut, sans `submitPolicy`, et
son badge compte les **réglages** actifs.

## La feuille de réglages, riche par défaut {#feuille-reglages}

`ZChatMaterialSettingsSheet` rend les **neuf familles standard** de la
feuille de réglages du socle — en-tête, préréglages, longueur de réponse,
biais de longueur, budget de calcul, révélation du raisonnement, capacités,
corpus, entrée inconnue — en tuiles Material complètes, sans qu'un hôte
n'écrive un seul builder. Chaque famille reste **remplaçable une à une**
(priorité paramètre > défaut : un builder d'hôte gagne, rien ne
s'additionne), et les builders lisent et écrivent le même
`ZChatSettingsController` que la feuille nue — un seul état, celui qui part
dans la requête.

Certaines familles attendent vos données : les préréglages
(`presetCatalog`), le corpus (`corpusCatalog`), et l'en-tête, qui n'apparaît
qu'avec `onClose`. Parmi les capacités, la recherche web est toujours là ;
`capabilityCatalog` ajoute les vôtres.

Les textes passent par `ZChatMaterialSettingsLabels`. Le titre, la remise à
zéro et la fermeture ont un libellé par défaut. Tout autre libellé absent
signifie une affordance absente, jamais un texte inventé.

## La feuille d'outils Material {#feuille-outils}

`ZChatMaterialToolsSheet` rend en Material les outils déclarés par
[zcrud_chat](zcrud_chat.md#feuille-outils) : le catalogue résolu d'un
`ZChatToolController`, avec **une tuile par outil**
(`ZChatMaterialToolTile`) dont la forme suit la nature.

| Nature | Rendu |
|---|---|
| Bascule | Un interrupteur. |
| Cycle | Une ligne et son cran ; chaque appui avance d'un cran. |
| Choix | Des boutons segmentés. Une option sans libellé n'est pas rendue. |
| Échelle | Un curseur et ses repères. |
| Catalogue | Des puces à cocher, plus une puce « tout » avec `labels.all`. |
| Action | Un bouton, rendu seulement avec un libellé et `onCommand`. |

Vos `kindBuilders` passent avant ces rendus, pour ces natures comme pour les
vôtres. Une nature que personne ne sait rendre va à `unknownBuilder` ; sans
lui, elle est absente, jamais une exception.

Une entrée fermée par une exclusion est **grisée avec sa raison** : le jeton
de raison du catalogue est traduit par `ZChatMaterialToolLabels.reasonOf` —
sans traduction, l'entrée reste grisée, sans texte d'explication fabriqué.

La recherche apparaît quand le catalogue la recommande **et** que vous donnez
son invite (`labels.search`) ; la liste des outils actifs, quand vous donnez son
titre (`labels.active`). La remise à zéro des outils est toujours là.

## Types clés

| Type | Rôle |
|---|---|
| `ZChatMaterialComposer` | Le composer complet assemblé — glyphes, rôles Material et bouton d'envoi. Il relaie les créneaux du composer par défaut. |
| `ZChatMaterialSettingsSheet` / `ZChatMaterialSettingsLabels` | La feuille de réglages riche par défaut : neuf familles habillées, remplaçables une à une ; libellés à la main de l'hôte. |
| `ZChatMaterialToolsSheet` / `ZChatMaterialToolTile` / `ZChatMaterialToolLabels` | La feuille d'outils Material : une tuile par nature, natures d'hôte par `kindBuilders`, raison de grisage traduite par `reasonOf`. |
| `zChatMaterialSendFab` | Le bouton d'envoi animé : créneau `send` d'un écran assemblé, `trailing` d'un `ZChatComposer`. L'arrêt garde sa propre cible. |
| `zChatMaterialEffortChips` | Les chips de palier de longueur de réponse : créneau `effort` d'un écran assemblé, `tools` d'un `ZChatComposer`. |
| `ZChatMaterialBadge` / `ZChatMaterialToolsBadge` / `ZChatMaterialToolCatalogBadge` | Le badge compteur : statique, lié aux réglages actifs, ou lié aux outils actifs. |
| `zChatMaterialAttachmentChips` | La rangée de chips de pièces jointes en attente, liée à votre `ZChatAttachmentController`. |
| `zChatMaterialBudgetSlider` / `zChatMaterialUnknownEntryTile` | Le slider de budget de calcul et la tuile d'entrée inconnue, prêts à brancher sur la feuille du socle. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_chat_material/README.md) — installation, démarrage rapide, API complète.
- [zcrud_chat](zcrud_chat.md) — le socle Flutter dont ce paquet habille le composer et les feuilles.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
