import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/mic_button.dart';
import '../../../../core/widgets/speak_button.dart';
import '../../../vocabulary/presentation/widgets/word_card.dart';
import '../../domain/quiz_builder.dart';
import '../../domain/quiz_question.dart';
import '../cubit/quiz_cubit.dart';

/// Small label above each question, e.g. "FILL THE GAP".
class QuestionLabel extends StatelessWidget {
  const QuestionLabel(this.kind, {super.key});

  final QuizKind kind;

  static (IconData, String) info(QuizKind kind) => switch (kind) {
        QuizKind.fillBlank => (Icons.edit_note_rounded, 'Fill the gap'),
        QuizKind.meaning => (Icons.help_outline_rounded, 'What does it mean?'),
        QuizKind.write => (Icons.keyboard_rounded, 'Write it'),
        QuizKind.speak => (Icons.mic_none_rounded, 'Say it'),
      };

  @override
  Widget build(BuildContext context) {
    final (icon, label) = info(kind);
    return Row(
      children: [
        Icon(icon, size: 18, color: context.scheme.primary),
        const SizedBox(width: 6),
        Text(label.toUpperCase(),
            style: context.text.labelMedium?.copyWith(
                letterSpacing: 1.1,
                color: context.scheme.primary,
                fontWeight: FontWeight.w800)),
      ],
    );
  }
}

// --- Multiple choice ---------------------------------------------------------

class ChoiceQuestionView extends StatelessWidget {
  const ChoiceQuestionView({
    super.key,
    required this.question,
    required this.answer,
  });

  final QuizQuestion question;
  final QuizAnswer? answer;

  @override
  Widget build(BuildContext context) {
    final answered = answer != null;
    final q = question;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuestionLabel(q.kind),
        const SizedBox(height: 14),
        if (q.kind == QuizKind.fillBlank)
          _BlankSentence(
            sentence: q.prompt,
            filled: answered ? q.options[q.answerIndex] : null,
          )
        else
          Row(
            children: [
              Flexible(
                child: Text(q.prompt, style: context.text.headlineMedium),
              ),
              SpeakButton(q.prompt, size: 26, color: context.scheme.primary),
            ],
          ),
        const SizedBox(height: 20),
        for (var i = 0; i < q.options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _OptionButton(
              text: q.options[i],
              state: !answered
                  ? _OptionState.idle
                  : i == q.answerIndex
                      ? _OptionState.right
                      : i == answer!.chosenIndex
                          ? _OptionState.wrong
                          : _OptionState.faded,
              onTap: answered ? null : () => context.read<QuizCubit>().choose(i),
            ),
          ),
        if (!answered)
          Align(
            child: TextButton(
              onPressed: () => context.read<QuizCubit>().skip(),
              child: const Text('I don\'t know'),
            ),
          ),
        if (answered) ...[
          const SizedBox(height: 6),
          _ChoiceExplanation(question: q, answer: answer!),
        ],
      ],
    );
  }
}

class _BlankSentence extends StatelessWidget {
  const _BlankSentence({required this.sentence, this.filled});

  final String sentence;
  final String? filled;

  @override
  Widget build(BuildContext context) {
    final parts = sentence.split(QuizBuilder.blank);
    final style = context.text.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700, height: 1.45, color: context.scheme.onSurface);
    final blankStyle = style?.copyWith(
      color: filled != null ? context.colors.success : context.scheme.primary,
      fontWeight: FontWeight.w900,
      decoration: filled == null ? TextDecoration.underline : null,
      decorationThickness: 2,
    );
    return Text.rich(
      TextSpan(style: style, children: [
        for (var i = 0; i < parts.length; i++) ...[
          TextSpan(text: parts[i]),
          if (i < parts.length - 1)
            TextSpan(text: filled ?? '     ', style: blankStyle),
        ],
      ]),
    );
  }
}

enum _OptionState { idle, right, wrong, faded }

class _OptionButton extends StatelessWidget {
  const _OptionButton({required this.text, required this.state, this.onTap});

