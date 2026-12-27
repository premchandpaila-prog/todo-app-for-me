import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'data/vesper_store.dart';
import 'models/todo_models.dart';
import 'screens/checklists_screen.dart';
import 'screens/focus_screen.dart';
import 'screens/habits_screen.dart';
import 'screens/today_screen.dart';
import 'screens/upcoming_screen.dart';
import 'services/notification_service.dart';
import 'services/update_service.dart';
import 'theme/vesper_theme.dart';
import 'widgets/custom_bottom_nav.dart';
import 'widgets/habit_editor_sheet.dart';
import 'widgets/task_editor_sheet.dart';
import 'widgets/time_block_editor_sheet.dart';
import 'widgets/update_dialog.dart';
import 'widgets/vesper_mascot.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(VesperTheme.overlayStyle);
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  final store = VesperStore()..init();
  runApp(VesperApp(store: store));
}

class VesperApp extends StatelessWidget {
  const VesperApp({super.key, required this.store});

  final VesperStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Vesper — Tasks & Time Blocking',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      theme: VesperTheme.light(),
      darkTheme: VesperTheme.dark(),
      builder: (context, child) {
        if (!kIsWeb) return child ?? const SizedBox.shrink();
        // Frame as a sleek mobile canvas when previewed on wide desktop web
        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 520) {
              return child ?? const SizedBox.shrink();
            }
            return ColoredBox(
              color: VesperColors.backdrop,
              child: Center(
                child: Container(
                  width: 416,
                  height: (constraints.maxHeight - 28).clamp(640.0, 900.0),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: VesperColors.oled,
                    borderRadius: BorderRadius.circular(38),
                    border: Border.all(
                      color: VesperColors.hairlineStrong,
                      width: 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.85),
                        blurRadius: 48,
                        offset: const Offset(0, 20),
                      ),
                    ],
                  ),
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            );
          },
        );
      },
      home: VesperShell(store: store),
    );
  }
}

class VesperShell extends StatefulWidget {
  const VesperShell({super.key, required this.store});

  final VesperStore store;

  @override
  State<VesperShell> createState() => _VesperShellState();
}

