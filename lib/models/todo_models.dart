import 'package:material_ui/material_ui.dart';
import '../theme/vesper_theme.dart';

enum TaskPriority {
  low,
  medium,
  high;

  String get label {
    switch (this) {
      case TaskPriority.low:
        return 'Low';
      case TaskPriority.medium:
        return 'Medium';
      case TaskPriority.high:
        return 'High';
    }
  }

  int get rank {
    switch (this) {
      case TaskPriority.high:
        return 3;
      case TaskPriority.medium:
        return 2;
      case TaskPriority.low:
        return 1;
    }
  }

  Color get color {
    switch (this) {
      case TaskPriority.high:
        return VesperColors.terracotta;
      case TaskPriority.medium:
        return VesperColors.amber;
      case TaskPriority.low:
        return VesperColors.sage;
    }
  }

  Color get softColor {
    switch (this) {
      case TaskPriority.high:
        return VesperColors.terracottaSoft;
      case TaskPriority.medium:
        return VesperColors.amberSoft;
      case TaskPriority.low:
        return VesperColors.sageSoft;
    }
  }

  static TaskPriority fromName(String? value) {
    return TaskPriority.values.firstWhere(
      (p) => p.name == value,
      orElse: () => TaskPriority.medium,
    );
  }
}

enum TaskSort {
  manual,
  dueDate,
  priority,
  createdAt,
  title;

  String get label {
    switch (this) {
      case TaskSort.manual:
        return 'Custom Order';
      case TaskSort.dueDate:
        return 'Due Date';
      case TaskSort.priority:
        return 'Priority';
      case TaskSort.createdAt:
        return 'Date Added';
      case TaskSort.title:
        return 'Alphabetical';
    }
  }

  IconData get icon {
    switch (this) {
      case TaskSort.manual:
        return Icons.drag_indicator_rounded;
      case TaskSort.dueDate:
        return Icons.calendar_today_rounded;
      case TaskSort.priority:
        return Icons.flag_rounded;
      case TaskSort.createdAt:
        return Icons.schedule_rounded;
      case TaskSort.title:
        return Icons.sort_by_alpha_rounded;
    }
  }
}

/// Constant icon registry so Flutter release builds can tree-shake icons safely.
class VesperIcons {
  const VesperIcons._();

  static const Map<String, IconData> byKey = <String, IconData>{
    'briefcase': Icons.work_outline_rounded,
    'person': Icons.person_outline_rounded,
    'heart': Icons.favorite_border_rounded,
    'book': Icons.menu_book_rounded,
    'shopping': Icons.shopping_bag_outlined,
    'home': Icons.home_outlined,
    'star': Icons.star_outline_rounded,
    'sparkles': Icons.auto_awesome_outlined,
    'bolt': Icons.bolt_rounded,
    'compass': Icons.explore_outlined,
    'palette': Icons.palette_outlined,
    'music': Icons.music_note_rounded,
  };

  static IconData fromKey(String key) => byKey[key] ?? Icons.folder_outlined;
}

class TaskCategory {
  const TaskCategory({
    required this.id,
    required this.name,
    required this.colorHex,
    required this.iconKey,
  });

  final String id;
  final String name;
  final String colorHex;
  final String iconKey;

  Color get color => VesperColors.hexToColor(colorHex);
  IconData get icon => VesperIcons.fromKey(iconKey);

  TaskCategory copyWith({
    String? name,
    String? colorHex,
    String? iconKey,
  }) {
    return TaskCategory(
      id: id,
      name: name ?? this.name,
      colorHex: colorHex ?? this.colorHex,
      iconKey: iconKey ?? this.iconKey,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'colorHex': colorHex,
        'iconKey': iconKey,
      };

  factory TaskCategory.fromJson(Map<String, dynamic> json) => TaskCategory(
        id: json['id'] as String,
        name: json['name'] as String,
        colorHex: json['colorHex'] as String? ?? '#D5FA65',
        iconKey: json['iconKey'] as String? ?? 'star',
      );
}

class Subtask {
  const Subtask({
    required this.id,
    required this.title,
    this.isCompleted = false,
  });

  final String id;
  final String title;
  final bool isCompleted;

  Subtask copyWith({String? title, bool? isCompleted}) {
    return Subtask(
      id: id,
      title: title ?? this.title,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'isCompleted': isCompleted,
      };

  factory Subtask.fromJson(Map<String, dynamic> json) => Subtask(
        id: json['id'] as String,
        title: json['title'] as String,
        isCompleted: json['isCompleted'] as bool? ?? false,
      );
}

class TodoTask {
  const TodoTask({
    required this.id,
    required this.title,
    this.notes = '',
    this.isCompleted = false,
    this.dueDate,
    this.hasDueTime = false,
    this.priority = TaskPriority.medium,
    this.categoryId = 'personal',
    this.colorHex,
    this.reminderMinutesBefore,
    this.subtasks = const [],
    required this.createdAt,
    this.completedAt,
    this.focusMinutesSpent = 0,
    this.orderIndex = 0,
  });

