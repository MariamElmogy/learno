import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/services/tts_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/mic_button.dart';
import '../../../../core/widgets/speak_button.dart';
import '../../../ai/presentation/widgets/ai_error_card.dart';
import '../../../ai/presentation/widgets/model_menu_button.dart';
import '../../../settings/presentation/settings_cubit.dart';
import '../../../vocabulary/presentation/cubit/words_cubit.dart';
import '../../data/conversation_ai_source.dart';
import '../../domain/chat_message.dart';
import '../../domain/scenario.dart';
import '../cubit/conversation_cubit.dart';

class ChatPage extends StatelessWidget {
  const ChatPage({super.key, required this.scenario, this.focusWord});

  final Scenario scenario;

  /// A word the learner wants to practise in this conversation.
  final String? focusWord;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ConversationCubit(
        ai: sl<ConversationAiSource>(),
        scenario: scenario,
        focusWord: focusWord,
        // Words still being learned are the ones worth practising.
        studyWords: () => sl<WordsCubit>()
            .state
            .words
            .where((w) => !w.review.mastered)
            .take(10)
            .map((w) => w.text)
            .toList(),
      )..start(),
      child: _ChatView(focusWord: focusWord),
    );
  }
}

class _ChatView extends StatefulWidget {
  const _ChatView({this.focusWord});

  final String? focusWord;

  @override
  State<_ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<_ChatView> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _listening = false;

  @override
  void dispose() {
    sl<TtsService>().stop();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send(String text, {bool spoken = false}) {
    if (text.trim().isEmpty) return;
    context.read<ConversationCubit>().send(text, spoken: spoken);
    _input.clear();
    _scrollToEnd();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<ConversationCubit>().state;
    final autoSpeak = context.select<SettingsCubit, bool>((c) => c.state.autoSpeak);

    return BlocListener<ConversationCubit, ConversationState>(
      listenWhen: (a, b) =>
          b.messages.length > a.messages.length || a.error != b.error,
      listener: (context, s) {
        _scrollToEnd();
        final last = s.messages.isEmpty ? null : s.messages.last;
        if (last != null && last.fromAi && autoSpeak) {
          sl<TtsService>().speak(last.text);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(state.scenario.title),
          actions: [
            IconButton(
              tooltip: autoSpeak ? 'Mute replies' : 'Read replies aloud',
              icon: Icon(autoSpeak
                  ? Icons.volume_up_rounded
                  : Icons.volume_off_rounded),
              onPressed: () {
                if (autoSpeak) sl<TtsService>().stop();
                context.read<SettingsCubit>().setAutoSpeak(!autoSpeak);
              },
            ),
            IconButton(
              tooltip: 'Start over',
              icon: const Icon(Icons.restart_alt_rounded),
              onPressed: state.waiting
                  ? null
                  : () {
                      sl<TtsService>().stop();
                      context.read<ConversationCubit>().restart();
                    },
            ),
            const ModelMenuButton(compact: true),
            const SizedBox(width: 4),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                controller: _scroll,
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: [
                  _ScenarioHeader(
                      scenario: state.scenario, focusWord: widget.focusWord),
                  for (final m in state.messages)
                    m.fromAi ? _AiBubble(message: m) : _LearnerBubble(message: m),
                  if (state.waiting) const _Typing(),
                  if (state.error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: AiErrorCard(
                        message: state.error!,
                        canSwitchModel: state.canSwitchModel,
                        onRetry: () => context.read<ConversationCubit>().retry(),
                      ),
                    ),
                ],
              ),
            ),
            if (state.suggestions.isNotEmpty && !state.waiting)
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    for (final s in state.suggestions)
                      Padding(
                        padding: const EdgeInsets.only(right: 8, bottom: 6),
                        child: ActionChip(
                          avatar: Icon(Icons.lightbulb_outline_rounded,
                              size: 16, color: context.scheme.secondary),
                          label: Text(s),
                          // Fill the box so the learner can say/adjust it.
                          onPressed: () {
                            _input.text = s;
                            _input.selection = TextSelection.collapsed(offset: s.length);
                          },
                        ),
                      ),
                  ],
                ),
              ),
            _InputBar(
              controller: _input,
              enabled: !state.waiting && state.messages.isNotEmpty,
              listening: _listening,
              onSend: () => _send(_input.text),
              onPartial: (t) => setState(() {
                _listening = true;
                _input.text = t;
              }),
              onSpoken: (t) {
                setState(() => _listening = false);
                _send(t, spoken: true);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ScenarioHeader extends StatelessWidget {
  const _ScenarioHeader({required this.scenario, this.focusWord});

  final Scenario scenario;
  final String? focusWord;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          Text(
            focusWord != null
                ? 'Try to use “$focusWord” in this chat'
                : scenario.subtitle,
            textAlign: TextAlign.center,
            style: context.text.bodyMedium?.copyWith(color: context.colors.muted),
          ),
          const SizedBox(height: 4),
          Text('Tap the mic to talk, or type below.',
              textAlign: TextAlign.center,
              style: context.text.bodySmall?.copyWith(color: context.colors.muted)),
        ],
      ),
    );
  }
}

