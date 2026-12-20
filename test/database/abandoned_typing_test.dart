import 'package:bluebubbles/database/models.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _record({int typingMs = 40000, int bursts = 1}) => {
  'id': 7,
  'chatGuid': 'iMessage;-;+15551234567',
  'startedAt': 1797800000000,
  'stoppedAt': 1797800045000,
  'typingMs': typingMs,
  'bursts': bursts,
  'recordedAt': 1797800345000,
};

void main() {
  group('AbandonedTyping.fromMap', () {
    test("reads the server's record", () {
      final item = AbandonedTyping.fromMap(_record())!;
      expect(item.id, 7);
      expect(item.chatGuid, 'iMessage;-;+15551234567');
      expect(item.startedAt, DateTime.fromMillisecondsSinceEpoch(1797800000000));
      expect(item.stoppedAt, DateTime.fromMillisecondsSinceEpoch(1797800045000));
      expect(item.typing, const Duration(seconds: 40));
      expect(item.bursts, 1);
    });

    test("isn't fooled by something that isn't a record", () {
      expect(AbandonedTyping.fromMap(null), isNull);
      expect(AbandonedTyping.fromMap('text'), isNull);
      expect(AbandonedTyping.fromMap({'id': 1}), isNull);
      expect(AbandonedTyping.fromMap({..._record(), 'stoppedAt': '45'}), isNull);
    });

    test('a missing duration or burst count falls back sensibly', () {
      final item = AbandonedTyping.fromMap({..._record(), 'typingMs': null, 'bursts': 0})!;
      expect(item.typing, Duration.zero);
      expect(item.bursts, 1);
    });
  });

  group('summary', () {
    test('says how long they typed', () {
      expect(AbandonedTyping.fromMap(_record(typingMs: 40000))!.summary, "Typed for 40s but didn't send anything");
      expect(AbandonedTyping.fromMap(_record(typingMs: 125000))!.typingLabel, '2m 5s');
      expect(AbandonedTyping.fromMap(_record(typingMs: 120000))!.typingLabel, '2m');
      expect(AbandonedTyping.fromMap(_record(typingMs: 300))!.typingLabel, '1s');
    });

    test('mentions bursts when they stopped and started', () {
      expect(
        AbandonedTyping.fromMap(_record(typingMs: 20000, bursts: 3))!.summary,
        "Typed for 20s in 3 bursts but didn't send anything",
      );
    });
  });
}
