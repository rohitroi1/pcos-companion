import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../core/theme/app_colors.dart';
import '../../data/gemini/gemini_workout_service.dart';
import '../../data/local/chat_history_store.dart';
import '../../domain/models/workout.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/confirm_delete_dialog.dart';
import '../profile/user_profile_provider.dart';
import 'workout_provider.dart';

class _WorkoutChatMessage {
  final bool isUser;
  final String text;
  final String? badge;
  final DateTime timestamp;

  _WorkoutChatMessage({
    required this.isUser,
    required this.text,
    this.badge,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'isUser': isUser,
        'text': text,
        'badge': badge,
        'ts': timestamp.toIso8601String(),
      };

  factory _WorkoutChatMessage.fromJson(Map<String, dynamic> json) {
    return _WorkoutChatMessage(
      isUser: json['isUser'] as bool? ?? false,
      text: json['text'] as String? ?? '',
      badge: json['badge'] as String?,
      timestamp: DateTime.tryParse(json['ts'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

/// AI Workout chat card that auto-logs splits from defaults (e.g., Chest + Biceps = 60m, 4+4 variations).
class WorkoutAiChatCard extends ConsumerStatefulWidget {
  const WorkoutAiChatCard({super.key});

  @override
  ConsumerState<WorkoutAiChatCard> createState() => _WorkoutAiChatCardState();
}

class _WorkoutAiChatCardState extends ConsumerState<WorkoutAiChatCard> {
  static const String _historyKey = 'chat_history_workout_ai';
  static const List<String> _quickSplits = [
    'Chest + Biceps',
    'Back + Triceps',
    'Shoulders + Abs',
    'Legs Day',
    'Brisk Walk',
  ];

  final TextEditingController _controller = TextEditingController();
  final GeminiWorkoutService _gemini = GeminiWorkoutService();
  final SpeechToText _speech = SpeechToText();
  final List<_WorkoutChatMessage> _messages = [];

  bool _isSending = false;
  bool _speechInitialized = false;
  bool _isListening = false;
  String _voiceLocaleId = 'en_IN';
  String _baseVoicePrefix = '';

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _speech.stop();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final saved = await ChatHistoryStore.load(_historyKey);
    if (!mounted || saved.isEmpty) return;
    setState(() {
      _messages
        ..clear()
        ..addAll(saved.map(_WorkoutChatMessage.fromJson));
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
                'Microphone unavailable. Check mic permissions in Android settings.',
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
        final exact = locales.where(
          (l) => l.localeId.toLowerCase() == _voiceLocaleId.toLowerCase(),
        );
        final prefix = locales.where(
          (l) =>
              l.localeId.toLowerCase().startsWith('${langPrefix}_') ||
              l.localeId.toLowerCase().startsWith('$langPrefix-'),
        );
        if (exact.isNotEmpty) {
          resolvedLocale = exact.first.localeId;
        } else if (prefix.isNotEmpty) {
          resolvedLocale = prefix.first.localeId;
        } else {
          resolvedLocale = null;
        }
      }

      _baseVoicePrefix = _controller.text.trim();
      setState(() => _isListening = true);

      await _speech.listen(
        localeId: resolvedLocale,
        listenFor: const Duration(seconds: 40),
        pauseFor: const Duration(seconds: 3),
        listenOptions: SpeechListenOptions(partialResults: true),
        onResult: (result) {
          if (!mounted) return;
          final spoken = result.recognizedWords.trim();
          final combined =
              _baseVoicePrefix.isEmpty ? spoken : '$_baseVoicePrefix $spoken';
          _controller.value = TextEditingValue(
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
      }
    }
  }

  Future<void> _send([String? override]) async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
    }

    final text = (override ?? _controller.text).trim();
    if (text.isEmpty || _isSending) return;

    final recentChat = _messages
        .reversed
        .take(6)
        .toList()
        .reversed
        .map((m) => '${m.isUser ? "User" : "Assistant"}: ${m.text}')
        .toList();

    _controller.clear();
    setState(() {
      _messages.add(_WorkoutChatMessage(isUser: true, text: text));
      _isSending = true;
    });
    _saveHistory();

    try {
      final workoutState = ref.read(workoutProvider);
      final weightKg =
          ref.read(userProfileProvider).valueOrNull?.weightKg ?? 62.0;

      final result = await _gemini.analyzeWorkout(
        message: text,
        recentChatContext: recentChat,
        recentWorkouts: workoutState.workouts.take(5).toList(),
      );

      String? badge;
      if (result.action == 'update_workout' &&
          workoutState.workouts.isNotEmpty) {
        final targetId = result.targetWorkoutId;
        final existing = (targetId != null && targetId.isNotEmpty)
            ? workoutState.workouts.cast<Workout?>().firstWhere(
                  (w) => w?.id == targetId,
                  orElse: () => workoutState.workouts.first,
                )!
            : workoutState.workouts.first;

        final updatedCalories = WorkoutNotifier.estimateCalories(
          type: result.type,
          weightKg: weightKg,
          durationMinutes: result.durationMinutes,
          intensity: result.intensity,
        );

        await ref.read(workoutProvider.notifier).updateWorkout(
              existing.copyWith(
                type: result.type,
                durationMinutes: result.durationMinutes,
                intensity: result.intensity,
                exercises: result.exercises.isNotEmpty
                    ? result.exercises
                    : existing.exercises,
                caloriesBurned: updatedCalories,
                notes: result.notes ?? existing.notes,
              ),
            );
        badge =
            'Updated · ${result.durationMinutes}m · ${updatedCalories.round()} kcal burned';
      } else if (result.action == 'log') {
        final logged = await ref.read(workoutProvider.notifier).logWorkout(
              date: DateTime.now(),
              type: result.type,
              durationMinutes: result.durationMinutes,
              intensity: result.intensity,
              weightKg: weightKg,
              exercises: result.exercises,
              notes: result.notes ?? text,
            );
        badge =
            'Logged · ${logged.durationMinutes}m (${logged.exercises.length} exercises) · ${logged.caloriesBurned.round()} kcal';
      }

      if (!mounted) return;
      setState(() {
        _messages.add(
          _WorkoutChatMessage(
            isUser: false,
            text: result.reply,
            badge: badge,
          ),
        );
        _isSending = false;
      });
      _saveHistory();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          _WorkoutChatMessage(
            isUser: false,
            text: 'Could not log right now ($e). Please try again.',
          ),
        );
        _isSending = false;
      });
      _saveHistory();
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AppCard(
      title: 'AI Workout Assistant',
      icon: Icons.auto_awesome_rounded,
      iconColor: AppColors.accent,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: _isListening
                ? null
                : () => setState(() {
                      _voiceLocaleId =
                          _voiceLocaleId == 'en_IN' ? 'hi_IN' : 'en_IN';
                    }),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Text(
                _voiceLocaleId == 'hi_IN' ? 'हिंदी' : 'EN/Hinglish',
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.accentDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          if (_messages.isNotEmpty)
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () async {
                final ok = await showConfirmDeleteDialog(
                  context,
                  title: 'Clear workout chat?',
                  message:
                      'This will remove your saved AI workout chat messages.',
                  confirmLabel: 'Clear',
                );
                if (!ok || !mounted) return;
                setState(() => _messages.clear());
                unawaited(ChatHistoryStore.clear(_historyKey));
              },
              child: const Text('Clear'),
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Say a split like "Chest + Biceps" (assumes 60 min · 4 chest + 4 biceps variations), ask questions, or speak in English, Hindi, or Hinglish.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _quickSplits
                  .map(
                    (split) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(split, style: textTheme.labelSmall),
                        onPressed: _isSending ? null : () => _send(split),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          if (_messages.isNotEmpty) ...[
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _messages.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, idx) {
                  final m = _messages[idx];
                  return Align(
                    alignment:
                        m.isUser ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.78,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: m.isUser
                            ? (isDark
                                ? AppColors.surfaceDark
                                : AppColors.background)
                            : AppColors.accentLight.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.text, style: textTheme.bodySmall),
                          if (m.badge != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              '✓ ${m.badge}',
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.accentDark,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    hintText: _isListening
                        ? 'Listening (${_voiceLocaleId == 'hi_IN' ? 'हिंदी' : 'EN/Hinglish'})...'
                        : 'e.g. "Chest + Biceps" or "Back + Triceps 45m"',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: _isListening ? 'Stop voice input' : 'Speak workout',
                style: _isListening
                    ? IconButton.styleFrom(
                        backgroundColor: AppColors.error.withValues(alpha: 0.14),
                        foregroundColor: AppColors.error,
                      )
                    : null,
                icon: Icon(
                  _isListening ? Icons.mic_rounded : Icons.mic_none_rounded,
                ),
                onPressed: _isSending ? null : _toggleListening,
              ),
              const SizedBox(width: 4),
              IconButton.filled(
                onPressed: _isSending ? null : () => _send(),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.white,
                ),
                icon: _isSending
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
