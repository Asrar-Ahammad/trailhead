import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/chat_history_store.dart';
import '../domain/chat_entity_coach_conversation.dart';
import '../domain/chat_use_case_coach_conversation.dart';

typedef CreateChatBloc = ChatBloc Function();

sealed class ChatEvent {
  const ChatEvent();
}

class ChatMessageSent extends ChatEvent {
  const ChatMessageSent(this.text, {required this.useMiles});

  final String text;
  final bool useMiles;
}

class ChatGenerationStopped extends ChatEvent {
  const ChatGenerationStopped();
}

class ChatThreadsLoaded extends ChatEvent {
  const ChatThreadsLoaded();
}

class ChatNewStarted extends ChatEvent {
  const ChatNewStarted();
}

class ChatThreadSelected extends ChatEvent {
  const ChatThreadSelected(this.threadId);

  final String threadId;
}

class ChatThreadDeleted extends ChatEvent {
  const ChatThreadDeleted(this.threadId);

  final String threadId;
}

class ChatHistoryCleared extends ChatEvent {
  const ChatHistoryCleared();
}

class ChatState {
  const ChatState({
    this.activeThreadId,
    this.activeTitle,
    this.threads = const [],
    this.messages = const [],
    this.isReplying = false,
  });

  final String? activeThreadId;
  final String? activeTitle;
  final List<ChatThread> threads;
  final List<ChatMessage> messages;
  final bool isReplying;
}

class ChatBloc extends Bloc<ChatEvent, ChatState> {
  ChatBloc(this._conversation, {ChatHistoryStore? historyStore})
    : _historyStore = historyStore,
      super(const ChatState()) {
    on<ChatThreadsLoaded>(_loadThreads);
    on<ChatNewStarted>(_startNew);
    on<ChatThreadSelected>(_selectThread);
    on<ChatThreadDeleted>(_deleteThread);
    on<ChatHistoryCleared>(_clearAll);
    on<ChatMessageSent>(_send);
    on<ChatGenerationStopped>(_stop);
    if (_historyStore != null) {
      add(const ChatThreadsLoaded());
    }
  }

  final ChatCoachConversation _conversation;
  final ChatHistoryStore? _historyStore;
  bool _preferBlank = false;
  bool _stopped = false;
  StreamSubscription<String>? _replySubscription;
  Completer<void>? _replyDone;

  Future<void> _loadThreads(
    ChatThreadsLoaded event,
    Emitter<ChatState> emit,
  ) async {
    final store = _historyStore;
    if (store == null) return;
    final results = await Future.wait<Object>([
      store.listThreads(),
      store.shouldStartNew(),
    ]);
    final threads = results[0] as List<ChatThread>;
    final storedStartNew = results[1] as bool;
    if (emit.isDone || isClosed) return;
    if (_preferBlank ||
        storedStartNew ||
        state.messages.isNotEmpty ||
        state.isReplying) {
      emit(
        ChatState(
          activeThreadId: state.activeThreadId,
          activeTitle: state.activeTitle,
          threads: threads,
          messages: state.messages,
          isReplying: state.isReplying,
        ),
      );
      return;
    }
    if (threads.isNotEmpty) {
      final latest = threads.first;
      emit(
        ChatState(
          activeThreadId: latest.id,
          activeTitle: latest.title,
          threads: threads,
          messages: latest.messages,
        ),
      );
    } else {
      emit(const ChatState());
    }
  }

  Future<void> _startNew(
    ChatNewStarted event,
    Emitter<ChatState> emit,
  ) async {
    if (state.isReplying) return;
    _preferBlank = true;
    emit(ChatState(threads: state.threads));
    await _historyStore?.setStartNew(true);
  }

  Future<void> _selectThread(
    ChatThreadSelected event,
    Emitter<ChatState> emit,
  ) async {
    if (state.isReplying) return;
    final match = state.threads.where((t) => t.id == event.threadId).firstOrNull;
    if (match == null) return;
    _preferBlank = false;
    emit(
      ChatState(
        activeThreadId: match.id,
        activeTitle: match.title,
        threads: state.threads,
        messages: match.messages,
      ),
    );
    await _historyStore?.setStartNew(false);
  }

  Future<void> _deleteThread(
    ChatThreadDeleted event,
    Emitter<ChatState> emit,
  ) async {
    final store = _historyStore;
    if (store == null) return;
    final remaining = await store.deleteThread(event.threadId);
    if (emit.isDone || isClosed) return;
    if (state.activeThreadId == event.threadId) {
      _preferBlank = true;
      emit(ChatState(threads: remaining));
    } else {
      emit(
        ChatState(
          activeThreadId: state.activeThreadId,
          activeTitle: state.activeTitle,
          threads: remaining,
          messages: state.messages,
          isReplying: state.isReplying,
        ),
      );
    }
  }

