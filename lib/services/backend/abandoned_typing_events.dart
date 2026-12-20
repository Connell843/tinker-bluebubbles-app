import 'package:bluebubbles/database/models.dart';
import 'package:bluebubbles/services/services.dart';
import 'package:bluebubbles/utils/logger/logger.dart';
import 'package:get_it/get_it.dart';

/// Handles the server's `typing-abandoned` event: someone typed in a chat and then sent nothing (the beta server's
/// typing tracker, which needs the Private API). It arrives over the socket (`ActionHandler`), Android's background
/// socket service, and push (`MethodChannelHandlers`); all three come here.
class AbandonedTypingEvents {
  /// Tells open screens (the chat's Typing History) and, when "Typing Without Sending" notifications are on and
  /// the chat isn't muted, shows a notification. A record that arrives twice replaces its own notification.
  static Future<void> handle(dynamic data) async {
    final item = AbandonedTyping.fromMap(data);
    if (item == null) {
      Logger.warn("Ignoring a typing-abandoned event that isn't a typing record", tag: 'AbandonedTyping');
      return;
    }

    // Not registered in a background isolate, where nothing is on screen to tell
    if (GetIt.I.isRegistered<EventDispatcher>()) EventDispatcherSvc.emit('typing-abandoned', item);

    if (!SettingsSvc.settings.notifyAbandonedTyping.value) return;
    final chat = Chat.findOne(guid: item.chatGuid);
    if (chat == null || chat.shouldMuteNotification(null)) return;
    await NotificationsSvc.createAbandonedTypingNotification(chat, item);
  }
}
