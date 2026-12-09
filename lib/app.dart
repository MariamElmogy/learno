import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/config/app_config.dart';
import 'core/di/injection.dart';
import 'core/theme/app_theme.dart';
import 'features/ai/presentation/cubit/ai_models_cubit.dart';
import 'features/home/home_shell.dart';
import 'features/progress/progress_cubit.dart';
import 'features/quiz/presentation/cubit/quiz_cubit.dart';
import 'features/settings/presentation/settings_cubit.dart';
import 'features/vocabulary/presentation/cubit/words_cubit.dart';

class LearnoApp extends StatelessWidget {
  const LearnoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: sl<SettingsCubit>()),
        BlocProvider.value(value: sl<AiModelsCubit>()),
        BlocProvider.value(value: sl<WordsCubit>()),
        BlocProvider.value(value: sl<ProgressCubit>()),
        BlocProvider.value(value: sl<QuizCubit>()),
      ],
      child: MaterialApp(
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: const HomeShell(),
      ),
    );
  }
}
