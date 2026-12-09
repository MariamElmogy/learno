import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../ai/presentation/widgets/ai_error_card.dart';
import '../../../ai/presentation/widgets/model_menu_button.dart';
import '../../../progress/data/progress_repository.dart';
import '../../../progress/progress_cubit.dart';
import '../../../settings/presentation/settings_page.dart';
import '../../domain/word.dart';
import '../cubit/lookup_cubit.dart';
import '../cubit/words_cubit.dart';
import '../widgets/word_card.dart';
import 'word_detail_page.dart';

/// Home: today's quiz, look up a new word, recent words.
class LearnPage extends StatelessWidget {
  const LearnPage({super.key, required this.onOpenQuiz, required this.onOpenWords});

  final VoidCallback onOpenQuiz;
  final VoidCallback onOpenWords;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<LookupCubit>(),
      child: _LearnView(onOpenQuiz: onOpenQuiz, onOpenWords: onOpenWords),
    );
  }
}

class _LearnView extends StatefulWidget {
  const _LearnView({required this.onOpenQuiz, required this.onOpenWords});

  final VoidCallback onOpenQuiz;
  final VoidCallback onOpenWords;

  @override
  State<_LearnView> createState() => _LearnViewState();
}

class _LearnViewState extends State<_LearnView> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _lookup([String? text]) {
    final query = (text ?? _controller.text).trim();
    if (query.isEmpty) return;
    if (text != null) _controller.text = text;
    _focus.unfocus();
    context.read<LookupCubit>().lookup(query);
    if (_scroll.hasClients) {
      _scroll.animateTo(0,
          duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  void _clear() {
    _controller.clear();
    context.read<LookupCubit>().clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const _Logo(),
        actions: [
          const ModelMenuButton(),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsPage())),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: GestureDetector(
        onTap: () => _focus.unfocus(),
        behavior: HitTestBehavior.translucent,
        child: ListView(
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            Text(_greeting(), style: context.text.headlineSmall),
            const SizedBox(height: 4),
            Text('Met a new word today? Look it up and keep it.',
                style:
                    context.text.bodyLarge?.copyWith(color: context.colors.muted)),
            const SizedBox(height: 16),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _controller,
              builder: (context, value, _) => TextField(
                controller: _controller,
                focusNode: _focus,
                textInputAction: TextInputAction.search,
                textCapitalization: TextCapitalization.none,
                autocorrect: true,
                onSubmitted: (_) => _lookup(),
                style: context.text.titleMedium,
                decoration: InputDecoration(
                  hintText: 'Type a word or phrase…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: value.text.isEmpty
                      ? null
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Clear',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: _clear,
                            ),
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: IconButton.filled(
                                tooltip: 'Look up',
                                icon: const Icon(Icons.arrow_forward_rounded),
                                onPressed: _lookup,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            BlocBuilder<LookupCubit, LookupState>(
              builder: (context, state) => AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: KeyedSubtree(
                  key: ValueKey(state.runtimeType),
                  child: switch (state) {
                    LookupIdle() => _HomeContent(
                        onOpenQuiz: widget.onOpenQuiz,
                        onOpenWords: widget.onOpenWords,
                        onLookup: _lookup,
                      ),
                    LookupLoading(:final query) => _Loading(query: query),
                    LookupShowing(:final info, :final correctedFrom) =>
                      WordCard(
                        info: info,
                        correctedFrom: correctedFrom,
                        onLookup: _lookup,
                        footer: _SaveButton(info: info, onDone: _clear),
                      ),
                    LookupMissing(:final query, :final suggestions) =>
                      _NotFound(
                          query: query,
                          suggestions: suggestions,
                          onLookup: _lookup),
                    LookupError(:final query, :final failure) => AiErrorCard(
                        message: failure.message,
                        onRetry: () => _lookup(query),
                      ),
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 18) return 'Good afternoon';
    return 'Good evening';
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: context.scheme.primary,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text('L',
              style: context.text.titleMedium?.copyWith(
                  color: context.scheme.onPrimary, fontWeight: FontWeight.w900)),
        ),
        const SizedBox(width: 10),
        const Text('Learno'),
      ],
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.info, required this.onDone});

  final WordInfo info;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final saved = context.select<WordsCubit, Word?>((c) => c.state.byText(info.text));
    if (saved != null) {
      return Row(
        children: [
          Expanded(
            child: FilledButton.tonalIcon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => WordDetailPage(wordId: saved.id))),
              icon: const Icon(Icons.check_circle_rounded),
              label: const Text('In your words'),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(onPressed: onDone, child: const Text('New word')),
        ],
      );
    }
    return SizedBox(
      width: double.infinity,
      child: _addButton(context),
    );
  }

  Widget _addButton(BuildContext context) {
    return FilledButton.icon(
      onPressed: () async {
        await context.read<WordsCubit>().add(info);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text('“${info.text}” is in your words. It\'s in today\'s quiz.'),
            duration: const Duration(seconds: 3),
          ));
      },
      icon: const Icon(Icons.add_rounded),
      label: const Text('Add to my words'),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Row(
          children: [
            const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 3)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Looking up “$query”…', style: context.text.titleMedium),
                  const SizedBox(height: 2),
                  Text('Finding real-life examples',
                      style: context.text.bodySmall
                          ?.copyWith(color: context.colors.muted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotFound extends StatelessWidget {
  const _NotFound({
    required this.query,
    required this.suggestions,
    required this.onLookup,
  });

  final String query;
  final List<String> suggestions;
  final ValueChanged<String> onLookup;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Hmm, “$query” doesn\'t look like English',
                style: context.text.titleMedium),
            const SizedBox(height: 6),
            Text(
              suggestions.isEmpty
                  ? 'Check the spelling and try again.'
                  : 'Did you mean one of these?',
              style: context.text.bodyMedium?.copyWith(color: context.colors.muted),
            ),
            if (suggestions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in suggestions)
                    ActionChip(label: Text(s), onPressed: () => onLookup(s)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// What the Learn tab shows before a search.
class _HomeContent extends StatelessWidget {
  const _HomeContent({
    required this.onOpenQuiz,
    required this.onOpenWords,
    required this.onLookup,
  });

  final VoidCallback onOpenQuiz;
  final VoidCallback onOpenWords;
  final ValueChanged<String> onLookup;

  static const _starters = ['figure out', 'cozy', 'exhausted', 'by the way', 'awkward'];

  @override
  Widget build(BuildContext context) {
    final words = context.watch<WordsCubit>().state;
    final progress = context.watch<ProgressCubit>().state;
    final recent = words.words.take(5).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (words.words.isNotEmpty) ...[
          _TodayCard(words: words, progress: progress, onOpenQuiz: onOpenQuiz),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                  child: Text('Recently added', style: context.text.titleMedium)),
              TextButton(onPressed: onOpenWords, child: const Text('See all')),
            ],
          ),
          const SizedBox(height: 4),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < recent.length; i++) ...[
                  if (i > 0) const Divider(indent: 16, endIndent: 16),
                  ListTile(
                    title: Text(recent[i].text,
                        style: context.text.titleMedium),
                    subtitle: Text(recent[i].info.meaning,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => WordDetailPage(wordId: recent[i].id))),
                  ),
                ],
              ],
            ),
          ),
        ] else ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('How Learno works', style: context.text.titleMedium),
                  const SizedBox(height: 12),
                  const _Step(
                      icon: Icons.search_rounded,
                      text: 'Look up a word you heard or read today.'),
                  const _Step(
                      icon: Icons.bookmark_add_outlined,
                      text: 'Add it to your words — with real-life examples.'),
                  const _Step(
                      icon: Icons.bolt_rounded,
                      text: 'A short daily quiz brings it back right before you forget.'),
                  const _Step(
                      icon: Icons.forum_outlined,
                      text: 'Use it out loud in everyday conversations.'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text('Try one of these', style: context.text.titleMedium),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in _starters)
                ActionChip(label: Text(s), onPressed: () => onLookup(s)),
            ],
          ),
        ],
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Icon(icon, size: 20, color: context.scheme.primary),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: context.text.bodyMedium)),
          ],
        ),
      );
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.words,
    required this.progress,
    required this.onOpenQuiz,
  });

  final WordsState words;
  final ProgressStats progress;
  final VoidCallback onOpenQuiz;

  @override
  Widget build(BuildContext context) {
    final due = words.dueCount;
    final done = progress.doneToday && due == 0;
    final title = done
        ? 'Today\'s quiz is done'
        : due == 0
            ? 'You\'re all caught up'
            : due == 1
                ? '1 word to review today'
                : '$due words to review today';
    final subtitle = done
        ? 'Nice work. New words you add will show up tomorrow.'
        : due == 0
            ? 'Add a new word, or practise anyway.'
            : 'Fill gaps, write and say real-life sentences.';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.scheme.primary,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.local_fire_department_rounded,
                  color: context.scheme.onPrimary),
              const SizedBox(width: 6),
              Text(
                switch (progress.streak) {
                  0 => 'Start a streak today',
                  1 => '1-day streak',
                  final n => '$n-day streak',
                },
                style: context.text.labelLarge
                    ?.copyWith(color: context.scheme.onPrimary),
              ),
              const Spacer(),
              Text('${words.words.length} words · ${words.masteredCount} mastered',
                  style: context.text.labelMedium?.copyWith(
                      color: context.scheme.onPrimary.withValues(alpha: 0.85))),
            ],
          ),
          const SizedBox(height: 14),
          Text(title,
              style: context.text.headlineSmall
                  ?.copyWith(color: context.scheme.onPrimary)),
          const SizedBox(height: 4),
          Text(subtitle,
              style: context.text.bodyMedium?.copyWith(
                  color: context.scheme.onPrimary.withValues(alpha: 0.9))),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.scheme.onPrimary,
              foregroundColor: context.scheme.primary,
              minimumSize: const Size(0, 46),
            ),
            onPressed: onOpenQuiz,
            child: Text(due > 0 ? 'Start today\'s quiz' : 'Open quiz'),
          ),
        ],
      ),
    );
  }
}
