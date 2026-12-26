/// Contrôleur de formulaire **Flutter-natif** — brique de réactivité granulaire
/// (AD-2, objectif produit n°1).
///
/// Corrige par construction le bug de rafraîchissement GLOBAL du formulaire à
/// chaque frappe (jank, perte de focus, saut de curseur). `ZFormController` pose
/// la mécanique réactive sur laquelle `DynamicEdition` bâtit ses widgets
/// d'édition.
library;

import 'package:flutter/foundation.dart';

import '../domain/edition/z_derivation.dart';
import 'z_pending_input.dart';

/// Ce qu'un `ZFormController` contient à un instant : de quoi l'envoyer, puis
/// dire au formulaire ce qui a **réellement** été enregistré.
///
/// ```dart
/// if (!form.commitPendingInputs()) return form.revealErrors();
/// final ZFormSnapshot envoi = form.snapshot();
/// await service.enregistrer(envoi.values, envoi.removedFiles);
/// form.markPristine(saved: envoi); // la frappe faite entre-temps reste à enregistrer
/// ```
///
/// Se prend par `ZFormController.snapshot`. `ZEditionSubmitController` le fait
/// déjà.
@immutable
class ZFormSnapshot {
  const ZFormSnapshot._(this.values, this.removedFiles, this._revision);

  /// Valeurs écrites (`nom → valeur`), comme `ZFormController.values`. Immuable.
  final Map<String, Object?> values;

  /// Retraits de fichiers en attente, comme `ZFormController.removedFiles`.
  /// Immuable.
  final Map<String, List<Object>> removedFiles;

  /// `ZFormController.reseedRevision` au moment de la lecture.
  final int _revision;
}

/// Contrôleur d'un formulaire d'édition, réactif **par tranche de champ**.
///
/// Invariants (AD-2 — NON-NÉGOCIABLES) :
/// - **Une tranche = un [ValueNotifier] mémoïsé** : [fieldListenable] renvoie
///   TOUJOURS la même instance pour un `name` donné (créée une fois, jamais
///   recréée). C'est ce qui évite la recréation d'état au rebuild — cause racine
///   du bug historique.
/// - **[setValue] ne provoque JAMAIS de rebuild global** : écrire la valeur d'un
///   champ ne notifie QUE les listeners de la tranche de ce champ. Le
///   [ChangeNotifier] global (`notifyListeners()`) est réservé aux changements
///   **structurels** (ensemble/visibilité de champs — canal [visibleFields]).
/// - **Pas de ré-injection** : le contrôleur DÉTIENT la valeur ; il n'écrit
///   jamais dans un `TextEditingController` (`.text=`). La synchronisation
///   valeur↔`TextField` et la stabilité du `TextEditingController` relèvent du
///   widget de champ texte. Ici la saisie est à sens unique (`onChanged →
///   setValue`).
///
/// Aucun gestionnaire d'état n'est importé (AD-15) : seules les primitives
/// `package:flutter/foundation.dart` (`ChangeNotifier`/`ValueListenable`) sont
/// utilisées. Le branchement injection/cycle de vie passe par `ZcrudScope` / un
/// binding, jamais par une référence directe à un manager.
class ZFormController extends ChangeNotifier {
  /// Construit un contrôleur.
  ///
  /// [initialValues] pré-remplit des tranches (identité stable dès la
  /// construction). [visibleFields] fixe l'ensemble structurel initial ; à
  /// défaut il reprend les clés de [initialValues] (ou vide) — **amorçage de
  /// repli**, remplacé par l'ordre canonique du schéma dès qu'un
  /// `DynamicEdition` est monté (voir [hasExplicitVisibleFields]). Les tranches
  /// demandées ultérieurement via [fieldListenable] sont créées paresseusement
  /// et mémoïsées (voir [fieldListenable]).
  ZFormController({
    Map<String, Object?>? initialValues,
    List<String>? visibleFields,
  }) : hasExplicitVisibleFields = visibleFields != null {
    if (initialValues != null) {
      initialValues.forEach((name, value) {
        _slices[name] = ValueNotifier<Object?>(value);
        _baseline[name] = value;
      });
    }
    final initial =
        visibleFields ?? initialValues?.keys.toList(growable: false) ?? const <String>[];
    _visibleFields = ValueNotifier<List<String>>(
      List<String>.unmodifiable(initial),
    );
  }

