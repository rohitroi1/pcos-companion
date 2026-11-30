import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Controls light/dark theme mode across the app.
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.light);
