---
title: zcrud_document
description: Document d'étude partageable, état de lecture personnel et annotations accessibles au-dessus de n'importe quel moteur de rendu.
---

# zcrud_document

## Rôle

`zcrud_document` est le paquet **satellite** de la capacité document : il
dépend de `zcrud_study_kernel` pour la palette de couleurs et le port neutre
`ZStudyDocumentRef`, et porte le modèle propre au document — `ZStudyDocument`
(contenu partageable : nom, chemin de stockage, statut, taille),
`ZDocumentReadingState` (état de lecture personnel, séparé par construction du
contenu), les préférences de lecture (`ZDocumentViewerPrefs`, pur-Dart), et
l'annotation partageable (`ZDocumentAnnotation` : surlignage, note ancrée,
soulignage, barrage ou soulignage ondulé). Il fournit aussi la présentation
accessible (WCAG) de la toolbar et du panneau d'annotation, une coquille de
viewer neutre, et deux ports pour lire le texte d'un document — aucune
dépendance à un moteur de rendu PDF ou de reconnaissance de caractères (OCR).

## Quand l'utiliser

- Pour porter le **modèle document** d'une application d'étude — contenu
  partageable, état de lecture personnel (page, zoom, pages maîtrisées) et
  annotations.
- Pour composer une **UI d'annotation accessible** (sélection de nature,
  palette de couleurs, panneau de navigation) au-dessus du viewer PDF de
  votre choix, sans réimplémenter le contraste WCAG ni les cibles tactiles.
- Pour une **coquille de viewer neutre** (barres, états de chargement/
  erreur/vide, navigation de page) que vous remplissez avec votre propre
  moteur de rendu.

## Quand ne pas l'utiliser

- Pour le seul dossier d'organisation ou la sélection de session : passez
  directement par `zcrud_study_kernel`, dont ce paquet dépend.
- Pour un rendu PDF concret : ce paquet ne dépend d'aucun moteur de rendu
  — l'hôte fournit le contenu affiché via `ZDocumentViewerChrome.document`.

## Cas limites {#cas-limites}

- **Donnez vos libellés.** Le paquet n'en traduit aucun : sans eux, une nature
  s'affiche `highlight` ou `squiggly`, et le panneau vide `No annotations`.
  Déclarez dans `ZcrudScope(labels: …)` les clés `zcrud.annotation.kind.<nature>`,
  `zcrud.annotation.color.<clé>`, `zcrud.annotation.panel.empty`,
  `zcrud.annotation.entry.empty`, `zcrud.annotation.entry.page` et
  `zcrud.document.recognizeText`.
- **Déclarez vos couleurs dans `ZcrudScope(colorKeyResolver: …)`.** Sans lui, les
  huit pastilles par défaut se partagent cinq rôles du thème : `danger` prend la
  couleur de `primary`, et `success` celle des erreurs. `swatchColors` règle la
  barre et le panneau, pas `ZAnnotationMark` : seul le résolveur vaut pour les
  trois.
- **La barre propose les cinq natures.** Passez `kinds` pour figer la liste. Si
  vous en retirez `highlight`, donnez aussi `initialKind` à votre
  `ZAnnotationToolController` : `highlight` est sa nature de départ.
- **Une nature inconnue devient un surlignage**, sans erreur. Une version de
  l'application qui ne connaît pas encore une nature la lit `highlight`, et
  l'enregistre ainsi si elle réécrit l'annotation.
- **Le bouton « reconnaître le texte » attend un `ocrPort` disponible** sur
  `ZDocumentViewerChrome`. Passez aussi `documentId` et `source`, vides par
  défaut : le port les reçoit tels quels. Un échec arrive à
  `onTextRecognitionFailed`, et la coquille n'en affiche rien. Le résultat peut
  arriver après la fermeture de l'écran : vérifiez `mounted` dans vos rappels.
- **La coquille n'affiche que ce que vous lui donnez.** En `loading`, `error` ou
  `empty`, la zone reste vide si la vue du même nom manque.
- **La coquille et le panneau demandent une hauteur bornée** : ne les posez pas
  directement dans une zone défilante.
- **Les constructeurs ne corrigent pas les valeurs.** Une zone d'annotation
  s'exprime en fractions `[0,1]` de la page, et les pages commencent à 1.
  `fromMap` et `copyWith` ramènent les valeurs dans ces bornes ;
  `ZAnnotationBounds(x: 5)` garde 5.
- **L'état de lecture se range à part.** `ZDocumentReadingState` n'est pas une
  `ZEntity` : aucun dépôt de zcrud ne l'accepte. Enregistrez-le vous-même chez
  l'utilisateur, avec `docId` pour clé.

## Types clés

| Type | Rôle |
|---|---|
| `ZStudyDocument` / `ZDocumentStatus` | Document d'étude — contenu partageable et son cycle de vie. |
| `ZDocumentReadingState` / `ZDocumentViewerPrefs` | État de lecture personnel et préférences de viewer, jamais colocalisés avec le document. |
| `ZDocumentLearningInfo` / `ZDocPageQuality` | Pages maîtrisées, dans l'état de lecture : `mark`, `toggle`, `masteredCount`. |
| `ZDocumentAnnotation` / `ZAnnotationBounds` | Annotation partageable et son rectangle d'ancrage borné `[0,1]`. |
| `ZAnnotationToolbar` / `ZAnnotationPanel` | Présentation accessible (WCAG) de la sélection de nature/couleur et de la liste d'annotations. |
| `ZAnnotationToolController` | Nature et couleur choisies dans la barre, à lire quand vous créez l'annotation. |
| `ZAnnotationMark` | Extrait de texte rendu selon sa nature : fond pour un surlignage, trait droit ou ondulé pour les autres. Il ne dessine pas sur la page du document. |
| `ZAnnotationPaletteReference` | Couleurs d'annotation prêtes pour `swatchColors` : `colors` (40 teintes) ou `compact` (7). |
| `ZDocumentViewerChrome` | Coquille de viewer composable, indépendante de tout moteur de rendu. |
| `ZDocumentOcrPort` / `ZDocumentTextExtractionPort` | Ports à implémenter : reconnaître le texte d'un document numérisé, ou extraire celui qu'il porte déjà. Aucun widget n'appelle le second. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_document/README.md) — installation, démarrage rapide, API complète.
- [Architecture hexagonale](../concepts/architecture-hexagonale.md) — le patron kernel/satellite.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
- [`zcrud_study_kernel`](./zcrud_study_kernel.md) — le kernel dont ce paquet dépend.
- [`zcrud_study`](./zcrud_study.md) — la carte de document (`ZDefaultDocumentCard`) et les écrans d'un dossier d'étude.