  /// `true` ssi l'hôte a fourni `visibleFields` **à la construction**.
  /// C'est la SEULE information qui distingue un ensemble structurel
  /// **voulu par l'hôte** d'un amorçage de repli dérivé des clés de
  /// `initialValues` — le constructeur la perdait, ce qui rendait l'ordre
  /// d'affichage tributaire de l'ordre de la Map de persistance,
  /// **silencieusement**.
  ///
  /// `DynamicEdition` la lit pour décider s'il doit AMORCER `visibleFields` sur
  /// l'ordre canonique de son schéma (`fields`) : `false` ⇒ le schéma fait foi ;
  /// `true` ⇒ l'hôte est autoritaire, rien n'est réamorcé.
  ///
  /// Fixée une fois pour toutes : un [setVisibleFields] ultérieur (par l'hôte ou
  /// par le formulaire lui-même) ne la modifie PAS — sinon la première écriture
  /// du formulaire s'auto-déclarerait « explicite » et neutraliserait tout
  /// réamorçage sur changement de schéma.
  final bool hasExplicitVisibleFields;

  /// Registre `name → tranche` (identité stable ; jamais recréé pour un `name`).
  final Map<String, ValueNotifier<Object?>> _slices =
      <String, ValueNotifier<Object?>>{};

  /// Canal **structurel** : ensemble/ordre des champs visibles. C'est le SEUL
  /// signal qui déclenche `notifyListeners()` du contrôleur (voir
  /// [setVisibleFields]). Un [setValue] ne le modifie jamais.
  late final ValueNotifier<List<String>> _visibleFields;

  /// Empreinte de l'**état initial** (baseline) servant à dériver [isDirty].
  /// Capturée à la construction depuis `initialValues`, re-capturée
  /// par [markPristine]/[reseed], restaurée par [reset]. Pur-données (jamais un
  /// callback/Widget — AD-3).
  final Map<String, Object?> _baseline = <String, Object?>{};

  /// Ensemble des champs dont la valeur **s'écarte** de la baseline. [isDirty]
  /// en est dérivé (`isNotEmpty`) — permet un toggle au **flip** uniquement.
  final Set<String> _dirtyFields = <String>{};

  /// Canal *dirty* **dédié** : ne notifie JAMAIS les tranches ni
  /// le `notifyListeners()` global — un widget « bannière dirty » / « bouton
  /// enregistrer » n'écoute QUE ce `ValueListenable<bool>` (rebuild ciblé).
  final ValueNotifier<bool> _isDirty = ValueNotifier<bool>(false);

  /// Saisies affichées et pas encore écrites : `nom → propriétaire → saisie`.
  /// Le propriétaire est comparé par identité : deux montages du même champ ne
  /// s'effacent pas l'un l'autre.
  final Map<String, Map<Object, ZPendingInput>> _pendingInputs =
      <String, Map<Object, ZPendingInput>>{};

  /// `_pendingInputs.isNotEmpty`, en canal dédié.
  final ValueNotifier<bool> _hasPendingInput = ValueNotifier<bool>(false);

  /// `nom → message` des saisies de `_pendingInputs` qui ne peuvent pas être
  /// écrites, en canal dédié.
  final ValueNotifier<Map<String, String>> _pendingInputErrors =
      ValueNotifier<Map<String, String>>(const <String, String>{});

  /// `_isDirty || _hasPendingInput`, en canal dédié.
  final ValueNotifier<bool> _hasUnsavedChanges = ValueNotifier<bool>(false);

  /// Une écriture tardive (champ démonté après son formulaire) est sans effet.
  bool _disposed = false;

  /// Canal de **révélation d'erreurs** : époque incrémentée par la
  /// soumission agrégée en échec de validation pour révéler les messages de
  /// TOUTES les familles (y compris non-texte) SANS `Form`/`FormBuilder` global
  /// (AD-2). N'est PAS le canal structurel `visibleFields` (aucun
  /// `notifyListeners()` global). Remis à `0` par [reset].
  final ValueNotifier<int> _reveal = ValueNotifier<int>(0);

  /// Canal de **write-back externe** : révision incrémentée par
  /// [reset]/[reseed] pour signaler aux widgets à buffer d'édition interne
  /// (texte/signature/mini-CRUD/select bufferisé) de re-lire `valueOf` dans leur
  /// buffer — **uniquement hors focus** (jamais pendant un geste/frappe).
  final ValueNotifier<int> _reseedRevision = ValueNotifier<int>(0);

