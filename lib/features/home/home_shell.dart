import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/di/injection.dart';
import '../../core/services/tts_service.dart';
import '../ai/data/gemini_client.dart';
import '../ai/domain/ai_model.dart';
import '../ai/presentation/pages/ai_models_page.dart';
import '../conversation/presentation/pages/speak_page.dart';
import '../quiz/presentation/pages/quiz_page.dart';
import '../vocabulary/presentation/cubit/words_cubit.dart';
import '../vocabulary/presentation/pages/learn_page.dart';
import '../vocabulary/presentation/pages/words_page.dart';

/// Bottom navigation: Learn · My words · Quiz · Speak.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  late final StreamSubscription<ModelSwitch> _switches;

  @override
  void initState() {
    super.initState();
    _switches = sl<GeminiClient>().switches.listen(_showSwitchBanner);
  }

  Timer? _bannerTimer;

  /// Tells the learner the AI moved to another model by itself. A banner at
  /// the top (rather than a snackbar) never covers answer or send buttons.
  void _showSwitchBanner(ModelSwitch s) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    void hide() {
      _bannerTimer?.cancel();
      messenger.hideCurrentMaterialBanner();
    }

    messenger
      ..hideCurrentMaterialBanner()
      ..showMaterialBanner(MaterialBanner(
        leading: const Icon(Icons.swap_horiz_rounded),
        content: Text(s.message),
        actions: [
          TextButton(
            onPressed: () {
              hide();
              Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AiModelsPage()));
            },
            child: const Text('Models'),
          ),
          TextButton(onPressed: hide, child: const Text('OK')),
        ],
      ));
    _bannerTimer?.cancel();
    _bannerTimer = Timer(const Duration(seconds: 6), hide);
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _switches.cancel();
    super.dispose();
  }

  void _go(int tab) {
    if (tab == _tab) return;
    FocusManager.instance.primaryFocus?.unfocus();
    sl<TtsService>().stop();
    // Due counts change as the day goes on.
    context.read<WordsCubit>().refresh();
    setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) {
    final due = context.select<WordsCubit, int>((c) => c.state.dueCount);
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          LearnPage(onOpenQuiz: () => _go(2), onOpenWords: () => _go(1)),
          const WordsPage(),
          QuizPage(onAddWords: () => _go(0)),
          const SpeakPage(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _go,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.search_rounded),
            selectedIcon: Icon(Icons.manage_search_rounded),
            label: 'Learn',
          ),
          const NavigationDestination(
            icon: Icon(Icons.bookmarks_outlined),
            selectedIcon: Icon(Icons.bookmarks_rounded),
            label: 'My words',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: due > 0,
              label: Text('$due'),
              child: const Icon(Icons.bolt_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: due > 0,
              label: Text('$due'),
              child: const Icon(Icons.bolt_rounded),
            ),
            label: 'Quiz',
          ),
          const NavigationDestination(
            icon: Icon(Icons.forum_outlined),
            selectedIcon: Icon(Icons.forum_rounded),
            label: 'Speak',
          ),
        ],
      ),
    );
  }
}
