/// `ZNumberDisplayFormatter` — **port neutre** de FORMATAGE D'AFFICHAGE d'un
/// nombre.
///
/// ## Le défaut fermé ici
///
/// Une valeur numérique est stockée telle quelle (`num`). Sans ce port, toutes
/// les voies de LECTURE du paquet la rendent par `'$value'` — `12.0` s'affiche
/// « 12.0 », `0.30000000000000004` s'affiche brut. La donnée est bonne ; seule
/// sa **projection** manque.
///
/// ## Pourquoi un port et pas un formatage en dur
///
/// Un rendu localisé de nombre (groupement des milliers, séparateur décimal,
/// précision) exige `package:intl` — le cœur n'en dépend jamais (invariant
/// AD-1) et n'invente **aucun format par défaut** (invariant FR-26). Le cœur
/// pose donc le **seam** ; l'implémentation localisée vit hors du cœur et est
/// injectée par `ZcrudScope(numberDisplayFormatter: …)`.
///
/// ## Repli DÉFINI (AD-10) — l'hôte passif ne bouge pas
///
/// Le repli est **la chaîne brute déjà rendue aujourd'hui** (`'$value'`), dans
/// **tous** les chemins dégradés :
/// - aucun port injecté ;
/// - valeur non numérique (`null`, chaîne libre, autre type) ;
/// - port qui retourne `null` (« je ne sais pas rendre cette valeur ») ou une
///   chaîne vide ;
/// - port qui **lève** (jamais d'exception propagée dans un `build`).
///
/// ⇒ **Le formatage est visible UNIQUEMENT pour l'hôte qui injecte le port.**
///
/// ## Portée
///
/// Le port formate le **nombre nu**. Les suffixes neutres déclarés par
/// `ZNumberConfig` (`%`, symbole monétaire) restent apposés par la voie de
/// lecture APRÈS ce formatage — le port n'a pas à les connaître.
library;

/// Port **abstrait** (neutre) de formatage d'affichage d'un nombre.
///
/// Contrat (AD-10) : [format] retourne la représentation lisible de [value], ou
/// `null` pour **déléguer au repli défini du socle** (la chaîne brute). Une
/// impl ne doit pas lever ; si elle lève, le socle replie de la même façon.
abstract class ZNumberDisplayFormatter {
  /// Constructeur `const` (impl concrètes immuables si possible).
  const ZNumberDisplayFormatter();

  /// Rend [value] pour l'affichage.
  ///
  /// [localeTag] est la BCP-47 de la locale ambiante (`fr-FR`, `en`), ou `null`
  /// si l'arbre n'en porte pas — l'impl choisit alors sa locale par défaut.
  ///
  /// Retourner `null` (ou une chaîne vide) ⇒ repli du socle (chaîne brute).
  String? format(num value, {String? localeTag});
}

/// Capacité **optionnelle** d'un [ZNumberDisplayFormatter] : rendre un nombre
/// avec un nombre de décimales **imposé par l'appelant**.
///
/// Un port a sa propre précision (trois décimales au plus, par exemple). Une
/// déclaration plus précise que lui — un montant à quatre décimales — y serait
/// arrondie. Un port qui implémente cette interface reçoit la précision voulue
/// et la rend, zéros de fin compris ; [zFixedNumberDisplayTextOf] l'appelle à
/// la place de [ZNumberDisplayFormatter.format].
///
/// ```dart
/// class MonPort implements ZNumberDisplayFormatter, ZFixedNumberDisplayFormatter {
///   const MonPort();
///   @override
///   String? format(num value, {String? localeTag}) => …;
///   @override
///   String? formatFixed(num value,
///           {required int fractionDigits, String? localeTag}) => …;
/// }
/// ```
abstract interface class ZFixedNumberDisplayFormatter {
  /// Rend [value] avec exactement [fractionDigits] décimales.
  ///
  /// Même contrat de repli que [ZNumberDisplayFormatter.format] : `null` (ou
  /// une chaîne vide) délègue au socle, et une implémentation ne lève pas.
  String? formatFixed(
    num value, {
    required int fractionDigits,
    String? localeTag,
  });
}

