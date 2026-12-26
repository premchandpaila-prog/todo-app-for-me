import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum UpdateStatus {
  checking,
  available,
  downloading,
  verifying,
  readyToInstall,
  installPending,
  updated,
  failed,
  retryAvailable,
}

class UpdateDownloadProgress {
  const UpdateDownloadProgress({
    required this.receivedBytes,
    required this.totalBytes,
    required this.fraction,
  });

  final int receivedBytes;
  final int totalBytes;
  final double fraction;

  String get receivedLabel => formatBytes(receivedBytes);
  String get totalLabel => totalBytes > 0 ? formatBytes(totalBytes) : '';

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0.0 MB';
    final mb = bytes / (1024 * 1024);
    if (mb < 0.1) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    return '${mb.toStringAsFixed(1)} MB';
  }
}

class ApkVerificationResult {
  const ApkVerificationResult({
    required this.valid,
    this.sha256,
    this.packageName,
    this.versionCode,
    this.versionName,
    this.errorCode,
    this.errorMessage,
  });

  final bool valid;
  final String? sha256;
  final String? packageName;
  final int? versionCode;
  final String? versionName;
  final String? errorCode;
  final String? errorMessage;

  factory ApkVerificationResult.fromMap(Map<Object?, Object?> map) {
    return ApkVerificationResult(
      valid: map['valid'] == true,
      sha256: map['sha256'] as String?,
      packageName: map['packageName'] as String?,
      versionCode: (map['versionCode'] as num?)?.toInt(),
      versionName: map['versionName'] as String?,
      errorCode: map['errorCode'] as String?,
      errorMessage: map['errorMessage'] as String?,
    );
  }
}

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
    this.latestVersionCode,
    this.sha256,
    this.releaseDate,
  });

  final String currentVersion;
  final int currentBuildNumber;
  final String latestVersion;
  final String latestTag;
  final int? latestVersionCode;
  final String releaseName;
  final String releaseNotes;
  final String releaseUrl;
  final String? apkDownloadUrl;
  final String? apkFileName;
  final int? apkSizeBytes;
  final String? sha256;
  final DateTime? releaseDate;

  bool get hasApkAsset => apkDownloadUrl != null && apkDownloadUrl!.isNotEmpty;

  String get formattedSize {
    final bytes = apkSizeBytes;
    if (bytes == null || bytes <= 0) return '';
    return UpdateDownloadProgress.formatBytes(bytes);
  }

  String get versionIdentifier =>
      latestVersionCode != null ? '$latestVersion+$latestVersionCode' : latestVersion;
}

class DownloadCancelToken {
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void cancel() {
    _cancelled = true;
  }
}

class DownloadCancelledException implements Exception {
  const DownloadCancelledException();
  @override
  String toString() => 'Download cancelled.';
}

class ApkValidationException implements Exception {
  const ApkValidationException(this.message, {this.code});
  final String message;
  final String? code;
  @override
  String toString() => message;
}

enum InstallLaunchResult {
  launched,
  needsPermission,
  unsupportedPlatform,
}

class UpdateService {
  UpdateService({http.Client? client}) : _client = client ?? http.Client();

  /// Configurable via `--dart-define=RELEASES_REPO=owner/releases-repo`.
  /// Defaults to the current repository, and can be pointed to a separate
  /// public releases-only repository without exposing private source code.
  static const String releasesRepo = String.fromEnvironment(
    'RELEASES_REPO',
    defaultValue: 'premchandpaila-prog/todo-app-for-me',
  );

  static String get latestReleaseEndpoint =>
      'https://api.github.com/repos/$releasesRepo/releases/latest';

  static const MethodChannel _updaterChannel =
      MethodChannel('com.vesper.vesper_todo/updater');

  static const Set<String> _trustedDownloadHosts = <String>{
    'github.com',
    'objects.githubusercontent.com',
    'release-assets.githubusercontent.com',
  };

  static const Duration autoCheckMinInterval = Duration(minutes: 30);
  static const Duration remindLaterDuration = Duration(hours: 24);

