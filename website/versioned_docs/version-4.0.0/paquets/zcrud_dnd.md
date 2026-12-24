---
title: zcrud_dnd
description: Dépôt natif opt-in (fichiers, images, textes, adresses) pour zcrud, adossé à super_drag_and_drop.
---

# zcrud_dnd

## Rôle

`zcrud_dnd` est l'implémentation opt-in du port `ZDropRegionRenderer` de
`zcrud_core` : il reçoit des dépôts **natifs**, c'est-à-dire venus du système
ou d'une autre application (fichier glissé depuis l'explorateur, image
déposée depuis un navigateur). Il est adossé au paquet tiers
`super_drag_and_drop`, dont le code natif et les binaires précompilés ne sont
téléchargés que si ce paquet est ajouté.

Déclarez dans `dependency_overrides` les copies corrigées de
`super_native_extensions` et d'`irondash_engine_context`, que
`super_drag_and_drop` tire ([copies tierces](https://github.com/zakarius-dev/zcrud/blob/main/docs/private-git-consumption.md#copies-tierces)) :
sans elles, `pub get` échoue. N'y ajoutez ni `device_info_plus` ni `win32`.

## Quand l'utiliser

- Pour recevoir des fichiers, images, adresses ou textes déposés depuis le
  système d'exploitation ou une autre application.
- Pour un hôte prêt à assumer le coût de build d'une dépendance native
  (`super_drag_and_drop`) en échange de ce dépôt natif.

## Quand ne pas l'utiliser

- Pour réordonner une collection **interne** à l'application (glisser une
  carte dans une liste) : c'est le rôle de `zcrud_reorder`, sans aucune
  chaîne de compilation native.
- Si l'application n'a besoin d'aucun dépôt : le port a un défaut
  zéro-dépendance dans `zcrud_core` (`ZNoDropRegionRenderer`).

## Poser une zone de dépôt {#zone-de-depot}

Injecter le rendu ne suffit pas : aucun écran de zcrud ne pose de zone de dépôt.
Vous la placez autour du contenu de votre choix.

```dart
import 'package:flutter/widgets.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_dnd/zcrud_dnd.dart';

Widget racine(Widget application) => ZcrudScope(
      dropRegionRenderer: const ZNativeDropRegionRenderer(),
      child: application,
    );

class ZoneDeDepot extends StatelessWidget {
  const ZoneDeDepot({required this.onDrop, required this.child, super.key});

  final void Function(List<ZDroppedItem> elements) onDrop;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ZDropRegionRenderer rendu =
        ZcrudScope.maybeOf(context)?.dropRegionRenderer ??
            const ZNoDropRegionRenderer();
    return rendu.build(
      context,
      ZDropRegionRequest(
        accepts: const <ZDropKind>{ZDropKind.file, ZDropKind.image},
        onDrop: onDrop,
        child: child,
      ),
    );
  }
}
```

- **Une nature absente d'`accepts` est ignorée**, sans erreur. Par défaut, seuls
  les fichiers sont acceptés.
- **Rien n'est dessiné au survol** : `onHoverChanged` vous dit quand un élément
  acceptable entre ou sort, à vous de le montrer.
- **Les octets ne sont lus qu'à votre appel de `ZDroppedItem.readBytes`**, la
  seule opération qui peut échouer (`ZDropReadFailure`).

## Types clés

| Type | Rôle |
|---|---|
| `ZNativeDropRegionRenderer` | Implémentation native du port, seul point d'entrée du paquet. |
| `ZDropItemSource` | Couture neutre qui confine le paquet tiers, testable sans engine natif. |
| `ZDropReadFailure` | Échec porté par la future de lecture des octets d'un élément déposé. |
| `zBuildDroppedItems` / `zCandidateDropKinds` / `zSelectDropKind` | Fonctions pures de traduction et de filtrage par nature de dépôt. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_dnd/README.md) — installation, démarrage rapide, API complète.
- [`zcrud_reorder`](./zcrud_reorder.md) — réordonner une collection interne.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
