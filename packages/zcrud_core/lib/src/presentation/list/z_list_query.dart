/// Moteur de requête de liste **neutre et in-memory** du cœur `zcrud_core`.
///
/// Recherche/filtre/tri/pagination (AD-8/AD-10/AD-16), en un moteur
/// **public, réutilisable et testé**, opérant sur des `ZListRow.cells`
/// (surface neutre) plutôt que sur des entités `T`. Sert de repli in-memory
/// (fake de test, backend sans moteur de requête natif).
///
/// **Neutre** : aucun `package:syncfusion`, aucun type backend, aucun
/// gestionnaire d'état. Seuls `package:flutter/foundation.dart` (`@immutable`) et
/// des types `zcrud_core` sont importés — cohérent avec la garde de pureté
/// `presentation/`.
library;

import 'package:flutter/foundation.dart';

import '../../domain/data/z_cursor.dart';
import '../../domain/data/z_data_request.dart';
import '../../domain/data/z_search_text.dart';
import '../../domain/edition/z_field_spec.dart';
import 'z_list_column.dart';
import 'z_list_render_request.dart';

/// **Ce que la recherche compare** au terme saisi.
///
/// Le domaine ([ZSearchScope]) dit *quelles* colonnes sont interrogées, le
/// pliage ([ZSearchFolding]) dit *ce qui est ignoré* en comparant ; le sujet
/// dit *quel texte* de chaque colonne est comparé.
///
/// Ce réglage n'est pas porté par `ZDataRequest` : le texte affiché naît des
/// formateurs de la liste, qu'aucune source ne connaît. Il se déclare au
/// listing (`ZListController.searchSubject`) ou se passe au moteur en mémoire
/// ([zApplyListRequest]).
enum ZSearchSubject {
  /// La valeur de la cellule, telle qu'elle est stockée (`true`, la clé d'un
  /// choix, une date ISO-8601, `1500000.0`). C'est le défaut.
  rawValue,

  /// Le texte de la cellule, **tel que la liste l'affiche** (« Oui », le
  /// libellé d'un choix, la date mise en forme par le port, « 1 500 000 »),
  /// colonnes non rendues comprises.
  ///
  /// Tout blanc y vaut l'espace du clavier, dans le texte comme dans le terme :
  /// un nombre groupé par des espaces insécables se trouve tel qu'il se lit.
  ///
  /// La comparaison se fait en mémoire : aucune source ne sait servir cette
  /// recherche, et un listing qui la déclare n'envoie pas le terme à sa source
  /// (voir `ZListController.searchSubject`).
  displayedText,
}

/// Texte **affiché** du champ [field] pour la ligne [row] — ce que la liste
/// peint dans la cellule. Fabriqué par [zListDisplayText].
typedef ZListDisplayText = String Function(ZFieldSpec field, ZListRow row);

/// Le texte de cellule de chaque champ de [fields], **tel que la liste
/// l'affiche** — colonnes non rendues comprises.
///
/// Chaque champ est mis en forme comme le ferait sa colonne dérivée par
/// `deriveColumns` sous la même [policy] et les mêmes seams [formatting], y
/// compris le format monétaire et le format recevant la ligne
/// (`ZListColumn.formatRow`). Les règles de **visibilité** de la [policy]
/// (`forceExclude`, types non tabulaires, `isId`) sont ignorées : un champ
/// absent de l'écran garde le texte qu'il aurait s'il y figurait. C'est ce qui
/// permet à une recherche sur le texte affiché d'interroger tout le schéma.
///
/// [formatting] se capture sous un arbre par `zListFormatOf(context)` — la même
/// voie que la liste, donc les mêmes textes. Omis, les textes sont ceux d'un
/// rendu sans arbre (voir `ZListFormat`).
///
/// Les colonnes sont dérivées **une fois**, à l'appel : la fonction rendue ne
/// fait ensuite qu'une recherche par nom et un formatage par cellule. À
/// refabriquer quand le schéma, la politique ou les seams changent.
///
/// Un champ inconnu de [fields] reçoit à la volée le formateur de son type.
ZListDisplayText zListDisplayText(
  List<ZFieldSpec> fields, {
  ZColumnPolicy? policy,
  ZListFormat formatting = const ZListFormat(),
}) {
  final overrides = policy?.overrides ?? const <String, ZColumnOverride>{};
  // Toutes les colonnes, sans filtre de visibilité : la dérivation est
  // EMPRUNTÉE à `deriveColumns` (inclusion forcée de chaque nom, sans
  // exclusion) plutôt que recopiée — le texte cherché ne peut donc pas
  // diverger du texte peint.
  List<ZListColumn> derive(List<ZFieldSpec> specs) => deriveColumns(
        specs,
        policy: ZColumnPolicy(
          forceInclude: <String>{for (final f in specs) f.name},
          overrides: overrides,
        ),
        formatting: formatting,
      );
  final columns = <String, ZListColumn>{};
  for (final column in derive(fields)) {
    columns.putIfAbsent(column.name, () => column);
  }
  return (ZFieldSpec field, ZListRow row) {
    final column = columns[field.name] ??
        (columns[field.name] = derive(<ZFieldSpec>[field]).single);
    return column.formatRow(row.cells[field.name], row.cells);
  };
}

