class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.htmlBody,
    required this.createdAt,
    required this.updatedAt,
    this.isPublic = false,
  });

  final String id;
  final String title;
  final String subtitle;
  final String htmlBody;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isPublic;

  factory Announcement.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final title = json['title'] as String? ?? '';
    final subtitle = json['subtitle'] as String? ?? '';
    final body = json['description'] as String? ?? '';
    final createdStr = json['created_at'] as String?;
    final updatedStr = json['updated_at'] as String?;
    final isPublic = json['is_public'] == true ||
        json['is_public'] == 1 ||
        json['is_public'] == '1';

    return Announcement(
      id: id,
      title: title,
      subtitle: subtitle,
      htmlBody: body,
      createdAt: DateTime.tryParse(createdStr ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(updatedStr ?? '') ?? DateTime.now(),
      isPublic: isPublic,
    );
  }

  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'description': htmlBody,
    'is_public': isPublic,
    'created_at': createdAt.toUtc().toIso8601String(),
    'updated_at': updatedAt.toUtc().toIso8601String(),
  };
}
