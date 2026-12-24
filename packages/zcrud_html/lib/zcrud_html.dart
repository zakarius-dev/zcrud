/// Champ HTML riche de zcrud : édition visuelle et lecture, format persisté
/// HTML `String`.
///
/// L'édition est native (aucun moteur web, toutes plateformes) et **ne perd
/// rien** : ce que l'éditeur ne sait pas présenter — tableau, image, classe,
/// style inconnu — est conservé et réémis tel quel, et un contenu que l'usager
/// n'a pas modifié n'est jamais réécrit.
///
/// **Enrôlement** : [registerZHtmlFields] enregistre les `kind` `html` et
/// `inlineHtml` sur un `ZWidgetRegistry` injecté. Ces `kind` sont **exclusifs**
/// avec ceux de `zcrud_markdown` : l'application choisit une seule voie, et une
/// collision lève une erreur à l'enregistrement.
///
/// Aucun type d'une dépendance tierce n'apparaît dans cette API (invariants
/// AD-1 et AD-40).
library;

export 'src/presentation/z_html_view.dart' show ZHtmlView;
export 'src/presentation/z_html_wysiwyg_registration.dart'
    show registerZHtmlFields;
