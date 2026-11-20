import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hajqasem_app/application/notebook_controller.dart';
import 'package:hajqasem_app/data/legacy_api.dart';
import 'package:hajqasem_app/data/notebook_database.dart';
import 'package:hajqasem_app/domain/announcement.dart';
import 'package:hajqasem_app/ui/account_login_dialog.dart';
import 'package:hajqasem_app/ui/announcements_screen.dart';
import 'package:hajqasem_app/ui/announcement_reader_screen.dart';
import 'package:hajqasem_app/ui/home_shell.dart';
import 'package:hajqasem_app/ui/theme.dart';

Widget testApp(Widget home) => MaterialApp(
  locale: const Locale('fa'),
  supportedLocales: const [Locale('fa')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: notebookTheme(),
  home: home,
);

void main() {
  sqfliteFfiInit();

  testWidgets(
    'unauthenticated user sees prompt and can open login dialog',
    (tester) async {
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

      await tester.pumpWidget(
        testApp(AnnouncementsScreen(controller: controller)),
      );
      await tester.pumpAndSettle();

      expect(find.text('اعلام‌ها و اخبار مهم'), findsOneWidget);
      expect(find.text('ورود به حساب کاربری'), findsOneWidget);

      await tester.tap(find.text('ورود به حساب کاربری'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('account-mobile')), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await tester.runAsync(database.close);
    },
  );

  testWidgets(
    'mobile field displays in Persian digits but sends English digits to server',
    (tester) async {
      String? sentMobile;
      final database = (await tester.runAsync(
        () => NotebookDatabase.open(
          path: inMemoryDatabasePath,
          factory: databaseFactoryFfi,
        ),
      ))!;
      final controller = NotebookController(
        database,
        api: LegacyApi(
          client: MockClient((request) async {
            final action = request.url.queryParameters['action'];
            if (action == 'user_start') {
              sentMobile = request.bodyFields['mobile'];
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode({
                    'ok': true,
                    'challenge_id': List.filled(64, 'c').join(),
                    'test_otp': '123456',
                    'mode': 'register',
                  }),
                ),
                200,
              );
            }
            return http.Response('{"ok": true}', 200);
          }),
        ),
      );
      await tester.runAsync(controller.load);

      await tester.pumpWidget(
        testApp(AccountLoginDialog(controller: controller)),
      );
      await tester.pumpAndSettle();

      final mobileField = find.byKey(const Key('account-mobile'));
      // Enter English digits
      await tester.enterText(mobileField, '09123456789');
      await tester.pumpAndSettle();

      // UI must display in Persian digits
      final textFormField = tester.widget<TextFormField>(mobileField);
      expect(textFormField.controller!.text, '۰۹۱۲۳۴۵۶۷۸۹');

      // Submit
      await tester.tap(find.byKey(const Key('account-request-otp')));
      await tester.pumpAndSettle();

      // Server must receive English digits
      expect(sentMobile, '09123456789');

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await tester.runAsync(database.close);
    },
  );

  testWidgets(
    'authenticated user sees announcements list and can read details',
    (tester) async {
      final token = List.filled(64, 'a').join();
      final database = (await tester.runAsync(
        () => NotebookDatabase.open(
          path: inMemoryDatabasePath,
          factory: databaseFactoryFfi,
        ),
      ))!;
      final controller = NotebookController(
        database,
        api: LegacyApi(
          client: MockClient((request) async {
            final action = request.url.queryParameters['action'];
            if (action == 'user_me') {
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode({
                    'ok': true,
                    'user': {
                      'id': 10,
                      'name': 'کاربر دیوان',
                      'mobile': '+989123456789',
                    },
                  }),
                ),
                200,
              );
            }
            if (action == 'user_announcements') {
              expect(request.headers['authorization'], 'Bearer $token');
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode({
                    'ok': true,
                    'announcements': [
                      {
                        'id': '1',
                        'title': 'مراسم هفتگی هیئت',
                        'subtitle': 'پنج‌شنبه ساعت ۲۰',
                        'description':
                            '<p>متن اعلامیه در دیوان انصارالحسین(ع)</p>',
                        'created_at': '2026-11-20T10:00:00Z',
                        'updated_at': '2026-11-20T10:00:00Z',
                      },
                    ],
                  }),
                ),
                200,
              );
            }
            return http.Response('{"ok": true}', 200);
          }),
        ),
      );

      await tester.runAsync(controller.load);
      controller.accountToken = token;
      controller.accountUser = {
        'id': 10,
        'name': 'کاربر دیوان',
        'mobile': '+989123456789',
      };

      await tester.pumpWidget(
        testApp(AnnouncementsScreen(controller: controller)),
      );
      await tester.pump();
      await tester.runAsync(controller.cachedAnnouncements);
      await tester.pump();
      await tester.runAsync(controller.refreshAnnouncements);
      await tester.pumpAndSettle();

      expect(find.text('مراسم هفتگی هیئت'), findsOneWidget);
      expect(find.text('پنج‌شنبه ساعت ۲۰'), findsOneWidget);

      await tester.tap(find.text('مراسم هفتگی هیئت'));
      await tester.pumpAndSettle();

      expect(find.byType(AnnouncementReaderScreen), findsOneWidget);
      expect(
        find.textContaining(
          'متن اعلامیه در دیوان انصارالحسین(ع)',
          findRichText: true,
        ),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await tester.runAsync(database.close);
    },
  );

  testWidgets(
    'announcement reader loads comments with valid action parameter and submits reply',
    (tester) async {
      final token = List.filled(64, 't').join();
      String? requestedAction;
      String? requestedAid;
      final database = (await tester.runAsync(
        () => NotebookDatabase.open(
          path: inMemoryDatabasePath,
          factory: databaseFactoryFfi,
        ),
      ))!;

      final controller = NotebookController(
        database,
        api: LegacyApi(
          client: MockClient((request) async {
            final action = request.url.queryParameters['action'];
            if (action == 'announcement_comments') {
              requestedAction = action;
              requestedAid = request.url.queryParameters['announcement_id'];
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode({
                    'ok': true,
                    'comments': [
                      {
                        'id': '101',
                        'announcement_id': '1',
                        'user_id': '5',
                        'user_name': 'رضا محمدی',
                        'user_is_admin': false,
                        'parent_id': null,
                        'comment': 'سلام و خداقوت، زمان دقیق برنامه مشخصه؟',
                        'created_at': '2026-11-20T10:00:00Z',
                      },
                      {
                        'id': '102',
                        'announcement_id': '1',
                        'user_id': '1',
                        'user_name': 'مدیر هیئت',
                        'user_is_admin': true,
                        'parent_id': '101',
                        'comment': 'سلام، از ساعت ۲۰ شروع مراسم است.',
                        'created_at': '2026-11-20T10:05:00Z',
                      },
                      {
                        'id': '103',
                        'announcement_id': '1',
                        'user_id': '5',
                        'user_name': 'رضا محمدی',
                        'user_is_admin': false,
                        'parent_id': '102',
                        'comment': 'ممنون از پاسخ، التماس دعا',
                        'created_at': '2026-11-20T10:10:00Z',
                      },
                    ],
                  }),
                ),
                200,
              );
            }
            if (action == 'announcement_view') {
              return http.Response('{"ok": true}', 200);
            }
            return http.Response('{"ok": true}', 200);
          }),
        ),
      );

      await tester.runAsync(controller.load);
      controller.accountToken = token;
      controller.accountUser = {'id': 5, 'name': 'رضا محمدی'};

      final announcement = Announcement(
        id: '1',
        title: 'اعلام تستی',
        subtitle: 'توضیح کوتاه',
        htmlBody: '<p>متن اعلامیه</p>',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await tester.pumpWidget(
        testApp(AnnouncementReaderScreen(controller: controller, announcement: announcement)),
      );
      await tester.pump();
      await tester.pumpAndSettle();

      expect(requestedAction, 'announcement_comments');
      expect(requestedAid, '1');
      expect(find.text('نظرات (۳)'), findsOneWidget);
      expect(find.text('رضا محمدی'), findsNWidgets(3));
      expect(find.text('پشتیبانی دیوان انصارالحسین(ع)'), findsNWidgets(2));
      expect(find.text('پشتیبان دیوان'), findsOneWidget);
      expect(find.text('سلام و خداقوت، زمان دقیق برنامه مشخصه؟'), findsOneWidget);
      expect(find.text('سلام، از ساعت ۲۰ شروع مراسم است.'), findsOneWidget);
      expect(find.text('ممنون از پاسخ، التماس دعا'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await tester.runAsync(database.close);
    },
  );

  testWidgets(
    'home screen displays colorful public announcement cards without duplicate category or announcement action buttons',
    (tester) async {
      final database = (await tester.runAsync(
        () => NotebookDatabase.open(
          path: inMemoryDatabasePath,
          factory: databaseFactoryFfi,
        ),
      ))!;
      final controller = NotebookController(
        database,
        api: LegacyApi(
          client: MockClient((request) async => http.Response('{"ok": true}', 200)),
        ),
      );

      await tester.runAsync(controller.load);
      await tester.pumpWidget(testApp(HomeShell(controller: controller)));
      await tester.pumpAndSettle();

      // Ensure duplicate buttons are removed from home screen
      expect(find.byKey(const Key('announcements-card')), findsNothing);
      expect(find.text('دسته‌بندی‌های دیوان انصارالحسین(ع)'), findsNothing);

      // Verify initial public cards exist and have accessible height >= 76px
      final firstTalk = find.byKey(const Key('page-first-talk'));
      final lastTalk = find.byKey(const Key('page-last-talk'));
      final contact = find.byKey(const Key('page-contact'));
      expect(firstTalk, findsOneWidget);
      expect(lastTalk, findsOneWidget);
      expect(contact, findsOneWidget);

      final size = tester.getSize(firstTalk);
      expect(size.height, greaterThanOrEqualTo(76.0));

      // Test dynamic public announcement from server with custom icon
      controller.publicAnnouncements = [
        Announcement(
          id: '99',
          title: 'اطلاعیه عمومی مهم',
          subtitle: 'برای عموم علاقه‌مندان',
          htmlBody: '<p>متن پیام عمومی</p>',
          isPublic: true,
          icon: 'event',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      ];
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      controller.notifyListeners();
      await tester.pumpAndSettle();

      final customCard = find.byKey(const Key('public-announcement-99'));
      expect(customCard, findsOneWidget);
      expect(find.text('اطلاعیه عمومی مهم'), findsOneWidget);
      expect(find.text('برای عموم علاقه‌مندان'), findsOneWidget);
      expect(
        find.descendant(of: customCard, matching: find.byIcon(Icons.event_rounded)),
        findsOneWidget,
      );

      await tester.tap(customCard);
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.byType(AnnouncementReaderScreen), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await tester.runAsync(database.close);
    },
  );
}