  /// Retourne la **tranche réactive** du champ [name].
  ///
  /// Renvoie TOUJOURS la même instance de [ValueListenable] pour un `name`
  /// donné (tranche stable). **`name` inconnu** : la tranche est créée
  /// paresseusement (valeur initiale `null`) puis mémoïsée : un formulaire
  /// dynamique ne connaît pas toujours ses champs à l'avance ; la création
  /// paresseuse évite un couplage d'ordre et un `throw` fragile. La
  /// composition structurelle (visibilité) reste gouvernée par
  /// [visibleFields], pas par la simple existence d'une tranche.
  ValueListenable<Object?> fieldListenable(String name) => _slice(name);

  ValueNotifier<Object?> _slice(String name) =>
      _slices.putIfAbsent(name, () => ValueNotifier<Object?>(null));

  /// Lit la valeur courante de la tranche [name] (`null` si jamais écrite).
  Object? valueOf(String name) => _slices[name]?.value;

  /// Amorce la tranche [name] avec [value] **uniquement si elle est ABSENTE**.
  ///
  /// C'est la voie par laquelle le moteur d'édition applique les
  /// `ZFieldSpec.defaultValue` déclarés : toute tranche que `initialValues` n'a
  /// **pas** fournie est amorcée avec le défaut de sa spec.
  ///
  /// ## Absent ≠ nul explicite
  ///
  /// Le discriminant est la **présence de la clé** dans `initialValues` (ou
  /// dans un [reseed]), jamais la valeur : une clé fournie avec `null`
  /// **explicite** est autoritaire et n'est PAS remplacée par le défaut — c'est
  /// la même distinction omis/`null` que le `copyWith` généré. Sont également
  /// préservées : une tranche déjà **saisie** ([isTouched]) et une tranche déjà
  /// **écrite** à une valeur non nulle (écriture programmatique de l'hôte).
  ///
  /// L'amorçage écrit la tranche **et** la baseline (le champ reste
  /// *pristine* : un défaut appliqué n'est pas une modification). Seuls les
  /// listeners de la tranche amorcée sont notifiés — jamais le canal global.
  /// Idempotent : une fois la baseline posée, les appels suivants sont no-op.
  void seedDefaultValue(String name, Object? value) {
    if (_baseline.containsKey(name)) return;
    if (_touched.contains(name)) return;
    final existing = _slices[name];
    if (existing != null && existing.value != null) return;
    _slice(name).value = value;
    _baseline[name] = value;
    _updateDirty(name, value);
  }

  /// Lit la valeur **baseline** (item d'origine persisté) de [name] — `null` si
  /// absente. Lecture seule **pure** de [_baseline] : aucune
  /// mutation, aucun canal réactif, aucun `notifyListeners()` (rebuild ciblé
  /// intact).
  ///
  /// C'est la source de `persistedValueOf` pour `evaluateZCondition` : une
  /// condition `source: ZValueSource.persisted` lit l'état **d'origine**,
  /// indépendamment d'une saisie en cours sur le champ homonyme (l'état
  /// persisté à l'ouverture du formulaire, distinct de l'état édité en cours).
  Object? baselineValueOf(String name) => _baseline[name];

  /// Révision ([reseedRevision]) du dernier [reseed] de chaque champ.
  final Map<String, int> _reseededAt = <String, int>{};

  /// Champs **touchés par l'utilisateur** : tout [setValue] dont `derived` vaut
  /// `false`. *Touché* ≠ *dirty* : revenir manuellement à la valeur
  /// d'origine efface le *dirty* mais PAS le *touché* (le champ a bien été
  /// saisi). Remis à zéro par [reset]/[reseed]/[markPristine].
  final Set<String> _touched = <String>{};

  /// `true` si l'utilisateur a écrit dans la tranche [name] depuis la dernière
  /// remise à zéro ([reset]/[reseed]/[markPristine]).
  ///
  /// Lecture **pure** (aucun canal réactif, rebuild ciblé intact). C'est le prédicat de
  /// `ZDerivationOverwrite.ifPristine` : le moteur de dérivation sait quelles
  /// écritures viennent de LUI (`derived: true`) ; tout le reste est une saisie.
  bool isTouched(String name) => _touched.contains(name);

  /// Registre des **retraits** de la famille fichier : `nom du champ → entrées
  /// que l'utilisateur a détachées du champ depuis l'ouverture du formulaire`.
  ///
  /// Vidé par [reset] / [reseed] / [markPristine], comme la baseline dont il
  /// est le pendant : ce qui n'est plus en cours d'édition n'a plus de retrait
  /// en attente.
  final Map<String, List<Object>> _removedFiles = <String, List<Object>>{};

