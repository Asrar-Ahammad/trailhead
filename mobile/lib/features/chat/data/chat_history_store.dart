import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/chat_entity_coach_conversation.dart';

class ChatThread {
  const ChatThread({
    required this.id,
    required this.title,
    required this.updatedAt,
    required this.messages,
  });

  final String id;
  final String title;
  final DateTime updatedAt;
  final List<ChatMessage> messages;

  static String titleFrom(String firstUserText) {
    final clean = firstUserText.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.isEmpty) return 'New chat';
    return clean.length > 42 ? '${clean.substring(0, 42)}…' : clean;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'messages': [
      for (final m in messages)
        if ((m.role == ChatRole.user || m.role == ChatRole.assistant) &&
            m.text.trim().isNotEmpty)
          {
            'role': m.role == ChatRole.user ? 'user' : 'assistant',
            'text': m.text,
          },
    ],
  };

  static ChatThread? fromJson(Map<dynamic, dynamic> json) {
    final id = json['id'];
    final title = json['title'];
    final updatedRaw = json['updatedAt'];
    final rawMessages = json['messages'];
    if (id is! String || id.isEmpty || rawMessages is! List) return null;
    final messages = <ChatMessage>[];
    for (final item in rawMessages) {
      if (item is! Map) continue;
      final role = item['role'];
      final text = item['text'];
      if (text is! String || text.trim().isEmpty) continue;
      if (role == 'user') {
        messages.add((role: ChatRole.user, text: text));
      } else if (role == 'assistant') {
        messages.add((role: ChatRole.assistant, text: text));
      }
    }
    return ChatThread(
      id: id,
      title: (title is String && title.trim().isNotEmpty)
          ? title.trim()
          : 'Chat',
      updatedAt: updatedRaw is String
          ? (DateTime.tryParse(updatedRaw)?.toLocal() ?? DateTime.now())
          : DateTime.now(),
      messages: List.unmodifiable(messages),
    );
  }
}

/// Persists multiple ChatGPT-style coach conversations privately on-device.
///
/// Only user and assistant turns are stored (system prompts are rebuilt on
/// demand), bounded at [maxThreads] threads and [maxMessages] turns per thread.
class ChatHistoryStore {
  const ChatHistoryStore({FlutterSecureStorage? vault})
    : _vault = vault ?? const FlutterSecureStorage();

  final FlutterSecureStorage _vault;

  static const storageKey = 'trailhead.chat.v2.threads';
  static const legacyV1Key = 'trailhead.chat.v1.history';
  static const startNewKey = 'trailhead.chat.v2.start_new';
  static const maxThreads = 30;
  static const maxMessages = 100;

  Future<bool> shouldStartNew() async {
    try {
      return await _vault.read(key: startNewKey) == 'true';
    } catch (_) {
      return false;
    }
  }

  Future<void> setStartNew(bool value) async {
    try {
      if (value) {
        await _vault.write(key: startNewKey, value: 'true');
      } else {
        await _vault.delete(key: startNewKey);
      }
    } catch (_) {}
  }

  Future<List<ChatThread>> listThreads() async {
    try {
      final raw = await _vault.read(key: storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final threads = <ChatThread>[];
          for (final item in decoded) {
            if (item is Map) {
              final thread = ChatThread.fromJson(item);
              if (thread != null) threads.add(thread);
            }
          }
          threads.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
          return List.unmodifiable(threads);
        }
      }
      // One-time migration from single v1 conversation history.
      final legacyRaw = await _vault.read(key: legacyV1Key);
      if (legacyRaw != null && legacyRaw.isNotEmpty) {
        final decoded = jsonDecode(legacyRaw);
        if (decoded is List) {
          final messages = <ChatMessage>[];
          for (final item in decoded) {
            if (item is! Map) continue;
            final role = item['role'];
            final text = item['text'];
            if (text is! String || text.trim().isEmpty) continue;
            if (role == 'user') {
              messages.add((role: ChatRole.user, text: text));
            } else if (role == 'assistant') {
              messages.add((role: ChatRole.assistant, text: text));
            }
          }
          if (messages.isNotEmpty) {
            final firstUser = messages
                .firstWhere(
                  (m) => m.role == ChatRole.user,
                  orElse: () => messages.first,
                )
                .text;
            final migrated = ChatThread(
              id: 'chat_${DateTime.now().millisecondsSinceEpoch}',
              title: ChatThread.titleFrom(firstUser),
              updatedAt: DateTime.now(),
              messages: List.unmodifiable(messages),
            );
            await _writeThreads([migrated]);
            await _vault.delete(key: legacyV1Key);
            return [migrated];
          }
        }
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  Future<List<ChatThread>> saveThread(ChatThread thread) async {
    final trimmedMessages = thread.messages.length > maxMessages
        ? thread.messages.sublist(thread.messages.length - maxMessages)
        : thread.messages;
    final clean = ChatThread(
      id: thread.id,
      title: thread.title,
      updatedAt: thread.updatedAt,
      messages: List.unmodifiable(trimmedMessages),
    );
    final existing = (await listThreads())
        .where((t) => t.id != clean.id)
        .toList();
    final updated = [clean, ...existing]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final capped = updated.length > maxThreads
        ? updated.sublist(0, maxThreads)
        : updated;
    await _writeThreads(capped);
    await setStartNew(false);
    return List.unmodifiable(capped);
  }

  Future<List<ChatThread>> deleteThread(String id) async {
    final remaining = (await listThreads()).where((t) => t.id != id).toList();
    await _writeThreads(remaining);
    return List.unmodifiable(remaining);
  }

  Future<void> clearAll() async {
    try {
      await _vault.delete(key: storageKey);
      await _vault.delete(key: legacyV1Key);
      await _vault.delete(key: startNewKey);
    } catch (_) {}
  }

  Future<void> _writeThreads(List<ChatThread> threads) async {
    try {
      if (threads.isEmpty) {
        await _vault.delete(key: storageKey);
        return;
      }
      await _vault.write(
        key: storageKey,
        value: jsonEncode([for (final t in threads) t.toJson()]),
      );
    } catch (_) {
      // Never break live chat if secure storage is temporarily unavailable.
    }
  }
}
