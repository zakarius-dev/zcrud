---
title: zcrud_mindmap
description: Cartes mentales pour zcrud — arbre immuable, moteur de mutation pur, vue graphite et éditeur outline.
---

# zcrud_mindmap

## Rôle

`zcrud_mindmap` porte les cartes mentales de zcrud : le modèle
`ZMindmap`/`ZMindmapNode` (forêt multi-racine titrée dans un dossier, arbre
récursif par nesting), le moteur de mutation pur `ZMindmapTreeOps`
(ajout/mise à jour/suppression/recherche/déplacement/indentation/
réordonnancement, avec partage structurel) et la présentation — une vue
`graphite` auto-agencée et une vue liste sémantique accessible, équivalentes,
plus un éditeur outline dont la sauvegarde applique réellement les
modifications. Le rich-text (Markdown/LaTeX) sur le contenu d'un nœud est
opt-in, via de fins adaptateurs vers `zcrud_markdown`.

## Quand l'utiliser

- Pour rendre et éditer une **carte mentale** dans une application Flutter —
  graphe visuel, vue liste accessible, ou les deux.
- Pour un **éditeur outline** dont chaque sauvegarde applique effectivement
  la forêt mutée, avec rebuild granulaire (invariant
  [AD-2](../concepts/invariants.md#ad-2)).
- Pour brancher du **contenu riche** (Markdown/LaTeX) sur un nœud. Sans ce
  branchement, la vue et l'éditeur restent en texte brut.

## Quand ne pas l'utiliser

- Pour un simple arbre de données sans aucun rendu : `ZMindmap` et
  `ZMindmapTreeOps` s'emploient sans les widgets, mais le paquet amène toujours
  `graphite` et `zcrud_markdown`, donc Quill, dans vos dépendances.
- Pour du rendu Markdown/LaTeX autonome, hors du contexte d'un nœud de carte
  mentale : utilisez [`zcrud_markdown`](./zcrud_markdown.md) directement.

## Éditer et enregistrer {#editer-enregistrer}

`onSave` rend une liste de nœuds. `withNodes` la repose dans la carte et garde
tout le reste : titre, description, `extension` et `extra`.

```dart
final contenuRiche = ZMindmapMarkdownEditField.builder(slotKey: 'riche');

ZMindmapOutlineEditor(
  roots: carte.nodes,
  // Contenu riche, titre en texte simple.
  editFieldBuilder: (context, champ) =>
      champ.kind == ZMindmapEditFieldKind.content
          ? contenuRiche(context, champ)
          : TextField(
              controller: champ.controller,
              onChanged: champ.onChanged,
              decoration: InputDecoration(hintText: champ.hint),
            ),
  onSave: (noeuds) => enregistrer(carte.withNodes(noeuds)),
)
```

Sans `editFieldBuilder`, les deux champs sont en texte brut. Pour relire le
contenu riche, donnez à la vue `nodeContentBuilder:
ZMindmapMarkdownContent.builder(slotKey: 'riche')`, avec la même clé.

## Cas limites {#cas-limites}

- **L'éditeur riche écrit à côté du texte.** Il range du Delta dans `extra` et
  ne touche ni à `label` ni à `content` : un nœud qui n'a que du texte brut s'y
  ouvre vide. Passé tel quel, il remplace aussi le champ du titre, et aucune vue
  du paquet n'affiche ce titre riche ; d'où le `TextField` de l'exemple.
- **L'éditeur lit `roots` une seule fois.** Pour afficher une autre carte,
  changez sa `key` ou passez un autre `controller`.
- **Supprimer un nœud supprime ses descendants, sans question.** Demandez
  confirmation avec `onConfirmDelete`. `ZMindmapOutlineController(minRoots: 1)`
  refuse de retirer la dernière racine.
- **Un lecteur d'écran ne lit pas le graphe.** Offrez aussi la vue liste :
  c'est à votre écran de changer `mode`, la vue n'a pas de bouton pour cela.
- **Un `ZMindmapViewController` ajoute une barre de contrôles et prend la main
  sur le zoom.** Le pincement ne zoome plus. « Plein écran » remplit la place
  donnée à la vue, pas l'écran.
- **L'éditeur, la vue liste et la vue munie d'un contrôleur demandent une
  hauteur bornée.** Dans une `Column`, placez-les dans un `Expanded`.
- **Un arbre construit à la main a tous ses `level` à 0**, et s'affiche donc
  sans retrait dans la liste. Passez-le dans `ZMindmapTreeOps.normalizeLevels` ;
  `ZMindmap.fromJson` le fait déjà.
- **Le paquet ne génère pas de fonction d'enregistrement.** Si vous employez un
  `ZcrudRegistry`, déclarez `ZMindmap` vous-même avec `fromJson` et `toJson`.

## Types clés

| Type | Rôle |
|---|---|
| `ZMindmap` / `ZMindmapNode` | Carte mentale immuable et nœud récursif par nesting. `withNodes` remplace l'arbre, `copyWithPreservingTree` change le reste. |
| `ZMindmapTreeOps` | Moteur d'opérations d'arbre pur, seule voie de mutation. |
| `ZMindmapView` | Vue d'une forêt — graphe auto-agencé ou liste accessible, zoom, compact, plein écran. |
| `ZMindmapViewController` | Zoom borné, mode compact, plein écran et racine commune ; `null` n'affiche aucune barre. Vous le créez et le libérez. |
| `ZMindmapOutlineEditor` / `ZMindmapOutlineController` | Éditeur outline et sa source de vérité unique. |
| `ZMindmapMarkdownContent` / `ZMindmapMarkdownEditField` | Adaptateurs minces opt-in vers `zcrud_markdown`. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_mindmap/README.md) — installation, démarrage rapide, API complète.
- [`zcrud_study`](./zcrud_study.md) — la carte mentale dans la page d'un dossier d'étude.
- [Réactivité granulaire](../concepts/reactivite-granulaire.md) — AD-2 en pratique.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
