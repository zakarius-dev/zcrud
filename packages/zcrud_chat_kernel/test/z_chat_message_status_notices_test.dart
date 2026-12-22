// Les avis d'avancement d'un tour sont conservés sur le message réglé.
import 'package:test/test.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';

const ZChatStatusNotice _search = ZChatStatusNotice(
  phase: 'search',
  detail: 'Recherche des textes',
);
const ZChatStatusNotice _write = ZChatStatusNotice(
  phase: 'write',
  detail: 'Rédaction',
);

void main() {
  group('ZChatMessage.statusNotices', () {
    test('aller-retour sans perte', () {
      const message = ZChatMessage(
        id: 'a1',
        conversationId: 'c1',
        role: ZChatRole.assistant,
        statusNotices: <ZChatStatusNotice>[_search, _write],
      );
      final Map<String, dynamic> map = message.toMap();
      expect(map['status_notices'], hasLength(2));
      final ZChatMessage back = ZChatMessage.fromMap(map);
      expect(back.statusNotices, message.statusNotices);
      expect(back, message);
      expect(back.extra.containsKey('status_notices'), isFalse);
    });

    test('un message ancien, sans la clé, se relit : `null`, et la clé n\'est '
        'pas réémise', () {
      final ZChatMessage old = ZChatMessage.fromMap(<String, dynamic>{
        'id': 'a0',
        'conversation_id': 'c1',
        'role': 'assistant',
      });
      expect(old.statusNotices, isNull);
      expect(old.toMap().containsKey('status_notices'), isFalse);
    });

    test('une valeur corrompue ne fait pas échouer le message', () {
      final ZChatMessage m = ZChatMessage.fromMap(<String, dynamic>{
        'id': 'a0',
        'conversation_id': 'c1',
        'role': 'assistant',
        'status_notices': 'pas une liste',
      });
      expect(m.id, 'a0');
      expect(m.statusNotices ?? const <ZChatStatusNotice>[], isEmpty);
      final ZChatMessage n = ZChatMessage.fromMap(<String, dynamic>{
        'id': 'a0',
        'status_notices': <dynamic>[
          42,
          <String, dynamic>{'phase': 'read'},
        ],
      });
      expect(n.statusNotices, isNotNull);
      expect(n.statusNotices!.last.phase, 'read');
    });

    test('`copyWith` conserve, remplace et remet à `null`', () {
      const m = ZChatMessage(statusNotices: <ZChatStatusNotice>[_search]);
      expect(m.copyWith(id: 'x').statusNotices, m.statusNotices);
      expect(m.copyWith(statusNotices: null).statusNotices, isNull);
      expect(
        m,
        isNot(m.copyWith(statusNotices: const <ZChatStatusNotice>[_write])),
      );
    });
  });
}
