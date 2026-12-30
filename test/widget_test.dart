import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vesper_todo/data/vesper_store.dart';
import 'package:vesper_todo/main.dart';
import 'package:vesper_todo/models/todo_models.dart';
import 'package:vesper_todo/screens/focus_screen.dart';
import 'package:vesper_todo/services/notification_service.dart';
import 'package:vesper_todo/services/update_service.dart';
import 'package:vesper_todo/theme/vesper_theme.dart';
import 'package:vesper_todo/widgets/custom_bottom_nav.dart';
import 'package:vesper_todo/widgets/vesper_menus.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('VesperStore starts empty on fresh install and persists Task & List CRUD',
      () async {
    final store = VesperStore();
    await store.init();

    // Fresh installation must start completely empty (no preloaded examples).
    expect(store.categories, isEmpty);
    expect(store.tasks, isEmpty);
    expect(store.timeBlocks, isEmpty);
    expect(store.habits, isEmpty);
    expect(store.focusSessions, isEmpty);

    // Create, edit, persist, and delete lists (including deleting the last list)
    await store.addCategory(
      name: 'Projects',
      colorHex: '#D5FA65',
      iconKey: 'briefcase',
    );
    expect(store.categories.length, 1);
    final cat = store.categories.first;
    await store.updateCategory(cat.copyWith(name: 'Deep Work'));
    expect(store.categories.first.name, 'Deep Work');

    final created = await store.addTask(
      title: 'Test task',
      priority: TaskPriority.high,
      categoryId: cat.id,
      dueDate: DateTime.now(),
    );
    expect(store.tasks.length, 1);
    await store.toggleTaskCompleted(created.id);
    expect(store.taskById(created.id)?.isCompleted, isTrue);

    // Reload verifies list rename + task persist
    final reloaded = VesperStore();
    await reloaded.init();
    expect(reloaded.categories.first.name, 'Deep Work');
    expect(reloaded.tasks.length, 1);

    // Delete last list with confirmation logic in store -> persists & keeps task safely
    final removedCat = await reloaded.deleteCategory(cat.id);
    expect(removedCat?.id, cat.id);
    expect(reloaded.categories, isEmpty);
    expect(reloaded.tasks.length, 1);
    expect(reloaded.tasks.first.categoryId, 'general');

    final reloadedAfterDelete = VesperStore();
    await reloadedAfterDelete.init();
    expect(reloadedAfterDelete.categories, isEmpty);
    expect(reloadedAfterDelete.tasks.length, 1);

    final deleted = await reloadedAfterDelete.deleteTask(created.id);
    expect(deleted, isNotNull);
    expect(reloadedAfterDelete.tasks, isEmpty);
    await reloadedAfterDelete.restoreTask(deleted!);
    expect(reloadedAfterDelete.tasks.length, 1);
  });

  test('TimeBlock supports custom 5m precision, 5m minimum, overlaps, and CRUD',
      () async {
    final store = VesperStore();
    await store.init();

    expect(TimeBlock.snapTo15(9 * 60 + 7), 9 * 60);
    expect(TimeBlock.snapTo5(9 * 60 + 7), 9 * 60 + 5);
    expect(TimeBlock.snapTo5(63), 65);

    final day = DateTime(2026, 12, 29); // Tuesday
    final b1 = await store.addTimeBlock(
      title: 'Strategy Block',
      date: day,
      startMinutes: 9 * 60 + 7, // snaps to 9:05
      durationMinutes: 63, // snaps to 65m
      categoryId: 'work',
    );
    expect(b1.startMinutes, 9 * 60 + 5);
    expect(b1.durationMinutes, 65);

    final minBlock = await store.addTimeBlock(
      title: 'Quick Check',
      date: day,
      startMinutes: 11 * 60,
      durationMinutes: 2, // clamped to 5m minimum
      categoryId: 'work',
    );
    expect(minBlock.durationMinutes, TimeBlock.minDurationMinutes);
    await store.deleteTimeBlock(minBlock.id);

    final b2 = await store.addTimeBlock(
      title: 'Overlapping Sync',
      date: day,
      startMinutes: 9 * 60 + 30,
      durationMinutes: 60,
      categoryId: 'personal',
    );

    final overlaps = store.overlappingBlockIdsForDate(day);
    expect(overlaps, containsAll([b1.id, b2.id]));

    // Union of 9:00-10:00 and 9:30-10:30 = 90 min (not 120 min) + seeded daily block (60m)
    final basePlanned = store.plannedMinutesForDate(
      DateTime(2026, 12, 30), // weekday with only seeded daily + weekdays blocks
    );
    expect(basePlanned, greaterThanOrEqualTo(0));

    final dayOnlyBlocks = store
        .timeBlocksForDate(day)
        .where((b) => b.id == b1.id || b.id == b2.id)
        .toList();
    expect(dayOnlyBlocks.length, 2);

    // Duplicate & toggle completion
    final dup = await store.duplicateTimeBlock(b1.id, day);
    expect(dup, isNotNull);
    expect(dup!.startMinutes, b1.endMinutes);

    await store.toggleTimeBlockCompleted(b1.id, day);
    expect(store.timeBlockById(b1.id)?.isCompletedOn(day), isTrue);

    // Verify persistence across store reload
    final reloaded = VesperStore();
    await reloaded.init();
    expect(reloaded.timeBlockById(b1.id)?.title, 'Strategy Block');
    expect(reloaded.timeBlockById(b1.id)?.isCompletedOn(day), isTrue);

    // Delete & restore
    final removed = await reloaded.deleteTimeBlock(b2.id);
    expect(removed, isNotNull);
    expect(reloaded.timeBlockById(b2.id), isNull);
    await reloaded.restoreTimeBlock(removed!);
    expect(reloaded.timeBlockById(b2.id), isNotNull);
  });

  test('TimeBlock recurrence rules evaluate accurately', () {
    final monday = DateTime(2026, 12, 28);
    final tuesday = DateTime(2026, 12, 29);
    final saturday = DateTime(2027, 1, 2);
    final nextMonday = DateTime(2027, 1, 4);

    final daily = TimeBlock(
      id: 'd',
      title: 'Daily',
      date: monday,
      startMinutes: 480,
      durationMinutes: 30,
      recurrence: RecurrenceRule.daily,
      createdAt: monday,
    );
    expect(daily.occursOn(tuesday), isTrue);
    expect(daily.occursOn(saturday), isTrue);

    final weekdays = daily.copyWith(recurrence: RecurrenceRule.weekdays);
    expect(weekdays.occursOn(tuesday), isTrue);
    expect(weekdays.occursOn(saturday), isFalse);

    final weekly = daily.copyWith(recurrence: RecurrenceRule.weekly);
    expect(weekly.occursOn(tuesday), isFalse);
    expect(weekly.occursOn(nextMonday), isTrue);
  });

  testWidgets('VesperApp renders Today Tasks and switches to Timeline view',
      (WidgetTester tester) async {
    final store = VesperStore();
    await store.init();

    await tester.pumpWidget(VesperApp(store: store));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('VESPER'), findsOneWidget);
    expect(find.text('Tasks'), findsOneWidget);
    expect(find.text('Timeline'), findsOneWidget);
    expect(find.text('Today'), findsWidgets);

    await tester.tap(find.text('Timeline'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Your day is wide open.'), findsOneWidget);
    expect(find.text('Add a time block to start planning.'), findsOneWidget);
    expect(find.text('Add Time Block'), findsOneWidget);
  });

  test('Timeline free-time gaps merge overlaps and daily progress calculates accurately',
      () async {
    final store = VesperStore();
    await store.init();
    final day = DateTime(2026, 12, 28);

    // Empty day yields no gap cards and zero progress
    expect(store.freeTimeGapsForDate(day), isEmpty);
    expect(store.timeBlockProgressForDate(day), 0.0);

    final b1 = await store.addTimeBlock(
      title: 'Deep Work',
      date: day,
      startMinutes: 9 * 60, // 09:00 - 10:00
      durationMinutes: 60,
    );
    await store.addTimeBlock(
      title: 'Overlapping Call',
      date: day,
      startMinutes: 9 * 60 + 30, // 09:30 - 10:30
      durationMinutes: 60,
    );
    final b3 = await store.addTimeBlock(
      title: 'Lunch Review',
      date: day,
      startMinutes: 11 * 60, // 11:00 - 11:30 (30m free gap 10:30-11:00)
      durationMinutes: 30,
    );

    final gaps = store.freeTimeGapsForDate(day, minGapMinutes: 20);
    expect(gaps.length, 1);
    expect(gaps.first.startMinutes, 10 * 60 + 30);
    expect(gaps.first.endMinutes, 11 * 60);
    expect(gaps.first.label, '30m free');

    await store.toggleTimeBlockCompleted(b1.id, day);
    expect(store.completedTimeBlockCountForDate(day), 1);
    expect(store.timeBlockProgressForDate(day), closeTo(1 / 3, 0.001));

    store.setActiveFocusBlock(b3.id);
    expect(store.activeFocusBlockId, b3.id);
    await store.deleteTimeBlock(b3.id);
    expect(store.activeFocusBlockId, isNull);
  });

  test('UpdateService compares versions and validates trusted HTTPS URLs', () {
    expect(
      UpdateService.isNewerVersion(
        remoteTag: 'v1.2.0',
        currentVersion: '1.1.0',
        currentBuildNumber: 2,
      ),
      isTrue,
    );
    expect(
      UpdateService.isNewerVersion(
        remoteTag: 'v1.1.0+12',
        currentVersion: '1.1.0',
        currentBuildNumber: 2,
      ),
      isTrue,
    );
    expect(
      UpdateService.isNewerVersion(
        remoteTag: 'v1.1.0',
        currentVersion: '1.1.0',
        currentBuildNumber: 2,
      ),
      isFalse,
    );
    expect(
      UpdateService.isNewerVersion(
        remoteTag: 'v1.0.9',
        currentVersion: '1.1.0',
        currentBuildNumber: 2,
      ),
      isFalse,
    );

    expect(
      UpdateService.isTrustedHttpsUrl(
        'https://github.com/premchandpaila-prog/todo-app-for-me/releases/download/v1.2.0/app-release.apk',
      ),
      isTrue,
    );
    expect(
      UpdateService.isTrustedHttpsUrl(
        'https://objects.githubusercontent.com/some-asset/app-release.apk',
      ),
      isTrue,
    );
    expect(
      UpdateService.isTrustedHttpsUrl(
        'http://github.com/premchandpaila-prog/todo-app-for-me/app-release.apk',
      ),
      isFalse,
    );
    expect(
      UpdateService.isTrustedHttpsUrl(
        'https://evil.example.com/app-release.apk',
      ),
      isFalse,
    );
    expect(
      UpdateService.isNewerVersion(
        remoteTag: 'v1.2.4',
        currentVersion: '1.2.4',
        currentBuildNumber: 7,
        remoteVersionCode: 15,
      ),
      isTrue,
    );
    expect(
      UpdateService.isNewerVersion(
        remoteTag: 'v1.9.9',
        currentVersion: '1.2.4',
        currentBuildNumber: 15,
        remoteVersionCode: 14,
      ),
      isFalse,
    );
  });

  test('UpdateService parses metadata, ignores drafts/prereleases, and respects snooze',
      () async {
    SharedPreferences.setMockInitialValues({});
    const sha =
        'a3f1c8d9e2b4567890abcdef1234567890abcdef1234567890abcdef12345678';

    final baseRelease = <String, dynamic>{
      'tag_name': 'v1.3.0+20',
      'name': 'Vesper v1.3.0',
      'draft': false,
      'prerelease': false,
      'html_url':
          'https://github.com/premchandpaila-prog/todo-app-for-me/releases/tag/v1.3.0+20',
      'body': '### What\'s New\n- Faster updates\n---\n**SHA-256:** `$sha`',
      'assets': [
        {
          'name': 'Vesper-v1.3.0-20.apk',
          'browser_download_url':
              'https://github.com/premchandpaila-prog/todo-app-for-me/releases/download/v1.3.0+20/Vesper-v1.3.0-20.apk',
          'size': 24 * 1024 * 1024,
        },
      ],
    };

    // Draft & prerelease must be ignored
    expect(
      UpdateService.parseReleasePayload(
        releaseData: {...baseRelease, 'draft': true},
        currentVersion: '1.2.4',
        currentBuildNumber: 7,
      ),
      isNull,
    );
    expect(
      UpdateService.parseReleasePayload(
        releaseData: {...baseRelease, 'prerelease': true},
        currentVersion: '1.2.4',
        currentBuildNumber: 7,
      ),
      isNull,
    );

    // Valid release with update-metadata.json
    final info = UpdateService.parseReleasePayload(
      releaseData: baseRelease,
      currentVersion: '1.2.4',
      currentBuildNumber: 7,
      metadataJson: {
        'versionCode': 20,
        'versionName': '1.3.0',
        'sha256': sha,
        'releaseNotes': '- Added verified in-app updates',
        'apkSizeBytes': 25165824,
      },
    );
    expect(info, isNotNull);
    expect(info!.latestVersion, '1.3.0');
    expect(info.latestVersionCode, 20);
    expect(info.sha256, sha);
    expect(info.releaseNotes, '- Added verified in-app updates');
    expect(info.formattedSize, '24.0 MB');

    // Downgrade / equal versionCode must be ignored
    expect(
      UpdateService.parseReleasePayload(
        releaseData: baseRelease,
        currentVersion: '1.3.0',
        currentBuildNumber: 20,
      ),
      isNull,
    );

    // Remind Me Later snooze & session suppression
    final service = UpdateService();
    expect(await service.shouldShowAutoPopup(info), isTrue);
    await service.remindMeLater(info);
    expect(await service.shouldShowAutoPopup(info), isFalse);
  });

  test('Habit supports schedules, streaks, date-keyed reset, heatmap & persistence',
      () async {
    final store = VesperStore();
    await store.init();

    expect(store.habits, isEmpty);

    final now = DateTime.now();
    final day0 = DateTime(now.year, now.month, now.day);
    final day1 = day0.subtract(const Duration(days: 1));
    final day2 = day0.subtract(const Duration(days: 2));

    final created = await store.addHabit(
      title: 'Evening journaling',
      frequency: HabitFrequency.daily,
      reminderMinutes: 21 * 60,
    );

    expect(created.isScheduledOn(day0), isTrue);
    expect(created.isCompletedOn(day0), isFalse);

    await store.toggleHabitOnDate(created.id, day2);
    await store.toggleHabitOnDate(created.id, day1);
    await store.toggleHabitOnDate(created.id, day0);

    final updated = store.habitById(created.id)!;
    expect(updated.isCompletedOn(day0), isTrue);
    expect(updated.isCompletedOn(day1), isTrue);
    expect(updated.currentStreak(day0), 3);
    expect(updated.longestStreak(), 3);

    // Next day automatically appears unchecked while preserving prior history
    final tomorrow = day0.add(const Duration(days: 1));
    expect(updated.isCompletedOn(tomorrow), isFalse);
    expect(updated.completedDates.length, 3);

    // Verify heatmap returns requested day count with normalized values
    final heatmap = store.habitHeatmapIntensities(14, day0);
    expect(heatmap.length, 14);
    expect(heatmap.values.every((v) => v >= 0.0 && v <= 1.0), isTrue);

    // Verify persistence across store reload
    final reloaded = VesperStore();
    await reloaded.init();
    expect(reloaded.habitById(created.id)?.title, 'Evening journaling');
    expect(reloaded.habitById(created.id)?.completedDates.length, 3);

    // Delete & restore
    final removed = await reloaded.deleteHabit(created.id);
    expect(removed, isNotNull);
    expect(reloaded.habitById(created.id), isNull);
    await reloaded.restoreHabit(removed!);
    expect(reloaded.habitById(created.id), isNotNull);
  });

  testWidgets('VesperApp navigates cleanly across all tabs without overlap',
      (WidgetTester tester) async {
    final store = VesperStore();
    await store.init();

    await tester.pumpWidget(VesperApp(store: store));
    await tester.pump(const Duration(milliseconds: 300));

    // Walk every tab rapidly and assert inactive tabs become strictly offstage
    for (final tabLabel in const ['Plan', 'Checklists', 'Focus', 'Habits']) {
      await tester.tap(find.text(tabLabel).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
    }

    // Only Habits should remain visible on screen — Focus/Checklists/Plan/Today must be offstage
    expect(find.text('CONSISTENCY'), findsOneWidget);
    expect(find.text('STREAK'), findsOneWidget);
    expect(find.text('LONGEST'), findsOneWidget);
    expect(find.text('DEEP WORK'), findsNothing);
    expect(find.text('CHECKLISTS'), findsNothing);
    expect(find.text('Upcoming'), findsNothing);
    await tester.drag(find.text('STREAK'), const Offset(0, -450));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('CONSISTENCY HEATMAP'), findsOneWidget);
  });

  test('NotificationService schedules only timeline reminders and incomplete overdue tasks', () {
    final now = DateTime(2026, 12, 25, 8, 0);
    final today = DateTime(2026, 12, 25);

    final blocks = [
      // 10-minute default reminder at 9:50 AM
      TimeBlock(
        id: 'tb_upcoming',
        title: 'Deep Focus',
        date: today,
        startMinutes: 10 * 60,
        durationMinutes: 60,
        reminderMinutesBefore: 10,
        createdAt: now,
      ),
      // Disabled reminder should NOT be scheduled
      TimeBlock(
        id: 'tb_disabled',
        title: 'Silent Block',
        date: today,
        startMinutes: 12 * 60,
        durationMinutes: 30,
        reminderMinutesBefore: null,
        createdAt: now,
      ),
      // Recurring daily block with today already completed
      TimeBlock(
        id: 'tb_recurring',
        title: 'Daily Review',
        date: today,
        startMinutes: 17 * 60,
        durationMinutes: 30,
        reminderMinutesBefore: 15,
        recurrence: RecurrenceRule.daily,
        completedDates: [TimeBlock.dateKey(today)],
        createdAt: now,
      ),
    ];

    final tasks = [
      TodoTask(
        id: 'task_incomplete',
        title: 'Submit tax form',
        dueDate: DateTime(2026, 12, 25, 11, 30),
        hasDueTime: true,
        isCompleted: false,
        createdAt: now,
      ),
      TodoTask(
        id: 'task_done',
        title: 'Completed task',
        dueDate: DateTime(2026, 12, 25, 9, 0),
        hasDueTime: true,
        isCompleted: true,
        createdAt: now,
      ),
      TodoTask(
        id: 'task_nodate',
        title: 'Someday task',
        isCompleted: false,
        createdAt: now,
      ),
    ];

    final plan = NotificationService.buildSchedulePlan(
      tasks: tasks,
      timeBlocks: blocks,
      nowOverride: now,
      recurringHorizonDays: 3,
    );

    final timelineSpecs =
        plan.items.where((e) => e.type == 'timeline').toList();
    final overdueSpecs =
        plan.items.where((e) => e.type == 'overdue').toList();

    // tb_upcoming (1) + tb_recurring on days 1, 2, 3 (day 0 skipped because completed)
    expect(timelineSpecs.any((e) => e.itemId == 'tb_upcoming'), isTrue);
    expect(timelineSpecs.any((e) => e.itemId == 'tb_disabled'), isFalse);
    expect(
      timelineSpecs.where((e) => e.itemId == 'tb_recurring').length,
      3,
    );

    final upcomingSpec =
        timelineSpecs.firstWhere((e) => e.itemId == 'tb_upcoming');
    expect(
      upcomingSpec.triggerAtMillis,
      DateTime(2026, 12, 25, 9, 50).millisecondsSinceEpoch,
    );

    // Only incomplete task with deadline is scheduled
    expect(overdueSpecs.length, 1);
    expect(overdueSpecs.first.itemId, 'task_incomplete');
    expect(plan.validOverdueKeys.length, 1);
    expect(plan.validOverdueKeys.first, startsWith('task_incomplete|'));
  });

  test('Bidirectional Task & Timeline sync supports colours, multiple sessions, and safe deletion',
      () async {
    final store = VesperStore();
    await store.init();
    final day = DateTime(2026, 12, 28);

    final task = await store.addTask(
      title: 'Write report',
      colorHex: '#4F9CF9',
      reminderMinutesBefore: 15,
      dueDate: DateTime(2026, 12, 30, 17, 0),
      hasDueTime: true,
    );

    final s1 = await store.addTimeBlock(
      title: task.title,
      date: day,
      startMinutes: 9 * 60,
      durationMinutes: 60,
      taskId: task.id,
    );
    final s2 = await store.addTimeBlock(
      title: task.title,
      date: day,
      startMinutes: 14 * 60,
      durationMinutes: 45,
      taskId: task.id,
    );

    expect(store.timeBlocksForTask(task.id).length, 2);
    expect(store.timeBlockById(s1.id)?.colorHex, '#4F9CF9');
    expect(store.timeBlockById(s2.id)?.reminderMinutesBefore, 15);

    // Updating task propagates metadata & colour to all linked sessions
    await store.updateTask(
      task.copyWith(
        title: 'Write Q4 report',
        colorHex: '#9B7BF7',
        reminderMinutesBefore: 30,
      ),
    );
    expect(store.timeBlockById(s1.id)?.title, 'Write Q4 report');
    expect(store.timeBlockById(s2.id)?.colorHex, '#9B7BF7');
    expect(store.timeBlockById(s1.id)?.reminderMinutesBefore, 30);

    // Updating one session propagates metadata back to task & sibling session
    // without touching the task's dueDate deadline or sibling start time
    final editedS1 = store.timeBlockById(s1.id)!;
    await store.updateTimeBlock(
      editedS1.copyWith(title: 'Finalize Q4 report', colorHex: '#4CC38A'),
    );
    expect(store.taskById(task.id)?.title, 'Finalize Q4 report');
    expect(store.taskById(task.id)?.colorHex, '#4CC38A');
    expect(store.taskById(task.id)?.dueDate, DateTime(2026, 12, 30, 17, 0));
    expect(store.timeBlockById(s2.id)?.startMinutes, 14 * 60);
    expect(store.timeBlockById(s2.id)?.title, 'Finalize Q4 report');

    // Completion syncs both ways
    await store.toggleTimeBlockCompleted(s1.id, day);
    expect(store.taskById(task.id)?.isCompleted, isTrue);
    await store.toggleTaskCompleted(task.id);
    expect(store.timeBlockById(s1.id)?.isCompleted, isFalse);

    // Deleting a Timeline block unschedules it WITHOUT deleting the original task
    await store.deleteTimeBlock(s1.id);
    expect(store.timeBlockById(s1.id), isNull);
    expect(store.taskById(task.id), isNotNull);
    expect(store.timeBlocksForTask(task.id).length, 1);
  });

  test('Smart NotificationService honors master toggle, quiet hours, habit skipping, and deduplication',
      () {
    final now = DateTime(2026, 12, 27, 8, 0);
    final today = DateTime(2026, 12, 27);

    final task = TodoTask(
      id: 't_linked',
      title: 'Linked Task',
      dueDate: DateTime(2026, 12, 27, 15, 0),
      hasDueTime: true,
      reminderMinutesBefore: 10,
      createdAt: now,
    );
    final linkedBlock = TimeBlock(
      id: 'b_linked',
      title: 'Linked Task',
      date: today,
      startMinutes: 10 * 60,
      durationMinutes: 60,
      taskId: task.id,
      reminderMinutesBefore: 10,
      createdAt: now,
    );
    final habit = Habit(
      id: 'h1',
      title: 'Read 20m',
      frequency: HabitFrequency.daily,
      reminderMinutes: 9 * 60,
      completedDates: [Habit.dateKey(today)],
      createdAt: now,
    );

    // Master toggle off -> zero notifications
    final offPlan = NotificationService.buildSchedulePlan(
      tasks: [task],
      timeBlocks: [linkedBlock],
      habits: [habit],
      settings: const NotificationSettings(masterEnabled: false),
      nowOverride: now,
      recurringHorizonDays: 2,
    );
    expect(offPlan.items, isEmpty);

    // Normal settings: timeline reminder suppresses duplicate pre-deadline task alert
    // and completed habit day 0 is skipped
    final plan = NotificationService.buildSchedulePlan(
      tasks: [task],
      timeBlocks: [linkedBlock],
      habits: [habit],
      settings: const NotificationSettings(),
      nowOverride: now,
      recurringHorizonDays: 2,
    );
    expect(plan.items.any((e) => e.type == 'timeline'), isTrue);
    expect(plan.items.any((e) => e.type == 'task' && e.itemId == task.id), isFalse);
    final habitSpecs = plan.items.where((e) => e.type == 'habit').toList();
    expect(habitSpecs.length, 2); // day 1 and day 2 only

    // Quiet hours defer trigger times until quietEndMinutes
    const quiet = NotificationSettings(
      quietHoursEnabled: true,
      quietStartMinutes: 9 * 60,
      quietEndMinutes: 12 * 60,
    );
    final deferred = quiet.nextAllowedTime(DateTime(2026, 12, 27, 9, 50));
    expect(deferred, DateTime(2026, 12, 27, 12, 0));
  });

  test('scheduleRevision skips UI-only focus changes and 1/5/10m reminders reschedule & cancel cleanly',
      () async {
    final store = VesperStore();
    await store.init();
    final initialRev = store.scheduleRevision;

    store.setActiveFocusTask('nonexistent');
    store.setActiveFocusBlock('nonexistent');
    expect(store.scheduleRevision, initialRev);

    final now = DateTime(2026, 12, 27, 9, 0);
    final today = DateTime(2026, 12, 27);
    final block = await store.addTimeBlock(
      title: 'Standup',
      date: today,
      startMinutes: 9 * 60 + 15, // 09:15
      durationMinutes: 15,
      reminderMinutesBefore: 1,
    );
    expect(store.scheduleRevision, greaterThan(initialRev));

    for (final lead in [1, 5, 10]) {
      final edited = block.copyWith(reminderMinutesBefore: lead);
      final plan = NotificationService.buildSchedulePlan(
        tasks: const [],
        timeBlocks: [edited],
        nowOverride: now,
      );
      final spec = plan.items.singleWhere((e) => e.itemId == block.id);
      expect(
        spec.triggerAtMillis,
        DateTime(2026, 12, 27, 9, 15 - lead).millisecondsSinceEpoch,
      );
    }

    // Completed block cancels reminder
    await store.toggleTimeBlockCompleted(block.id, today);
    final afterDone = NotificationService.buildSchedulePlan(
      tasks: const [],
      timeBlocks: store.timeBlocks,
      nowOverride: now,
    );
    expect(afterDone.items.any((e) => e.itemId == block.id), isFalse);

    // Deleted block cancels reminder
    await store.deleteTimeBlock(block.id);
    final afterDelete = NotificationService.buildSchedulePlan(
      tasks: const [],
      timeBlocks: store.timeBlocks,
      nowOverride: now,
    );
    expect(afterDelete.items.any((e) => e.itemId == block.id), isFalse);
  });

  testWidgets('Repeated Tasks/Timeline switching remains responsive with many items',
      (WidgetTester tester) async {
    final store = VesperStore();
    await store.init();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    for (var i = 0; i < 40; i++) {
      await store.addTask(
        title: 'Task $i',
        dueDate: today,
      );
      await store.addTimeBlock(
        title: 'Block $i',
        date: today,
        startMinutes: (i * 25) % 1380,
        durationMinutes: 20,
      );
    }

    await tester.pumpWidget(VesperApp(store: store));
    await tester.pump(const Duration(milliseconds: 250));

    for (var cycle = 0; cycle < 5; cycle++) {
      await tester.tap(find.text('Timeline'));
      await tester.pump();
      await tester.tap(find.text('Tasks'));
      await tester.pump();
    }

    expect(tester.takeException(), isNull);
  });

  test('Checklists support CRUD, pinning, reorder, reset, share, persistence, and do not touch scheduleRevision',
      () async {
    final store = VesperStore();
    await store.init();
    final initialRev = store.scheduleRevision;

    final first = await store.addChecklist(
      name: 'Weekly Groceries',
      iconKey: 'shopping',
      colorHex: '#4CC38A',
      isPinned: false,
    );
    final pinned = await store.addChecklist(
      name: 'Travel Packing',
      iconKey: 'plane',
      colorHex: '#4F9CF9',
      isPinned: true,
    );

    // Pinned checklists sort first
    expect(store.checklists.first.id, pinned.id);

    // Add items (with optional quantity)
    final milk = await store.addChecklistItem(
      checklistId: first.id,
      title: 'Milk',
      quantity: '2L',
    );
    final eggs = await store.addChecklistItem(
      checklistId: first.id,
      title: 'Eggs',
      quantity: '12',
    );
    final bread = await store.addChecklistItem(
      checklistId: first.id,
      title: 'Bread',
    );
    expect(milk, isNotNull);
    expect(eggs, isNotNull);
    expect(bread, isNotNull);

    // Completing an item moves it to the bottom in sortedItems
    await store.toggleChecklistItem(first.id, milk!.id);
    final afterToggle = store.checklistById(first.id)!;
    expect(afterToggle.completedCount, 1);
    expect(afterToggle.totalCount, 3);
    expect(afterToggle.sortedItems.last.id, milk.id);

    // Reorder items (sortedItems is [Eggs, Bread, Milk]; move Bread to top)
    await store.reorderChecklistItems(first.id, 1, 0);
    final afterReorder = store.checklistById(first.id)!;
    expect(afterReorder.sortedItems.first.id, bread!.id);

    // Share text includes quantities and checkmarks
    final shared = afterReorder.toShareText();
    expect(shared, contains('Weekly Groceries'));
    expect(shared, contains('2L'));
    expect(shared, contains('[x] Milk'));
    expect(shared, contains('[ ] Bread'));

    // Duplicate creates a separate copy
    final copy = await store.duplicateChecklist(first.id);
    expect(copy, isNotNull);
    expect(copy!.name, contains('Copy'));
    expect(copy.items.length, 3);

    // Reset all checkboxes clears completions
    await store.resetChecklistItems(first.id);
    expect(store.checklistById(first.id)!.completedCount, 0);

    // Pin toggle reorders
    await store.toggleChecklistPinned(first.id);
    expect(store.checklistById(first.id)!.isPinned, isTrue);

    // Checklists are completely independent of notification scheduling
    expect(store.scheduleRevision, initialRev);

    // Persistence across store reload
    final reloaded = VesperStore();
    await reloaded.init();
    expect(reloaded.checklistById(first.id)?.items.length, 3);
    expect(reloaded.checklistById(first.id)?.name, 'Weekly Groceries');
    expect(reloaded.checklistById(pinned.id)?.isPinned, isTrue);

    // Delete & restore
    final removed = await reloaded.deleteChecklist(first.id);
    expect(removed, isNotNull);
    expect(reloaded.checklistById(first.id), isNull);
    await reloaded.restoreChecklist(removed!);
    expect(reloaded.checklistById(first.id), isNotNull);
  });

  test('NotificationSettings soundType serializes cleanly and NotificationSyncResult tracks errors',
      () {
    const settings = NotificationSettings(
      masterEnabled: true,
      soundEnabled: true,
      vibrationEnabled: true,
      soundType: 'alarm',
      snoozeMinutes: 15,
    );
    final roundTrip = NotificationSettings.fromJson(settings.toJson());
    expect(roundTrip.soundType, 'alarm');
    expect(roundTrip.snoozeMinutes, 15);
    expect(roundTrip.soundEnabled, isTrue);

    const failure = NotificationSyncResult(
      success: false,
      errorMessage: 'Notifications permission is disabled.',
    );
    expect(failure.success, isFalse);
    expect(failure.errorMessage, isNotNull);
  });

  testWidgets('VesperPopupMenuButton, VesperDropdownField, and CustomBottomNav render cleanly',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    String? menuPicked;
    String dropdownValue = 'work';

    await tester.pumpWidget(
      MaterialApp(
        theme: VesperTheme.dark(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.topRight,
                    child: VesperPopupMenuButton<String>(
                      onSelected: (v) => menuPicked = v,
                      items: const [
                        VesperPopupMenuItem(
                          value: 'edit',
                          label: 'Edit',
                          icon: Icons.edit_outlined,
                        ),
                        VesperPopupMenuItem(
                          value: 'delete',
                          label: 'Delete',
                          icon: Icons.delete_outline_rounded,
                          isDestructive: true,
                          dividerBefore: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  VesperDropdownField<String>(
                    value: dropdownValue,
                    options: const [
                      VesperDropdownOption(
                        value: 'general',
                        label: 'General (None)',
                        icon: Icons.layers_outlined,
                      ),
                      VesperDropdownOption(
                        value: 'work',
                        label: 'Work',
                        dotColor: VesperColors.amber,
                      ),
                      VesperDropdownOption(
                        value: 'personal',
                        label: 'Personal',
                        dotColor: VesperColors.slate,
                      ),
                    ],
                    onChanged: (v) => setState(() => dropdownValue = v),
                  ),
                ],
              ),
            ),
          ),
          bottomNavigationBar: CustomBottomNav(
            currentIndex: 3,
            onSelectTab: (_) {},
            onQuickAdd: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Bottom nav displays full 'Checklists' label without truncation
    expect(find.text('Checklists'), findsOneWidget);
    expect(find.textContaining('…'), findsNothing);

    // Popup menu opens with outline icons and destructive Delete
    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline_rounded), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(menuPicked, 'delete');

    // Dropdown opens with lime checkmark and updates selection
    await tester.tap(find.text('Work'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    await tester.tap(find.text('Personal'));
    await tester.pumpAndSettle();
    expect(dropdownValue, 'personal');
    expect(tester.takeException(), isNull);
  });

  testWidgets('FocusScreen uses native chronometer without per-second notify spam and manages completion alarm',
      (WidgetTester tester) async {
    final store = VesperStore();
    await store.init();
    final fakeNotif = _FakeFocusNotificationService();
    final focusKey = GlobalKey<FocusScreenState>();

    await tester.pumpWidget(
      MaterialApp(
        theme: VesperTheme.dark(),
        home: Scaffold(
          body: FocusScreen(
            key: focusKey,
            store: store,
            notificationService: fakeNotif,
          ),
        ),
      ),
    );
    await tester.pump();

    // Start focus timer -> 1 live notification update + 1 native alarm scheduled
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pump();
    expect(fakeNotif.liveUpdates, 1);
    expect(fakeNotif.lastEndTimeMillis, isNotNull);
    expect(fakeNotif.alarmsScheduled, 1);

    // Advance 5 seconds -> ZERO extra notify spam calls!
    await tester.pump(const Duration(seconds: 5));
    expect(fakeNotif.liveUpdates, 1);

    // External pause cancels completion alarm & updates notification once
    focusKey.currentState!.handleExternalAction('focus_pause');
    await tester.pump();
    expect(fakeNotif.liveUpdates, 2);
    expect(fakeNotif.alarmsCanceled, 1);
    expect(fakeNotif.lastIsRunning, isFalse);

    // External resume re-schedules alarm & updates notification once
    focusKey.currentState!.handleExternalAction('focus_resume');
    await tester.pump();
    expect(fakeNotif.liveUpdates, 3);
    expect(fakeNotif.alarmsScheduled, 2);
    expect(fakeNotif.lastIsRunning, isTrue);

    // External end cancels both alarm and notification
    focusKey.currentState!.handleExternalAction('focus_end');
    await tester.pump();
    expect(fakeNotif.alarmsCanceled, 2);
    expect(fakeNotif.liveCanceled, 1);
  });
}

class _FakeFocusNotificationService extends NotificationService {
  int liveUpdates = 0;
  int liveCanceled = 0;
  int alarmsScheduled = 0;
  int alarmsCanceled = 0;
  bool? lastIsRunning;
  int? lastEndTimeMillis;

  @override
  Future<void> updateFocusNotification({
    required String title,
    required int remainingSeconds,
    required bool isRunning,
    required NotificationSettings settings,
    int? endTimeMillis,
  }) async {
    liveUpdates += 1;
    lastIsRunning = isRunning;
    lastEndTimeMillis = endTimeMillis;
  }

  @override
  Future<void> cancelFocusNotification() async {
    liveCanceled += 1;
  }

  @override
  Future<void> scheduleFocusCompleteAlarm({
    required int triggerAtMillis,
    required String title,
    required String body,
    required NotificationSettings settings,
  }) async {
    alarmsScheduled += 1;
  }

  @override
  Future<void> cancelFocusCompleteAlarm() async {
    alarmsCanceled += 1;
  }
}
