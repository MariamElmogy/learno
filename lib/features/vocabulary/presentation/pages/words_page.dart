import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../domain/word.dart';
import '../cubit/words_cubit.dart';
import 'word_detail_page.dart';

enum _Filter { all, due, learning, mastered }

/// The learner's collection, with search and filters.
class WordsPage extends StatefulWidget {
  const WordsPage({super.key});

  @override
  State<WordsPage> createState() => _WordsPageState();
}

class _WordsPageState extends State<WordsPage> {
  _Filter _filter = _Filter.all;
  String _query = '';

  List<Word> _visible(WordsState s) {
    final q = _query.trim().toLowerCase();
    return s.words.where((w) {
      final matchesFilter = switch (_filter) {
        _Filter.all => true,
        _Filter.due => w.review.isDue(s.now),
        _Filter.learning => !w.review.mastered,
        _Filter.mastered => w.review.mastered,
      };
      if (!matchesFilter) return false;
      if (q.isEmpty) return true;
      return w.text.toLowerCase().contains(q) ||
          w.info.meaning.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My words')),
      body: BlocBuilder<WordsCubit, WordsState>(
        builder: (context, state) {
          if (state.words.isEmpty) {
            return const Center(
              child: EmptyState(
                icon: Icons.bookmarks_outlined,
                title: 'Your words will live here',
                message: 'Look up a word on the Learn tab and tap “Add to my '
                    'words”. Learno will bring it back in your daily quiz.',
              ),
            );
          }
          final visible = _visible(state);
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            children: [
              TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(
                  hintText: 'Search your words',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final f in _Filter.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(switch (f) {
                            _Filter.all => 'All ${state.words.length}',
                            _Filter.due => 'Due today ${state.dueCount}',
                            _Filter.learning => 'Learning ${state.learningCount}',
                            _Filter.mastered => 'Mastered ${state.masteredCount}',
                          }),
                          selected: _filter == f,
                          onSelected: (_) => setState(() => _filter = f),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 40),
                  child: Text('Nothing here yet.',
                      textAlign: TextAlign.center,
                      style: context.text.bodyLarge
                          ?.copyWith(color: context.colors.muted)),
                )
              else
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < visible.length; i++) ...[
                        if (i > 0) const Divider(indent: 16, endIndent: 16),
                        _WordTile(word: visible[i], now: state.now),
                      ],
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _WordTile extends StatelessWidget {
  const _WordTile({required this.word, required this.now});

  final Word word;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey(word.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: context.colors.danger,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      onDismissed: (_) {
        final cubit = context.read<WordsCubit>();
        cubit.delete(word.id);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text('Removed “${word.text}”.'),
            action: SnackBarAction(
                label: 'Undo', onPressed: () => cubit.restore(word)),
          ));
      },
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
        title: Text(word.text, style: context.text.titleMedium),
        subtitle: Text(word.info.meaning,
            maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: StatusPill(review: word.review, now: now),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => WordDetailPage(wordId: word.id))),
      ),
    );
  }
}

/// "Due today" / "In 3 days" / "Mastered".
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.review, required this.now});

  final ReviewState review;
  final DateTime now;

  static String nextReviewLabel(ReviewState r, DateTime now) {
    if (r.isDue(now)) return 'Due today';
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(r.dueAt.year, r.dueAt.month, r.dueAt.day);
    final days = due.difference(today).inDays;
    if (days <= 1) return 'Tomorrow';
    if (days < 7) return 'In $days days';
    final weeks = (days / 7).round();
    if (days < 60) return weeks == 1 ? 'In a week' : 'In $weeks weeks';
    return 'In ${(days / 30).round()} months';
  }

  @override
  Widget build(BuildContext context) {
    final (bg, fg, label) = review.mastered && !review.isDue(now)
        ? (context.colors.successSoft, context.colors.success, 'Mastered')
        : review.isDue(now)
            ? (context.scheme.primaryContainer, context.scheme.primary, 'Due today')
            : (context.scheme.surfaceContainer, context.colors.muted,
                nextReviewLabel(review, now));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Text(label,
          style: context.text.labelSmall
              ?.copyWith(color: fg, fontWeight: FontWeight.w800)),
    );
  }
}
