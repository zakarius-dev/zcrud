/// **CR-IFFD-52** — rendu par défaut ET listes ORDONNÉES : les voies typées
/// acceptent `onReorder`, avec `itemIds` **DÉRIVÉ des modèles** (jamais fourni
/// par l'hôte) — la garde « identité stable par item » passe de DÉCLARÉE à
/// **VÉRIFIÉE SUR PIÈCES**.
///
/// 🔴 **Ce que ces gardes mesurent** (une garde « la voie typée accepte
/// onReorder » serait inutile — angle mort connu) :
///
/// * le **glisser déplace la BONNE carte** (drag RÉEL depuis la poignée,
///   patron CR-IFFD-15/CR-LEX-79 : geometry avant/après + indices notifiés) ;
/// * l'item **éphémère** (`id` nul/vide) est **REFUSÉ à la construction**
///   (assert nommant l'INDEX et le remède) ;
/// * l'id **DUPLIQUÉ** est refusé (mapping id→index ambigu — même classe de
///   défaut) ;
/// * `onReorder` + rail horizontal (donc + `railPreviewCount`) : **refusé**
///   (l'espace visible ≠ l'espace persistable — le défaut original) ;
/// * sans `onReorder` : `itemIds` reste `null` — rendu antérieur STRICTEMENT
///   inchangé, même avec des items éphémères ;
/// * garde de SOURCE : les trois voies typées exposent les paramètres de
///   réordonnancement **et n'exposent JAMAIS `itemIds`** (le refus délibéré —
///   le fournir recréerait l'espace de divergence que la voie typée élimine).
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_exam/zcrud_exam.dart';
import 'package:zcrud_flashcard/zcrud_flashcard.dart';
import 'package:zcrud_mindmap/zcrud_mindmap.dart';
import 'package:zcrud_study/zcrud_study.dart';

// Réutilise le scanner de constructeurs de la garde de parité CR-IFFD-48
// (fonction publique du fichier de test voisin — importer n'exécute pas
// son `main`).
import 'cr_iffd48_parity_guard_test.dart' show zNamedCtorParams;

/// Sentinelle « id par défaut » — permet de passer un `null` RÉEL au modèle
/// (un `id ?? 'c$i'` avalerait le null explicite : c'est exactement le bug de
/// fixture qui rendrait la garde éphémère verte à tort).
const String _kDefaultId = '\u0000use-default';

ZFlashcard _card(int i, {String? id = _kDefaultId}) => ZFlashcard(
      id: identical(id, _kDefaultId) ? 'c$i' : id,
      question: 'Question numéro $i',
      type: ZFlashcardType.openQuestion,
    );

ZMindmap _map(int i, {String? id}) => ZMindmap(
      id: id ?? 'm$i',
      folderId: 'f1',
      title: 'Plan de révision $i',
    );

ZExam _exam(int i, {String? id = _kDefaultId}) => ZExam(
      id: identical(id, _kDefaultId) ? 'e$i' : id,
      folderId: 'f1',
      title: 'Examen numéro $i',
    );

Future<void> _pump(WidgetTester tester, ZStudyToolsSectionSpec spec) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ZSectionedStudyLayout(sections: <ZStudyToolsSectionSpec>[spec]),
        ),
      ),
    );

double _dy(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text, findRichText: true)).dy;