  /// Consigne que [entry] a été **retirée** du champ [name].
  ///
  /// [entry] est ce que le champ tenait au moment du retrait : l'objet fichier
  /// (`AppFile`) quand il est connu — y compris pour une référence que le
  /// résolveur avait résolue —, sinon la **référence opaque** telle qu'elle
  /// était persistée. C'est cette forme-là qui est utile à l'appelant : elle
  /// désigne le fichier à effacer réellement.
  ///
  /// Écriture **pure** : aucun canal réactif n'est notifié (ni tranche, ni
  /// `notifyListeners()` global — invariant AD-2). Un retrait déjà consigné
  /// n'est pas dupliqué.
  ///
  /// Appelé par le champ fichier du moteur d'édition ; un hôte n'a normalement
  /// pas à l'appeler lui-même.
  void recordRemovedFile(String name, Object entry) {
    final list = _removedFiles.putIfAbsent(name, () => <Object>[]);
    if (list.contains(entry)) return;
    list.add(entry);
  }

  /// Entrées **retirées** du champ [name] depuis l'ouverture du formulaire,
  /// dans l'ordre des retraits. Liste **vide** quand rien n'a été retiré —
  /// jamais `null`.
  ///
  /// Lecture **pure** (aucun canal réactif, rebuild ciblé intact). La liste
  /// rendue est immuable.
  List<Object> removedFilesOf(String name) =>
      List<Object>.unmodifiable(_removedFiles[name] ?? const <Object>[]);

  /// Snapshot **immuable** de tous les retraits en attente
  /// (`nom du champ → entrées retirées`). Les champs sans retrait en sont
  /// absents.
  Map<String, List<Object>> get removedFiles =>
      Map<String, List<Object>>.unmodifiable(<String, List<Object>>{
        for (final e in _removedFiles.entries)
          if (e.value.isNotEmpty) e.key: List<Object>.unmodifiable(e.value),
      });

  /// Met à jour **exclusivement** la tranche du champ [name].
  ///
  /// Notifie UNIQUEMENT les listeners de `fieldListenable(name)` ; les autres
  /// tranches et le `ChangeNotifier` global ne sont PAS notifiés (aucun
  /// `notifyListeners()` global — rebuilds granulaires, AD-2). Poser la même
  /// valeur (`==`)
  /// est un no-op natif de [ValueNotifier] (pas de notification superflue).
  ///
  /// [derived] (défaut `false` ⇒ appelants existants inchangés) marque une
  /// écriture **du moteur de dérivation**, pas de l'utilisateur : elle ne rend
  /// pas le champ *touché* (voir [isTouched]). Les widgets d'édition appellent
  /// toujours la forme par défaut (`onChanged → setValue`).
  ///
  /// Sans effet une fois le contrôleur détruit ([dispose]).
  void setValue(String name, Object? value, {bool derived = false}) {
    if (_disposed) return;
    if (!derived) _touched.add(name);
    _slice(name).value = value;
    _updateDirty(name, value);
  }

  /// Remplace la valeur de [name] par **la même, écrite autrement** : un texte
  /// Markdown devenu Delta, un numéro mis au format international.
  ///
  /// Personne n'a rien saisi, donc un champ intact le reste : [isDirty] et
  /// [isTouched] ne changent pas, et sa valeur d'origine ([baselineValueOf])
  /// prend la nouvelle écriture. Un champ déjà modifié reste modifié et garde
  /// son origine.
  ///
  /// Sans effet une fois le contrôleur détruit ([dispose]).
  void normalizeValue(String name, Object? value) {
    if (_disposed) return;
    if (!_dirtyFields.contains(name)) _baseline[name] = value;
    _slice(name).value = value;
    _updateDirty(name, value);
  }

  /// Met à jour le suivi *dirty* pour le champ [name] passé à [value] et ne
  /// **toggle** [_isDirty] que si le booléen agrégé **change**. N'émet
  /// aucun `notifyListeners()` global ni notification de tranche tierce.
  void _updateDirty(String name, Object? value) {
    // Options, bornes ou lecture seule dérivées : personne ne les a saisies.
    if (ZDerivationChannels.isDerivedChannel(name)) return;
    final differs = value != _baseline[name];
    final was = _dirtyFields.contains(name);
    if (differs && !was) {
      _dirtyFields.add(name);
    } else if (!differs && was) {
      _dirtyFields.remove(name);
    }
    final now = _dirtyFields.isNotEmpty;
    if (now != _isDirty.value) _isDirty.value = now;
    _updateUnsavedChanges();
  }

