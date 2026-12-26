/// Barre des transformations offertes pour le niveau courant.
///
/// Le socle affiche les entrées autorisées et celles qui restent visibles
/// mais verrouillées. Il ne lance aucune génération : [onSelect] appartient
/// à l'écran, qui détient le contrôleur. Une entrée occupée ignore un second
/// geste jusqu'à la fin de son futur.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';
import 'package:zcrud_core/zcrud_core.dart';

import 'z_chat_focus_target.dart';
import 'z_chat_labels.dart';
import 'z_chat_message_tile.dart';

/// Rangée de la [palette], filtrée par [level].
class ZTransformPaletteBar extends StatefulWidget {
  /// Construit la barre.
  const ZTransformPaletteBar({
    required this.palette,
    required this.onSelect,
    this.onLocked,
    this.level,
    this.busyKeys,
    this.oneAtATime = true,
    this.entryBuilder,
    this.entryStateBuilder,
    this.sectionHeaderBuilder,
    this.sections,
    super.key,
  });

  /// Catalogue déclaré par l'hôte.
  final ZTransformPalette palette;

  /// Niveau d'accès courant, ou `null` si l'hôte n'en a pas.
  final String? level;

  /// Choix d'une entrée actionnable. Le futur borne l'état occupé.
  final Future<void> Function(ZTransformPaletteEntry entry) onSelect;

  /// Geste d'une entrée verrouillée. `null` : le geste ne fait rien.
  final void Function(ZTransformPaletteEntry entry)? onLocked;

  /// Occupations fournies par l'hôte. Une clé présente ignore le geste.
  final ValueListenable<Set<String>>? busyKeys;

  /// `true` : une entrée occupée bloque toutes les autres.
  final bool oneAtATime;

  /// Remplace le libellé d'une entrée. `locked` et `busy` décrivent l'état.
  final Widget Function(
    BuildContext context,
    ZTransformPaletteEntry entry, {
    required bool locked,
    required bool busy,
  })?
  entryBuilder;

  /// Rendu d'une entrée **avec ses états d'interaction** : focus clavier,
  /// survol, appui, en plus de `locked` et `busy`. Rappelé à chaque changement
  /// d'état.
  ///
  /// Il l'emporte sur [entryBuilder]. Fourni, c'est lui qui rend le focus :
  /// l'anneau par défaut du socle n'est pas dessiné.
  final Widget Function(
    BuildContext context,
    ZTransformPaletteEntry entry,
    ZTransformPaletteEntryState state,
  )?
  entryStateBuilder;

  /// Remplace le titre d'une section. `null` : le libellé nu.
  final Widget Function(BuildContext context, ZTransformPaletteSection section)?
  sectionHeaderBuilder;

  /// Regroupement optionnel. `null` : une seule rangée.
  final List<ZTransformPaletteSection>? sections;

  @override
  State<ZTransformPaletteBar> createState() => _ZTransformPaletteBarState();
}

class _ZTransformPaletteBarState extends State<ZTransformPaletteBar> {
  final ValueNotifier<String?> _busy = ValueNotifier<String?>(null);

  @override
  void dispose() {
    _busy.dispose();
    super.dispose();
  }

  bool _occupied(String key, String? local, Set<String> host) {
    if (local == key || host.contains(key)) return true;
    if (widget.oneAtATime && (local != null || host.isNotEmpty)) return true;
    return false;
  }

