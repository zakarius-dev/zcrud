---
title: zcrud_annotations
description: Annotations déclaratives (@ZcrudModel, @ZcrudField, @ZcrudId, @ZcrudIgnore) consommées par le générateur zcrud.
---

# zcrud_annotations

## Rôle

`zcrud_annotations` porte quatre annotations `const` pur-données —
`@ZcrudModel`, `@ZcrudField`, `@ZcrudId`, `@ZcrudIgnore` — et l'enum `ZPersistAs`. Aucun
comportement : `zcrud_generator` les lit **statiquement** au `build_runner`
pour émettre la (dé)sérialisation, le `ZFieldSpec[]` et l'enregistrement au
`ZcrudRegistry`. Le modèle annoté est la source unique de vérité du schéma
(invariant [AD-3](../concepts/invariants.md#ad-3)).

## Quand l'utiliser

- Pour déclarer un **modèle de domaine** qui doit piloter à la fois un
  formulaire d'édition et une colonne de liste, depuis une seule définition.
- Pour marquer un champ date comme persisté en `Timestamp` Firestore natif
  plutôt qu'en chaîne ISO-8601 (`@ZcrudField(persistAs: ZPersistAs.timestamp)`).
- Pour exclure explicitement un champ de la persistance générée
  (`@ZcrudIgnore()`) : un champ non annoté dont le type n'est pas sérialisable
  est refusé au build plutôt que perdu en silence — le marqueur assume
  l'exclusion, au point de déclaration.

## Quand ne pas l'utiliser

- Seul, sans `zcrud_generator` en `dev_dependency` : les annotations n'ont
  aucun effet runtime, elles ne sont lues qu'au moment du codegen.
- Pour un modèle qui n'a pas besoin d'édition/liste générées — un modèle de
  transport interne peut rester un simple `@JsonSerializable`.

## Annoter un modèle {#annoter}

Le [démarrage rapide](../demarrage-rapide.md#annoter-un-modele) montre le parcours
complet. Cet exemple ajoute un enum, une date et un champ exclu.

```dart
import 'package:zcrud_annotations/zcrud_annotations.dart';
import 'package:zcrud_core/domain.dart';

part 'seance.g.dart';

enum EtatSeance { prevue, terminee }

@ZcrudModel(kind: 'seance')
class Seance extends ZEntity {
  const Seance({
    this.id,
    required this.titre,
    this.etat = EtatSeance.prevue,
    this.debut,
    this.chrono,
  });

  factory Seance.fromMap(Map<String, dynamic> map) => _$SeanceFromMap(map);

  @override
  @ZcrudId()
  final String? id;

  @ZcrudField(
    label: 'Titre',
    searchable: true,
    validators: <ZValidatorSpec>[ZValidatorSpec.required()],
  )
  final String titre;

  @ZcrudField(
    label: 'État',
    choices: <ZFieldChoice>[
      ZFieldChoice(value: 'prevue', label: 'Prévue'),
      ZFieldChoice(value: 'terminee', label: 'Terminée'),
    ],
  )
  final EtatSeance etat;

  @ZcrudField(label: 'Début', persistAs: ZPersistAs.timestamp)
  final DateTime? debut;

  @ZcrudIgnore()
  final Stopwatch? chrono;
}
```

- **`ZEntity`.** Les dépôts de zcrud n'acceptent que des classes qui l'étendent.
  Un modèle réservé au formulaire peut s'en passer.
- **`fromMap` est obligatoire**, en `factory` ou en méthode statique. Une classe
  `ZExtensible` ne peut pas se contenter de l'écriture ci-dessus : son `fromMap`
  remplit aussi `extra`, et son `toMap()` le réécrit (invariant
  [AD-4](../concepts/invariants.md#ad-4)).
- **Un champ sans annotation n'est pas enregistré.** Si son type est pris en
  charge, rien ne vous le signale. Sinon, le build échoue jusqu'à ce que vous
  l'annotiez ou l'excluiez.
- **Un enum demande ses options.** Il devient un `select` vide : listez-les dans
  `choices`, avec le nom de la constante comme valeur. C'est ce nom que `toMap()`
  écrit.
- **Clés enregistrées.** Elles passent en `snake_case`. Changez la règle de la
  classe avec `@ZcrudModel(fieldRename: …)` (`none`, `snake`, `kebab`, `pascal`),
  ou une seule clé avec `@ZcrudField(name: …)`.
- **Dates.** `toMap()` les écrit toujours en texte ISO-8601. `persistAs` ne fait
  que noter la clé : passez `timestampFields: $SeanceTimestampFields` au dépôt
  Firestore pour qu'il écrive un `Timestamp`.
- **Ce que l'annotation ne porte pas.** Tout ce qui demande une fonction
  (`derivedFrom`, `choicesResolver`), ainsi que `fieldSize`, `readLayout` et
  `widgetKind`. [Complétez le schéma généré](./zcrud_generator.md#completer-le-schema).

## Types clés

| Type | Rôle |
|---|---|
| `ZcrudModel` | Annotation de classe : modèle sérialisable et enregistrable, porte le contrat `fromMap` obligatoire. |
| `ZcrudField` | Annotation de champ : projette chaque paramètre dans le `ZFieldSpec` correspondant. |
| `ZcrudId` | Marqueur du champ identifiant (`id`) d'un modèle. |
| `ZcrudIgnore` | Marqueur d'exclusion : le champ n'est pas écrit par le codegen (canal manuel, collaborateur d'exécution, valeur dérivée). |
| `ZPersistAs` | Hint de format de persistance d'un champ date (`iso8601` / `timestamp`). |
| `ZFieldRename` | Règle de renommage des clés d'un modèle ; vient de `zcrud_core`, ré-exportée ici. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_annotations/README.md) — installation, démarrage rapide, API complète.
- [`zcrud_generator`](./zcrud_generator.md) — le générateur qui lit ces annotations.
- [Concept : ZFieldSpec](../concepts/zfieldspec.md) — le schéma que ces annotations décrivent.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
