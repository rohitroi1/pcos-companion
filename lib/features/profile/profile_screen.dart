import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/calorie_calculator.dart';
import '../../core/utils/data_exporter.dart';
import '../../data/notifications/notification_service.dart';
import '../../data/updates/app_update_service.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/input_dialog.dart';
import '../cycle/cycle_provider.dart';
import '../nutrition/nutrition_provider.dart';
import '../steps/steps_provider.dart';
import '../workout/workout_provider.dart';
import 'partner_service.dart';
import 'user_profile_provider.dart';
import 'weight_provider.dart';

/// Profile & Settings screen connected to live Firestore [UserProfile].
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _notificationsEnabled = true;
  bool _useMetricUnits = true;

  Future<void> _editWeight(double currentKg) async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => InputDialog(
        title: 'Update Weight',
        initialValue: currentKg.toStringAsFixed(1),
        labelText: 'Weight (kg)',
        suffixText: 'kg',
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      ),
    );
    final parsed = result != null ? double.tryParse(result) : null;
    if (parsed != null && parsed >= 25 && parsed <= 250) {
      await ref
          .read(userProfileProvider.notifier)
          .updateFields(weightKg: parsed);
      await ref.read(weightProvider.notifier).logWeight(parsed);
    }
  }

  Future<void> _editHeight(double currentCm) async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => InputDialog(
        title: 'Update Height',
        initialValue: currentCm.round().toString(),
        labelText: 'Height (cm)',
        suffixText: 'cm',
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      ),
    );
    final parsed = result != null ? double.tryParse(result) : null;
    if (parsed != null && parsed >= 100 && parsed <= 230) {
      await ref
          .read(userProfileProvider.notifier)
          .updateFields(heightCm: parsed);
    }
  }

  Future<void> _editNumberGoal({
    required String title,
    required int currentValue,
    required String unit,
    String? helperText,
    String? suggestedValue,
    required Future<void> Function(int) onSave,
  }) async {
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => InputDialog(
        title: title,
        initialValue: currentValue.toString(),
        suffixText: unit,
        helperText: helperText,
        suggestedValue: suggestedValue,
        keyboardType: TextInputType.number,
      ),
    );
    final parsed = text != null ? int.tryParse(text) : null;
    if (parsed != null && parsed > 0) {
      await onSave(parsed);
    }
  }

  Future<void> _editMacroGoals({
    required int protein,
    required int carbs,
    required int fat,
    required int fiber,
    required ({int calories, int protein, int carbs, int fat, int fiber})
        suggested,
  }) async {
    final result = await showDialog<
        ({int protein, int carbs, int fat, int fiber})>(
      context: context,
      builder: (ctx) => _MacroGoalsDialog(
        protein: protein,
        carbs: carbs,
        fat: fat,
        fiber: fiber,
        suggested: suggested,
      ),
    );
    if (result != null) {
      await ref.read(userProfileProvider.notifier).updateFields(
            proteinGoal: result.protein,
            carbsGoal: result.carbs,
            fatGoal: result.fat,
            fiberGoal: result.fiber,
          );
    }
  }

  void _showExportDialog() {
    final cycles = ref.read(cycleProvider).entries;
    final workouts = ref.read(workoutProvider).workouts;
    final meals = ref.read(nutritionProvider).meals;
    final weights = ref.read(weightProvider).entries;
    final steps = ref.read(stepsProvider).todaySteps;

    final jsonText = DataExporter.toJson(
      cycles: cycles,
      workouts: workouts,
      meals: meals,
      weights: weights,
      todaySteps: steps,
    );
    final csvText = DataExporter.toCsv(
      workouts: workouts,
      meals: meals,
      weights: weights,
    );

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Export Your Data'),
        content: const Text(
          'Copy your complete wellness history as JSON (full detail) or CSV (spreadsheet-friendly).',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: csvText));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('CSV copied to clipboard')),
              );
            },
            child: const Text('Copy CSV'),
          ),
          ElevatedButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: jsonText));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('JSON copied to clipboard')),
              );
            },
            child: const Text('Copy JSON'),
          ),
        ],
      ),
    );
  }

  Future<void> _showPartnerShareDialog(String ownerName) async {
    final service = PartnerService();
    String? code;
    try {
      code = await service.generateShareCode(ownerName: ownerName);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
      return;
    }

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Partner View (Read-Only)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Share this 8-character code with your partner so they can view your cycle, nutrition, workouts, and how to support you (read-only):',
            ),
            const SizedBox(height: 16),
            Center(
              child: SelectableText(
                code!,
                style: Theme.of(ctx).textTheme.headlineMedium?.copyWith(
                      letterSpacing: 6,
                      color: AppColors.primaryDark,
                    ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await service.revokeShareCodes();
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Partner access revoked')),
                );
              }
            },
            child: const Text('Revoke', style: TextStyle(color: AppColors.error)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.push('/partner');
            },
            child: const Text('Open Partner View'),
          ),
          ElevatedButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: code!));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Partner code copied!')),
              );
            },
            child: const Text('Copy Code'),
          ),
        ],
      ),
    );
  }

  void _showDisclaimerDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Medical Disclaimer'),
        content: const Text(AppConstants.medicalDisclaimer),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  Future<void> _signOut() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final themeMode = ref.watch(themeModeProvider);
    final isDark = themeMode == ThemeMode.dark;

    final profileAsync = ref.watch(userProfileProvider);
    final profile = profileAsync.valueOrNull;
    final authUser = FirebaseAuth.instance.currentUser;

    final name = profile?.name.isNotEmpty == true
        ? profile!.name
        : (authUser?.displayName ?? 'Friend');
    final email = profile?.email.isNotEmpty == true
        ? profile!.email
        : (authUser?.email ?? 'Not signed in');
    final weightKg = profile?.weightKg ?? 60.0;
    final heightCm = profile?.heightCm ?? 160.0;
    final age = profile?.age ?? 28;
    final activityLevel = profile?.activityLevel ?? 'Lightly Active';
    final stepGoal = profile?.stepGoal ?? AppConstants.defaultStepGoal;
    final calorieGoal = profile?.calorieGoal ?? AppConstants.defaultCalorieGoal;
    final proteinGoal = profile?.proteinGoal ?? AppConstants.defaultProteinGoal;
    final carbsGoal = profile?.carbsGoal ?? AppConstants.defaultCarbsGoal;
    final fatGoal = profile?.fatGoal ?? AppConstants.defaultFatGoal;
    final fiberGoal = profile?.fiberGoal ?? AppConstants.defaultFiberGoal;
    final cycleLength =
        profile?.averageCycleLength ?? AppConstants.defaultCycleLength;

    final suggested = CalorieCalculator.suggestNutritionTargets(
      weightKg: weightKg,
      heightCm: heightCm,
      age: age,
      activityLevel: activityLevel,
    );
    final suggestedSteps = switch (activityLevel.toLowerCase()) {
      'sedentary' => 7000,
      'moderately active' => 10000,
      'very active' => 12000,
      _ => 8000,
    };

    final bmi = CalorieCalculator.calculateBMI(weightKg, heightCm);
    final weightDisplay = profile == null
        ? '--'
        : (_useMetricUnits
            ? '${weightKg.toStringAsFixed(1)} kg'
            : '${(weightKg * 2.20462).toStringAsFixed(1)} lbs');
    final heightDisplay = profile == null ? '--' : '${heightCm.round()} cm';
    final bmiDisplay = profile == null ? '--' : bmi.toStringAsFixed(1);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile & Settings'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Sign out',
            onPressed: _signOut,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Card
            AppCard(
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.primaryLight,
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'P',
                      style: textTheme.headlineSmall?.copyWith(
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: textTheme.titleLarge),
                        const SizedBox(height: 2),
                        Text(email, style: textTheme.bodySmall),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () async {
                      final updated = await showDialog<String>(
                        context: context,
                        builder: (ctx) => InputDialog(
                          title: 'Update Name',
                          initialValue: name,
                        ),
                      );
                      if (updated != null && updated.isNotEmpty) {
                        await ref
                            .read(userProfileProvider.notifier)
                            .updateFields(name: updated);
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Stats Row (Weight & Height are tappable to edit)
            Row(
              children: [
                Expanded(
                  child: _StatMiniCard(
                    label: 'Weight',
                    value: weightDisplay,
                    onTap: () => _editWeight(weightKg),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatMiniCard(
                    label: 'Height',
                    value: heightDisplay,
                    onTap: () => _editHeight(heightCm),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatMiniCard(label: 'BMI', value: bmiDisplay),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Goals Section
            const _SectionHeader(title: 'Goals'),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.directions_walk_rounded,
                      color: AppColors.secondaryDark,
                    ),
                    title: const Text('Daily Step Goal'),
                    trailing: Text('$stepGoal steps', style: textTheme.bodySmall),
                    onTap: () => _editNumberGoal(
                      title: 'Daily Step Goal',
                      currentValue: stepGoal,
                      unit: 'steps',
                      helperText:
                          'Based on your "$activityLevel" activity level.',
                      suggestedValue: suggestedSteps.toString(),
                      onSave: (v) async {
                        ref.read(stepsProvider.notifier).setStepGoal(v);
                        await ref
                            .read(userProfileProvider.notifier)
                            .updateFields(stepGoal: v);
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.local_fire_department_rounded,
                      color: AppColors.accent,
                    ),
                    title: const Text('Daily Calorie Goal'),
                    trailing:
                        Text('$calorieGoal kcal', style: textTheme.bodySmall),
                    onTap: () => _editNumberGoal(
                      title: 'Daily Calorie Goal',
                      currentValue: calorieGoal,
                      unit: 'kcal',
                      helperText:
                          'Weight-loss target (~450 kcal deficit below maintenance) for ${weightKg.toStringAsFixed(0)} kg, ${heightCm.round()} cm, age $age & $activityLevel.',
                      suggestedValue: suggested.calories.toString(),
                      onSave: (v) => ref
                          .read(userProfileProvider.notifier)
                          .updateFields(calorieGoal: v),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.pie_chart_rounded,
                      color: AppColors.primaryDark,
                    ),
                    title: const Text('Macro Goals (P / C / F / Fiber)'),
                    trailing: Text(
                      '${proteinGoal}g / ${carbsGoal}g / ${fatGoal}g / ${fiberGoal}g',
                      style: textTheme.bodySmall,
                    ),
                    onTap: () => _editMacroGoals(
                      protein: proteinGoal,
                      carbs: carbsGoal,
                      fat: fatGoal,
                      fiber: fiberGoal,
                      suggested: CalorieCalculator.suggestNutritionTargets(
                        weightKg: weightKg,
                        heightCm: heightCm,
                        age: age,
                        activityLevel: activityLevel,
                        overrideCalories: calorieGoal,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Cycle Settings
            const _SectionHeader(title: 'Cycle Settings'),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.calendar_month_rounded,
                      color: AppColors.primaryDark,
                    ),
                    title: const Text('Average Cycle Length'),
                    trailing:
                        Text('$cycleLength days', style: textTheme.bodySmall),
                    onTap: () => _editNumberGoal(
                      title: 'Average Cycle Length',
                      currentValue: cycleLength,
                      unit: 'days',
                      onSave: (v) => ref
                          .read(userProfileProvider.notifier)
                          .updateFields(averageCycleLength: v.clamp(15, 120)),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.notifications_active_outlined,
                      color: AppColors.primaryDark,
                    ),
                    title: const Text('Gentle Check-in Reminders'),
                    subtitle: const Text(
                      '2:30 PM (after lunch) & 11:30 PM (before sleep)',
                    ),
                    trailing: Switch(
                      value: _notificationsEnabled,
                      onChanged: (v) async {
                        setState(() => _notificationsEnabled = v);
                        if (v) {
                          await NotificationService.instance
                              .scheduleWeekdayRoutine();
                        } else {
                          await NotificationService.instance.cancelAll();
                        }
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.notifications_outlined,
                      color: AppColors.secondaryDark,
                    ),
                    title: const Text('Send Test Notification'),
                    onTap: () async {
                      await NotificationService.instance.sendTestNotification();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Test notification sent!'),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // App Settings
            const _SectionHeader(title: 'App Settings'),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.dark_mode_outlined,
                      color: AppColors.primaryDark,
                    ),
                    title: const Text('Dark Mode'),
                    trailing: Switch(
                      value: isDark,
                      onChanged: (value) {
                        ref.read(themeModeProvider.notifier).state =
                            value ? ThemeMode.dark : ThemeMode.light;
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.monitor_weight_outlined,
                      color: AppColors.secondaryDark,
                    ),
                    title: const Text('Use Metric Units (kg / cm)'),
                    trailing: Switch(
                      value: _useMetricUnits,
                      onChanged: (v) => setState(() => _useMetricUnits = v),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.sync_rounded,
                      color: AppColors.secondaryDark,
                    ),
                    title: const Text('Health Connect & Samsung Health'),
                    trailing: const Icon(Icons.chevron_right_rounded, size: 18),
                    onTap: () => context.push('/steps'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.system_update_rounded,
                      color: AppColors.primaryDark,
                    ),
                    title: const Text('Check for App Update'),
                    subtitle: Text(
                      'v${AppConstants.appVersion} (Build ${AppConstants.appBuildNumber})',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded, size: 18),
                    onTap: () =>
                        AppUpdateService.checkAndPrompt(context, manual: true),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Data Section
            const _SectionHeader(title: 'Data'),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.monitor_weight_outlined,
                      color: AppColors.primaryDark,
                    ),
                    title: const Text('Weight Log & Moving Average'),
                    trailing: const Icon(Icons.chevron_right_rounded, size: 18),
                    onTap: () => context.push('/weight'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.download_rounded,
                      color: AppColors.secondaryDark,
                    ),
                    title: const Text('Export Data (JSON / CSV)'),
                    onTap: _showExportDialog,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.favorite_outline_rounded,
                      color: AppColors.primaryDark,
                    ),
                    title: const Text('Partner View (Read-Only Share)'),
                    trailing: const Icon(Icons.chevron_right_rounded, size: 18),
                    onTap: () => _showPartnerShareDialog(name),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // About Section
            const _SectionHeader(title: 'About'),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.info_outline_rounded),
                    title: const Text('App Version'),
                    trailing: Text(
                      AppConstants.appVersion,
                      style: textTheme.bodySmall,
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.health_and_safety_outlined),
                    title: const Text('Medical Disclaimer'),
                    trailing: const Icon(Icons.chevron_right_rounded, size: 18),
                    onTap: _showDisclaimerDialog,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppColors.primaryDark,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
      ),
    );
  }
}

class _StatMiniCard extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback? onTap;

  const _StatMiniCard({
    required this.label,
    required this.value,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      child: Column(
        children: [
          Text(value, style: textTheme.titleMedium),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: textTheme.bodySmall),
              if (onTap != null) ...[
                const SizedBox(width: 4),
                const Icon(
                  Icons.edit_outlined,
                  size: 12,
                  color: AppColors.primaryDark,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _MacroGoalsDialog extends StatefulWidget {
  final int protein;
  final int carbs;
  final int fat;
  final int fiber;
  final ({int calories, int protein, int carbs, int fat, int fiber}) suggested;

  const _MacroGoalsDialog({
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.fiber,
    required this.suggested,
  });

  @override
  State<_MacroGoalsDialog> createState() => _MacroGoalsDialogState();
}

class _MacroGoalsDialogState extends State<_MacroGoalsDialog> {
  late final TextEditingController _proteinCtrl;
  late final TextEditingController _carbsCtrl;
  late final TextEditingController _fatCtrl;
  late final TextEditingController _fiberCtrl;

  @override
  void initState() {
    super.initState();
    _proteinCtrl = TextEditingController(text: widget.protein.toString());
    _carbsCtrl = TextEditingController(text: widget.carbs.toString());
    _fatCtrl = TextEditingController(text: widget.fat.toString());
    _fiberCtrl = TextEditingController(text: widget.fiber.toString());
  }

  @override
  void dispose() {
    _proteinCtrl.dispose();
    _carbsCtrl.dispose();
    _fatCtrl.dispose();
    _fiberCtrl.dispose();
    super.dispose();
  }

  void _applySuggested() {
    _proteinCtrl.text = widget.suggested.protein.toString();
    _carbsCtrl.text = widget.suggested.carbs.toString();
    _fatCtrl.text = widget.suggested.fat.toString();
    _fiberCtrl.text = widget.suggested.fiber.toString();
  }

  void _save() {
    final p = int.tryParse(_proteinCtrl.text.trim());
    final c = int.tryParse(_carbsCtrl.text.trim());
    final f = int.tryParse(_fatCtrl.text.trim());
    final fib = int.tryParse(_fiberCtrl.text.trim());
    if (p != null &&
        p > 0 &&
        c != null &&
        c > 0 &&
        f != null &&
        f > 0 &&
        fib != null &&
        fib > 0) {
      Navigator.pop(context, (protein: p, carbs: c, fat: f, fiber: fib));
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AlertDialog(
      title: const Text('Daily Macro Goals'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Suggested for your profile & ${widget.suggested.calories} kcal goal: '
              '${widget.suggested.protein}g P · ${widget.suggested.carbs}g C · '
              '${widget.suggested.fat}g F · ${widget.suggested.fiber}g Fiber',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            ActionChip(
              avatar: const Icon(
                Icons.auto_awesome_rounded,
                size: 16,
                color: AppColors.primaryDark,
              ),
              label: const Text('Use Suggested Values'),
              onPressed: _applySuggested,
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _proteinCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Protein',
                suffixText: 'g',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _carbsCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Carbs',
                suffixText: 'g',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _fatCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Fat',
                suffixText: 'g',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _fiberCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Fiber',
                suffixText: 'g',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