  Future<void> _run(ZTransformPaletteEntry entry) async {
    final Set<String> host = widget.busyKeys?.value ?? const <String>{};
    if (_occupied(entry.artifactKey, _busy.value, host)) return;
    _busy.value = entry.artifactKey;
    try {
      await widget.onSelect(entry);
    } finally {
      if (mounted && _busy.value == entry.artifactKey) {
        _busy.value = null;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<ZTransformPaletteEntry> offered = widget.palette.offeredFor(
      widget.level,
    );
    if (offered.isEmpty) return const SizedBox.shrink();
    final ValueListenable<Set<String>> host =
        widget.busyKeys ?? _zPaletteIdleBusy;
    return ValueListenableBuilder<String?>(
      valueListenable: _busy,
      builder: (BuildContext context, String? local, Widget? _) {
        return ValueListenableBuilder<Set<String>>(
          valueListenable: host,
          builder: (BuildContext context, Set<String> keys, Widget? _) {
            final List<Widget> rows = widget.sections == null
                ? <Widget>[_row(offered, local, keys)]
                : <Widget>[
                    for (final ZTransformPaletteSection section
                        in widget.sections!)
                      _section(section, offered, local, keys),
                  ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: rows,
            );
          },
        );
      },
    );
  }

  Widget _section(
    ZTransformPaletteSection section,
    List<ZTransformPaletteEntry> offered,
    String? local,
    Set<String> host,
  ) {
    final List<ZTransformPaletteEntry> mine = <ZTransformPaletteEntry>[
      for (final ZTransformPaletteEntry entry in offered)
        if (section.keys.contains(entry.artifactKey)) entry,
    ];
    if (mine.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        widget.sectionHeaderBuilder?.call(context, section) ??
            Text(section.label, textAlign: TextAlign.start),
        _row(mine, local, host),
      ],
    );
  }

  Widget _row(
    List<ZTransformPaletteEntry> entries,
    String? local,
    Set<String> host,
  ) {
    return Wrap(
      children: <Widget>[
        for (final ZTransformPaletteEntry entry in entries)
          _item(entry, _occupied(entry.artifactKey, local, host)),
      ],
    );
  }

  Widget _item(ZTransformPaletteEntry entry, bool busy) {
    final bool locked = entry.lockedFor(widget.level);
    final bool tappable = locked ? widget.onLocked != null : !busy;
    void activate() {
      if (!tappable) return;
      if (locked) {
        widget.onLocked?.call(entry);
      } else {
        unawaited(_run(entry));
      }
    }

    return _ZPaletteEntry(
      // L'état d'interaction d'une entrée suit l'entrée, pas sa place.
      key: ValueKey<String>(entry.artifactKey),
      entry: entry,
      locked: locked,
      busy: busy,
      tappable: tappable,
      onActivate: activate,
      entryBuilder: widget.entryBuilder,
      entryStateBuilder: widget.entryStateBuilder,
    );
  }
}

/// États d'une entrée de la barre de transformations, tels qu'un rendu d'hôte
/// les reçoit.
@immutable
class ZTransformPaletteEntryState {
  /// Construit un état.
  const ZTransformPaletteEntryState({
    this.locked = false,
    this.busy = false,
    this.focused = false,
    this.hovered = false,
    this.pressed = false,
  });

  /// L'entrée est verrouillée pour le niveau courant.
  final bool locked;

  /// Une génération de cette entrée est en cours.
  final bool busy;

  /// L'entrée tient le focus **au clavier** (pas après un simple toucher).
  final bool focused;

  /// Un pointeur survole l'entrée.
  final bool hovered;

  /// L'entrée est en train d'être appuyée.
  final bool pressed;

  @override
  bool operator ==(Object other) =>
      other is ZTransformPaletteEntryState &&
      other.locked == locked &&
      other.busy == busy &&
      other.focused == focused &&
      other.hovered == hovered &&
      other.pressed == pressed;

  @override
  int get hashCode => Object.hash(locked, busy, focused, hovered, pressed);
}

/// Une entrée de la barre : sa cible, ses gestes, et la tranche de ses états
/// d'interaction.
class _ZPaletteEntry extends StatefulWidget {
  const _ZPaletteEntry({
    required this.entry,
    required this.locked,
    required this.busy,
    required this.tappable,
    required this.onActivate,
    required this.entryBuilder,
    required this.entryStateBuilder,
    super.key,
  });

  final ZTransformPaletteEntry entry;
  final bool locked;
  final bool busy;
  final bool tappable;
  final VoidCallback onActivate;
  final Widget Function(
    BuildContext context,
    ZTransformPaletteEntry entry, {
    required bool locked,
    required bool busy,
  })?
  entryBuilder;
  final Widget Function(
    BuildContext context,
    ZTransformPaletteEntry entry,
    ZTransformPaletteEntryState state,
  )?
  entryStateBuilder;

  @override
  State<_ZPaletteEntry> createState() => _ZPaletteEntryState();
}

class _ZPaletteEntryState extends State<_ZPaletteEntry> {
  // Une tranche locale par entrée : un focus qui bouge ne reconstruit que
  // l'entrée qui le perd et celle qui le gagne.
  final ValueNotifier<({bool focused, bool hovered, bool pressed})> _touch =
      ValueNotifier<({bool focused, bool hovered, bool pressed})>((
        focused: false,
        hovered: false,
        pressed: false,
      ));

  @override
  void dispose() {
    _touch.dispose();
    super.dispose();
  }

