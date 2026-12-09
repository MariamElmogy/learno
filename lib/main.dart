import 'package:flutter/material.dart';

import 'app.dart';
import 'core/di/injection.dart';
import 'features/settings/presentation/settings_cubit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initDependencies();
  // Don't hold up the first frame for the reminder.
  sl<SettingsCubit>().restoreReminder();
  runApp(const LearnoApp());
}