/// Résultat **neutre** d'une passe de pagination : les [rows] de la page, le
/// [nextCursor] dérivé (ou `null` s'il n'y a plus de page) et [hasMore].
///
/// [nextCursor] est **non-null ssi** il reste des lignes au-delà de la page
/// courante (invariant : `hasMore == (nextCursor != null)`). Immuable ; égalité
/// de **valeur profonde** (helpers pur-Dart, aucun `package:collection`, AD-1).
@immutable
class ZListPage {
  /// Construit une page. [hasMore] doit rester cohérent avec [nextCursor].
  const ZListPage({
    required this.rows,
    this.nextCursor,
    this.hasMore = false,
  });

  /// Lignes de la page (déjà filtrées/recherchées/triées/tronquées).
  final List<ZListRow> rows;

  /// Curseur d'ancrage de la page suivante, ou `null` s'il n'y en a plus.
  final ZCursor? nextCursor;

  /// `true` s'il reste au moins une page après celle-ci.
  final bool hasMore;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ZListPage &&
          runtimeType == other.runtimeType &&
          hasMore == other.hasMore &&
          nextCursor == other.nextCursor &&
          _listEquals(rows, other.rows);

  @override
  int get hashCode =>
      Object.hash(runtimeType, Object.hashAll(rows), nextCursor, hasMore);

  @override
  String toString() =>
      'ZListPage(rows: ${rows.length}, hasMore: $hasMore, '
      'nextCursor: $nextCursor)';
}

/// Prédicat de **recherche sans accents** sur le schéma d'une liste.
///
/// (a) [term] vide/blanc → **match tous** (`true`) ; (b) sinon, replie le terme
/// ([zFoldDiacritics]) et teste `contains` sur le texte replié de chaque champ
/// **du domaine** [scope]. La valeur brute `row.cells[name]` est coercée en
/// `String` de façon neutre (`null → ''`, `Iterable →` éléments joints).
///
/// [scope] choisit le domaine : [ZSearchScope.searchableFields] (défaut) ne
/// consulte que les champs déclarés `searchable: true` — un champ non
/// `searchable` n'est alors **jamais** interrogé ; [ZSearchScope.allColumns]
/// consulte **toutes** les colonnes du [schema].
///
/// [folding] choisit la normalisation appliquée **des deux côtés** (terme et
/// valeur) : [ZSearchFolding.diacritics] par défaut,
/// [ZSearchFolding.diacriticsAndSpaces] pour ignorer aussi les blancs.
///
/// [subject] choisit le texte comparé : [ZSearchSubject.rawValue] (défaut) la
/// valeur coercée décrite plus haut ; [ZSearchSubject.displayedText] le texte
/// que [displayText] rend pour le champ — « oui » trouve alors une cellule
/// `true` affichée « Oui », et un choix se trouve par son libellé. Le domaine
/// reste le [schema] : une colonne masquée y est cherchée comme les autres.
///
/// Sans [displayText], ou pour une cellule dont [displayText] lève, la valeur
/// brute est comparée (AD-10) : la recherche ne lève jamais.
///
/// Sur le texte affiché, **tout blanc Unicode vaut l'espace du clavier**, des
/// deux côtés : un nombre que son port groupe par des espaces insécables ou
/// fines (« 1 500 000 ») est trouvé par « 1 500 000 » tapé au clavier. Il n'est
/// trouvé par « 1500000 » que si [folding] ignore aussi les blancs. La valeur
/// brute, elle, est comparée telle quelle.
bool zMatchesSearch(
  ZListRow row,
  String term, {
  required List<ZFieldSpec> schema,
  ZSearchScope scope = ZSearchScope.searchableFields,
  ZSearchFolding folding = ZSearchFolding.diacritics,
  ZSearchSubject subject = ZSearchSubject.rawValue,
  ZListDisplayText? displayText,
}) {
  final display = subject == ZSearchSubject.displayedText ? displayText : null;
  final foldedTerm = zFoldDiacritics(term.trim(), folding: folding);
  if (foldedTerm.isEmpty) return true;
  final folded = display == null ? foldedTerm : _unifySpaces(foldedTerm);
  final all = scope == ZSearchScope.allColumns;
  for (final field in schema) {
    if (!all && !field.searchable) continue;
    final text = display == null
        ? zFoldDiacritics(_coerceText(row.cells[field.name]), folding: folding)
        : _unifySpaces(
            zFoldDiacritics(
              _displayedOrRaw(display, field, row),
              folding: folding,
            ),
          );
    if (text.contains(folded)) return true;
  }
  return false;
}

