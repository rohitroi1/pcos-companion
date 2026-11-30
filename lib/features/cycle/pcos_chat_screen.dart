import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../data/gemini/pcos_qa_service.dart';
import '../../data/local/chat_history_store.dart';
import '../nutrition/nutrition_provider.dart';
import '../profile/user_profile_provider.dart';
import '../profile/weight_provider.dart';
import '../steps/steps_provider.dart';
import '../workout/workout_provider.dart';
import 'cycle_provider.dart';
import 'lifestyle_provider.dart';

class _QaMessage {
  final bool isUser;
  final String text;
  final DateTime timestamp;

  _QaMessage({
    required this.isUser,
    required this.text,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'isUser': isUser,
        'text': text,
        'ts': timestamp.toIso8601String(),
      };

  factory _QaMessage.fromJson(Map<String, dynamic> json) => _QaMessage(
        isUser: json['isUser'] as bool? ?? false,
        text: json['text'] as String? ?? '',
        timestamp: DateTime.tryParse(json['ts'] as String? ?? ''),
      );
}

/// Dedicated conversational AI screen for asking any PCOS, cycle, or lifestyle questions.
class PcosChatScreen extends ConsumerStatefulWidget {
  const PcosChatScreen({super.key});

  @override
  ConsumerState<PcosChatScreen> createState() => _PcosChatScreenState();
}

class _PcosChatScreenState extends ConsumerState<PcosChatScreen> {
  static const String _historyKey = 'chat_history_pcos_qa';
  final PcosQaService _service = PcosQaService();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<_QaMessage> _messages = [
    _QaMessage(
      isUser: false,
      text:
          "Hi! 🌸 I'm your PCOS Companion AI. I can see your logged cycles, lifestyle check-ins (alcohol, marijuana, sleep, stress), workouts, nutrition, weight & steps — ask me why your period might be delayed or anything else!",
    ),
  ];

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final saved = await ChatHistoryStore.load(_historyKey);
    if (!mounted || saved.isEmpty) return;
    setState(() {
      _messages.addAll(saved.map(_QaMessage.fromJson));
    });
    _scrollToBottom();
  }

  void _saveHistory() {
    final toSave = _messages.skip(1).map((m) => m.toJson()).toList();
    unawaited(ChatHistoryStore.save(_historyKey, toSave));
  }

  static const List<String> _starterQuestions = [
    'Why is my period delayed based on my recent logs?',
    'How have my alcohol, sleep & workouts affected my cycle?',
    'What lifestyle habits help regulate ovulation?',
    'Best Indian vegetarian foods for insulin resistance?',
  ];

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _buildUserContext() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final fmt = DateFormat('yyyy-MM-dd');
    final buf = StringBuffer();
    buf.writeln('Today: ${fmt.format(today)}');

    final profile = ref.read(userProfileProvider).valueOrNull;
    if (profile != null) {
      buf.writeln(
        'Profile: age ${profile.age}, ${profile.weightKg.toStringAsFixed(1)} kg, '
        '${profile.heightCm.toStringAsFixed(0)} cm, activity: ${profile.activityLevel}, '
        'diet: ${profile.dietaryPreference}, goals: ${profile.calorieGoal} kcal, '
        '${profile.proteinGoal}g P / ${profile.carbsGoal}g C / ${profile.fatGoal}g F / ${profile.fiberGoal}g fiber, '
        '${profile.stepGoal} steps/day.',
      );
    }

    // Cycle & period history
    final cycleState = ref.read(cycleProvider);
    final pred = cycleState.prediction;
    buf.writeln(
      'Cycle Status: phase=${pred.currentPhase}, '
      'currentCycleDay=${pred.currentCycleDay ?? "unknown"}, '
      'avgCycleLength=${pred.averageCycleLength}d, '
      'variability=${pred.variabilityDays}d (irregular=${pred.isIrregular}).',
    );
    if (pred.currentCycleDay != null &&
        pred.currentCycleDay! > pred.averageCycleLength) {
      final daysLate = pred.currentCycleDay! - pred.averageCycleLength;
      buf.writeln(
        'Period Delay Note: Current cycle is $daysLate day(s) past her ${pred.averageCycleLength}-day average.',
      );
    }
    if (pred.predictedStartMin != null && pred.predictedStartMax != null) {
      buf.writeln(
        'Predicted Next Period Window: ${fmt.format(pred.predictedStartMin!)} to ${fmt.format(pred.predictedStartMax!)}.',
      );
    }
    if (cycleState.entries.isNotEmpty) {
      final sortedCycles = [...cycleState.entries]
        ..sort((a, b) => b.startDate.compareTo(a.startDate));
      final recentCycles = sortedCycles.take(6).map((c) {
        final end = c.endDate != null ? ' to ${fmt.format(c.endDate!)}' : '';
        final syms = c.symptoms.isEmpty
            ? ''
            : ' [symptoms: ${c.symptoms.map((s) => '${s.type}(${s.severity}/3)').join(', ')}]';
        final notes =
            (c.notes != null && c.notes!.isNotEmpty) ? ' (${c.notes})' : '';
        return '${fmt.format(c.startDate)}$end (${c.flowIntensity})$syms$notes';
      }).join('; ');
      buf.writeln('Recent Logged Periods: $recentCycles');
    } else {
      buf.writeln('Recent Logged Periods: none logged yet.');
    }

