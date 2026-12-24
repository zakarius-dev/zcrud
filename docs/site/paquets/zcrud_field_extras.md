---
title: zcrud_field_extras
description: Champs spécialisés zcrud (PIN/OTP, autocomplétion, table éditable) servis via le ZWidgetRegistry.
---

# zcrud_field_extras

## Rôle

`zcrud_field_extras` enregistre trois widgets d'édition riches — PIN/OTP,
autocomplétion et table éditable — dans le `ZWidgetRegistry` de
`zcrud_core`, sous des `kind` alignés sur `EditionFieldType`. L'enrôlement
est explicite (bootstrap), jamais un effet de bord d'import ; sans lui, ces
champs dégradent proprement plutôt que de planter.

## Quand l'utiliser

- Pour un champ PIN/OTP segmenté avec cible tactile et progression
  accessible intégrées.
- Pour une autocomplétion texte simple, sans dépendance tierce.
- Pour une petite table de textes, ligne à ligne, dans un formulaire.

## Quand ne pas l'utiliser

- Pour une grande table ou des cellules typées : toutes les lignes sont
  construites d'un coup, et une cellule modifiée devient du texte.
- Pour un besoin de « tags riches » : `EditionFieldType.tags` route vers la
  famille native du cœur, pas vers ce registre.

## Déclarer les trois champs {#declarer}

```dart
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_field_extras/zcrud_field_extras.dart';

/// À passer à `ZcrudScope(widgetRegistry: …)`, une fois au démarrage.
ZWidgetRegistry champsSpecialises() {
  final ZWidgetRegistry registre = ZWidgetRegistry();
  registerZFieldExtrasFields(registre);
  return registre;
}

const List<ZFieldSpec> champs = <ZFieldSpec>[
  ZFieldSpec(
    name: 'code',
    type: EditionFieldType.pin,
    label: 'Code',
    hintText: '6', // la longueur du code
  ),
  ZFieldSpec(
    name: 'ville',
    type: EditionFieldType.autocomplete,
    label: 'Ville',
    choices: <ZFieldChoice>[
      ZFieldChoice(value: 'lfw', label: 'Lomé'),
      ZFieldChoice(value: 'nim', label: 'Niamey'),
    ],
  ),
  ZFieldSpec(
    name: 'lignes',
    type: EditionFieldType.editableTable,
    label: 'Lignes',
  ),
];

/// Les colonnes de la table sont les clés de ses lignes.
final ZFormController form = ZFormController(
  initialValues: const <String, Object?>{
    'lignes': <Map<String, dynamic>>[
      <String, dynamic>{'Article': '', 'Quantité': ''},
    ],
  },
);
```

- **Code** : sa longueur se lit dans `hintText`, de 1 à 12, et vaut 4 sans lui.
- **Autocomplétion** : le champ écrit le texte affiché, jamais la `value` du
  choix, et accepte un texte hors de la liste.
- **Table** : une table vide n'a qu'une colonne, nommée `value`. Donnez-lui une
  première ligne pour choisir les colonnes.
- **Dans un modèle annoté**, la table est un `List<Map<String, dynamic>>` marqué
  `@ZcrudField(type: EditionFieldType.editableTable)` : le générateur la
  sérialise. Le code et l'autocomplétion sont des `String`.

## Types clés

| Type | Rôle |
|---|---|
| `registerZFieldExtrasFields` | Enrôle les trois builders dans un `ZWidgetRegistry`. |
| `ZPinFieldWidget` | Champ PIN/OTP segmenté. |
| `ZAutocompleteFieldWidget` | Champ texte auto-complété natif Flutter. |
| `ZEditableTableFieldWidget` | Table éditable : une colonne par clé, ajout et suppression de lignes. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_field_extras/README.md) — installation, démarrage rapide, API complète.
- [Réactivité granulaire](../concepts/reactivite-granulaire.md) — AD-2 en pratique.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
