---
title: zcrud_study_kernel
description: Noyau Dart pur d'étude — dossiers, sessions et utilitaires d'assiduité partagés par les satellites d'étude.
---

# zcrud_study_kernel

## Rôle

`zcrud_study_kernel` est le paquet **kernel** de la capacité d'étude : il
porte les entités et règles métier bas-niveau communes à tous les
satellites d'étude — `ZStudyFolder` (dossier d'organisation multi-type,
rattachement inverse), la sélection de session (`ZStudySessionConfig` /
`ZStudySessionSelector`) opérant sur le port neutre `ZSessionCandidate`, le
dépôt CRUD offline-first générique `ZStudyRepository<T>`, les tags, la
flamme d'assiduité, l'ordre de contenu personnel d'un dossier, le podcast
content-addressed et des utilitaires domaine purs partagés (palette de
couleurs déterministe, tri à ordre personnel, normalisation de titre). Il
porte aussi le modèle de la [structure d'étude](#structure-etude) :
établissements, programmes, cours, groupes, périodes. Son code n'importe pas
Flutter.

## Quand l'utiliser

- Pour écrire un **nouveau satellite d'étude** qui a besoin du dossier
  d'organisation, de la sélection de session, ou des utilitaires partagés
  (couleur, tri, normalisation de tag) sans les redévelopper.
- Pour **traiter des données d'étude hors Flutter** (migration, script de
  maintenance, test unitaire). Le code tourne sur la seule VM Dart, mais
  `zcrud_core` déclare le SDK Flutter : il doit être installé pour que les
  dépendances se résolvent.
- Pour **rattacher des contenus à un cadre d'enseignement** — un cours, un
  groupe, une période — et filtrer sur ce cadre.
- Pour **implémenter un port neutre** (`ZSessionCandidate`,
  `ZApproachingExam`, `ZStudyDocumentRef`, `ZStudyNoteRef`) sur une entité
  concrète, afin qu'un socle de présentation puisse la nommer sans arête
  directe vers son paquet.

## Quand ne pas l'utiliser

- Pour construire directement une interface d'étude Flutter : passez par
  [`zcrud_study`](./zcrud_study.md), qui assemble les écrans, ou par le
  satellite d'un contenu (ex. [`zcrud_document`](./zcrud_document.md)).
