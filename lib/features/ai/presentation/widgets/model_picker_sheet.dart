import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../cubit/ai_models_cubit.dart';
import '../pages/ai_models_page.dart';

/// Bottom sheet to pick another model, opened from "Switch model" buttons.
/// Resolves to true when the learner picked a model.
Future<bool> showModelPicker(BuildContext context) async {
  final cubit = context.read<AiModelsCubit>()..refresh();
  final picked = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => BlocProvider.value(
      value: cubit,
      child: const _ModelPickerSheet(),
    ),
  );
  return picked ?? false;
}

class _ModelPickerSheet extends StatelessWidget {
  const _ModelPickerSheet();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AiModelsCubit, AiModelsState>(
      builder: (context, state) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.75),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(0, 0, 0, 16),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
                  child: Text('Choose an AI model', style: context.text.titleLarge),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                  child: Text(
                    'Each model has its own free daily limit. If one runs out, '
                    'pick another and keep learning.',
                    style: context.text.bodyMedium
                        ?.copyWith(color: context.colors.muted),
                  ),
                ),
                for (final m in state.models)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                    leading: Icon(
                      m.id == state.activeId
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: m.id == state.activeId
                          ? context.scheme.primary
                          : context.colors.muted,
                    ),
                    title: Text(m.name),
                    subtitle: Text(
                      state.cooldownFor(m.id)?.label(state.now) ?? m.note,
                      style: TextStyle(
                        color: state.cooldownFor(m.id) != null
                            ? context.colors.warning
                            : context.colors.muted,
                      ),
                    ),
                    onTap: () async {
                      await context.read<AiModelsCubit>().select(m.id);
                      if (context.mounted) Navigator.of(context).pop(true);
                    },
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: TextButton.icon(
                    icon: const Icon(Icons.tune_rounded),
                    label: const Text('Manage models & API key'),
                    onPressed: () {
                      Navigator.of(context).pop(false);
                      Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const AiModelsPage()));
                    },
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