/// Rend [value] à [fractionDigits] décimales **déclarées**, en passant par le
/// port [formatter] sans jamais y perdre de décimale.
///
/// 1. [formatter] `null` ⇒ le nombre arrondi, brut (`1500.50`).
/// 2. Port capable de précision ([ZFixedNumberDisplayFormatter]) ⇒ son texte.
/// 3. Autre port ⇒ il reçoit le nombre **déjà arrondi**. Lui seul décide de
///    montrer ou non les zéros de fin (`1 500,5` pour `1500.50`).
/// 4. **Repli** : si le texte de ce port ne porte plus une décimale non nulle
///    déclarée (`1,235` pour `1.2346`), le nombre arrondi est rendu brut
///    (`1.2346`) — exact, mais sans groupement ni séparateur de la locale. Un
///    port qui veut garder sa mise en forme implémente
///    [ZFixedNumberDisplayFormatter].
///
/// Le repli ne juge que ce qu'il sait lire. Il fait confiance au port quand son
/// texte abrège la partie entière (`1,5 M`) ou n'emploie pas les chiffres
/// `0`–`9`. Ne lève pas pour [fractionDigits] entre 0 et 20 (AD-10).
String zFixedNumberDisplayTextOf(
  ZNumberDisplayFormatter? formatter,
  num value, {
  required int fractionDigits,
  String? localeTag,
}) {
  final fixed = value.toStringAsFixed(fractionDigits);
  if (formatter == null) return fixed;
  if (formatter is ZFixedNumberDisplayFormatter) {
    try {
      final text = (formatter as ZFixedNumberDisplayFormatter).formatFixed(
        value,
        fractionDigits: fractionDigits,
        localeTag: localeTag,
      );
      if (text != null && text.isNotEmpty) return text;
    } catch (_) {
      // AD-10 : une capacité qui lève est une capacité absente.
    }
  }
  final text = zNumberDisplayTextOf(formatter, fixed, localeTag: localeTag);
  return _losesDecimals(text, fixed) ? fixed : text;
}

/// [text] a-t-il perdu une décimale NON NULLE de [fixed] (`toStringAsFixed`) ?
///
/// La comparaison porte sur la suite des chiffres : elle ignore séparateurs et
/// groupement, donc ne suppose aucune locale. Les zéros de fin ne comptent pas
/// (le port est libre de les taire), ceux de tête non plus (`,5` vaut `0,5`).
bool _losesDecimals(String text, String fixed) {
  final parts = fixed.split('.');
  if (parts.length != 2) return false;
  final fraction = parts[1].replaceFirst(RegExp(r'0+$'), '');
  if (fraction.isEmpty) return false;
  final notDigit = RegExp('[^0-9]');
  final integer =
      parts[0].replaceAll(notDigit, '').replaceFirst(RegExp('^0+'), '');
  final shown = text.replaceAll(notDigit, '');
  // Rien de lisible, ou moins de chiffres que la seule partie entière : autre
  // système de chiffres, ou nombre abrégé. C'est un choix du port, pas une
  // perte de précision.
  if (shown.isEmpty || shown.length < integer.length) return false;
  final expected = '$integer$fraction'.replaceFirst(RegExp('^0+'), '');
  return !shown.contains(expected);
}

/// Applique le port [formatter] à [value] et **replie sur la chaîne brute**
/// dans tous les chemins dégradés (cf. dartdoc de bibliothèque, AD-10).
///
/// **Source UNIQUE de la règle de repli** — pur-Dart, sans `BuildContext` :
/// partagée entre la fiche de lecture et le résumé de sous-liste (qui lisent le
/// port dans le `ZcrudScope`), et réutilisable par une voie headless qui reçoit
/// le port déjà capturé. Aucune voie ne possède sa propre copie du repli.
///
/// [formatter] `null` ⇒ chaîne brute (hôte passif strictement immobile). Une
/// valeur non-`num` qui se parse en nombre (`'12.5'`) est routée vers le port ;
/// tout le reste rend `'$value'`.
String zNumberDisplayTextOf(
  ZNumberDisplayFormatter? formatter,
  Object? value, {
  String? localeTag,
}) {
  final raw = '$value';
  if (formatter == null) return raw;
  final num? n = value is num ? value : num.tryParse(raw.trim());
  if (n == null) return raw;
  try {
    final formatted = formatter.format(n, localeTag: localeTag);
    if (formatted == null || formatted.isEmpty) return raw;
    return formatted;
  } catch (_) {
    // AD-10 : un port hôte qui lève ne fait jamais échouer un `build`.
    return raw;
  }
}
