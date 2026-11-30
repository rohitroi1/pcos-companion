import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_helpers.dart';
import '../../domain/usecases/cycle_predictor.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/macro_bar.dart';
import 'partner_service.dart';

/// Read-only Partner View screen showing cycle phase, partner support tips,
/// today's nutrition/workouts, lifestyle check-ins, and weight trend.
class PartnerViewScreen extends StatefulWidget {
  final String? initialCode;

  const PartnerViewScreen({super.key, this.initialCode});

  @override
  State<PartnerViewScreen> createState() => _PartnerViewScreenState();
}

class _PartnerViewScreenState extends State<PartnerViewScreen> {
  final PartnerService _service = PartnerService();
  final TextEditingController _codeController = TextEditingController();

  PartnerSnapshot? _snapshot;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.initialCode != null && widget.initialCode!.isNotEmpty) {
      _codeController.text = widget.initialCode!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadCode(widget.initialCode!);
      });
    } else {
      _restoreSavedCode();
    }
  }

  Future<void> _restoreSavedCode() async {
    final saved = await PartnerService.getSavedPartnerCode();
    if (!mounted || saved == null) return;
    _codeController.text = saved;
    await _loadCode(saved);
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _loadCode([String? override]) async {
    final code = (override ?? _codeController.text).trim();
    if (code.length != 8) {
      setState(() => _error = 'Please enter the 8-character Partner Code.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final snap = await _service.fetchByCode(code);
      if (!mounted) return;
      setState(() {
        _snapshot = snap;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  String _partnerSupportTip(String phase) {
    return switch (phase.toLowerCase()) {
      'menstrual' =>
        'She is in her Menstrual phase — cramps and fatigue are common. Warm tea, a heating pad, and extra patience go a long way! 🌸',
      'follicular' =>
        'She is in her Follicular phase — energy is rising! Great time for a fun walk, gym session, or cooking together. 🌿',
      'ovulatory' =>
        'She is in her Ovulatory phase — peak energy and mood window! 💪',
      _ =>
        'She is in her Luteal phase — PMS cravings, bloating, or lower energy can happen. Be extra supportive and keep healthy snacks handy! 💛',
    };
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _snapshot != null
              ? "${_snapshot!.ownerName}'s View (Read-Only)"
              : 'Partner View',
        ),
        actions: [
          if (_snapshot != null) ...[
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Refresh',
              onPressed: _loading ? null : () => _loadCode(),
            ),
            IconButton(
              icon: const Icon(Icons.logout_rounded),
              tooltip: 'Switch Code or Sign In',
              onPressed: () async {
                await PartnerService.clearSavedPartnerCode();
                if (!context.mounted) return;
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/login');
                }
              },
            ),
          ],
        ],
      ),
      body: _snapshot == null
          ? _buildCodeEntry(context, textTheme)
          : _buildReadOnlyDashboard(context, textTheme, _snapshot!),
    );
  }

  Widget _buildCodeEntry(BuildContext context, TextTheme textTheme) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: AppCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.favorite_outline_rounded,
                  size: 48,
                  color: AppColors.primaryDark,
                ),
                const SizedBox(height: 12),
                Text(
                  'Partner View (Read-Only)',
                  textAlign: TextAlign.center,
                  style: textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'Enter the 8-character Partner Code from her Profile → Partner View to see her cycle phase, nutrition, workouts, and how to support her.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _codeController,
                  maxLength: 8,
                  textCapitalization: TextCapitalization.characters,
                  textAlign: TextAlign.center,
                  style: textTheme.titleLarge?.copyWith(letterSpacing: 4),
                  decoration: const InputDecoration(
                    hintText: 'ABCD1234',
                    labelText: 'Partner Code',
                    counterText: '',
                  ),
                  onSubmitted: (_) => _loadCode(),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(color: AppColors.error),
                  ),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _loading ? null : () => _loadCode(),
                    child: Text(_loading ? 'Loading...' : 'View Dashboard'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReadOnlyDashboard(
    BuildContext context,
    TextTheme textTheme,
    PartnerSnapshot snap,
  ) {
    final insight = CyclePredictor.insightForPhase(snap.prediction.currentPhase);
    final todayMeals =
        snap.meals.where((m) => DateHelpers.isToday(m.date)).toList();
    final todayWorkouts =
        snap.workouts.where((w) => DateHelpers.isToday(w.date)).toList();

    final calIn = todayMeals.fold(0.0, (s, m) => s + m.totalCalories);
    final protein = todayMeals.fold(0.0, (s, m) => s + m.protein);
    final carbs = todayMeals.fold(0.0, (s, m) => s + m.carbs);
    final fat = todayMeals.fold(0.0, (s, m) => s + m.fat);
    final fiber = todayMeals.fold(0.0, (s, m) => s + m.fiber);
    final calOut = todayWorkouts.fold(0.0, (s, w) => s + w.caloriesBurned);

    final profile = snap.profile;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Read-Only Banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primaryLight.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.visibility_outlined,
                  size: 18,
                  color: AppColors.primaryDark,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Read-only Partner View · Changes can only be made on her device.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Cycle Phase & How to Support Her
          AppCard(
            title: snap.prediction.currentCycleDay != null
                ? 'Cycle Day ${snap.prediction.currentCycleDay} · ${insight.title}'
                : insight.title,
            icon: Icons.favorite_rounded,
            iconColor: AppColors.primaryDark,
            child: Text(
              _partnerSupportTip(snap.prediction.currentPhase),
              style: textTheme.bodyMedium,
            ),
          ),
          const SizedBox(height: 14),

          // Today's Calories & Macros
          AppCard(
            title: "Today's Nutrition",
            icon: Icons.restaurant_rounded,
            iconColor: AppColors.secondaryDark,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${calIn.round()} / ${profile?.calorieGoal ?? AppConstants.defaultCalorieGoal} kcal eaten · ${calOut.round()} kcal workout burn',
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: 14),
                MacroBar(
                  label: 'Protein',
                  current: protein,
                  goal: (profile?.proteinGoal ?? AppConstants.defaultProteinGoal)
                      .toDouble(),
                  color: AppColors.secondaryDark,
                ),
                const SizedBox(height: 10),
                MacroBar(
                  label: 'Carbs',
                  current: carbs,
                  goal: (profile?.carbsGoal ?? AppConstants.defaultCarbsGoal)
                      .toDouble(),
                  color: AppColors.primary,
                ),
                const SizedBox(height: 10),
                MacroBar(
                  label: 'Fat',
                  current: fat,
                  goal:
                      (profile?.fatGoal ?? AppConstants.defaultFatGoal).toDouble(),
                  color: AppColors.accent,
                ),
                const SizedBox(height: 10),
                MacroBar(
                  label: 'Fiber',
                  current: fiber,
                  goal: (profile?.fiberGoal ?? AppConstants.defaultFiberGoal)
                      .toDouble(),
                  color: AppColors.secondary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Recent Workouts
          AppCard(
            title: 'Recent Workouts',
            icon: Icons.fitness_center_rounded,
            iconColor: AppColors.accent,
            child: snap.workouts.isEmpty
                ? const Text('No workouts logged yet.')
                : Column(
                    children: snap.workouts.take(5).map((w) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${DateHelpers.formatShortDate(w.date)} · ${w.type} (${w.durationMinutes}m)',
                                style: textTheme.bodyMedium,
                              ),
                            ),
                            Text(
                              '${w.caloriesBurned.round()} kcal',
                              style: textTheme.labelLarge?.copyWith(
                                color: AppColors.accentDark,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: 14),

          // Recent Meals
          AppCard(
            title: 'Recent Meals',
            icon: Icons.restaurant_menu_rounded,
            iconColor: AppColors.secondaryDark,
            child: snap.meals.isEmpty
                ? const Text('No meals logged yet.')
                : Column(
                    children: snap.meals.take(5).map((m) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${DateHelpers.formatShortDate(m.date)} · ${m.description}',
                                style: textTheme.bodySmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${m.totalCalories.round()} kcal',
                              style: textTheme.labelLarge,
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: 14),

          // Recent Lifestyle & Weight
          AppCard(
            title: 'Lifestyle & Weight',
            icon: Icons.spa_outlined,
            iconColor: AppColors.primaryDark,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (snap.weights.isNotEmpty)
                  Text(
                    'Latest Weight: ${snap.weights.first.weightKg.toStringAsFixed(1)} kg (${DateHelpers.formatShortDate(snap.weights.first.date)})',
                    style: textTheme.titleMedium,
                  )
                else
                  const Text('No weight logged yet.'),
                const SizedBox(height: 10),
                if (snap.lifestyleLogs.isEmpty)
                  const Text('No lifestyle check-ins logged yet.')
                else
                  ...snap.lifestyleLogs.take(4).map((l) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        '${DateHelpers.formatShortDate(l.date)}: Sleep ${l.sleepQuality} · Stress ${l.stressLevel} · Alcohol ${l.alcohol}${l.cannabisUsed ? ' · Cannabis' : ''}',
                        style: textTheme.bodySmall,
                      ),
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
