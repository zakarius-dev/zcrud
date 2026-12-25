---
title: zcrud_firestore
description: Adaptateurs Firestore et Hive offline-first pour les ports neutres du cœur zcrud.
---

# zcrud_firestore

## Rôle

`zcrud_firestore` implémente les ports du cœur (`ZRepository<T>`,
`ZLocalStore<T>`, `ZRemoteStore<T>`) contre Firestore et Hive. Vous lui donnez
une instance `FirebaseFirestore` ; ses méthodes ne rendent ensuite que des
`ZResult<…>` et des `Stream<List<T>>`, sans aucun type de ces deux
bibliothèques (invariant [AD-5](../concepts/invariants.md#ad-5)). Il fournit
l'adaptateur Firestore, les deux stores offline-first, les dépôts composites à
merge Last-Write-Wins (invariant [AD-9](../concepts/invariants.md#ad-9)), un
résolveur de chemins bi-topologie, un exécuteur de cascade borné, et des
utilitaires de migration de corpus legacy.

## Quand l'utiliser

- Persistance d'entités `zcrud` sur Firestore, avec ou sans cache Hive
  offline-first.
- Intégration d'une collection Firestore préexistante gérée par une
  application legacy : `ZDeletionSemantics.absentMeansAlive` lève la
  précondition de backfill sur le drapeau `is_deleted`.
- Suppression en cascade d'un dossier et de sa descendance, bornée et
  observable (`ZFirestoreCascadeBatcher`).

## Quand ne pas l'utiliser

- Backend ni Firestore ni Hive : implémentez directement les ports
  `ZRepository<T>`/`ZLocalStore<T>`/`ZRemoteStore<T>` de `zcrud_core` pour
  votre backend.
- Recherche plein texte ou accent-insensible **sur un gros parc** : Firestore
  n'a ni `LIKE`, ni index plein-texte, ni pliage diacritique. Les trois dépôts
  de ce paquet le **déclarent** en appliquant le mixin `ZDelegatesSearch` de
  `zcrud_core` — la barre de recherche d'un listing du socle n'est donc pas
  inerte : `ZListController` bascule sur son propre moteur (terme, portée de
  colonnes, pliage, tri) le temps d'une recherche active. Avec
  `FirebaseZRepositoryImpl`, le prix est une **lecture non paginée** de la
  collection à chaque terme saisi, raisonnable jusqu'à quelques milliers de
  lignes seulement. Au-delà, la voie honnête reste un champ de recherche
  **normalisé pré-calculé** côté application, interrogeable par égalité ou par
  préfixe : le dépôt sert alors la recherche et n'applique pas le mixin.

## Brancher un dépôt {#brancher}

Déclarez `firebase_core` 5.3 et `cloud_firestore` 7.3, et montez les autres
paquets Firebase de l'application avec eux. Firebase demande Android `minSdk` 24,
iOS 15 et macOS 11. Pour le store local, appelez `Hive.initFlutter()`
(`hive_flutter`) au démarrage.

L'exemple assemble un dépôt offline-first pour un compte : un store Hive local,
et sa copie Firestore.

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_firestore/zcrud_firestore.dart';

class Note extends ZEntity {
  const Note({this.id, required this.titre});

  factory Note.fromMap(Map<String, dynamic> map) => Note(
        id: map['id'] as String?,
        titre: map['titre'] as String? ?? '',
      );

  @override
  final String? id;
  final String titre;

  Map<String, dynamic> toMap() => <String, dynamic>{'id': id, 'titre': titre};

  @override
  bool operator ==(Object other) =>
      other is Note && other.id == id && other.titre == titre;

  @override
  int get hashCode => Object.hash(id, titre);
}

Future<ZOfflineFirstRepository<Note>> depotDuCompte(String uid) async {
  final local = await HiveZLocalStore.openBox<Note>(
    kind: 'note',
    scope: uid, // une box par compte
    fromMap: Note.fromMap,
    toMap: (note) => note.toMap(),
  );
  final distant = FirebaseZRepositoryImpl<Note>(
    firestore: FirebaseFirestore.instance,
    collectionPath: 'users/$uid/notes',
    kind: 'note',
    fromMap: Note.fromMap,
    toMap: (note) => note.toMap(),
  );
  return ZOfflineFirstRepository<Note>(
    local: local,
    remote: FirestoreZRemoteStore<Note>(repository: distant),
    logger: (message, {error, stackTrace}) => print('$message $error'),
  );
}
```

Sans cache local, `FirebaseZRepositoryImpl` s'emploie seul. Pour un modèle
`@ZcrudModel`, sa fabrique `fromRegistry` lit `fromMap` et `toMap` dans le
registre.

### Avec un store local

- **Un store par compte.** Sans `scope`, tous les comptes de l'appareil partagent
  la même box. Quand le compte n'est pas encore connu, ou change en cours de
  route, prenez [`ZDeferredScopedLocalStore`](../concepts/offline-first.md#un-store-par-compte).
- **La requête n'est pas appliquée.** Les deux dépôts offline-first rendent tout
  le contenu local visible : ni filtre, ni tri, ni page, ni portée de
  suppression. Sur un `ZCrudScreen`, déclarez
  `ZListQueryPolicy(paginationMode: ZListPaginationMode.inMemory)` : le socle
  applique alors lui-même filtres, tri et pages. Déclarez aussi
  `trash: ZTrashMode.none` : la corbeille montrerait les éléments vivants.
- **Un échec distant ne rend pas d'erreur.** L'écriture réussit dès que le store
  local a écrit, et `sync()` rend `Right(unit)` même si Firestore refuse l'accès.
  Seul `logger` le signale : branchez-le.
- **Une écriture non parvenue repart.** `HiveZLocalStore` retient les écritures
  que le serveur n'a pas confirmées. À chaque fusion (écoute temps réel ou
  `sync()`), `ZOfflineFirstBoxRepository` renvoie celles qui sont strictement plus
  récentes que leur document, suppressions comprises, ainsi que les entrées
  vivantes absentes du distant. Il n'envoie rien d'après le cache de Firestore. Un
  envoi refusé est retenté à chaque `sync()`. N'ajoutez pas de renvoi manuel.
- **Les entrées écrites avant la 4.1.0 ne sont pas retenues.** Celles qui existent
  déjà côté distant ne repartent pas. Pour en envoyer une, réenregistrez-la.
- **Votre propre store local** doit implémenter `ZUnsentWritesStore` pour que ses
  modifications et suppressions repartent. Sans elle, seules les entrées absentes
  du distant sont envoyées.
- **Tenez `updated_at` partout.** Une application qui écrit dans la même collection
  doit dater ses écritures, sans quoi une écriture en attente sur l'appareil peut
  les remplacer. `ZOfflineFirstBoxRepository` ne réécrit jamais un document sans
  `updated_at` lisible ; `ZOfflineFirstRepository`, lui, le tient pour le plus
  ancien.
- **Comparez les entités par valeur.** Écrivez `==` et `hashCode`, comme
  ci-dessus : le code généré ne les fournit pas. Sans eux, chaque `sync()` de
  `ZOfflineFirstRepository` renvoie tout le contenu local vers Firestore.
- **Libérer un dépôt ferme son store.** Pour servir plusieurs dépôts avec le même
  store, donnez à chacun un `ZNonOwningLocalStore(store)`, puis fermez le store
  vous-même, une fois.

### Avec Firestore

- **Première émission.** `watch` et `watchAll` rendent d'abord l'état courant, à
  chaque abonné, liste vide comprise. Un accès refusé est une erreur du flux :
  prévoyez un `onError`. Les stores locaux suivent la même règle.
- **Collection existante.** Par défaut (`ZDeletionSemantics.strict`), un document
  sans `is_deleted` n'est jamais lu. Avec `absentMeansAlive`, il est vivant ; le
  tri des documents supprimés se fait alors dans l'application, `count()` compris.
  Dans les deux cas, chaque document doit porter un champ `id` : une lecture
  triée ou paginée ordonne aussi sur ce champ, et Firestore écarte les documents
  qui ne l'ont pas.
- **Écrire une partie d'un document.** `save` remplace le document entier.
  `saveMerging` conserve les champs que l'entité ne porte pas ; ajoutez
  `omitNullFields: true`, sans quoi un champ `null` efface la valeur distante.
  Les deux rendent vivant un document supprimé.
- **`collectionId` de `save`** est un chemin de collection qui remplace celui du
  dépôt. N'y passez pas l'identifiant soumis à `ZAcl` : le document partirait dans
  une collection que rien ne lit.
- **Dates.** Elles sont écrites en ISO-8601. `timestampFields:
  $NoteTimestampFields`, produit par
  [`zcrud_generator`](./zcrud_generator.md), écrit les champs choisis en
  `Timestamp`, élément par élément pour une liste de dates. À la lecture, les deux
  formes arrivent en ISO-8601 à `fromMap`.
- **Filtres.** `ZFilterOp.contains` cherche un élément dans un champ liste, pas
  un morceau de texte. Un filtre combiné à un tri exige un index composite, à
  déclarer dans votre projet Firebase.
- **Document illisible.** Il est écarté et signalé à `logger` ; les autres sont
  rendus.

## Types clés

| Type | Rôle |
|---|---|
| `FirebaseZRepositoryImpl<T>` | Adaptateur Firestore concret de `ZRepository<T>`. |
| `ZDeletionSemantics` | Sémantique de lecture du drapeau `is_deleted` (`strict` / `absentMeansAlive`). |
| `HiveZLocalStore<T>` / `FirestoreZRemoteStore<T>` | Stores offline-first local et distant. |
| `ZDeferredScopedLocalStore<T>` | Store local ouvert au premier usage, pour le compte courant. |
| `ZUnsentWritesStore` | Capacité facultative d'un store local : les écritures que le serveur n'a pas confirmées. |
| `ZNonOwningLocalStore<T>` / `ZFolderScopedLocalStore<T>` | Vues d'un store partagé, sans droit de le fermer : entière, ou limitée à un dossier. |
| `ZOfflineFirstRepository<T>` / `ZOfflineFirstBoxRepository<T>` | Dépôts composites à merge Last-Write-Wins ; le second écoute Firestore en temps réel et résout ses chemins. |
| `buildUserScopedStudyRepository` / `buildFolderScopedStudyRepository` | Fabriques du second : collection à la racine, ou sous un dossier. |
| `buildStudyStructureRepositories` | Les 23 dépôts Firestore de la structure d'étude ; vous ne donnez que le nom des collections. |
| `assembleZStudySyncOrchestrator` | `ZSyncOrchestrator` branché sur votre liste de dépôts. |
| `ZFirestorePathResolver` | Résolveur de chemins bi-topologie (plate / imbriquée / globale), entrée neutre → `String`. |
| `ZFirestoreCascadeBatcher` | Exécuteur borné (≤ 450 écritures/lot) de la cascade de suppression. |
| `ZFirestoreAppFileResolver` | Retrouve les fichiers d'un champ à partir de leurs identifiants. |
| `ZLegacyStudyMigrator` / `ZStudyLegacyCodec` | Calculent la forme canonique d'un corpus existant, sans rien écrire. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_firestore/README.md) — installation, démarrage rapide, sémantiques de suppression détaillées, API complète.
- [Offline-first](../concepts/offline-first.md) — le merge, la synchronisation et les stores par compte.
- [`zcrud_chat_firestore`](./zcrud_chat_firestore.md) — l'autre paquet lié à Firestore, pour le routage du chat.
- `zcrud_core` — les ports neutres implémentés par ce paquet.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
