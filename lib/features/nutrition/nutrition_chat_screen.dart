import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/pcos_food_suggestions.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_helpers.dart';
import '../../data/gemini/gemini_food_service.dart';
import '../../domain/models/meal_entry.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/confirm_delete_dialog.dart';
import '../../shared/widgets/macro_bar.dart';
import '../../shared/widgets/progress_ring.dart';
import '../cycle/cycle_provider.dart';
import '../profile/user_profile_provider.dart';
import 'edit_meal_sheet.dart';
import 'nutrition_provider.dart';

/// Phase 4: AI Nutrition Chatbot & Daily Meal/Macro Log.
class NutritionChatScreen extends ConsumerStatefulWidget {
  const NutritionChatScreen({super.key});

  @override
  ConsumerState<NutritionChatScreen> createState() =>
      _NutritionChatScreenState();
}

class _NutritionChatScreenState extends ConsumerState<NutritionChatScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _picker = ImagePicker();
  final SpeechToText _speech = SpeechToText();

  Uint8List? _pendingImageBytes;
  String? _pendingMimeType;
  DateTime _selectedLogDate = DateTime.now();
  DateTime _selectedMealsDay = DateTime.now();
  DateTime _focusedMealsDay = DateTime.now();
  CalendarFormat _mealsCalendarFormat = CalendarFormat.twoWeeks;
  String _selectedSuggestionCategory = 'All';
  int _planRotationOffset = 0;
  final Set<String> _expandedMealIds = <String>{};
  bool _speechInitialized = false;
  bool _isListening = false;
  String _voiceLocaleId = 'en_IN';
  String _baseVoicePrefix = '';

  static const List<String> _quickPrompts = [
    '2 rotis with palak paneer',
    '1 bowl poha with peanuts',
    'Aaj lunch mein dal chawal aur dahi',
    'Masala dosa with sambar',
  ];

  @override
  void dispose() {
    _speech.stop();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _detectImageMimeType(Uint8List bytes, String? rawMime, String name) {
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xD8) {
      return 'image/jpeg';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    final lower = (rawMime ?? '').toLowerCase().trim();
    if (lower == 'image/jpg') return 'image/jpeg';
    if (lower == 'image/jpeg' ||
        lower == 'image/png' ||
        lower == 'image/webp' ||
        lower == 'image/heic' ||
        lower == 'image/heif') {
      return lower;
    }
    final ext = name.toLowerCase();
    if (ext.endsWith('.png')) return 'image/png';
    if (ext.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 90,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      setState(() {
        _pendingImageBytes = bytes;
        _pendingMimeType = _detectImageMimeType(bytes, file.mimeType, file.name);
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not access camera/gallery')),
        );
      }
    }
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }

    try {
      if (!_speechInitialized) {
        _speechInitialized = await _speech.initialize(
          onStatus: (status) {
            if (!mounted) return;
            if (status == 'done' || status == 'notListening') {
              setState(() => _isListening = false);
            }
          },
          onError: (err) {
            if (!mounted) return;
            setState(() => _isListening = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Voice input error: ${err.errorMsg}')),
            );
          },
        );
      }

      if (!_speechInitialized) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Microphone / speech recognition unavailable. Please check mic permissions.',
              ),
            ),
          );
        }
        return;
      }

      String? resolvedLocale = _voiceLocaleId;
      final locales = await _speech.locales();
      if (locales.isNotEmpty) {
        final langPrefix = _voiceLocaleId.split('_').first;
        final exactMatch = locales.where(
          (l) => l.localeId.toLowerCase() == _voiceLocaleId.toLowerCase(),
        );
        final prefixMatch = locales.where(
          (l) => l.localeId.toLowerCase().startsWith('${langPrefix}_') ||
              l.localeId.toLowerCase().startsWith('$langPrefix-'),
        );
        if (exactMatch.isNotEmpty) {
          resolvedLocale = exactMatch.first.localeId;
        } else if (prefixMatch.isNotEmpty) {
          resolvedLocale = prefixMatch.first.localeId;
        } else {
          resolvedLocale = null;
        }
      }

      _baseVoicePrefix = _textController.text.trim();
      setState(() => _isListening = true);

      await _speech.listen(
        localeId: resolvedLocale,
        listenFor: const Duration(seconds: 45),
        pauseFor: const Duration(seconds: 3),
        listenOptions: SpeechListenOptions(partialResults: true),
        onResult: (result) {
          if (!mounted) return;
          final spoken = result.recognizedWords.trim();
          final combined =
              _baseVoicePrefix.isEmpty ? spoken : '$_baseVoicePrefix $spoken';
          _textController.value = TextEditingValue(
            text: combined,
            selection: TextSelection.collapsed(offset: combined.length),
          );
          if (result.finalResult) {
            setState(() => _isListening = false);
          }
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() => _isListening = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not start voice input')),
        );
      }
    }
  }

  Future<void> _send([String? overrideText]) async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
    }
    final text = overrideText ?? _textController.text;
    final img = _pendingImageBytes;
    final mime = _pendingMimeType;

    if (text.trim().isEmpty && img == null) return;

    _textController.clear();
    setState(() {
      _pendingImageBytes = null;
      _pendingMimeType = null;
    });

    await ref.read(nutritionProvider.notifier).sendFoodMessage(
          text: text,
          imageBytes: img,
          mimeType: mime,
          logDate: DateHelpers.isToday(_selectedLogDate)
              ? DateTime.now()
              : DateTime(
                  _selectedLogDate.year,
                  _selectedLogDate.month,
                  _selectedLogDate.day,
                  DateTime.now().hour,
                  DateTime.now().minute,
                ),
        );

    if (_scrollController.hasClients) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    }
  }

  String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  Future<void> _editMeal(MealEntry meal) async {
    final latest = ref
            .read(nutritionProvider)
            .meals
            .cast<MealEntry?>()
            .firstWhere((m) => m?.id == meal.id, orElse: () => meal) ??
        meal;
    final updated = await showEditMealSheet(context, latest);
    if (updated != null && mounted) {
      await ref.read(nutritionProvider.notifier).updateMeal(updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nutritionState = ref.watch(nutritionProvider);

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('AI Food Assistant'),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'AI Chat'),
              Tab(text: 'Meals & Macros'),
              Tab(text: 'Suggested Food'),
              Tab(text: 'Foods to Avoid'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildChatTab(context, nutritionState),
            _buildMealsTab(context, nutritionState),
            _buildSuggestedFoodTab(context),
            _buildFoodsToAvoidTab(context),
          ],
        ),
      ),
    );
  }

  Widget _buildChatTab(BuildContext context, NutritionState state) {
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        // Chat Messages (reverse: true keeps the latest messages anchored at the bottom on open)
        Expanded(
          child: Builder(
            builder: (context) {
              final totalCount =
                  state.messages.length + (state.isAnalyzing ? 1 : 0);
              return ListView.builder(
                controller: _scrollController,
                reverse: true,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                itemCount: totalCount,
                itemBuilder: (context, revIndex) {
                  if (state.isAnalyzing && revIndex == 0) {
                    return _TypingBubble(isDark: isDark);
                  }
                  final msgIndex = state.messages.length -
                      1 -
                      (state.isAnalyzing ? revIndex - 1 : revIndex);
                  final msg = state.messages[msgIndex];
                  return _ChatBubble(
                    message: msg,
                    isDark: isDark,
                    onEditMeal: msg.loggedMeal != null
                        ? () => _editMeal(msg.loggedMeal!)
                        : null,
                  );
                },
              );
            },
          ),
        ),

        // Quick Prompts when chat just started
        if (state.messages.length <= 1)
          SizedBox(
            height: 40,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: _quickPrompts.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final prompt = _quickPrompts[idx];
                return ActionChip(
                  label: Text(prompt, style: textTheme.bodySmall),
                  onPressed: state.isAnalyzing ? null : () => _send(prompt),
                );
              },
            ),
          ),

        // Pending image preview
        if (_pendingImageBytes != null)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            alignment: Alignment.centerLeft,
            child: Stack(
              children: [
                GestureDetector(
                  onTap: () =>
                      _openFullScreenImage(context, _pendingImageBytes!),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      _pendingImageBytes!,
                      width: 72,
                      height: 72,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                Positioned(
                  top: 2,
                  right: 2,
                  child: GestureDetector(
                    onTap: () => setState(() {
                      _pendingImageBytes = null;
                      _pendingMimeType = null;
                    }),
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      padding: const EdgeInsets.all(2),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

        // Log date selector & voice language toggle
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Row(
            children: [
              ActionChip(
                avatar: const Icon(Icons.calendar_today_outlined, size: 15),
                label: Text(
                  DateHelpers.isToday(_selectedLogDate)
                      ? 'Logging for: Today'
                      : 'Logging for: ${DateHelpers.formatShortDate(_selectedLogDate)}',
                  style: textTheme.bodySmall,
                ),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedLogDate,
                    firstDate: DateTime.now().subtract(const Duration(days: 90)),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) {
                    setState(() => _selectedLogDate = picked);
                  }
                },
              ),
              const SizedBox(width: 8),
              ActionChip(
                avatar: const Icon(Icons.translate_rounded, size: 15),
                label: Text(
                  _voiceLocaleId == 'hi_IN' ? 'Voice: हिंदी' : 'Voice: Hinglish',
                  style: textTheme.bodySmall,
                ),
                onPressed: _isListening
                    ? null
                    : () => setState(() {
                          _voiceLocaleId =
                              _voiceLocaleId == 'en_IN' ? 'hi_IN' : 'en_IN';
                        }),
              ),
            ],
          ),
        ),

        // Input Bar
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 12, 12),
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
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.camera_alt_outlined),
                  tooltip: 'Take meal photo',
                  onPressed: state.isAnalyzing
                      ? null
                      : () => _pickImage(ImageSource.camera),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.photo_library_outlined),
                  tooltip: 'Choose from gallery',
                  onPressed: state.isAnalyzing
                      ? null
                      : () => _pickImage(ImageSource.gallery),
                ),
                Expanded(
                  child: TextField(
                    controller: _textController,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    minLines: 1,
                    maxLines: 5,
                    decoration: InputDecoration(
                      hintText: _isListening
                          ? 'Listening (${_voiceLocaleId == 'hi_IN' ? 'हिंदी' : 'EN / Hinglish'})...'
                          : _pendingImageBytes != null
                              ? 'Add notes (EN / Hindi / Hinglish)...'
                              : 'Speak or type (EN / Hindi / Hinglish)...',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: _isListening ? 'Stop voice input' : 'Speak meal log',
                  style: _isListening
                      ? IconButton.styleFrom(
                          backgroundColor:
                              AppColors.error.withValues(alpha: 0.14),
                          foregroundColor: AppColors.error,
                        )
                      : null,
                  icon: Icon(
                    _isListening ? Icons.mic_rounded : Icons.mic_none_rounded,
                  ),
                  onPressed: state.isAnalyzing ? null : _toggleListening,
                ),
                const SizedBox(width: 4),
                IconButton.filled(
                  onPressed: state.isAnalyzing ? null : () => _send(),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.send_rounded, size: 20),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMealsTab(BuildContext context, NutritionState state) {
    final textTheme = Theme.of(context).textTheme;
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final calorieGoal = profile?.calorieGoal ?? AppConstants.defaultCalorieGoal;
    final proteinGoal =
        (profile?.proteinGoal ?? AppConstants.defaultProteinGoal).toDouble();
    final carbsGoal =
        (profile?.carbsGoal ?? AppConstants.defaultCarbsGoal).toDouble();
    final fatGoal =
        (profile?.fatGoal ?? AppConstants.defaultFatGoal).toDouble();
    final fiberGoal = profile?.fiberGoal ?? AppConstants.defaultFiberGoal;

    bool sameDay(DateTime a, DateTime b) =>
        a.year == b.year && a.month == b.month && a.day == b.day;

    final selectedMeals =
        state.meals.where((m) => sameDay(m.date, _selectedMealsDay)).toList();
    final selCal = selectedMeals.fold(0.0, (s, m) => s + m.totalCalories);
    final selProt = selectedMeals.fold(0.0, (s, m) => s + m.protein);
    final selCarbs = selectedMeals.fold(0.0, (s, m) => s + m.carbs);
    final selFat = selectedMeals.fold(0.0, (s, m) => s + m.fat);
    final selFiber = selectedMeals.fold(0.0, (s, m) => s + m.fiber);
    final progress = (selCal / calorieGoal).clamp(0.0, 1.0);

    // Compute 30-day logged average
    final cutoff30 = DateTime.now().subtract(const Duration(days: 30));
    final meals30 = state.meals.where((m) => !m.date.isBefore(cutoff30));
    final daysMap30 = <String, double>{};
    for (final m in meals30) {
      final key = DateHelpers.formatIsoDate(m.date);
      daysMap30[key] = (daysMap30[key] ?? 0) + m.totalCalories;
    }
    final avg30Cal = daysMap30.isEmpty
        ? 0
        : (daysMap30.values.reduce((a, b) => a + b) / daysMap30.length).round();

    final dayTitle = DateHelpers.isToday(_selectedMealsDay)
        ? "Today's Nutrition"
        : 'Nutrition · ${DateHelpers.formatShortDate(_selectedMealsDay)}';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Calendar for browsing past weeks & months
          AppCard(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
            child: TableCalendar<Object?>(
              firstDay: DateTime.now().subtract(const Duration(days: 365)),
              lastDay: DateTime.now(),
              focusedDay: _focusedMealsDay,
              calendarFormat: _mealsCalendarFormat,
              availableCalendarFormats: const {
                CalendarFormat.month: 'Month',
                CalendarFormat.twoWeeks: '2 Weeks',
              },
              onFormatChanged: (f) => setState(() => _mealsCalendarFormat = f),
              daysOfWeekHeight: 26,
              rowHeight: 40,
              selectedDayPredicate: (day) => sameDay(day, _selectedMealsDay),
              onDaySelected: (selected, focused) {
                setState(() {
                  _selectedMealsDay = selected;
                  _focusedMealsDay = focused;
                });
              },
              eventLoader: (day) =>
                  state.meals.any((m) => sameDay(m.date, day)) ? [1] : const [],
              headerStyle: HeaderStyle(
                titleCentered: true,
                titleTextStyle: textTheme.titleSmall!,
                formatButtonShowsNext: false,
              ),
              calendarStyle: CalendarStyle(
                outsideDaysVisible: false,
                todayDecoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.25),
                  shape: BoxShape.circle,
                ),
                selectedDecoration: const BoxDecoration(
                  color: AppColors.secondaryDark,
                  shape: BoxShape.circle,
                ),
                markerDecoration: const BoxDecoration(
                  color: AppColors.primaryDark,
                  shape: BoxShape.circle,
                ),
                markersMaxCount: 1,
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Daily Calorie Ring + Macros Card
          AppCard(
            title: dayTitle,
            icon: Icons.pie_chart_rounded,
            iconColor: AppColors.secondaryDark,
            trailing: daysMap30.isNotEmpty
                ? Text(
                    '30d avg: $avg30Cal kcal',
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                : null,
            child: Column(
              children: [
                Row(
                  children: [
                    ProgressRing(
                      progress: progress,
                      size: 92,
                      strokeWidth: 9,
                      primaryColor: AppColors.secondaryDark,
                      secondaryColor: AppColors.secondary,
                      child: Text(
                        '${(progress * 100).round()}%',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${selCal.round()} kcal',
                            style: textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'of $calorieGoal kcal daily goal',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                MacroBar(
                  label: 'Protein',
                  current: selProt,
                  goal: proteinGoal,
                  color: AppColors.secondaryDark,
                ),
                const SizedBox(height: 12),
                MacroBar(
                  label: 'Carbs',
                  current: selCarbs,
                  goal: carbsGoal,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 12),
                MacroBar(
                  label: 'Fat',
                  current: selFat,
                  goal: fatGoal,
                  color: AppColors.accent,
                ),
                const SizedBox(height: 12),
                MacroBar(
                  label: 'Fiber',
                  current: selFiber,
                  goal: fiberGoal.toDouble(),
                  color: AppColors.secondary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Text(
            DateHelpers.isToday(_selectedMealsDay)
                ? 'Logged Meals Today'
                : 'Meals on ${DateHelpers.formatShortDate(_selectedMealsDay)}',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          if (selectedMeals.isEmpty)
            AppCard(
              child: Text(
                DateHelpers.isToday(_selectedMealsDay)
                    ? 'No meals logged yet today — switch to AI Chat to snap a photo or type what you ate!'
                    : 'No meals logged on ${DateHelpers.formatShortDate(_selectedMealsDay)}.',
              ),
            )
          else
            ...selectedMeals.map((meal) {
              final hasDetails = meal.items.isNotEmpty ||
                  (meal.pcosNotes?.trim().isNotEmpty ?? false) ||
                  (meal.suggestion?.trim().isNotEmpty ?? false);
              final isExpanded =
                  hasDetails && _expandedMealIds.contains(meal.id);

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  padding: const EdgeInsets.all(16),
                  onTap: hasDetails
                      ? () => setState(() {
                            if (isExpanded) {
                              _expandedMealIds.remove(meal.id);
                            } else {
                              _expandedMealIds.add(meal.id);
                            }
                          })
                      : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.secondaryLight
                                  .withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _capitalize(meal.mealType),
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.secondaryDark,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            DateHelpers.formatTime(meal.date),
                            style: textTheme.bodySmall,
                          ),
                          if (meal.isManuallyEdited) ...[
                            const SizedBox(width: 6),
                            Text(
                              '· Edited',
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.textHint,
                              ),
                            ),
                          ],
                          const Spacer(),
                          Text(
                            '${meal.totalCalories.round()} kcal',
                            style: textTheme.titleMedium?.copyWith(
                              color: AppColors.accentDark,
                            ),
                          ),
                          if (hasDetails) ...[
                            const SizedBox(width: 4),
                            Icon(
                              isExpanded
                                  ? Icons.expand_less_rounded
                                  : Icons.expand_more_rounded,
                              size: 20,
                              color: AppColors.textHint,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(meal.description, style: textTheme.bodyLarge),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'P: ${meal.protein.round()}g · C: ${meal.carbs.round()}g · F: ${meal.fat.round()}g · Fib: ${meal.fiber.round()}g',
                              style: textTheme.bodySmall,
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () => _editMeal(meal),
                            child: Text(
                              'Edit',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.secondaryDark,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          InkWell(
                            onTap: () async {
                              final confirmed = await showConfirmDeleteDialog(
                                context,
                                title: 'Remove meal log?',
                                message:
                                    'Remove "${meal.description}" (${meal.totalCalories.round()} kcal)?',
                              );
                              if (!confirmed) return;
                              await ref
                                  .read(nutritionProvider.notifier)
                                  .deleteMeal(meal.id);
                            },
                            child: Text(
                              'Remove',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.textHint,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (isExpanded) ...[
                        const Divider(height: 20),
                        if (meal.items.isNotEmpty) ...[
                          Text(
                            'Item Breakdown',
                            style: textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.secondaryDark,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ...meal.items.map(
                            (item) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.quantity.trim().isNotEmpty
                                              ? '${item.name} (${item.quantity})'
                                              : item.name,
                                          style: textTheme.bodyMedium?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '${item.calories.round()} kcal',
                                        style: textTheme.bodySmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.accentDark,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'P: ${item.protein.round()}g · C: ${item.carbs.round()}g · F: ${item.fat.round()}g · Fib: ${item.fiber.round()}g',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: AppColors.textHint,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        if (meal.pcosNotes != null &&
                            meal.pcosNotes!.trim().isNotEmpty) ...[
                          if (meal.items.isNotEmpty) const SizedBox(height: 4),
                          Text(
                            meal.pcosNotes!,
                            style: textTheme.bodySmall,
                          ),
                        ],
                        if (meal.suggestion != null &&
                            meal.suggestion!.trim().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.secondaryLight
                                  .withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '💡 Suggestion: ${meal.suggestion}',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.secondaryDark,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildSuggestedFoodTab(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final currentPhase = ref.watch(cycleProvider).prediction.currentPhase;
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final targetCal = profile?.calorieGoal ?? AppConstants.defaultCalorieGoal;
    final targetP = profile?.proteinGoal ?? AppConstants.defaultProteinGoal;
    final targetC = profile?.carbsGoal ?? AppConstants.defaultCarbsGoal;
    final targetF = profile?.fatGoal ?? AppConstants.defaultFatGoal;
    final targetFib = profile?.fiberGoal ?? AppConstants.defaultFiberGoal;

    const baseCal = 1630;
    final scale = (targetCal / baseCal).clamp(0.85, 1.35);

    const categories = ['All', 'Breakfast', 'Lunch & Dinner', 'Snacks & Drinks'];

    final now = DateTime.now();
    final dayOfYear = now.difference(DateTime(now.year, 1, 1)).inDays;
    final activePlan =
        PcosFoodSuggestions.planForDay(dayOfYear + _planRotationOffset);

    final baseFiltered = PcosFoodSuggestions.items.where((item) {
      if (_selectedSuggestionCategory == 'All') return true;
      return item.category == _selectedSuggestionCategory;
    }).toList();
    final shift = baseFiltered.isEmpty
        ? 0
        : (dayOfYear + _planRotationOffset) % baseFiltered.length;
    final rotated = [
      ...baseFiltered.sublist(shift),
      ...baseFiltered.sublist(0, shift),
    ];
    final filtered = rotated
      ..sort((a, b) {
        final aMatch = a.bestPhase == currentPhase ? 0 : 1;
        final bMatch = b.bestPhase == currentPhase ? 0 : 1;
        return aMatch.compareTo(bMatch);
      });

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Full-Day Diet Plan matched to her Calorie & Macro Goals
          AppCard(
            title: 'Your Full-Day PCOS Diet Plan',
            icon: Icons.restaurant_menu_rounded,
            iconColor: AppColors.primaryDark,
            trailing: TextButton.icon(
              onPressed: () => setState(() => _planRotationOffset++),
              icon: const Icon(Icons.shuffle_rounded, size: 16),
              label: const Text('Shuffle'),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tailored to your $targetCal kcal goal · ${targetP}g P · ${targetC}g C · ${targetF}g F · ${targetFib}g Fiber (rotates daily + 1 scoop Whole Truth Protein).',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                ...activePlan.map((slot) {
                  final scaledCal = (slot.calories * scale).round();
                  final scaledP = (slot.protein * scale).round();
                  final scaledC = (slot.carbs * scale).round();
                  final scaledF = (slot.fat * scale).round();
                  final scaledFib = (slot.fiber * scale).round();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.background.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            slot.timeLabel,
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(slot.mealName, style: textTheme.titleMedium),
                          const SizedBox(height: 4),
                          Text(slot.portionDetails, style: textTheme.bodySmall),
                          const SizedBox(height: 4),
                          Text(
                            '$scaledCal kcal · ${scaledP}g P · ${scaledC}g C · ${scaledF}g F · ${scaledFib}g Fiber',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.secondaryDark,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            slot.pcosBenefit,
                            style: textTheme.bodySmall?.copyWith(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Text(
            'More Recipes & Swaps 🌿',
            style: textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'Everyday home-cooked & Indian ingredients chosen for insulin balance and hormone support.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 12),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: categories.map((cat) {
                final selected = _selectedSuggestionCategory == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(cat),
                    selected: selected,
                    selectedColor: AppColors.secondaryLight,
                    onSelected: (_) =>
                        setState(() => _selectedSuggestionCategory = cat),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),

          ...filtered.map((item) {
            final isPhaseMatch = item.bestPhase == currentPhase;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(item.name, style: textTheme.titleMedium),
                        ),
                        if (isPhaseMatch)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'Great for your phase',
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.primaryDark,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.category} · ${item.approxNutrition}',
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.secondaryDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Why for PCOS:',
                      style: textTheme.labelLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(item.whyPcos, style: textTheme.bodySmall),
                    const SizedBox(height: 8),
                    Text(
                      'Quick Recipe:',
                      style: textTheme.labelLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(item.quickRecipe, style: textTheme.bodySmall),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildFoodsToAvoidTab(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  color: AppColors.accentDark,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Limiting these foods helps reduce insulin spikes, inflammation, and hormonal cravings — no perfection required, just smart swaps!',
                    style: textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ...PcosFoodSuggestions.foodsToAvoid.map((item) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          color: AppColors.accentDark,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(item.name, style: textTheme.titleMedium),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.category,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.accentDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text('Why limit with PCOS', style: textTheme.labelLarge),
                    const SizedBox(height: 2),
                    Text(item.whyAvoid, style: textTheme.bodySmall),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.secondary.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Better Swap ✓',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.secondaryDark,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(item.betterSwap, style: textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  final NutritionChatMessage message;
  final bool isDark;
  final VoidCallback? onEditMeal;

  const _ChatBubble({
    required this.message,
    required this.isDark,
    this.onEditMeal,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isUser = message.isUser;
    final bubbleBg = isUser
        ? (isDark ? AppColors.surfaceDark : Colors.white)
        : (isDark
            ? AppColors.secondaryDark.withValues(alpha: 0.22)
            : AppColors.secondaryLight.withValues(alpha: 0.42));

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(14),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.84,
        ),
        decoration: BoxDecoration(
          color: bubbleBg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isUser ? 18 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 18),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.imageBytes != null) ...[
              GestureDetector(
                onTap: () => _openFullScreenImage(context, message.imageBytes!),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(
                        message.imageBytes!,
                        height: 160,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.zoom_in_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'View',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            Text(message.text, style: textTheme.bodyMedium),
            if (message.loggedMeal != null) ...[
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${message.isUpdate ? 'Updated' : 'Auto-logged as'} ${message.loggedMeal!.mealType[0].toUpperCase()}${message.loggedMeal!.mealType.substring(1)}',
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.secondaryDark,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (onEditMeal != null) ...[
                    const SizedBox(width: 10),
                    InkWell(
                      onTap: onEditMeal,
                      child: Text(
                        'Edit',
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.accentDark,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
            if (message.analysis != null) ...[
              const SizedBox(height: 12),
              _AnalysisSummaryCard(analysis: message.analysis!),
            ],
          ],
        ),
      ),
    );
  }
}

class _AnalysisSummaryCard extends StatelessWidget {
  final FoodAnalysisResult analysis;

  const _AnalysisSummaryCard({required this.analysis});

  Color _giColor(String gi) {
    return switch (gi) {
      'low' => AppColors.success,
      'high' => AppColors.error,
      _ => AppColors.warning,
    };
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final giColor = _giColor(analysis.glycemicIndex);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? AppColors.surfaceDark
            : Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${analysis.totalCalories.round()} kcal',
                style: textTheme.titleLarge?.copyWith(
                  color: AppColors.accentDark,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: giColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'GI: ${analysis.glycemicIndex.toUpperCase()}',
                  style: textTheme.labelSmall?.copyWith(
                    color: giColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Protein ${analysis.totalProtein.round()}g · Carbs ${analysis.totalCarbs.round()}g · Fat ${analysis.totalFat.round()}g · Fiber ${analysis.totalFiber.round()}g',
            style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (analysis.items.isNotEmpty) ...[
            const Divider(height: 16),
            ...analysis.items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${item.name} (${item.quantity})',
                            style: textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          '${item.calories.round()} kcal',
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'P ${item.protein.round()}g · C ${item.carbs.round()}g · F ${item.fat.round()}g · Fib ${item.fiber.round()}g',
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.textHint,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (analysis.suggestion != null &&
              analysis.suggestion!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '💡 Swap idea: ${analysis.suggestion}',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.secondaryDark,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  final bool isDark;

  const _TypingBubble({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.secondaryDark.withValues(alpha: 0.22)
              : AppColors.secondaryLight.withValues(alpha: 0.42),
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
            Text('Analyzing your meal...'),
          ],
        ),
      ),
    );
  }
}

void _openFullScreenImage(BuildContext context, Uint8List bytes) {
  showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (ctx) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Center(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.5,
              child: Image.memory(bytes, fit: BoxFit.contain),
            ),
          ),
          Positioned(
            top: MediaQuery.paddingOf(ctx).top + 8,
            right: 12,
            child: IconButton.filled(
              style: IconButton.styleFrom(
                backgroundColor: Colors.black54,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx),
              icon: const Icon(Icons.close_rounded),
              tooltip: 'Close',
            ),
          ),
        ],
      ),
    ),
  );
}
