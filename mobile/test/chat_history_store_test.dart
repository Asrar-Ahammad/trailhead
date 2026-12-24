import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/chat/data/chat_history_store.dart';
import 'package:trailhead_mobile/features/chat/domain/chat_entity_coach_conversation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const vault = FlutterSecureStorage();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('saveThread creates and orders multiple threads newest-first', () async {
    const store = ChatHistoryStore();
    final oldest = ChatThread(
      id: 't1',
      title: 'Oldest chat',
      updatedAt: DateTime.utc(2026, 1, 1, 8),
      messages: const [(role: ChatRole.user, text: 'First question')],
    );
    final middle = ChatThread(
      id: 't2',
      title: 'Middle chat',
      updatedAt: DateTime.utc(2026, 1, 2, 8),
      messages: const [(role: ChatRole.user, text: 'Second question')],
    );
    final newest = ChatThread(
      id: 't3',
      title: 'Newest chat',
      updatedAt: DateTime.utc(2026, 1, 3, 8),
      messages: const [(role: ChatRole.user, text: 'Third question')],
    );

    await store.saveThread(oldest);
    await store.saveThread(newest);
    final saved = await store.saveThread(middle);

    expect(saved.map((t) => t.id).toList(), ['t3', 't2', 't1']);

    final reloaded = await const ChatHistoryStore().listThreads();
    expect(reloaded.map((t) => t.id).toList(), ['t3', 't2', 't1']);
    expect(reloaded.first.title, 'Newest chat');
    expect(reloaded.first.messages.single.text, 'Third question');
  });

  test(
    'updating an existing thread replaces its messages without duplicating it',
    () async {
      const store = ChatHistoryStore();
      await store.saveThread(
        ChatThread(
          id: 't1',
          title: 'Initial',
          updatedAt: DateTime.utc(2026, 1, 1, 9),
          messages: const [
            (role: ChatRole.user, text: 'Hello'),
            (role: ChatRole.assistant, text: 'Hi there'),
          ],
        ),
      );
      await store.saveThread(
        ChatThread(
          id: 't2',
          title: 'Other',
          updatedAt: DateTime.utc(2026, 1, 2, 9),
          messages: const [(role: ChatRole.user, text: 'Pace check')],
        ),
      );

      final updated = await store.saveThread(
        ChatThread(
          id: 't1',
          title: 'Updated title',
          updatedAt: DateTime.utc(2026, 1, 3, 9),
          messages: const [
            (role: ChatRole.user, text: 'Replaced prompt'),
            (role: ChatRole.assistant, text: 'Replaced reply'),
          ],
        ),
      );

      expect(updated.length, 2);
      expect(updated.map((t) => t.id).toList(), ['t1', 't2']);
      expect(updated.first.title, 'Updated title');
      expect(updated.first.messages, const [
        (role: ChatRole.user, text: 'Replaced prompt'),
        (role: ChatRole.assistant, text: 'Replaced reply'),
      ]);
    },
  );

  test(
    'deleteThread removes only the targeted thread and preserves others',
    () async {
      const store = ChatHistoryStore();
      for (var i = 1; i <= 3; i++) {
        await store.saveThread(
          ChatThread(
            id: 't$i',
            title: 'Thread $i',
            updatedAt: DateTime.utc(2026, 1, i),
            messages: [(role: ChatRole.user, text: 'Message $i')],
          ),
        );
      }

      final remaining = await store.deleteThread('t2');
      expect(remaining.map((t) => t.id).toList(), ['t3', 't1']);

      final reloaded = await store.listThreads();
      expect(reloaded.map((t) => t.id).toList(), ['t3', 't1']);

      await store.deleteThread('t3');
      await store.deleteThread('t1');
      expect(await store.listThreads(), isEmpty);
      expect(await vault.read(key: ChatHistoryStore.storageKey), isNull);
    },
  );

  test('clearAll removes all threads and legacy v1 key', () async {
    const store = ChatHistoryStore();
    await store.saveThread(
      ChatThread(
        id: 't1',
        title: 'Active thread',
        updatedAt: DateTime.utc(2026, 1, 5),
        messages: const [(role: ChatRole.user, text: 'Current message')],
      ),
    );
    await vault.write(
      key: ChatHistoryStore.legacyV1Key,
      value: jsonEncode([
        {'role': 'user', 'text': 'Legacy message'},
      ]),
    );

    expect(await vault.read(key: ChatHistoryStore.storageKey), isNotNull);
    expect(await vault.read(key: ChatHistoryStore.legacyV1Key), isNotNull);

    await store.clearAll();

    expect(await vault.read(key: ChatHistoryStore.storageKey), isNull);
    expect(await vault.read(key: ChatHistoryStore.legacyV1Key), isNull);
    expect(await store.listThreads(), isEmpty);
  });

  test(
    'migrates legacy v1 history once into a titled thread and deletes old key',
    () async {
      FlutterSecureStorage.setMockInitialValues({
        ChatHistoryStore.legacyV1Key: jsonEncode([
          {'role': 'system', 'text': 'Ignore system prompt'},
          {'role': 'user', 'text': 'How   should I pace my 10K trail race this weekend?'},
          {'role': 'assistant', 'text': 'Start conservative on the first climb.'},
          {'role': 'user', 'text': '   '},
        ]),
      });

      const store = ChatHistoryStore();
      final threads = await store.listThreads();

      expect(threads.length, 1);
      final migrated = threads.single;
      expect(migrated.id, startsWith('chat_'));
      expect(
        migrated.title,
        ChatThread.titleFrom(
          'How   should I pace my 10K trail race this weekend?',
        ),
      );
      expect(migrated.title.length, 43);
      expect(migrated.messages, const [
        (
          role: ChatRole.user,
          text: 'How   should I pace my 10K trail race this weekend?',
        ),
        (
          role: ChatRole.assistant,
          text: 'Start conservative on the first climb.',
        ),
      ]);

      expect(await vault.read(key: ChatHistoryStore.legacyV1Key), isNull);
      expect(await vault.read(key: ChatHistoryStore.storageKey), isNotNull);

      final secondRead = await const ChatHistoryStore().listThreads();
      expect(secondRead.length, 1);
      expect(secondRead.single.id, migrated.id);
    },
  );

  test('enforces maxMessages and maxThreads caps cleanly', () async {
    const store = ChatHistoryStore();

    final manyMessages = [
      for (var i = 0; i < ChatHistoryStore.maxMessages + 25; i++)
        (role: i.isEven ? ChatRole.user : ChatRole.assistant, text: 'msg $i'),
    ];
    final savedWithCap = await store.saveThread(
      ChatThread(
        id: 'long',
        title: 'Long thread',
        updatedAt: DateTime.utc(2026, 2, 1),
        messages: manyMessages,
      ),
    );
    expect(savedWithCap.single.messages.length, ChatHistoryStore.maxMessages);
    expect(savedWithCap.single.messages.first.text, 'msg 25');
    expect(
      savedWithCap.single.messages.last.text,
      'msg ${ChatHistoryStore.maxMessages + 24}',
    );

    final base = DateTime.utc(2026, 3, 1);
    List<ChatThread> latest = const [];
    for (var i = 0; i < ChatHistoryStore.maxThreads + 5; i++) {
      latest = await store.saveThread(
        ChatThread(
          id: 't$i',
          title: 'Thread $i',
          updatedAt: base.add(Duration(minutes: i)),
          messages: [(role: ChatRole.user, text: 'Message $i')],
        ),
      );
    }

    expect(latest.length, ChatHistoryStore.maxThreads);
    expect(latest.first.id, 't${ChatHistoryStore.maxThreads + 4}');
    expect(latest.last.id, 't5');
    expect(latest.any((t) => t.id == 'long'), isFalse);
    expect(latest.any((t) => t.id == 't0'), isFalse);
  });
}
