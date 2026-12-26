import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../services/update_service.dart';
import '../theme/vesper_theme.dart';
import 'update_dialog.dart';
import 'vesper_mascot.dart';

Future<void> showAboutAndUpdatesSheet({
  required BuildContext context,
  required UpdateService service,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _AboutAndUpdatesSheet(service: service),
  );
}

class _AboutAndUpdatesSheet extends StatefulWidget {
  const _AboutAndUpdatesSheet({required this.service});

  final UpdateService service;

  @override
  State<_AboutAndUpdatesSheet> createState() => _AboutAndUpdatesSheetState();
}

class _AboutAndUpdatesSheetState extends State<_AboutAndUpdatesSheet> {
  PackageInfo? _pkgInfo;
  DateTime? _lastChecked;
  AppUpdateInfo? _latestInfo;
  bool _checking = false;
  String _statusText = 'Tap Check for Updates to verify.';
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  Future<void> _loadInitial() async {
    final pkg = await widget.service.getInstalledPackageInfo();
    final checked = await widget.service.loadLastCheckedAt();
    if (!mounted) return;
    final known = widget.service.lastKnownUpdate;
    setState(() {
      _pkgInfo = pkg;
      _lastChecked = checked;
      _latestInfo = known;
      if (known != null) {
        _statusText = 'Update available: v${known.latestVersion}';
      } else if (checked != null) {
        _statusText = "You're up to date.";
      }
    });
  }

  Future<void> _checkNow() async {
    if (_checking) return;
    HapticFeedback.selectionClick();
    setState(() {
      _checking = true;
      _isError = false;
      _statusText = 'Checking for updates…';
    });

    try {
      final info = await widget.service.checkForUpdate(
        throwOnError: true,
        force: true,
      );
      final checked = widget.service.lastCheckedAt;
      if (!mounted) return;
      setState(() {
        _checking = false;
        _lastChecked = checked;
        _latestInfo = info;
        _isError = false;
        _statusText = info != null
            ? 'Update available: v${info.latestVersion}'
            : "You're up to date.";
      });

      if (info != null && mounted) {
        await showUpdateAvailableSheet(
          context: context,
          service: widget.service,
          info: info,
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _isError = true;
        _statusText = widget.service.lastError ??
            'Could not check for updates. Check your connection and retry.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final version = _pkgInfo?.version ?? '—';
    final buildNumber = _pkgInfo?.buildNumber ?? '—';
    final checkedLabel = _lastChecked != null
        ? DateFormat('MMM d, h:mm a').format(_lastChecked!)
        : 'Never';

    return Container(
      margin: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 56),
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
            Row(
              children: [
                const VesperMascot(size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Vesper',
                        style: VesperText.serif(size: 28, height: 1.05),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Version $version · Build $buildNumber',
                        style: VesperText.mono(
                          size: 11.5,
                          color: VesperColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: VesperColors.surfaceElevated,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: VesperColors.hairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'UPDATE STATUS',
                        style: VesperText.label(
                          size: 10,
                          letterSpacing: 1.2,
                          color: VesperColors.textTertiary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Last checked: $checkedLabel',
                        style: VesperText.sans(
                          size: 11,
                          color: VesperColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        _isError
                            ? Icons.error_outline_rounded
                            : _latestInfo != null
                                ? Icons.system_update_alt_rounded
                                : Icons.check_circle_outline_rounded,
                        size: 17,
                        color: _isError
                            ? VesperColors.terracotta
                            : _latestInfo != null
                                ? VesperColors.amber
                                : VesperColors.sage,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _statusText,
                          style: VesperText.sans(
                            size: 13.5,
                            weight: FontWeight.w500,
                            color: _isError
                                ? VesperColors.terracotta
                                : VesperColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_latestInfo != null) ...[
              const SizedBox(height: 14),
              Text("WHAT'S NEW", style: VesperText.label(size: 10.5)),
              const SizedBox(height: 8),
              Container(
                constraints: const BoxConstraints(maxHeight: 150),
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: VesperColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: VesperColors.hairline),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    _latestInfo!.releaseNotes,
                    style: VesperText.sans(
                      size: 13,
                      color: VesperColors.textSecondary,
                      height: 1.45,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _checking ? null : _checkNow,
                style: ElevatedButton.styleFrom(
                  backgroundColor: VesperColors.amber,
                  disabledBackgroundColor: VesperColors.amberSoftStrong,
                  foregroundColor: const Color(0xFF171B10),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                icon: _checking
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: VesperColors.amberLight,
                        ),
                      )
                    : const Icon(Icons.refresh_rounded, size: 18),
                label: Text(
                  _checking ? 'Checking…' : 'Check for Updates',
                  style: VesperText.sans(
                    size: 14.5,
                    weight: FontWeight.w700,
                    color: _checking
                        ? VesperColors.amberLight
                        : const Color(0xFF171B10),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