class _AiBubble extends StatelessWidget {
  const _AiBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(top: 10, right: 48),
        padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
        decoration: BoxDecoration(
          color: context.scheme.surfaceContainerLowest,
          border: Border.all(color: context.colors.cardBorder),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(6),
            topRight: Radius.circular(20),
            bottomLeft: Radius.circular(20),
            bottomRight: Radius.circular(20),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(child: Text(message.text, style: context.text.bodyLarge)),
            SpeakButton(message.text, size: 20),
          ],
        ),
      ),
    );
  }
}

class _LearnerBubble extends StatelessWidget {
  const _LearnerBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 10, left: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: context.scheme.primary,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(6),
              bottomLeft: Radius.circular(20),
              bottomRight: Radius.circular(20),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (message.spoken) ...[
                Icon(Icons.mic_rounded,
                    size: 16,
                    color: context.scheme.onPrimary.withValues(alpha: 0.8)),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(message.text,
                    style: context.text.bodyLarge
                        ?.copyWith(color: context.scheme.onPrimary)),
              ),
            ],
          ),
        ),
        if (message.usedWords.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 6,
              alignment: WrapAlignment.end,
              children: [
                for (final w in message.usedWords)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: context.colors.successSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('✓ You used “$w”',
                        style: context.text.labelMedium
                            ?.copyWith(color: context.colors.success)),
                  ),
              ],
            ),
          ),
        if (message.hasCorrection)
          Container(
            margin: const EdgeInsets.only(top: 6, left: 48),
            padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
            decoration: BoxDecoration(
              color: context.colors.warningSoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(Icons.auto_fix_high_rounded,
                      size: 18, color: context.colors.warning),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('More natural:',
                          style: context.text.labelMedium
                              ?.copyWith(color: context.colors.warning)),
                      const SizedBox(height: 2),
                      Text(message.better,
                          style: context.text.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w700)),
                      if (message.why.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(message.why,
                            style: context.text.bodySmall
                                ?.copyWith(color: context.colors.muted)),
                      ],
                    ],
                  ),
                ),
                SpeakButton(message.better, size: 20),
              ],
            ),
          ),
      ],
    );
  }
}

class _Typing extends StatelessWidget {
  const _Typing();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: context.scheme.surfaceContainerLowest,
          border: Border.all(color: context.colors.cardBorder),
          borderRadius: BorderRadius.circular(20),
        ),
        child: SizedBox(
          width: 40,
          child: LinearProgressIndicator(
            minHeight: 4,
            borderRadius: BorderRadius.circular(4),
            backgroundColor: context.scheme.surfaceContainerHigh,
          ),
        ),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.enabled,
    required this.listening,
    required this.onSend,
    required this.onPartial,
    required this.onSpoken,
  });

  final TextEditingController controller;
  final bool enabled;
  final bool listening;
  final VoidCallback onSend;
  final ValueChanged<String> onPartial;
  final ValueChanged<String> onSpoken;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.scheme.surfaceContainerLowest,
        border: Border(top: BorderSide(color: context.colors.cardBorder)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  enabled: enabled,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => onSend(),
                  decoration: InputDecoration(
                    hintText: listening ? 'Listening…' : 'Type a message…',
                    isDense: true,
                    fillColor: context.scheme.surface,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, v, _) => v.text.trim().isNotEmpty && !listening
                    ? IconButton.filled(
                        tooltip: 'Send',
                        onPressed: enabled ? onSend : null,
                        icon: const Icon(Icons.send_rounded),
                      )
                    : MicButton(
                        enabled: enabled,
                        onPartial: onPartial,
                        onFinal: onSpoken,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
