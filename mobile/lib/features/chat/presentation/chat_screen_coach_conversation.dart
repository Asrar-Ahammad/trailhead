import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../core/di/dependency_injection.dart';
import '../../ai/application/local_engine.dart';
import '../../ai/domain/ai_config.dart';
import '../../../shared/navigation/app_navigator.dart';
import '../../../shared/state_management/global/ai_config_cubit.dart';
import '../../../shared/state_management/global/audio_cubit_ui_sounds.dart';
import '../../../shared/state_management/global/distance_unit_cubit.dart';
import '../../../shared/state_management/global/haptics_cubit_feedback.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../data/chat_history_store.dart';
import '../domain/chat_entity_coach_conversation.dart';
import '../state_management/chat_bloc_coach_conversation.dart';
import 'chat_widget_typing_indicator.dart';

const _suggestedPrompts = [
  'Am I improving?',
  'Compare last 5 runs',
  'Last week pace',
  'Monthly walking',
];

const _monthLabels = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  @override
  Widget build(BuildContext context) {
    final createBloc = context.read<CreateChatBloc>();
    final config = context.watch<AiConfigCubit>().state;
    return BlocProvider(
      key: ValueKey('${config.mode.name}:${config.provider}:${config.model}'),
      create: (_) => createBloc(),
      child: const _ChatView(),
    );
  }
}

class _ChatView extends StatefulWidget {
  const _ChatView();

  @override
  State<_ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<_ChatView> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  bool _scrollScheduled = false;
  bool _showScrollToBottom = false;
  bool _allowHistorySwipe = false;