  /// [ValueNotifier] ne notifie que si la valeur change : une frappe ne fait
  /// basculer ce canal qu'une fois.
  void _updateUnsavedChanges() =>
      _hasUnsavedChanges.value = _isDirty.value || _hasPendingInput.value;

  void _updatePendingInputs() {
    _hasPendingInput.value = _pendingInputs.isNotEmpty;
    _updateUnsavedChanges();
  }

  /// Seul le champ [name] a pu changer. La carte n'est remplacée que si son
  /// message change : frapper dans un champ illisible ne notifie personne.
  void _updatePendingInputError(String name) {
    final String? error = _pendingInputs[name]
        ?.values
        .map((ZPendingInput input) => input.error)
        .nonNulls
        .firstOrNull;
    final Map<String, String> current = _pendingInputErrors.value;
    if (error == current[name]) return;
    _pendingInputErrors.value = Map<String, String>.unmodifiable(
      <String, String>{
        for (final e in current.entries)
          if (e.key != name) e.key: e.value,
        name: ?error,
      },
    );
  }

  /// Snapshot **immuable** des valeurs de toutes les tranches (`name → valeur`),
  /// hors tranches compagnes du moteur de dérivation
  /// (`ZDerivationChannels.isDerivedChannel`).
  ///
  /// Données **pures** (jamais un `Widget`/`callback`/`BuildContext` — AD-3) :
  /// c'est cet objet qui est transmis au seam `onSubmit` (voir
  /// `ZEditionSubmitController`), jamais le contrôleur ni une tranche.
  ///
  /// Lecture **pure** : une saisie affichée et pas encore écrite n'y figure
  /// pas. Une voie d'enregistrement appelle d'abord [commitPendingInputs], et
  /// s'arrête s'il rend `false`.
  Map<String, Object?> get values => Map<String, Object?>.unmodifiable(
        <String, Object?>{
          for (final e in _slices.entries)
            if (!ZDerivationChannels.isDerivedChannel(e.key))
              e.key: e.value.value,
        },
      );

  /// Lit d'un coup ce qu'il faut envoyer, et retient l'instant de la lecture.
  ///
  /// À prendre juste avant un enregistrement qui dure, puis à rendre à
  /// [markPristine] quand il a réussi.
  ZFormSnapshot snapshot() =>
      ZFormSnapshot._(values, removedFiles, _reseedRevision.value);

  /// `ValueListenable<bool>` *dirty* **dédié** : `true` dès qu'au moins un
  /// champ s'écarte de la baseline ; revient à `false` quand tous y reviennent
  /// (ou après [reset]/[markPristine]). Écoute CIBLÉE (jamais le canal global).
  ///
  /// Ne regarde que les valeurs **écrites** : pour décider d'une fermeture,
  /// écouter [hasUnsavedChanges], qui compte aussi les saisies en attente.
  ValueListenable<bool> get isDirty => _isDirty;

  /// `true` tant qu'il y a quelque chose à perdre : une valeur écrite qui
  /// s'écarte de la baseline ([isDirty]) **ou** une saisie affichée et pas
  /// encore écrite ([hasPendingInput]).
  ///
  /// C'est le canal à écouter pour décider d'une fermeture (`PopScope`, bouton
  /// « Annuler », bannière « non enregistré »). Il ne notifie que lorsque sa
  /// valeur bascule, jamais à chaque frappe.
  ValueListenable<bool> get hasUnsavedChanges => _hasUnsavedChanges;

  /// `true` tant qu'au moins un champ signale une saisie en attente
  /// ([setPendingInput]). Ne notifie que lorsque sa valeur bascule.
  ValueListenable<bool> get hasPendingInput => _hasPendingInput;

  /// Saisies affichées qui **ne peuvent pas être écrites** : `nom du champ →
  /// message`, pour un nombre illisible ou une coordonnée incomplète
  /// (`ZPendingInput.error`). Carte immuable, vide si aucune ; ne notifie que
  /// lorsqu'elle change.
  ///
  /// Leur champ ne porte aucune valeur : enregistrer malgré elles la perdrait
  /// sans le dire. `ZEditionSubmitController`, `ZFormOnlyController`,
  /// `ZCrudScreen` et le « Suivant » de `ZStepperEdition` s'arrêtent donc tant
  /// que l'utilisateur ne les a ni corrigées ni effacées. Un hôte qui lit
  /// [values] lui-même fait de même :
  ///
  /// ```dart
  /// if (!form.commitPendingInputs()) {
  ///   form.revealErrors(); // chaque champ affiche son message
  ///   return;
  /// }
  /// await service.enregistrer(form.values);
  /// ```
  ValueListenable<Map<String, String>> get pendingInputErrors =>
      _pendingInputErrors;

