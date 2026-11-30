import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/router/app_router.dart';
import 'data/notifications/notification_service.dart';
import 'features/profile/partner_service.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  final savedPartnerCode = await PartnerService.getSavedPartnerCode();

  runApp(
    ProviderScope(
      overrides: [
        savedPartnerCodeProvider.overrideWithValue(savedPartnerCode),
      ],
      child: const PcosCompanionApp(),
    ),
  );

  // Schedule local reminders non-blocking after UI attaches so startup never hangs or fails.
  unawaited(
    NotificationService.instance
        .scheduleWeekdayRoutine()
        .catchError((_) {}),
  );
}
