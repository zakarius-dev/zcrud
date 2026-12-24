// Le premier montage d'une application (`runApp`) a lieu hors de toute trame. Il
// n'arrive qu'une fois : ce test reste seul dans son fichier.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

class _Restaure extends StatefulWidget {
  const _Restaure(this.ctx);
  final ZFieldWidgetContext ctx;
  @override
  State<_Restaure> createState() => _RestaureState();
}

class _RestaureState extends State<_Restaure> {
  @override
  void initState() {
    super.initState();
    // Un brouillon restauré : affiché dès le montage, pas encore écrit.
    widget.ctx.setPendingInput?.call(ZPendingInput(commit: () {}));
  }

  @override
  Widget build(BuildContext context) => const Text('brouillon');
}

void main() {
  test('signaler dans `initState` au premier `runApp`', () {
    final TestWidgetsFlutterBinding binding =
        TestWidgetsFlutterBinding.ensureInitialized();
    expect(binding.rootElement, isNull, reason: 'c’est le premier montage');
    final List<String> erreurs = <String>[];
    final FlutterExceptionHandler? avant = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails d) =>
        erreurs.add(d.exceptionAsString().split('\n').first);
    final ZFormController form = ZFormController();
    addTearDown(form.dispose);
    // Ce que fait `runApp`, sans attendre de trame.
    binding.attachRootWidget(binding.wrapWithDefaultView(MaterialApp(
      home: ZcrudScope(
        widgetRegistry: ZWidgetRegistry()
          ..register(EditionFieldType.custom.name,
              (_, ZFieldWidgetContext ctx) => _Restaure(ctx)),
        child: Scaffold(
          body: ZDiscardGuard(
            controller: form,
            child: ZFieldWidget(
              controller: form,
              field:
                  const ZFieldSpec(name: 'note', type: EditionFieldType.custom),
            ),
          ),
        ),
      ),
    )));
    FlutterError.onError = avant;
    expect(erreurs, isEmpty);
    expect(find.text('brouillon'), findsOneWidget);
    binding
      ..handleBeginFrame(Duration.zero)
      ..handleDrawFrame();
    expect(form.pendingInputNames, <String>['note'],
        reason: 'signalé juste après la trame');
  });
}
