/// `ZIntlNumberDisplayFormatter` — implémentation **`intl`** du port
/// [ZNumberDisplayFormatter] de `zcrud_core`, précision imposée comprise
/// ([ZFixedNumberDisplayFormatter]).
///
/// Groupe les milliers et choisit le séparateur décimal **selon la locale** :
/// `1500000.5` s'affiche `1 500 000,5` en français, `1,500,000.5` en anglais,
/// `1.500.000,5` en allemand. Ces règles sont des **données de locale** (CLDR)
/// embarquées par `intl` : ce fichier n'écrit aucun séparateur.
///
/// ```dart
/// import 'package:zcrud_intl/zcrud_intl.dart';
///
/// ZcrudScope(
///   numberDisplayFormatter: const ZIntlNumberDisplayFormatter(),
///   child: …,
/// );
///
/// // Montants toujours à deux décimales :
/// const ZIntlNumberDisplayFormatter(
///   minimumFractionDigits: 2,
///   maximumFractionDigits: 2,
/// );
/// ```
///
/// ## Précision
///
/// Par défaut, celle du patron décimal de la locale : aucune décimale imposée,
/// trois au plus. `12.0` s'affiche `12`, `0.30000000000000004` s'affiche `0,3`
/// en français, `1.23456` s'affiche `1,235`. Les paramètres
/// [ZIntlNumberDisplayFormatter.minimumFractionDigits] et
/// [ZIntlNumberDisplayFormatter.maximumFractionDigits] la fixent.
///
/// Une précision **imposée par la déclaration affichée** — les décimales d'un
/// montant, `ZCurrencyFormat.decimalDigits` — l'emporte sur celle de
/// l'instance, dans les deux sens et zéros de fin compris : à quatre décimales,
/// `1234.56789` s'affiche `1 234,5679` en français et `1,234.5679` en anglais
/// ([ZIntlNumberDisplayFormatter.formatFixed]).
///
/// Une valeur négative qui s'arrondit à zéro à cette précision (`-0.0001`, et
/// `-0.0` lui-même) s'affiche comme zéro, sans signe.
///
/// ## Repli : ce que ce formateur rend à `null`
///
/// Rendre `null` délègue au **repli du socle**, la chaîne brute `'$value'`
/// (contrat du port). Ce formateur décline :
/// - une valeur **non finie** (`NaN`, infini) : aucune règle de groupement ni
///   de précision ne s'y applique, le socle l'affiche telle qu'elle est
///   stockée ;
/// - une valeur flottante de valeur absolue **supérieure ou égale à 2⁶³** :
///   `intl` ne la rend pas exactement (il la plafonne et affiche un autre
///   nombre) ;
/// - une étiquette de locale que `intl` ne connaît pas (`'zz'`, `''`) ;
/// - une précision imposée hors de 0 à 15 décimales.
///
/// Il ne lève jamais. Les valeurs `null` et non numériques ne l'atteignent pas
/// : le socle (`zNumberDisplayTextOf`) les rend brutes avant tout appel, et
/// convertit une chaîne numérique (`'1500000'`) avant de la lui confier.
///
/// [localeTag] `null` : la locale courante d'`intl` (`Intl.defaultLocale`,
/// sinon celle du système), relue à chaque appel.
///
/// ## Coût
///
/// Les `NumberFormat` sont mémoïsés par (locale, précision) dans un cache
/// partagé par toutes les instances : un appel n'en construit aucun dès que
/// sa locale a déjà servi. L'instance elle-même reste `const`.
library;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:intl/intl.dart';
import 'package:zcrud_core/domain.dart';

/// 2⁶³ : à partir de cette valeur absolue, `intl` ne rend plus un flottant
/// exactement — sa partie entière est plafonnée à l'entier 64 bits maximal
/// (mesuré sur `intl` 0.20 : `1e19` s'affiche `9 223 372 036 854 775 807`).
const double _exactMagnitudeLimit = 9223372036854775808.0;

/// Précision maximale acceptée. Un `double` porte 15 à 17 chiffres
/// significatifs ; au-delà de 18 décimales, `intl` déborde son calcul entier
/// et affiche un autre nombre (mesuré : `1500000.5` à 19 décimales s'affiche
/// `1,500,001.42…`).
const int _maxFractionDigits = 15;

/// Cache de bibliothèque, partagé par toutes les instances. Une entrée `null`
/// mémorise une locale que `intl` refuse : elle n'est pas retentée à chaque
/// cellule.
final Map<String, NumberFormat?> _formats = <String, NumberFormat?>{};

/// Nombre de constructions de `NumberFormat` tentées (mesure du cache).
int _creations = 0;

/// Plafond de sûreté : les clés sont bornées en pratique (locales de l'app ×
/// précisions déclarées), mais des étiquettes fabriquées dynamiquement ne
/// doivent pas faire fuir la mémoire.
const int _cacheCap = 64;

/// Séparateur des composantes de la clé : un caractère de CONTRÔLE, absent de
/// toute étiquette BCP-47, écrit en séquence d'échappement (jamais un octet
/// de contrôle brut dans la source).
const String _sep = '\u0001';

String _keyOf(String locale, int? minimum, int? maximum) =>
    '$locale$_sep${minimum ?? ''}$_sep${maximum ?? ''}';

