/// `ZCurrencyField` — **champ d'édition devise** (invariants AD-2, AD-4,
/// AD-13, AD-10).
///
/// Il n'existe **aucune** valeur `EditionFieldType.currency` (cœur figé,
/// invariant AD-1), donc ce champ est **composable** : une app le fournit
/// dans ses formulaires via [ZCurrencyField.builder]
/// (`ZFieldWidgetBuilder`), enregistrable sous un `kind` de son choix. Il
/// émet soit le **code devise ISO 4217 `String`** (mode par défaut), soit
/// un [ZMoney] (couple montant+devise) quand un montant est saisi
/// ([showAmount]).
///
/// *Le montant **seul** reste servi par le champ `number` du cœur +
/// `ZNumberConfig(isCurrency: true)` ; ce champ fournit le **sélecteur de
/// code devise** qui le complète.*
///
/// **Invariant AD-2** : le contrôleur de montant est créé **1×**
/// (`initState`), disposé, jamais recréé ni ré-injecté pendant la frappe
/// (sync guardée hors focus). Le sélecteur de code réutilise le picker
/// inline générique (a11y/RTL factorisés).
///
/// **Montant illisible** (« 12, ») : la tranche ne porte aucun montant. Le texte
/// reste à l'écran et le champ le signale au formulaire
/// (`ZFieldWidgetContext.setPendingInput`) : fermer demande confirmation, et
/// l'enregistrement est refusé avec un message sous le champ.
///
/// **Invariant AD-4** : catalogue capturé par closure ; défaut de devise
/// lu **par champ** via `ctx.field.config`
/// ([ZIntlFieldConfig.defaultCurrencyCode]).
///
/// **Décoration thémée du cœur.** Ce champ suit la même convention de
/// décoration que `phoneNumber`/`country`/`address` : pas de décoration
/// nue, pas de libellé en double, pas de `Padding` qu'aucun champ du cœur
/// ne pose. Le traitement est **choisi selon sa forme réelle** — deux
/// conventions possibles, jamais une troisième :
///  * **[showAmount] == false** (défaut): le champ ne rend qu'**une** commande
///    ⇒ convention `country`. Le sélecteur est décoré par [zFieldDecoration] et
///    porte le libellé du champ, **flottant**, une seule fois. Le
///    `Text(resolvedLabel)` externe, le `Semantics(container:)` et le
///    `Padding(ZcrudTheme.fieldPadding)` sont retirés;
///  * **[showAmount] == true**: le champ est un **groupe** (code + montant)
///    ⇒ convention `address`. Le libellé du champ reste un **en-tête**, rendu
///    par le `ZFieldLabel` du cœur et **décoratif** (`ExcludeSemantics`, le
///    nœud conteneur l'annonce déjà); les deux sous-champs gardent leur
///    libellé propre (« Devise », « Montant ») et ne sont **jamais** `bare`.
///
/// `fieldSize == large` ⇒ mode `bare`: le libellé du champ est porté par
/// `ZLargeFieldCard` et n'est **ni rendu ni annoncé** ici.
library;

import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

import '../data/z_currency_catalog.dart';
import '../domain/z_currency_info.dart';
import '../domain/z_intl_field_config.dart';
import '../domain/z_money.dart';
import 'z_option_picker_field.dart';

/// Champ d'édition devise (sélecteur de code ISO 4217 + montant optionnel).
class ZCurrencyField extends StatefulWidget {
  /// Construit le champ pour [ctx]. [catalog] alimente le sélecteur de code
  /// (injecté par closure de [builder]). [showAmount] active le champ montant
  /// (émet alors un [ZMoney] plutôt qu'un code `String`).
  const ZCurrencyField({
    required this.ctx,
    required this.catalog,
    this.showAmount = false,
    this.onInit,
    this.onBuild,
    this.openController,
    super.key,
  });