  /// Noms des champs qui signalent une saisie en attente, dans l'ordre où ils
  /// l'ont signalée. Liste immuable, vide si aucun.
  List<String> get pendingInputNames =>
      List<String>.unmodifiable(_pendingInputs.keys);

  /// `true` si le champ [name] signale une saisie en attente.
  bool isInputPending(String name) => _pendingInputs.containsKey(name);

  /// Signale que le champ [name] **affiche** une saisie que sa tranche ne
  /// contient pas encore ; [input] `null` retire ce signal.
  ///
  /// [owner] identifie le widget qui signale (son `State`) : deux montages du
  /// même champ ont chacun leur signal, et aucun n'efface celui de l'autre.
  ///
  /// Un widget servi par le registre passe par
  /// `ZFieldWidgetContext.setPendingInput`, déjà lié à son champ et retiré à son
  /// démontage. Un widget qui détient le contrôleur appelle cette méthode et
  /// retire lui-même son signal dans `dispose`, hors construction de l'arbre
  /// (`zRunOutsideBuild`).
  ///
  /// Coût constant, idempotent, sans exception ; sans effet une fois le
  /// contrôleur détruit. Aucune tranche n'est notifiée.
  void setPendingInput(String name, Object owner, ZPendingInput? input) {
    if (_disposed) return;
    if (input != null) {
      (_pendingInputs[name] ??= Map<Object, ZPendingInput>.identity())[owner] =
          input;
    } else {
      final owners = _pendingInputs[name];
      if (owners == null || owners.remove(owner) == null) return;
      if (owners.isEmpty) _pendingInputs.remove(name);
    }
    _updatePendingInputError(name);
    _updatePendingInputs();
  }

  /// Écrit dans leurs tranches les saisies en attente qui peuvent l'être :
  /// toutes, ou celles des seuls champs [names].
  ///
  /// À appeler **avant** de lire [values], de valider ou de quitter une étape :
  /// le texte que l'utilisateur voit est alors celui qui part.
  /// `ZEditionSubmitController`, `ZFormOnlyController`, `ZStepperEdition` et le
  /// repli d'une section de `DynamicEdition` le font déjà.
  ///
  /// Rend `false` si l'une d'elles **ne peut pas** être écrite (illisible,
  /// incomplète) : elle reste en attente, [pendingInputErrors] dit pourquoi, et
  /// il ne faut pas enregistrer. [revealErrors] affiche alors les messages.
  ///
  /// - Un `commit` qui lève est rapporté (`FlutterError.reportError`), sa saisie
  ///   reste en attente et les autres sont écrites.
  /// - Une saisie écrite est retirée, sauf si son champ en a signalé une autre
  ///   entre-temps, ou si une partie n'a pas pu l'être (`ZPendingInput.error`).
  bool commitPendingInputs({Iterable<String>? names}) {
    if (_disposed) return true;
    // Une COPIE : un `commit` retire son signal, et peut en changer d'autres.
    for (final (String name, Object owner, ZPendingInput input)
        in _pendingInputsCopy()) {
      if (names != null && !names.contains(name)) continue;
      final commit = input.commit;
      if (commit == null || !identical(_pendingInputs[name]?[owner], input)) {
        continue;
      }
      if (!_guarded(commit, 'commitPendingInputs', name)) continue;
      if (input.error == null &&
          identical(_pendingInputs[name]?[owner], input)) {
        setPendingInput(name, owner, null);
      }
    }
    final Iterable<String> refused = _pendingInputErrors.value.keys;
    return names == null ? refused.isEmpty : !refused.any(names.contains);
  }

  List<(String, Object, ZPendingInput)> _pendingInputsCopy() =>
      <(String, Object, ZPendingInput)>[
        for (final byName in _pendingInputs.entries)
          for (final byOwner in byName.value.entries)
            (byName.key, byOwner.key, byOwner.value),
      ];

