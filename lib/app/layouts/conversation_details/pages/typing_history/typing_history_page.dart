import 'dart:async';

import 'package:bluebubbles/app/layouts/settings/widgets/settings_widgets.dart';
import 'package:bluebubbles/database/models.dart';
import 'package:bluebubbles/helpers/helpers.dart';
import 'package:bluebubbles/models/dispatched_event.dart';
import 'package:bluebubbles/services/services.dart';
import 'package:bluebubbles/utils/logger/logger.dart';
import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart' hide Response;

/// The times someone in a one-to-one chat typed and then sent nothing, newest first, from the beta server's typing
/// tracker. New ones are added as they arrive (`typing-abandoned`).
class TypingHistoryPage extends StatefulWidget {
  const TypingHistoryPage({super.key, required this.chat});

  final Chat chat;

  @override
  State<TypingHistoryPage> createState() => _TypingHistoryPageState();
}

class _TypingHistoryPageState extends State<TypingHistoryPage> with ThemeHelpers {
  List<AbandonedTyping>? _items;
  String? _error;
  StreamSubscription<DispatchedEvent>? _events;

  @override
  void initState() {
    super.initState();
    _load();
    _events = EventDispatcherSvc.stream.listen((event) {
      final item = event.data;
      if (event.type != 'typing-abandoned' || item is! AbandonedTyping || item.chatGuid != widget.chat.guid) return;
      if (!mounted || (_items?.any((e) => e.id == item.id) ?? false)) return;
      setState(() => _items = [item, ...?_items]);
    });
  }

  @override
  void dispose() {
    _events?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final response = await HttpSvc.chat.abandonedTyping(widget.chat.guid, limit: 200);
      final data = response.data is Map ? response.data['data'] : null;
      final items = (data is List ? data : const []).map(AbandonedTyping.fromMap).whereType<AbandonedTyping>();
      if (mounted) setState(() => _items = items.toList());
    } catch (e, s) {
      // runApiGuarded hands back a Response for a server error, a DioException for anything else
      final status = e is Response
          ? e.statusCode
          : e is DioException
          ? e.response?.statusCode
          : null;
      if (status != 404) Logger.warn("Failed to load typing history", error: e, trace: s, tag: 'TypingHistory');
      if (!mounted) return;
      setState(
        () => _error = status == 404
            ? "This server doesn't track typing. Install the beta server and turn on \"Track Typing Without Sending\"."
            : "Couldn't load the typing history.",
      );
    }
  }

  Widget _message(String text) => Padding(
    padding: const EdgeInsets.all(24),
    child: Text(text, textAlign: TextAlign.center, style: context.theme.textTheme.bodyMedium),
  );

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final Widget body;
    if (_error != null) {
      body = Column(
        children: [
          _message(_error!),
          TextButton(onPressed: _load, child: const Text("Try Again")),
        ],
      );
    } else if (items == null) {
      body = const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (items.isEmpty) {
      body = _message(
        "Nothing yet. When ${widget.chat.getTitle()} types and then sends nothing within a few "
        "minutes, it shows up here.",
      );
    } else {
      body = SettingsSection(
        backgroundColor: tileColor,
        children: [
          for (final item in items)
            SettingsTile(
              leading: const SettingsLeadingIcon(
                iosIcon: CupertinoIcons.ellipsis_vertical_circle,
                materialIcon: Icons.keyboard_outlined,
                containerColor: Colors.blueGrey,
              ),
              title: buildFullDate(item.stoppedAt),
              subtitle: item.summary,
              backgroundColor: tileColor,
            ),
        ],
      );
    }

    return SettingsScaffold(
      title: "Typing History",
      initialHeader: null,
      iosSubtitle: iosSubtitle,
      materialSubtitle: materialSubtitle,
      headerColor: headerColor,
      tileColor: tileColor,
      bodySlivers: [SliverToBoxAdapter(child: body)],
    );
  }
}
