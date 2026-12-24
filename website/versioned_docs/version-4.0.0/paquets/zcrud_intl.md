---
title: zcrud_intl
description: Champs téléphone, pays, devise, état/province et adresse — valeurs de tranche neutres, catalogues paresseux, assets bundlés.
---

# zcrud_intl

## Rôle

`zcrud_intl` sert cinq champs additifs à `zcrud_core` : téléphone
(`phoneNumber`, rendu natif), pays (`country`), adresse (`address`/
`addressSearchField`, sous-formulaire structuré) via `ZWidgetRegistry`, et
deux champs composables — devise (`ZCurrencyField`) et état/province
(`ZStateField`) — que l'app enregistre elle-même sous le `kind` de son
choix. Chaque champ émet une valeur de tranche **neutre** (`String` ou
modèle pur-Dart de ce paquet) : aucun type d'une lib téléphone tierce ne
fuit jamais dans le formulaire. Les catalogues pays/devise/subdivisions
sont servis depuis des assets JSON bundlés, chargés paresseusement.

Le paquet fournit aussi le formatage des nombres de toute l'application
(`ZIntlNumberDisplayFormatter`).

Déclarez dans `dependency_overrides` la copie corrigée de
`intl_phone_number_input` ([copies tierces](https://github.com/zakarius-dev/zcrud/blob/main/docs/private-git-consumption.md#copies-tierces)) :
sans elle, `pub get` échoue.

## Quand l'utiliser

- Pour ajouter un **champ téléphone international**, un **sélecteur
  pays**, une **adresse structurée** (avec recherche géo optionnelle), un
  **sélecteur devise** ou un **champ état/province** à un formulaire
  `zcrud_core`.
- Pour afficher les nombres avec les séparateurs de la langue, dans les listes
  comme dans les fiches.
- Pour manipuler des valeurs neutres (`ZPhoneNumber`, `ZPostalAddress`,
  `ZMoney`) hors formulaire, avec une (dé)sérialisation qui ne lève jamais.

## Quand ne pas l'utiliser

- Pour du formatage de date localisé seul : c'est un **point d'entrée
  séparé** (`package:zcrud_intl/date_formatter.dart`), afin qu'un hôte qui
  n'a besoin que des champs de ce paquet ne paie pas le poids des données
  de dates de toutes les langues.
- Pour des champs géographiques (coordonnées, carte) : c'est le rôle de
  `zcrud_geo`.

## Brancher les champs {#brancher}

```dart
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_intl/zcrud_intl.dart';

/// À construire une fois, au démarrage.
ZWidgetRegistry champsInternationaux() {
  final ZWidgetRegistry registre = ZWidgetRegistry()
    ..register('phoneNumber', ZPhoneFieldWidget.builder())
    ..register('country', ZCountryFieldWidget.builder())
    ..register('montant', ZCurrencyField.builder(showAmount: true));
  registerZAddressFieldWidgets(registre);
  return registre;
}

/// La devise et l'état/province se déclarent `custom` et visent leur `kind`.
const ZFieldSpec prix = ZFieldSpec(
  name: 'prix',
  type: EditionFieldType.custom,
  widgetKind: 'montant',
  label: 'Prix',
  config: ZIntlFieldConfig(defaultCurrencyCode: 'XOF'),
);

Widget racine(ZWidgetRegistry registre, Widget application) => ZcrudScope(
      widgetRegistry: registre,
      numberDisplayFormatter: const ZIntlNumberDisplayFormatter(),
      child: application,
    );
```

Ce que chaque champ écrit dans le formulaire :

| Champ | Valeur |
|---|---|
| Téléphone | `String` internationale (`+` et des chiffres), `null` sans chiffre saisi. |
| Pays | Code ISO 3166-1 alpha-2. |
| Adresse | `ZPostalAddress`. Une adresse déjà enregistrée en texte est reprise dans `formatted`. |
| Devise | Code ISO 4217, ou `ZMoney` avec `showAmount: true`. |
| État/province | Code ISO 3166-2, ou texte libre. |

- **Convertissez `ZPostalAddress` et `ZMoney` avant d'écrire**, par `toMap()` :
  un modèle annoté les déclare `Map<String, dynamic>?`. Dans un `ZCrudScreen`,
  faites-le dans [`beforeSubmit`](../guides/cookbook.md#before-submit).
- **Posez un pays par défaut** (`ZIntlFieldConfig.defaultCountryIso`). Sinon le
  champ téléphone suit la langue de l'appareil, et prend le premier pays de la
  liste quand elle n'en désigne aucun.
- **Le catalogue d'états et de provinces ne couvre que sept pays** : Canada, Côte
  d'Ivoire, États-Unis, France, Mali, Niger et Nigeria. Ailleurs, le champ est un
  texte libre. Passez le vôtre par
  `ZStateField.builder(catalog: ZSubdivisionCatalog.fromMap(…))`.
- **Le montant accepte la virgule décimale**, sauf dans les langues où elle
  groupe les milliers. Un montant illisible arrête l'enregistrement et s'explique
  sous le champ (clé de libellé `invalidNumber`).
- **Un code ou une année ne sont pas des nombres** : déclarez-les `text`, sinon
  leurs chiffres sont groupés à l'affichage.

## Types clés

| Type | Rôle |
|---|---|
| `ZPhoneFieldWidget` | Champ téléphone international — rendu natif, valeur de tranche `String` en forme internationale. |
| `ZAddressFieldWidget` / `ZPostalAddress` | Sous-formulaire adresse structuré et son modèle neutre, avec recherche géo optionnelle. |
| `ZCountryFieldWidget` / `ZCountryCatalog` | Champ pays et son catalogue paresseux + caché, chargé depuis un asset bundlé. |
| `ZCurrencyField` / `ZStateField` | Champs composables devise et état/province, dépendant du catalogue et du pays courant. |
| `ZIntlFieldConfig` | Config additive par champ — défauts nationaux surchargeables, jamais codés en dur. |
| `ZNationalPhoneValidator` | Règle de numéro national (longueur, préfixes) à poser par `ZIntlFieldConfig.nationalPhone`. |
| `ZPlaceSearchProvider` | Port de recherche d'adresse : votre implémentation fait apparaître la recherche dans le champ adresse. |
| `ZIntlNumberDisplayFormatter` | Milliers groupés et séparateur décimal de la langue, à poser sur `ZcrudScope.numberDisplayFormatter`. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_intl/README.md) — installation, démarrage rapide, API complète.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