class _VesperShellState extends State<VesperShell> with WidgetsBindingObserver {
  final UpdateService _updateService = UpdateService();
  final NotificationService _notificationService = NotificationService();
  final GlobalKey<FocusScreenState> _focusKey = GlobalKey<FocusScreenState>();
  int _tabIndex = 0;
  TodayViewMode _todayMode = TodayViewMode.tasks;
  late DateTime _timelineDate;
  bool _updateDialogOpen = false;
  bool _notificationsInitialized = false;
  int _lastSyncedRevision = -1;
  Timer? _syncDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.store.addListener(_onStoreChanged);
    final now = DateTime.now();
    _timelineDate = DateTime(now.year, now.month, now.day);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handlePostUpdateAndCheck();
      _initNotifications();
    });
  }

  @override
  void dispose() {
    _syncDebounce?.cancel();
    widget.store.removeListener(_onStoreChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.store.initialized) {
      _notificationService.drainPendingActions();
      _syncNotifications();
      _checkForUpdatesSilently(force: false);
    }
  }

  void _onStoreChanged() {
    if (!widget.store.initialized) return;
    if (!_notificationsInitialized) {
      _initNotifications();
      return;
    }
    if (widget.store.scheduleRevision == _lastSyncedRevision) {
      return;
    }
    _syncDebounce?.cancel();
    _syncDebounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) _syncNotifications();
    });
  }

  Future<void> _initNotifications() async {
    if (_notificationsInitialized || !widget.store.initialized) return;
    _notificationsInitialized = true;
    await _notificationService.requestPermission();
    await _syncNotifications();
    await _notificationService.bindTapHandler(_handleNotificationTap);
  }

  Future<void> _syncNotifications() async {
    if (!widget.store.initialized) return;
    _lastSyncedRevision = widget.store.scheduleRevision;
    final result = await _notificationService.syncSchedule(
      tasks: widget.store.tasks,
      timeBlocks: widget.store.timeBlocks,
      habits: widget.store.habits,
      settings: widget.store.notificationSettings,
    );
    if (!mounted || result.success || result.errorMessage == null) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 3500),
        content: Text('Reminder sync issue: ${result.errorMessage}'),
      ),
    );
  }

  void _handleNotificationTap(NotificationTapPayload payload) {
    if (!mounted || !widget.store.initialized) return;
    final action = payload.action;

    // Live Focus notification actions
    if (action == 'focus_pause' ||
        action == 'focus_resume' ||
        action == 'focus_end') {
      _focusKey.currentState?.handleExternalAction(action!);
      return;
    }

    // Mark Done action from any reminder
    if (action == 'mark_done') {
      if (payload.type == 'timeline') {
        widget.store.toggleTimeBlockCompleted(payload.itemId, DateTime.now());
      } else if (payload.type == 'habit') {
        widget.store.toggleHabitOnDate(payload.itemId, DateTime.now());
      } else {
        final task = widget.store.taskById(payload.itemId);
        if (task != null && !task.isCompleted) {
          widget.store.toggleTaskCompleted(task.id);
        }
      }
      return;
    }

    // Start Focus action
    if (action == 'start_focus') {
      if (payload.type == 'timeline') {
        final block = widget.store.timeBlockById(payload.itemId);
        if (block != null) _startFocusOnBlock(block);
      } else {
        final task = widget.store.taskById(payload.itemId);
        if (task != null) _startFocusOnTask(task);
      }
      return;
    }

    if (payload.type == 'focus') {
      setState(() => _tabIndex = 4);
      return;
    }

    if (payload.type == 'habit') {
      setState(() => _tabIndex = 2);
      return;
    }

    if (payload.type == 'timeline') {
      final block = widget.store.timeBlockById(payload.itemId);
      if (block == null) return;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final targetDate = block.occursOn(today)
          ? today
          : DateTime(block.date.year, block.date.month, block.date.day);
      setState(() {
        _tabIndex = 0;
        _todayMode = TodayViewMode.timeline;
        _timelineDate = targetDate;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showTimeBlockEditorSheet(
          context: context,
          store: widget.store,
          selectedDate: targetDate,
          existingBlock: block,
          onStartFocus: _startFocusOnBlock,
        );
      });
    } else if (payload.type == 'task' || payload.type == 'overdue') {
      final task = widget.store.taskById(payload.itemId);
      if (task == null) return;
      setState(() {
        _tabIndex = 0;
        _todayMode = TodayViewMode.tasks;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showTaskEditorSheet(
          context: context,
          store: widget.store,
          existingTask: task,
          onStartFocus: _startFocusOnTask,
        );
      });
    }
  }

  Future<void> _handlePostUpdateAndCheck() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final upgradedVersion = await _updateService.detectPostUpdateSuccess();
    if (mounted && upgradedVersion != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          content: Text('Vesper updated to v$upgradedVersion'),
        ),
      );
    }
    await _checkForUpdatesSilently(force: true);
  }

  Future<void> _checkForUpdatesSilently({required bool force}) async {
    if (_updateDialogOpen ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    final info = await _updateService.checkForUpdate(
      throwOnError: false,
      force: force,
    );
    if (!mounted || info == null || _updateDialogOpen) return;
    if (!await _updateService.shouldShowAutoPopup(info)) return;
    if (!mounted || _updateDialogOpen) return;

    _updateDialogOpen = true;
    try {
      await showUpdateAvailableSheet(
        context: context,
        service: _updateService,
        info: info,
      );
    } finally {
      _updateDialogOpen = false;
    }
  }

  void _startFocusOnTask(TodoTask task) {
    widget.store.setActiveFocusBlock(null);
    widget.store.setActiveFocusTask(task.id);
    setState(() => _tabIndex = 4);
  }

  void _startFocusOnBlock(TimeBlock block) {
    widget.store.setActiveFocusBlock(block.id);
    if (block.taskId != null && widget.store.taskById(block.taskId) != null) {
      widget.store.setActiveFocusTask(block.taskId);
    } else {
      widget.store.setActiveFocusTask(null);
    }
    setState(() => _tabIndex = 4);
  }

  void _openQuickAdd() {
    if (_tabIndex == 2) {
      showHabitEditorSheet(
        context: context,
        store: widget.store,
      );
      return;
    }
    if (_tabIndex == 3) {
      showChecklistEditorSheet(
        context: context,
        store: widget.store,
      );
      return;
    }
    if (_tabIndex == 0 && _todayMode == TodayViewMode.timeline) {
      showTimeBlockEditorSheet(
        context: context,
        store: widget.store,
        selectedDate: _timelineDate,
        onStartFocus: _startFocusOnBlock,
      );
      return;
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    showTaskEditorSheet(
      context: context,
      store: widget.store,
      initialDueDate: _tabIndex == 0 ? today : null,
      onStartFocus: _startFocusOnTask,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        if (!widget.store.initialized) {
          return Scaffold(
            backgroundColor: VesperColors.oled,
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const VesperMascot(size: 86, animate: true),
                  const SizedBox(height: 16),
                  Text(
                    'VESPER',
                    style: VesperText.label(
                      size: 13,
                      letterSpacing: 4.0,
                      color: VesperColors.amber,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: VesperColors.amberMuted,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: VesperTheme.overlayStyle,
          child: Scaffold(
            backgroundColor: VesperColors.oled,
            extendBody: true,
            body: Stack(
              children: [
                // Subtle ambient top sheen on dark canvas
                Positioned(
                  top: -120,
                  left: -60,
                  right: -60,
                  height: 260,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(0.0, -0.35),
                          radius: 0.95,
                          colors: [
                            VesperColors.amber.withValues(alpha: 0.065),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                IndexedStack(
                  index: _tabIndex,
                  children: [
                    TodayScreen(
                      store: widget.store,
                      onStartFocus: _startFocusOnTask,
                      onStartFocusBlock: _startFocusOnBlock,
                      mode: _todayMode,
                      onModeChanged: (m) => setState(() => _todayMode = m),
                      timelineDate: _timelineDate,
                      onTimelineDateChanged: (d) =>
                          setState(() => _timelineDate = d),
                    ),
                    UpcomingScreen(
                      store: widget.store,
                      onStartFocus: _startFocusOnTask,
                    ),
                    HabitsScreen(store: widget.store),
                    ChecklistsScreen(
                      store: widget.store,
                      updateService: _updateService,
                      notificationService: _notificationService,
                    ),
                    FocusScreen(
                      key: _focusKey,
                      store: widget.store,
                      notificationService: _notificationService,
                    ),
                  ],
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 112,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            VesperColors.oled.withValues(alpha: 0.0),
                            VesperColors.oled.withValues(alpha: 0.78),
                            VesperColors.oled,
                          ],
                          stops: const [0.0, 0.55, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: CustomBottomNav(
                    currentIndex: _tabIndex,
                    onSelectTab: (idx) => setState(() => _tabIndex = idx),
                    onQuickAdd: _openQuickAdd,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
