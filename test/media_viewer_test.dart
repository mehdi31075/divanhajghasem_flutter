import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:divanansar/application/notebook_controller.dart';
import 'package:divanansar/data/legacy_api.dart';
import 'package:divanansar/data/notebook_database.dart';
import 'package:divanansar/domain/announcement.dart';
import 'package:divanansar/ui/announcement_reader_screen.dart';
import 'package:divanansar/ui/media_viewer.dart';
import 'package:divanansar/ui/theme.dart';

Widget _testApp(Widget home) => MaterialApp(
  locale: const Locale('fa'),
  supportedLocales: const [Locale('fa')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: notebookTheme(),
  home: home,
);

void main() {
  sqfliteFfiInit();

  test('formatMediaDuration formats seconds in Persian digits', () {
    expect(formatMediaDuration(Duration.zero), '۰۰:۰۰');
    expect(formatMediaDuration(const Duration(seconds: 75)), '۰۱:۱۵');
    expect(formatMediaDuration(const Duration(hours: 1, minutes: 5, seconds: 9)), '۱:۰۵:۰۹');
  });

  testWidgets('announcement reader renders full-width video inside nested figure tags on narrow mobile screen and opens zoomable fullscreen image viewer', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final database = (await tester.runAsync(
      () => NotebookDatabase.open(
        path: inMemoryDatabasePath,
        factory: databaseFactoryFfi,
      ),
    ))!;
    final controller = NotebookController(
      database,
      api: LegacyApi(
        client: MockClient((_) async => http.Response('{"ok": true}', 200)),
      ),
    );
    await tester.runAsync(controller.load);

    final announcement = Announcement(
      id: '77',
      title: 'اعلام دارای عکس و ویدیو',
      subtitle: 'تست رسانه',
      htmlBody:
          '<figure class="media"><figure class="media"><figure class="media"><p>'
          '<video controls="" playsinline="" preload="metadata" src="/upload/news-media/clip.mp4"></video>'
          '</p></figure></figure></figure>'
          '<p>متن اعلامیه</p>'
          '<figure class="image"><img src="/upload/news-media/sample.jpg" alt="تصویر مراسم"></figure>',
      createdAt: DateTime(2026, 11, 20),
      updatedAt: DateTime(2026, 11, 20),
    );

    await tester.pumpWidget(
      _testApp(
        AnnouncementReaderScreen(
          controller: controller,
          announcement: announcement,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(InlineMediaImage), findsOneWidget);
    expect(find.byType(InlineMediaVideo), findsOneWidget);
    expect(tester.getSize(find.byType(InlineMediaVideo)).width, greaterThanOrEqualTo(300));
    expect(find.text('بزرگ‌نمایی'), findsOneWidget);

    await tester.tap(find.text('بزرگ‌نمایی'));
    await tester.pumpAndSettle();

    expect(find.byType(FullscreenImageViewer), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.text('تصویر مراسم'), findsOneWidget);

    await tester.tap(find.byKey(const Key('fullscreen-image-close')));
    await tester.pumpAndSettle();

    expect(find.byType(FullscreenImageViewer), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    await tester.runAsync(database.close);
  });
}