/// Les blancs Unicode : `\s` les couvre tous (U+00A0, U+202F, U+2009, U+FEFF…)
/// sauf U+0085, que `String.trim` compte pourtant comme blanc.
final RegExp _anySpace = RegExp(r'[\s\u0085]');

/// Ramène chaque blanc de [text] à l'espace du clavier, un pour un.
String _unifySpaces(String text) => text.replaceAll(_anySpace, ' ');

/// Texte affiché de [field] pour [row], ou sa valeur brute coercée si le
/// formateur lève : un formateur d'application en défaut ne doit pas emporter
/// la recherche (AD-10).
String _displayedOrRaw(
  ZListDisplayText display,
  ZFieldSpec field,
  ZListRow row,
) {
  try {
    return display(field, row);
  } catch (_) {
    return _coerceText(row.cells[field.name]);
  }
}

/// Applique un [request] **entièrement en mémoire** à [rows] et retourne une
/// [ZListPage] (filtres → disjonctions → recherche → tri → saut curseur →
/// `take(limit)` → dérivation `nextCursor`/`hasMore`).
///
/// Les [ZDataRequest.filters] se composent en **conjonction** ; chaque
/// [ZFilterGroup] de [ZDataRequest.filterGroups] est ANDé au reste mais
/// résolu en **disjonction** de ses clauses (« cette valeur **ou** ce champ
/// absent »).
///
/// **Ce que ce moteur n'évalue jamais** : une clause déclarée
/// [ZFilter.servedBySource]. Elle vise une règle que seule la base sait
/// trancher — la ré-appliquer sur une cellule qui n'existe pas viderait le
/// listing au lieu de le filtrer. Elle est donc sautée en conjonction, et
/// retirée des clauses d'une disjonction (un groupe qui n'en contient que de
/// celles-là redevient inerte).
///
/// **Ce qu'il ordonne sans jamais retrancher** : une valeur absente est
/// **classée**, pas retirée — dernière en ordre croissant, première en
/// décroissant (la négation du même classement). Les booléens s'ordonnent
/// `false` avant `true` en ordre croissant. C'est la différence avec un
/// ordre servi par un backend documentaire, dont l'`orderBy` exclut
/// silencieusement les documents dépourvus du champ : le listing ordonné en
/// mémoire garde tout ce qu'il a lu.
///
/// **Ex æquo** : hors pagination, le tri est stable — les lignes de mêmes clés
/// gardent leur ordre d'entrée. Sous pagination ([ZDataRequest.limit] ou
/// [ZDataRequest.startAfter]), elles se départagent par `id` croissant, quel
/// que soit le sens du tri : c'est la règle du curseur, et la seule qui
/// garantisse qu'aucune ligne n'est perdue ni répétée d'une page à l'autre.
/// Sans clé de tri, l'ordre d'entrée est gardé dans les deux cas.
///
/// La sémantique du curseur (comparaison positionnelle par
/// `ZCursor.values` alignées sur `request.sorts`, `id` en départage,
/// `id: null` légitime, ancre introuvable gérée **gracieusement** — page vide
/// au-delà de la fin, sans exception) est celle qu'un backend réel doit
/// reproduire pour rester interchangeable avec ce repli. Aucune comparaison
/// ne lève (AD-10) : un type non comparable retombe sur « ne matche pas »
/// (filtre) ou « égal » (tri, stable).
///
/// [subject] et [displayText] choisissent le texte que la recherche compare
/// (voir [zMatchesSearch]) ; par défaut, la valeur brute. Filtres et tri
/// portent toujours sur les valeurs brutes.
ZListPage zApplyListRequest(
  List<ZListRow> rows,
  ZDataRequest request, {
  required List<ZFieldSpec> schema,
  ZSearchSubject subject = ZSearchSubject.rawValue,
  ZListDisplayText? displayText,
}) {
  // (1) Filtres (conjonction) sur les cellules brutes. Une clause déclarée
  // `ZFilter.servedBySource` est SAUTÉE : la source a promis de la servir, et
  // le champ qu'elle vise n'existe souvent pas sur la ligne (valeur calculée,
  // colonne non projetée) — la ré-appliquer ici ne la vérifierait pas, elle
  // viderait le listing.
  var result = rows;
  for (final filter in request.filters) {
    if (filter.sourceOnly) continue;
    result = <ZListRow>[
      for (final row in result)
        if (_matchesFilter(row, filter)) row,
    ];
  }
  // (1 bis) Disjonctions : chaque groupe est ANDé aux filtres et aux autres
  // groupes, mais ses clauses sont en OR — une ligne suffit à retenir dès
  // qu'une clause la retient. Un groupe SANS clause n'exprime aucune intention :
  // il est ignoré (il n'élargit ni ne restreint), là où le lire comme « ne
  // retenir personne » viderait le listing sans recours.
  for (final group in request.filterGroups) {
    if (group.isEmpty) continue;
    // Une clause servie par la source n'est pas jugeable ici : elle est
    // retirée du OR. Un groupe qui n'en contient que de celles-là n'a plus
    // aucune clause jugeable — il redevient inerte, plutôt que de vider le
    // listing sur une disjonction que le socle ne sait pas évaluer.
    final judged = <ZFilter>[
      for (final clause in group.clauses)
        if (!clause.sourceOnly) clause,
    ];
    if (judged.isEmpty) continue;
    result = <ZListRow>[
      for (final row in result)
        if (_matchesAnyFilter(row, judged)) row,
    ];
  }
  // (2) Recherche sans accents sur le domaine déclaré par la requête
  // (`searchable` par défaut) et avec la normalisation qu'elle déclare.
  final search = request.search;
  final folding = request.searchFolding;
  if (search != null &&
      zFoldDiacritics(search.trim(), folding: folding).isNotEmpty) {
    result = <ZListRow>[
      for (final row in result)
        if (zMatchesSearch(
          row,
          search,
          schema: schema,
          scope: request.searchScope,
          folding: folding,
          subject: subject,
          displayText: displayText,
        ))
          row,
    ];
  }
  // (3) Tri multi-clés (direction respectée ; `null` ordonné en dernier dans le
  // sens ascendant). Une requête PAGINÉE départage les ex æquo comme le fait le
  // saut curseur (étape 4) : départagés autrement ici et là, ceux qui
  // chevauchent une frontière de page seraient perdus ou répétés.
  result = _sortRows(
    result,
    request.sorts,
    tiesById: request.limit != null || request.startAfter != null,
  );
  // (4) Saut curseur : ignore les lignes situées AVANT l'ancre dans l'ordre
  // courant. Ancre introuvable → simple position d'ordre, jamais
  // d'exception.
  final cursor = request.startAfter;
  if (cursor != null) {
    result = _skipCursor(result, cursor, request.sorts);
  }
  // (5)+(6) Troncature + dérivation du nextCursor : non-null SSI il reste des
  // lignes après la page prise.
  final limit = request.limit;
  if (limit != null && result.length > limit) {
    final page = result.sublist(0, limit);
    return ZListPage(
      rows: page,
      nextCursor: zDeriveCursor(page.last, request.sorts),
      hasMore: true,
    );
  }
  return ZListPage(rows: result, nextCursor: null, hasMore: false);
}

