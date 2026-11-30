import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';

/// Metadata for an available Android APK update.
class AppUpdateInfo {
  final int buildNumber;
  final String versionName;
  final String apkUrl;
  final String notes;

  const AppUpdateInfo({
    required this.buildNumber,
    required this.versionName,
    required this.apkUrl,
    this.notes = '',
  });
}

/// Checks GitHub Releases / version.json / Firestore for newer APK releases
/// and prompts the user to download the APK directly on their Android device.
abstract final class AppUpdateService {
  static const String _versionJsonUrl =
      'https://raw.githubusercontent.com/rohitroi1/pcos-companion/main/version.json';
  static const String _githubReleaseApi =
      'https://api.github.com/repos/rohitroi1/pcos-companion/releases/latest';
  static const MethodChannel _channel =
      MethodChannel('com.pcoscompanion.pcos_companion/widgets');

  static bool _checkedThisSession = false;

  /// Checks for a newer Android release and shows a prompt dialog if found.
  static Future<void> checkAndPrompt(
    BuildContext context, {
    bool manual = false,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    if (!manual && _checkedThisSession) return;
    _checkedThisSession = true;

    final info = await checkForUpdate();
    if (!context.mounted) return;

    if (info == null) {
      if (manual) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You are already on the latest version!'),
          ),
        );
      }
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Update Available 🌸'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Version ${info.versionName} (Build ${info.buildNumber}) is ready on GitHub.',
              style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            if (info.notes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(info.notes, style: Theme.of(ctx).textTheme.bodySmall),
            ],
            const SizedBox(height: 8),
            Text(
              'Tap Download Update to download the new APK and install it over the app.',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Later'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              Navigator.pop(ctx);
              await openDownloadUrl(info.apkUrl);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryDark,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('Download Update'),
          ),
        ],
      ),
    );
  }

  /// Fetches update metadata; returns null if up-to-date or unreachable.
  static Future<AppUpdateInfo?> checkForUpdate() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;

    final fromGithubRelease = await _checkGithubLatestRelease();
    if (fromGithubRelease != null &&
        fromGithubRelease.buildNumber > AppConstants.appBuildNumber) {
      return fromGithubRelease;
    }

    final fromVersionJson = await _checkVersionJson();
    if (fromVersionJson != null &&
        fromVersionJson.buildNumber > AppConstants.appBuildNumber) {
      return fromVersionJson;
    }

    final fromFirestore = await _checkFirestore();
    if (fromFirestore != null &&
        fromFirestore.buildNumber > AppConstants.appBuildNumber) {
      return fromFirestore;
    }

    return null;
  }

  static Future<AppUpdateInfo?> _checkGithubLatestRelease() async {
    try {
      final raw = await _httpGet(_githubReleaseApi);
      if (raw == null) return null;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final tag = (data['tag_name'] as String?) ?? '';
      // Tag format e.g. v1.0.0+8 or build-8
      final match = RegExp(r'\+(\d+)$|(\d+)$').firstMatch(tag);
      final build = match != null
          ? int.tryParse(match.group(1) ?? match.group(2) ?? '') ?? 0
          : 0;

      String? apkUrl;
      final assets = (data['assets'] as List<dynamic>?) ?? const [];
      for (final a in assets) {
        if (a is Map<String, dynamic>) {
          final name = (a['name'] as String? ?? '').toLowerCase();
          if (name.endsWith('.apk')) {
            apkUrl = a['browser_download_url'] as String?;
            break;
          }
        }
      }
      if (apkUrl == null || build <= 0) return null;
      return AppUpdateInfo(
        buildNumber: build,
        versionName: tag.replaceFirst(RegExp(r'^v'), ''),
        apkUrl: apkUrl,
        notes: (data['body'] as String? ?? '').trim(),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<AppUpdateInfo?> _checkVersionJson() async {
    try {
      final raw = await _httpGet(_versionJsonUrl);
      if (raw == null) return null;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final build = (data['buildNumber'] as num?)?.toInt() ?? 0;
      final apkUrl = (data['apkUrl'] as String?)?.trim() ?? '';
      if (build <= 0 || apkUrl.isEmpty) return null;
      return AppUpdateInfo(
        buildNumber: build,
        versionName: (data['versionName'] as String?) ?? '1.0.0',
        apkUrl: apkUrl,
        notes: (data['notes'] as String?) ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  static Future<AppUpdateInfo?> _checkFirestore() async {
    if (Firebase.apps.isEmpty) return null;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('appConfig')
          .doc('latest')
          .get();
      if (!doc.exists || doc.data() == null) return null;
      final data = doc.data()!;
      final build = (data['buildNumber'] as num?)?.toInt() ?? 0;
      final apkUrl = (data['apkUrl'] as String?)?.trim() ?? '';
      if (build <= 0 || apkUrl.isEmpty) return null;
      return AppUpdateInfo(
        buildNumber: build,
        versionName: (data['versionName'] as String?) ?? '1.0.0',
        apkUrl: apkUrl,
        notes: (data['notes'] as String?) ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  static Future<String?> _httpGet(String url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set('Accept', 'application/vnd.github+json');
      req.headers.set('User-Agent', 'PCOS-Companion-App');
      final res = await req.close();
      if (res.statusCode != 200) return null;
      return await res.transform(utf8.decoder).join();
    } finally {
      client.close();
    }
  }

  /// Opens [url] in the Android browser so the APK downloads immediately.
  static Future<void> openDownloadUrl(String url) async {
    try {
      await _channel.invokeMethod<void>('openUrl', {'url': url});
    } catch (_) {}
  }
}
