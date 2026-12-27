import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/todo_models.dart';

class VesperStore extends ChangeNotifier {
  VesperStore();

  static const String _tasksKey = 'vesper_tasks_v1';
  static const String _categoriesKey = 'vesper_categories_v1';
  static const String _focusKey = 'vesper_focus_sessions_v1';
  static const String _settingsKey = 'vesper_settings_v1';
  static const String _timeBlocksKey = 'vesper_time_blocks_v1';
  static const String _habitsKey = 'vesper_habits_v1';
  static const String _notifSettingsKey = 'vesper_notification_settings_v1';
  static const String _checklistsKey = 'vesper_checklists_v1';

  final Uuid _uuid = const Uuid();
  SharedPreferences? _prefs;

  List<TodoTask> _tasks = [];
  List<TaskCategory> _categories = [];
  List<FocusSessionRecord> _focusSessions = [];
  List<TimeBlock> _timeBlocks = [];
  List<Habit> _habits = [];
  List<Checklist> _checklists = [];
  NotificationSettings _notificationSettings = const NotificationSettings();
  bool _initialized = false;
  bool _isSyncing = false;
  int _scheduleRevision = 0;

  // Focus Timer preferences
  int pomodoroMinutes = 25;
  int shortBreakMinutes = 5;
  int longBreakMinutes = 15;
  int dailyFocusGoalMinutes = 90;

  // Active task & time block linked to Focus screen
  String? _activeFocusTaskId;
  String? get activeFocusTaskId => _activeFocusTaskId;
  String? _activeFocusBlockId;
  String? get activeFocusBlockId => _activeFocusBlockId;

  bool get initialized => _initialized;
  int get scheduleRevision => _scheduleRevision;
  List<TodoTask> get tasks => List.unmodifiable(_tasks);
  List<TaskCategory> get categories => List.unmodifiable(_categories);
  List<FocusSessionRecord> get focusSessions =>
      List.unmodifiable(_focusSessions);
  List<TimeBlock> get timeBlocks => List.unmodifiable(_timeBlocks);
  List<Habit> get habits => List.unmodifiable(_habits);
  List<Checklist> get checklists {
    final sorted = List<Checklist>.from(_checklists)
      ..sort((a, b) {
        if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
        return b.updatedAt.compareTo(a.updatedAt);
      });
    return List.unmodifiable(sorted);
  }
  NotificationSettings get notificationSettings => _notificationSettings;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final categoriesJson = _prefs?.getString(_categoriesKey);
    final tasksJson = _prefs?.getString(_tasksKey);
    final focusJson = _prefs?.getString(_focusKey);
    final settingsJson = _prefs?.getString(_settingsKey);
    final timeBlocksJson = _prefs?.getString(_timeBlocksKey);
    final habitsJson = _prefs?.getString(_habitsKey);
    final notifSettingsJson = _prefs?.getString(_notifSettingsKey);
    final checklistsJson = _prefs?.getString(_checklistsKey);

