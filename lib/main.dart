import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'application/app_config.dart';
import 'application/notebook_controller.dart';
import 'data/notebook_database.dart';
import 'data/token_vault.dart';
import 'ui/home_shell.dart';
import 'ui/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NotebookBootstrap());
}

class NotebookBootstrap extends StatefulWidget {
  const NotebookBootstrap({super.key});
  @override
  State<NotebookBootstrap> createState() => _NotebookBootstrapState();
}

class _NotebookBootstrapState extends State<NotebookBootstrap> {
  late Future<NotebookController> _startup;
  @override
  void initState() {
    super.initState();
    _startup = _open();
  }

  Future<NotebookController> _open() async {
    final database = await NotebookDatabase.open();
    final controller = NotebookController(
      database,
      // Browser storage keeps the web session across reloads. Native sessions
      // continue to use the platform secure store.
      tokenVault: kIsWeb ? BrowserTokenVault() : SecureTokenVault(),
    );
    try {
      await controller.load();
      return controller;
    } catch (error, stackTrace) {
      debugPrint('Notebook startup failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      await database.close();
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<NotebookController>(
    future: _startup,
    builder: (context, snapshot) {
      if (snapshot.hasData) {
        return DivanAnsarApp(controller: snapshot.data!);
      }
      return MaterialApp(
        locale: const Locale('fa'),
        supportedLocales: const [Locale('fa')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: notebookTheme(),
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: snapshot.hasError
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'دفتر باز نشد. نوشته‌های ذخیره‌شده پاک نشده‌اند.',
                        ),
                        if (kDebugMode) ...[
                          const SizedBox(height: 12),
                          SelectableText('${snapshot.error}'),
                        ],
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: () => setState(() {
                            _startup = _open();
                          }),
                          child: const Text('دوباره تلاش کن'),
                        ),
                      ],
                    )
                  : const CircularProgressIndicator(),
            ),
          ),
        ),
      );
    },
  );
}

class DivanAnsarApp extends StatelessWidget {
  const DivanAnsarApp({super.key, required this.controller});
  final NotebookController controller;
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: AppConfig.appName,
    theme: notebookTheme(),
    locale: const Locale('fa'),
    supportedLocales: const [Locale('fa')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: HomeShell(controller: controller),
  );
}