  final String id;
  final String title;
  final String notes;
  final bool isCompleted;
  final DateTime? dueDate;
  final bool hasDueTime;
  final TaskPriority priority;
  final String categoryId;
  final String? colorHex;
  final int? reminderMinutesBefore;
  final List<Subtask> subtasks;
  final DateTime createdAt;
  final DateTime? completedAt;
  final int focusMinutesSpent;
  final int orderIndex;

  Color resolvedColor(TaskCategory category) =>
      colorHex != null && colorHex!.isNotEmpty
          ? VesperColors.hexToColor(colorHex!)
          : category.color;

  int get completedSubtaskCount => subtasks.where((s) => s.isCompleted).length;

  bool get hasSubtasks => subtasks.isNotEmpty;

  bool get isOverdue {
    if (isCompleted || dueDate == null) return false;
    final now = DateTime.now();
    if (hasDueTime) {
      return dueDate!.isBefore(now);
    }
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    return dueDay.isBefore(today);
  }

  bool get isDueToday {
    if (dueDate == null) return false;
    final now = DateTime.now();
    return dueDate!.year == now.year &&
        dueDate!.month == now.month &&
        dueDate!.day == now.day;
  }

  bool isDueOn(DateTime date) {
    if (dueDate == null) return false;
    return dueDate!.year == date.year &&
        dueDate!.month == date.month &&
        dueDate!.day == date.day;
  }

