/// Backend PDF du service d'export — **SEULE arête `syncfusion_flutter_pdf`** du
/// graphe zcrud.
///
/// L'import Syncfusion pdf est **confiné à ce fichier** : il
/// n'est JAMAIS réexporté par le barrel `zcrud_export.dart`, et aucun type
/// `PdfDocument`/`PdfGrid`/`PdfPage` n'apparaît dans une signature publique. La
/// fonction [buildPdfBytes] prend une [ZExportTable] **neutre** (chaînes) et rend
/// des **bytes neutres** (`Uint8List`) : la fuite de type est structurellement
/// impossible (invariant AD-1). Un consommateur qui n'importe pas `zcrud_export`
/// ne tire donc AUCUNE dépendance PDF.
///
/// **Aucune clé/licence Syncfusion committée** ni `badCertificateCallback`
/// (invariant AD-12). **Anti-fuite de cycle de vie** : le `PdfDocument` est
/// `dispose()` en `finally`, y compris sur le chemin d'export vide ou en cas
/// d'exception.
library;

import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../domain/z_font_coverage.dart';
import 'z_export_table.dart';
import 'z_pdf_drawable_text.dart';
import 'z_pdf_export_options.dart';

/// Construit un document PDF tabulaire à partir de la [table] neutre et renvoie
/// ses **bytes** (`Uint8List`, préfixe `%PDF-`). En-tête + `rows.length` lignes.
///
/// [options] paramètre la MISE EN PAGE — anti-rognage : orientation (paysage
/// → page plus large), titre optionnel dessiné en haut, en-tête répété,
/// en-tête riche opt-in (`options.header` — logo + lignes organisationnelles
/// + sous-titre, voir [ZPdfHeaderSpec]). **Rétro-compatible** : `options ==
/// null` **ou** `options.header == null` conserve le comportement par défaut
/// d'origine (portrait, sans titre riche, largeurs réparties) bit pour bit.
/// La largeur des colonnes est répartie sur la largeur de page
/// (`allowHorizontalOverflow = false` + `columns[i].width`) de sorte que la
/// **dernière** colonne soit rendue même avec de nombreuses colonnes ; le
/// contenu (`col.format`) reste identique à celui de l'écran.
///
/// **Police et caractères** : `options.fontBytes` fournit la police TrueType
/// de tout le document (titre, en-tête riche, en-têtes de colonnes, cellules) ;
/// absente ou illisible, c'est Helvetica, limitée au latin-1. Un caractère que
/// la police ne sait pas dessiner ne fait jamais échouer l'export : l'espace
/// fine insécable (U+202F, séparateur de milliers du français) devient une
/// espace insécable (U+00A0), la typographie courante prend son équivalent
/// (`’` devient `'`, `€` devient `EUR`), et tout autre caractère absent devient
/// `?`.
///
/// Défensif (invariant AD-10) : [table] sans colonne → document valide
/// d'**une page** (aucune grille dégénérée) ; [table] sans ligne → grille
/// avec en-têtes seuls ; cellule `''` → cellule vide. Ne lève pas pour une
/// table vide.
Uint8List buildPdfBytes(ZExportTable table, {ZPdfExportOptions? options}) {
  final opts = options ?? const ZPdfExportOptions();
  final fonts = _DocumentFonts(opts.fontBytes);
  final document = PdfDocument();
  try {
    if (opts.orientation == ZPdfOrientation.landscape) {
      document.pageSettings.orientation = PdfPageOrientation.landscape;
    }
    final page = document.pages.add();
    final size = page.getClientSize();

    // Titre optionnel (+ en-tête riche opt-in) dessiné en haut ; décale le haut
    // de la grille.
    var gridTop = 0.0;
    final title = opts.title;
    final header = opts.header;
    if (header != null) {
      // En-tête riche : logo + lignes organisationnelles + titre centré +
      // sous-titre, empilés verticalement. Purement additif : SEULEMENT actif
      // quand `options.header` est explicitement fourni — sinon la branche
      // `else` ci-dessous reproduit le rendu par défaut bit pour bit.
      var y = 0.0;
      final logoBytes = header.logoBytes;
      if (logoBytes != null) {
        try {
          final bitmap = PdfBitmap(logoBytes);
          page.graphics.drawImage(
            bitmap,
            Rect.fromLTWH(0, y, header.logoWidth, header.logoHeight),
          );
        } catch (_) {
          // Bytes non décodables comme image (invariant AD-10) : logo omis,
          // le reste de l'en-tête (lignes organisationnelles, titre,
          // sous-titre) continue d'être rendu normalement — jamais de crash.
        }
        y += header.logoHeight + 4;
      }
      if (header.organizationLines.isNotEmpty) {
        final orgFont = fonts.of(10, style: PdfFontStyle.bold);
        final orgText =
            fonts.drawable(orgFont, header.organizationLines.join('\n'));
        final orgSize = orgFont.measureString(orgText);
        page.graphics.drawString(
          orgText,
          orgFont,
          bounds: Rect.fromLTWH(0, y, size.width, orgSize.height),
          format: PdfStringFormat(alignment: PdfTextAlignment.center),
        );
        y += orgSize.height + 6;
      }
      if (title != null && title.isNotEmpty) {
        final titleFont = fonts.of(16);
        page.graphics.drawString(
          fonts.drawable(titleFont, title),
          titleFont,
          bounds: Rect.fromLTWH(0, y, size.width, 22),
          format: PdfStringFormat(alignment: PdfTextAlignment.center),
        );
        y += 22 + 6;
      }
      final subtitle = header.subtitle;
      if (subtitle != null && subtitle.isNotEmpty) {
        final subtitleFont = fonts.of(10, style: PdfFontStyle.italic);
        final subtitleText = fonts.drawable(subtitleFont, subtitle);
        final subtitleSize = subtitleFont.measureString(subtitleText);
        page.graphics.drawString(
          subtitleText,
          subtitleFont,
          bounds: Rect.fromLTWH(0, y, size.width, subtitleSize.height),
          format: PdfStringFormat(alignment: PdfTextAlignment.center),
        );
        y += subtitleSize.height + 6;
      }
      gridTop = y;
    } else if (title != null && title.isNotEmpty) {
      // Rendu historique, INCHANGÉ bit pour bit : titre seul, aligné par
      // défaut, décalage fixe de 28.
      final titleFont = fonts.of(16);
      page.graphics.drawString(
        fonts.drawable(titleFont, title),
        titleFont,
        bounds: Rect.fromLTWH(0, 0, size.width, 22),
      );
      gridTop = 28;
    }

    // Sans colonne : une page (+ titre éventuel) suffit (PDF valide).
    if (table.headers.isNotEmpty) {
      final gridFont = fonts.of(8);
      final grid = PdfGrid();
      grid.columns.add(count: table.headers.length);
      // En-tête répété sur chaque page auto-paginée.
      grid.repeatHeader = opts.repeatHeader;

      // Ligne d'en-tête.
      final header = grid.headers.add(1)[0];
      for (var c = 0; c < table.headers.length; c++) {
        header.cells[c].value =
            fonts.drawable(gridFont, table.headers[c]);
      }

      // Lignes de données.
      for (final rowValues in table.rows) {
        final row = grid.rows.add();
        for (var c = 0; c < rowValues.length; c++) {
          row.cells[c].value = fonts.drawable(gridFont, rowValues[c]);
        }
      }

      // Anti-rognage : police compacte + débordement
      // horizontal AUTORISÉ. `allowHorizontalOverflow = true` = mécanisme
      // Syncfusion documenté : les colonnes qui ne tiennent pas sur la largeur
      // de page sont rejouées dans une bande SOUS la précédente (chaque colonne
      // à sa largeur naturelle) — AUCUNE colonne n'est rognée ni écrasée, la
      // dernière colonne (en-tête ET valeur) est toujours rendue. Le paysage
      // (option) élargit la page et réduit le nombre de bandes.
      grid.style.font = gridFont;
      grid.style.allowHorizontalOverflow = true;

      grid.draw(
        page: page,
        bounds: Rect.fromLTWH(0, gridTop, size.width, size.height - gridTop),
      );
    }

    return Uint8List.fromList(document.saveSync());
  } finally {
    document.dispose();
  }
}

