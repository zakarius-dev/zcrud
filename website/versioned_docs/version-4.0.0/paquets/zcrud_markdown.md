---
title: zcrud_markdown
description: Édition et lecture Markdown riche pour zcrud — éditeur Quill isolé et ZCodec pluggable (Delta/Markdown/HTML).
---

# zcrud_markdown

## Rôle

`zcrud_markdown` apporte le texte riche, sur `flutter_quill`. L'éditeur
(`ZMarkdownField`) et le lecteur (`ZMarkdownReader`) travaillent toujours en
**Delta interne** et n'exposent sur leur tranche de formulaire qu'une valeur
neutre (`List<Map<String, dynamic>>`) — jamais un type Quill. Le format
réellement **persisté** (Delta JSON, Markdown, HTML) est une décision
applicative, prise via un `ZCodec` pluggable appliqué à la couture de
sérialisation, hors du chemin chaud de frappe. Le paquet affiche et insère
aussi des formules LaTeX, des tableaux, des images et des vidéos, et fournit un
habillage de champ (carte, plein écran) et des préréglages de barre d'outils.

Déclarez aussi dans `dependency_overrides` les copies corrigées de
`flutter_quill`, `flutter_colorpicker` et `flutter_math_fork`
([copies tierces](https://github.com/zakarius-dev/zcrud/blob/main/docs/private-git-consumption.md#copies-tierces)) :
sans elles, `pub get` échoue.

## Quand l'utiliser

- Pour un champ de formulaire ou une vue de lecture **rich-text** (notes,
  descriptions, contenu structuré) dont le format persisté doit rester
  interopérable (Markdown ou HTML).
- Pour composer une expérience d'édition riche — formules mathématiques,
  tableaux, médias — sans réimplémenter un moteur d'édition.
- Comme dépendance d'un domaine applicatif (voir `zcrud_note`) qui veut
  brancher son contenu typé directement sur l'éditeur, sans conversion.

## Quand ne pas l'utiliser

- Pour un champ texte simple : `EditionFieldType.text` du cœur suffit, sans
  tirer Quill.
- Pour des contenus HTML existants à conserver tels quels : c'est le rôle de
  `zcrud_html`, une voie exclusive de celle-ci — les deux paquets ne
  s'utilisent jamais ensemble sur le même champ.

## Les champs dans un formulaire {#champs}

`registerZMarkdownFields` sert trois types de champ :

| Type | Dans le formulaire |
|---|---|
| `inlineMarkdown` | Un éditeur compact dans une carte, avec sa barre d'outils et un bouton plein écran. |
| `markdown`, `richText` | Un aperçu et un bouton « Rédiger » ou « Modifier », qui ouvre l'éditeur en plein écran. |

- Fermer le plein écran par le retour système ou un appui à côté demande
  confirmation si le texte a changé. « Annuler » ne demande rien.
- `ZTextConfig(minLines: …, maxLines: …)` sur le champ règle la hauteur de
  l'éditeur compact ; il prime sur les valeurs de `registerZMarkdownFields`.
- Construit directement avec un `controller`, `ZMarkdownField` affiche un
  éditeur à barre complète, sans carte.

## Choisir le format enregistré {#format-enregistre}

Un champ prend le `codec` de son paramètre (ou de `registerZMarkdownFields`),
sinon celui du `ZMarkdownCodecScope` au-dessus de lui, sinon `ZDeltaCodec`. Il le
lit une seule fois, à son montage.

Dès que l'éditeur a écrit, le formulaire porte du **Delta**, quel que soit le
codec : convertissez au moment d'enregistrer. Sans cela, un champ `String` du
modèle reçoit une liste et prend sa valeur par défaut.

```dart
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_markdown/zcrud_markdown.dart';

// Le même codec partout : enregistrement des champs, lecteurs, sauvegarde.
final ZCodec codec = ZMarkdownCodec(bridges: ZMarkdownBridges.latex);

ZWidgetRegistry champsRiches() {
  final registre = ZWidgetRegistry();
  registerZMarkdownFields(registre, codec: codec);
  return registre; // ZcrudScope(widgetRegistry: …)
}

/// À appeler depuis `onSubmit` : les valeurs du formulaire, `contenu` en Markdown.
Map<String, Object?> aEnregistrer(ZFormController form) => <String, Object?>{
      ...form.values,
      'contenu': ZMarkdownField.persistedValueOf(form, 'contenu', codec: codec),
    };
```

- **`ZMarkdownReader` ne lit pas le scope** : donnez-lui le codec. Sans lui, une
  chaîne Markdown s'affiche vide.
- **`ZDeltaCodec` ne perd rien. `ZMarkdownCodec` perd** la couleur, la police, la
  taille et l'alignement ; les tableaux passent, une vidéo devient un lien.
- **Une formule demande un pont.** Sans `ZMarkdownBridges.latex`, elle
  s'enregistre en `[embed:latex]`. Avec lui, un texte entre deux `$` peut devenir
  une formule.
- **`ZHtmlCodec` perd** formules, tableaux et médias, remplacés par
  `[embed:…]`.
- **Un simple retour à la ligne devient une espace**, comme le veut Markdown.
  `ZMarkdownCodec(softBreak: ZSoftBreak.lineBreak)` le garde, pour un texte qui
  n'a pas été écrit en Markdown.

## Deux règles du rendu de lecture {#rendu-lecture}

- **Une cellule de tableau est nue.** Le tableau dessine sa grille ; une cellule
  n'y ajoute ni cadre ni marge, qu'elle soit brute ou riche — jamais deux
  bordures concentriques dans le même tableau.
- **Une formule LaTeX bloc trop large défile.** Le rendu de lecture d'un
  bloc LaTeX défile horizontalement au lieu de tronquer la fin de la
  formule — réduire `blockScaleFactor` n'est pas nécessaire pour la faire tenir.

Ces deux règles ne demandent aucun réglage. Deux autres comportements se règlent
par un widget placé au-dessus du lecteur ou de l'éditeur :

- une cellule affiche son texte **brut** ;
  `ZTableCellScope(content: ZTableCellContent.markdown, codec: …)` y rend le
  gras, les listes et les formules ;
- un tableau plus large que son cadre est **coupé** ;
  `ZTableWidthScope(width: ZTableWidth.scrollable)` le fait défiler, au prix de
  cellules qui ne passent plus à la ligne.

## Copier le contenu dans le format de l'hôte {#formats-de-copie}

Le geste de copie du lecteur est **opt-in** (`copyOnLongPress`) : sans lui, ni
geste ni menu, et le texte se sélectionne normalement. Activé, il **remplace**
cette sélection. Seul, l'appui long copie directement la valeur **encodée par le
codec du lecteur** — un `ZMarkdownCodec` met donc du Markdown au presse-papier.

Le paquet ne connaît que le Delta neutre : un **format exportable** est une
paire déclarée par l'application.

```dart
import 'package:zcrud_markdown/zcrud_markdown.dart';

String enMarkdown(List<Map<String, dynamic>> delta) =>
    '${const ZMarkdownCodec().encode(delta) ?? ''}';

String enTexteBrut(List<Map<String, dynamic>> delta) =>
    delta.map((op) => op['insert']).whereType<String>().join();

final formats = <ZMarkdownCopyFormat>[
  ZMarkdownCopyFormat(key: 'copyAsMarkdown', transform: enMarkdown),
  ZMarkdownCopyFormat(key: 'copyAsPlainText', transform: enTexteBrut),
];
```

- **`key` identifie le format *et* libelle son entrée de menu** : elle est
  résolue par le système de libellés injecté, avec repli sur la clé elle-même.
  Aucun libellé n'est codé dans le paquet.
- **`transform` reçoit le Delta neutre** du document courant
  (`List<Map<String, dynamic>>`) et rend la chaîne mise au presse-papier, telle
  quelle.
- **Le menu rend exactement la liste déclarée, dans son ordre** — le socle
  n'ajoute aucun format. Liste vide : le geste garde sa copie directe.
- **Défensif** : une transformation qui lève n'écrit rien et ne casse pas le
  lecteur ; sans `Overlay` monté, le geste retombe sur la copie directe plutôt
  que de lever.
- Le retour après copie est le même dans les deux voies : `copiedFeedbackText`,
  libellé **injecté** par l'application. Sans lui — ou sans
  `ScaffoldMessenger` — la copie est silencieuse, jamais fautive.

Ces paramètres (`copyOnLongPress`, `copyFormats`, `copiedFeedbackText`,
`copySemanticsLabel`) sont posables **aux trois niveaux** : sur
`ZMarkdownReader`, sur `ZMarkdownField` (ses deux constructeurs) et sur
`registerZMarkdownFields`, qui les partage avec tous les champs rich-text du
sous-arbre.

## État vide déclarable {#etat-vide}

Quand le contenu est vide, le lecteur affiche « Aucun contenu », un texte fixe
que le paquet ne traduit pas. Quatre paramètres optionnels changent cet état, sur
`ZMarkdownReader` comme sur `ZMarkdownField` :

| Paramètre | Effet |
|---|---|
| `placeholder` | Première ligne de l'état vide. Sur `ZMarkdownField`, c'est aussi l'indication de l'éditeur. |
| `emptyIcon` | Icône au-dessus du texte — **choisie par l'application**, aucune imposée. |
| `emptySubtitle` | Seconde ligne, libellé injecté. |
| `emptyBuilder` | État vide entièrement à vous — **prioritaire** sur les trois précédents. |

`registerZMarkdownFields` relaie les trois derniers, pas `placeholder` : pour un
champ servi par le registre, l'indication de l'éditeur vient de
`ZFieldSpec.hintText`, et seul `emptyBuilder` remplace « Aucun contenu ».

## Types clés

| Type | Rôle |
|---|---|
| `ZMarkdownField` / `ZMarkdownReader` | Champ d'édition et lecteur rich-text, au controller Quill isolé (invariant [AD-2](../concepts/invariants.md#ad-2)). `onLinkTap` du lecteur reçoit l'appui sur un lien. |
| `ZMarkdownCopyFormat` / `ZMarkdownCopyTransform` | Format de copie déclaré par l'hôte (clé l10n + transformation du Delta neutre) et sa signature de transformation. |
| `ZCodec` / `ZDeltaCodec` / `ZMarkdownCodec` / `ZHtmlCodec` | Abstraction pluggable de (dé)sérialisation et ses trois implémentations prêtes à l'emploi (invariant [AD-7](../concepts/invariants.md#ad-7)). |
| `ZMarkdownCodecScope` | Codec par défaut des champs d'un sous-arbre. |
| `ZMarkdownEmbedBridge` / `ZMarkdownBridges` | Déclaration d'une syntaxe Markdown inline ↔ embed Delta (LaTeX prêt à l'emploi). |
| `ZEmbedRenderer` | Rendu d'un contenu incorporé propre à votre application. |
| `ZMediaEmbedScope` | Affiche images et vidéos avec votre code ; sans lui, un cadre indique l'adresse, et rien n'est chargé. |
| `ZTableCellScope` / `ZTableWidthScope` / `ZTableEditorScope` | [Contenu et largeur](#rendu-lecture) d'un tableau affiché ; taille maximale et éditeur de cellule du dialogue de saisie. |
| `ZMarkdownRichTextRenderer` | À poser dans `ZcrudScope(richTextRenderer: …)` : rend en Markdown le sous-titre des étapes d'un formulaire. |
| `ZRichTextToolbarConfig` / `ZRichTextStyleSet` | Configuration granulaire de la toolbar et jeu de styles injectable par champ. |
| `ZRichTextFormulaSpec` | Style, échelle et repli (`fallbackBuilder`) d'une formule. |
| `ZMarkdownFieldChrome` | Habillage en carte : icône, dégradé, bouton. Avec `deferWrites`, le texte s'écrit à la sortie du champ ou à l'enregistrement ; un écran qui lit `form.values` lui-même appelle d'abord `form.commitPendingInputs()`. |
| `registerZMarkdownFields` / `registerZHtmlFields` | Enrôlement des `kind` du champ dans le `ZWidgetRegistry` du cœur. |

`zcrud_html` exporte lui aussi un `registerZHtmlFields`. Si un fichier importe les
deux paquets, masquez celui dont vous ne voulez pas
(`hide registerZHtmlFields`) ; les enregistrer tous les deux dans le même registre
lève `ZDuplicateRegistrationError`.

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_markdown/README.md) — installation, démarrage rapide, API complète.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
- `zcrud_html` — voie d'édition HTML alternative, exclusive de ce paquet.
- `zcrud_note` — consommateur type de ce paquet pour un corps de note.
