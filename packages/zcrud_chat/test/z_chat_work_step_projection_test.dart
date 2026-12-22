// Étapes de travail : projection des avis d'un tour en étapes à état.
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_chat/zcrud_chat.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';

const ZChatStatusNotice _search = ZChatStatusNotice(
  phase: 'search',
  detail: 'Recherche des textes',
);
const ZChatStatusNotice _read1 = ZChatStatusNotice(
  phase: 'read',
  detail: 'Lecture du code des douanes',
);
const ZChatStatusNotice _read2 = ZChatStatusNotice(
  phase: 'read',
  detail: 'Lecture du tarif',
);
const ZChatStatusNotice _write = ZChatStatusNotice(
  phase: 'write',
  detail: 'Rédaction',
);

List<String> _labels(List<ZChatWorkStep> steps) =>
    steps.map((ZChatWorkStep s) => s.label).toList();
List<ZChatWorkStepState> _states(List<ZChatWorkStep> steps) =>
    steps.map((ZChatWorkStep s) => s.state).toList();

void main() {
  group('zChatProjectWorkSteps', () {
    test('tour en vol : la dernière étape est en cours, les autres faites', () {
      final steps = zChatProjectWorkSteps(const <ZChatStatusNotice>[
        _search,
        _read1,
        _write,
      ], settled: false);
      expect(_labels(steps), <String>[
        'Recherche des textes',
        'Lecture du code des douanes',
        'Rédaction',
      ]);
      expect(_states(steps), <ZChatWorkStepState>[
        ZChatWorkStepState.done,
        ZChatWorkStepState.done,
        ZChatWorkStepState.active,
      ]);
    });

    test('tour réglé : toutes les étapes sont faites', () {
      final steps = zChatProjectWorkSteps(const <ZChatStatusNotice>[
        _search,
        _read1,
        _write,
      ], settled: true);
      expect(_states(steps), everyElement(ZChatWorkStepState.done));
      expect(steps, hasLength(3));
    });

    test('deux avis consécutifs de même phase ne font qu\'une étape, au '
        'libellé du plus récent', () {
      final steps = zChatProjectWorkSteps(const <ZChatStatusNotice>[
        _search,
        _read1,
        _read2,
        _write,
      ], settled: false);
      expect(_labels(steps), <String>[
        'Recherche des textes',
        'Lecture du tarif',
        'Rédaction',
      ]);
    });

    test('la même phase revenue plus tard est une nouvelle étape', () {
      final steps = zChatProjectWorkSteps(const <ZChatStatusNotice>[
        _read1,
        _write,
        _read2,
      ], settled: true);
      expect(steps, hasLength(3));
    });

    test(
      'sans phase : deux avis identiques fusionnent, deux différents non',
      () {
        const a = ZChatStatusNotice(detail: 'Analyse');
        const b = ZChatStatusNotice(detail: 'Synthèse');
        expect(
          _labels(zChatProjectWorkSteps(const [a, a, b], settled: true)),
          <String>['Analyse', 'Synthèse'],
        );
      },
    );

    test(
      'un avis vide est ignoré ; sans précision, la phase sert de libellé',
      () {
        final steps = zChatProjectWorkSteps(const <ZChatStatusNotice>[
          ZChatStatusNotice(),
          ZChatStatusNotice(phase: 'search'),
        ], settled: true);
        expect(_labels(steps), <String>['search']);
      },
    );

    test(
      '`labelOf` localise, et écarte un avis en rendant une chaîne vide',
      () {
        final steps = zChatProjectWorkSteps(
          const <ZChatStatusNotice>[
            _search,
            ZChatStatusNotice(phase: 'internal_route', detail: 'r42'),
            _write,
          ],
          settled: false,
          labelOf: (ZChatStatusNotice n) => switch (n.phase) {
            'search' => 'Je cherche',
            'internal_route' => '',
            _ => null,
          },
        );
        expect(_labels(steps), <String>['Je cherche', 'Rédaction']);
        expect(steps.last.state, ZChatWorkStepState.active);
      },
    );

    test('un avis écarté entre deux avis de même phase ne les sépare pas', () {
      final steps = zChatProjectWorkSteps(
        const <ZChatStatusNotice>[
          _read1,
          ZChatStatusNotice(phase: 'internal', detail: 'x'),
          _read2,
        ],
        settled: true,
        labelOf: (ZChatStatusNotice n) => n.phase == 'internal' ? '' : null,
      );
      expect(_labels(steps), <String>['Lecture du tarif']);
    });

    group('étapes annoncées par l\'hôte', () {
      const check = ZChatWorkStep(
        label: 'Vérification des citations',
        phase: 'verify',
      );

      test('en vol, non atteinte : elle suit, à venir', () {
        final steps = zChatProjectWorkSteps(
          const <ZChatStatusNotice>[_search],
          settled: false,
          announced: const <ZChatWorkStep>[check],
        );
        expect(_labels(steps), <String>[
          'Recherche des textes',
          'Vérification des citations',
        ]);
        expect(_states(steps), <ZChatWorkStepState>[
          ZChatWorkStepState.active,
          ZChatWorkStepState.pending,
        ]);
      });

      test('aucun avis encore : seules les étapes annoncées, à venir', () {
        final steps = zChatProjectWorkSteps(
          const <ZChatStatusNotice>[],
          settled: false,
          announced: const <ZChatWorkStep>[check],
        );
        expect(_states(steps), <ZChatWorkStepState>[
          ZChatWorkStepState.pending,
        ]);
      });

      test(
        'atteinte par le flux : l\'étape réelle la remplace, sans doublon',
        () {
          final steps = zChatProjectWorkSteps(
            const <ZChatStatusNotice>[
              _search,
              ZChatStatusNotice(phase: 'verify', detail: 'Vérification (3/5)'),
            ],
            settled: false,
            announced: const <ZChatWorkStep>[check],
          );
          expect(_labels(steps), <String>[
            'Recherche des textes',
            'Vérification (3/5)',
          ]);
          expect(steps.last.state, ZChatWorkStepState.active);
        },
      );

      test('réglé, jamais atteinte : elle disparaît — rien n\'atteste qu\'elle '
          'a eu lieu', () {
        final steps = zChatProjectWorkSteps(
          const <ZChatStatusNotice>[_search],
          settled: true,
          announced: const <ZChatWorkStep>[check],
        );
        expect(_labels(steps), <String>['Recherche des textes']);
      });

      test('réglé, `completeAnnounced` : elle est marquée faite', () {
        final steps = zChatProjectWorkSteps(
          const <ZChatStatusNotice>[_search],
          settled: true,
          announced: const <ZChatWorkStep>[check],
          completeAnnounced: true,
        );
        expect(_labels(steps).last, 'Vérification des citations');
        expect(steps.last.state, ZChatWorkStepState.done);
      });
    });

    test(
      'pure : la liste d\'entrée n\'est pas modifiée, la sortie est figée',
      () {
        final notices = <ZChatStatusNotice>[_search, _read1];
        final steps = zChatProjectWorkSteps(notices, settled: false);
        expect(notices, hasLength(2));
        expect(
          () => steps.add(const ZChatWorkStep(label: 'x')),
          throwsUnsupportedError,
        );
        expect(zChatProjectWorkSteps(notices, settled: false), steps);
      },
    );
  });
}
