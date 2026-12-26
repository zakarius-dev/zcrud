// `zValidateSubFields` : la validation des sous-champs des sous-listes et des
// items dynamiques, que `zValidateFormFields` ignore — chaque ligne jugée comme
// un petit formulaire, avec le schéma et les droits que le formulaire applique.
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';

const _required = <ZValidatorSpec>[
  ZValidatorSpec.required(errorText: 'requis'),
];

ZFieldSpec _text(
  String name, {
  List<ZValidatorSpec> validators = _required,
  bool readOnly = false,
  ZCondition? condition,
  EditionFieldType type = EditionFieldType.text,
}) => ZFieldSpec(
  name: name,
  type: type,
  readOnly: readOnly,
  condition: condition,
  validators: validators,
);

ZFieldSpec _list(
  List<ZFieldSpec> itemFields, {
  String name = 'lignes',
  ZSubListDisplayMode mode = ZSubListDisplayMode.inline,
  bool readOnly = false,
  ZCondition? condition,
  ZDerivation? derivedFrom,
  bool showEditAction = true,
  bool showDeleteAction = true,
}) => ZFieldSpec(
  name: name,
  type: EditionFieldType.subItems,
  readOnly: readOnly,
  condition: condition,
  derivedFrom: derivedFrom,
  config: ZSubListConfig(
    itemFields: itemFields,
    displayMode: mode,
    showEditAction: showEditAction,
    showDeleteAction: showDeleteAction,
  ),
);

ZFieldSpec _block(List<ZFieldSpec> itemFields) => ZFieldSpec(
  name: 'bloc',
  type: EditionFieldType.dynamicItem,
  config: ZSubListConfig(itemFields: itemFields),
);

/// Contrôleur de formulaire dont [values] sont les valeurs d'ouverture.
ZFormController _form(Map<String, Object?> values) {
  final controller = ZFormController(initialValues: values);
  addTearDown(controller.dispose);
  return controller;
}

/// Chaque erreur en une ligne lisible : `lignes[1].libelle: requis`.
List<String> _read(List<ZSubFieldError> errors) => <String>[
  for (final error in errors)
    '${<String>[
      for (final step in error.path) '${step.field.name}${step.row == null ? '' : '[${step.row}]'}',
    ].join('.')}: ${error.message}',
];

List<String> _judge(
  List<ZFieldSpec> fields,
  ZFormController controller, {
  ZSubListSeamRegistry? seams,
  ZAcl? acl,
}) => _read(
  zValidateSubFields(
    fields: fields,
    controller: controller,
    seams: seams,
    acl: acl,
  ),
);

ZSubListSeamRegistry _seams(ZSubListSeams seams, [String field = 'lignes']) =>
    ZSubListSeamRegistry()..register(field, seams);

/// N'accorde que les droits [granted].
class _Only implements ZAcl {
  const _Only(this.granted);

  final Set<ZCrudAction> granted;

  @override
  bool can(ZCrudAction action, {ZEntity? target, String? collectionId}) =>
      granted.contains(action);
}

