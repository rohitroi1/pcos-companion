import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';

class _OnboardingPageData {
  final String emoji;
  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;

  const _OnboardingPageData({
    required this.emoji,
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
  });
}

/// Multi-page onboarding flow introducing PCOS Companion's core features.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const List<_OnboardingPageData> _pages = [
    _OnboardingPageData(
      emoji: '🌸',
      icon: Icons.local_florist_rounded,
      accentColor: AppColors.primary,
      title: 'Welcome to PCOS Companion',
      subtitle:
          'Your personal health companion, designed with PCOS in mind — warm, supportive, and tailored to your rhythm.',
    ),
    _OnboardingPageData(
      emoji: '🗓️',
      icon: Icons.calendar_month_rounded,
      accentColor: AppColors.primaryDark,
      title: 'Track Your Cycle',
      subtitle:
          'Log periods, symptoms, and get predictions tailored for irregular cycles instead of rigid 28-day assumptions.',
    ),
    _OnboardingPageData(
      emoji: '🥗',
      icon: Icons.auto_awesome_rounded,
      accentColor: AppColors.secondaryDark,
      title: 'AI-Powered Nutrition',
      subtitle:
          'Snap a photo of your meal or type what you ate — from dal & roti to avocado toast — and get instant calories & PCOS tips.',
    ),
    _OnboardingPageData(
      emoji: '💪',
      icon: Icons.directions_walk_rounded,
      accentColor: AppColors.accent,
      title: 'Stay Active, Your Way',
      subtitle:
          'Log workouts, sync steps automatically from Health Connect, and get gentle phase-aware exercise suggestions.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _nextOrStart() {
    if (_currentPage < _pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    } else {
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isLastPage = _currentPage == _pages.length - 1;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.primaryLight.withValues(alpha: 0.3),
              AppColors.background,
              Colors.white,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Top bar with Skip button
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton.icon(
                      onPressed: () => context.push('/partner'),
                      icon: const Icon(Icons.favorite_outline_rounded, size: 16),
                      label: const Text('Partner View'),
                    ),
                    if (!isLastPage)
                      TextButton(
                        onPressed: () => context.go('/login'),
                        child: Text(
                          'Skip',
                          style: textTheme.labelLarge?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      )
                    else
                      const SizedBox(height: 48),
                  ],
                ),
              ),

              // PageView
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _pages.length,
                  onPageChanged: (index) {
                    setState(() => _currentPage = index);
                  },
                  itemBuilder: (context, index) {
                    final page = _pages[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 140,
                            height: 140,
                            decoration: BoxDecoration(
                              color: page.accentColor.withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: index == 0
                                  ? Text(
                                      page.emoji,
                                      style: const TextStyle(fontSize: 64),
                                    )
                                  : Icon(
                                      page.icon,
                                      size: 68,
                                      color: page.accentColor,
                                    ),
                            ),
                          ),
                          const SizedBox(height: 40),
                          Text(
                            page.title,
                            textAlign: TextAlign.center,
                            style: textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            page.subtitle,
                            textAlign: TextAlign.center,
                            style: textTheme.bodyLarge?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Dot indicators + CTA button
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_pages.length, (index) {
                        final isActive = index == _currentPage;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          height: 8,
                          width: isActive ? 24 : 8,
                          decoration: BoxDecoration(
                            color: isActive
                                ? AppColors.primaryDark
                                : AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 28),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        onPressed: _nextOrStart,
                        child: Text(isLastPage ? 'Get Started' : 'Continue'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
