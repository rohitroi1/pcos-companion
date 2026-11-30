import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/firestore/user_repository.dart';
import '../../domain/models/user_profile.dart';

/// Streams the current Firebase Auth user.
final authStateProvider = StreamProvider<User?>((ref) {
  return FirebaseAuth.instance.authStateChanges();
});

/// Provides [UserRepository] instance.
final userRepositoryProvider = Provider<UserRepository>((ref) {
  return UserRepository();
});

/// State holding the signed-in user's [UserProfile] from Firestore.
class UserProfileNotifier extends StateNotifier<AsyncValue<UserProfile?>> {
  final UserRepository _repository;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<UserProfile?>? _profileSub;

  UserProfileNotifier(this._repository) : super(const AsyncValue.loading()) {
    _init();
  }

  void _init() {
    if (Firebase.apps.isEmpty) {
      state = const AsyncValue.data(null);
      return;
    }
    final current = FirebaseAuth.instance.currentUser;
    if (current != null) {
      _subscribeProfile(current.uid);
    } else {
      state = const AsyncValue.data(null);
    }

    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        _subscribeProfile(user.uid);
      } else {
        _profileSub?.cancel();
        _profileSub = null;
        state = const AsyncValue.data(null);
      }
    });
  }

  void _subscribeProfile(String uid) {
    _profileSub?.cancel();
    state = const AsyncValue.loading();
    _profileSub = _repository.watchProfile(uid).listen(
      (profile) {
        state = AsyncValue.data(profile);
      },
      onError: (Object e, StackTrace st) {
        state = AsyncValue.error(e, st);
      },
    );
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _profileSub?.cancel();
    super.dispose();
  }

  Future<void> loadProfile(String uid) async {
    _subscribeProfile(uid);
  }

  Future<void> saveProfile(UserProfile profile) async {
    state = AsyncValue.data(profile);
    await _repository.saveProfile(profile);
  }

  Future<void> updateFields({
    String? name,
    double? weightKg,
    double? heightCm,
    int? stepGoal,
    int? calorieGoal,
    int? proteinGoal,
    int? carbsGoal,
    int? fatGoal,
    int? fiberGoal,
    int? averageCycleLength,
  }) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final updated = current.copyWith(
      name: name,
      weightKg: weightKg,
      heightCm: heightCm,
      stepGoal: stepGoal,
      calorieGoal: calorieGoal,
      proteinGoal: proteinGoal,
      carbsGoal: carbsGoal,
      fatGoal: fatGoal,
      fiberGoal: fiberGoal,
      averageCycleLength: averageCycleLength,
      updatedAt: DateTime.now(),
    );
    await saveProfile(updated);
  }
}

/// Global Riverpod provider for the signed-in user's profile.
final userProfileProvider =
    StateNotifierProvider<UserProfileNotifier, AsyncValue<UserProfile?>>((ref) {
  return UserProfileNotifier(ref.watch(userRepositoryProvider));
});
