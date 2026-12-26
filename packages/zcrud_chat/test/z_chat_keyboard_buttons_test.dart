// Toutes les commandes du chat au clavier : atteintes par Tab, activées par
// Entrée, par Espace et par l'Entrée du web (`ButtonActivateIntent`) ; une
// commande désactivée n'est jamais atteinte, ni ce qu'un message replié coupe.
// Les menus et panneaux qu'elles ouvrent se ferment par Échap, qui rend le
// focus là où il était ; fermés, la touche reste à l'hôte. Le nœud focalisé
// porte le nom de la commande.
//
// La barre d'artefacts a son propre essai
// (`z_chat_artifact_bar_keyboard_test.dart`).
import 'dart:ui' show PointerDeviceKind, SemanticsAction, Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_chat/src/presentation/view/z_chat_focus_target.dart'
    show ZChatEscapeScope;
import 'package:zcrud_chat/zcrud_chat.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';
import 'package:zcrud_core/zcrud_core.dart';

import 'support/z_chat_fakes.dart';
import 'support/z_chat_render_harness.dart';

String _fb(String key) => kZChatLabelFallbacks[key]!;

// ── Le clavier ───────────────────────────────────────────────────────────────

Future<void> _key(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool shift = false,
}) async {
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  // Un cadre pour le geste, les suivants pour les menus et le focus.
  await tester.pumpAndSettle();
}

/// L'Entrée du web passe par `ButtonActivateIntent`.
Future<void> _webEnter(WidgetTester tester) async {
  Actions.maybeInvoke(
    FocusManager.instance.primaryFocus!.context!,
    const ButtonActivateIntent(),
  );
  await tester.pumpAndSettle();
}

/// La cible qui porte le focus clavier contient-elle [target] ? Une portée
/// focalisée (menu ouvert sans entrée désignée) ne compte pas.
bool _on(WidgetTester tester, Finder target) {
  final FocusNode? node = FocusManager.instance.primaryFocus;
  final BuildContext? focused = node?.context;
  if (node is FocusScopeNode || focused == null) return false;
  if (target.evaluate().isEmpty) return false;
  bool found = false;
  tester.element(target.first).visitAncestorElements((Element a) {
    if (identical(a, focused)) {
      found = true;
      return false;
    }
    return true;
  });
  return found;
}

/// Tabule jusqu'à [target] (un tour au plus).
Future<bool> _tabTo(WidgetTester tester, Finder target) async {
  for (int i = 0; i < 40; i++) {
    if (_on(tester, target)) return true;
    await _key(tester, LogicalKeyboardKey.tab);
  }
  return _on(tester, target);
}

/// [target] est atteinte au Tab puis activée trois fois : [calls] compte.
Future<void> _expectButton(
  WidgetTester tester,
  Finder target,
  int Function() calls,
) async {
  expect(await _tabTo(tester, target), isTrue, reason: 'atteinte au Tab');
  await _key(tester, LogicalKeyboardKey.enter);
  expect(calls(), 1, reason: 'Entrée');
  await _key(tester, LogicalKeyboardKey.space);
  expect(calls(), 2, reason: 'Espace');
  await _webEnter(tester);
  expect(calls(), 3, reason: 'Entrée sur le web');
}

/// [target] est atteinte au Tab ; chaque activation inverse [state].
Future<void> _expectToggle(
  WidgetTester tester,
  Finder target,
  bool Function() state,
) async {
  final bool before = state();
  expect(await _tabTo(tester, target), isTrue, reason: 'atteinte au Tab');
  await _key(tester, LogicalKeyboardKey.enter);
  expect(state(), !before, reason: 'Entrée');
  await _key(tester, LogicalKeyboardKey.space);
  expect(state(), before, reason: 'Espace');
  await _webEnter(tester);
  expect(state(), !before, reason: 'Entrée sur le web');
}

/// Un long parcours au Tab ne se pose jamais sur [target].
Future<void> _expectNeverReached(WidgetTester tester, Finder target) async {
  expect(target, findsWidgets);
  for (int i = 0; i < 25; i++) {
    await _key(tester, LogicalKeyboardKey.tab);
    expect(_on(tester, target), isFalse, reason: 'tabulation $i');
  }
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(harness(child));
  await tester.pumpAndSettle();
}

const List<LogicalKeyboardKey> _arrows = <LogicalKeyboardKey>[
  LogicalKeyboardKey.arrowDown,
  LogicalKeyboardKey.arrowRight,
  LogicalKeyboardKey.arrowUp,
  LogicalKeyboardKey.arrowLeft,
];

/// Depuis chacun des [starts], aucune flèche répétée ne mène à [target].
Future<void> _expectNoArrowTo(
  WidgetTester tester,
  Finder target,
  List<Finder> starts,
) async {
  expect(target, findsWidgets);
  for (final Finder start in starts) {
    for (final LogicalKeyboardKey arrow in _arrows) {
      expect(await _tabTo(tester, start), isTrue, reason: '$start');
      for (int i = 0; i < 4; i++) {
        await _key(tester, arrow);
        expect(_on(tester, target), isFalse, reason: '$arrow depuis $start');
      }
    }
  }
}

/// Un long parcours à Maj+Tab ne se pose jamais sur [target].
Future<void> _expectNeverReachedBackwards(
  WidgetTester tester,
  Finder target,
) async {
  expect(target, findsWidgets);
  for (int i = 0; i < 25; i++) {
    await _key(tester, LogicalKeyboardKey.tab, shift: true);
    expect(_on(tester, target), isFalse, reason: 'Maj+tabulation $i');
  }
}

// ── Le lecteur d'écran ───────────────────────────────────────────────────────

/// Les nœuds sémantiques qui portent le focus.
List<SemanticsData> _focused(WidgetTester tester) => <SemanticsData>[
  for (final SemanticsNode node in collectSemantics(
    tester,
    (SemanticsNode n) =>
        n.getSemanticsData().flagsCollection.isFocused == Tristate.isTrue,
  ))
    node.getSemanticsData(),
];

/// Tabule jusqu'à [target] : un seul nœud porte alors le focus ; il est rendu.
/// [child] est monté à côté d'un voisin dans un nœud commun, où un nom mal
/// placé se verrait.
Future<SemanticsData> _focusedOn(
  WidgetTester tester,
  Widget child,
  Finder target,
) async {
  await _pump(
    tester,
    Semantics(
      container: true,
      child: Column(children: <Widget>[const Text('voisin'), child]),
    ),
  );
  expect(await _tabTo(tester, target), isTrue, reason: 'atteinte au Tab');
  final List<SemanticsData> on = _focused(tester);
  expect(on, hasLength(1), reason: 'un nœud focalisé');
  return on.single;
}

// ── Les doublures ────────────────────────────────────────────────────────────

class _Sources implements ZNotebookSourcesPort {
  int listed = 0;

  @override
  Future<ZResult<List<ZNotebookSource>>> list() async {
    listed++;
    return const Right<ZFailure, List<ZNotebookSource>>(<ZNotebookSource>[
      ZNotebookSource(id: 's1', title: 'Source 1'),
    ]);
  }

  @override
  Future<ZResult<ZNotebookSource>> attach({
    required String title,
    String? fileId,
  }) async => Right<ZFailure, ZNotebookSource>(
    ZNotebookSource(id: 'new', title: title),
  );

  @override
  Future<ZResult<Unit>> remove(String id) async =>
      const Right<ZFailure, Unit>(unit);
}

class _Mentions implements ZChatMentionSource {
  @override
  Future<ZResult<List<ZChatMentionCandidate>>> candidates(
    ZChatMentionMatch match,
  ) async => Right<ZFailure, List<ZChatMentionCandidate>>(
    <ZChatMentionCandidate>[
      ZChatMentionCandidate(key: 'c0', label: 'Zéro'),
      ZChatMentionCandidate(key: 'c1', label: 'Un', disabledReasonToken: 'x'),
    ],
  );
}

class _Export implements ZChatExportPort {
  int exported = 0;

  @override
  Future<ZResult<Uint8List>> exportPdf({
    required String markdown,
    String? title,
  }) async {
    exported++;
    return Right<ZFailure, Uint8List>(Uint8List(0));
  }
}

ZChatConversation _conv() => ZChatConversation(
  id: 'a',
  title: 'Alpha',
  createdAt: DateTime.utc(2026, 8, 19),
  lastMessageAt: DateTime.utc(2026, 8, 20),
);

final DateTime _now = DateTime.utc(2026, 8, 20);

/// Rend le bloc « action » par un bouton à lui.
class _ButtonRenderer extends ZChatRenderer {
  const _ButtonRenderer();

  @override
  Widget? buildBlock(BuildContext context, ZChatBlockRenderRequest request) {
    final ZContentBlock block = request.block;
    if (block is! ZTextBlock || block.text != 'action') return null;
    return TextButton(onPressed: () {}, child: const Text('Action d\'hôte'));
  }
}

