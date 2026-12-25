import 'dart:io';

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
    backgroundColor: Colors.transparent,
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

class _UpdateAvailableSheetState extends State<_UpdateAvailableSheet> {
  bool _downloading = false;
  double _progress = 0.0;
  File? _downloadedFile;
  String? _statusMessage;
  bool _isError = false;

  Future<void> _downloadAndInstall() async {
    if (_downloading) return;
    HapticFeedback.mediumImpact();

    if (!widget.info.hasApkAsset) {
      setState(() {
        _isError = true;
        _statusMessage =
            'No APK asset was attached to this release yet. Check the GitHub Releases page.';
      });
      return;
    }

    setState(() {
      _downloading = true;
      _isError = false;
      _statusMessage = 'Downloading verified update…';
      _progress = 0;
    });

    try {
      final file = _downloadedFile ??
          await widget.service.downloadUpdateApk(
            widget.info,
            onProgress: (p) {
              if (mounted) {
                setState(() => _progress = p);
              }
            },
          );
      if (!mounted) return;
      _downloadedFile = file;

      final result = await widget.service.installApk(file);
      if (!mounted) return;

      if (result == InstallLaunchResult.needsPermission) {
        setState(() {
          _downloading = false;
          _isError = false;
          _statusMessage =
              'Allow "Install unknown apps" for Vesper, then tap Install Update again.';
        });
      } else if (result == InstallLaunchResult.unsupportedPlatform) {
        setState(() {
          _downloading = false;
          _isError = false;
          _statusMessage = 'In-app APK installation is available on Android only.';
        });
      } else {
        setState(() {
          _downloading = false;
          _statusMessage = 'Opening Android installer…';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _isError = true;
        _statusMessage = 'Download failed. Check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    final hasFile = _downloadedFile != null;

    return Container(
      margin: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 48),
      decoration: const BoxDecoration(
        color: VesperColors.surfaceBase,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: VesperColors.hairlineStrong),
          left: BorderSide(color: VesperColors.hairline),
          right: BorderSide(color: VesperColors.hairline),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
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
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: VesperColors.amberSoftStrong,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'UPDATE AVAILABLE',
                  style: VesperText.label(
                    size: 10,
                    letterSpacing: 1.4,
                    color: VesperColors.amber,
                  ),
                ),
              ),
              const Spacer(),
              if (info.formattedSize.isNotEmpty)
                Text(
                  info.formattedSize,
                  style: VesperText.mono(
                    size: 11.5,
                    color: VesperColors.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            info.releaseName,
            style: VesperText.serif(size: 30, height: 1.08),
          ),
          const SizedBox(height: 6),
          Text(
            'v${info.currentVersion}  →  v${info.latestVersion}',
            style: VesperText.mono(
              size: 12.5,
              color: VesperColors.amberLight,
            ),
          ),
          const SizedBox(height: 16),
          Text('RELEASE NOTES', style: VesperText.label(size: 10.5)),
          const SizedBox(height: 8),
          Container(
            constraints: const BoxConstraints(maxHeight: 190),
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
                  height: 1.45,
                ),
              ),
            ),
          ),
          if (_downloading) ...[
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: _progress > 0 ? _progress : null,
                minHeight: 4,
                backgroundColor: VesperColors.hairlineStrong,
                valueColor:
                    const AlwaysStoppedAnimation<Color>(VesperColors.amber),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _progress > 0
                  ? '${(_progress * 100).round()}% downloaded'
                  : 'Preparing download…',
              style: VesperText.mono(
                size: 11,
                color: VesperColors.textSecondary,
              ),
            ),
          ],
          if (_statusMessage != null && !_downloading) ...[
            const SizedBox(height: 12),
            Text(
              _statusMessage!,
              style: VesperText.sans(
                size: 12.5,
                color: _isError
                    ? VesperColors.terracotta
                    : VesperColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 50,
                  child: OutlinedButton(
                    onPressed:
                        _downloading ? null : () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: VesperColors.textSecondary,
                      side: const BorderSide(color: VesperColors.hairlineStrong),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    child: Text(
                      'Later',
                      style: VesperText.sans(
                        size: 14,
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
                    onPressed: _downloading ? null : _downloadAndInstall,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: VesperColors.amber,
                      foregroundColor: const Color(0xFF171B10),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    child: Text(
                      _downloading
                          ? 'Downloading…'
                          : (hasFile ? 'Install Update' : 'Download & Install'),
                      style: VesperText.sans(
                        size: 14.5,
                        weight: FontWeight.w700,
                        color: const Color(0xFF171B10),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
