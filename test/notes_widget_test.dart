import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:divanansar/application/notebook_controller.dart';
import 'package:divanansar/data/notebook_database.dart';
import 'package:divanansar/domain/note.dart';
import 'package:divanansar/main.dart';

void main() {
  sqfliteFfiInit();

  testWidgets('local drafts stay hidden without any admin navigation', (tester) async {
    final database = (await tester.runAsync(
      () => NotebookDatabase.open(path: inMemoryDatabasePath, factory: databaseFactoryFfi),
    ))!;
    final controller = NotebookController(database);
    await tester.runAsync(controller.load);
    await tester.runAsync(() => controller.save(Note.empty().copyWith(title: 'یادداشت آزمایشی', body: 'متن یادداشت')));
    await tester.pumpWidget(DivanAnsarApp(controller: controller));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('notes-tab')), findsNothing);
    expect(find.text('یادداشت آزمایشی'), findsNothing);
    controller.posts.api.authenticated = true;
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-tab')));
    await tester.pumpAndSettle();
    expect(find.text('پیش‌نویس‌های ادمین'), findsNothing);
    expect(find.text('یادداشت آزمایشی'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    await tester.runAsync(database.close);
  });
}
