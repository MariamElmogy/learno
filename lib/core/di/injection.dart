import 'package:get_it/get_it.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../features/ai/data/ai_settings_store.dart';
import '../../features/ai/data/gemini_client.dart';
import '../../features/ai/data/gemini_voice.dart';
import '../../features/ai/presentation/cubit/ai_models_cubit.dart';
import '../../features/conversation/data/conversation_ai_source.dart';
import '../../features/progress/data/progress_repository.dart';
import '../../features/progress/progress_cubit.dart';
import '../../features/quiz/data/quiz_ai_source.dart';
import '../../features/quiz/presentation/cubit/quiz_cubit.dart';
import '../../features/settings/data/settings_store.dart';
import '../../features/settings/presentation/settings_cubit.dart';
import '../../features/vocabulary/data/word_ai_source.dart';
import '../../features/vocabulary/data/word_repository.dart';
import '../../features/vocabulary/presentation/cubit/lookup_cubit.dart';
import '../../features/vocabulary/presentation/cubit/words_cubit.dart';
import '../services/natural_voice.dart';
import '../services/notification_service.dart';
import '../services/speech_service.dart';
import '../services/tts_service.dart';

final sl = GetIt.instance;

Future<void> initDependencies() async {
  await Hive.initFlutter();
  final [aiBox, wordsBox, cacheBox, progressBox, settingsBox] =
      await Future.wait([
    Hive.openBox(AiSettingsStore.boxName),
    Hive.openBox(WordRepository.wordsBox),
    Hive.openBox(WordRepository.lookupCacheBox),
    Hive.openBox(ProgressRepository.boxName),
    Hive.openBox(SettingsStore.boxName),
  ]);

  // Settings + device services
  sl
    ..registerSingleton(SettingsStore(settingsBox))
    ..registerSingleton(NotificationService())
    ..registerSingleton(SettingsCubit(sl(), sl()))
    ..registerSingleton(SpeechService());

  // AI
  sl
    ..registerSingleton(AiSettingsStore(aiBox))
    ..registerSingleton(GeminiClient(store: sl()))
    ..registerSingleton(TtsService(
      accent: () => sl<SettingsCubit>().state.accent,
      rate: () => sl<SettingsCubit>().state.speechRate,
      naturalOn: () => sl<SettingsCubit>().state.naturalVoice,
      natural: NaturalVoice(GeminiVoice(client: sl(), store: sl())),
    ))
    ..registerSingleton(AiModelsCubit(store: sl(), client: sl()))
    ..registerSingleton(WordAiSource(sl()))
    ..registerSingleton(QuizAiSource(sl()))
    ..registerSingleton(ConversationAiSource(sl()));

  // Words, progress, quiz
  sl
    ..registerSingleton(WordRepository(
      words: wordsBox,
      lookupCache: cacheBox,
      ai: sl(),
    ))
    ..registerSingleton(ProgressRepository(progressBox))
    ..registerSingleton(WordsCubit(sl()))
    ..registerSingleton(ProgressCubit(sl()))
    ..registerSingleton(QuizCubit(
      words: sl(),
      progress: sl(),
      ai: sl(),
      quizSize: () => sl<SettingsCubit>().state.quizSize,
      onProgress: () {
        sl<WordsCubit>().refresh();
        sl<ProgressCubit>().refresh();
      },
    ))
    ..registerFactory(() => LookupCubit(sl()));
}