/// Implémentation `intl` du port d'affichage des nombres.
///
/// **`const`-constructible** : l'hôte l'injecte en `const` dans `ZcrudScope`,
/// jamais reconstruite dans un `build`. Voir la documentation de bibliothèque
/// pour la précision, le repli et le coût.
class ZIntlNumberDisplayFormatter
    implements ZNumberDisplayFormatter, ZFixedNumberDisplayFormatter {
  /// Crée un formateur.
  ///
  /// [minimumFractionDigits] / [maximumFractionDigits] fixent la précision ;
  /// `null` garde celle du patron décimal de la locale (zéro à trois
  /// décimales). Chacun est compris entre 0 et 15 — au-delà, un flottant n'a
  /// plus de décimale significative à montrer, et `intl` finit par afficher
  /// un autre nombre — et le minimum ne dépasse pas le maximum. Une valeur
  /// hors de ces bornes est refusée par assertion (à la compilation pour une
  /// instance `const`).
  const ZIntlNumberDisplayFormatter({
    this.minimumFractionDigits,
    this.maximumFractionDigits,
  })  : assert(
          minimumFractionDigits == null ||
              (minimumFractionDigits >= 0 &&
                  minimumFractionDigits <= _maxFractionDigits),
          'minimumFractionDigits doit être compris entre 0 et 15',
        ),
        assert(
          maximumFractionDigits == null ||
              (maximumFractionDigits >= 0 &&
                  maximumFractionDigits <= _maxFractionDigits),
          'maximumFractionDigits doit être compris entre 0 et 15',
        ),
        assert(
          minimumFractionDigits == null ||
              maximumFractionDigits == null ||
              minimumFractionDigits <= maximumFractionDigits,
          'minimumFractionDigits ne doit pas dépasser maximumFractionDigits',
        );

  /// Nombre minimal de décimales affichées (complétées par des zéros), ou
  /// `null` pour celui de la locale (aucune).
  final int? minimumFractionDigits;

  /// Nombre maximal de décimales affichées (au-delà, la valeur est arrondie),
  /// ou `null` pour celui de la locale (trois).
  final int? maximumFractionDigits;

  @override
  String? format(num value, {String? localeTag}) => _render(
        value,
        localeTag: localeTag,
        minimum: minimumFractionDigits,
        maximum: maximumFractionDigits,
      );

  /// Rend [value] groupé et localisé avec exactement [fractionDigits]
  /// décimales, quelle que soit la précision de l'instance.
  ///
  /// `null` dans les mêmes cas que [format], et pour un [fractionDigits] hors
  /// de 0 à 15.
  @override
  String? formatFixed(
    num value, {
    required int fractionDigits,
    String? localeTag,
  }) {
    if (fractionDigits < 0 || fractionDigits > _maxFractionDigits) return null;
    return _render(
      value,
      localeTag: localeTag,
      minimum: fractionDigits,
      maximum: fractionDigits,
    );
  }

  static String? _render(
    num value, {
    required String? localeTag,
    required int? minimum,
    required int? maximum,
  }) {
    if (!value.isFinite) return null;
    if (value.abs() >= _exactMagnitudeLimit) return null;
    try {
      final formatter = _formatFor(
        localeTag ?? Intl.getCurrentLocale(),
        minimum,
        maximum,
      );
      if (formatter == null) return null;
      final out = formatter.format(value);
      if (value.isNegative) {
        // Un négatif qui s'arrondit à zéro (`-0.0001`, ou `-0.0`) ne doit pas
        // afficher un « -0 » : `intl` garde le signe de la valeur d'origine.
        final zero = formatter.format(0);
        if (formatter.format(-value) == zero) return zero;
      }
      // Chaîne vide ⇒ canal « je ne sais pas rendre » du port.
      return out.isEmpty ? null : out;
    } catch (_) {
      // Contrat du port : aucune exception ne remonte dans un `build`.
      return null;
    }
  }

  /// Le `NumberFormat` mémoïsé de [locale] entre [minimum] et [maximum]
  /// décimales, ou `null` si `intl` ne connaît pas [locale].
  static NumberFormat? _formatFor(String locale, int? minimum, int? maximum) {
    final key = _keyOf(locale, minimum, maximum);
    if (_formats.containsKey(key)) return _formats[key];
    _creations++;
    NumberFormat? formatter;
    try {
      formatter = NumberFormat.decimalPattern(locale);
      // Le maximum d'abord : chaque mutateur d'`intl` réajuste l'autre borne,
      // et l'appelant garantit minimum ≤ maximum (assertions du constructeur,
      // ou bornes égales).
      if (maximum != null) formatter.maximumFractionDigits = maximum;
      if (minimum != null) formatter.minimumFractionDigits = minimum;
    } catch (_) {
      // Étiquette inconnue (`'zz'`, `''`) : `intl` lève `ArgumentError`.
      formatter = null;
    }
    if (_formats.length >= _cacheCap) _formats.clear();
    return _formats[key] = formatter;
  }

  /// Égalité de **valeur** : deux formateurs de même précision rendent les
  /// mêmes textes et sont interchangeables. Une instance recréée à chaque
  /// `build` ne se présente donc pas comme un changement de format.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ZIntlNumberDisplayFormatter &&
          other.runtimeType == runtimeType &&
          other.minimumFractionDigits == minimumFractionDigits &&
          other.maximumFractionDigits == maximumFractionDigits;

  @override
  int get hashCode =>
      Object.hash(runtimeType, minimumFractionDigits, maximumFractionDigits);
}

/// Nombre de constructions de `NumberFormat` tentées depuis le dernier
/// [zDebugResetIntlNumberFormatterCache]. Réservé aux tests : il mesure le
/// cache, ce que la comparaison des seules sorties ne permet pas.
@visibleForTesting
int get zDebugIntlNumberFormatterCreations => _creations;

/// Vide le cache des formats et remet [zDebugIntlNumberFormatterCreations] à
/// zéro. Réservé aux tests.
@visibleForTesting
void zDebugResetIntlNumberFormatterCache() {
  _formats.clear();
  _creations = 0;
}
