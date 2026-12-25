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

  final Uuid _uuid = const Uuid();
  SharedPreferences? _prefs;

  List<TodoTask> _tasks = [];
  List<TaskCategory> _categories = [];
  List<FocusSessionRecord> _focusSessions = [];
  List<TimeBlock> _timeBlocks = [];
  List<Habit> _habits = [];
  bool _initialized = false;

  // Focus Timer preferences
  int pomodoroMinutes = 25;
  int shortBreakMinutes = 5;
  int longBreakMinutes = 15;
  int dailyFocusGoalMinutes = 90;

  // Active task linked to Focus screen
  String? _activeFocusTaskId;
  String? get activeFocusTaskId => _activeFocusTaskId;

  bool get initialized => _initialized;
  List<TodoTask> get tasks => List.unmodifiable(_tasks);
  List<TaskCategory> get categories => List.unmodifiable(_categories);
  List<FocusSessionRecord> get focusSessions =>
      List.unmodifiable(_focusSessions);
  List<TimeBlock> get timeBlocks => List.unmodifiable(_timeBlocks);
  List<Habit> get habits => List.unmodifiable(_habits);

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final categoriesJson = _prefs?.getString(_categoriesKey);
    final tasksJson = _prefs?.getString(_tasksKey);
    final focusJson = _prefs?.getString(_focusKey);
    final settingsJson = _prefs?.getString(_settingsKey);
    final timeBlocksJson = _prefs?.getString(_timeBlocksKey);
    final habitsJson = _prefs?.getString(_habitsKey);

    if (settingsJson != null) {
      final map = jsonDecode(settingsJson) as Map<String, dynamic>;
      pomodoroMinutes = map['pomodoroMinutes'] as int? ?? 25;
      shortBreakMinutes = map['shortBreakMinutes'] as int? ?? 5;
      longBreakMinutes = map['longBreakMinutes'] as int? ?? 15;
      dailyFocusGoalMinutes = map['dailyFocusGoalMinutes'] as int? ?? 90;
    }

    if (categoriesJson != null && tasksJson != null) {
      _categories = (jsonDecode(categoriesJson) as List<dynamic>)
          .map((e) => TaskCategory.fromJson(e as Map<String, dynamic>))
          .toList();
      _tasks = (jsonDecode(tasksJson) as List<dynamic>)
          .map((e) => TodoTask.fromJson(e as Map<String, dynamic>))
          .toList();
      if (focusJson != null) {
        _focusSessions = (jsonDecode(focusJson) as List<dynamic>)
            .map((e) => FocusSessionRecord.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      if (timeBlocksJson != null) {
        _timeBlocks = (jsonDecode(timeBlocksJson) as List<dynamic>)
            .map((e) => TimeBlock.fromJson(e as Map<String, dynamic>))
            .toList();
      } else {
        _seedInitialTimeBlocks();
        await _persistTimeBlocks();
      }
      if (habitsJson != null) {
        _habits = (jsonDecode(habitsJson) as List<dynamic>)
            .map((e) => Habit.fromJson(e as Map<String, dynamic>))
            .toList();
      } else {
        _seedInitialHabits();
        await _persistHabits();
      }
    } else {
      _seedInitialData();
      _seedInitialTimeBlocks();
      _seedInitialHabits();
      await _persistAll();
    }

    _initialized = true;
    notifyListeners();
  }

  void _seedInitialData() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    _categories = const [
      TaskCategory(
        id: 'work',
        name: 'Work',
        colorHex: '#D5FA65',
        iconKey: 'briefcase',
      ),
      TaskCategory(
        id: 'personal',
        name: 'Personal',
        colorHex: '#C9B699',
        iconKey: 'person',
      ),
      TaskCategory(
        id: 'wellness',
        name: 'Wellness',
        colorHex: '#82AB93',
        iconKey: 'heart',
      ),
      TaskCategory(
        id: 'reading',
        name: 'Reading',
        colorHex: '#7D92A6',
        iconKey: 'book',
      ),
      TaskCategory(
        id: 'errands',
        name: 'Errands',
        colorHex: '#D96D55',
        iconKey: 'shopping',
      ),
    ];

    _tasks = [
      TodoTask(
        id: _uuid.v4(),
        title: 'Finalize Q1 product roadmap deck',
        notes: 'Keep slide count tight — lead with customer retention metrics and mobile milestones.',
        dueDate: today.add(const Duration(hours: 15)),
        hasDueTime: true,
        priority: TaskPriority.high,
        categoryId: 'work',
        subtasks: [
          Subtask(id: _uuid.v4(), title: 'Verify onboarding funnel numbers', isCompleted: true),
          Subtask(id: _uuid.v4(), title: 'Polish timeline graphic', isCompleted: true),
          Subtask(id: _uuid.v4(), title: 'Export PDF preview for review'),
        ],
        createdAt: now.subtract(const Duration(hours: 18)),
        focusMinutesSpent: 25,
        orderIndex: 0,
      ),
      TodoTask(
        id: _uuid.v4(),
        title: 'Evening 5 km tempo run',
        notes: 'Warm up along the park loop before picking up pace.',
        dueDate: today.add(const Duration(hours: 18, minutes: 30)),
        hasDueTime: true,
        priority: TaskPriority.medium,
        categoryId: 'wellness',
        createdAt: now.subtract(const Duration(hours: 14)),
        orderIndex: 1,
      ),
      TodoTask(
        id: _uuid.v4(),
        title: 'Review design tokens with Elena',
        notes: 'Check OLED contrast ratios and amber accent accessibility.',
        dueDate: today.add(const Duration(hours: 16)),
        hasDueTime: true,
        priority: TaskPriority.high,
        categoryId: 'work',
        subtasks: [
          Subtask(id: _uuid.v4(), title: 'Audit dark mode typography scale', isCompleted: true),
          Subtask(id: _uuid.v4(), title: 'Approve empty state illustrations'),
        ],
        createdAt: now.subtract(const Duration(hours: 10)),
        orderIndex: 2,
      ),
      TodoTask(
        id: _uuid.v4(),
        title: 'Order single-origin pour-over beans',
        notes: 'Ethiopian light roast from the roastery downtown.',
        dueDate: today,
        hasDueTime: false,
        priority: TaskPriority.low,
        categoryId: 'errands',
        createdAt: now.subtract(const Duration(hours: 6)),
        orderIndex: 3,
      ),
      TodoTask(
        id: _uuid.v4(),
        title: 'Read two chapters of The Design of Everyday Things',
        notes: 'Take notes on signifiers and tactile feedback.',
        dueDate: today.add(const Duration(days: 1)),
        hasDueTime: false,
        priority: TaskPriority.low,
        categoryId: 'reading',
        createdAt: now.subtract(const Duration(days: 1)),
        orderIndex: 4,
      ),
      TodoTask(
        id: _uuid.v4(),
        title: 'Book weekend train tickets',
        dueDate: today.add(const Duration(days: 2, hours: 11)),
        hasDueTime: true,
        priority: TaskPriority.medium,
        categoryId: 'personal',
        createdAt: now.subtract(const Duration(days: 1, hours: 4)),
        orderIndex: 5,
      ),
      TodoTask(
        id: _uuid.v4(),
        title: 'Prepare weekly reflection notes',
        dueDate: today.add(const Duration(days: 4)),
        hasDueTime: false,
        priority: TaskPriority.medium,
        categoryId: 'personal',
        subtasks: [
          Subtask(id: _uuid.v4(), title: 'Highlight top 3 wins'),
          Subtask(id: _uuid.v4(), title: 'Plan next Monday deep work blocks'),
        ],
        createdAt: now.subtract(const Duration(days: 2)),
        orderIndex: 6,
      ),
      TodoTask(
        id: _uuid.v4(),
        title: 'Renew studio photography pass',
        dueDate: today.subtract(const Duration(days: 1)),
        hasDueTime: false,
        priority: TaskPriority.medium,
        categoryId: 'errands',
        createdAt: now.subtract(const Duration(days: 4)),
        orderIndex: 7,
      ),
      TodoTask(
        id: _uuid.v4(),
        title: 'Morning breathwork & stretch',
        isCompleted: true,
        dueDate: today.add(const Duration(hours: 7)),
        hasDueTime: true,
        priority: TaskPriority.low,
        categoryId: 'wellness',
        createdAt: now.subtract(const Duration(days: 1)),
        completedAt: now.subtract(const Duration(hours: 4)),
        orderIndex: 8,
      ),
    ];

    _focusSessions = [
      FocusSessionRecord(
        id: _uuid.v4(),
        taskId: _tasks.first.id,
        taskTitle: _tasks.first.title,
        durationMinutes: 25,
        completedAt: now.subtract(const Duration(hours: 2)),
      ),
    ];
  }

  void _seedInitialTimeBlocks() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final roadmapTask = _tasks.isNotEmpty ? _tasks.first : null;
    final runTask = _tasks.length > 1 ? _tasks[1] : null;
    final elenaTask = _tasks.length > 2 ? _tasks[2] : null;

    _timeBlocks = [
      TimeBlock(
        id: _uuid.v4(),
        title: roadmapTask?.title ?? 'Deep Focus — Q1 Roadmap',
        notes: 'Uninterrupted strategy and slide polish session.',
        date: today,
        startMinutes: 9 * 60,
        durationMinutes: 90,
        categoryId: 'work',
        taskId: roadmapTask?.id,
        reminderMinutesBefore: 15,
        createdAt: now.subtract(const Duration(hours: 12)),
      ),
      TimeBlock(
        id: _uuid.v4(),
        title: elenaTask?.title ?? 'Review design tokens with Elena',
        notes: 'Confirm OLED contrast and amber accent hierarchy.',
        date: today,
        startMinutes: 11 * 60,
        durationMinutes: 45,
        categoryId: 'work',
        taskId: elenaTask?.id,
        reminderMinutesBefore: 10,
        createdAt: now.subtract(const Duration(hours: 10)),
      ),
      TimeBlock(
        id: _uuid.v4(),
        title: 'Quiet Reading & Reflection',
        notes: 'Two chapters away from screens.',
        date: today,
        startMinutes: 14 * 60,
        durationMinutes: 60,
        categoryId: 'reading',
        recurrence: RecurrenceRule.daily,
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      TimeBlock(
        id: _uuid.v4(),
        title: runTask?.title ?? 'Evening 5 km tempo run',
        notes: 'Park loop warmup, steady pace finish.',
        date: today,
        startMinutes: 18 * 60 + 30,
        durationMinutes: 60,
        categoryId: 'wellness',
        taskId: runTask?.id,
        reminderMinutesBefore: 30,
        recurrence: RecurrenceRule.weekdays,
        createdAt: now.subtract(const Duration(hours: 8)),
      ),
    ];
  }

  void _seedInitialHabits() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    List<String> daysAgo(List<int> offsets) => offsets
        .map((o) => Habit.dateKey(today.subtract(Duration(days: o))))
        .toList();

    _habits = [
      Habit(
        id: _uuid.v4(),
        title: 'Morning hydration',
        notes: 'Full glass of water right after waking up.',
        categoryId: 'wellness',
        iconKey: 'sparkles',
        colorHex: '#D5FA65',
        frequency: HabitFrequency.daily,
        reminderMinutes: 7 * 60 + 30,
        completedDates: daysAgo([0, 1, 2, 3, 4, 5, 6, 8, 9, 10, 12, 13, 15]),
        createdAt: today.subtract(const Duration(days: 28)),
      ),
      Habit(
        id: _uuid.v4(),
        title: 'Read 20 pages',
        notes: 'No screens during the last 30 minutes of the evening.',
        categoryId: 'reading',
        iconKey: 'book',
        colorHex: '#7FA3C2',
        frequency: HabitFrequency.daily,
        reminderMinutes: 21 * 60 + 30,
        completedDates: daysAgo([1, 2, 3, 5, 6, 7, 9, 11, 14, 15, 16]),
        createdAt: today.subtract(const Duration(days: 24)),
      ),
      Habit(
        id: _uuid.v4(),
        title: 'Deep work sprint',
        notes: 'One distraction-free 60-minute focus block.',
        categoryId: 'work',
        iconKey: 'bolt',
        colorHex: '#D5FA65',
        frequency: HabitFrequency.custom,
        weekdays: const [1, 2, 3, 4, 5],
        reminderMinutes: 9 * 60,
        completedDates: daysAgo([1, 2, 3, 4, 7, 8, 9, 10, 11, 14]),
        createdAt: today.subtract(const Duration(days: 21)),
      ),
      Habit(
        id: _uuid.v4(),
        title: 'Strength or cardio workout',
        notes: 'Move for at least 30 minutes.',
        categoryId: 'wellness',
        iconKey: 'heart',
        colorHex: '#7BC49A',
        frequency: HabitFrequency.weekly,
        weeklyTarget: 4,
        reminderMinutes: 18 * 60,
        completedDates: daysAgo([1, 3, 4, 7, 9, 11, 13, 16, 18]),
        createdAt: today.subtract(const Duration(days: 26)),
      ),
    ];
  }

  Future<void> _persistTasks() async {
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
    await _prefs?.setString(
      _timeBlocksKey,
      jsonEncode(_timeBlocks.map((b) => b.toJson()).toList()),
    );
  }

  Future<void> _persistHabits() async {
    await _prefs?.setString(
      _habitsKey,
      jsonEncode(_habits.map((h) => h.toJson()).toList()),
    );
  }

  Future<void> _persistAll() async {
    await Future.wait([
      _persistTasks(),
      _persistCategories(),
      _persistFocus(),
      _persistSettings(),
      _persistTimeBlocks(),
      _persistHabits(),
    ]);
  }

  TaskCategory categoryById(String id) {
    return _categories.firstWhere(
      (c) => c.id == id,
      orElse: () => _categories.isNotEmpty
          ? _categories.first
          : const TaskCategory(
              id: 'personal',
              name: 'Personal',
              colorHex: '#C9B699',
              iconKey: 'person',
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
    notifyListeners();
    await _persistTasks();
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
    notifyListeners();
    await _persistTasks();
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
    notifyListeners();
    await _persistTasks();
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

  Future<void> deleteCategory(String categoryId) async {
    if (_categories.length <= 1) return;
    _categories.removeWhere((c) => c.id == categoryId);
    final fallbackId = _categories.first.id;
    for (var i = 0; i < _tasks.length; i++) {
      if (_tasks[i].categoryId == categoryId) {
        _tasks[i] = _tasks[i].copyWith(categoryId: fallbackId);
      }
    }
    notifyListeners();
    await Future.wait([_persistCategories(), _persistTasks()]);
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

  List<TimeBlock> timeBlocksForDate(DateTime date) {
    final matching = _timeBlocks.where((b) => b.occursOn(date)).toList();
    matching.sort((a, b) {
      final startCmp = a.startMinutes.compareTo(b.startMinutes);
      if (startCmp != 0) return startCmp;
      return b.durationMinutes.compareTo(a.durationMinutes);
    });
    return matching;
  }

  /// Calculates merged planned minutes for [date] so overlapping blocks
  /// are never double-counted.
  int plannedMinutesForDate(DateTime date) {
    final blocks = timeBlocksForDate(date);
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

  int freeMinutesForDate(DateTime date) {
    return (1440 - plannedMinutesForDate(date)).clamp(0, 1440);
  }

  Set<String> overlappingBlockIdsForDate(DateTime date) {
    final blocks = timeBlocksForDate(date);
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
    String? taskId,
    int? reminderMinutesBefore,
    RecurrenceRule recurrence = RecurrenceRule.none,
  }) async {
    final normalizedDate = DateTime(date.year, date.month, date.day);
    final snappedStart = TimeBlock.snapTo15(startMinutes);
    final maxDur = (1440 - snappedStart).clamp(15, 1440);
    final snappedDur = (((durationMinutes + 7.5) ~/ 15) * 15).clamp(15, maxDur);

    final block = TimeBlock(
      id: _uuid.v4(),
      title: title.trim(),
      notes: notes.trim(),
      date: normalizedDate,
      startMinutes: snappedStart,
      durationMinutes: snappedDur,
      categoryId: categoryId,
      taskId: taskId,
      reminderMinutesBefore: reminderMinutesBefore,
      recurrence: recurrence,
      createdAt: DateTime.now(),
    );
    _timeBlocks.add(block);
    notifyListeners();
    await _persistTimeBlocks();
    return block;
  }

  Future<void> updateTimeBlock(TimeBlock updated) async {
    final idx = _timeBlocks.indexWhere((b) => b.id == updated.id);
    if (idx == -1) return;
    _timeBlocks[idx] = updated;
    notifyListeners();
    await _persistTimeBlocks();
  }

  Future<void> toggleTimeBlockCompleted(String blockId, DateTime date) async {
    final idx = _timeBlocks.indexWhere((b) => b.id == blockId);
    if (idx == -1) return;
    final current = _timeBlocks[idx];

    if (current.recurrence == RecurrenceRule.none) {
      _timeBlocks[idx] = current.copyWith(isCompleted: !current.isCompleted);
    } else {
      final key = TimeBlock.dateKey(date);
      final nextDates = List<String>.from(current.completedDates);
      if (nextDates.contains(key)) {
        nextDates.remove(key);
      } else {
        nextDates.add(key);
      }
      _timeBlocks[idx] = current.copyWith(completedDates: nextDates);
    }
    notifyListeners();
    await _persistTimeBlocks();
  }

  Future<TimeBlock?> duplicateTimeBlock(
    String blockId,
    DateTime targetDate,
  ) async {
    final source = timeBlockById(blockId);
    if (source == null) return null;

    var nextStart = source.endMinutes;
    if (nextStart + 15 > 1440) {
      nextStart = (source.startMinutes - source.durationMinutes).clamp(0, 1425);
    }
    final maxDur = (1440 - nextStart).clamp(15, 1440);
    final nextDur = source.durationMinutes.clamp(15, maxDur);

    return addTimeBlock(
      title: source.title,
      notes: source.notes,
      date: targetDate,
      startMinutes: nextStart,
      durationMinutes: nextDur,
      categoryId: source.categoryId,
      taskId: source.taskId,
      reminderMinutesBefore: source.reminderMinutesBefore,
      recurrence: RecurrenceRule.none,
    );
  }

  Future<TimeBlock?> deleteTimeBlock(String blockId) async {
    final idx = _timeBlocks.indexWhere((b) => b.id == blockId);
    if (idx == -1) return null;
    final removed = _timeBlocks.removeAt(idx);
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
}

