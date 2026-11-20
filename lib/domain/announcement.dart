class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.htmlBody,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String subtitle;
  final String htmlBody;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory Announcement.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final title = json['title'] as String? ?? '';
    final subtitle = json['subtitle'] as String? ?? '';
    final body = json['description'] as String? ?? '';
    final createdStr = json['created_at'] as String?;
    final updatedStr = json['updated_at'] as String?;

    return Announcement(
      id: id,
      title: title,
      subtitle: subtitle,
      htmlBody: body,
      createdAt: DateTime.tryParse(createdStr ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(updatedStr ?? '') ?? DateTime.now(),
    );
  }

  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'description': htmlBody,
    'created_at': createdAt.toUtc().toIso8601String(),
    'updated_at': updatedAt.toUtc().toIso8601String(),
  };
}