  final String text;
  final _OptionState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (bg, border, fg, icon) = switch (state) {
      _OptionState.idle => (
          context.scheme.surfaceContainerLowest,
          c.cardBorder,
          context.scheme.onSurface,
          null
        ),
      _OptionState.right => (c.successSoft, c.success, c.success, Icons.check_circle_rounded),
      _OptionState.wrong => (c.dangerSoft, c.danger, c.danger, Icons.cancel_rounded),
      _OptionState.faded => (
          context.scheme.surfaceContainerLowest,
          c.cardBorder,
          c.muted,
          null
        ),
    };
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: border, width: state == _OptionState.idle ? 1 : 2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(text,
                    style: context.text.bodyLarge?.copyWith(
                        color: fg, fontWeight: FontWeight.w700)),
              ),
              if (icon != null) Icon(icon, color: fg),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceExplanation extends StatelessWidget {
  const _ChoiceExplanation({required this.question, required this.answer});

  final QuizQuestion question;
  final QuizAnswer answer;

  @override
  Widget build(BuildContext context) {
    final word = question.word;
    final right = answer.correct;
    final example = question.kind == QuizKind.fillBlank
        ? question.fullSentence
        : (word.info.examples.isNotEmpty ? word.info.examples.first.sentence : '');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: right ? context.colors.successSoft : context.colors.warningSoft,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            right ? 'Nice — that\'s right!' : 'Good to know for next time',
            style: context.text.titleMedium?.copyWith(
                color: right ? context.colors.success : context.colors.warning),
          ),
          const SizedBox(height: 6),
          Text.rich(TextSpan(children: [
            TextSpan(
                text: word.text,
                style: const TextStyle(fontWeight: FontWeight.w800)),
            TextSpan(text: ' — ${word.info.meaning}'),
          ]), style: context.text.bodyMedium),
          if (example.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: HighlightedSentence(
                    sentence: example,
                    word: word.text,
                    style: context.text.bodyMedium?.copyWith(fontStyle: FontStyle.italic),
                  ),
                ),
                SpeakButton(example),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// --- Write it / Say it -------------------------------------------------------

class SentenceQuestionView extends StatefulWidget {
  const SentenceQuestionView({
    super.key,
    required this.question,
    required this.answer,
    required this.checking,
  });

  final QuizQuestion question;
  final QuizAnswer? answer;
  final bool checking;

  @override
  State<SentenceQuestionView> createState() => _SentenceQuestionViewState();
}

class _SentenceQuestionViewState extends State<SentenceQuestionView> {
  final _text = TextEditingController();
  bool _typing = false; // "Type instead" on a Say-it question
  bool _showHint = false;
  String _heard = '';
  bool _heardFinal = false;

  bool get _speak => widget.question.kind == QuizKind.speak && !_typing;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit(String text, {required bool spoken}) {
    FocusManager.instance.primaryFocus?.unfocus();
    context.read<QuizCubit>().submitSentence(text, spoken: spoken);
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.question;
    final answered = widget.answer != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuestionLabel(q.kind),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: context.scheme.secondaryContainer.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.chat_bubble_outline_rounded,
                  color: context.scheme.secondary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(q.prompt,
                    style: context.text.titleMedium?.copyWith(
                        height: 1.4,
                        color: context.scheme.onSecondaryContainer)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Chip(
              avatar: Icon(Icons.star_rounded, size: 18, color: context.scheme.primary),
              label: Text('Use “${q.word.text}”'),
            ),
            if (!answered)
              TextButton(
                onPressed: () => setState(() => _showHint = !_showHint),
                child: Text(_showHint ? 'Hide meaning' : 'Show meaning'),
              ),
          ],
        ),
        if (_showHint && !answered)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 4),
            child: Text(q.word.info.meaning,
                style: context.text.bodyMedium?.copyWith(color: context.colors.muted)),
          ),
        const SizedBox(height: 12),
        if (answered)
          _YourAnswer(answer: widget.answer!)
        else if (_speak)
          _speakInput(context)
        else
          _writeInput(context),
        if (widget.checking) ...[
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(
                  width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5)),
              const SizedBox(width: 10),
              Text('Checking your sentence…', style: context.text.bodyMedium),
            ],
          ),
        ],
        if (answered) ...[
          const SizedBox(height: 14),
          FeedbackCard(question: q, answer: widget.answer!),
        ],
      ],
    );
  }

  Widget _writeInput(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _text,
          enabled: !widget.checking,
          minLines: 3,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Write your sentence…'),
        ),
        const SizedBox(height: 12),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _text,
          builder: (context, v, _) => FilledButton(
            onPressed: v.text.trim().isEmpty || widget.checking
                ? null
                : () => _submit(v.text, spoken: false),
            child: const Text('Check my sentence'),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (widget.question.kind == QuizKind.speak)
              TextButton(
                onPressed: () => setState(() => _typing = false),
                child: const Text('Speak instead'),
              ),
            TextButton(
              onPressed: widget.checking
                  ? null
                  : () => context.read<QuizCubit>().skip(),
              child: const Text('I don\'t know'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _speakInput(BuildContext context) {
    final hasText = _heard.trim().isNotEmpty;
    return Column(
      children: [
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 80),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.colors.cardBorder),
          ),
          child: Text(
            hasText ? _heard : 'Tap the mic and say your sentence out loud.',
            style: hasText
                ? context.text.titleMedium
                : context.text.bodyLarge?.copyWith(color: context.colors.muted),
          ),
        ),
        const SizedBox(height: 16),
        MicButton(
          large: true,
          enabled: !widget.checking,
          onPartial: (t) => setState(() {
            _heard = t;
            _heardFinal = false;
          }),
          onFinal: (t) => setState(() {
            _heard = t;
            _heardFinal = true;
          }),
        ),
        const SizedBox(height: 12),
        if (hasText && _heardFinal)
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: widget.checking ? null : () => _submit(_heard, spoken: true),
            child: const Text('Check what I said'),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: widget.checking ? null : () => setState(() => _typing = true),
              child: const Text('Type instead'),
            ),
            TextButton(
              onPressed:
                  widget.checking ? null : () => context.read<QuizCubit>().skip(),
              child: const Text('I don\'t know'),
            ),
          ],
        ),
      ],
    );
  }
}