  static const String _prefLastCheckedMs = 'vesper_update_last_checked_ms';
  static const String _prefSnoozedKey = 'vesper_update_snoozed_key';
  static const String _prefSnoozedUntilMs = 'vesper_update_snoozed_until_ms';
  static const String _prefLastInstalledCode = 'vesper_update_last_installed_code';
  static const String _prefLastInstalledVersion =
      'vesper_update_last_installed_version';

  final http.Client _client;
  final Set<String> _dismissedThisSession = <String>{};
  bool _isCheckInFlight = false;
  bool _isDownloadInFlight = false;

  AppUpdateInfo? _lastKnownUpdate;
  DateTime? _lastCheckedAt;
  String? _lastError;

  AppUpdateInfo? get lastKnownUpdate => _lastKnownUpdate;
  DateTime? get lastCheckedAt => _lastCheckedAt;
  String? get lastError => _lastError;
  bool get isDownloadInFlight => _isDownloadInFlight;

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

  /// Returns true strictly when remote version/versionCode is newer than installed.
  static bool isNewerVersion({
    required String remoteTag,
    required String currentVersion,
    required int currentBuildNumber,
    int? remoteVersionCode,
  }) {
    final effectiveRemoteCode = remoteVersionCode ?? parseBuildNumber(remoteTag);
    if (effectiveRemoteCode != null) {
      return effectiveRemoteCode > currentBuildNumber;
    }

    final remote = parseSemver(remoteTag);
    final current = parseSemver(currentVersion);
    for (var i = 0; i < 3; i++) {
      if (remote[i] != current[i]) {
        return remote[i] > current[i];
      }
    }
    return false;
  }

  static String? extractSha256FromText(String text) {
    final match = RegExp(r'\b[a-fA-F0-9]{64}\b').firstMatch(text);
    return match?.group(0)?.toLowerCase();
  }

  /// Parses an [AppUpdateInfo] from GitHub release JSON and optional
  /// `update-metadata.json` payload. Returns null for drafts, prereleases,
  /// or non-newer versions.
  static AppUpdateInfo? parseReleasePayload({
    required Map<String, dynamic> releaseData,
    required String currentVersion,
    required int currentBuildNumber,
    Map<String, dynamic>? metadataJson,
  }) {
    if (releaseData['draft'] == true || releaseData['prerelease'] == true) {
      return null;
    }

    final tag = (releaseData['tag_name'] as String? ?? '').trim();
    final metaVersionName = (metadataJson?['versionName'] as String? ?? '').trim();
    final metaVersionCode = (metadataJson?['versionCode'] as num?)?.toInt();

    final effectiveTag = tag.isNotEmpty
        ? tag
        : (metaVersionName.isNotEmpty ? 'v$metaVersionName' : '');
    if (effectiveTag.isEmpty) return null;

    if (!isNewerVersion(
      remoteTag: effectiveTag,
      currentVersion: currentVersion,
      currentBuildNumber: currentBuildNumber,
      remoteVersionCode: metaVersionCode,
    )) {
      return null;
    }

    final assets = (releaseData['assets'] as List<dynamic>? ?? []);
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

    final metaApkUrl = (metadataJson?['apkDownloadUrl'] as String? ?? '').trim();
    if (apkUrl == null && isTrustedHttpsUrl(metaApkUrl)) {
      apkUrl = metaApkUrl;
    }
    apkName ??= (metadataJson?['apkFileName'] as String?)?.trim();
    apkSize ??= (metadataJson?['apkSizeBytes'] as num?)?.toInt();

    final body = (releaseData['body'] as String? ?? '').trim();
    final metaSha = (metadataJson?['sha256'] as String?)?.trim().toLowerCase();
    final sha256 = (metaSha != null && metaSha.length == 64)
        ? metaSha
        : extractSha256FromText(body);

    final metaNotes = (metadataJson?['releaseNotes'] as String? ?? '').trim();
    final cleanNotes = metaNotes.isNotEmpty
        ? metaNotes
        : (body.isNotEmpty
            ? body.split('\n---').first.trim()
            : 'Performance improvements and bug fixes.');

    final releaseDateRaw = (metadataJson?['releaseDate'] as String?) ??
        (releaseData['published_at'] as String?);
    final releaseDate =
        releaseDateRaw != null ? DateTime.tryParse(releaseDateRaw) : null;

    final releaseUrl = (releaseData['html_url'] as String? ?? '').trim();
    final normalizedVersion = metaVersionName.isNotEmpty
        ? metaVersionName
        : (effectiveTag.startsWith('v') || effectiveTag.startsWith('V')
                ? effectiveTag.substring(1)
                : effectiveTag)
            .split('+')
            .first;

    final releaseName = (releaseData['name'] as String? ?? '').trim();

    return AppUpdateInfo(
      currentVersion: currentVersion,
      currentBuildNumber: currentBuildNumber,
      latestVersion: normalizedVersion,
      latestTag: effectiveTag,
      latestVersionCode: metaVersionCode ?? parseBuildNumber(effectiveTag),
      releaseName:
          releaseName.isNotEmpty ? releaseName : 'Vesper v$normalizedVersion',
      releaseNotes: cleanNotes,
      releaseUrl: isTrustedHttpsUrl(releaseUrl)
          ? releaseUrl
          : 'https://github.com/$releasesRepo/releases/latest',
      apkDownloadUrl: apkUrl,
      apkFileName: apkName,
      apkSizeBytes: apkSize,
      sha256: sha256,
      releaseDate: releaseDate,
    );
  }