void main() {
  // ─────────────────────────────────────── le glisser déplace la BONNE carte ─
  group('CR-IFFD-52 — drag RÉEL sur la voie typée `.flashcards`', () {
    testWidgets('🔴 glisser la carte 0 depuis SA poignée la déplace ELLE '
        '(géométrie avant/après + indices notifiés)', (tester) async {
      final List<List<int>> moves = <List<int>>[];
      await _pump(
        tester,
        ZStudyToolsSectionSpec.flashcards(
          id: 'cards',
          title: 'Cartes',
          cards: <ZFlashcard>[for (var i = 0; i < 3; i++) _card(i)],
          emptyState: const Text('vide'),
          onReorder: (int o, int n) => moves.add(<int>[o, n]),
          reorderHandleSemanticLabel: 'REORDONNER-XYZ',
        ),
      );
      // Chemin réordonnable LISTE bien monté (pas la grille, pas l'empilement).
      expect(find.byType(ReorderableListView), findsOneWidget);
      // Ordre visuel initial : 0 au-dessus de 1, 1 au-dessus de 2.
      expect(_dy(tester, 'Question numéro 0'),
          lessThan(_dy(tester, 'Question numéro 1')));

      // Drag RÉEL depuis la POIGNÉE de la carte 0 (patron CR-LEX-79 G6).
      final Offset handle0 =
          tester.getCenter(find.byIcon(Icons.drag_handle).first);
      final TestGesture gesture = await tester.startGesture(handle0);
      await tester.pump(kLongPressTimeout);
      await gesture.moveBy(const Offset(0, 160));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      // (a) L'hôte est notifié — et UNE seule fois.
      expect(moves, hasLength(1));
      expect(moves.single[0], 0, reason: 'c\'est la carte 0 qui a été saisie');
      // (b) La BONNE carte a bougé : la question 0 n'est PLUS au-dessus de la
      // question 1 (état optimiste local, appliqué au rendu).
      expect(_dy(tester, 'Question numéro 0'),
          greaterThan(_dy(tester, 'Question numéro 1')),
          reason: 'le glisser doit déplacer la carte SAISIE, pas une autre');
    });

    testWidgets('les indices notifiés permettent la persistance EXACTE '
        '(zReorderIds sur les ids dérivés = ordre rendu)', (tester) async {
      final List<List<int>> moves = <List<int>>[];
      final List<ZFlashcard> cards = <ZFlashcard>[
        for (var i = 0; i < 3; i++) _card(i),
      ];
      await _pump(
        tester,
        ZStudyToolsSectionSpec.flashcards(
          id: 'cards',
          title: 'Cartes',
          cards: cards,
          emptyState: const Text('vide'),
          onReorder: (int o, int n) => moves.add(<int>[o, n]),
        ),
      );
      final ReorderableListView rlv =
          tester.widget<ReorderableListView>(find.byType(ReorderableListView));
      rlv.onReorderItem!(1, 0);
      await tester.pumpAndSettle();

      expect(moves, <List<int>>[
        <int>[1, 0],
      ]);
      // L'hôte persiste avec zReorderIds sur les ids DÉRIVÉS (c0..c2) : l'ordre
      // obtenu correspond au rendu (symétrie test/impl CR-IFFD-15).
      final List<String> persisted =
          zReorderIds(<String>['c0', 'c1', 'c2'], 1, 0);
      expect(persisted, <String>['c1', 'c0', 'c2']);
      expect(_dy(tester, 'Question numéro 1'),
          lessThan(_dy(tester, 'Question numéro 0')));
    });
  });

  group('CR-IFFD-52 — les trois voies typées montent le chemin réordonnable',
      () {
    testWidgets('.mindmaps : drag câblé, bonne carte déplacée', (tester) async {
      final List<List<int>> moves = <List<int>>[];
      await _pump(
        tester,
        ZStudyToolsSectionSpec.mindmaps(
          id: 'maps',
          title: 'Cartes mentales',
          maps: <ZMindmap>[for (var i = 0; i < 3; i++) _map(i)],
          emptyState: const Text('vide'),
          onReorder: (int o, int n) => moves.add(<int>[o, n]),
        ),
      );
      expect(find.byType(ReorderableListView), findsOneWidget);
      tester
          .widget<ReorderableListView>(find.byType(ReorderableListView))
          .onReorderItem!(0, 2);
      await tester.pumpAndSettle();
      expect(moves, <List<int>>[
        <int>[0, 2],
      ]);
      expect(_dy(tester, 'Plan de révision 0'),
          greaterThan(_dy(tester, 'Plan de révision 2')));
    });

    testWidgets('.exams : drag câblé, bonne carte déplacée', (tester) async {
      final List<List<int>> moves = <List<int>>[];
      await _pump(
        tester,
        ZStudyToolsSectionSpec.exams(
          id: 'exams',
          title: 'Examens',
          exams: <ZExam>[for (var i = 0; i < 3; i++) _exam(i)],
          emptyState: const Text('vide'),
          onReorder: (int o, int n) => moves.add(<int>[o, n]),
        ),
      );
      expect(find.byType(ReorderableListView), findsOneWidget);
      tester
          .widget<ReorderableListView>(find.byType(ReorderableListView))
          .onReorderItem!(0, 2);
      await tester.pumpAndSettle();
      expect(moves, <List<int>>[
        <int>[0, 2],
      ]);
      expect(_dy(tester, 'Examen numéro 0'),
          greaterThan(_dy(tester, 'Examen numéro 2')));
    });
  });

  // ───────────────────────────────────────── refus VÉRIFIÉ SUR PIÈCES ─
  group('CR-IFFD-52 — l\'identité est VÉRIFIÉE, pas déclarée', () {
    test('🔴 carte ÉPHÉMÈRE (id nul) + onReorder ⇒ REFUS à la construction, '
        'l\'assert NOMME l\'index et le remède', () {
      expect(
        () => ZStudyToolsSectionSpec.flashcards(
          id: 'cards',
          title: 'Cartes',
          cards: <ZFlashcard>[_card(0), _card(1, id: null), _card(2)],
          emptyState: const SizedBox.shrink(),
          onReorder: (int o, int n) {},
        ),
        throwsA(
          isA<AssertionError>().having(
            (AssertionError e) => e.message.toString(),
            'message',
            allOf(
              contains('index 1'),
              contains('ÉPHÉMÈRE'),
              contains('persiste'),
            ),
          ),
        ),
      );
    });

    test('🔴 mindmap éphémère (id VIDE, non-nullable) ⇒ même refus', () {
      expect(
        () => ZStudyToolsSectionSpec.mindmaps(
          id: 'maps',
          title: 'Cartes mentales',
          maps: <ZMindmap>[_map(0), _map(1, id: '')],
          emptyState: const SizedBox.shrink(),
          onReorder: (int o, int n) {},
        ),
        throwsA(
          isA<AssertionError>().having(
            (AssertionError e) => e.message.toString(),
            'message',
            contains('index 1'),
          ),
        ),
      );
    });

    test('🔴 examen éphémère (id nul) ⇒ même refus', () {
      expect(
        () => ZStudyToolsSectionSpec.exams(
          id: 'exams',
          title: 'Examens',
          exams: <ZExam>[_exam(0, id: null)],
          emptyState: const SizedBox.shrink(),
          onReorder: (int o, int n) {},
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('🔴 id DUPLIQUÉ + onReorder ⇒ refus (mapping id→index ambigu)', () {
      expect(
        () => ZStudyToolsSectionSpec.flashcards(
          id: 'cards',
          title: 'Cartes',
          cards: <ZFlashcard>[_card(0), _card(1, id: 'c0')],
          emptyState: const SizedBox.shrink(),
          onReorder: (int o, int n) {},
        ),
        throwsA(
          isA<AssertionError>().having(
            (AssertionError e) => e.message.toString(),
            'message',
            contains('DUPLIQUÉ'),
          ),
        ),
      );
    });

    test('🔴 onReorder + axe HORIZONTAL ⇒ refus (rail non réordonnable)', () {
      expect(
        () => ZStudyToolsSectionSpec.flashcards(
          id: 'cards',
          title: 'Cartes',
          cards: <ZFlashcard>[_card(0)],
          emptyState: const SizedBox.shrink(),
          axis: Axis.horizontal,
          onReorder: (int o, int n) {},
        ),
        throwsA(
          isA<AssertionError>().having(
            (AssertionError e) => e.message.toString(),
            'message',
            contains('persistable'),
          ),
        ),
      );
    });

    test('🔴 onReorder + railPreviewCount ⇒ refus (espace visible ≠ espace '
        'persistable — le défaut original)', () {
      expect(
        () => ZStudyToolsSectionSpec.flashcards(
          id: 'cards',
          title: 'Cartes',
          cards: <ZFlashcard>[for (var i = 0; i < 6; i++) _card(i)],
          emptyState: const SizedBox.shrink(),
          axis: Axis.horizontal,
          railPreviewCount: 3,
          onReorder: (int o, int n) {},
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('sans onReorder : itemIds reste NUL (rendu antérieur STRICT), même '
        'avec des items éphémères', () {
      final ZStudyToolsSectionSpec spec = ZStudyToolsSectionSpec.flashcards(
        id: 'cards',
        title: 'Cartes',
        cards: <ZFlashcard>[_card(0, id: null), _card(1)],
        emptyState: const SizedBox.shrink(),
      );
      expect(spec.itemIds, isNull);
      expect(spec.onReorder, isNull);
    });

    test('onReorder + ids sains ⇒ itemIds DÉRIVÉS des modèles, dans l\'ordre',
        () {
      final ZStudyToolsSectionSpec spec = ZStudyToolsSectionSpec.flashcards(
        id: 'cards',
        title: 'Cartes',
        cards: <ZFlashcard>[for (var i = 0; i < 3; i++) _card(i)],
        emptyState: const SizedBox.shrink(),
        onReorder: (int o, int n) {},
      );
      expect(spec.itemIds, <String>['c0', 'c1', 'c2']);
      expect(spec.onReorder, isNotNull);
      // L'invariant du constructeur principal tient PAR CONSTRUCTION.
      expect(spec.itemIds!.length, spec.itemCount);
    });
  });

  // ───────────────────────────────────────────────────── garde de SOURCE ─
  group('CR-IFFD-52 — garde de source (recensement des paramètres)', () {
    const String specFile =
        'lib/src/presentation/z_study_tools_section_spec.dart';
    const List<String> ctors = <String>[
      'ZStudyToolsSectionSpec.flashcards({',
      'ZStudyToolsSectionSpec.mindmaps({',
      'ZStudyToolsSectionSpec.exams({',
    ];
    const List<String> reorderParams = <String>[
      'onReorder',
      'reorderHandleSemanticLabel',
      'reorderHandleIcon',
      'reorderMoveBeforeSemanticLabel',
      'reorderMoveAfterSemanticLabel',
    ];

    String sourceOf() {
      // Ancrage racine (melos.yaml), jamais un `../` relatif.
      Directory dir = Directory.current.absolute;
      for (int i = 0; i < 8; i++) {
        if (File('${dir.path}/melos.yaml').existsSync()) break;
        dir = dir.parent;
      }
      final File f = File('${dir.path}/packages/zcrud_study/$specFile');
      expect(f.existsSync(), isTrue, reason: 'sonde cassée : ${f.path}');
      return f.readAsStringSync();
    }

    test('🔴 chaque voie typée expose les 5 paramètres de réordonnancement '
        'ET refuse `itemIds` (grep négatif MONTRÉ)', () {
      final String src = sourceOf();
      for (final String header in ctors) {
        final List<String>? params = zNamedCtorParams(src, header);
        expect(params, isNotNull, reason: 'sonde cassée : $header introuvable');
        expect(params!.length, greaterThan(10),
            reason: 'extraction suspecte : $header rend $params');
        for (final String p in reorderParams) {
          expect(params, contains(p),
              reason: '🔴 PARITÉ ROMPUE : `$p` absent de `$header` — les '
                  'paramètres de réordonnancement du constructeur principal '
                  'doivent être atteignables depuis chaque voie typée '
                  '(CR-IFFD-52).');
        }
        // Le REFUS délibéré : `itemIds` n'est JAMAIS un paramètre de la voie
        // typée — le fournir recréerait l'espace de divergence (hôte vs
        // modèles) que la dérivation élimine.
        expect(params, isNot(contains('itemIds')),
            reason: '🔴 `$header` expose `itemIds` : la voie typée doit le '
                'DÉRIVER des modèles, jamais le déléguer à l\'hôte '
                '(étude CR-IFFD-52, refus documenté).');
      }
    });

    test('le libellé visible (CR-50 ③) est aussi relayé par les voies typées',
        () {
      final String src = sourceOf();
      for (final String header in ctors) {
        expect(zNamedCtorParams(src, header), contains('secondaryActionLabel'));
      }
    });
  });
}