    if (checklistsJson != null) {
      try {
        _checklists = (jsonDecode(checklistsJson) as List<dynamic>)
            .map((e) => Checklist.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {
        _checklists = [];
      }
    }

    if (notifSettingsJson != null) {
      try {
        _notificationSettings = NotificationSettings.fromJson(
          jsonDecode(notifSettingsJson) as Map<String, dynamic>,
        );
      } catch (_) {
        _notificationSettings = const NotificationSettings();
      }
    }

    if (settingsJson != null) {
      final map = jsonDecode(settingsJson) as Map<String, dynamic>;
      pomodoroMinutes = map['pomodoroMinutes'] as int? ?? 25;
      shortBreakMinutes = map['shortBreakMinutes'] as int? ?? 5;
      longBreakMinutes = map['longBreakMinutes'] as int? ?? 15;
      dailyFocusGoalMinutes = map['dailyFocusGoalMinutes'] as int? ?? 90;
    }

    if (categoriesJson != null) {
      _categories = (jsonDecode(categoriesJson) as List<dynamic>)
          .map((e) => TaskCategory.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      _categories = [];
      await _persistCategories();
    }

    if (tasksJson != null) {
      _tasks = (jsonDecode(tasksJson) as List<dynamic>)
          .map((e) => TodoTask.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      _tasks = [];
      await _persistTasks();
    }

    if (focusJson != null) {
      _focusSessions = (jsonDecode(focusJson) as List<dynamic>)
          .map((e) => FocusSessionRecord.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      _focusSessions = [];
      await _persistFocus();
    }

    if (timeBlocksJson != null) {
      _timeBlocks = (jsonDecode(timeBlocksJson) as List<dynamic>)
          .map((e) => TimeBlock.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      _timeBlocks = [];
      await _persistTimeBlocks();
    }

    if (habitsJson != null) {
      _habits = (jsonDecode(habitsJson) as List<dynamic>)
          .map((e) => Habit.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      _habits = [];
      await _persistHabits();
    }

    _initialized = true;
    notifyListeners();
  }

  Future<void> _persistTasks() async {
    _scheduleRevision += 1;
    await _prefs?.setString(
      _tasksKey,
      jsonEncode(_tasks.map((t) => t.toJson()).toList()),
    );
  }

  Future<void> _persistCategories() async {
    await _prefs?.setString(
      _categoriesKey,
      jsonEncode(_categories.map((c) => c.toJson()).toList()),
    );
  }

  Future<void> _persistFocus() async {
    await _prefs?.setString(
      _focusKey,
      jsonEncode(_focusSessions.map((f) => f.toJson()).toList()),
    );
  }

  Future<void> _persistSettings() async {
    await _prefs?.setString(
      _settingsKey,
      jsonEncode({
        'pomodoroMinutes': pomodoroMinutes,
        'shortBreakMinutes': shortBreakMinutes,
        'longBreakMinutes': longBreakMinutes,
        'dailyFocusGoalMinutes': dailyFocusGoalMinutes,
      }),
    );
  }

  Future<void> _persistTimeBlocks() async {
    _scheduleRevision += 1;
    await _prefs?.setString(
      _timeBlocksKey,
      jsonEncode(_timeBlocks.map((b) => b.toJson()).toList()),
    );
  }

  Future<void> _persistHabits() async {
    _scheduleRevision += 1;
    await _prefs?.setString(
      _habitsKey,
      jsonEncode(_habits.map((h) => h.toJson()).toList()),
    );
  }

  TaskCategory categoryById(String id) {
    return _categories.firstWhere(
      (c) => c.id == id,
      orElse: () => _categories.isNotEmpty
          ? _categories.first
          : const TaskCategory(
              id: 'general',
              name: 'General',
              colorHex: '#D5FA65',
              iconKey: 'star',
            ),
    );
  }

  TodoTask? taskById(String? id) {
    if (id == null) return null;
    for (final task in _tasks) {
      if (task.id == id) return task;
    }
    return null;
  }

  void setActiveFocusTask(String? taskId) {
    _activeFocusTaskId = taskId;
    notifyListeners();
  }

  void setActiveFocusBlock(String? blockId) {
    _activeFocusBlockId = blockId;
    notifyListeners();
  }

  // Stats
  int get todayTotalCount =>
      _tasks.where((t) => t.isDueToday || (t.isCompleted && _completedToday(t))).length;

  int get todayCompletedCount =>
      _tasks.where((t) => t.isCompleted && (t.isDueToday || _completedToday(t))).length;

  int get overdueCount => _tasks.where((t) => t.isOverdue).length;

  int get activeCount => _tasks.where((t) => !t.isCompleted).length;

  int get completedCount => _tasks.where((t) => t.isCompleted).length;

  int get highPriorityActiveCount =>
      _tasks.where((t) => !t.isCompleted && t.priority == TaskPriority.high).length;

  int get todayFocusMinutes => _focusSessions
      .where((s) => s.isToday)
      .fold<int>(0, (sum, s) => sum + s.durationMinutes);

  int get todayFocusSessionsCount =>
      _focusSessions.where((s) => s.isToday).length;

  int activeCountForCategory(String categoryId) =>
      _tasks.where((t) => !t.isCompleted && t.categoryId == categoryId).length;

  int totalCountForCategory(String categoryId) =>
      _tasks.where((t) => t.categoryId == categoryId).length;

  int completedCountForCategory(String categoryId) =>
      _tasks.where((t) => t.isCompleted && t.categoryId == categoryId).length;

  int activeCountForDate(DateTime date) =>
      _tasks.where((t) => !t.isCompleted && t.isDueOn(date)).length;

  bool _completedToday(TodoTask t) {
    if (t.completedAt == null) return false;
    final now = DateTime.now();
    return t.completedAt!.year == now.year &&
        t.completedAt!.month == now.month &&
        t.completedAt!.day == now.day;
  }

  // Task filtering & sorting
  List<TodoTask> sortTasks(List<TodoTask> source, TaskSort sort) {
    final list = List<TodoTask>.from(source);
    list.sort((a, b) {
      switch (sort) {
        case TaskSort.manual:
          return a.orderIndex.compareTo(b.orderIndex);
        case TaskSort.dueDate:
          if (a.dueDate == null && b.dueDate == null) {
            return b.priority.rank.compareTo(a.priority.rank);
          }
          if (a.dueDate == null) return 1;
          if (b.dueDate == null) return -1;
          final aDay = DateTime(a.dueDate!.year, a.dueDate!.month, a.dueDate!.day);
          final bDay = DateTime(b.dueDate!.year, b.dueDate!.month, b.dueDate!.day);
          final dayCmp = aDay.compareTo(bDay);
          if (dayCmp != 0) return dayCmp;
          if (a.hasDueTime != b.hasDueTime) return a.hasDueTime ? -1 : 1;
          if (a.hasDueTime && b.hasDueTime) {
            final timeCmp = a.dueDate!.compareTo(b.dueDate!);
            if (timeCmp != 0) return timeCmp;
          }
          return b.priority.rank.compareTo(a.priority.rank);
        case TaskSort.priority:
          final rankCmp = b.priority.rank.compareTo(a.priority.rank);
          if (rankCmp != 0) return rankCmp;
          if (a.dueDate != null && b.dueDate != null) {
            return a.dueDate!.compareTo(b.dueDate!);
          }
          return a.orderIndex.compareTo(b.orderIndex);
        case TaskSort.createdAt:
          return b.createdAt.compareTo(a.createdAt);
        case TaskSort.title:
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      }
    });
    return list;
  }

  List<TodoTask> queryTasks({
    String search = '',
    String? categoryId,
    TaskPriority? priority,
    bool? isCompleted,
    TaskSort sort = TaskSort.manual,
  }) {
    final q = search.trim().toLowerCase();
    final filtered = _tasks.where((t) {
      if (isCompleted != null && t.isCompleted != isCompleted) return false;
      if (categoryId != null && t.categoryId != categoryId) return false;
      if (priority != null && t.priority != priority) return false;
      if (q.isNotEmpty) {
        final inTitle = t.title.toLowerCase().contains(q);
        final inNotes = t.notes.toLowerCase().contains(q);
        final inSubtasks = t.subtasks.any((s) => s.title.toLowerCase().contains(q));
        final inCategory =
            categoryById(t.categoryId).name.toLowerCase().contains(q);
        if (!inTitle && !inNotes && !inSubtasks && !inCategory) return false;
      }
      return true;
    }).toList();
    return sortTasks(filtered, sort);
  }

  // Task CRUD
  Future<TodoTask> addTask({
    required String title,
    String notes = '',
    DateTime? dueDate,
    bool hasDueTime = false,
    TaskPriority priority = TaskPriority.medium,
    String categoryId = 'personal',
    String? colorHex,
    int? reminderMinutesBefore,
    List<Subtask> subtasks = const [],
  }) async {
    final task = TodoTask(
      id: _uuid.v4(),
      title: title.trim(),
      notes: notes.trim(),
      dueDate: dueDate,
      hasDueTime: hasDueTime,
      priority: priority,
      categoryId: categoryId,
      colorHex: colorHex,
      reminderMinutesBefore: reminderMinutesBefore,
      subtasks: subtasks,
      createdAt: DateTime.now(),
      orderIndex: _tasks.isEmpty
          ? 0
          : _tasks.map((t) => t.orderIndex).reduce((a, b) => a < b ? a : b) - 1,
    );
    _tasks.insert(0, task);
    _normalizeOrder();
    notifyListeners();
    await _persistTasks();
    return task;
  }

  Future<void> updateTask(TodoTask updated) async {
    final idx = _tasks.indexWhere((t) => t.id == updated.id);
    if (idx == -1) return;
    _tasks[idx] = updated;

    var blocksChanged = false;
    if (!_isSyncing) {
      _isSyncing = true;
      try {
        final todayKey = TimeBlock.dateKey(DateTime.now());
        for (var i = 0; i < _timeBlocks.length; i++) {
          final b = _timeBlocks[i];
          if (b.taskId != updated.id) continue;
          var nextCompletedDates = b.completedDates;
          var nextCompleted = b.isCompleted;
          if (b.recurrence == RecurrenceRule.none) {
            nextCompleted = updated.isCompleted;
          } else {
            final copy = List<String>.from(b.completedDates);
            if (updated.isCompleted && !copy.contains(todayKey)) {
              copy.add(todayKey);
              nextCompletedDates = copy;
            } else if (!updated.isCompleted && copy.contains(todayKey)) {
              copy.remove(todayKey);
              nextCompletedDates = copy;
            }
          }
          _timeBlocks[i] = b.copyWith(
            title: updated.title,
            categoryId: updated.categoryId,
            colorHex: updated.colorHex,
            clearColor: updated.colorHex == null,
            reminderMinutesBefore: updated.reminderMinutesBefore,
            clearReminder: updated.reminderMinutesBefore == null,
            isCompleted: nextCompleted,
            completedDates: nextCompletedDates,
          );
          blocksChanged = true;
        }
      } finally {
        _isSyncing = false;
      }
    }

    notifyListeners();
    await Future.wait([
      _persistTasks(),
      if (blocksChanged) _persistTimeBlocks(),
    ]);
  }

  Future<void> toggleTaskCompleted(String taskId) async {
    final idx = _tasks.indexWhere((t) => t.id == taskId);
    if (idx == -1) return;
    final current = _tasks[idx];
    final nextDone = !current.isCompleted;
    _tasks[idx] = current.copyWith(
      isCompleted: nextDone,
      completedAt: nextDone ? DateTime.now() : null,
      clearCompletedAt: !nextDone,
    );

    var blocksChanged = false;
    if (!_isSyncing) {
      _isSyncing = true;
      try {
        final todayKey = TimeBlock.dateKey(DateTime.now());
        for (var i = 0; i < _timeBlocks.length; i++) {
          final b = _timeBlocks[i];
          if (b.taskId != taskId) continue;
          if (b.recurrence == RecurrenceRule.none) {
            _timeBlocks[i] = b.copyWith(isCompleted: nextDone);
          } else {
            final nextDates = List<String>.from(b.completedDates);
            if (nextDone && !nextDates.contains(todayKey)) {
              nextDates.add(todayKey);
            } else if (!nextDone) {
              nextDates.remove(todayKey);
            }
            _timeBlocks[i] = b.copyWith(completedDates: nextDates);
          }
          blocksChanged = true;
        }
      } finally {
        _isSyncing = false;
      }
    }

    notifyListeners();
    await Future.wait([
      _persistTasks(),
      if (blocksChanged) _persistTimeBlocks(),
    ]);
  }

  Future<void> toggleSubtask(String taskId, String subtaskId) async {
    final idx = _tasks.indexWhere((t) => t.id == taskId);
    if (idx == -1) return;
    final task = _tasks[idx];
    final updatedSubs = task.subtasks
        .map((s) => s.id == subtaskId ? s.copyWith(isCompleted: !s.isCompleted) : s)
        .toList();
    _tasks[idx] = task.copyWith(subtasks: updatedSubs);
    notifyListeners();
    await _persistTasks();
  }

  Future<TodoTask?> deleteTask(String taskId) async {
    final idx = _tasks.indexWhere((t) => t.id == taskId);
    if (idx == -1) return null;
    final removed = _tasks.removeAt(idx);
    if (_activeFocusTaskId == taskId) {
      _activeFocusTaskId = null;
    }
    // Detach task link from any scheduled Timeline blocks so no dangling refs remain.
    var blocksChanged = false;
    for (var i = 0; i < _timeBlocks.length; i++) {
      if (_timeBlocks[i].taskId == taskId) {
        _timeBlocks[i] = _timeBlocks[i].copyWith(clearTaskId: true);
        blocksChanged = true;
      }
    }
    notifyListeners();
    await Future.wait([
      _persistTasks(),
      if (blocksChanged) _persistTimeBlocks(),
    ]);
    return removed;
  }

  Future<void> restoreTask(TodoTask task) async {
    _tasks.add(task);
    _normalizeOrder();
    notifyListeners();
    await _persistTasks();
  }

  Future<void> reorderTaskSubset(
      List<TodoTask> subset, int oldIndex, int newIndex) async {
    final reordered = List<TodoTask>.from(subset);
    final moved = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, moved);

    // Assign sequential orderIndex values preserving relative slots
    final slots = subset.map((t) => t.orderIndex).toList()..sort();
    for (var i = 0; i < reordered.length; i++) {
      final idx = _tasks.indexWhere((t) => t.id == reordered[i].id);
      if (idx != -1) {
        _tasks[idx] = _tasks[idx].copyWith(orderIndex: slots[i]);
      }
    }
    notifyListeners();
    await _persistTasks();
  }

  void _normalizeOrder() {
    final sorted = List<TodoTask>.from(_tasks)
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    for (var i = 0; i < sorted.length; i++) {
      final idx = _tasks.indexWhere((t) => t.id == sorted[i].id);
      if (idx != -1) {
        _tasks[idx] = _tasks[idx].copyWith(orderIndex: i);
      }
    }
  }

  Future<void> clearCompletedTasks() async {
    _tasks.removeWhere((t) => t.isCompleted);
    notifyListeners();
    await _persistTasks();
  }

  // Category CRUD
  Future<void> addCategory({
    required String name,
    required String colorHex,
    required String iconKey,
  }) async {
    final category = TaskCategory(
      id: _uuid.v4(),
      name: name.trim(),
      colorHex: colorHex,
      iconKey: iconKey,
    );
    _categories.add(category);
    notifyListeners();
    await _persistCategories();
  }

  Future<void> updateCategory(TaskCategory updated) async {
    final idx = _categories.indexWhere((c) => c.id == updated.id);
    if (idx == -1) return;
    _categories[idx] = updated;
    notifyListeners();
    await _persistCategories();
  }

  Future<TaskCategory?> deleteCategory(String categoryId) async {
    final idx = _categories.indexWhere((c) => c.id == categoryId);
    if (idx == -1) return null;
    final removed = _categories.removeAt(idx);
    final fallbackId = _categories.isNotEmpty ? _categories.first.id : 'general';
    var tasksChanged = false;
    for (var i = 0; i < _tasks.length; i++) {
      if (_tasks[i].categoryId == categoryId) {
        _tasks[i] = _tasks[i].copyWith(categoryId: fallbackId);
        tasksChanged = true;
      }
    }
    var blocksChanged = false;
    for (var i = 0; i < _timeBlocks.length; i++) {
      if (_timeBlocks[i].categoryId == categoryId) {
        _timeBlocks[i] = _timeBlocks[i].copyWith(categoryId: fallbackId);
        blocksChanged = true;
      }
    }
    var habitsChanged = false;
    for (var i = 0; i < _habits.length; i++) {
      if (_habits[i].categoryId == categoryId) {
        _habits[i] = _habits[i].copyWith(categoryId: fallbackId);
        habitsChanged = true;
      }
    }
    notifyListeners();
    await Future.wait([
      _persistCategories(),
      if (tasksChanged) _persistTasks(),
      if (blocksChanged) _persistTimeBlocks(),
      if (habitsChanged) _persistHabits(),
    ]);
    return removed;
  }

  // Focus sessions & settings
  Future<void> recordFocusSession({
    String? taskId,
    required String taskTitle,
    required int durationMinutes,
  }) async {
    final record = FocusSessionRecord(
      id: _uuid.v4(),
      taskId: taskId,
      taskTitle: taskTitle,
      durationMinutes: durationMinutes,
      completedAt: DateTime.now(),
    );
    _focusSessions.insert(0, record);
    if (_focusSessions.length > 50) {
      _focusSessions = _focusSessions.take(50).toList();
    }
    if (taskId != null) {
      final idx = _tasks.indexWhere((t) => t.id == taskId);
      if (idx != -1) {
        _tasks[idx] = _tasks[idx].copyWith(
          focusMinutesSpent: _tasks[idx].focusMinutesSpent + durationMinutes,
        );
        await _persistTasks();
      }
    }
    notifyListeners();
    await _persistFocus();
  }

  Future<void> updateFocusSettings({
    int? pomodoro,
    int? shortBreak,
    int? longBreak,
    int? dailyGoal,
  }) async {
    if (pomodoro != null) pomodoroMinutes = pomodoro;
    if (shortBreak != null) shortBreakMinutes = shortBreak;
    if (longBreak != null) longBreakMinutes = longBreak;
    if (dailyGoal != null) dailyFocusGoalMinutes = dailyGoal;
    notifyListeners();
    await _persistSettings();
  }

  // Time Blocking queries & calculations
  TimeBlock? timeBlockById(String? id) {
    if (id == null) return null;
    for (final block in _timeBlocks) {
      if (block.id == id) return block;
    }
    return null;
  }

  bool hasTimeBlocksOnDate(DateTime date) {
    for (final b in _timeBlocks) {
      if (b.occursOn(date)) return true;
    }
    return false;
  }

  List<TimeBlock> timeBlocksForDate(DateTime date) {
    final matching = _timeBlocks.where((b) => b.occursOn(date)).toList();
    matching.sort((a, b) {
      final startCmp = a.startMinutes.compareTo(b.startMinutes);
      if (startCmp != 0) return startCmp;
      return b.durationMinutes.compareTo(a.durationMinutes);
    });
    return matching;
  }

  static int plannedMinutesFromBlocks(List<TimeBlock> blocks) {
    if (blocks.isEmpty) return 0;
    final intervals = blocks
        .map((b) => <int>[b.startMinutes, b.endMinutes])
        .toList()
      ..sort((a, b) => a[0].compareTo(b[0]));

    var total = 0;
    var curStart = intervals.first[0];
    var curEnd = intervals.first[1];

    for (var i = 1; i < intervals.length; i++) {
      final nextStart = intervals[i][0];
      final nextEnd = intervals[i][1];
      if (nextStart <= curEnd) {
        if (nextEnd > curEnd) curEnd = nextEnd;
      } else {
        total += curEnd - curStart;
        curStart = nextStart;
        curEnd = nextEnd;
      }
    }
    total += curEnd - curStart;
    return total.clamp(0, 1440);
  }

  /// Calculates merged planned minutes for [date] so overlapping blocks
  /// are never double-counted.
  int plannedMinutesForDate(DateTime date) =>
      plannedMinutesFromBlocks(timeBlocksForDate(date));

  int freeMinutesForDate(DateTime date) {
    return (1440 - plannedMinutesForDate(date)).clamp(0, 1440);
  }

  int completedTimeBlockCountForDate(DateTime date) {
    return timeBlocksForDate(date).where((b) => b.isCompletedOn(date)).length;
  }

  double timeBlockProgressForDate(DateTime date) {
    final blocks = timeBlocksForDate(date);
    if (blocks.isEmpty) return 0.0;
    final done = blocks.where((b) => b.isCompletedOn(date)).length;
    return (done / blocks.length).clamp(0.0, 1.0);
  }

  static List<FreeTimeGap> freeTimeGapsFromBlocks(
    List<TimeBlock> blocks, {
    int minGapMinutes = 20,
    int windowStartMinutes = 360,
    int windowEndMinutes = 1380,
  }) {
    if (blocks.isEmpty) return const [];

    final intervals = blocks
        .map((b) => <int>[b.startMinutes, b.endMinutes])
        .toList()
      ..sort((a, b) => a[0].compareTo(b[0]));

    final merged = <List<int>>[];
    for (final interval in intervals) {
      if (merged.isEmpty || interval[0] > merged.last[1]) {
        merged.add(<int>[interval[0], interval[1]]);
      } else if (interval[1] > merged.last[1]) {
        merged.last[1] = interval[1];
      }
    }

    final gaps = <FreeTimeGap>[];
    for (var i = 0; i < merged.length - 1; i++) {
      final gapStart = merged[i][1];
      final gapEnd = merged[i + 1][0];
      if (gapEnd - gapStart >= minGapMinutes &&
          gapEnd > windowStartMinutes &&
          gapStart < windowEndMinutes) {
        gaps.add(FreeTimeGap(startMinutes: gapStart, endMinutes: gapEnd));
      }
    }
    return gaps;
  }

  /// Identifies meaningful free-time gaps between scheduled blocks for [date].
  /// Merges overlapping intervals so gaps are never falsely reported inside
  /// simultaneous events. Returns an empty list on days with zero blocks.
  List<FreeTimeGap> freeTimeGapsForDate(
    DateTime date, {
    int minGapMinutes = 20,
    int windowStartMinutes = 360,
    int windowEndMinutes = 1380,
  }) =>
      freeTimeGapsFromBlocks(
        timeBlocksForDate(date),
        minGapMinutes: minGapMinutes,
        windowStartMinutes: windowStartMinutes,
        windowEndMinutes: windowEndMinutes,
      );

  static Set<String> overlappingBlockIdsFromBlocks(List<TimeBlock> blocks) {
    final ids = <String>{};
    for (var i = 0; i < blocks.length; i++) {
      for (var j = i + 1; j < blocks.length; j++) {
        if (blocks[i].overlapsWith(blocks[j])) {
          ids.add(blocks[i].id);
          ids.add(blocks[j].id);
        }
      }
    }
    return ids;
  }

  Set<String> overlappingBlockIdsForDate(DateTime date) =>
      overlappingBlockIdsFromBlocks(timeBlocksForDate(date));

  List<TimeBlock> findOverlapsForCandidate({
    required DateTime date,
    required int startMinutes,
    required int durationMinutes,
    String? excludeId,
  }) {
    final candidate = TimeBlock(
      id: excludeId ?? '__candidate__',
      title: '',
      date: date,
      startMinutes: startMinutes,
      durationMinutes: durationMinutes,
      createdAt: DateTime.now(),
    );
    return timeBlocksForDate(date)
        .where((b) => b.id != excludeId && candidate.overlapsWith(b))
        .toList();
  }

  // TimeBlock CRUD
  Future<TimeBlock> addTimeBlock({
    required String title,
    String notes = '',
    required DateTime date,
    required int startMinutes,
    required int durationMinutes,
    String categoryId = 'work',
    String? colorHex,
    String? taskId,
    int? reminderMinutesBefore,
    RecurrenceRule recurrence = RecurrenceRule.none,
  }) async {
    final normalizedDate = DateTime(date.year, date.month, date.day);
    final snappedStart =
        TimeBlock.snapTo5(startMinutes).clamp(0, TimeBlock.maxStartMinutes);
    final maxDur =
        (1440 - snappedStart).clamp(TimeBlock.minDurationMinutes, 1440);
    final snappedDur = TimeBlock.snapTo5(durationMinutes)
        .clamp(TimeBlock.minDurationMinutes, maxDur);

    final linkedTask = taskById(taskId);
    final block = TimeBlock(
      id: _uuid.v4(),
      title: title.trim(),
      notes: notes.trim(),
      date: normalizedDate,
      startMinutes: snappedStart,
      durationMinutes: snappedDur,
      categoryId: categoryId,
      colorHex: colorHex ?? linkedTask?.colorHex,
      taskId: taskId,
      reminderMinutesBefore:
          reminderMinutesBefore ?? linkedTask?.reminderMinutesBefore,
      recurrence: recurrence,
      createdAt: DateTime.now(),
    );
    _timeBlocks.add(block);
    notifyListeners();
    await _persistTimeBlocks();
    return block;
  }

  List<TimeBlock> timeBlocksForTask(String taskId) {
    return _timeBlocks.where((b) => b.taskId == taskId).toList()
      ..sort((a, b) {
        final d = a.date.compareTo(b.date);
        if (d != 0) return d;
        return a.startMinutes.compareTo(b.startMinutes);
      });
  }

  Future<void> updateTimeBlock(TimeBlock updated) async {
    final idx = _timeBlocks.indexWhere((b) => b.id == updated.id);
    if (idx == -1) return;
    _timeBlocks[idx] = updated;

    var tasksChanged = false;
    var otherBlocksChanged = false;
    if (!_isSyncing && updated.taskId != null) {
      final tIdx = _tasks.indexWhere((t) => t.id == updated.taskId);
      if (tIdx != -1) {
        _isSyncing = true;
        try {
          final linked = _tasks[tIdx];
          final syncedTask = linked.copyWith(
            title: updated.title,
            categoryId: updated.categoryId,
            colorHex: updated.colorHex,
            clearColor: updated.colorHex == null,
            reminderMinutesBefore: updated.reminderMinutesBefore,
            clearReminder: updated.reminderMinutesBefore == null,
          );
          _tasks[tIdx] = syncedTask;
          tasksChanged = true;

          // Keep sibling work sessions for the same task in sync on metadata
          for (var i = 0; i < _timeBlocks.length; i++) {
            final sibling = _timeBlocks[i];
            if (sibling.id == updated.id || sibling.taskId != updated.taskId) {
              continue;
            }
            _timeBlocks[i] = sibling.copyWith(
              title: updated.title,
              categoryId: updated.categoryId,
              colorHex: updated.colorHex,
              clearColor: updated.colorHex == null,
              reminderMinutesBefore: updated.reminderMinutesBefore,
              clearReminder: updated.reminderMinutesBefore == null,
            );
            otherBlocksChanged = true;
          }
        } finally {
          _isSyncing = false;
        }
      }
    }

    notifyListeners();
    await Future.wait([
      _persistTimeBlocks(),
      if (tasksChanged || otherBlocksChanged) _persistTasks(),
    ]);
  }

  Future<void> toggleTimeBlockCompleted(String blockId, DateTime date) async {
    final idx = _timeBlocks.indexWhere((b) => b.id == blockId);
    if (idx == -1) return;
    final current = _timeBlocks[idx];
    final bool nextDone;

    if (current.recurrence == RecurrenceRule.none) {
      nextDone = !current.isCompleted;
      _timeBlocks[idx] = current.copyWith(isCompleted: nextDone);
    } else {
      final key = TimeBlock.dateKey(date);
      final nextDates = List<String>.from(current.completedDates);
      if (nextDates.contains(key)) {
        nextDates.remove(key);
        nextDone = false;
      } else {
        nextDates.add(key);
        nextDone = true;
      }
      _timeBlocks[idx] = current.copyWith(completedDates: nextDates);
    }

    var tasksChanged = false;
    if (!_isSyncing && current.taskId != null) {
      final tIdx = _tasks.indexWhere((t) => t.id == current.taskId);
      if (tIdx != -1) {
        _isSyncing = true;
        try {
          _tasks[tIdx] = _tasks[tIdx].copyWith(
            isCompleted: nextDone,
            completedAt: nextDone ? DateTime.now() : null,
            clearCompletedAt: !nextDone,
          );
          tasksChanged = true;
        } finally {
          _isSyncing = false;
        }
      }
    }

    notifyListeners();
    await Future.wait([
      _persistTimeBlocks(),
      if (tasksChanged) _persistTasks(),
    ]);
  }

  Future<void> updateNotificationSettings(NotificationSettings next) async {
    _notificationSettings = next;
    _scheduleRevision += 1;
    notifyListeners();
    await _prefs?.setString(_notifSettingsKey, jsonEncode(next.toJson()));
  }

  Future<TimeBlock?> duplicateTimeBlock(
    String blockId,
    DateTime targetDate,
  ) async {
    final source = timeBlockById(blockId);
    if (source == null) return null;

    var nextStart = source.endMinutes;
    if (nextStart + TimeBlock.minDurationMinutes > 1440) {
      nextStart = (source.startMinutes - source.durationMinutes)
          .clamp(0, TimeBlock.maxStartMinutes);
    }
    final maxDur = (1440 - nextStart).clamp(TimeBlock.minDurationMinutes, 1440);
    final nextDur =
        source.durationMinutes.clamp(TimeBlock.minDurationMinutes, maxDur);

    return addTimeBlock(
      title: source.title,
      notes: source.notes,
      date: targetDate,
      startMinutes: nextStart,
      durationMinutes: nextDur,
      categoryId: source.categoryId,
      colorHex: source.colorHex,
      taskId: source.taskId,
      reminderMinutesBefore: source.reminderMinutesBefore,
      recurrence: RecurrenceRule.none,
    );
  }

  Future<TimeBlock?> deleteTimeBlock(String blockId) async {
    final idx = _timeBlocks.indexWhere((b) => b.id == blockId);
    if (idx == -1) return null;
    final removed = _timeBlocks.removeAt(idx);
    if (_activeFocusBlockId == blockId) {
      _activeFocusBlockId = null;
    }
    notifyListeners();
    await _persistTimeBlocks();
    return removed;
  }

  Future<void> restoreTimeBlock(TimeBlock block) async {
    _timeBlocks.add(block);
    notifyListeners();
    await _persistTimeBlocks();
  }

  // Habit queries, stats & CRUD
  Habit? habitById(String? id) {
    if (id == null) return null;
    for (final h in _habits) {
      if (h.id == id) return h;
    }
    return null;
  }

  List<Habit> habitsDueOn(DateTime date) {
    return _habits.where((h) => h.isScheduledOn(date)).toList();
  }

  int habitsCompletedCountOn(DateTime date) {
    return habitsDueOn(date).where((h) => h.isCompletedOn(date)).length;
  }

  double dailyHabitProgress(DateTime date) {
    final due = habitsDueOn(date);
    if (due.isEmpty) return 0.0;
    final done = due.where((h) => h.isCompletedOn(date)).length;
    return (done / due.length).clamp(0.0, 1.0);
  }

  int get bestCurrentHabitStreak {
    if (_habits.isEmpty) return 0;
    return _habits
        .map((h) => h.currentStreak())
        .reduce((a, b) => a > b ? a : b);
  }

  int get bestLongestHabitStreak {
    if (_habits.isEmpty) return 0;
    return _habits
        .map((h) => h.longestStreak())
        .reduce((a, b) => a > b ? a : b);
  }

  double habitCompletionRateForDays(int days, [DateTime? referenceDate]) {
    if (_habits.isEmpty) return 0.0;
    final sum = _habits.fold<double>(
      0.0,
      (acc, h) => acc + h.completionRateInLastDays(days, referenceDate),
    );
    return (sum / _habits.length).clamp(0.0, 1.0);
  }

  /// Returns normalized heatmap intensity (0.0 .. 1.0) per date key
  /// for the most recent [days] days ending on [endDate].
  Map<String, double> habitHeatmapIntensities(int days, [DateTime? endDate]) {
    final end = endDate ?? DateTime.now();
    final endDay = DateTime(end.year, end.month, end.day);
    final result = <String, double>{};
    for (var i = days - 1; i >= 0; i--) {
      final d = endDay.subtract(Duration(days: i));
      final key = Habit.dateKey(d);
      final due = _habits.where((h) => h.isScheduledOn(d)).toList();
      if (due.isEmpty) {
        result[key] = 0.0;
      } else {
        final done = due.where((h) => h.isCompletedOn(d)).length;
        result[key] = (done / due.length).clamp(0.0, 1.0);
      }
    }
    return result;
  }

  Future<Habit> addHabit({
    required String title,
    String notes = '',
    String categoryId = 'wellness',
    String iconKey = 'sparkles',
    String colorHex = '#D5FA65',
    HabitFrequency frequency = HabitFrequency.daily,
    List<int> weekdays = const [1, 2, 3, 4, 5, 6, 7],
    int weeklyTarget = 3,
    int? reminderMinutes,
  }) async {
    final now = DateTime.now();
    final habit = Habit(
      id: _uuid.v4(),
      title: title.trim(),
      notes: notes.trim(),
      categoryId: categoryId,
      iconKey: iconKey,
      colorHex: colorHex,
      frequency: frequency,
      weekdays: frequency == HabitFrequency.daily
          ? const [1, 2, 3, 4, 5, 6, 7]
          : (weekdays.isEmpty ? const [1, 2, 3, 4, 5] : weekdays),
      weeklyTarget: weeklyTarget.clamp(1, 7),
      reminderMinutes: reminderMinutes,
      completedDates: const [],
      createdAt: DateTime(now.year, now.month, now.day),
    );
    _habits.add(habit);
    notifyListeners();
    await _persistHabits();
    return habit;
  }

  Future<void> updateHabit(Habit updated) async {
    final idx = _habits.indexWhere((h) => h.id == updated.id);
    if (idx == -1) return;
    _habits[idx] = updated;
    notifyListeners();
    await _persistHabits();
  }

  Future<void> toggleHabitOnDate(String habitId, DateTime date) async {
    final idx = _habits.indexWhere((h) => h.id == habitId);
    if (idx == -1) return;
    final current = _habits[idx];
    final key = Habit.dateKey(date);
    final nextDates = List<String>.from(current.completedDates);
    if (nextDates.contains(key)) {
      nextDates.remove(key);
    } else {
      nextDates.add(key);
    }
    _habits[idx] = current.copyWith(completedDates: nextDates);
    notifyListeners();
    await _persistHabits();
  }

  Future<Habit?> deleteHabit(String habitId) async {
    final idx = _habits.indexWhere((h) => h.id == habitId);
    if (idx == -1) return null;
    final removed = _habits.removeAt(idx);
    notifyListeners();
    await _persistHabits();
    return removed;
  }

  Future<void> restoreHabit(Habit habit) async {
    _habits.add(habit);
    notifyListeners();
    await _persistHabits();
  }

  // Independent Checklists (separate from Tasks, Timeline & Lists/Categories)
  Future<void> _persistChecklists() async {
    await _prefs?.setString(
      _checklistsKey,
      jsonEncode(_checklists.map((c) => c.toJson()).toList()),
    );
  }

  Checklist? checklistById(String? id) {
    if (id == null) return null;
    for (final c in _checklists) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<Checklist> addChecklist({
    required String name,
    String iconKey = 'shopping',
    String colorHex = '#D5FA65',
    bool isPinned = false,
    List<ChecklistItem> items = const [],
  }) async {
    final now = DateTime.now();
    final checklist = Checklist(
      id: _uuid.v4(),
      name: name.trim(),
      iconKey: iconKey,
      colorHex: colorHex,
      isPinned: isPinned,
      items: items,
      createdAt: now,
      updatedAt: now,
    );
    _checklists.insert(0, checklist);
    notifyListeners();
    await _persistChecklists();
    return checklist;
  }

  Future<void> updateChecklist(Checklist updated) async {
    final idx = _checklists.indexWhere((c) => c.id == updated.id);
    if (idx == -1) return;
    _checklists[idx] = updated.copyWith(updatedAt: DateTime.now());
    notifyListeners();
    await _persistChecklists();
  }

  Future<void> toggleChecklistPinned(String checklistId) async {
    final idx = _checklists.indexWhere((c) => c.id == checklistId);
    if (idx == -1) return;
    final current = _checklists[idx];
    _checklists[idx] = current.copyWith(
      isPinned: !current.isPinned,
      updatedAt: DateTime.now(),
    );
    notifyListeners();
    await _persistChecklists();
  }

  Future<Checklist?> duplicateChecklist(String checklistId) async {
    final source = checklistById(checklistId);
    if (source == null) return null;
    final copiedItems = source.sortedItems
        .asMap()
        .entries
        .map(
          (e) => ChecklistItem(
            id: _uuid.v4(),
            title: e.value.title,
            quantity: e.value.quantity,
            isCompleted: false,
            orderIndex: e.key,
          ),
        )
        .toList();
    return addChecklist(
      name: '${source.name} (Copy)',
      iconKey: source.iconKey,
      colorHex: source.colorHex,
      isPinned: false,
      items: copiedItems,
    );
  }

  Future<Checklist?> deleteChecklist(String checklistId) async {
    final idx = _checklists.indexWhere((c) => c.id == checklistId);
    if (idx == -1) return null;
    final removed = _checklists.removeAt(idx);
    notifyListeners();
    await _persistChecklists();
    return removed;
  }

  Future<void> restoreChecklist(Checklist checklist) async {
    _checklists.add(checklist);
    notifyListeners();
    await _persistChecklists();
  }

  Future<ChecklistItem?> addChecklistItem({
    required String checklistId,
    required String title,
    String? quantity,
  }) async {
    final idx = _checklists.indexWhere((c) => c.id == checklistId);
    final trimmed = title.trim();
    if (idx == -1 || trimmed.isEmpty) return null;
    final current = _checklists[idx];
    final nextOrder = current.items.isEmpty
        ? 0
        : current.items
                .map((i) => i.orderIndex)
                .reduce((a, b) => a > b ? a : b) +
            1;
    final item = ChecklistItem(
      id: _uuid.v4(),
      title: trimmed,
      quantity: (quantity != null && quantity.trim().isNotEmpty)
          ? quantity.trim()
          : null,
      orderIndex: nextOrder,
    );
    _checklists[idx] = current.copyWith(
      items: [...current.items, item],
      updatedAt: DateTime.now(),
    );
    notifyListeners();
    await _persistChecklists();
    return item;
  }

  Future<void> updateChecklistItem(
    String checklistId,
    ChecklistItem updated,
  ) async {
    final idx = _checklists.indexWhere((c) => c.id == checklistId);
    if (idx == -1) return;
    final current = _checklists[idx];
    final nextItems = current.items
        .map((i) => i.id == updated.id ? updated : i)
        .toList();
    _checklists[idx] = current.copyWith(
      items: nextItems,
      updatedAt: DateTime.now(),
    );
    notifyListeners();
    await _persistChecklists();
  }

  Future<void> toggleChecklistItem(String checklistId, String itemId) async {
    final idx = _checklists.indexWhere((c) => c.id == checklistId);
    if (idx == -1) return;
    final current = _checklists[idx];
    final nextItems = current.items
        .map(
          (i) => i.id == itemId
              ? i.copyWith(isCompleted: !i.isCompleted)
              : i,
        )
        .toList();
    _checklists[idx] = current.copyWith(
      items: nextItems,
      updatedAt: DateTime.now(),
    );
    notifyListeners();
    await _persistChecklists();
  }

  Future<void> deleteChecklistItem(String checklistId, String itemId) async {
    final idx = _checklists.indexWhere((c) => c.id == checklistId);
    if (idx == -1) return;
    final current = _checklists[idx];
    final nextItems = current.items.where((i) => i.id != itemId).toList();
    _checklists[idx] = current.copyWith(
      items: nextItems,
      updatedAt: DateTime.now(),
    );
    notifyListeners();
    await _persistChecklists();
  }

  Future<void> reorderChecklistItems(
    String checklistId,
    int oldIndex,
    int newIndex,
  ) async {
    final idx = _checklists.indexWhere((c) => c.id == checklistId);
    if (idx == -1) return;
    final current = _checklists[idx];
    final sorted = current.sortedItems;
    if (oldIndex < 0 || oldIndex >= sorted.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    final clampedNew = newIndex.clamp(0, sorted.length - 1);
    final moved = sorted.removeAt(oldIndex);
    sorted.insert(clampedNew, moved);

    final reindexed = sorted
        .asMap()
        .entries
        .map((e) => e.value.copyWith(orderIndex: e.key))
        .toList();
    _checklists[idx] = current.copyWith(
      items: reindexed,
      updatedAt: DateTime.now(),
    );
    notifyListeners();
    await _persistChecklists();
  }

  Future<void> resetChecklistItems(String checklistId) async {
    final idx = _checklists.indexWhere((c) => c.id == checklistId);
    if (idx == -1) return;
    final current = _checklists[idx];
    final reset = current.items
        .map((i) => i.copyWith(isCompleted: false))
        .toList();
    _checklists[idx] = current.copyWith(
      items: reset,
      updatedAt: DateTime.now(),
    );
    notifyListeners();
    await _persistChecklists();
  }
}

class FreeTimeGap {
  const FreeTimeGap({
    required this.startMinutes,
    required this.endMinutes,
  });

  final int startMinutes;
  final int endMinutes;

  int get durationMinutes => (endMinutes - startMinutes).clamp(0, 1440);
  String get label => '${TimeBlock.formatDuration(durationMinutes)} free';
}

