import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/util/word_forms.dart';
import '../../../../core/widgets/speak_button.dart';
import '../../../settings/presentation/settings_cubit.dart';
import '../../domain/word.dart';

/// Everything about a word: meaning, real-life examples, how to use it.
class WordCard extends StatelessWidget {
  const WordCard({
    super.key,
    required this.info,
    this.footer,
    this.onLookup,
    this.correctedFrom,
  });

  final WordInfo info;
  final Widget? footer;

  /// Tap a synonym to look it up.
  final ValueChanged<String>? onLookup;
  final String? correctedFrom;

  @override
  Widget build(BuildContext context) {
    final showTranslation =
        context.select<SettingsCubit, bool>((c) => c.state.showTranslation);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 12, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (correctedFrom != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6, right: 8),
                child: Text('Showing results for “${info.text}” (you typed “$correctedFrom”)',
                    style: context.text.bodySmall
                        ?.copyWith(color: context.colors.muted)),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(info.text,
                      style: context.text.headlineMedium
                          ?.copyWith(color: context.scheme.onSurface)),
                ),
                SpeakButton(info.text, size: 26, color: context.scheme.primary),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (info.phonetic.isNotEmpty)
                    Text(info.phonetic,
                        style: context.text.bodyMedium
                            ?.copyWith(color: context.colors.muted)),
                  if (info.partOfSpeech.isNotEmpty) _Tag(info.partOfSpeech),
                  if (info.level.isNotEmpty) _Tag(info.level, strong: true),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(info.meaning,
                  style: context.text.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600, height: 1.4)),
            ),
            if (showTranslation && info.translation.isNotEmpty) ...[
              const SizedBox(height: 8),
              Directionality(
                textDirection: TextDirection.rtl,
                child: Text(
                  info.translation,
                  style: context.text.titleMedium?.copyWith(
                      color: context.scheme.secondary, fontWeight: FontWeight.w700),
                ),
              ),
            ],
            if (info.examples.isNotEmpty) ...[
              const SizedBox(height: 20),
              const _SectionLabel('In real life'),
              const SizedBox(height: 4),
              for (final e in info.examples) _ExampleRow(example: e, word: info.text),
            ],
            if (info.usageTip.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.scheme.secondaryContainer.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.lightbulb_outline_rounded,
                        size: 20, color: context.scheme.secondary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(info.usageTip,
                          style: context.text.bodyMedium?.copyWith(
                              color: context.scheme.onSecondaryContainer)),
                    ),
                  ],
                ),
              ),
            ],
            if (info.synonyms.isNotEmpty) ...[
              const SizedBox(height: 16),
              const _SectionLabel('Similar words'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in info.synonyms)
                    ActionChip(
                      label: Text(s),
                      onPressed: onLookup == null ? null : () => onLookup!(s),
                    ),
                ],
              ),
            ],
            if (footer != null) ...[
              const SizedBox(height: 20),
              Padding(padding: const EdgeInsets.only(right: 8), child: footer!),
            ],
          ],
        ),
      ),
    );
  }
}

class _ExampleRow extends StatelessWidget {
  const _ExampleRow({required this.example, required this.word});

  final WordExample example;
  final String word;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (example.situation.isNotEmpty)
                  Text(example.situation.toUpperCase(),
                      style: context.text.labelSmall?.copyWith(
                          letterSpacing: 0.8,
                          color: context.scheme.primary,
                          fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                HighlightedSentence(sentence: example.sentence, word: word),
              ],
            ),
          ),
          SpeakButton(example.sentence),
        ],
      ),
    );
  }
}

/// A sentence with the studied word in bold.
class HighlightedSentence extends StatelessWidget {
  const HighlightedSentence({
    super.key,
    required this.sentence,
    required this.word,
    this.style,
  });

  final String sentence;
  final String word;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final base = style ?? context.text.bodyLarge;
    final match = WordForms.find(sentence, word);
    if (match == null) return Text(sentence, style: base);
    return Text.rich(TextSpan(style: base, children: [
      TextSpan(text: sentence.substring(0, match.start)),
      TextSpan(
        text: sentence.substring(match.start, match.end),
        style: TextStyle(
            fontWeight: FontWeight.w800, color: context.scheme.primary),
      ),
      TextSpan(text: sentence.substring(match.end)),
    ]));
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: context.text.titleSmall?.copyWith(color: context.colors.muted),
      );
}

class _Tag extends StatelessWidget {
  const _Tag(this.label, {this.strong = false});

  final String label;
  final bool strong;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: strong
              ? context.scheme.primaryContainer
              : context.scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(label,
            style: context.text.labelMedium?.copyWith(
                color: strong
                    ? context.scheme.onPrimaryContainer
                    : context.scheme.onSurfaceVariant)),
      );
}
