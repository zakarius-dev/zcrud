---
title: zcrud_study
description: Orchestration de présentation du domaine étude — sections composables, cartes par défaut, génération de flashcards par IA, session de révision, partage.
---

# zcrud_study

## Rôle

`zcrud_study` est le paquet **satellite Flutter** de la capacité étude : il
porte la **présentation** — hub d'ajout de contenu, page-détail de dossier,
sections d'outils composables, cartes de rendu par défaut, génération de
flashcards par IA, édition en lot, session de révision assemblée, examens et
rappels, partage communautaire optionnel — sur le domaine pur exposé par
`zcrud_study_kernel`. Le patron structurant est celui des **sections
composables** : `ZStudyToolsSectionSpec` décrit *quoi* rendre, et
`ZSectionedStudyLayout` compose une liste de ces descripteurs en sections
indépendantes, chacune dans son propre sous-arbre de rebuild.

## Quand l'utiliser

- Pour construire l'**interface d'une application d'étude** — page de
  dossier, hub d'ajout, session de révision, génération de flashcards — en
  assemblant des sections plutôt qu'en réécrivant un layout monolithique.
  Replier une section ou réordonner ses éléments ne reconstruit pas les
  autres (invariant [AD-2](../concepts/invariants.md#ad-2)).
- Pour brancher une **capacité IA** (génération de flashcards, de carte
  mentale, de podcast, résumé, explication) via un port neutre que votre
  application implémente avec son propre routeur, sans qu'aucun prompt ni
  clé ne transite par ce paquet.
- Pour activer le **partage communautaire optionnel** d'un dossier d'étude
  — liens révocables, adhésions, galerie publique, modération — protégé par
  une garde d'autorisation pure que votre backend doit répliquer.

## Quand ne pas l'utiliser

- Pour du **domaine pur d'étude** sans aucune UI (agrégation des tâches du
  jour, ordre personnel d'un dossier, registre de cascade) : passez
  directement par [`zcrud_study_kernel`](./zcrud_study_kernel.md), dont le
  code n'importe pas Flutter. Le calcul de proximité d'un examen vit dans
  [`zcrud_exam`](./zcrud_exam.md).
- Pour le **moteur de révision** lui-même (runtimes, glisseur, notation,
  résumé) : c'est le rôle de [`zcrud_session`](./zcrud_session.md), que ce
  paquet assemble en écran mais ne réimplémente pas.

## Navigation de sous-dossiers {#navigation-sous-dossiers}

`ZStudyFolderDetail` rend une navigation de fratrie **adaptative** : sidebar
redimensionnable à partir de 600 dp de large, surface étroite en deçà. La
largeur mesurée est celle du conteneur, pas celle de l'écran. Tout y
passe par un **value-object opaque** (`ZSubfolderRef`) et un descripteur
(`ZSubfolderNavSpec`) : l'entité du kernel n'entre jamais dans la présentation,
et aucun libellé n'est composé par le paquet — ils sont tous **injectés, déjà
localisés**.

| Symbole | Rôle |
|---|---|
| `ZSubfolderRef` | Référence **opaque** d'un sous-dossier : `id` (valeur de sélection **et** clé de réordonnancement), `label` déjà localisé, `colorKey` opaque, `count`. Aucune `Color`, aucun `IconData`, aucune règle métier. |
| `ZSubfolderNavSpec` | Descripteur immuable de la navigation : la liste, les libellés, les seams d'item (`itemBuilder`, `itemActionBuilder`), le mode étroit, le placement de l'ajout, le réordonnancement, les bornes de largeur de la sidebar. |
| `ZSubfolderNav` | La **bascule seule**, pour un écran qui n'utilise pas `ZStudyFolderDetail`. Vous fournissez la barre latérale, largeur comprise (`sidebarBuilder`), et au besoin la surface étroite (`narrowBuilder`) et le corps (`bodyBuilder`). |
| `ZSubfolderSidebar` | Surface **grand écran** : colonne, surbrillance par item, repli/déploiement, redimensionnement **borné** au drag, au clavier **et** par action sémantique, réordonnancement optionnel. Ne détient aucun état et ne fixe pas sa largeur : enveloppez-la d'un `SizedBox`. |
| `ZSubfolderSelectorBar` | Surface **étroite par défaut** : une ligne pleine largeur ≥ 48 dp annonçant l'élément **courant**, dont la fratrie se déploie en **feuille modale** bornée à 80 % de la hauteur d'écran. |
| `ZSubfolderCompactSelector` | Surface étroite de rechange : rangée de puces défilant horizontalement. Elle partage l'`itemBuilder` de la sidebar. |
| `ZSubfolderNarrowNav` | L'aiguillage sous le seuil : coquille de l'hôte, puis la surface du mode demandé. |
| `ZSubfolderSelectionController` | Pilotage **externe et optionnel** de la sélection (fil d'Ariane, recherche, lien profond). `null` ⇒ la page détient l'état. Fourni, il prime sur `initialSelectedSubfolderId`. |
| `ZSubfolderNavRenderer` / `ZSubfolderNavRendererScope` / `ZSubfolderNavRenderRequest` | Port de rendu de la **surface étroite** et son injection — le patron de `ZListRenderer` : `null` est une réponse valide, le renderer est `const` et comparé par identité. |
| `zResolveSubfolderNav` | La chaîne de résolution **totale** : absence de scope, `renderer` nul, coquille qui décline ou coquille qui **lève** rendent tous la surface du socle. |

Cinq points de contrat à connaître avant de déclarer une navigation.

**Une fratrie vide ne rend aucune navigation**, à aucune largeur. Le bouton
d'ajout (`addAction`) disparaît avec elle : placez la création du premier
sous-dossier ailleurs, dans l'app-bar, le hub de contenu ou l'état vide.

**Le mode étroit par défaut est la barre de sélection**, pas la rangée de
puces. Dans une rangée défilante, un seul balayage sort la sélection du champ
visible et l'utilisateur perd le « où suis-je ». La rangée de puces reste
déclarable (`narrowMode: ZSubfolderNarrowMode.compact`). La feuille modale de
la barre **flotte** au-dessus de la page et se referme seule à la sélection :
ne réservez pas de hauteur pour elle.

**Chaque surface ne lit que sa part du descripteur.** `onReorder` et
`sidebarHeader` ne servent que la sidebar ; `itemActionBuilder` et `sheetTitle`
que la feuille modale ; `itemMaxLines` reste sans effet sur les puces. Seul
l'`itemBuilder` est commun.

**Un `itemBuilder` subit des contraintes différentes selon la surface.** Deux
axes orthogonaux voyagent jusqu'à lui, sans changer sa signature à trois
paramètres :

- `ZSubfolderLayoutMode` (`sidebar` / `compact`) dit quelles **contraintes de
  layout** l'item subit. En `compact`, la largeur peut ne pas être bornée :
  dimensionnez l'item sur son contenu, sans `Expanded`, ni `ListTile`, ni `Row`
  pleine largeur. Lisez-le par `ZSubfolderLayoutMode.of(context)`, qui replie
  sur `compact` hors d'une surface zcrud ;
- `ZSubfolderSurface` (`sidebar` / `chips` / `selectorTrigger` /
  `selectorSheet`) dit **quelle surface** demande l'item — le déclencheur
  annonce l'élément courant et ne se sélectionne pas ; la feuille liste les
  choix. `boundsWidth` distingue la seule surface à largeur non bornée
  (`chips`). Lisez-le par `ZSubfolderSurface.maybeOf(context)`, qui vaut `null`
  hors d'une surface du socle, y compris sous votre propre coquille.

**Le placement dans une page à onglets est un axe indépendant du point de
rupture.** `ZStudyFolderDetail.subfolderNavPlacement` prend trois valeurs de
`ZSubfolderNavPlacement` :

- `withinTab` (défaut) construit la navigation **dans** l'onglet Matériel :
  elle est absente des autres onglets ;
- `aboveTabs` la hisse entre la barre d'onglets et leur contenu ;
- `aboveTabBar` la hisse entre l'app-bar et la barre d'onglets, et l'app-bar
  grandit d'autant.

Hissée, la navigation devient le contexte de la page entière : elle n'est pas
dupliquée dans l'onglet, et **aucune sidebar n'est rendue, à aucune largeur**.
Sous `aboveTabBar`, la hauteur de la bande est **déclarée**, pas mesurée :
`kZSubfolderNavBandHeight` (48 dp) convient aux deux surfaces du socle ; une
bande plus haute se déclare par `subfolderNavBandHeight`, sinon elle déborde.
Pour que les onglets Carnet et Progression suivent la sélection, passez
`notebookTabBuilder` et `progressionTabBuilder`, qui reçoivent l'identifiant du
sous-dossier (`null` pour tous) et priment sur `notebookBuilder` et
`progressionBuilder`.

## La bande d'accent d'une carte de flashcard {#bande-accent-flashcard}

`ZDefaultFlashcardCard` porte une bande dégradée en tête, colorée par le **type** de la
carte. Contrairement à l'accent d'un champ, elle n'attend aucun jeton de hauteur : la
bande est **toujours montée**, à 4 dp, et se peint en aplat d'identité quand aucun dégradé
ne se résout.

La couleur suit une chaîne à quatre maillons, du plus fort au plus faible :

1. le paramètre `typeColors` de la carte, pour le type concerné ;
2. le résolveur du scope (`ZcrudScope.gradientResolver`), interrogé sous la clé
   `flashcard.type.<type>` — le préfixe est la constante publique
   `kZFlashcardTypeGradientKeyPrefix`, et `<type>` le nom de la valeur de
   `ZFlashcardType` (`multipleChoice`, `trueOrFalse`, `openQuestion`, `exercise`,
   `fillBlank`, `shortAnswer`) ;
3. le jeton `ZcrudTheme.flashcardTypeGradients`, indexé par ce même nom — ce qu'un thème
   prêt à l'emploi pose ;
4. les dégradés de référence de la carte — qui ne couvrent que les quatre premiers types ;
   `fillBlank` et `shortAnswer` retombent donc sur l'aplat d'identité tant que vous ne les
   servez pas vous-même.

**Un résolveur qui répond l'emporte sur le jeton.** Pour laisser gagner le jeton, rendez
`null` pour ces clés.

**`colorKey` coupe l'axe type.** Passez-le, et la carte suit l'identité que vous imposez :
la bande devient un aplat, et ni le résolveur, ni le jeton, ni la référence ne sont
consultés. Seule une entrée `typeColors` pour ce type reste prioritaire, parce qu'elle vise
ce type-là précisément.

La carte de révision `ZFlashcardReviewCard` (`zcrud_flashcard`) rend le même axe sous la
même clé. Deux différences : son [liseré](./zcrud_flashcard.md#lisere-par-type) n'apparaît
que si vous déclarez une hauteur (`accentHeight` ou `ZcrudTheme.accentBarHeight`), et elle
n'a pas de dégradé de référence. La recette
[Teinter les cartes de flashcard par type](../guides/cookbook.md#degrade-flashcard-type)
sert les deux cartes depuis une seule table.

## Monter une session de révision {#session-revision}

Trois niveaux, du plus complet au plus libre : `ZStudySessionScaffold` rend la page
entière, `ZStudySessionHost` crée le moteur et rend le corps de la session, et
`ZStudySessionView` ne rend que le corps, depuis un état que vous détenez. Si votre écran
a déjà son `Scaffold`, partez de `ZStudySessionHost`.

```dart
ZStudySessionScaffold(
  title: 'Révision',
  mode: ZReviewMode.spaced,
  queue: cartes,
  reviewer: depot.reviewCard,
  summaryBuilder: (context, resultat, duree) => ZSessionSummaryView(
    result: resultat,
    duration: duree,
    config: const ZSrsConfig(),
    onFinish: () => Navigator.of(context).pop(),
  ),
  onExit: () => Navigator.of(context).pop(),
)
```

Ce qui surprend au premier montage :

- **Sans `reviewer`, les modes `learn` et `spaced` ne démarrent pas.** L'écran affiche un
  message d'indisponibilité et rien n'est écrit.
- **Une carte sans `id` est écartée de la file**, parce que sa note n'aurait nulle part où
  aller.
- **La soumission vaut notation.** La note déduite de la réponse part aussitôt au
  `reviewer`. En `spaced`, la carte suivante arrive dès que la note est écrite ; en
  `learn`, la carte notée reste à l'écran jusqu'à « Continuer ». `postSubmitPolicy` impose
  l'un ou l'autre.
- **La rangée de paliers n'existe que si vous fournissez `onQualitySelected`.** Un palier
  touché après la soumission prévient votre rappel, sans réécrire la note. Un palier touché
  avant la réponse note la carte : `answerGradingVisibility: ZAnswerGradingVisibility.always`
  l'autorise, et `ZStudySessionPreset.classic` le pose. Pour que l'apprenant lise la
  correction, choisisse son palier puis confirme, passez
  `learning: ZLearningSessionOptions()`.
- **Sans `summaryBuilder` ni `celebrationBuilder`, la fin de session affiche le message
  de la file vide.** Fournissez l'un des deux, ou quittez l'écran dans `onSessionEnd`.
- **Les cartes empilées derrière la première sont muettes** : leur contenu n'est pas
  rendu. `backCardsContent: ZFlashcardFaceContent.full` le rétablit.

Un paramètre oublié ne se voit qu'à l'écran. `ZStudySessionScaffold.wired` et
`ZStudySessionHost.wired` prennent un `ZStudySessionWiring` dont chaque champ est requis,
`null` compris : l'oubli devient une erreur de compilation. Avec le constructeur à plat,
`seamAudit: ZStudySeamAuditPolicy()` signale en debug les branchements restés nuls.

## Cas limites {#cas-limites}

- **L'IA ne persiste rien.** `ZFlashcardGenerationController` remet des cartes sans `id`
  à `onGenerated` : c'est à vous de les enregistrer.
- **Une carte invalide retient tout le lot.** `ZMultiFlashcardEditor` n'enregistre aucune
  carte tant que l'une d'elles est refusée : il place le focus dessus et affiche la cause.
  `cardValidator: (card) => null` lève ce contrôle.
- **Le partage naît fermé.** `ZFolderSharingSheet` et `ZPublicGalleryView` lisent l'ACL
  passée en paramètre, sinon celle du `ZcrudScope`, qui refuse tout par défaut. Elle doit
  accorder les clés `study.sharing.manage` et `study.gallery.browse` ; une ACL qui
  n'implémente pas `ZKeyedAcl` les refuse toujours.
- **Un réglage incomplet reste sans effet.** `ZFlashcardListView` n'offre le
  réordonnancement que si `onOrderChanged` est fourni, et ignore `scopeFilter` sans
  `scopeArtifactOf`.
- **L'habillage de départ est neutre.** Les dégradés d'identité des dossiers, des sections
  et de la barre de progression viennent d'un `gradientResolver`, ou de `ZcrudTheme` par
  `signaturePalette` ou `referenceProfile: ZReferenceProfile.legacy`. Les cartes de
  flashcard et le hub d'ajout, eux, gardent leurs couleurs de référence dans tous les cas.
- **Les entités s'importent depuis leur paquet.** `zcrud_study` ne réexporte pas
  `ZFlashcard`, `ZExam`, `ZMindmap` ni les types du kernel : déclarez ces paquets dans
  votre `pubspec.yaml`.
- **Quill arrive avec le paquet**, par `zcrud_flashcard` et `zcrud_mindmap`, qui
  dépendent de `zcrud_markdown`. Les notes et les documents, eux, restent dans
  `zcrud_note` et `zcrud_document`, que `zcrud_study` ne tire pas.

## Types clés

| Type | Rôle |
|---|---|
| `ZStudyToolsSectionSpec` / `ZSectionedStudyLayout` | Descripteur de section et échafaudage qui les rend comme des sous-arbres indépendants. `.flashcards`, `.mindmaps` et `.exams` partent d'une liste d'entités et rendent la carte par défaut. `ZSectionedStudySliver` rend les mêmes sections dans un `CustomScrollView`. |
| `ZStudyFolderDetail` | Page-détail d'un dossier : trois onglets — Matériel, Carnet (`notebookBuilder` ou `notebookTabBuilder`, fourni par l'hôte), Progression — et navigation de sous-dossiers adaptative. |
| `ZDefaultFolderCard` / `ZDefaultFlashcardCard` / `ZDefaultMindmapCard` / `ZDefaultExamCard` / `ZDefaultNoteCard` / `ZDefaultDocumentCard` | Cartes de rendu par défaut. Celles de dossier, de note et de document prennent un titre et des valeurs simples, pas l'entité. |
| `ZFlashcardListView` / `ZFlashcardGenerationController` | Liste de flashcards avec recherche, tri, sélection et réordonnancement manuel, et flux de génération par IA. |
| `ZMultiFlashcardEditor` | Édition d'un lot de cartes en un seul enregistrement. |
| `ZStudySessionScaffold` / `ZStudySessionHost` / `ZStudySessionView` | Page, détenteur du runtime et corps composable de la [session de révision assemblée](#session-revision). |
| `ZItemActionsMenu` / `ZItemActionState` | Menu d'actions d'un élément d'étude — **grille de 3 colonnes par défaut** (`crossAxisCount`, `1` pour une colonne unique), rendu par le `renderer` passé en paramètre, sinon par celui du `ZMenuScope` ambiant. Une action porte son état (`absent` / `inProgress` / `present`) et un compte optionnel : la teinte signale l'existence de ce que l'action produit, le badge dit combien. Un état exige son libellé d'accessibilité (`stateSemanticLabel`). `showZItemActionsMenu` ouvre le même menu depuis votre propre bouton. |
| `ZFlashcardGenerationPort` / `ZMindmapGenerationPort` / `ZPodcastGenerationPort` / `ZNoteSummaryPort` / `ZAiExplanationPort` | Ports IA que l'application implémente. `ZAiExplanationStreamPort` rend l'explication au fil de l'eau. |
| `ZDailyTasksView` / `ZFolderProgressBar` | Tâches du jour et progression d'un dossier. |
| `ZStudyPathBar` / `ZStudyScopeBar` / `ZStudyUnitPicker` | Chemin, périmètre et choix d'unité dans la [structure d'étude](./zcrud_study_kernel.md#structure-etude). |
| `ZStudySharingAcl` / `ZStudySharingPort` | Garde d'autorisation pure du partage, et le port neutre que l'application implémente. `ZFolderSharingSheet` et `ZPublicGalleryView` sont les surfaces. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_study/README.md) — installation, démarrage rapide, API complète.
- [`zcrud_session`](./zcrud_session.md) — les moteurs et les widgets que la session assemble.
- [Réactivité granulaire](../concepts/reactivite-granulaire.md) — AD-2 en pratique.
- [Architecture hexagonale](../concepts/architecture-hexagonale.md) — le patron kernel/satellite.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
