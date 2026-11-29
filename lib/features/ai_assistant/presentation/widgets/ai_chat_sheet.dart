import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/core/widgets/app_adaptive_sheet.dart';
import 'package:tutoring/features/ai_assistant/domain/entities/ai_chat_message.dart';
import 'package:tutoring/features/ai_assistant/presentation/controllers/ai_chat_controller.dart';

Future<void> showAiChatSheet(
  BuildContext context, {
  required WidgetRef ref,
  required AiChatSessionKey sessionKey,
  required String noteTitle,
  required String noteContent,
  String? selectedText,
}) {
  ref
      .read(aiChatControllerProvider(sessionKey).notifier)
      .useSelectedText(selectedText);
  return showAppSheet<void>(
    context: context,
    builder:
        (_) => AiChatSheet(
          sessionKey: sessionKey,
          noteTitle: noteTitle,
          noteContent: noteContent,
        ),
  );
}

class AiChatSheet extends ConsumerStatefulWidget {
  const AiChatSheet({
    super.key,
    required this.sessionKey,
    required this.noteTitle,
    required this.noteContent,
  });

  final AiChatSessionKey sessionKey;
  final String noteTitle;
  final String noteContent;

  @override
  ConsumerState<AiChatSheet> createState() => _AiChatSheetState();
}

class _AiChatSheetState extends ConsumerState<AiChatSheet> {
  final _questionController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _questionController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final question = _questionController.text;
    if (question.trim().isEmpty) return;
    _questionController.clear();
    await ref
        .read(aiChatControllerProvider(widget.sessionKey).notifier)
        .ask(
          noteTitle: widget.noteTitle,
          noteContent: widget.noteContent,
          question: question,
        );
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(aiChatControllerProvider(widget.sessionKey));
    final controller = ref.read(
      aiChatControllerProvider(widget.sessionKey).notifier,
    );
    final media = MediaQuery.of(context);
    final keyboardHeight = media.viewInsets.bottom;
    final availableHeight = media.size.height - keyboardHeight;
    final height = math.min(
      availableHeight *
          (context.screenType == ScreenType.desktop ? .76 : .82),
      680.0,
    );

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: keyboardHeight),
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: AppColors.coralSoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.auto_awesome,
                      size: 19,
                      color: AppColors.coralDark,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AI 학습 도우미',
                          style: TextStyle(
                            color: AppColors.homeInk,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '현재 노트를 참고해 답변해요.',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: '닫기',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              if (state.selectedText != null) ...[
                const SizedBox(height: 10),
                _SelectedContextCard(
                  text: state.selectedText!,
                  onClear: controller.clearSelectedText,
                ),
              ],
              const SizedBox(height: 12),
              Expanded(
                child:
                    state.messages.isEmpty
                        ? const _EmptyChat()
                        : ListView.separated(
                          key: const Key('ai-chat-messages'),
                          controller: _scrollController,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: state.messages.length +
                              (state.isLoading ? 1 : 0),
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            if (index == state.messages.length) {
                              return const _ThinkingBubble();
                            }
                            return _MessageBubble(message: state.messages[index]);
                          },
                        ),
              ),
              if (state.errorMessage != null) ...[
                const SizedBox(height: 8),
                Container(
                  key: const Key('ai-chat-error'),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: AppColors.coralSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline,
                        size: 18,
                        color: AppColors.coralDark,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          state.errorMessage!,
                          style: const TextStyle(
                            color: AppColors.homeBrown,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: '오류 닫기',
                        onPressed: controller.clearError,
                        icon: const Icon(Icons.close, size: 16),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('ai-question-field'),
                      controller: _questionController,
                      enabled: !state.isLoading,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: AiChatController.maxQuestionLength,
                      textInputAction: TextInputAction.newline,
                      decoration: InputDecoration(
                        hintText: '이 노트에서 궁금한 내용을 질문해보세요',
                        counterText: '',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    key: const Key('ai-send-button'),
                    tooltip: '질문 보내기',
                    onPressed: state.isLoading ? null : _send,
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.coral,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppColors.border,
                      minimumSize: const Size(48, 48),
                    ),
                    icon: const Icon(Icons.arrow_upward, size: 20),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectedContextCard extends StatelessWidget {
  const _SelectedContextCard({required this.text, required this.onClear});

  final String text;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 9, 4, 9),
    decoration: BoxDecoration(
      color: AppColors.sage,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        const Icon(Icons.format_quote, size: 17, color: AppColors.sageDark),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.homeSageDark,
              fontSize: 12,
              height: 1.35,
            ),
          ),
        ),
        IconButton(
          tooltip: '선택 문맥 해제',
          onPressed: onClear,
          icon: const Icon(Icons.close, size: 16),
        ),
      ],
    ),
  );
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat();

  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(24),
      child: Text(
        '이해되지 않는 개념이나\n예시가 필요한 내용을 질문해보세요.',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: AppColors.textSecondary,
          fontSize: 14,
          height: 1.55,
        ),
      ),
    ),
  );
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final AiChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == AiChatRole.user;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final maxBubbleWidth = math.min(
      isUser ? 360.0 : 520.0,
      screenWidth * (isUser ? .76 : .86),
    );
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        key: Key('ai-message-${message.role.name}'),
        constraints: BoxConstraints(maxWidth: maxBubbleWidth),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: isUser ? AppColors.coral : AppColors.softGray,
          borderRadius: BorderRadius.circular(16).copyWith(
            bottomRight: isUser ? const Radius.circular(4) : null,
            bottomLeft: isUser ? null : const Radius.circular(4),
          ),
        ),
        child:
            isUser
                ? SelectableText(
                  message.content,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    height: 1.5,
                  ),
                )
                : MarkdownBody(
                  data: message.content,
                  selectable: true,
                  styleSheet: MarkdownStyleSheet(
                    p: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      height: 1.55,
                    ),
                    strong: const TextStyle(
                      color: AppColors.homeInk,
                      fontWeight: FontWeight.w800,
                    ),
                    em: const TextStyle(
                      color: AppColors.textSecondary,
                      fontStyle: FontStyle.italic,
                    ),
                    listBullet: const TextStyle(
                      color: AppColors.coralDark,
                      fontSize: 14,
                      height: 1.55,
                    ),
                    code: const TextStyle(
                      color: AppColors.homeBrown,
                      backgroundColor: AppColors.coralSoft,
                      fontFamily: 'monospace',
                      fontSize: 13,
                      height: 1.45,
                    ),
                    codeblockPadding: const EdgeInsets.all(12),
                    codeblockDecoration: BoxDecoration(
                      color: AppColors.coralSoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.homePeach),
                    ),
                    blockquotePadding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
                    blockquoteDecoration: const BoxDecoration(
                      border: Border(
                        left: BorderSide(
                          color: AppColors.sageDark,
                          width: 3,
                        ),
                      ),
                    ),
                  ),
                ),
      ),
    );
  }
}

class _ThinkingBubble extends StatelessWidget {
  const _ThinkingBubble();

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      key: const Key('ai-thinking'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.softGray,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: AppColors.coral,
        ),
      ),
    ),
  );
}
