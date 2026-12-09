import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/ai_model.dart';
import '../cubit/ai_models_cubit.dart';

/// Settings → AI models: choose the model, test models, auto-switch,
/// use your own key, and add more models from Google's list.
class AiModelsPage extends StatelessWidget {
  const AiModelsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AI models')),
      body: BlocBuilder<AiModelsCubit, AiModelsState>(
        builder: (context, state) {
          final cubit = context.read<AiModelsCubit>();
          return RefreshIndicator(
            onRefresh: () async => cubit.refresh(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
              children: [
                Text(
                  'Learno uses Google\'s Gemini models. Each one has its own '
                  'free daily limit, so when one runs out you can switch to '
                  'another and keep going.',
                  style: context.text.bodyMedium
                      ?.copyWith(color: context.colors.muted),
                ),
                const SizedBox(height: 16),
                Card(
                  child: SwitchListTile(
                    secondary: Icon(Icons.swap_horiz_rounded,
                        color: context.scheme.primary),
                    title: const Text('Switch automatically'),
                    subtitle: const Text(
                        'When a model hits its limit or is busy, use the next one'),
                    value: state.autoSwitch,
                    onChanged: cubit.setAutoSwitch,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                        child: Text('Models', style: context.text.titleMedium)),
                    TextButton.icon(
                      onPressed: () async {
                        for (final m in state.models) {
                          if (!context.mounted) return;
                          await cubit.test(m.id);
                        }
                      },
                      icon: const Icon(Icons.network_check_rounded, size: 18),
                      label: const Text('Test all'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < state.models.length; i++) ...[
                        if (i > 0) const Divider(indent: 16, endIndent: 16),
                        _ModelTile(model: state.models[i], state: state),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => _showGoogleModels(context),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add more models from Google'),
                ),
                const SizedBox(height: 24),
                Text('API key', style: context.text.titleMedium),
                const SizedBox(height: 6),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: Icon(Icons.key_rounded,
                            color: context.scheme.primary),
                        title: Text(state.usingCustomKey
                            ? 'Using your own key'
                            : state.hasKey
                                ? 'Using Learno\'s built-in key'
                                : 'No key yet'),
                        subtitle: const Text(
                            'All models share one key\'s free limits. A second '
                            'key (from another Google account) doubles them.'),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.tonal(
                              style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 44)),
                              onPressed: () => _editKey(context),
                              child: Text(state.usingCustomKey
                                  ? 'Change key'
                                  : 'Use a different key'),
                            ),
                            if (state.usingCustomKey)
                              TextButton(
                                onPressed: () => cubit.setCustomKey(''),
                                child: const Text('Back to built-in key'),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _editKey(BuildContext context) async {
    final controller = TextEditingController();
    final key = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Google AI key'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
                'Create a free key at aistudio.google.com → Get API key, then paste it here.'),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              autocorrect: false,
              enableSuggestions: false,
              obscureText: true,
              decoration: const InputDecoration(hintText: 'Paste your key'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(c, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (key == null || key.isEmpty || !context.mounted) return;
    final cubit = context.read<AiModelsCubit>();
    await cubit.setCustomKey(key);
    final check = await cubit.test(cubit.state.activeId);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(check.ok
          ? 'Key saved and working.'
          : 'Key saved, but the test failed: ${check.error}'),
    ));
  }

  Future<void> _showGoogleModels(BuildContext context) async {
    final cubit = context.read<AiModelsCubit>();
    if (cubit.state.googleModels == null) cubit.loadGoogleModels();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: const _GoogleModelsSheet(),
      ),
    );
  }
}

class _ModelTile extends StatelessWidget {
  const _ModelTile({required this.model, required this.state});

  final AiModel model;
  final AiModelsState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<AiModelsCubit>();
    final selected = model.id == state.activeId;
    final cooldown = state.cooldownFor(model.id);
    final check = state.checks[model.id];
    final testing = state.testing.contains(model.id);

    final (status, color) = testing
        ? ('Testing…', context.colors.muted)
        : cooldown != null
            ? (cooldown.label(state.now), context.colors.warning)
            : check != null && check.ok
                ? ('Working · ${(check.latency!.inMilliseconds / 1000).toStringAsFixed(1)}s',
                    context.colors.success)
                : check != null
                    ? (check.error!, context.colors.danger)
                    : (model.note, context.colors.muted);

    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
      leading: Icon(
        selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
        color: selected ? context.scheme.primary : context.colors.muted,
      ),
      title: Text(model.name,
          style: TextStyle(fontWeight: selected ? FontWeight.w800 : FontWeight.w600)),
      subtitle: Text(status,
          maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: color)),
      onTap: () => cubit.select(model.id),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          testing
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.5)),
                )
              : IconButton(
                  tooltip: 'Test',
                  icon: const Icon(Icons.play_circle_outline_rounded),
                  onPressed: () => cubit.test(model.id),
                ),
          if (model.custom)
            IconButton(
              tooltip: 'Remove',
              icon: const Icon(Icons.remove_circle_outline_rounded),
              onPressed: () => cubit.removeModel(model.id),
            ),
        ],
      ),
    );
  }
}

class _GoogleModelsSheet extends StatelessWidget {
  const _GoogleModelsSheet();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AiModelsCubit, AiModelsState>(
      builder: (context, state) {
        final have = state.models.map((m) => m.id).toSet();
        final list = state.googleModels ?? const <AiModel>[];
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.7,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
                  child: Text('Models on your key', style: context.text.titleLarge),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                  child: Text(
                    'Text models Google offers this key. Added models join the '
                    'menu and the automatic switching.',
                    style: context.text.bodyMedium
                        ?.copyWith(color: context.colors.muted),
                  ),
                ),
                Expanded(
                  child: state.loadingGoogleModels
                      ? const Center(child: CircularProgressIndicator())
                      : state.googleModelsError != null
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(state.googleModelsError!,
                                        textAlign: TextAlign.center),
                                    const SizedBox(height: 12),
                                    FilledButton.tonal(
                                      onPressed: () => context
                                          .read<AiModelsCubit>()
                                          .loadGoogleModels(),
                                      child: const Text('Try again'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView(
                              children: [
                                for (final m in list)
                                  ListTile(
                                    contentPadding:
                                        const EdgeInsets.symmetric(horizontal: 24),
                                    title: Text(m.name),
                                    subtitle: Text(m.id),
                                    trailing: have.contains(m.id)
                                        ? Icon(Icons.check_rounded,
                                            color: context.colors.success)
                                        : IconButton(
                                            tooltip: 'Add',
                                            icon: const Icon(Icons.add_circle_outline_rounded),
                                            onPressed: () => context
                                                .read<AiModelsCubit>()
                                                .addModel(m),
                                          ),
                                  ),
                              ],
                            ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
