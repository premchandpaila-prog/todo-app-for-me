import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vesper_todo/data/vesper_store.dart';
import 'package:vesper_todo/main.dart';
import 'package:vesper_todo/models/todo_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('VesperStore seeds initial data and supports CRUD + persistence', () async {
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

  testWidgets('VesperApp renders Today view after store initializes',
      (WidgetTester tester) async {
    final store = VesperStore();
    await store.init();

    await tester.pumpWidget(VesperApp(store: store));
    await tester.pumpAndSettle();

    expect(find.text('VESPER'), findsOneWidget);
    expect(find.text('Today'), findsWidgets);
    expect(find.text('Upcoming'), findsOneWidget);
    expect(find.text('Lists'), findsOneWidget);
    expect(find.text('Focus'), findsOneWidget);
  });
}
