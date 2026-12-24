/// Présentateur **par défaut pur-Flutter** — exécute le mode
/// [ZEditionPresentation] en **Flutter vanilla**.
///
/// [ZAdaptivePresenter] est la réécriture **neutre** (sans gestionnaire d'état
/// ni routeur) d'une présentation GetX ad hoc : les trois branches
/// `Get.to`/`Get.dialog`/`Get.bottomSheet` deviennent
/// `Navigator.push(MaterialPageRoute(...))` / `showDialog` /
/// `showModalBottomSheet` **natifs**, `Get.width`/`Get.height` deviennent
/// `MediaQuery.sizeOf(context)`, et les booléens `fullscreenDialog`/`dialog`
/// deviennent l'`enum` [ZEditionPresentation].
///
/// **Aucun manager (invariants AD-2/AD-15)** : ce fichier n'importe **NI**
/// `package:get/...` **NI** `go_router` **NI** aucun gestionnaire d'état — que
/// `package:material_ui`.
library;

import 'package:material_ui/material_ui.dart';

import '../domain/z_edition_presentation.dart';
import 'z_form_presenter.dart';
import 'z_implicit_dismiss_control.dart';
import 'z_sheet_frame.dart';
import 'z_sheet_keyboard_inset.dart';

/// Bornes d'écran par défaut de la présentation adaptative (dp) — **publiques**
/// pour qu'un binding qui implémente le port `ZFormPresenter` puisse s'aligner
/// sur la source plutôt que de la recopier localement (dialog ~ largeur
/// bornée, sheet ~ 90 % hauteur, dérivées de `MediaQuery.sizeOf` quand
/// `maxWidth`/`maxHeight` ne sont pas fournis).
abstract final class ZAdaptivePresenterDefaults {
  /// Largeur max (dp) d'une `dialog` : `min(largeurÉcran, 560)` (M3 medium).
  static const double dialogMaxWidth = 560;

  /// Fraction de la hauteur d'écran allouée par défaut à une bottom-sheet.
  static const double sheetMaxHeightFraction = 0.9;

  /// Opacité du rôle `ColorScheme.scrim` derrière une feuille ou un dialogue,
  /// en Material 3, quand le thème ne déclare aucun voile.
  ///
  /// C'est la valeur de `showModalBottomSheet` et de `showDialog`. Un
  /// présentateur qui ouvre ses propres routes l'emploie pour rendre le même
  /// voile.
  // Privée dans `material_ui` (`_DialogDefaultsM3`, `_BottomSheetDefaultsM3`),
  // donc recopiée. `zcrud_get/test/z_get_barrier_color_test.dart` la compare au
  // voile que ces deux fonctions rendent vraiment.
  static const double barrierOpacity = 0.32;
}

/// Présentateur **par défaut** : exécute chaque [ZEditionPresentation] via une
/// primitive Flutter **vanilla**. `const` (aucun état). Substituable par un
/// binding via le seam `ZFormPresenterScope`.
///
/// | `mode`   | Primitive Flutter                                            |
/// |----------|--------------------------------------------------------------|
/// | `page`   | `Navigator.push(MaterialPageRoute(fullscreenDialog: true))`  |
/// | `sheet`  | `showModalBottomSheet(isScrollControlled: true, ...)`        |
/// | `dialog` | `showDialog(→ Dialog + ConstrainedBox aux tailles max)`      |
class ZAdaptivePresenter implements ZFormPresenter, ZGuardedSheetDrag {
  /// Construit le présentateur par défaut. `const` — aucun champ mutable.
  const ZAdaptivePresenter();

  /// `true` : la feuille de `material_ui` se ferme par `Navigator.maybePop`,
  /// glissement compris.
  @override
  bool get guardsSheetDrag => true;