  /// Contexte du champ (`ctx.value` = code devise `String` OU [ZMoney] courant,
  /// `ctx.onChanged` = écriture de la tranche).
  final ZFieldWidgetContext ctx;

  /// Catalogue devise (paresseux + caché) capturé par closure (AD-4).
  final ZCurrencyCatalog catalog;

  /// Affiche un champ montant → émet un [ZMoney] (sinon code `String` seul).
  final bool showAmount;

  /// Hook de test: appelé UNE FOIS en `initState`.
  @visibleForTesting
  final VoidCallback? onInit;

  /// Hook de test: appelé à chaque (re)build (compteur ciblé).
  @visibleForTesting
  final VoidCallback? onBuild;

  /// Commande **optionnelle** du déploiement du sélecteur depuis l'hôte (AD-4).
  ///
  /// `null` ⇒ comportement **strictement inchangé**. Fourni ⇒ il devient la
  /// **source de vérité** de l'ouverture: l'hôte peut déplier le sélecteur
  /// (retour de validation pointant ce champ, bouton « choisir » placé ailleurs,
  /// restauration d'état) **et** le replier (navigation).
  ///
  /// Doit être possédé **hors `build`** (`ZDisplayStateOwnerMixin`) et
  /// **propre à ce montage**: c'est pourquoi il n'est PAS exposé par
  /// `builder()`, qui sert *toutes* les instances du même `kind` et partagerait
  /// donc un unique contrôleur entre plusieurs champs.
  final ZToggleController? openController;

  /// Fabrique un [ZFieldWidgetBuilder] enregistrable sous un `kind` au
  /// choix de l'app. Le [catalog] est capturé par closure (immuable,
  /// partageable) ; chaque montage crée SON contrôleur de montant
  /// (par-montage).
  static ZFieldWidgetBuilder builder({
    ZCurrencyCatalog? catalog,
    bool showAmount = false,
    VoidCallback? onInit,
    VoidCallback? onBuild,
  }) {
    final cat = catalog ?? sharedDefaultCurrencyCatalog();
    return (BuildContext context, ZFieldWidgetContext ctx) => ZCurrencyField(
          ctx: ctx,
          catalog: cat,
          showAmount: showAmount,
          onInit: onInit,
          onBuild: onBuild,
        );
  }

  @override
  State<ZCurrencyField> createState() => _ZCurrencyFieldState();
}

class _ZCurrencyFieldState extends State<ZCurrencyField> {
  /// Contrôleur du montant — créé 1× (`initState`), jamais recréé (AD-2).
  late final TextEditingController _amountController;

  /// Focus du montant — oracle de la sync guardée.
  late final FocusNode _amountFocus;

  /// Code devise sélectionné (état local possédé).
  String? _code;

  /// Devise et montant affichés : les derniers émis, ou les derniers reçus du
  /// formulaire. Le montant est `null` tant que le texte n'en est pas un.
  (String?, num?) _shown = (null, null);

  /// Le texte affiché n'est pas un montant : il n'est pas dans la valeur.
  bool _pending = false;

