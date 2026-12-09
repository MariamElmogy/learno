import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../ai/presentation/widgets/model_menu_button.dart';
import '../../domain/scenario.dart';
import 'chat_page.dart';

/// Pick an everyday situation to practise speaking in.
class SpeakPage extends StatelessWidget {
  const SpeakPage({super.key});

  static IconData iconFor(String id) => switch (id) {
        'coffee' => Icons.local_cafe_rounded,
        'smalltalk' => Icons.waving_hand_rounded,
        'interview' => Icons.work_outline_rounded,
        'doctor' => Icons.medical_services_outlined,
        'restaurant' => Icons.restaurant_rounded,
        'shopping' => Icons.shopping_bag_outlined,
        'directions' => Icons.map_outlined,
        'plans' => Icons.event_rounded,
        _ => Icons.forum_rounded,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Speak'),
        actions: const [ModelMenuButton(), SizedBox(width: 8)],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Text('Practise real conversations', style: context.text.headlineSmall),
          const SizedBox(height: 4),
          Text(
            'Talk or type. Your partner replies out loud and shows you a more '
            'natural way to say things. Your saved words come up too.',
            style: context.text.bodyLarge?.copyWith(color: context.colors.muted),
          ),
          const SizedBox(height: 18),
          for (final s in Scenario.all)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: context.scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(iconFor(s.id), color: context.scheme.primary),
                  ),
                  title: Text(s.title, style: context.text.titleMedium),
                  subtitle: Text(s.subtitle),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => ChatPage(scenario: s)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
