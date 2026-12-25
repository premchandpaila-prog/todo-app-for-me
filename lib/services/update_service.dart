import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.currentVersion,
    required this.currentBuildNumber,
    required this.latestVersion,
    required this.latestTag,
    required this.releaseName,
    required this.releaseNotes,
    required this.releaseUrl,
    required this.apkDownloadUrl,
    required this.apkFileName,
    required this.apkSizeBytes,
  });

  final String currentVersion;
  final int currentBuildNumber;
  final String latestVersion;
  final String latestTag;
  final String releaseName;
  final String releaseNotes;
  final String releaseUrl;
  final String? apkDownloadUrl;
  final String? apkFileName;
  final int? apkSizeBytes;

  bool get hasApkAsset => apkDownloadUrl != null && apkDownloadUrl!.isNotEmpty;

  String get formattedSize {
    final bytes = apkSizeBytes;
    if (bytes == null || bytes <= 0) return '';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }
}

enum InstallLaunchResult {
  launched,
  needsPermission,
  unsupportedPlatform,
}

class UpdateService {
  UpdateService({http.Client? client}) : _client = client ?? http.Client();

  static const String repoOwner = 'premchandpaila-prog';
  static const String repoName = 'todo-app-for-me';
  static const String latestReleaseEndpoint =
      'https://api.github.com/repos/$repoOwner/$repoName/releases/latest';
  static const MethodChannel _updaterChannel =
      MethodChannel('com.vesper.vesper_todo/updater');

  static const Set<String> _trustedDownloadHosts = <String>{
    'github.com',
    'objects.githubusercontent.com',
    'release-assets.githubusercontent.com',
  };

  final http.Client _client;

