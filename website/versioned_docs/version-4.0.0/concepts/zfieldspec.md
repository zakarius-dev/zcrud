---
title: "Concept : ZFieldSpec"
description: L'anatomie du schéma déclaratif qui pilote à la fois le formulaire et la liste — familles, configuration, sous-schémas.
sidebar_position: 2
---

# ZFieldSpec

`ZFieldSpec` est le concept central de zcrud : **un** schéma de champs, projeté depuis
votre modèle annoté, pilote à la fois le formulaire d'édition (`DynamicEdition`) et la
colonne de liste (`DynamicList`) — sans duplication. Cette page décrit son anatomie, le
trajet modèle → spec → widget, et les deux façons dont un `ZFieldSpec` porte plus qu'un
type de champ nu : la configuration par famille et les sous-schémas.

## Anatomie d'un `ZFieldSpec` {#anatomie}

`ZFieldSpec` (`zcrud_core`, couche `domain/`) est une classe **pur-données `const`** :
aucun widget, aucune dépendance Flutter. Elle ne fait que **porter la donnée** ;
l'interprétation (type → widget, validateurs → `FormBuilderValidators`, condition →
visibilité) appartient à la couche présentation.

Le schéma que produit le générateur ne contient que des constantes, lues dans vos
annotations. Deux membres portent une **fonction** de l'hôte, `derivedFrom` et
`choicesResolver`. Le générateur ne les émet pas : posez-les par `copyWith`. L'égalité de
valeur (`==`/`hashCode`) les ignore.

