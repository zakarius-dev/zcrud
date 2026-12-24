---
title: "Concept : réactivité granulaire"
description: Pourquoi le formulaire ne se reconstruit jamais en entier, et comment ZFormController le garantit.
sidebar_position: 3
---

# Réactivité granulaire

C'est l'objectif produit n°1 de zcrud, formalisé par l'invariant
[AD-2](invariants.md#ad-2) : taper 100 caractères dans un champ ne reconstruit **que**
ce champ — jamais le formulaire entier.

## Le problème historique {#le-probleme-historique}

Un formulaire déclaratif naïf se rafraîchit **en entier** à chaque frappe : un seul
`setState` (ou son équivalent côté gestionnaire d'état) à l'échelle du widget racine,
déclenché par chaque `onChanged`. Sur un formulaire à plusieurs dizaines de champs,
chaque caractère saisi reconstruit donc tous les autres champs — jank visible, perte de
focus, parfois un saut de curseur dans le champ en cours de saisie. Ce n'est pas un bug
ponctuel mais une **conséquence directe** de l'architecture : il n'existe aucune
frontière de rebuild plus fine que le formulaire lui-même.

## La solution : `ZFormController` {#la-solution-zformcontroller}

`ZFormController` (`zcrud_core`) est un `ChangeNotifier` **Flutter-natif** — aucun
gestionnaire d'état tiers importé — qui expose une tranche réactive **par champ** :

```dart
import 'package:flutter/foundation.dart';
import 'package:zcrud_core/zcrud_core.dart';

void main() {
  final controller = ZFormController(
    initialValues: <String, Object?>{'nom': 'Ada'},
  );

  // Tranche réactive du champ « nom » : TOUJOURS la même instance pour ce nom.
  final ValueListenable<Object?> tranche = controller.fieldListenable('nom');
  tranche.addListener(() => debugPrint('${tranche.value}'));

  // N'écrit QUE la tranche « nom » : aucune autre tranche, aucun rebuild global.
  controller.setValue('nom', 'Ada Lovelace');
}
```

Deux garanties portent toute la granularité :

- **`fieldListenable(name)` renvoie toujours la même instance** pour un `name`
  donné — créée paresseusement au premier accès, puis mémoïsée. C'est ce qui évite
  de recréer l'état du champ à chaque rebuild, et donc de perdre le focus.
- **`setValue` ne notifie que la tranche du champ modifié.** Le `ChangeNotifier`
  global du contrôleur (`notifyListeners()`) est réservé à un seul canal :
  `visibleFields`, qui porte l'ensemble ou l'ordre des champs **visibles**
  (utile aux champs conditionnels). Une saisie ne touche jamais ce canal.

Le contrôleur porte aussi des canaux dédiés qui n'élargissent jamais leur portée :
`isDirty` (un champ s'écarte-t-il de sa valeur d'origine), `hasPendingInput` (une saisie
est affichée et pas encore écrite : une étiquette tapée, un texte riche),
`hasUnsavedChanges` (l'un ou l'autre), `reveal` (révélation des erreurs de validation à la
soumission) et `reseedRevision` (rechargement, après `reset`/`reseed`, des champs qui
gardent un état interne). Chacun est un `ValueListenable` séparé : une bannière
« modifications non enregistrées » ou un garde de fermeture n'observe que
`hasUnsavedChanges`, sans jamais écouter les tranches de champs.

## Le widget de frontière : `ZFieldListenableBuilder` {#le-widget-de-frontiere}

`ZFieldListenableBuilder` est un fin wrapper de `ValueListenableBuilder` scellé sur
`controller.fieldListenable(name)` : c'est lui qui matérialise la frontière de
rebuild.

```dart
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

Widget champNom(ZFormController controller) => ZFieldListenableBuilder(
      controller: controller,
      name: 'nom',
      builder: (context, valeur, _) => Text('$valeur'),
    );
```

Seul le sous-arbre retourné par `builder` reconstruit quand la tranche `nom` change ;
un champ voisin, abonné à une autre tranche, ne bouge pas. `ZFieldWidget`, le champ que
`DynamicEdition` monte, repose sur ce même helper. Deux types s'en écartent, `subItems` et
`dynamicItem` : chaque item y a son propre `ZFormController`, et taper dans un item ne
reconstruit pas la collection.

## Ce que ça change pour l'hôte {#ce-que-ca-change-pour-lhote}

- L'hôte crée **un seul** `ZFormController` par formulaire (généralement dans
  `initState`, disposé dans `dispose`) — pas un `TextEditingController` par champ
  géré à la main, pas de `setState` du widget parent à chaque saisie.
- Lire ce qui part à l'enregistrement se fait à la soumission, jamais en observant le
  formulaire entier : `commitPendingInputs()` écrit les saisies en attente et rend
  `false` s'il en reste une impossible à écrire ; `snapshot()` fige ensuite les valeurs. `ZEditionSubmitController` enchaîne ces étapes — voir
  [l'état du formulaire](../paquets/zcrud_core.md#etat-du-formulaire).
- Recharger des valeurs externes (chargement asynchrone d'un enregistrement) passe
  par `controller.reseed(values)`. Ces valeurs deviennent la référence, et **tout** le
  formulaire est tenu pour non modifié, même si la map ne porte que quelques champs. Un
  champ de texte qui a le focus garde son affichage et ne montre la valeur rechargée qu'en
  le perdant ; si l'utilisateur continue de taper, sa frappe l'emporte. Une sous-liste, elle,
  se recharge aussitôt.

## Les interdits {#les-interdits}

Ces règles sont vérifiées par les tests de garde du cœur, pas seulement documentées :

- **Jamais de `setState` à l'échelle du formulaire.** Une saisie ne doit provoquer
  aucun rebuild au-dessus de la frontière `ZFieldListenableBuilder` du champ modifié.
- **Jamais de `TextEditingController` recréé au rebuild.** Sa stabilité (une
  instance par champ, sur toute la durée de vie du widget) est ce qui préserve le
  curseur et la sélection pendant la saisie.
- **Jamais de ré-injection de valeur qui écrase la sélection.** Le contrôleur
  **détient** la valeur ; pendant la frappe, la saisie est à **sens unique**
  (`onChanged → setValue`) et rien ne réécrit le texte du champ. Une valeur posée par
  l'application (`setValue`, `reset`, `reseed`) s'affiche quand le champ n'a pas le focus,
  ou dès qu'il le perd.

## Rendre la granularité visible : la démo {#rendre-la-granularite-visible}

L'application d'exemple prouve la granularité à l'écran plutôt que de l'affirmer :
`RebuildLog`/`RebuildBadge` (`example/lib/support/rebuild_indicator.dart`) posent un
compteur de reconstructions **par champ**, lui-même construit à l'intérieur d'un
`ZFieldListenableBuilder` scellé sur ce champ — l'indicateur est donc granulaire au
même titre que ce qu'il mesure. Taper dans un champ n'incrémente que son propre
badge ; les compteurs voisins restent immobiles à l'écran, preuve visuelle directe de
l'invariant AD-2.

```dart
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

class RebuildLog {
  final Map<String, int> _counts = <String, int>{};

  int bump(String name) {
    final next = (_counts[name] ?? 0) + 1;
    _counts[name] = next;
    return next;
  }

  int countOf(String name) => _counts[name] ?? 0;
}

Widget compteur(ZFormController controller, String name, RebuildLog log) =>
    ZFieldListenableBuilder(
      controller: controller,
      name: name,
      builder: (context, valeur, _) => Text('$name : ${log.bump(name)}'),
    );
```

## `ZcrudScope` et les bindings {#zcrudscope-et-les-bindings}

`ZFormController` ne dit rien de **qui** le crée ni de **comment** il est injecté
dans l'arbre de widgets — c'est le rôle de `ZcrudScope` (invariant
[AD-6](invariants.md#ad-6)) : un `InheritedWidget` **zéro-dépendance** qui porte un
bundle immuable de seams (résolveur de dépendances applicatives, `ZAcl`, libellés,
thème, registres de widgets…) et les expose via `ZcrudScope.of(context)` /
`ZcrudScope.maybeOf(context)`. Un `ZcrudScope` par défaut fonctionne **sans aucun
gestionnaire d'état** : le cycle de vie du contrôleur reste alors possédé par
l'`State` Flutter qui le crée. Un dialogue ou une feuille modale reçoit le scope de l'écran
qui l'ouvre ; une page poussée par `Navigator.push`, non — voir
[ce que `ZcrudScope` injecte](../paquets/zcrud_core.md#zcrud-scope).

L'invariant [AD-15](invariants.md#ad-15) va plus loin : puisque le cœur ne repose que
sur `Listenable`/`ValueListenable`, un même `ZFormController` fonctionne à l'identique
sous n'importe quel gestionnaire d'état. Chaque idiome a son paquet de binding
optionnel, dont le scope reprend le `ZcrudScope` ambiant, **sauf les droits** : passez-lui
votre `acl`, sinon il refuse tout.

| Binding | Paquet | Ce qu'il ajoute |
|---|---|---|
| Riverpod | `zcrud_riverpod` | `ZRiverpodResolver` (résolution via `ProviderContainer`), `ZcrudRiverpodScope`, `zFormControllerProvider` (provider auto-dispose) |
| GetX | `zcrud_get` | `ZGetResolver` (résolution via `get_it`), `ZcrudGetScope` (création/scoping/dispose du contrôleur ; `registerInGetX: true` le rend aussi accessible par `Get.find`) |
| provider | `zcrud_provider` | `ZProviderResolver` (résolution via `context.read`), `ZcrudProviderScope` (`ChangeNotifierProvider<ZFormController>`) |

Ajouter un nouveau gestionnaire d'état signifie ajouter un nouveau paquet de
binding — jamais modifier le cœur. Le code spécifique à un manager (`WidgetRef`,
`Get.find`, `Provider.of`) reste **confiné** à son paquet de binding et n'entre
jamais dans `zcrud_core`.

## Voir aussi

- [Invariants d'architecture](invariants.md) — définition canonique d'AD-2, AD-6 et
  AD-15.
- [Architecture hexagonale](architecture-hexagonale.md) — où `ZFormController` se
  situe dans la couche `presentation/` du cœur.
- [zcrud_core](../paquets/zcrud_core.md#etat-du-formulaire) — saisies en attente,
  instantané, garde de fermeture.