  Future<void> _clearAll(
    ChatHistoryCleared event,
    Emitter<ChatState> emit,
  ) async {
    _preferBlank = true;
    await _historyStore?.clearAll();
    if (emit.isDone || isClosed) return;
    emit(const ChatState());
  }

  Future<void> _stop(
    ChatGenerationStopped event,
    Emitter<ChatState> emit,
  ) async {
    if (!state.isReplying) return;
    _stopped = true;
    final sub = _replySubscription;
    _replySubscription = null;
    await sub?.cancel();
    final done = _replyDone;
    if (done != null && !done.isCompleted) {
      done.complete();
    }
  }

  @override
  Future<void> close() async {
    _stopped = true;
    final sub = _replySubscription;
    _replySubscription = null;
    await sub?.cancel();
    final done = _replyDone;
    if (done != null && !done.isCompleted) {
      done.complete();
    }
    return super.close();
  }

  Future<void> _send(ChatMessageSent event, Emitter<ChatState> emit) async {
    final text = event.text.trim();
    if (text.isEmpty || state.isReplying || !_conversation.isConfigured) return;
    _preferBlank = false;
    _stopped = false;

    final threadId =
        state.activeThreadId ?? 'chat_${DateTime.now().millisecondsSinceEpoch}';
    final title = state.activeTitle ?? ChatThread.titleFrom(text);
    final threads = state.threads;
    final history = [...state.messages, (role: ChatRole.user, text: text)];
    final response = StringBuffer();
    void publish(
      String reply, {
      required bool isReplying,
      List<ChatThread>? updatedThreads,
    }) {
      if (emit.isDone || isClosed) return;
      emit(
        ChatState(
          activeThreadId: threadId,
          activeTitle: title,
          threads: updatedThreads ?? threads,
          messages: List.unmodifiable([
            ...history,
            (role: ChatRole.assistant, text: reply),
          ]),
          isReplying: isReplying,
        ),
      );
    }

    publish('', isReplying: true);
    try {
      final system = await _conversation.buildContext(
        useMiles: event.useMiles,
      );
      if (emit.isDone || isClosed || _stopped) {
        if (_stopped && !emit.isDone && !isClosed) {
          emit(
            ChatState(
              activeThreadId: threadId,
              activeTitle: title,
              threads: threads,
              messages: List.unmodifiable(history),
              isReplying: false,
            ),
          );
        }
        return;
      }
      final done = _replyDone = Completer<void>();
      _replySubscription = _conversation
          .reply([system, ...history])
          .listen(
            (chunk) {
              if (_stopped || emit.isDone || isClosed) return;
              response.write(chunk);
              publish(response.toString(), isReplying: true);
            },
            onError: (Object error, StackTrace stackTrace) {
              if (!done.isCompleted) done.completeError(error, stackTrace);
            },
            onDone: () {
              if (!done.isCompleted) done.complete();
            },
            cancelOnError: true,
          );
      await done.future;
      if (_stopped) {
        if (emit.isDone || isClosed) return;
        if (response.isEmpty) {
          emit(
            ChatState(
              activeThreadId: threadId,
              activeTitle: title,
              threads: threads,
              messages: List.unmodifiable(history),
              isReplying: false,
            ),
          );
          return;
        }
        final partialText = response.toString();
        List<ChatThread>? updatedThreads;
        if (_historyStore != null) {
          updatedThreads = await _historyStore.saveThread(
            ChatThread(
              id: threadId,
              title: title,
              updatedAt: DateTime.now(),
              messages: [
                ...history,
                (role: ChatRole.assistant, text: partialText),
              ],
            ),
          );
        }
        publish(partialText, isReplying: false, updatedThreads: updatedThreads);
        return;
      }
      final finalText = response.isEmpty
          ? 'Unable to get a response. Check your connection or API key in Settings.'
          : response.toString();
      List<ChatThread>? updatedThreads;
      if (response.isNotEmpty && _historyStore != null) {
        updatedThreads = await _historyStore.saveThread(
          ChatThread(
            id: threadId,
            title: title,
            updatedAt: DateTime.now(),
            messages: [
              ...history,
              (role: ChatRole.assistant, text: finalText),
            ],
          ),
        );
      }
      publish(finalText, isReplying: false, updatedThreads: updatedThreads);
    } catch (_) {
      if (_stopped) return;
      final finalText = response.isEmpty
          ? 'Error connecting to the AI coach.'
          : response.toString();
      List<ChatThread>? updatedThreads;
      if (response.isNotEmpty && _historyStore != null) {
        updatedThreads = await _historyStore.saveThread(
          ChatThread(
            id: threadId,
            title: title,
            updatedAt: DateTime.now(),
            messages: [
              ...history,
              (role: ChatRole.assistant, text: finalText),
            ],
          ),
        );
      }
      publish(finalText, isReplying: false, updatedThreads: updatedThreads);
    } finally {
      final sub = _replySubscription;
      _replySubscription = null;
      _replyDone = null;
      await sub?.cancel();
    }
  }
}