| Champ | Rôle |
|---|---|
| `name` | Clé persistée du champ (snake_case par défaut, invariant [AD-3](invariants.md#ad-3)). Un nom **pointé** (`adresse.ville`) désigne un champ imbriqué : `ZCrudScreen` aplatit puis regroupe la donnée ; ailleurs, appelez `zFlattenPaths` et `zRegroupPaths`. |
| `type` | `EditionFieldType` — fourni par `@ZcrudField.type` ou **inféré** du type Dart statique. |
| `label` | Libellé d'affichage (clé l10n ou littéral, résolu côté UI). |
| `validators` | `List<ZValidatorSpec>` déclaratifs, composés en validateurs exécutables. |
| `config` | Configuration spécialisée par type (`ZFieldConfig` — voir plus bas). |
| `choices` | `List<ZFieldChoice>` — options statiques pour `select`/`radio`/`checkbox`/`rowChips`. |
| `condition` | `ZCondition?` — visibilité conditionnelle **déclarative**, jamais une fonction. |
| `searchable` | Participation du champ à la recherche/filtre de la liste. |
| `defaultValue` | Valeur appliquée par `fromMap` si la clé est absente — **et amorcée par le moteur d'édition** sur toute tranche que les valeurs initiales n'ont pas fournie. |
| `readOnly` / `showIfNull` | Champ non éditable / visible même vide en mode lecture global. La lecture seule peut aussi être **dérivée** ; le statique prime toujours. |
| `multiple` | Multi-valeur (`List<…>` ou `@ZcrudField(multiple: true)`). |
| `isId` | `true` si le champ porte `@ZcrudId`. |
| `leading` / `prefix` / `suffix` | Ornements (`ZFieldAdornment`) — texte, icône ou widget nommé ; décoratifs par défaut, **interactifs** dès qu'un `onTap` est posé. |
| `hintText` / `helperText` | Texte indicatif / texte d'aide sous le champ. |
| `derivedFrom` | Dérivation à partir d'autres champs — cinq cibles : valeur, options, visibilité, bornes, lecture seule. |
| `choicesResolver` | Fonction qui calcule les options au rendu à partir d'autres champs, toujours les mêmes. Prioritaire sur `choices`. |
| `widgetKind` | Nom du widget enregistré à utiliser pour **ce** champ, consulté avant celui de son type. |
| `fieldSize` | `ZFieldSize.large` rend le champ dans une carte, libellé au-dessus. |
| `readLayout` | Forme de ce champ en consultation (`ZReadFieldLayout`) ; sans effet pendant la saisie. |

Les cinq dernières lignes n'ont pas d'équivalent dans `@ZcrudField` : posez-les par
`copyWith` sur le schéma généré.

`isRequired` (accesseur calculé) est vrai dès que `validators` contient un
`ZValidatorKind.required` — c'est lui qui alimente l'astérisque « requis » du libellé,
sans dépendance Flutter dans le domaine.

Un validateur de **forme** (`minLength`, `email`, `pattern`, `min`…) laisse passer un champ
vide : ajoutez `required` pour exiger une valeur. `requiredIf` ne l'exige que lorsque sa
condition tient, et ne pose pas l'astérisque. `address` et `percentage` ne contrôlent rien
sans `enforceFormat: true` ou `enforceRange: true`.

## Une condition, en données {#condition-en-donnees}

`ZCondition` illustre la discipline générale : `ZFieldSpec.condition` n'est pas une
fonction qui rend un booléen, c'est une **structure** comparable et composable —
`equals`/`notEquals`/`truthy`/`isEmpty`/`contains`/`lengthGte`/`and`/`or`/`not`, etc. :

```dart
import 'package:zcrud_core/edition.dart';

const condition = ZCondition.equals('status', 'published');
```

Une condition lit par défaut la valeur **courante** du champ. Son paramètre `source` change
l'origine : `ZValueSource.persisted` lit la valeur d'origine du champ, et
`ZValueSource.context` une clé que l'écran fournit par
`DynamicEdition(conditionContext: …)` — absente, elle vaut `null`. Donnez la même table à
`ZEditionSubmitController(conditionContext: …)` : sans elle, un champ que ce contexte
affiche n'est pas validé à l'enregistrement.

L'**évaluation** contre l'état du formulaire vit dans `DynamicEdition`, abonnée
uniquement aux champs référencés par la condition — jamais un canal global. C'est parce
qu'elle est une donnée que le générateur peut lire la condition dans l'annotation
(`ConstantReader`, invariant [AD-3](invariants.md#ad-3)).

## Du modèle au widget : le trajet complet {#du-modele-au-widget}

```
@ZcrudModel / @ZcrudField     (authoring, zcrud_annotations)
        │  générateur zcrud_generator (ConstantReader, jamais reflectable)
        ▼
$XxxFieldSpecs : List<ZFieldSpec>   (runtime, pur-données)
        │
        ├─► DynamicEdition(fields: $XxxFieldSpecs)   → familyOf(type) → widget de champ
        └─► DynamicList(fields: $XxxFieldSpecs)      → deriveColumns  → colonne de liste
```

`@ZcrudField.type` est optionnel : quand il est omis, le générateur **infère**
`EditionFieldType` depuis le type Dart statique du champ :

| Type Dart | `EditionFieldType` inféré |
|---|---|
| `String` | `text` |
| `int` | `integer` |
| `double` | `float` |
| `num` | `number` |
| `bool` | `boolean` |
| `DateTime` | `dateTime` |
| `ZDateRange` | `dateRange` |
| `enum` | `select` |
| `Map<K, V>` | `dynamicItem` |
| classe annotée `@ZcrudModel` | `subItems` (voir [Sous-schémas](#sous-schemas)) |
| `List<T>` | le type inféré de `T`, avec `multiple: true` |

Un type Dart non couvert par cette table fait échouer la génération **explicitement**,
jamais par un cast silencieux — cohérent avec la désérialisation défensive de l'invariant
[AD-10](invariants.md#ad-10), qui protège le runtime, pas la génération.

Le `type` déclaré dans l'annotation prime sur l'inférence. Trois types Dart demandent une
déclaration de plus :

- `List<String>` devient un champ `text`, qui affiche la liste brute. Déclarez
  `EditionFieldType.tags`, ou `EditionFieldType.select` avec des `choices`.
- `List<Map<String, dynamic>>` devient `dynamicItem`, qui n'édite qu'un seul objet. Déclarez
  `EditionFieldType.subItems`.
- Un `enum` devient un `select` **sans options**. Déclarez `choices`, avec pour valeur le
  `name` de chaque constante : c'est ce qu'écrit `toMap`.

## Familles de champs {#familles-de-champs}

`EditionFieldType` est le catalogue **canonique** — plus de quarante valeurs, de `text` à
`custom`. Pour piloter le rendu, `familyOf(EditionFieldType) → EditionFamily` les
classe en un nombre réduit de familles de rendu, via un `switch` exhaustif **sans
clause `default`** : ajouter un `EditionFieldType` sans le classer casse la compilation
plutôt que de retomber silencieusement dans un repli.

| `EditionFamily` | Types couverts | Rôle |
|---|---|---|
| `text` | `text`, `multiline`, `password` | Champ texte, `TextEditingController` stable. |
| `number` | `number`, `integer`, `float` | Champ numérique typé, contrôleur stable. |
| `date` | `dateTime`, `time` | Déclencheur de picker, valeur ISO-8601. |
| `dateRange` | `dateRange` | Déclencheur de picker de **plage**, valeur `ZDateRange`. |
| `boolean` | `boolean` | Interrupteur (`Switch`) avec état sémantique. Un widget enregistré sous `boolean` est servi d'abord. |
| `select` | `select`, `radio`, `checkbox` | Options depuis `ZFieldSpec.choices`. |
| `relation` | `relation` | Sélecteur d'entité liée, source injectable au runtime. |
| `tags` | `tags` | Saisie multi-valeur à puces (`List<String>`). |
| `rowChips` | `rowChips` | Rangée de puces depuis `choices`, à choix simple ou `multiple`. |
| `rating` | `rating` | Note en étoiles/segments. |
| `slider` | `slider` | Curseur borné. |
| `color` | `color` | Sélecteur de couleur (`int` ARGB, ou `List<int>` avec `ZColorConfig.multiple`). |
| `subList` | `subItems` | Mini-CRUD imbriqué — voir [Sous-schémas](#sous-schemas). |
| `dynamicItem` | `dynamicItem` | Sous-formulaire dynamique à cardinalité ≤ 1. |
| `signature` | `signature` | Capture gestuelle, valeur en tranche. |
| `freeWidget` | `widget` | Widget libre fourni par l'hôte via un registre injecté. |
| `registryOrFallback` | `markdown`, `richText`, `location`, `geoArea`, `phoneNumber`, `country`, `pin`, `custom`, … | Type **nommé** au cœur ; widget servi par un satellite (`zcrud_markdown`, `zcrud_geo`, `zcrud_intl`…) via un registre injecté — repli contrôlé si non enregistré. Aucun paquet ne sert `icon` : enregistrez le vôtre. |
| `file` | `file`, `image`, `document` | Champ fichier, seams picker/stockage injectés. |
| `hidden` | `hidden` | Valeur conservée, aucun rendu. |
| `unsupported` | `stepper` | Repli contrôlé (`ZUnsupportedFieldWidget`) — jamais une exception. Un assistant se monte avec `ZStepperEdition`, pas avec un champ ([recette](../guides/cookbook.md#stepper)). |

Cette classification explique pourquoi zcrud reste modulaire par construction :
`registryOrFallback` **nomme** un type au cœur (`markdown`, `phoneNumber`, `geoArea`…)
sans jamais y importer le paquet qui le rend — invariant
[AD-1](invariants.md#ad-1). Tant que l'hôte n'enregistre pas le widget de
`zcrud_markdown`, un champ `markdown` dégrade proprement en repli plutôt que de tirer
Quill.

## Configuration par famille {#configuration-par-famille}

`ZFieldSpec.config` accueille une sous-classe de `ZFieldConfig` — base `abstract`
`const`, point d'extension de l'invariant [AD-4](invariants.md#ad-4) : jamais `sealed`,
pour qu'un satellite ou une app hôte ajoute sa propre config sans forker le cœur. Les
configurations triviales, pur-cœur, vivent directement dans `zcrud_core` :

| Config | Champ ciblé | Porte |
|---|---|---|
| `ZTextConfig` | `text`/`multiline`/`password` | Lignes min/max, indice de clavier neutre **honoré** (table fermée, repli sur le rendu), capitalisation — `lowercase` compris —, transformation de saisie injectable. |
| `ZNumberConfig` | `number`/`integer`/`float` | Bornes lues dans **un autre champ**, revalidées quand ce champ change ; formatage monnaie/pourcentage. Une borne fixe se déclare par `ZValidatorSpec.min`/`max`. |
| `ZDateConfig` | `dateTime`/`time`/`dateRange` | Bornes **du sélecteur** (ISO-8601 ou clé d'un autre champ), mode de sélection, nombre de jours min/max d'une plage. |
| `ZColorConfig` | `color` | Canal alpha, palette, couleurs récentes, variante `.multiple`. |
| `ZSliderConfig` | `slider` | Bornes `min`/`max` (défaut `0..100`), `divisions`. |
| `ZRatingConfig` | `rating` | Note maximale (`max`, défaut `5`). |
| `ZBooleanConfig` | `boolean` | Forme (interrupteur ou pilule), encadré, libellés d'état — repris par la liste. |
| `ZSelectConfig` | `select`/`radio`/`checkbox` | Recherche modale, seuil de bascule en modal, options lues dans un autre champ ou dans une source enregistrée (`rowChips` lit aussi ces options). |
| `ZRelationConfig` | `relation` | Clé de source dynamique résolue au runtime (`ZRelationSourceRegistry`), filtres cross-champ, clé du [CRUD inline](../paquets/zcrud_core.md#relation-crud) de l'entité liée. |
| `FileFieldConfig` | `file`/`image`/`document` | Sources proposées et nombre de fichiers. Extensions, types MIME et taille maximale vont au `ZFilePicker` de l'hôte, qui les applique. |
| `ZSubListConfig` | `subItems`/`dynamicItem` | Le **sous-schéma** de l'item — voir ci-dessous. |

Une config est `const` au même titre que `ZFieldSpec`, et un champ n'en porte qu'une. Celles
d'un satellite vivent chez lui : `ZGeoFieldConfig` dans `zcrud_geo`, `ZIntlFieldConfig` dans
`zcrud_intl`.

```dart
import 'package:zcrud_core/edition.dart';

const config = ZTextConfig(maxLines: 4, capitalization: ZTextCapitalization.sentences);
```

Une même règle n'a pas à être répétée champ par champ : `ZcrudScope(defaultTextConfig: …)`
pose une `ZTextConfig` **par défaut** pour tout champ texte qui ne déclare aucune config.
La précédence joue **en bloc** — une config déclarée par le champ l'emporte entièrement,
jamais membre à membre.

## Ce que la déclaration décide au-delà du type {#au-dela-du-type}

Une `ZFieldSpec` ne choisit pas seulement un widget. Six familles de comportements en
découlent ; le contrat détaillé de chacune vit sur la
[fiche de `zcrud_core`](../paquets/zcrud_core.md).

**Les dérivations.** `derivedFrom` (`ZDerivation`) observe une liste de champs **sources**
et pilote cinq cibles du champ porteur : `value`, `options`, `visible`, `bounds` et
`readOnly`. L'abonnement est ciblé sur les tranches sources, jamais global. Deux règles de
composition à connaître : la visibilité dérivée se compose **en ET** avec
`ZFieldSpec.condition`, et la lecture seule dérivée ne rend jamais éditable un champ
déclaré `readOnly: true`. Un cycle de dérivation reste **exprimable** — il se détecte par
la fonction pure `zDerivationCycles(fields)`, appelable avant même que le formulaire soit
monté.

`overwrite` est obligatoire, et ne concerne que `value` : `always` remplace la saisie,
`ifPristine` ne touche pas un champ déjà modifié par l'utilisateur. `value` n'est recalculée
qu'au **changement** d'une source, pour ne pas écraser une donnée chargée ; les quatre autres
cibles le sont dès l'ouverture. Rendez `zUnchanged` pour laisser la valeur en place :

```dart
import 'package:zcrud_core/edition.dart';

List<ZFieldSpec> avecDevise(List<ZFieldSpec> champs) => <ZFieldSpec>[
      for (final champ in champs)
        champ.name == 'devise'
            ? champ.copyWith(
                derivedFrom: ZDerivation(
                  sources: const <String>['pays'],
                  overwrite: ZDerivationOverwrite.ifPristine,
                  value: (v) async => v['pays'] == 'TG' ? 'XOF' : zUnchanged,
                ),
              )
            : champ,
    ];
```

`bounds` publie des bornes, elle ne valide rien seule. Branchez-les sur le champ par
`ZValidatorSpec.minKey(ZDerivationChannels.minKey('montant'))` et `maxKey`.

**Les valeurs par défaut.** `defaultValue` sert deux fois : `fromMap` l'applique quand la clé
manque, et le moteur d'édition amorce toute tranche que les valeurs initiales n'ont **pas**
fournie. Le discriminant est la **présence de la clé**, jamais la valeur — une clé fournie à
`null` explicite est autoritaire. Un défaut amorcé n'est pas une modification : le champ
reste vierge.

Le défaut d'un `enum` est amorcé tel quel, comme constante Dart, alors que ses `choices`
portent des noms. Dans le schéma du formulaire, remplacez-le par son nom
(`copyWith(defaultValue: 'draft')`) : sinon, le champ affiche « Option indisponible » à la
création.

**La consultation.** Un champ `readOnly` s'affiche en fiche, libellé et valeur, et non en
zone de saisie grisée. `DynamicEdition(readOnly: true)` présente ainsi tout le formulaire et
masque les champs vides, sauf ceux qui déclarent `showIfNull`.

**La colonne de liste.** Dix-huit types ont une colonne d'office ; les autres, dont
`relation`, sont omis sans message. `ZColumnPolicy` corrige ce choix — voir
[la liste](../paquets/zcrud_core.md#liste).

**Les ornements.** `leading`, `prefix` et `suffix` portent un `ZFieldAdornment` — texte,
icône ou widget nommé. Un `onTap` optionnel le rend **interactif** : la présentation
l'enveloppe alors dans une cible accessible d'au moins 48 dp, avec une sémantique de
bouton. C'est le seul membre de `ZFieldAdornment` à porter une closure, et il est exclu de
l'égalité de valeur — deux ornements ne diffèrent jamais par l'identité d'une fonction.

**La teinte.** Le `type` d'un champ est aussi une **clé de couleur** : quand l'hôte injecte
un résolveur de dégradé, la bordure de focus, le libellé flottant, les glyphes d'ornement
et leur pastille prennent la teinte de ce type, normalisée pour le contraste. Rien n'est
peint sans résolveur : la déclaration seule ne colore pas.

## Sous-schémas : champs imbriqués {#sous-schemas}

Un champ `subItems` (mini-CRUD imbriqué : ajouter/retirer/réordonner une liste
d'éléments) ou `dynamicItem` (le même mécanisme à cardinalité ≤ 1) ne porte pas un type
scalaire mais un **sous-schéma** complet : `ZSubListConfig.itemFields`, un
`List<ZFieldSpec>` `const` au même titre que le schéma racine.

`ZSubListConfig` vit sous `src/domain/edition/z_sub_list_config.dart` et s'importe via
la surface domaine complète (`domain.dart`), pas via le point d'entrée `edition.dart`
plus restreint :

```dart
import 'package:zcrud_core/domain.dart';

const coauthorField = ZFieldSpec(
  name: 'coauthors',
  type: EditionFieldType.subItems,
  label: 'Co-auteurs',
  config: ZSubListConfig(
    itemFields: <ZFieldSpec>[
      ZFieldSpec(name: 'name', type: EditionFieldType.text, label: 'Nom'),
      ZFieldSpec(name: 'email', type: EditionFieldType.text, label: 'E-mail'),
    ],
    reorderable: true,
  ),
);
```

`reorderable` est **tri-état** et gouverne le geste d'ordre : `null` (le défaut) ne
l'ouvre qu'en mode `inline`, `true` l'ouvre aussi en `compact`, `false` le ferme partout.
Le geste lui-même est un **glisser-déposer à poignée**, doublé d'actions sémantiques de
déplacement par ligne pour la voie non gestuelle — voir la
[fiche de `zcrud_core`](../paquets/zcrud_core.md#sous-liste) pour le port qui le rend, les
préférences d'affichage des actions de ligne et les jetons d'espacement de la sous-liste.

Côté widget, `ZSubListConfig.displayMode` décide de la présentation, et son défaut est
`ZSubListDisplayMode.compact` : une **table de résumé** (une ligne par item, une colonne
par valeur de `summaryFields`) doublée d'un **formulaire d'édition par item**, chaque
geste filtré par l'`ZAcl`. La table cède la place à une liste de lignes à poignée — ses
en-têtes de colonnes conservés — dès que l'ordre est éditable, une `Table` figeant ses
lignes. Deux autres modes se déclarent en une ligne :
`ZSubListDisplayMode.inline` déballe tous les sous-champs de chaque item en
sous-formulaires imbriqués, `ZSubListDisplayMode.tags` rend une rangée de puces.
`ZSubItemFormPresentation` choisit l'enveloppe du formulaire d'item — `dialog`
(défaut), `sheet` ou `page`.

Le sous-schéma peut lui-même contenir un champ `subItems` : les sous-listes
s'**imbriquent sans limite de profondeur déclarée**. Le formulaire d'un item
transporte le `ZcrudScope` ambiant (libellés, thème, ACL) jusqu'aux niveaux
imbriqués, et une table de résumé qui nomme une sous-liste dans ses
`summaryFields` affiche son **compte** d'items, pas la liste brute.

Quel que soit le mode, chaque item est édité par un `ZFormController` **propre à
l'item**, qui réutilise le même dispatcher de champ que le formulaire racine. La
granularité de rebuild reste imbriquée : taper dans le champ d'un
item ne reconstruit que ce champ, jamais le conteneur ni les items voisins (même
discipline que l'invariant [AD-2](invariants.md#ad-2) au niveau racine).

**Un modèle imbriqué n'apporte pas son sous-schéma.** Le générateur infère `subItems` pour
`List<Author> coauthors`, sans `ZSubListConfig` : le formulaire d'un item reste vide tant que
vous ne lui donnez pas les champs du modèle cible.

```dart
import 'package:zcrud_core/domain.dart';

List<ZFieldSpec> avecSousSchema(
  List<ZFieldSpec> champs, {
  required String nom,
  required List<ZFieldSpec> champsItem,
}) =>
    <ZFieldSpec>[
      for (final champ in champs)
        champ.name == nom
            ? champ.copyWith(config: ZSubListConfig(itemFields: champsItem))
            : champ,
    ];
```

Pour un article et ses co-auteurs, l'appel est
`avecSousSchema($ArticleFieldSpecs, nom: 'coauthors', champsItem: $AuthorFieldSpecs)`. Un
sous-modèle **unique** (`Author? author`) demande en plus `type: EditionFieldType.dynamicItem`
dans son annotation : `subItems`, inféré pour lui aussi, ne lit qu'une liste.

## Voir aussi

- [Invariants d'architecture](invariants.md) — la définition canonique d'AD-1 à AD-16.
- [zcrud_core](../paquets/zcrud_core.md) — le contrat de chaque canal ouvert par la
  déclaration : teinte, accent, sections, sous-listes, ports de formatage.
- [Réactivité granulaire](reactivite-granulaire.md) — comment `ZFormController`
  consomme un `ZFieldSpec` pour n'exposer qu'une tranche réactive par champ.
- [Architecture hexagonale](architecture-hexagonale.md) — où `ZFieldSpec` se situe
  dans la couche `domain/` du cœur, et comment les satellites étendent son point
  d'extension `ZFieldConfig`.
- [Démarrage rapide](../demarrage-rapide.md) — le trajet complet, d'un modèle annoté
  à un écran CRUD.
