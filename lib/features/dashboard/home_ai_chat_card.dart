import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_helpers.dart';
import '../../data/gemini/ai_chat_logger_service.dart';
import '../../data/local/chat_history_store.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/confirm_delete_dialog.dart';
import '../cycle/cycle_provider.dart';
import '../cycle/lifestyle_provider.dart';
import '../nutrition/nutrition_provider.dart';
import '../profile/user_profile_provider.dart';
import '../profile/weight_provider.dart';
import '../steps/steps_provider.dart';
import '../workout/workout_provider.dart';

class _HomeChatMessage {
  final bool isUser;
  final String text;
  final List<String> loggedSummaries;
  final DateTime timestamp;

  _HomeChatMessage({
    required this.isUser,
    required this.text,
    this.loggedSummaries = const [],
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'isUser': isUser,
        'text': text,
        'loggedSummaries': loggedSummaries,
        'ts': timestamp.toIso8601String(),
      };

  factory _HomeChatMessage.fromJson(Map<String, dynamic> json) =>
      _HomeChatMessage(
        isUser: json['isUser'] as bool? ?? false,
        text: json['text'] as String? ?? '',
        loggedSummaries: (json['loggedSummaries'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        timestamp: DateTime.tryParse(json['ts'] as String? ?? ''),
      );
}

/// Proactive AI check-in & auto-logging chat card on the Homepage.
class HomeAiChatCard extends ConsumerStatefulWidget {
  const HomeAiChatCard({super.key});

  @override
  ConsumerState<HomeAiChatCard> createState() => _HomeAiChatCardState();
}

class _HomeAiChatCardState extends ConsumerState<HomeAiChatCard> {
  static const String _historyKey = 'chat_history_home_checkin';
  final AiChatLoggerService _service = AiChatLoggerService();
  final TextEditingController _controller = TextEditingController();
  final List<_HomeChatMessage> _messages = [];
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final saved = await ChatHistoryStore.load(_historyKey);
    if (!mounted || saved.isEmpty) return;
    setState(() {
      _messages
        ..clear()
        ..addAll(saved.map(_HomeChatMessage.fromJson));
    });
  }

  void _saveHistory() {
    unawaited(
      ChatHistoryStore.save(
        _historyKey,
        _messages.map((m) => m.toJson()).toList(),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  ({String prompt, List<String> chips, String missingSummary})
      _buildProactivePrompt() {
    final hour = DateTime.now().hour;
    final todayIso = DateHelpers.formatIsoDate(DateTime.now());
    final workoutState = ref.watch(workoutProvider);
    final nutritionState = ref.watch(nutritionProvider);
    final lifestyleMap = ref.watch(lifestyleProvider);
    final stepsState = ref.watch(stepsProvider);

    final hasWorkoutToday = workoutState.latestTodayWorkout != null;
    final todayMeals =
        nutritionState.meals.where((m) => DateHelpers.isToday(m.date)).toList();
    final hasBreakfast = todayMeals.any((m) => m.mealType == 'breakfast');
    final hasLunch = todayMeals.any((m) => m.mealType == 'lunch');
    final hasDinner = todayMeals.any((m) => m.mealType == 'dinner');
    final hasLifestyleToday = lifestyleMap.containsKey(todayIso);

    final missing = <String>[];
    if (!hasWorkoutToday) missing.add('workout');
    if (!hasBreakfast && hour >= 9) missing.add('breakfast');
    if (!hasLunch && hour >= 14) missing.add('lunch');
    if (!hasDinner && hour >= 21) missing.add('dinner');
    if (!hasLifestyleToday && hour >= 20) missing.add('lifestyle check-in');
    if (stepsState.todaySteps == 0 && hour >= 18) missing.add('steps');

    final missingSummary = missing.isEmpty ? 'none' : missing.join(', ');

    if (hour >= 20 && !hasWorkoutToday) {
      return (
        prompt:
            'Hey! Did you work out today? Tell me what you did (or if it was a rest day) and I\'ll log it.',
        chips: const [
          '45 min strength training today',
          '30 min walk today',
          'Rest day today',
        ],
        missingSummary: missingSummary,
      );
    }
    if (hour >= 21 && !hasDinner) {
      return (
        prompt:
            'Did you have dinner yet? Just reply with what you ate and I\'ll log it with macros!',
        chips: const [
          'Had 2 rotis with palak paneer',
          'Had dal khichdi & curd',
        ],
        missingSummary: missingSummary,
      );
    }
    if (hour >= 20 && !hasLifestyleToday) {
      return (
        prompt:
            'Quick night check-in: how was your sleep, stress, or any drinks/intimacy today?',
        chips: const [
          'Good sleep, low stress, no alcohol',
          'Fair sleep, moderate stress',
        ],
        missingSummary: missingSummary,
      );
    }
    if (hour >= 12 && hour < 20 && !hasLunch) {
      return (
        prompt:
            'Hey! Did you have lunch today? Type what you ate and I\'ll log it automatically.',
        chips: const [
          'Had 2 rotis, dal & sabzi for lunch',
          'Had rajma chawal & salad',
        ],
        missingSummary: missingSummary,
      );
    }
    if (hour < 12 && !hasBreakfast) {
      return (
        prompt:
            'Good morning! Did you have breakfast yet? Reply here and I\'ll log it for you.',
        chips: const [
          'Had 2 moong dal chilla & curd',
          'Had paneer poha & chai',
        ],
        missingSummary: missingSummary,
      );
    }
    return (
      prompt:
          'All caught up for now! Tell me if you want to log anything (even from yesterday) in plain words.',
      chips: const [
        'Log 40 min gym yesterday',
        'Had protein shake & apple',
      ],
      missingSummary: missingSummary,
    );
  }

  Future<void> _send(String missingSummary, [String? preset]) async {
    final text = (preset ?? _controller.text).trim();
    if (text.isEmpty || _isSending) return;

    _controller.clear();
    setState(() {
      _messages.add(_HomeChatMessage(isUser: true, text: text));
      _isSending = true;
    });

    try {
      final result = await _service.processMessage(
        message: text,
        missingTodaySummary: missingSummary,
      );
      final logged = await _executeActions(result.actions);
      if (!mounted) return;
      setState(() {
        _messages.add(
          _HomeChatMessage(
            isUser: false,
            text: result.reply,
            loggedSummaries: logged,
          ),
        );
        _isSending = false;
      });
      _saveHistory();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          _HomeChatMessage(
            isUser: false,
            text: 'Could not reach AI right now ($e). Try again in a moment.',
          ),
        );
        _isSending = false;
      });
    }
  }

  Future<List<String>> _executeActions(List<AiLoggedAction> actions) async {
    final summaries = <String>[];
    final weightKg = ref.read(userProfileProvider).valueOrNull?.weightKg ??
        ref.read(weightProvider).latestWeight;

    for (final action in actions) {
      final dateLabel = DateHelpers.isToday(action.date)
          ? 'Today'
          : DateHelpers.formatShortDate(action.date);
      final d = action.data;

      switch (action.kind) {
        case 'workout':
          final type = (d['type'] as String?) ?? 'Strength Training';
          final mins = (d['durationMinutes'] as num?)?.toInt() ?? 30;
          final intensity = (d['intensity'] as String?) ?? 'moderate';
          final notes = d['notes'] as String?;
          await ref.read(workoutProvider.notifier).logWorkout(
                date: action.date,
                type: type,
                durationMinutes: mins.clamp(5, 300),
                intensity: intensity,
                weightKg: weightKg,
                notes: notes,
              );
          summaries.add('Workout: $type · ${mins}m ($dateLabel)');
          break;

        case 'meal':
          final mealType = (d['mealType'] as String?) ?? 'snack';
          final desc = (d['description'] as String?) ?? 'Logged meal';
          final cal = (d['totalCalories'] as num?)?.toDouble() ?? 300;
          final prot = (d['protein'] as num?)?.toDouble() ?? 10;
          final carbs = (d['carbs'] as num?)?.toDouble() ?? 35;
          final fat = (d['fat'] as num?)?.toDouble() ?? 10;
          final fiber = (d['fiber'] as num?)?.toDouble() ?? 5;
          await ref.read(nutritionProvider.notifier).logParsedMeal(
                date: action.date,
                mealType: mealType,
                description: desc,
                totalCalories: cal,
                protein: prot,
                carbs: carbs,
                fat: fat,
                fiber: fiber,
              );
          summaries.add(
            'Meal ($mealType): $desc · ${cal.round()} kcal ($dateLabel)',
          );
          break;

        case 'lifestyle':
          await ref.read(lifestyleProvider.notifier).saveEntry(
                LifestyleEntry(
                  date: action.date,
                  sleepQuality: (d['sleepQuality'] as String?) ?? 'good',
                  stressLevel: (d['stressLevel'] as String?) ?? 'low',
                  alcohol: (d['alcohol'] as String?) ?? 'none',
                  cannabisUsed: (d['cannabisUsed'] as bool?) ?? false,
                  hadSex: (d['hadSex'] as bool?) ?? false,
                  hadOrgasm: (d['hadOrgasm'] as bool?) ?? false,
                ),
              );
          summaries.add('Lifestyle check-in ($dateLabel)');
          break;

        case 'weight':
          final kg = (d['weightKg'] as num?)?.toDouble();
          if (kg != null && kg > 20 && kg < 250) {
            await ref
                .read(weightProvider.notifier)
                .logWeight(kg, date: action.date);
            summaries.add('Weight: ${kg.toStringAsFixed(1)} kg ($dateLabel)');
          }
          break;

        case 'steps':
          final steps = (d['steps'] as num?)?.toInt();
          if (steps != null && steps >= 0) {
            ref.read(stepsProvider.notifier).setManualSteps(steps);
            summaries.add('Steps: $steps ($dateLabel)');
          }
          break;

        case 'period':
          await ref.read(cycleProvider.notifier).logPeriod(
                startDate: action.date,
                flowIntensity: (d['flowIntensity'] as String?) ?? 'medium',
                notes: d['notes'] as String?,
              );
          summaries.add('Period logged ($dateLabel)');
          break;
      }
    }
    return summaries;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final proactive = _buildProactivePrompt();

    return AppCard(
      title: 'AI Check-in Assistant',
      icon: Icons.auto_awesome_rounded,
      iconColor: AppColors.primaryDark,
      trailing: _messages.isNotEmpty
          ? TextButton(
              onPressed: () async {
                final confirmed = await showConfirmDeleteDialog(
                  context,
                  title: 'Clear chat history?',
                  message: 'This will remove your saved AI check-in messages.',
                  confirmLabel: 'Clear',
                );
                if (!confirmed || !mounted) return;
                setState(() => _messages.clear());
                unawaited(ChatHistoryStore.clear(_historyKey));
              },
              child: const Text('Clear'),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Proactive check-in prompt bubble
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.primaryDark.withValues(alpha: 0.18)
                  : AppColors.primaryLight.withValues(alpha: 0.32),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              proactive.prompt,
              style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
            ),
          ),

          // Conversation messages
          if (_messages.isNotEmpty) ...[
            const SizedBox(height: 10),
            ..._messages.map((m) {
              return Align(
                alignment:
                    m.isUser ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: m.isUser
                        ? AppColors.primaryDark.withValues(alpha: 0.14)
                        : (isDark
                            ? AppColors.surfaceDark
                            : Colors.grey.shade100),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.text, style: textTheme.bodySmall),
                      if (m.loggedSummaries.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: m.loggedSummaries
                              .map(
                                (s) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.secondary
                                        .withValues(alpha: 0.25),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '✓ $s',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: AppColors.secondaryDark,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
          ],

          if (_isSending) ...[
            const SizedBox(height: 8),
            const Row(
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 8),
                Text('Logging with AI...'),
              ],
            ),
          ],

          // Quick reply chips when chat hasn't started yet
          if (_messages.isEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: proactive.chips
                  .map(
                    (c) => ActionChip(
                      label: Text(c, style: textTheme.bodySmall),
                      onPressed: _isSending
                          ? null
                          : () => _send(proactive.missingSummary, c),
                    ),
                  )
                  .toList(),
            ),
          ],

          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(proactive.missingSummary),
                  decoration: const InputDecoration(
                    hintText: 'Reply to log (e.g. "40m gym yesterday")...',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: _isSending
                    ? null
                    : () => _send(proactive.missingSummary),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.send_rounded, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