  @override
  Future<T?> present<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    required ZEditionPresentation mode,
    double? maxWidth,
    double? maxHeight,
    bool useSafeArea = true,
    bool barrierDismissible = true,
  }) =>
      // Voie HISTORIQUE : délègue avec `allowImplicitDismiss: true`, qui rend
      // l'arbre et les paramètres EXACTEMENT d'avant (`enableDrag` laissé à
      // `null` ⇒ défaut SDK). Garde d'identité d'arbre : cf.
      // `z_edition_chrome_identity_test.dart`.
      presentWithDismissControl<T>(
        context,
        builder: builder,
        mode: mode,
        maxWidth: maxWidth,
        maxHeight: maxHeight,
        useSafeArea: useSafeArea,
        barrierDismissible: barrierDismissible,
      );

  @override
  Future<T?> presentWithDismissControl<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    required ZEditionPresentation mode,
    double? maxWidth,
    double? maxHeight,
    bool useSafeArea = true,
    bool barrierDismissible = true,
    bool allowImplicitDismiss = true,
    bool isDismissible = true,
    ZSheetFrameSpec? sheetFrame,
  }) {
    // Switch EXHAUSTIF sur les 3 valeurs de l'enum ⇒ jamais de `throw`
    // (invariant AD-10).
    switch (mode) {
      case ZEditionPresentation.page:
        // Route pleine page — tailles max IGNORÉES (la page occupe l'écran),
        // `useSafeArea` IGNORÉ (aucune `SafeArea` n'est insérée, ni avec `true`
        // ni avec `false`), `barrierDismissible` et
        // `isDismissible` sans objet (une route pleine n'a pas de barrière),
        // `allowImplicitDismiss` et `sheetFrame` sans objet. Ces inerties sont
        // DÉCLARÉES au port et MESURÉES par la matrice de paramètres.
        return Navigator.of(context).push<T>(
          MaterialPageRoute<T>(
            builder: builder,
            fullscreenDialog: true,
          ),
        );

      case ZEditionPresentation.sheet:
        final screen = MediaQuery.sizeOf(context);
        final effectiveMaxHeight =
            maxHeight ?? screen.height * ZAdaptivePresenterDefaults.sheetMaxHeightFraction;
        // ── Feuille CONTRAINTE et ENCADRÉE ───────────────────────────────────
        //
        // Changement VISIBLE pour tout hôte passif, assumé : le défaut du
        // socle est une feuille plus étroite que l'écran, avec un
        // cadre. Un hôte qui veut l'ancien rendu le dit explicitement :
        // `sheetFrame: ZSheetFrameSpec(mode: ZSheetFrameMode.never)` (cadre) et
        // `sheetFrame: ZSheetFrameSpec(widthRatio: 1, maxWidth: double.infinity)`
        // (pleine largeur) — les deux réglages sont INDÉPENDANTS.
        //
        // `hasChrome: false` : ce presenter ne voit que le builder final ; la
        // collapse de `unlessChrome` est faite en amont par `presentEdition`,
        // seul endroit qui SAIT si un chrome a été déclaré.
        final ZSheetFrameMetrics frame =
            zSheetFrameMetricsOf(context, spec: sheetFrame, hasChrome: false);
        // `maxWidth` explicite (paramètre de `present`) reste PRIORITAIRE : il
        // était déjà la surcharge la plus haute.
        final double effectiveMaxWidth =
            maxWidth ?? frame.effectiveMaxWidth(screen.width);
        return showModalBottomSheet<T>(
          context: context,
          isScrollControlled: true,
          useSafeArea: useSafeArea,
          // Le glissement honore `PopScope` ici (cf. `guardsSheetDrag`) :
          // `presentEdition` ne demande donc plus `false` pour protéger la
          // saisie, seulement pour interdire toute sortie implicite. `true`
          // est le défaut de `showModalBottomSheet`.
          enableDrag: allowImplicitDismiss,
          // Voie ORTHOGONALE au glissement : `isDismissible` alimente
          // `ModalBottomSheetRoute.barrierDismissible` (SDK). `false` ⇒ le
          // tap sur la barrière ne déclenche même plus `maybePop`, donc le
          // garde d'abandon n'est PAS consulté — c'est « interdire », là où
          // `allowImplicitDismiss: false` dit « garder ». `true` (défaut SDK
          // et défaut du port) ⇒ arbre et comportement INCHANGÉS pour tout
          // hôte passif.
          isDismissible: isDismissible,
          // `null` quand le cadre est désactivé ⇒ AUCUNE `shape` imposée, donc
          // la résolution native du SDK (`thème > défauts M3`) est retrouvée
          // telle quelle (invariant AD-4 : `null` ⇒ absent de l'arbre).
          shape: frame.resolveShape(Theme.of(context).bottomSheetTheme.shape),
          constraints: BoxConstraints(
            maxHeight: effectiveMaxHeight,
            maxWidth: effectiveMaxWidth,
          ),
          // `isScrollControlled: true` (ci-dessus) transfère à l'appelant la
          // charge des encarts système : la feuille est posée au bas de
          // l'écran ENTIER, clavier compris. Mesuré : sans cette enveloppe, le
          // champ qui prend le focus reste à sa place et se retrouve SOUS le
          // clavier, hors de portée du défilement.
          //
          // Le rembourrage est pris DANS la boîte (`constraints` inchangées) :
          // à encart nul il vaut zéro, donc ni les contraintes de la route ni
          // la géométrie rendue ne bougent. `maxHeight` — celui de l'hôte
          // comme le défaut à 90 % — continue de borner la feuille ENTIÈRE,
          // réservation du clavier comprise.
          //
          // Retrancher l'encart de `effectiveMaxHeight` à la place serait
          // INERTE : mesuré, une feuille plus courte reste ancrée au bas de
          // l'écran, donc toujours sous le clavier. Et cumuler les deux
          // compterait l'encart DEUX fois.
          builder: (BuildContext sheetContext) =>
              ZSheetKeyboardInset(child: builder(sheetContext)),
        );

      case ZEditionPresentation.dialog:
        final screen = MediaQuery.sizeOf(context);
        final effectiveMaxWidth = maxWidth ??
            (screen.width < ZAdaptivePresenterDefaults.dialogMaxWidth
                ? screen.width
                : ZAdaptivePresenterDefaults.dialogMaxWidth);
        return showDialog<T>(
          context: context,
          useSafeArea: useSafeArea,
          barrierDismissible: barrierDismissible,
          builder: (ctx) => Dialog(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: effectiveMaxWidth,
                maxHeight: maxHeight ?? double.infinity,
              ),
              child: builder(ctx),
            ),
          ),
        );
    }
  }
}