    // Lifestyle & cycle-affecting triggers (last 30 days)
    final lifestyleMap = ref.read(lifestyleProvider);
    final thirtyDaysAgo = today.subtract(const Duration(days: 30));
    final recentLifestyle = lifestyleMap.values
        .where((e) => !e.date.isBefore(thirtyDaysAgo))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    if (recentLifestyle.isNotEmpty) {
      final alcoholDays =
          recentLifestyle.where((e) => e.alcohol != 'none').toList();
      final heavyAlcoholDays =
          recentLifestyle.where((e) => e.alcohol == 'heavy').length;
      final cannabisDays =
          recentLifestyle.where((e) => e.cannabisUsed).toList();
      final poorSleepDays =
          recentLifestyle.where((e) => e.sleepQuality == 'poor').length;
      final highStressDays =
          recentLifestyle.where((e) => e.stressLevel == 'high').length;
      final intimacyDays =
          recentLifestyle.where((e) => e.hadSex || e.hadOrgasm).length;

      buf.writeln(
        'Lifestyle (last 30 days, ${recentLifestyle.length} check-ins): '
        'alcohol on ${alcoholDays.length} day(s) ($heavyAlcoholDays heavy)'
        '${alcoholDays.isNotEmpty ? ' [${alcoholDays.take(6).map((e) => '${fmt.format(e.date)}:${e.alcohol}').join(', ')}]' : ''}; '
        'marijuana/cannabis on ${cannabisDays.length} day(s)'
        '${cannabisDays.isNotEmpty ? ' [${cannabisDays.take(6).map((e) => fmt.format(e.date)).join(', ')}]' : ''}; '
        'poor sleep on $poorSleepDays day(s); high stress on $highStressDays day(s); '
        'intimacy/orgasm on $intimacyDays day(s).',
      );
      final latestLogs = recentLifestyle
          .take(7)
          .map(
            (e) =>
                '${fmt.format(e.date)}(sleep:${e.sleepQuality}, stress:${e.stressLevel}, alc:${e.alcohol}, mj:${e.cannabisUsed ? "yes" : "no"}, sex:${e.hadSex ? "yes" : "no"}, orgasm:${e.hadOrgasm ? "yes" : "no"})',
          )
          .join('; ');
      buf.writeln('Latest Lifestyle Logs: $latestLogs');
    } else {
      buf.writeln('Lifestyle (last 30 days): no check-ins logged yet.');
    }

    // Workouts (last 30 days & streak)
    final workoutState = ref.read(workoutProvider);
    final workouts30d = workoutState.workouts
        .where((w) => !w.date.isBefore(thirtyDaysAgo))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final sevenDaysAgo = today.subtract(const Duration(days: 7));
    final workouts7d =
        workouts30d.where((w) => !w.date.isBefore(sevenDaysAgo)).length;
    final daysSinceLastWorkout = workouts30d.isNotEmpty
        ? today
            .difference(
              DateTime(
                workouts30d.first.date.year,
                workouts30d.first.date.month,
                workouts30d.first.date.day,
              ),
            )
            .inDays
        : null;
    buf.writeln(
      'Workouts: streak=${workoutState.currentStreak}d, '
      'last 7d=$workouts7d workouts (${workoutState.weeklyMinutes} min), '
      'last 30d=${workouts30d.length} workouts'
      '${daysSinceLastWorkout != null ? ', last workout ${daysSinceLastWorkout}d ago' : ''}.',
    );
    if (workouts30d.isNotEmpty) {
      final recentWorkouts = workouts30d
          .take(6)
          .map(
            (w) =>
                '${fmt.format(w.date)} ${w.type} (${w.durationMinutes}m, ${w.intensity})',
          )
          .join('; ');
      buf.writeln('Recent Workouts: $recentWorkouts');
    }

