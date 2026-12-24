---
title: zcrud_export_ui
description: Destinations d'export plateforme pour zcrud — rastérisation LaTeX, aperçu, impression et partage de PDF.
---

# zcrud_export_ui

## Rôle

`zcrud_export_ui` porte les maillons **plateforme** de l'export que
`zcrud_export` ne porte pas : la rastérisation concrète d'une formule LaTeX en
image (`flutter_math_fork`) et l'aperçu/impression/partage de bytes PDF déjà
rendus (`printing`). C'est un satellite feuille : aucun paquet zcrud n'en
dépend.

Déclarez dans `dependency_overrides` la copie corrigée de `flutter_math_fork`
([copies tierces](https://github.com/zakarius-dev/zcrud/blob/main/docs/private-git-consumption.md#copies-tierces)) :
sans elle, `pub get` échoue.

## Quand l'utiliser

- Pour rendre une formule LaTeX en image PNG, via l'implémentation concrète
  du port `ZLatexRasterizer`.
- Pour prévisualiser, imprimer ou partager un document PDF déjà produit par
  `zcrud_export`/`zcrud_export_pdf`.

## Quand ne pas l'utiliser

- Pour produire les bytes PDF eux-mêmes : c'est le rôle de
  `zcrud_export`/`zcrud_export_pdf`, ce paquet ne fait que les consommer.
- Si l'application n'a besoin d'aucune formule LaTeX ni d'aucun
  aperçu/impression/partage natif.

## Prévisualiser un document {#previsualiser}

```dart
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_export/zcrud_export.dart';
import 'package:zcrud_export_ui/zcrud_export_ui.dart';

Future<void> apercuDesFiches(
  BuildContext context,
  ZFlashcardPdfInput fiches,
) async {
  const ZFlashcardPdfTemplate gabarit = ZFlashcardPdfTemplate(
    rasterizer: ZFlutterMathLatexRasterizer(),
  );
  final ZExportedFile pdf = await gabarit.build(fiches);
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('Aperçu')),
        body: ZPdfPreview(bytes: pdf.bytes),
      ),
    ),
  );
}
```

- **Le même rastériseur sert au Markdown** :
  `buildMarkdownPdfBytes(texte, latex: const ZFlutterMathLatexRasterizer())`.
- **Une formule invalide ne casse rien** : le rastériseur rend `null` et le
  document garde le texte de la formule.
- **`ZPdfPreview` offre l'impression et le partage** ; `canPrint: false` et
  `canShare: false` les retirent. Son attente utilise l'indicateur que vous avez
  déclaré dans `ZcrudScope.loadingIndicatorBuilder`.
- **Sans aperçu**, appelez `ZPdfShareService` : `share` ouvre la feuille de
  partage, `printDocument` lance l'impression.

## Types clés

| Type | Rôle |
|---|---|
| `ZFlutterMathLatexRasterizer` | Implémentation concrète du port `ZLatexRasterizer`, PNG hors écran. |
| `ZPdfShareService` | Partage et impression système de bytes PDF. |
| `ZPdfPreview` | Widget d'aperçu PDF, actions imprimer/partager intégrées. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_export_ui/README.md) — installation, démarrage rapide, API complète.
- [zcrud_export](zcrud_export.md) — la façade d'export neutre consommée ici.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