  Future<PackageInfo> getInstalledPackageInfo() => PackageInfo.fromPlatform();

  Future<DateTime?> loadLastCheckedAt() async {
    final prefs = await SharedPreferences.getInstance();
    final ms = prefs.getInt(_prefLastCheckedMs);
    if (ms == null) return null;
    _lastCheckedAt = DateTime.fromMillisecondsSinceEpoch(ms);
    return _lastCheckedAt;
  }

  Future<void> _saveLastCheckedAt(DateTime time) async {
    _lastCheckedAt = time;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefLastCheckedMs, time.millisecondsSinceEpoch);
  }

  /// Snoozes automatic prompts for [info] until [remindLaterDuration] passes.
  Future<void> remindMeLater(AppUpdateInfo info) async {
    final key = info.versionIdentifier;
    _dismissedThisSession.add(key);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefSnoozedKey, key);
    await prefs.setInt(
      _prefSnoozedUntilMs,
      DateTime.now().add(remindLaterDuration).millisecondsSinceEpoch,
    );
  }

  void markDismissedForSession(AppUpdateInfo info) {
    _dismissedThisSession.add(info.versionIdentifier);
  }

  Future<bool> shouldShowAutoPopup(AppUpdateInfo info) async {
    final key = info.versionIdentifier;
    if (_dismissedThisSession.contains(key)) return false;

    final prefs = await SharedPreferences.getInstance();
    final snoozedKey = prefs.getString(_prefSnoozedKey);
    final snoozedUntilMs = prefs.getInt(_prefSnoozedUntilMs);
    if (snoozedKey == key && snoozedUntilMs != null) {
      final until = DateTime.fromMillisecondsSinceEpoch(snoozedUntilMs);
      if (DateTime.now().isBefore(until)) {
        return false;
      }
    }
    return true;
  }

  Future<bool> shouldRunAutoCheck() async {
    final last = await loadLastCheckedAt();
    if (last == null) return true;
    return DateTime.now().difference(last) >= autoCheckMinInterval;
  }

  /// Detects if the installed versionCode increased since the previous launch.
  /// Cleans up obsolete cached APKs and returns the new version string if upgraded.
  Future<String?> detectPostUpdateSuccess() async {
    try {
      final pkg = await PackageInfo.fromPlatform();
      final currentCode = int.tryParse(pkg.buildNumber) ?? 1;
      final currentVersion = pkg.version;

      final prefs = await SharedPreferences.getInstance();
      final previousCode = prefs.getInt(_prefLastInstalledCode);

      await prefs.setInt(_prefLastInstalledCode, currentCode);
      await prefs.setString(_prefLastInstalledVersion, currentVersion);

      if (previousCode != null && currentCode > previousCode) {
        await cleanupCachedApks();
        await prefs.remove(_prefSnoozedKey);
        await prefs.remove(_prefSnoozedUntilMs);
        return currentVersion;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> cleanupCachedApks({String? keepPath}) async {
    if (kIsWeb) return;
    try {
      final cacheDir = await getTemporaryDirectory();
      final updatesDir = Directory('${cacheDir.path}/updates');
      if (!await updatesDir.exists()) return;

      await for (final entity in updatesDir.list()) {
        if (entity is File &&
            (entity.path.toLowerCase().endsWith('.apk') ||
                entity.path.toLowerCase().endsWith('.part'))) {
          if (keepPath != null && entity.path == keepPath) continue;
          try {
            await entity.delete();
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  /// Checks GitHub's latest stable release.
  /// For automatic checks, respects [autoCheckMinInterval] unless [force] is true.
  Future<AppUpdateInfo?> checkForUpdate({
    bool throwOnError = false,
    bool force = false,
  }) async {
    if (_isCheckInFlight) return _lastKnownUpdate;
    if (!force && !await shouldRunAutoCheck()) {
      return _lastKnownUpdate;
    }

    _isCheckInFlight = true;
    _lastError = null;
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
          .timeout(const Duration(seconds: 8));

      await _saveLastCheckedAt(DateTime.now());

      if (response.statusCode == 404) {
        _lastKnownUpdate = null;
        return null; // No public release published yet.
      }
      if (response.statusCode == 403 || response.statusCode == 429) {
        _lastError = 'GitHub API rate limit reached. Try again later.';
        if (throwOnError) throw Exception(_lastError);
        return null;
      }
      if (response.statusCode != 200) {
        _lastError = 'Update check failed (HTTP ${response.statusCode}).';
        if (throwOnError) throw Exception(_lastError);
        return null;
      }

      final releaseData = jsonDecode(response.body) as Map<String, dynamic>;
      Map<String, dynamic>? metadataJson;

      final assets = (releaseData['assets'] as List<dynamic>? ?? []);
      for (final rawAsset in assets) {
        final asset = rawAsset as Map<String, dynamic>;
        final name = (asset['name'] as String? ?? '').trim();
        final url = (asset['browser_download_url'] as String? ?? '').trim();
        if (name == 'update-metadata.json' && isTrustedHttpsUrl(url)) {
          try {
            final metaResp = await _client
                .get(Uri.parse(url))
                .timeout(const Duration(seconds: 6));
            if (metaResp.statusCode == 200) {
              metadataJson = jsonDecode(metaResp.body) as Map<String, dynamic>;
            }
          } catch (_) {
            // Fall back cleanly to GitHub release JSON fields.
          }
          break;
        }
      }

      final info = parseReleasePayload(
        releaseData: releaseData,
        currentVersion: currentVersion,
        currentBuildNumber: currentBuild,
        metadataJson: metadataJson,
      );
      _lastKnownUpdate = info;
      return info;
    } catch (e) {
      _lastError = 'Could not reach update server. Check your connection.';
      if (throwOnError) rethrow;
      return null;
    } finally {
      _isCheckInFlight = false;
    }
  }

  /// Downloads the verified HTTPS APK into the app's private cache/updates dir.
  /// Reuses an existing verified file for the same release if already present.
  Future<File> downloadUpdateApk(
    AppUpdateInfo info, {
    required void Function(UpdateDownloadProgress progress) onProgress,
    DownloadCancelToken? cancelToken,
  }) async {
    if (_isDownloadInFlight) {
      throw StateError('A download is already in progress.');
    }
    final url = info.apkDownloadUrl;
    if (!isTrustedHttpsUrl(url)) {
      throw const FormatException('Untrusted or non-HTTPS APK download URL.');
    }

    _isDownloadInFlight = true;
    try {
      final cacheDir = await getTemporaryDirectory();
      final updatesDir = Directory('${cacheDir.path}/updates');
      if (!await updatesDir.exists()) {
        await updatesDir.create(recursive: true);
      }

      final safeFileName = (info.apkFileName ?? 'vesper-update.apk')
          .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final targetFile = File('${updatesDir.path}/$safeFileName');
      final partFile = File('${updatesDir.path}/$safeFileName.part');

      // Reuse already-downloaded APK if it passes integrity verification
      if (await targetFile.exists()) {
        final existingCheck = await verifyApk(
          targetFile,
          expectedSha256: info.sha256,
        );
        if (existingCheck.valid) {
          final size = await targetFile.length();
          onProgress(
            UpdateDownloadProgress(
              receivedBytes: size,
              totalBytes: size,
              fraction: 1.0,
            ),
          );
          return targetFile;
        }
        try {
          await targetFile.delete();
        } catch (_) {}
      }

      // Remove obsolete APKs from older releases
      await cleanupCachedApks(keepPath: partFile.path);

      if (await partFile.exists()) {
        try {
          await partFile.delete();
        } catch (_) {}
      }

      final request = http.Request('GET', Uri.parse(url!));
      final streamed = await _client.send(request).timeout(
            const Duration(minutes: 2),
          );

      if (streamed.statusCode != 200) {
        throw HttpException('Download failed with HTTP ${streamed.statusCode}.');
      }

      final contentLength = streamed.contentLength ?? info.apkSizeBytes ?? 0;
      var received = 0;
      final sink = partFile.openWrite();

      try {
        await for (final chunk in streamed.stream) {
          if (cancelToken?.isCancelled == true) {
            throw const DownloadCancelledException();
          }
          sink.add(chunk);
          received += chunk.length;
          final fraction = contentLength > 0
              ? (received / contentLength).clamp(0.0, 1.0)
              : 0.0;
          onProgress(
            UpdateDownloadProgress(
              receivedBytes: received,
              totalBytes: contentLength,
              fraction: fraction,
            ),
          );
        }
        await sink.flush();
        await sink.close();
      } catch (e) {
        await sink.close();
        if (await partFile.exists()) {
          try {
            await partFile.delete();
          } catch (_) {}
        }
        rethrow;
      }

      if (await partFile.exists()) {
        await partFile.rename(targetFile.path);
      }

      onProgress(
        UpdateDownloadProgress(
          receivedBytes: received,
          totalBytes: contentLength > 0 ? contentLength : received,
          fraction: 1.0,
        ),
      );
      return targetFile;
    } finally {
      _isDownloadInFlight = false;
    }
  }

  /// Verifies APK integrity (SHA-256), package name, versionCode downgrade
  /// protection, and signing certificate identity on Android.
  Future<ApkVerificationResult> verifyApk(
    File apkFile, {
    String? expectedSha256,
  }) async {
    if (kIsWeb || !Platform.isAndroid) {
      return const ApkVerificationResult(valid: true);
    }
    final raw = await _updaterChannel.invokeMethod<Map<Object?, Object?>>(
      'verifyApk',
      {
        'path': apkFile.path,
        'expectedSha256': expectedSha256,
      },
    );
    if (raw == null) {
      return const ApkVerificationResult(
        valid: false,
        errorCode: 'EMPTY_RESULT',
        errorMessage: 'Verification returned no result.',
      );
    }
    return ApkVerificationResult.fromMap(raw);
  }

  Future<bool> canInstallPackages() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    final allowed =
        await _updaterChannel.invokeMethod<bool>('canInstallPackages');
    return allowed == true;
  }

  Future<void> openInstallPermissionSettings() async {
    if (kIsWeb || !Platform.isAndroid) return;
    await _updaterChannel.invokeMethod<void>('openInstallPermissionSettings');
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
