import 'dart:typed_data';

import 'package:bluebubbles/database/models.dart';
import 'package:bluebubbles/services/services.dart';
import 'package:bluebubbles/utils/logger/logger.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:universal_io/io.dart';

/// An unsent attachment's file, and what it is (the server sends a HEIC photo as JPEG).
typedef UnsentAttachmentFile = ({Uint8List bytes, String? mimeType});

/// The file of an attachment of an unsent message: this device's own copy if it's still here, otherwise the one the
/// server kept ([UnsentAttachment.saved]). Null when neither has it.
Future<UnsentAttachmentFile?> loadUnsentAttachment(String messageGuid, UnsentAttachment attachment) async {
  final guid = attachment.guid;
  if (guid == null) return null;

  try {
    final local = await Attachment.findOneAsync(guid);
    if (local != null && local.existsOnDisk) {
      return (bytes: await File(local.path).readAsBytes(), mimeType: local.mimeType ?? attachment.mimeType);
    }
  } catch (e, s) {
    Logger.warn("Failed to read an unsent attachment from this device", error: e, trace: s, tag: 'UnsentAttachments');
  }

  if (!attachment.saved) return null;
  try {
    final response = await HttpSvc.message.unsentAttachment(messageGuid, guid);
    final data = response.data;
    if (data is List<int> && data.isNotEmpty) {
      return (bytes: Uint8List.fromList(data), mimeType: response.headers.value("content-type") ?? attachment.mimeType);
    }
  } catch (e, s) {
    Logger.warn(
      "Failed to fetch the server's copy of an unsent attachment",
      error: e,
      trace: s,
      tag: 'UnsentAttachments',
    );
  }
  return null;
}

/// The attachments of an unsent part, in its Message Info: photos shown, anything else by name, each with Save.
class UnsentAttachments extends StatefulWidget {
  const UnsentAttachments({super.key, required this.messageGuid, required this.attachments});

  final String messageGuid;
  final List<UnsentAttachment> attachments;

  @override
  State<UnsentAttachments> createState() => _UnsentAttachmentsState();
}

class _UnsentAttachmentsState extends State<UnsentAttachments> {
  /// One load per attachment for as long as the dialog is open, so rebuilding doesn't fetch again.
  final Map<int, Future<UnsentAttachmentFile?>> _loads = {};

  Future<UnsentAttachmentFile?> _load(int index) =>
      _loads.putIfAbsent(index, () => loadUnsentAttachment(widget.messageGuid, widget.attachments[index]));

  /// The name to save under: a photo the server sent as JPEG gets a .jpeg ending.
  String _fileName(UnsentAttachment attachment, UnsentAttachmentFile file) {
    final name = attachment.name ?? "unsent-attachment";
    final converted = file.mimeType == "image/jpeg" && !(attachment.mimeType?.contains("jpeg") ?? false);
    return converted ? "${name.replaceAll(RegExp(r'\.[^.]+$'), '')}.jpeg" : name;
  }

  Future<void> _save(UnsentAttachment attachment, UnsentAttachmentFile file) async {
    await AttachmentsSvc.saveToDisk(
      PlatformFile(name: _fileName(attachment, file), size: file.bytes.length, bytes: file.bytes),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < widget.attachments.length; i++)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FutureBuilder<UnsentAttachmentFile?>(
              future: _load(i),
              builder: (context, snapshot) => _AttachmentTile(
                attachment: widget.attachments[i],
                loading: snapshot.connectionState != ConnectionState.done,
                file: snapshot.data,
                onSave: snapshot.data == null ? null : () => _save(widget.attachments[i], snapshot.data!),
              ),
            ),
          ),
      ],
    );
  }
}

class _AttachmentTile extends StatelessWidget {
  const _AttachmentTile({required this.attachment, required this.loading, required this.file, required this.onSave});

  final UnsentAttachment attachment;
  final bool loading;
  final UnsentAttachmentFile? file;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final muted = context.theme.textTheme.bodySmall!.copyWith(color: context.theme.colorScheme.outline);
    final isImage = (file?.mimeType ?? attachment.mimeType ?? "").startsWith("image/");
    final name = attachment.name ?? "Attachment";
    final status = loading
        ? "Loading…"
        : file != null
        ? null
        : attachment.saved
        ? "Couldn't load the kept copy"
        : "The file wasn't kept";

    final row = Row(
      children: [
        Icon(isImage ? Icons.image_outlined : Icons.insert_drive_file_outlined, size: 20, color: muted.color),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.theme.textTheme.bodyMedium),
              if (status != null) Text(status, style: muted),
            ],
          ),
        ),
        if (onSave != null) TextButton(onPressed: onSave, child: const Text("Save")),
      ],
    );

    if (loading) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [row, const LinearProgressIndicator(minHeight: 2)],
      );
    }
    if (file == null || !isImage) return row;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 200),
            child: Image.memory(
              file!.bytes,
              fit: BoxFit.contain,
              // A format this device can't draw still gets its row, with Save
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ),
        row,
      ],
    );
  }
}
