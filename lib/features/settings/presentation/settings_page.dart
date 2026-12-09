import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/config/app_config.dart';
import '../../../core/di/injection.dart';
import '../../../core/services/tts_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../ai/presentation/cubit/ai_models_cubit.dart';
import '../../ai/presentation/pages/ai_models_page.dart';
import '../domain/accent.dart';
import '../domain/app_settings.dart';
import 'settings_cubit.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final ai = context.watch<AiModelsCubit>().state;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: BlocBuilder<SettingsCubit, AppSettings>(
        builder: (context, s) {
          final cubit = context.read<SettingsCubit>();
          final time = TimeOfDay(hour: s.reminderHour, minute: s.reminderMinute);
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
            children: [
              const _Header('AI'),
              _Group(children: [
                ListTile(
                  leading: Icon(Icons.auto_awesome_rounded,
                      color: context.scheme.primary),
                  title: const Text('AI model'),
                  subtitle: Text(
                    '${ai.active.name}${ai.autoSwitch ? ' · switches automatically' : ''}',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AiModelsPage())),
                ),
              ]),
              const _Header('Voice'),
              _Group(children: [
                _NaturalVoiceTile(settings: s),
                const Divider(indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.record_voice_over_outlined),
                  title: const Text('Accent'),
                  subtitle: const Text('For listening and speech recognition'),
                  trailing: SegmentedButton<Accent>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: Accent.us, label: Text('US')),
                      ButtonSegment(value: Accent.uk, label: Text('UK')),
                    ],
                    selected: {s.accent},
                    onSelectionChanged: (v) => cubit.setAccent(v.first),
                  ),
                ),
                const Divider(indent: 16, endIndent: 16),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Row(
                    children: [
                      const Icon(Icons.speed_rounded),
                      const SizedBox(width: 16),
                      Expanded(
                          child: Text('Speaking speed',
                              style: context.text.bodyLarge)),
                      TextButton(
                        onPressed: () => sl<TtsService>()
                            .speak('This is how Learno sounds at this speed.'),
                        child: const Text('Preview'),
                      ),
                    ],
                  ),
                ),
                Slider(
                  value: s.speechRate,
                  min: 0.3,
                  max: 0.65,
                  divisions: 7,
                  label: s.speechRate <= 0.4
                      ? 'Slow'
                      : s.speechRate >= 0.55
                          ? 'Fast'
                          : 'Natural',
                  onChanged: cubit.setSpeechRate,
                ),
                const Divider(indent: 16, endIndent: 16),
                SwitchListTile(
                  secondary: const Icon(Icons.volume_up_outlined),
                  title: const Text('Read conversation replies aloud'),
                  value: s.autoSpeak,
                  onChanged: cubit.setAutoSpeak,
                ),
              ]),
              _DeviceVoiceTip(accent: s.accent),
              const _Header('Daily quiz'),
              _Group(children: [
                ListTile(
                  leading: const Icon(Icons.format_list_numbered_rounded),
                  title: const Text('Words per quiz'),
                  trailing: SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: [
                      for (final n in AppSettings.quizSizes)
                        ButtonSegment(value: n, label: Text('$n')),
                    ],
                    selected: {s.quizSize},
                    onSelectionChanged: (v) => cubit.setQuizSize(v.first),
                  ),
                ),
                const Divider(indent: 16, endIndent: 16),
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_active_outlined),
                  title: const Text('Daily reminder'),
                  subtitle: Text(s.reminderOn
                      ? 'Every day at ${time.format(context)}'
                      : 'Off'),
                  value: s.reminderOn,
                  onChanged: (on) async {
                    final ok = await cubit.setReminder(on);
                    if (!ok && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text(
                              'Notifications are off for Learno. Turn them on in your phone\'s Settings.')));
                    }
                  },
                ),
                if (s.reminderOn)
                  ListTile(
                    leading: const Icon(Icons.schedule_rounded),
                    title: const Text('Reminder time'),
                    trailing: Text(time.format(context),
                        style: context.text.titleMedium
                            ?.copyWith(color: context.scheme.primary)),
                    onTap: () async {
                      final picked =
                          await showTimePicker(context: context, initialTime: time);
                      if (picked != null) {
                        await cubit.setReminderTime(picked.hour, picked.minute);
                      }
                    },
                  ),
              ]),
              const _Header('Words'),
              _Group(children: [
                SwitchListTile(
                  secondary: const Icon(Icons.translate_rounded),
                  title: const Text('Show ${AppConfig.nativeLanguage} translation'),
                  subtitle: const Text('A short hint under each meaning'),
                  value: s.showTranslation,
                  onChanged: cubit.setShowTranslation,
                ),
              ]),
              const SizedBox(height: 24),
              Center(
                child: Text('${AppConfig.appName} 1.0',
                    style: context.text.bodySmall
                        ?.copyWith(color: context.colors.muted)),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The natural AI voice switch, with what it's doing right now.
class _NaturalVoiceTile extends StatelessWidget {
  const _NaturalVoiceTile({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final tts = sl<TtsService>();
    final resetsAt = tts.naturalVoiceResetsAt;
    final on = settings.naturalVoice;
    final String subtitle;
    if (!on) {
      subtitle = 'Off · using the phone\'s built-in voice';
    } else if (resetsAt != null) {
      final time = TimeOfDay.fromDateTime(resetsAt).format(context);
      subtitle = 'Free voice requests used up until $time. Words you\'ve '
          'already heard still sound natural; new ones use the phone\'s voice.';
    } else {
      subtitle = 'A real ${settings.accent.label} speaker from Google AI. Each '
          'word downloads once, then plays instantly, even offline.';
    }
    return SwitchListTile(
      secondary: Icon(Icons.graphic_eq_rounded,
          color: on ? context.scheme.primary : null),
      title: const Text('Natural AI voice'),
      subtitle: Text(subtitle,
          style: resetsAt != null && on
              ? TextStyle(color: context.colors.warning)
              : null),
      value: on,
      onChanged: tts.hasNaturalVoice
          ? context.read<SettingsCubit>().setNaturalVoice
          : null,
    );
  }
}

/// Suggests downloading a high-quality phone voice when there isn't one, so
/// speech still sounds human when the AI voice isn't available.
class _DeviceVoiceTip extends StatelessWidget {
  const _DeviceVoiceTip({required this.accent});

  final Accent accent;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: sl<TtsService>().hasNaturalDeviceVoice(accent),
      builder: (context, snap) {
        if (snap.data != false) return const SizedBox.shrink();
        final where = Theme.of(context).platform == TargetPlatform.iOS
            ? 'In iPhone Settings, search "Voices", open English, and download '
                'a ${accent.label} voice marked Enhanced or Premium.'
            : 'In phone Settings, search "Text-to-speech", open Google\'s '
                'settings → Install voice data → English (${accent == Accent.uk ? 'United Kingdom' : 'United States'}).';
        return Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lightbulb_outline_rounded,
                  size: 18, color: context.colors.muted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'For a more natural phone voice (used offline or when the AI '
                  'voice is off): $where',
                  style: context.text.bodySmall
                      ?.copyWith(color: context.colors.muted),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
        child: Text(text.toUpperCase(),
            style: context.text.labelMedium?.copyWith(
                letterSpacing: 1.2,
                color: context.colors.muted,
                fontWeight: FontWeight.w800)),
      );
}

class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: Column(children: children),
      );
}
