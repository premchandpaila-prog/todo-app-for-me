import 'dart:io';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../services/update_service.dart';
import '../theme/vesper_theme.dart';

Future<void> showUpdateAvailableSheet({
  required BuildContext context,
  required UpdateService service,
  required AppUpdateInfo info,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.62),
    builder: (ctx) => _UpdateAvailableSheet(service: service, info: info),
  );
}

class _UpdateAvailableSheet extends StatefulWidget {
  const _UpdateAvailableSheet({
    required this.service,
    required this.info,
  });

  final UpdateService service;
  final AppUpdateInfo info;

  @override
  State<_UpdateAvailableSheet> createState() => _UpdateAvailableSheetState();
}

class _UpdateAvailableSheetState extends State<_UpdateAvailableSheet>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _entranceCtrl;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _scaleAnim;

  UpdateStatus _status = UpdateStatus.available;
  UpdateDownloadProgress _progress = const UpdateDownloadProgress(
    receivedBytes: 0,
    totalBytes: 0,
    fraction: 0.0,
  );
  File? _downloadedFile;
  DownloadCancelToken? _cancelToken;
  String? _statusMessage;
  bool _awaitingPermissionReturn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _entranceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    _fadeAnim = CurvedAnimation(
      parent: _entranceCtrl,
      curve: Curves.easeOutCubic,
    );
    _scaleAnim = Tween<double>(begin: 0.96, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: Curves.easeOutCubic,
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _entranceCtrl.value = 1.0;
      } else {
        _entranceCtrl.forward();
      }
    });
  }

  @override
  void dispose() {
    _cancelToken?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _entranceCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _awaitingPermissionReturn &&
        _downloadedFile != null) {
      _awaitingPermissionReturn = false;
      _resumeInstallAfterPermission();
    }
  }

  Future<void> _resumeInstallAfterPermission() async {
    final allowed = await widget.service.canInstallPackages();
    if (!mounted) return;
    if (allowed) {
      await _launchInstaller(_downloadedFile!);
    } else {
      setState(() {
        _status = UpdateStatus.readyToInstall;
        _statusMessage =
            'Permission not granted yet. Allow "Install unknown apps" for Vesper to install this update.';
      });
    }
  }

  Future<void> _dismiss({bool snooze = false}) async {
    if (_status == UpdateStatus.downloading) {
      _cancelDownload();
      return;
    }
    HapticFeedback.selectionClick();
    if (snooze) {
      await widget.service.remindMeLater(widget.info);
    } else {
      widget.service.markDismissedForSession(widget.info);
    }
    if (!mounted) return;
    if (!MediaQuery.disableAnimationsOf(context)) {
      await _entranceCtrl.reverse();
    }
    if (mounted) Navigator.of(context).pop();
  }

  void _cancelDownload() {
    HapticFeedback.lightImpact();
    _cancelToken?.cancel();
    setState(() {
      _status = UpdateStatus.retryAvailable;
      _statusMessage = 'Download cancelled. You can resume anytime.';
    });
  }

  Future<void> _startUpdateFlow() async {
    if (_status == UpdateStatus.downloading ||
        _status == UpdateStatus.verifying) {
      return;
    }
    HapticFeedback.mediumImpact();

    if (!widget.info.hasApkAsset) {
      setState(() {
        _status = UpdateStatus.failed;
        _statusMessage =
            'No APK asset is attached to this release yet. Please check back shortly.';
      });
      return;
    }

    if (_downloadedFile != null && _status == UpdateStatus.readyToInstall) {
      await _launchInstaller(_downloadedFile!);
      return;
    }

    final cancelToken = DownloadCancelToken();
    _cancelToken = cancelToken;

    setState(() {
      _status = UpdateStatus.downloading;
      _statusMessage = 'Downloading over HTTPS…';
      _progress = UpdateDownloadProgress(
        receivedBytes: 0,
        totalBytes: widget.info.apkSizeBytes ?? 0,
        fraction: 0.0,
      );
    });

    try {
      final file = await widget.service.downloadUpdateApk(
        widget.info,
        cancelToken: cancelToken,
        onProgress: (p) {
          if (mounted && !cancelToken.isCancelled) {
            setState(() => _progress = p);
          }
        },
      );
      if (!mounted || cancelToken.isCancelled) return;

      setState(() {
        _status = UpdateStatus.verifying;
        _statusMessage = 'Verifying SHA-256 checksum & signature…';
      });

      final verification = await widget.service.verifyApk(
        file,
        expectedSha256: widget.info.sha256,
      );
      if (!mounted) return;

      if (!verification.valid) {
        await widget.service.cleanupCachedApks();
        setState(() {
          _downloadedFile = null;
          _status = UpdateStatus.failed;
          _statusMessage = verification.errorMessage ??
              'APK verification failed. The file was removed for your safety.';
        });
        return;
      }

      _downloadedFile = file;
      setState(() {
        _status = UpdateStatus.readyToInstall;
        _statusMessage = 'Verified & ready to install.';
      });

      await _launchInstaller(file);
    } on DownloadCancelledException {
      if (!mounted) return;
      setState(() {
        _status = UpdateStatus.retryAvailable;
        _statusMessage = 'Download cancelled.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = UpdateStatus.retryAvailable;
        _statusMessage =
            'Download interrupted. Check your connection and tap Retry.';
      });
    }
  }

  Future<void> _launchInstaller(File file) async {
    try {
      final result = await widget.service.installApk(file);
      if (!mounted) return;
      if (result == InstallLaunchResult.needsPermission) {
        _awaitingPermissionReturn = true;
        setState(() {
          _status = UpdateStatus.installPending;
          _statusMessage =
              'Allow "Install unknown apps" for Vesper. Installation will resume when you return.';
        });
      } else if (result == InstallLaunchResult.unsupportedPlatform) {
        setState(() {
          _status = UpdateStatus.updated;
          _statusMessage = 'In-app APK installation is available on Android only.';
        });
      } else {
        setState(() {
          _status = UpdateStatus.installPending;
          _statusMessage =
              'Android installer opened. Your tasks and settings will be preserved.';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = UpdateStatus.failed;
        _statusMessage = 'Could not launch the Android installer. Tap Retry.';
      });
    }
  }

  String get _badgeLabel {
    switch (_status) {
      case UpdateStatus.checking:
        return 'CHECKING';
      case UpdateStatus.available:
        return 'UPDATE AVAILABLE';
      case UpdateStatus.downloading:
        return 'DOWNLOADING';
      case UpdateStatus.verifying:
        return 'VERIFYING';
      case UpdateStatus.readyToInstall:
        return 'READY TO INSTALL';
      case UpdateStatus.installPending:
        return 'INSTALL PENDING';
      case UpdateStatus.updated:
        return 'UP TO DATE';
      case UpdateStatus.failed:
        return 'UPDATE FAILED';
      case UpdateStatus.retryAvailable:
        return 'RETRY AVAILABLE';
    }
  }

  bool get _isErrorState =>
      _status == UpdateStatus.failed || _status == UpdateStatus.retryAvailable;

  String get _primaryButtonLabel {
    switch (_status) {
      case UpdateStatus.checking:
        return 'Checking…';
      case UpdateStatus.available:
        return 'Update Now';
      case UpdateStatus.downloading:
        return 'Downloading…';
      case UpdateStatus.verifying:
        return 'Verifying…';
      case UpdateStatus.readyToInstall:
        return 'Install Update';
      case UpdateStatus.installPending:
        return _awaitingPermissionReturn ? 'Open Settings' : 'Install Again';
      case UpdateStatus.updated:
        return 'Done';
      case UpdateStatus.failed:
      case UpdateStatus.retryAvailable:
        return 'Retry';
    }
  }

  String get _secondaryButtonLabel {
    if (_status == UpdateStatus.downloading) return 'Cancel';
    if (_status == UpdateStatus.updated) return 'Close';
    return 'Remind Me Later';
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    final accent = _isErrorState ? VesperColors.terracotta : VesperColors.amber;
    final accentSoft =
        _isErrorState ? VesperColors.terracottaSoft : VesperColors.amberSoftStrong;
    final isBusy = _status == UpdateStatus.downloading ||
        _status == UpdateStatus.verifying ||
        _status == UpdateStatus.checking;

    final currentLabel =
        'v${info.currentVersion} (${info.currentBuildNumber})';
    final latestLabel = info.latestVersionCode != null
        ? 'v${info.latestVersion} (${info.latestVersionCode})'
        : 'v${info.latestVersion}';

    return FadeTransition(
      opacity: _fadeAnim,
      child: ScaleTransition(
        scale: _scaleAnim,
        alignment: Alignment.bottomCenter,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              margin: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + 48,
              ),
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.82,
              ),
              decoration: BoxDecoration(
                color: VesperColors.surfaceBase.withValues(alpha: 0.96),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
                border: const Border(
                  top: BorderSide(color: VesperColors.hairlineStrong),
                  left: BorderSide(color: VesperColors.hairline),
                  right: BorderSide(color: VesperColors.hairline),
                ),
                boxShadow: [
                  BoxShadow(
                    color: VesperColors.amber.withValues(alpha: 0.08),
                    blurRadius: 32,
                    offset: const Offset(0, -6),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.55),
                    blurRadius: 24,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: VesperColors.hairlineStrong,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Status badge + minimal icon + APK size
                    Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: accentSoft,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Icon(
                            _isErrorState
                                ? Icons.error_outline_rounded
                                : _status == UpdateStatus.readyToInstall
                                    ? Icons.verified_outlined
                                    : Icons.system_update_alt_rounded,
                            size: 16,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 10),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: accentSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _badgeLabel,
                            style: VesperText.label(
                              size: 10,
                              letterSpacing: 1.4,
                              color: accent,
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (info.formattedSize.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: VesperColors.surfaceElevated,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: VesperColors.hairline),
                            ),
                            child: Text(
                              info.formattedSize,
                              style: VesperText.mono(
                                size: 11,
                                color: VesperColors.textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    Text(
                      info.releaseName,
                      style: VesperText.serif(size: 30, height: 1.08),
                    ),
                    const SizedBox(height: 8),

                    // Version comparison chip
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: VesperColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: VesperColors.hairline),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            currentLabel,
                            style: VesperText.mono(
                              size: 12,
                              color: VesperColors.textSecondary,
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8),
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              size: 14,
                              color: VesperColors.amber,
                            ),
                          ),
                          Text(
                            latestLabel,
                            style: VesperText.mono(
                              size: 12,
                              weight: FontWeight.w600,
                              color: VesperColors.amberLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    Text("WHAT'S NEW", style: VesperText.label(size: 10.5)),
                    const SizedBox(height: 8),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 180),
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: VesperColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: VesperColors.hairline),
                      ),
                      child: SingleChildScrollView(
                        child: Text(
                          info.releaseNotes,
                          style: VesperText.sans(
                            size: 13.5,
                            color: VesperColors.textSecondary,
                            height: 1.48,
                          ),
                        ),
                      ),
                    ),

                    // Animated state feedback section
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: _buildStatusPanel(accent),
                    ),

                    const SizedBox(height: 20),

                    // Action buttons
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: SizedBox(
                            height: 50,
                            child: OutlinedButton(
                              onPressed: _status == UpdateStatus.verifying
                                  ? null
                                  : () => _dismiss(
                                        snooze:
                                            _status != UpdateStatus.downloading &&
                                                _status != UpdateStatus.updated,
                                      ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: VesperColors.textSecondary,
                                side: const BorderSide(
                                  color: VesperColors.hairlineStrong,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                              child: Text(
                                _secondaryButtonLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: VesperText.sans(
                                  size: 13.5,
                                  weight: FontWeight.w600,
                                  color: VesperColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 3,
                          child: SizedBox(
                            height: 50,
                            child: ElevatedButton(
                              onPressed: isBusy
                                  ? null
                                  : () {
                                      if (_status == UpdateStatus.updated) {
                                        _dismiss();
                                      } else if (_status ==
                                              UpdateStatus.installPending &&
                                          _awaitingPermissionReturn) {
                                        widget.service
                                            .openInstallPermissionSettings();
                                      } else if (_status ==
                                              UpdateStatus.installPending &&
                                          _downloadedFile != null) {
                                        _launchInstaller(_downloadedFile!);
                                      } else {
                                        _startUpdateFlow();
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: VesperColors.amber,
                                disabledBackgroundColor:
                                    VesperColors.amberSoftStrong,
                                foregroundColor: const Color(0xFF171B10),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                              child: Text(
                                _primaryButtonLabel,
                                style: VesperText.sans(
                                  size: 14.5,
                                  weight: FontWeight.w700,
                                  color: isBusy
                                      ? VesperColors.amberLight
                                      : const Color(0xFF171B10),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusPanel(Color accent) {
    if (_status == UpdateStatus.downloading) {
      final hasTotal = _progress.totalBytes > 0;
      final pct = hasTotal ? (_progress.fraction * 100).round() : 0;
      final sizeText = hasTotal
          ? '${_progress.receivedLabel} / ${_progress.totalLabel}'
          : _progress.receivedLabel;

      return Padding(
        key: const ValueKey('downloading'),
        padding: const EdgeInsets.only(top: 16),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: VesperColors.surfaceElevated,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: VesperColors.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: TweenAnimationBuilder<double>(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  tween: Tween<double>(
                    begin: 0.0,
                    end: hasTotal ? _progress.fraction : 0.0,
                  ),
                  builder: (_, val, _) => LinearProgressIndicator(
                    value: hasTotal ? val : null,
                    minHeight: 5,
                    backgroundColor: VesperColors.hairlineStrong,
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(VesperColors.amber),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    sizeText,
                    style: VesperText.mono(
                      size: 11.5,
                      color: VesperColors.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    hasTotal ? '$pct%' : 'Downloading…',
                    style: VesperText.mono(
                      size: 11.5,
                      weight: FontWeight.w600,
                      color: VesperColors.amberLight,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    if (_status == UpdateStatus.verifying) {
      return Padding(
        key: const ValueKey('verifying'),
        padding: const EdgeInsets.only(top: 16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          decoration: BoxDecoration(
            color: VesperColors.amberSoft,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: VesperColors.amber.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: [
              const SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: VesperColors.amber,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _statusMessage ?? 'Verifying update integrity…',
                  style: VesperText.sans(
                    size: 12.5,
                    weight: FontWeight.w500,
                    color: VesperColors.amberLight,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_statusMessage != null) {
      return Padding(
        key: ValueKey('msg-${_status.name}'),
        padding: const EdgeInsets.only(top: 14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: _isErrorState
                ? VesperColors.terracottaSoft
                : VesperColors.surfaceElevated,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: _isErrorState
                  ? VesperColors.terracotta.withValues(alpha: 0.4)
                  : VesperColors.hairline,
            ),
          ),
          child: Row(
            children: [
              Icon(
                _isErrorState
                    ? Icons.warning_amber_rounded
                    : Icons.shield_outlined,
                size: 16,
                color: _isErrorState
                    ? VesperColors.terracotta
                    : VesperColors.sage,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  _statusMessage!,
                  style: VesperText.sans(
                    size: 12.5,
                    color: _isErrorState
                        ? VesperColors.textPrimary
                        : VesperColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return const SizedBox.shrink(key: ValueKey('empty'));
  }
}