/// Dérive le **curseur d'ancrage** d'une [row] pour les clés de tri [sorts] :
/// `values` = valeurs des clés de tri de la ligne (alignées positionnellement
/// sur [sorts]), `id` = identité opaque de la ligne. Boucle fermée avec
/// `ZDataRequest.startAfter`, sans jamais construire de type backend.
ZCursor zDeriveCursor(ZListRow row, List<ZSort> sorts) => ZCursor(
      values: <Object?>[for (final sort in sorts) row.cells[sort.field]],
      id: row.id,
    );

/// Coercition **neutre** d'une valeur opaque en texte (recherche) : `null → ''`,
/// `Iterable →` éléments coercés puis joints (espace), sinon `toString()`.
String _coerceText(Object? value) {
  if (value == null) return '';
  if (value is Iterable) return value.map(_coerceText).join(' ');
  return value.toString();
}

/// Évalue un [filter] sur `row.cells[filter.field]` pour chaque [ZFilterOp].
/// **Défensif** (AD-10) : une comparaison sur des types non comparables ne lève
/// jamais — elle retombe sur `false` (« ne matche pas »).
bool _matchesFilter(ZListRow row, ZFilter filter) {
  final value = row.cells[filter.field];
  switch (filter.op) {
    case ZFilterOp.eq:
      return value == filter.value;
    case ZFilterOp.neq:
      return value != filter.value;
    case ZFilterOp.lt:
      final c = _tryCompare(value, filter.value);
      return c != null && c < 0;
    case ZFilterOp.lte:
      final c = _tryCompare(value, filter.value);
      return c != null && c <= 0;
    case ZFilterOp.gt:
      final c = _tryCompare(value, filter.value);
      return c != null && c > 0;
    case ZFilterOp.gte:
      final c = _tryCompare(value, filter.value);
      return c != null && c >= 0;
    case ZFilterOp.contains:
      if (value is Iterable) return value.contains(filter.value);
      final needle = zFoldDiacritics(_coerceText(filter.value));
      // Opérande de sous-chaîne `null`/vide → filtre INDÉFINI, ne matche
      // RIEN (défensif AD-10). Sans cette garde, `_coerceText(null) == ''` et
      // `text.contains('')` serait toujours vrai → un `contains` à opérande nul
      // (erreur d'appel probable) matcherait TOUTES les lignes par accident.
      if (needle.isEmpty) return false;
      return zFoldDiacritics(_coerceText(value)).contains(needle);
    case ZFilterOp.isIn:
      return filter.value is List && (filter.value! as List).contains(value);
    case ZFilterOp.isNull:
      return value == null;
  }
}