class _YourAnswer extends StatelessWidget {
  const _YourAnswer({required this.answer});

  final QuizAnswer answer;

  @override
  Widget build(BuildContext context) {
    if (answer.skipped || (answer.text ?? '').isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.colors.cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(answer.spoken ? Icons.mic_rounded : Icons.edit_rounded,
              size: 18, color: context.colors.muted),
          const SizedBox(width: 10),
          Expanded(child: Text(answer.text!, style: context.text.bodyLarge)),
        ],
      ),
    );
  }
}

/// The teacher's reaction to a written or spoken sentence.
class FeedbackCard extends StatelessWidget {
  const FeedbackCard({super.key, required this.question, required this.answer});

  final QuizQuestion question;
  final QuizAnswer answer;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final f = answer.feedback;

    if (answer.skipped || f == null) {
      return _box(
        context,
        bg: c.warningSoft,
        fg: c.warning,
        icon: Icons.lightbulb_outline_rounded,
        title: 'Here\'s one way to say it',
        body: null,
        better: question.sampleAnswer,
        betterLabel: null,
      );
    }

    final (bg, fg, icon, title) = switch (f.verdict) {
      Verdict.great => (c.successSoft, c.success, Icons.celebration_rounded, 'Great sentence!'),
      Verdict.almost => (c.warningSoft, c.warning, Icons.thumb_up_alt_outlined, 'Almost there'),
      Verdict.tryAgain => (c.dangerSoft, c.danger, Icons.refresh_rounded, 'Not quite yet'),
    };
    final sameAsTheirs = _same(f.better, answer.text ?? '');
    return _box(
      context,
      bg: bg,
      fg: fg,
      icon: icon,
      title: title,
      body: f.feedback,
      better: sameAsTheirs ? '' : f.better,
      betterLabel: f.offline ? 'Example' : 'More natural',
    );
  }

  static bool _same(String a, String b) {
    String clean(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), '').trim();
    return clean(a) == clean(b);
  }

  Widget _box(
    BuildContext context, {
    required Color bg,
    required Color fg,
    required IconData icon,
    required String title,
    required String? body,
    required String better,
    required String? betterLabel,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: fg),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(title,
                      style: context.text.titleMedium?.copyWith(color: fg))),
            ],
          ),
          if (body != null && body.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(body, style: context.text.bodyMedium),
          ],
          if (better.isNotEmpty) ...[
            const SizedBox(height: 12),
            if (betterLabel != null)
              Text(betterLabel.toUpperCase(),
                  style: context.text.labelSmall?.copyWith(
                      letterSpacing: 1, color: context.colors.muted, fontWeight: FontWeight.w800)),
            Row(
              children: [
                Expanded(
                  child: HighlightedSentence(
                    sentence: better,
                    word: question.word.text,
                    style: context.text.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                SpeakButton(better),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
