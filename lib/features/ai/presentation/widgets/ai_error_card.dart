import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import 'model_picker_sheet.dart';

/// Friendly error with "Try again" and, when another model might help,
/// "Switch model" (which retries automatically after picking one).
class AiErrorCard extends StatelessWidget {
  const AiErrorCard({
    super.key,
    required this.message,
    required this.onRetry,
    this.canSwitchModel = true,
  });

  final String message;
  final VoidCallback onRetry;
  final bool canSwitchModel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colors.dangerSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.cloud_off_rounded, color: context.colors.danger),
              const SizedBox(width: 12),
              Expanded(
                child: Text(message, style: context.text.bodyMedium),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try again'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              ),
              if (canSwitchModel)
                OutlinedButton.icon(
                  onPressed: () async {
                    if (await showModelPicker(context)) onRetry();
                  },
                  icon: const Icon(Icons.swap_horiz_rounded),
                  label: const Text('Switch model'),
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
