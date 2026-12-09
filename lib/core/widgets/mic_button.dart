import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../features/settings/presentation/settings_cubit.dart';
import '../di/injection.dart';
import '../services/speech_service.dart';
import '../services/tts_service.dart';
import '../theme/app_theme.dart';

/// Tap to talk, tap again (or pause) to finish. Reports live words via
/// [onPartial] and the finished sentence via [onFinal].
class MicButton extends StatefulWidget {
  const MicButton({
    super.key,
    required this.onFinal,
    this.onPartial,
    this.large = false,
    this.enabled = true,
  });

  final ValueChanged<String> onFinal;
  final ValueChanged<String>? onPartial;
  final bool large;
  final bool enabled;

  @override
  State<MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<MicButton>
    with SingleTickerProviderStateMixin {
  final _speech = sl<SpeechService>();
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  bool _mine = false; // this button opened the mic
  String _heard = '';
  bool _delivered = false;

  @override
  void initState() {
    super.initState();
    _speech.listening.addListener(_onListeningChanged);
  }

  @override
  void dispose() {
    _speech.listening.removeListener(_onListeningChanged);
    if (_mine) _speech.cancel();
    _pulse.dispose();
    super.dispose();
  }

  void _onListeningChanged() {
    if (!mounted || !_mine) return;
    if (_speech.listening.value) {
      _pulse.repeat(reverse: true);
    } else {
      _pulse.stop();
      _pulse.value = 0;
      // The mic closed without a "final" result (e.g. tapped stop).
      _finish();
    }
    setState(() {});
  }

  void _finish() {
    if (!_mine) return;
    _mine = false;
    if (!_delivered && _heard.trim().isNotEmpty) {
      _delivered = true;
      widget.onFinal(_heard.trim());
    }
  }

  Future<void> _toggle() async {
    if (_mine && _speech.listening.value) {
      await _speech.stop();
      return;
    }
    await sl<TtsService>().stop();
    _heard = '';
    _delivered = false;
    _mine = true;
    if (!mounted) return;
    final locale = context.read<SettingsCubit>().state.accent.speechLocale;
    final started = await _speech.listen(
      localeId: locale,
      onResult: (text, isFinal) {
        if (!mounted) return;
        _heard = text;
        widget.onPartial?.call(text);
        if (isFinal) _finish();
      },
    );
    if (!started && mounted) {
      _mine = false;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
            'Speech recognition isn\'t available. Allow the microphone in '
            'Settings, or type your answer instead.'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _mine && _speech.listening.value;
    final size = widget.large ? 84.0 : 48.0;
    final color = active ? context.colors.danger : context.scheme.primary;

    return Semantics(
      button: true,
      label: active ? 'Stop listening' : 'Start speaking',
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) => Container(
          width: size + (widget.large ? 24 : 8),
          height: size + (widget.large ? 24 : 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active
                ? color.withValues(alpha: 0.12 + 0.14 * _pulse.value)
                : Colors.transparent,
          ),
          child: child,
        ),
        child: Material(
          color: widget.enabled ? color : context.scheme.surfaceContainerHigh,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: widget.enabled ? _toggle : null,
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(
                active ? Icons.stop_rounded : Icons.mic_rounded,
                size: widget.large ? 40 : 24,
                color: widget.enabled ? Colors.white : context.colors.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
