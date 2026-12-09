import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/ai_model.dart';
import '../cubit/ai_models_cubit.dart';
import '../pages/ai_models_page.dart';

/// The app bar's AI model menu: shows the model in use and switches to
/// another one in two taps — handy when a model runs out of free requests.
class ModelMenuButton extends StatelessWidget {
  const ModelMenuButton({super.key, this.compact = false});

  /// Icon only, for crowded app bars.
  final bool compact;

  static const _manage = '__manage__';
  static const _auto = '__auto__';

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AiModelsCubit, AiModelsState>(
      builder: (context, state) {
        final resting = state.cooldownFor(state.activeId) != null;
        return PopupMenuButton<String>(
          tooltip: 'AI model: ${state.active.name}',
          position: PopupMenuPosition.under,
          constraints: const BoxConstraints(minWidth: 280, maxWidth: 320),
          onOpened: () => context.read<AiModelsCubit>().refresh(),
          onSelected: (value) => _onSelected(context, value),
          itemBuilder: (context) => _items(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
              decoration: BoxDecoration(
                color: context.scheme.secondaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_awesome_rounded,
                      size: 16, color: context.scheme.onSecondaryContainer),
                  if (!compact) ...[
                    const SizedBox(width: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 108),
                      child: Text(
                        state.active.shortName,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: context.scheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ],
                  if (resting) ...[
                    const SizedBox(width: 4),
                    Icon(Icons.error_rounded,
                        size: 14, color: context.colors.warning),
                  ],
                  Icon(Icons.arrow_drop_down_rounded,
                      color: context.scheme.onSecondaryContainer),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<PopupMenuEntry<String>> _items(BuildContext context) {
    final state = context.read<AiModelsCubit>().state;
    return [
      PopupMenuItem<String>(
        enabled: false,
        height: 36,
        child: Text('AI MODEL',
            style: context.text.labelSmall?.copyWith(
                letterSpacing: 1.2, color: context.colors.muted)),
      ),
      for (final model in state.models)
        PopupMenuItem<String>(
          value: model.id,
          child: _ModelRow(
            model: model,
            selected: model.id == state.activeId,
            cooldown: state.cooldownFor(model.id),
            now: state.now,
          ),
        ),
      const PopupMenuDivider(),
      CheckedPopupMenuItem<String>(
        value: _auto,
        checked: state.autoSwitch,
        child: const Text('Switch automatically at limit'),
      ),
      const PopupMenuItem<String>(
        value: _manage,
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.tune_rounded),
          title: Text('Manage models & key…'),
        ),
      ),
    ];
  }

  void _onSelected(BuildContext context, String value) {
    final cubit = context.read<AiModelsCubit>();
    switch (value) {
      case _manage:
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const AiModelsPage()),
        );
      case _auto:
        cubit.setAutoSwitch(!cubit.state.autoSwitch);
      default:
        cubit.select(value);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text('Now using ${cubit.state.active.name}.'),
            duration: const Duration(seconds: 2),
          ));
    }
  }
}

class _ModelRow extends StatelessWidget {
  const _ModelRow({
    required this.model,
    required this.selected,
    required this.cooldown,
    required this.now,
  });

  final AiModel model;
  final bool selected;
  final ModelCooldown? cooldown;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = cooldown;
    return Row(
      children: [
        SizedBox(
          width: 28,
          child: selected
              ? Icon(Icons.check_rounded, color: context.scheme.primary)
              : null,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(model.name,
                  style: context.text.bodyMedium?.copyWith(
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600)),
              Text(
                c != null ? c.label(now) : model.note,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.bodySmall?.copyWith(
                    color: c != null ? context.colors.warning : context.colors.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