  /// Exécute [action] ; `false` si elle a levé (l'erreur est rapportée).
  static bool _guarded(VoidCallback action, String during, String name) {
    try {
      action();
      return true;
    } catch (error, stack) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'zcrud_core',
        context: ErrorDescription('during $during of field "$name"'),
      ));
      return false;
    }
  }

  /// Canal de révélation d'erreurs (époque). Les champs l'observent pour révéler
  /// leur message à une soumission agrégée en échec, texte comme non-texte.
  ValueListenable<int> get reveal => _reveal;

  /// Canal de write-back externe (révision) observé par les widgets à buffer
  /// interne pour se re-amorcer **hors focus** sur [reset]/[reseed].
  ValueListenable<int> get reseedRevision => _reseedRevision;

  /// Demande la **révélation** des erreurs de validation (incrémente l'époque).
  /// Appelé par la soumission agrégée en échec de validation.
  void revealErrors() => _reveal.value = _reveal.value + 1;

  /// Re-capture la **baseline** ⇒ [isDirty] repasse à `false`. À appeler après
  /// un enregistrement réussi. N'affecte NI la révélation NI la révision de
  /// re-seed.
  ///
  /// Sans argument, la baseline prend les valeurs **courantes** et les retraits
  /// de fichiers ([removedFilesOf]) sont oubliés : rien n'a pu changer depuis la
  /// lecture des valeurs.
  ///
  /// Quand l'enregistrement a pris du temps, passer dans [saved] ce qui a
  /// **réellement** été envoyé, lu par [snapshot] avant l'envoi. Ce qui a changé
  /// depuis reste à enregistrer : [isDirty] reste `true`, le champ reste touché
  /// ([isTouched]) et le fichier retiré reste en attente. Seul un [reseed] fait
  /// entre-temps est tenu pour enregistré : c'est la voie par laquelle écrire la
  /// réponse du serveur (un identifiant créé, un texte normalisé).
  ///
  /// Une saisie encore en attente ([hasPendingInput]) n'entre pas dans la
  /// baseline : elle reste signalée, et [hasUnsavedChanges] reste `true`.
  void markPristine({ZFormSnapshot? saved}) {
    // Pas de `clear` : une tranche née depuis la lecture garde sa baseline (un
    // défaut amorcé pendant l'envoi n'est pas une modification). Un champ
    // rechargé depuis la lecture tient déjà la sienne du serveur.
    (saved?.values ?? values).forEach((String name, Object? value) {
      if (saved != null && (_reseededAt[name] ?? 0) > saved._revision) return;
      _baseline[name] = value;
    });
    _dirtyFields
      ..clear()
      ..addAll(<String>[
        for (final MapEntry(key: name, value: slice) in _slices.entries)
          if (!ZDerivationChannels.isDerivedChannel(name) &&
              !identical(slice.value, _baseline[name]) &&
              slice.value != _baseline[name])
            name,
      ]);
    _touched.retainWhere(_dirtyFields.contains);
    if (saved == null) {
      _removedFiles.clear();
    } else {
      saved.removedFiles.forEach(
        (name, sent) => _removedFiles[name]?.removeWhere(sent.contains),
      );
    }
    _isDirty.value = _dirtyFields.isNotEmpty;
    _updateUnsavedChanges();
  }

  /// **Réinitialise** le formulaire à sa baseline courante : chaque tranche
  /// reprend sa valeur baseline, et l'état *dirty*, la révélation et les retraits
  /// de fichiers en attente ([removedFilesOf]) sont effacés. [reseedRevision] est
  /// notifiée **deux fois** : avant la restauration, pour fermer les écritures
  /// des sous-arbres remplacés ; après, pour que ses abonnés lisent l'état
  /// restauré. Les widgets bufferisés se re-amorcent **hors focus** sur la valeur
  /// restaurée.
  /// Une saisie en cours (champ focalisé) n'est pas écrasée : le re-amorçage est
  /// différé à la perte de focus par le widget.
  ///
  /// Les saisies affichées et pas encore écrites sont **abandonnées**, même
  /// pendant la frappe : chaque champ concerné remet son affichage sur la valeur
  /// restaurée (`ZPendingInput.discard`), puis leurs signaux sont oubliés.
  void reset() {
    // La révision passe AVANT la restauration. Une sous-liste encore montée
    // relit son sous-schéma quand une tranche sœur change : pendant la boucle,
    // elle réécrirait son agrégat d'avant la remise à zéro sur la baseline
    // restaurée. Ses voies d'écriture (`_reseedable`, z_field_widget.dart)
    // rejettent toute écriture dont la révision n'est plus la courante : elles
    // doivent la voir avant la première valeur qui bouge.
    _reseedRevision.value = _reseedRevision.value + 1;
    for (final entry in _slices.entries) {
      // Options, bornes et lecture seule dérivées suivent leurs sources.
      if (ZDerivationChannels.isDerivedChannel(entry.key)) continue;
      entry.value.value = _baseline[entry.key];
    }
    _dirtyFields.clear();
    _touched.clear();
    _removedFiles.clear();
    if (_isDirty.value) _isDirty.value = false;
    for (final (String name, _, ZPendingInput input) in _pendingInputsCopy()) {
      final discard = input.discard;
      if (discard != null) _guarded(discard, 'reset', name);
    }
    _pendingInputs.clear();
    if (_pendingInputErrors.value.isNotEmpty) {
      _pendingInputErrors.value = const <String, String>{};
    }
    _updatePendingInputs();
    _reveal.value = 0;
    // Seconde notification, après la restauration : un abonné lit l'état restauré.
    _reseedRevision.value = _reseedRevision.value + 1;
  }

  /// **Recharge** des valeurs EXTERNES autoritaires : écrit
  /// [values] dans les tranches, **re-définit la baseline** sur ces valeurs
  /// (⇒ non-dirty), puis re-amorce les widgets bufferisés hors focus.
  /// [reseedRevision] est notifiée **deux fois** : avant les écritures, pour
  /// fermer celles de l'ancien contenu ; après, pour que ses abonnés lisent
  /// l'état final. Sert le chargement asynchrone d'un enregistrement.
  /// Les retraits de fichiers en attente ([removedFilesOf]) sont effacés : ils
  /// portaient sur l'état remplacé.
  ///
  /// Une saisie affichée et pas encore écrite **reste signalée** : elle n'est
  /// pas dans les valeurs rechargées, et l'utilisateur la voit toujours. C'est
  /// son champ qui la retire quand il remplace son texte. Pour charger une autre
  /// fiche dans le même formulaire, appeler [reset] d'abord : il l'abandonne.
  ///
  /// C'est aussi la voie par laquelle un `onSubmit` écrit la réponse du
  /// serveur : une valeur rechargée est tenue pour enregistrée
  /// ([markPristine]).
  void reseed(Map<String, Object?> values) {
    // Première notification AVANT les écritures, comme dans [reset] : les voies
    // d'écriture de l'ancien contenu se ferment, et une sous-liste encore montée
    // qui relit son sous-schéma sur une tranche sœur ne réécrit plus sa saisie
    // d'avant le chargement. La seconde, en fin de méthode, publie l'état final :
    // la baseline a changé, et les conditions `persisted` la relisent.
    _reseedRevision.value = _reseedRevision.value + 1;
    values.forEach((name, value) {
      _slice(name).value = value;
      _baseline[name] = value;
      _reseededAt[name] = _reseedRevision.value + 1;
    });
    _dirtyFields.clear();
    _touched.clear();
    _removedFiles.clear();
    if (_isDirty.value) _isDirty.value = false;
    _updateUnsavedChanges();
    _reseedRevision.value = _reseedRevision.value + 1;
  }

  /// Canal **structurel** : liste ordonnée des champs visibles.
  ///
  /// Seul canal qui déclenche `notifyListeners()` du contrôleur (sert les
  /// champs conditionnels). Un [setValue] ne le modifie jamais.
  ValueListenable<List<String>> get visibleFields => _visibleFields;

  /// Remplace l'ensemble structurel des champs visibles.
  ///
  /// No-op si l'ensemble est inchangé (comparaison de liste). Sinon met à jour
  /// [visibleFields] ET déclenche le `notifyListeners()` global — le SEUL
  /// déclencheur global (invariant AD-2).
  void setVisibleFields(List<String> names) {
    final next = List<String>.unmodifiable(names);
    if (listEquals(_visibleFields.value, next)) return;
    _visibleFields.value = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final slice in _slices.values) {
      slice.dispose();
    }
    _slices.clear();
    _removedFiles.clear();
    _pendingInputs.clear();
    _visibleFields.dispose();
    _isDirty.dispose();
    _hasPendingInput.dispose();
    _pendingInputErrors.dispose();
    _hasUnsavedChanges.dispose();
    _reveal.dispose();
    _reseedRevision.dispose();
    super.dispose();
  }
}
