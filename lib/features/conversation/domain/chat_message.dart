import 'package:equatable/equatable.dart';

class ChatMessage extends Equatable {
  const ChatMessage.ai(this.text)
      : fromAi = true,
        spoken = false,
        better = '',
        why = '',
        usedWords = const [];

  const ChatMessage.learner(
    this.text, {
    this.spoken = false,
    this.better = '',
    this.why = '',
    this.usedWords = const [],
  }) : fromAi = false;

  final bool fromAi;
  final String text;

  /// The learner said it (speech-to-text) rather than typed it.
  final bool spoken;

  /// A more natural way to say the learner's message ('' when it was fine).
  final String better;

  /// Why [better] is better, in a few words.
  final String why;

  /// Saved words the learner used in this message.
  final List<String> usedWords;

  bool get hasCorrection => better.isNotEmpty;

  ChatMessage withCorrection(String better, String why) => ChatMessage.learner(
        text,
        spoken: spoken,
        better: better,
        why: why,
        usedWords: usedWords,
      );

  @override
  List<Object?> get props => [fromAi, text, spoken, better, why, usedWords];
}

/// The conversation partner's answer to the learner's last message.
class ChatReply extends Equatable {
  const ChatReply({
    required this.reply,
    this.better = '',
    this.why = '',
    this.suggestions = const [],
  });

  final String reply;
  final String better;
  final String why;

  /// Things the learner could say next.
  final List<String> suggestions;

  @override
  List<Object?> get props => [reply, better, why, suggestions];
}