  LocalEngine? get _localEngine =>
      getIt.isRegistered<LocalEngine>() ? getIt<LocalEngine>() : null;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    _scrollToBottom();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    final engine = _localEngine;
    if (engine != null) {
      unawaited(engine.releaseWarm());
    }
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final distanceFromBottom =
        _scrollController.position.maxScrollExtent - _scrollController.offset;
    final shouldShow = distanceFromBottom > 120;
    if (shouldShow != _showScrollToBottom && mounted) {
      setState(() => _showScrollToBottom = shouldShow);
    }
  }

  void _scrollToBottom() {
    if (_scrollScheduled) return;
    _scrollScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollScheduled = false;
      if (!mounted || !_scrollController.hasClients) return;
      final maxExtent = _scrollController.position.maxScrollExtent;
      _scrollController.jumpTo(maxExtent);
      // Re-sync on the next frame in case ListView/AnimatedSize laid out a
      // taller extent after the first jump.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollController.hasClients) return;
        final settledExtent = _scrollController.position.maxScrollExtent;
        if (settledExtent > _scrollController.offset + 1) {
          _scrollController.jumpTo(settledExtent);
        }
      });
    });
  }

  void _scrollToBottomAnimated() {
    if (!_scrollController.hasClients) return;
    context.read<HapticsCubit>().lightImpact();
    final target = _scrollController.position.maxScrollExtent;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scrollController.jumpTo(target);
      return;
    }
    _scrollController
        .animateTo(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        )
        .then((_) {
          if (!mounted || !_scrollController.hasClients) return;
          final settledExtent = _scrollController.position.maxScrollExtent;
          if (settledExtent > _scrollController.offset + 1) {
            _scrollController.jumpTo(settledExtent);
          }
        });
  }

  void _sendPrompt(String prompt) {
    _textController.text = prompt;
    _sendMessage();
  }

  void _startNewChat({bool closeDrawer = false}) {
    final bloc = context.read<ChatBloc>();
    if (bloc.state.isReplying) return;
    context.read<HapticsCubit>().lightImpact();
    bloc.add(const ChatNewStarted());
    if (closeDrawer) {
      _scaffoldKey.currentState?.closeEndDrawer();
    }
  }

  void _selectThread(String threadId) {
    final bloc = context.read<ChatBloc>();
    if (bloc.state.isReplying) return;
    context.read<HapticsCubit>().lightImpact();
    bloc.add(ChatThreadSelected(threadId));
    _scaffoldKey.currentState?.closeEndDrawer();
  }

  void _deleteThread(String threadId) {
    context.read<HapticsCubit>().lightImpact();
    context.read<ChatBloc>().add(ChatThreadDeleted(threadId));
  }

  Future<void> _confirmClear(AppColors colors) async {
    final yes = await AppNavigator.dialog<bool>(
      context,
      (c) => AlertDialog(
        backgroundColor: colors.surface,
        title: Text(
          'Clear all chats?',
          style: AppTextStyles.title(color: colors.textPrimary),
        ),
        content: Text(
          'This removes all saved conversation history from this device.',
          style: AppTextStyles.bodyMedium(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: () => Navigator.pop(c),
            child: Text(
              'Cancel',
              style: AppTextStyles.bodyMediumBold(color: colors.textSecondary),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: () => Navigator.pop(c, true),
            child: Text(
              'Clear all',
              style: AppTextStyles.bodyMediumBold(color: colors.error),
            ),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      context.read<HapticsCubit>().lightImpact();
      context.read<ChatBloc>().add(const ChatHistoryCleared());
      _scaffoldKey.currentState?.closeEndDrawer();
    }
  }

  void _sendMessage() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    final bloc = context.read<ChatBloc>();
    if (bloc.state.isReplying ||
        !context.read<AiConfigCubit>().state.canChat) {
      return;
    }
    _textController.clear();
    context.read<AudioCubit>().playButtonTap();
    context.read<HapticsCubit>().lightImpact();
    bloc.add(
      ChatMessageSent(text, useMiles: context.read<DistanceUnitCubit>().state),
    );
  }

  void _stopGeneration() {
    context.read<AudioCubit>().playButtonTap();
    context.read<HapticsCubit>().lightImpact();
    _localEngine?.cancel();
    context.read<ChatBloc>().add(const ChatGenerationStopped());
  }

  String _modeLabel(AiConfig config) => switch (config.mode) {
    AiMode.local => 'On device',
    AiMode.cloud => config.provider,
    AiMode.disabled => 'Off',
  };

  String _formatThreadDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    final month = _monthLabels[date.month - 1];
    if (date.year == now.year) return '$month ${date.day}';
    return '$month ${date.day}, ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ChatBloc, ChatState>(
      listener: (context, state) {
        _scrollToBottom();
        if (!state.isReplying) {
          context.read<AudioCubit>().playChatBeep();
          context.read<HapticsCubit>().mediumImpact();
        }
      },
      builder: _buildChat,
    );
  }

  Widget _buildChat(BuildContext context, ChatState state) {
    final colors =
        Theme.of(context).extension<AppColors>() ??
        (Theme.of(context).brightness == Brightness.dark
            ? AppColors.dark
            : AppColors.light);
    final aiConfig = context.watch<AiConfigCubit>().state;
    final isAiConfigured = aiConfig.canChat;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: colors.background,
      endDrawerEnableOpenDragGesture: false,
      appBar: _buildAppBar(context, colors, aiConfig, state),
      endDrawer: _buildEndDrawer(context, colors, state),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (details) {
          final width = MediaQuery.sizeOf(context).width;
          final dx = details.globalPosition.dx;
          const edgeGuard = 40.0;
          _allowHistorySwipe =
              !isKeyboardOpen && dx > edgeGuard && dx < width - edgeGuard;
        },
        onHorizontalDragCancel: () => _allowHistorySwipe = false,
        onHorizontalDragEnd: (details) {
          final allowed = _allowHistorySwipe && !isKeyboardOpen;
          _allowHistorySwipe = false;
          if (!allowed) return;
          final velocity = details.primaryVelocity ?? 0;
          if (velocity < -400 &&
              !(_scaffoldKey.currentState?.isEndDrawerOpen ?? false)) {
            context.read<HapticsCubit>().lightImpact();
            _scaffoldKey.currentState?.openEndDrawer();
          }
        },
        child: Column(
          children: [
            if (!isAiConfigured) _buildAiWarningBanner(colors, aiConfig),
            Expanded(
              child: Stack(
                children: [
                  AnimatedSwitcher(
                    duration: reducedMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeOutCubic,
                    child: state.messages.isEmpty && isAiConfigured
                        ? _buildEmptyPrompts(colors, aiConfig)
                        : _buildMessageList(colors, state),
                  ),
                  if (state.messages.isNotEmpty)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: AppSpacing.sm,
                      child: Center(
                        child: _buildScrollToBottomButton(
                          colors,
                          reducedMotion,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            _buildComposer(context, colors, isAiConfigured, state.isReplying),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    AppColors colors,
    AiConfig aiConfig,
    ChatState state,
  ) {
    final activeTitle = state.activeTitle?.trim();
    final hasSavedTitle = activeTitle != null && activeTitle.isNotEmpty;
    final modeText = _modeLabel(aiConfig);

    return AppBar(
      backgroundColor: colors.surface,
      elevation: 0,
      leading: IconButton(
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        icon: Icon(Icons.arrow_back, color: colors.textPrimary),
        tooltip: 'Back',
        onPressed: () => AppNavigator.pop(context),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            hasSavedTitle ? activeTitle : aiConfig.assistant,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.retroLabelLarge(
              color: colors.textPrimary,
            ).copyWith(fontSize: 18),
          ),
          Text(
            hasSavedTitle ? '${aiConfig.assistant} · $modeText' : modeText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.label(color: colors.textSecondary),
          ),
        ],
      ),
      actions: [
        IconButton(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          icon: Icon(
            PhosphorIcons.clockCounterClockwise,
            color: colors.textPrimary,
          ),
          tooltip: 'Chat history',
          onPressed: () {
            context.read<HapticsCubit>().lightImpact();
            _scaffoldKey.currentState?.openEndDrawer();
          },
        ),
        IconButton(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          icon: Icon(
            PhosphorIcons.notePencil,
            color: state.isReplying ? colors.textDisabled : colors.textPrimary,
          ),
          tooltip: 'New chat',
          onPressed: state.isReplying ? null : () => _startNewChat(),
        ),
        const SizedBox(width: AppSpacing.xs),
      ],
    );
  }

  Widget _buildEndDrawer(
    BuildContext context,
    AppColors colors,
    ChatState state,
  ) {
    return Drawer(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.xs,
                AppSpacing.xs,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'CHAT HISTORY',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.retroLabelLarge(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    icon: Icon(Icons.close, color: colors.textSecondary),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Material(
                color: colors.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: state.isReplying
                      ? null
                      : () => _startNewChat(closeDrawer: true),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 46),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: state.isReplying
                            ? colors.border
                            : colors.accent.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_rounded,
                          size: 20,
                          color: state.isReplying
                              ? colors.textDisabled
                              : colors.accent,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          'New chat',
                          style: AppTextStyles.bodyMediumBold(
                            color: state.isReplying
                                ? colors.textDisabled
                                : colors.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Expanded(
              child: state.threads.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Text(
                          'No saved chats yet.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodyMedium(
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      itemCount: state.threads.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.xs),
                      itemBuilder: (context, index) {
                        final thread = state.threads[index];
                        final isActive = thread.id == state.activeThreadId;
                        return _buildThreadTile(
                          colors,
                          thread,
                          isActive: isActive,
                          disabled: state.isReplying,
                        );
                      },
                    ),
            ),
            if (state.threads.isNotEmpty) ...[
              Divider(height: 1, color: colors.border),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    foregroundColor: colors.error,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => _confirmClear(colors),
                  icon: Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: colors.error,
                  ),
                  label: Text(
                    'Clear all chats',
                    style: AppTextStyles.bodyMediumBold(color: colors.error),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildThreadTile(
    AppColors colors,
    ChatThread thread, {
    required bool isActive,
    required bool disabled,
  }) {
    final dateLabel = _formatThreadDate(thread.updatedAt);
    final subtitle = '${thread.messages.length} msgs · $dateLabel';

    return Material(
      color: isActive
          ? colors.accent.withValues(alpha: 0.14)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: disabled ? null : () => _selectThread(thread.id),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.only(
            left: AppSpacing.sm + 4,
            right: AppSpacing.xs,
            top: AppSpacing.xs,
            bottom: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isActive
                  ? colors.accent.withValues(alpha: 0.4)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      thread.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          (isActive
                                  ? AppTextStyles.bodyMediumBold
                                  : AppTextStyles.bodyMedium)(
                            color: colors.textPrimary,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.label(
                        color: colors.textSecondary,
                      ).copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: Icon(
                  Icons.delete_outline,
                  size: 18,
                  color: colors.textSecondary,
                ),
                tooltip: 'Delete chat',
                onPressed: () => _deleteThread(thread.id),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAiWarningBanner(AppColors colors, AiConfig aiConfig) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      color: colors.error.withValues(alpha: 0.12),
      child: Row(
        children: [
          Icon(PhosphorIcons.warningCircle, color: colors.error),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              aiConfig.mode == AiMode.disabled
                  ? 'AI is off. Change processing in Settings to chat.'
                  : 'Add your provider key in Settings or choose on-device processing.',
              style: AppTextStyles.bodyMedium(color: colors.error),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyPrompts(AppColors colors, AiConfig aiConfig) {
    return Center(
      key: const ValueKey('empty_prompts'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              aiConfig.mode == AiMode.local
                  ? 'Ask about your runs, walks, goals or shoes.'
                  : 'Ask ${aiConfig.assistant} about your training.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyLarge(color: colors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              alignment: WrapAlignment.center,
              children: [
                for (final prompt in _suggestedPrompts)
                  Material(
                    color: colors.surfaceRaised,
                    borderRadius: BorderRadius.circular(22),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _sendPrompt(prompt),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 44),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: colors.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              prompt,
                              style: AppTextStyles.bodyMedium(
                                color: colors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageList(AppColors colors, ChatState state) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return ListView.builder(
      key: const ValueKey('message_list'),
      controller: _scrollController,
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: state.messages.length,
      itemBuilder: (context, index) {
        final message = state.messages[index];
        final isUser = message.role == ChatRole.user;
        final content = message.text;
        final isPendingAssistant = !isUser && content.isEmpty;
        final isStreamingAssistant =
            !isUser &&
            state.isReplying &&
            index == state.messages.length - 1;

        final Widget bubble = isUser
            ? Container(
                margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                padding: const EdgeInsets.all(AppSpacing.sm + 4),
                decoration: BoxDecoration(
                  color: colors.accent,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(14),
                    topRight: Radius.circular(14),
                    bottomLeft: Radius.circular(14),
                    bottomRight: Radius.circular(2),
                  ),
                  border: Border.all(color: colors.accent, width: 1),
                ),
                child: MarkdownBody(
                  data: content,
                  softLineBreak: true,
                  styleSheet: _buildMarkdownStyleSheet(
                    context,
                    colors,
                    isUser: true,
                  ),
                ),
              )
            : _buildAssistantMessageBody(
                colors: colors,
                content: content,
                isPending: isPendingAssistant,
                isReplying: state.isReplying,
                isStreaming: isStreamingAssistant,
                reducedMotion: reducedMotion,
              );

        return TweenAnimationBuilder<double>(
          key: ValueKey('msg_${state.activeThreadId ?? 'draft'}_$index'),
          tween: Tween(begin: reducedMotion ? 1.0 : 0.0, end: 1.0),
          duration: reducedMotion
              ? Duration.zero
              : const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          builder: (context, value, child) => Opacity(
            opacity: value,
            child: Transform.translate(
              offset: Offset(0, (1.0 - value) * 10),
              child: child,
            ),
          ),
          child: Align(
            alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
            child: bubble,
          ),
        );
      },
    );
  }

  Widget _buildAssistantMessageBody({
    required AppColors colors,
    required String content,
    required bool isPending,
    required bool isReplying,
    required bool isStreaming,
    required bool reducedMotion,
  }) {
    final engine = _localEngine;
    final Widget child;
    if (isPending) {
      child = Padding(
        key: const ValueKey('assistant_status'),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: engine != null
            ? ValueListenableBuilder<String?>(
                valueListenable: engine.status,
                builder: (context, status, _) => TypingIndicator(
                  color: colors.accent,
                  label: isReplying
                      ? (status ?? 'Checking your activities…')
                      : null,
                ),
              )
            : TypingIndicator(
                color: colors.accent,
                label: isReplying ? 'Checking your activities…' : null,
              ),
      );
    } else {
      child = Container(
        key: const ValueKey('assistant_text'),
        margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        padding: const EdgeInsets.all(AppSpacing.sm + 4),
        decoration: BoxDecoration(
          color: colors.surfaceRaised,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(14),
            topRight: Radius.circular(14),
            bottomLeft: Radius.circular(2),
            bottomRight: Radius.circular(14),
          ),
          border: Border.all(
            color: colors.border.withValues(alpha: 0.5),
            width: 1,
          ),
        ),
        child: _StreamingMarkdownText(
          text: content,
          isStreaming: isStreaming,
          colors: colors,
          reducedMotion: reducedMotion,
        ),
      );
    }

    return AnimatedSize(
      alignment: Alignment.topLeft,
      duration: reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      child: AnimatedSwitcher(
        duration: reducedMotion
            ? Duration.zero
            : const Duration(milliseconds: 160),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeOutCubic,
        layoutBuilder: (currentChild, previousChildren) => Stack(
          alignment: Alignment.topLeft,
          children: [
            ...previousChildren,
            ?currentChild,
          ],
        ),
        child: child,
      ),
    );
  }

  Widget _buildScrollToBottomButton(AppColors colors, bool reducedMotion) {
    final duration = reducedMotion
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return IgnorePointer(
      ignoring: !_showScrollToBottom,
      child: AnimatedSlide(
        offset: _showScrollToBottom ? Offset.zero : const Offset(0, 0.35),
        duration: duration,
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: _showScrollToBottom ? 1.0 : 0.0,
          duration: duration,
          curve: Curves.easeOutCubic,
          child: Tooltip(
            message: 'Scroll to bottom',
            child: Material(
              color: colors.surfaceRaised,
              elevation: 4,
              shadowColor: colors.background.withValues(alpha: 0.55),
              shape: CircleBorder(
                side: BorderSide(
                  color: colors.textSecondary.withValues(alpha: 0.25),
                  width: 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _scrollToBottomAnimated,
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 22,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildComposer(
    BuildContext context,
    AppColors colors,
    bool isAiConfigured,
    bool isReplying,
  ) {
    final canSend = isAiConfigured && !isReplying;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md).copyWith(
        bottom: MediaQuery.of(context).padding.bottom + AppSpacing.md,
      ),
      color: colors.surface,
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _textController,
              enabled: isAiConfigured,
              style: AppTextStyles.bodyLarge(color: colors.textPrimary),
              decoration: InputDecoration(
                hintText: isAiConfigured
                    ? 'Ask about your stats...'
                    : 'AI is disabled...',
                hintStyle: AppTextStyles.bodyLarge(color: colors.textDisabled),
                filled: true,
                fillColor: colors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm + 4,
                ),
              ),
              onSubmitted: (_) => canSend ? _sendMessage() : null,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Tooltip(
            message: isReplying ? 'Stop generating' : 'Send message',
            child: GestureDetector(
              onTap: isReplying
                  ? _stopGeneration
                  : (canSend ? _sendMessage : null),
              child: AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 140),
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isReplying
                      ? colors.accent
                      : (canSend ? colors.accent : colors.textDisabled),
                  shape: BoxShape.circle,
                ),
                child: AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 140),
                  child: isReplying
                      ? Icon(
                          Icons.stop_rounded,
                          key: const ValueKey('composer_stop'),
                          color: colors.surface,
                          size: 22,
                        )
                      : Padding(
                          key: const ValueKey('composer_send'),
                          padding: const EdgeInsets.only(
                            left: AppSpacing.xs,
                          ), // visually center the paper plane
                          child: Icon(
                            PhosphorIcons.paperPlaneRightFill,
                            color: colors.surface,
                            size: 20,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WordToken {
  const _WordToken({
    required this.text,
    required this.bold,
    required this.birthMs,
  });

  final String text;
  final bool bold;
  final int birthMs;
}

/// Renders assistant markdown text, smoothly fading in each newly streamed word
/// using a continuous monotonic clock, cached text styles, prefix coalescing,
/// and a [RepaintBoundary] so frame cost stays O(actively fading words).
class _StreamingMarkdownText extends StatefulWidget {
  const _StreamingMarkdownText({
    required this.text,
    required this.isStreaming,
    required this.colors,
    required this.reducedMotion,
  });

  final String text;
  final bool isStreaming;
  final AppColors colors;
  final bool reducedMotion;

  @override
  State<_StreamingMarkdownText> createState() => _StreamingMarkdownTextState();
}

class _StreamingMarkdownTextState extends State<_StreamingMarkdownText>
    with SingleTickerProviderStateMixin {
  static const int _fadeDurationMs = 300;
  static const int _maxStaggerWindowMs = 320;
  static const int _defaultStaggerMs = 34;
  static final RegExp _tokenPattern = RegExp(r'\s+|\S+');

  final List<_WordToken> _tokens = [];
  final Stopwatch _clock = Stopwatch();
  late final Ticker _ticker;

  Color? _cachedTextColor;
  TextStyle? _regularStyle;
  TextStyle? _boldStyle;

  int get _nowMs => _clock.elapsedMilliseconds;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _ensureStyles();
    _syncTokens(widget.text, animateAll: widget.isStreaming);
  }

  @override
  void didUpdateWidget(covariant _StreamingMarkdownText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.colors.textPrimary != widget.colors.textPrimary) {
      _ensureStyles();
    }
    if (widget.reducedMotion || !widget.isStreaming) {
      _stopTicker();
      if (widget.text != oldWidget.text) {
        _syncTokens(widget.text, animateAll: false);
      }
      return;
    }
    if (widget.text != oldWidget.text) {
      _syncTokens(widget.text, animateAll: false);
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.stop();
    super.dispose();
  }

  void _ensureStyles() {
    final textColor = widget.colors.textPrimary;
    if (_cachedTextColor == textColor &&
        _regularStyle != null &&
        _boldStyle != null) {
      return;
    }
    _cachedTextColor = textColor;
    _regularStyle = AppTextStyles.bodyMedium(
      color: textColor,
    ).copyWith(fontWeight: FontWeight.w500);
    _boldStyle = AppTextStyles.bodyMediumBold(color: textColor);
  }

  void _onTick(Duration _) {
    if (!mounted) return;
    final now = _nowMs;
    var stillAnimating = false;
    for (var i = _tokens.length - 1; i >= 0; i--) {
      final token = _tokens[i];
      if (token.text.trim().isEmpty) continue;
      if (now - token.birthMs < _fadeDurationMs) {
        stillAnimating = true;
        break;
      }
    }
    setState(() {});
    if (!stillAnimating) {
      _stopTicker();
    }
  }

  void _startTickerIfNeeded() {
    if (!_clock.isRunning) {
      _clock.start();
    }
    if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  void _stopTicker() {
    if (_ticker.isActive) {
      _ticker.stop();
    }
  }

  void _syncTokens(String source, {required bool animateAll}) {
    if (source.isEmpty) {
      _tokens.clear();
      _stopTicker();
      return;
    }

    final parsed = _parseTokens(source);
    if (!widget.isStreaming || widget.reducedMotion) {
      _tokens
        ..clear()
        ..addAll(
          parsed.map(
            (part) => _WordToken(
              text: part.text,
              bold: part.bold,
              birthMs: -_fadeDurationMs,
            ),
          ),
        );
      return;
    }

    if (!_clock.isRunning) {
      _clock.start();
    }
    final now = _nowMs;

    if (animateAll || _tokens.isEmpty) {
      final stepMs = _staggerStepMs(parsed.length);
      _tokens.clear();
      var wordIndex = 0;
      for (final part in parsed) {
        final isSpace = part.text.trim().isEmpty;
        final birth = isSpace ? now : now + wordIndex * stepMs;
        if (!isSpace) wordIndex++;
        _tokens.add(
          _WordToken(text: part.text, bold: part.bold, birthMs: birth),
        );
      }
      _startTickerIfNeeded();
      return;
    }

    var common = 0;
    final maxCommon = math.min(_tokens.length, parsed.length);
    while (common < maxCommon &&
        _tokens[common].text == parsed[common].text &&
        _tokens[common].bold == parsed[common].bold) {
      common++;
    }

    final newCount = parsed.length - common;
    if (newCount == 0 && _tokens.length == parsed.length) return;

    final stepMs = _staggerStepMs(newCount);
    final updated = <_WordToken>[..._tokens.take(common)];
    var wordIndex = 0;
    for (var i = common; i < parsed.length; i++) {
      final part = parsed[i];
      final isSpace = part.text.trim().isEmpty;
      final birth = isSpace ? now : now + wordIndex * stepMs;
      if (!isSpace) wordIndex++;
      updated.add(
        _WordToken(text: part.text, bold: part.bold, birthMs: birth),
      );
    }

    _tokens
      ..clear()
      ..addAll(updated);
    if (newCount > 0) {
      _startTickerIfNeeded();
    }
  }

  int _staggerStepMs(int count) {
    if (count <= 1) return 0;
    return math.min(_defaultStaggerMs, _maxStaggerWindowMs ~/ count);
  }

  List<({String text, bool bold})> _parseTokens(String input) {
    final result = <({String text, bool bold})>[];
    final lines = input.split('\n');
    for (var l = 0; l < lines.length; l++) {
      var line = lines[l];
      var forceBold = false;
      final headingMatch = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(line);
      if (headingMatch != null) {
        line = headingMatch.group(2)!;
        forceBold = true;
      } else if (RegExp(r'^\s*[-*]\s+').hasMatch(line)) {
        line = line.replaceFirstMapped(
          RegExp(r'^(\s*)[-*]\s+'),
          (m) => '${m.group(1)}• ',
        );
      }
      final segments = line.split('**');
      for (var s = 0; s < segments.length; s++) {
        final segment = segments[s];
        if (segment.isEmpty) continue;
        final isBold = forceBold || (s.isOdd && s < segments.length - 1);
        final cleaned = segment.replaceAll('`', '');
        for (final match in _tokenPattern.allMatches(cleaned)) {
          result.add((text: match.group(0)!, bold: isBold));
        }
      }
      if (l < lines.length - 1) {
        result.add((text: '\n', bold: false));
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    _ensureStyles();
    final regularStyle = _regularStyle!;
    final boldStyle = _boldStyle!;

    if (!widget.isStreaming || widget.reducedMotion) {
      return MarkdownBody(
        data: widget.text,
        softLineBreak: true,
        styleSheet: _buildMarkdownStyleSheet(
          context,
          widget.colors,
          isUser: false,
        ),
      );
    }

    final splitIndex = widget.text.lastIndexOf('\n\n');
    final completedMarkdown = splitIndex > 0
        ? widget.text.substring(0, splitIndex)
        : '';

    final now = _nowMs;
    final textColor = widget.colors.textPrimary;
    final spans = <InlineSpan>[];
    final settledBuffer = StringBuffer();
    bool? settledBold;

    void flushSettled() {
      if (settledBuffer.isEmpty) return;
      spans.add(
        TextSpan(
          text: settledBuffer.toString(),
          style: settledBold == true ? boldStyle : regularStyle,
        ),
      );
      settledBuffer.clear();
      settledBold = null;
    }

    final tokensToRender = completedMarkdown.isEmpty
        ? _tokens
        : _tokens.skip(_completedTokenCount(completedMarkdown));

    for (final token in tokensToRender) {
      final isSpace = token.text.trim().isEmpty;
      final raw = isSpace ? 1.0 : (now - token.birthMs) / _fadeDurationMs;

      if (raw >= 1.0) {
        if (settledBold != null && settledBold != token.bold && !isSpace) {
          flushSettled();
        }
        settledBold ??= token.bold;
        settledBuffer.write(token.text);
      } else {
        flushSettled();
        final alpha = raw <= 0.0 ? 0.0 : Curves.easeOutCubic.transform(raw);
        final base = token.bold ? boldStyle : regularStyle;
        spans.add(
          TextSpan(
            text: token.text,
            style: base.copyWith(color: textColor.withValues(alpha: alpha)),
          ),
        );
      }
    }
    flushSettled();

    if (completedMarkdown.isEmpty) {
      return RepaintBoundary(child: Text.rich(TextSpan(children: spans)));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        MarkdownBody(
          data: completedMarkdown,
          softLineBreak: true,
          styleSheet: _buildMarkdownStyleSheet(
            context,
            widget.colors,
            isUser: false,
          ),
        ),
        if (spans.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          RepaintBoundary(child: Text.rich(TextSpan(children: spans))),
        ],
      ],
    );
  }

  int _completedTokenCount(String completedMarkdown) {
    final completedTokens = _parseTokens('$completedMarkdown\n\n');
    return math.min(completedTokens.length, _tokens.length);
  }
}

MarkdownStyleSheet _buildMarkdownStyleSheet(
  BuildContext context,
  AppColors colors, {
  required bool isUser,
}) {
  final textColor = isUser ? Colors.white : colors.textPrimary;
  final mutedColor = isUser
      ? Colors.white.withValues(alpha: 0.85)
      : colors.textSecondary;
  final body = AppTextStyles.bodyMedium(
    color: textColor,
  ).copyWith(fontWeight: FontWeight.w500);
  final bold = AppTextStyles.bodyMediumBold(color: textColor);
  final codeBg = isUser
      ? Colors.black.withValues(alpha: 0.2)
      : colors.background;

  return MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
    p: body,
    strong: bold,
    em: body.copyWith(fontStyle: FontStyle.italic),
    listBullet: body,
    h1: AppTextStyles.headline(color: textColor).copyWith(fontSize: 20),
    h2: AppTextStyles.title(color: textColor),
    h3: AppTextStyles.bodyLargeBold(color: textColor),
    h4: bold,
    h5: bold,
    h6: bold,
    a: body.copyWith(
      color: isUser ? Colors.white : colors.accent,
      decoration: TextDecoration.underline,
    ),
    code: body.copyWith(
      fontFamily: 'monospace',
      fontSize: 13,
      color: textColor,
      backgroundColor: codeBg,
    ),
    codeblockPadding: const EdgeInsets.all(AppSpacing.sm + 2),
    codeblockDecoration: BoxDecoration(
      color: codeBg,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(
        color: isUser
            ? Colors.white.withValues(alpha: 0.25)
            : colors.border.withValues(alpha: 0.6),
      ),
    ),
    blockquote: body.copyWith(color: mutedColor),
    blockquotePadding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.sm + 2,
      vertical: AppSpacing.xs,
    ),
    blockquoteDecoration: BoxDecoration(
      color: codeBg.withValues(alpha: 0.5),
      border: Border(
        left: BorderSide(
          color: isUser ? Colors.white.withValues(alpha: 0.6) : colors.accent,
          width: 3,
        ),
      ),
    ),
    horizontalRuleDecoration: BoxDecoration(
      border: Border(
        top: BorderSide(
          color: isUser
              ? Colors.white.withValues(alpha: 0.3)
              : colors.border,
          width: 1,
        ),
      ),
    ),
    tableHead: bold,
    tableBody: body,
    tableBorder: TableBorder.all(
      color: isUser
          ? Colors.white.withValues(alpha: 0.3)
          : colors.border,
      width: 1,
    ),
    tableCellsPadding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.sm,
      vertical: AppSpacing.xs,
    ),
    blockSpacing: AppSpacing.sm,
    listIndent: AppSpacing.md + 4,
  );
}
