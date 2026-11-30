import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/cycle/cycle_screen.dart';
import '../../features/cycle/pcos_chat_screen.dart';
import '../../features/dashboard/app_shell.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/nutrition/nutrition_chat_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/onboarding/setup_screen.dart';
import '../../features/profile/login_screen.dart';
import '../../features/profile/partner_view_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/profile/weight_log_screen.dart';
import '../../features/steps/steps_screen.dart';
import '../../features/workout/workout_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

/// Holds a persisted Partner Code loaded at startup so partners stay logged in.
final savedPartnerCodeProvider = Provider<String?>((ref) => null);

/// Riverpod provider exposing the application's [GoRouter].
final appRouterProvider = Provider<GoRouter>((ref) {
  final user =
      Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
  final isSignedIn = user != null && !user.isAnonymous;
  final savedCode = ref.watch(savedPartnerCodeProvider);
  final initialLocation = isSignedIn
      ? '/'
      : (savedCode != null && savedCode.isNotEmpty ? '/partner' : '/onboarding');
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/setup',
        builder: (context, state) => const SetupScreen(),
      ),
      GoRoute(
        path: '/steps',
        builder: (context, state) => const StepsScreen(),
      ),
      GoRoute(
        path: '/weight',
        builder: (context, state) => const WeightLogScreen(),
      ),
      GoRoute(
        path: '/pcos-chat',
        builder: (context, state) => const PcosChatScreen(),
      ),
      GoRoute(
        path: '/partner',
        builder: (context, state) => PartnerViewScreen(
          initialCode: state.uri.queryParameters['code'],
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/cycle',
                builder: (context, state) => const CycleScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/nutrition',
                builder: (context, state) => const NutritionChatScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/workout',
                builder: (context, state) => const WorkoutScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
