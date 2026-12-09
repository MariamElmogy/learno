import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../conversation/domain/scenario.dart';
import '../../../conversation/presentation/pages/chat_page.dart';
import '../cubit/words_cubit.dart';
import '../widgets/word_card.dart';
import 'words_page.dart';

class WordDetailPage extends StatelessWidget {
  const WordDetailPage({super.key, required this.wordId});

  final String wordId;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WordsCubit, WordsState>(
      builder: (context, state) {
        final word = state.words.where((w) => w.id == wordId).firstOrNull;
        if (word == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('This word was removed.')),
          );
        }
        final r = word.review;
        final answered = r.timesCorrect + r.timesWrong;

        return Scaffold(
          appBar: AppBar(
            actions: [
              IconButton(
                tooltip: 'Remove word',
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: Text('Remove “${word.text}”?'),
                      content: const Text(
                          'It will leave your words and your daily quiz.'),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(c, false),
                            child: const Text('Cancel')),
                        FilledButton(
                            onPressed: () => Navigator.pop(c, true),
                            child: const Text('Remove')),
                      ],
                    ),
                  );
                  if (ok == true && context.mounted) {
                    Navigator.of(context).pop();
                    await context.read<WordsCubit>().delete(word.id);
                  }
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            children: [
              WordCard(info: word.info),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                              child: Text('Your progress',
                                  style: context.text.titleMedium)),
                          StatusPill(review: r, now: state.now),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _Line('Added', DateFormat.yMMMd().format(word.addedAt)),
                      _Line('Next review',
                          StatusPill.nextReviewLabel(r, state.now)),
                      _Line(
                          'Quiz answers',
                          answered == 0
                              ? 'Not quizzed yet'
                              : '${r.timesCorrect} right · ${r.timesWrong} to practise'),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 46)),
                            icon: const Icon(Icons.forum_outlined),
                            label: const Text('Use it in a conversation'),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ChatPage(
                                  scenario: Scenario.byId(Scenario.freeChatId),
                                  focusWord: word.text,
                                ),
                              ),
                            ),
                          ),
                          if (!r.isDue(state.now))
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 46)),
                              icon: const Icon(Icons.replay_rounded),
                              label: const Text('Quiz me today'),
                              onPressed: () => context
                                  .read<WordsCubit>()
                                  .practiseAgain(word),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            SizedBox(
              width: 110,
              child: Text(label,
                  style: context.text.bodyMedium
                      ?.copyWith(color: context.colors.muted)),
            ),
            Expanded(child: Text(value, style: context.text.bodyMedium)),
          ],
        ),
      );
}
