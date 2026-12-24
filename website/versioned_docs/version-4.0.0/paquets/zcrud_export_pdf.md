---
title: zcrud_export_pdf
description: Export PDF neutre pour zcrud — gabarits flashcards, tables, assemblage d'images, sans dépendance tableur.
---

# zcrud_export_pdf

## Rôle

`zcrud_export_pdf` isole tout ce qui produit un PDF depuis `zcrud_export`,
pour qu'un hôte n'exportant que du PDF n'ait pas à tirer la dépendance
tableur (`syncfusion_flutter_xlsio`). Il fournit l'export tabulaire
(`buildPdfBytes`), l'export d'un texte Markdown (`buildMarkdownPdfBytes`), le
gabarit flashcards à composition inline texte + LaTeX (`ZFlashcardPdfTemplate`),
l'assemblage d'images (`ZPdfCreationService`) et la sauvegarde cross-plateforme
(`ZFileSaver`).

## Quand l'utiliser

- Pour tout export PDF (tabulaire, Markdown, flashcards, assemblage d'images)
  sans tirer de dépendance tableur.
- Pour un document flashcards imprimable avec formules LaTeX, réponses
  masquables et prise en charge d'écritures non latines via une chaîne de
  polices.
- Pour un en-tête riche (logo, hiérarchie organisationnelle, sous-titre) sur
  un document tabulaire.

## Quand ne pas l'utiliser

- Si l'application a aussi besoin d'Excel : dépendre de `zcrud_export`, qui
  réexporte ce paquet intégralement et n'ajoute que le tableur (Excel et CSV).

## Produire un PDF {#produire-un-pdf}

Pour le listing d'un écran, déclarez `ZPdfListExporter` ([exemple](zcrud_export.md#exporter-un-ecran)).
Pour un texte Markdown :

```dart
import 'package:flutter/services.dart';
import 'package:zcrud_export_pdf/zcrud_export_pdf.dart';

Future<ZFileSaveResult> enregistrerNote(String markdown, String dossier) async {
  final ByteData police = await rootBundle.load('assets/NotoSans-Regular.ttf');
  final Uint8List pdf = await buildMarkdownPdfBytes(
    markdown,
    title: 'Note de synthèse',
    options: ZPdfExportOptions(fontBytes: Uint8List.sublistView(police)),
  );
  return const ZFileSaver().save(
    pdf,
    fileName: 'note.pdf',
    mimeType: 'application/pdf',
    directoryPath: dossier,
  );
}
```

- **Fournissez une police dès que le texte sort du latin-1.** Sans elle, le
  document s'écrit en Helvetica : `€` devient `EUR`, `’` devient `'`, `œ` devient
  `oe`, et tout autre caractère absent devient `?`.
- **Le tableau et le Markdown prennent `fontBytes`** ; les flashcards prennent
  `fontProvider` et `fallbackFontProviders`. Une police illisible ramène à
  Helvetica, sans exception.
- **Un `$` ouvre une formule.** Si votre texte porte des montants en dollars,
  passez `latexEnabled: false` : sinon les signes `$` disparaissent et la ligne
  est découpée.
- **Le rendu Markdown est simple** : une ligne du texte donne une ligne du
  document. Plus large que la page, elle est coupée ; un long tableau ne change
  pas de page ; un lien ou une image se réduit à son libellé.
- **Un tableau trop large n'est pas coupé** : ses dernières colonnes sont
  imprimées à la suite. `ZPdfOrientation.landscape` en fait tenir davantage.
- **`rightToLeft` ne vaut que pour le Markdown** : le tableau et les flashcards
  l'ignorent.

## Types clés

| Type | Rôle |
|---|---|
| `buildPdfBytes` / `ZExportTable` | Export tabulaire neutre. |
| `ZPdfListExporter` | Export PDF du listing d'un [`ZCrudScreen`](zcrud_screen.md) ; le titre de l'écran sert de titre si vos options n'en portent pas. |
| `buildMarkdownPdfBytes` | Texte Markdown vers PDF ; ses formules passent en image si vous fournissez un `ZLatexRasterizer`. |
| `ZPdfExportOptions` / `ZPdfHeaderSpec` | Options de mise en page, en-tête riche opt-in. |
| `ZFlashcardPdfTemplate` | Gabarit PDF flashcards, composition inline texte + LaTeX. |
| `ZLatexRasterizer` / `ZPdfFontProvider` | Ports purs de rastérisation LaTeX et de fourniture de police. |
| `ZPdfCreationService` | Une liste d'images vers un PDF, une image par page. |
| `ZFileSaver` | Sauvegarde cross-plateforme des bytes exportés. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_export_pdf/README.md) — installation, démarrage rapide, API complète.
- [zcrud_export](zcrud_export.md) — façade combinée Excel + PDF.
- [zcrud_export_ui](zcrud_export_ui.md) — implémentation concrète du rastériseur LaTeX.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
