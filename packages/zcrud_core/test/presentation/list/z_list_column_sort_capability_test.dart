// Capacités de TRI d'une colonne de liste (`ZListColumn.sortable`,
// `sortField`, `sortKey`) et nom public de la colonne d'actions
// (`ZListActionsColumn.columnName`).
//
// Ce que ces gardes mesurent :
//
// (a) défauts : une colonne construite à la main est triable, sur sa propre
//     cellule ;
// (b) dérivation : une colonne naît triable si et seulement si le moteur en
//     mémoire du socle sait ordonner la valeur de son type — vérifié CONTRE ce
//     moteur, type par type, sur une valeur représentative ;
// (c) `ZColumnOverride.sortable` / `sortField` arrivent sur la colonne dérivée,
//     dans les deux sens (retirer comme imposer l'offre) ;
// (d) égalité de valeur : deux colonnes (ou deux réglages) qui ne diffèrent
//     que par une capacité de tri sont DIFFÉRENTES — le renderer doit voir
//     que l'en-tête change ;
// (e) le nom de la colonne d'actions garde la valeur que des hôtes codent en
//     dur aujourd'hui.
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';

String _id(Object? raw) => '$raw';

ZListColumn _column({bool sortable = true, String? sortField}) => ZListColumn(
      name: 'dateText',
      header: 'Date',
      type: EditionFieldType.text,
      order: 0,
      format: _id,
      sortable: sortable,
      sortField: sortField,
    );

ZListColumn _derived(ZFieldSpec field, {ZColumnOverride? override}) =>
    deriveColumns(
      <ZFieldSpec>[field],
      policy: override == null
          ? null
          : ZColumnPolicy(
              forceInclude: <String>{field.name},
              overrides: <String, ZColumnOverride>{field.name: override},
            ),
    ).single;

