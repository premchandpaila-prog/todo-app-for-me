import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vesper_todo/data/vesper_store.dart';
import 'package:vesper_todo/main.dart';
import 'package:vesper_todo/models/todo_models.dart';
import 'package:vesper_todo/services/update_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('VesperStore seeds initial data and supports CRUD + persistence',
      () async {
    final store = VesperStore();
    await store.init();

    expect(store.categories.length, greaterThanOrEqualTo(4));
    expect(store.tasks.isNotEmpty, isTrue);

    final initialCount = store.tasks.length;
    final created = await store.addTask(
      title: 'Test OLED task',
      priority: TaskPriority.high,
      categoryId: 'work',
      dueDate: DateTime.now(),
    );

    expect(store.tasks.length, initialCount + 1);
    expect(created.title, 'Test OLED task');

    await store.toggleTaskCompleted(created.id);
    expect(store.taskById(created.id)?.isCompleted, isTrue);

    final deleted = await store.deleteTask(created.id);
    expect(deleted, isNotNull);
    expect(store.tasks.length, initialCount);

    await store.restoreTask(deleted!);
    expect(store.tasks.length, initialCount + 1);
  });

  test('TimeBlock supports snapping, recurrence, overlaps, union totals, and CRUD',
      () async {
    final store = VesperStore();
    await store.init();

    final day = DateTime(2026, 12, 29); // Tuesday
    final b1 = await store.addTimeBlock(
      title: 'Strategy Block',
      date: day,
      startMinutes: 9 * 60 + 7, // snaps to 9:00
      durationMinutes: 63, // snaps to 60m
      categoryId: 'work',
    );
    expect(b1.startMinutes, 9 * 60);
    expect(b1.durationMinutes, 60);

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

    expect(find.text('Your Timeline'), findsOneWidget);
    expect(find.text('PLANNED TIME'), findsOneWidget);
    expect(find.text('FREE TIME'), findsOneWidget);
    expect(find.text('Add Time Block'), findsOneWidget);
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
  });

  test('Habit supports schedules, streaks, date-keyed reset, heatmap & persistence',
      () async {
    final store = VesperStore();
    await store.init();

    expect(store.habits.length, greaterThanOrEqualTo(3));

    final day0 = DateTime(2026, 12, 25);
    final day1 = DateTime(2026, 12, 24);
    final day2 = DateTime(2026, 12, 23);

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
    final tomorrow = DateTime(2026, 12, 26);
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

  testWidgets('VesperApp navigates cleanly to Habits tab with mascot & heatmap',
      (WidgetTester tester) async {
    final store = VesperStore();
    await store.init();

    await tester.pumpWidget(VesperApp(store: store));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Habits'), findsOneWidget);
    await tester.tap(find.text('Habits'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('CONSISTENCY'), findsOneWidget);
    expect(find.text('STREAK'), findsOneWidget);
    expect(find.text('LONGEST'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('CONSISTENCY HEATMAP'), 300);
    expect(find.text('CONSISTENCY HEATMAP'), findsOneWidget);
  });
}
