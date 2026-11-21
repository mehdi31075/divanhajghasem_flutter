import 'dart:async';
import 'package:flutter/material.dart';
import '../application/app_config.dart';
import '../application/notebook_controller.dart';
import 'announcement_reader_screen.dart';
import 'announcements_screen.dart';
import 'categories_screen.dart';
import 'settings_screen.dart';
import 'support_screen.dart';
import 'theme.dart';
import 'widgets.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});
  final NotebookController controller;
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  bool _categoriesVisited = false;
  bool _announcementsVisited = false;
  bool _supportVisited = false;

  void _selectTab(int value) {
    setState(() {
      _tab = value;
      if (value == 1) _categoriesVisited = true;
      if (value == 2) _announcementsVisited = true;
      if (value == 3) _supportVisited = true;
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: Text(
          [
            AppConfig.appName,
            'دسته‌بندی‌ها',
            'اعلام‌ها',
            'پشتیبانی',
            'تنظیمات',
          ][_tab],
        ),
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          _Home(controller: widget.controller),
          if (_categoriesVisited)
            CategoriesScreen(controller: widget.controller, embedded: true)
          else
            const SizedBox.shrink(),
          if (_announcementsVisited)
            AnnouncementsScreen(controller: widget.controller)
          else
            const SizedBox.shrink(),
          if (_supportVisited)
            SupportScreen(controller: widget.controller)
          else
            const SizedBox.shrink(),
          SettingsScreen(controller: widget.controller),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        height: 88,
        selectedIndex: _tab,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'خانه',
          ),
          NavigationDestination(
            key: Key('categories-tab'),
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: 'دسته‌بندی‌ها',
          ),
          NavigationDestination(
            key: Key('announcements-tab'),
            icon: Icon(Icons.campaign_outlined),
            selectedIcon: Icon(Icons.campaign),
            label: 'اعلام‌ها',
          ),
          NavigationDestination(
            key: Key('support-tab'),
            icon: Icon(Icons.support_agent_outlined),
            selectedIcon: Icon(Icons.support_agent),
            label: 'پشتیبانی',
          ),
          NavigationDestination(
            key: Key('settings-tab'),
            icon: Icon(Icons.settings_outlined),
            label: 'تنظیمات',
          ),
        ],
      ),
    ),
  );
}

class _CardTheme {
  const _CardTheme({
    required this.backgroundColor,
    required this.borderColor,
    required this.iconColor,
    required this.iconBackground,
    required this.textColor,
    required this.subtitleColor,
    required this.chevronColor,
  });

  final Color backgroundColor;
  final Color borderColor;
  final Color iconColor;
  final Color iconBackground;
  final Color textColor;
  final Color subtitleColor;
  final Color chevronColor;
}

const _unifiedTheme = _CardTheme(
  backgroundColor: Color(0xFFEDF7F2),
  borderColor: Color(0xFFBFE3D3),
  iconColor: Color(0xFF153F37),
  iconBackground: Color(0xFFD4EFE3),
  textColor: Color(0xFF123830),
  subtitleColor: Color(0xFF2C5E53),
  chevronColor: Color(0xFF153F37),
);

IconData _iconForName(String? name) {
  switch (name) {
    case 'event':
      return Icons.event_rounded;
    case 'book':
      return Icons.menu_book_rounded;
    case 'message':
      return Icons.mail_outline_rounded;
    case 'star':
      return Icons.star_rounded;
    case 'info':
      return Icons.info_outline_rounded;
    case 'volume':
      return Icons.volume_up_rounded;
    case 'bookmark':
      return Icons.bookmark_border_rounded;
    case 'campaign':
    default:
      return Icons.campaign_rounded;
  }
}

class _Home extends StatefulWidget {
  const _Home({required this.controller});
  final NotebookController controller;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      await widget.controller.cachedPublicAnnouncements();
    } catch (_) {}
    if (mounted) {
      try {
        await widget.controller.refreshPublicAnnouncements();
        if (mounted && _hasError) {
          setState(() {
            _hasError = false;
          });
        }
      } catch (_) {
        if (mounted && widget.controller.publicAnnouncements.isEmpty) {
          setState(() {
            _hasError = true;
          });
        }
      }
    }
  }

  Widget _buildCard({
    required Key key,
    required String title,
    required String? subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    const theme = _unifiedTheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        color: theme.backgroundColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.borderColor, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: theme.iconColor.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: key,
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 76),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: theme.iconBackground,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(icon, color: theme.iconColor, size: 26),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            color: theme.textColor,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (subtitle != null && subtitle.trim().isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle.trim(),
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              color: theme.subtitleColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: theme.iconBackground.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.chevron_left_rounded,
                      color: theme.chevronColor,
                      size: 24,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final publicItems = widget.controller.publicAnnouncements;
    final hasPublic = publicItems.isNotEmpty;

    return RefreshIndicator(
      onRefresh: () async {
        try {
          await widget.controller.refreshPublicAnnouncements();
        } catch (_) {}
      },
      child: PageBody(
        children: [
          // Welcome Header Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            decoration: BoxDecoration(
              color: NotebookColors.soft,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: NotebookColors.teal.withValues(alpha: 0.12),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: NotebookColors.teal,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.menu_book_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppConfig.appName,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: NotebookColors.teal,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppConfig.welcomeMessage,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              fontWeight: FontWeight.bold,
                              fontSize: 22,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          if (hasPublic)
            for (var i = 0; i < publicItems.length; i++) ...[
              () {
                final item = publicItems[i];
                Key key = Key('public-announcement-${item.id}');

                return _buildCard(
                  key: key,
                  title: item.title,
                  subtitle: item.subtitle,
                  icon: _iconForName(item.icon),
                  onTap: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AnnouncementReaderScreen(
                        controller: widget.controller,
                        announcement: item,
                      ),
                    ),
                  ),
                );
              }(),
            ]
          else if (_hasError)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                children: [
                  const SoftMessage(
                    title: 'عدم اتصال به سرور',
                    message:
                        'امکان دریافت اعلام‌های عمومی وجود ندارد. لطفاً اتصال اینترنت را بررسی کنید.',
                    isError: true,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(180, 52),
                    ),
                    onPressed: () {
                      setState(() {
                        _hasError = false;
                      });
                      unawaited(_load());
                    },
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('تلاش مجدد'),
                  ),
                ],
              ),
            )
          else
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 36),
                child: Text(
                  'در حال حاضر اعلامی برای نمایش وجود ندارد.',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    color: NotebookColors.muted,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
