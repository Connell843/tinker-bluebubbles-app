/// A time someone in a chat started typing and then sent nothing, as the server's typing tracker recorded it
/// ("Track Typing Without Sending" in the server's Features settings; needs the Private API). Comes in the
/// `typing-abandoned` event and from `HttpSvc.chat.abandonedTyping`.
class AbandonedTyping {
  AbandonedTyping({
    required this.id,
    required this.chatGuid,
    required this.startedAt,
    required this.stoppedAt,
    required this.typing,
    required this.bursts,
  });

  /// The server's record id; also what keeps a notification from showing twice.
  final int id;
  final String chatGuid;

  /// When they first started typing.
  final DateTime startedAt;

  /// Their last typing signal.
  final DateTime stoppedAt;

  /// How long they were actually typing, over all bursts.
  final Duration typing;

  /// How many times they started typing.
  final int bursts;

  /// Reads the server's record, or null when it isn't one.
  static AbandonedTyping? fromMap(dynamic json) {
    if (json is! Map) return null;
    final id = json["id"], chatGuid = json["chatGuid"], started = json["startedAt"], stopped = json["stoppedAt"];
    if (id is! int || chatGuid is! String || started is! int || stopped is! int) return null;
    final typingMs = json["typingMs"], bursts = json["bursts"];
    return AbandonedTyping(
      id: id,
      chatGuid: chatGuid,
      startedAt: DateTime.fromMillisecondsSinceEpoch(started),
      stoppedAt: DateTime.fromMillisecondsSinceEpoch(stopped),
      typing: Duration(milliseconds: typingMs is int ? typingMs : 0),
      bursts: bursts is int && bursts > 0 ? bursts : 1,
    );
  }

  /// "40s", "2m 5s": how long they typed.
  String get typingLabel {
    final seconds = typing.inSeconds;
    if (seconds < 60) return "${seconds < 1 ? 1 : seconds}s";
    final rest = seconds % 60;
    return rest == 0 ? "${seconds ~/ 60}m" : "${seconds ~/ 60}m ${rest}s";
  }

  /// "Typed for 40s but didn't send anything", with "in 3 bursts" when they stopped and started.
  String get summary => "Typed for $typingLabel${bursts > 1 ? " in $bursts bursts" : ""} but didn't send anything";
}
