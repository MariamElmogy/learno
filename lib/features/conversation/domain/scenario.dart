import 'package:equatable/equatable.dart';

/// An everyday situation to practise speaking in.
class Scenario extends Equatable {
  const Scenario({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.aiRole,
    required this.setting,
  });

  final String id;
  final String title;
  final String subtitle;

  /// Who the AI plays, e.g. "a friendly barista".
  final String aiRole;

  /// What's happening, from the learner's side.
  final String setting;

  static const freeChatId = 'free';

  static const all = [
    Scenario(
      id: 'coffee',
      title: 'Ordering coffee',
      subtitle: 'Order a drink and a snack',
      aiRole: 'a friendly barista at a busy neighbourhood café',
      setting: 'The learner is a customer at the counter, ordering a drink and '
          'maybe something to eat. Ask about size, milk, eating in or taking '
          'away, and payment.',
    ),
    Scenario(
      id: 'smalltalk',
      title: 'Small talk',
      subtitle: 'Chat with a new neighbour',
      aiRole: 'a cheerful neighbour who just moved in next door',
      setting: 'You meet the learner in the hallway. Make easy small talk: '
          'introductions, the area, work, weekend plans.',
    ),
    Scenario(
      id: 'interview',
      title: 'Job interview',
      subtitle: 'Answer common questions',
      aiRole: 'a kind but professional hiring manager',
      setting: 'You are interviewing the learner for a job they want. Ask one '
          'common interview question at a time (about themselves, strengths, '
          'experience, a challenge they solved, why this job).',
    ),
    Scenario(
      id: 'doctor',
      title: 'At the doctor\'s',
      subtitle: 'Explain how you feel',
      aiRole: 'a caring family doctor',
      setting: 'The learner has come in because they don\'t feel well. Ask '
          'about symptoms, how long, and give simple advice. Never give real '
          'medical diagnoses; keep it a language exercise.',
    ),
    Scenario(
      id: 'restaurant',
      title: 'At a restaurant',
      subtitle: 'Order food and ask questions',
      aiRole: 'a friendly waiter at a casual restaurant',
      setting: 'The learner is having dinner. Greet them, take drink and food '
          'orders, answer questions about the menu, and bring the bill.',
    ),
    Scenario(
      id: 'shopping',
      title: 'Returning an item',
      subtitle: 'Explain the problem politely',
      aiRole: 'a helpful customer service assistant in a clothing shop',
      setting: 'The learner wants to return or exchange something they bought. '
          'Ask what\'s wrong, if they have the receipt, and offer options.',
    ),
    Scenario(
      id: 'directions',
      title: 'Asking for directions',
      subtitle: 'Find your way in a new city',
      aiRole: 'a helpful local on the street',
      setting: 'The learner is a visitor who is a bit lost and asks you for '
          'directions to a place. Give simple, realistic directions.',
    ),
    Scenario(
      id: 'plans',
      title: 'Weekend plans',
      subtitle: 'Make plans with a friend',
      aiRole: 'the learner\'s close friend',
      setting: 'You are texting/talking with the learner to decide what to do '
          'this weekend: where, when, and who else is coming.',
    ),
    Scenario(
      id: freeChatId,
      title: 'Free chat',
      subtitle: 'Talk about anything',
      aiRole: 'a friendly, curious conversation partner',
      setting: 'Have a relaxed, everyday conversation about whatever the '
          'learner likes: their day, hobbies, food, films, travel, work.',
    ),
  ];

  static Scenario byId(String id) =>
      all.firstWhere((s) => s.id == id, orElse: () => all.last);

  @override
  List<Object?> get props => [id];
}
