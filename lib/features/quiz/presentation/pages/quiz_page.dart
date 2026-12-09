import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../ai/presentation/widgets/model_menu_button.dart';
import '../../../progress/data/progress_repository.dart';
import '../../../progress/progress_cubit.dart';
import '../../../settings/domain/app_settings.dart';
import '../../../settings/presentation/settings_cubit.dart';
import '../../../vocabulary/presentation/cubit/words_cubit.dart';
import '../../../vocabulary/presentation/pages/words_page.dart';
import '../../domain/quiz_builder.dart';
import '../../domain/quiz_question.dart';
import '../cubit/quiz_cubit.dart';
import '../widgets/question_views.dart';

class QuizPage extends StatelessWidget {
  const QuizPage({super.key, required this.onAddWords});

  final VoidCallback onAddWords;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<QuizCubit, QuizState>(
      builder: (context, state) {
        final running = state is QuizRunning;
        return Scaffold(
          appBar: AppBar(
            leading: running
                ? IconButton(
                    tooltip: 'Leave quiz',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => context.read<QuizCubit>().quit(),
                  )
                : null,
            title: Text(running ? 'Today\'s quiz' : 'Daily quiz'),
            actions: const [ModelMenuButton(), SizedBox(width: 8)],
          ),
          body: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: KeyedSubtree(
              key: ValueKey(state.runtimeType),
              child: switch (state) {
                QuizIdle() => _Overview(onAddWords: onAddWords),
                QuizPreparing() => const _Preparing(),
                QuizRunning() => _Running(state: state),
                QuizFinished() => _Results(state: state),
              },
            ),
          ),
        );
      },
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.onAddWords});

  final VoidCallback onAddWords;

  @override
  Widget build(BuildContext context) {
    final words = context.watch<WordsCubit>().state;
    final progress = context.watch<ProgressCubit>().state;

    if (words.words.isEmpty) {
      return Center(
        child: EmptyState(
          icon: Icons.bolt_rounded,
          title: 'Your daily quiz starts here',
          message: 'Add a few words first. Every day Learno quizzes you on '
              'them with real-life sentences — to fill in, write and say.',
          action: FilledButton.icon(
            onPressed: onAddWords,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add your first word'),
          ),
        ),
      );
    }

    final due = words.dueCount;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: [
        _HeroCard(due: due, total: words.words.length, progress: progress),
        const SizedBox(height: 20),
        Text('Every quiz mixes', style: context.text.titleMedium),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.6,
          children: [
            for (final kind in QuizBuilder.rotation) _KindTile(kind: kind),
          ],
        ),
        const SizedBox(height: 20),
        const _ReminderCard(),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.due, required this.total, required this.progress});

  final int due;
  final int total;
  final ProgressStats progress;

  @override
  Widget build(BuildContext context) {
    final size = context.select<SettingsCubit, int>((c) => c.state.quizSize);
    final quizCount = due.clamp(0, size);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _StreakBadge(streak: progress.streak),
                const Spacer(),
                if (progress.bestStreak > 1)
                  Text('Best: ${progress.bestStreak} days',
                      style: context.text.labelMedium
                          ?.copyWith(color: context.colors.muted)),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              due == 0
                  ? (progress.doneToday ? 'Done for today!' : 'All caught up')
                  : '$due ${due == 1 ? 'word is' : 'words are'} ready for review',
              style: context.text.headlineSmall,
            ),
            const SizedBox(height: 6),
            Text(
              due == 0
                  ? 'Words come back right before you\'d forget them. '
                      'You can still practise now.'
                  : 'About ${(quizCount * 0.6).ceil().clamp(1, 10)} minutes · '
                      '$quizCount questions',
              style: context.text.bodyMedium?.copyWith(color: context.colors.muted),
            ),
            const SizedBox(height: 18),
            if (due > 0)
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: () => context.read<QuizCubit>().start(),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Start today\'s quiz'),
              )
            else
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: () => context.read<QuizCubit>().start(anyWords: true),
                icon: const Icon(Icons.replay_rounded),
                label: const Text('Practise anyway'),
              ),
          ],
        ),
      ),
    );
  }
}

class _StreakBadge extends StatelessWidget {
  const _StreakBadge({required this.streak});

  final int streak;

  @override
  Widget build(BuildContext context) {
    final on = streak > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: on ? context.scheme.primaryContainer : context.scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.local_fire_department_rounded,
              size: 18, color: on ? context.scheme.primary : context.colors.muted),
          const SizedBox(width: 4),
          Text(
            on ? '$streak-day streak' : 'Start a streak today',
            style: context.text.labelLarge?.copyWith(
                color: on ? context.scheme.onPrimaryContainer : context.colors.muted),
          ),
        ],
      ),
    );
  }
}

class _KindTile extends StatelessWidget {
  const _KindTile({required this.kind});

  final QuizKind kind;

