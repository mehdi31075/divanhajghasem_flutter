import 'package:flutter/material.dart';
import 'package:html/dom.dart' as dom;
import 'theme.dart';

Map<String, String>? resolveCustomFontStyles(dom.Element element) {
  final style = element.attributes['style'];
  if (style == null || !style.toLowerCase().contains('font-family')) {
    return null;
  }
  final match = RegExp(
    r'font-family\s*:\s*([^;]+)',
    caseSensitive: false,
  ).firstMatch(style);
  if (match != null) {
    final family = match
        .group(1)!
        .trim()
        .replaceAll("'", '')
        .replaceAll('"', '');
    final lower = family.toLowerCase();
    if (lower.contains('nastaliq') || family.contains('نستعلیق')) {
      return {'font-family': 'IranNastaliq'};
    }
    if (lower.contains('nazanin') || family.contains('نازنین')) {
      return {'font-family': 'BNazanin'};
    }
    if (lower.contains('yekan') || family.contains('یکان')) {
      return {'font-family': 'BYekan'};
    }
    if (lower.contains('roya') || family.contains('رویا')) {
      return {'font-family': 'BRoya'};
    }
    if (lower.contains('vazir') || family.contains('وزیر')) {
      return {'font-family': 'Vazirmatn'};
    }
    if (lower.contains('iransans') || family.contains('ایران سنس')) {
      return {'font-family': 'Vazirmatn'};
    }
  }
  return null;
}

class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => ListView(
    key: key,
    padding: const EdgeInsets.all(24),
    children: [
      for (final child in children)
        Padding(padding: const EdgeInsets.only(bottom: 16), child: child),
    ],
  );
}

class SoftMessage extends StatelessWidget {
  const SoftMessage({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.check_circle_outline,
    this.isError = false,
  });
  final String title;
  final String message;
  final IconData icon;
  final bool isError;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isError ? const Color(0xFFFFECEC) : NotebookColors.soft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: isError ? Colors.red.shade800 : NotebookColors.teal,
            size: 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: NotebookTypeScale.body,
                    fontWeight: FontWeight.w500,
                    color: isError ? Colors.red.shade800 : NotebookColors.teal,
                  ),
                ),
                Text(
                  message,
                  style: const TextStyle(
                    fontSize: NotebookTypeScale.small,
                    height: 1.6,
                    color: NotebookColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class ActionCard extends StatelessWidget {
  const ActionCard({
    super.key,
    required this.title,
    required this.icon,
    required this.onTap,
    this.subtitle,
  });
  final String title;
  final String? subtitle;
  final IconData icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      minTileHeight: 72,
      leading: Icon(icon, color: NotebookColors.teal, size: 28),
      title: Text(
        title,
        style: const TextStyle(fontSize: NotebookTypeScale.body),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: const TextStyle(fontSize: NotebookTypeScale.small),
            ),
      trailing: onTap == null ? null : const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}

void showFailure(
  BuildContext context, [
  String message = 'انجام نشد. لطفاً دوباره تلاش کنید.',
]) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), duration: const Duration(seconds: 5)),
  );
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String message, {
  String action = 'بله، انجام بده',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