- Pour un modèle spécifique à un type de contenu (document, flashcard,
  note, mindmap, examen) : ce kernel reste délibérément générique et
  ignorant de ces types concrets (invariant [AD-1](../concepts/invariants.md#ad-1)).

## La structure d'étude {#structure-etude}

Un dossier dit où un contenu est **rangé**. La structure dit à quoi il se
**rattache** : un cours, un groupe, une période. Les deux arbres sont
indépendants, et chaque entité de structure est facultative.

| Axe | Entités |
|---|---|
| Institution | `ZStudyOrganization`, `ZStudyOrgUnit` (service, site), `ZStudyGroup` (des personnes), `ZStudyWorkspace` (espace de travail) |
| Catalogue | `ZStudyProgram`, `ZStudySubject` (la matière), `ZStudyCourse` (ce qui est enseignable) |
| Enseignement réel | `ZStudyOffering` (un cours donné sur une période), `ZStudyOfferingAudience` (ses groupes), `ZStudyParticipation` (qui suit, qui enseigne), `ZStudySession` (une séance datée) |
| Temps | `ZStudyCalendar`, `ZStudyPeriod` |
| Contenu enseigné | `ZStudyCurriculum`, `ZStudyTopic`, `ZStudyCompetency` |

Vous chargez les données, le kernel en déduit la position d'une offre. Il ne
lit aucun dépôt :

```dart
const structure = ZStudyStructureSnapshot(
  subjects: {'maths': ZStudySubject(id: 'maths', label: 'Mathématiques')},
  courses: {
    'algebre': ZStudyCourse(
      id: 'algebre',
      label: 'Algèbre',
      subjectId: 'maths',
    ),
  },
  offerings: {
    'algebre-s1': ZStudyOffering(id: 'algebre-s1', courseId: 'algebre'),
  },
);

const resolveur = ZStudyContextResolver();
final contexte = resolveur.resolve(
  const ZStudyRef(type: kZStudyRefTypeOffering, id: 'algebre-s1'),
  structure,
);

contexte.fold(
  (echec) => print(echec.message),
  (position) => print(position.subjectRef?.label), // Mathématiques
);
```

L'instantané peut être partiel : ce qui manque reste vide. Seule une offre
absente rend un échec.

- **Le vocabulaire est le vôtre.** Types (`kind`), rôles et étiquettes sont des
  chaînes que le kernel garde sans les interpréter. `ZStudyOntology` déclare
  les types admis et ce qui s'emboîte ; `ZStudyOntologyPresets` propose cinq
  points de départ (`lyceeFr`, `universiteLmd`, `formationPro`, `primaire`,
  `personnel`). Sans ontologie, rien n'est interdit.
- **Un dossier se rattache par `primaryScopeRef` et `bindings`.** Chaque
  `ZStudyBinding` dit s'il vaut pour sa cible seule, ses descendants, ses
  ancêtres, ses membres ou ses offres ; `zIsVisibleFrom` applique cette règle.
  Ajoutez le mixin `ZStudyArtifact` à vos propres entités pour leur donner le
  même rattachement.
- **Un arbre se lit par `ancestorIds`, que vous recalculez.** `parentId` fait
  foi. Après un déplacement, appelez `zRecomputeAncestorIds` et enregistrez le
  résultat, sinon les descendants échappent aux rattachements et aux filtres.
- **Un rôle ou un partage est un fait, jamais une permission.**
  `ZStudyRoleBinding` et `ZStudyShareGrant` disent qui a quel rôle et ce qui a
  été partagé. Votre ACL décide de ce qui est permis.
- **Vos dépôts se branchent par `ZStudyStructurePort`.** Redéclarez les entités
  que vous servez ; les autres valent `null`.

`zcrud_study` affiche cette structure avec `ZStudyPathBar`, `ZStudyScopeBar` et
`ZStudyUnitPicker`.

## Cas limites {#cas-limites}

- **La limite à deux niveaux de dossiers ne s'applique pas seule.**
  `ZStudyFolder` accepte n'importe quel `parentId`. Lisez le parent, appelez
  `validatePlacement`, puis enregistrez. La fonction ne regarde que le parent :
  avant de déplacer un dossier, vérifiez vous-même qu'il n'a pas d'enfants.
- **Les champs de partage d'un dossier n'ouvrent aucun droit.** `isPublic`,
  `sharedWith` et `canBeJoinedWithLink` s'enregistrent, rien de plus.
- **`ZStudySession` n'est pas une session de révision**, mais une séance datée
  d'une offre. La révision se décrit avec `ZStudySessionConfig`.
- **`subjectId` et `primaryScopeRef` ne se synchronisent pas.** Le premier est
  le raccourci d'un dossier qui n'a qu'une matière.
- **La flamme ne compte que les révisions notées.** `zAdvanceStreak` n'avance
  qu'en mode `spaced` ou `learn`, une fois par jour civil local. Après un jour
  manqué, elle repart à 1.
- **L'empreinte d'un podcast vient de l'application.** Le kernel compare
  `ZStudyPodcast.sourceHash`, il ne la calcule pas.

## Types clés

| Type | Rôle |
|---|---|
| `ZStudyFolder` / `validatePlacement` | Dossier d'organisation multi-type et primitive pure de hiérarchie 2 niveaux. |
| `ZStudySessionConfig` / `ZStudySessionSelector` / `ZSessionCandidate` | Filtres de session persistables, sélection pure, et port neutre implémenté par les satellites. |
| `ZStudyRepository<T>` | Port CRUD offline-first générique à hook de validation métier (Template Method). [`zcrud_firestore`](./zcrud_firestore.md) en fournit des implémentations. |
| `ZFolderContentsOrder` / `applyOrder` | Ordre personnel des contenus d'un dossier, enregistré à part du dossier, et tri stable qui l'applique. |
| `ZColorPalette` / `remapColorKey` | Registre de `colorKey` borné et remap déterministe, zéro `Color` dans le domaine. |
| `ZStudyStreak` / `zAdvanceStreak` | Flamme d'assiduité et son avancement pur, sur une horloge paramétrée. |
| `aggregateDailyStudyTasks` | Tâches du jour : les cartes dues, puis les examens proches, du plus proche au plus lointain. |
| `ZCascadeRegistry` / `ZCascadeEdge` | Déclaration de ce qu'une suppression de dossier entraîne, sans chemin de stockage. |
| `ZStudyDocumentRef` / `ZStudyNoteRef` / `ZApproachingExam` | Ports neutres à implémenter sur vos entités, pour qu'un socle de présentation les nomme sans arête directe. `ZStudyDocument` implémente déjà le premier. |
| `ZStudyStructureSnapshot` / `ZStudyContextResolver` / `ZStudyContext` | Données de structure en mémoire, résolution pure, et position résolue d'une offre. |
| `ZStudyScopeFilter` / `zMatchesScopeFilter` | Filtre de portée enregistrable, et la fonction qui l'applique à un contenu : « et » entre les axes, « ou » entre les valeurs d'un axe. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_study_kernel/README.md) — installation, démarrage rapide, API complète.
- [`zcrud_study`](./zcrud_study.md) — les écrans d'étude assemblés.
- [Architecture hexagonale](../concepts/architecture-hexagonale.md) — le patron kernel/satellite.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
- [`zcrud_document`](./zcrud_document.md) — satellite qui dépend de ce kernel.