  @override
  Widget build(BuildContext context) {
    final (icon, label) = QuestionLabel.info(kind);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: context.scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.colors.cardBorder),
      ),
      child: Row(
        children: [
          Icon(icon, color: context.scheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(label,
                maxLines: 2,
                style: context.text.labelLarge),
          ),
        ],
      ),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, AppSettings>(
      builder: (context, s) {
        final time = TimeOfDay(hour: s.reminderHour, minute: s.reminderMinute);
        return Card(
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: const EdgeInsets.fromLTRB(20, 6, 12, 0),
                secondary: Icon(Icons.notifications_active_outlined,
                    color: context.scheme.primary),
                title: const Text('Remind me every day'),
                subtitle: Text(s.reminderOn
                    ? 'At ${time.format(context)}'
                    : 'A gentle nudge so you never forget your words'),
                value: s.reminderOn,
                onChanged: (on) async {
                  final ok = await context.read<SettingsCubit>().setReminder(on);
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text(
                            'Notifications are off for Learno. Turn them on in your phone\'s Settings.')));
                  }
                },
              ),
              if (s.reminderOn)
                ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(72, 0, 20, 6),
                  title: const Text('Change time'),
                  trailing: Text(time.format(context),
                      style: context.text.titleMedium
                          ?.copyWith(color: context.scheme.primary)),
                  onTap: () async {
                    final picked =
                        await showTimePicker(context: context, initialTime: time);
                    if (picked != null && context.mounted) {
                      await context
                          .read<SettingsCubit>()
                          .setReminderTime(picked.hour, picked.minute);
                    }
                  },
                )
              else
                const SizedBox(height: 6),
            ],
          ),
        );
      },
    );
  }
}

class _Preparing extends StatelessWidget {
  const _Preparing();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 20),
          Text('Writing today\'s real-life questions…',
              style: context.text.titleMedium),
          const SizedBox(height: 4),
          Text('Fresh sentences every day',
              style: context.text.bodyMedium?.copyWith(color: context.colors.muted)),
        ],
      ),
    );
  }
}

class _Running extends StatelessWidget {
  const _Running({required this.state});

  final QuizRunning state;

  @override
  Widget build(BuildContext context) {
    final q = state.current;
    final answer = state.currentAnswer;
    final total = state.questions.length;
    final done = state.answers.length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: done / total,
                    minHeight: 8,
                    backgroundColor: context.scheme.surfaceContainerHigh,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text('${state.index + 1} / $total', style: context.text.labelLarge),
            ],
          ),
        ),
        if (state.offlineNote != null)
          Container(
            margin: const EdgeInsets.fromLTRB(20, 4, 20, 4),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.colors.warningSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.wifi_off_rounded, size: 18, color: context.colors.warning),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(state.offlineNote!, style: context.text.bodySmall)),
              ],
            ),
          ),
        Expanded(
          child: ListView(
            key: ValueKey(state.index),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              if (q.isChoice)
                ChoiceQuestionView(question: q, answer: answer)
              else
                SentenceQuestionView(
                  question: q,
                  answer: answer,
                  checking: state.checking,
                ),
            ],
          ),
        ),
        if (answer != null)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                onPressed: () => context.read<QuizCubit>().next(),
                child: Text(state.isLast ? 'See my results' : 'Next'),
              ),
            ),
          ),
      ],
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({required this.state});

  final QuizFinished state;

  @override
  Widget build(BuildContext context) {
    final total = state.questions.length;
    final correct = state.correct;
    final ratio = total == 0 ? 0.0 : correct / total;
    final words = context.watch<WordsCubit>().state;

    final headline = ratio >= 0.85
        ? 'Brilliant work!'
        : ratio >= 0.5
            ? 'Good progress!'
            : 'Every mistake is a step';

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Center(
          child: SizedBox(
            width: 140,
            height: 140,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: ratio,
                  strokeWidth: 12,
                  strokeCap: StrokeCap.round,
                  backgroundColor: context.scheme.surfaceContainerHigh,
                ),
                Center(
                  child: Text('$correct/$total',
                      style: context.text.headlineMedium),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(headline, textAlign: TextAlign.center, style: context.text.headlineSmall),
        const SizedBox(height: 6),
        Text(
          state.streak > 1
              ? '${state.streak}-day streak — keep it going tomorrow.'
              : 'Day 1 of your streak — come back tomorrow for day 2.',
          textAlign: TextAlign.center,
          style: context.text.bodyLarge?.copyWith(color: context.colors.muted),
        ),
        const SizedBox(height: 24),
        Card(
          child: Column(
            children: [
              for (var i = 0; i < total; i++) ...[
                if (i > 0) const Divider(indent: 16, endIndent: 16),
                Builder(builder: (context) {
                  final q = state.questions[i];
                  final a = state.answers[i];
                  final ok = a?.correct ?? false;
                  final latest = words.byText(q.word.text) ?? q.word;
                  return ListTile(
                    leading: Icon(
                      ok ? Icons.check_circle_rounded : Icons.replay_circle_filled_rounded,
                      color: ok ? context.colors.success : context.colors.warning,
                    ),
                    title: Text(q.word.text, style: context.text.titleMedium),
                    subtitle: Text(QuestionLabel.info(q.kind).$2),
                    trailing: Text(
                      StatusPill.nextReviewLabel(latest.review, words.now),
                      style: context.text.labelMedium?.copyWith(color: context.colors.muted),
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: () => context.read<QuizCubit>().quit(),
          child: const Text('Done'),
        ),
      ],
    );
  }
}