void main() {
  group('(a) défauts', () {
    test('colonne construite sans réglage : triable, sur sa propre cellule',
        () {
      const column = ZListColumn(
        name: 'name',
        header: 'Nom',
        type: EditionFieldType.text,
        order: 0,
        format: _id,
      );
      expect(column.sortable, isTrue);
      expect(column.sortField, isNull);
      expect(column.sortKey, 'name');
    });

    test('`sortField` déclaré : il devient la clé de tri', () {
      final column = _column(sortField: 'date');
      expect(column.sortKey, 'date');
      expect(column.name, 'dateText', reason: 'le nom de mapping ne change pas');
    });

    test('ZColumnOverride sans réglage de tri : rien n\'est imposé', () {
      const override = ZColumnOverride();
      expect(override.sortable, isNull);
      expect(override.sortField, isNull);
    });
  });

  group('(b) dérivation par type', () {
    test('valeurs scalaires : triables', () {
      for (final type in <EditionFieldType>[
        EditionFieldType.text,
        EditionFieldType.number,
        EditionFieldType.integer,
        EditionFieldType.boolean,
        EditionFieldType.dateTime,
        EditionFieldType.select,
        EditionFieldType.radio,
      ]) {
        final column = _derived(ZFieldSpec(name: 'f', type: type));
        expect(column.sortable, isTrue, reason: '${type.name} doit être triable');
        expect(column.sortField, isNull);
        expect(column.sortKey, 'f');
      }
    });

    test('valeurs liste : non triables (multiple, checkbox, tags, rowChips)',
        () {
      final champs = <ZFieldSpec>[
        const ZFieldSpec(name: 'c', type: EditionFieldType.checkbox),
        const ZFieldSpec(name: 't', type: EditionFieldType.tags),
        const ZFieldSpec(name: 'r', type: EditionFieldType.rowChips),
        const ZFieldSpec(
          name: 's',
          type: EditionFieldType.select,
          multiple: true,
        ),
      ];
      for (final field in champs) {
        expect(
          _derived(field).sortable,
          isFalse,
          reason: '${field.name} porte une liste : le socle ne l\'ordonne pas',
        );
      }
    });

    // Deux valeurs représentatives par type, la PLUS GRANDE d'abord : le moteur
    // les inverse s'il sait les ordonner, les laisse sinon. Table exhaustive :
    // un type ajouté au catalogue fait rougir la garde tant qu'il n'y est pas.
    const geoB = <String, Object?>{'lat': 2.0, 'lng': 1.0};
    const geoA = <String, Object?>{'lat': 1.0, 'lng': 1.0};
    final samples = <EditionFieldType, (Object?, Object?)>{
      for (final type in <EditionFieldType>[
        EditionFieldType.text,
        EditionFieldType.multiline,
        EditionFieldType.password,
        EditionFieldType.pin,
        EditionFieldType.autocomplete,
        EditionFieldType.markdown,
        EditionFieldType.inlineMarkdown,
        EditionFieldType.html,
        EditionFieldType.inlineHtml,
        EditionFieldType.select,
        EditionFieldType.radio,
        EditionFieldType.relation,
        EditionFieldType.hidden,
      ])
        type: ('b', 'a'),
      EditionFieldType.phoneNumber: ('+22891', '+22890'),
      EditionFieldType.country: ('TG', 'BJ'),
      EditionFieldType.number: (2, 1.5),
      EditionFieldType.integer: (2, 1),
      EditionFieldType.float: (2.5, 1.5),
      EditionFieldType.rating: (4, 3),
      EditionFieldType.slider: (0.8, 0.2),
      EditionFieldType.color: (0xFF000002, 0xFF000001),
      EditionFieldType.boolean: (true, false),
      EditionFieldType.dateTime: (DateTime(2026, 2), DateTime(2026)),
      EditionFieldType.time: ('09:30', '08:00'),
      EditionFieldType.checkbox: (<String>['b'], <String>['a']),
      EditionFieldType.tags: (<String>['b'], <String>['a']),
      EditionFieldType.rowChips: (<String>['b'], <String>['a']),
      EditionFieldType.subItems: (<Object?>[geoB], <Object?>[geoA]),
      EditionFieldType.editableTable: (<Object?>[geoB], <Object?>[geoA]),
      EditionFieldType.richText: (<Object?>[geoB], <Object?>[geoA]),
      EditionFieldType.dateRange: (
        ZDateRange(start: DateTime(2026, 2), end: DateTime(2026, 3)),
        ZDateRange(start: DateTime(2026), end: DateTime(2026, 3)),
      ),
      for (final type in <EditionFieldType>[
        EditionFieldType.dynamicItem,
        EditionFieldType.file,
        EditionFieldType.image,
        EditionFieldType.document,
        EditionFieldType.mediaImage,
        EditionFieldType.mediaFile,
        EditionFieldType.mediaVideo,
        EditionFieldType.location,
        EditionFieldType.geoArea,
        EditionFieldType.address,
        EditionFieldType.signature,
      ])
        type: (geoB, geoA),
    };
    // Aucune valeur propre, ou une valeur que seule l'application connaît.
    const opaque = <EditionFieldType>{
      EditionFieldType.stepper,
      EditionFieldType.icon,
      EditionFieldType.widget,
      EditionFieldType.custom,
    };

    for (final type in EditionFieldType.values) {
      test('${type.name} : triable ssi le moteur ordonne sa valeur', () {
        final column = deriveColumns(
          <ZFieldSpec>[ZFieldSpec(name: 'f', type: type)],
          policy: const ZColumnPolicy(forceInclude: <String>{'f'}),
        ).single;
        if (opaque.contains(type)) {
          expect(column.sortable, isFalse);
          return;
        }
        final (greater, smaller) = samples[type]!;
        final page = zApplyListRequest(
          <ZListRow>[
            ZListRow(id: 'x', cells: <String, Object?>{'f': greater}),
            ZListRow(id: 'y', cells: <String, Object?>{'f': smaller}),
          ],
          const ZDataRequest(sorts: <ZSort>[ZSort('f')]),
          schema: const <ZFieldSpec>[],
        );
        expect(column.sortable, page.rows.first.id == 'y');
      });
    }
  });

  group('(c) ZColumnOverride → colonne dérivée', () {
    test('`sortable: false` retire l\'offre d\'une colonne scalaire', () {
      final column = _derived(
        const ZFieldSpec(name: 'name', type: EditionFieldType.text),
        override: const ZColumnOverride(sortable: false),
      );
      expect(column.sortable, isFalse);
    });

    test('`sortable: true` impose l\'offre sur une colonne à valeur liste', () {
      final column = _derived(
        const ZFieldSpec(name: 'tags', type: EditionFieldType.tags),
        override: const ZColumnOverride(sortable: true),
      );
      expect(column.sortable, isTrue);
    });

    test('`sortField` arrive sur la colonne et devient sa clé de tri', () {
      final column = _derived(
        const ZFieldSpec(name: 'dateText', type: EditionFieldType.text),
        override: const ZColumnOverride(sortField: 'date'),
      );
      expect(column.sortField, 'date');
      expect(column.sortKey, 'date');
      expect(column.sortable, isTrue, reason: 'le reste dérive normalement');
    });
  });

  group('(d) égalité de valeur', () {
    test('ZListColumn : `sortable` et `sortField` entrent dans ==/hashCode', () {
      expect(_column(), _column());
      expect(_column().hashCode, _column().hashCode);
      expect(_column(sortable: false), isNot(_column()));
      expect(_column(sortField: 'date'), isNot(_column()));
      expect(_column(sortField: 'date'), _column(sortField: 'date'));
      expect(
        _column(sortField: 'date').hashCode,
        _column(sortField: 'date').hashCode,
      );
    });

    test('ZColumnOverride : `sortable` et `sortField` entrent dans ==/hashCode',
        () {
      expect(
        const ZColumnOverride(sortable: false),
        isNot(const ZColumnOverride()),
      );
      expect(
        const ZColumnOverride(sortField: 'date'),
        isNot(const ZColumnOverride()),
      );
      // Instances distinctes (non `const`) pour éprouver l'égalité de valeur,
      // pas l'identité canonique.
      String key() => 'date';
      expect(
        ZColumnOverride(sortable: false, sortField: key()),
        ZColumnOverride(sortable: false, sortField: key()),
      );
      expect(
        ZColumnOverride(sortable: false, sortField: key()).hashCode,
        ZColumnOverride(sortable: false, sortField: key()).hashCode,
      );
    });

    test('deux dérivations qui ne diffèrent que par le réglage de tri '
        'produisent des requêtes de rendu différentes', () {
      const fields = <ZFieldSpec>[
        ZFieldSpec(name: 'name', type: EditionFieldType.text),
      ];
      const rows = <ZListRow>[
        ZListRow(id: '1', cells: <String, Object?>{'name': 'A'}),
      ];
      final sansReglage = ZListRenderRequest.fromSchema(fields, rows);
      final nonTriable = ZListRenderRequest.fromSchema(
        fields,
        rows,
        policy: const ZColumnPolicy(
          overrides: <String, ZColumnOverride>{
            'name': ZColumnOverride(sortable: false),
          },
        ),
      );
      expect(nonTriable, isNot(sansReglage));
    });
  });

  test('(e) ZListActionsColumn.columnName garde la valeur `__zActions`', () {
    expect(ZListActionsColumn.columnName, '__zActions');
  });
}