    // Nutrition & Macros
    final nutrition = ref.read(nutritionProvider);
    buf.writeln(
      'Today Nutrition: ${nutrition.todayCalories.round()} kcal, '
      '${nutrition.todayProtein.round()}g P, ${nutrition.todayCarbs.round()}g C, '
      '${nutrition.todayFat.round()}g F, ${nutrition.todayFiber.round()}g fiber.',
    );
    final meals7d = nutrition.meals
        .where((m) => !m.date.isBefore(sevenDaysAgo))
        .toList();
    if (meals7d.isNotEmpty) {
      final byDay = <String, double>{};
      final protByDay = <String, double>{};
      for (final m in meals7d) {
        final key = fmt.format(m.date);
        byDay[key] = (byDay[key] ?? 0) + m.totalCalories;
        protByDay[key] = (protByDay[key] ?? 0) + m.protein;
      }
      final avgCal = byDay.values.reduce((a, b) => a + b) / byDay.length;
      final avgProt =
          protByDay.values.reduce((a, b) => a + b) / protByDay.length;
      buf.writeln(
        'Last 7d Avg Logged Nutrition (${byDay.length} day(s)): '
        '${avgCal.round()} kcal/day, ${avgProt.round()}g protein/day.',
      );
    }

    // Weight & Steps
    final weightState = ref.read(weightProvider);
    if (weightState.entries.isNotEmpty) {
      buf.writeln(
        'Weight: latest ${weightState.latestWeight.toStringAsFixed(1)} kg, '
        'overall change ${weightState.overallDelta >= 0 ? "+" : ""}${weightState.overallDelta.toStringAsFixed(1)} kg '
        'across ${weightState.entries.length} check-in(s).',
      );
    }
    final stepsState = ref.read(stepsProvider);
    buf.writeln(
      'Steps: today ${stepsState.todaySteps} / ${stepsState.stepGoal} goal.',
    );

    return buf.toString().trim();
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _controller.text).trim();
    if (text.isEmpty || _isLoading) return;

    _controller.clear();
    setState(() {
      _messages.add(_QaMessage(isUser: true, text: text));
      _isLoading = true;
    });
    _scrollToBottom();

    try {
      final reply = await _service.ask(
        text,
        userContext: _buildUserContext(),
      );
      if (!mounted) return;
      setState(() {
        _messages.add(_QaMessage(isUser: false, text: reply));
        _isLoading = false;
      });
      _saveHistory();
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          _QaMessage(
            isUser: false,
            text:
                'Sorry, I couldn\'t reach Gemini right now ($e). Please check your internet and try again.',
          ),
        );
        _isLoading = false;
      });
    }
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('Ask PCOS AI')),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: isDark
                ? AppColors.primaryDark.withValues(alpha: 0.16)
                : AppColors.primaryLight.withValues(alpha: 0.28),
            child: Row(
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  size: 16,
                  color: AppColors.primaryDark,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Synced with your logged cycle, lifestyle, workouts & nutrition',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              itemCount: _messages.length + (_isLoading ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _messages.length) {
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.primaryDark.withValues(alpha: 0.22)
                            : AppColors.primaryLight.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 10),
                          Text('Thinking...'),
                        ],
                      ),
                    ),
                  );
                }

                final msg = _messages[index];
                final isUser = msg.isUser;
                return Align(
                  alignment:
                      isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    padding: const EdgeInsets.all(14),
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.84,
                    ),
                    decoration: BoxDecoration(
                      color: isUser
                          ? (isDark ? AppColors.surfaceDark : Colors.white)
                          : (isDark
                              ? AppColors.primaryDark.withValues(alpha: 0.22)
                              : AppColors.primaryLight.withValues(alpha: 0.35)),
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(18),
                        topRight: const Radius.circular(18),
                        bottomLeft: Radius.circular(isUser ? 18 : 4),
                        bottomRight: Radius.circular(isUser ? 4 : 18),
                      ),
                    ),
                    child: Text(msg.text, style: textTheme.bodyMedium),
                  ),
                );
              },
            ),
          ),

          if (_messages.length <= 1)
            SizedBox(
              height: 42,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: _starterQuestions.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final q = _starterQuestions[idx];
                  return ActionChip(
                    label: Text(q, style: textTheme.bodySmall),
                    onPressed: _isLoading ? null : () => _send(q),
                  );
                },
              ),
            ),

          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.surfaceDark : AppColors.surface,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Ask anything about PCOS...',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _isLoading ? null : () => _send(),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primaryDark,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.send_rounded, size: 20),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
