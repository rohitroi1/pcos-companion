import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/calorie_calculator.dart';
import '../../core/utils/date_helpers.dart';
import '../../domain/models/user_profile.dart';
import '../cycle/cycle_provider.dart';
import '../profile/user_profile_provider.dart';
import '../profile/weight_provider.dart';

/// Post-login personal setup form saving profile, initial cycle, and weight to Firestore.
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _weightController = TextEditingController();
  final _heightController = TextEditingController();
  final _ageController = TextEditingController();

  String _dietaryPreference = 'Vegetarian';
  String _activityLevel = 'Lightly Active';
  DateTime _lastPeriodDate = DateTime.now().subtract(const Duration(days: 7));
  double _cycleLength = 30;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (user?.displayName != null && user!.displayName!.isNotEmpty) {
      _nameController.text = user.displayName!;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _weightController.dispose();
    _heightController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  Future<void> _pickLastPeriodDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _lastPeriodDate,
      firstDate: DateTime.now().subtract(const Duration(days: 180)),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _lastPeriodDate = picked);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      context.go('/login');
      return;
    }

    setState(() => _saving = true);
    try {
      final weightKg = double.parse(_weightController.text.trim());
      final heightCm = double.parse(_heightController.text.trim());
      final age = int.parse(_ageController.text.trim());

      // Gentle sustainable calorie goal (TDEE - 250 kcal, floored at 1400)
      final bmr = CalorieCalculator.calculateBMR(weightKg, heightCm, age);
      final tdee = CalorieCalculator.calculateTDEE(bmr, _activityLevel);
      final calorieGoal = (tdee - 250).round().clamp(1400, 2600);
      final proteinGoal = (weightKg * 1.4).round().clamp(60, 140);
      final fatGoal = ((calorieGoal * 0.28) / 9).round();
      final carbsGoal =
          ((calorieGoal - (proteinGoal * 4) - (fatGoal * 9)) / 4).round();

      final now = DateTime.now();
      final profile = UserProfile(
        id: user.uid,
        name: _nameController.text.trim(),
        email: user.email ?? '',
        weightKg: weightKg,
        heightCm: heightCm,
        age: age,
        stepGoal: AppConstants.defaultStepGoal,
        calorieGoal: calorieGoal,
        proteinGoal: proteinGoal,
        carbsGoal: carbsGoal,
        fatGoal: fatGoal,
        dietaryPreference: _dietaryPreference,
        activityLevel: _activityLevel,
        averageCycleLength: _cycleLength.round(),
        lastPeriodStart: _lastPeriodDate,
        createdAt: now,
        updatedAt: now,
      );

      await ref.read(userProfileProvider.notifier).saveProfile(profile);
      await ref.read(cycleProvider.notifier).logPeriod(
            startDate: _lastPeriodDate,
            endDate: _lastPeriodDate.add(const Duration(days: 4)),
            flowIntensity: 'medium',
          );
      await ref.read(weightProvider.notifier).logWeight(weightKg);

      if (mounted) context.go('/');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save profile. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Personalize Your Plan'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Let's get to know you 🌸",
                  style: textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'This helps us personalize calorie estimates and cycle insights.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 24),

                // Name
                Text('What should we call you?', style: textTheme.labelLarge),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(hintText: 'Your first name'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Please enter your name' : null,
                ),
                const SizedBox(height: 18),

                // Weight & Height row
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Current weight', style: textTheme.labelLarge),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _weightController,
                            keyboardType:
                                const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              hintText: '62',
                              suffixText: 'kg',
                            ),
                            validator: (v) {
                              final val = double.tryParse(v ?? '');
                              if (val == null || val < 25 || val > 250) {
                                return 'Enter valid kg';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Height', style: textTheme.labelLarge),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _heightController,
                            keyboardType:
                                const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              hintText: '160',
                              suffixText: 'cm',
                            ),
                            validator: (v) {
                              final val = double.tryParse(v ?? '');
                              if (val == null || val < 100 || val > 230) {
                                return 'Enter valid cm';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Age
                Text('Age', style: textTheme.labelLarge),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _ageController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(hintText: '28'),
                  validator: (v) {
                    final val = int.tryParse(v ?? '');
                    if (val == null || val < 13 || val > 100) {
                      return 'Please enter a valid age';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 22),

                // Dietary Preference
                Text('Dietary Preference', style: textTheme.labelLarge),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AppConstants.dietaryPreferences.map((pref) {
                    final selected = _dietaryPreference == pref;
                    return ChoiceChip(
                      label: Text(pref),
                      selected: selected,
                      selectedColor: AppColors.secondaryLight,
                      onSelected: (_) => setState(() => _dietaryPreference = pref),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 22),

                // Activity Level
                Text('Activity Level', style: textTheme.labelLarge),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AppConstants.activityLevels.map((level) {
                    final selected = _activityLevel == level;
                    return ChoiceChip(
                      label: Text(level),
                      selected: selected,
                      selectedColor: AppColors.primaryLight,
                      onSelected: (_) => setState(() => _activityLevel = level),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 22),

                // Last Period Date
                Text('When did your last period start?', style: textTheme.labelLarge),
                const SizedBox(height: 8),
                InkWell(
                  onTap: _pickLastPeriodDate,
                  borderRadius: BorderRadius.circular(14),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      suffixIcon: Icon(Icons.calendar_today_outlined, size: 20),
                    ),
                    child: Text(DateHelpers.formatDate(_lastPeriodDate)),
                  ),
                ),
                const SizedBox(height: 22),

                // Average Cycle Length
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Approximate cycle length', style: textTheme.labelLarge),
                    Text(
                      '${_cycleLength.round()} days',
                      style: textTheme.titleMedium?.copyWith(
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _cycleLength,
                  min: 20,
                  max: 90,
                  divisions: 70,
                  activeColor: AppColors.primaryDark,
                  label: '${_cycleLength.round()} days',
                  onChanged: (value) => setState(() => _cycleLength = value),
                ),
                Text(
                  "Don't worry if it varies — we adjust for PCOS!",
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: 32),

                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _saving ? null : _submit,
                    child: Text(_saving ? 'Saving...' : 'Continue'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