/// `true` si **au moins un** des [clauses] retient [row] (disjonction).
///
/// Même défense qu'en conjonction (AD-10) : une clause dont la comparaison est
/// impossible retombe sur « ne matche pas » et laisse les autres décider — une
/// disjonction ne lève jamais.
bool _matchesAnyFilter(ZListRow row, List<ZFilter> clauses) {
  for (final clause in clauses) {
    if (_matchesFilter(row, clause)) return true;
  }
  return false;
}

/// Compare deux valeurs opaques de façon **défensive** : renvoie `null` si elles
/// ne sont pas comparables (types disjoints, non `Comparable`) — jamais
/// d'exception (AD-10). Les `num` sont comparés entre eux (int ↔ double).
int? _tryCompare(Object? a, Object? b) {
  if (a == null || b == null) return null;
  if (a is num && b is num) return a.compareTo(b);
  if (a is Comparable && a.runtimeType == b.runtimeType) {
    return a.compareTo(b);
  }
  return null;
}

/// Tri **stable** multi-clés : applique [sorts] dans l'ordre (départage par la
/// clé suivante), respecte `ZSortDirection`, et préserve l'ordre d'entrée pour
/// les lignes égales (décoration par index d'origine → tie-break final).
/// [tiesById] départage d'abord les lignes égales par `id` croissant, comme
/// [_compareToAnchor]. `null`
/// est traité comme la **plus grande** valeur (dernier en ascendant ; la
/// négation `desc` le place donc en tête — comportement documenté et stable).
List<ZListRow> _sortRows(
  List<ZListRow> rows,
  List<ZSort> sorts, {
  required bool tiesById,
}) {
  if (sorts.isEmpty) return rows;
  final indexed = <MapEntry<int, ZListRow>>[
    for (var i = 0; i < rows.length; i++) MapEntry<int, ZListRow>(i, rows[i]),
  ];
  indexed.sort((a, b) {
    for (final sort in sorts) {
      var c = _compareForSort(
        a.value.cells[sort.field],
        b.value.cells[sort.field],
      );
      if (sort.direction == ZSortDirection.desc) c = -c;
      if (c != 0) return c;
    }
    if (tiesById) {
      final byId = a.value.id.compareTo(b.value.id);
      if (byId != 0) return byId;
    }
    return a.key.compareTo(b.key); // stabilité : ordre d'entrée préservé
  });
  return <ZListRow>[for (final entry in indexed) entry.value];
}