  void _set({bool? focused, bool? hovered, bool? pressed}) {
    final ({bool focused, bool hovered, bool pressed}) now = _touch.value;
    _touch.value = (
      focused: focused ?? now.focused,
      hovered: hovered ?? now.hovered,
      pressed: pressed ?? now.pressed,
    );
  }

  /// L'anneau de focus par défaut, peint AU PREMIER PLAN : il ne change pas la
  /// taille de l'entrée, donc rien ne bouge quand le focus arrive.
  Decoration _ring(BuildContext context) {
    final ZcrudTheme theme = ZcrudTheme.of(context);
    return BoxDecoration(
      // La couleur que porte un champ focalisé — déclarée par l'application
      // ou tirée de son thème : un focus clavier se voit TOUJOURS.
      border: Border.all(
        color: theme.focusColorOf(context),
        width: theme.inputFocusedBorderWidth,
      ),
      borderRadius: BorderRadius.all(theme.radiusS),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ZTransformPaletteEntry entry = widget.entry;
    final bool tappable = widget.tappable;
    return ZChatFocusTarget(
      onActivate: tappable ? widget.onActivate : null,
      // L'entrée peint son propre anneau, ou laisse un rendu à états le faire.
      paintFocusRing: false,
      onFocusHighlight: (bool on) => _set(focused: on),
      onHoverHighlight: (bool on) => _set(hovered: on),
      child: Semantics(
        button: true,
        enabled: tappable,
        // Le libellé peint par défaut nomme déjà l'entrée ; un rendu d'hôte
        // peut n'avoir aucun texte.
        label: widget.entryBuilder == null && widget.entryStateBuilder == null
            ? null
            : entry.label,
        hint: widget.locked
            ? zChatLabel(context, kZChatLabelPaletteLocked)
            : null,
        child: GestureDetector(
          onTap: tappable ? widget.onActivate : null,
          onTapDown: tappable ? (_) => _set(pressed: true) : null,
          onTapUp: tappable ? (_) => _set(pressed: false) : null,
          onTapCancel: tappable ? () => _set(pressed: false) : null,
          behavior: HitTestBehavior.opaque,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: kZChatMinTapTarget,
              minHeight: kZChatMinTapTarget,
            ),
            child:
                ValueListenableBuilder<
                  ({bool focused, bool hovered, bool pressed})
                >(
                  valueListenable: _touch,
                  builder:
                      (
                        BuildContext context,
                        ({bool focused, bool hovered, bool pressed}) touch,
                        Widget? _,
                      ) {
                        final Widget Function(
                          BuildContext context,
                          ZTransformPaletteEntry entry,
                          ZTransformPaletteEntryState state,
                        )?
                        stateful = widget.entryStateBuilder;
                        final Widget face = Align(
                          alignment: AlignmentDirectional.centerStart,
                          widthFactor: 1,
                          heightFactor: 1,
                          child: stateful != null
                              ? stateful(
                                  context,
                                  entry,
                                  ZTransformPaletteEntryState(
                                    locked: widget.locked,
                                    busy: widget.busy,
                                    focused: touch.focused,
                                    hovered: touch.hovered,
                                    pressed: touch.pressed,
                                  ),
                                )
                              : (widget.entryBuilder == null
                                    ? Text(
                                        entry.label,
                                        textAlign: TextAlign.start,
                                      )
                                    : widget.entryBuilder!(
                                        context,
                                        entry,
                                        locked: widget.locked,
                                        busy: widget.busy,
                                      )),
                        );
                        // Un rendu à états peint son propre focus ; sinon le socle
                        // garantit qu'une entrée focalisée au clavier se voit.
                        if (stateful != null || !touch.focused) return face;
                        return DecoratedBox(
                          position: DecorationPosition.foreground,
                          decoration: _ring(context),
                          child: face,
                        );
                      },
                ),
          ),
        ),
      ),
    );
  }
}

/// Groupe d'entrées de la barre de transformations.
class ZTransformPaletteSection {
  /// Construit un groupe. [keys] filtre les entrées déjà offertes.
  const ZTransformPaletteSection({required this.label, required this.keys});

  /// Titre déjà localisé par l'hôte.
  final String label;

  /// Clés d'artefact du groupe.
  final Set<String> keys;
}

final ValueNotifier<Set<String>> _zPaletteIdleBusy = ValueNotifier<Set<String>>(
  const <String>{},
);