  /// Validates that an update download URL uses HTTPS and comes from GitHub.
  static bool isTrustedHttpsUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return false;
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || uri.scheme.toLowerCase() != 'https') return false;
    final host = uri.host.toLowerCase();
    return _trustedDownloadHosts.contains(host);
  }

  /// Parses semantic version segments from tags like "v1.2.3", "1.2.3+14", etc.
  static List<int> parseSemver(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
      cleaned = cleaned.substring(1);
    }
    final plusIdx = cleaned.indexOf('+');
    if (plusIdx != -1) {
      cleaned = cleaned.substring(0, plusIdx);
    }
    final dashIdx = cleaned.indexOf('-');
    if (dashIdx != -1) {
      cleaned = cleaned.substring(0, dashIdx);
    }
    final parts = cleaned.split('.');
    return List<int>.generate(
      3,
      (i) => i < parts.length ? (int.tryParse(parts[i]) ?? 0) : 0,
    );
  }

  /// Extracts optional `+buildNumber` from a version or tag string.
  static int? parseBuildNumber(String raw) {
    final plusIdx = raw.indexOf('+');
    if (plusIdx == -1) return null;
    final suffix = raw.substring(plusIdx + 1).trim();
    return int.tryParse(suffix);
  }

  /// Returns true strictly when [remoteTag] represents a newer release than
  /// [currentVersion] (+ [currentBuildNumber]).
  static bool isNewerVersion({
    required String remoteTag,
    required String currentVersion,
    required int currentBuildNumber,
  }) {
    final remote = parseSemver(remoteTag);
    final current = parseSemver(currentVersion);
    for (var i = 0; i < 3; i++) {
      if (remote[i] != current[i]) {
        return remote[i] > current[i];
      }
    }
    final remoteBuild = parseBuildNumber(remoteTag);
    if (remoteBuild != null && remoteBuild > currentBuildNumber) {
      return true;
    }
    return false;
  }

  /// Checks GitHub's latest release. Returns null when up-to-date, offline,
  /// rate-limited, or when no release is published yet.
  Future<AppUpdateInfo?> checkForUpdate({bool throwOnError = false}) async {
    try {
      final pkg = await PackageInfo.fromPlatform();
      final currentVersion = pkg.version;
      final currentBuild = int.tryParse(pkg.buildNumber) ?? 1;

      final response = await _client
          .get(
            Uri.parse(latestReleaseEndpoint),
            headers: const {
              'Accept': 'application/vnd.github+json',
              'X-GitHub-Api-Version': '2022-11-28',
            },
          )
          .timeout(const Duration(seconds: 7));

      if (response.statusCode == 404) {
        return null; // No published release yet.
      }
      if (response.statusCode != 200) {
        if (throwOnError) {
          throw Exception('Update check returned HTTP ${response.statusCode}.');
        }
        return null;
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (data['draft'] == true || data['prerelease'] == true) {
        return null;
      }

      final tag = (data['tag_name'] as String? ?? '').trim();
      if (tag.isEmpty) return null;

      if (!isNewerVersion(
        remoteTag: tag,
        currentVersion: currentVersion,
        currentBuildNumber: currentBuild,
      )) {
        return null;
      }

      final assets = (data['assets'] as List<dynamic>? ?? []);
      String? apkUrl;
      String? apkName;
      int? apkSize;

      for (final rawAsset in assets) {
        final asset = rawAsset as Map<String, dynamic>;
        final name = (asset['name'] as String? ?? '').trim();
        final url = (asset['browser_download_url'] as String? ?? '').trim();
        if (name.toLowerCase().endsWith('.apk') && isTrustedHttpsUrl(url)) {
          apkUrl = url;
          apkName = name;
          apkSize = (asset['size'] as num?)?.toInt();
          break;
        }
      }

      final releaseUrl = (data['html_url'] as String? ?? '').trim();
      final normalizedVersion =
          tag.startsWith('v') || tag.startsWith('V') ? tag.substring(1) : tag;

      return AppUpdateInfo(
        currentVersion: currentVersion,
        currentBuildNumber: currentBuild,
        latestVersion: normalizedVersion,
        latestTag: tag,
        releaseName: (data['name'] as String? ?? '').trim().isNotEmpty
            ? (data['name'] as String).trim()
            : 'Vesper $tag',
        releaseNotes: (data['body'] as String? ?? '').trim().isNotEmpty
            ? (data['body'] as String).trim()
            : 'Performance improvements and bug fixes.',
        releaseUrl: isTrustedHttpsUrl(releaseUrl)
            ? releaseUrl
            : 'https://github.com/$repoOwner/$repoName/releases/latest',
        apkDownloadUrl: apkUrl,
        apkFileName: apkName,
        apkSizeBytes: apkSize,
      );
    } catch (_) {
      if (throwOnError) rethrow;
      return null;
    }
  }

  /// Downloads the verified HTTPS APK into the app's private cache/updates dir.
  Future<File> downloadUpdateApk(
    AppUpdateInfo info, {
    required void Function(double progress) onProgress,
  }) async {
    final url = info.apkDownloadUrl;
    if (!isTrustedHttpsUrl(url)) {
      throw const FormatException('Untrusted or non-HTTPS APK download URL.');
    }

    final cacheDir = await getTemporaryDirectory();
    final updatesDir = Directory('${cacheDir.path}/updates');
    if (!await updatesDir.exists()) {
      await updatesDir.create(recursive: true);
    }

    // Remove older cached APKs to keep storage clean.
    await for (final entity in updatesDir.list()) {
      if (entity is File && entity.path.toLowerCase().endsWith('.apk')) {
        try {
          await entity.delete();
        } catch (_) {}
      }
    }

    final safeFileName = (info.apkFileName ?? 'vesper-update.apk')
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final targetFile = File('${updatesDir.path}/$safeFileName');

    final request = http.Request('GET', Uri.parse(url!));
    final streamed = await _client.send(request).timeout(
          const Duration(minutes: 2),
        );

    if (streamed.statusCode != 200) {
      throw HttpException('Download failed with HTTP ${streamed.statusCode}.');
    }

    final contentLength = streamed.contentLength ?? info.apkSizeBytes ?? 0;
    var received = 0;
    final sink = targetFile.openWrite();

    try {
      await for (final chunk in streamed.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (contentLength > 0) {
          onProgress((received / contentLength).clamp(0.0, 1.0));
        }
      }
      await sink.flush();
      await sink.close();
    } catch (e) {
      await sink.close();
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      rethrow;
    }

    onProgress(1.0);
    return targetFile;
  }

  /// Launches Android's standard installation confirmation UI using FileProvider.
  Future<InstallLaunchResult> installApk(File apkFile) async {
    if (kIsWeb || !Platform.isAndroid) {
      return InstallLaunchResult.unsupportedPlatform;
    }
    final status = await _updaterChannel.invokeMethod<String>(
      'installApk',
      {'path': apkFile.path},
    );
    if (status == 'needs_permission') {
      return InstallLaunchResult.needsPermission;
    }
    return InstallLaunchResult.launched;
  }
}
