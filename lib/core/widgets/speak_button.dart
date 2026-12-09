import 'package:flutter/material.dart';

import '../di/injection.dart';
import '../services/tts_service.dart';
import '../theme/app_theme.dart';

/// Speaker icon that reads [text] aloud. Long-press to hear it slowly.
///
/// Shows a small spinner while a natural-voice clip is downloading (only the
/// first time; after that it's saved on the phone).
class SpeakButton extends StatelessWidget {
  const SpeakButton(this.text, {super.key, this.size = 22, this.color});

  final String text;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tts = sl<TtsService>();
    return ListenableBuilder(
      listenable: Listenable.merge([tts.speaking, tts.preparing]),
      builder: (context, _) {
        final active = tts.speaking.value == text.trim();
        final loading = active && tts.preparing.value;
        // The tooltip only shows on hover: on a phone, holding the button
        // means "say it slowly", and a long-press tooltip would swallow that.
        return Tooltip(
          message: loading ? 'Getting the voice ready…' : 'Listen (hold for slow)',
          triggerMode: TooltipTriggerMode.manual,
          child: IconButton(
            onLongPress: () => tts.speak(text, slow: true),
            visualDensity: VisualDensity.compact,
            iconSize: size,
            color: active ? context.scheme.primary : (color ?? context.colors.muted),
            icon: loading
                ? SizedBox.square(
                    dimension: size,
                    child: Padding(
                      padding: EdgeInsets.all(size * 0.15),
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: context.scheme.primary,
                      ),
                    ),
                  )
                : Icon(active
                    ? Icons.graphic_eq_rounded
                    : Icons.volume_up_rounded),
            onPressed: () => active ? tts.stop() : tts.speak(text),
          ),
        );
      },
    );
  }
}