/// Rend les blocs `riche…` comme un rendu d'application : une commande en tête,
/// le texte, une commande au pied ; [wrap] les enveloppe.
class _RichRenderer extends ZChatRenderer {
  const _RichRenderer(this.log, {this.footNode, this.wrap});

  final List<String> log;
  final FocusNode? footNode;
  final Widget Function(Widget commands)? wrap;

  @override
  Widget? buildBlock(BuildContext context, ZChatBlockRenderRequest request) {
    final ZContentBlock block = request.block;
    if (block is! ZTextBlock || !block.text.startsWith('riche')) return null;
    final Widget commands = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TextButton(
          onPressed: () => log.add('tête'),
          child: const Text('Copier'),
        ),
        Text(block.text),
        TextButton(
          focusNode: footNode,
          onPressed: () => log.add('pied'),
          child: const Text('Pied'),
        ),
      ],
    );
    return wrap?.call(commands) ?? commands;
  }
}

/// Un bloc d'application plus haut que la hauteur repliée.
final ZTextBlock _rich = ZTextBlock(text: 'riche\n${longText(20).text}');

/// Une tuile repliée dont l'hôte tient le dépli.
class _ControlledTile extends StatefulWidget {
  const _ControlledTile({
    required this.block,
    required this.onCite,
    required this.onController,
  });

  final ZContentBlock block;
  final void Function(int index) onCite;
  final ValueChanged<ZToggleController> onController;

  @override
  State<_ControlledTile> createState() => _ControlledTileState();
}

class _ControlledTileState extends State<_ControlledTile>
    with ZDisplayStateOwnerMixin<_ControlledTile> {
  late final ZToggleController _expand;

  @override
  void initState() {
    super.initState();
    _expand = ZToggleController(owner: this);
    widget.onController(_expand);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: ZChatMessageTile(
      message: assistant(<ZContentBlock>[widget.block]),
      collapsedMaxHeight: 100,
      expandController: _expand,
      onCitationTap: widget.onCite,
    ),
  );
}

/// Un renvoi en tête, deux autres loin sous la coupe.
final ZTextBlock _cited = ZTextBlock(
  text: <String>[
    'Début [1].',
    for (int i = 0; i < 20; i++) 'ligne $i',
    'Milieu [2].',
    for (int i = 20; i < 40; i++) 'ligne $i',
    'Fin [3].',
  ].join('\n'),
);

const ValueKey<String> _glyphKey = ValueKey<String>('glyph');