/// Polices du document : la TrueType fournie par l'hôte, sinon Helvetica.
///
/// Les deux familles échouent différemment sur un caractère absent, d'où deux
/// règles de mise en conformité ([drawable]) : une police standard **lève**,
/// une TrueType dessine une case vide sans rien signaler — sa couverture se
/// lit alors dans sa table `cmap`.
class _DocumentFonts {
  _DocumentFonts(Uint8List? bytes)
      : _bytes = bytes == null || bytes.isEmpty ? null : bytes;

  final Uint8List? _bytes;
  late final ZFontCoverage? _coverage =
      _bytes == null ? null : ZFontCoverage.parse(_bytes);

  /// Police de taille [size]. Des octets illisibles retombent sur Helvetica :
  /// le document reste produit.
  PdfFont of(double size, {PdfFontStyle style = PdfFontStyle.regular}) {
    final bytes = _bytes;
    if (bytes != null) {
      try {
        return PdfTrueTypeFont(bytes, size, style: style);
      } on Object {
        // Repli ci-dessous.
      }
    }
    return PdfStandardFont(PdfFontFamily.helvetica, size, style: style);
  }

  /// [text] tel que [font] sait le dessiner.
  String drawable(PdfFont font, String text) {
    if (font is PdfStandardFont) return zDrawableWithStandardFont(font, text);
    final coverage = _coverage;
    // Couverture illisible : la police de l'hôte garde le bénéfice du doute.
    if (coverage == null || coverage.coversAll(text)) return text;
    final sb = StringBuffer();
    for (final rune in text.runes) {
      if (ZFontCoverage.isLayoutCodePoint(rune) || coverage.covers(rune)) {
        sb.writeCharCode(rune);
      } else if (rune == 0x202F || rune == 0x2007 || rune == 0xA0) {
        // Blanc insécable absent de la police : l'insécable ordinaire s'il y
        // est, sinon une espace.
        sb.writeCharCode(coverage.covers(0xA0) ? 0xA0 : 0x20);
      } else {
        sb.write('?');
      }
    }
    return sb.toString();
  }
}