  TodoTask copyWith({
    String? title,
    String? notes,
    bool? isCompleted,
    DateTime? dueDate,
    bool clearDueDate = false,
    bool? hasDueTime,
    TaskPriority? priority,
    String? categoryId,
    String? colorHex,
    bool clearColor = false,
    int? reminderMinutesBefore,
    bool clearReminder = false,
    List<Subtask>? subtasks,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    int? focusMinutesSpent,
    int? orderIndex,
  }) {
    return TodoTask(
      id: id,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      isCompleted: isCompleted ?? this.isCompleted,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      hasDueTime: clearDueDate ? false : (hasDueTime ?? this.hasDueTime),
      priority: priority ?? this.priority,
      categoryId: categoryId ?? this.categoryId,
      colorHex: clearColor ? null : (colorHex ?? this.colorHex),
      reminderMinutesBefore: clearReminder
          ? null
          : (reminderMinutesBefore ?? this.reminderMinutesBefore),
      subtasks: subtasks ?? this.subtasks,
      createdAt: createdAt,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      focusMinutesSpent: focusMinutesSpent ?? this.focusMinutesSpent,
      orderIndex: orderIndex ?? this.orderIndex,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'notes': notes,
        'isCompleted': isCompleted,
        'dueDate': dueDate?.toIso8601String(),
        'hasDueTime': hasDueTime,
        'priority': priority.name,
        'categoryId': categoryId,
        'colorHex': colorHex,
        'reminderMinutesBefore': reminderMinutesBefore,
        'subtasks': subtasks.map((s) => s.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
        'focusMinutesSpent': focusMinutesSpent,
        'orderIndex': orderIndex,
      };

  factory TodoTask.fromJson(Map<String, dynamic> json) => TodoTask(
        id: json['id'] as String,
        title: json['title'] as String,
        notes: json['notes'] as String? ?? '',
        isCompleted: json['isCompleted'] as bool? ?? false,
        dueDate: json['dueDate'] != null
            ? DateTime.tryParse(json['dueDate'] as String)
            : null,
        hasDueTime: json['hasDueTime'] as bool? ?? false,
        priority: TaskPriority.fromName(json['priority'] as String?),
        categoryId: json['categoryId'] as String? ?? 'personal',
        colorHex: json['colorHex'] as String?,
        reminderMinutesBefore:
            (json['reminderMinutesBefore'] as num?)?.toInt(),
        subtasks: (json['subtasks'] as List<dynamic>? ?? [])
            .map((e) => Subtask.fromJson(e as Map<String, dynamic>))
            .toList(),
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        completedAt: json['completedAt'] != null
            ? DateTime.tryParse(json['completedAt'] as String)
            : null,
        focusMinutesSpent: json['focusMinutesSpent'] as int? ?? 0,
        orderIndex: json['orderIndex'] as int? ?? 0,
      );
}

class FocusSessionRecord {
  const FocusSessionRecord({
    required this.id,
    this.taskId,
    required this.taskTitle,
    required this.durationMinutes,
    required this.completedAt,
  });

  final String id;
  final String? taskId;
  final String taskTitle;
  final int durationMinutes;
  final DateTime completedAt;

  bool get isToday {
    final now = DateTime.now();
    return completedAt.year == now.year &&
        completedAt.month == now.month &&
        completedAt.day == now.day;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'taskId': taskId,
        'taskTitle': taskTitle,
        'durationMinutes': durationMinutes,
        'completedAt': completedAt.toIso8601String(),
      };

  factory FocusSessionRecord.fromJson(Map<String, dynamic> json) =>
      FocusSessionRecord(
        id: json['id'] as String,
        taskId: json['taskId'] as String?,
        taskTitle: json['taskTitle'] as String? ?? 'Deep Focus',
        durationMinutes: json['durationMinutes'] as int? ?? 25,
        completedAt: DateTime.tryParse(json['completedAt'] as String? ?? '') ??
            DateTime.now(),
      );
}

enum RecurrenceRule {
  none,
  daily,
  weekdays,
  weekly;

  String get label {
    switch (this) {
      case RecurrenceRule.none:
        return 'Once';
      case RecurrenceRule.daily:
        return 'Daily';
      case RecurrenceRule.weekdays:
        return 'Weekdays';
      case RecurrenceRule.weekly:
        return 'Weekly';
    }
  }

  String get shortLabel {
    switch (this) {
      case RecurrenceRule.none:
        return 'Once';
      case RecurrenceRule.daily:
        return 'Daily';
      case RecurrenceRule.weekdays:
        return 'Mon–Fri';
      case RecurrenceRule.weekly:
        return 'Weekly';
    }
  }

  static RecurrenceRule fromName(String? value) {
    return RecurrenceRule.values.firstWhere(
      (r) => r.name == value,
      orElse: () => RecurrenceRule.none,
    );
  }
}

class TimeBlock {
  const TimeBlock({
    required this.id,
    required this.title,
    this.notes = '',
    required this.date,
    required this.startMinutes,
    required this.durationMinutes,
    this.categoryId = 'work',
    this.colorHex,
    this.taskId,
    this.isCompleted = false,
    this.reminderMinutesBefore,
    this.recurrence = RecurrenceRule.none,
    this.completedDates = const [],
    required this.createdAt,
  });

  final String id;
  final String title;
  final String notes;
  final DateTime date;
  final int startMinutes;
  final int durationMinutes;
  final String categoryId;
  final String? colorHex;
  final String? taskId;
  final bool isCompleted;
  final int? reminderMinutesBefore;
  final RecurrenceRule recurrence;
  final List<String> completedDates;
  final DateTime createdAt;

  Color resolvedColor(TaskCategory category, {TodoTask? linkedTask}) {
    if (colorHex != null && colorHex!.isNotEmpty) {
      return VesperColors.hexToColor(colorHex!);
    }
    if (linkedTask?.colorHex != null && linkedTask!.colorHex!.isNotEmpty) {
      return VesperColors.hexToColor(linkedTask.colorHex!);
    }
    return category.color;
  }

  static const int minDurationMinutes = 5;
  static const int precisionMinutes = 5;
  static const int maxStartMinutes = 1440 - minDurationMinutes;

  int get endMinutes => (startMinutes + durationMinutes).clamp(0, 1440);

  static String dateKey(DateTime day) {
    final y = day.year.toString().padLeft(4, '0');
    final m = day.month.toString().padLeft(2, '0');
    final d = day.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static int snapTo5(int minutes) {
    if (minutes <= 0) return 0;
    return (((minutes + 2) ~/ precisionMinutes) * precisionMinutes)
        .clamp(0, 1440);
  }

  static int snapTo15(int minutes) {
    final snapped = ((minutes + 7.5) ~/ 15) * 15;
    return snapped.clamp(0, 1425);
  }

  static String formatMinutes(int totalMinutes) {
    final clamped = totalMinutes.clamp(0, 1440);
    if (clamped == 1440) return '12:00 AM';
    final hour24 = clamped ~/ 60;
    final minute = clamped % 60;
    final period = hour24 >= 12 ? 'PM' : 'AM';
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    return '$hour12:${minute.toString().padLeft(2, '0')} $period';
  }

  static String formatHourLabel(int hour24) {
    if (hour24 == 0) return '12 AM';
    if (hour24 < 12) return '$hour24 AM';
    if (hour24 == 12) return '12 PM';
    return '${hour24 - 12} PM';
  }

  static String formatDuration(int minutes) {
    if (minutes <= 0) return '0m';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}h';
    return '${h}h ${m}m';
  }

  String get timeRangeLabel =>
      '${formatMinutes(startMinutes)} – ${formatMinutes(endMinutes)}';

  String get durationLabel => formatDuration(durationMinutes);

  String? get reminderLabel {
    final r = reminderMinutesBefore;
    if (r == null) return null;
    if (r == 0) return 'At start';
    if (r < 60) return '${r}m before';
    return '${r ~/ 60}h before';
  }

  bool occursOn(DateTime day) {
    final targetDay = DateTime(day.year, day.month, day.day);
    final baseDay = DateTime(date.year, date.month, date.day);
    if (targetDay.isBefore(baseDay)) return false;

    switch (recurrence) {
      case RecurrenceRule.none:
        return targetDay.year == baseDay.year &&
            targetDay.month == baseDay.month &&
            targetDay.day == baseDay.day;
      case RecurrenceRule.daily:
        return true;
      case RecurrenceRule.weekdays:
        return targetDay.weekday >= DateTime.monday &&
            targetDay.weekday <= DateTime.friday;
      case RecurrenceRule.weekly:
        return targetDay.weekday == baseDay.weekday;
    }
  }

  bool isCompletedOn(DateTime day) {
    if (recurrence == RecurrenceRule.none) {
      return isCompleted;
    }
    return completedDates.contains(dateKey(day));
  }

  bool overlapsWith(TimeBlock other) {
    if (other.id == id) return false;
    return startMinutes < other.endMinutes && other.startMinutes < endMinutes;
  }

  TimeBlock copyWith({
    String? title,
    String? notes,
    DateTime? date,
    int? startMinutes,
    int? durationMinutes,
    String? categoryId,
    String? colorHex,
    bool clearColor = false,
    String? taskId,
    bool clearTaskId = false,
    bool? isCompleted,
    int? reminderMinutesBefore,
    bool clearReminder = false,
    RecurrenceRule? recurrence,
    List<String>? completedDates,
  }) {
    final nextStart = (startMinutes ?? this.startMinutes).clamp(0, maxStartMinutes);
    final maxDuration = (1440 - nextStart).clamp(minDurationMinutes, 1440);
    final nextDuration = (durationMinutes ?? this.durationMinutes)
        .clamp(minDurationMinutes, maxDuration);

    return TimeBlock(
      id: id,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      date: date ?? this.date,
      startMinutes: nextStart,
      durationMinutes: nextDuration,
      categoryId: categoryId ?? this.categoryId,
      colorHex: clearColor ? null : (colorHex ?? this.colorHex),
      taskId: clearTaskId ? null : (taskId ?? this.taskId),
      isCompleted: isCompleted ?? this.isCompleted,
      reminderMinutesBefore: clearReminder
          ? null
          : (reminderMinutesBefore ?? this.reminderMinutesBefore),
      recurrence: recurrence ?? this.recurrence,
      completedDates: completedDates ?? this.completedDates,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'notes': notes,
        'date': DateTime(date.year, date.month, date.day).toIso8601String(),
        'startMinutes': startMinutes,
        'durationMinutes': durationMinutes,
        'categoryId': categoryId,
        'colorHex': colorHex,
        'taskId': taskId,
        'isCompleted': isCompleted,
        'reminderMinutesBefore': reminderMinutesBefore,
        'recurrence': recurrence.name,
        'completedDates': completedDates,
        'createdAt': createdAt.toIso8601String(),
      };

  factory TimeBlock.fromJson(Map<String, dynamic> json) {
    final rawStart = (json['startMinutes'] as num?)?.toInt() ?? 540;
    final start = rawStart.clamp(0, maxStartMinutes);
    final rawDur = (json['durationMinutes'] as num?)?.toInt() ?? 60;
    final dur = rawDur.clamp(
      minDurationMinutes,
      (1440 - start).clamp(minDurationMinutes, 1440),
    );
    final parsedDate =
        DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now();
    return TimeBlock(
      id: json['id'] as String,
      title: json['title'] as String? ?? 'Time Block',
      notes: json['notes'] as String? ?? '',
      date: DateTime(parsedDate.year, parsedDate.month, parsedDate.day),
      startMinutes: start,
      durationMinutes: dur,
      categoryId: json['categoryId'] as String? ?? 'work',
      colorHex: json['colorHex'] as String?,
      taskId: json['taskId'] as String?,
      isCompleted: json['isCompleted'] as bool? ?? false,
      reminderMinutesBefore: (json['reminderMinutesBefore'] as num?)?.toInt(),
      recurrence: RecurrenceRule.fromName(json['recurrence'] as String?),
      completedDates: (json['completedDates'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

enum HabitFrequency {
  daily,
  weekly,
  custom;

  String get label {
    switch (this) {
      case HabitFrequency.daily:
        return 'Daily';
      case HabitFrequency.weekly:
        return 'Weekly';
      case HabitFrequency.custom:
        return 'Custom';
    }
  }

  static HabitFrequency fromName(String? value) {
    return HabitFrequency.values.firstWhere(
      (f) => f.name == value,
      orElse: () => HabitFrequency.daily,
    );
  }
}

class Habit {
  const Habit({
    required this.id,
    required this.title,
    this.notes = '',
    this.categoryId = 'wellness',
    this.iconKey = 'sparkles',
    this.colorHex = '#D5FA65',
    this.frequency = HabitFrequency.daily,
    this.weekdays = const [1, 2, 3, 4, 5, 6, 7],
    this.weeklyTarget = 3,
    this.reminderMinutes,
    this.completedDates = const [],
    required this.createdAt,
  });

  final String id;
  final String title;
  final String notes;
  final String categoryId;
  final String iconKey;
  final String colorHex;
  final HabitFrequency frequency;

  /// Active weekdays (1 = Monday .. 7 = Sunday) used for [HabitFrequency.custom].
  final List<int> weekdays;

  /// Flexible target days per week (1..7) used for [HabitFrequency.weekly].
  final int weeklyTarget;

  /// Optional daily reminder time as minutes from midnight (0..1439).
  final int? reminderMinutes;

  /// Persisted ISO `yyyy-MM-dd` completion history (automatic daily reset
  /// happens naturally without ever erasing historical records).
  final List<String> completedDates;

  final DateTime createdAt;

  Color get color => VesperColors.hexToColor(colorHex);
  IconData get icon => VesperIcons.fromKey(iconKey);

  static String dateKey(DateTime day) => TimeBlock.dateKey(day);

  static DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  String get scheduleLabel {
    switch (frequency) {
      case HabitFrequency.daily:
        return 'Every day';
      case HabitFrequency.weekly:
        return '$weeklyTarget× per week';
      case HabitFrequency.custom:
        if (weekdays.length == 7) return 'Every day';
        const names = {
          1: 'Mon',
          2: 'Tue',
          3: 'Wed',
          4: 'Thu',
          5: 'Fri',
          6: 'Sat',
          7: 'Sun',
        };
        final sorted = List<int>.from(weekdays)..sort();
        if (sorted.length == 5 &&
            sorted.first == 1 &&
            sorted.last == 5) {
          return 'Weekdays';
        }
        return sorted.map((d) => names[d] ?? '').join(', ');
    }
  }

  String? get reminderLabel {
    final m = reminderMinutes;
    if (m == null) return null;
    return TimeBlock.formatMinutes(m);
  }

  bool isScheduledOn(DateTime date) {
    final target = _dayOnly(date);
    final created = _dayOnly(createdAt);
    if (target.isBefore(created)) return false;

    switch (frequency) {
      case HabitFrequency.daily:
      case HabitFrequency.weekly:
        return true;
      case HabitFrequency.custom:
        return weekdays.contains(target.weekday);
    }
  }

  bool isCompletedOn(DateTime date) {
    return completedDates.contains(dateKey(date));
  }

  int completedInWeekOf(DateTime date) {
    final d = _dayOnly(date);
    final monday = d.subtract(Duration(days: d.weekday - 1));
    var count = 0;
    for (var i = 0; i < 7; i++) {
      if (isCompletedOn(monday.add(Duration(days: i)))) {
        count++;
      }
    }
    return count;
  }

  /// Current active streak up to [referenceDate] (defaults to today).
  /// Allows today to remain incomplete without breaking yesterday's streak.
  int currentStreak([DateTime? referenceDate]) {
    final today = _dayOnly(referenceDate ?? DateTime.now());
    final created = _dayOnly(createdAt);
    final set = completedDates.toSet();
    if (set.isEmpty) return 0;

    if (frequency == HabitFrequency.weekly) {
      var streakWeeks = 0;
      var weekStart = today.subtract(Duration(days: today.weekday - 1));
      var checkedCurrentWeek = false;
      for (var w = 0; w < 104; w++) {
        var count = 0;
        for (var i = 0; i < 7; i++) {
          if (set.contains(dateKey(weekStart.add(Duration(days: i))))) {
            count++;
          }
        }
        if (count >= weeklyTarget) {
          streakWeeks++;
        } else if (!checkedCurrentWeek) {
          // Give grace if the current week is still in progress.
        } else {
          break;
        }
        checkedCurrentWeek = true;
        weekStart = weekStart.subtract(const Duration(days: 7));
        if (weekStart.add(const Duration(days: 6)).isBefore(created)) break;
      }
      return streakWeeks;
    }

    var streak = 0;
    var cursor = today;
    var graceUsed = false;

    for (var i = 0; i < 730; i++) {
      final key = dateKey(cursor);
      final scheduled = frequency == HabitFrequency.daily ||
          weekdays.contains(cursor.weekday);
      if (scheduled) {
        if (set.contains(key)) {
          streak++;
        } else if (i == 0 && !graceUsed) {
          // Allow today to still be in progress without losing the streak.
          graceUsed = true;
        } else if (cursor.isBefore(created)) {
          break;
        } else {
          break;
        }
      } else if (cursor.isBefore(created) && !set.contains(key)) {
        break;
      }
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  /// Longest historical streak across all recorded completions.
  int longestStreak() {
    if (completedDates.isEmpty) return 0;
    final parsed = completedDates
        .map(DateTime.tryParse)
        .whereType<DateTime>()
        .map(_dayOnly)
        .toSet()
        .toList()
      ..sort();
    if (parsed.isEmpty) return 0;

    if (frequency == HabitFrequency.weekly) {
      final weekCounts = <DateTime, int>{};
      for (final d in parsed) {
        final mon = d.subtract(Duration(days: d.weekday - 1));
        weekCounts[mon] = (weekCounts[mon] ?? 0) + 1;
      }
      final qualified = weekCounts.entries
          .where((e) => e.value >= weeklyTarget)
          .map((e) => e.key)
          .toList()
        ..sort();
      if (qualified.isEmpty) return 0;
      var best = 1;
      var run = 1;
      for (var i = 1; i < qualified.length; i++) {
        if (qualified[i].difference(qualified[i - 1]).inDays == 7) {
          run++;
          if (run > best) best = run;
        } else {
          run = 1;
        }
      }
      return best;
    }

    final set = parsed.map(dateKey).toSet();
    final start = parsed.first;
    final end = parsed.last;
    var best = 0;
    var run = 0;
    var cursor = start;
    while (!cursor.isAfter(end)) {
      final scheduled = frequency == HabitFrequency.daily ||
          weekdays.contains(cursor.weekday);
      if (scheduled) {
        if (set.contains(dateKey(cursor))) {
          run++;
          if (run > best) best = run;
        } else {
          run = 0;
        }
      }
      cursor = cursor.add(const Duration(days: 1));
    }
    return best;
  }

  int completedCountInLastDays(int days, [DateTime? referenceDate]) {
    final today = _dayOnly(referenceDate ?? DateTime.now());
    final set = completedDates.toSet();
    var count = 0;
    for (var i = 0; i < days; i++) {
      final d = today.subtract(Duration(days: i));
      if (set.contains(dateKey(d))) count++;
    }
    return count;
  }

  double completionRateInLastDays(int days, [DateTime? referenceDate]) {
    final today = _dayOnly(referenceDate ?? DateTime.now());
    final created = _dayOnly(createdAt);
    final set = completedDates.toSet();

    if (frequency == HabitFrequency.weekly) {
      final weeks = (days / 7.0).clamp(1.0, 52.0);
      final target = (weeklyTarget * weeks).round().clamp(1, days);
      var done = 0;
      for (var i = 0; i < days; i++) {
        final d = today.subtract(Duration(days: i));
        if (d.isBefore(created)) continue;
        if (set.contains(dateKey(d))) done++;
      }
      return (done / target).clamp(0.0, 1.0);
    }

    var scheduled = 0;
    var done = 0;
    for (var i = 0; i < days; i++) {
      final d = today.subtract(Duration(days: i));
      if (d.isBefore(created)) continue;
      if (frequency == HabitFrequency.daily || weekdays.contains(d.weekday)) {
        scheduled++;
        if (set.contains(dateKey(d))) done++;
      }
    }
    if (scheduled == 0) return 0.0;
    return (done / scheduled).clamp(0.0, 1.0);
  }

  Habit copyWith({
    String? title,
    String? notes,
    String? categoryId,
    String? iconKey,
    String? colorHex,
    HabitFrequency? frequency,
    List<int>? weekdays,
    int? weeklyTarget,
    int? reminderMinutes,
    bool clearReminder = false,
    List<String>? completedDates,
  }) {
    return Habit(
      id: id,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      categoryId: categoryId ?? this.categoryId,
      iconKey: iconKey ?? this.iconKey,
      colorHex: colorHex ?? this.colorHex,
      frequency: frequency ?? this.frequency,
      weekdays: weekdays ?? this.weekdays,
      weeklyTarget: (weeklyTarget ?? this.weeklyTarget).clamp(1, 7),
      reminderMinutes:
          clearReminder ? null : (reminderMinutes ?? this.reminderMinutes),
      completedDates: completedDates ?? this.completedDates,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'notes': notes,
        'categoryId': categoryId,
        'iconKey': iconKey,
        'colorHex': colorHex,
        'frequency': frequency.name,
        'weekdays': weekdays,
        'weeklyTarget': weeklyTarget,
        'reminderMinutes': reminderMinutes,
        'completedDates': completedDates,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Habit.fromJson(Map<String, dynamic> json) => Habit(
        id: json['id'] as String,
        title: json['title'] as String? ?? 'Habit',
        notes: json['notes'] as String? ?? '',
        categoryId: json['categoryId'] as String? ?? 'wellness',
        iconKey: json['iconKey'] as String? ?? 'sparkles',
        colorHex: json['colorHex'] as String? ?? '#D5FA65',
        frequency: HabitFrequency.fromName(json['frequency'] as String?),
        weekdays: (json['weekdays'] as List<dynamic>? ?? [1, 2, 3, 4, 5, 6, 7])
            .map((e) => (e as num).toInt())
            .where((d) => d >= 1 && d <= 7)
            .toList(),
        weeklyTarget: ((json['weeklyTarget'] as num?)?.toInt() ?? 3).clamp(1, 7),
        reminderMinutes: (json['reminderMinutes'] as num?)?.toInt(),
        completedDates: (json['completedDates'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
      );
}

class NotificationSettings {
  const NotificationSettings({
    this.masterEnabled = true,
    this.taskRemindersEnabled = true,
    this.timelineRemindersEnabled = true,
    this.habitRemindersEnabled = true,
    this.focusAlertsEnabled = true,
    this.soundEnabled = true,
    this.soundType = 'default',
    this.vibrationEnabled = true,
    this.snoozeMinutes = 10,
    this.quietHoursEnabled = false,
    this.quietStartMinutes = 22 * 60,
    this.quietEndMinutes = 7 * 60,
  });

  final bool masterEnabled;
  final bool taskRemindersEnabled;
  final bool timelineRemindersEnabled;
  final bool habitRemindersEnabled;
  final bool focusAlertsEnabled;
  final bool soundEnabled;
  final String soundType;
  final bool vibrationEnabled;
  final int snoozeMinutes;
  final bool quietHoursEnabled;
  final int quietStartMinutes;
  final int quietEndMinutes;

  bool isInQuietHours(DateTime time) {
    if (!quietHoursEnabled) return false;
    final mins = time.hour * 60 + time.minute;
    if (quietStartMinutes == quietEndMinutes) return false;
    if (quietStartMinutes < quietEndMinutes) {
      return mins >= quietStartMinutes && mins < quietEndMinutes;
    }
    // Overnight window (e.g. 22:00 -> 07:00)
    return mins >= quietStartMinutes || mins < quietEndMinutes;
  }

  DateTime nextAllowedTime(DateTime time) {
    if (!isInQuietHours(time)) return time;
    final dayStart = DateTime(time.year, time.month, time.day);
    final candidate = dayStart.add(Duration(minutes: quietEndMinutes));
    if (candidate.isAfter(time)) return candidate;
    return candidate.add(const Duration(days: 1));
  }

  NotificationSettings copyWith({
    bool? masterEnabled,
    bool? taskRemindersEnabled,
    bool? timelineRemindersEnabled,
    bool? habitRemindersEnabled,
    bool? focusAlertsEnabled,
    bool? soundEnabled,
    String? soundType,
    bool? vibrationEnabled,
    int? snoozeMinutes,
    bool? quietHoursEnabled,
    int? quietStartMinutes,
    int? quietEndMinutes,
  }) {
    return NotificationSettings(
      masterEnabled: masterEnabled ?? this.masterEnabled,
      taskRemindersEnabled: taskRemindersEnabled ?? this.taskRemindersEnabled,
      timelineRemindersEnabled:
          timelineRemindersEnabled ?? this.timelineRemindersEnabled,
      habitRemindersEnabled:
          habitRemindersEnabled ?? this.habitRemindersEnabled,
      focusAlertsEnabled: focusAlertsEnabled ?? this.focusAlertsEnabled,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      soundType: soundType ?? this.soundType,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      snoozeMinutes: (snoozeMinutes ?? this.snoozeMinutes).clamp(1, 120),
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietStartMinutes: (quietStartMinutes ?? this.quietStartMinutes).clamp(0, 1439),
      quietEndMinutes: (quietEndMinutes ?? this.quietEndMinutes).clamp(0, 1439),
    );
  }

  Map<String, dynamic> toJson() => {
        'masterEnabled': masterEnabled,
        'taskRemindersEnabled': taskRemindersEnabled,
        'timelineRemindersEnabled': timelineRemindersEnabled,
        'habitRemindersEnabled': habitRemindersEnabled,
        'focusAlertsEnabled': focusAlertsEnabled,
        'soundEnabled': soundEnabled,
        'soundType': soundType,
        'vibrationEnabled': vibrationEnabled,
        'snoozeMinutes': snoozeMinutes,
        'quietHoursEnabled': quietHoursEnabled,
        'quietStartMinutes': quietStartMinutes,
        'quietEndMinutes': quietEndMinutes,
      };

  factory NotificationSettings.fromJson(Map<String, dynamic> json) =>
      NotificationSettings(
        masterEnabled: json['masterEnabled'] as bool? ?? true,
        taskRemindersEnabled: json['taskRemindersEnabled'] as bool? ?? true,
        timelineRemindersEnabled:
            json['timelineRemindersEnabled'] as bool? ?? true,
        habitRemindersEnabled: json['habitRemindersEnabled'] as bool? ?? true,
        focusAlertsEnabled: json['focusAlertsEnabled'] as bool? ?? true,
        soundEnabled: json['soundEnabled'] as bool? ?? true,
        soundType: json['soundType'] as String? ?? 'default',
        vibrationEnabled: json['vibrationEnabled'] as bool? ?? true,
        snoozeMinutes: ((json['snoozeMinutes'] as num?)?.toInt() ?? 10).clamp(1, 120),
        quietHoursEnabled: json['quietHoursEnabled'] as bool? ?? false,
        quietStartMinutes:
            ((json['quietStartMinutes'] as num?)?.toInt() ?? 22 * 60)
                .clamp(0, 1439),
        quietEndMinutes:
            ((json['quietEndMinutes'] as num?)?.toInt() ?? 7 * 60)
                .clamp(0, 1439),
      );
}

class ChecklistItem {
  const ChecklistItem({
    required this.id,
    required this.title,
    this.quantity,
    this.isCompleted = false,
    this.orderIndex = 0,
  });

  final String id;
  final String title;
  final String? quantity;
  final bool isCompleted;
  final int orderIndex;

  bool get hasQuantity => quantity != null && quantity!.trim().isNotEmpty;

  ChecklistItem copyWith({
    String? title,
    String? quantity,
    bool clearQuantity = false,
    bool? isCompleted,
    int? orderIndex,
  }) {
    return ChecklistItem(
      id: id,
      title: title ?? this.title,
      quantity: clearQuantity ? null : (quantity ?? this.quantity),
      isCompleted: isCompleted ?? this.isCompleted,
      orderIndex: orderIndex ?? this.orderIndex,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'quantity': quantity,
        'isCompleted': isCompleted,
        'orderIndex': orderIndex,
      };

  factory ChecklistItem.fromJson(Map<String, dynamic> json) => ChecklistItem(
        id: json['id'] as String,
        title: json['title'] as String? ?? '',
        quantity: json['quantity'] as String?,
        isCompleted: json['isCompleted'] as bool? ?? false,
        orderIndex: (json['orderIndex'] as num?)?.toInt() ?? 0,
      );
}

class Checklist {
  const Checklist({
    required this.id,
    required this.name,
    this.iconKey = 'shopping',
    this.colorHex = '#D5FA65',
    this.isPinned = false,
    this.items = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String iconKey;
  final String colorHex;
  final bool isPinned;
  final List<ChecklistItem> items;
  final DateTime createdAt;
  final DateTime updatedAt;

  Color get color => VesperColors.hexToColor(colorHex);
  IconData get icon => VesperIcons.fromKey(iconKey);

  int get totalCount => items.length;
  int get completedCount => items.where((i) => i.isCompleted).length;
  double get progress =>
      items.isEmpty ? 0.0 : (completedCount / items.length).clamp(0.0, 1.0);

  /// Active items first (ordered by `orderIndex`), completed items moved to the bottom.
  List<ChecklistItem> get sortedItems {
    final active = items.where((i) => !i.isCompleted).toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    final done = items.where((i) => i.isCompleted).toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    return [...active, ...done];
  }

  String toShareText() {
    final buffer = StringBuffer()..writeln(name);
    for (final item in sortedItems) {
      final mark = item.isCompleted ? '[x]' : '[ ]';
      final qty = item.hasQuantity ? ' (${item.quantity!.trim()})' : '';
      buffer.writeln('$mark ${item.title}$qty');
    }
    return buffer.toString().trimRight();
  }

  Checklist copyWith({
    String? name,
    String? iconKey,
    String? colorHex,
    bool? isPinned,
    List<ChecklistItem>? items,
    DateTime? updatedAt,
  }) {
    return Checklist(
      id: id,
      name: name ?? this.name,
      iconKey: iconKey ?? this.iconKey,
      colorHex: colorHex ?? this.colorHex,
      isPinned: isPinned ?? this.isPinned,
      items: items ?? this.items,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'iconKey': iconKey,
        'colorHex': colorHex,
        'isPinned': isPinned,
        'items': items.map((i) => i.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Checklist.fromJson(Map<String, dynamic> json) => Checklist(
        id: json['id'] as String,
        name: json['name'] as String? ?? 'Checklist',
        iconKey: json['iconKey'] as String? ?? 'shopping',
        colorHex: json['colorHex'] as String? ?? '#D5FA65',
        isPinned: json['isPinned'] as bool? ?? false,
        items: (json['items'] as List<dynamic>? ?? [])
            .map((e) => ChecklistItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
            DateTime.now(),
      );
}




