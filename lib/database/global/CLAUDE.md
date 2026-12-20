# database/global/ — Shared DTOs (All Platforms)

Plain Dart classes — no ObjectBox annotations. Safe to use on web. All have `fromMap`/`toMap`.

## Core App Models
| File | Purpose |
|------|---------|
| `settings.dart` | 50+ `Rx*` preference fields — the single source of truth for all app settings |
| `message_part.dart` | One content chunk of a multi-part message; keeps part-relative attributed runs as the source of formatting and mentions |
| `attributed_body.dart` | Attributed text runs; retains all server formatting/effect attributes in `Attributes.rawAttributes` through JSON storage, with typed mention/attachment/transcript accessors. Bold/italic/underline/strikethrough have typed getters; effect IDs are exposed by `textEffect`; Big, Small, Shake, and Nod animate in the text renderer, with other IDs retained for future rendering. |
| `message_summary_info.dart` | Reply/thread preview metadata |
| `unsent_content.dart` | `UnsentContent`: what a message said before it was unsent, kept in the message's `metadata` under `Message.unsentContentKey` (the server's `unsentContent` copy, or this device's own taken when the unsend arrived; `Message.keptUnsentContent` decides, on every save/merge/replace path). Shown in the unsent event's Message Info (`chat_event.dart`); unit-tested in `test/database/unsent_content_test.dart` |
| `abandoned_typing.dart` | `AbandonedTyping`: a time someone typed in a chat and then sent nothing, from the beta server's typing tracker (`typing-abandoned` event, `HttpSvc.chat.abandonedTyping`). Handled by `AbandonedTypingEvents` (`lib/services/backend/abandoned_typing_events.dart`), listed in the chat's Typing History page; unit-tested in `test/database/abandoned_typing_test.dart` |
| `chat_messages.dart` | In-memory chat ↔ message list mapping (used by `MessagesService`) |

## Server Communication
| File | Purpose |
|------|---------|
| `payload_data.dart` | URL preview + iMessage app data wrapper |
| `server_payload.dart` | Server event envelope (wraps action payloads from socket) |
| `queue_items.dart` | Typed outgoing queue models (`OutgoingQueueItem`, `OutgoingMessage`, `OutgoingReaction`, `OutgoingAttachment`, `OutgoingMultipartMessage`) |
| `scheduled_message.dart` | Scheduled send DTO — `Payload` + `Schedule` nested objects |

## Contact & Location
| File | Purpose |
|------|---------|
| `apple_location.dart` | Apple Maps coordinate + label model |
| `findmy_friend.dart` | Find My friend location model |
| `findmy_device.dart` | Find My device location model |

## Media & Files
| File | Purpose |
|------|---------|
| `platform_file.dart` | Cross-platform file abstraction for attachments |
| `async_image_input.dart` | Async image loading input wrapper |

## Theme
| File | Purpose |
|------|---------|
| `theme_colors.dart` | Color palette DTO for custom themes |

## Other
| File | Purpose |
|------|---------|
| `isolate.dart` | Isolate communication marker type |

## Adding a New Setting
Edit `settings.dart` — add an `Rx*` field and persist it in `toMap()`/`fromMap()`.
Then add the UI tile in `lib/app/layouts/settings/` (see that directory's `CLAUDE.md`).
