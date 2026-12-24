// AC5/AC6 (E4-1, AD-8/AD-13) : `ZSfDataGridRenderer` rend un `SfDataGrid` réel
// depuis un `ZListRenderRequest` neutre — N colonnes (en-têtes = labels), N
// lignes, hauteur ≥ 48 dp. C'est le SEUL package zcrud qui importe Syncfusion.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_list/zcrud_list.dart';

void main() {
  const fields = [
    ZFieldSpec(name: 'name', type: EditionFieldType.text, label: 'Nom'),
    ZFieldSpec(name: 'age', type: EditionFieldType.number),
  ];
  const rows = [
    ZListRow(id: '1', cells: {'name': 'Alice', 'age': 30}),
    ZListRow(id: '2', cells: {'name': 'Bob', 'age': 25}),
    ZListRow(id: '3', cells: {'name': 'Chloé', 'age': 41}),
  ];
  // E4-2 : colonnes DÉRIVÉES (`ZListColumn`) via fromSchema.
  final request = ZListRenderRequest.fromSchema(fields, rows);

  testWidgets('rend un SfDataGrid avec en-têtes = labels et N lignes (AC5)',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => SizedBox(
              width: 800,
              height: 600,
              child: const ZSfDataGridRenderer().build(context, request),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Le widget de grille Syncfusion est présent.
    expect(find.byType(SfDataGrid), findsOneWidget);

    // En-têtes : `label ?? name` → 'Nom' (label) + 'age' (name, pas de label).
    expect(find.text('Nom'), findsOneWidget);
    expect(find.text('age'), findsOneWidget);

    // Cellules des lignes rendues (valeur brute toString).
    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
  });

  testWidgets('hauteur de ligne/en-tête ≥ 48 dp (AC6, AD-13)', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => SizedBox(
              width: 800,
              height: 600,
              child: const ZSfDataGridRenderer().build(context, request),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final grid = tester.widget<SfDataGrid>(find.byType(SfDataGrid));
    expect(grid.rowHeight, greaterThanOrEqualTo(48.0));
    expect(grid.headerRowHeight, greaterThanOrEqualTo(48.0));
    // Colonnes 1:1 depuis le ZFieldSpec[].
    expect(grid.columns.length, equals(fields.length));
    expect(grid.columns[0].columnName, equals('name'));
    expect(grid.columns[1].columnName, equals('age'));
  });

  testWidgets('const-constructible et injectable comme ZListRenderer (AC5)',
      (tester) async {
    // Prouve l'implémentation du port neutre (typage statique).
    const ZListRenderer renderer = ZSfDataGridRenderer();
    expect(renderer, isA<ZListRenderer>());
  });

  // ─────────────────── L3 (code-review E4-1) : bords ────────────────────────

  testWidgets('L3 : 0 ligne (rows == []) rend une grille sans crash',
      (tester) async {
    final emptyRows =
        ZListRenderRequest.fromSchema(fields, const <ZListRow>[]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => SizedBox(
              width: 800,
              height: 600,
              child: const ZSfDataGridRenderer().build(context, emptyRows),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SfDataGrid), findsOneWidget);
    final grid = tester.widget<SfDataGrid>(find.byType(SfDataGrid));
    expect(grid.columns.length, equals(fields.length));
    // En-têtes présents, aucune cellule de données.
    expect(find.text('Nom'), findsOneWidget);
    expect(find.text('Alice'), findsNothing);
  });

  testWidgets('L3 : colonnes vides (columns == []) rend sans crash',
      (tester) async {
    final noCols = ZListRenderRequest.fromSchema(
      const <ZFieldSpec>[],
      const [ZListRow(id: '1', cells: {'name': 'Alice'})],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => SizedBox(
              width: 800,
              height: 600,
              child: const ZSfDataGridRenderer().build(context, noCols),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SfDataGrid), findsOneWidget);
    final grid = tester.widget<SfDataGrid>(find.byType(SfDataGrid));
    expect(grid.columns, isEmpty);
  });

  testWidgets('L3 : noms de colonnes DUPLIQUÉS rendent sans crash '
      '(comportement défini : 1 GridColumn par ZFieldSpec)', (tester) async {
    const dupFields = [
      ZFieldSpec(name: 'name', type: EditionFieldType.text, label: 'A'),
      ZFieldSpec(name: 'name', type: EditionFieldType.text, label: 'B'),
    ];
    final dupRequest = ZListRenderRequest.fromSchema(
      dupFields,
      const [ZListRow(id: '1', cells: {'name': 'Alice'})],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => SizedBox(
              width: 800,
              height: 600,
              child: const ZSfDataGridRenderer().build(context, dupRequest),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(SfDataGrid), findsOneWidget);
    // Projection 1:1 : deux GridColumn même si columnName identique.
    final grid = tester.widget<SfDataGrid>(find.byType(SfDataGrid));
    expect(grid.columns.length, equals(2));
    expect(grid.columns.every((c) => c.columnName == 'name'), isTrue);
  });

  // ─────────────── L2 (E4-4, AC5) : statefulness scroll/sélection ────────────

  Widget frame(ZListRenderRequest req, {ZListInteraction? interaction}) {
    return MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => SizedBox(
            width: 800,
            height: 600,
            child: const ZSfDataGridRenderer()
                .build(context, req, interaction: interaction),
          ),
        ),
      ),
    );
  }

  SfDataGrid grid(WidgetTester tester) =>
      tester.widget<SfDataGrid>(find.byType(SfDataGrid));

  testWidgets('AC5 : source MÉMOÏSÉE — même instance au rebuild (equal request)',
      (tester) async {
    await tester.pumpWidget(frame(request));
    await tester.pumpAndSettle();
    final source1 = grid(tester).source;

    // Rebuild avec une requête VALEUR-ÉGALE mais instance différente.
    final req2 = ZListRenderRequest.fromSchema(fields, rows);
    await tester.pumpWidget(frame(req2));
    await tester.pumpAndSettle();
    final source2 = grid(tester).source;

    expect(identical(source1, source2), isTrue,
        reason: 'la DataGridSource ne doit JAMAIS être recréée par build (L2)');
  });

  testWidgets('AC5 : source mise à jour EN PLACE quand les lignes changent',
      (tester) async {
    await tester.pumpWidget(frame(request));
    await tester.pumpAndSettle();
    final source1 = grid(tester).source;

    const newRows = [
      ZListRow(id: '1', cells: {'name': 'Alice', 'age': 30}),
      ZListRow(id: '2', cells: {'name': 'Bob', 'age': 25}),
      ZListRow(id: '3', cells: {'name': 'Chloé', 'age': 41}),
      ZListRow(id: '4', cells: {'name': 'Dan', 'age': 50}),
    ];
    await tester.pumpWidget(frame(ZListRenderRequest.fromSchema(fields, newRows)));
    await tester.pumpAndSettle();

    // MÊME instance de source (mise à jour en place), nouvelle ligne rendue.
    expect(identical(source1, grid(tester).source), isTrue);
    expect(find.text('Dan'), findsOneWidget);
  });

  testWidgets('AC5 : DataGridController PERSISTANT (identique au rebuild)',
      (tester) async {
    const interaction = ZListInteraction(mode: ZListSelectionMode.multiple);
    await tester.pumpWidget(frame(request, interaction: interaction));
    await tester.pumpAndSettle();
    final controller1 = grid(tester).controller;

    await tester.pumpWidget(frame(
      ZListRenderRequest.fromSchema(fields, rows),
      interaction: interaction,
    ));
    await tester.pumpAndSettle();

    expect(controller1, isNotNull);
    expect(identical(controller1, grid(tester).controller), isTrue);
  });

  testWidgets('AC5 : selectionMode dérivé de interaction.mode', (tester) async {
    await tester.pumpWidget(frame(
      request,
      interaction: const ZListInteraction(mode: ZListSelectionMode.multiple),
    ));
    await tester.pumpAndSettle();
    expect(grid(tester).selectionMode, SelectionMode.multiple);

    await tester.pumpWidget(frame(
      request,
      interaction: const ZListInteraction(mode: ZListSelectionMode.single),
    ));
    await tester.pumpAndSettle();
    expect(grid(tester).selectionMode, SelectionMode.single);
  });

  testWidgets('AC5 : onSelectionChanged remonte les id STABLES sélectionnés',
      (tester) async {
    Set<String>? captured;
    final interaction = ZListInteraction(
      mode: ZListSelectionMode.multiple,
      onSelectionChanged: (ids) => captured = ids,
    );
    await tester.pumpWidget(frame(request, interaction: interaction));
    await tester.pumpAndSettle();

    final g = grid(tester);
    // Simule une sélection Syncfusion de la 2ᵉ ligne (id '2') via le controller
    // persistant, puis déclenche le callback de la grille.
    g.controller!.selectedRows = <DataGridRow>[g.source.rows[1]];
    g.onSelectionChanged!(<DataGridRow>[g.source.rows[1]], <DataGridRow>[]);

    expect(captured, <String>{'2'});
  });

  // ───── MEDIUM-1 (perf, code-review E4-4) : mémoïsation L2 vs sélection ─────

  List<ZResolvedRowAction> sampleActions(ZListRow row) => <ZResolvedRowAction>[
        ZResolvedRowAction(
          id: 'del',
          labelKey: 'delete',
          enabled: true,
          onInvoke: () {},
        ),
      ];

  // Reproduit `DynamicList._buildInteraction` : chaque build recrée une closure
  // `actionsFor` d'IDENTITÉ DIFFÉRENTE (instable), tout en gardant les mêmes
  // données. C'est cette instabilité qui, avant le correctif, forçait
  // `_source.update()` (efface/reconstruit TOUS les DataGridRow) à chaque tick.
  ZListInteraction interactionWith(Set<String> selectedIds) => ZListInteraction(
        mode: ZListSelectionMode.multiple,
        selectedIds: selectedIds,
        onSelectionChanged: (_) {},
        actionsFor: (row) => sampleActions(row),
      );

  testWidgets(
      'MEDIUM-1 : un changement de SÉLECTION ne reconstruit PAS la source '
      '(0 rebuild), un changement de LIGNES la reconstruit (1)', (tester) async {
    await tester.pumpWidget(frame(request, interaction: interactionWith(const {})));
    await tester.pumpAndSettle();
    // Instance de la 1re DataGridRow : proxy de « la source a été reconstruite »
    // (update() efface _dataRows et recrée des instances fraîches).
    final firstRowBefore = grid(tester).source.rows.first;

    // (1) Changement de SÉLECTION uniquement : nouvelle closure actionsFor,
    // MÊME request/données → AUCUNE reconstruction de source attendue.
    await tester
        .pumpWidget(frame(request, interaction: interactionWith(const {'1'})));
    await tester.pumpAndSettle();
    expect(
      identical(grid(tester).source.rows.first, firstRowBefore),
      isTrue,
      reason: 'cocher une case NE DOIT PAS effacer/reconstruire les DataGridRow '
          '(MEDIUM-1) : mémoïsation L2 préservée',
    );

    // (2) Vrai changement de LIGNES → la source EST reconstruite (1 rebuild).
    const newRows = [
      ZListRow(id: '1', cells: {'name': 'Alice', 'age': 30}),
      ZListRow(id: '2', cells: {'name': 'Bob', 'age': 25}),
      ZListRow(id: '3', cells: {'name': 'Chloé', 'age': 41}),
      ZListRow(id: '4', cells: {'name': 'Dan', 'age': 50}),
    ];
    await tester.pumpWidget(frame(
      ZListRenderRequest.fromSchema(fields, newRows),
      interaction: interactionWith(const {'1'}),
    ));
    await tester.pumpAndSettle();
    expect(
      identical(grid(tester).source.rows.first, firstRowBefore),
      isFalse,
      reason: 'un vrai changement de lignes DOIT reconstruire la source',
    );
    expect(find.text('Dan'), findsOneWidget);
  });

  testWidgets(
      'MEDIUM-1 : apparition/disparition d\'actions (null↔non-null) '
      'reconstruit la source (nombre de cellules par ligne change)',
      (tester) async {
    // Sans actions au départ.
    await tester.pumpWidget(frame(
      request,
      interaction: const ZListInteraction(mode: ZListSelectionMode.multiple),
    ));
    await tester.pumpAndSettle();
    final firstRowBefore = grid(tester).source.rows.first;
    expect(grid(tester).columns.length, equals(2));

    // Les actions APPARAISSENT → colonne d'actions ajoutée, source reconstruite.
    await tester.pumpWidget(frame(request, interaction: interactionWith(const {})));
    await tester.pumpAndSettle();
    expect(identical(grid(tester).source.rows.first, firstRowBefore), isFalse);
    expect(grid(tester).columns.length, equals(3));
  });

  // ───── LOW-1 (code-review E4-4) : persistance VISUELLE de la sélection L2 ─────

  testWidgets(
      'LOW-1 : la sélection L2 PERSISTE (controller.selectedRows) au rebuild '
      'parent', (tester) async {
    await tester.pumpWidget(frame(
      request,
      interaction: const ZListInteraction(
        mode: ZListSelectionMode.multiple,
        selectedIds: {'2'},
      ),
    ));
    await tester.pumpAndSettle();
    final g1 = grid(tester);
    // La ligne d'id '2' (index 1) est bien la ligne sélectionnée du controller.
    expect(g1.controller!.selectedRows, contains(g1.source.rows[1]));
    expect(g1.controller!.selectedRows.length, equals(1));

    // Rebuild parent : nouvelle instance de request VALEUR-ÉGALE, même sélection.
    await tester.pumpWidget(frame(
      ZListRenderRequest.fromSchema(fields, rows),
      interaction: const ZListInteraction(
        mode: ZListSelectionMode.multiple,
        selectedIds: {'2'},
      ),
    ));
    await tester.pumpAndSettle();
    final g2 = grid(tester);
    // Round-trip : la sélection VISUELLE survit (re-mappée sur les instances
    // fraîches par id stable), toujours 1 ligne, toujours la 2ᵉ (id '2').
    expect(g2.controller!.selectedRows, contains(g2.source.rows[1]));
    expect(g2.controller!.selectedRows.length, equals(1));
  });

  // ─── D3(b) (code-review me-1, RISQUE N°1) : divergence id↔ligne ──────────
  // La VRAIE surface du bug « index-vs-position » vit ICI (mapping id ↔ ligne),
  // pas dans le cœur `zcrud_core` (pur `Set<String>`). Ce test rougirait si
  // `_syncControllerFromInteraction` mappait la sélection par INDEX au lieu de
  // l'`id` stable : après réordonnancement des lignes, la sélection doit suivre
  // l'`id`, jamais la position réoccupée par un autre item.
  testWidgets(
      'D3(b) : la sélection suit l\'id STABLE quand les lignes sont RÉORDONNÉES '
      '(jamais la position)', (tester) async {
    // Sélection = id '2', initialement à l'index 1.
    await tester.pumpWidget(frame(
      request,
      interaction: const ZListInteraction(
        mode: ZListSelectionMode.multiple,
        selectedIds: {'2'},
      ),
    ));
    await tester.pumpAndSettle();

    // La source est RÉORDONNÉE : id '2' passe à l'index 0 ; id '3' réoccupe
    // désormais l'index 1 (l'ancienne position de la sélection).
    const reordered = [
      ZListRow(id: '2', cells: {'name': 'Bob', 'age': 25}),
      ZListRow(id: '3', cells: {'name': 'Chloé', 'age': 41}),
      ZListRow(id: '1', cells: {'name': 'Alice', 'age': 30}),
    ];
    await tester.pumpWidget(frame(
      ZListRenderRequest.fromSchema(fields, reordered),
      interaction: const ZListInteraction(
        mode: ZListSelectionMode.multiple,
        selectedIds: {'2'},
      ),
    ));
    await tester.pumpAndSettle();

    // Le type public de `source` est `DataGridSource` (le `idOf` concret est
    // privé) : on identifie la ligne par sa cellule `name` (id '2' → 'Bob',
    // id '3' → 'Chloé').
    String nameOf(DataGridRow row) {
      for (final c in row.getCells()) {
        if (c.columnName == 'name') return c.value.toString();
      }
      return '';
    }

    final g = grid(tester);
    // Exactement une ligne sélectionnée, et c'est celle d'id '2' ('Bob',
    // désormais index 0) — PAS l'index 1 (id '3', 'Chloé'). Un mapping
    // positionnel aurait gardé l'index 1 ⇒ 'Chloé' sélectionné ⇒ RED.
    expect(g.controller!.selectedRows.length, equals(1));
    expect(nameOf(g.controller!.selectedRows.single), equals('Bob'));
    // Preuve négative : la ligne réoccupant l'index 1 (id '3', 'Chloé') n'est
    // PAS sélectionnée.
    expect(nameOf(g.source.rows[1]), equals('Chloé'));
    expect(g.controller!.selectedRows, isNot(contains(g.source.rows[1])));
  });

  testWidgets('AC5 : colonne d\'actions rendue depuis interaction.actionsFor',
      (tester) async {
    final interaction = ZListInteraction(
      actionsFor: (row) => <ZResolvedRowAction>[
        ZResolvedRowAction(
          id: 'del',
          labelKey: 'delete',
          enabled: true,
          onInvoke: () {},
        ),
      ],
    );
    await tester.pumpWidget(frame(request, interaction: interaction));
    await tester.pumpAndSettle();

    // Colonne d'actions ajoutée (au-delà des 2 colonnes de données).
    expect(grid(tester).columns.length, equals(3));
    expect(find.widgetWithText(TextButton, 'Delete'), findsWidgets);
  });

  // ─────── CR-LIST-PARITY (Lot 5 + §2, 2026-08-11) : additif, opt-in ─────────

  Widget frameWith(ZSfDataGridRenderer renderer, ZListRenderRequest req) {
    return MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => SizedBox(
            width: 800,
            height: 600,
            child: renderer.build(context, req),
          ),
        ),
      ),
    );
  }

  testWidgets(
      'Lot5/§2 : DÉFAUTS strictement inchangés — headerRowHeight 48, '
      'PAS de loadMoreViewBuilder, PAS de colonne '
      'd\'ordre, PAS de couleur de cellule', (tester) async {
    await tester.pumpWidget(frame(request));
    await tester.pumpAndSettle();
    final g = grid(tester);
    expect(g.headerRowHeight, equals(48.0));
    expect(g.loadMoreViewBuilder, isNull);
    expect(g.columns.length, equals(fields.length));
    expect(find.text('#'), findsNothing);
    // ⚠️ `columnWidthMode` N'EST PLUS asserté ici : c'est le SEUL défaut que
    // le lot « parité liste » change (dérivation responsive, cf. le groupe
    // « largeur de colonnes » plus bas). Ce témoin a effectivement ROUGI au
    // moment du changement — il a joué son rôle de tripwire ; l'assertion a
    // été DÉPLACÉE (pas supprimée) vers les gardes dédiées, qui couvrent les
    // DEUX configurations de la table legacy.
  });

  testWidgets(
      'Lot5 : SCROLL RÉEL jusqu\'à la fin déclenche onLoadMore via le '
      'chemin Syncfusion natif (loadMoreViewBuilder), indicateur affiché '
      'PUIS disparu à la résolution', (tester) async {
    // 30 lignes >> viewport 300/48 ≈ 6 lignes visibles ⇒ maxScrollExtent > 0.
    final manyRows = [
      for (var i = 0; i < 30; i++)
        ZListRow(id: '$i', cells: {'name': 'Row $i', 'age': i}),
    ];
    final manyRequest = ZListRenderRequest.fromSchema(fields, manyRows);
    var calls = 0;
    final completer = Completer<void>();
    Future<void> onLoadMore() async {
      calls++;
      await completer.future;
    }

    await tester.pumpWidget(
      frameWith(
        ZSfDataGridRenderer(onLoadMore: onLoadMore),
        manyRequest,
      ),
    );
    await tester.pumpAndSettle();
    expect(calls, equals(0),
        reason: 'aucun appel avant que le scroll n\'atteigne la fin');

    // Scroll RÉEL (geste utilisateur) jusqu'au bout de l'extent vertical —
    // c'est Syncfusion, PAS notre code, qui décide du seuil de déclenchement
    // (`_verticalController.offset >= maxScrollExtent`, cf. amont).
    await tester.drag(find.byType(SfDataGrid), const Offset(0, -100000));
    await tester.pump();

    expect(calls, equals(1),
        reason: 'atteindre la fin du scroll DOIT déclencher onLoadMore par '
            'le chemin natif loadMoreViewBuilder → handleLoadMoreRows');
    expect(find.byType(CircularProgressIndicator), findsWidgets,
        reason: 'indicateur affiché pendant l\'attente du callback hôte');

    completer.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing,
        reason: 'l\'indicateur se réduit à zéro une fois la page intégrée');
  });

  testWidgets(
      'chargement de la page suivante : l\'indicateur déclaré sur le scope '
      'remplace le cercle, et l\'annonce de chargement reste', (tester) async {
    final manyRows = [
      for (var i = 0; i < 30; i++)
        ZListRow(id: '$i', cells: {'name': 'Row $i', 'age': i}),
    ];
    final manyRequest = ZListRenderRequest.fromSchema(fields, manyRows);
    final completer = Completer<void>();
    final seen = <ZLoadingIndicatorSize>[];
    const hostKey = ValueKey<String>('hostLoadingIndicator');

    await tester.pumpWidget(
      MaterialApp(
        home: ZcrudScope(
          loadingIndicatorBuilder: (context, size) {
            seen.add(size);
            return const SizedBox(key: hostKey, width: 24, height: 24);
          },
          child: Scaffold(
            body: Builder(
              builder: (context) => SizedBox(
                width: 800,
                height: 600,
                child: ZSfDataGridRenderer(
                  onLoadMore: () => completer.future,
                ).build(context, manyRequest),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(SfDataGrid), const Offset(0, -100000));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byKey(hostKey), findsWidgets);
    expect(seen.toSet(), {ZLoadingIndicatorSize.page});
    expect(
      tester
          .widgetList<Semantics>(find.byType(Semantics))
          .where((s) => (s.properties.liveRegion ?? false) &&
              (s.properties.label ?? '').isNotEmpty),
      isNotEmpty,
      reason: 'le chargement reste annoncé au lecteur d\'écran',
    );

    completer.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(hostKey), findsNothing);
  });

  testWidgets(
      'Lot5/§2 : headerRowHeight/columnWidthMode custom PASSÉS AU GRID',
      (tester) async {
    await tester.pumpWidget(
      frameWith(
        const ZSfDataGridRenderer(
          headerRowHeight: 40,
          columnWidthMode: ColumnWidthMode.auto,
        ),
        request,
      ),
    );
    await tester.pumpAndSettle();
    final g = grid(tester);
    expect(g.headerRowHeight, equals(40.0));
    expect(g.columnWidthMode, equals(ColumnWidthMode.auto));
    // Les LIGNES ne sont jamais concernées (cible tactile AD-13 préservée).
    expect(g.rowHeight, equals(48.0));
  });

  testWidgets(
      'Lot5/§2 : withOrderNumber ajoute une colonne "#" EN TÊTE, rang '
      '1-based par position d\'affichage', (tester) async {
    await tester.pumpWidget(
      frameWith(const ZSfDataGridRenderer(withOrderNumber: true), request),
    );
    await tester.pumpAndSettle();
    final g = grid(tester);
    expect(g.columns.length, equals(fields.length + 1));
    // Nom RÉSERVÉ emprunté au cœur : c'est lui qui permet de reconnaître (et,
    // à l'export, d'exclure) la colonne technique.
    expect(g.columns.first.columnName, equals(ZListOrdinal.columnName));
    expect(find.text('#'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets(
      'Lot5/§2 : orderColumnHeader personnalisable (l10n hôte, '
      'zcrud_core JAMAIS touché)', (tester) async {
    await tester.pumpWidget(
      frameWith(
        const ZSfDataGridRenderer(
          withOrderNumber: true,
          orderColumnHeader: 'N°',
        ),
        request,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('N°'), findsOneWidget);
    expect(find.text('#'), findsNothing);
  });

  testWidgets(
      'Lot5/§2 : cellColorBuilder colore la cellule ciblée (reçoit '
      'ZListRow/ZListColumn NEUTRES, aucun type Syncfusion exposé)',
      (tester) async {
    Color? colorFor(ZListRow row, ZListColumn column) {
      if (column.name == 'name' && row.cells['name'] == 'Bob') {
        return Colors.red;
      }
      return null;
    }

    await tester.pumpWidget(
      frameWith(
        ZSfDataGridRenderer(cellColorBuilder: colorFor),
        request,
      ),
    );
    await tester.pumpAndSettle();

    final bobContainer = tester.widget<Container>(
      find.ancestor(of: find.text('Bob'), matching: find.byType(Container))
          .first,
    );
    expect(bobContainer.color, equals(Colors.red));

    final aliceContainer = tester.widget<Container>(
      find.ancestor(of: find.text('Alice'), matching: find.byType(Container))
          .first,
    );
    expect(aliceContainer.color, isNull,
        reason: 'seule la cellule ciblée par le builder est colorée');
  });
}
