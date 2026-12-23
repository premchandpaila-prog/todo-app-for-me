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
        colorHex: json['colorHex'] as String? ?? '#E5A93C',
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
  final List<Subtask> subtasks;
  final DateTime createdAt;
  final DateTime? completedAt;
  final int focusMinutesSpent;
  final int orderIndex;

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
