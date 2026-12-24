---
title: zcrud_session
description: Runtime de session d'étude Flutter-natif — trois moteurs (SRS, linéaire, examen blanc) et une voie d'écriture SRS unique.
---

# zcrud_session

## Rôle

`zcrud_session` porte le **runtime** d'une session d'étude : une fois
qu'un lot de cartes a été sélectionné et trié en amont, ce paquet le fait
progresser jusqu'à la fin — cycle de répétition espacée, parcours linéaire
avec ou sans re-boucle des ratés, ou examen blanc à scoring différé. Chacun
des trois moteurs (`ZStudySessionEngine`, `ZLinearSessionState`,
`ZWhiteExamSessionEngine`) est un `ChangeNotifier` pur Flutter, sans
gestionnaire d'état (invariant [AD-2](../concepts/invariants.md#ad-2)). Le
paquet fournit aussi les widgets de présentation d'une session : sélecteur de
mode, saisie notée, pile swipeable, rangée de notation SRS, dialog de filtres
et écran de fin.

## Quand l'utiliser

- Pour construire l'**écran de session** d'un module d'étude — de la
  sélection du mode jusqu'au bilan de fin — sans reconstruire le cycle de
  réinsertion des cartes ratées ni la voie d'écriture SRS.
- Pour brancher une **surface de saisie notée** (`ZFlashcardAnswerInput`)
  sur un port d'évaluation IA ou une évaluation locale déterministe (QCM,
  Vrai/Faux), avec indices plafonnés et minuteur.
- Pour composer un **examen blanc** : une question à la fois
  (`ZWhiteExamSessionView`) ou toutes les questions sur la même page
  (`ZWhiteExamListView`). Les deux surfaces partagent le même contrôleur et
  le même barème, et n'écrivent aucun état SRS.

## Quand ne pas l'utiliser

- Pour **sélectionner ou filtrer** un lot de cartes : cette responsabilité
  vit en amont (invariant [AD-1](../concepts/invariants.md#ad-1) — un paquet
  ne re-décide jamais ce qu'un paquet amont a déjà décidé).
  `ZStudySessionSelector`, de [`zcrud_study_kernel`](./zcrud_study_kernel.md),
  filtre par dossier, étiquettes et types. Dans
  [`zcrud_flashcard`](./zcrud_flashcard.md), `zCategorize` sort les cartes
  jamais apprises et les cartes dues, et `zApplyTestFilters` tire les
  questions d'un test.
- Pour **calculer un intervalle de répétition** ou modifier l'algorithme
  SM-2 : c'est le rôle du planificateur de `zcrud_flashcard`, jamais de ce
  paquet, qui ne fait que consommer son résultat via le seam
  `ZSessionReviewer`.
- Pour obtenir l'**écran complet en un widget** : `ZStudySessionScaffold`
  assemble la pile, la saisie, la notation et le bilan dans
  [`zcrud_study`](./zcrud_study.md#session-revision).

## Cas limites {#cas-limites}

- **La surface de saisie n'écrit rien.** `ZFlashcardAnswerInput` remet la note
  déduite de la réponse à `onSubmitted`, et le palier touché à
  `onQualitySelected`. C'est à vous d'appeler `ZStudySessionEngine.grade`.
- **Sans port d'évaluation, une réponse rédigée reçoit une note neutre** : le
  seuil de réussite de `ZSrsConfig`, avec un message qui le dit. Un port en
  échec donne le même résultat. Les QCM et les Vrai/Faux se corrigent toujours
  sur place, sans appel au port.
- **Une réponse rédigée vide est refusée** : ni appel au port, ni note, et la
  saisie reste modifiable. Pour passer une carte, l'apprenant choisit « Je ne
  sais pas », qui vaut la note la plus basse.
- **Un `reviewer` en échec laisse la file inchangée.** `grade` rend l'échec et
  le garde dans `state.error` ; la même carte reste à noter.
- **Un examen se répond par une seule voie** : `answer`, qui suit les questions
  dans l'ordre, ou `answerAt` et `dontKnowAt`, qui visent une question par son
  rang. `answer` lève un `StateError` si la question courante a déjà une
  réponse rangée par rang, et tout appel hors de la bonne phase aussi.
- **Les questions sans réponse ne pèsent pas toujours pareil.** Le `submit()` du
  moteur les ignore ; `ZWhiteExamListView` les compte fausses et demande
  confirmation avant de rendre une copie incomplète. `ZWhiteExamSubmitPolicy`
  change ce comportement.
- **Pas de verdict sans seuil.** Sans `successRatio`, l'examen donne un score,
  jamais « réussi » ou « échoué ».

## Types clés

| Type | Rôle |
|---|---|
| `ZStudySessionEngine` | Moteur SRS en cycle — seul runtime à recevoir un seam d'écriture SRS (`ZSessionReviewer`). Une carte ratée revient deuxième parmi les cartes à venir après un échec franc, quatrième après un échec léger : `ZLapseRequeuePolicy` règle ces rangs. `ZQueuePolicy` sépare le retrait de la file du seuil de réussite. |
| `ZLinearSessionState` / `ZWhiteExamSessionEngine` | Runtimes linéaire et d'examen blanc — aucune écriture SRS possible, le constructeur ne prend aucun seam d'écriture. |
| `zSessionRuntimeForMode` | Runtime qui sert un `ZReviewMode` : `spaced` et `learn` vont au moteur SRS, `list` et `cramming` au parcours linéaire, `test` et `whiteExam` à l'examen. |
| `ZFlashcardAnswerInput` | Surface de saisie notée — QCM/Vrai-Faux/rédigée, sans tap-to-reveal, correction causée par la soumission. |
| `ZSrsQualityButtons` | Rangée de boutons de notation SM-2, échelle dérivée de `ZSrsConfig` : toucher un cran rend sa qualité, sans calcul ni écriture. |
| `ZSessionCardSwiper` / `ZSessionProgressIndicator` | Pile de cartes et indicateur de position. Le swipe avance dans la pile, il ne note jamais. |
| `ZWhiteExamSessionController` / `ZWhiteExamSessionView` / `ZWhiteExamListView` | Contrôleur d'examen et ses deux surfaces. Le contenu des questions et la correction viennent de l'application. |
| `ZSessionModeSelector` / `ZSessionSummaryView` | Sélecteur de session (produit une file, ne démarre rien) et écran de bilan (assemble, ne recalcule rien). |
| `ZTestFiltersDialog` | Dialogue de réglage d'un test — rend un `ZFlashcardTestFilters`, sans filtrer lui-même. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_session/README.md) — installation, démarrage rapide, API complète.
- [Assembler un parcours de session d'étude](../guides/cookbook.md#session-etude) — le montage par briques.
- [`zcrud_flashcard`](./zcrud_flashcard.md) — modèle de carte, planificateur SM-2, sélection en amont.
- [Réactivité granulaire](../concepts/reactivite-granulaire.md) — AD-2 en pratique.
- [Offline-first](../concepts/offline-first.md) — AD-9 en pratique (voie d'écriture SRS unique).
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