  /// Le montant affiché ne vaut plus : abandonné, ou remplacé de l'extérieur,
  /// pendant que le champ avait le foyer. Relu à la sortie du champ, sauf si
  /// l'usager reprend sa saisie d'ici là.
  bool _reloadOnBlur = false;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController();
    _amountFocus = FocusNode()..addListener(_onFocusChanged);
    _show(_decode(widget.ctx.value));
    // Chargement paresseux du catalogue: rebuild LOCAL une fois résolu.
    if (!widget.catalog.isLoaded) {
      widget.catalog.load().then((_) {
        if (mounted) setState(() {});
      });
    }
    widget.onInit?.call();
  }

  @override
  void didUpdateWidget(covariant ZCurrencyField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final external = _decode(widget.ctx.value);
    // Notre propre écho, ou une simple reconstruction : réécrire le montant
    // effacerait un texte illisible.
    if (external == _shown) return;
    // SYNC GUARDÉE (AD-2): reflet d'une valeur EXTERNE hors focus uniquement.
    if (_amountFocus.hasFocus) {
      _reloadOnBlur = true;
    } else {
      _show(external);
    }
  }

  void _show((String?, num?) value) {
    _shown = value;
    _reloadOnBlur = false;
    final (String? code, num? amount) = value;
    _code = code ?? _config?.defaultCurrencyCode;
    final text = amount == null ? '' : _fmt(amount);
    if (_amountController.text != text) _amountController.text = text;
    _setPending(false);
  }

  /// Signale au formulaire que le montant affiché n'est pas écrit, ou ne l'est
  /// plus. Il ne peut pas l'être : ce n'est pas un nombre.
  void _setPending(bool value) {
    if (value == _pending) return;
    _pending = value;
    widget.ctx.setPendingInput?.call(
      value
          ? ZPendingInput.invalid(
              label(context, 'invalidNumber'),
              discard: _discard,
            )
          : null,
    );
  }

  /// Abandonne le texte non écrit. Un champ qui a le foyer garde son texte et
  /// reprend la valeur du formulaire quand il le perd.
  void _discard() {
    if (_amountFocus.hasFocus) {
      _reloadOnBlur = true;
      _setPending(false);
    } else {
      _show(_decode(widget.ctx.value));
    }
  }

  void _onFocusChanged() {
    if (_reloadOnBlur && !_amountFocus.hasFocus) {
      setState(() => _show(_decode(widget.ctx.value)));
    }
  }

  @override
  void dispose() {
    _setPending(false); // le texte part avec le champ.
    // Anti-fuite (learning E5).
    _amountController.dispose();
    _amountFocus.dispose();
    super.dispose();
  }

  ZIntlFieldConfig? get _config {
    final c = widget.ctx.field.config;
    return c is ZIntlFieldConfig ? c : null;
  }

  /// Lecture défensive (AD-10): code depuis un `String`, un [ZMoney] ou une map.
  String? _codeOf(Object? value) {
    if (value is String) return value.isEmpty ? null : value;
    if (value is ZMoney) return value.currencyCode;
    return ZMoney.fromMapSafe(value)?.currencyCode;
  }

  num? _amountOf(Object? value) {
    if (value is ZMoney) return value.amount;
    return ZMoney.fromMapSafe(value)?.amount;
  }

  (String?, num?) _decode(Object? value) => (_codeOf(value), _amountOf(value));

  static String _fmt(num v) => v == v.roundToDouble() && v.abs() < 1e15
      ? v.toInt().toString()
      : v.toString();

  /// Voie unique (AD-2): émet le code devise (ou un [ZMoney] si [showAmount]).
  void _emit() {
    final code = _code;
    final Object? value;
    if (widget.showAmount) {
      final parsed = num.tryParse(_amountController.text.trim());
      final amount = (parsed != null && parsed.isFinite) ? parsed : null;
      final money = ZMoney(currencyCode: code, amount: amount);
      value = money.isEmpty ? null : money;
    } else {
      value = (code == null || code.isEmpty) ? null : code;
    }
    _shown = _decode(value);
    _reloadOnBlur = false;
    // Signaler AVANT d'écrire sans montant, retirer APRÈS l'avoir écrit : le
    // formulaire ne paraît jamais enregistré entre les deux.
    final bool pending = widget.showAmount &&
        _shown.$2 == null &&
        _amountController.text.trim().isNotEmpty;
    if (pending) _setPending(true);
    widget.ctx.onChanged(value);
    if (!pending) _setPending(false);
  }

  void _onCurrencySelected(ZCurrencyInfo info) {
    setState(() => _code = info.code);
    _emit();
  }

  /// Rendu `bare` — dérivé de la spec **exactement comme le dispatcher du cœur**
  /// et `ZDecoratedFieldTrigger` (`fieldSize == large`).
  bool get _bare => widget.ctx.field.fieldSize == ZFieldSize.large;

  @override
  Widget build(BuildContext context) {
    widget.onBuild?.call();
    final theme = ZcrudTheme.of(context);
    final field = widget.ctx.field;
    final resolvedLabel = label(
      context,
      field.label ?? field.name,
      fallback: field.label ?? field.name,
    );
    final bare = _bare;
    // Champ simple : parité avec `country`. La seule commande rendue porte
    // le libellé du champ, flottant, une seule fois.
    if (!widget.showAmount) {
      return _picker(
        resolvedLabel,
        zFieldDecoration(context, field, bare: bare),
      );
    }
    // Groupe (code + montant) : parité avec `address`. Aucune saisie
    // unique à qui accrocher le libellé du groupe ⇒ en-tête
    // `ZFieldLabel` du cœur, DÉCORATIF (le nœud conteneur l'annonce déjà: sans
    // `ExcludeSemantics` il se fondrait dedans et serait annoncé deux fois).
    final currencyLabel = label(context, 'intl.currency', fallback: 'Devise');
    return Semantics(
      container: true,
      label: bare ? null : resolvedLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (!bare) ...<Widget>[
            ExcludeSemantics(child: ZFieldLabel(field: field)),
            SizedBox(height: theme.gapS),
          ],
          // Les sous-champs ne sont JAMAIS `bare`: « Devise »/« Montant »
          // ne sont portés par personne d'autre.
          _picker(currencyLabel, _subDecoration(theme, currencyLabel)),
          SizedBox(height: theme.gapS),
          _amountField(field.readOnly, theme),
        ],
      ),
    );
  }

  /// Décoration THÉMÉE d'un **sous-champ** du groupe (fabrique centrale du
  /// cœur), avec le libellé PROPRE au sous-champ — jamais `bare`.
  InputDecoration _subDecoration(ZcrudTheme theme, String labelText) =>
      theme.inputDecoration(context, label: labelText);

  Widget _picker(String semanticLabel, InputDecoration decoration) {
    final cfg = _config;
    final selected = _code == null ? null : widget.catalog.byCode(_code!);
    return ZOptionPickerField<ZCurrencyInfo>(
      keyPrefix: 'z-currency',
      readOnly: widget.ctx.field.readOnly,
      searchable: cfg?.searchable ?? true,
      semanticLabel: semanticLabel,
      decoration: decoration,
      selectedTitle: _triggerText(selected),
      selectedLeading: selected?.symbol,
      search: (q) => widget.catalog.search(q),
      itemKey: (c) => c.code,
      itemTitle: (c) => c.name ?? c.code,
      itemLeading: (c) => c.symbol,
      itemTrailing: (c) => c.code,
      openController: widget.openController,
      onSelected: _onCurrencySelected,
    );
  }

  String? _triggerText(ZCurrencyInfo? selected) {
    if (selected != null) return selected.name ?? selected.code;
    return _code; // code brut si hors catalogue (ex. défaut non résolu).
  }

  Widget _amountField(bool readOnly, ZcrudTheme theme) => ConstrainedBox(
        // AD-13: contrainte liante NOMMÉE (jamais `getSize()`, jamais le max
        // des `ConstrainedBox` descendants — motif daté 2026-08-10).
        key: const Key('z-currency-amount-tap-target'),
        constraints: const BoxConstraints(minHeight: 48),
        child: TextField(
          key: const Key('z-currency-amount'),
          controller: _amountController,
          focusNode: _amountFocus,
          readOnly: readOnly,
          textAlign: TextAlign.start,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: zDecimalCommaFormatters(context),
          decoration: _subDecoration(
            theme,
            label(context, 'intl.currency.amount', fallback: 'Montant'),
          ),
          onChanged: readOnly ? null : (_) => _emit(),
        ),
      );
}
