---
title: zcrud_flashcard
description: Flashcards en répétition espacée — modèle canonique, planificateur SRS remplaçable, état séparé de la carte.
---

# zcrud_flashcard

## Rôle

`zcrud_flashcard` fournit l'entité canonique `ZFlashcard` (six types de
carte, provenance ouverte), un planificateur de répétition espacée
remplaçable (`ZSrsScheduler`, implémentation par défaut `ZSm2Scheduler` —
SuperMemo-2) et un dépôt offline-first `ZFlashcardRepository` composé sur les
ports neutres de `zcrud_core`. L'organisation en dossiers d'étude et la
sélection de session sont portées par `zcrud_study_kernel` et réexportées. Le
paquet ajoute une couche de présentation Flutter additive : widgets d'édition
servis par le registre du cœur et `ZFlashcardReviewCard`, une carte de
révision qui affiche les six types et bascule question/réponse par tap.

## Quand l'utiliser

- Pour modéliser des flashcards à choix multiples, vrai/faux, question
  ouverte, exercice, texte à trous ou réponse courte, avec provenance
  traçable.
- Pour planifier la révision d'une carte via un algorithme de répétition
  espacée remplaçable, sans coupler l'état SRS au corps de la carte
  (invariant [AD-9](../concepts/invariants.md#ad-9)).
- Pour éditer et afficher des flashcards dans une application Flutter, en
  s'appuyant sur un dépôt offline-first déjà composé sur les ports du cœur.

## Quand ne pas l'utiliser

- Pour orchestrer une session de révision complète (minuteur, saisie de la
  réponse, notation, enchaînement de cartes) : cette couche vit dans
  [`zcrud_session`](./zcrud_session.md), en aval de ce paquet.
- Pour représenter une échéance datée générale (examen, rappel) : voir
  [`zcrud_exam`](./zcrud_exam.md), un domaine voisin qui suit le même patron
  de séparation entre entité et état dérivé.

## Le liseré coloré par type de carte {#lisere-par-type}

`ZFlashcardReviewCard` peut porter un liseré dégradé en tête, indexé par le **type** de la
carte. Deux déclarations le gouvernent — la couleur et la hauteur — et **aucune des deux
ne peint seule**.

**La couleur** suit une chaîne à quatre maillons, du plus fort au plus faible :

1. le paramètre `typeGradientKey`, s'il est posé : cette clé est soumise **telle quelle**
   au résolveur, et rien d'autre n'est consulté — l'échappatoire pour un hôte dont les
   clés ne suivent aucun des formats du socle ;
2. le résolveur du scope (`ZcrudScope.gradientResolver`), interrogé sous la clé
   `flashcard.type.<type>` — le préfixe est la constante publique
   `kZFlashcardReviewTypeGradientKeyPrefix` ;
3. le même résolveur, interrogé avec le nom du type **nu**, sans préfixe ;
4. le jeton `ZcrudTheme.flashcardTypeGradients`, indexé par le nom du type.

**Un résolveur qui répond l'emporte donc sur le jeton du thème.** Pour laisser gagner le
jeton, rendez `null` pour ces clés.

Le `<type>` est le nom Dart de la valeur de `ZFlashcardType`, celui-là même qui est
persisté : `multipleChoice`, `trueOrFalse`, `openQuestion`, `exercise`, `fillBlank`,
`shortAnswer`. Le maillon 3 existe pour les résolveurs qui ne connaissent que cette
forme-là ; un résolveur qui répond aux deux voit la clé **préfixée** l'emporter.

**La hauteur** suit `accentHeight` (paramètre de la carte) puis
`ZcrudTheme.accentBarHeight` (jeton global). Les deux nuls — **et le jeton est nul par
défaut** — le liseré est absent de l'arbre, jamais rendu à hauteur zéro. C'est le premier
motif de « mon résolveur est appelé, et rien ne change » : la couleur existe, la hauteur
manque. Le paramètre est là parce que le jeton gouverne aussi d'autres surfaces : une
session qui veut son liseré sans repeindre le reste le déclare sur la carte.

Le même dégradé, résolu **une seule fois** par build, peint aussi le fond de la pastille
de type quand vous déclarez `questionTypeBadgeBuilder` : le liseré et la pastille ne
peuvent pas diverger. La pastille n'attend aucune hauteur. Votre builder reçoit le type et
rend le libellé ou l'icône, pas la couleur.

La carte de grille `ZDefaultFlashcardCard` (`zcrud_study`) rend le même axe sous la même
clé préfixée : un seul résolveur pilote les deux surfaces. Elle ajoute des dégradés de
référence que la carte de révision n'a pas. Voir la recette
[Teinter les cartes de flashcard par type](../guides/cookbook.md#degrade-flashcard-type).

Pour donner la même teinte à une autre surface (puce, ombre, en-tête), appelez
`zResolveFlashcardTypeGradient(context, carte)` : la fonction applique cette chaîne et rend
`null` quand personne ne répond.

## Cas limites {#cas-limites}

- **Vous écrivez l'adaptateur de l'état SRS.** `ZRepetitionStore` est un port sans
  implémentation fournie. Une instance sert **un seul utilisateur** : placez son identifiant
  dans le chemin de stockage, jamais dans `flashcardId`. Sinon, deux personnes qui révisent
  la même carte partagée écrasent leurs progressions, sans erreur.
- **Seule `reviewCard` fait avancer la répétition.** `initRepetition` inscrit une carte et
  garde un état déjà présent. `resetRepetition` remet l'état à zéro sans condition.
  `moveCard` déplace la carte et met à jour le dossier de son état. Voir
  [Offline-first](../concepts/offline-first.md).
- **`save` refuse une carte sans `id` ni `folderId`** : elle rend `Left(ZDomainFailure)` et
  n'écrit rien.
- **La note la plus basse est une note écrite.** « Je ne sais pas » pose
  `ZSrsConfig.minQuality`, soit `0` par défaut, dans `ZRepetitionInfo.lastQuality`. Si votre
  échelle persistée commence à `1`, déclarez `ZSrsConfig(minQuality: 1)`.
- **Un QCM invalide ne s'explique que sous `ZFlashcardEditingScope`.**
  `ZFlashcardEditionValidator.validateAndReveal(controller)` écrit les saisies en attente,
  refuse celle qui ne peut pas l'être, contrôle l'énoncé et les choix, puis révèle les
  erreurs. Sans ce scope autour du formulaire, la méthode rend `false` et l'éditeur de choix
  n'affiche aucun message.
- **Le contenu s'affiche en texte brut par défaut.** Passez
  `contentBuilder: ZFlashcardMarkdownContent.builder()` pour le Markdown et le LaTeX. Le
  paquet dépend de `zcrud_markdown`, donc de Quill, dans les deux cas.
- **Le barrel ne réexporte qu'une partie du kernel** : dossiers, hiérarchie, `ZReviewMode`,
  `ZStudySessionConfig`, `ZStudySessionSelector`. Le reste (structure, podcast, cascade,
  assiduité) s'importe depuis [`zcrud_study_kernel`](./zcrud_study_kernel.md).

## Types clés

| Type | Rôle |
|---|---|
| `ZFlashcard` | Entité canonique — contenu, type, choix, provenance ; jamais l'état SRS. |
| `ZFlashcardType` | Les six types canoniques de carte. |
| `ZRepetitionInfo` | État de répétition espacée, persisté séparément de la carte. |
| `ZSrsScheduler` / `ZSm2Scheduler` | Contrat de planification SRS et son implémentation SuperMemo-2. |
| `ZSrsConfig` / `ZEaseFactorAdjustment` | Réglages du planificateur : bornes du facteur de facilité, seuil de réussite, échelle de notes. La variation du facteur suit la formule SuperMemo-2, ou une table que vous déclarez. |
| `ZFlashcardRepository` | Dépôt offline-first des cartes et de leur état SRS ; `reviewCard` est la seule voie qui fait avancer la répétition. |
| `ZRepetitionStore` | Port de persistance de l'état SRS, à implémenter par l'application. |
| `ZFlashcardReviewCard` | Carte de révision Flutter — rendu par type, révélation par tap. Fond, rayon et ombre se règlent par paramètre ou par jeton (`flashcardCard*`) ; sans réglage, aucune ombre. |
| `registerZFlashcardEditors` / `ZFlashcardEditionFields` | Éditeurs de type, de choix et de vrai/faux pour `DynamicEdition`, et les champs prêts à l'emploi du formulaire. |
| `ZFlashcardTestFilters` / `ZFlashcardBrowseFilters` | Filtres d'un tirage de test (nombre de cartes, maîtrise, source) et d'une liste consultée (texte, source). |
| `ZFlashcardHintPort` / `ZFlashcardAnswerEvaluationPort` | Ports IA facultatifs : un indice de plus quand celui de la carte est épuisé, une note suggérée pour une réponse rédigée. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_flashcard/README.md) — installation,
  démarrage rapide, API complète.
- [`zcrud_session`](./zcrud_session.md) — la session de révision, en aval.
- [`zcrud_exam`](./zcrud_exam.md) — domaine voisin d'échéance d'étude.
- [Invariants d'architecture](../concepts/invariants.md) — définitions
  canoniques AD-1 à AD-16.
