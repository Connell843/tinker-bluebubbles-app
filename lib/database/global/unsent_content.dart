import 'package:bluebubbles/database/global/attributed_body.dart';

/// An attachment an unsent message had.
class UnsentAttachment {
  UnsentAttachment({this.guid, this.name, this.mimeType, this.totalBytes, this.saved = false});

  final String? guid;
  final String? name;
  final String? mimeType;
  final int? totalBytes;

  /// Whether the server kept the file, so it can be fetched with `HttpSvc.message.unsentAttachment`.
  final bool saved;

  bool get isImage => mimeType?.startsWith("image/") ?? false;

  /// Reads the server's attachment entry, or a bare file name from a copy kept before attachments had more.
  static UnsentAttachment? fromMap(dynamic json) {
    if (json is String) return UnsentAttachment(name: json);
    if (json is! Map) return null;
    final name = json["transferName"] ?? json["name"];
    final totalBytes = json["totalBytes"];
    return UnsentAttachment(
      guid: json["guid"] as String?,
      name: name is String ? name : null,
      mimeType: json["mimeType"] as String?,
      totalBytes: totalBytes is int ? totalBytes : null,
      saved: json["saved"] == true,
    );
  }

  Map<String, dynamic> toMap() => {
    "guid": guid,
    "transferName": name,
    "mimeType": mimeType,
    "totalBytes": totalBytes,
    "saved": saved,
  };
}

/// What a message said before it was unsent. iMessage clears an unsent message's text and body, so this copy is
/// all that's left of it: either kept by the server (sent as `unsentContent`, BlueBubbles Server with saved copies
/// on) or taken from this device's own stored copy when the unsend arrived.
///
/// Lives in the message's `metadata` under [Message.unsentContentKey], so it's saved with the message and shows in
/// its Message Info. The chat still draws the part as unsent; this is only read from there.
class UnsentContent {
  UnsentContent({
    this.text,
    this.subject,
    this.attributedBody = const [],
    this.attachments = const [],
    this.savedAt,
    this.fromServer = false,
  });

  final String? text;
  final String? subject;
  final List<AttributedBody> attributedBody;

  /// The attachments the message had. Their files may have been kept by the server ([UnsentAttachment.saved]), or
  /// may still be on this device (looked up by guid).
  final List<UnsentAttachment> attachments;

  /// When the copy was taken, if known.
  final DateTime? savedAt;

  /// Whether the server kept this copy, rather than this device.
  final bool fromServer;

  /// File names of the attachments the message had.
  List<String> get attachmentNames => attachments.map((e) => e.name).whereType<String>().toList();

  bool get isEmpty => (text ?? "").trim().isEmpty && (subject ?? "").trim().isEmpty && attachments.isEmpty;

  /// Reads the server's `unsentContent` field, or a copy already stored in a message's metadata.
  static UnsentContent? fromMap(dynamic json) {
    if (json is! Map) return null;
    final map = json.cast<String, dynamic>();
    final body = map["attributedBody"];
    final attachments = map["attachments"];
    final savedAt = map["savedAt"];
    final content = UnsentContent(
      text: map["text"] as String?,
      subject: map["subject"] as String?,
      attributedBody: body is List
          ? body.whereType<Map>().map((e) => AttributedBody.fromMap(e.cast<String, dynamic>())).toList()
          : const [],
      attachments: attachments is List
          ? attachments.map(UnsentAttachment.fromMap).whereType<UnsentAttachment>().toList()
          : const [],
      savedAt: savedAt is int ? DateTime.fromMillisecondsSinceEpoch(savedAt) : null,
      fromServer: map["fromServer"] == true,
    );
    return content.isEmpty ? null : content;
  }

  Map<String, dynamic> toMap() => {
    "text": text,
    "subject": subject,
    if (attributedBody.isNotEmpty) "attributedBody": attributedBody.map((e) => e.toMap()).toList(),
    if (attachments.isNotEmpty) "attachments": attachments.map((e) => e.toMap()).toList(),
    "savedAt": savedAt?.millisecondsSinceEpoch,
    "fromServer": fromServer,
  };

  /// The text the given part had. A message's parts are told apart by the attributed body; without one, the whole
  /// text is part 0's.
  String? textForPart(int part) {
    final body = attributedBody.firstOrNull;
    if (body != null) {
      final buffer = StringBuffer();
      var found = false;
      for (final run in body.runs) {
        if (run.attributes?.messagePart != part || run.isAttachment || run.range.length != 2) continue;
        final start = run.range[0], length = run.range[1];
        if (start < 0 || length <= 0 || start + length > body.string.length) continue;
        buffer.write(body.string.substring(start, start + length));
        found = true;
      }
      if (found) return buffer.toString();
      // A body that has runs but none for this part: the part was only an attachment
      if (body.runs.any((r) => r.attributes?.messagePart != null)) return null;
    }
    return part == 0 ? text : null;
  }

  /// The attachments that belong to the given part, per the attributed body's attachment runs. Without a body to
  /// tell, all of them for part 0.
  List<UnsentAttachment> attachmentsForPart(int part) {
    final runs = attributedBody.firstOrNull?.runs ?? const <Run>[];
    final partGuids = runs
        .where((r) => r.isAttachment && r.attributes?.messagePart == part)
        .map((r) => r.attributes!.attachmentGuid)
        .toSet();
    if (partGuids.isNotEmpty) return attachments.where((a) => partGuids.contains(a.guid)).toList();
    final anyAttachmentRuns = runs.any((r) => r.isAttachment);
    return !anyAttachmentRuns && part == 0 ? attachments : const [];
  }
}
