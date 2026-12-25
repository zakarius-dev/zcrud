---
title: zcrud_generator
description: Générateur build_runner qui lit @ZcrudModel et émet (dé)sérialisation, ZFieldSpec[] et enregistrement.
---

# zcrud_generator

## Rôle

`zcrud_generator` est le générateur `build_runner` du moteur codegen zcrud.
Il lit **statiquement** les modèles annotés `@ZcrudModel`/`@ZcrudField`
(`zcrud_annotations`) — jamais `reflectable`, jamais d'exécution — et émet
dans le `part '<file>.g.dart'` la (dé)sérialisation défensive, le
`ZFieldSpec[]` du schéma et l'enregistrement au `ZcrudRegistry`. Le modèle
annoté reste la source unique de vérité (invariant
[AD-3](../concepts/invariants.md#ad-3)).

## Quand l'utiliser

- Dès qu'un modèle de votre application porte `@ZcrudModel` : ajoutez ce
  paquet en `dev_dependency` aux côtés de `build_runner`.
- Pour un champ date qui doit être persisté en `Timestamp` Firestore natif
  plutôt qu'en chaîne ISO-8601 (`ZPersistAs.timestamp`) : le générateur
  collecte l'artefact neutre que `zcrud_firestore` consomme.

## Quand ne pas l'utiliser

- En `dependency` (runtime) : ce paquet n'a rien à offrir hors du
  `build_runner`, et tirerait `analyzer`/`build` dans le build de
  l'application.
- Pour un modèle qui n'a pas besoin d'édition/liste générées.
- Pour les modèles des paquets zcrud : leur code généré est livré avec eux.

## Lancer la génération {#lancer}

```bash
dart run build_runner build
```

Le générateur demande `analyzer` 13.3 ou 14, `build` 4.0.11 à 5 et `source_gen` 4.2.4
au moins. Si un autre générateur du projet impose un `analyzer` plus ancien,
`pub get` échoue : montez-le en même temps.

Le [démarrage rapide](../demarrage-rapide.md#generer-le-code) donne le réglage de
l'analyseur pour les fichiers générés.

## Ce qui est généré {#genere}

Pour une classe `Atelier` :

| Nom | Contenu |
|---|---|
| `_$AtelierFromMap` | Lecture d'une map. Une valeur absente ou illisible prend le `defaultValue` de l'annotation, sinon `null`, sinon une valeur neutre. |
| `AtelierZcrud` | Extension : `toMap()` et `copyWith()`. |
| `_$AtelierZcrud` | Mixin aux mêmes membres, pour une classe dont le parent déclare déjà `toMap()` ou `copyWith()`. |
| `$AtelierFieldSpecs` | Schéma des champs, pour le formulaire et la liste. |
| `$AtelierPersistedKeys` | Toutes les clés que `toMap()` peut écrire. |
| `$AtelierTimestampFields` | Clés des dates marquées `ZPersistAs.timestamp`. |
| `registerAtelier` | Enregistrement au `ZcrudRegistry`. |

`==` et `hashCode` ne sont pas générés. Écrivez-les si vous comparez des entités : la
[synchronisation hors-ligne](../concepts/offline-first.md) en a besoin.

## Types acceptés {#types}

| Type Dart | Type de champ déduit | Écrit par `toMap()` |
|---|---|---|
| `String` | `text` | texte |
| `int`, `double`, `num` | `integer`, `float`, `number` | nombre |
| `bool` | `boolean` | booléen |
| enum | `select` | nom de la constante |
| `DateTime` | `dateTime` | texte ISO-8601 |
| `ZDateRange` | `dateRange` | map |
| classe `@ZcrudModel` | `subItems` | map |
| `Map<K, V>` | `dynamicItem` | map |
| `List<T>` | celui de `T`, avec `multiple` | liste |

Les autres types ne passent pas : `Set`, `Duration`, `Uri`, `dynamic`, une liste de
listes. Les clés d'une `Map` sont des `String` ou un enum.

Les éléments d'une liste se lisent et s'écrivent comme le champ simple du même type :
une `List<double>` accepte un entier, une `List<DateTime>` est écrite en textes
ISO-8601 et relue. Un élément illisible est écarté sans faire lever la lecture. Dans
une `List<T?>`, un `null` enregistré reste à sa place ; seule `List<Map<K, V>?>` est
refusée.

Trois cas demandent une précision :

- **Liste de nombres ou de dates.** Le formulaire n'a pas de saisie multiple pour ces
  types : écartez un tel champ des champs édités, ou saisissez-le avec votre propre
  champ.
- **Un seul sous-modèle.** `subItems` édite une liste. Pour un champ
  `Intervenant?`, ajoutez `type: EditionFieldType.dynamicItem`.
- **Liste de maps.** `dynamicItem` édite une seule map. Pour un champ
  `List<Map<String, dynamic>>`, ajoutez `type: EditionFieldType.subItems`, ou
  `editableTable` avec [`zcrud_field_extras`](./zcrud_field_extras.md).

## Compléter le schéma {#completer-le-schema}

`$AtelierFieldSpecs` est une liste `const` que vous recopiez pour l'adapter. C'est
nécessaire dès qu'un modèle en contient un autre : le générateur n'attache pas le
sous-schéma, et le sous-formulaire resterait vide.

```dart
import 'package:zcrud_annotations/zcrud_annotations.dart';
import 'package:zcrud_core/domain.dart';

part 'atelier.g.dart';

@ZcrudModel()
class Intervenant {
  const Intervenant({this.nom = ''});

  factory Intervenant.fromMap(Map<String, dynamic> map) =>
      _$IntervenantFromMap(map);

  @ZcrudField(label: 'Nom')
  final String nom;
}

@ZcrudModel()
class Atelier extends ZEntity {
  const Atelier({this.id, this.intervenants = const <Intervenant>[]});

  factory Atelier.fromMap(Map<String, dynamic> map) => _$AtelierFromMap(map);

  @override
  @ZcrudId()
  final String? id;

  @ZcrudField(label: 'Intervenants')
  final List<Intervenant> intervenants;
}

/// Les champs du formulaire, sans l'identifiant.
final List<ZFieldSpec> champsAtelier = <ZFieldSpec>[
  for (final champ in $AtelierFieldSpecs)
    if (champ.name == 'intervenants')
      champ.copyWith(
        config: const ZSubListConfig(itemFields: $IntervenantFieldSpecs),
      )
    else if (!champ.isId)
      champ,
];
```

Passez cette liste à `DynamicEdition(fields: …)` ou à `ZCrudScreen(formFields: …)`.

- **L'identifiant est dans le schéma.** Le formulaire déduit par `ZCrudScreen` et les
  colonnes de liste l'écartent. `DynamicEdition` l'affiche : retirez-le, comme
  ci-dessus.
- **Valeur par défaut d'un enum.** Dans l'annotation, `defaultValue` prend la
  constante, que le `select` ne retrouve pas parmi ses options textuelles. Posez
  plutôt `copyWith(defaultValue: 'prevue')`.

## Quand le build échoue {#echecs}

Le message nomme la classe et le champ. Les causes courantes :

- la classe n'a pas de `fromMap` ;
- un champ sans annotation a un type non pris en charge : annotez-le, ou marquez-le
  `@ZcrudIgnore()` ;
- deux champs donnent la même clé : renommez-en un avec `@ZcrudField(name: …)` ;
- un champ annoté dans une classe parente manque au constructeur ;
- la classe hérite d'un `toMap()` : ajoutez `with _$AtelierZcrud` ;
- un enum déclare son propre membre `name` : renommez ce membre.

## Types clés

| Type | Rôle |
|---|---|
| `zcrudModelBuilder` | Fabrique de `Builder` référencée par `build.yaml` — point d'entrée `build_runner`. Vit dans `package:zcrud_generator/builder.dart`. |
| `ZGeneratorApi` | Marqueur de version de l'API publique du paquet. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_generator/README.md) — installation, contrat `fromMap`, API complète.
- [`zcrud_annotations`](./zcrud_annotations.md) — les annotations lues par ce générateur.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