void main() {
  group('envoi', () {
    testWidgets('atteint au Tab, activé ; désactivé, ignoré', (
      WidgetTester tester,
    ) async {
      int sent = 0;
      final ValueNotifier<bool> enabled = ValueNotifier<bool>(false);
      addTearDown(enabled.dispose);
      await _pump(
        tester,
        Center(
          child: ZChatPromptSendTarget(
            enabled: enabled,
            onSubmit: () => sent++,
            child: const SizedBox(key: _glyphKey, width: 16, height: 16),
          ),
        ),
      );
      await _expectNeverReached(tester, find.byKey(_glyphKey));
      await _key(tester, LogicalKeyboardKey.enter);
      expect(sent, 0);

      enabled.value = true;
      await tester.pump();
      await _expectButton(tester, find.byKey(_glyphKey), () => sent);
    });

    testWidgets('depuis le champ : Entrée soumet comme avant, Tab mène à '
        'l\'envoi', (WidgetTester tester) async {
      final List<String> sent = <String>[];
      await _pump(
        tester,
        ZChatPromptField(
          onSubmit: sent.add,
          cursorColor: const Color(0xFF000000),
        ),
      );
      await tester.tap(find.byType(EditableText));
      await tester.enterText(find.byType(EditableText), 'bonjour');
      await tester.pump();
      await _key(tester, LogicalKeyboardKey.enter);
      expect(sent, <String>['bonjour']);

      await tester.enterText(find.byType(EditableText), 'encore');
      await tester.pump();
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_on(tester, find.byType(AnimatedScale)), isTrue);
      await _key(tester, LogicalKeyboardKey.space);
      expect(sent, <String>['bonjour', 'encore']);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
  });

  testWidgets('palette de transformation : verrouillée ignorée, libre '
      'activée', (WidgetTester tester) async {
    int selected = 0;
    await _pump(
      tester,
      ZTransformPaletteBar(
        palette: ZTransformPalette(<ZTransformPaletteEntry>[
          ZTransformPaletteEntry(
            artifactKey: 'plus',
            label: 'Plus',
            lockedWhen: (String? _) => true,
          ),
          const ZTransformPaletteEntry(artifactKey: 'note', label: 'Note'),
        ]),
        onSelect: (ZTransformPaletteEntry _) async => selected++,
      ),
    );
    await _expectNeverReached(tester, find.text('Plus'));
    await _expectButton(tester, find.text('Note'), () => selected);
  });

  group('panneau des sources', () {
    testWidgets('« Actualiser »', (WidgetTester tester) async {
      final _Sources port = _Sources();
      await _pump(tester, ZNotebookSourcesPanel(port: port));
      final int initial = port.listed;
      await _expectButton(
        tester,
        find.text(_fb(kZChatLabelRefreshSources)),
        () => port.listed - initial,
      );
    });

    testWidgets('« Ajouter une source »', (WidgetTester tester) async {
      int attached = 0;
      await _pump(
        tester,
        ZNotebookSourcesPanel(port: _Sources(), onAttach: () async {
          attached++;
        }),
      );
      await _expectButton(
        tester,
        find.text(_fb(kZChatLabelAttachSource)),
        () => attached,
      );
    });

    testWidgets('« Retirer »', (WidgetTester tester) async {
      int asked = 0;
      await _pump(
        tester,
        ZNotebookSourcesPanel(
          port: _Sources(),
          // Refus : la ligne reste, on compte les demandes.
          confirmRemove: (ZNotebookSource _) async {
            asked++;
            return false;
          },
        ),
      );
      await _expectButton(
        tester,
        find.text(_fb(kZChatLabelRemoveSource)),
        () => asked,
      );
    });
  });

  testWidgets('étapes de travail : l\'en-tête plie et déplie', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      ZChatWorkStepList(
        steps: const <ZChatWorkStep>[
          ZChatWorkStep(label: 'Recherche', state: ZChatWorkStepState.done),
        ],
        collapsible: true,
      ),
    );
    await _expectToggle(
      tester,
      find.text(_fb(kZChatLabelWorkSteps)),
      () => find.text('Recherche').evaluate().isNotEmpty,
    );
  });

  testWidgets('action de capture', (WidgetTester tester) async {
    int copied = 0;
    await _pump(
      tester,
      Center(
        child: ZChatCaptureAction(label: 'Copier', onTap: () => copied++),
      ),
    );
    await _expectButton(tester, find.text('Copier'), () => copied);
  });

  testWidgets('barre de diffusion : lire et partager', (
    WidgetTester tester,
  ) async {
    final ZChatDiffusionService service = ZChatDiffusionService(
      exportService: const ZChatExportService(),
    );
    addTearDown(service.dispose);
    int spoken = 0;
    int shared = 0;
    await _pump(
      tester,
      ZChatDiffusionBar(
        service: service,
        onSpeak: () => spoken++,
        onShare: () => shared++,
      ),
    );
    await _expectButton(tester, find.text(_fb(kZChatLabelSpeak)), () => spoken);
    await _expectButton(tester, find.text(_fb(kZChatLabelShare)), () => shared);
  });

  group('sélecteur de modèle', () {
    Widget selector(List<String> chosen) => Align(
      alignment: AlignmentDirectional.bottomEnd,
      child: ZChatComposerModelSelector(
        options: const <ZChatModelOption>[
          ZChatModelOption(id: 'mini', label: 'Mini'),
          ZChatModelOption(id: 'pro', label: 'Pro', locked: true),
          ZChatModelOption(id: 'max', label: 'Max'),
        ],
        activeId: 'mini',
        onSelect: chosen.add,
      ),
    );

    testWidgets('au clavier : première entrée, verrouillée sautée, Entrée '
        'choisit et le focus revient', (WidgetTester tester) async {
      final List<String> chosen = <String>[];
      await _pump(tester, selector(chosen));
      final Finder trigger = find.text('Mini').first;
      expect(await _tabTo(tester, trigger), isTrue);

      await _key(tester, LogicalKeyboardKey.enter);
      expect(find.text('Max'), findsOneWidget, reason: 'menu ouvert');
      expect(_on(tester, find.text('Mini').last), isTrue,
          reason: 'la première entrée porte le focus');
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_on(tester, find.text('Max')), isTrue,
          reason: 'la verrouillée est sautée');
      await _key(tester, LogicalKeyboardKey.space);
      expect(chosen, <String>['max']);
      expect(find.text('Max'), findsNothing, reason: 'menu fermé');
      expect(_on(tester, trigger), isTrue, reason: 'focus rendu');

      await _webEnter(tester);
      expect(find.text('Max'), findsOneWidget, reason: 'web : menu ouvert');
    });

    testWidgets('Échap ferme et rend le focus au déclencheur', (
      WidgetTester tester,
    ) async {
      final List<String> chosen = <String>[];
      await _pump(tester, selector(chosen));
      final Finder trigger = find.text('Mini').first;
      expect(await _tabTo(tester, trigger), isTrue);
      await _key(tester, LogicalKeyboardKey.space);
      expect(find.text('Max'), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(find.text('Max'), findsNothing);
      expect(_on(tester, trigger), isTrue);
      expect(chosen, isEmpty);
    });
  });

  group('rangée du composeur', () {
    testWidgets('raisonnement et recherche web basculent', (
      WidgetTester tester,
    ) async {
      final ZChatSettingsController settings = ZChatSettingsController();
      addTearDown(settings.dispose);
      await _pump(
        tester,
        Wrap(
          children: <Widget>[
            ZChatComposerThinkingToggle(controller: settings),
            ZChatComposerWebSearchToggle(controller: settings),
          ],
        ),
      );
      await _expectToggle(
        tester,
        find.text(_fb(kZChatLabelRevealThinking)),
        () => settings.settings.value.revealThinkingSteps ?? false,
      );
      await _expectToggle(
        tester,
        find.text(_fb(kZChatLabelCapabilityWebSearch)),
        () => settings.settings.value.webSearch ?? false,
      );
    });

    Widget picker(List<String> taken, {bool enabled = true}) => Align(
      alignment: AlignmentDirectional.bottomStart,
      child: ZChatComposerPickerTrigger(
        enabled: enabled,
        actions: <ZChatComposerPickerAction>[
          ZChatComposerPickerAction(
            label: 'Photo',
            onTap: () => taken.add('photo'),
          ),
        ],
      ),
    );

    testWidgets('« Ajouter » : menu au clavier, Entrée, Échap', (
      WidgetTester tester,
    ) async {
      final List<String> taken = <String>[];
      await _pump(tester, picker(taken));
      final Finder trigger = find.text(_fb(kZChatLabelAttachmentPickers));
      expect(await _tabTo(tester, trigger), isTrue);

      await _key(tester, LogicalKeyboardKey.enter);
      expect(_on(tester, find.text('Photo')), isTrue);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(find.text('Photo'), findsNothing);
      expect(_on(tester, trigger), isTrue);

      await _key(tester, LogicalKeyboardKey.space);
      expect(_on(tester, find.text('Photo')), isTrue);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(taken, <String>['photo']);
      expect(find.text('Photo'), findsNothing);
      expect(_on(tester, trigger), isTrue);

      await _webEnter(tester);
      expect(find.text('Photo'), findsOneWidget);
    });

    testWidgets('« Ajouter » désactivé : ignoré', (WidgetTester tester) async {
      await _pump(tester, picker(<String>[], enabled: false));
      await _expectNeverReached(
        tester,
        find.text(_fb(kZChatLabelAttachmentPickers)),
      );
    });

    testWidgets('effort : menu au clavier, choix, Échap', (
      WidgetTester tester,
    ) async {
      final ZChatSettingsController settings = ZChatSettingsController();
      addTearDown(settings.dispose);
      await _pump(
        tester,
        Align(
          alignment: AlignmentDirectional.bottomStart,
          child: ZChatComposerEffortSelector(controller: settings),
        ),
      );
      final Finder auto = find.text(_fb(kZChatLabelSettingAuto));
      final Finder concise = find.text(_fb(kZChatLabelLengthConcise));
      expect(
        await _tabTo(tester, find.text(_fb(kZChatLabelResponseLength))),
        isTrue,
      );

      await _key(tester, LogicalKeyboardKey.enter);
      expect(_on(tester, auto), isTrue);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_on(tester, concise), isTrue);
      await _key(tester, LogicalKeyboardKey.space);
      expect(settings.settings.value.responseLength,
          ZChatResponseLength.concise);
      expect(auto, findsNothing, reason: 'menu fermé');
      // Le déclencheur porte désormais la valeur choisie.
      expect(_on(tester, concise), isTrue, reason: 'focus rendu');

      await _webEnter(tester);
      expect(auto, findsOneWidget);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(auto, findsNothing);
      expect(_on(tester, concise), isTrue);
    });

    testWidgets('effort : au doigt, le champ garde son focus', (
      WidgetTester tester,
    ) async {
      final ZChatSettingsController settings = ZChatSettingsController();
      addTearDown(settings.dispose);
      final FocusNode field = FocusNode();
      addTearDown(field.dispose);
      await _pump(
        tester,
        Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            TextField(focusNode: field),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ZChatComposerEffortSelector(controller: settings),
            ),
          ],
        ),
      );
      field.requestFocus();
      await tester.pump();

      await tester.tap(find.text(_fb(kZChatLabelResponseLength)));
      await tester.pumpAndSettle();
      expect(find.text(_fb(kZChatLabelSettingAuto)), findsOneWidget);
      expect(field.hasPrimaryFocus, isTrue, reason: 'le clavier virtuel reste');
    });

    testWidgets('effort : ouvert à la souris, aucune entrée désignée et Échap '
        'ferme', (WidgetTester tester) async {
      final ZChatSettingsController settings = ZChatSettingsController();
      addTearDown(settings.dispose);
      final FocusNode other = FocusNode();
      addTearDown(other.dispose);
      await _pump(
        tester,
        Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            Focus(focusNode: other, child: const SizedBox(height: 48)),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ZChatComposerEffortSelector(controller: settings),
            ),
          ],
        ),
      );
      other.requestFocus();
      await tester.pump();
      final Finder auto = find.text(_fb(kZChatLabelSettingAuto));

      await tester.tap(
        find.text(_fb(kZChatLabelResponseLength)),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(auto, findsOneWidget);
      expect(_on(tester, auto), isFalse, reason: 'aucune entrée désignée');
      await _key(tester, LogicalKeyboardKey.escape);
      expect(auto, findsNothing);
      expect(other.hasPrimaryFocus, isTrue, reason: 'focus là où il était');
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
  });

  testWidgets('candidats : atteints, activés ; inactif ignoré ; Échap ferme '
      'et rend le focus au champ', (WidgetTester tester) async {
    final TextEditingController field = TextEditingController();
    addTearDown(field.dispose);
    final FocusNode fieldFocus = FocusNode();
    addTearDown(fieldFocus.dispose);
    final List<String> committed = <String>[];
    final ZChatComposerAffordanceController panel =
        ZChatComposerAffordanceController(
          composer: field,
          onCandidate: (ZChatMentionCandidate c, ZChatMentionMatch _) =>
              committed.add(c.key),
          triggers: <ZChatMentionTrigger>[
            ZChatMentionTrigger(character: '@', sourceKey: 'f'),
          ],
          sources: ZChatMentionSources(<String, ZChatMentionSource>{
            'f': _Mentions(),
          }),
        );
    addTearDown(panel.dispose);
    await _pump(
      tester,
      Column(
        children: <Widget>[
          ZChatComposerAffordanceOverlay(controller: panel),
          TextField(controller: field, focusNode: fieldFocus),
        ],
      ),
    );

    Future<void> openPanel() async {
      field.value = const TextEditingValue();
      await tester.pumpAndSettle();
      field.value = const TextEditingValue(
        text: '@x',
        selection: TextSelection.collapsed(offset: 2),
      );
      await tester.pumpAndSettle();
      expect(find.text('Zéro'), findsOneWidget);
    }

    for (final String means in <String>['enter', 'space', 'web']) {
      await openPanel();
      expect(await _tabTo(tester, find.text('Zéro')), isTrue);
      switch (means) {
        case 'enter':
          await _key(tester, LogicalKeyboardKey.enter);
        case 'space':
          await _key(tester, LogicalKeyboardKey.space);
        default:
          await _webEnter(tester);
      }
      expect(find.text('Zéro'), findsNothing, reason: '$means : retenu');
    }
    expect(committed, <String>['c0', 'c0', 'c0']);

    await openPanel();
    await _expectNeverReached(tester, find.text('Un'));

    await openPanel();
    fieldFocus.requestFocus();
    await tester.pump();
    await _key(tester, LogicalKeyboardKey.tab, shift: true);
    expect(await _tabTo(tester, find.text('Zéro')), isTrue);
    await _key(tester, LogicalKeyboardKey.escape);
    expect(find.text('Zéro'), findsNothing);
    expect(fieldFocus.hasFocus, isTrue);
  });

  testWidgets('citations d\'une réponse', (WidgetTester tester) async {
    final List<int> cited = <int>[];
    await _pump(
      tester,
      SingleChildScrollView(
        child: ZChatMessageTile(
          message: assistant(<ZContentBlock>[
            const ZTextBlock(text: 'Voir [2].'),
          ]),
          onCitationTap: cited.add,
        ),
      ),
    );
    await _expectButton(tester, find.text('[2]'), () => cited.length);
    expect(cited, <int>[2, 2, 2]);
  });

  group('feuille de réglages', () {
    Widget sheet(
      ZChatSettingsController settings, {
      VoidCallback? onClose,
      ValueChanged<bool>? onToggle,
      VoidCallback? onGo,
      ValueChanged<num>? onStep,
    }) => SingleChildScrollView(
      child: ZChatSettingsSheet(
        controller: settings,
        entries: <ZChatSettingsEntry>[
          ZChatSettingsEntry(
            id: 't',
            title: const ZChatSettingsLabel.text('Bascule'),
            control: ZChatToggleControl(
              value: false,
              onChanged: onToggle ?? (_) {},
            ),
          ),
          ZChatSettingsEntry(
            id: 'n',
            title: const ZChatSettingsLabel.text('Aller'),
            control: ZChatNavigationControl(onTap: onGo ?? () {}),
          ),
          ZChatSettingsEntry(
            id: 'b',
            title: const ZChatSettingsLabel.text('Nombre'),
            control: ZChatNumberControl(
              value: 0,
              min: 0,
              max: 3,
              onChanged: onStep ?? (_) {},
            ),
          ),
        ],
        onClose: onClose,
      ),
    );

    ZChatSettingsController controller() {
      final ZChatSettingsController c = ZChatSettingsController();
      addTearDown(c.dispose);
      return c;
    }

    testWidgets('« Fermer » et « Réinitialiser »', (WidgetTester tester) async {
      int closed = 0;
      final ZChatSettingsController settings = controller();
      await _pump(tester, sheet(settings, onClose: () => closed++));
      await _expectButton(
        tester,
        find.text(_fb(kZChatLabelSettingsClose)),
        () => closed,
      );
      settings.setResponseLength(ZChatResponseLength.concise);
      await tester.pump();
      expect(await _tabTo(tester, find.text(_fb(kZChatLabelSettingsReset))),
          isTrue);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(settings.settings.value.responseLength, isNull);
    });

    testWidgets('choix, bascule, navigation', (WidgetTester tester) async {
      int toggled = 0;
      int gone = 0;
      final ZChatSettingsController settings = controller();
      await _pump(
        tester,
        sheet(settings, onToggle: (_) => toggled++, onGo: () => gone++),
      );
      expect(await _tabTo(tester, find.text(_fb(kZChatLabelLengthConcise))),
          isTrue);
      await _key(tester, LogicalKeyboardKey.space);
      expect(settings.settings.value.responseLength,
          ZChatResponseLength.concise);
      await _expectButton(tester, find.text('Bascule'), () => toggled);
      await _expectButton(tester, find.text('Aller'), () => gone);
    });

    testWidgets('pas à pas : la borne désactivée est ignorée', (
      WidgetTester tester,
    ) async {
      int stepped = 0;
      await _pump(tester, sheet(controller(), onStep: (_) => stepped++));
      await _expectNeverReached(
        tester,
        find.text(_fb(kZChatLabelDecrease)),
      );
      await _expectButton(
        tester,
        find.text(_fb(kZChatLabelIncrease)),
        () => stepped,
      );
    });

    testWidgets('Échap appelle onClose ; sans onClose, la touche continue sa '
        'route', (WidgetTester tester) async {
      int closed = 0;
      int outer = 0;
      Widget host({required bool closable}) => CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): () => outer++,
        },
        child: sheet(controller(), onClose: closable ? () => closed++ : null),
      );
      await _pump(tester, host(closable: true));
      expect(await _tabTo(tester, find.text('Aller')), isTrue);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(closed, 1);
      expect(outer, 0);

      await _pump(tester, host(closable: false));
      expect(await _tabTo(tester, find.text('Aller')), isTrue);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(closed, 1);
      expect(outer, 1);
    });
  });

  testWidgets('export du notebook', (WidgetTester tester) async {
    final FakeStreamPort stream = FakeStreamPort();
    addTearDown(stream.closeAll);
    final ZChatInMemoryTranscript transcript = ZChatInMemoryTranscript();
    addTearDown(transcript.dispose);
    final _Export export = _Export();
    await _pump(
      tester,
      ZChatNotebookScreen(
        streamPort: stream,
        transcript: transcript,
        conversationId: 'c1',
        cursorColor: const Color(0xFF000000),
        exportPort: export,
      ),
    );
    await _expectButton(
      tester,
      find.text(_fb(kZChatLabelExportPdf)),
      () => export.exported,
    );
  });

  testWidgets('pièces jointes : action et retrait', (
    WidgetTester tester,
  ) async {
    final ZChatAttachmentController attachments = ZChatAttachmentController();
    addTearDown(attachments.dispose);
    void attach() => attachments.add(
      ZPendingAttachment(
        bytes: Uint8List(10),
        fileName: 'photo.png',
        mimeType: 'image/png',
      ),
    );
    attach();
    int scanned = 0;
    await _pump(
      tester,
      ZChatAttachmentStrip(
        controller: attachments,
        onScanText: (_) => scanned++,
      ),
    );
    await _expectButton(
      tester,
      find.text(_fb(kZChatLabelScanText)),
      () => scanned,
    );

    final Finder remove = find.text(_fb(kZChatLabelRemoveAttachment));
    for (final String means in <String>['enter', 'space', 'web']) {
      expect(await _tabTo(tester, remove), isTrue);
      switch (means) {
        case 'enter':
          await _key(tester, LogicalKeyboardKey.enter);
        case 'space':
          await _key(tester, LogicalKeyboardKey.space);
        default:
          await _webEnter(tester);
      }
      expect(remove, findsNothing, reason: '$means : pièce retirée');
      attach();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('« Afficher plus »', (WidgetTester tester) async {
    await _pump(
      tester,
      SingleChildScrollView(
        child: ZChatMessageTile(
          message: assistant(<ZContentBlock>[longText(60)]),
          collapsedMaxHeight: 100,
        ),
      ),
    );
    await _expectToggle(
      tester,
      find.textContaining('Afficher '),
      () => find.text(_fb(kZChatLabelShowLess)).evaluate().isNotEmpty,
    );
  });

  group('tuile de conversation', () {
    testWidgets('ouvrir (Entrée, Espace) et appui long (Maj+Entrée, touche de '
        'menu, Maj+F10)', (WidgetTester tester) async {
      int opened = 0;
      int held = 0;
      await _pump(
        tester,
        ZChatConversationTile(
          conversation: _conv(),
          now: _now,
          onTap: (_) => opened++,
          onLongPress: (_) => held++,
        ),
      );
      await _expectButton(tester, find.text('Alpha'), () => opened);
      await _key(tester, LogicalKeyboardKey.enter, shift: true);
      expect(held, 1);
      await _key(tester, LogicalKeyboardKey.numpadEnter, shift: true);
      expect(held, 2);
      await _key(tester, LogicalKeyboardKey.contextMenu);
      expect(held, 3);
      await _key(tester, LogicalKeyboardKey.f10, shift: true);
      expect(held, 4);
      expect(opened, 3, reason: 'le geste secondaire n\'ouvre pas');
    });

    testWidgets('sans geste : la ligne n\'est pas un arrêt', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        ZChatConversationTile(conversation: _conv(), now: _now),
      );
      await _expectNeverReached(tester, find.text('Alpha'));
    });

    testWidgets('action en ligne', (WidgetTester tester) async {
      int exported = 0;
      await _pump(
        tester,
        ZChatConversationTile(
          conversation: _conv(),
          now: _now,
          onTap: (_) {},
          actions: <ZChatConversationAction>[
            ZChatConversationAction(
              labelKey: kZChatLabelExportPdf,
              onInvoke: (_) => exported++,
            ),
          ],
        ),
      );
      await _expectButton(
        tester,
        find.text(_fb(kZChatLabelExportPdf)),
        () => exported,
      );
    });

    testWidgets('actions repliées : menu au clavier, Entrée, Échap', (
      WidgetTester tester,
    ) async {
      int exported = 0;
      await _pump(
        tester,
        Align(
          alignment: AlignmentDirectional.topStart,
          child: SizedBox(
            width: 300,
            child: ZChatConversationTile(
              conversation: _conv(),
              now: _now,
              onTap: (_) {},
              actions: <ZChatConversationAction>[
                ZChatConversationAction(
                  labelKey: kZChatLabelExportPdf,
                  onInvoke: (_) => exported++,
                ),
              ],
            ),
          ),
        ),
      );
      final Finder trigger = find.text(_fb(kZChatLabelConversationActions));
      final Finder entry = find.text(_fb(kZChatLabelExportPdf));
      expect(await _tabTo(tester, trigger), isTrue);

      await _key(tester, LogicalKeyboardKey.enter);
      expect(_on(tester, entry), isTrue);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(entry, findsNothing);
      expect(_on(tester, trigger), isTrue);

      await _key(tester, LogicalKeyboardKey.space);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(exported, 1);
      expect(entry, findsNothing);
      expect(_on(tester, trigger), isTrue);

      await _webEnter(tester);
      expect(entry, findsOneWidget);
    });
  });

  group('liste de conversations', () {
    const ValueKey<String> createKey = ValueKey<String>('creer');

    Widget list({
      required ZChatGroupExpansion expansion,
      required ZChatConversationSelection selection,
      VoidCallback? onCreate,
      ValueChanged<Set<String>>? onRetire,
      VoidCallback? onLoadMore,
    }) => ZChatConversationList(
      items: <ZChatConversation>[_conv()],
      groupKeyOf: (ZChatConversation c) => c.id,
      groupExpansion: expansion,
      groupHeaderBuilder: (BuildContext _, Object? key, int count) =>
          Text('groupe-$key'),
      groupActionsBuilder: (BuildContext _, ZChatConversationGroup group) =>
          <ZChatGroupAction>[
            ZChatGroupAction(
              icon: const SizedBox(key: createKey, width: 16, height: 16),
              label: 'Créer',
              onInvoke: (_) => onCreate?.call(),
            ),
          ],
      selection: selection,
      onRetireSelected: onRetire ?? (_) {},
      hasMore: true,
      autoLoadMore: false,
      onLoadMore: onLoadMore ?? () {},
    );

    testWidgets('en-tête de groupe, action de groupe, page suivante', (
      WidgetTester tester,
    ) async {
      final ZChatGroupExpansion expansion = ZChatGroupExpansion();
      addTearDown(expansion.dispose);
      final ZChatConversationSelection selection = ZChatConversationSelection();
      addTearDown(selection.dispose);
      int created = 0;
      int more = 0;
      await _pump(
        tester,
        list(
          expansion: expansion,
          selection: selection,
          onCreate: () => created++,
          onLoadMore: () => more++,
        ),
      );
      await _expectToggle(
        tester,
        find.text('groupe-a'),
        () => expansion.isExpanded('a'),
      );
      await _expectButton(tester, find.byKey(createKey), () => created);
      await _expectButton(
        tester,
        find.text(_fb(kZChatLabelLoadMore)),
        () => more,
      );
    });

    testWidgets('barre de sélection : retirer et quitter', (
      WidgetTester tester,
    ) async {
      final ZChatGroupExpansion expansion = ZChatGroupExpansion();
      addTearDown(expansion.dispose);
      final ZChatConversationSelection selection = ZChatConversationSelection();
      addTearDown(selection.dispose);
      int retired = 0;
      await _pump(
        tester,
        list(
          expansion: expansion,
          selection: selection,
          onRetire: (_) => retired++,
        ),
      );
      selection.begin('a');
      await tester.pumpAndSettle();
      await _expectButton(
        tester,
        find.text(_fb(kZChatLabelRetireSelected)),
        () => retired,
      );
      expect(
        await _tabTo(tester, find.text(_fb(kZChatLabelExitSelection))),
        isTrue,
      );
      await _key(tester, LogicalKeyboardKey.enter);
      expect(selection.active, isFalse);
    });
  });

  testWidgets('à la souris et au doigt : ni anneau ni prise de focus', (
    WidgetTester tester,
  ) async {
    int copied = 0;
    await _pump(
      tester,
      Center(
        child: ZChatCaptureAction(label: 'Copier', onTap: () => copied++),
      ),
    );
    final Finder target = find.text('Copier');
    final Color ring = ZcrudTheme.of(tester.element(target)).focusColorOf(
      tester.element(target),
    );
    final Matcher painted = (paints..rrect(color: ring)) as Matcher;
    bool ringed() => find
        .byType(CustomPaint)
        .evaluate()
        .any((Element e) => painted.matches(e.renderObject, <Object?, Object?>{}));

    for (final PointerDeviceKind kind in <PointerDeviceKind>[
      PointerDeviceKind.mouse,
      PointerDeviceKind.touch,
    ]) {
      await tester.tap(target, kind: kind);
      await tester.pumpAndSettle();
      expect(_on(tester, target), isFalse, reason: '$kind');
      expect(ringed(), isFalse, reason: '$kind');
    }
    expect(copied, 2);

    expect(await _tabTo(tester, target), isTrue);
    expect(ringed(), isTrue, reason: 'au clavier, l\'anneau se voit');
  });

  group('message replié : le clavier s\'arrête à la coupe', () {
    testWidgets('le renvoi visible reste atteint, ceux sous la coupe non ; '
        'dépliés, tous le sont', (WidgetTester tester) async {
      final List<int> cited = <int>[];
      await _pump(
        tester,
        SingleChildScrollView(
          child: ZChatMessageTile(
            message: assistant(<ZContentBlock>[_cited]),
            collapsedMaxHeight: 100,
            onCitationTap: cited.add,
          ),
        ),
      );
      await _expectButton(tester, find.text('[1]'), () => cited.length);
      await _expectNeverReached(tester, find.text('[2]'));
      await _expectNeverReached(tester, find.text('[3]'));
      for (final LogicalKeyboardKey arrow in <LogicalKeyboardKey>[
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.arrowLeft,
      ]) {
        for (int i = 0; i < 4; i++) {
          await _key(tester, arrow);
          expect(_on(tester, find.text('[2]')), isFalse, reason: '$arrow');
          expect(_on(tester, find.text('[3]')), isFalse, reason: '$arrow');
        }
      }

      expect(
        await _tabTo(tester, find.text(_fb(kZChatLabelShowMore))),
        isTrue,
      );
      await _key(tester, LogicalKeyboardKey.enter);
      for (final String label in <String>['[2]', '[3]']) {
        expect(await _tabTo(tester, find.text(label)), isTrue, reason: label);
        await _key(tester, LogicalKeyboardKey.enter);
      }
      expect(cited, <int>[1, 1, 1, 2, 3]);
    });

    testWidgets('reconstruit pendant qu\'il est replié : le dépli rend bien '
        'les renvois au parcours', (WidgetTester tester) async {
      final List<int> cited = <int>[];
      Widget tile() => SingleChildScrollView(
        child: ZChatMessageTile(
          message: assistant(<ZContentBlock>[_cited]),
          collapsedMaxHeight: 100,
          onCitationTap: cited.add,
        ),
      );
      await _pump(tester, tile());
      // Le parcours a mesuré la coupe, puis la tuile est reconstruite (nouveau
      // message dans la liste, thème, langue…).
      await _expectNeverReached(tester, find.text('[2]'));
      await _pump(tester, tile());
      expect(
        await _tabTo(tester, find.text(_fb(kZChatLabelShowMore))),
        isTrue,
      );
      await _key(tester, LogicalKeyboardKey.enter);
      expect(await _tabTo(tester, find.text('[2]')), isTrue);
    });

    testWidgets('repli commandé par l\'hôte, focus resté sous la coupe : ni '
        'Entrée ni Espace n\'ouvrent', (WidgetTester tester) async {
      final List<int> cited = <int>[];
      late ZToggleController expand;
      await _pump(
        tester,
        _ControlledTile(
          block: _cited,
          onCite: cited.add,
          onController: (ZToggleController c) => expand = c,
        ),
      );
      expand.set();
      await tester.pumpAndSettle();
      expect(await _tabTo(tester, find.text('[2]')), isTrue);
      expand.clear();
      await tester.pumpAndSettle();
      expect(_on(tester, find.text('[2]')), isTrue, reason: 'focus resté');

      await _key(tester, LogicalKeyboardKey.enter);
      await _key(tester, LogicalKeyboardKey.space);
      await _webEnter(tester);
      expect(cited, isEmpty);
    });

    testWidgets('bouton d\'un rendu d\'hôte sous la coupe : hors du parcours', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        harness(
          SingleChildScrollView(
            child: ZChatMessageTile(
              message: assistant(<ZContentBlock>[
                longText(20),
                const ZTextBlock(text: 'action'),
              ]),
              collapsedMaxHeight: 100,
            ),
          ),
          renderer: const _ButtonRenderer(),
        ),
      );
      await tester.pumpAndSettle();
      final Finder action = find.text('Action d\'hôte');
      await _expectNeverReached(tester, action);
      expect(
        await _tabTo(tester, find.text(_fb(kZChatLabelShowMore))),
        isTrue,
      );
      await _key(tester, LogicalKeyboardKey.enter);
      expect(await _tabTo(tester, action), isTrue);
    });

    testWidgets('bouton de détail sous la coupe : hors du parcours', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        SingleChildScrollView(
          child: ZChatMessageTile(
            message: assistant(<ZContentBlock>[
              const ZTextBlock(text: 'détail'),
              longText(20),
            ]),
            summaryDetail: ZChatSummaryDetail(
              summaryBlockOf: (ZChatMessage m) => 1,
            ),
            collapsedMaxHeight: 100,
          ),
        ),
      );
      final Finder detail = find.text(_fb(kZChatLabelShowDetail));
      await _expectNeverReached(tester, detail);
      expect(
        await _tabTo(tester, find.text(_fb(kZChatLabelShowMore))),
        isTrue,
      );
      await _key(tester, LogicalKeyboardKey.enter);
      expect(await _tabTo(tester, detail), isTrue);
    });

    testWidgets('bouton de détail visible, détail coupé : il reste atteint', (
      WidgetTester tester,
    ) async {
      final List<int> cited = <int>[];
      await _pump(
        tester,
        SingleChildScrollView(
          child: ZChatMessageTile(
            message: assistant(<ZContentBlock>[
              const ZTextBlock(text: 'résumé'),
              _cited,
            ]),
            summaryDetail: ZChatSummaryDetail(
              summaryBlockOf: (ZChatMessage m) => 0,
            ),
            collapsedMaxHeight: 100,
            onCitationTap: cited.add,
          ),
        ),
      );
      expect(
        await _tabTo(tester, find.text(_fb(kZChatLabelShowDetail))),
        isTrue,
      );
      await _key(tester, LogicalKeyboardKey.enter);
      // Le détail dépasse : la tuile le coupe sous son premier renvoi.
      expect(find.text(_fb(kZChatLabelShowMore)), findsOneWidget);
      await _expectNeverReached(tester, find.text('[2]'));
      await _expectButton(tester, find.text('[1]'), () => cited.length);
      expect(
        await _tabTo(tester, find.text(_fb(kZChatLabelHideDetail))),
        isTrue,
      );
    });

    for (final (String name, Widget Function(Widget)? wrap)
        in <(String, Widget Function(Widget)?)>[
          ('nu', null),
          (
            'sous son propre groupe de parcours',
            (Widget w) => FocusTraversalGroup(child: w),
          ),
        ]) {
      testWidgets('rendu d\'application coupé, $name : la commande visible '
          's\'active, celle sous la coupe n\'est jamais atteinte ; dépliées, '
          'les deux', (WidgetTester tester) async {
        final List<String> log = <String>[];
        Widget screen() => harness(
          SingleChildScrollView(
            child: Column(
              children: <Widget>[
                TextButton(onPressed: () {}, child: const Text('Avant')),
                ZChatMessageTile(
                  message: assistant(<ZContentBlock>[_rich]),
                  collapsedMaxHeight: 100,
                ),
                TextButton(onPressed: () {}, child: const Text('Après')),
              ],
            ),
          ),
          renderer: _RichRenderer(log, wrap: wrap),
        );
        await tester.pumpWidget(screen());
        await tester.pumpAndSettle();
        final Finder head = find.text('Copier');
        final Finder foot = find.text('Pied');
        final Finder more = find.text(_fb(kZChatLabelShowMore));

        expect(await _tabTo(tester, head), isTrue, reason: 'atteinte au Tab');
        await _key(tester, LogicalKeyboardKey.enter);
        await _key(tester, LogicalKeyboardKey.space);
        expect(log, <String>['tête', 'tête']);

        await _expectNeverReached(tester, foot);
        await _expectNeverReachedBackwards(tester, foot);
        await _expectNoArrowTo(tester, foot, <Finder>[
          find.text('Avant'),
          head,
          more,
          find.text('Après'),
        ]);
        // Reconstruite : les nœuds de l'application repartent à neuf.
        await tester.pumpWidget(screen());
        await _expectNeverReached(tester, foot);

        expect(await _tabTo(tester, more), isTrue);
        await _key(tester, LogicalKeyboardKey.enter);
        log.clear();
        expect(await _tabTo(tester, head), isTrue);
        await _key(tester, LogicalKeyboardKey.enter);
        expect(await _tabTo(tester, foot), isTrue, reason: 'dépliée');
        await _key(tester, LogicalKeyboardKey.enter);
        expect(log, <String>['tête', 'pied']);
      });
    }

    testWidgets('rendu d\'application entièrement sous la coupe : rien n\'est '
        'atteint', (WidgetTester tester) async {
      await tester.pumpWidget(
        harness(
          SingleChildScrollView(
            child: ZChatMessageTile(
              message: assistant(<ZContentBlock>[
                longText(20),
                const ZTextBlock(text: 'riche'),
              ]),
              collapsedMaxHeight: 100,
            ),
          ),
          renderer: _RichRenderer(<String>[]),
        ),
      );
      await tester.pumpAndSettle();
      for (final String label in <String>['Copier', 'Pied']) {
        await _expectNeverReached(tester, find.text(label));
        await _expectNeverReachedBackwards(tester, find.text(label));
        await _expectNoArrowTo(tester, find.text(label), <Finder>[
          find.text(_fb(kZChatLabelShowMore)),
        ]);
      }
    });

    testWidgets('repli pendant qu\'une commande d\'application a le focus : '
        'aucune touche ne l\'actionne', (WidgetTester tester) async {
      final List<String> log = <String>[];
      final Set<LogicalKeyboardKey> activations = <LogicalKeyboardKey>{
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.numpadEnter,
        LogicalKeyboardKey.space,
        LogicalKeyboardKey.select,
        LogicalKeyboardKey.gameButtonA,
        LogicalKeyboardKey.contextMenu,
        LogicalKeyboardKey.f10,
      };
      late ZToggleController expand;
      await tester.pumpWidget(
        harness(
          _ControlledTile(
            block: _rich,
            onCite: (_) {},
            onController: (ZToggleController c) => expand = c,
          ),
          // Le rendu écoute aussi les touches lui-même.
          renderer: _RichRenderer(
            log,
            wrap: (Widget w) => Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onKeyEvent: (FocusNode node, KeyEvent event) {
                if (event is KeyDownEvent &&
                    activations.contains(event.logicalKey)) {
                  log.add('entendue ${event.logicalKey.keyLabel}');
                }
                return KeyEventResult.ignored;
              },
              child: w,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final Finder foot = find.text('Pied');
      expand.set();
      await tester.pumpAndSettle();
      expect(await _tabTo(tester, foot), isTrue);
      expand.clear();
      await tester.pumpAndSettle();
      expect(_on(tester, foot), isTrue, reason: 'focus resté');

      for (final LogicalKeyboardKey key in activations) {
        await _key(tester, key, shift: key == LogicalKeyboardKey.f10);
      }
      await _key(tester, LogicalKeyboardKey.enter, shift: true);
      expect(log, isEmpty);

      // Partie vers le haut, la flèche basse n'y revient pas.
      await _key(tester, LogicalKeyboardKey.arrowUp);
      expect(_on(tester, foot), isFalse);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_on(tester, foot), isFalse, reason: 'historique des flèches');
      await _expectNeverReached(tester, foot);
    });

    testWidgets('repli : les flèches ne remontent pas leur historique sous la '
        'coupe', (WidgetTester tester) async {
      late ZToggleController expand;
      await _pump(
        tester,
        _ControlledTile(
          block: _cited,
          onCite: (_) {},
          onController: (ZToggleController c) => expand = c,
        ),
      );
      expand.set();
      await tester.pumpAndSettle();
      expect(await _tabTo(tester, find.text('[1]')), isTrue);
      for (final String label in <String>['[2]', _fb(kZChatLabelShowLess)]) {
        await _key(tester, LogicalKeyboardKey.arrowDown);
        expect(_on(tester, find.text(label)), isTrue, reason: label);
      }
      expand.clear();
      await tester.pumpAndSettle();
      for (int i = 0; i < 3; i++) {
        await _key(tester, LogicalKeyboardKey.arrowUp);
        expect(_on(tester, find.text('[2]')), isFalse, reason: 'montée $i');
        expect(_on(tester, find.text('[3]')), isFalse, reason: 'montée $i');
      }
    });

    testWidgets('message replié à côté : une portée voisine garde son '
        'historique de flèches', (WidgetTester tester) async {
      await _pump(
        tester,
        SingleChildScrollView(
          child: Column(
            children: <Widget>[
              ZChatMessageTile(
                message: assistant(<ZContentBlock>[_cited]),
                collapsedMaxHeight: 100,
                onCitationTap: (_) {},
              ),
              FocusScope(
                child: Column(
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        TextButton(onPressed: () {}, child: const Text('A')),
                        TextButton(onPressed: () {}, child: const Text('B')),
                      ],
                    ),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        onPressed: () {},
                        child: const Text('Large'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
      Focus.of(tester.element(find.text('A'))).requestFocus();
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_on(tester, find.text('Large')), isTrue);
      // La flèche retour revient d'où l'on vient, non sur la plus proche (B).
      await _key(tester, LogicalKeyboardKey.arrowUp);
      expect(_on(tester, find.text('A')), isTrue);
    });

    testWidgets('portée de focus d\'un rendu d\'application : le Tab n\'y '
        'rentre pas sur la commande passée sous la coupe', (
      WidgetTester tester,
    ) async {
      final FocusScopeNode scope = FocusScopeNode(
        traversalEdgeBehavior: TraversalEdgeBehavior.parentScope,
      );
      addTearDown(scope.dispose);
      final List<String> log = <String>[];
      late ZToggleController expand;
      await tester.pumpWidget(
        harness(
          _ControlledTile(
            block: _rich,
            onCite: (_) {},
            onController: (ZToggleController c) => expand = c,
          ),
          renderer: _RichRenderer(
            log,
            wrap: (Widget w) => FocusScope(node: scope, child: w),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final Finder foot = find.text('Pied');
      expand.set();
      await tester.pumpAndSettle();
      // Le Tab va jusqu'au pied, puis le focus part ailleurs (un clic dans un
      // champ, une demande de l'application) : la portée s'en souvient.
      expect(await _tabTo(tester, foot), isTrue);
      Focus.of(
        tester.element(find.text(_fb(kZChatLabelShowLess))),
      ).requestFocus();
      await tester.pumpAndSettle();
      expect(scope.hasFocus, isFalse);
      expect(scope.focusedChild, isNotNull, reason: 'mémoire gardée');
      expand.clear();
      await tester.pumpAndSettle();

      await _expectNeverReached(tester, foot);
      await _expectNeverReachedBackwards(tester, foot);
      await _expectNoArrowTo(tester, foot, <Finder>[
        find.text(_fb(kZChatLabelShowMore)),
      ]);
      expect(await _tabTo(tester, find.text('Copier')), isTrue);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(log, <String>['tête']);
    });

    testWidgets('portée de focus entièrement sous la coupe : le Tab n\'y entre '
        'pas', (WidgetTester tester) async {
      await tester.pumpWidget(
        harness(
          SingleChildScrollView(
            child: Column(
              children: <Widget>[
                ZChatMessageTile(
                  message: assistant(<ZContentBlock>[
                    longText(20),
                    const ZTextBlock(text: 'riche'),
                  ]),
                  collapsedMaxHeight: 100,
                ),
                TextButton(onPressed: () {}, child: const Text('Après')),
              ],
            ),
          ),
          renderer: _RichRenderer(
            <String>[],
            wrap: (Widget w) => FocusScope(child: w),
          ),
        ),
      );
      await tester.pumpAndSettle();
      int after = 0;
      for (int i = 0; i < 12; i++) {
        await _key(tester, LogicalKeyboardKey.tab);
        if (_on(tester, find.text('Après'))) after++;
      }
      // Deux arrêts par tour : « Afficher plus » et « Après ».
      expect(after, 6);
    });

    testWidgets('un champ de saisie sous la coupe garde ses touches, et les '
        'raccourcis à modificateur passent', (WidgetTester tester) async {
      final FocusNode field = FocusNode();
      addTearDown(field.dispose);
      final List<String> log = <String>[];
      await tester.pumpWidget(
        harness(
          CallbackShortcuts(
            bindings: <ShortcutActivator, VoidCallback>{
              const SingleActivator(LogicalKeyboardKey.enter): () =>
                  log.add('Entrée'),
              const SingleActivator(
                LogicalKeyboardKey.enter,
                control: true,
              ): () => log.add('Ctrl+Entrée'),
            },
            child: SingleChildScrollView(
              child: ZChatMessageTile(
                message: assistant(<ZContentBlock>[_rich]),
                collapsedMaxHeight: 100,
              ),
            ),
          ),
          renderer: _RichRenderer(
            log,
            wrap: (Widget w) => Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[w, TextField(focusNode: field)],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Sur une commande coupée : Entrée ne va nulle part, Ctrl+Entrée reste
      // à l'application.
      final FocusNode foot = Focus.of(tester.element(find.text('Pied')));
      foot.requestFocus();
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.enter);
      expect(log, isEmpty);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await _key(tester, LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(log, <String>['Ctrl+Entrée']);

      // Dans le champ, coupé lui aussi, Entrée arrive.
      log.clear();
      field.requestFocus();
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.enter);
      expect(log, <String>['Entrée']);
    });

    testWidgets('un nœud de l\'application sorti du parcours y revient quand '
        'il quitte la tuile', (WidgetTester tester) async {
      final FocusNode mine = FocusNode();
      addTearDown(mine.dispose);
      Widget screen(List<ZContentBlock>? blocks, {required bool elsewhere}) =>
          harness(
            SingleChildScrollView(
              child: Column(
                children: <Widget>[
                  if (blocks != null)
                    ZChatMessageTile(
                      message: assistant(blocks),
                      collapsedMaxHeight: 100,
                    ),
                  if (elsewhere)
                    TextButton(
                      key: const ValueKey<String>('ailleurs'),
                      focusNode: mine,
                      onPressed: () {},
                      child: const Text('Ailleurs'),
                    ),
                ],
              ),
            ),
            renderer: _RichRenderer(<String>[], footNode: mine),
          );
      // Il quitte le contenu de la tuile, puis la tuile elle-même s'en va.
      for (final List<ZContentBlock>? then in <List<ZContentBlock>?>[
        <ZContentBlock>[longText(20)],
        null,
      ]) {
        await tester.pumpWidget(screen(<ZContentBlock>[_rich], elsewhere: false));
        await tester.pumpAndSettle();
        await _key(tester, LogicalKeyboardKey.tab);
        expect(mine.skipTraversal, isTrue, reason: 'coupé');
        await tester.pumpWidget(screen(then, elsewhere: true));
        await tester.pumpAndSettle();
        expect(
          await _tabTo(tester, find.text('Ailleurs')),
          isTrue,
          reason: '$then',
        );
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('lecteur d\'écran : le nœud focalisé porte le nom de la commande', () {
    testWidgets('renvois : chaque arrêt est un bouton nommé, le texte reste '
        'dit une seule fois', (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await _pump(
        tester,
        SingleChildScrollView(
          child: ZChatMessageTile(
            message: assistant(<ZContentBlock>[
              const ZTextBlock(text: 'Voir [1] puis [2].'),
              const ZTextBlock(text: 'Sans renvoi.'),
              const ZKeyDefinitionBlock(term: 'Terme', definition: 'Défini.'),
              const ZTextBlock(text: 'Enfin [3].'),
            ]),
            onCitationTap: (_) {},
          ),
        ),
      );
      for (final String label in <String>['[1]', '[2]', '[3]']) {
        await _key(tester, LogicalKeyboardKey.tab);
        final List<SemanticsData> on = _focused(tester);
        expect(on.map((SemanticsData d) => d.label), <String>[label]);
        expect(on.single.flagsCollection.isButton, isTrue, reason: label);
        expect(on.single.hasAction(SemanticsAction.tap), isTrue);
      }
      for (final String text in <String>[
        'puis',
        'Sans renvoi',
        'Terme',
        'Défini',
        'Enfin',
      ]) {
        expect(
          collectSemantics(tester, (SemanticsNode n) => n.label.contains(text)),
          hasLength(1),
          reason: '« $text » : une fois, dans le résumé',
        );
      }
      semantics.dispose();
    });

    testWidgets('renvois : un rendu d\'hôte voisin reste dit par le résumé '
        'seul', (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        harness(
          SingleChildScrollView(
            child: ZChatMessageTile(
              message: assistant(<ZContentBlock>[
                const ZTextBlock(text: 'Voir [1].'),
                const ZTextBlock(text: 'action'),
              ]),
              onCitationTap: (_) {},
            ),
          ),
          renderer: const _ButtonRenderer(),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        collectSemantics(
          tester,
          (SemanticsNode n) => n.label.contains('Action d\'hôte'),
        ),
        isEmpty,
      );
      semantics.dispose();
    });

    testWidgets('un renvoi qui arrive ne remonte pas le rendu d\'hôte', (
      WidgetTester tester,
    ) async {
      Widget tile(String text) => harness(
        SingleChildScrollView(
          child: ZChatMessageTile(
            message: assistant(<ZContentBlock>[
              ZTextBlock(text: text),
              const ZTextBlock(text: 'action'),
            ]),
            onCitationTap: (_) {},
          ),
        ),
        renderer: const _ButtonRenderer(),
      );
      await tester.pumpWidget(tile('Sans renvoi.'));
      final Element before = tester.element(find.byType(TextButton));
      await tester.pumpWidget(tile('Avec [1].'));
      expect(
        identical(tester.element(find.byType(TextButton)), before),
        isTrue,
      );
    });

    testWidgets('« Retirer » d\'une pièce jointe', (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final ZChatAttachmentController attachments =
          ZChatAttachmentController();
      addTearDown(attachments.dispose);
      attachments.add(
        ZPendingAttachment(
          bytes: Uint8List(10),
          fileName: 'photo.png',
          mimeType: 'image/png',
        ),
      );
      final String remove = _fb(kZChatLabelRemoveAttachment);
      final SemanticsData on = await _focusedOn(
        tester,
        ZChatAttachmentStrip(controller: attachments, onScanText: (_) {}),
        find.text(remove),
      );
      expect(on.label, remove);
      semantics.dispose();
    });

    testWidgets('« Afficher plus »', (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final SemanticsData on = await _focusedOn(
        tester,
        ZChatMessageTile(
          message: assistant(<ZContentBlock>[longText(20)]),
          collapsedMaxHeight: 100,
        ),
        find.text(_fb(kZChatLabelShowMore)),
      );
      expect(on.label, _fb(kZChatLabelShowMore));
      semantics.dispose();
    });

    testWidgets('en-tête d\'étapes de travail', (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final SemanticsData on = await _focusedOn(
        tester,
        ZChatWorkStepList(
          steps: const <ZChatWorkStep>[
            ZChatWorkStep(label: 'Recherche', state: ZChatWorkStepState.done),
          ],
          collapsible: true,
        ),
        find.text(_fb(kZChatLabelWorkSteps)),
      );
      expect(on.label, _fb(kZChatLabelWorkSteps));
      semantics.dispose();
    });

    testWidgets('action de capture', (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final SemanticsData on = await _focusedOn(
        tester,
        ZChatCaptureAction(label: 'Copier', onTap: () {}),
        find.text('Copier'),
      );
      expect(on.label, 'Copier');
      semantics.dispose();
    });

    testWidgets('diffusion à une seule action', (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final ZChatDiffusionService service = ZChatDiffusionService(
        exportService: const ZChatExportService(),
      );
      addTearDown(service.dispose);
      final SemanticsData on = await _focusedOn(
        tester,
        ZChatDiffusionBar(service: service, onSpeak: () {}),
        find.text(_fb(kZChatLabelSpeak)),
      );
      expect(on.label, _fb(kZChatLabelSpeak));
      semantics.dispose();
    });

    testWidgets('« Retirer » une source', (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final String remove = _fb(kZChatLabelRemoveSource);
      final SemanticsData on = await _focusedOn(
        tester,
        SizedBox(height: 400, child: ZNotebookSourcesPanel(port: _Sources())),
        find.text(remove),
      );
      expect(on.label, remove);
      semantics.dispose();
    });

    testWidgets('en-tête de groupe qui a une action', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final ZChatGroupExpansion expansion = ZChatGroupExpansion();
      addTearDown(expansion.dispose);
      final SemanticsData on = await _focusedOn(
        tester,
        SizedBox(
          height: 400,
          child: ZChatConversationList(
            items: <ZChatConversation>[_conv()],
            groupKeyOf: (ZChatConversation c) => c.id,
            groupExpansion: expansion,
            groupHeaderBuilder: (BuildContext _, Object? key, int count) =>
                Text('groupe-$key'),
            groupActionsBuilder:
                (BuildContext _, ZChatConversationGroup group) =>
                    <ZChatGroupAction>[
                      ZChatGroupAction(
                        icon: const SizedBox(width: 16, height: 16),
                        label: 'Créer',
                        onInvoke: (_) {},
                      ),
                    ],
          ),
        ),
        find.text('groupe-a'),
      );
      expect(on.label, 'groupe-a');
      semantics.dispose();
    });

    testWidgets('barre de sélection et page suivante', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final ZChatConversationSelection selection = ZChatConversationSelection()
        ..begin('a');
      addTearDown(selection.dispose);
      final Widget list = SizedBox(
        height: 400,
        child: ZChatConversationList(
          items: <ZChatConversation>[_conv()],
          selection: selection,
          onRetireSelected: (_) {},
          hasMore: true,
          autoLoadMore: false,
          onLoadMore: () {},
        ),
      );
      for (final String key in <String>[
        kZChatLabelRetireSelected,
        kZChatLabelExitSelection,
        kZChatLabelLoadMore,
      ]) {
        final SemanticsData on = await _focusedOn(
          tester,
          list,
          find.text(_fb(key)),
        );
        expect(on.label, _fb(key));
      }
      semantics.dispose();
    });

    testWidgets('action en ligne d\'une conversation', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final SemanticsData on = await _focusedOn(
        tester,
        ZChatConversationTile(
          conversation: _conv(),
          now: _now,
          onTap: (_) {},
          actions: <ZChatConversationAction>[
            ZChatConversationAction(
              labelKey: kZChatLabelExportPdf,
              onInvoke: (_) {},
            ),
          ],
        ),
        find.text(_fb(kZChatLabelExportPdf)),
      );
      expect(on.label, _fb(kZChatLabelExportPdf));
      semantics.dispose();
    });

    testWidgets('entrée de palette', (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final SemanticsData on = await _focusedOn(
        tester,
        ZTransformPaletteBar(
          palette: ZTransformPalette(<ZTransformPaletteEntry>[
            const ZTransformPaletteEntry(artifactKey: 'note', label: 'Note'),
          ]),
          onSelect: (ZTransformPaletteEntry _) async {},
        ),
        find.text('Note'),
      );
      expect(on.label, 'Note');
      semantics.dispose();
    });

    testWidgets('candidat de mention', (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final TextEditingController field = TextEditingController();
      addTearDown(field.dispose);
      final ZChatComposerAffordanceController panel =
          ZChatComposerAffordanceController(
            composer: field,
            onCandidate: (_, _) {},
            triggers: <ZChatMentionTrigger>[
              ZChatMentionTrigger(character: '@', sourceKey: 'f'),
            ],
            sources: ZChatMentionSources(<String, ZChatMentionSource>{
              'f': _Mentions(),
            }),
          );
      addTearDown(panel.dispose);
      await _pump(tester, ZChatComposerAffordanceOverlay(controller: panel));
      field.value = const TextEditingValue(
        text: '@x',
        selection: TextSelection.collapsed(offset: 2),
      );
      await tester.pumpAndSettle();
      expect(await _tabTo(tester, find.text('Zéro')), isTrue);
      expect(_focused(tester).map((SemanticsData d) => d.label), <String>[
        'Zéro',
      ]);
      semantics.dispose();
    });

    testWidgets('export du notebook', (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final FakeStreamPort stream = FakeStreamPort();
      addTearDown(stream.closeAll);
      final ZChatInMemoryTranscript transcript = ZChatInMemoryTranscript();
      addTearDown(transcript.dispose);
      await _pump(
        tester,
        ZChatNotebookScreen(
          streamPort: stream,
          transcript: transcript,
          conversationId: 'c1',
          cursorColor: const Color(0xFF000000),
          exportPort: _Export(),
        ),
      );
      expect(
        await _tabTo(tester, find.text(_fb(kZChatLabelExportPdf))),
        isTrue,
      );
      expect(_focused(tester).map((SemanticsData d) => d.label), <String>[
        _fb(kZChatLabelExportPdf),
      ]);
      semantics.dispose();
    });

    testWidgets('tuile de conversation', (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final SemanticsData on = await _focusedOn(
        tester,
        ZChatConversationTile(
          conversation: _conv(),
          now: _now,
          onTap: (_) {},
          actions: <ZChatConversationAction>[
            ZChatConversationAction(
              labelKey: kZChatLabelExportPdf,
              onInvoke: (_) {},
            ),
          ],
        ),
        find.text('Alpha'),
      );
      expect(on.label, startsWith('Alpha'));
      expect(on.label, isNot(contains(_fb(kZChatLabelExportPdf))));
      expect(on.hasAction(SemanticsAction.tap), isTrue);
      semantics.dispose();
    });
  });

  group('Échap, menu fermé : la touche reste à l\'hôte', () {
    Future<void> expectDialogClosed(
      WidgetTester tester,
      Widget child,
      Finder target,
    ) async {
      await _pump(
        tester,
        Builder(
          builder: (BuildContext context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (BuildContext context) => Dialog(child: child),
            ),
            child: const Text('ouvrir le dialogue'),
          ),
        ),
      );
      await tester.tap(find.text('ouvrir le dialogue'));
      await tester.pumpAndSettle();
      expect(await _tabTo(tester, target), isTrue);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(find.byType(Dialog), findsNothing);
    }

    testWidgets('écoute d\'Échap sans fermeture à faire', (
      WidgetTester tester,
    ) async {
      await expectDialogClosed(
        tester,
        ZChatEscapeScope(
          onEscape: null,
          child: ZChatCaptureAction(label: 'Copier', onTap: () {}),
        ),
        find.text('Copier'),
      );
    });

    testWidgets('sélecteur d\'effort', (WidgetTester tester) async {
      final ZChatSettingsController settings = ZChatSettingsController();
      addTearDown(settings.dispose);
      await expectDialogClosed(
        tester,
        ZChatComposerEffortSelector(controller: settings),
        find.text(_fb(kZChatLabelResponseLength)),
      );
    });

    testWidgets('« Ajouter »', (WidgetTester tester) async {
      await expectDialogClosed(
        tester,
        ZChatComposerPickerTrigger(
          actions: <ZChatComposerPickerAction>[
            ZChatComposerPickerAction(label: 'Photo', onTap: () {}),
          ],
        ),
        find.text(_fb(kZChatLabelAttachmentPickers)),
      );
    });

    testWidgets('sélecteur de modèle', (WidgetTester tester) async {
      await expectDialogClosed(
        tester,
        ZChatComposerModelSelector(
          options: const <ZChatModelOption>[
            ZChatModelOption(id: 'mini', label: 'Mini'),
          ],
          activeId: 'mini',
          onSelect: (_) {},
        ),
        find.text('Mini'),
      );
    });

    testWidgets('actions repliées d\'une conversation', (
      WidgetTester tester,
    ) async {
      await expectDialogClosed(
        tester,
        SizedBox(
          width: 300,
          child: ZChatConversationTile(
            conversation: _conv(),
            now: _now,
            onTap: (_) {},
            actions: <ZChatConversationAction>[
              ZChatConversationAction(
                labelKey: kZChatLabelExportPdf,
                onInvoke: (_) {},
              ),
            ],
          ),
        ),
        find.text(_fb(kZChatLabelConversationActions)),
      );
    });
  });
}
