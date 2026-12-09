import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/util/word_forms.dart';
import '../../data/conversation_ai_source.dart';
import '../../domain/chat_message.dart';
import '../../domain/scenario.dart';

class ConversationState extends Equatable {
  const ConversationState({
    required this.scenario,
    this.messages = const [],
    this.suggestions = const [],
    this.waiting = false,
    this.error,
    this.canSwitchModel = false,
  });

  final Scenario scenario;
  final List<ChatMessage> messages;
  final List<String> suggestions;

  /// Waiting for the partner's reply.
  final bool waiting;
  final String? error;
  final bool canSwitchModel;

  ConversationState copyWith({
    List<ChatMessage>? messages,
    List<String>? suggestions,
    bool? waiting,
    String? error,
    bool clearError = false,
    bool? canSwitchModel,
  }) =>
      ConversationState(
        scenario: scenario,
        messages: messages ?? this.messages,
        suggestions: suggestions ?? this.suggestions,
        waiting: waiting ?? this.waiting,
        error: clearError ? null : (error ?? this.error),
        canSwitchModel: canSwitchModel ?? this.canSwitchModel,
      );

  @override
  List<Object?> get props =>
      [scenario, messages, suggestions, waiting, error, canSwitchModel];
}

class ConversationCubit extends Cubit<ConversationState> {
  ConversationCubit({
    required this._ai,
    required Scenario scenario,
    required this._studyWords,
    this.focusWord,
  }) : super(ConversationState(scenario: scenario));

  final ConversationAiSource _ai;
  final List<String> Function() _studyWords;
  final String? focusWord;

  /// The partner says the first line.
  Future<void> start() => _askPartner();

  Future<void> send(String text, {bool spoken = false}) async {
    final clean = text.trim();
    if (clean.isEmpty || state.waiting) return;
    final used = [
      for (final w in {..._studyWords(), ?focusWord})
        if (WordForms.contains(clean, w)) w,
    ];
    emit(state.copyWith(
      messages: [
        ...state.messages,
        ChatMessage.learner(clean, spoken: spoken, usedWords: used),
      ],
      suggestions: const [],
    ));
    await _askPartner();
  }

  /// Try the last request again (e.g. after switching model).
  Future<void> retry() => _askPartner();

  Future<void> restart() async {
    emit(ConversationState(scenario: state.scenario));
    await _askPartner();
  }

  Future<void> _askPartner() async {
    if (state.waiting) return;
    emit(state.copyWith(waiting: true, clearError: true));
    try {
      final reply = await _ai.reply(
        scenario: state.scenario,
        history: state.messages,
        studyWords: _studyWords(),
        focusWord: focusWord,
      );
      if (isClosed) return;
      final messages = [...state.messages];
      final lastIndex = messages.lastIndexWhere((m) => !m.fromAi);
      if (reply.better.isNotEmpty &&
          lastIndex >= 0 &&
          lastIndex == messages.length - 1) {
        messages[lastIndex] =
            messages[lastIndex].withCorrection(reply.better, reply.why);
      }
      if (reply.reply.isNotEmpty) messages.add(ChatMessage.ai(reply.reply));
      emit(state.copyWith(
        messages: messages,
        suggestions: reply.suggestions,
        waiting: false,
      ));
    } on AiException catch (e) {
      if (isClosed) return;
      emit(state.copyWith(
        waiting: false,
        error: e.message,
        canSwitchModel: e.isModelSpecific,
      ));
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(
        waiting: false,
        error: 'Something went wrong. Please try again.',
      ));
    }
  }
}
