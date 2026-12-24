---
title: zcrud_geo_location
description: Resolver « ma position » clé en main pour zcrud_geo, adossé à geolocator, sans fuite de type SDK.
---

# zcrud_geo_location

## Rôle

`zcrud_geo` expose le port `ZGeoLocationResolver`
(`Future<ZGeoPoint?> Function()`) mais n'embarque aucun SDK de
géolocalisation ni permission plateforme. `zcrud_geo_location` fournit
l'implémentation prête à l'emploi : `zcrudGeolocatorResolver()` adosse ce
port à [geolocator](https://pub.dev/packages/geolocator), avec des causes
d'échec distinctes (`ZGeoLocationFailureCause`) remontées via `onFailure`.
Aucun type `geolocator` n'apparaît dans l'API publique (invariant
[AD-1](../concepts/invariants.md#ad-1) : le plugin vit exclusivement dans ce
paquet, jamais dans `zcrud_geo`).

## Quand l'utiliser

- Pour proposer un bouton « ma position » sur un champ géo (`ZGeoFieldWidget`)
  sans réécrire la logique service/permission/lecture.
- Pour distinguer côté hôte les causes d'un échec de résolution — service
  désactivé, permission refusée, refusée définitivement, erreur générique —
  et adapter le message affiché à l'utilisateur.

## Quand ne pas l'utiliser

- Si vous fournissez déjà votre propre implémentation du seam
  `ZGeoLocationResolver` (ex. un service de localisation maison).
- Si votre application n'a pas besoin de géolocalisation : le seam du champ
  géo est optionnel, laissez-le simplement absent.

## Brancher « ma position » {#brancher}

```dart
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_geo/adapters/osm.dart';
import 'package:zcrud_geo/zcrud_geo.dart';
import 'package:zcrud_geo_location/zcrud_geo_location.dart';

void enregistrerPosition(
  ZWidgetRegistry registre,
  void Function(ZGeoLocationFailureCause cause) signaler,
) {
  registre.register(
    'location',
    ZGeoFieldWidget.builder(
      adapterFactory: ZOsmMapAdapter.new,
      locationResolver: zcrudGeolocatorResolver(onFailure: signaler),
    ),
  );
}
```

- **Les permissions sont à votre charge.** Le paquet n'en déclare aucune :
  ajoutez `ACCESS_FINE_LOCATION` au manifeste Android et
  `NSLocationWhenInUseUsageDescription` à l'`Info.plist` iOS. Sans elles, chaque
  essai échoue.
- **Un échec n'est jamais une exception.** Le bouton reste sans effet et
  `onFailure` reçoit la cause ; le message à afficher est le vôtre.
- La lecture est limitée à 10 secondes.
- `geolocator` 14.2 demande `win32` 6 : `pub get` échoue si un autre greffon de
  votre application s'en tient à `win32` 5.

## Types clés

| Type | Rôle |
|---|---|
| `zcrudGeolocatorResolver({onFailure, gateway})` | Fabrique du `ZGeoLocationResolver` clé en main. |
| `ZGeoLocationFailureCause` | Cause distincte d'un échec (`serviceDisabled`, `permissionDenied`, `permissionDeniedForever`, `error`). |
| `ZGeoLocationGateway` / `ZGeoLocationPermission` | Port neutre injectable vers la couche plugin et son état de permission : écrivez-en un faux pour vos tests. |

L'implémentation réelle du port, adossée à `geolocator`, reste interne : elle
sert quand vous ne passez pas de `gateway`.

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_geo_location/README.md) — installation, permissions plateforme, démarrage rapide.
- [`zcrud_geo`](./zcrud_geo.md) — le champ géo dont ce paquet fournit le resolver « ma position ».
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
