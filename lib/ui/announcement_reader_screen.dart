import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import '../application/notebook_controller.dart';
import '../domain/announcement.dart';
import '../domain/library.dart' show plainHtml;
import 'library_reader_screen.dart' show readableHtml;
import 'theme.dart';

class AnnouncementReaderScreen extends StatelessWidget {
  const AnnouncementReaderScreen({
    super.key,
    required this.controller,
    required this.announcement,
  });

  final NotebookController controller;
  final Announcement announcement;

  @override
  Widget build(BuildContext context) {
    final endpoint = controller.library.api.endpoint;
    final html = readableHtml(announcement.htmlBody, endpoint);
    final dateStr = controller.dateService.formatDate(announcement.createdAt);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const Text('اعلام'),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                plainHtml(announcement.title),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (announcement.subtitle.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    plainHtml(announcement.subtitle),
                    style: TextStyle(
                      fontSize: NotebookTypeScale.body,
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                'تاریخ: $dateStr',
                style: const TextStyle(fontSize: NotebookTypeScale.small),
              ),
              const Divider(height: 32),
              SelectionArea(
                child: HtmlWidget(
                  html,
                  baseUrl: endpoint,
                  textStyle: TextStyle(
                    fontSize: controller.textSize,
                    height: 1.8,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
