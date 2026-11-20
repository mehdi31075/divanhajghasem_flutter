import 'dart:async';
import 'package:flutter/material.dart';
import '../application/notebook_controller.dart';
import '../domain/announcement.dart';
import '../domain/library.dart' show plainHtml;
import 'account_login_dialog.dart';
import 'announcement_reader_screen.dart';
import 'theme.dart';

class AnnouncementsScreen extends StatefulWidget {
  const AnnouncementsScreen({super.key, required this.controller});
  final NotebookController controller;

  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> {
  List<Announcement>? _announcements;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    if (widget.controller.isSignedIn) {
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (widget.controller.isSignedIn && _announcements == null && !_loading) {
      unawaited(_load());
    } else if (!widget.controller.isSignedIn && _announcements != null) {
      setState(() {
        _announcements = null;
        _error = null;
      });
    }
  }

  Future<void> _load() async {
    if (!widget.controller.isSignedIn || _loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final cached = await widget.controller.cachedAnnouncements();
      if (mounted && cached != null && cached.isNotEmpty) {
        setState(() => _announcements ??= cached);
      }

      final fresh = await widget.controller.refreshAnnouncements();
      if (mounted) {
        setState(() {
          _announcements = fresh;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = _announcements == null
              ? 'دریافت اعلام‌ها انجام نشد. اتصال اینترنت را بررسی کنید.'
              : null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.controller.isSignedIn) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: NotebookColors.soft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.campaign_outlined,
                  size: 48,
                  color: NotebookColors.teal,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'اعلام‌ها و اخبار مهم',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              const Text(
                'مشاهدهٔ اعلام‌ها مخصوص اعضای دارای حساب است.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 64,
                child: FilledButton.icon(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => AccountLoginDialog(
                      controller: widget.controller,
                    ),
                  ),
                  icon: const Icon(Icons.login),
                  label: const Text('ورود به حساب کاربری'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_loading && (_announcements == null || _announcements!.isEmpty)) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null && (_announcements == null || _announcements!.isEmpty)) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: NotebookTypeScale.body),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 64,
                child: OutlinedButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('تلاش مجدد'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final list = _announcements ?? [];
    if (list.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: const [
            SizedBox(height: 60),
            Center(
              child: Text(
                'هنوز اعلام تازه‌ای برای شما ثبت نشده است.',
                style: TextStyle(fontSize: NotebookTypeScale.body),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final item = list[index];
          final dateStr = widget.controller.dateService.formatDate(item.createdAt);
          return Card(
            elevation: 0,
            color: NotebookColors.soft,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: NotebookColors.border),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) => AnnouncementReaderScreen(
                    controller: widget.controller,
                    announcement: item,
                  ),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.campaign_outlined,
                        color: NotebookColors.teal,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            plainHtml(item.title),
                            style: const TextStyle(
                              fontSize: NotebookTypeScale.body,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (item.subtitle.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              plainHtml(item.subtitle),
                              style: TextStyle(
                                fontSize: NotebookTypeScale.small,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ],
                          const SizedBox(height: 6),
                          Text(
                            dateStr,
                            style: const TextStyle(
                              fontSize: NotebookTypeScale.small,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 18,
                      color: Colors.black38,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