/// Comparaison d'ordre **totale** (jamais d'exception) : `null` en dernier
/// (ascendant), booléens `false` avant `true`, non-comparables traités comme
/// égaux (stabilité préservée).
int _compareForSort(Object? a, Object? b) {
  if (a == null && b == null) return 0;
  if (a == null) return 1; // null en dernier (ascendant)
  if (b == null) return -1;
  // Un `bool` n'est pas `Comparable` : sans cette branche, une colonne
  // booléenne retomberait sur « égal » et son tri serait inerte. L'ordre
  // retenu (`false` avant `true`) est celui des sources documentaires et des
  // moteurs historiques (« Non » avant « Oui »). Branche réservée au tri et au
  // curseur : les filtres d'ordre (`lt`, `gt`…) restent sans prise sur un
  // booléen, comme avant.
  if (a is bool && b is bool) {
    return a == b ? 0 : (a ? 1 : -1);
  }
  return _tryCompare(a, b) ?? 0;
}

/// Saute au-delà de l'ancre [cursor] dans l'ordre courant. Sans clé de tri, seul
/// [ZCursor.id] peut ancrer (repli dégénéré : page 1 si l'ancre est
/// introuvable). Sinon, conserve les lignes **strictement après** l'ancre
/// (comparaison par `values`).
List<ZListRow> _skipCursor(
  List<ZListRow> rows,
  ZCursor cursor,
  List<ZSort> sorts,
) {
  if (sorts.isEmpty) {
    final anchor = rows.indexWhere((row) => row.id == cursor.id);
    return anchor >= 0 ? rows.sublist(anchor + 1) : rows;
  }
  return <ZListRow>[
    for (final row in rows)
      if (_compareToAnchor(row, cursor, sorts) > 0) row,
  ];
}

/// Compare [row] à l'ancre du [cursor] selon l'ordre [sorts] (départage `id`).
/// `> 0` si [row] est **strictement après** l'ancre (conservé), `< 0` si avant,
/// `0` si [row] EST l'ancre.
///
/// Le départage par `id` sur clés de tri égales n'est cohérent au
/// **raccord** `backendCursor → repli in-memory` que si un backend réel
/// ordonne AUSSI les ex æquo par `id`. Le contrat `ZCursor` l'impose (dernier
/// `orderBy(id)`) : **à garantir côté adaptateur backend**. Ici (moteur
/// neutre) le tie-break `id` est déjà déterministe.
int _compareToAnchor(ZListRow row, ZCursor cursor, List<ZSort> sorts) {
  final n =
      sorts.length < cursor.values.length ? sorts.length : cursor.values.length;
  for (var i = 0; i < n; i++) {
    final sort = sorts[i];
    var c = _compareForSort(row.cells[sort.field], cursor.values[i]);
    if (sort.direction == ZSortDirection.desc) c = -c;
    if (c != 0) return c;
  }
  // Égalité sur toutes les clés d'ordre → départage par `id` (si l'ancre en a).
  final cid = cursor.id;
  if (cid != null) return row.id.compareTo(cid);
  // `id: null` légitime : ancre traitée comme exacte (row non « après »).
  return 0;
}

/// Égalité **profonde** de deux listes (élément par élément), pur-Dart (évite
/// `package:collection` — AD-1 out-degree 0).
bool _listEquals(List<Object?> a, List<Object?> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
