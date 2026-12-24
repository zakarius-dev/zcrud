---
title: zcrud_get
description: Binding optionnel état/injection GetX + get_it pour zcrud, y compris les présentateurs UI manager et le composeur de champs.
---

# zcrud_get

## Rôle

`zcrud_get` branche l'injection et le cycle de vie de zcrud sur GetX/get_it :
`ZcrudGetScope` crée/scope/dispose le `ZFormController` selon ce lifecycle,
`ZGetResolver` résout les dépendances via `get_it`. Il fournit aussi des
implémentations GetX des ports UI (présentateur, toaster), le point de
composition unique du registre de widgets, et la seule exception
`reflectable` du monorepo.

Déclarez dans `dependency_overrides` les copies corrigées de `get`,
`flutter_quill`, `flutter_colorpicker`, `flutter_math_fork` et
`intl_phone_number_input`
([copies tierces](https://github.com/zakarius-dev/zcrud/blob/main/docs/private-git-consumption.md#copies-tierces)) :
sans elles, `pub get` échoue. Le paquet tire aussi `google_maps_flutter` (par
`zcrud_geo`) : Android demande `minSdk` 24.

## Quand l'utiliser

- Pour une application GetX + get_it consommant zcrud.
- Pour brancher un présentateur GetX (`Get.to`/`Get.bottomSheet`/`Get.dialog`)
  ou un toaster GetX (`Get.snackbar`) sur les ports purs de `zcrud_navigation`
  et `zcrud_ui_kit`.
- Pour adapter un modèle historique `reflectable` au `ZcrudRegistry`.

## Quand ne pas l'utiliser

- Avec Riverpod (`zcrud_riverpod`) ou `provider` (`zcrud_provider`) : chaque
  idiome de gestion d'état a son propre binding, jamais partagé.

## Monter le binding {#monter-le-binding}

```dart
import 'package:get/get.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_get/zcrud_get.dart';

/// À construire une seule fois, au démarrage.
ZWidgetRegistry champsDeFormulaire() {
  final ZWidgetRegistry registre = ZWidgetRegistry();
  registerZcrudFormFields(registre);
  return registre;
}

Widget monApplication({
  required ZWidgetRegistry champs,
  required ZAcl droits,
  required Widget accueil,
}) => GetMaterialApp(
  builder: (context, page) => ZcrudScope(
    widgetRegistry: champs,
    child: ZcrudGetScope(
      locator: GetIt.instance,
      acl: droits,
      child: ZcrudGetUiScope(child: page!),
    ),
  ),
  home: accueil,
);
```

- **Donnez votre `locator`.** Par défaut, le scope crée une instance `get_it`
  isolée, où vos dépendances sont introuvables. Une dépendance posée par
  `Get.put` seul ne se résout pas non plus : le resolver ne lit que `get_it`.
- **Passez `acl` ici.** Par défaut tout est refusé, même si un `ZcrudScope` placé
  au-dessus accorde des droits. Le reste de ce `ZcrudScope` (registres, thème,
  libellés) est hérité.
- **`registerZcrudFormFields`** enrôle le texte riche, le téléphone, le pays,
  l'adresse et la position. La carte demande `geoAdapterFactory`, la zone
  `wireGeoArea: true` ; HTML, médias et champs additionnels passent par
  `additionalRegistrars`. Enrôler deux fois le même champ lève
  `ZDuplicateRegistrationError`.
- **`ZcrudGetUiScope`** monte le présentateur et le toaster GetX. Leurs couleurs
  viennent de votre thème.

## Types clés

| Type | Rôle |
|---|---|
| `ZcrudGetScope` | Scope de binding GetX/get_it. |
| `ZGetResolver` | Résolution de dépendances via `get_it`. |
| `ZGetFormPresenter` / `ZGetToaster` | Implémentations GetX des ports UI purs. |
| `ZcrudGetUiScope` | Monte ces deux implémentations en un widget. |
| `registerZcrudFormFields` | Point de composition unique des widgets d'édition des satellites. |
| `ZStudyWatchController<T>` | Liste observable (`items`) d'un dépôt d'étude ; `error` porte la dernière erreur du flux, sans vider la liste. |
| `ReflectableCodec` | Adaptateur `reflectable` vers le `ZcrudRegistry`. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_get/README.md) — installation, démarrage rapide, API complète.
- [Matrice de paramètres de `ZGetFormPresenter`](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_get/doc/parameter-matrix-z-get-form-presenter.md) — ce que chaque paramètre change en page, en feuille et en dialogue.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