void main() {
  group('zIsSameValue', () {
    test('deux vides se valent, une clé absente vaut une clé à null', () {
      expect(zIsSameValue(null, ''), isTrue);
      expect(zIsSameValue(null, const <Object?>[]), isTrue);
      expect(
        zIsSameValue(
          <String, Object?>{'a': 1, 'b': null},
          <String, Object?>{'a': 1},
        ),
        isTrue,
      );
    });

    test('listes et dictionnaires sont comparés en profondeur', () {
      expect(
        zIsSameValue(
          <Object?>[
            <String, Object?>{'a': 1},
          ],
          <Object?>[
            <String, Object?>{'a': 1},
          ],
        ),
        isTrue,
      );
      expect(zIsSameValue(<Object?>[1, 2], <Object?>[2, 1]), isFalse);
      expect(zIsSameValue(<Object?>[1], <Object?>[1, 1]), isFalse);
      expect(zIsSameValue('a', null), isFalse);
      expect(zIsSameValue(0, null), isFalse);
      expect(zIsSameValue(false, null), isFalse);
    });
  });

  group('zValidateSubFields', () {
    test('désigne la ligne parmi les lignes conservées, dans l\'ordre', () {
      final fields = <ZFieldSpec>[
        _text('titre'),
        _list(<ZFieldSpec>[_text('a'), _text('b')]),
      ];
      final controller = _form(<String, Object?>{
        'titre': '',
        'lignes': <Object?>[
          <String, Object?>{'a': '1', 'b': '2'},
          'bruit',
          <String, Object?>{'a': '', 'b': null},
        ],
      });

      // Le champ de premier niveau relève de `zValidateFormFields`.
      expect(_judge(fields, controller), <String>[
        'lignes[1].a: requis',
        'lignes[1].b: requis',
      ]);
    });

    test('condition de ligne, lecture seule, type caché ou non rendu', () {
      final fields = <ZFieldSpec>[
        _list(<ZFieldSpec>[
          _text('genre', validators: const <ZValidatorSpec>[]),
          _text('motif', condition: const ZCondition.equals('genre', 'autre')),
          _text('code', readOnly: true),
          _text('cache', type: EditionFieldType.hidden),
          _text('etapes', type: EditionFieldType.stepper),
        ]),
      ];
      final controller = _form(<String, Object?>{
        'lignes': <Object?>[
          <String, Object?>{'genre': 'simple'},
          <String, Object?>{'genre': 'autre'},
        ],
      });

      expect(_judge(fields, controller), <String>['lignes[1].motif: requis']);
    });

    test('collection en lecture seule ou masquée : pas jugée', () {
      final controller = _form(<String, Object?>{
        'lignes': <Object?>[<String, Object?>{}],
        'genre': 'simple',
      });
      expect(
        _judge(<ZFieldSpec>[
          _list(<ZFieldSpec>[_text('a')], readOnly: true),
        ], controller),
        isEmpty,
      );
      expect(
        _judge(<ZFieldSpec>[
          _list(
            <ZFieldSpec>[_text('a')],
            condition: const ZCondition.equals('genre', 'autre'),
          ),
        ], controller),
        isEmpty,
      );
    });

    test('la lecture seule DÉRIVÉE d\'une collection n\'y change rien', () {
      final controller = _form(<String, Object?>{
        'lignes': <Object?>[<String, Object?>{}],
      });
      controller.setValue(
        ZDerivationChannels.readOnlyKey('lignes'),
        true,
        derived: true,
      );
      final fields = <ZFieldSpec>[
        _list(
          <ZFieldSpec>[_text('a')],
          derivedFrom: ZDerivation(
            sources: const <String>['x'],
            overwrite: ZDerivationOverwrite.ifPristine,
            readOnly: (_) => true,
          ),
        ),
      ];

      expect(_judge(fields, controller), <String>['lignes[0].a: requis']);
    });

    test('les comparaisons entre sous-champs se lisent dans la ligne', () {
      final fields = <ZFieldSpec>[
        _list(<ZFieldSpec>[
          _text('a'),
          _text(
            'b',
            validators: const <ZValidatorSpec>[
              ZValidatorSpec.match('a', errorText: 'différent'),
            ],
          ),
        ]),
      ];
      final controller = _form(<String, Object?>{
        // Le `a` du formulaire parent ne doit pas servir de référence.
        'a': 'y',
        'lignes': <Object?>[
          <String, Object?>{'a': 'x', 'b': 'x'},
          <String, Object?>{'a': 'x', 'b': 'y'},
        ],
      });

      expect(_judge(fields, controller), <String>['lignes[1].b: différent']);
    });

    test('sous-listes imbriquées, à toute profondeur', () {
      final fields = <ZFieldSpec>[
        _list(<ZFieldSpec>[
          _list(<ZFieldSpec>[_text('a')], name: 'details'),
        ]),
      ];
      final controller = _form(<String, Object?>{
        'lignes': <Object?>[
          <String, Object?>{
            'details': <Object?>[
              <String, Object?>{'a': '1'},
              <String, Object?>{'a': ''},
            ],
          },
        ],
      });

      expect(_judge(fields, controller), <String>[
        'lignes[0].details[1].a: requis',
      ]);
    });

    test('dynamicItem : absent, puis présent', () {
      final fields = <ZFieldSpec>[
        _block(<ZFieldSpec>[_text('a')]),
      ];
      expect(_judge(fields, _form(<String, Object?>{})), isEmpty);
      expect(
        _judge(
          fields,
          _form(<String, Object?>{'bloc': <String, Object?>{}}),
        ),
        <String>['bloc.a: requis'],
      );
    });

    test('dynamicItem : seuls les sous-champs rendus par le résolveur', () {
      final a = _text('a');
      final b = _text('b');
      final fields = <ZFieldSpec>[
        _block(<ZFieldSpec>[a, b]),
      ];
      final controller = _form(<String, Object?>{
        'bloc': <String, Object?>{'a': '', 'b': ''},
      });
      List<String> withResolver(ZSubItemFieldsResolver resolver) => _judge(
        fields,
        controller,
        seams: _seams(
          ZSubListSeams(itemFieldsResolver: resolver),
          'bloc',
        ),
      );

      expect(withResolver((_) => <ZFieldSpec>[b]), <String>['bloc.b: requis']);
      // Rien d'exploitable : la déclaration entière, comme à l'écran.
      expect(
        withResolver((_) => <ZFieldSpec>[_text('inconnu')]),
        <String>['bloc.a: requis', 'bloc.b: requis'],
      );
      expect(
        withResolver((_) => throw StateError('cassé')),
        <String>['bloc.a: requis', 'bloc.b: requis'],
      );
    });

    test('sous-schéma résolu depuis le parent, replié s\'il lève', () {
      final fields = <ZFieldSpec>[
        _list(<ZFieldSpec>[_text('a')]),
      ];
      final controller = _form(<String, Object?>{
        'etat': 'plein',
        'lignes': <Object?>[<String, Object?>{'a': '1'}],
      });
      final derived = _seams(
        ZSubListSeams(
          subSchemaResolver: (parent) => <ZFieldSpec>[
            _text('a'),
            if (parent('etat') == 'plein') _text('c'),
          ],
        ),
      );
      expect(_judge(fields, controller, seams: derived), <String>[
        'lignes[0].c: requis',
      ]);

      final broken = _seams(
        ZSubListSeams(subSchemaResolver: (_) => throw StateError('cassé')),
      );
      expect(_judge(fields, controller, seams: broken), isEmpty);
    });

    test('sans configuration : le sous-schéma résolu est jugé en compact', () {
      const fields = <ZFieldSpec>[
        ZFieldSpec(name: 'lignes', type: EditionFieldType.subItems),
      ];
      final seams = _seams(
        ZSubListSeams(subSchemaResolver: (_) => <ZFieldSpec>[_text('a')]),
      );
      final controller = _form(<String, Object?>{
        'lignes': <Object?>[<String, Object?>{}],
      });
      // Intacte et sans droit : laissée. Avec les droits : jugée.
      expect(_judge(fields, controller, seams: seams), isEmpty);
      expect(
        _judge(fields, controller, seams: seams, acl: const ZAllowAllAcl()),
        <String>['lignes[0].a: requis'],
      );
    });

    group('mode compact : une ligne incorrigible et intacte est laissée', () {
      Map<String, Object?> row(String a, [String? id]) =>
          <String, Object?>{'a': a, 'id': ?id};
      final fields = <ZFieldSpec>[
        _list(<ZFieldSpec>[_text('a')], mode: ZSubListDisplayMode.compact),
      ];

      test('sans aucun droit : intacte laissée, changée ou ajoutée jugée', () {
        final controller = _form(<String, Object?>{
          'lignes': <Object?>[row(''), row('x')],
        });
        expect(_judge(fields, controller), isEmpty);
        expect(_judge(fields, controller, acl: const ZDenyAllAcl()), isEmpty);
        expect(
          _judge(fields, controller, acl: const ZAllowAllAcl()),
          <String>['lignes[0].a: requis'],
        );

        controller.setValue('lignes', <Object?>[row(''), row(''), row('')]);
        expect(_judge(fields, controller), <String>[
          'lignes[1].a: requis',
          'lignes[2].a: requis',
        ]);
      });

      test('retrouvée par son id, même déplacée', () {
        final controller = _form(<String, Object?>{
          'lignes': <Object?>[row('x', '1'), row('', '2')],
        });
        controller.setValue('lignes', <Object?>[row('', '2')]);
        expect(_judge(fields, controller), isEmpty);
      });

      test('retrouvée par son contenu quand elle n\'a pas d\'id', () {
        final controller = _form(<String, Object?>{
          'lignes': <Object?>[row('x'), row('')],
        });
        controller.setValue('lignes', <Object?>[row('')]);
        expect(_judge(fields, controller), isEmpty);
      });

      test('supprimer n\'est pas corriger : seul modifier compte', () {
        final controller = _form(<String, Object?>{
          'lignes': <Object?>[row('')],
        });
        expect(
          _judge(
            fields,
            controller,
            acl: const _Only(<ZCrudAction>{
              ZCrudAction.create,
              ZCrudAction.delete,
            }),
          ),
          isEmpty,
        );
        expect(
          _judge(
            fields,
            controller,
            acl: const _Only(<ZCrudAction>{ZCrudAction.update}),
          ),
          <String>['lignes[0].a: requis'],
        );
      });

      test('modifier non affiché : intacte laissée, même supprimable', () {
        final controller = _form(<String, Object?>{
          'lignes': <Object?>[row('')],
        });
        expect(
          _judge(
            <ZFieldSpec>[
              _list(
                <ZFieldSpec>[_text('a')],
                mode: ZSubListDisplayMode.compact,
                showEditAction: false,
              ),
            ],
            controller,
            acl: const ZAllowAllAcl(),
          ),
          isEmpty,
        );
      });

      test('ni modifier ni supprimer affichés : droits sans effet', () {
        final hidden = <ZFieldSpec>[
          _list(
            <ZFieldSpec>[_text('a')],
            mode: ZSubListDisplayMode.compact,
            showEditAction: false,
            showDeleteAction: false,
          ),
        ];
        final controller = _form(<String, Object?>{
          'lignes': <Object?>[row('')],
        });
        expect(
          _judge(hidden, controller, acl: const ZAllowAllAcl()),
          isEmpty,
        );
      });

      test('l\'autorisation du champ prime sur l\'autorisation ambiante', () {
        final controller = _form(<String, Object?>{
          'lignes': <Object?>[row('')],
        });
        expect(
          _judge(
            fields,
            controller,
            seams: _seams(const ZSubListSeams(acl: ZDenyAllAcl())),
            acl: const ZAllowAllAcl(),
          ),
          isEmpty,
        );
      });

      test('les autres modes ne consultent pas les droits', () {
        final controller = _form(<String, Object?>{
          'lignes': <Object?>[row('')],
        });
        for (final mode in <ZSubListDisplayMode>[
          ZSubListDisplayMode.inline,
          ZSubListDisplayMode.tags,
        ]) {
          expect(
            _judge(<ZFieldSpec>[
              _list(<ZFieldSpec>[_text('a')], mode: mode),
            ], controller),
            <String>['lignes[0].a: requis'],
          );
        }
      });
    });

    test('canCorrect reçoit la ligne, ce qui a changé y est « touché »', () {
      final controller = _form(<String, Object?>{
        'lignes': <Object?>[
          <String, Object?>{'a': '1', 'b': '2'},
        ],
      });
      controller.setValue('lignes', <Object?>[
        <String, Object?>{'a': '', 'b': '2'},
      ]);
      final seen = <String, (bool, Object?, Object?)>{};
      final errors = zValidateSubFields(
        fields: <ZFieldSpec>[
          _list(<ZFieldSpec>[_text('a'), _text('b')]),
        ],
        controller: controller,
        canCorrect: (field, row) {
          seen[field.name] = (
            row.isTouched(field.name),
            row.valueOf(field.name),
            row.baselineValueOf(field.name),
          );
          return field.name != 'a';
        },
      );

      expect(seen['a'], (true, '', '1'));
      expect(seen['b'], (false, '2', '2'));
      expect(errors, isEmpty, reason: 'le sous-champ refusé n\'est pas jugé');
    });

    test('pure : rien n\'est écrit dans le contrôleur', () {
      final controller = _form(<String, Object?>{
        'lignes': <Object?>[<String, Object?>{}],
      });
      var changes = 0;
      controller.addListener(() => changes++);
      final errors = zValidateSubFields(
        fields: <ZFieldSpec>[
          _list(<ZFieldSpec>[_text('a')]),
        ],
        controller: controller,
      );

      expect(errors, hasLength(1));
      expect(changes, 0);
      expect(controller.hasUnsavedChanges.value, isFalse);
    });
  });
}
